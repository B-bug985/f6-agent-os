import QtQuick 2.12
import "Theme.js" as Theme

Item {
    id: root
    anchors.fill: parent
    z: 10

    property int currentPage: 0
    property string title: "对话"
    property bool hideMedia: false
    property bool showModel: true
    property bool showNewChat: false
    property bool showCapture: false
    property string clockText: "00:00"
    property int batteryLevel: -1
    property bool charging: false
    property bool wifiUp: false

    signal navigate(int page)
    signal newChatRequested()
    signal stockRequested()
    signal photoRequested()
    signal scanRequested()

    function readText(path) {
        try {
            var xhr = new XMLHttpRequest()
            xhr.open("GET", "file://" + path, false)
            xhr.send()
            if (xhr.status === 200 || xhr.status === 0)
                return String(xhr.responseText).trim()
        } catch (e) {}
        return ""
    }

    function refreshClock() {
        clockText = Qt.formatDateTime(new Date(), "HH:mm")
    }

    function refreshStatus() {
        var level = parseInt(readText("/sys/class/power_supply/battery/capacity"), 10)
        batteryLevel = isNaN(level) ? -1 : level
        var acOnline = readText("/sys/class/power_supply/ac/online") === "1"
        var usbOnline = readText("/sys/class/power_supply/usb/online") === "1"
        var cur = parseInt(readText("/sys/class/power_supply/battery/current_now"), 10)
        charging = acOnline || (usbOnline && !isNaN(cur) && cur > 250000)
        wifiUp = readText("/sys/class/net/wlan0/operstate") === "up"
    }

    Component.onCompleted: {
        refreshClock()
        refreshStatus()
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.visible
        onTriggered: root.refreshClock()
    }

    Timer {
        interval: 5000
        repeat: true
        running: root.visible
        onTriggered: root.refreshStatus()
    }

    // ----- compact left rail (64px) -----
    Rectangle {
        x: 0; y: 0; width: 64; height: 288
        color: Theme.rail
        Rectangle { x: 63; y: 0; width: 1; height: 288; color: Theme.border }

        AppIcon {
            x: 16; y: 5
            name: "claude-logo"; tone: "claude"; iconSize: 32
        }

        Text {
            x: 0; y: 39; width: 64; horizontalAlignment: Text.AlignHCenter
            text: "Claude"; color: Theme.textSecondary
            font.family: Theme.font; font.pixelSize: 8; font.bold: true
        }

        Rectangle {
            x: 8; y: 48; width: 48; height: 38; radius: 11
            color: root.currentPage === 0 ? Theme.accentSoft : "transparent"
            AppIcon { x: 15; y: 5; name: "message-square"; tone: root.currentPage === 0 ? "claudeDark" : "mutedWarm"; iconSize: 18 }
            Text { x: 0; y: 24; width: 48; horizontalAlignment: Text.AlignHCenter; text: "对话"; color: root.currentPage === 0 ? Theme.accentStrong : Theme.textMuted; font.family: Theme.font; font.pixelSize: 9 }
            MouseArea { anchors.fill: parent; onClicked: root.navigate(0) }
        }

        Rectangle {
            visible: !root.hideMedia
            x: 8; y: 88; width: 48; height: 38; radius: 11
            color: root.currentPage === 1 ? Theme.accentSoft : "transparent"
            AppIcon { x: 15; y: 5; name: "music"; tone: root.currentPage === 1 ? "claudeDark" : "mutedWarm"; iconSize: 18 }
            Text { x: 0; y: 24; width: 48; horizontalAlignment: Text.AlignHCenter; text: "音乐"; color: root.currentPage === 1 ? Theme.accentStrong : Theme.textMuted; font.family: Theme.font; font.pixelSize: 9 }
            MouseArea { anchors.fill: parent; onClicked: root.navigate(1) }
        }

        Rectangle {
            visible: !root.hideMedia
            x: 8; y: 128; width: 48; height: 38; radius: 11
            color: root.currentPage === 2 ? Theme.accentSoft : "transparent"
            AppIcon { x: 15; y: 5; name: "tv"; tone: root.currentPage === 2 ? "claudeDark" : "mutedWarm"; iconSize: 18 }
            Text { x: 0; y: 24; width: 48; horizontalAlignment: Text.AlignHCenter; text: "B站"; color: root.currentPage === 2 ? Theme.accentStrong : Theme.textMuted; font.family: Theme.font; font.pixelSize: 9 }
            MouseArea { anchors.fill: parent; onClicked: root.navigate(2) }
        }

        Rectangle {
            x: 8; y: 168; width: 48; height: 38; radius: 11
            color: root.currentPage === 3 ? Theme.accentSoft : "transparent"
            AppIcon { x: 15; y: 5; name: "wrench"; tone: root.currentPage === 3 ? "claudeDark" : "mutedWarm"; iconSize: 18 }
            Text { x: 0; y: 24; width: 48; horizontalAlignment: Text.AlignHCenter; text: "工具"; color: root.currentPage === 3 ? Theme.accentStrong : Theme.textMuted; font.family: Theme.font; font.pixelSize: 9 }
            MouseArea { anchors.fill: parent; onClicked: root.navigate(3) }
        }

        Rectangle { x: 16; y: 214; width: 32; height: 1; color: Theme.border }

        Rectangle {
            x: 8; y: 220; width: 48; height: 38; radius: 11; color: "transparent"
            AppIcon { x: 15; y: 5; name: "book-open"; tone: "mutedWarm"; iconSize: 18 }
            Text { x: 0; y: 24; width: 48; horizontalAlignment: Text.AlignHCenter; text: "词典"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 9 }
            MouseArea { anchors.fill: parent; onClicked: root.stockRequested() }
        }

        Rectangle { x: 18; y: 270; width: 5; height: 5; radius: 3; color: Theme.sage }
        Text { x: 28; y: 265; text: "在线"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 8 }
    }

    // ----- compact top bar (40px) -----
    Text {
        x: 84; y: 9; text: root.title; color: Theme.text
        font.family: Theme.font; font.pixelSize: 15; font.bold: true
    }

    Rectangle {
        visible: root.showModel
        x: 132; y: 8; width: 150; height: 24; radius: 12
        color: Theme.surface; border.width: 1; border.color: "#E5E0D5"
        Rectangle { x: 9; y: 9; width: 5; height: 5; radius: 3; color: Theme.sage }
        Text { x: 20; y: 5; text: "DeepSeek V4.1 Flash"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
    }

    Rectangle {
        visible: root.showCapture
        x: 292; y: 7; width: 70; height: 26; radius: 13
        color: Theme.surface; border.width: 1; border.color: "#E5E0D5"
        AppIcon { x: 9; y: 7; name: "camera"; tone: "amberDark"; iconSize: 12 }
        Text { x: 26; y: 5; text: "拍照"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
        MouseArea { anchors.fill: parent; onClicked: root.photoRequested() }
    }

    Rectangle {
        visible: root.showCapture
        x: 368; y: 7; width: 70; height: 26; radius: 13
        color: Theme.surface; border.width: 1; border.color: "#E5E0D5"
        AppIcon { x: 9; y: 7; name: "scan-line"; tone: "claudeDark"; iconSize: 12 }
        Text { x: 26; y: 5; text: "扫题"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
        MouseArea { anchors.fill: parent; onClicked: root.scanRequested() }
    }

    Rectangle {
        visible: root.showNewChat
        x: 692; y: 7; width: 78; height: 26; radius: 13
        color: Theme.surface; border.width: 1; border.color: "#E5E0D5"
        AppIcon { x: 9; y: 7; name: "plus"; tone: "claudeDark"; iconSize: 12 }
        Text { x: 26; y: 5; text: "新对话"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
        MouseArea { anchors.fill: parent; onClicked: root.newChatRequested() }
    }

    AppIcon { x: 792; y: 13; name: "wifi"; tone: "mutedWarm"; iconSize: 13 }
    AppIcon { x: 814; y: 12; name: "battery-full"; tone: "mutedWarm"; iconSize: 16 }
    Text {
        x: 834; y: 11
        text: root.batteryLevel < 0 ? "--%" : (root.batteryLevel + "%")
        color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10
    }
    Text { x: 900; y: 10; text: root.clockText; color: Theme.text; font.family: Theme.font; font.pixelSize: 11 }

    Rectangle { x: 64; y: 40; width: 896; height: 1; color: Theme.border }
}
