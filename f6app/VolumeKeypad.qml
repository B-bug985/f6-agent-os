import QtQuick 2.12

Item {
    id: root
    anchors.fill: parent
    visible: false
    z: 600

    property string uiFont: "Microsoft YaHei"
    property var interactionCallback: null
    property int currentVolume: 100
    property string inputText: ""
    property string errorText: ""
    property bool busy: false

    signal applied(int value)
    signal cancelled()

    function notifyInteraction() {
        if (interactionCallback)
            interactionCallback()
    }

    function open(current) {
        root.currentVolume = (current === undefined || current === null) ? 100 : current
        root.inputText = ""
        root.errorText = ""
        root.busy = false
        root.visible = true
        root.notifyInteraction()
    }

    function close() {
        root.visible = false
        root.busy = false
    }

    function typeDigit(d) {
        if (root.busy)
            return
        if (root.inputText.length >= 3)
            return
        if (root.inputText === "0")
            root.inputText = d
        else
            root.inputText += d
        root.errorText = ""
        root.notifyInteraction()
    }

    function backspace() {
        if (root.busy || root.inputText.length === 0)
            return
        root.inputText = root.inputText.substring(0, root.inputText.length - 1)
        root.errorText = ""
        root.notifyInteraction()
    }

    function clearInput() {
        if (root.busy)
            return
        root.inputText = ""
        root.errorText = ""
        root.notifyInteraction()
    }

    function apply() {
        if (root.busy)
            return
        if (root.inputText.length === 0) {
            root.errorText = "请先输入 0–100 的数字"
            return
        }
        var v = parseInt(root.inputText, 10)
        if (isNaN(v) || v < 0 || v > 100) {
            root.errorText = "范围是 0–100，请重新输入"
            return
        }
        root.busy = true
        root.errorText = ""
        root.notifyInteraction()
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/audio/volume?value=" + v, true)
        xhr.timeout = 10000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                root.busy = false
                root.currentVolume = j.volume
                root.applied(j.volume)
                root.close()
            } else {
                root.busy = false
                root.errorText = (j && j.error) ? j.error : "设置失败，请重试"
            }
        }
        xhr.onerror = function() {
            root.busy = false
            root.errorText = "网络错误，无法连接音量服务"
        }
        xhr.ontimeout = function() {
            root.busy = false
            root.errorText = "设置超时，请重试"
        }
        xhr.send()
    }

    Rectangle {
        anchors.fill: parent
        color: "#F7F6F1"
        opacity: 0.985
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {}
    }

    Rectangle {
        x: 160
        y: 8
        width: 640
        height: 272
        radius: 22
        color: "#FFFFFF"
        border.width: 1
        border.color: "#E8E4DA"

        Text {
            x: 24
            y: 12
            text: "音量调节（0–100）"
            color: "#1F1E1D"
            font.family: root.uiFont
            font.pixelSize: 22
            font.bold: true
        }

        Text {
            x: 24
            y: 48
            width: 220
            text: "点数字输入新的音量值，再点「确认」。"
            color: "#6E6B64"
            font.family: root.uiFont
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }

        Rectangle {
            x: 24
            y: 88
            width: 220
            height: 76
            radius: 14
            color: "#F7F6F1"
            border.width: 1
            border.color: root.errorText.length > 0 ? "#DC2626" : "#E8E4DA"

            Text {
                anchors.centerIn: parent
                text: root.inputText.length > 0 ? root.inputText + "%" : "—"
                color: root.inputText.length > 0 ? "#1F1E1D" : "#9A968C"
                font.family: root.uiFont
                font.pixelSize: 42
                font.bold: true
            }
        }

        Text {
            x: 24
            y: 172
            width: 220
            text: "当前音量 " + root.currentVolume + "%"
            color: "#6E6B64"
            font.family: root.uiFont
            font.pixelSize: 14
        }

        Text {
            x: 24
            y: 196
            width: 220
            height: 36
            text: root.errorText
            color: "#B91C1C"
            font.family: root.uiFont
            font.pixelSize: 13
            wrapMode: Text.Wrap
        }

        // numeric keypad: 1-9, clear, 0, backspace
        Grid {
            x: 280
            y: 10
            columns: 3
            spacing: 8

            DeepSeekKey {
                label: "1"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 24
                baseColor: "#FFFFFF"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.typeDigit("1") }
            }
            DeepSeekKey {
                label: "2"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 24
                baseColor: "#FFFFFF"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.typeDigit("2") }
            }
            DeepSeekKey {
                label: "3"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 24
                baseColor: "#FFFFFF"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.typeDigit("3") }
            }
            DeepSeekKey {
                label: "4"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 24
                baseColor: "#FFFFFF"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.typeDigit("4") }
            }
            DeepSeekKey {
                label: "5"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 24
                baseColor: "#FFFFFF"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.typeDigit("5") }
            }
            DeepSeekKey {
                label: "6"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 24
                baseColor: "#FFFFFF"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.typeDigit("6") }
            }
            DeepSeekKey {
                label: "7"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 24
                baseColor: "#FFFFFF"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.typeDigit("7") }
            }
            DeepSeekKey {
                label: "8"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 24
                baseColor: "#FFFFFF"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.typeDigit("8") }
            }
            DeepSeekKey {
                label: "9"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 24
                baseColor: "#FFFFFF"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.typeDigit("9") }
            }
            DeepSeekKey {
                label: "清除"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 16
                baseColor: "#F5F2EC"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.clearInput() }
            }
            DeepSeekKey {
                label: "0"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 24
                baseColor: "#FFFFFF"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.typeDigit("0") }
            }
            DeepSeekKey {
                label: "退格"
                keyWidth: 100
                keyHeight: 46
                textPixelSize: 16
                baseColor: "#F5F2EC"
                pressedColor: "#F6E9E2"
                interactionCallback: root.interactionCallback
                clickCallback: function() { root.backspace() }
            }
        }

        Row {
            x: 280
            y: 224
            spacing: 8

            AppButton {
                width: 100
                height: 40
                text: "取消"
                textPixelSize: 16
                baseColor: "#F5F2EC"
                pressedColor: "#F6E9E2"
                textColor: "#1F1E1D"
                interactionCallback: root.interactionCallback
                onClicked: {
                    root.cancelled()
                    root.close()
                }
            }

            AppButton {
                width: 140
                height: 40
                text: root.busy ? "正在设置…" : "确认"
                textPixelSize: 16
                baseColor: "#D97757"
                pressedColor: "#C2603F"
                textColor: "#FFFFFF"
                interactionCallback: root.interactionCallback
                onClicked: root.apply()
            }
        }
    }
}
