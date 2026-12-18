//расшифровка профилей в фоновом потоке, работа с ключом ОС и затирание ОЗУ
#include "CryptoVault.h"
#include <QFile>
#include <QDir>
#include <QStandardPaths>
#include <QDebug>
#include <QThread>
#include <openssl/evp.h>
#include <openssl/rand.h>
#include <cstring>

#ifdef Q_OS_WIN
    #include <windows.h>
    #include <wincred.h>
#elif defined(Q_OS_MAC)
    #include <Security/Security.h>
    #include <CoreFoundation/CoreFoundation.h>
#elif defined(Q_OS_LINUX)
    #undef signals //убираем конфликт макроса Qt signals с заголовками GLib
    #include <libsecret/secret.h>
#endif

CryptoVault::CryptoVault(QObject *parent) : QObject(parent)
{
}

//читает profile.vault для каждого uuid, расшифровывает и находит последний использованный профиль
void CryptoVault::analyzeProfiles(const QStringList &profiles)
{
    initializeDeviceKey();
    QStringList corruptedProfiles;
    QStringList validProfiles;
    QString latestUsedUuid;
    int64_t maxLastUsedDate = -1;
    QString lastUsedName = "0";
    QString lastUsedPath = "pathDoesNotExist";
    void *criticalDataAddress = nullptr;
    const QString baseProfilesDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + "/profiles/";
    for (const QString &uuid : profiles) {
        QFile vaultFile(baseProfilesDir + uuid + "/profile.vault");
        qint64 fileSize = vaultFile.size();
        //отсекаем битые и аномально большие файлы (12 байт IV + заголовок + 16 байт tag)
        if (fileSize < static_cast<qint64>(sizeof(AccountPrimaryHeader) + 28) || fileSize > (1024 * 1024)) {
            corruptedProfiles.append(uuid);
            continue;
        }
        if (!vaultFile.open(QIODevice::ReadOnly)) {
            corruptedProfiles.append(uuid);
            continue;
        }

        AccountPrimaryHeader header;
        uint8_t iv[12];
        uint8_t authTag[16];
        quint64 bytesRead = 0;
        int attempts = 3;

        //до 3 попыток чтения на случай временной блокировки файла со стороны ОС
        while (attempts > 0) {
            qint64 ivRead = vaultFile.read(reinterpret_cast<char *>(iv), 12);
            qint64 headerRead = vaultFile.read(reinterpret_cast<char *>(&header), sizeof(AccountPrimaryHeader));
            qint64 tagRead = vaultFile.read(reinterpret_cast<char *>(authTag), 16);
            bytesRead = ivRead + headerRead + tagRead;
            if (bytesRead == (12 + sizeof(AccountPrimaryHeader) + 16)) {
                break;
            }
            vaultFile.seek(0);
            QThread::msleep(5);
            attempts--;
        }
        vaultFile.close();

        if (bytesRead != sizeof(AccountPrimaryHeader) + 28) {
            corruptedProfiles.append(uuid);
            continue;
        }

        bool isDecrypted = decryptHardwareGCM(reinterpret_cast<uint8_t *>(&header),
                                              sizeof(AccountPrimaryHeader), iv, authTag, m_deviceKey);
        if (!isDecrypted) {
            corruptedProfiles.append(uuid);
            continue;
        }

        validProfiles.append(uuid);
        m_activeProfilesHash.insert(uuid, header);

        if (header.lastUsedDate > maxLastUsedDate) {
            maxLastUsedDate = header.lastUsedDate;
            latestUsedUuid = uuid;
            int nameLen = qstrnlen(header.username, 32);
            lastUsedName = QString::fromUtf8(header.username, nameLen);
            if (lastUsedName.isEmpty()) {
                lastUsedName = "0";
            }
            lastUsedPath = baseProfilesDir + uuid;
        }
    }

    if (validProfiles.isEmpty()) {
        emit authFailed();
        return;//ни один профиль не прошёл проверку целостности
    }

    criticalDataAddress = reinterpret_cast<void *>(&m_activeProfilesHash[latestUsedUuid]);
    emit profilesAnalysisCompleted(validProfiles, corruptedProfiles, lastUsedName, lastUsedPath, criticalDataAddress);
}

//расшифровывает буфер на месте по AES-256-GCM и сверяет 16-байтный тег целостности
bool CryptoVault::decryptHardwareGCM(uint8_t *cipherData, int dataSize, uint8_t *iv, uint8_t *tag, uint8_t *key)
{
    EVP_CIPHER_CTX *ctx = EVP_CIPHER_CTX_new();
    if (!ctx) {
        return false;
    }

    int outLen = 0;
    int finalLen = 0;

    if (EVP_DecryptInit_ex(ctx, EVP_aes_256_gcm(), nullptr, nullptr, nullptr) != 1 ||
        EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_SET_IVLEN, 12, nullptr) != 1 ||
        EVP_DecryptInit_ex(ctx, nullptr, nullptr, key, iv) != 1 ||
        EVP_DecryptUpdate(ctx, cipherData, &outLen, cipherData, dataSize) != 1 ||
        EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_SET_TAG, 16, tag) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return false;
    }

    //возвращает > 0 только если тег совпал и данные не подменялись
    bool success = (EVP_DecryptFinal_ex(ctx, cipherData + outLen, &finalLen) > 0);
    EVP_CIPHER_CTX_free(ctx);
    return success;
}

