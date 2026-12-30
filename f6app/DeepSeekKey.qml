import QtQuick 2.12

Rectangle {
    id: key

    property string label: ""
    property real keyWidth: 44
    property real keyHeight: 42
    property int textPixelSize: 18
    property color baseColor: "#FFFFFF"
    property color pressedColor: "#F6E9E2"
    property color textColor: "#1F1E1D"
    property bool enabled: true
    property var interactionCallback: null
    property var clickCallback: null

    width: keyWidth
    height: keyHeight
    radius: 10
    color: mouseArea.pressed && enabled ? pressedColor : baseColor
    border.width: 1
    border.color: enabled ? "#E8E4DA" : "#EFECE6"
    opacity: enabled ? 1.0 : 0.45
    signal clicked()

    Text {
        anchors.fill: parent
        anchors.leftMargin: 2
        anchors.rightMargin: 2
        text: key.label
        color: key.textColor
        font.family: "OPPOSans"
        font.pixelSize: key.textPixelSize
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
