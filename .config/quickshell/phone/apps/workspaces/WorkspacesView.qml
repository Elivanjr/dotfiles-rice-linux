// apps/workspaces/WorkspacesView.qml — VISÃO — WORKSPACES

import QtQuick
import Quickshell
import "../../ui"

ViewBase {
  id: wsView

  visible: phone.view === "workspaces"

  // ---------------- cabeçalho ----------------

  Text {
    x: s(10)
    y: s(46) - height / 2
    width: s(260)

    elide: Text.ElideRight

    text: phone.workspaces.wsTitle
    color: phone.pink
    font.family: phone.fontUi
    font.pixelSize: s(21)
  }

  Text {
    x: s(10)
    y: s(66) - height / 2
    width: s(260)

    elide: Text.ElideRight

    text: phone.workspaces.wsSubtitle
    color: phone.txtMuted
    font.family: phone.fontUi
    font.pixelSize: s(11)
  }

  // =================================================
  // GRADE DE WORKSPACES (2 x 2 por página)
  // =================================================

  Item {
    visible: phone.workspaces.wsStage === "grid"
    anchors.fill: parent

    Repeater {
      model: phone.workspaces.wsItems.slice(
        phone.workspaces.wsPage * phone.workspaces.perPage,
        phone.workspaces.wsPage * phone.workspaces.perPage
          + phone.workspaces.perPage
      )

      Item {
        id: card

        required property var modelData
        required property int index

        readonly property int globalIndex:
          phone.workspaces.wsPage * phone.workspaces.perPage + index

        readonly property bool isSel:
          globalIndex === phone.workspaces.wsSel

        x: s(8) + (index % 2) * s(134)
        y: s(78) + Math.floor(index / 2) * s(92)

        width: s(128)
        height: s(88)

        Rectangle {
          anchors.fill: parent

          radius: s(5)

          color: card.isSel ? phone.cSel : phone.ov(0.05)

          border.width: card.isSel ? 2 : 1

          border.color: card.isSel
            ? phone.pink
            : (card.modelData.ativo ? phone.ring : phone.hair)
        }

        WsThumb {
          x: s(4)
          y: s(4)

          width: s(120)
          height: s(66)

          phone: wsView.phone
          ws: card.modelData
        }

        Text {
          x: s(6)
          y: s(72)

          width: s(116)

          elide: Text.ElideRight

          text: card.modelData.rotulo
            + " · "
            + card.modelData.windows.length
            + (card.modelData.ativo ? " · ativo" : "")

          color: card.isSel ? phone.pink : phone.txt

          font.family: phone.fontUi
          font.bold: card.isSel
          font.pixelSize: s(10.5)
        }

        MouseArea {
          anchors.fill: parent

          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor

          onEntered: phone.workspaces.wsSel = card.globalIndex

          onClicked: {
            phone.workspaces.wsSel = card.globalIndex;
            phone.workspaces.openWindows();
          }
        }
      }
    }

    Text {
      visible: phone.workspaces.wsItems.length === 0
        && !phone.workspaces.wsLoading
        && phone.workspaces.wsError === ""

      x: s(16)
      y: s(160)
      width: s(248)

      horizontalAlignment: Text.AlignHCenter

      text: "Nenhum workspace."

      color: phone.txtMuted

      font.family: phone.fontUi
      font.pixelSize: s(12)
    }
  }

  // =================================================
  // JANELAS DE UM WORKSPACE
  // =================================================

  Item {
    visible: phone.workspaces.wsStage === "windows"
    anchors.fill: parent

    Rectangle {
      x: s(68)
      y: s(76)

      width: s(144)
      height: s(84)

      radius: s(4)

      color: phone.ov(0.05)

      border.width: 1
      border.color: phone.hair

      WsThumb {
        anchors.fill: parent
        anchors.margins: s(2)

        phone: wsView.phone
        ws: phone.workspaces.wsCurrent

        cursorAddr: phone.workspaces.winCurrent
          ? phone.workspaces.winCurrent.addr
          : ""

        marked: phone.workspaces.marked
      }
    }

    ListView {
      id: winList

      x: s(8)
      y: s(166)

      width: s(264)
      height: s(118)

      clip: true

      boundsBehavior: Flickable.StopAtBounds

      model: phone.workspaces.wsWindows

      currentIndex: phone.workspaces.winSel

      Connections {
        target: phone.workspaces

        function onWinSelChanged() {
          if (phone.workspaces.winSel >= 0)
            winList.positionViewAtIndex(
              phone.workspaces.winSel,
              ListView.Contain
            );
        }
      }

      delegate: Item {
        id: winRow

        required property var modelData
        required property int index

        readonly property bool isSel: index === phone.workspaces.winSel
        readonly property bool isMarked:
          phone.workspaces.marked[modelData.addr] === true

        width: winList.width
        height: s(28)

        Rectangle {
          visible: winRow.isSel

          anchors.fill: parent
          anchors.bottomMargin: s(2)

          radius: s(4)

          color: phone.cSel
        }

        // caixa de marcação

        Rectangle {
          x: s(6)
          y: s(6)

          width: s(14)
          height: s(14)

          radius: s(3)

          color: winRow.isMarked ? phone.pink : "transparent"

          border.width: 1
          border.color: winRow.isMarked ? phone.pink : phone.txtMuted

          Text {
            anchors.centerIn: parent

            visible: winRow.isMarked

            text: "✓"

            color: "white"

            font.pixelSize: s(10)
            font.bold: true
          }
        }

        // cor do app

        Rectangle {
          x: s(26)
          y: s(6)

          width: s(4)
          height: s(14)

          radius: s(2)

          color: Qt.hsla(winRow.modelData.hue, 0.45, 0.55, 1)
        }

        Text {
          x: s(36)
          y: s(3)

          width: parent.width - s(44)

          elide: Text.ElideRight

          text: winRow.modelData.title

          color: winRow.isSel ? phone.pink : phone.txt

          font.family: phone.fontUi
          font.pixelSize: s(11.5)
        }

        Text {
          x: s(36)
          y: s(16)

          width: parent.width - s(44)

          elide: Text.ElideRight

          text: winRow.modelData.class
            + (winRow.modelData.floating ? " · flutuante" : "")

          color: phone.txtMuted

          font.family: phone.fontUi
          font.pixelSize: s(8.5)
        }

        MouseArea {
          anchors.fill: parent

          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor

          onEntered: phone.workspaces.winSel = winRow.index

          onClicked: {
            phone.workspaces.winSel = winRow.index;
            phone.workspaces.toggleMark();
          }
        }
      }
    }
  }

  // =================================================
  // ESCOLHA DO DESTINO
  // =================================================

  Item {
    visible: phone.workspaces.wsStage === "target"
    anchors.fill: parent

    ListView {
      id: targetList

      x: s(8)
      y: s(78)

      width: s(264)
      height: s(206)

      clip: true

      boundsBehavior: Flickable.StopAtBounds

      model: phone.workspaces.targetList

      currentIndex: phone.workspaces.targetSel

      Connections {
        target: phone.workspaces

        function onTargetSelChanged() {
          if (phone.workspaces.targetSel >= 0)
            targetList.positionViewAtIndex(
              phone.workspaces.targetSel,
              ListView.Contain
            );
        }
      }

      delegate: Item {
        id: tRow

        required property var modelData
        required property int index

        readonly property bool isSel: index === phone.workspaces.targetSel

        width: targetList.width
        height: s(28)

        Rectangle {
          visible: tRow.isSel

          anchors.fill: parent
          anchors.bottomMargin: s(2)

          radius: s(4)

          color: phone.cSel
        }

        Text {
          x: s(10)
          y: s(4)

          width: s(170)

          elide: Text.ElideRight

          text: tRow.modelData.label
            + (tRow.modelData.current ? " (atual)" : "")

          color: tRow.isSel ? phone.pink : phone.txt

          font.family: phone.fontUi
          font.bold: tRow.isSel
          font.pixelSize: s(12)
        }

        Text {
          x: parent.width - s(8) - width
          y: s(7)

          text: tRow.modelData.sub

          color: phone.txtMuted

          font.family: phone.fontUi
          font.pixelSize: s(10)
        }

        MouseArea {
          anchors.fill: parent

          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor

          onEntered: phone.workspaces.targetSel = tRow.index

          onClicked: {
            phone.workspaces.targetSel = tRow.index;
            phone.workspaces.doMove();
          }
        }
      }
    }
  }

  // =================================================
  // erro e rodapé (todas as telas)
  // =================================================

  Text {
    visible: phone.workspaces.wsError !== ""

    x: s(16)
    y: s(140)

    width: s(248)

    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.WordWrap

    maximumLineCount: 6
    elide: Text.ElideRight

    text: phone.workspaces.wsError

    color: phone.ring

    font.family: phone.fontUi
    font.pixelSize: s(11)
  }

  Text {
    x: s(10)
    y: s(292) - height / 2

    width: s(260)

    elide: Text.ElideRight

    text: phone.workspaces.wsFooter

    color: phone.workspaces.wsNote !== "" ? phone.cNum : phone.txtMuted

    font.family: phone.fontUi
    font.pixelSize: s(10)
  }
}
