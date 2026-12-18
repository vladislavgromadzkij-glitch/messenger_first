//мост между QML и C++: проверка директорий, маршрутизация профилей и затирание строк
#pragma once
#include <QObject>
#include <QVariantMap>
#include <QString>
#include <QStringList>

class SettingsManager : public QObject
{
    Q_OBJECT
public:
    explicit SettingsManager(QObject *parent = nullptr);
    ~SettingsManager() override;

    Q_INVOKABLE void verifyBackupPath(const QString &path);

public slots:
    void onProfilesAnalysisCompleted(const QStringList &validProfiles, const QStringList &corruptedProfiles, const QString &lastUsedName, const QString &lastUsedPath, void *criticalDataAddress);
    void initForProfile(const QString &profileUuid);
    void loadSettings();
signals:
    void backupPathValid();
    void backupPathInvalid(const QString &reason);
    void fallbackRequested();
    void recoveryRequested(const QStringList &corruptedProfiles);
    void requestProfileAnalysis(const QStringList &profiles);
    void authStateResolved(const QString &username, const QString &profilePath, const QStringList &validProfiles, const QStringList &corruptedProfiles, bool hasPin, bool isNode);

private:
    QString m_pendingBackupPath;
    QString m_configFilePath;
    QString m_settingsDir;
    void *m_criticalDataAddress = nullptr;

    void secureWipeString(QString &str);
};
