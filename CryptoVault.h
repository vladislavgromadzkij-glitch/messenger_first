//бинарный заголовок профиля и криптоядро для работы с ключом ОС и AES-256-GCM
#pragma once
#include <QObject>
#include <QStringList>
#include <QString>
#include <QVariantMap>
#include <QHash>
#include <cstdint>

//упаковка без выравнивания (288 байт): фиксирует смещения полей при чтении с диска
#pragma pack(push, 1)
struct AccountPrimaryHeader {
    int64_t lastUsedDate;
    int64_t nextCheckDate;
    int64_t nodeExpireDate;
    uint32_t decryptedDataSize;
    uint8_t pinHash[32];
    uint8_t passwordHash[32];
    uint8_t pinSalt[16];
    uint8_t privateKey[16];
    uint8_t publicKey[16];
    uint8_t passwordSalt[16];
    bool wasLastUsed;  
    bool hasPin;       
    bool isNode;       
    char email[64];
    char username[32];
    char phone[20];
    uint8_t trashedData[13];
};
#pragma pack(pop)

class CryptoVault : public QObject
{
    Q_OBJECT
public:
    explicit CryptoVault(QObject *parent = nullptr);
    ~CryptoVault() override;

public slots:
    void analyzeProfiles(const QStringList &profiles);

signals:
    void primaryDataDecrypted(const QString &userName, const QString &avatarPath, const QVariantMap &uiSettings, bool isNode);
    void chatDecryptionStarted();
    void authFailed();
    void profilesAnalysisCompleted(const QStringList &validProfiles, const QStringList &corruptedProfiles,
                                   const QString &lastUsedName, const QString &lastUsedPath,
                                   void *criticalDataAddress);

private:
    uint8_t m_deviceKey[32];
    QHash<QString, AccountPrimaryHeader> m_activeProfilesHash;

    void initializeDeviceKey();
    bool validateAndDecryptProfile(const QString &profileUuid);
    bool decryptHardwareGCM(uint8_t *cipherData, int dataSize, uint8_t *iv, uint8_t *tag, uint8_t *key);
};
