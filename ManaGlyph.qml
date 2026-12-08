import QtQuick

Canvas {
  id: glyph

  property string symbol: "U"
  property color color: "#14161e"

  antialiasing: true
  smooth: true
  renderStrategy: Canvas.Cooperative

  onSymbolChanged: requestPaint()
  onColorChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()

  onPaint: {
    var ctx = getContext("2d")
    ctx.reset()
    ctx.clearRect(0, 0, width, height)
    ctx.fillStyle = glyph.color
    ctx.strokeStyle = glyph.color

    var cx = width / 2
    var cy = height / 2
    var r = Math.min(width, height) * 0.42
    var s = glyph.symbol

    if (s === "U") {
      // Crisp symmetric diamond
      ctx.beginPath()
      ctx.moveTo(cx, cy - r)
      ctx.lineTo(cx + r * 0.86, cy)
      ctx.lineTo(cx, cy + r)
      ctx.lineTo(cx - r * 0.86, cy)
      ctx.closePath()
      ctx.fill()
    } else if (s === "R") {
      // Optically centered upward triangle (centroid at cy)
      var topY = cy - r * 0.96
      var botY = cy + r * 0.78
      var halfW = r * 0.96
      ctx.beginPath()
      ctx.moveTo(cx, topY)
      ctx.lineTo(cx + halfW, botY)
      ctx.lineTo(cx - halfW, botY)
      ctx.closePath()
      ctx.fill()
    } else if (s === "G") {
      // Balanced 3-lobe clover + stem centered inside r
      var lobeR = r * 0.44
      ctx.beginPath()
      ctx.arc(cx, cy - r * 0.42, lobeR, 0, Math.PI * 2)
      ctx.arc(cx - r * 0.44, cy + r * 0.14, lobeR, 0, Math.PI * 2)
      ctx.arc(cx + r * 0.44, cy + r * 0.14, lobeR, 0, Math.PI * 2)
      ctx.fill()
      ctx.beginPath()
      ctx.moveTo(cx, cy + r * 0.18)
      ctx.lineTo(cx + r * 0.24, cy + r * 0.92)
      ctx.lineTo(cx - r * 0.24, cy + r * 0.92)
      ctx.closePath()
      ctx.fill()
    } else if (s === "B") {
      // Crisp crescent moon centered horizontally & vertically
      ctx.beginPath()
      ctx.arc(cx - r * 0.08, cy, r * 0.92, 0.35 * Math.PI, 1.65 * Math.PI, false)
      ctx.arc(cx + r * 0.36, cy, r * 0.76, 1.50 * Math.PI, 0.50 * Math.PI, true)
      ctx.closePath()
      ctx.fill()
    } else if (s === "W") {
      // 8-point sunburst
      ctx.beginPath()
      for (var i = 0; i < 16; i++) {
        var ang = i * Math.PI / 8 - Math.PI / 2
        var rad = (i % 2 === 0) ? r : r * 0.54
        var px = cx + Math.cos(ang) * rad
        var py = cy + Math.sin(ang) * rad
        if (i === 0) ctx.moveTo(px, py)
        else ctx.lineTo(px, py)
      }
      ctx.closePath()
      ctx.fill()
    } else if (s === "M") {
      // Optically centered 5-point star
      var sy = cy + r * 0.07
      ctx.beginPath()
      for (var k = 0; k < 10; k++) {
        var a = k * Math.PI / 5 - Math.PI / 2
        var rr = (k % 2 === 0) ? r : r * 0.44
        var sx = cx + Math.cos(a) * rr
        var ssy = sy + Math.sin(a) * rr
        if (k === 0) ctx.moveTo(sx, ssy)
        else ctx.lineTo(sx, ssy)
      }
      ctx.closePath()
      ctx.fill()
    } else {
      // Colorless hollow diamond
      ctx.lineWidth = Math.max(1.2, r * 0.34)
      ctx.beginPath()
      ctx.moveTo(cx, cy - r * 0.85)
      ctx.lineTo(cx + r * 0.75, cy)
      ctx.lineTo(cx, cy + r * 0.85)
      ctx.lineTo(cx - r * 0.75, cy)
      ctx.closePath()
      ctx.stroke()
    }
  }
}
