import QtQuick 2.12

Item {
    id: root
    width: 174
    height: 28

    property string uiFont: "Microsoft YaHei"
    property var interactionCallback: null
    property int volume: 100
    property bool active: true
    property int step: 10

    signal keypadRequested()

    function notifyInteraction() {
        if (interactionCallback)
            interactionCallback()
    }

    function refresh() {
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/audio/volume", true)
        xhr.timeout = 10000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok)
                root.volume = j.volume
        }
        xhr.onerror = function() {}
        xhr.ontimeout = function() {}
        xhr.send()
    }

    function apply(next) {
        var v = Math.max(0, Math.min(100, Math.round(next / 10) * 10))
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/audio/volume?value=" + v, true)
        xhr.timeout = 10000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok)
                root.volume = j.volume
        }
        xhr.onerror = function() {}
        xhr.ontimeout = function() {}
        xhr.send()
        root.volume = v
    }

    function change(delta) {
        apply(root.volume + delta)
        notifyInteraction()
    }

    Component.onCompleted: {
        if (active)
            refresh()
    }

    onActiveChanged: {
        if (active)
            refresh()
    }

    Row {
        anchors.fill: parent
        spacing: 4

        Text {
            width: 34
            height: parent.height
            text: "音量"
            color: "#6E6B64"
            font.family: root.uiFont
            font.pixelSize: 12
            verticalAlignment: Text.AlignVCenter

            MouseArea {
                anchors.fill: parent
                onPressed: root.notifyInteraction()
                onClicked: root.keypadRequested()
            }
        }

        DeepSeekKey {
            label: "-"
            keyWidth: 34
            keyHeight: 28
            textPixelSize: 18
            baseColor: "#F5F2EC"
            pressedColor: "#F6E9E2"
            enabled: root.volume > 0
            interactionCallback: root.interactionCallback
            clickCallback: function() { root.change(-root.step) }
        }

        Rectangle {
            width: 46
            height: 28
            radius: 8
            color: "#FFFFFF"
            border.width: 1
            border.color: root.volume > 0 ? "#D8D2C5" : "#DC2626"

            Text {
                anchors.centerIn: parent
                text: root.volume + "%"
                color: "#1F1E1D"
                font.family: root.uiFont
                font.pixelSize: 13
                font.bold: true
            }

            MouseArea {
                anchors.fill: parent
                onPressed: root.notifyInteraction()
                onClicked: root.keypadRequested()
            }
        }

        DeepSeekKey {
            label: "+"
            keyWidth: 34
            keyHeight: 28
            textPixelSize: 18
            baseColor: "#D97757"
            pressedColor: "#C2603F"
            textColor: "#FFFFFF"
            enabled: root.volume < 100
            interactionCallback: root.interactionCallback
            clickCallback: function() { root.change(root.step) }
        }
    }
}
