import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Passive hourly preview. This is a layer-shell overlay with keyboard focus
// disabled and an empty input region: it appears near the bar widget, never
// steals keys from the focused application, and never swallows clicks. The
// full panel stays one bar click away.
OverlayWindow {
  id: root

  property var verse: null
  property Item anchorItem: null
  property QtObject bar: null

  readonly property int visibleSeconds: 25

  // Anchor geometry is captured from the live bar layout each time the card
  // appears. A plain mapToItem() binding is not reactive and would keep a
  // position measured before the bar finished laying out.
  property real anchorX: 0
  property real anchorY: 0
  property real anchorW: 0
  property real anchorH: 0

  shownKeyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "omarchy-quran-verse-preview"
  mask: Region {}

  readonly property var anchorWindow: anchorItem ? anchorItem.QsWindow.window : null
  readonly property var anchorScreen: anchorWindow ? anchorWindow.screen : null
  readonly property real screenW: anchorScreen ? anchorScreen.width : root.width
  readonly property real screenH: anchorScreen ? anchorScreen.height : root.height
  readonly property bool barVertical: !!bar && (bar.position === "left" || bar.position === "right")
  readonly property bool barAtLeft: !!bar && bar.position === "left"
  readonly property bool barAtTop: !bar || bar.position === "top"
  readonly property real barThickness: bar
    ? (typeof bar.barSizeFor === "function" && anchorScreen
      ? bar.barSizeFor(anchorScreen.name)
      : bar.barSize)
    : 0
  readonly property real edgeMargin: Style.gapsOut
  readonly property real maxCardWidth: Math.max(160,
    root.screenW - root.edgeMargin * 2 - (root.barVertical ? root.barThickness : 0))

  readonly property string reference: verse ? verse.verseReference : ""
  readonly property string editionName: verse ? verse.translationName : ""
  readonly property string bodyText: verse ? verse.verseText : ""
  readonly property string quoteText: verse ? verse.quoteText : ""
  readonly property string quoteAuthor: verse ? verse.quoteAuthor : ""

  Timer {
    id: hideTimer
    interval: root.visibleSeconds * 1000
    onTriggered: root.shown = false
  }

  function syncAnchor() {
    if (!anchorItem || !anchorWindow) return
    var point = anchorItem.mapToItem(anchorWindow.contentItem, 0, 0)
    root.anchorX = point.x
    root.anchorY = point.y
    root.anchorW = anchorItem.width
    root.anchorH = anchorItem.height
  }

  function show() {
    root.syncAnchor()
    root.shown = true
    hideTimer.restart()
  }

  BorderSurface {
    id: card
    width: Math.min(Style.space(420), root.maxCardWidth)
    height: content.implicitHeight + Style.spacing.popupPadding * 2 + borderTop + borderBottom
    x: {
      if (root.barVertical) {
        return root.barAtLeft
          ? root.barThickness + root.edgeMargin
          : root.screenW - root.barThickness - root.edgeMargin - width
      }
      return Math.max(root.edgeMargin, Math.min(root.screenW - width - root.edgeMargin,
        root.anchorX + root.anchorW / 2 - width / 2))
    }
    y: {
      if (root.barVertical) {
        return Math.max(root.edgeMargin, Math.min(root.screenH - height - root.edgeMargin,
          root.anchorY + root.anchorH / 2 - height / 2))
      }
      return root.barAtTop
        ? root.barThickness + root.edgeMargin
        : root.screenH - root.barThickness - root.edgeMargin - height
    }
    color: Commons.Color.popups.background
    borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Math.max(1, Style.space(2)))
    radius: Style.cornerRadius
    opacity: root.shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(140) } }

    Column {
      id: content
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Style.spacing.popupPadding
      anchors.rightMargin: Style.spacing.popupPadding
      spacing: Style.space(10)

      Row {
        width: parent.width
        spacing: Style.space(12)

        Text {
          id: icon
          textFormat: Text.PlainText
          text: "\uf02d"
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.display
          anchors.verticalCenter: parent.verticalCenter
        }

        Column {
          width: parent.width - icon.width - parent.spacing
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(2)

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.reference
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.title
            font.bold: true
            elide: Text.ElideRight
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.editionName.toUpperCase()
            color: Qt.darker(Commons.Color.popups.text, 1.4)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
            elide: Text.ElideRight
          }
        }
      }

      PanelSeparator { foreground: Commons.Color.popups.text }

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: root.bodyText
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        lineHeight: 1.35
        lineHeightMode: Text.ProportionalHeight
        wrapMode: Text.WordWrap
        maximumLineCount: 14
        elide: Text.ElideRight
      }

      PanelSeparator {
        visible: root.quoteText !== ""
        foreground: Commons.Color.popups.text
        strength: 0.2
      }

      Text {
        visible: root.quoteText !== ""
        width: parent.width
        textFormat: Text.PlainText
        text: "\u201C" + root.quoteText + "\u201D"
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        font.italic: true
        lineHeight: 1.35
        lineHeightMode: Text.ProportionalHeight
        wrapMode: Text.WordWrap
        maximumLineCount: 4
        elide: Text.ElideRight
      }

      Text {
        visible: root.quoteText !== ""
        width: parent.width
        textFormat: Text.PlainText
        text: "\u2014 " + root.quoteAuthor
        color: Qt.darker(Commons.Color.popups.text, 1.4)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
        wrapMode: Text.WordWrap
      }
    }
  }
}
