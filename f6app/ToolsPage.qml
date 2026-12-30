import QtQuick 2.12
import "Theme.js" as Theme

Item {
    id: pageRoot
    width: 960
    height: 288

    property bool hideMedia: false
    property string bgSpec: "color:#F7F6F1"
    property var interactionCallback: null
    property string batteryText: "--%"
    property string wifiText: "WiFi --"
    property string uptimeText: "--"
    property bool charging: false
    property int batteryLevel: -1

    signal navigateRequested(int page)
    signal stockRequested()
    signal hideMediaToggled(bool hidden)
    signal backgroundChanged(string spec)

    property bool aboutOpen: false
    property bool screenOpen: false
    property bool backgroundOpen: false
    property bool galleryOpen: false
    property int galleryPage: 0
    property var wallpaperImages: []
    property var galleryVisible: []
    property string backgroundStatus: ""
    property bool rebootArmed: false
    property string rebootText: "重启设备"
    property string hideStatus: ""
    property int screenIndex: 0
    property var screenColors: ["#D97757", "#6B8F71", "#B7791F", "#2F6BFF", "#8B6F4E", "#1F1E1D"]
    property string touchInfo: "点击屏幕任意位置"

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

    function refreshInfo() {
        var lv = parseInt(readText("/sys/class/power_supply/battery/capacity"), 10)
        batteryLevel = isNaN(lv) ? -1 : lv
        // battery/status on this device stays "Charging" even when unplugged.
        // Treat mains as charging; USB counts only when current draw is substantial
        // (a PC data cable's ~150mA trickle is not shown as "charging").
        var acOnline = readText("/sys/class/power_supply/ac/online") === "1"
        var usbOnline = readText("/sys/class/power_supply/usb/online") === "1"
        var cur = parseInt(readText("/sys/class/power_supply/battery/current_now"), 10)
        charging = acOnline || (usbOnline && !isNaN(cur) && cur > 250000)
        batteryText = batteryLevel < 0 ? "--%" : (batteryLevel + "%")
        wifiText = readText("/sys/class/net/wlan0/operstate") === "up" ? "WiFi 已连接" : "WiFi 未连接"
        var up = parseFloat(readText("/proc/uptime").split(" ")[0])
        if (!isNaN(up)) {
            var d = Math.floor(up / 86400)
            var h = Math.floor((up % 86400) / 3600)
            var m = Math.floor((up % 3600) / 60)
            uptimeText = (d > 0 ? d + "天 " : "") + h + "小时" + m + "分"
        }
    }

    function notifyInteraction() {
        if (interactionCallback) interactionCallback()
    }

    function openAbout() {
        aboutOpen = true
        screenOpen = false
        backgroundOpen = false
        galleryOpen = false
        rebootArmed = false
        rebootText = "重启设备"
        hideStatus = ""
        refreshInfo()
        notifyInteraction()
    }

    function closeAbout() {
        aboutOpen = false
        rebootArmed = false
        rebootText = "重启设备"
        notifyInteraction()
    }

    function toggleHide() {
        var next = !pageRoot.hideMedia
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/launcher/hide_media?value=" + (next ? "1" : "0"), true)
        xhr.timeout = 5000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                pageRoot.hideMedia = next
                pageRoot.hideMediaToggled(next)
                pageRoot.hideStatus = next ? "已隐藏：左栏只保留对话/工具/词典" : "已恢复：左栏重新显示音乐和 B 站"
            } else {
                pageRoot.hideStatus = "保存失败，请重试"
            }
        }
        xhr.onerror = function() { pageRoot.hideStatus = "网络错误，无法保存设置" }
        xhr.ontimeout = function() { pageRoot.hideStatus = "保存超时，请重试" }
        xhr.send()
        notifyInteraction()
    }

    function openBackground() {
        aboutOpen = false
        screenOpen = false
        backgroundOpen = true
        galleryOpen = false
        backgroundStatus = ""
        refreshWallpapers()
        notifyInteraction()
    }

    function closeBackground() {
        backgroundOpen = false
        galleryOpen = false
        notifyInteraction()
    }

    function galleryPageCount() {
        return Math.max(1, Math.ceil(pageRoot.wallpaperImages.length / 6))
    }

    function updateGalleryPage() {
        var pages = pageRoot.galleryPageCount()
        if (pageRoot.galleryPage < 0) pageRoot.galleryPage = 0
        if (pageRoot.galleryPage >= pages) pageRoot.galleryPage = pages - 1
        var start = pageRoot.galleryPage * 6
        pageRoot.galleryVisible = pageRoot.wallpaperImages.slice(start, start + 6)
    }

    function galleryPrev() {
        if (pageRoot.galleryPage > 0) {
            pageRoot.galleryPage -= 1
            pageRoot.updateGalleryPage()
            notifyInteraction()
        }
    }

    function galleryNext() {
        if (pageRoot.galleryPage < pageRoot.galleryPageCount() - 1) {
            pageRoot.galleryPage += 1
            pageRoot.updateGalleryPage()
            notifyInteraction()
        }
    }

    function openGallery() {
        backgroundOpen = true
        galleryOpen = true
        galleryPage = 0
        backgroundStatus = ""
        updateGalleryPage()
        refreshWallpapers()
        notifyInteraction()
    }

    function closeGallery() {
        galleryOpen = false
        notifyInteraction()
    }

    function refreshWallpapers() {
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/launcher/wallpapers", true)
        xhr.timeout = 10000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok)
                pageRoot.wallpaperImages = j.images || []
            else
                pageRoot.wallpaperImages = []
            pageRoot.updateGalleryPage()
        }
        xhr.onerror = function() { pageRoot.wallpaperImages = []; pageRoot.updateGalleryPage() }
        xhr.ontimeout = function() { pageRoot.wallpaperImages = []; pageRoot.updateGalleryPage() }
        xhr.send()
    }

    function applyBackground(spec) {
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/launcher/background?value=" + encodeURIComponent(spec), true)
        xhr.timeout = 10000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                pageRoot.backgroundStatus = ""
                pageRoot.backgroundChanged(spec)
            } else {
                pageRoot.backgroundStatus = "保存失败，请重试"
            }
        }
        xhr.onerror = function() { pageRoot.backgroundStatus = "网络错误，无法保存背景" }
        xhr.ontimeout = function() { pageRoot.backgroundStatus = "保存超时，请重试" }
        xhr.send()
        notifyInteraction()
    }

    function startScreenTest() {
        aboutOpen = false
        backgroundOpen = false
        galleryOpen = false
        screenOpen = true
        screenIndex = 0
        touchInfo = "点击屏幕任意位置"
        notifyInteraction()
    }

    function closeScreenTest() {
        screenOpen = false
        notifyInteraction()
    }

    Component.onCompleted: {
        refreshInfo()
    }

    onVisibleChanged: {
        if (visible) refreshInfo()
        else {
            aboutOpen = false
            screenOpen = false
            backgroundOpen = false
            galleryOpen = false
        }
    }

    Chrome {
        currentPage: 3
        title: "工具箱"
        hideMedia: pageRoot.hideMedia
        showModel: false
        showNewChat: false
        onNavigate: function(page) { pageRoot.navigateRequested(page) }
        onStockRequested: pageRoot.stockRequested()
    }

    // three clean cards: about / screen / background
    Rectangle {
        x: 84; y: 100; width: 264; height: 92; radius: 15; color: Theme.surface; border.width: 1; border.color: Theme.border
        Rectangle { x: 16; y: 16; width: 32; height: 32; radius: 10; color: Theme.accent; AppIcon { anchors.centerIn: parent; name: "claude-logo"; tone: "white"; iconSize: 18 } }
        Text { x: 60; y: 18; text: "关于设备"; color: Theme.text; font.family: Theme.font; font.pixelSize: 14; font.bold: true }
        Text { x: 60; y: 41; text: "系统信息与重启"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
        AppIcon { x: 232; y: 38; name: "chevron-right"; tone: "mutedWarm"; iconSize: 16 }
        MouseArea { anchors.fill: parent; onClicked: pageRoot.openAbout() }
    }

    Rectangle {
        x: 364; y: 100; width: 264; height: 92; radius: 15; color: Theme.surface; border.width: 1; border.color: Theme.border
        Rectangle { x: 16; y: 16; width: 32; height: 32; radius: 10; color: "#EEF5EF"; AppIcon { anchors.centerIn: parent; name: "image"; tone: "sageDark"; iconSize: 17 } }
        Text { x: 60; y: 18; text: "屏幕与触摸"; color: Theme.text; font.family: Theme.font; font.pixelSize: 14; font.bold: true }
        Text { x: 60; y: 41; text: "显示与触点测试"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
        AppIcon { x: 232; y: 38; name: "chevron-right"; tone: "mutedWarm"; iconSize: 16 }
        MouseArea { anchors.fill: parent; onClicked: pageRoot.startScreenTest() }
    }

    Rectangle {
        x: 644; y: 100; width: 264; height: 92; radius: 15; color: Theme.surface; border.width: 1; border.color: Theme.border
        Rectangle { x: 16; y: 16; width: 32; height: 32; radius: 10; color: "#FBF1E2"; AppIcon { anchors.centerIn: parent; name: "image"; tone: "amberDark"; iconSize: 17 } }
        Text { x: 60; y: 18; text: "背景与壁纸"; color: Theme.text; font.family: Theme.font; font.pixelSize: 14; font.bold: true }
        Text { x: 60; y: 41; text: pageRoot.bgSpec.indexOf("image:") === 0 ? "当前：图片壁纸" : "当前：纯色背景"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
        AppIcon { x: 232; y: 38; name: "chevron-right"; tone: "mutedWarm"; iconSize: 16 }
        MouseArea { anchors.fill: parent; onClicked: pageRoot.openBackground() }
    }

    // ---------------- about overlay ----------------
    Rectangle {
        visible: pageRoot.aboutOpen
        anchors.fill: parent
        z: 400
        color: Theme.bg
        MouseArea { anchors.fill: parent }

        Text { x: 84; y: 14; text: "关于设备"; color: Theme.text; font.family: Theme.font; font.pixelSize: 18; font.bold: true }
        AppButton { x: 820; y: 12; width: 110; height: 32; radius: 12; text: "关闭"; textPixelSize: 12; baseColor: Theme.surface; pressedColor: Theme.accentSoft; textColor: Theme.textSecondary; onClicked: pageRoot.closeAbout() }

        Rectangle {
            x: 84; y: 52; width: 460; height: 218; radius: 13; color: Theme.surface; border.width: 1; border.color: Theme.border
            Text { x: 18; y: 14; text: "步步高词典笔 F6"; color: Theme.text; font.family: Theme.font; font.pixelSize: 18; font.bold: true }
            Text { x: 18; y: 42; text: "型号 D22NK130 · Buildroot Linux · RK3326S"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 11 }
            Text { x: 18; y: 62; text: "内核 4.4.189 aarch64 · Qt 5.12.2 · Agent OS 1.0"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 11 }
            Rectangle { x: 18; y: 82; width: 424; height: 1; color: Theme.border }
            Text { x: 18; y: 94; text: "电池"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10 }
            Text { x: 74; y: 93; text: pageRoot.batteryText + " · " + (pageRoot.charging ? "充电中" : "使用中"); color: Theme.text; font.family: Theme.font; font.pixelSize: 12 }
            Text { x: 18; y: 118; text: "网络"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10 }
            Text { x: 74; y: 117; text: pageRoot.wifiText; color: Theme.text; font.family: Theme.font; font.pixelSize: 12 }
            Text { x: 18; y: 142; text: "运行"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10 }
            Text { x: 74; y: 141; text: pageRoot.uptimeText; color: Theme.text; font.family: Theme.font; font.pixelSize: 12 }
            Text { x: 18; y: 172; text: "恢复原厂启动：删除 /userdata/app/scanpen"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10 }
            Text { x: 18; y: 192; width: 424; text: "API Key 和登录 Cookie 只保存在设备上。"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10 }
        }

        AppButton {
            x: 568; y: 64; width: 232; height: 44; radius: 13
            text: pageRoot.rebootText; textPixelSize: 14
            baseColor: Theme.danger; pressedColor: "#7F1D1D"; textColor: "#FFFFFF"; borderWidth: 0
            onClicked: {
                if (pageRoot.rebootArmed) Qt.exit(62)
                else {
                    pageRoot.rebootArmed = true
                    pageRoot.rebootText = "再点一次确认重启"
                    rebootTimer.restart()
                }
            }
        }
        Text { x: 568; y: 112; width: 232; text: "重启后返回启动器"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10; horizontalAlignment: Text.AlignHCenter }

        AppButton {
            x: 568; y: 136; width: 232; height: 40; radius: 13
            text: pageRoot.hideMedia ? "恢复显示音乐和 B 站" : "隐藏音乐和 B 站"
            textPixelSize: 12
            baseColor: pageRoot.hideMedia ? "#EEF5EF" : Theme.surface
            pressedColor: Theme.accentSoft
            textColor: pageRoot.hideMedia ? Theme.sage : Theme.textSecondary
            borderWidth: 1; borderColor: pageRoot.hideMedia ? "#CDE0D2" : Theme.border
            onClicked: pageRoot.toggleHide()
        }
        Text {
            x: 568; y: 184; width: 232; height: 34
            text: pageRoot.hideStatus.length > 0 ? pageRoot.hideStatus : "隐藏后左栏只保留对话、工具和词典；再点可恢复。"
            color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }
    }

    // ---------------- background overlay (simplified) ----------------
    Rectangle {
        visible: pageRoot.backgroundOpen
        anchors.fill: parent
        z: 430
        color: "#1F1E1D"
        opacity: 0.18

        MouseArea { anchors.fill: parent; onClicked: pageRoot.closeBackground() }
    }

    Rectangle {
        visible: pageRoot.backgroundOpen
        x: 84; y: 28; width: 792; height: 232; radius: 16
        z: 431
        color: Theme.surface; border.width: 1; border.color: Theme.border

        Text { x: 20; y: 12; text: "背景"; color: Theme.text; font.family: Theme.font; font.pixelSize: 16; font.bold: true }
        AppButton { x: 700; y: 11; width: 72; height: 30; radius: 11; text: "关闭"; textPixelSize: 11; baseColor: Theme.surface; pressedColor: Theme.accentSoft; textColor: Theme.textSecondary; onClicked: pageRoot.closeBackground() }

        Text { x: 20; y: 50; text: "纯色"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10 }

        Row {
            x: 20; y: 64; spacing: 12
            Repeater {
                model: [
                    { name: "暖纸白", spec: "color:#F7F6F1" },
                    { name: "纯白", spec: "color:#FFFFFF" },
                    { name: "暖米", spec: "color:#F3EEE4" },
                    { name: "雾蓝", spec: "color:#EAF1F6" },
                    { name: "鼠尾草", spec: "color:#EEF4ED" },
                    { name: "淡紫", spec: "color:#F2EEF8" }
                ]
                Item {
                    width: 64; height: 50
                    Rectangle {
                        x: 15; y: 0; width: 34; height: 34; radius: 10
                        color: modelData.spec.substring(6)
                        border.width: pageRoot.bgSpec === modelData.spec ? 2 : 1
                        border.color: pageRoot.bgSpec === modelData.spec ? Theme.accentStrong : Theme.border
                        MouseArea { anchors.fill: parent; onClicked: pageRoot.applyBackground(modelData.spec) }
                    }
                    Text { x: 0; y: 37; width: 64; horizontalAlignment: Text.AlignHCenter; text: modelData.name; color: pageRoot.bgSpec === modelData.spec ? Theme.accentStrong : Theme.textSecondary; font.family: Theme.font; font.pixelSize: 9 }
                }
            }
        }

        Text { x: 20; y: 126; text: "壁纸"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10 }

        Rectangle {
            x: 20; y: 144; width: 160; height: 48; radius: 9
            color: "#F3EEE4"; border.width: 1; border.color: Theme.border
            Image {
                anchors.fill: parent; anchors.margins: 2
                visible: pageRoot.bgSpec.indexOf("image:") === 0
                source: pageRoot.bgSpec.indexOf("image:") === 0 ? ("file://" + pageRoot.bgSpec.substring(6)) : ""
                fillMode: Image.PreserveAspectCrop
                cache: false; asynchronous: false
            }
            Text {
                visible: pageRoot.bgSpec.indexOf("image:") !== 0
                anchors.centerIn: parent
                text: "当前为纯色背景"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10
            }
            MouseArea { anchors.fill: parent; onClicked: pageRoot.openGallery() }
        }

        AppButton {
            x: 196; y: 146; width: 176; height: 42; radius: 12
            text: "进入图库 · " + pageRoot.wallpaperImages.length + " 张"; textPixelSize: 12
            baseColor: Theme.accent; pressedColor: Theme.accentStrong; textColor: "#FFFFFF"; borderWidth: 0
            onClicked: pageRoot.openGallery()
        }

        Text {
            visible: pageRoot.backgroundStatus.length > 0
            x: 20; y: 206; width: 752; height: 16
            text: pageRoot.backgroundStatus
            color: Theme.danger; font.family: Theme.font; font.pixelSize: 9
            elide: Text.ElideRight
        }
    }

    Timer {
        id: rebootTimer
        interval: 3000
        repeat: false
        onTriggered: {
            pageRoot.rebootArmed = false
            pageRoot.rebootText = "重启设备"
        }
    }

    // ---------------- wallpaper gallery layer: 3x2 per page, 6 per page ----------------
    Rectangle {
        visible: pageRoot.galleryOpen
        anchors.fill: parent
        z: 440
        color: "#F7F6F1"

        Text { x: 84; y: 14; text: "壁纸图库"; color: Theme.text; font.family: Theme.font; font.pixelSize: 18; font.bold: true }
        Text {
            x: 186; y: 21
            text: "第 " + (pageRoot.galleryPage + 1) + " / " + pageRoot.galleryPageCount() + " 页 · 共 " + pageRoot.wallpaperImages.length + " 张 · 点一张直接设为背景"
            color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10
        }
        AppButton {
            x: 840; y: 12; width: 90; height: 32; radius: 12
            text: "返回"; textPixelSize: 12
            baseColor: Theme.surface; pressedColor: Theme.accentSoft; textColor: Theme.textSecondary
            borderWidth: 1; borderColor: Theme.border
            onClicked: pageRoot.closeGallery()
        }

        Item {
            x: 64; y: 56; width: 832; height: 180
            Repeater {
                model: pageRoot.galleryVisible
                Rectangle {
                    x: (index % 3) * 284
                    y: Math.floor(index / 3) * 96
                    width: 264; height: 84; radius: 10
                    color: "#F3EEE4"
                    border.width: pageRoot.bgSpec === ("image:" + modelData) ? 2 : 1
                    border.color: pageRoot.bgSpec === ("image:" + modelData) ? Theme.accentStrong : Theme.border
                    Image {
                        anchors.fill: parent
                        anchors.margins: 2
                        source: "file://" + modelData
                        fillMode: Image.PreserveAspectCrop
                        cache: false
                        asynchronous: false
                        smooth: true
                    }
                    Rectangle {
                        visible: pageRoot.bgSpec === ("image:" + modelData)
                        x: parent.width - 48; y: 6; width: 42; height: 18; radius: 9
                        color: Theme.accent
                        Text { anchors.centerIn: parent; text: "当前"; color: "#FFFFFF"; font.family: Theme.font; font.pixelSize: 9; font.bold: true }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            pageRoot.applyBackground("image:" + modelData)
                            pageRoot.closeGallery()
                            pageRoot.closeBackground()
                        }
                    }
                }
            }
        }

        Text {
            visible: pageRoot.wallpaperImages.length === 0
            x: 0; y: 130; width: 960; horizontalAlignment: Text.AlignHCenter
            text: "还没有图片。把 jpg/png 放到 /userdata/f6app/wallpapers/ 后回来点刷新。"
            color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 12
        }

        AppButton {
            x: 410; y: 244; width: 38; height: 28; radius: 9
            text: "‹"; textPixelSize: 16
            baseColor: Theme.surface; pressedColor: Theme.accentSoft; textColor: Theme.textSecondary
            borderWidth: 1; borderColor: Theme.border
            enabled: pageRoot.galleryPage > 0
            opacity: pageRoot.galleryPage > 0 ? 1 : 0.35
            onClicked: pageRoot.galleryPrev()
        }
        Text {
            x: 452; y: 249; width: 56; horizontalAlignment: Text.AlignHCenter
            text: (pageRoot.galleryPage + 1) + " / " + pageRoot.galleryPageCount()
            color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 11
        }
        AppButton {
            x: 512; y: 244; width: 38; height: 28; radius: 9
            text: "›"; textPixelSize: 16
            baseColor: Theme.surface; pressedColor: Theme.accentSoft; textColor: Theme.textSecondary
            borderWidth: 1; borderColor: Theme.border
            enabled: pageRoot.galleryPage < pageRoot.galleryPageCount() - 1
            opacity: pageRoot.galleryPage < pageRoot.galleryPageCount() - 1 ? 1 : 0.35
            onClicked: pageRoot.galleryNext()
        }
    }

    // ---------------- screen test overlay ----------------
    Rectangle {
        visible: pageRoot.screenOpen
        anchors.fill: parent
        z: 450
        color: pageRoot.screenColors[pageRoot.screenIndex]

        MouseArea {
            anchors.fill: parent
            onPressed: {
                pageRoot.touchInfo = "触点 " + Math.round(mouse.x) + ", " + Math.round(mouse.y)
                pageRoot.screenIndex = (pageRoot.screenIndex + 1) % pageRoot.screenColors.length
                pageRoot.notifyInteraction()
            }
        }

        Text { x: 0; y: 18; width: 960; horizontalAlignment: Text.AlignHCenter; text: pageRoot.touchInfo + " · 点屏幕换色"; color: "#FFFFFF"; font.family: Theme.font; font.pixelSize: 16; font.bold: true }
        AppButton { x: 824; y: 12; width: 110; height: 34; radius: 12; text: "退出测试"; textPixelSize: 12; baseColor: "#1F1E1D"; pressedColor: "#000000"; textColor: "#FFFFFF"; borderWidth: 0; onClicked: pageRoot.closeScreenTest() }
    }
}
