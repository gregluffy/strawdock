import QtQuick
import Quickshell
import QtQuick.Effects
import Quickshell.Widgets
import qs.Commons

// One dock slot: an app icon, the app-grid / new-workspace / session button,
// or a separator.
Item {
  id: tile

  required property int index
  required property string key
  required property string kind
  required property var host

  readonly property var dock: host ? host.dock : null
  readonly property var app: kind === "app" && host ? (host.appsByKey[key] || null) : null
  readonly property bool isSeparator: kind === "separator"
  readonly property bool dragging: host !== null && host.dragKey === key && key !== ""

  // Smoothed zoom factor from the dock's magnification curve.
  property real zoom: host ? host.magnifyFor(index, kind) : 1
  Behavior on zoom { SmoothedAnimation { duration: Style.duration(90); velocity: -1 } }

  readonly property real size: host ? host.tileBase * zoom : 0
  width: isSeparator ? (host && host.vertical ? host.tileBase : host.sepLen) : size
  height: isSeparator ? (host && host.vertical ? host.sepLen : host.tileBase) : size
  z: dragging ? 10 : 0

  // Bounce while launching or demanding attention. With animations off it
  // holds still rather than looping through zero-length steps.
  property real bounce: 0
  readonly property bool bouncing: app !== null && (app.launching || app.urgent)
  SequentialAnimation {
    running: tile.bouncing && !Style.reduceMotion
    loops: Animation.Infinite
    NumberAnimation { target: tile; property: "bounce"; to: host ? host.iconSize * 0.32 : 12; duration: Style.duration(280); easing.type: Easing.OutCubic }
    NumberAnimation { target: tile; property: "bounce"; to: 0; duration: Style.duration(280); easing.type: Easing.InOutSine }
    PauseAnimation { duration: tile.app && tile.app.urgent ? 700 : 120 }
    onRunningChanged: if (!running) tile.bounce = 0
  }

  // Separator.
  Rectangle {
    visible: tile.isSeparator
    anchors.centerIn: parent
    width: host && host.vertical ? parent.width * 0.6 : 1
    height: host && host.vertical ? 1 : parent.height * 0.6
    color: Util.alpha(Color.foreground, 0.25)
  }

  Item {
    id: face
    visible: !tile.isSeparator
    anchors.fill: parent
    opacity: tile.dragging ? 0.65 : 1
    transform: Translate {
      x: host ? host.outX * tile.bounce : 0
      y: host ? host.outY * tile.bounce : 0
    }

    Rectangle {
      anchors.fill: parent
      radius: tile.host ? tile.host.tileRadius : 0
      color: "transparent"
      border.width: tile.dragging ? Math.max(1, Style.space(2)) : 0
      border.color: Color.accent
      Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    }

    // Hover: a line in the theme's border color on the icon's outer edge
    // (top for a bottom dock), growing out from the middle.
    Rectangle {
      id: hoverLine
      readonly property bool active: mouse.containsMouse && !tile.dragging
      readonly property bool vert: tile.host !== null && tile.host.vertical
      readonly property real thick: Math.max(2, Style.space(2))
      readonly property real full: (vert ? tile.height : tile.width) * (mouse.pressed ? 0.8 : 0.55)
      property real len: active ? full : 0
      Behavior on len { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
      visible: len > 0.5
      width: vert ? thick : len
      height: vert ? len : thick
      x: vert ? (tile.host.position === "left" ? tile.width - thick : 0) : (tile.width - width) / 2
      y: vert ? (tile.height - height) / 2 : 0
      radius: thick / 2
      color: Color.popups.border
    }

    // Icon styles:
    //   original — the app's own icon
    //   mono     — the app's icon in grayscale, tinted with the theme color
    //   line     — an outline glyph from the shell font (falls back to mono)
    // A user icon in ~/.config/omarchy/dock-icons/ replaces mono/line icons
    // and is drawn as a flat silhouette in the theme color (glyph-sized in line).
    readonly property string style: tile.host ? tile.host.s.iconStyle : "original"
    readonly property string custom: tile.app && style !== "original" ? tile.app.customIcon : ""
    readonly property bool useGlyph: style === "line" && custom === "" && tile.app !== null && tile.app.glyph !== ""
    readonly property bool useTint: style !== "original" && custom === "" && !useGlyph
    readonly property color tint: mouse.containsMouse ? Color.accent : Color.foreground
    readonly property real dim: tile.app && tile.app.launching ? 0.6 : 1  // launching apps dim until their window shows

    IconImage {
      id: icon
      visible: tile.kind === "app" && face.style === "original"
      anchors.centerIn: parent
      implicitSize: tile.host ? Math.round(tile.host.iconSize * tile.zoom * (face.custom !== "" && face.style === "line" ? 0.72 : 1)) : 32
      source: face.custom !== "" ? face.custom : (tile.app ? tile.app.icon : "")
      asynchronous: true
      opacity: face.dim
    }

    MultiEffect {
      visible: tile.kind === "app" && face.useTint
      anchors.fill: icon
      source: icon
      saturation: -1
      colorization: 1
      colorizationColor: face.tint
      opacity: face.dim
    }

    Rectangle {
      id: silhouetteFill
      visible: false
      anchors.fill: icon
      color: face.tint
      layer.enabled: face.custom !== ""
    }

    // Mask with the inner Image (a texture provider; IconImage itself isn't).
    // The soft edge spans alpha [min*(1+spread) - spread, min*(1+spread)], so
    // min 0.5 / spread 1 maps alpha ~linearly and keeps the icon's antialiasing.
    MultiEffect {
      visible: tile.kind === "app" && face.custom !== ""
      anchors.fill: icon
      source: silhouetteFill
      maskEnabled: true
      maskSource: icon.backer
      maskThresholdMin: 0.5
      maskSpreadAtMin: 1
      opacity: face.dim
    }

    Text {
      textFormat: Text.PlainText
      visible: tile.kind === "app" && face.useGlyph
      anchors.centerIn: parent
      text: tile.app ? tile.app.glyph : ""
      color: face.tint
      opacity: face.dim
      font.family: Style.font.family
      font.pixelSize: tile.host ? Math.round(tile.host.iconSize * 0.72 * tile.zoom) : 24
      Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    }

    Text {
      textFormat: Text.PlainText
      visible: tile.kind === "launcher" || tile.kind === "newworkspace" || tile.kind === "session"
      anchors.centerIn: parent
      text: tile.kind === "launcher" ? "󰀻" : (tile.kind === "session" ? String.fromCodePoint(0xF0425) : "󰐕")  // md-power
      color: mouse.containsMouse ? Color.accent : Color.foreground
      font.family: Style.font.family
      font.pixelSize: tile.host ? Math.round(tile.host.iconSize * 0.62 * tile.zoom) : 24
    }
  }

  // Running indicators, drawn in the dock padding on the screen-edge side:
  // one dot per window (up to three), accent + stretched for the focused app.
  Grid {
    id: dots
    visible: tile.app !== null && tile.app.windows.length > 0
    readonly property int n: tile.app ? Math.min(3, tile.app.windows.length) : 0
    readonly property int dot: tile.host ? Math.max(4, Math.round(tile.host.iconSize * 0.09)) : 4
    readonly property color tint: !tile.app ? "transparent"
      : (tile.app.urgent ? Color.urgent : (tile.app.focused ? Color.accent : Util.alpha(Color.foreground, 0.7)))
    columns: tile.host && tile.host.vertical ? 1 : 3
    spacing: Math.max(2, Math.round(dot * 0.6))
    readonly property real gapToTile: tile.host ? (tile.host.dockPad - dot) / 2 : 0
    x: !tile.host ? 0 : (tile.host.position === "bottom" ? (tile.width - width) / 2
      : (tile.host.position === "left" ? -dot - gapToTile : tile.width + gapToTile))
    y: !tile.host ? 0 : (tile.host.position === "bottom" ? tile.height + gapToTile : (tile.height - height) / 2)

    Repeater {
      model: dots.n
      delegate: Rectangle {
        required property int index
        readonly property bool stretched: tile.app && tile.app.focused && index === 0
        readonly property int longSide: stretched ? dots.dot * 3 : dots.dot
        width: tile.host && tile.host.vertical ? dots.dot : longSide
        height: tile.host && tile.host.vertical ? longSide : dots.dot
        radius: dots.dot / 2
        color: dots.tint
        Behavior on width { NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic } }
      }
    }
  }

  MouseArea {
    id: mouse
    enabled: !tile.isSeparator
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: tile.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
    preventStealing: true

    property point pressPoint: Qt.point(0, 0)
    property bool dragArmed: false
    property bool suppressClick: false
    property real wheelAccumulator: 0

    onEntered: tile.host.hoveredTile = tile
    onExited: if (tile.host.hoveredTile === tile) tile.host.hoveredTile = null
    Component.onDestruction: if (tile.host && tile.host.hoveredTile === tile) tile.host.hoveredTile = null

    onPressed: function(event) {
      pressPoint = Qt.point(event.x, event.y)
      suppressClick = false
      dragArmed = event.button === Qt.LeftButton && tile.app !== null && tile.app.pinned
    }

    onPositionChanged: function(event) {
      if (!pressed || !dragArmed) return
      if (!tile.dragging) {
        if (Math.abs(event.x - pressPoint.x) + Math.abs(event.y - pressPoint.y) < 10) return
        tile.host.beginDrag(tile)
      }
      tile.host.dragMove(tile, event)
    }

    onReleased: function(event) {
      if (tile.dragging) {
        suppressClick = true
        tile.host.endDrag()
      }
      dragArmed = false
    }

    onClicked: function(event) {
      if (suppressClick) { suppressClick = false; return }
      tile.host.activate(tile, event.button)
    }

    onWheel: function(event) {
      if (!tile.app || tile.app.windows.length === 0) return
      var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
      var r = Util.wheelSteps(wheelAccumulator, delta)
      wheelAccumulator = r.remainder
      if (r.steps !== 0) tile.dock.cycle(tile.app, r.steps > 0 ? -1 : 1)
    }
  }
}
