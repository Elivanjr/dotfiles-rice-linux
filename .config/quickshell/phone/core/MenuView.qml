// core/MenuView.qml — Menu de apps do sistema

import QtQuick
import Quickshell
import "../ui"

ViewBase {
  id: menuView

  visible: phone.view === "menu"

  // título: app selecionado (ou busca)
  Text {
    id: menuTitle
    visible: phone.menu.faizPhase === ""
    x: s(18)
    y: s(46) - height / 2
    width: s(244)

    elide: Text.ElideRight

    text: phone.menu.query === ""
      ? phone.menu.selectedName
      : phone.menu.query + "_"

    font.family: phone.fontUi
    font.pixelSize: s(21)
    color: titlePulseColor
    transform: Scale { id: titlePulseScale; origin.x: menuTitle.width / 2; origin.y: menuTitle.height / 2 }
  }

  property color titlePulseColor: phone.pink

  SequentialAnimation {
    id: titlePulse
    running: false
    ParallelAnimation {
      NumberAnimation { target: titlePulseScale; property: "xScale"; to: 1.22; duration: 75 }
      NumberAnimation { target: titlePulseScale; property: "yScale"; to: 1.22; duration: 75 }
      ColorAnimation { target: menuView; property: "titlePulseColor"; to: phone.ring; duration: 75 }
    }
    ParallelAnimation {
      NumberAnimation { target: titlePulseScale; property: "xScale"; to: 1; duration: 75 }
      NumberAnimation { target: titlePulseScale; property: "yScale"; to: 1; duration: 75 }
      ColorAnimation { target: menuView; property: "titlePulseColor"; to: phone.pink; duration: 75 }
    }
  }

  // roda do mouse troca de linha
  MouseArea {
    visible: phone.menu.faizPhase === ""
    x: 0
    y: s(60)
    width: lcd.width
    height: s(230)

    acceptedButtons: Qt.NoButton

    onWheel: function (w) {
      phone.menu.move(w.angleDelta.y > 0 ? -4 : 4);
    }
  }

  // grade 4x4
  Repeater {
    model:
      phone.menu.faizPhase !== "" || phone.menu.webSearch ? [] : phone.menu.menuItems.slice(
        phone.menu.page * phone.menu.perPage,
        phone.menu.page * phone.menu.perPage + phone.menu.perPage
      )

    Item {
      id: cell

      required property var modelData
      required property int index

      readonly property int globalIndex:
        phone.menu.page * phone.menu.perPage + index

      readonly property bool isSel:
        globalIndex === phone.menu.selected

      readonly property string iconUrl:
        modelData.glyph ? "" : phone.menu.resolveIcon(modelData.icon)

      width: s(67)
      height: s(56)

      x: s(40 + (index % 4) * 67.33) - width / 2
      y: s(89 + Math.floor(index / 4) * 56.33) - height / 2

      // anel de seleção
      Rectangle {
        visible: cell.isSel
        anchors.centerIn: parent
        width: s(50)
        height: s(50)
        radius: width / 2

        color: phone.ov(0.04)
        border.color: phone.ring
        border.width: Math.max(1.5, s(2))
      }

      Item {
        anchors.centerIn: parent
        width: s(31)
        height: s(31)

        // Apps internos usam os metadados visuais do registro.
        Rectangle {
          visible: !!modelData.glyph
          anchors.fill: parent
          radius: modelData.roundIcon ? width / 2 : s(6)
          color: modelData.tileColor || phone.cTile

          Glyph {
            anchors.centerIn: parent
            width: s(modelData.glyphSize || 21)
            height: s(modelData.glyphSize || 21)
            kind: modelData.glyph || ""
            stroke: modelData.glyphColor || "white"
          }
        }

        Image {
          id: appIcon

          anchors.fill: parent
          visible: status === Image.Ready

          source: cell.iconUrl
          sourceSize.width: 64
          sourceSize.height: 64
          fillMode: Image.PreserveAspectFit
          asynchronous: true
          smooth: true
        }

        // sem ícone: círculo com a inicial
        Rectangle {
          visible: !modelData.glyph && appIcon.status !== Image.Ready

          anchors.fill: parent
          radius: width / 2
          color: phone.cTile

          Text {
            anchors.centerIn: parent

            text: (modelData.name || "?").charAt(0).toUpperCase()
            color: phone.txt
            font.family: phone.fontUi
            font.bold: true
            font.pixelSize: s(15)
          }
        }
      }

      MouseArea {
        anchors.fill: parent

        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onEntered: phone.menu.selected = cell.globalIndex
        onClicked: phone.menu.launch(cell.modelData)
      }
    }
  }

  // busca na web: "google gatos", "yt lofi", "bing clima"
  Item {
    visible: phone.menu.faizPhase === "" && phone.menu.webSearch !== null
    anchors.fill: parent

    Rectangle {
      x: s(10)
      y: s(80)

      width: s(260)
      height: s(112)

      radius: s(6)

      color: phone.ov(0.06)

      border.width: 1
      border.color: phone.menu.webSearch && phone.menu.webSearch.ready
        ? phone.pink
        : phone.hair

      Text {
        x: s(12)
        y: s(10)

        text: phone.menu.webSearch
          ? "Pesquisar no " + phone.menu.webSearch.engine
          : ""

        color: phone.pink

        font.family: phone.fontUi
        font.bold: true
        font.pixelSize: s(13)
      }

      Text {
        x: s(12)
        y: s(32)

        width: parent.width - s(24)
        height: s(52)

        verticalAlignment: Text.AlignTop
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight

        text: phone.menu.webSearch && phone.menu.webSearch.ready
          ? phone.menu.webSearch.term
          : "Digite o que pesquisar…"

        color: phone.menu.webSearch && phone.menu.webSearch.ready
          ? phone.txt
          : phone.txtMuted

        font.family: phone.fontUi
        font.pixelSize: s(16)
      }

      Text {
        x: s(12)
        y: parent.height - s(22)

        text: phone.menu.webSearch && phone.menu.webSearch.ready
          ? "Enter abre no navegador"
          : ""

        color: phone.txtMuted

        font.family: phone.fontUi
        font.pixelSize: s(10.5)
      }

      MouseArea {
        anchors.fill: parent

        cursorShape: Qt.PointingHandCursor

        onClicked: phone.menu.openWeb()
      }
    }

    Text {
      x: s(10)
      y: s(204)

      width: s(260)

      wrapMode: Text.Wrap

      text: "Atalhos: " + phone.menu.webHint

      color: phone.txtMuted

      font.family: phone.fontUi
      font.pixelSize: s(10.5)
    }
  }

  // bolinhas de página
  Row {
    visible: phone.menu.faizPhase === "" && phone.menu.pageCount > 1

    x: (lcd.width - width) / 2
    y: s(292) - height / 2
    spacing: s(5)

    Repeater {
      model: phone.menu.pageCount

      Rectangle {
        required property int index

        width: s(4)
        height: s(4)
        radius: width / 2

        color: index === phone.menu.page ? phone.cDotOn : phone.cDot
      }
    }
  }

  Text {
    visible: phone.menu.faizPhase === "" && phone.menu.menuItems.length === 0 && !phone.menu.webSearch
    anchors.horizontalCenter: parent.horizontalCenter
    y: s(150)

    text: "Nenhum app encontrado"
    color: phone.txtMuted
    font.family: phone.fontUi
    font.pixelSize: s(14)
  }

  // FAIZ ANIMATION VIEW 555 — BEGIN
  Item {
    id: faizOverlay
    visible: phone.menu.faizPhase !== ""
    anchors.fill: parent
    z: 1000

    Rectangle {
      anchors.fill: parent
      color: phone.cPop
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      onClicked: function (mouse) { mouse.accepted = true; }
      onPressed: function (mouse) { mouse.accepted = true; }
      onWheel: function (wheel) { wheel.accepted = true; }
    }

    Column {
      anchors.centerIn: parent
      spacing: s(4)
      visible: phone.menu.faizPhase === "standby"

      Text {
        width: s(260)
        horizontalAlignment: Text.AlignHCenter
        text: "555"
        color: phone.pink
        font.family: phone.fontUi
        font.bold: true
        font.pixelSize: s(54)
      }

      Text {
        width: s(260)
        horizontalAlignment: Text.AlignHCenter
        text: "standing by"
        color: phone.txt
        font.family: phone.fontUi
        font.pixelSize: s(16)
        font.letterSpacing: s(2)
      }
    }

    Text {
      id: faizCompleteText
      anchors.centerIn: parent
      visible: phone.menu.faizPhase === "complete"
      text: "Complete"
      color: phone.pink
      font.family: phone.fontUi
      font.bold: true
      font.pixelSize: s(30)
      opacity: 0
    }

    Rectangle {
      id: faizFlash
      anchors.fill: parent
      color: phone.ring
      opacity: 0
      visible: opacity > 0
    }

    SequentialAnimation {
      id: faizCompleteEntrance
      running: false
      ParallelAnimation {
        NumberAnimation { target: faizCompleteText; property: "opacity"; from: 0; to: 1; duration: 180 }
        NumberAnimation { target: faizFlash; property: "opacity"; from: 0.72; to: 0; duration: 260 }
      }
    }
  }

  Connections {
    target: phone.menu
    function onFaizPhaseChanged() {
      if (phone.menu.faizPhase !== "")
        titlePulse.stop();
      if (phone.menu.faizPhase === "complete")
        faizCompleteEntrance.restart();
      else
        faizCompleteEntrance.stop();
    }
    function onFaizPulseChanged() {
      if (phone.menu.faizPhase === "")
        titlePulse.restart();
    }
  }
  // FAIZ ANIMATION VIEW 555 — END
}
