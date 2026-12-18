// apps/workspaces/WsThumb.qml — miniatura (esquema) de um workspace

import QtQuick

Item {
  id: thumb

  property var phone: null
  property var ws: null

  property string cursorAddr: ""
  property var marked: ({})

  readonly property real vw: ws ? Math.max(1, ws.vw) : 1
  readonly property real vh: ws ? Math.max(1, ws.vh) : 1

  readonly property real k: Math.min(width / vw, height / vh)

  readonly property real ox: (width - vw * k) / 2
  readonly property real oy: (height - vh * k) / 2

  clip: true

  // moldura do monitor (janelas fora dela ficam à vista: layout scrolling)
  Rectangle {
    visible: thumb.ws !== null

    x: thumb.ox - (thumb.ws ? thumb.ws.vx : 0) * thumb.k
    y: thumb.oy - (thumb.ws ? thumb.ws.vy : 0) * thumb.k

    width: (thumb.ws ? thumb.ws.mw : 0) * thumb.k
    height: (thumb.ws ? thumb.ws.mh : 0) * thumb.k

    color: "transparent"

    border.width: 1
    border.color: thumb.phone ? thumb.phone.hair : "#777777"
  }

  Repeater {
    model: thumb.ws ? thumb.ws.windows : []

    Rectangle {
      id: win

      required property var modelData

      readonly property bool isCursor:
        thumb.cursorAddr !== "" && thumb.cursorAddr === modelData.addr

      readonly property bool isMarked:
        thumb.marked[modelData.addr] === true

      x: thumb.ox + (modelData.x - thumb.ws.vx) * thumb.k
      y: thumb.oy + (modelData.y - thumb.ws.vy) * thumb.k

      width: Math.max(3, modelData.w * thumb.k)
      height: Math.max(3, modelData.h * thumb.k)

      radius: 2

      color: Qt.hsla(
        modelData.hue,
        0.45,
        isCursor || isMarked ? 0.66 : 0.46,
        0.92
      )

      border.width: isCursor ? 2 : 1
      border.color: isCursor
        ? (thumb.phone ? thumb.phone.pink : "white")
        : Qt.rgba(0, 0, 0, 0.55)

      Text {
        anchors.centerIn: parent

        visible: win.width > 12 && win.height > 10

        text: win.isMarked
          ? "✓"
          : (modelData.title || "?").charAt(0).toUpperCase()

        color: "white"

        font.family: thumb.phone ? thumb.phone.fontUi : "sans-serif"
        font.bold: true
        font.pixelSize: Math.max(7, Math.min(win.width, win.height) * 0.5)
      }
    }
  }

  Text {
    visible: thumb.ws !== null && thumb.ws.windows.length === 0

    anchors.centerIn: parent

    text: "vazio"

    color: thumb.phone ? thumb.phone.txtMuted : "#999999"

    font.family: thumb.phone ? thumb.phone.fontUi : "sans-serif"
    font.pixelSize: 10
  }
}
