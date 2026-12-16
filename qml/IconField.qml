import QtQuick
import QtQuick.Effects
import Quickshell.Io
import "IconCatalog.js" as Catalog

// Floating security / developer tool icon field.
// Icon colour, card tint and ambient glow all follow the active Omarchy theme.
// Positions are persisted so screen/saver refreshes never reset the layout,
// and the pointer pushes nearby icons away with a strong repulsion impulse.
Item {
  id: field

  property var palette: ({
    background: "#111111",
    accent: "#00ff9d",
    foreground: "#f0f0ee"
  })
  property string mode: "both"
  property string iconBase: ""
  property string statePath: ""
  property string screenKey: "screen"
  property real screenX: 0
  property real screenY: 0
  property real cursorGlobalX: -99999
  property real cursorGlobalY: -99999
  property var activeIcons: []
  property var bodies: []

  property bool started: false
  property bool stateLoaded: false
  property string stateRaw: ""
  property real prevW: 0
  property real prevH: 0

  readonly property color accent: Qt.color(palette.accent || "#00ff9d")
  readonly property color background: Qt.color(palette.background || "#111111")
  readonly property color foreground: Qt.color(palette.foreground || "#f0f0ee")
  readonly property real mouseX: cursorGlobalX - screenX
  readonly property real mouseY: cursorGlobalY - screenY

  function withAlpha(c, a) {
    return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, a)))
  }

  function normalizeMode(value) {
    var v = String(value || "").trim().toLowerCase()
    if (v === "hacker" || v === "h" || v === "hack") return "hacker"
    if (v === "coder" || v === "c" || v === "dev") return "coder"
    if (v === "both" || v === "b" || v === "all" || v === "hacker+coder" || v === "hacker-coder" || v === "hackercoder") return "both"
    return "both"
  }

  function shuffled(source) {
    var arr = source.slice()
    for (var i = arr.length - 1; i > 0; i--) {
      var j = Math.floor(Math.random() * (i + 1))
      var tmp = arr[i]
      arr[i] = arr[j]
      arr[j] = tmp
    }
    return arr
  }

  function round1(v) {
    return Math.round(Number(v) * 10) / 10
  }

  function cloneBody(b) {
    return {
      name: String(b.name || ""),
      slug: String(b.slug || ""),
      kind: b.kind || normalizeMode(mode),
      x: Number(b.x) || 0,
      y: Number(b.y) || 0,
      size: Number(b.size) || 64,
      opacity: Number(b.opacity) || 0.2,
      rot: Number(b.rot) || 0,
      rotSpeed: Number(b.rotSpeed) || 0,
      vx: Number(b.vx) || 0,
      vy: Number(b.vy) || 0,
      angle: Number(b.angle) || 0
    }
  }

  function clampBody(b) {
    var W = Math.max(1, width)
    var H = Math.max(1, height)
    var r = b.size / 2 + 8
    if (b.size > W - 16) b.size = Math.max(32, W - 16)
    if (b.size > H - 16) b.size = Math.max(32, H - 16)
    r = b.size / 2 + 8
    b.x = Math.max(r, Math.min(W - r, b.x))
    b.y = Math.max(r, Math.min(H - r, b.y))
  }

  function buildList() {
    var w = Math.max(1, width)
    var h = Math.max(1, height)
    var target = Math.min(46, Math.max(16, Math.round((w * h) / 48000)))
    var m = normalizeMode(mode)
    var picked = []

    if (m === "hacker") {
      picked = shuffled(Catalog.hacker).slice(0, Math.min(target, Catalog.hacker.length))
    } else if (m === "coder") {
      picked = shuffled(Catalog.coder).slice(0, Math.min(target, Catalog.coder.length))
    } else {
      var hs = shuffled(Catalog.hacker)
      var cs = shuffled(Catalog.coder)
      var hi = 0
      var ci = 0
      while (picked.length < target && (hi < hs.length || ci < cs.length)) {
        if (ci < cs.length) {
          var c = Object.assign({}, cs[ci++])
          c.kind = "coder"
          picked.push(c)
        }
        if (picked.length < target && hi < hs.length) {
          var hk = Object.assign({}, hs[hi++])
          hk.kind = "hacker"
          picked.push(hk)
        }
      }
    }

    var count = picked.length
    if (count === 0) return []

    var cols = Math.ceil(Math.sqrt(count))
    var rows = Math.ceil(count / cols)
    var narrow = w < 900
    var minSize = narrow ? 44 : 54
    var extraSize = narrow ? 26 : 44
    var out = []

    for (var n = 0; n < count; n++) {
      var icon = picked[n]
      var size = minSize + Math.random() * extraSize
      var cx = (n % cols + 0.5) * (w / cols) + (Math.random() - 0.5) * 90
      var cy = (Math.floor(n / cols) + 0.5) * (h / rows) + (Math.random() - 0.5) * 90
      var body = {
        name: icon.name,
        slug: icon.slug,
        kind: icon.kind || m,
        x: cx,
        y: cy,
        size: size,
        opacity: 0.15 + 0.16 * Math.random(),
        rot: 360 * Math.random(),
        rotSpeed: (Math.random() - 0.5) * 0.4,
        vx: (Math.random() - 0.5) * 0.8,
        vy: (Math.random() - 0.5) * 0.8,
        angle: Math.random() * Math.PI * 2
      }
      clampBody(body)
      out.push(body)
    }
    return out
  }

  function rebuild() {
    if (width <= 0 || height <= 0) return
    var list = buildList()
    activeIcons = list
    bodies = list.map(cloneBody)
    Qt.callLater(applyPositions)
    persistState()
  }

  function restoreFromState(parsed) {
    var m = normalizeMode(mode)
    if (!parsed || parsed.version !== 1 || parsed.mode !== m) return false
    if (!Array.isArray(parsed.bodies) || parsed.bodies.length === 0) return false
    var list = parsed.bodies.map(cloneBody)
    for (var i = 0; i < list.length; i++) {
      if (!list[i].slug || !list[i].name) return false
      if (!(list[i].size >= 20 && list[i].size <= 200)) return false
    }
    var savedW = Number(parsed.width) || width
    var savedH = Number(parsed.height) || height
    var sx = savedW > 0 ? width / savedW : 1
    var sy = savedH > 0 ? height / savedH : 1
    for (var j = 0; j < list.length; j++) {
      list[j].x *= sx
      list[j].y *= sy
      clampBody(list[j])
    }
    activeIcons = list
    bodies = list.map(cloneBody)
    return true
  }

  function initializeField() {
    prevW = width
    prevH = height
    var parsed = null
    try {
      parsed = JSON.parse(stateRaw || "null")
    } catch (e) {
      parsed = null
    }
    if (!restoreFromState(parsed)) {
      rebuild()
    } else {
      Qt.callLater(applyPositions)
      persistTimer.restart()
    }
  }

  function tryStart() {
    if (started || !stateLoaded || width <= 0 || height <= 0) return
    started = true
    initializeField()
  }

  function acceptStateText(raw) {
    if (stateLoaded) return
    stateRaw = raw
    stateLoaded = true
    tryStart()
  }

  function requestState() {
    if (!statePath) {
      acceptStateText("")
      return
    }
    stateFile.reload()
  }

  function applyPositions() {
    for (var i = 0; i < bodies.length; i++) {
      var b = bodies[i]
      var item = repeater.itemAt(i)
      if (!item) continue
      item.x = b.x - b.size / 2
      item.y = b.y - b.size / 2
      item.rotation = b.rot
    }
  }

  function handleGeometryChange() {
    if (!started) {
      tryStart()
      return
    }
    if (width <= 0 || height <= 0 || bodies.length === 0) return
    if (width === prevW && height === prevH) return
    if (prevW > 0 && prevH > 0) {
      var sx = width / prevW
      var sy = height / prevH
      for (var i = 0; i < bodies.length; i++) {
        bodies[i].x *= sx
        bodies[i].y *= sy
        clampBody(bodies[i])
      }
      applyPositions()
    }
    prevW = width
    prevH = height
  }

  function persistState() {
    if (!started || !statePath || bodies.length === 0) return
    var compact = []
    for (var i = 0; i < bodies.length; i++) {
      var b = bodies[i]
      compact.push({
        name: b.name,
        slug: b.slug,
        kind: b.kind,
        x: round1(b.x),
        y: round1(b.y),
        size: round1(b.size),
        opacity: Math.round(b.opacity * 1000) / 1000,
        rot: round1(b.rot),
        rotSpeed: Math.round(b.rotSpeed * 1000) / 1000,
        vx: Math.round(b.vx * 1000) / 1000,
        vy: Math.round(b.vy * 1000) / 1000,
        angle: Math.round(b.angle * 1000) / 1000
      })
    }
    stateFile.setText(JSON.stringify({
      version: 1,
      screen: screenKey,
      mode: normalizeMode(mode),
      width: Math.round(width),
      height: Math.round(height),
      bodies: compact
    }))
  }

  function step(n) {
    var W = width
    var H = height
    var count = bodies.length
    if (count === 0) return
    var scale = Math.max(0.55, Math.min(1.55, W / 1440))
    var drift = 0.004 * scale
    var mx = mouseX
    var my = mouseY
    var mouseOnScreen = mx >= -2 && mx <= W + 2 && my >= -2 && my <= H + 2
    var mouseRadius = 260 * scale
    var mouseRadiusSq = mouseRadius * mouseRadius

    for (var i = 0; i < count; i++) {
      var b = bodies[i]

      // Independent slow wander, so icons stay spread out forever.
      b.angle += (Math.random() - 0.5) * 0.12 * n
      b.vx += Math.cos(b.angle) * drift * n
      b.vy += Math.sin(b.angle) * drift * n

      // Mouse repulsion: stronger near the pointer, launching icons far away.
      if (mouseOnScreen) {
        var mdx = b.x - mx
        var mdy = b.y - my
        var md2 = mdx * mdx + mdy * mdy
        if (md2 < mouseRadiusSq) {
          var md = Math.sqrt(md2)
          if (md < 0.001) {
            var ra = Math.random() * Math.PI * 2
            mdx = Math.cos(ra)
            mdy = Math.sin(ra)
            md = 1
          }
          var force = Math.pow((mouseRadius - md) / mouseRadius, 2)
          b.vx += (mdx / md) * force * 36 * n
          b.vy += (mdy / md) * force * 36 * n
        }
      }

      // Soft separation between icons.
      for (var j = 0; j < count; j++) {
        if (j === i) continue
        var o = bodies[j]
        var sx = b.x - o.x
        var sy = b.y - o.y
        var sd = Math.sqrt(sx * sx + sy * sy)
        var minDist = (b.size + o.size) * 0.46
        if (sd > 0.001 && sd < minDist) {
          var push = ((minDist - sd) / minDist) * 0.035 * n
          b.vx += (sx / sd) * push
          b.vy += (sy / sd) * push
        }
      }

      // Low friction keeps the mouse launch gliding across the screen.
      b.vx = 0.99 * b.vx + (Math.random() - 0.5) * 0.02 * n
      b.vy = 0.99 * b.vy + (Math.random() - 0.5) * 0.02 * n
      b.x += b.vx * n
      b.y += b.vy * n

      var r = b.size / 2 + 8
      if (b.x < r) {
        b.x = r
        b.vx = 0.7 * Math.abs(b.vx)
      } else if (b.x > W - r) {
        b.x = W - r
        b.vx = -0.7 * Math.abs(b.vx)
      }
      if (b.y < r) {
        b.y = r
        b.vy = 0.7 * Math.abs(b.vy)
      } else if (b.y > H - r) {
        b.y = H - r
        b.vy = -0.7 * Math.abs(b.vy)
      }

      b.rot += b.rotSpeed * n
      var item = repeater.itemAt(i)
      if (item) {
        item.x = b.x - b.size / 2
        item.y = b.y - b.size / 2
        item.rotation = b.rot
      }
    }
  }

  onWidthChanged: handleGeometryChange()
  onHeightChanged: handleGeometryChange()
  onModeChanged: if (started) rebuild()
  onStatePathChanged: if (!stateLoaded) requestState()
  Component.onCompleted: requestState()
  Component.onDestruction: persistState()

  FileView {
    id: stateFile
    path: field.statePath
    printErrors: false
    atomicWrites: true
    watchChanges: false
    onLoaded: field.acceptStateText(text())
    onLoadFailed: field.acceptStateText("")
  }

  Timer {
    id: persistTimer
    interval: 2000
    repeat: true
    running: field.started
    onTriggered: field.persistState()
  }

  // Theme-tinted ambient wash over the theme background.
  Rectangle {
    anchors.fill: parent
    color: field.background
  }

  Rectangle {
    anchors.fill: parent
    gradient: Gradient {
      GradientStop { position: 0.0; color: field.withAlpha(field.accent, 0.055) }
      GradientStop { position: 0.52; color: "transparent" }
    }
  }

  Rectangle {
    anchors.fill: parent
    gradient: Gradient {
      GradientStop { position: 0.45; color: "transparent" }
      GradientStop { position: 1.0; color: field.withAlpha(field.accent, 0.025) }
    }
  }

  Repeater {
    id: repeater
    model: field.activeIcons

    delegate: Item {
      id: node
      required property var modelData
      required property int index

      visible: index < field.activeIcons.length
      width: modelData.size
      height: modelData.size
      x: modelData.x - modelData.size / 2
      y: modelData.y - modelData.size / 2
      rotation: modelData.rot
      opacity: modelData.opacity

      Rectangle {
        anchors.fill: parent
        radius: Math.round(width * 0.16)
        color: field.withAlpha(field.accent, 0.032)
        border.width: 1
        border.color: field.withAlpha(field.accent, 0.11)
      }

      Item {
        id: glyphBox
        anchors.centerIn: parent
        width: parent.width * 0.72
        height: width

        Image {
          id: glyph
          anchors.fill: parent
          source: field.iconBase + modelData.slug + ".svg"
          sourceSize.width: Math.ceil(width * 2)
          sourceSize.height: Math.ceil(height * 2)
          fillMode: Image.PreserveAspectFit
          smooth: true
          asynchronous: true
          cache: true
          visible: false
          layer.enabled: true
        }

        Rectangle {
          anchors.fill: glyph
          color: field.accent
          layer.enabled: true
          layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: glyph
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
          }
        }
      }
    }
  }

  FrameAnimation {
    running: field.visible && field.started && field.bodies.length > 0
    onTriggered: {
      // Quickshell/Qt reports frameTime in seconds; tolerate milliseconds too.
      var frames = frameTime > 0.5 ? frameTime / 16.667 : frameTime * 60
      field.step(Math.min(Math.max(frames, 0.1), 2.0))
    }
  }
}
