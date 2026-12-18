// apps/bolsa/BolsaView.qml — VISÃO — BOLSA (câmbio e Bitcoin)

import QtQuick
import Quickshell
import "../../ui"

ViewBase {
  id: bolsaView

  visible: phone.view === "bolsa"

  // ---------------- cabeçalho ----------------

  Text {
    x: s(10)
    y: s(46) - height / 2
    width: s(260)

    elide: Text.ElideRight

    text: phone.bolsa.bolsaTitle
    color: phone.pink
    font.family: phone.fontUi
    font.pixelSize: s(21)
  }

  Text {
    x: s(10)
    y: s(66) - height / 2
    width: s(260)

    elide: Text.ElideRight

    text: phone.bolsa.bolsaSubtitle
    color: phone.txtMuted
    font.family: phone.fontUi
    font.pixelSize: s(11)
  }

  // =================================================
  // LISTA
  // =================================================

  Item {
    visible: phone.bolsa.bolsaStage === "list"
    anchors.fill: parent

    ListView {
      id: bolsaListView

      x: s(8)
      y: s(78)

      width: s(264)
      height: s(190)

      clip: true

      boundsBehavior: Flickable.StopAtBounds

      model: phone.bolsa.bolsaItems

      currentIndex: phone.bolsa.bolsaSel

      Connections {
        target: phone.bolsa

        function onBolsaSelChanged() {
          if (phone.bolsa.bolsaSel >= 0)
            bolsaListView.positionViewAtIndex(
              phone.bolsa.bolsaSel,
              ListView.Contain
            );
        }
      }

      delegate: Item {
        id: bolsaRow

        required property var modelData
        required property int index

        readonly property bool isSelected:
          index === phone.bolsa.bolsaSel

        width: bolsaListView.width
        height: s(38)

        // seleção

        Rectangle {
          visible: bolsaRow.isSelected

          anchors.fill: parent
          anchors.bottomMargin: s(2)

          radius: s(4)

          color: phone.cSel
        }

        // marcador (cor da tendência)

        Rectangle {
          x: s(5)
          y: s(6)

          width: s(3)
          height: s(24)

          radius: s(2)

          color: phone.bolsa.trendColor(bolsaRow.modelData.pct)
        }

        // par

        Text {
          x: s(14)
          y: s(4)

          text: bolsaRow.modelData.rotulo

          color: bolsaRow.isSelected ? phone.pink : phone.txt

          font.family: phone.fontUi
          font.bold: true
          font.pixelSize: s(12.5)
        }

        // nome

        Text {
          x: s(14)
          y: s(21)

          width: s(110)

          elide: Text.ElideRight

          text: bolsaRow.modelData.nome
            + (bolsaRow.modelData.origem === "calc" ? " *" : "")

          color: phone.txtMuted

          font.family: phone.fontUi
          font.pixelSize: s(9.5)
        }

        // valor

        Text {
          x: parent.width - s(8) - width
          y: s(4)

          text: bolsaRow.modelData.texto

          color: phone.txt

          font.family: phone.fontUi
          font.bold: bolsaRow.isSelected
          font.pixelSize: s(12.5)
        }

        // variação

        Text {
          x: parent.width - s(8) - width
          y: s(21)

          text: bolsaRow.modelData.pctTexto

          color: phone.bolsa.trendColor(bolsaRow.modelData.pct)

          font.family: phone.fontUi
          font.pixelSize: s(10)
        }

        MouseArea {
          anchors.fill: parent

          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor

          onEntered: phone.bolsa.bolsaSel = bolsaRow.index

          onClicked: {
            phone.bolsa.bolsaSel = bolsaRow.index;
            phone.bolsa.bolsaDetail();
          }
        }
      }
    }

    // ---------------- vazio ----------------

    Text {
      visible: !phone.bolsa.bolsaLoading
        && phone.bolsa.bolsaError === ""
        && phone.bolsa.bolsaItems.length === 0

      x: s(16)
      y: s(158)

      width: s(248)

      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.WordWrap

      text: "Nenhuma cotação.\nPressione Atualizar para buscar."

      color: phone.txtMuted

      font.family: phone.fontUi
      font.pixelSize: s(12)
    }

    // ---------------- carregando ----------------

    Text {
      visible: phone.bolsa.bolsaLoading
        && phone.bolsa.bolsaItems.length === 0

      x: s(16)
      y: s(158)

      width: s(248)

      horizontalAlignment: Text.AlignHCenter

      text: "Buscando cotações…"

      color: phone.pink

      font.family: phone.fontUi
      font.pixelSize: s(12)
    }

    // ---------------- erro ----------------

    Text {
      visible: phone.bolsa.bolsaError !== ""

      x: s(16)
      y: s(140)

      width: s(248)

      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.WordWrap

      maximumLineCount: 6
      elide: Text.ElideRight

      text: phone.bolsa.bolsaError

      color: phone.ring

      font.family: phone.fontUi
      font.pixelSize: s(11)
    }

    // rodapé: dica, aviso ou "* calculado"

    Text {
      x: s(10)
      y: s(292) - height / 2

      width: s(260)

      elide: Text.ElideRight

      text: phone.bolsa.bolsaFooter

      color: phone.bolsa.bolsaNote !== "" ? phone.cNum : phone.txtMuted

      font.family: phone.fontUi
      font.pixelSize: s(10)
    }
  }

  // =================================================
  // DETALHES
  // =================================================

  Item {
    visible: phone.bolsa.bolsaStage === "detail"
    anchors.fill: parent

    Rectangle {
      x: s(8)
      y: s(78)

      width: s(264)
      height: s(204)

      radius: s(6)

      color: phone.ov(0.06)

      border.width: 1
      border.color: phone.hair

      clip: true

      // valor grande

      Text {
        x: s(12)
        y: s(10)

        width: parent.width - s(24)

        elide: Text.ElideRight

        text: phone.bolsa.bolsaCurrent ? phone.bolsa.bolsaCurrent.texto : ""

        color: phone.txt

        font.family: phone.fontUi
        font.bold: true
        font.pixelSize: s(26)
      }

      // variação do dia

      Text {
        x: s(12)
        y: s(46)

        text: phone.bolsa.bolsaCurrent
          ? phone.bolsa.bolsaCurrent.pctTexto + " hoje"
          : ""

        color: phone.bolsa.bolsaCurrent
          ? phone.bolsa.trendColor(phone.bolsa.bolsaCurrent.pct)
          : phone.txtMuted

        font.family: phone.fontUi
        font.bold: true
        font.pixelSize: s(13)
      }

      Rectangle {
        x: s(12)
        y: s(70)

        width: parent.width - s(24)
        height: 1

        color: phone.hair
      }

      // linhas: rótulo à esquerda, valor à direita

      Repeater {
        model: phone.bolsa.bolsaCurrent
          ? [
              ["Compra", phone.bolsa.bolsaCurrent.compra],
              ["Venda", phone.bolsa.bolsaCurrent.venda],
              ["Máxima", phone.bolsa.bolsaCurrent.max],
              ["Mínima", phone.bolsa.bolsaCurrent.min],
              ["Cotado em", phone.bolsa.clockText(phone.bolsa.bolsaCurrent.ts)],
              ["Origem", phone.bolsa.bolsaCurrent.origem === "calc"
                ? "calculado (cruzamento)" : "AwesomeAPI"]
            ]
          : []

        delegate: Item {
          id: detRow

          required property var modelData
          required property int index

          x: s(12)
          y: s(78) + index * s(20)

          width: parent.width - s(24)
          height: s(20)

          Text {
            anchors.verticalCenter: parent.verticalCenter

            text: detRow.modelData[0]

            color: phone.txtMuted

            font.family: phone.fontUi
            font.pixelSize: s(11)
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right

            text: detRow.modelData[1]

            color: phone.txt

            font.family: phone.fontUi
            font.pixelSize: s(11.5)
          }
        }
      }
    }

    // aviso

    Text {
      x: s(10)
      y: s(292) - height / 2

      width: s(260)

      elide: Text.ElideRight

      text: phone.bolsa.bolsaNote

      color: phone.cNum

      font.family: phone.fontUi
      font.pixelSize: s(10.5)
    }
  }

  // o rodapé (softkeys) é desenhado pela SoftkeyBar compartilhada

}
