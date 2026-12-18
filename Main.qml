//главное окно без системной рамки: выбор бэкапа, регистрация профиля и каркас P2P-чатов
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Window
import first

ApplicationWindow {
    id: root
    visible: true
    width: 1600
    height: 900
    flags: Qt.Window | Qt.FramelessWindowHint
    property bool isChecking: false
    property string errorMsg: ""

    //вшитые в бинарник пресеты темы (fallback без чтения JSON с диска)
    QtObject {
        id: coreVisual
        property string presetId: "theme_orbital_green"
        property color bgMain: "#0B0F19"
        property color bgHeader: "#111726"
        property color bgPanel: "#161D2B"
        property color messageOur: "#10B981"
        property color messageTheir: "#64748B"
        property color textMain: "#F8FAFC"
        property int baseRadius: 14
    }

    QtObject {
        id: coreTypography
        property string presetId: "builtin_inter_standard"
        property string fontFamilyMain: "Inter"
        property int fontSizeMain: 14
        property int fontSizeSmall: 12
        property bool isMainBold: false
        property bool isSecondaryBold: false
    }

    QtObject {
        id: advancedConfig
        property string presetId: "builtin_layout_pro"
        property bool isAdvancedMode: true
        property string chatListPosition: "left"
        property string chatInfoPosition: "right"
        property bool shadersEnabled: false
        property string activeShaderPath: ""
    }

    //кастомная шапка окна с перетаскиванием и кнопками управления окном
    Rectangle {
        id: customHeader
        width: parent.width
        height: 32
        color: coreVisual.bgHeader
        z: 10

        Rectangle {
            width: parent.width
            height: 1
            anchors.bottom: parent.bottom
            color: "#1E293B"
        }

        DragHandler {
            onActiveChanged: if (active) root.startSystemMove()
        }

        Row {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom

            Rectangle {
                width: 46; height: parent.height
                color: minMouse.containsMouse ? "#2634D399" : "transparent"

                Text {
                    text: "—"
                    color: minMouse.containsMouse ? "#34D399" : coreVisual.messageTheir
                    anchors.centerIn: parent
                    font.pixelSize: 14
                }

                MouseArea {
                    id: minMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.showMinimized()
                }
            }

            Rectangle {
                width: 46; height: parent.height
                color: maxMouse.containsMouse ? "#26FBBF24" : "transparent"

                Text {
                    text: root.visibility === Window.Maximized ? "❐" : "☐"
                    color: maxMouse.containsMouse ? "#FBBF24" : coreVisual.messageTheir
                    anchors.centerIn: parent
                    font.pixelSize: 16
                }

                MouseArea {
                    id: maxMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.visibility === Window.Maximized ? root.showNormal() : root.showMaximized()
                }
            }

            Rectangle {
                width: 46; height: parent.height
                color: closeMouse.containsMouse ? "#26FB7185" : "transparent"

                Text {
                    text: "✕"
                    color: closeMouse.containsMouse ? "#FB7185" : coreVisual.messageTheir
                    anchors.centerIn: parent
                    font.pixelSize: 14
                }

                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.close()
                }
            }
        }
    }

    StackView {
        id: windowStack
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            color: coreVisual.bgMain
            z: -1
        }
    }

    //экран 1: выбор директории для резервного контейнера ключа
    Component {
        id: backupPathScreen
        Rectangle {
            anchors.fill: parent
            color: "transparent"

            FolderDialog {
                id: backupFolderDialog
                title: "Choose a folder for your backup file"
                onAccepted: {
                    var rawPath = selectedFolder.toString()
                    //убираем префикс file:// с учётом формата путей Windows и Linux
                    rawPath = Qt.platform.os === "windows"
                        ? rawPath.replace("file:///", "")
                        : rawPath.replace("file://", "")
                    pathField.text = rawPath
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 25
                width: 600

                Text {
                    text: "Шаг 1: Изоляция резервного ключа"
                    color: coreVisual.messageOur
                    font.family: coreTypography.fontFamilyMain
                    font.pixelSize: 24
                    font.bold: true
                    Layout.alignment: Qt.AlignHCenter
                }

                Text {
                    text: "Укажите абсолютный путь к директории. Этот путь нельзя будет изменить."
                    color: coreVisual.messageTheir
                    font.family: coreTypography.fontFamilyMain
                    font.pixelSize: 14
                    Layout.alignment: Qt.AlignHCenter
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    TextField {
                        id: pathField
                        Layout.fillWidth: true
                        placeholderText: "/home/user/secure_drive"
                        color: coreVisual.textMain

                        background: Rectangle {
                            color: coreVisual.bgPanel
                            radius: coreVisual.baseRadius
                            Rectangle { width: coreVisual.baseRadius; height: parent.height; anchors.right: parent.right; color: parent.color }
                        }
                    }

                    Button {
                        text: "Обзор ОС"
                        Layout.preferredWidth: 120
                        Layout.fillHeight: true
                        onClicked: backupFolderDialog.open()

                        contentItem: Text {
                            text: parent.text
                            color: coreVisual.bgMain
                            font.bold: true
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }

                        background: Rectangle {
                            radius: coreVisual.baseRadius
                            Rectangle { width: coreVisual.baseRadius; height: parent.height; anchors.left: parent.left; color: parent.color }
                            color: parent.enabled ? coreVisual.messageOur : coreVisual.messageTheir
                        }
                    }
                }

                Button {
                    text: "Проверить директорию"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    Layout.topMargin: 15
                    enabled: !root.isChecking && pathField.text !== ""

                    onClicked: {
                        root.isChecking = true
                        root.errorMsg = ""
                        settingsManager.verifyBackupPath(pathField.text)
                    }

                    contentItem: Text {
                        text: parent.text
                        color: coreVisual.bgMain
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    background: Rectangle {
                        color: parent.enabled ? coreVisual.messageOur : coreVisual.messageTheir
                        radius: coreVisual.baseRadius
                    }
                }

                //временный обход регистрации для отладки окна чатов
                Button {
                    text: "Пропустить (Перейти сразу в чаты)"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    onClicked: windowStack.push(mainChatScreen)

                    contentItem: Text {
                        text: parent.text
                        color: coreVisual.textMain
                        font.family: coreTypography.fontFamilyMain
                        font.pixelSize: 13
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    background: Rectangle {
                        color: coreVisual.bgPanel
                        radius: coreVisual.baseRadius
                        border.color: coreVisual.messageTheir
                        border.width: 1
                    }
                }

                Text {
                    text: root.errorMsg
                    color: "#EF4444"
                    font.family: coreTypography.fontFamilyMain
                    font.pixelSize: 14
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.errorMsg !== ""
                }
            }
        }
    }

    //экран 2: форма создания локального профиля и статуса P2P-ноды
    Component {
        id: registrationFormScreen
        Rectangle {
            anchors.fill: parent
            color: "transparent"

            ScrollView {
                id: regScrollView
                anchors.fill: parent
                contentWidth: availableWidth
                clip: true

                Item {
                    width: regScrollView.availableWidth
                    implicitHeight: formLayout.implicitHeight + 80

                    ColumnLayout {
                        id: formLayout
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(Math.max(root.width * 0.38, 420), 650)
                        spacing: 18

                        Item { implicitHeight: 40 }

                        Text {
                            text: "Введите данные для регистрации"
                            color: coreVisual.messageOur
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 22
                            font.bold: true
                            Layout.alignment: Qt.AlignHCenter
                        }

                        Text {
                            text: "Учетные данные будут зашифрованы локальным мастер-ключом ОС"
                            color: coreVisual.messageTheir
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 13
                            Layout.alignment: Qt.AlignHCenter
                        }

                        Text {
                            text: "Имя пользователя (Username) *"
                            color: coreVisual.messageOur
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 12
                            font.bold: true
                        }

                        //лимит 31 символ оставляет 1 байт под '\0' в char username[32]
                        TextField {
                            id: usernameField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            placeholderText: "Ваш юзернейм здесь"
                            placeholderTextColor: coreVisual.messageTheir
                            color: coreVisual.textMain
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 14
                            maximumLength: 31

                            validator: RegularExpressionValidator {
                                regularExpression: /^[a-zA-Z0-9_]{3,31}$/
                            }

                            background: Rectangle {
                                color: coreVisual.bgPanel
                                radius: coreVisual.baseRadius
                                border.color: usernameField.activeFocus ? coreVisual.messageOur : "transparent"
                                border.width: 1
                            }
                        }

                        Text {
                            text: "Мастер-пароль *"
                            color: coreVisual.messageOur
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 12
                            font.bold: true
                            Layout.topMargin: 4
                        }

                        TextField {
                            id: passwordField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            placeholderText: "Минимум 8 символов"
                            placeholderTextColor: coreVisual.messageTheir
                            color: coreVisual.textMain
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 14
                            echoMode: TextInput.Password
                            passwordCharacter: "•"

                            background: Rectangle {
                                color: coreVisual.bgPanel
                                radius: coreVisual.baseRadius
                                border.color: passwordField.activeFocus ? coreVisual.messageOur : "transparent"
                                border.width: 1
                            }
                        }

                        Text {
                            text: "Подтверждение пароля *"
                            color: coreVisual.messageOur
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 12
                            font.bold: true
                            Layout.topMargin: 4
                        }

                        TextField {
                            id: confirmPasswordField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            placeholderText: "Повторите мастер-пароль"
                            placeholderTextColor: coreVisual.messageTheir
                            color: coreVisual.textMain
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 14
                            echoMode: TextInput.Password
                            passwordCharacter: "•"

                            background: Rectangle {
                                color: coreVisual.bgPanel
                                radius: coreVisual.baseRadius
                                border.color: {
                                    if (!confirmPasswordField.activeFocus) return "transparent"
                                    return (confirmPasswordField.text === passwordField.text && passwordField.text.length >= 8)
                                        ? coreVisual.messageOur
                                        : "#EF4444"
                                }
                                border.width: 1
                            }
                        }

                        Text {
                            text: "Пароли не совпадают или длина меньше 8 символов"
                            color: "#EF4444"
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 11
                            visible: confirmPasswordField.text !== "" &&
                                     (confirmPasswordField.text !== passwordField.text || passwordField.text.length < 8)
                        }

                        Text {
                            text: "Электронная почта (Email) *"
                            color: coreVisual.messageOur
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 12
                            font.bold: true
                            Layout.topMargin: 4
                        }

                        //лимит 63 символа под char email[64]
                        TextField {
                            id: emailField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            placeholderText: "user@domain.org"
                            placeholderTextColor: coreVisual.messageTheir
                            color: coreVisual.textMain
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 14
                            maximumLength: 63

                            validator: RegularExpressionValidator {
                                regularExpression: /^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,63}$/
                            }

                            background: Rectangle {
                                color: coreVisual.bgPanel
                                radius: coreVisual.baseRadius
                                border.color: {
                                    if (!emailField.activeFocus) return "transparent"
                                    return emailField.acceptableInput ? coreVisual.messageOur : "#EF4444"
                                }
                                border.width: 1
                            }
                        }

                        Text {
                            text: "Номер телефона (По желанию)"
                            color: coreVisual.messageTheir
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 12
                            font.bold: true
                            Layout.topMargin: 4
                        }

                        //лимит 19 символов под char phone[20]
                        TextField {
                            id: phoneField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            placeholderText: "+79001234567 (необязательно)"
                            placeholderTextColor: coreVisual.messageTheir
                            color: coreVisual.textMain
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 14
                            maximumLength: 19

                            validator: RegularExpressionValidator {
                                regularExpression: /^\+?[0-9]{7,19}$/
                            }

                            background: Rectangle {
                                color: coreVisual.bgPanel
                                radius: coreVisual.baseRadius
                                border.color: {
                                    if (!phoneField.activeFocus || phoneField.text === "") return "transparent"
                                    return phoneField.acceptableInput ? coreVisual.messageOur : "#EF4444"
                                }
                                border.width: 1
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 8
                            implicitHeight: nodeCardLayout.implicitHeight + 24
                            color: coreVisual.bgPanel
                            radius: coreVisual.baseRadius
                            border.color: nodeSwitch.checked ? coreVisual.messageOur : "transparent"
                            border.width: 1

                            ColumnLayout {
                                id: nodeCardLayout
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        text: "Стать опорной Нодой сети (P2P Relay)"
                                        color: coreVisual.textMain
                                        font.family: coreTypography.fontFamilyMain
                                        font.pixelSize: 14
                                        font.bold: true
                                        Layout.fillWidth: true
                                    }

                                    Switch {
                                        id: nodeSwitch
                                        checked: false
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                    color: coreVisual.messageTheir
                                    font.family: coreTypography.fontFamilyMain
                                    font.pixelSize: 12
                                    text: "Условия: выделение до 512 МБ диска под зашифрованный транзитный буфер Kademlia DHT и фоновая маршрутизация пакетов (нагрузка на CPU ~0.0% через epoll/IOCP).\n" +
                                          "Польза: ваш узел получает высокий рейтинг в Web of Trust, приоритетный канал передачи файлов и освобождается от вычисления SHA-256 Proof-of-Work (нулевая задержка при отправке сообщений)."
                                }
                            }
                        }

                        Button {
                            id: registerButton
                            text: root.isChecking ? "Генерация ключей и шифрование..." : "Создать профиль"
                            Layout.fillWidth: true
                            Layout.preferredHeight: 52
                            Layout.topMargin: 12

                            enabled: !root.isChecking &&
                                     usernameField.acceptableInput &&
                                     emailField.acceptableInput &&
                                     passwordField.text.length >= 8 &&
                                     passwordField.text === confirmPasswordField.text &&
                                     (phoneField.text === "" || phoneField.acceptableInput)

                            onClicked: windowStack.push(mainChatScreen)

                            contentItem: Text {
                                text: parent.text
                                color: coreVisual.bgMain
                                font.family: coreTypography.fontFamilyMain
                                font.pixelSize: 15
                                font.bold: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }

                            background: Rectangle {
                                color: parent.enabled ? coreVisual.messageOur : coreVisual.messageTheir
                                radius: coreVisual.baseRadius
                            }
                        }
                    }
                }
            }
        }
    }

    //экран 3: рабочее пространство P2P-мессенджера (заготовка под ContactsModel и ChatViewModel)
    Component {
        id: mainChatScreen
        Rectangle {
            id: chatScreenRoot
            anchors.fill: parent
            color: "transparent"

            property int currentChatIndex: -1

            ListModel {
                id: chatsModel
            }

            RowLayout {
                anchors.fill: parent
                anchors.topMargin: 32 //отступ под высоту customHeader
                spacing: 1

                //левая панель: список P2P-контактов
                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: Math.min(Math.max(root.width * 0.26, 260), 380)
                    color: coreVisual.bgPanel

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            color: "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14

                                Text {
                                    text: "Чаты"
                                    color: coreVisual.textMain
                                    font.family: coreTypography.fontFamilyMain
                                    font.pixelSize: 16
                                    font.bold: true
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: coreVisual.bgMain
                        }

                        ListView {
                            id: chatsListView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: chatsModel

                            delegate: Rectangle {
                                width: chatsListView.width
                                height: 64
                                color: chatScreenRoot.currentChatIndex === index ? "#1A10B981" : "transparent"

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 4

                                    Text {
                                        text: model.peerName
                                        color: coreVisual.textMain
                                        font.family: coreTypography.fontFamilyMain
                                        font.pixelSize: 14
                                        font.bold: true
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: model.lastMessage
                                        color: coreVisual.messageTheir
                                        font.family: coreTypography.fontFamilyMain
                                        font.pixelSize: 11
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: chatScreenRoot.currentChatIndex = index
                                }
                            }
                        }
                    }
                }

                //правая панель: активная переписка
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: coreVisual.bgMain

                    Text {
                        anchors.centerIn: parent
                        visible: chatScreenRoot.currentChatIndex < 0
                        text: "Выберите контакт или отсканируйте QR-код узла"
                        color: coreVisual.messageTheir
                        font.family: coreTypography.fontFamilyMain
                        font.pixelSize: 15
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12
                        visible: chatScreenRoot.currentChatIndex >= 0

                        Text {
                            text: chatScreenRoot.currentChatIndex >= 0 && chatsModel.count > chatScreenRoot.currentChatIndex
                                ? chatsModel.get(chatScreenRoot.currentChatIndex).peerName
                                : ""
                            color: coreVisual.messageOur
                            font.family: coreTypography.fontFamilyMain
                            font.pixelSize: 16
                            font.bold: true
                        }

                        ScrollView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true

                            TextArea {
                                id: chatHistoryArea
                                readOnly: true
                                wrapMode: TextArea.Wrap
                                color: coreVisual.textMain
                                font.family: coreTypography.fontFamilyMain
                                font.pixelSize: 14
                                background: Rectangle {
                                    color: coreVisual.bgPanel
                                    radius: coreVisual.baseRadius
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            TextField {
                                id: messageInputField
                                Layout.fillWidth: true
                                Layout.preferredHeight: 46
                                placeholderText: "Сообщение..."
                                placeholderTextColor: coreVisual.messageTheir
                                color: coreVisual.textMain
                                font.family: coreTypography.fontFamilyMain
                                font.pixelSize: 14

                                background: Rectangle {
                                    color: coreVisual.bgPanel
                                    radius: coreVisual.baseRadius
                                    border.color: messageInputField.activeFocus ? coreVisual.messageOur : "transparent"
                                    border.width: 1
                                }
                            }

                            Button {
                                text: "Отправить"
                                Layout.preferredWidth: 120
                                Layout.preferredHeight: 46
                                enabled: messageInputField.text.trim() !== ""

                                contentItem: Text {
                                    text: parent.text
                                    color: coreVisual.bgMain
                                    font.family: coreTypography.fontFamilyMain
                                    font.pixelSize: 14
                                    font.bold: true
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }

                                background: Rectangle {
                                    color: parent.enabled ? coreVisual.messageOur : coreVisual.messageTheir
                                    radius: coreVisual.baseRadius
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    //маршрутизация экранов по сигналам от C++ бэкенда
    Connections {
        target: settingsManager

        function onAuthStateResolved(username, profilePath, validProfiles, corruptedProfiles, hasPin, isNode) {
            if (hasPin) {
                //экран ввода PIN
            } else {
                //прямой вход в профиль
            }
        }

        function onFallbackRequested() {
            windowStack.push(backupPathScreen)
        }

        function onRecoveryRequested(corruptedProfiles) {
            //экран восстановления из резервного контейнера
        }

        function onBackupPathValid() {
            root.isChecking = false
            windowStack.push(registrationFormScreen)
        }

        function onBackupPathInvalid(reason) {
            root.isChecking = false
            root.errorMsg = reason
        }
    }
}
