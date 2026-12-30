import QtQuick 2.12
import "Theme.js" as Theme

// Full-screen black voice-conversation layer with an animated orb.
// Flow: open -> listen -> stop -> ASR -> ask AI -> TTS playback -> listen again.
// All network calls go through the local helpers (voice_server 8765 / media_server 8766).
Item {
    id: orbRoot
    anchors.fill: parent
    visible: false
    z: 600
    focus: true

    property string uiFont: Theme.font
    property var interactionCallback: null
    property string state: "idle"      // idle / listening / thinking / speaking / error
    property string statusText: ""
    property string userText: ""
    property string aiText: ""
    property string liveText: ""
    property int seconds: 0
    property int requestSerial: 0
    property bool speakBusy: false
    property int speakPoll: 0
    property bool listeningReady: false
    property bool speechEnabled: false

    signal closed()
    signal turnCompleted(string userText, string aiText)

    function notifyInteraction() { if (interactionCallback) interactionCallback() }

    function setState(s, text) {
        state = s
        statusText = text || ""
    }

    function open() {
        requestSerial++
        seconds = 0
        userText = ""
        aiText = ""
        liveText = ""
        listeningReady = false
        speakBusy = false
        speakPoll = 0
        stopSpeakPoll()
        orbRoot.visible = true
        orbRoot.forceActiveFocus()
        orbRoot.setState("listening", "正在打开麦克风…")
        orbRoot.notifyInteraction()
        orbRoot.startListening()
    }

    function close() {
        requestSerial++
        stopSpeakPoll()
        voiceTimer.stop()
        orbRoot.visible = false
        orbRoot.setState("idle", "")
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8765/cancel", true)
        xhr.timeout = 4000
        xhr.onreadystatechange = function() {}
        xhr.onerror = function() {}
        xhr.ontimeout = function() {}
        xhr.send()
        var xhr2 = new XMLHttpRequest()
        xhr2.open("GET", "http://127.0.0.1:8765/speak/stop", true)
        xhr2.timeout = 4000
        xhr2.onreadystatechange = function() {}
        xhr2.onerror = function() {}
        xhr2.ontimeout = function() {}
        xhr2.send()
        orbRoot.closed()
    }

    function stopSpeakPoll() {
        if (speakTimer) speakTimer.stop()
        speakPoll = 0
    }

    function startListening() {
        if (!orbRoot.visible) return
        var serial = ++requestSerial
        orbRoot.listeningReady = false
        orbRoot.setState("listening", "正在听…")
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8765/start", true)
        xhr.timeout = 8000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (serial !== requestSerial || !orbRoot.visible) {
                var safe = new XMLHttpRequest()
                safe.open("GET", "http://127.0.0.1:8765/cancel", true)
                safe.onreadystatechange = function() {}
                safe.onerror = function() {}
                safe.send()
                return
            }
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                orbRoot.listeningReady = true
                orbRoot.seconds = 0
                orbRoot.setState("listening", "正在听… 再点小球发送")
                voiceTimer.start()
            } else {
                orbRoot.listeningReady = false
                orbRoot.setState("error", (j && j.error) ? j.error : "无法打开麦克风")
            }
        }
        xhr.onerror = function() { orbRoot.setState("error", "网络错误，无法连接语音服务") }
        xhr.ontimeout = function() { orbRoot.setState("error", "麦克风启动超时") }
        xhr.send()
        orbRoot.notifyInteraction()
    }

    function stopListening() {
        if (!orbRoot.listeningReady) {
            orbRoot.startListening()
            return
        }
        var serial = ++requestSerial
        voiceTimer.stop()
        orbRoot.listeningReady = false
        orbRoot.setState("thinking", "正在识别…")
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8765/stop", true)
        xhr.timeout = 40000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (serial !== requestSerial || !orbRoot.visible) return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok && j.text && j.text.length > 0) {
                var text = String(j.text).trim()
                orbRoot.userText = text
                orbRoot.setState("thinking", "已识别，正在思考…")
                orbRoot.askAI(text)
            } else {
                var err = (j && j.error) ? j.error : "没有听清，再说一次"
                orbRoot.setState("listening", err + " · 正在重新聆听…")
                orbRoot.restartListenAfterDelay(1200)
            }
        }
        xhr.onerror = function() {
            if (serial !== requestSerial) return
            orbRoot.setState("error", "网络错误，识别失败")
        }
        xhr.ontimeout = function() {
            if (serial !== requestSerial) return
            orbRoot.setState("error", "识别超时，请重试")
        }
        xhr.send()
        orbRoot.notifyInteraction()
    }

    function restartListenAfterDelay(ms) {
        restartListenTimer.interval = ms
        restartListenTimer.restart()
    }

    function readApiKey() {
        try {
            var xhr = new XMLHttpRequest()
            xhr.open("GET", "file:///userdata/f6app/deepseek_key", false)
            xhr.send()
            if (xhr.status === 200 || xhr.status === 0)
                return String(xhr.responseText).trim()
        } catch (e) {}
        return ""
    }

    function askAI(text) {
        var key = readApiKey()
        if (key.length === 0) {
            orbRoot.setState("error", "未配置 API Key")
            return
        }
        var serial = requestSerial
        var body = JSON.stringify({
            "model": "deepseek-flash",
            "messages": [
                { "role": "system", "content": "你是运行在步步高词典笔 F6 上的 AI 学习助手。现在是语音对话，请用简洁、口语化、适合直接朗读的中文回答，最多三句话；不要使用 Markdown、列表、公式符号或表情。不确定时请直接说明。" },
                { "role": "user", "content": text }
            ],
            "thinking": { "type": "disabled" },
            "max_tokens": 512,
            "stream": false
        })
        var xhr = new XMLHttpRequest()
        xhr.open("POST", "https://api.deepseek.com/chat/completions", true)
        xhr.setRequestHeader("Content-Type", "application/json")
        xhr.setRequestHeader("Authorization", "Bearer " + key)
        xhr.timeout = 60000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (serial !== requestSerial || !orbRoot.visible) return
            if (xhr.status === 200) {
                var content = ""
                try {
                    var j = JSON.parse(xhr.responseText)
                    if (j.choices && j.choices.length > 0 && j.choices[0].message)
                        content = j.choices[0].message.content || ""
                } catch (e) {}
                content = content.replace(/\*\*([^*]+)\*\*/g, "$1").replace(/`([^`]*)`/g, "$1").trim()
                if (content.length === 0) {
                    orbRoot.setState("error", "API 返回为空")
                    return
                }
                orbRoot.aiText = content
                orbRoot.turnCompleted(orbRoot.userText, orbRoot.aiText)
                if (orbRoot.speechEnabled) {
                    orbRoot.speak(content, serial)
                } else {
                    orbRoot.setState("listening", "已显示回复 · 继续聆听…")
                    orbRoot.restartListenAfterDelay(900)
                }
            } else {
                var msg = "请求失败 (" + xhr.status + ")"
                try {
                    var j2 = JSON.parse(xhr.responseText)
                    if (j2.error && j2.error.message) msg = j2.error.message
                } catch (e) {}
                orbRoot.setState("error", msg)
            }
        }
        xhr.onerror = function() {
            if (serial !== requestSerial) return
            orbRoot.setState("error", "网络错误，请检查 WiFi")
        }
        xhr.ontimeout = function() {
            if (serial !== requestSerial) return
            orbRoot.setState("error", "请求超时")
        }
        xhr.send(body)
        orbRoot.notifyInteraction()
    }

    function speak(text, serial) {
        orbRoot.setState("speaking", "正在朗读… 点小球打断")
        if (!orbRoot.speechEnabled) return
        var clean = String(text || "").replace(/[\r\n]+/g, " ").trim()
        if (clean.length > 220) clean = clean.substring(0, 220)
        speakBusy = true
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8765/speak?text=" + encodeURIComponent(clean), true)
        xhr.timeout = 30000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (serial !== requestSerial || !orbRoot.visible) return
            speakBusy = false
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                orbRoot.turnCompleted(orbRoot.userText, orbRoot.aiText)
                speakPoll = 0
                speakTimer.start()
            } else {
                // TTS failed: show the answer text and go back to listening.
                orbRoot.turnCompleted(orbRoot.userText, orbRoot.aiText)
                orbRoot.setState("listening", "语音朗读不可用，已显示文字 · 继续聆听…")
                orbRoot.restartListenAfterDelay(900)
            }
        }
        xhr.onerror = function() {
            if (serial !== requestSerial) return
            speakBusy = false
            orbRoot.turnCompleted(orbRoot.userText, orbRoot.aiText)
            orbRoot.setState("listening", "语音朗读不可用 · 继续聆听…")
            orbRoot.restartListenAfterDelay(900)
        }
        xhr.ontimeout = function() {
            if (serial !== requestSerial) return
            speakBusy = false
            orbRoot.turnCompleted(orbRoot.userText, orbRoot.aiText)
            orbRoot.setState("listening", "语音朗读超时 · 继续聆听…")
            orbRoot.restartListenAfterDelay(900)
        }
        xhr.send()
    }

    function stopSpeaking() {
        stopSpeakPoll()
        requestSerial++
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8765/speak/stop", true)
        xhr.timeout = 4000
        xhr.onreadystatechange = function() {}
        xhr.onerror = function() {}
        xhr.ontimeout = function() {}
        xhr.send()
    }

    function pollSpeak() {
        if (!orbRoot.visible || state !== "speaking") return
        speakPoll++
        var serial = requestSerial
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8765/speak/status", true)
        xhr.timeout = 5000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (serial !== requestSerial || !orbRoot.visible || state !== "speaking") return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (j && j.playing) {
                if (speakPoll > 80) {
                    orbRoot.stopSpeaking()
                    orbRoot.setState("listening", "继续聆听…")
                    orbRoot.restartListenAfterDelay(300)
                }
            } else {
                stopSpeakPoll()
                orbRoot.setState("listening", "继续聆听…")
                orbRoot.restartListenAfterDelay(350)
            }
        }
        xhr.onerror = function() {
            if (serial !== requestSerial) return
            stopSpeakPoll()
            orbRoot.setState("listening", "继续聆听…")
            orbRoot.restartListenAfterDelay(600)
        }
        xhr.ontimeout = function() {
            if (serial !== requestSerial) return
            stopSpeakPoll()
            orbRoot.setState("listening", "继续聆听…")
            orbRoot.restartListenAfterDelay(600)
        }
        xhr.send()
    }

    function tapOrb() {
        orbRoot.notifyInteraction()
        if (state === "speaking") {
            orbRoot.stopSpeaking()
            orbRoot.setState("listening", "已打断，继续聆听…")
            orbRoot.restartListenAfterDelay(300)
        } else if (state === "thinking") {
            // Interrupt a pending ASR/AI request and go back to listening.
            requestSerial++
            var ab = new XMLHttpRequest()
            ab.open("GET", "http://127.0.0.1:8765/cancel", true)
            ab.timeout = 4000
            ab.onreadystatechange = function() {}
            ab.onerror = function() {}
            ab.send()
            orbRoot.setState("listening", "正在重新聆听…")
            orbRoot.restartListenAfterDelay(250)
        } else if (state === "listening") {
            if (listeningReady) orbRoot.stopListening()
            else orbRoot.startListening()
        } else if (state === "error") {
            orbRoot.startListening()
        } else {
            orbRoot.startListening()
        }
    }

    Component.onCompleted: {
        orbRoot.visible = false
    }

    onVisibleChanged: {
        if (!visible) {
            voiceTimer.stop()
            stopSpeakPoll()
            orbRoot.listeningReady = false
        }
    }

    // Pure black backdrop
    Rectangle {
        anchors.fill: parent
        color: "#000000"
    }

    // Top controls
    Rectangle {
        x: 16; y: 12; width: 74; height: 32; radius: 16
        color: "#1A1A1A"; border.width: 1; border.color: "#333333"
        Text { anchors.centerIn: parent; text: "‹ 返回"; color: "#E8E4DA"; font.family: orbRoot.uiFont; font.pixelSize: 12 }
        MouseArea { anchors.fill: parent; onClicked: orbRoot.close() }
    }

    Text {
        x: 0; y: 18; width: 960; horizontalAlignment: Text.AlignHCenter
        text: "Claude 语音对话"
        color: "#8A877F"; font.family: orbRoot.uiFont; font.pixelSize: 11
    }

    // --- animated orb (Grok-style glowing sphere) ---
    Item {
        id: orbWrap
        x: (960 - 140) / 2
        y: 42
        width: 140; height: 140

        property bool active: orbRoot.state === "listening" || orbRoot.state === "thinking" || orbRoot.state === "speaking"

        // outer aura
        Rectangle {
            anchors.centerIn: parent
            width: 128; height: 128; radius: 64
            color: "#D97757"
            opacity: orbWrap.active ? 0.18 : 0.08
            SequentialAnimation on scale {
                id: auraAnim
                running: orbWrap.active
                loops: Animation.Infinite
                NumberAnimation { from: 1.0; to: 1.16; duration: 1600; easing.type: Easing.InOutSine }
                NumberAnimation { from: 1.16; to: 1.0; duration: 1600; easing.type: Easing.InOutSine }
            }
        }

        // listening ripples
        Rectangle {
            id: ripple1
            anchors.centerIn: parent
            width: 96; height: 96; radius: 48
            color: "transparent"; border.width: 1; border.color: "#D97757"
            visible: orbRoot.state === "listening"
            opacity: 0.0
            SequentialAnimation on opacity {
                running: orbRoot.state === "listening"
                loops: Animation.Infinite
                NumberAnimation { from: 0.55; to: 0.0; duration: 1500 }
            }
            SequentialAnimation on scale {
                running: orbRoot.state === "listening"
                loops: Animation.Infinite
                NumberAnimation { from: 0.9; to: 1.55; duration: 1500 }
            }
        }
        Rectangle {
            id: ripple2
            anchors.centerIn: parent
            width: 96; height: 96; radius: 48
            color: "transparent"; border.width: 1; border.color: "#E89576"
            visible: orbRoot.state === "listening"
            opacity: 0.0
            SequentialAnimation on opacity {
                running: orbRoot.state === "listening"
                loops: Animation.Infinite
                PauseAnimation { duration: 500 }
                NumberAnimation { from: 0.45; to: 0.0; duration: 1500 }
            }
            SequentialAnimation on scale {
                running: orbRoot.state === "listening"
                loops: Animation.Infinite
                PauseAnimation { duration: 500 }
                NumberAnimation { from: 0.9; to: 1.55; duration: 1500 }
            }
        }

        // main sphere body with gradient
        Rectangle {
            id: orbBody
            anchors.centerIn: parent
            width: 96; height: 96; radius: 48
            gradient: Gradient {
                GradientStop { position: 0.0; color: orbRoot.state === "error" ? "#7F1D1D" : "#F2A07F" }
                GradientStop { position: 0.55; color: orbRoot.state === "error" ? "#B91C1C" : "#D97757" }
                GradientStop { position: 1.0; color: orbRoot.state === "error" ? "#5B1414" : "#A8472A" }
            }
            border.width: 1; border.color: "#F6C4AD"

            SequentialAnimation on scale {
                running: orbWrap.active
                loops: Animation.Infinite
                NumberAnimation { from: 1.0; to: 1.045; duration: 1400; easing.type: Easing.InOutSine }
                NumberAnimation { from: 1.045; to: 1.0; duration: 1400; easing.type: Easing.InOutSine }
            }
        }

        // Claude logo inside the orb
        AppIcon {
            anchors.centerIn: parent
            name: "claude-logo"; tone: "white"; iconSize: 40
            opacity: 0.95
        }

        // small orbiting dot (Grok-like)
        Item {
            id: orbitalRing
            anchors.centerIn: parent
            width: 1; height: 1
            visible: orbWrap.active
            Rectangle {
                x: 58; y: -4
                width: 8; height: 8; radius: 4
                color: "#FFD9C7"
            }
            RotationAnimator on rotation {
                from: 0; to: 360; duration: 5200; loops: Animation.Infinite
                running: orbWrap.active
            }
        }
    }

    // horizontal bars under the orb for listening/speaking feedback
    Row {
        id: waveRow
        x: (960 - 180) / 2
        y: 190
        spacing: 5
        visible: orbRoot.state === "listening" || orbRoot.state === "speaking"
        Repeater {
            model: 17
            Rectangle {
                width: 6; height: 8
                radius: 3
                color: orbRoot.state === "speaking" ? "#F2A07F" : "#D97757"
                opacity: 0.75
                SequentialAnimation on height {
                    running: waveRow.visible
                    loops: Animation.Infinite
                    PauseAnimation { duration: index * 45 }
                    NumberAnimation { from: 8; to: 8 + ((index * 37) % 14); duration: 420; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 8 + ((index * 37) % 14); to: 8; duration: 420; easing.type: Easing.InOutSine }
                }
            }
        }
    }

    // transcript area (user + AI) at the bottom
    Item {
        x: 110; y: 196; width: 740; height: 76

        Text {
            visible: orbRoot.userText.length > 0
            x: 0; y: 0; width: 740
            horizontalAlignment: Text.AlignHCenter
            text: orbRoot.userText
            color: "#9A968C"; font.family: orbRoot.uiFont; font.pixelSize: 11
            elide: Text.ElideRight; wrapMode: Text.NoWrap
        }
        Text {
            visible: orbRoot.aiText.length > 0
            x: 0; y: 22; width: 740; height: 50
            horizontalAlignment: Text.AlignHCenter
            text: orbRoot.aiText
            color: "#F7F6F1"; font.family: orbRoot.uiFont; font.pixelSize: 14
            wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; lineHeight: 1.25
        }
    }

    Text {
        x: 80; y: 272; width: 800; horizontalAlignment: Text.AlignHCenter
        text: orbRoot.statusText.length > 0 ? orbRoot.statusText : (orbRoot.state === "listening" ? "点击小球结束说话并发送" : "")
        color: orbRoot.state === "error" ? "#FCA5A5" : "#6E6B64"
        font.family: orbRoot.uiFont; font.pixelSize: 10
        elide: Text.ElideRight
    }

    // orb touch target above everything else in the black area (except back)
    MouseArea {
        x: (960 - 220) / 2; y: 12; width: 220; height: 200
        z: 5
        onClicked: orbRoot.tapOrb()
    }

    Timer {
        id: voiceTimer
        interval: 1000
        repeat: true
        onTriggered: {
            if (!orbRoot.visible) return
            orbRoot.seconds++
            if (orbRoot.seconds >= 30) orbRoot.stopListening()
        }
    }

    Timer {
        id: speakTimer
        interval: 400
        repeat: true
        onTriggered: orbRoot.pollSpeak()
    }

    Timer {
        id: restartListenTimer
        interval: 800
        repeat: false
        onTriggered: {
            if (orbRoot.visible && orbRoot.state !== "speaking")
                orbRoot.startListening()
        }
    }
}
