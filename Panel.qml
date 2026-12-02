import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Ui
import "References.js" as References

Panel {
  id: root
  moduleName: "io.github.k9inex3d.quran-verse-of-the-day"
  ipcTarget: "io.github.k9inex3d.quran-verse-of-the-day"
  manageIpc: false

  readonly property color foreground: bar ? bar.foreground : Color.foreground
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property string label: verse.verseReference !== ""
    ? verse.verseReference
    : "Quran Verse"
  readonly property color barIconColor: verse.lastError !== "" && verse.verseText === ""
    ? Qt.darker(barForeground, 1.2)
    : barForeground

  readonly property bool autoShow: {
    var value = root.settings ? root.settings.autoShow : undefined
    if (value === undefined || value === null) return true
    return value === true || value === "true" || value === 1
  }

  // The hourly preview uses a full-screen layer surface. On a multi-monitor
  // bar only the instance on the focused output should raise it, otherwise
  // every monitor's copy would stack a card on the same screen.
  readonly property bool onFocusedScreen: {
    var monitor = Hyprland.focusedMonitor
    var win = button.QsWindow.window
    if (!monitor || !win || !win.screen) return true
    return String(win.screen.name) === String(monitor.name)
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Service {
    id: verse
    settings: root.settings
  }

  Preview {
    id: preview
    verse: verse
    anchorItem: button
    bar: root.bar
  }

  Connections {
    target: verse
    function onHourlyChanged() {
      if (root.autoShow && !root.opened && root.onFocusedScreen) preview.show()
    }
  }

  onOpenedChanged: {
    if (opened) {
      preview.shown = false
      Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }
  }

  function notifyToday() {
    var body = verse.verseText !== ""
      ? References.plainText(verse.verseText)
      : "Still loading the ayah…"
    if (verse.quoteText !== "") {
      body += "\n\n---\n\n" + References.plainText(verse.quoteText)
        + "\n— " + References.plainText(verse.quoteAuthor)
    }
    notifyProc.command = ["omarchy-notification-send",
      References.plainText(root.label),
      body]
    notifyProc.running = true
  }

  Process {
    id: notifyProc
    running: false
  }

  IpcHandler {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): string { verse.refresh(); return "ok" }
    function refreshQuote(): string { verse.refreshQuote(); return "ok" }
    function status(): string { return verse.statusText }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\uf02d"
    foreground: root.barIconColor
    tooltipText: root.label
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) root.notifyToday()
      else if (buttonCode === Qt.MiddleButton) verse.refresh()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(400))
    contentHeight: panel.fittedContentHeight(contentColumn.implicitHeight, Style.space(560))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "r" || t === "R") verse.refresh()
        else if (t === "q" || t === "Q") verse.refreshQuote()
      }

      Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: contentColumn
          width: flick.width
          spacing: Style.space(12)

          PanelHero {
            width: parent.width
            title: root.label
            meta: verse.translationName
            foreground: root.foreground
            fontFamily: root.fontFamily
            iconComponent: Component {
              Text {
                textFormat: Text.PlainText
                text: "\uf02d"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.display
              }
            }
            trailingControl: Component {
              Button {
                text: "New verse"
                iconText: "\uf021"
                tooltipText: "Show the next ayah"
                bordered: true
                enabled: !verse.loading
                foreground: root.foreground
                fontFamily: root.fontFamily
                onClicked: verse.refresh()
              }
            }
          }

          PanelSeparator { foreground: root.foreground }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: verse.verseText !== ""
              ? verse.verseText
              : (verse.loading ? "Loading…" : (verse.lastError !== "" ? verse.lastError : ""))
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            lineHeight: 1.35
            lineHeightMode: Text.ProportionalHeight
            wrapMode: Text.WordWrap
          }

          Text {
            visible: verse.lastError !== "" && verse.verseText !== ""
            width: parent.width
            textFormat: Text.PlainText
            text: verse.lastError
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          PanelSeparator {
            visible: verse.quoteText !== ""
            foreground: root.foreground
            strength: 0.2
          }

          Column {
            visible: verse.quoteText !== ""
            width: parent.width
            spacing: Style.space(6)

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: "\u201C" + verse.quoteText + "\u201D"
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              font.italic: true
              lineHeight: 1.35
              lineHeightMode: Text.ProportionalHeight
              wrapMode: Text.WordWrap
            }

            Row {
              width: parent.width
              spacing: Style.space(8)

              Text {
                width: Math.max(0, parent.width - quoteButton.width - parent.spacing)
                textFormat: Text.PlainText
                text: "\u2014 " + verse.quoteAuthor
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                elide: Text.ElideRight
              }

              Button {
                id: quoteButton
                text: "New quote"
                iconText: "\uf021"
                tooltipText: "Show the next quote"
                bordered: true
                enabled: verse.quoteText !== ""
                foreground: root.foreground
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                onClicked: verse.refreshQuote()
              }
            }
          }
        }
      }
    }
  }
}
