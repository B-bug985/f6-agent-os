import QtQuick 2.12
import "Theme.js" as Theme

Item {
    id: root
    anchors.fill: parent
    visible: false
    z: 500

    property string uiFont: Theme.font
    property var interactionCallback: null
    property string mode: "scan"
    property string draftText: ""
    property string imagePath: ""
    property string imageBase64: ""
    property string statusText: ""
    property bool capturing: false
    property bool hasImage: false
    property bool previewActive: false
    property bool lightOn: false
    property int captureSerial: 0

    signal sendRequested(string path, string base64, string mode)

    function notifyInteraction() { if (interactionCallback) interactionCallback() }

    function liveStatus() {
        if (root.mode === "photo") {
            if (root.draftText.length > 0) {
                var shown = root.draftText.length > 24 ? root.draftText.substring(0, 24) + "…" : root.draftText
                return "实时取景中；将把「" + shown + "」和照片一起发送。"
            }
            return "实时取景中；把镜头对准要拍的内容，点「拍照」。"
        }
        return "实时取景中；把笔头对准题目，点「拍照」。"
    }

    function open(mode, draftText) {
        root.mode = mode || "scan"
        root.draftText = (draftText || "").trim()
        root.captureSerial++
        root.imagePath = ""
        root.imageBase64 = ""
        root.hasImage = false
        root.capturing = false
        root.previewActive = false
        root.lightOn = false
        previewImage.source = ""
        root.visible = true
        root.setLight(false)
        root.setStatus("正在打开摄像头…")
        root.startPreview()
        root.notifyInteraction()
    }

    function setStatus(text) { root.statusText = text }

    function setLight(on) {
        root.lightOn = on
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/camera/light?on=" + (on ? "1" : "0"), true)
        xhr.timeout = 5000
        xhr.onreadystatechange = function() {}
        xhr.onerror = function() {}
        xhr.ontimeout = function() {}
        xhr.send()
    }

    function toggleLight() {
        root.setLight(!root.lightOn)
        root.notifyInteraction()
    }

    function startPreview() {
        if (root.capturing) return
        root.previewActive = false
        root.hasImage = false
        root.imagePath = ""
        root.imageBase64 = ""
        previewImage.source = ""
        root.setStatus("正在打开摄像头…")
        var serial = ++root.captureSerial
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/camera/preview/start?rect=96,448,288,512", true)
        xhr.timeout = 15000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (serial !== root.captureSerial || !root.visible) return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                root.previewActive = true
                root.setStatus(root.liveStatus())
            } else {
                root.previewActive = false
                root.setStatus((j && j.error) ? j.error : "摄像头启动失败，请检查设备")
            }
        }
        xhr.onerror = function() {
            if (serial !== root.captureSerial) return
            root.previewActive = false
            root.setStatus("网络错误：无法连接摄像头服务")
        }
        xhr.ontimeout = function() {
            if (serial !== root.captureSerial) return
            root.previewActive = false
            root.setStatus("摄像头启动超时，请重试")
        }
        xhr.send()
        root.notifyInteraction()
    }

    function close() {
        root.captureSerial++
        root.capturing = false
        root.previewActive = false
        root.hasImage = false
        root.visible = false
        root.setLight(false)
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/camera/preview/stop", true)
        xhr.timeout = 5000
        xhr.onreadystatechange = function() {}
        xhr.onerror = function() {}
        xhr.ontimeout = function() {}
        xhr.send()
    }

    function capture() {
        if (root.capturing) return
        var serial = ++root.captureSerial
        root.capturing = true
        root.hasImage = false
        root.previewActive = false
        root.imagePath = ""
        root.imageBase64 = ""
        previewImage.source = ""
        root.setStatus("正在拍照…（约 1 秒）")
        root.notifyInteraction()
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/camera/capture", true)
        xhr.timeout = 20000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (serial !== root.captureSerial || !root.visible) return
            root.capturing = false
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok && j.path && j.image) {
                root.imagePath = j.path
                root.imageBase64 = j.image
                root.hasImage = true
                previewImage.source = "file://" + j.path
                root.setStatus("已拍到画面。确认清晰后点「发给 AI」；不清晰就重拍。")
            } else {
                root.setStatus((j && j.error) ? j.error : "拍照失败，请检查摄像头后重试")
                root.startPreview()
            }
        }
        xhr.onerror = function() {
            if (serial !== root.captureSerial) return
            root.capturing = false
            root.setStatus("网络错误：无法连接拍照服务")
            root.startPreview()
        }
        xhr.ontimeout = function() {
            if (serial !== root.captureSerial) return
            root.capturing = false
            root.setStatus("拍照超时，请重试")
            root.startPreview()
        }
        xhr.send()
    }

    function send() {
        if (!root.hasImage || root.capturing) return
        var path = root.imagePath
        var b64 = root.imageBase64
        root.notifyInteraction()
        root.sendRequested(path, b64, root.mode)
        root.close()
    }

    Rectangle { anchors.fill: parent; color: "#1F1E1D" }

    // left camera area 512x288
    Rectangle {
        x: 0; y: 0; width: 512; height: 288
        color: "#1F1E1D"
        Image {
            id: previewImage
            x: 0; y: 0; width: 512; height: 288
            fillMode: Image.PreserveAspectFit
            cache: false
            asynchronous: false
            visible: root.hasImage
        }
        Text {
            visible: !root.hasImage && !root.previewActive
            x: 0; y: 0; width: 512; height: 288
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.mode === "photo" ? "对准要拍的内容\n点右侧「拍照」" : "把笔头对准题目\n点右侧「拍照」"
            color: "#F7F6F1"
            font.family: Theme.font
            font.pixelSize: 18
        }
    }

    // right control panel 448x288
    Rectangle {
        x: 512; y: 0; width: 448; height: 288
        color: Theme.bg
        Rectangle { x: 0; y: 0; width: 1; height: 288; color: Theme.border }

        Text {
            x: 24; y: 14
            text: root.mode === "photo" ? "AI 拍照" : "AI 扫题"
            color: Theme.text; font.family: Theme.font; font.pixelSize: 20; font.bold: true
        }

        Rectangle {
            x: 344; y: 14; width: 80; height: 24; radius: 12
            color: root.lightOn ? "#FBF1E2" : Theme.surface
            border.width: 1; border.color: root.lightOn ? "#F0D9B5" : Theme.border
            AppIcon { x: 8; y: 6; name: "lightbulb"; tone: root.lightOn ? "amberDark" : "mutedWarm"; iconSize: 12 }
            Text { x: 24; y: 5; text: root.lightOn ? "补光 开" : "补光 关"; color: root.lightOn ? Theme.amber : Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
            MouseArea { anchors.fill: parent; onClicked: root.toggleLight() }
        }

        Text {
            x: 24; y: 44; width: 400
            text: root.mode === "photo" ? "实时取景 → 拍照 → 预览 → 发给 AI；图片会出现在聊天里，可继续追问。" : "实时取景 → 拍照 → 预览 → 发给 DeepSeek；题目和讲解会出现在 AI 聊天里，可继续追问。"
            color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 11; wrapMode: Text.Wrap; lineHeight: 1.2
        }

        Row {
            x: 24; y: 82; spacing: 8
            AppButton {
                width: 92; height: 38; radius: 12
                text: root.capturing ? "拍照中…" : (root.hasImage ? "重拍" : "拍照")
                textPixelSize: 12
                baseColor: Theme.accent; pressedColor: Theme.accentStrong; textColor: "#FFFFFF"; borderWidth: 0
                enabled: !root.capturing
                onClicked: { if (root.hasImage) root.startPreview(); else root.capture() }
            }
            AppButton {
                visible: root.hasImage
                width: 90; height: 38; radius: 12
                text: "发给 AI"; textPixelSize: 12
                baseColor: Theme.accent; pressedColor: Theme.accentStrong; textColor: "#FFFFFF"; borderWidth: 0
                enabled: root.hasImage && !root.capturing
                onClicked: root.send()
            }
            AppButton {
                width: 64; height: 38; radius: 12
                text: "取消"; textPixelSize: 11
                baseColor: Theme.surface; pressedColor: Theme.accentSoft; textColor: Theme.textSecondary
                borderWidth: 1; borderColor: Theme.border
                onClicked: root.close()
            }
        }

        Text {
            x: 24; y: 132; width: 400; height: 66
            text: root.statusText
            color: root.statusText.indexOf("失败") >= 0 || root.statusText.indexOf("错误") >= 0 || root.statusText.indexOf("超时") >= 0 || root.statusText.indexOf("异常") >= 0 ? Theme.danger : (root.capturing ? Theme.amber : (root.hasImage ? Theme.sage : Theme.textSecondary))
            font.family: Theme.font; font.pixelSize: 13; wrapMode: Text.Wrap; lineHeight: 1.2
        }

        Text {
            x: 24; y: 244; width: 400
            text: "打开后先实时取景；点「拍照」冻结画面，确认后才发送。"
            color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 10; wrapMode: Text.Wrap
        }
    }
}
