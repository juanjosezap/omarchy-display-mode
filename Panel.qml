import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Windows-style Win+P display switcher. Opened by a Hyprland bind such as
//   o.bind("SUPER + ALT + P", "Display mode", "omarchy-shell shell summon io.github.juanjosezap.display-mode")
// Pressing Super + P again while open moves to the next mode, as on Windows;
// bind it to `omarchy-shell shell summon io.github.juanjosezap.display-mode` (summon, not
// toggle, so a repeat press reaches open() instead of closing the popup).
// Arrow keys move, Enter applies, 1-4 apply directly, Esc closes.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property int selected: 2
  property string current: ""
  // Set once the user moves the selection, so a late status reply does not
  // overwrite their choice.
  property bool userMoved: false

  readonly property string pluginId: (root.manifest && root.manifest.id) || "io.github.juanjosezap.display-mode"
  readonly property string script: decodeURIComponent(
    Qt.resolvedUrl("bin/display-mode").toString().replace(/^file:\/\//, ""))

  readonly property var modes: [
    { id: "laptop",   icon: "󰌢", label: "mode.laptop" },
    { id: "mirror",   icon: "󰍺", label: "mode.mirror" },
    { id: "extend",   icon: "󰍺", label: "mode.extend" },
    { id: "external", icon: "󰍹", label: "mode.external" }
  ]

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function indexOfMode(id) {
    for (var i = 0; i < modes.length; i++) if (modes[i].id === id) return i
    return -1
  }

  function move(delta) {
    root.userMoved = true
    root.selected = (root.selected + delta + root.modes.length) % root.modes.length
  }

  function open(payloadJson) {
    if (root.opened) {
      move(1)
      return
    }
    root.userMoved = false
    root.current = ""
    root.selected = indexOfMode("extend")
    statusProc.running = true
    root.opened = true
    // The window is created hidden; take focus once it is mapped.
    Qt.callLater(function() { if (root.opened) keyCatcher.forceActiveFocus() })
  }

  function close() {
    root.opened = false
  }

  function dismiss() {
    if (root.shell && typeof root.shell.hide === "function") root.shell.hide(root.pluginId)
    else close()
  }

  function apply(index) {
    if (index < 0 || index >= modes.length) return
    var mode = modes[index].id
    dismiss()
    // Detached: the switch must finish even if the panel is unloaded, and the
    // overlay should be gone before its monitor is turned off.
    Quickshell.execDetached(["bash", root.script, mode])
  }

  Process {
    id: statusProc
    command: ["bash", root.script, "status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var mode = String(text || "").trim()
        root.current = mode
        var i = root.indexOfMode(mode)
        // Preselect the most likely next step: back to Extend from anything
        // else, and Laptop only when already extended.
        if (root.userMoved) return
        if (mode === "extend") root.selected = root.indexOfMode("laptop")
        else if (i >= 0) root.selected = root.indexOfMode("extend")
      }
    }
  }

  OverlayWindow {
    shown: root.opened
    WlrLayershell.namespace: "juanjosezap-display-mode"

    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.45)
      MouseArea { anchors.fill: parent; onClicked: root.dismiss() }
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: true

      Keys.onPressed: function(event) {
        var key = Util.readingKey(event, true)
        if (key === Qt.Key_Escape) { root.dismiss(); event.accepted = true; return }
        if (key === Qt.Key_Left || key === Qt.Key_Up || key === Qt.Key_K || key === Qt.Key_Backtab) {
          root.move(-1)
          event.accepted = true
        } else if (key === Qt.Key_Right || key === Qt.Key_Down || key === Qt.Key_J || key === Qt.Key_Tab) {
          root.move(1)
          event.accepted = true
        } else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
          root.apply(root.selected)
          event.accepted = true
        } else if (key >= Qt.Key_1 && key <= Qt.Key_4) {
          root.apply(key - Qt.Key_1)
          event.accepted = true
        }
      }

      Rectangle {
        id: card
        anchors.centerIn: parent
        width: content.implicitWidth + Style.space(32)
        height: content.implicitHeight + Style.space(32)
        radius: Style.cornerRadius
        color: Commons.Color.popups.background
        border.color: Commons.Color.popups.border
        border.width: Math.max(1, Style.normalBorderWidth)

        MouseArea { anchors.fill: parent; onClicked: {} }

        ColumnLayout {
          id: content
          anchors.centerIn: parent
          spacing: Style.space(14)

          Text {
            textFormat: Text.PlainText
            text: strings.t("title")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
          }

          RowLayout {
            spacing: Style.space(10)
            Layout.alignment: Qt.AlignHCenter

            Repeater {
              model: root.modes

              Rectangle {
                id: tile
                required property var modelData
                required property int index
                readonly property bool isSelected: index === root.selected
                readonly property bool isCurrent: modelData.id === root.current

                implicitWidth: Style.space(120)
                implicitHeight: Style.space(110)
                radius: Style.cornerRadius
                color: isSelected ? Style.selectedAccentFill : Style.normalFill
                border.color: isSelected ? Commons.Color.accent : Style.normalBorderColor
                border.width: isSelected ? 2 : Style.normalBorderWidth

                ColumnLayout {
                  anchors.centerIn: parent
                  spacing: Style.space(6)

                  Text {
                    textFormat: Text.PlainText
                    text: tile.modelData.icon
                    color: tile.isSelected ? Commons.Color.accent : Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.displayLarge
                    Layout.alignment: Qt.AlignHCenter
                  }

                  Text {
                    textFormat: Text.PlainText
                    text: strings.t(tile.modelData.label)
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                    font.bold: tile.isSelected
                    Layout.alignment: Qt.AlignHCenter
                  }

                  Text {
                    textFormat: Text.PlainText
                    text: tile.isCurrent
                      ? strings.t("current").arg(tile.index + 1)
                      : String(tile.index + 1)
                    color: Commons.Color.muted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    Layout.alignment: Qt.AlignHCenter
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onEntered: root.selected = tile.index
                  onClicked: root.apply(tile.index)
                }
              }
            }
          }
        }
      }
    }
  }
}
