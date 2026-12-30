import QtQuick 2.12
import "Theme.js" as Theme

// Shared Claude-styled compact keyboard sheet (960x288, full-screen): input
// row + voice, status/candidate row, 3 QWERTY rows + function row.
// Used by Chat, Music and Bilibili pages.
Item {
    id: panelRoot
    width: 960
    height: 288
    visible: false

    property string uiFont: Theme.font
    property var interactionCallback: null
    property string placeholder: "问点什么…"
    property string sendLabel: "发送"
    property bool busy: false

    property var pinyinMap: ({})
    property bool resourcesLoaded: false
    property string langMode: "zh"
    property bool symbolMode: false
    property bool shifted: false
    property string inputText: ""
    property string composing: ""
    property var candidates: []
    property var pageCandidates: []
    property int candidatePage: 0
    property int candidatePageSize: 7
    property int candidatePageCount: 1

    property bool voiceRecording: false
    property bool voiceBusy: false
    property bool voiceDiscard: false
    property int voiceSeconds: 0
    property string statusText: ""
    property color statusColor: Theme.textMuted

    signal submitted(string text)
    // Emitted after the sheet has hidden itself via the 收起 button.
    // Pages can use it for optional sync; no wiring is required.
    signal closeRequested()

    // ---------------- lifecycle / public API ----------------

    function show(placeholderText, labelText) {
        // Omitted/null args keep the current values; explicit strings (even "")
        // are applied so pages can clear a placeholder when needed.
        if (placeholderText !== undefined && placeholderText !== null)
            placeholder = String(placeholderText)
        if (labelText !== undefined && labelText !== null)
            sendLabel = String(labelText)
        loadResources()
        clearStatus()
        if (!visible) {
            // Keep inputText (a draft/query can be pre-filled with setInput),
            // but drop transient composing/symbol state from the last session.
            composing = ""
            updateCandidates()
            symbolMode = false
            shifted = false
            visible = true
        }
        notifyInteraction()
    }

    function hide() {
        if (voiceRecording || voiceBusy)
            cancelVoice()
        if (visible)
            visible = false
    }

    function clearInput() {
        setInput("")
    }

    function setInput(text) {
        inputText = (text === undefined || text === null) ? "" : String(text)
        composing = ""
        updateCandidates()
        clearStatus()
        notifyInteraction()
    }

    // ---------------- resources / helpers ----------------

    Timer {
        id: voiceTimer
        interval: 1000
        repeat: true
        onTriggered: {
            if (!panelRoot.voiceRecording || panelRoot.voiceBusy)
                return
            panelRoot.voiceSeconds++
            panelRoot.setStatus("正在听… " + panelRoot.voiceSeconds + " 秒（再点一次停止）", Theme.amber)
            if (panelRoot.voiceSeconds >= 30)
                panelRoot.voiceStop()
        }
    }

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
        var raw = readText("/userdata/f6app/pinyin_candidates.json")
        try {
            if (raw.length > 0)
                pinyinMap = JSON.parse(raw)
        } catch (e) {
            console.log("pinyin map parse failed: " + e)
        }
        resourcesLoaded = true
    }

    function notifyInteraction() {
        if (interactionCallback)
            interactionCallback()
    }

    function setStatus(text, color) {
        statusText = text
        statusColor = color ? color : Theme.textMuted
    }

    function clearStatus() {
        statusText = ""
        statusColor = Theme.textMuted
    }

    function keyboardEnabled() {
        return !busy && !voiceRecording && !voiceBusy
    }

    // ---------------- pinyin input ----------------

    function refreshCandidatePage() {
        var pages = Math.max(1, Math.ceil(candidates.length / candidatePageSize))
        if (candidatePage >= pages)
            candidatePage = pages - 1
        if (candidatePage < 0)
            candidatePage = 0
        candidatePageCount = pages
        pageCandidates = candidates.slice(candidatePage * candidatePageSize,
                                           (candidatePage + 1) * candidatePageSize)
    }

    function updateCandidates() {
        if (composing.length === 0) {
            candidates = []
            pageCandidates = []
            candidatePage = 0
            candidatePageCount = 1
            return
        }
        var list = pinyinMap[composing]
        candidates = list ? list : []
        candidatePage = 0
        refreshCandidatePage()
    }

    function candidatePrev() {
        if (candidatePage > 0) {
            candidatePage--
            refreshCandidatePage()
        }
        notifyInteraction()
    }

    function candidateNext() {
        if (candidatePage + 1 < candidatePageCount) {
            candidatePage++
            refreshCandidatePage()
        }
        notifyInteraction()
    }

    function typeLetter(ch) {
        if (busy || voiceRecording || voiceBusy)
            return
        clearStatus()
        if (langMode === "en") {
            inputText += shifted ? ch.toUpperCase() : ch
            shifted = false
        } else {
            composing += ch
            updateCandidates()
        }
        notifyInteraction()
    }

    function appendSymbol(s) {
        if (busy || voiceRecording || voiceBusy)
            return
        clearStatus()
        inputText += s
        notifyInteraction()
    }

    function typePunctuation(zh, en) {
        if (busy || voiceRecording || voiceBusy)
            return
        clearStatus()
        inputText += (langMode === "zh" ? zh : en)
        notifyInteraction()
    }

    function selectCandidate(word) {
        if (busy || voiceRecording || voiceBusy)
            return
        inputText += word
        composing = ""
        updateCandidates()
        clearStatus()
        notifyInteraction()
    }

    function spaceKey() {
        if (busy || voiceRecording || voiceBusy)
            return
        clearStatus()
        if (langMode === "zh" && composing.length > 0) {
            if (candidates.length > 0) {
                inputText += candidates[0]
                composing = ""
                updateCandidates()
            } else {
                composing = ""
                updateCandidates()
                inputText += " "
            }
        } else {
            inputText += " "
        }
        notifyInteraction()
    }

    function backspaceKey() {
        if (busy || voiceRecording || voiceBusy)
            return
        clearStatus()
        if (composing.length > 0) {
            composing = composing.slice(0, -1)
            updateCandidates()
        } else if (inputText.length > 0) {
            inputText = inputText.slice(0, -1)
        }
        notifyInteraction()
    }

    function toggleLanguage() {
        if (busy || voiceRecording || voiceBusy)
            return
        langMode = (langMode === "zh") ? "en" : "zh"
        composing = ""
        updateCandidates()
        shifted = false
        clearStatus()
        notifyInteraction()
    }

    function toggleSymbols() {
        if (busy || voiceRecording || voiceBusy)
            return
        symbolMode = !symbolMode
        clearStatus()
        notifyInteraction()
    }

    function toggleShift() {
        if (busy || voiceRecording || voiceBusy || langMode !== "en")
            return
        shifted = !shifted
        notifyInteraction()
    }

    function inputDisplayText() {
        var t = inputText
        if (composing.length > 0) {
            if (t.length > 0)
                t += " "
            t += composing
        }
        return t
    }

    // ---------------- voice ----------------

    function cancelVoice() {
        if (!voiceRecording && !voiceBusy)
            return
        voiceDiscard = true
        voiceTimer.stop()
        voiceRecording = false
        clearStatus()
        if (voiceBusy)
            return
        voiceBusy = true
        sendVoiceCancel()
    }

    function sendVoiceCancel() {
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8765/cancel", true)
        xhr.timeout = 10000
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE)
                panelRoot.voiceBusy = false
        }
        xhr.onerror = function() { panelRoot.voiceBusy = false }
        xhr.ontimeout = function() { panelRoot.voiceBusy = false }
        xhr.send()
    }

    function toggleVoice() {
        if (busy || voiceBusy)
            return
        if (voiceRecording)
            voiceStop()
        else
            voiceStart()
    }

    function voiceStart() {
        if (busy || voiceBusy || voiceRecording)
            return
        voiceDiscard = false
        voiceBusy = true
        inputText = ""
        composing = ""
        updateCandidates()
        clearStatus()
        setStatus("正在打开麦克风…", Theme.amber)
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8765/start", true)
        xhr.timeout = 10000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (panelRoot.voiceDiscard) {
                panelRoot.sendVoiceCancel()
                return
            }
            if (xhr.status === 200 && j && j.ok) {
                panelRoot.voiceBusy = false
                panelRoot.voiceRecording = true
                panelRoot.voiceSeconds = 0
                voiceTimer.start()
                panelRoot.setStatus("正在听… 再点一次停止", Theme.amber)
            } else {
                panelRoot.voiceBusy = false
                panelRoot.voiceRecording = false
                panelRoot.setStatus((j && j.error) ? j.error : "语音服务未响应", Theme.danger)
            }
        }
        xhr.onerror = function() {
            panelRoot.voiceRecording = false
            panelRoot.setStatus("语音服务未启动", Theme.danger)
            panelRoot.sendVoiceCancel()
        }
        xhr.ontimeout = function() {
            panelRoot.voiceRecording = false
            panelRoot.setStatus("语音启动超时", Theme.danger)
            panelRoot.sendVoiceCancel()
        }
        xhr.send()
    }

    function voiceStop() {
        if (busy || voiceBusy || !voiceRecording)
            return
        voiceDiscard = false
        voiceBusy = true
        voiceTimer.stop()
        setStatus("正在识别…", Theme.amber)
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "http://127.0.0.1:8765/stop", true)
        xhr.timeout = 120000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            panelRoot.voiceBusy = false
            panelRoot.voiceRecording = false
            voiceTimer.stop()
            if (panelRoot.voiceDiscard) {
                panelRoot.clearStatus()
                return
            }
            var j = null
            try { j = JSON.parse(xhr.responseText) } catch (e) {}
            if (xhr.status === 200 && j && j.ok) {
                var text = (j.text || "").trim()
                if (text.length === 0) {
                    panelRoot.setStatus("没听清，请再说一次", Theme.amber)
                    return
                }
                if (!panelRoot.visible) {
                    panelRoot.clearStatus()
                    return
                }
                panelRoot.clearStatus()
                panelRoot.inputText = text
                panelRoot.composing = ""
                panelRoot.updateCandidates()
                panelRoot.submitted(text)
            } else {
                panelRoot.setStatus((j && j.error) ? j.error : "语音识别失败", Theme.danger)
            }
        }
        xhr.onerror = function() {
            panelRoot.voiceBusy = false
            panelRoot.voiceRecording = false
            voiceTimer.stop()
            panelRoot.setStatus("语音服务未响应", Theme.danger)
        }
        xhr.ontimeout = function() {
            panelRoot.voiceBusy = false
            panelRoot.voiceRecording = false
            voiceTimer.stop()
            panelRoot.setStatus("语音识别超时", Theme.danger)
        }
        xhr.send()
    }

    function sendEnabled() {
        return !busy && !voiceRecording && !voiceBusy && composing.length === 0 && inputText.trim().length > 0
    }

    function submit() {
        if (busy || voiceRecording || voiceBusy || composing.length > 0)
            return
        var q = inputText.trim()
        if (q.length === 0)
            return
        clearStatus()
        notifyInteraction()
        submitted(q)
    }

    Component.onCompleted: {
        if (visible)
            loadResources()
    }

    onVisibleChanged: {
        if (visible && !resourcesLoaded)
            loadResources()
        if (!visible)
            cancelVoice()
    }

    // ---------------- sheet background ----------------

    // Compact sheet fills the whole 960x288 screen: full-bleed white with a
    // warm hairline on the top edge so it still reads as a sheet over the page.
    Rectangle {
        id: sheetBg
        anchors.fill: parent
        color: Theme.surface
    }

    Rectangle {
        x: 0
        y: 0
        width: parent.width
        height: 1
        color: Theme.border
    }

    // ---------------- input row ----------------

    Rectangle {
        id: inputBox
        x: 24
        y: 10
        width: 780
        height: 40
        radius: 12
        color: (panelRoot.voiceRecording || panelRoot.voiceBusy) ? "#FFF8F4" : Theme.surfaceAlt
        border.width: 1
        border.color: panelRoot.voiceRecording ? Theme.accent
                      : (panelRoot.voiceBusy ? Theme.amber : Theme.border)

        Text {
            id: inputDisplay
            visible: panelRoot.inputDisplayText().length > 0
            x: 14
            y: 0
            width: parent.width - 28
            height: parent.height
            text: panelRoot.inputDisplayText() + "|"
            color: Theme.text
            font.family: panelRoot.uiFont
            font.pixelSize: 16
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideLeft
            wrapMode: Text.NoWrap
        }

        Text {
            id: inputPlaceholder
            visible: panelRoot.inputDisplayText().length === 0
            x: 14
            y: 0
            width: parent.width - 28
            height: parent.height
            text: panelRoot.placeholder
            color: Theme.textMuted
            font.family: panelRoot.uiFont
            font.pixelSize: 15
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }
    }

    // voice button: 语音 / 停止 / …
    Rectangle {
        id: voiceBtn
        x: 812
        y: 10
        width: 68
        height: 40
        radius: 12
        property bool active: panelRoot.voiceRecording
        property bool waiting: panelRoot.voiceBusy
        property bool usable: !panelRoot.busy && !panelRoot.voiceBusy
        color: active ? Theme.accent : (waiting ? Theme.accentSoft : Theme.surfaceAlt)
        border.width: 1
        border.color: active ? Theme.accent : (waiting ? Theme.accent : Theme.border)
        opacity: usable ? 1.0 : 0.5

        Row {
            anchors.centerIn: parent
            spacing: 4

            AppIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "mic"
                tone: voiceBtn.active ? "white" : (voiceBtn.waiting ? "amber" : "sageDark")
                iconSize: 15
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: panelRoot.voiceBusy ? "…" : (panelRoot.voiceRecording ? "停止" : "语音")
                color: voiceBtn.active ? "#FFFFFF" : (voiceBtn.waiting ? Theme.amber : Theme.textSecondary)
                font.family: panelRoot.uiFont
                font.pixelSize: 13
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: voiceBtn.usable
            onClicked: panelRoot.toggleVoice()
        }
    }

    // collapse button: 收起 (hides the sheet itself, then notifies pages)
    Rectangle {
        id: closeBtn
        x: 888
        y: 10
        width: 48
        height: 40
        radius: 12
        color: closeMouse.pressed ? Theme.accentSoft : Theme.surfaceAlt
        border.width: 1
        border.color: Theme.border

        Text {
            anchors.centerIn: parent
            text: "收起"
            color: Theme.textSecondary
            font.family: panelRoot.uiFont
            font.pixelSize: 12
        }

        MouseArea {
            id: closeMouse
            anchors.fill: parent
            onClicked: {
                panelRoot.hide()
                panelRoot.closeRequested()
            }
        }
    }

    // ---------------- status / candidate row ----------------

    Item {
        id: statusRow
        x: 24
        y: 53
        width: 912
        height: 30

        // recording / ASR status chip
        Rectangle {
            id: statusPill
            visible: panelRoot.statusText.length > 0
            anchors.verticalCenter: parent.verticalCenter
            width: statusContent.width + 22
            height: 26
            radius: 13
            color: panelRoot.statusColor === Theme.danger ? "#FBEDED"
                   : (panelRoot.statusColor === Theme.amber ? "#FBF4E8" : Theme.accentSoft)

            Row {
                id: statusContent
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 11
                spacing: 7

                Item {
                    width: 7
                    height: 20
                    Rectangle {
                        anchors.centerIn: parent
                        width: 7
                        height: 7
                        radius: 3.5
                        color: panelRoot.statusColor
                    }
                }

                Text {
                    height: 20
                    text: panelRoot.statusText
                    color: panelRoot.statusColor
                    font.family: panelRoot.uiFont
                    font.pixelSize: 13
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }
            }
        }

        // idle hint
        Text {
            visible: panelRoot.statusText.length === 0 && panelRoot.composing.length === 0
            anchors.verticalCenter: parent.verticalCenter
            text: panelRoot.symbolMode ? "数字/符号输入"
                  : (panelRoot.langMode === "zh" ? "中文输入 · 输入字母后选候选字" : "英文输入 · 直接输入字母")
            color: Theme.textMuted
            font.family: panelRoot.uiFont
            font.pixelSize: 12
        }

        // composing but no candidates
        Text {
            visible: panelRoot.statusText.length === 0 && panelRoot.composing.length > 0 && panelRoot.candidates.length === 0
            anchors.verticalCenter: parent.verticalCenter
            text: "无候选，按退格修改"
            color: Theme.amber
            font.family: panelRoot.uiFont
            font.pixelSize: 12
        }

        // candidates: [pinyin] ◀ c1 c2 c3 c4 c5 c6 c7 ▶
        Row {
            visible: panelRoot.statusText.length === 0 && panelRoot.composing.length > 0 && panelRoot.candidates.length > 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Text {
                height: 30
                width: Math.min(implicitWidth, 66)
                text: panelRoot.composing
                color: Theme.accentStrong
                font.family: panelRoot.uiFont
                font.pixelSize: 13
                font.bold: true
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
                maximumLineCount: 1
            }

            KeyButton {
                label: "◀"
                keyWidth: 36
                keyHeight: 30
                textPixelSize: 11
                baseColor: "#F7F4EE"
                pressedColor: Theme.accentSoft
                textColor: Theme.textSecondary
                borderColor: Theme.border
                radius: 10
                enabled: panelRoot.keyboardEnabled() && panelRoot.candidatePage > 0
                interactionCallback: panelRoot.interactionCallback
                clickCallback: function() { panelRoot.candidatePrev() }
            }

            Repeater {
                model: panelRoot.pageCandidates
                delegate: KeyButton {
                    label: modelData
                    keyWidth: 100
                    keyHeight: 30
                    textPixelSize: modelData.length > 4 ? 11 : (modelData.length > 3 ? 13 : 15)
                    baseColor: "#F7F4EE"
                    pressedColor: Theme.accentSoft
                    textColor: Theme.text
                    borderColor: Theme.border
                    radius: 10
                    enabled: panelRoot.keyboardEnabled()
                    interactionCallback: panelRoot.interactionCallback
                    clickCallback: function() { panelRoot.selectCandidate(modelData) }
                }
            }

            KeyButton {
                label: "▶"
                keyWidth: 36
                keyHeight: 30
                textPixelSize: 11
                baseColor: "#F7F4EE"
                pressedColor: Theme.accentSoft
                textColor: Theme.textSecondary
                borderColor: Theme.border
                radius: 10
                enabled: panelRoot.keyboardEnabled() && panelRoot.candidatePage + 1 < panelRoot.candidatePageCount
                interactionCallback: panelRoot.interactionCallback
                clickCallback: function() { panelRoot.candidateNext() }
            }
        }
    }

    // ---------------- letter keyboard ----------------

    Row {
        x: 24
        y: 86
        spacing: 8
        visible: !panelRoot.symbolMode

        Repeater {
            model: ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"]
            delegate: KeyButton {
                label: panelRoot.langMode === "en" && panelRoot.shifted ? modelData.toUpperCase() : modelData
                keyWidth: 84
                keyHeight: 42
                textPixelSize: 19
                radius: 10
                enabled: panelRoot.keyboardEnabled()
                interactionCallback: panelRoot.interactionCallback
                clickCallback: function() { panelRoot.typeLetter(modelData) }
            }
        }
    }

    Row {
        x: 24
        y: 133
        spacing: 8
        visible: !panelRoot.symbolMode

        Repeater {
            model: ["a", "s", "d", "f", "g", "h", "j", "k", "l"]
            delegate: KeyButton {
                label: panelRoot.langMode === "en" && panelRoot.shifted ? modelData.toUpperCase() : modelData
                keyWidth: 84
                keyHeight: 42
                textPixelSize: 19
                radius: 10
                enabled: panelRoot.keyboardEnabled()
                interactionCallback: panelRoot.interactionCallback
                clickCallback: function() { panelRoot.typeLetter(modelData) }
            }
        }

        KeyButton {
            label: panelRoot.langMode === "zh" ? "，" : ","
            keyWidth: 84
            keyHeight: 42
            textPixelSize: 18
            radius: 10
            enabled: panelRoot.keyboardEnabled()
            interactionCallback: panelRoot.interactionCallback
            clickCallback: function() { panelRoot.typePunctuation("，", ",") }
        }
    }

    Row {
        x: 24
        y: 180
        spacing: 8
        visible: !panelRoot.symbolMode

        KeyButton {
            label: "⇧"
            keyWidth: 84
            keyHeight: 42
            textPixelSize: 19
            baseColor: panelRoot.shifted ? Theme.accentSoft : "#F7F4EE"
            pressedColor: Theme.accentSoft
            textColor: panelRoot.shifted ? Theme.accentStrong : Theme.text
            borderColor: panelRoot.shifted ? Theme.accent : Theme.border
            radius: 10
            enabled: panelRoot.keyboardEnabled() && panelRoot.langMode === "en"
            interactionCallback: panelRoot.interactionCallback
            clickCallback: function() { panelRoot.toggleShift() }
        }

        Repeater {
            model: ["z", "x", "c", "v", "b", "n", "m"]
            delegate: KeyButton {
                label: panelRoot.langMode === "en" && panelRoot.shifted ? modelData.toUpperCase() : modelData
                keyWidth: 84
                keyHeight: 42
                textPixelSize: 19
                radius: 10
                enabled: panelRoot.keyboardEnabled()
                interactionCallback: panelRoot.interactionCallback
                clickCallback: function() { panelRoot.typeLetter(modelData) }
            }
        }

        KeyButton {
            label: panelRoot.langMode === "zh" ? "。" : "."
            keyWidth: 84
            keyHeight: 42
            textPixelSize: 18
            radius: 10
            enabled: panelRoot.keyboardEnabled()
            interactionCallback: panelRoot.interactionCallback
            clickCallback: function() { panelRoot.typePunctuation("。", ".") }
        }

        KeyButton {
            label: panelRoot.langMode === "zh" ? "？" : "?"
            keyWidth: 84
            keyHeight: 42
            textPixelSize: 18
            radius: 10
            enabled: panelRoot.keyboardEnabled()
            interactionCallback: panelRoot.interactionCallback
            clickCallback: function() { panelRoot.typePunctuation("？", "?") }
        }
    }

    // ---------------- symbol keyboard ----------------

    Row {
        x: 24
        y: 86
        spacing: 8
        visible: panelRoot.symbolMode

        Repeater {
            model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
            delegate: KeyButton {
                label: modelData
                keyWidth: 84
                keyHeight: 42
                textPixelSize: 19
                radius: 10
                enabled: panelRoot.keyboardEnabled()
                interactionCallback: panelRoot.interactionCallback
                clickCallback: function() { panelRoot.appendSymbol(modelData) }
            }
        }
    }

    Row {
        x: 24
        y: 133
        spacing: 8
        visible: panelRoot.symbolMode

        Repeater {
            model: ["-", "/", ":", ";", "(", ")", "¥", "&", "@", "\""]
            delegate: KeyButton {
                label: modelData
                keyWidth: 84
                keyHeight: 42
                textPixelSize: 18
                radius: 10
                enabled: panelRoot.keyboardEnabled()
                interactionCallback: panelRoot.interactionCallback
                clickCallback: function() { panelRoot.appendSymbol(modelData) }
            }
        }
    }

    Row {
        x: 24
        y: 180
        spacing: 8
        visible: panelRoot.symbolMode

        Repeater {
            model: ["'", ".", ",", "?", "!", "+", "=", "*", "#", "%"]
            delegate: KeyButton {
                label: modelData
                keyWidth: 84
                keyHeight: 42
                textPixelSize: 18
                radius: 10
                enabled: panelRoot.keyboardEnabled()
                interactionCallback: panelRoot.interactionCallback
                clickCallback: function() { panelRoot.appendSymbol(modelData) }
            }
        }
    }

    // ---------------- bottom function row ----------------

    Row {
        x: 24
        y: 227
        spacing: 8

        KeyButton {
            label: "中/英"
            keyWidth: 100
            keyHeight: 42
            textPixelSize: 15
            baseColor: "#F7F4EE"
            pressedColor: Theme.accentSoft
            textColor: Theme.text
            radius: 10
            enabled: panelRoot.keyboardEnabled()
            interactionCallback: panelRoot.interactionCallback
            clickCallback: function() { panelRoot.toggleLanguage() }
        }

        KeyButton {
            label: panelRoot.symbolMode ? "字母" : "123"
            keyWidth: 100
            keyHeight: 42
            textPixelSize: 15
            baseColor: "#F7F4EE"
            pressedColor: Theme.accentSoft
            textColor: Theme.text
            radius: 10
            enabled: panelRoot.keyboardEnabled()
            interactionCallback: panelRoot.interactionCallback
            clickCallback: function() { panelRoot.toggleSymbols() }
        }

        KeyButton {
            label: "空格"
            keyWidth: 448
            keyHeight: 42
            textPixelSize: 15
            baseColor: "#F7F4EE"
            pressedColor: Theme.accentSoft
            textColor: Theme.text
            radius: 10
            enabled: panelRoot.keyboardEnabled()
            interactionCallback: panelRoot.interactionCallback
            clickCallback: function() { panelRoot.spaceKey() }
        }

        KeyButton {
            label: "退格"
            keyWidth: 100
            keyHeight: 42
            textPixelSize: 15
            baseColor: "#F7F4EE"
            pressedColor: Theme.accentSoft
            textColor: Theme.text
            radius: 10
            enabled: panelRoot.keyboardEnabled()
            interactionCallback: panelRoot.interactionCallback
            clickCallback: function() { panelRoot.backspaceKey() }
        }

        KeyButton {
            label: panelRoot.busy ? "…" : panelRoot.sendLabel
            keyWidth: 132
            keyHeight: 42
            textPixelSize: 16
            baseColor: Theme.accent
            pressedColor: Theme.accentStrong
            textColor: "#FFFFFF"
            borderColor: Theme.accent
            pressedBorderColor: Theme.accentStrong
            radius: 11
            fontBold: true
            enabled: panelRoot.sendEnabled()
            interactionCallback: panelRoot.interactionCallback
            clickCallback: function() { panelRoot.submit() }
        }
    }
}
