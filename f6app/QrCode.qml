import QtQuick 2.12
import "qrcode.js" as QrLib

Item {
    id: root
    property string text: ""
    property int quietZone: 2

    onTextChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: false

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.fillStyle = "#ffffff"
            ctx.fillRect(0, 0, width, height)
            if (!root.text || root.text.length === 0)
                return
            var qr = null
            try {
                qr = QrLib.createQrCode(root.text)
            } catch (e) {
                console.log("QR_ERROR", e)
                return
            }
            var n = qr.getModuleCount()
            var q = root.quietZone
            var total = n + 2 * q
            var cell = Math.min(width, height) / total
            var ox = (width - cell * total) / 2
            var oy = (height - cell * total) / 2
            ctx.fillStyle = "#000000"
            for (var r = 0; r < n; r++) {
                for (var c = 0; c < n; c++) {
                    if (qr.isDark(r, c))
                        ctx.fillRect(ox + (c + q) * cell, oy + (r + q) * cell, Math.ceil(cell), Math.ceil(cell))
                }
            }
        }
    }

    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()
    Component.onCompleted: canvas.requestPaint()
}
