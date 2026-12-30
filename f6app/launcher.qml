import QtQuick 2.12

Item {
    id: shell
    width: 960
    height: 288

    property int page: 0
    property bool hideMedia: false
    property string bgSpec: "color:#F7F6F1"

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

    function navigate(p) {
        if (hideMedia && (p === 1 || p === 2))
            p = 0
        page = p
    }

    function setHideMedia(v) {
        hideMedia = v
        if (v && (page === 1 || page === 2))
            page = 0
    }

    function setBackground(spec) {
        if (spec && spec.length > 0)
            bgSpec = spec
    }

    Component.onCompleted: {
        hideMedia = readText("/userdata/f6app/hide_media_pages") === "1"
        var bg = readText("/userdata/f6app/ui_background")
        if (bg.indexOf("color:#") === 0 || bg.indexOf("image:/userdata/f6app/wallpapers/") === 0)
            bgSpec = bg
    }

    // Single wallpaper layer behind every page; pages themselves are transparent.
    WallpaperBackground {
        anchors.fill: parent
        z: 0
        spec: shell.bgSpec
    }

    ChatPage {
        anchors.fill: parent
        visible: shell.page === 0
        hideMedia: shell.hideMedia
        bgSpec: shell.bgSpec
        onNavigateRequested: function(p) { shell.navigate(p) }
        onStockRequested: Qt.quit()
    }

    MusicPage {
        anchors.fill: parent
        visible: shell.page === 1
        hideMedia: shell.hideMedia
        bgSpec: shell.bgSpec
        onNavigateRequested: function(p) { shell.navigate(p) }
        onStockRequested: Qt.quit()
    }

    BilibiliPage {
        anchors.fill: parent
        visible: shell.page === 2
        hideMedia: shell.hideMedia
        bgSpec: shell.bgSpec
        onNavigateRequested: function(p) { shell.navigate(p) }
        onStockRequested: Qt.quit()
    }

    ToolsPage {
        anchors.fill: parent
        visible: shell.page === 3
        hideMedia: shell.hideMedia
        bgSpec: shell.bgSpec
        onNavigateRequested: function(p) { shell.navigate(p) }
        onStockRequested: Qt.quit()
        onHideMediaToggled: function(v) { shell.setHideMedia(v) }
        onBackgroundChanged: function(spec) { shell.setBackground(spec) }
    }
}
