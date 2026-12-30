import QtQuick 2.12

Item {
    id: overlay
    anchors.fill: parent
    visible: active
    z: 100

    property string service: "netease"
    property string uiFont: "Microsoft YaHei"
    property var interactionCallback: null
    property bool active: false

    property string key: ""
    property string qrText: ""
    property string statusText: ""
    property color statusColor: "#fbbf24"
    property bool busy: false
    property bool polling: false
    property bool finished: false

    signal finishedWithLogin(string nickname)
    signal closed()

    function notifyInteraction() {
        if (interactionCallback)
            interactionCallback()
    }

    function open() {
        active = true
        startQr()
    }

    function close() {
        pollTimer.stop()
        successTimer.stop()
        active = false
        busy = false
        polling = false
        qrText = ""
        key = ""
        statusText = ""
        closed()
    }

    function startQr() {
        pollTimer.stop()
        successTimer.stop()
        busy = true
        polling = false
        finished = false
        qrText = ""
        key = ""
        statusText = "正在生成二维码…"
        statusColor = "#fbbf24"
        var url = service === "bili" ? "http://127.0.0.1:8766/bili/qr/start" : "http://127.0.0.1:8766/netease/qr/start"
        var xhr = new XMLHttpRequest()
        xhr.open("GET", url, true)
        xhr.timeout = 30000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            if (!overlay.active)
                return
            overlay.busy = false
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                overlay.key = j.key || ""
                overlay.qrText = j.url || ""
                overlay.statusText = "等待扫码…"
                overlay.statusColor = "#fbbf24"
                overlay.polling = false
                pollTimer.start()
            } else {
                overlay.statusText = (j && j.error) ? j.error : "二维码请求失败"
                overlay.statusColor = "#f87171"
                overlay.qrText = ""
            }
        }
        xhr.onerror = function() {
            if (!overlay.active) return
            overlay.busy = false
            overlay.statusText = "网络错误，无法获取二维码"
            overlay.statusColor = "#f87171"
        }
        xhr.ontimeout = function() {
            if (!overlay.active) return
            overlay.busy = false
            overlay.statusText = "二维码请求超时"
            overlay.statusColor = "#f87171"
        }
        xhr.send()
        notifyInteraction()
    }

    function poll() {
        if (!active || key.length === 0 || polling || finished)
            return
        polling = true
        var url = service === "bili" ? ("http://127.0.0.1:8766/bili/qr/poll?key=" + key)
                                    : ("http://127.0.0.1:8766/netease/qr/poll?key=" + key)
        var xhr = new XMLHttpRequest()
        xhr.open("GET", url, true)
        xhr.timeout = 15000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            overlay.polling = false
            if (!overlay.active)
                return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status !== 200 || !j || !j.ok) {
                overlay.statusText = (j && j.error) ? j.error : "等待扫码…"
                overlay.statusColor = "#f87171"
                return
            }
            var code = j.code
            if (j.logged_in) {
                pollTimer.stop()
                overlay.finished = true
                overlay.statusText = "登录成功" + (j.nickname ? "：" + j.nickname : "")
                overlay.statusColor = "#4ade80"
                overlay.finishedWithLogin(j.nickname || "")
                successTimer.start()
                return
            }
            if ((service === "netease" && code === 803) || (service === "bili" && code === 0)) {
                pollTimer.stop()
                overlay.statusText = "登录成功但未获取到登录凭据，请点刷新重试"
                overlay.statusColor = "#f87171"
                return
            }
            if (service === "netease") {
                if (code === 802) {
                    overlay.statusText = "已扫码，请在手机上确认"
                    overlay.statusColor = "#fbbf24"
                } else if (code === 800) {
                    pollTimer.stop()
                    overlay.statusText = "二维码已过期，请点刷新"
                    overlay.statusColor = "#f87171"
                } else if (code === 801) {
                    overlay.statusText = "等待扫码…"
                    overlay.statusColor = "#fbbf24"
                } else if (code === 8821) {
                    pollTimer.stop()
                    overlay.statusText = "网易云风控拦截（8821），请稍后刷新重试或换网络"
                    overlay.statusColor = "#f87171"
                } else {
                    overlay.statusText = "等待扫码…"
                    overlay.statusColor = "#fbbf24"
                }
            } else {
                if (code === 86090) {
                    overlay.statusText = "已扫码，请在手机上确认"
                    overlay.statusColor = "#fbbf24"
                } else if (code === 86038) {
                    pollTimer.stop()
                    overlay.statusText = "二维码已过期，请点刷新"
                    overlay.statusColor = "#f87171"
                } else if (code === 86101) {
                    overlay.statusText = "等待扫码…"
                    overlay.statusColor = "#fbbf24"
                } else {
                    overlay.statusText = "等待扫码…"
                    overlay.statusColor = "#fbbf24"
                }
            }
        }
        xhr.onerror = function() {
            overlay.polling = false
            if (overlay.active) {
                overlay.statusText = "网络错误，正在重试…"
                overlay.statusColor = "#f87171"
            }
        }
        xhr.ontimeout = function() {
            overlay.polling = false
        }
        xhr.send()
    }

    Timer {
        id: pollTimer
        interval: 1800
        repeat: true
        onTriggered: overlay.poll()
    }

    Timer {
        id: successTimer
        interval: 1200
        repeat: false
        onTriggered: {
            if (overlay.active)
                overlay.close()
        }
    }

    onActiveChanged: {
        if (!active) {
            pollTimer.stop()
            successTimer.stop()
            polling = false
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#F7F6F1"
        opacity: 0.985

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        Text {
            x: 320
            y: 18
            text: service === "bili" ? "哔哩哔哩登录" : "网易云音乐登录"
            color: "#1F1E1D"
            font.family: overlay.uiFont
            font.pixelSize: 26
            font.bold: true
        }

        Text {
            x: 320
            y: 64
            width: 610
            text: service === "bili" ? "用手机上的哔哩哔哩 App 扫左侧二维码" : "用手机上的网易云音乐 App 扫左侧二维码"
            color: "#5F5D57"
            font.family: overlay.uiFont
            font.pixelSize: 17
            wrapMode: Text.Wrap
        }

        Text {
            x: 320
            y: 94
            width: 610
            text: "扫码后在手机上确认；登录后会自动保存登录状态。"
            color: "#6E6B64"
            font.family: overlay.uiFont
            font.pixelSize: 14
            wrapMode: Text.Wrap
        }

        Text {
            x: 320
            y: 134
            width: 610
            text: overlay.statusText
            color: overlay.statusColor
            font.family: overlay.uiFont
            font.pixelSize: 20
            font.bold: true
            elide: Text.ElideRight
            wrapMode: Text.Wrap
        }

        Text {
            x: 320
            y: 176
            width: 610
            text: service === "bili"
                ? "登录后可使用账号权限观看视频；部分视频仍可能需要大会员。不会保存账号密码。"
                : "登录后可播放账号权限内的歌曲；部分歌曲需要 VIP 或版权受限。不会保存账号密码。"
            color: "#8A877F"
            font.family: overlay.uiFont
            font.pixelSize: 13
            wrapMode: Text.Wrap
        }

        Row {
            x: 320
            y: 222
            spacing: 10

            AppButton {
                width: 130
                height: 42
                text: "刷新二维码"
                textPixelSize: 16
                baseColor: "#D97757"
                pressedColor: "#C2603F"
                textColor: "#FFFFFF"
                interactionCallback: overlay.interactionCallback
                onClicked: {
                    overlay.notifyInteraction()
                    overlay.startQr()
                }
            }

            AppButton {
                width: 90
                height: 42
                text: "关闭"
                textPixelSize: 16
                baseColor: "#F5F2EC"
                pressedColor: "#F6E9E2"
                textColor: "#1F1E1D"
                interactionCallback: overlay.interactionCallback
                onClicked: {
                    overlay.notifyInteraction()
                    overlay.close()
                }
            }
        }
    }

    QrCode {
        x: 16
        y: 4
        width: 280
        height: 280
        text: overlay.qrText
    }

    Text {
        visible: overlay.qrText.length === 0
        x: 16
        y: 120
        width: 280
        text: overlay.busy ? "正在生成二维码…" : "暂无二维码"
        color: "#6E6B64"
        font.family: overlay.uiFont
        font.pixelSize: 18
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
    }
}
