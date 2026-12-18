//проверяет папку профилей, валидирует путь бэкапа и читает флаги из расшифрованного заголовка
#include "SettingsManager.h"
#include <QFile>
#include <QDir>
#include <QFileInfo>
#include <QStandardPaths>
#include <QDebug>
#include <cstdint>

SettingsManager::SettingsManager(QObject *parent) : QObject(parent)
{
}

//ищет папки профилей и отправляет их в криптоядро, иначе кидает на экран первичной настройки
void SettingsManager::loadSettings()
{
    QDir profilesDir(QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + "/profiles");
    if (!profilesDir.exists()) {
        profilesDir.mkpath(".");
        emit fallbackRequested();
        return;//папки профилей ещё не было, идём на регистрацию
    }

    QStringList profiles = profilesDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    if (profiles.isEmpty()) {
        emit fallbackRequested();
        return;//профилей нет, идём на регистрацию
    }

    emit requestProfileAnalysis(profiles);
}

//принимает итог расшифровки от CryptoVault и читает флаги hasPin/isNode по фиксированным смещениям
void SettingsManager::onProfilesAnalysisCompleted(const QStringList &validProfiles, const QStringList &corruptedProfiles, const QString &lastUsedName, const QString &lastUsedPath, void *criticalDataAddress)
{
    m_criticalDataAddress = criticalDataAddress;

    if (validProfiles.isEmpty()) {
        if (!corruptedProfiles.isEmpty()) {
            emit recoveryRequested(corruptedProfiles);
            return;//живых профилей нет, но есть битые — нужен экран восстановления
        }
        emit fallbackRequested();
        return;
    }

    //смещения +157 (hasPin) и +158 (isNode) соответствуют #pragma pack(1) в AccountPrimaryHeader
    const uint8_t *baseAddr = reinterpret_cast<const uint8_t *>(m_criticalDataAddress);
    bool hasPin = *reinterpret_cast<const bool *>(baseAddr + 157);
    bool isNode = *reinterpret_cast<const bool *>(baseAddr + 158);

    emit authStateResolved(lastUsedName, lastUsedPath, validProfiles, corruptedProfiles, hasPin, isNode);
}

//проверяет путь для резервной копии на существование, абсолютность и права записи
void SettingsManager::verifyBackupPath(const QString &path)
{
    QDir dir(path);
    if (!dir.exists()) {
        emit backupPathInvalid("Директория не существует");
        return;
    }
    if (!dir.isAbsolute()) {
        emit backupPathInvalid("Путь должен быть абсолютным");
        return;
    }
    if (!QFileInfo(path).isWritable()) {
        emit backupPathInvalid("ОС отказала в праве на запись");
        return;
    }

    m_pendingBackupPath = path;
    emit backupPathValid();
}

//забивает буфер строки нулями перед освобождением памяти
void SettingsManager::secureWipeString(QString &str)
{
    if (!str.isEmpty()) {
        str.fill('\0');
        str.clear();
    }
}

void SettingsManager::initForProfile(const QString &profileUuid)
{
    Q_UNUSED(profileUuid);
}

SettingsManager::~SettingsManager()
{
    secureWipeString(m_pendingBackupPath);
}
