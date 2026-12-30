import QtQuick 2.12
import "Theme.js" as Theme

// F6 Agent OS — 哔哩哔哩 page, compact 960x288 (Claude warm/light).
//
// Shell: compact Chrome = rail 64 + topbar 40; content area x=64..960, y=40..288.
// Hardware video plane (player mode):
//   logical video area (72, 46, 426, 240) -> physical rect <142,462,240,426>
//   passed to media_server as /bili/video/play?bvid=...&rect=142,462,240,426
//   (silent: true appends &mute=1).  kmssink renders ABOVE QML, so the control
//   panel lives outside the video rect at x=512..952, y=46..286.
Item {
    id: pageRoot
    width: 960
    height: 288

    // ---- Agent OS page contract ----
    property bool hideMedia: false
    property string bgSpec: "color:#F7F6F1"
    // Test-only: keep the video pipeline silent while exercising the player UI.
    property bool silent: false
    signal navigateRequested(int page)
    signal stockRequested()

    // ---- legacy compatibility (old launcher / old harnesses) ----
    property string uiFont: Theme.font
    property var interactionCallback: null
    signal backRequested()

    // ---- local warm tints (beyond Theme.js) ----
    property color sageSoft: "#EDF3EC"
    property color amberSoft: "#FBF2E2"
    property color dangerSoft: "#FBEAEA"
    property color accentPress: "#EFDCD2"
    property color thumbFallback: "#F2EDE4"

    // ---------------- state (preserved from old page) ----------------
    property bool loggedIn: false
    property string nickname: ""
    property int loginSerial: 0

    ListModel { id: videosModel }
    ListModel { id: usersModel }
    ListModel { id: spaceVideosModel }

    property bool searching: false
    property bool videoSearched: false
    property bool userSearched: false
    property int searchSerial: 0
    property string searchType: "video"      // "video" or "user"
    property string videoSearchStatus: ""
    property string userStatus: ""
    property string videoKeyword: ""
    property string userKeyword: ""
    property int videosPage: 0
    property int videosTotal: 0
    property bool videosHasMore: false
    property int usersPage: 0
    property int usersTotal: 0
    property bool usersHasMore: false

    property string mode: "search"           // "search", "space" or "player"
    property string currentUid: ""
    property string currentUname: ""
    property string currentUserSign: ""
    property int currentUserFans: 0
    property int currentUserVideos: 0
    property string spaceStatus: ""
    property bool spaceLoaded: false
    property int spacePage: 0
    property int spaceTotal: 0
    property bool spaceHasMore: false
    property bool loadingMore: false
    property int moreSerial: 0

    property string playerSourceMode: "search"
    property string currentBvid: ""
    property string currentTitle: ""
    property string currentArtist: ""
    property string currentDesc: ""
    property int currentDuration: 0
    property string videoStatus: ""
    property bool videoLoading: false
    property bool videoPlaying: false
    property bool videoPaused: false
    property int playSerial: 0

    // ---------------- helpers ----------------

    function notifyInteraction() {
        if (interactionCallback)
            interactionCallback()
    }

    function fmtDuration(sec) {
        var s = Math.max(0, Math.floor(sec || 0))
        var m = Math.floor(s / 60)
        var r = s % 60
        return m + ":" + (r < 10 ? "0" : "") + r
    }

    function fmtCount(n) {
        n = Number(n || 0)
        if (n >= 100000000)
            return (n / 100000000).toFixed(1) + "亿"
        if (n >= 10000)
            return (n / 10000).toFixed(1) + "万"
        return String(n)
    }

    function isErrorText(s) {
        if (!s)
            return false
        return s.indexOf("失败") >= 0 || s.indexOf("错误") >= 0 || s.indexOf("超时") >= 0 || s.indexOf("缺少") >= 0
    }

    function statusTone(s) {
        if (pageRoot.isErrorText(s))
            return "danger"
        if (s.indexOf("找到") >= 0 || s.indexOf("已加载") >= 0 || s.indexOf("共 ") >= 0)
            return "sage"
        if (s.indexOf("正在") >= 0 || s.indexOf("加载") >= 0 || s.indexOf("等待") >= 0)
            return "amber"
        return "neutral"
    }

    function statusDotColor(s) {
        var t = pageRoot.statusTone(s)
        if (t === "danger") return Theme.danger
        if (t === "amber") return Theme.amber
        if (t === "sage") return Theme.sage
        return Theme.borderStrong
    }

    function statusTextColor(s) {
        var t = pageRoot.statusTone(s)
        if (t === "danger") return Theme.danger
        if (t === "amber") return Theme.amber
        return Theme.textSecondary
    }

    function searchStatusText() {
        if (pageRoot.searching)
            return "正在搜索…"
        var s = pageRoot.searchType === "user" ? pageRoot.userStatus : pageRoot.videoSearchStatus
        if (s && s.length > 0)
            return s
        return pageRoot.searchType === "user" ? "输入 UP 主名称开始搜索" : "输入关键词开始搜索"
    }

    function spaceMeta() {
        var parts = []
        if (pageRoot.currentUserFans > 0 || pageRoot.currentUserVideos > 0) {
            parts.push("粉丝 " + pageRoot.fmtCount(pageRoot.currentUserFans))
            parts.push("视频 " + pageRoot.currentUserVideos)
        }
        if (pageRoot.currentUserSign.length > 0)
            parts.push(pageRoot.currentUserSign)
        return parts.join("  ·  ")
    }

    function initialOf(name) {
        var s = String(name || "").trim()
        return s.length > 0 ? s.charAt(0).toUpperCase() : "UP"
    }

    function resolvePic(pic) {
        var p = String(pic || "")
        if (p.length === 0)
            return ""
        if (p.indexOf("//") === 0)
            p = "https:" + p
        else if (p.indexOf("http://") === 0)
            p = "https://" + p.substring(7)
        // Compact cards only need a tiny thumbnail (~6-11KB) so covers arrive
        // quickly over the pen's WiFi; the warm fallback tile covers the gap.
        if (p.indexOf("hdslb.com") >= 0 && p.indexOf("@") < 0)
            p += "@240w_135h_1c.jpg"
        return p
    }

    function footerHint() {
        if (pageRoot.mode === "space") {
            if (pageRoot.currentHasMore())
                return "UP 主投稿每页 30 个 · 上下滑动浏览"
            if (spaceVideosModel.count > 0)
                return "已加载全部 " + spaceVideosModel.count + " 个视频"
            return ""
        }
        if (pageRoot.searchType === "user") {
            if (pageRoot.currentHasMore())
                return "UP 主每页 50 位 · 上下滑动浏览"
            if (usersModel.count > 0)
                return "已加载全部 " + usersModel.count + " 位 UP 主"
            return ""
        }
        if (pageRoot.currentHasMore())
            return "视频每页 50 个 · 上下滑动浏览"
        if (videosModel.count > 0)
            return "已加载全部 " + videosModel.count + " 个视频"
        return ""
    }

    function authorLine() {
        var a = pageRoot.currentArtist.length > 0 ? pageRoot.currentArtist : "未知 UP 主"
        if (pageRoot.currentDuration > 0)
            return a + "  ·  " + pageRoot.fmtDuration(pageRoot.currentDuration)
        return a
    }

    function playerPillText() {
        if (pageRoot.videoLoading)
            return "正在连接视频…"
        if (pageRoot.videoStatus.length > 0)
            return pageRoot.videoStatus
        return "准备播放"
    }

    function playerPillBg() {
        if (pageRoot.videoLoading) return pageRoot.amberSoft
        if (pageRoot.isErrorText(pageRoot.videoStatus)) return pageRoot.dangerSoft
        if (pageRoot.videoPaused) return pageRoot.amberSoft
        if (pageRoot.videoPlaying) return pageRoot.sageSoft
        return Theme.surfaceAlt
    }

    function playerPillFg() {
        if (pageRoot.videoLoading) return Theme.amber
        if (pageRoot.isErrorText(pageRoot.videoStatus)) return Theme.danger
        if (pageRoot.videoPaused) return Theme.amber
        if (pageRoot.videoPlaying) return Theme.sage
        return Theme.textSecondary
    }

    function currentHasMore() {
        if (pageRoot.mode === "space")
            return pageRoot.spaceHasMore
        if (pageRoot.mode === "search") {
            if (pageRoot.searchType === "user")
                return pageRoot.usersHasMore
            return pageRoot.videosHasMore
        }
        return false
    }

    // ---------------- login (unchanged semantics) ----------------

    function checkLogin() {
        if (!visible)
            return
        var serial = ++loginSerial
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/bili/me", true)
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
        xhr.open("GET", "http://127.0.0.1:8766/bili/logout", true)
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

    // ---------------- search (full-screen compact InputSheet) ----------------

    function openSearchSheet() {
        if (pageRoot.mode === "player")
            return
        var q
        var ph
        if (pageRoot.mode === "space") {
            q = pageRoot.videoKeyword
            ph = "搜索视频关键词…"
        } else if (pageRoot.searchType === "user") {
            q = pageRoot.userKeyword
            ph = "搜索 UP 主名称…"
        } else {
            q = pageRoot.videoKeyword
            ph = "搜索视频关键词…"
        }
        inputSheet.setInput(q || "")
        inputSheet.show(ph, "搜索")
        inputSheet.busy = pageRoot.searching || pageRoot.loadingMore
        pageRoot.notifyInteraction()
    }

    function setSearchType(t) {
        if (pageRoot.mode !== "search" || pageRoot.searching || pageRoot.loadingMore || pageRoot.searchType === t)
            return
        pageRoot.searchType = t
        if (inputSheet.visible) {
            var q = t === "user" ? pageRoot.userKeyword : pageRoot.videoKeyword
            inputSheet.setInput(q || "")
            inputSheet.show(t === "user" ? "搜索 UP 主名称…" : "搜索视频关键词…", "搜索")
            inputSheet.busy = pageRoot.searching || pageRoot.loadingMore
        }
        pageRoot.notifyInteraction()
    }

    function search(keyword) {
        var q = (keyword || "").trim()
        if (q.length === 0 || pageRoot.mode === "player")
            return
        if (pageRoot.mode === "space") {
            pageRoot.mode = "search"
            pageRoot.searchType = "video"
        }
        if (pageRoot.searching || pageRoot.loadingMore)
            return
        inputSheet.hide()
        var serial = ++pageRoot.searchSerial
        pageRoot.moreSerial++
        pageRoot.searching = true
        pageRoot.loadingMore = false
        inputSheet.busy = true
        if (pageRoot.searchType === "user") {
            pageRoot.userSearched = false
            pageRoot.userStatus = "正在搜索…"
            pageRoot.userKeyword = q
            pageRoot.usersPage = 0
            pageRoot.usersHasMore = false
            usersModel.clear()
            usersGrid.contentY = 0
            var xu = new XMLHttpRequest()
            xu.open("GET", "http://127.0.0.1:8766/bili/search/users?keyword=" + encodeURIComponent(q) + "&page=1", true)
            xu.timeout = 45000
            xu.onreadystatechange = function() {
                if (xu.readyState !== XMLHttpRequest.DONE)
                    return
                if (serial !== pageRoot.searchSerial)
                    return
                pageRoot.searching = false
                inputSheet.busy = false
                pageRoot.userSearched = true
                var j = null
                try { j = JSON.parse(xu.responseText) } catch (e) {}
                if (xu.status === 200 && j && j.ok) {
                    var arr = j.users || []
                    for (var i = 0; i < arr.length; i++) {
                        var u = arr[i]
                        usersModel.append({
                            "uid": String(u.mid || ""),
                            "name": u.name || "",
                            "sign": u.sign || "",
                            "fans": u.fans || 0,
                            "videos": u.videos || 0,
                            "pic": u.pic || ""
                        })
                    }
                    pageRoot.usersPage = j.page || 1
                    pageRoot.usersTotal = j.total || 0
                    pageRoot.usersHasMore = !!j.has_more
                    pageRoot.userStatus = usersModel.count > 0 ? ("找到 " + pageRoot.usersTotal + " 位 UP 主 · 已加载 " + usersModel.count) : "没有找到 UP 主"
                } else {
                    pageRoot.userStatus = (j && j.error) ? j.error : "UP 主搜索失败"
                }
            }
            xu.onerror = function() {
                if (serial !== pageRoot.searchSerial) return
                pageRoot.searching = false
                inputSheet.busy = false
                pageRoot.userSearched = true
                pageRoot.userStatus = "网络错误，请检查 WiFi"
            }
            xu.ontimeout = function() {
                if (serial !== pageRoot.searchSerial) return
                pageRoot.searching = false
                inputSheet.busy = false
                pageRoot.userSearched = true
                pageRoot.userStatus = "搜索超时，请重试"
            }
            xu.send()
        } else {
            pageRoot.videoSearched = false
            pageRoot.videoSearchStatus = "正在搜索…"
            pageRoot.videoKeyword = q
            pageRoot.videosPage = 0
            pageRoot.videosHasMore = false
            videosModel.clear()
            videosGrid.contentY = 0
            var xv = new XMLHttpRequest()
            xv.open("GET", "http://127.0.0.1:8766/bili/search?keyword=" + encodeURIComponent(q) + "&page=1", true)
            xv.timeout = 45000
            xv.onreadystatechange = function() {
                if (xv.readyState !== XMLHttpRequest.DONE)
                    return
                if (serial !== pageRoot.searchSerial)
                    return
                pageRoot.searching = false
                inputSheet.busy = false
                pageRoot.videoSearched = true
                var j = null
                try { j = JSON.parse(xv.responseText) } catch (e) {}
                if (xv.status === 200 && j && j.ok) {
                    var arr = j.videos || []
                    for (var i = 0; i < arr.length; i++)
                        videosModel.append(arr[i])
                    pageRoot.videosPage = j.page || 1
                    pageRoot.videosTotal = j.total || 0
                    pageRoot.videosHasMore = !!j.has_more
                    pageRoot.videoSearchStatus = videosModel.count > 0 ? ("找到 " + pageRoot.videosTotal + " 个视频 · 已加载 " + videosModel.count) : "没有找到视频"
                } else {
                    pageRoot.videoSearchStatus = (j && j.error) ? j.error : "视频搜索失败"
                }
            }
            xv.onerror = function() {
                if (serial !== pageRoot.searchSerial) return
                pageRoot.searching = false
                inputSheet.busy = false
                pageRoot.videoSearched = true
                pageRoot.videoSearchStatus = "网络错误，请检查 WiFi"
            }
            xv.ontimeout = function() {
                if (serial !== pageRoot.searchSerial) return
                pageRoot.searching = false
                inputSheet.busy = false
                pageRoot.videoSearched = true
                pageRoot.videoSearchStatus = "搜索超时，请重试"
            }
            xv.send()
        }
        notifyInteraction()
    }

    function requestMore(url, kind) {
        var serial = ++pageRoot.moreSerial
        pageRoot.loadingMore = true
        inputSheet.busy = true
        notifyInteraction()
        var xhr = new XMLHttpRequest()
        xhr.open("GET", url, true)
        xhr.timeout = 45000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            if (serial !== pageRoot.moreSerial)
                return
            pageRoot.loadingMore = false
            inputSheet.busy = false
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                if (kind === "space") {
                    var sv = j.videos || []
                    for (var i = 0; i < sv.length; i++)
                        spaceVideosModel.append(sv[i])
                    pageRoot.spacePage = j.page || 1
                    pageRoot.spaceTotal = j.total || 0
                    pageRoot.spaceHasMore = !!j.has_more
                    pageRoot.spaceLoaded = true
                    pageRoot.spaceStatus = "UP 主：" + pageRoot.currentUname + " · 共 " + pageRoot.spaceTotal + " 个视频 · 已加载 " + spaceVideosModel.count
                } else if (kind === "user") {
                    var us = j.users || []
                    for (var i = 0; i < us.length; i++) {
                        var u = us[i]
                        usersModel.append({
                            "uid": String(u.mid || ""),
                            "name": u.name || "",
                            "sign": u.sign || "",
                            "fans": u.fans || 0,
                            "videos": u.videos || 0,
                            "pic": u.pic || ""
                        })
                    }
                    pageRoot.usersPage = j.page || 1
                    pageRoot.usersTotal = j.total || 0
                    pageRoot.usersHasMore = !!j.has_more
                    pageRoot.userStatus = "找到 " + pageRoot.usersTotal + " 位 UP 主 · 已加载 " + usersModel.count
                } else {
                    var vi = j.videos || []
                    for (var i = 0; i < vi.length; i++)
                        videosModel.append(vi[i])
                    pageRoot.videosPage = j.page || 1
                    pageRoot.videosTotal = j.total || 0
                    pageRoot.videosHasMore = !!j.has_more
                    pageRoot.videoSearchStatus = "找到 " + pageRoot.videosTotal + " 个视频 · 已加载 " + videosModel.count
                }
            } else {
                var err = (j && j.error) ? j.error : "加载失败，请稍后重试"
                if (kind === "space")
                    pageRoot.spaceStatus = err
                else if (kind === "user")
                    pageRoot.userStatus = err
                else
                    pageRoot.videoSearchStatus = err
            }
        }
        xhr.onerror = function() {
            if (serial !== pageRoot.moreSerial) return
            pageRoot.loadingMore = false
            inputSheet.busy = false
            if (kind === "space") pageRoot.spaceStatus = "网络错误，请检查 WiFi"
            else if (kind === "user") pageRoot.userStatus = "网络错误，请检查 WiFi"
            else pageRoot.videoSearchStatus = "网络错误，请检查 WiFi"
        }
        xhr.ontimeout = function() {
            if (serial !== pageRoot.moreSerial) return
            pageRoot.loadingMore = false
            inputSheet.busy = false
            if (kind === "space") pageRoot.spaceStatus = "加载超时，请重试"
            else if (kind === "user") pageRoot.userStatus = "加载超时，请重试"
            else pageRoot.videoSearchStatus = "加载超时，请重试"
        }
        xhr.send()
    }

    function loadMore() {
        if (pageRoot.loadingMore || pageRoot.searching)
            return
        if (pageRoot.mode === "space") {
            if (!pageRoot.spaceHasMore) return
            requestMore("http://127.0.0.1:8766/bili/user/videos?mid=" + encodeURIComponent(pageRoot.currentUid) + "&page=" + (pageRoot.spacePage + 1), "space")
        } else if (pageRoot.mode === "search") {
            if (pageRoot.searchType === "user") {
                if (!pageRoot.usersHasMore) return
                requestMore("http://127.0.0.1:8766/bili/search/users?keyword=" + encodeURIComponent(pageRoot.userKeyword) + "&page=" + (pageRoot.usersPage + 1), "user")
            } else {
                if (!pageRoot.videosHasMore) return
                requestMore("http://127.0.0.1:8766/bili/search?keyword=" + encodeURIComponent(pageRoot.videoKeyword) + "&page=" + (pageRoot.videosPage + 1), "video")
            }
        }
    }

    function openUser(uid, name, sign, fans, videos) {
        if (pageRoot.mode === "player")
            return
        pageRoot.searchSerial++
        pageRoot.moreSerial++
        pageRoot.searching = false
        pageRoot.loadingMore = false
        inputSheet.cancelVoice()
        inputSheet.hide()
        inputSheet.busy = false
        pageRoot.mode = "space"
        pageRoot.currentUid = String(uid)
        pageRoot.currentUname = name || ""
        pageRoot.currentUserSign = sign || ""
        pageRoot.currentUserFans = fans || 0
        pageRoot.currentUserVideos = videos || 0
        spaceVideosModel.clear()
        spaceGrid.contentY = 0
        pageRoot.spacePage = 0
        pageRoot.spaceTotal = 0
        pageRoot.spaceHasMore = false
        pageRoot.spaceLoaded = false
        pageRoot.spaceStatus = "正在加载 UP 主视频…"
        pageRoot.notifyInteraction()
        pageRoot.requestMore("http://127.0.0.1:8766/bili/user/videos?mid=" + encodeURIComponent(pageRoot.currentUid) + "&page=1", "space")
    }

    function backToUserSearch() {
        pageRoot.moreSerial++
        pageRoot.loadingMore = false
        pageRoot.searching = false
        inputSheet.busy = false
        inputSheet.cancelVoice()
        inputSheet.hide()
        pageRoot.mode = "search"
        pageRoot.searchType = "user"
        pageRoot.notifyInteraction()
    }

    // ---------------- player logic (unchanged semantics) ----------------

    function sendVideoStop() {
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/bili/video/stop", true)
        xhr.timeout = 30000
        xhr.onreadystatechange = function() {}
        xhr.onerror = function() {}
        xhr.ontimeout = function() {}
        xhr.send()
    }

    // Hardware kmssink plane = physical rect <142,462,240,426>.
    // Helper keeps `videoflip method=counterclockwise`; `silent` appends mute=1.
    function playUrl(bvid) {
        return "http://127.0.0.1:8766/bili/video/play?bvid=" + encodeURIComponent(bvid)
             + "&rect=142,462,240,426" + (pageRoot.silent ? "&mute=1" : "")
    }

    function startVideo(bvid, title, author) {
        if (!bvid || bvid.length === 0 || pageRoot.videoLoading)
            return
        pageRoot.playerSourceMode = pageRoot.mode
        loginOverlay.close()
        inputSheet.cancelVoice()
        inputSheet.hide()
        inputSheet.busy = false
        pageRoot.mode = "player"
        pageRoot.videoLoading = true
        pageRoot.videoPlaying = false
        pageRoot.videoPaused = false
        pageRoot.currentBvid = bvid
        pageRoot.currentTitle = title || ""
        pageRoot.currentArtist = author || ""
        pageRoot.currentDesc = ""
        pageRoot.currentDuration = 0
        pageRoot.videoStatus = "正在连接视频（360P）…"
        var serial = ++pageRoot.playSerial
        notifyInteraction()

        var xhr = new XMLHttpRequest()
        xhr.open("GET", pageRoot.playUrl(bvid), true)
        xhr.timeout = 90000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (serial !== pageRoot.playSerial) {
                if (j && j.ok)
                    pageRoot.sendVideoStop()
                return
            }
            pageRoot.videoLoading = false
            if (xhr.status === 200 && j && j.ok) {
                pageRoot.videoPlaying = true
                pageRoot.videoPaused = false
                pageRoot.currentTitle = j.title || pageRoot.currentTitle
                pageRoot.currentArtist = j.author || pageRoot.currentArtist
                pageRoot.currentDesc = j.desc || ""
                pageRoot.currentDuration = j.duration || 0
                pageRoot.videoStatus = "播放中"
            } else {
                pageRoot.videoPlaying = false
                pageRoot.videoStatus = (j && j.error) ? j.error : "视频播放失败"
            }
        }
        xhr.onerror = function() {
            if (serial !== pageRoot.playSerial) return
            pageRoot.videoLoading = false
            pageRoot.videoPlaying = false
            pageRoot.videoStatus = "网络错误，视频请求失败"
        }
        xhr.ontimeout = function() {
            if (serial !== pageRoot.playSerial) return
            pageRoot.videoLoading = false
            pageRoot.videoPlaying = false
            pageRoot.videoStatus = "视频请求超时"
        }
        xhr.send()
    }

    function pauseVideo() {
        if (!pageRoot.videoPlaying || pageRoot.videoPaused) return
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/bili/video/pause", true)
        xhr.timeout = 10000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                pageRoot.videoPaused = true
                pageRoot.videoStatus = "已暂停"
            } else {
                pageRoot.videoStatus = (j && j.error) ? j.error : "暂停失败"
            }
        }
        xhr.onerror = function() { pageRoot.videoStatus = "暂停失败" }
        xhr.ontimeout = function() { pageRoot.videoStatus = "暂停失败" }
        xhr.send()
        notifyInteraction()
    }

    function resumeVideo() {
        if (!pageRoot.videoPlaying || !pageRoot.videoPaused) return
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8766/bili/video/resume", true)
        xhr.timeout = 10000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                pageRoot.videoPaused = false
                pageRoot.videoStatus = "播放中"
            } else {
                pageRoot.videoStatus = (j && j.error) ? j.error : "继续播放失败"
            }
        }
        xhr.onerror = function() { pageRoot.videoStatus = "继续播放失败" }
        xhr.ontimeout = function() { pageRoot.videoStatus = "继续播放失败" }
        xhr.send()
        notifyInteraction()
    }

    function togglePause() {
        if (pageRoot.videoPaused)
            pageRoot.resumeVideo()
        else
            pageRoot.pauseVideo()
    }

    function backToSearch() {
        var target = pageRoot.playerSourceMode
        pageRoot.playSerial++
        pageRoot.videoLoading = false
        pageRoot.videoPlaying = false
        pageRoot.videoPaused = false
        pageRoot.videoStatus = ""
        pageRoot.currentBvid = ""
        pageRoot.currentTitle = ""
        pageRoot.currentArtist = ""
        pageRoot.currentDesc = ""
        pageRoot.currentDuration = 0
        pageRoot.sendVideoStop()
        pageRoot.mode = target
        pageRoot.notifyInteraction()
    }

    function leavePage() {
        if (pageRoot.mode === "player") {
            pageRoot.backToSearch()
            return
        }
        inputSheet.cancelVoice()
        inputSheet.hide()
        inputSheet.busy = false
        loginOverlay.close()
        pageRoot.backRequested()
    }

    function openVolumeKeypad() {
        volumeKeypad.open(playerVolume.volume)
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
            pageRoot.videoLoading = false
            pageRoot.videoPlaying = false
            pageRoot.videoPaused = false
            pageRoot.videoStatus = ""
            pageRoot.sendVideoStop()
            pageRoot.mode = "search"
            pageRoot.searchSerial++
            pageRoot.moreSerial++
            pageRoot.searching = false
            pageRoot.loadingMore = false
            inputSheet.busy = false
            inputSheet.cancelVoice()
            inputSheet.hide()
            loginOverlay.close()
            volumeKeypad.close()
            pageRoot.currentBvid = ""
        }
    }

    onModeChanged: {
        if (mode !== "player")
            volumeKeypad.close()
        else
            inputSheet.hide()
    }

    // =====================================================================
    //  Background: full-page warm paper (before content + Chrome)
    // =====================================================================
    // =====================================================================
    //  SEARCH / UP SPACE MODE  (content x=64..960, y=40..288)
    // =====================================================================
    Item {
        id: searchLayer
        visible: pageRoot.mode !== "player"
        anchors.fill: parent

        // ---- back to UP 主 search (space mode only) ----
        AppButton {
            visible: pageRoot.mode === "space"
            x: 76
            y: 50
            width: 112
            height: 38
            text: "返回 UP 主"
            iconName: "arrow-left"
            iconTone: "claudeDark"
            iconSize: 13
            baseColor: Theme.surface
            pressedColor: Theme.accentSoft
            borderColor: Theme.border
            borderWidth: 1
            textColor: Theme.text
            textPixelSize: 12
            radius: 12
            interactionCallback: pageRoot.interactionCallback
            onClicked: pageRoot.backToUserSearch()
        }

        // ---- search pill (opens full-screen compact InputSheet) ----
        Rectangle {
            id: searchPill
            x: pageRoot.mode === "space" ? 200 : 76
            y: 50
            width: pageRoot.mode === "space" ? 480 : 464
            height: 38
            radius: 19
            color: pillMouse.pressed ? Theme.surfaceAlt : Theme.surface
            border.width: 1
            border.color: inputSheet.visible ? Theme.accent : Theme.border

            property string currentQuery: pageRoot.mode === "space" ? pageRoot.videoKeyword
                                          : (pageRoot.searchType === "user" ? pageRoot.userKeyword : pageRoot.videoKeyword)
            property string queryPlaceholder: pageRoot.mode === "space"
                                              ? "搜索视频关键词…"
                                              : (pageRoot.searchType === "user" ? "搜索 UP 主名称…" : "搜索视频关键词…")

            AppIcon {
                x: 14
                y: 12
                name: "search"
                tone: "mutedWarm"
                iconSize: 14
            }

            Text {
                x: 36
                y: 0
                width: searchPill.width - 78
                height: 38
                verticalAlignment: Text.AlignVCenter
                text: searchPill.currentQuery.length > 0 ? searchPill.currentQuery : searchPill.queryPlaceholder
                color: searchPill.currentQuery.length > 0 ? Theme.text : Theme.textMuted
                font.family: Theme.font
                font.pixelSize: 13
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }

            Rectangle {
                x: searchPill.width - 36
                y: 6
                width: 26
                height: 26
                radius: 13
                color: Theme.accent
                AppIcon {
                    anchors.centerIn: parent
                    name: "search"
                    tone: "white"
                    iconSize: 12
                }
            }

            MouseArea {
                id: pillMouse
                anchors.fill: parent
                onClicked: {
                    pageRoot.notifyInteraction()
                    pageRoot.openSearchSheet()
                }
            }
        }

        // ---- tabs: 视频 / UP 主 ----
        Rectangle {
            visible: pageRoot.mode === "search"
            x: 552
            y: 50
            width: 124
            height: 38
            radius: 12
            color: Theme.surface
            border.width: 1
            border.color: Theme.border
            opacity: (pageRoot.searching || pageRoot.loadingMore) ? 0.55 : 1

            Rectangle {
                x: 3
                y: 3
                width: 57
                height: 32
                radius: 9
                color: pageRoot.searchType === "video" ? Theme.accentSoft : "transparent"

                Row {
                    anchors.centerIn: parent
                    spacing: 3
                    AppIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "play"
                        tone: pageRoot.searchType === "video" ? "claudeDark" : "mutedWarm"
                        iconSize: 11
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "视频"
                        color: pageRoot.searchType === "video" ? Theme.accentStrong : Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: 12
                        font.bold: pageRoot.searchType === "video"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !pageRoot.searching && !pageRoot.loadingMore
                    onClicked: pageRoot.setSearchType("video")
                }
            }

            Rectangle {
                x: 64
                y: 3
                width: 57
                height: 32
                radius: 9
                color: pageRoot.searchType === "user" ? Theme.accentSoft : "transparent"

                Row {
                    anchors.centerIn: parent
                    spacing: 3
                    AppIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "user"
                        tone: pageRoot.searchType === "user" ? "claudeDark" : "mutedWarm"
                        iconSize: 11
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "UP 主"
                        color: pageRoot.searchType === "user" ? Theme.accentStrong : Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: 12
                        font.bold: pageRoot.searchType === "user"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !pageRoot.searching && !pageRoot.loadingMore
                    onClicked: pageRoot.setSearchType("user")
                }
            }
        }

        // ---- login status / QR entry ----
        Item {
            x: 798
            y: 50
            width: 150
            height: 38

            // logged out: tap to open QR login
            Rectangle {
                visible: !pageRoot.loggedIn
                anchors.fill: parent
                radius: 12
                color: loginMouse.pressed ? Theme.accentSoft : Theme.surface
                border.width: 1
                border.color: loginMouse.pressed ? Theme.accent : Theme.border

                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    AppIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "user"
                        tone: "claudeDark"
                        iconSize: 14
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "登录"
                        color: Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: 12
                    }
                }

                MouseArea {
                    id: loginMouse
                    anchors.fill: parent
                    onClicked: {
                        pageRoot.notifyInteraction()
                        loginOverlay.open()
                    }
                }
            }

            // logged in: nickname + logout
            Rectangle {
                visible: pageRoot.loggedIn
                anchors.fill: parent
                radius: 12
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                AppIcon {
                    x: 10
                    y: 12
                    name: "user"
                    tone: "claudeDark"
                    iconSize: 14
                }
                Text {
                    x: 28
                    y: 0
                    width: 68
                    height: 38
                    verticalAlignment: Text.AlignVCenter
                    text: pageRoot.nickname.length > 0 ? pageRoot.nickname : "已登录"
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }
                Rectangle {
                    x: 102
                    y: 7
                    width: 38
                    height: 24
                    radius: 8
                    color: logoutMouse.pressed ? Theme.accentSoft : Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.border
                    Text {
                        anchors.centerIn: parent
                        text: "退出"
                        color: Theme.accentStrong
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    MouseArea {
                        id: logoutMouse
                        anchors.fill: parent
                        onPressed: pageRoot.notifyInteraction()
                        onClicked: pageRoot.logout()
                    }
                }
            }
        }

        // ---- status line (search mode) ----
        Row {
            visible: pageRoot.mode === "search"
            x: 76
            y: 95
            height: 18
            spacing: 6

            Rectangle {
                width: 6
                height: 6
                radius: 3
                anchors.verticalCenter: parent.verticalCenter
                color: pageRoot.statusDotColor(pageRoot.searchStatusText())
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 760
                text: pageRoot.searchStatusText()
                color: pageRoot.statusTextColor(pageRoot.searchStatusText())
                font.family: Theme.font
                font.pixelSize: 11
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
        }

        // ---- UP space header (row 2) ----
        Item {
            visible: pageRoot.mode === "space"
            x: 76
            y: 89
            width: 872
            height: 26

            Rectangle {
                x: 0
                y: 1
                width: 24
                height: 24
                radius: 12
                color: Theme.accentSoft
                Text {
                    anchors.centerIn: parent
                    text: pageRoot.initialOf(pageRoot.currentUname)
                    color: Theme.accentStrong
                    font.family: Theme.font
                    font.pixelSize: 11
                    font.bold: true
                }
            }
            Text {
                x: 32
                y: 0
                width: 450
                height: 15
                text: pageRoot.currentUname
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 13
                font.bold: true
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
            Text {
                x: 32
                y: 14
                width: 450
                height: 13
                visible: text.length > 0
                text: pageRoot.spaceMeta()
                color: Theme.textMuted
                font.family: Theme.font
                font.pixelSize: 10
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
            Text {
                x: 492
                y: 4
                width: 380
                height: 18
                horizontalAlignment: Text.AlignRight
                verticalAlignment: Text.AlignVCenter
                text: pageRoot.spaceStatus
                color: pageRoot.statusTextColor(pageRoot.spaceStatus)
                font.family: Theme.font
                font.pixelSize: 10
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
        }

        // ---- result grids (2 columns x 2 compact rows = 4 visible) ----
        // width 880 with cellWidth 440 => exactly 2 columns; cards (432 wide,
        // 8px gutter) land at x=76..508 and x=516..948.
        GridView {
            id: videosGrid
            visible: pageRoot.mode === "search" && pageRoot.searchType === "video"
            x: 76
            y: 118
            width: 880
            height: 120
            clip: true
            cellWidth: 440
            cellHeight: 64
            boundsBehavior: Flickable.StopAtBounds
            model: videosModel
            delegate: videoCardComponent
        }

        GridView {
            id: usersGrid
            visible: pageRoot.mode === "search" && pageRoot.searchType === "user"
            x: 76
            y: 118
            width: 880
            height: 120
            clip: true
            cellWidth: 440
            cellHeight: 64
            boundsBehavior: Flickable.StopAtBounds
            model: usersModel
            delegate: userCardComponent
        }

        GridView {
            id: spaceGrid
            visible: pageRoot.mode === "space"
            x: 76
            y: 118
            width: 880
            height: 120
            clip: true
            cellWidth: 440
            cellHeight: 64
            boundsBehavior: Flickable.StopAtBounds
            model: spaceVideosModel
            delegate: videoCardComponent
        }

        // ---- empty / loading / error states (compact) ----
        // video search
        Rectangle {
            visible: pageRoot.mode === "search" && pageRoot.searchType === "video" && videosModel.count === 0
            x: 76
            y: 118
            width: 872
            height: 120
            radius: 14
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            Row {
                anchors.centerIn: parent
                spacing: 12

                Rectangle {
                    width: 44
                    height: 44
                    radius: 22
                    color: (!pageRoot.searching && pageRoot.isErrorText(pageRoot.videoSearchStatus)) ? pageRoot.dangerSoft : Theme.accentSoft
                    AppIcon {
                        anchors.centerIn: parent
                        name: pageRoot.searching ? "search"
                              : (pageRoot.isErrorText(pageRoot.videoSearchStatus) ? "circle-help"
                                 : (pageRoot.videoSearched ? "tv" : "search"))
                        tone: "claudeDark"
                        iconSize: 20
                    }
                }
                Column {
                    spacing: 3
                    Text {
                        text: pageRoot.searching ? "正在搜索视频…"
                              : (pageRoot.isErrorText(pageRoot.videoSearchStatus) ? pageRoot.videoSearchStatus
                                 : (pageRoot.videoSearched ? "没有找到视频" : "输入关键词开始搜索"))
                        color: (!pageRoot.searching && pageRoot.isErrorText(pageRoot.videoSearchStatus)) ? Theme.danger : Theme.text
                        font.family: Theme.font
                        font.pixelSize: 14
                        font.bold: true
                    }
                    Text {
                        width: 560
                        text: pageRoot.searching ? "正在从哔哩哔哩获取结果，请稍候"
                              : (pageRoot.isErrorText(pageRoot.videoSearchStatus) ? "请检查网络后重试，或换个关键词再搜一次"
                                 : (pageRoot.videoSearched ? "换个关键词试试，或切换到「UP 主」找找看" : "点击上方搜索框，输入视频关键词或 UP 主名称"))
                        color: Theme.textMuted
                        font.family: Theme.font
                        font.pixelSize: 10
                        wrapMode: Text.Wrap
                    }
                }
            }
        }

        // user search
        Rectangle {
            visible: pageRoot.mode === "search" && pageRoot.searchType === "user" && usersModel.count === 0
            x: 76
            y: 118
            width: 872
            height: 120
            radius: 14
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            Row {
                anchors.centerIn: parent
                spacing: 12

                Rectangle {
                    width: 44
                    height: 44
                    radius: 22
                    color: (!pageRoot.searching && pageRoot.isErrorText(pageRoot.userStatus)) ? pageRoot.dangerSoft : Theme.accentSoft
                    AppIcon {
                        anchors.centerIn: parent
                        name: pageRoot.searching ? "search"
                              : (pageRoot.isErrorText(pageRoot.userStatus) ? "circle-help" : "user")
                        tone: "claudeDark"
                        iconSize: 20
                    }
                }
                Column {
                    spacing: 3
                    Text {
                        text: pageRoot.searching ? "正在搜索 UP 主…"
                              : (pageRoot.isErrorText(pageRoot.userStatus) ? pageRoot.userStatus
                                 : (pageRoot.userSearched ? "没有找到 UP 主" : "输入 UP 主名称开始搜索"))
                        color: (!pageRoot.searching && pageRoot.isErrorText(pageRoot.userStatus)) ? Theme.danger : Theme.text
                        font.family: Theme.font
                        font.pixelSize: 14
                        font.bold: true
                    }
                    Text {
                        width: 560
                        text: pageRoot.searching ? "正在从哔哩哔哩获取结果，请稍候"
                              : (pageRoot.isErrorText(pageRoot.userStatus) ? "请检查网络后重试，或换个名字再搜一次"
                                 : (pageRoot.userSearched ? "换个名字试试，或切换到「视频」搜索" : "点击上方搜索框，输入 UP 主名称后开始搜索"))
                        color: Theme.textMuted
                        font.family: Theme.font
                        font.pixelSize: 10
                        wrapMode: Text.Wrap
                    }
                }
            }
        }

        // UP space
        Rectangle {
            visible: pageRoot.mode === "space" && spaceVideosModel.count === 0
            x: 76
            y: 118
            width: 872
            height: 120
            radius: 14
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            Row {
                anchors.centerIn: parent
                spacing: 12

                Rectangle {
                    width: 44
                    height: 44
                    radius: 22
                    color: (!pageRoot.loadingMore && pageRoot.isErrorText(pageRoot.spaceStatus)) ? pageRoot.dangerSoft : Theme.accentSoft
                    AppIcon {
                        anchors.centerIn: parent
                        name: pageRoot.loadingMore ? "search"
                              : (pageRoot.isErrorText(pageRoot.spaceStatus) ? "circle-help" : "tv")
                        tone: "claudeDark"
                        iconSize: 20
                    }
                }
                Column {
                    spacing: 3
                    Text {
                        width: 560
                        text: pageRoot.loadingMore ? "正在加载 UP 主视频…"
                              : (pageRoot.isErrorText(pageRoot.spaceStatus) ? pageRoot.spaceStatus
                                 : (pageRoot.spaceLoaded ? "这个 UP 主还没有视频"
                                    : (pageRoot.spaceStatus.length > 0 ? pageRoot.spaceStatus : "正在加载 UP 主视频…")))
                        color: (!pageRoot.loadingMore && pageRoot.isErrorText(pageRoot.spaceStatus)) ? Theme.danger : Theme.text
                        font.family: Theme.font
                        font.pixelSize: 14
                        font.bold: true
                        wrapMode: Text.Wrap
                    }
                    Text {
                        width: 560
                        text: pageRoot.loadingMore ? "正在获取该 UP 主的投稿，请稍候"
                              : (pageRoot.isErrorText(pageRoot.spaceStatus) ? "请返回重试，或检查网络后再打开"
                                 : "可以返回 UP 主列表看看其他人")
                        color: Theme.textMuted
                        font.family: Theme.font
                        font.pixelSize: 10
                        wrapMode: Text.Wrap
                    }
                }
            }
        }

        // ---- footer: hint + load more ----
        Item {
            x: 76
            y: 244
            width: 872
            height: 36

            AppButton {
                visible: pageRoot.currentHasMore()
                x: 756
                y: 1
                width: 116
                height: 34
                text: pageRoot.loadingMore ? "正在加载…" : "加载更多"
                iconName: "plus"
                iconTone: "claudeDark"
                iconSize: 12
                baseColor: Theme.surface
                pressedColor: Theme.accentSoft
                borderColor: Theme.border
                borderWidth: 1
                textColor: Theme.accentStrong
                textPixelSize: 12
                radius: 12
                enabled: !pageRoot.loadingMore && !pageRoot.searching
                interactionCallback: pageRoot.interactionCallback
                onClicked: pageRoot.loadMore()
            }
        }
    }

    // =====================================================================
    //  PLAYER MODE  (video 72,46,426,240; panel 512,46,440,240)
    // =====================================================================
    Item {
        id: playerLayer
        visible: pageRoot.mode === "player"
        anchors.fill: parent

        // Hardware video plane covers exactly this rect (72,46,426,240).
        // Keep it square-cornered: the kmssink plane is a plain rectangle.
        Rectangle {
            x: 72
            y: 46
            width: 426
            height: 240
            color: "#151413"
        }

        // Pre-play / error state (hidden underneath the hw plane once playing).
        Item {
            x: 72
            y: 46
            width: 426
            height: 240
            visible: pageRoot.videoLoading || (!pageRoot.videoPlaying && !pageRoot.videoPaused)

            Column {
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 46
                    height: 46
                    radius: 23
                    color: pageRoot.videoLoading ? "#2A2825" : "#33231F"
                    AppIcon {
                        anchors.centerIn: parent
                        name: pageRoot.videoLoading ? "tv" : "circle-help"
                        tone: "white"
                        iconSize: 21
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 380
                    horizontalAlignment: Text.AlignHCenter
                    text: pageRoot.videoLoading ? "正在连接视频…"
                          : (pageRoot.videoStatus.length > 0 ? pageRoot.videoStatus : "准备播放")
                    color: "#F7F6F1"
                    font.family: Theme.font
                    font.pixelSize: 14
                    font.bold: true
                    wrapMode: Text.Wrap
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 380
                    horizontalAlignment: Text.AlignHCenter
                    text: pageRoot.videoLoading ? "正在解析视频地址（360P），马上开始播放"
                          : (pageRoot.isErrorText(pageRoot.videoStatus) ? "可以点右侧「返回搜索」换一个视频，或稍后重试" : "视频即将开始播放")
                    color: "#A8A49B"
                    font.family: Theme.font
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
            }
        }

        // Faint state hint while playing; on device the hw plane covers it.
        Item {
            x: 72
            y: 46
            width: 426
            height: 240
            visible: pageRoot.videoPlaying && !pageRoot.videoPaused

            Column {
                anchors.centerIn: parent
                spacing: 6
                AppIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "tv"
                    tone: "muted"
                    iconSize: 22
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "视频播放中"
                    color: "#5F5C56"
                    font.family: Theme.font
                    font.pixelSize: 10
                }
            }
        }

        // ---- right control panel: x=512..952, y=46..286 ----
        Rectangle {
            x: 512
            y: 46
            width: 440
            height: 240
            radius: 14
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            // top row: back / status / login
            AppButton {
                x: 12
                y: 12
                width: 104
                height: 32
                text: pageRoot.playerSourceMode === "space" ? "返回 UP 主" : "返回搜索"
                iconName: "arrow-left"
                iconTone: "claudeDark"
                iconSize: 13
                baseColor: Theme.surfaceAlt
                pressedColor: Theme.accentSoft
                borderColor: Theme.border
                borderWidth: 1
                textColor: Theme.text
                textPixelSize: 12
                radius: 10
                interactionCallback: pageRoot.interactionCallback
                onClicked: pageRoot.backToSearch()
            }

            // playback status pill
            Rectangle {
                x: 126
                y: 12
                width: 146
                height: 32
                radius: 10
                color: pageRoot.playerPillBg()

                Rectangle {
                    x: 10
                    y: 13
                    width: 6
                    height: 6
                    radius: 3
                    color: pageRoot.playerPillFg()
                }
                Text {
                    x: 22
                    y: 0
                    width: 114
                    height: 32
                    verticalAlignment: Text.AlignVCenter
                    text: pageRoot.playerPillText()
                    color: pageRoot.playerPillFg()
                    font.family: Theme.font
                    font.pixelSize: 11
                    font.bold: true
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }
            }

            // login: QR login when logged out
            AppButton {
                visible: !pageRoot.loggedIn
                x: 282
                y: 12
                width: 146
                height: 32
                text: "扫码登录"
                iconName: "user"
                iconTone: "claudeDark"
                iconSize: 13
                baseColor: Theme.accentSoft
                pressedColor: pageRoot.accentPress
                borderColor: "#F0D9CE"
                borderWidth: 1
                textColor: Theme.accentStrong
                textPixelSize: 11
                radius: 10
                interactionCallback: pageRoot.interactionCallback
                onClicked: loginOverlay.open()
            }

            // login: nickname + logout when logged in
            Item {
                visible: pageRoot.loggedIn
                x: 282
                y: 12
                width: 146
                height: 32

                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.border
                }
                AppIcon {
                    x: 8
                    y: 9
                    name: "user"
                    tone: "claudeDark"
                    iconSize: 13
                }
                Text {
                    x: 26
                    y: 0
                    width: 64
                    height: 32
                    verticalAlignment: Text.AlignVCenter
                    text: pageRoot.nickname.length > 0 ? pageRoot.nickname : "已登录"
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }
                Rectangle {
                    x: 94
                    y: 4
                    width: 42
                    height: 24
                    radius: 7
                    color: playerLogoutMouse.pressed ? Theme.accentSoft : Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    Text {
                        anchors.centerIn: parent
                        text: "退出"
                        color: Theme.accentStrong
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    MouseArea {
                        id: playerLogoutMouse
                        anchors.fill: parent
                        onPressed: pageRoot.notifyInteraction()
                        onClicked: pageRoot.logout()
                    }
                }
            }

            // title
            Text {
                x: 12
                y: 52
                width: 416
                height: 38
                text: pageRoot.currentTitle.length > 0 ? pageRoot.currentTitle : "视频"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 13
                font.bold: true
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                maximumLineCount: 2
                lineHeight: 1.15
            }

            // author + duration
            Row {
                x: 12
                y: 94
                width: 416
                height: 16
                spacing: 5
                AppIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "user"
                    tone: "mutedWarm"
                    iconSize: 10
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 396
                    text: pageRoot.authorLine()
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }
            }

            // controls: pause/resume + stop + shared VolumeControl
            Row {
                x: 12
                y: 152
                spacing: 8

                AppButton {
                    width: 104
                    height: 36
                    text: pageRoot.videoPaused ? "继续" : "暂停"
                    iconName: pageRoot.videoPaused ? "play" : ""
                    iconTone: "white"
                    iconSize: 12
                    baseColor: Theme.accent
                    pressedColor: Theme.accentStrong
                    borderColor: Theme.accent
                    borderWidth: 0
                    textColor: "#FFFFFF"
                    textPixelSize: 12
                    radius: 11
                    enabled: pageRoot.videoPlaying
                    interactionCallback: pageRoot.interactionCallback
                    onClicked: pageRoot.togglePause()
                }

                AppButton {
                    width: 82
                    height: 36
                    text: "停止"
                    iconName: "x"
                    iconTone: "claudeDark"
                    iconSize: 12
                    baseColor: Theme.surface
                    pressedColor: Theme.accentSoft
                    borderColor: Theme.border
                    borderWidth: 1
                    textColor: Theme.text
                    textPixelSize: 12
                    radius: 11
                    interactionCallback: pageRoot.interactionCallback
                    onClicked: pageRoot.backToSearch()
                }
            }

            // shared VolumeControl — tap 音量/percent to open VolumeKeypad
            VolumeControl {
                id: playerVolume
                x: 216
                y: 156
                width: 174
                height: 28
                uiFont: pageRoot.uiFont
                interactionCallback: pageRoot.interactionCallback
                active: pageRoot.visible && pageRoot.mode === "player"
                onKeypadRequested: volumeKeypad.open(playerVolume.volume)
            }
        }
    }

    // =====================================================================
    //  Shared compact cards
    // =====================================================================
    Component {
        id: videoCardComponent

        Rectangle {
            id: videoCard
            width: 432
            height: 56
            radius: 12
            color: cardMouse.pressed ? Theme.surfaceAlt : Theme.surface
            border.width: 1
            border.color: cardMouse.pressed ? Theme.accent : Theme.border

            // thumbnail (remote cover when available; warm fallback otherwise)
            Rectangle {
                x: 8
                y: 10
                width: 64
                height: 36
                radius: 7
                color: pageRoot.thumbFallback
                visible: thumbImage.status !== Image.Ready
                AppIcon {
                    anchors.centerIn: parent
                    name: "tv"
                    tone: "mutedWarm"
                    iconSize: 15
                }
            }
            // Keep the Image itself visible (never gate loading on Image.visible);
            // fade it in over the warm fallback once the cover is decoded.
            Image {
                id: thumbImage
                x: 8
                y: 10
                width: 64
                height: 36
                opacity: status === Image.Ready ? 1 : 0
                source: pageRoot.resolvePic(model.pic)
                sourceSize.width: 192
                sourceSize.height: 108
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
            }
            Rectangle {
                visible: String(model.duration || "").length > 0
                x: 72 - width - 2
                y: 31
                width: durLabel.implicitWidth + 8
                height: 13
                radius: 4
                color: "#CC1F1E1D"
                Text {
                    id: durLabel
                    anchors.centerIn: parent
                    text: model.duration || ""
                    color: "#FFFFFF"
                    font.family: Theme.font
                    font.pixelSize: 8
                    font.bold: true
                }
            }

            // title (single line; compact)
            Text {
                x: 82
                y: 8
                width: 312
                height: 17
                text: model.title || ""
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }

            // author
            Row {
                x: 82
                y: 29
                width: 310
                height: 14
                spacing: 4
                AppIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "user"
                    tone: "mutedWarm"
                    iconSize: 9
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 290
                    text: model.author || ""
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }
            }

            // play affordance
            Rectangle {
                x: 400
                y: 17
                width: 22
                height: 22
                radius: 11
                color: Theme.accentSoft
                AppIcon {
                    anchors.centerIn: parent
                    name: "play"
                    tone: "claudeDark"
                    iconSize: 9
                }
            }

            MouseArea {
                id: cardMouse
                anchors.fill: parent
                onPressed: pageRoot.notifyInteraction()
                onClicked: pageRoot.startVideo(model.bvid, model.title, model.author)
            }
        }
    }

    Component {
        id: userCardComponent

        Rectangle {
            id: userCard
            width: 432
            height: 56
            radius: 12
            color: userMouse.pressed ? Theme.surfaceAlt : Theme.surface
            border.width: 1
            border.color: userMouse.pressed ? Theme.accent : Theme.border

            Rectangle {
                x: 8
                y: 10
                width: 36
                height: 36
                radius: 18
                color: Theme.accentSoft
                Text {
                    anchors.centerIn: parent
                    text: pageRoot.initialOf(model.name)
                    color: Theme.accentStrong
                    font.family: Theme.font
                    font.pixelSize: 13
                    font.bold: true
                }
            }

            Text {
                x: 54
                y: 5
                width: 326
                height: 17
                text: model.name || ""
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 13
                font.bold: true
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
            Text {
                x: 54
                y: 23
                width: 340
                height: 13
                text: "粉丝 " + pageRoot.fmtCount(model.fans) + "  ·  视频 " + (model.videos || 0)
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: 10
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
            Text {
                x: 54
                y: 37
                width: 340
                height: 13
                text: (model.sign && model.sign.length > 0) ? model.sign : "暂无简介"
                color: Theme.textMuted
                font.family: Theme.font
                font.pixelSize: 10
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }

            AppIcon {
                x: 412
                y: 21
                name: "chevron-right"
                tone: "mutedWarm"
                iconSize: 14
            }

            MouseArea {
                id: userMouse
                anchors.fill: parent
                onPressed: pageRoot.notifyInteraction()
                onClicked: pageRoot.openUser(model.uid, model.name, model.sign, model.fans, model.videos)
            }
        }
    }

    // =====================================================================
    //  Shared shell + overlays
    // =====================================================================
    Chrome {
        currentPage: 2
        title: "哔哩哔哩"
        hideMedia: pageRoot.hideMedia
        showModel: false
        showNewChat: false
        onNavigate: function(page) { pageRoot.navigateRequested(page) }
        onStockRequested: pageRoot.stockRequested()
    }

    // Compact full-screen keyboard sheet: x=0, y=0, 960x288.
    InputSheet {
        id: inputSheet
        x: 0
        y: 0
        width: 960
        height: 288
        z: 100
        visible: false
        placeholder: "搜索视频关键词…"
        sendLabel: "搜索"
        onSubmitted: function(text) {
            inputSheet.hide()
            pageRoot.search(text)
        }
        onCloseRequested: inputSheet.hide()
    }

    QrLoginOverlay {
        id: loginOverlay
        service: "bili"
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
        onApplied: playerVolume.refresh()
    }
}
