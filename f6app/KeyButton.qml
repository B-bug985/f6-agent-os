import QtQuick 2.12
import "Theme.js" as Theme

// Claude-style light keyboard key.
// Keeps the call-site property names of the old DeepSeekKey so keyboard
// logic can be moved over without rewriting callbacks.
Rectangle {
    id: key

    property string label: ""
    property real keyWidth: 84
    property real keyHeight: 42
    property int textPixelSize: 19
    property color baseColor: Theme.surface
    property color pressedColor: Theme.accentSoft
    property color textColor: Theme.text
    property color borderColor: Theme.border
    property color pressedBorderColor: "#D8D2C5"
    property int borderWidth: 1
    property bool fontBold: false
    property bool enabled: true
    property var interactionCallback: null
    property var clickCallback: null

    width: keyWidth
    height: keyHeight
    radius: 10
    color: mouseArea.pressed && enabled ? pressedColor : baseColor
    border.width: borderWidth
    border.color: mouseArea.pressed && enabled ? pressedBorderColor : borderColor
    opacity: enabled ? 1.0 : 0.45

    signal clicked()

    Text {
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        text: key.label
        color: key.textColor
        font.family: Theme.font
        font.pixelSize: key.textPixelSize
        font.bold: key.fontBold
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        wrapMode: Text.NoWrap
        maximumLineCount: 1
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: key.enabled
        onPressed: {
            if (key.interactionCallback)
                key.interactionCallback()
        }
        onClicked: {
            if (key.clickCallback)
                key.clickCallback()
            key.clicked()
        }
    }
}
