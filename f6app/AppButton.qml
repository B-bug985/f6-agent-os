import QtQuick 2.12
Rectangle {
    id: root
    property string text: ""
    property string iconName: ""
    property string iconTone: "claudeDark"
    property color baseColor: "#FFFFFF"
    property color pressedColor: "#F6E9E2"
    property color textColor: "#1F1E1D"
    property color borderColor: "#E8E4DA"
    property int borderWidth: 1
    property int textPixelSize: 14
    property int iconSize: 16
    property int iconSpacing: 7
    property bool enabled: true
    property var interactionCallback: null
    signal clicked()
    implicitWidth: 120
    implicitHeight: 44
    opacity: enabled ? 1 : 0.45
    color: mouse.pressed ? pressedColor : baseColor
    border.width: borderWidth
    border.color: borderColor
    radius: 14
    Row {
        anchors.centerIn: parent
        spacing: root.iconName.length > 0 && root.text.length > 0 ? root.iconSpacing : 0
        AppIcon { visible: root.iconName.length > 0; name: root.iconName; tone: root.iconTone; iconSize: root.iconSize }
        Text {
            visible: root.text.length > 0
            text: root.text
            color: root.textColor
            font.family: "OPPOSans"
            font.pixelSize: root.textPixelSize
            verticalAlignment: Text.AlignVCenter
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.enabled
        onClicked: {
            if (root.interactionCallback) root.interactionCallback()
            root.clicked()
        }
    }
}
