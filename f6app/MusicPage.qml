import QtQuick 2.12
import QtMultimedia 5.12
import "Theme.js" as Theme

// F6 Agent OS — 音乐 (compact 960x288, Claude warm/light).
// Compact Chrome: rail 64, topbar 40, content x=84..876, y=46..282.
// Shares Chrome / Theme / AppIcon / AppButton / InputSheet (full-screen 960x288);
// NetEase endpoints and playback logic are kept from the old MusicPage.
Item {
    id: pageRoot
    width: 960
    height: 288

    // ----- AgentShell integration -----
    property bool hideMedia: false
    property string bgSpec: "color:#F7F6F1"
    signal navigateRequested(int page)
    signal stockRequested()
    // legacy compatibility (old shell/tests); new shell uses navigateRequested.
    signal backRequested()

    // ----- compatibility surface used by old music test harnesses -----
    property string uiFont: Theme.font
    property var interactionCallback: null

    // ----- NetEase account -----
    property bool loggedIn: false
    property string nickname: ""
    property int loginSerial: 0

    ListModel { id: songsModel }

    // ----- search state -----
    property bool searching: false
    property bool hasSearched: false
    property bool searchFailed: false
    property int searchSerial: 0
    property string searchStatus: ""
    property string lastQuery: ""

    // ----- playback state -----
    property string currentSongId: ""
    property string currentTitle: ""
    property string currentArtist: ""
    property string currentUrl: ""
    property int currentDuration: 0
    property string audioStatus: "未播放"
    property bool loadingAudio: false
    property int playSerial: 0
    property real volume: 1.0

    // ----- derived -----
    readonly property bool hasSong: pageRoot.currentSongId.length > 0
    readonly property bool isPlaying: player.playbackState === 1
    readonly property bool inputOpen: inputSheet.visible
    // exposed for tests/harnesses (ListModel ids are not reachable from outside)
    readonly property int songCount: songsModel.count

    Audio {
        id: player
        volume: pageRoot.volume

        onPlaybackStateChanged: {
            if (playbackState === 1) {
                pageRoot.loadingAudio = false
                pageRoot.audioStatus = "播放中"
            } else if (playbackState === 2) {
                pageRoot.audioStatus = "已暂停"
            } else if (playbackState === 0) {
                if (!pageRoot.loadingAudio && pageRoot.currentSongId.length > 0)
                    pageRoot.audioStatus = "已停止"
            }
        }

        onError: {
            pageRoot.loadingAudio = false
            pageRoot.audioStatus = "播放失败" + (errorString ? "：" + errorString : "")
        }
    }

    // ================= logic (same endpoints/semantics as old page) =================

    function notifyInteraction() {
        if (interactionCallback)
            interactionCallback()
    }

    function fmtDuration(ms) {
        var s = Math.max(0, Math.floor((ms || 0) / 1000))
        var m = Math.floor(s / 60)
        var r = s % 60
        return m + ":" + (r < 10 ? "0" : "") + r
    }

    function sendAudioOff() {
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8765/audio/off", true)
        xhr.timeout = 5000
        xhr.onreadystatechange = function() {}
        xhr.onerror = function() {}
        xhr.ontimeout = function() {}
        xhr.send()
    }

    function enableAudioRoute(callback) {
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8765/audio/on", true)
        xhr.timeout = 5000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            callback(xhr.status === 200 && j && j.ok)
        }
        xhr.onerror = function() { callback(false) }
        xhr.ontimeout = function() { callback(false) }
        xhr.send()
    }

    function checkLogin() {
        if (!visible)
            return
        var serial = ++loginSerial
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/netease/me", true)
        xhr.timeout = 20000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            if (serial !== pageRoot.loginSerial || !pageRoot.visible)
                return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                pageRoot.loggedIn = !!j.logged_in
                pageRoot.nickname = j.nickname || ""
            }
        }
        xhr.onerror = function() {}
        xhr.ontimeout = function() {}
        xhr.send()
    }

    function logout() {
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/netease/logout", true)
        xhr.timeout = 15000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                pageRoot.loggedIn = false
                pageRoot.nickname = ""
            }
        }
        xhr.onerror = function() {}
        xhr.ontimeout = function() {}
        xhr.send()
    }

    function search(keyword) {
        var q = (keyword || "").trim()
        if (q.length === 0)
            return
        pageRoot.lastQuery = q
        pageRoot.searchFailed = false
        var serial = ++pageRoot.searchSerial
        pageRoot.searching = true
        pageRoot.hasSearched = false
        pageRoot.searchStatus = "正在搜索…"
        songsModel.clear()
        pageRoot.notifyInteraction()

        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/netease/search?keyword=" + encodeURIComponent(q) + "&limit=20", true)
        xhr.timeout = 30000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            if (serial !== pageRoot.searchSerial)
                return
            pageRoot.searching = false
            pageRoot.hasSearched = true
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                var songs = j.songs || []
                for (var i = 0; i < songs.length; i++) {
                    var s = songs[i]
                    songsModel.append({
                        "songId": String(s.id),
                        "name": s.name || "",
                        "artist": s.artist || "",
                        "album": s.album || "",
                        "duration": s.duration || 0,
                        "pic": s.pic || ""
                    })
                }
                pageRoot.searchFailed = false
                pageRoot.searchStatus = songsModel.count > 0 ? ("找到 " + songsModel.count + " 首") : "没有找到歌曲，换个关键词试试"
            } else {
                pageRoot.searchFailed = true
                pageRoot.searchStatus = (j && j.error) ? j.error : "搜索失败，请稍后重试"
            }
        }
        xhr.onerror = function() {
            if (serial !== pageRoot.searchSerial)
                return
            pageRoot.searching = false
            pageRoot.hasSearched = true
            pageRoot.searchFailed = true
            pageRoot.searchStatus = "网络错误，请检查 WiFi"
        }
        xhr.ontimeout = function() {
            if (serial !== pageRoot.searchSerial)
                return
            pageRoot.searching = false
            pageRoot.hasSearched = true
            pageRoot.searchFailed = true
            pageRoot.searchStatus = "搜索超时，请重试"
        }
        xhr.send()
    }

    function fetchAndPlay(serial) {
        var id = pageRoot.currentSongId
        if (id.length === 0)
            return
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/netease/songurl?id=" + encodeURIComponent(id), true)
        xhr.timeout = 30000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            if (serial !== pageRoot.playSerial)
                return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok && j.url) {
                pageRoot.currentUrl = j.url
                player.stop()
                player.source = j.url
                pageRoot.audioStatus = "加载中…"
                player.play()
            } else {
                pageRoot.loadingAudio = false
                pageRoot.audioStatus = (j && j.error) ? j.error : "无法获取播放地址"
            }
        }
        xhr.onerror = function() {
            if (serial !== pageRoot.playSerial)
                return
            pageRoot.loadingAudio = false
            pageRoot.audioStatus = "网络错误，无法获取播放地址"
        }
        xhr.ontimeout = function() {
            if (serial !== pageRoot.playSerial)
                return
            pageRoot.loadingAudio = false
            pageRoot.audioStatus = "获取播放地址超时"
        }
        xhr.send()
    }

    function playSongData(id, name, artist, duration) {
        var sid = String(id)
        if (sid.length === 0)
            return
        pageRoot.currentSongId = sid
        pageRoot.currentTitle = name || ""
        pageRoot.currentArtist = artist || ""
        pageRoot.currentDuration = duration || 0
        pageRoot.audioStatus = "正在获取播放地址…"
        pageRoot.loadingAudio = true
        var serial = ++pageRoot.playSerial
        player.stop()
        pageRoot.notifyInteraction()
        pageRoot.enableAudioRoute(function(ok) {
            if (serial !== pageRoot.playSerial)
                return
            if (!ok) {
                pageRoot.loadingAudio = false
                pageRoot.audioStatus = "无法打开扬声器"
                return
            }
            pageRoot.fetchAndPlay(serial)
        })
    }

    function togglePlay() {
        if (pageRoot.currentSongId.length === 0)
            return
        if (player.playbackState === 1) {
            player.pause()
            pageRoot.audioStatus = "已暂停"
        } else if (player.playbackState === 2) {
            player.play()
            pageRoot.audioStatus = "播放中"
        } else {
            pageRoot.playSongData(pageRoot.currentSongId, pageRoot.currentTitle, pageRoot.currentArtist, pageRoot.currentDuration)
        }
        pageRoot.notifyInteraction()
    }

    function stopPlayback() {
        pageRoot.loadingAudio = false
        player.stop()
        pageRoot.audioStatus = "已停止"
        pageRoot.sendAudioOff()
        pageRoot.notifyInteraction()
    }

    // ----- search sheet (full-screen compact 960x288) -----

    function openSearch() {
        inputSheet.show("输入歌名或歌手…", "搜索")
        if (inputSheet.inputText.length === 0 && pageRoot.lastQuery.length > 0)
            inputSheet.setInput(pageRoot.lastQuery)
        pageRoot.notifyInteraction()
    }

    function closeSearch() {
        inputSheet.cancelVoice()
        inputSheet.hide()
        pageRoot.notifyInteraction()
    }

    function toggleSearch() {
        if (inputSheet.visible)
            closeSearch()
        else
            openSearch()
    }

    function onSearchSubmitted(text) {
        var q = (text || "").trim()
        if (q.length === 0)
            return
        // Sheet is page-owned: close it first so results/empty state are visible.
        inputSheet.hide()
        inputSheet.clearInput()
        pageRoot.search(q)
    }

    function openLogin() {
        closeSearch()
        loginOverlay.open()
        pageRoot.notifyInteraction()
    }

    function openVolumeKeypad() {
        volumeKeypad.open(volumeControl.volume)
    }

    // legacy compatibility: old page exposed a back button; new shell uses Chrome.
    function leavePage() {
        stopPlayback()
        loginOverlay.close()
        volumeKeypad.close()
        closeSearch()
        pageRoot.backRequested()
        pageRoot.navigateRequested(0)
    }

    // ----- compact header status line -----
    function statusLineText() {
        if (pageRoot.searching)
            return "正在搜索…"
        if (pageRoot.searchFailed)
            return "搜索失败"
        if (pageRoot.hasSearched) {
            if (pageRoot.songCount > 0)
                return "找到 " + pageRoot.songCount + " 首"
            return "没有找到歌曲"
        }
        return "搜索歌曲开始播放"
    }

    function statusLineColor() {
        if (pageRoot.searching)
            return Theme.amber
        if (pageRoot.searchFailed)
            return Theme.danger
        if (pageRoot.hasSearched && pageRoot.songCount > 0)
            return Theme.textSecondary
        return Theme.textMuted
    }

    function audioStatusColor() {
        if (!pageRoot.hasSong)
            return Theme.textMuted
        var s = pageRoot.audioStatus || ""
        if (s.indexOf("失败") >= 0 || s.indexOf("无法") >= 0 || s.indexOf("错误") >= 0 || s.indexOf("超时") >= 0)
            return Theme.danger
        if (s === "播放中")
            return Theme.sage
        if (s === "已暂停" || s === "加载中…" || s === "正在获取播放地址…")
            return Theme.amber
        return Theme.textMuted
    }

    Component.onCompleted: {
        if (visible)
            checkLogin()
    }

    onVisibleChanged: {
        if (visible) {
            checkLogin()
        } else {
            pageRoot.playSerial++
            pageRoot.loadingAudio = false
            player.stop()
            pageRoot.audioStatus = "已停止"
            pageRoot.sendAudioOff()
            loginOverlay.close()
            volumeKeypad.close()
            inputSheet.cancelVoice()
            // NOTE: Item.visible is hierarchical. Once the page is hidden, the
            // sheet's effective `visible` is already false, so InputSheet.hide()
            // (guarded by `if (visible)`) would skip; assigning false directly
            // clears its stored visible flag so it does not pop back open when
            // the page is shown again.
            inputSheet.hide()
            inputSheet.visible = false
            pageRoot.searchSerial++
            pageRoot.searching = false
        }
    }

    // ================= layout =================

    Chrome {
        currentPage: 1
        title: "音乐"
        hideMedia: pageRoot.hideMedia
        showModel: false
        showNewChat: false
        onNavigate: function(page) { pageRoot.navigateRequested(page) }
        onStockRequested: pageRoot.stockRequested()
    }

    // ---------------- toolbar: 网易云音乐 + search pill + login ----------------
    Item {
        id: toolbar
        x: 84; y: 46; width: 792; height: 36

        Text {
            x: 0; y: 0; width: 140; height: 20
            text: "网易云音乐"
            color: Theme.text
            font.family: pageRoot.uiFont
            font.pixelSize: 16
            font.bold: true
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        // compact status line: idle hint / searching / result count / failure
        Text {
            x: 0; y: 20; width: 140; height: 13
            text: pageRoot.statusLineText()
            color: pageRoot.statusLineColor()
            font.family: pageRoot.uiFont
            font.pixelSize: 10
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        // search pill (opens full-screen InputSheet)
        Rectangle {
            id: searchPill
            anchors.left: parent.left
            anchors.leftMargin: 150
            anchors.right: loginStatus.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            height: 36
            radius: 18
            color: pageRoot.inputOpen ? Theme.accentSoft : (searchMouse.pressed ? Theme.surfaceAlt : Theme.surface)
            border.width: 1
            border.color: pageRoot.inputOpen ? Theme.accent : Theme.border

            AppIcon {
                x: 12; y: 10
                name: "search"
                tone: pageRoot.inputOpen ? "claudeDark" : "mutedWarm"
                iconSize: 16
            }

            Text {
                x: 34; y: 0
                width: parent.width - 34 - 68
                height: 36
                text: pageRoot.lastQuery.length > 0 ? pageRoot.lastQuery : "搜索歌曲、歌手…"
                color: pageRoot.lastQuery.length > 0 ? Theme.text : Theme.textMuted
                font.family: pageRoot.uiFont
                font.pixelSize: 12
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }

            Rectangle {
                x: parent.width - 62; y: 5; width: 56; height: 26; radius: 13
                color: searchMouse.pressed ? Theme.accentStrong : Theme.accent
                Row {
                    anchors.centerIn: parent
                    spacing: 4
                    AppIcon { name: "search"; tone: "white"; iconSize: 11 }
                    Text {
                        text: "搜索"
                        color: "white"
                        font.family: pageRoot.uiFont
                        font.pixelSize: 10
                        font.bold: true
                    }
                }
            }

            MouseArea {
                id: searchMouse
                anchors.fill: parent
                onPressed: pageRoot.notifyInteraction()
                onClicked: pageRoot.toggleSearch()
            }
        }

        // login status pill
        Rectangle {
            id: loginStatus
            anchors.right: loginAction.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: pageRoot.loggedIn ? 136 : 64
            height: 30
            radius: 15
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            Rectangle {
                x: 10; y: 12; width: 5; height: 5; radius: 3
                color: pageRoot.loggedIn ? Theme.sage : Theme.borderStrong
            }
            Text {
                x: 20; y: 0; width: parent.width - 28; height: 30
                text: pageRoot.loggedIn
                      ? (pageRoot.nickname.length > 0 ? ("已登录 · " + pageRoot.nickname) : "已登录")
                      : "未登录"
                color: pageRoot.loggedIn ? Theme.textSecondary : Theme.textMuted
                font.family: pageRoot.uiFont
                font.pixelSize: 10
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
        }

        // login / logout action
        AppButton {
            id: loginAction
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: pageRoot.loggedIn ? 60 : 88
            height: 30
            radius: 15
            text: pageRoot.loggedIn ? "退出" : "扫码登录"
            iconName: "user"
            iconTone: pageRoot.loggedIn ? "mutedWarm" : "white"
            iconSize: 12
            iconSpacing: 4
            textPixelSize: 11
            textColor: pageRoot.loggedIn ? Theme.textSecondary : "white"
            baseColor: pageRoot.loggedIn ? Theme.surface : Theme.accent
            pressedColor: pageRoot.loggedIn ? Theme.userBubble : Theme.accentStrong
            borderColor: pageRoot.loggedIn ? Theme.border : Theme.accent
            borderWidth: 1
            interactionCallback: pageRoot.interactionCallback
            onClicked: {
                if (pageRoot.loggedIn) {
                    pageRoot.closeSearch()
                    pageRoot.logout()
                } else {
                    pageRoot.openLogin()
                }
            }
        }
    }

    // ---------------- song list card / empty states ----------------
    Rectangle {
        id: listCard
        x: 84; y: 86; width: 792; height: 136; radius: 14
        color: Theme.surface
        border.width: 1
        border.color: Theme.border
        clip: true

        ListView {
            id: songsList
            anchors.fill: parent
            anchors.topMargin: 5
            anchors.bottomMargin: 5
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            visible: songsModel.count > 0
            clip: true
            spacing: 0
            boundsBehavior: Flickable.StopAtBounds
            model: songsModel

            delegate: Rectangle {
                id: songRow
                width: songsList.width
                height: 42
                radius: 9
                property bool selected: model.songId === pageRoot.currentSongId
                color: selected ? Theme.accentSoft : (rowMouse.pressed ? "#F5F1E9" : "transparent")

                // play chip (pause bars while this row is playing)
                Rectangle {
                    x: 8; y: 7; width: 28; height: 28; radius: 9
                    color: songRow.selected ? Theme.accent : Theme.surfaceAlt
                    AppIcon {
                        anchors.centerIn: parent
                        visible: !(songRow.selected && pageRoot.isPlaying)
                        name: "play"
                        tone: songRow.selected ? "white" : "mutedWarm"
                        iconSize: 13
                    }
                    Row {
                        visible: songRow.selected && pageRoot.isPlaying
                        anchors.centerIn: parent
                        spacing: 3
                        Rectangle { width: 3; height: 11; radius: 1.5; color: "white" }
                        Rectangle { width: 3; height: 11; radius: 1.5; color: "white" }
                    }
                }

                Text {
                    x: 46; y: 4; width: parent.width - 46 - 64; height: 18
                    text: model.name.length > 0 ? model.name : "未知歌曲"
                    color: songRow.selected ? Theme.accentStrong : Theme.text
                    font.family: pageRoot.uiFont
                    font.pixelSize: 13
                    font.bold: true
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }

                Text {
                    x: 46; y: 21; width: parent.width - 46 - 64; height: 14
                    text: model.artist.length > 0 ? model.artist : "未知歌手"
                    color: songRow.selected ? Theme.accentStrong : Theme.textSecondary
                    font.family: pageRoot.uiFont
                    font.pixelSize: 10
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }

                Text {
                    x: parent.width - 58; y: 0; width: 44; height: 42
                    text: pageRoot.fmtDuration(model.duration)
                    color: songRow.selected ? Theme.accentStrong : Theme.textMuted
                    font.family: pageRoot.uiFont
                    font.pixelSize: 10
                    horizontalAlignment: Text.AlignRight
                    verticalAlignment: Text.AlignVCenter
                }

                Rectangle {
                    visible: !songRow.selected && index < songsModel.count - 1
                    x: 46; y: parent.height - 1
                    width: parent.width - 54; height: 1
                    color: Theme.border
                    opacity: 0.7
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    onPressed: pageRoot.notifyInteraction()
                    onClicked: pageRoot.playSongData(model.songId, model.name, model.artist, model.duration)
                }
            }
        }

        // slim scroll indicator for long result sets
        Item {
            visible: songsList.visible && songsList.contentHeight > songsList.height + 1
            x: listCard.width - 9
            y: 7
            width: 3
            height: listCard.height - 14
            property real maxScroll: Math.max(1, songsList.contentHeight - songsList.height)
            property real thumbH: Math.max(22, height * songsList.height / Math.max(1, songsList.contentHeight))
            property real ratio: Math.max(0, Math.min(1, songsList.contentY / maxScroll))
            Rectangle {
                width: 3
                height: parent.thumbH
                radius: 1.5
                y: parent.ratio * (parent.height - parent.thumbH)
                color: Theme.borderStrong
            }
        }

        // empty / loading / error state
        Item {
            id: emptyState
            anchors.fill: parent
            visible: songsModel.count === 0

            property bool idle: !pageRoot.searching && !pageRoot.hasSearched
            property bool failed: pageRoot.searchFailed

            Rectangle {
                x: (emptyState.width - 36) / 2
                y: emptyState.idle ? 28 : 30
                width: 36; height: 36; radius: 11
                color: emptyState.idle || pageRoot.searching
                       ? Theme.accentSoft
                       : (emptyState.failed ? "#FBEDE8" : Theme.surfaceAlt)
                AppIcon {
                    anchors.centerIn: parent
                    name: pageRoot.searching ? "search"
                          : (emptyState.failed ? "circle-help" : (emptyState.idle ? "music" : "search"))
                    tone: (emptyState.failed || emptyState.idle || pageRoot.searching) ? "claudeDark" : "mutedWarm"
                    iconSize: 18
                }
            }

            Text {
                x: 20
                y: emptyState.idle ? 72 : 76
                width: emptyState.width - 40; height: 22
                text: pageRoot.searching
                      ? "正在搜索…"
                      : (emptyState.failed
                         ? pageRoot.searchStatus
                         : (emptyState.idle ? "搜索一首歌开始" : "没有找到歌曲，换个关键词试试"))
                color: emptyState.failed ? Theme.danger : (emptyState.idle ? Theme.text : Theme.textSecondary)
                font.family: pageRoot.uiFont
                font.pixelSize: emptyState.idle ? 15 : 13
                font.bold: emptyState.idle || emptyState.failed
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }

        }
    }

    // ---------------- now playing bar ----------------
    Rectangle {
        id: playerBar
        x: 84; y: 228; width: 792; height: 54; radius: 14
        color: Theme.surface
        border.width: 1
        border.color: Theme.border

        Rectangle {
            x: 10; y: 9; width: 36; height: 36; radius: 10
            color: pageRoot.hasSong ? Theme.accentSoft : Theme.surfaceAlt
            border.width: 1
            border.color: pageRoot.hasSong ? "#F0DCD2" : Theme.border
            AppIcon {
                anchors.centerIn: parent
                name: "music"
                tone: pageRoot.hasSong ? "claudeDark" : "mutedWarm"
                iconSize: 18
            }
        }

        Text {
            x: 56; y: 5; width: 490; height: 17
            text: pageRoot.hasSong
                  ? (pageRoot.currentTitle.length > 0 ? pageRoot.currentTitle : "未知歌曲")
                  : "未在播放"
            color: pageRoot.hasSong ? Theme.text : Theme.textSecondary
            font.family: pageRoot.uiFont
            font.pixelSize: 13
            font.bold: pageRoot.hasSong
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        Text {
            x: 56; y: 22; width: 490; height: 13
            text: pageRoot.hasSong
                  ? (pageRoot.currentArtist.length > 0 ? pageRoot.currentArtist : "未知歌手")
                  : "搜索一首歌，点击即可开始播放"
            color: pageRoot.hasSong ? Theme.textSecondary : Theme.textMuted
            font.family: pageRoot.uiFont
            font.pixelSize: 10
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        Rectangle {
            x: 56; y: 40; width: 5; height: 5; radius: 3
            color: pageRoot.audioStatusColor()
        }
        Text {
            x: 65; y: 35; width: 480; height: 14
            text: pageRoot.hasSong ? pageRoot.audioStatus : "未播放"
            color: pageRoot.audioStatusColor()
            font.family: pageRoot.uiFont
            font.pixelSize: 10
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        // existing VolumeControl (restyled globally by root); label/% opens keypad
        VolumeControl {
            id: volumeControl
            x: 564; y: 13; width: 174; height: 28
            uiFont: pageRoot.uiFont
            interactionCallback: pageRoot.interactionCallback
            active: pageRoot.visible
            onKeypadRequested: volumeKeypad.open(volumeControl.volume)
        }

        // play / pause
        Rectangle {
            id: playButton
            x: 746; y: 9; width: 36; height: 36; radius: 18
            color: !pageRoot.hasSong
                   ? Theme.userBubble
                   : (playMouse.pressed ? Theme.accentStrong : Theme.accent)
            opacity: pageRoot.hasSong ? 1.0 : 0.55

            AppIcon {
                anchors.centerIn: parent
                visible: !(pageRoot.hasSong && pageRoot.isPlaying)
                name: "play"
                tone: pageRoot.hasSong ? "white" : "mutedWarm"
                iconSize: 15
            }
            Row {
                visible: pageRoot.hasSong && pageRoot.isPlaying
                anchors.centerIn: parent
                spacing: 4
                Rectangle { width: 3; height: 12; radius: 1.5; color: "white" }
                Rectangle { width: 3; height: 12; radius: 1.5; color: "white" }
            }
            MouseArea {
                id: playMouse
                anchors.fill: parent
                onPressed: pageRoot.notifyInteraction()
                onClicked: pageRoot.togglePlay()
            }
        }
    }

    // ---------------- shared full-screen input sheet for search (960x288) ----------------
    InputSheet {
        id: inputSheet
        x: 0; y: 0; width: 960; height: 288; z: 100
        visible: false
        uiFont: pageRoot.uiFont
        interactionCallback: pageRoot.interactionCallback
        placeholder: "输入歌名或歌手…"
        sendLabel: "搜索"
        busy: pageRoot.searching
        onSubmitted: function(text) { pageRoot.onSearchSubmitted(text) }
        onCloseRequested: pageRoot.notifyInteraction()
    }

    // ---------------- overlays (shared; restyled globally by root) ----------------
    QrLoginOverlay {
        id: loginOverlay
        service: "netease"
        uiFont: pageRoot.uiFont
        interactionCallback: pageRoot.interactionCallback
        onFinishedWithLogin: function(nickname) {
            pageRoot.loggedIn = true
            pageRoot.nickname = nickname || ""
        }
    }

    VolumeKeypad {
        id: volumeKeypad
        uiFont: pageRoot.uiFont
        interactionCallback: pageRoot.interactionCallback
        onApplied: volumeControl.refresh()
    }
}
