// MangaLofi — tema SDDM (Qt6). Hanya QtQuick + QtQuick.Controls, tanpa SddmComponents.
import QtQuick 2.15
import QtQuick.Controls 2.15

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#121118"

    readonly property color cBase: "#121118"
    readonly property color cCard: "#1a1724"
    readonly property color cElev: "#242031"
    readonly property color cLine: "#2d283e"
    readonly property color cAmber: "#e28743"
    readonly property color cLav: "#b39ddb"
    readonly property color cText: "#f3f0f7"
    readonly property color cMuted: "#9e9ba8"
    readonly property color cError: "#e4726f"
    readonly property string fontSans: "Plus Jakarta Sans"
    readonly property string fontMono: "JetBrains Mono"

    property var now: new Date()

    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: root.now = new Date()
    }

    Image {
        anchors.fill: parent
        source: config.background ? config.background : "background.png"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle { anchors.fill: parent; color: root.cBase; opacity: 0.30 }

    // ── Jam ──────────────────────────────────────────────────────────────────
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: parent.height * 0.12
        spacing: 6
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, "hh:mm")
            color: root.cText
            font.family: root.fontSans; font.pixelSize: 88; font.weight: Font.Bold
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(root.now, "dddd, d MMMM yyyy")
            color: root.cLav
            font.family: root.fontMono; font.pixelSize: 15; font.letterSpacing: 1
        }
    }

    // ── Kartu login ──────────────────────────────────────────────────────────
    Rectangle {
        id: card
        width: 400
        height: form.implicitHeight + 56
        anchors.centerIn: parent
        anchors.verticalCenterOffset: parent.height * 0.12
        radius: 24
        color: Qt.rgba(0.102, 0.090, 0.141, 0.86)
        border.color: root.cLine
        border.width: 1

        Column {
            id: form
            anchors.fill: parent
            anchors.margins: 28
            spacing: 14

            // Username
            Rectangle {
                width: parent.width; height: 46; radius: 16
                color: root.cCard
                border.width: userInput.activeFocus ? 2 : 1
                border.color: userInput.activeFocus ? root.cAmber : root.cLine
                TextInput {
                    id: userInput
                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    text: userModel.lastUser
                    color: root.cText
                    selectionColor: root.cAmber; selectedTextColor: root.cBase
                    font.family: root.fontSans; font.pixelSize: 15
                    KeyNavigation.tab: passInput
                    Keys.onReturnPressed: passInput.forceActiveFocus()
                }
            }

            // Password
            Rectangle {
                width: parent.width; height: 46; radius: 16
                color: root.cCard
                border.width: passInput.activeFocus ? 2 : 1
                border.color: passInput.activeFocus ? root.cAmber : root.cLine
                TextInput {
                    id: passInput
                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    color: root.cText
                    selectionColor: root.cAmber; selectedTextColor: root.cBase
                    font.family: root.fontSans; font.pixelSize: 15
                    KeyNavigation.tab: sessionBox
                    Keys.onReturnPressed: root.doLogin()
                    Keys.onEnterPressed: root.doLogin()
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: passInput.text.length === 0
                        text: "Password"
                        color: root.cMuted
                        font.family: root.fontSans; font.pixelSize: 15
                    }
                }
            }

            // Sesi
            ComboBox {
                id: sessionBox
                width: parent.width; height: 40
                model: sessionModel
                textRole: "name"
                currentIndex: sessionModel.lastIndex
                font.family: root.fontMono; font.pixelSize: 12

                background: Rectangle {
                    radius: 16; color: root.cElev
                    border.width: 1; border.color: sessionBox.activeFocus ? root.cAmber : root.cLine
                }
                contentItem: Text {
                    leftPadding: 16
                    text: sessionBox.displayText
                    color: root.cLav
                    font: sessionBox.font
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                indicator: Text {
                    x: sessionBox.width - width - 14
                    y: (sessionBox.height - height) / 2
                    text: "▾"; color: root.cMuted
                    font.pixelSize: 14
                }
                delegate: ItemDelegate {
                    width: sessionBox.width; height: 36
                    contentItem: Text {
                        text: model.name
                        color: highlighted ? root.cAmber : root.cText
                        font: sessionBox.font
                        verticalAlignment: Text.AlignVCenter
                        leftPadding: 8
                    }
                    background: Rectangle { color: highlighted ? root.cElev : "transparent"; radius: 10 }
                    highlighted: sessionBox.highlightedIndex === index
                }
                popup: Popup {
                    y: sessionBox.height + 4
                    width: sessionBox.width
                    padding: 4
                    contentItem: ListView {
                        clip: true
                        implicitHeight: contentHeight
                        model: sessionBox.popup.visible ? sessionBox.delegateModel : null
                        currentIndex: sessionBox.highlightedIndex
                    }
                    background: Rectangle { radius: 14; color: root.cCard; border.width: 1; border.color: root.cLine }
                }
            }

            // Tombol masuk
            Rectangle {
                id: loginBtn
                width: parent.width; height: 46; radius: 16
                color: loginArea.pressed ? "#c9742f" : (loginArea.containsMouse ? "#eb9552" : root.cAmber)
                Text {
                    anchors.centerIn: parent
                    text: "Login"
                    color: root.cBase
                    font.family: root.fontSans; font.pixelSize: 15; font.weight: Font.DemiBold
                }
                MouseArea {
                    id: loginArea
                    anchors.fill: parent; hoverEnabled: true
                    onClicked: root.doLogin()
                }
            }

            Text {
                id: errorText
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: ""
                color: root.cError
                font.family: root.fontMono; font.pixelSize: 11
                visible: text.length > 0
            }
        }
    }

    // ── Tombol daya ──────────────────────────────────────────────────────────
    Row {
        anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.margins: 28
        spacing: 12
        Rectangle {
            visible: sddm.canReboot
            width: 96; height: 34; radius: 17; color: rebootArea.containsMouse ? root.cElev : root.cCard
            border.width: 1; border.color: root.cLine
            Text { anchors.centerIn: parent; text: "Reboot"; color: root.cMuted
                   font.family: root.fontMono; font.pixelSize: 11 }
            MouseArea { id: rebootArea; anchors.fill: parent; hoverEnabled: true; onClicked: sddm.reboot() }
        }
        Rectangle {
            visible: sddm.canPowerOff
            width: 96; height: 34; radius: 17; color: offArea.containsMouse ? root.cElev : root.cCard
            border.width: 1; border.color: root.cLine
            Text { anchors.centerIn: parent; text: "Shutdown"; color: root.cMuted
                   font.family: root.fontMono; font.pixelSize: 11 }
            MouseArea { id: offArea; anchors.fill: parent; hoverEnabled: true; onClicked: sddm.powerOff() }
        }
    }

    // ── Kursor perangkat lunak ───────────────────────────────────────────────
    // Greeter Weston sering tidak menampilkan cursor theme sistem. Kursor sistem
    // disembunyikan dan diganti panah yang digambar sendiri (selalu terlihat).
    HoverHandler { id: hover; cursorShape: Qt.BlankCursor }
    Canvas {
        id: swCursor
        width: 24; height: 24
        x: hover.point.position.x - 2
        y: hover.point.position.y - 2
        visible: hover.hovered
        z: 1000
        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.beginPath()
            ctx.moveTo(2, 2); ctx.lineTo(2, 18); ctx.lineTo(6.5, 14)
            ctx.lineTo(10, 21); ctx.lineTo(13, 19.8); ctx.lineTo(9.6, 13)
            ctx.lineTo(15.5, 13); ctx.closePath()
            ctx.fillStyle = "#e28743"; ctx.fill()
            ctx.lineWidth = 1.5; ctx.strokeStyle = "#121118"; ctx.lineJoin = "round"; ctx.stroke()
        }
    }

    function doLogin() {
        errorText.text = ""
        sddm.login(userInput.text, passInput.text, sessionBox.currentIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            errorText.text = "Login gagal — periksa user / password"
            passInput.text = ""
            passInput.forceActiveFocus()
        }
    }

    Component.onCompleted: {
        if (userInput.text.length > 0) passInput.forceActiveFocus()
        else userInput.forceActiveFocus()
    }
}
