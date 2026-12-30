import QtQuick 2.12

Item {
    id: root
    anchors.fill: parent

    // spec: "color:#RRGGBB" or "image:/userdata/f6app/wallpapers/xxx.jpg"
    property string spec: "color:#F7F6F1"
    property bool isImage: spec.indexOf("image:") === 0
    property string imagePath: isImage ? spec.substring(6) : ""

    Rectangle {
        anchors.fill: parent
        color: root.spec.indexOf("color:#") === 0 ? root.spec.substring(6) : "#F7F6F1"
    }

    Image {
        anchors.fill: parent
        visible: root.isImage
        source: root.isImage ? ("file://" + root.imagePath) : ""
        fillMode: Image.PreserveAspectCrop
        cache: false
        asynchronous: false
        smooth: true
    }

    // Soft paper veil keeps text readable on photographs/wallpapers.
    Rectangle {
        anchors.fill: parent
        visible: root.isImage
        color: "#F7F6F1"
        opacity: 0.42
    }
}
