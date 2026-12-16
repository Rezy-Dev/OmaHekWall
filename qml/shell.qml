import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// OmaHekWall — an Omarchy animated wallpaper of hacking & coding tool icons.
// Theme colours are read live from the active Omarchy theme.
ShellRoot {
  id: root

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateHome: home + "/.local/state"
  readonly property string colorsPath: stateHome + "/omarchy/current/theme/colors.toml"
  readonly property string modePath: home + "/.config/omahekwall/mode"
  readonly property string projectRoot: Quickshell.env("OMAHEKWALL_ROOT") || (home + "/Projects/OmaHekWall")
  readonly property string iconBase: projectRoot + "/assets/icons/"
  readonly property string stateDir: Quickshell.env("OMAHEKWALL_STATE_DIR") || (home + "/.cache/omahekwall")
  readonly property string hyprSocketPath: {
    var runtime = Quickshell.env("XDG_RUNTIME_DIR")
    var sig = Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    return runtime && sig ? runtime + "/hypr/" + sig + "/.socket.sock" : ""
  }

  property string mode: "both"
  property string lastModeRaw: ""
  property string lastColorsRaw: ""
  property var palette: ({
    background: "#111111",
    dark_background: "#0d0d0d",
    accent: "#00ff9d",
    foreground: "#f0f0ee",
    bright_foreground: "#fafaf9",
    cyan: "#22d3ee",
    green: "#00ff9d",
    yellow: "#fbbf24",
    orange: "#fb923c",
    red: "#ff5555",
    blue: "#457df3",
    magenta: "#d3869b"
  })

  // Global pointer position streamed from Hyprland's IPC socket.
  property real cursorGlobalX: -99999
  property real cursorGlobalY: -99999
  property bool cursorLogged: false

  function parseColors(raw) {
    var named = Object.create(null)
    var lines = String(raw || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var match = lines[i].match(/^\s*([A-Za-z0-9_-]+)\s*=\s*(?:"(#[0-9A-Fa-f]{6})"|'(#[0-9A-Fa-f]{6})'|(#[0-9A-Fa-f]{6}))/)
      if (!match) continue
      named[match[1]] = match[2] || match[3] || match[4]
    }

    function pick() {
      for (var k = 0; k < arguments.length; k++) {
        if (named[arguments[k]]) return named[arguments[k]]
      }
      return null
    }

    var accent = pick("accent", "blue", "color4") || "#00ff9d"
    var foreground = pick("foreground", "color7") || "#f0f0ee"
    var background = pick("background", "color0") || "#111111"

    return {
      background: background,
      dark_background: pick("dark_background", "color0", "background") || background,
      darker_background: pick("darker_background", "color0", "background") || background,
      lighter_background: pick("lighter_background", "color8", "background") || background,
      accent: accent,
      foreground: foreground,
      bright_foreground: pick("bright_foreground", "color15", "foreground") || foreground,
      dark_foreground: pick("dark_foreground", "color8") || foreground,
      light_foreground: pick("light_foreground", "color7") || foreground,
      cyan: pick("cyan", "color6") || accent,
      green: pick("green", "color2") || accent,
      yellow: pick("yellow", "color3") || accent,
      orange: pick("orange", "yellow", "color3") || accent,
      red: pick("red", "color1", "color9") || accent,
      blue: pick("blue", "color4", "color12") || accent,
      magenta: pick("magenta", "color5") || accent
    }
  }

  function normalizeMode(value) {
    var v = String(value || "").trim().toLowerCase()
    if (v === "hacker" || v === "h" || v === "hack") return "hacker"
    if (v === "coder" || v === "c" || v === "dev") return "coder"
    return "both"
  }

  function setMode(raw) {
    var value = raw.trim()
    if (value === lastModeRaw) return
    lastModeRaw = value
    mode = normalizeMode(value)
    console.log("[OmaHekWall] mode -> " + mode)
  }

  function loadColors(raw) {
    if (raw === lastColorsRaw) return
    lastColorsRaw = raw
    var next = parseColors(raw)
    palette = next
    console.log("[OmaHekWall] theme colours -> accent=" + next.accent + " background=" + next.background)
  }

  function sanitizeScreenName(name) {
    return String(name || "screen").replace(/[^A-Za-z0-9_.-]/g, "_")
  }

  FileView {
    id: colorsFile
    path: root.colorsPath
    printErrors: false
    onLoaded: root.loadColors(text())
    onFileChanged: reload()
  }

  FileView {
    id: modeFile
    path: root.modePath
    printErrors: false
    onLoaded: root.setMode(text())
    onLoadFailed: root.setMode("both")
    onFileChanged: reload()
  }

  // Theme switches replace the current-theme directory, which can drop inotify
  // watches; poll both files lightly so colours and mode always follow live.
  Timer {
    interval: 1000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: {
      colorsFile.reload()
      modeFile.reload()
    }
  }

  // Persistent helper streams Hyprland cursor coordinates without socket warnings.
  Process {
    id: cursorProcess
    running: root.hyprSocketPath !== ""
    command: ["/usr/bin/python3", root.projectRoot + "/scripts/cursor_stream.py", root.hyprSocketPath]
    stdout: SplitParser {
      onRead: function (line) {
        var parts = String(line).trim().split(/\s+/)
        if (parts.length < 2) return
        var x = Number(parts[0])
        var y = Number(parts[1])
        if (!isFinite(x) || !isFinite(y)) return
        root.cursorGlobalX = x
        root.cursorGlobalY = y
        if (!root.cursorLogged) {
          root.cursorLogged = true
          console.log("[OmaHekWall] pointer tracking ready")
        }
      }
    }
    onExited: cursorRestartTimer.restart()
  }

  Timer {
    id: cursorRestartTimer
    interval: 1000
    onTriggered: {
      if (root.hyprSocketPath !== "" && !cursorProcess.running) cursorProcess.running = true
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData

      readonly property string screenKey: root.sanitizeScreenName(modelData.name)

      screen: modelData
      visible: true
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }

      color: root.palette.background
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "omahekwall"
      WlrLayershell.layer: WlrLayer.Background
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      IconField {
        anchors.fill: parent
        palette: root.palette
        mode: root.mode
        iconBase: root.iconBase
        statePath: root.stateDir + "/state-" + panel.screenKey + ".json"
        screenKey: panel.screenKey
        screenX: modelData.x || 0
        screenY: modelData.y || 0
        cursorGlobalX: root.cursorGlobalX
        cursorGlobalY: root.cursorGlobalY
      }
    }
  }
}
