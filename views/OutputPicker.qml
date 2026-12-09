import QtQuick
import "../lib"
import "../lib/Model.js" as Model
import qs.Ui
import qs.Commons

// "Play on": a small menu of where the sound can go: the system's default
// output, every PipeWire output, and AirPlay speakers (a Sonos, a HomePod)
// while PipeWire finds them. Opened by O or the output chip; the panel gives
// it a place (`anchor`: a rect in this item's coordinates) and the keys:
// Up/Down move, Enter picks, Esc closes (move/act/dismissed). The chosen
// output has a check; a line under the rows says why a speaker may be
// missing. Same look as the artist picker.
Item {
  id: root
  property var svc: null
  property bool open: false
  property rect anchor: Qt.rect(0, 0, 0, 0)
  property bool hasAnchor: false
  property string family: Calm.font
  property int cursor: 0
  readonly property var rows: Model.outputRows(svc ? svc.audio : null)
  readonly property string note: Model.outputNote(svc ? svc.audio : null)
  readonly property bool shown: open

  signal picked(var row)
  signal dismissed()

  visible: shown
  z: 60
  // Opens on the output the sound is sent to.
  onOpenChanged: if (open) cursor = Math.max(0, rows.findIndex(function (r) { return r.chosen }))
  onRowsChanged: if (cursor >= rows.length) cursor = Math.max(0, rows.length - 1)

  function move(d) { if (rows.length) cursor = (cursor + d + rows.length) % rows.length }
  function act() { if (cursor >= 0 && cursor < rows.length) root.picked(rows[cursor]) }
  function iconFor(kind) { return kind === "default" ? "volume" : kind === "airplay" ? "airplay" : kind === "bluetooth" ? "bluetooth" : "speaker" }

  MouseArea { anchors.fill: parent; onClicked: root.dismissed() }

  Rectangle {
    id: box
    objectName: "outputPickerBox"
    width: Math.min(root.width - Style.space(16), Style.space(320))
    height: col.implicitHeight + Style.space(12)
    // Under the chip, centred on it (it sits between the song's times, above
    // the lists); over it when there is no room below; from the key: the
    // middle of the card.
    x: root.hasAnchor ? Math.max(Style.space(8), Math.min(root.width - width - Style.space(8), root.anchor.x + (root.anchor.width - width) / 2))
      : (root.width - width) / 2
    y: root.hasAnchor
      ? (root.anchor.y + root.anchor.height + Style.space(6) + height <= root.height ? root.anchor.y + root.anchor.height + Style.space(6)
        : root.anchor.y - height - Style.space(6))
      : (root.height - height) / 3
    radius: Style.space(14)
    color: Calm.raised
    border.width: 1
    border.color: Calm.hair
    // A click inside the box but off a row keeps it open.
    MouseArea { anchors.fill: parent }
    Column {
      id: col
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Style.space(6)
      Text {
        x: Style.space(12)
        height: Style.space(28)
        verticalAlignment: Text.AlignVCenter
        text: "Play on"
        textFormat: Text.PlainText
        color: Calm.a(Calm.fg, 0.6)
        font.family: root.family
        font.pixelSize: Style.font.caption
        font.weight: Font.DemiBold
      }
      Repeater {
        model: root.rows
        delegate: Rectangle {
          required property var modelData
          required property int index
          objectName: "outputPick" + index
          readonly property bool hot: index === root.cursor
          width: col.width
          height: Style.space(38)
          radius: Style.space(10)
          color: hot ? Calm.a(Calm.accent, 0.22) : "transparent"
          VIcon {
            id: kindIcon
            anchors.left: parent.left; anchors.leftMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            name: root.iconFor(modelData.kind)
            size: Style.space(18)
            stroke: 1.7
            color: parent.hot ? Calm.accentText : Calm.fg
          }
          Text {
            id: nameText
            anchors.left: kindIcon.right; anchors.leftMargin: Style.space(10)
            anchors.right: detailText.left; anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            text: modelData.label
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: parent.hot ? Calm.accentText : Calm.fg
            font.family: root.family
            font.pixelSize: Style.font.body
            font.weight: modelData.chosen ? Font.DemiBold : Font.Normal
          }
          Text {
            id: detailText
            anchors.right: check.left; anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width * 0.4)
            text: modelData.detail
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Calm.a(parent.hot ? Calm.accentText : Calm.fg, 0.55)
            font.family: root.family
            font.pixelSize: Style.font.caption
          }
          VIcon {
            id: check
            anchors.right: parent.right; anchors.rightMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            name: "check"
            size: Style.space(18)
            stroke: 2
            color: parent.hot ? Calm.accentText : Calm.accent
            opacity: modelData.chosen ? 1 : 0
          }
          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.cursor = index
            onClicked: root.picked(modelData)
          }
        }
      }
      Text {
        objectName: "outputPickerNote"
        visible: root.note !== ""
        x: Style.space(12)
        width: col.width - Style.space(24)
        topPadding: Style.space(6)
        bottomPadding: Style.space(4)
        text: root.note
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        color: Calm.a(Calm.fg, 0.6)
        font.family: root.family
        font.pixelSize: Style.font.caption
      }
    }
  }
}
