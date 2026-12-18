//точка входа: поднимает UI, выносит криптоядро в фоновый поток и связывает сигналы
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QThread>
#include <QMetaObject>
#include "SettingsManager.h"
#include "CryptoVault.h"

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QQmlApplicationEngine engine;
    SettingsManager *settingsManager = new SettingsManager(&app);
    CryptoVault *cryptoVault = new CryptoVault();
    QThread *ioThread = new QThread(nullptr);
    //выносим криптоядро в отдельный поток чтобы дисковые и крипто-операции не вешали UI
    cryptoVault->moveToThread(ioThread);
    //автоматически чистим криптоядро и сам поток после его остановки
    QObject::connect(ioThread, &QThread::finished, cryptoVault, &QObject::deleteLater);
    QObject::connect(ioThread, &QThread::finished, ioThread, &QObject::deleteLater);
    //межпоточная связка между менеджером настроек и криптоядром
    QObject::connect(settingsManager, &SettingsManager::requestProfileAnalysis, cryptoVault, &CryptoVault::analyzeProfiles);
    QObject::connect(cryptoVault, &CryptoVault::profilesAnalysisCompleted, settingsManager, &SettingsManager::onProfilesAnalysisCompleted);
    ioThread->start();
    engine.rootContext()->setContextProperty("settingsManager", settingsManager);
    //откладываем проверку профилей в очередь событий чтобы QML успел подписаться на сигналы
    QMetaObject::invokeMethod(settingsManager, "loadSettings", Qt::QueuedConnection);
    engine.loadFromModule("first", "Main");
    int exitCode = app.exec();
    //штатно останавливаем фоновый поток до выхода из процесса
    ioThread->quit();
    ioThread->wait();
    return exitCode;
}
