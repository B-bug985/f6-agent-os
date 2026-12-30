import QtQuick 2.12
import "Theme.js" as Theme

Item {
    id: pageRoot
    width: 960
    height: 288

    property bool hideMedia: false
    property string bgSpec: "color:#F7F6F1"
    property var interactionCallback: function() {}

    // Test/compat surface used by existing photo/scan test harnesses.
    property string inputText: ""
    property bool busy: false
    property var apiMessages: []
    property var activeXhr: null
    property int requestSerial: 0
    property string photoDraftText: ""
    property string statusText: ""
    property color statusColor: Theme.textMuted
    property string apiKey: ""
    property bool resourcesLoaded: false
    property string greetingText: "你好"
    property string systemPrompt: "你是运行在步步高词典笔 F6 上的 AI 助手。请用简洁、准确的中文回答；必要时分点说明。回答尽量适合小屏幕阅读，不要输出过长。不要编造，不确定时请明确说明。"

    signal navigateRequested(int page)
    signal stockRequested()
    signal voiceOrbRequested()

    ListModel { id: chatModel }

    function readText(path) {
        try {
            var xhr = new XMLHttpRequest()
            xhr.open("GET", "file://" + path, false)
            xhr.send()
            if (xhr.status === 200 || xhr.status === 0)
                return String(xhr.responseText).trim()
        } catch (e) {
            console.log("readText failed: " + path + " " + e)
        }
        return ""
    }

    function loadResources() {
        if (resourcesLoaded)
            return
        resourcesLoaded = true
        apiKey = readText("/userdata/f6app/deepseek_key")
    }

    function notifyInteraction() {
        if (visible && interactionCallback) {
            try { interactionCallback() } catch (e) {}
        }
    }

    function setStatus(text, color) {
        statusText = text
        statusColor = color || Theme.textMuted
    }

    function clearStatus() {
        statusText = ""
        statusColor = Theme.textMuted
    }

    function cleanMarkdown(t) {
        if (!t)
            return t
        t = t.replace(/\*\*([^*]+)\*\*/g, "$1")
        t = t.replace(/__([^_]+)__/g, "$1")
        t = t.replace(/`([^`]*)`/g, "$1")
        t = t.replace(/^\s{0,3}#{1,6}\s+/gm, "")
        t = t.replace(/^\s{0,3}[-*]\s+/gm, "• ")
        return t
    }

    function scrollToBottom() {
        scrollTimer.restart()
    }

    function appendChat(role, content, image) {
        chatModel.append({ "role": role, "content": content, "image": image || "" })
        if (visible) scrollToBottom()
    }

    function updateGreeting() {
        var h = new Date().getHours()
        if (h < 6)
            greetingText = "夜深了"
        else if (h < 12)
            greetingText = "早上好"
        else if (h < 18)
            greetingText = "下午好"
        else
            greetingText = "晚上好"
    }

    function openInput(placeholder, initialText) {
        if (busy) {
            setStatus("正在回答，请稍候", Theme.amber)
            return
        }
        inputSheet.show(placeholder || "问点什么，或者拍一张照片…", "发送")
        if (initialText && initialText.length > 0)
            inputSheet.setInput(initialText)
        notifyInteraction()
    }

    function closeInput() {
        inputSheet.cancelVoice()
        inputSheet.hide()
    }

    function openVoiceOrb() {
        if (busy) {
            setStatus("正在回答，请稍候再语音对话", Theme.amber)
            return
        }
        closeInput()
        clearStatus()
        voiceOrb.open()
        voiceOrbRequested()
        notifyInteraction()
    }

    function appendVoiceTurn(userText, aiText) {
        var u = (userText || "").trim()
        var a = (aiText || "").trim()
        if (u.length > 0) {
            appendChat("user", u)
            apiMessages.push({ "role": "user", "content": u })
        }
        if (a.length > 0) {
            appendChat("assistant", a)
            apiMessages.push({ "role": "assistant", "content": a })
        }
        notifyInteraction()
    }

    function openScan() {
        if (busy) {
            setStatus("正在回答，请稍候再扫题", Theme.amber)
            return
        }
        var draft = inputSheet.visible ? inputSheet.inputText.trim() : inputText.trim()
        photoDraftText = draft
        closeInput()
        clearStatus()
        scanOverlay.open("scan", draft)
        notifyInteraction()
    }

    function openPhoto() {
        if (busy) {
            setStatus("正在回答，请稍候再拍照", Theme.amber)
            return
        }
        var draft = inputSheet.visible ? inputSheet.inputText.trim() : inputText.trim()
        photoDraftText = draft
        closeInput()
        clearStatus()
        scanOverlay.open("photo", draft)
        notifyInteraction()
    }

    function newChat() {
        inputSheet.cancelVoice()
        inputSheet.hide()
        inputSheet.clearInput()
        scanOverlay.close()
        if (voiceOrb.visible) voiceOrb.close()
        requestSerial++
        if (activeXhr) {
            try { activeXhr.abort() } catch (e) {}
            activeXhr = null
        }
        busy = false
        chatModel.clear()
        apiMessages = []
        inputText = ""
        photoDraftText = ""
        clearStatus()
        notifyInteraction()
    }

    function sendQuestion() {
        if (busy)
            return
        var q = (inputText.length > 0 ? inputText : (inputSheet.visible ? inputSheet.inputText : "")).trim()
        if (q.length === 0)
            return
        inputText = ""
        sendQuestionText(q)
    }

    function sendQuestionText(q) {
        q = (q || "").trim()
        if (busy || q.length === 0 || !visible)
            return
        if (!resourcesLoaded)
            loadResources()
        if (apiKey.length === 0) {
            setStatus("未配置 API Key", Theme.danger)
            return
        }
        if (q.length > 4000)
            q = q.substring(0, 4000)

        inputSheet.hide()
        inputSheet.clearInput()
        inputText = ""
        appendChat("user", q)
        apiMessages.push({ "role": "user", "content": q })
        clearStatus()
        busy = true
        setStatus("正在思考…", Theme.amber)

        var serial = ++requestSerial
        var history = apiMessages.slice(-10)
        var messages = [{ "role": "system", "content": systemPrompt }].concat(history)
        var body = JSON.stringify({
            "model": "deepseek-flash",
            "messages": messages,
            "thinking": { "type": "disabled" },
            "max_tokens": 2048,
            "stream": false
        })

        var xhr = new XMLHttpRequest()
        activeXhr = xhr
        xhr.open("POST", "https://api.deepseek.com/chat/completions", true)
        xhr.setRequestHeader("Content-Type", "application/json")
        xhr.setRequestHeader("Authorization", "Bearer " + apiKey)
        xhr.timeout = 60000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            if (serial !== requestSerial)
                return
            activeXhr = null
            busy = false
            if (xhr.status === 200) {
                try {
                    var j = JSON.parse(xhr.responseText)
                    var content = ""
                    if (j.choices && j.choices.length > 0 && j.choices[0].message)
                        content = j.choices[0].message.content || ""
                    if (content.length > 0) {
                        appendChat("assistant", content)
                        apiMessages.push({ "role": "assistant", "content": content })
                        clearStatus()
                    } else {
                        setStatus("API 返回为空", Theme.danger)
                    }
                } catch (e) {
                    setStatus("解析响应失败", Theme.danger)
                }
            } else {
                var msg = "请求失败 (" + xhr.status + ")"
                try {
                    var j2 = JSON.parse(xhr.responseText)
                    if (j2.error && j2.error.message)
                        msg = j2.error.message
                } catch (e) {}
                setStatus(msg, Theme.danger)
            }
            notifyInteraction()
        }
        xhr.onerror = function() {
            if (serial !== requestSerial) return
            activeXhr = null
            busy = false
            setStatus("网络错误，请检查 WiFi", Theme.danger)
            notifyInteraction()
        }
        xhr.ontimeout = function() {
            if (serial !== requestSerial) return
            activeXhr = null
            busy = false
            setStatus("请求超时", Theme.danger)
            notifyInteraction()
        }
        xhr.send(body)
        notifyInteraction()
    }

    function sendScanImage(imagePath, imageBase64) {
        sendImageMessage(imagePath, imageBase64, "scan")
    }

    function sendPhotoImage(imagePath, imageBase64, userText) {
        photoDraftText = (userText || "").trim()
        sendImageMessage(imagePath, imageBase64, "photo")
    }

    function sendImageMessage(imagePath, imageBase64, mode) {
        if (busy)
            return
        if (!resourcesLoaded)
            loadResources()
        if (apiKey.length === 0) {
            setStatus("未配置 API Key", Theme.danger)
            return
        }
        var isPhoto = mode === "photo"
        var display = "请解这道题"
        var prompt = "请识别图片中的题目，先给出答案，再分步骤讲解。不要使用 LaTeX，公式用普通文本写，回答适合小屏幕阅读；看不清或不完整时请直接说明，不要编造。"
        if (isPhoto) {
            var userText = photoDraftText.trim()
            if (userText.length > 0) {
                display = userText
                prompt = "请查看我发来的图片，并结合我的问题回答：" + userText + "\n如果图片不清晰或信息不足，请直接说明，不要编造。不要使用 LaTeX，公式用普通文本写，回答适合小屏幕阅读。"
            } else {
                display = "请查看这张照片"
                prompt = "请查看这张图片并回答；如果是题目，请给出答案和分步讲解；如果是物品、文字或场景，请说明你看到的内容。看不清或信息不足时请直接说明，不要编造。不要使用 LaTeX，公式用普通文本写，回答适合小屏幕阅读。"
            }
        }
        inputSheet.hide()
        inputSheet.clearInput()
        inputText = ""
        photoDraftText = ""
        var dataUrl = "data:image/jpeg;base64," + imageBase64
        appendChat("user", display, "file://" + imagePath)
        apiMessages.push({
            "role": "user",
            "content": [
                { "type": "text", "text": prompt },
                { "type": "image_url", "image_url": { "url": dataUrl } }
            ]
        })
        clearStatus()
        busy = true
        setStatus(isPhoto ? "正在看照片…" : "正在看题…", Theme.amber)

        var serial = ++requestSerial
        var history = apiMessages.slice(-10)
        var messages = [{ "role": "system", "content": systemPrompt }].concat(history)
        var body = JSON.stringify({
            "model": "deepseek-flash",
            "messages": messages,
            "thinking": { "type": "disabled" },
            "max_tokens": 2048,
            "stream": false
        })
        var xhr = new XMLHttpRequest()
        activeXhr = xhr
        xhr.open("POST", "https://api.deepseek.com/chat/completions", true)
        xhr.setRequestHeader("Content-Type", "application/json")
        xhr.setRequestHeader("Authorization", "Bearer " + apiKey)
        xhr.timeout = 90000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            if (serial !== requestSerial)
                return
            activeXhr = null
            busy = false
            if (xhr.status === 200) {
                try {
                    var j = JSON.parse(xhr.responseText)
                    var content = ""
                    if (j.choices && j.choices.length > 0 && j.choices[0].message)
                        content = j.choices[0].message.content || ""
                    if (content.length > 0) {
                        appendChat("assistant", content)
                        apiMessages.push({ "role": "assistant", "content": content })
                        clearStatus()
                    } else {
                        setStatus("API 返回为空", Theme.danger)
                    }
                } catch (e) {
                    setStatus("解析响应失败", Theme.danger)
                }
            } else {
                var msg = "请求失败 (" + xhr.status + ")"
                try {
                    var j2 = JSON.parse(xhr.responseText)
                    if (j2.error && j2.error.message)
                        msg = j2.error.message
                } catch (e) {}
                setStatus(msg, Theme.danger)
            }
            notifyInteraction()
        }
        xhr.onerror = function() {
            if (serial !== requestSerial) return
            activeXhr = null
            busy = false
            setStatus("网络错误，请检查 WiFi", Theme.danger)
            notifyInteraction()
        }
        xhr.ontimeout = function() {
            if (serial !== requestSerial) return
            activeXhr = null
            busy = false
            setStatus("请求超时", Theme.danger)
            notifyInteraction()
        }
        xhr.send(body)
        notifyInteraction()
    }

    Component.onCompleted: {
        updateGreeting()
        loadResources()
    }

    onVisibleChanged: {
        if (!visible) {
            closeInput()
            scanOverlay.close()
            if (voiceOrb.visible) voiceOrb.close()
        }
    }

    Chrome {
        currentPage: 0
        title: "对话"
        hideMedia: pageRoot.hideMedia
        showModel: true
        showNewChat: true
        showCapture: inputSheet.visible && !pageRoot.busy
        onNavigate: function(page) { pageRoot.navigateRequested(page) }
        onNewChatRequested: pageRoot.newChat()
        onStockRequested: pageRoot.stockRequested()
        onPhotoRequested: pageRoot.openPhoto()
        onScanRequested: pageRoot.openScan()
    }

    // ---------------- compact welcome / home (simplified) ----------------
    Item {
        visible: chatModel.count === 0
        x: 0; y: 0; width: 960; height: 288

        Text { x: 84; y: 64; text: pageRoot.greetingText; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 11 }

        Text {
            x: 84; y: 78
            textFormat: Text.StyledText
            text: "我是 <font color=\"" + Theme.accent + "\">F6 Agent</font>，今天帮你做点什么？"
            color: Theme.text; font.family: Theme.font; font.pixelSize: 21; font.bold: true
        }

        Rectangle {
            x: 768; y: 80; width: 116; height: 24; radius: 12
            color: Theme.surface; border.width: 1; border.color: "#E5E0D5"
            Rectangle { x: 9; y: 9; width: 5; height: 5; radius: 3; color: Theme.sage }
            Text { x: 19; y: 5; text: "Agent 在线"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
        }

        Rectangle {
            x: 84; y: 132; width: 792; height: 92; radius: 18
            color: Theme.surface; border.width: 1; border.color: "#E3DED3"

            MouseArea { anchors.fill: parent; onClicked: pageRoot.openInput("问点什么，或者拍一张照片…") }

            Text { x: 20; y: 12; text: "问点什么，或者拍一张照片…"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 13 }

            Row {
                x: 16; y: 40; spacing: 8
                Repeater {
                    model: [
                        { label: "拍照", icon: "camera", tone: "amberDark", color: "#F5F2EC", textColor: Theme.textSecondary },
                        { label: "扫题", icon: "scan-line", tone: "claudeDark", color: "#F5F2EC", textColor: Theme.textSecondary },
                        { label: "语音", icon: "mic", tone: "sageDark", color: "#F5F2EC", textColor: Theme.textSecondary },
                        { label: "对话", icon: "claude-logo", tone: "claude", color: "#FBF1E2", textColor: Theme.accentStrong }
                    ]
                    delegate: Rectangle {
                        width: 64; height: 28; radius: 14
                        color: modelData.color
                        border.width: modelData.label === "对话" ? 1 : 0
                        border.color: modelData.label === "对话" ? "#F0D9C8" : "transparent"
                        AppIcon { x: 9; y: 8; name: modelData.icon; tone: modelData.tone; iconSize: 12 }
                        Text { x: 26; y: 6; text: modelData.label; color: modelData.textColor; font.family: Theme.font; font.pixelSize: 11 }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (modelData.label === "拍照") pageRoot.openPhoto()
                                else if (modelData.label === "扫题") pageRoot.openScan()
                                else if (modelData.label === "语音") { pageRoot.openInput("说话或输入问题…"); inputSheet.toggleVoice() }
                                else pageRoot.openVoiceOrb()
                            }
                        }
                    }
                }
            }

            Rectangle {
                x: 738; y: 30; width: 32; height: 32; radius: 16; color: Theme.accent
                AppIcon { anchors.centerIn: parent; name: "arrow-up"; tone: "white"; iconSize: 15 }
                MouseArea { anchors.fill: parent; onClicked: pageRoot.openInput("问点什么，或者拍一张照片…") }
            }
        }
    }

    // ---------------- compact thread ----------------
    Flickable {
        id: chatFlick
        visible: chatModel.count > 0
        x: 84; y: 44; width: 792; height: 136
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: chatColumn.height
        onMovementStarted: pageRoot.notifyInteraction()

        Column {
            id: chatColumn
            width: chatFlick.width
            spacing: 8
            topPadding: 2
            bottomPadding: 8

            Repeater {
                model: chatModel
                delegate: Item {
                    id: msgItem
                    width: chatColumn.width
                    property bool isUser: model.role === "user"
                    height: isUser ? userCol.height + 4 : assistantRow.height + 6

                    Column {
                        id: userCol
                        visible: msgItem.isUser
                        anchors.right: parent.right
                        width: Math.min(460, parent.width)
                        spacing: 4

                        Item {
                            visible: model.image && model.image.length > 0
                            width: parent.width
                            height: visible ? 72 : 0
                            Image {
                                anchors.right: parent.right
                                width: 92; height: 69
                                source: model.image || ""
                                fillMode: Image.PreserveAspectFit
                                sourceSize.width: 184; sourceSize.height: 138
                                cache: false
                                asynchronous: false
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: userText.height + 16
                            radius: 12
                            color: Theme.userBubble
                            Text {
                                id: userText
                                x: 12; y: 8
                                width: parent.width - 24
                                text: model.content
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: 14
                                wrapMode: Text.Wrap
                            }
                        }
                    }

                    Row {
                        id: assistantRow
                        visible: !msgItem.isUser
                        x: 0
                        width: parent.width
                        spacing: 8
                        Rectangle {
                            width: 24; height: 24; radius: 8; color: Theme.accent
                            AppIcon { anchors.centerIn: parent; name: "claude-logo"; tone: "white"; iconSize: 15 }
                        }
                        Column {
                            width: parent.width - 32
                            spacing: 2
                            Text { text: "F6 Agent"; color: Theme.text; font.family: Theme.font; font.pixelSize: 11; font.bold: true }
                            Text { text: "DeepSeek V4.1 Flash"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 9 }
                            Text {
                                width: parent.width
                                text: pageRoot.cleanMarkdown(model.content)
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: 14
                                lineHeight: 1.3
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }
            }

            Row {
                visible: pageRoot.busy
                spacing: 8
                Rectangle {
                    width: 24; height: 24; radius: 8; color: Theme.accent
                    AppIcon { anchors.centerIn: parent; name: "claude-logo"; tone: "white"; iconSize: 15 }
                }
                Text { text: "正在思考…"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }

    Text {
        visible: chatModel.count > 0 && pageRoot.statusText.length > 0
        x: 84; y: 182; width: 792; height: 16
        text: pageRoot.statusText
        color: pageRoot.statusColor
        font.family: Theme.font
        font.pixelSize: 11
        elide: Text.ElideRight
    }

    // compact thread composer
    Rectangle {
        visible: chatModel.count > 0
        x: 84; y: 200; width: 792; height: 72; radius: 16
        color: Theme.surface; border.width: 1; border.color: "#E3DED3"

        MouseArea { anchors.fill: parent; onClicked: pageRoot.openInput("继续追问，或者再拍一张照片…") }

        Text { x: 18; y: 10; text: "继续追问，或者再拍一张照片…"; color: Theme.textMuted; font.family: Theme.font; font.pixelSize: 13 }

        Rectangle {
            x: 14; y: 38; width: 58; height: 25; radius: 12; color: "#F5F2EC"
            AppIcon { x: 7; y: 7; name: "camera"; tone: "amberDark"; iconSize: 11 }
            Text { x: 22; y: 5; text: "拍照"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
            MouseArea { anchors.fill: parent; onClicked: pageRoot.openPhoto() }
        }
        Rectangle {
            x: 78; y: 38; width: 58; height: 25; radius: 12; color: "#F5F2EC"
            AppIcon { x: 7; y: 7; name: "scan-line"; tone: "claudeDark"; iconSize: 11 }
            Text { x: 22; y: 5; text: "扫题"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
            MouseArea { anchors.fill: parent; onClicked: pageRoot.openScan() }
        }
        Rectangle {
            x: 142; y: 38; width: 58; height: 25; radius: 12; color: "#F5F2EC"
            AppIcon { x: 7; y: 7; name: "mic"; tone: "sageDark"; iconSize: 11 }
            Text { x: 22; y: 5; text: "语音"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10 }
            MouseArea { anchors.fill: parent; onClicked: { pageRoot.openInput("说话或输入问题…"); inputSheet.toggleVoice() } }
        }
        Rectangle {
            x: 206; y: 38; width: 58; height: 25; radius: 12; color: "#FBF1E2"
            AppIcon { x: 7; y: 7; name: "claude-logo"; tone: "claude"; iconSize: 11 }
            Text { x: 22; y: 5; text: "对话"; color: Theme.accentStrong; font.family: Theme.font; font.pixelSize: 10 }
            MouseArea { anchors.fill: parent; onClicked: pageRoot.openVoiceOrb() }
        }

        Rectangle {
            x: 738; y: 20; width: 32; height: 32; radius: 16; color: Theme.accent
            AppIcon { anchors.centerIn: parent; name: "arrow-up"; tone: "white"; iconSize: 15 }
            MouseArea { anchors.fill: parent; onClicked: pageRoot.openInput("继续追问，或者再拍一张照片…") }
        }
    }

    InputSheet {
        id: inputSheet
        x: 0; y: 0; width: 960; height: 288; z: 100
        placeholder: "问点什么，或者拍一张照片…"
        sendLabel: "发送"
        busy: pageRoot.busy
        onSubmitted: function(text) { pageRoot.sendQuestionText(text) }
    }

    ScanOverlay {
        id: scanOverlay
        uiFont: Theme.font
        interactionCallback: pageRoot.notifyInteraction
        onSendRequested: function(path, base64, mode) { pageRoot.sendImageMessage(path, base64, mode) }
    }

    VoiceOrb {
        id: voiceOrb
        uiFont: Theme.font
        interactionCallback: pageRoot.notifyInteraction
        onTurnCompleted: function(userText, aiText) { pageRoot.appendVoiceTurn(userText, aiText) }
        onClosed: { pageRoot.notifyInteraction() }
    }

    Timer {
        id: scrollTimer
        interval: 80
        repeat: false
        onTriggered: chatFlick.contentY = Math.max(0, chatFlick.contentHeight - chatFlick.height)
    }
}
