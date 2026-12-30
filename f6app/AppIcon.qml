import QtQuick 2.12
Item {
    property string name: "sparkles"
    property string tone: "claudeDark"
    property int iconSize: 20
    width: iconSize
    height: iconSize
    Image {
        anchors.fill: parent
        source: name.length > 0 ? ("icons/" + name + "-" + tone + ".svg") : ""
        sourceSize.width: iconSize
        sourceSize.height: iconSize
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
