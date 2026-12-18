// apps/bolsa/BolsaApp.qml — Bolsa: cotações de câmbio e Bitcoin (AwesomeAPI)
//
// Módulo de lógica, sem visual.
// Instanciado em shell.qml como "bolsa".
//
// Acesso externo: phone.bolsa.<membro>
// Tela: BolsaView.qml
// Helper: helper/bolsa-helper.py
// Pares e token (opcional): ~/.config/quickshell-phone/bolsa.json

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
  id: self

  required property var phone

  // ---------------- estado ----------------

  property string bolsaStage: "list" // list | detail

  property var bolsaItems: []
  property int bolsaSel: 0

  property bool bolsaLoading: false
  property string bolsaError: ""
  property string bolsaNote: ""

  property int bolsaUpdatedAt: 0
  property bool bolsaFromCache: false
  property bool bolsaGot: false

  // ---------------- caminhos ----------------

  readonly property string bolsaScript:
    decodeURIComponent(
      String(Qt.resolvedUrl("helper/bolsa-helper.py"))
        .replace("file://", "")
    )

  // ---------------- dados derivados ----------------

  readonly property var bolsaCurrent:
    bolsaSel >= 0 && bolsaSel < bolsaItems.length
      ? bolsaItems[bolsaSel]
      : null

  // ---------------- textos ----------------

  function ageText(epoch) {
    if (!epoch)
      return "";

    const now = phone.music.now.getTime();
    const secs = Math.max(0, Math.round((now - epoch * 1000) / 1000));

    if (secs < 60)
      return "agora";

    if (secs < 3600)
      return "há " + Math.floor(secs / 60) + " min";

    if (secs < 86400)
      return "há " + Math.floor(secs / 3600) + " h";

    return "há " + Math.floor(secs / 86400) + " d";
  }

  function clockText(epoch) {
    if (!epoch)
      return "—";

    return Qt.formatDateTime(new Date(epoch * 1000), "dd/MM HH:mm");
  }

  // verde sobe, vermelho cai, cinza estável
  function trendColor(pct) {
    if (pct > 0)
      return phone.cOk;

    if (pct < 0)
      return phone.ring;

    return phone.txtMuted;
  }

  readonly property string bolsaTitle:
    bolsaStage === "detail" && bolsaCurrent ? bolsaCurrent.rotulo : "Bolsa"

  readonly property string bolsaSubtitle: {
    if (bolsaStage === "detail")
      return bolsaCurrent ? bolsaCurrent.nome : "";

    if (bolsaLoading)
      return "Buscando…";

    if (bolsaError !== "")
      return "Sem cotações";

    if (bolsaUpdatedAt === 0)
      return "";

    return (bolsaFromCache ? "Salvo " : "Atualizado ")
      + ageText(bolsaUpdatedAt);
  }

  readonly property string bolsaFooter: {
    if (bolsaNote !== "")
      return bolsaNote;

    return bolsaLoading
      ? "Buscando cotações…"
      : "Enter detalhes · F5 atualiza · * calculado";
  }

  readonly property string softLeftText: "Atualizar"

  readonly property string softCenterText:
    bolsaStage === "detail" ? "Lista" : (bolsaCurrent ? "Detalhes" : "")

  readonly property string softRightText: "Voltar"

  // ---------------- coleta ----------------

  function bolsaEnter() {
    bolsaStage = "list";
    bolsaNote = "";
    bolsaRefresh(false);
  }

  function bolsaRefresh(force) {
    if (bolsaProc.running)
      return;

    bolsaLoading = true;
    bolsaGot = false;

    bolsaError = "";
    bolsaNote = "";

    bolsaSettleTimer.stop();

    bolsaProc.command = [
      "python3",
      bolsaScript,
      "fetch",
      "--max-age",
      "60"
    ].concat(force ? ["--force"] : []);

    bolsaProc.running = true;
  }

  function bolsaOnResult(text) {
    const lines = text.split("\n");

    for (const raw of lines) {
      const line = raw.trim();

      if (line.indexOf("ERROR ") === 0) {
        bolsaGot = true;
        bolsaLoading = false;

        bolsaError = line.slice(6);
        return;
      }

      if (line.indexOf("BOLSA ") !== 0)
        continue;

      let data = null;

      try {
        data = JSON.parse(line.slice(6));
      } catch (e) {
        bolsaGot = true;
        bolsaLoading = false;

        bolsaError = "Resposta inesperada do script da Bolsa.";
        return;
      }

      bolsaGot = true;
      bolsaLoading = false;
      bolsaError = "";

      bolsaApply(data);
      return;
    }
  }

  function bolsaApply(data) {
    // Preserva o par selecionado, se ele ainda existir.
    const keep = bolsaCurrent ? bolsaCurrent.par : "";

    bolsaItems = data.itens || [];

    bolsaUpdatedAt = data.geradoEm || 0;
    bolsaFromCache = data.doCache === true;

    bolsaNote = data.aviso || "";

    let idx = -1;

    for (let i = 0; i < bolsaItems.length; i++) {
      if (bolsaItems[i].par === keep) {
        idx = i;
        break;
      }
    }

    if (idx < 0 && bolsaItems.length > 0)
      idx = 0;

    bolsaSel = idx;

    if (bolsaStage === "detail" && bolsaCurrent === null)
      bolsaStage = "list";
  }

  // ---------------- encerramento ----------------

  function bolsaOnExit() {
    if (!bolsaGot)
      bolsaSettleTimer.restart();
  }

  function bolsaSettle() {
    if (bolsaGot)
      return;

    bolsaLoading = false;

    bolsaError =
      "O script terminou sem resposta. O python3 está instalado?";
  }

  // ---------------- navegação ----------------

  function bolsaMove(delta) {
    const count = bolsaItems.length;

    if (count === 0)
      return;

    bolsaSel = Math.max(0, Math.min(count - 1, bolsaSel + delta));
  }

  function bolsaDetail() {
    if (bolsaCurrent)
      bolsaStage = "detail";
  }

  function bolsaBackToList() {
    bolsaStage = "list";
  }

  function bolsaBack() {
    if (bolsaStage === "detail")
      bolsaBackToList();
    else
      phone.view = "menu";
  }

  // ---------------- teclado ----------------

  function handleBolsaKey(event) {
    switch (event.key) {
    case Qt.Key_Escape:
      bolsaBack();
      return true;

    case Qt.Key_Left:
    case Qt.Key_Backspace:
      if (bolsaStage === "detail") {
        bolsaBackToList();
        return true;
      }
      return false;

    case Qt.Key_Up:
      bolsaMove(-1);
      return true;

    case Qt.Key_Down:
      bolsaMove(1);
      return true;

    case Qt.Key_PageUp:
      bolsaMove(-4);
      return true;

    case Qt.Key_PageDown:
      bolsaMove(4);
      return true;

    case Qt.Key_Return:
    case Qt.Key_Enter:
    case Qt.Key_Right:
      if (bolsaStage === "list")
        bolsaDetail();
      return true;

    case Qt.Key_F5:
    case Qt.Key_R:
      bolsaRefresh(true);
      return true;

    default:
      return false;
    }
  }

  function handleKey(event) {
    if (handleBolsaKey(event))
      event.accepted = true;
  }

  // ---------------- softkeys ----------------

  function softLeft() {
    bolsaRefresh(true);
  }

  function softCenter() {
    if (bolsaStage === "detail")
      bolsaBackToList();
    else
      bolsaDetail();
  }

  function softRight() {
    bolsaBack();
  }

  // ---------------- processos ----------------

  // a API guarda cache de 1 min; 2 min basta
  Timer {
    interval: 120000
    repeat: true

    running: phone.panelOpen && phone.view === "bolsa"

    onTriggered: phone.bolsa.bolsaRefresh(false)
  }

  Timer {
    id: bolsaSettleTimer

    interval: 400

    onTriggered: phone.bolsa.bolsaSettle()
  }

  Process {
    id: bolsaProc

    stdout: StdioCollector {
      onStreamFinished: phone.bolsa.bolsaOnResult(this.text)
    }

    onExited: (code, status) => phone.bolsa.bolsaOnExit()
  }
}
