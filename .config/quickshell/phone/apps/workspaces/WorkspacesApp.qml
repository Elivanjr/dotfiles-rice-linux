// apps/workspaces/WorkspacesApp.qml — Workspaces: ver e mover janelas (Hyprland)
//
// Módulo de lógica, sem visual. Instanciado em shell.qml como "workspaces".
// Tela: WorkspacesView.qml (+ WsThumb.qml)
// Helper: helper/workspaces-helper.py

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
  id: self

  required property var phone

  // ---------------- estado ----------------

  property string wsStage: "grid" // grid | windows | target

  property var wsItems: []
  property int wsSel: 0

  property int winSel: 0
  property var marked: ({})

  property int targetSel: 0
  property bool follow: false

  property bool wsLoading: false
  property bool moveBusy: false
  property string wsError: ""
  property string wsNote: ""
  property bool wsGot: false

  readonly property string wsScript:
    decodeURIComponent(
      String(Qt.resolvedUrl("helper/workspaces-helper.py"))
        .replace("file://", "")
    )

  // ---------------- derivados ----------------

  readonly property var wsCurrent:
    wsSel >= 0 && wsSel < wsItems.length ? wsItems[wsSel] : null

  readonly property var wsWindows: wsCurrent ? wsCurrent.windows : []

  readonly property var winCurrent:
    winSel >= 0 && winSel < wsWindows.length ? wsWindows[winSel] : null

  readonly property int markedCount: {
    let n = 0;

    for (let i = 0; i < wsWindows.length; i++) {
      if (marked[wsWindows[i].addr] === true)
        n++;
    }

    return n;
  }

  readonly property int perPage: 4
  readonly property int wsPage: Math.floor(Math.max(0, wsSel) / perPage)
  readonly property int wsPageCount:
    Math.max(1, Math.ceil(wsItems.length / perPage))

  // destinos possíveis: 1..9 (ou mais, se existirem), novo, especiais
  readonly property var targetList: {
    const out = [];
    const byId = {};
    const specials = [];

    let maxId = 9;

    for (let i = 0; i < wsItems.length; i++) {
      const w = wsItems[i];

      if (w.special) {
        specials.push(w);
      } else {
        byId[w.id] = w;

        if (w.id > maxId)
          maxId = w.id;
      }
    }

    for (let id = 1; id <= maxId; id++) {
      const w = byId[id];

      if (!w && id > 9)
        continue;

      const n = w ? w.windows.length : 0;

      out.push({
        key: String(id),
        label: "Workspace " + id,
        sub: n === 0 ? "vazio" : (n === 1 ? "1 janela" : n + " janelas"),
        current: wsCurrent !== null && wsCurrent.id === id
      });
    }

    out.push({
      key: "empty",
      label: "Novo workspace",
      sub: "primeiro vazio",
      current: false
    });

    let hasMagic = false;

    for (let j = 0; j < specials.length; j++) {
      const sp = specials[j];
      const n = sp.windows.length;

      if (sp.name === "special:magic")
        hasMagic = true;

      out.push({
        key: sp.name,
        label: "Especial: " + sp.rotulo.replace("★ ", ""),
        sub: n === 0 ? "vazio" : (n === 1 ? "1 janela" : n + " janelas"),
        current: wsCurrent !== null && wsCurrent.id === sp.id
      });
    }

    if (!hasMagic) {
      out.push({
        key: "special:magic",
        label: "Especial: magic",
        sub: "vazio",
        current: false
      });
    }

    return out;
  }

  // ---------------- textos ----------------

  readonly property string wsTitle: {
    if (wsStage === "windows")
      return wsCurrent ? "Workspace " + wsCurrent.rotulo : "Workspace";

    if (wsStage === "target")
      return "Mover para…";

    return "Workspaces";
  }

  readonly property string wsSubtitle: {
    if (wsLoading && wsItems.length === 0)
      return "Lendo o Hyprland…";

    if (wsError !== "")
      return "Erro";

    if (wsStage === "windows") {
      if (!winCurrent)
        return "";

      return (winSel + 1) + "/" + wsWindows.length
        + (markedCount > 0 ? " · " + markedCount + " marcada(s)" : "");
    }

    if (wsStage === "target") {
      const n = markedCount > 0 ? markedCount : 1;
      return n + (n === 1 ? " janela" : " janelas");
    }

    return wsItems.length + " workspaces"
      + (wsPageCount > 1 ? " · pág " + (wsPage + 1) + "/" + wsPageCount : "");
  }

  readonly property string wsFooter: {
    if (wsNote !== "")
      return wsNote;

    if (wsStage === "windows")
      return "Espaço marca · A todas · Enter move";

    if (wsStage === "target")
      return "1-9 vai ao nº · N novo · S especial · F junto";

    return "Enter abre · F5 atualiza";
  }

  readonly property string softLeftText: {
    if (wsStage === "windows")
      return "Marcar";

    if (wsStage === "target")
      return follow ? "Junto: sim" : "Junto: não";

    return "Atualizar";
  }

  readonly property string softCenterText: {
    if (wsStage === "grid")
      return wsCurrent ? "Abrir" : "";

    return "Mover";
  }

  readonly property string softRightText: "Voltar"

  // ---------------- leitura ----------------

  function wsEnter() {
    wsStage = "grid";
    wsNote = "";
    marked = ({});
    wsRefresh();
  }

  function wsRefresh() {
    if (listProc.running || moveBusy)
      return;

    wsLoading = true;
    wsGot = false;
    wsError = "";

    settleTimer.stop();

    listProc.command = ["python3", wsScript, "list"];
    listProc.running = true;
  }

  function wsOnList(text) {
    const lines = text.split("\n");

    for (const raw of lines) {
      const line = raw.trim();

      if (line.indexOf("ERROR ") === 0) {
        wsGot = true;
        wsLoading = false;
        wsError = line.slice(6);
        return;
      }

      if (line.indexOf("WS ") !== 0)
        continue;

      let data = null;

      try {
        data = JSON.parse(line.slice(3));
      } catch (e) {
        wsGot = true;
        wsLoading = false;
        wsError = "Resposta inesperada do script de workspaces.";
        return;
      }

      wsGot = true;
      wsLoading = false;
      wsError = "";

      wsApply(data);
      return;
    }
  }

  function wsApply(data) {
    const keepId = wsCurrent ? wsCurrent.id : null;
    const keepAddr = winCurrent ? winCurrent.addr : "";

    wsItems = data.workspaces || [];

    let idx = -1;

    for (let i = 0; i < wsItems.length; i++) {
      if (keepId !== null && wsItems[i].id === keepId) {
        idx = i;
        break;
      }
    }

    if (idx < 0) {
      for (let j = 0; j < wsItems.length; j++) {
        if (wsItems[j].ativo) {
          idx = j;
          break;
        }
      }
    }

    wsSel = Math.max(0, idx);

    // preserva a janela do cursor e descarta marcas de janelas que sumiram
    const alive = {};
    let wi = -1;

    for (let k = 0; k < wsWindows.length; k++) {
      alive[wsWindows[k].addr] = true;

      if (wsWindows[k].addr === keepAddr)
        wi = k;
    }

    const keptMarks = {};

    for (const a in marked) {
      if (alive[a])
        keptMarks[a] = true;
    }

    marked = keptMarks;

    winSel = Math.max(0, Math.min(wsWindows.length - 1, wi >= 0 ? wi : winSel));

    if (wsStage !== "grid" && wsWindows.length === 0)
      wsStage = "grid";
  }

  function wsOnExit() {
    if (!wsGot)
      settleTimer.restart();
  }

  function wsSettle() {
    if (wsGot)
      return;

    wsLoading = false;
    wsError = "O script terminou sem resposta. python3 e hyprctl estão no PATH?";
  }

  // ---------------- movimento ----------------

  function doMove() {
    if (moveBusy)
      return;

    const tgt = targetList[targetSel];

    if (!tgt)
      return;

    const addrs = [];

    for (let i = 0; i < wsWindows.length; i++) {
      if (marked[wsWindows[i].addr] === true)
        addrs.push(wsWindows[i].addr);
    }

    if (addrs.length === 0 && winCurrent)
      addrs.push(winCurrent.addr);

    if (addrs.length === 0) {
      wsNote = "Nenhuma janela para mover.";
      return;
    }

    moveBusy = true;
    wsNote = "Movendo…";

    moveProc.command = [
      "python3", wsScript, "move",
      "--to", tgt.key,
      "--windows", addrs.join(",")
    ].concat(follow ? ["--follow"] : []);

    moveProc.running = true;
  }

  function wsOnMove(text) {
    moveBusy = false;

    const lines = text.split("\n");

    for (const raw of lines) {
      const line = raw.trim();

      if (line.indexOf("MOVED ") === 0) {
        const p = line.slice(6).split(" ");

        wsNote = p[0] + (p[0] === "1" ? " janela movida" : " janelas movidas")
          + " → " + (p[1] || "") + (p.length > 2 ? " " + p.slice(2).join(" ") : "");

        marked = ({});
        wsStage = "grid";

        wsRefresh();
        return;
      }

      if (line.indexOf("ERROR ") === 0) {
        wsNote = line.slice(6);
        return;
      }
    }

    wsNote = "O script de mover terminou sem resposta.";
  }

  // ---------------- navegação ----------------

  function moveGrid(delta) {
    const n = wsItems.length;

    if (n === 0)
      return;

    wsSel = Math.max(0, Math.min(n - 1, wsSel + delta));
    wsNote = "";
  }

  function moveWin(delta) {
    const n = wsWindows.length;

    if (n === 0)
      return;

    winSel = Math.max(0, Math.min(n - 1, winSel + delta));
  }

  function moveTarget(delta) {
    const n = targetList.length;

    if (n === 0)
      return;

    targetSel = Math.max(0, Math.min(n - 1, targetSel + delta));
  }

  function openWindows() {
    if (!wsCurrent)
      return;

    if (wsWindows.length === 0) {
      wsNote = "Sem janelas neste workspace.";
      return;
    }

    wsNote = "";
    marked = ({});
    winSel = 0;
    wsStage = "windows";
  }

  function openTarget() {
    if (!winCurrent)
      return;

    let first = 0;

    for (let i = 0; i < targetList.length; i++) {
      if (!targetList[i].current) {
        first = i;
        break;
      }
    }

    targetSel = first;
    wsNote = "";
    wsStage = "target";
  }

  function toggleMark() {
    const w = winCurrent;

    if (!w)
      return;

    const m = Object.assign({}, marked);

    if (m[w.addr] === true)
      delete m[w.addr];
    else
      m[w.addr] = true;

    marked = m;
  }

  function markAll() {
    const all = markedCount === wsWindows.length;
    const m = {};

    if (!all) {
      for (let i = 0; i < wsWindows.length; i++)
        m[wsWindows[i].addr] = true;
    }

    marked = m;
  }

  function jumpTarget(key) {
    for (let i = 0; i < targetList.length; i++) {
      if (targetList[i].key === key) {
        targetSel = i;
        return;
      }
    }
  }

  function wsBack() {
    wsNote = "";

    if (wsStage === "target")
      wsStage = "windows";
    else if (wsStage === "windows")
      wsStage = "grid";
    else
      phone.view = "menu";
  }

  // ---------------- teclado ----------------

  function handleGridKey(e) {
    switch (e.key) {
    case Qt.Key_Left:     moveGrid(-1); return true;
    case Qt.Key_Right:    moveGrid(1);  return true;
    case Qt.Key_Up:       moveGrid(-2); return true;
    case Qt.Key_Down:     moveGrid(2);  return true;
    case Qt.Key_PageUp:   moveGrid(-4); return true;
    case Qt.Key_PageDown: moveGrid(4);  return true;

    case Qt.Key_Return:
    case Qt.Key_Enter:
      openWindows();
      return true;

    case Qt.Key_F5:
    case Qt.Key_R:
      wsRefresh();
      return true;

    default:
      return false;
    }
  }

  function handleWindowsKey(e) {
    switch (e.key) {
    case Qt.Key_Up:   moveWin(-1); return true;
    case Qt.Key_Down: moveWin(1);  return true;

    case Qt.Key_Left:
    case Qt.Key_Backspace:
      wsBack();
      return true;

    case Qt.Key_Space:
      toggleMark();
      return true;

    case Qt.Key_A:
      markAll();
      return true;

    case Qt.Key_Return:
    case Qt.Key_Enter:
    case Qt.Key_Right:
    case Qt.Key_M:
      openTarget();
      return true;

    case Qt.Key_F5:
    case Qt.Key_R:
      wsRefresh();
      return true;

    default:
      return false;
    }
  }

  function handleTargetKey(e) {
    if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) {
      jumpTarget(String(e.key - Qt.Key_0));
      return true;
    }

    switch (e.key) {
    case Qt.Key_Up:       moveTarget(-1); return true;
    case Qt.Key_Down:     moveTarget(1);  return true;
    case Qt.Key_PageUp:   moveTarget(-4); return true;
    case Qt.Key_PageDown: moveTarget(4);  return true;

    case Qt.Key_Left:
    case Qt.Key_Backspace:
      wsBack();
      return true;

    case Qt.Key_Return:
    case Qt.Key_Enter:
      doMove();
      return true;

    case Qt.Key_N:
      jumpTarget("empty");
      return true;

    case Qt.Key_S:
      jumpTarget("special:magic");
      return true;

    case Qt.Key_F:
      follow = !follow;
      return true;

    default:
      return false;
    }
  }

  function handleKey(event) {
    let used = false;

    if (event.key === Qt.Key_Escape) {
      wsBack();
      used = true;
    } else if (wsStage === "grid") {
      used = handleGridKey(event);
    } else if (wsStage === "windows") {
      used = handleWindowsKey(event);
    } else {
      used = handleTargetKey(event);
    }

    if (used)
      event.accepted = true;
  }

  // ---------------- softkeys ----------------

  function softLeft() {
    if (wsStage === "windows")
      toggleMark();
    else if (wsStage === "target")
      follow = !follow;
    else
      wsRefresh();
  }

  function softCenter() {
    if (wsStage === "grid")
      openWindows();
    else if (wsStage === "windows")
      openTarget();
    else
      doMove();
  }

  function softRight() {
    wsBack();
  }

  // ---------------- processos ----------------

  // mantém a grade em dia enquanto a tela está aberta
  Timer {
    interval: 5000
    repeat: true

    running: phone.panelOpen
      && phone.view === "workspaces"
      && phone.workspaces.wsStage === "grid"

    onTriggered: phone.workspaces.wsRefresh()
  }

  Timer {
    id: settleTimer

    interval: 400

    onTriggered: phone.workspaces.wsSettle()
  }

  Process {
    id: listProc

    stdout: StdioCollector {
      onStreamFinished: phone.workspaces.wsOnList(this.text)
    }

    onExited: (code, status) => phone.workspaces.wsOnExit()
  }

  Process {
    id: moveProc

    stdout: StdioCollector {
      onStreamFinished: phone.workspaces.wsOnMove(this.text)
    }
  }
}