//достаёт 32-байтный мастер-ключ из хранилища ОС или генерирует новый при первом запуске
void CryptoVault::initializeDeviceKey()
{
#ifdef Q_OS_WIN
    LPCWSTR targetName = L"CryptoVault_DeviceKey";
    PCREDENTIALW credential = nullptr;

    if (CredReadW(targetName, CRED_TYPE_GENERIC, 0, &credential) && credential != nullptr) {
        std::memcpy(m_deviceKey, credential->CredentialBlob, 32);
        CredFree(credential);
    } else {
        RAND_bytes(m_deviceKey, 32);
        CREDENTIALW newCred = {0};
        newCred.Type = CRED_TYPE_GENERIC;
        newCred.TargetName = const_cast<LPWSTR>(targetName);
        newCred.CredentialBlobSize = 32;
        newCred.CredentialBlob = m_deviceKey;
        newCred.Persist = CRED_PERSIST_LOCAL_MACHINE;
        CredWriteW(&newCred, 0);
    }
#elif defined(Q_OS_MAC)
    CFStringRef accountName = CFSTR("CryptoVault_DeviceKey");
    CFStringRef serviceName = CFSTR("CryptoVaultMesh");
    CFTypeRef dataTypeRef = NULL;

    CFMutableDictionaryRef query = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CFDictionaryAddValue(query, kSecClass, kSecClassGenericPassword);
    CFDictionaryAddValue(query, kSecAttrAccount, accountName);
    CFDictionaryAddValue(query, kSecAttrService, serviceName);
    CFDictionaryAddValue(query, kSecReturnData, kCFBooleanTrue);

    OSStatus status = SecItemCopyMatching(query, &dataTypeRef);
    CFRelease(query);

    if (status == errSecSuccess && dataTypeRef != NULL) {
        CFDataRef keyData = (CFDataRef)dataTypeRef;
        if (CFDataGetLength(keyData) == 32) {
            std::memcpy(m_deviceKey, CFDataGetBytePtr(keyData), 32);
        }
        CFRelease(dataTypeRef);
    } else {
        RAND_bytes(m_deviceKey, 32);
        CFDataRef keyData = CFDataCreate(NULL, m_deviceKey, 32);
        CFMutableDictionaryRef addQuery = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
        CFDictionaryAddValue(addQuery, kSecClass, kSecClassGenericPassword);
        CFDictionaryAddValue(addQuery, kSecAttrAccount, accountName);
        CFDictionaryAddValue(addQuery, kSecAttrService, serviceName);
        CFDictionaryAddValue(addQuery, kSecValueData, keyData);
        SecItemAdd(addQuery, NULL);
        CFRelease(addQuery);
        CFRelease(keyData);
    }
#elif defined(Q_OS_LINUX)
    GError *error = nullptr;
    gchar *storedKey = secret_password_lookup_sync(
        SECRET_SCHEMA_COMPAT_NETWORK, nullptr, &error, "user", "CryptoVault_DeviceKey", nullptr);

    if (error != nullptr) {
        g_error_free(error);
        qFatal("Сбой чтения ключа через D-Bus (libsecret)");
    }

    if (storedKey != nullptr) {
        std::memcpy(m_deviceKey, storedKey, 32);
        secret_password_free(storedKey);
    } else {
        RAND_bytes(m_deviceKey, 32);
        secret_password_store_sync(
            SECRET_SCHEMA_COMPAT_NETWORK, SECRET_COLLECTION_DEFAULT, "CryptoVault Master Key",
            reinterpret_cast<const gchar *>(m_deviceKey), nullptr, &error, "user", "CryptoVault_DeviceKey", nullptr);
        if (error != nullptr) {
            g_error_free(error);
            qFatal("Сбой записи ключа через D-Bus (libsecret)");
        }
    }
#endif
}
//при уничтожении объекта принудительно затирает ключ и все заголовки профилей в ОЗУ
CryptoVault::~CryptoVault()
{
    OPENSSL_cleanse(m_deviceKey, sizeof(m_deviceKey));
    for (auto it = m_activeProfilesHash.begin(); it != m_activeProfilesHash.end(); ++it) {
        OPENSSL_cleanse(&(it.value()), sizeof(AccountPrimaryHeader));
    }
    m_activeProfilesHash.clear();
}
