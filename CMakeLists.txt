# сборка C++ ядра, QML-модуля и линковка криптографии с системным хранилищем
cmake_minimum_required(VERSION 3.16)

project(first VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Quick Network)
find_package(OpenSSL REQUIRED)

qt_standard_project_setup(REQUIRES 6.8)

qt_add_executable(appfirst
    main.cpp
    CryptoVault.h
    CryptoVault.cpp
    SettingsManager.h
    SettingsManager.cpp
    ITransport.h
    P2pEngine.h
    P2pEngine.cpp
    MemoryMappedStorage.h
    MemoryMappedStorage.cpp
    ChatViewModel.h
    ChatViewModel.cpp
    ContactsModel.h
    ContactsModel.cpp
    CoreStructures.h
)

qt_add_qml_module(appfirst
    URI first
    VERSION 1.0
    QML_FILES
        Main.qml
    RESOURCES
        fonts/JetBrainsMono-Regular.ttf
        fonts/PTSans-Regular.ttf
        fonts/Roboto-Regular.ttf
)

set_target_properties(appfirst PROPERTIES
    MACOSX_BUNDLE_BUNDLE_VERSION ${PROJECT_VERSION}
    MACOSX_BUNDLE_SHORT_VERSION_STRING ${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
)

target_link_libraries(appfirst
    PRIVATE Qt6::Quick
    PRIVATE Qt6::Network
    PRIVATE OpenSSL::Crypto
    PRIVATE OpenSSL::SSL
)

# на Linux цепляем libsecret для доступа к системному хранилищу ключей через D-Bus
if(UNIX AND NOT APPLE)
    find_package(PkgConfig REQUIRED)
    pkg_check_modules(LIBSECRET REQUIRED IMPORTED_TARGET libsecret-1)
    target_link_libraries(appfirst PRIVATE PkgConfig::LIBSECRET)
endif()

include(GNUInstallDirs)
install(TARGETS appfirst
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
