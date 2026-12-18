// core/AppMenu.qml — Grade de apps (drun), busca, paginação, apps escondidos, popup de opções
//
// Módulo de lógica (sem visual). Instanciado em shell.qml como "menu".
// Acesso de fora:  phone.menu.<membro>

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
  id: self

  required property var phone

  // ================================================================
  // MENU / DRUN
  // ================================================================

  property string query: ""

  property int selected: 0

  property bool optionsOpen: false

  property int optSel: 0

  onOptionsOpenChanged: {
    if (optionsOpen)
      optSel = 0;
  }

  readonly property var optLabels: [
    "Música",
    "Wallpaper",
    "Meus arquivos",
    "Foco",
    "Configurações",
    "SSH",
    "IA",
    "Próxima página",
    showAllApps ? "Esconder utilitários" : "Mostrar todos os apps",
    "Fechar celular"
  ]

  // ================================================================
  // BUSCA NA WEB — digite "<atalho> <termo>" e Enter:  google gatos
  // Motores em ~/.config/quickshell-phone/busca.json (opcional)
  // ================================================================

  property var webEngines: [
    { nome: "Google",  chaves: ["google", "g"],    url: "https://www.google.com/search?q=%s" },
    { nome: "YouTube", chaves: ["youtube", "yt"],  url: "https://www.youtube.com/results?search_query=%s" },
    { nome: "Bing",    chaves: ["bing", "b"],      url: "https://www.bing.com/search?q=%s" }
  ]

  // null quando a busca não começa com um atalho de motor
  readonly property var webSearch: {
    const m = query.match(/^(\S+)\s+([\s\S]*)$/);

    if (!m)
      return null;

    const key = m[1].toLowerCase();
    const term = m[2].trim();

    for (let i = 0; i < webEngines.length; i++) {
      const eng = webEngines[i];

      if (!eng || !eng.url || eng.url.indexOf("%s") < 0)
        continue;

      const keys = eng.chaves || [];

      for (let j = 0; j < keys.length; j++) {
        if (String(keys[j]).toLowerCase() !== key)
          continue;

        return {
          engine: eng.nome || String(keys[0]),
          term: term,
          ready: term !== "",
          url: eng.url.replace("%s", encodeURIComponent(term)),
          comando: Array.isArray(eng.comando) ? eng.comando : null
        };
      }
    }

    return null;
  }

  readonly property string webHint:
    webEngines
      .filter(function (e) { return e && e.chaves && e.chaves.length > 0; })
      .map(function (e) { return e.chaves.join("/"); })
      .join(" · ")

  function openWeb() {
    const ws = webSearch;

    if (!ws || !ws.ready)
      return;

    webProc.command = ws.comando
      ? ws.comando.map(function (a) { return String(a).split("%u").join(ws.url); })
      : ["xdg-open", ws.url];
    webProc.running = true;

    query = "";
    phone.panelOpen = false;
  }

  Process {
    id: webProc
  }

  FileView {
    path: Quickshell.env("HOME") + "/.config/quickshell-phone/busca.json"
    printErrors: false

    onLoaded: {
      try {
        const d = JSON.parse(text());
        const list = Array.isArray(d) ? d : d.motores;

        if (Array.isArray(list) && list.length > 0)
          self.webEngines = list;
      } catch (e) {
        console.log("[phone] busca.json inválido:", e);
      }
    }
  }

  // ================================================================
  // COLAR NA BUSCA — Ctrl+V ou Shift+Insert (usa wl-paste)
  // ================================================================

  function pasteClipboard() {
    if (pasteProc.running)
      return;

    pasteProc.running = true;
  }

  function pasteDone(text) {
    // uma linha só, sem caracteres de controle, tamanho limitado
    const t = String(text)
      .replace(/[\u0000-\u001f\u007f]+/g, " ")
      .replace(/\s+/g, " ")
      .trim()
      .slice(0, 200);

    if (t !== "")
      query += t;
  }

  Process {
    id: pasteProc

    command: ["wl-paste", "--no-newline", "--type", "text"]

    stdout: StdioCollector {
      onStreamFinished: self.pasteDone(this.text)
    }
  }

  // ================================================================
  // EASTER EGG — Faiz (Kamen Rider 555): digite 555 no Menu e aperte +
  // ================================================================

  // FAIZ ANIMATION 555 — BEGIN
  // Valores da sequência, em milissegundos.
  readonly property int faizStandbyMs: 4000
  readonly property int faizCompleteMs: 2500
  property string faizPhase: ""
  property int faizPulse: 0

  function startFaiz() {
    if (faizPhase !== "")
      return;
    optionsOpen = false;
    query = "";
    faizPhase = "standby";
    faizStandbyTimer.restart();
  }

  function faizSkip() {
    if (faizPhase === "standby")
      faizShowComplete();
  }

  function faizShowComplete() {
    if (faizPhase !== "standby")
      return;
    faizStandbyTimer.stop();
    faizPhase = "complete";
    playFaiz();
    faizCompleteTimer.restart();
  }

  function faizCancel() {
    faizStandbyTimer.stop();
    faizCompleteTimer.stop();
    query = "";
    faizPhase = "";
  }

  function faizFinish() {
    faizStandbyTimer.stop();
    faizCompleteTimer.stop();
    query = "";
    faizPhase = "";
  }

  Timer {
    id: faizStandbyTimer
    interval: self.faizStandbyMs
    repeat: false
    onTriggered: self.faizShowComplete()
  }

  Timer {
    id: faizCompleteTimer
    interval: self.faizCompleteMs
    repeat: false
    onTriggered: self.faizFinish()
  }
  // FAIZ ANIMATION 555 — END

  function playFaiz() {
    if (faizProc.running)
      return;

    faizProc.running = true;
  }

  Process {
    id: faizProc

    command: [
      "sh", "-c",
      "f=\"$1\"; [ -f \"$f\" ] || exit 1; "
        + "for p in pw-play paplay; do "
        + "command -v \"$p\" >/dev/null 2>&1 && exec \"$p\" \"$f\"; done; "
        + "command -v mpv >/dev/null 2>&1 && exec mpv --no-video --really-quiet \"$f\"; "
        + "command -v ffplay >/dev/null 2>&1 && exec ffplay -nodisp -autoexit -loglevel quiet \"$f\"; "
        + "exec aplay -q \"$f\"",
      "sh",
      Quickshell.env("HOME") + "/.config/hypr/scripts/mesaSom/faiz_end.wav"
    ]
  }

  readonly property string softLeftText: "Opções"
  readonly property string softCenterText:
    webSearch && webSearch.ready ? "Pesquisar" : "Selecionar"
  readonly property string softRightText: "Voltar"

  function handleKey(e) {
    if (faizPhase !== "") {
      if (e.key === Qt.Key_Escape) {
        faizCancel();
      } else if (faizPhase === "standby"
                 && (e.key === Qt.Key_Plus || e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) {
        faizSkip();
      }
      e.accepted = true;
      return;
    }

    if (optionsOpen) {
      handleOptKey(e);
      return;
    }

    if (((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_V)
        || ((e.modifiers & Qt.ShiftModifier) && e.key === Qt.Key_Insert)) {
      pasteClipboard();
      e.accepted = true;
      return;
    }

    switch (e.key) {
    case Qt.Key_Escape:
      if (query !== "")
        query = "";
      else
        phone.panelOpen = false;
      break;
    case Qt.Key_Left:  move(-1); break;
    case Qt.Key_Right: move(1); break;
    case Qt.Key_Up:    move(-4); break;
    case Qt.Key_Down:  move(4); break;
    case Qt.Key_Return:
    case Qt.Key_Enter:
      launchSelected();
      break;
    case Qt.Key_Backspace:
      query = query.slice(0, -1);
      break;
    default:
      if (e.text && e.text.length === 1 && e.text >= " ") {
        const prior = query;
        query += e.text;
        if (e.text === "5" && prior === "55" && query === "555") {
          startFaiz();
        } else if (e.text === "5" && (query === "5" || query === "55")) {
          faizPulse++;
        }
      } else
        return;
    }

    e.accepted = true;
  }

  function softLeft() {
    if (faizPhase !== "") return;
    optionsOpen = !optionsOpen;
  }

  function softCenter() {
    if (faizPhase === "standby") { faizSkip(); return; }
    if (faizPhase !== "") return;
    if (optionsOpen)
      optRun(optSel);
    else
      launchSelected();
  }

  function softRight() {
    if (faizPhase !== "") return;
    if (optionsOpen)
      optionsOpen = false;
    else if (query !== "")
      query = "";
    else
      phone.panelOpen = false;
  }

  function optRun(i) {
    optionsOpen = false;

    if (i === 0)
      phone.registry.open("music");
    else if (i === 1)
      phone.registry.open("wallpaper");
    else if (i === 2)
      phone.registry.open("files");
    else if (i === 3)
      phone.registry.open("focus");
    else if (i === 4)
      phone.registry.open("settings");
    else if (i === 5)
      phone.registry.open("ssh");
    else if (i === 6)
      phone.registry.open("ai");
    else if (i === 7)
      nextPage();
    else if (i === 8)
      showAllApps = !showAllApps;
    else
      phone.panelOpen = false;
  }

  // teclado dentro do menu Opções (setas, Enter, Esc)
  function handleOptKey(e) {
    const n = optLabels.length;

    switch (e.key) {
    case Qt.Key_Up:    optSel = (optSel + n - 1) % n; break;
    case Qt.Key_Down:  optSel = (optSel + 1) % n;     break;

    case Qt.Key_Return:
    case Qt.Key_Enter:
    case Qt.Key_Right:
      optRun(optSel);
      break;

    case Qt.Key_Escape:
    case Qt.Key_Left:
      optionsOpen = false;
      break;

    default:
      return;
    }

    e.accepted = true;
  }

  readonly property int perPage: 16

  readonly property int page: Math.floor(selected / perPage)

  readonly property int pageCount:
    Math.max(1, Math.ceil(menuItems.length / perPage))

  // ---------------- apps escondidos do menu ----------------
  //
  // Cada item é uma regex (sem diferenciar maiúsculas).
  //   hideNames: testa o nome que aparece no menu (já traduzido)
  //   hideIds:   testa o id do .desktop (não muda com o idioma)
  //
  // Pra ver o que está escondido e o id de cada app:
  //   qs -c phone ipc call phone apps
  // Pra rever tudo no próprio celular: Opções > Mostrar todos os apps

  property bool showAllApps: false

  readonly property var hideNames: [
    // calculadoras do sistema (o celular tem a própria)
    "^(calculadora|calculator)$",

    // módulos soltos das configurações do KDE/Plasma
    "^(access prompt|account authentication|animations|application style|autostart|colors|connection preferences|customize look and feel|day-night cycle|default applications|desktop effects|desktop shell scripting console|file associations|file search|file type editor|font management|fonts|global theme|icons|keyboard layout|night light|night time service|notifications|online accounts|plasma style|pointers|proxy|region & language|screen locking|system sounds|task switcher|terminal preferences|user feedback|user folders update|users|virtual desktops|web search keywords|window behavior|window decorations|window rules)$",
    "^(breeze|darkly)",

    // helpers e diálogos do KDE
    "^(kded|kdialog|kio|ktelnetservice|kfontinst|kfontview|kcolorschemeeditor|knewstuff|klipper)",
    "^kde wallet",
    "^kwin",
    "^plasma",

    // demos e ferramentas de GTK / GNOME / MATE / X11
    "^(about mate|mate color selection|gtk[+] demo|gtk settings|granite|icon browser|widget factory|hardware locality|geoclue|where am i|pinentry|secret prompter|policykit|zenity|yad|xdvi|xgps|legacy x11|xwayland)",

    // ferramentas de desenvolvimento do Qt
    "^qt( |[0-9])",

    // Wine / Proton (dependências)
    "protontricks",
    "winetricks",
    "^wine ",
    "^(a wine application|rundll32|winhlp32|wscript)",

    // Java
    "^openjdk",

    // utilitários e atalhos auxiliares
    "^rofi",
    "^flatpak (install|remove|update)",
    "url (handler|launcher)",
    "^(networkmanager applet|bluetooth adapters|shelly notifications|virtual keyboard|cmake|quickshell)$"
  ]

  readonly property var hideIds: [
    "^kcm",
    "^(kded|kio|kwin|kdialog|klipper|kfontinst|kfontview|kcolorschemeeditor|knewstuff|ktelnetservice)",
    "^org[.]kde[.](kwalletd|kded|kio|kdialog|klipper|kfontview|kfontinst|kcolorschemeeditor|knewstuff|ktelnetservice|plasma|kwin)",
    "^(protontricks|winetricks|wine|rofi|blueman-adapters|nm-applet|designer|assistant|linguist|qdbusviewer|qv4l2|qvidcap|xdvi|lstopo|xgps|cmake-gui|pinentry|zenity|yad)",
    "openjdk|jconsole|jshell",
    "^(gtk3|gtk4)-(demo|icon-browser|widget-factory)",
    "^org[.]gtk[.](gtk[34]demo|iconbrowser[34]|widgetfactory[34]|demo)"
  ]

  readonly property var hideNameRe: hideNames.map(function (p) {
    return new RegExp(p, "i");
  })

  readonly property var hideIdRe: hideIds.map(function (p) {
    return new RegExp(p, "i");
  })

  function isHiddenApp(e, ignoreToggle) {
    if (showAllApps && !ignoreToggle)
      return false;

    const name = e.name || "";
    const id = e.id || "";

    for (let i = 0; i < hideNameRe.length; i++) {
      if (hideNameRe[i].test(name))
        return true;
    }

    for (let j = 0; j < hideIdRe.length; j++) {
      if (hideIdRe[j].test(id))
        return true;
    }

    return false;
  }

  readonly property var allEntries: {
    const out = [];
    const list = DesktopEntries.applications.values;

    for (let i = 0; i < list.length; i++) {
      if (!list[i].noDisplay && !isHiddenApp(list[i], false))
        out.push(list[i]);
    }

    out.sort(function (a, b) {
      return a.name.localeCompare(b.name);
    });

    return out;
  }

  // Apps do celular (Música, Calculadora, Agendar…) e apps reais (.desktop) ficam
  // na mesma lista, em ordem alfabética pelo nome.
  readonly property var menuItems: {
    const q = query.toLowerCase();
    const items = [];
    const internalApps = phone.registry.apps;

    for (let i = 0; i < internalApps.length; i++) {
      const app = internalApps[i];
      if (!app.showInMenu)
        continue;

      let matches = q === "" || app.name.toLowerCase().indexOf(q) >= 0;
      for (let j = 0; !matches && j < app.keywords.length; j++)
        matches = app.keywords[j].toLowerCase().indexOf(q) >= 0;

      if (matches)
        items.push(app);
    }

    const real = [];
    for (let i = 0; i < allEntries.length; i++) {
      const entry = allEntries[i];
      if (q !== "") {
        const hay = (
          entry.name + " " +
          (entry.genericName || "") + " " +
          (entry.keywords ? entry.keywords.join(" ") : "")
        ).toLowerCase();

        if (hay.indexOf(q) < 0)
          continue;
      }

      real.push({ name: entry.name, icon: entry.icon, desktopEntry: entry });
    }

    const all = real.concat(items);
    all.sort(function (a, b) {
      return a.name.localeCompare(b.name);
    });

    return all;
  }

  readonly property string selectedName:
    menuItems.length > 0 && menuItems[selected]
      ? menuItems[selected].name
      : ""

  onMenuItemsChanged: {
    selected = Math.max(0, Math.min(selected, menuItems.length - 1));
  }

  onQueryChanged: selected = 0

  function move(delta) {
    const n = menuItems.length;

    if (n === 0)
      return;

    selected = Math.max(0, Math.min(n - 1, selected + delta));
  }

  function nextPage() {
    const n = menuItems.length;

    if (n === 0)
      return;

    const target = (page + 1) * perPage;
    selected = target >= n ? 0 : target;
  }

  function launch(item) {
    if (!item)
      return;

    if (item.appId) {
      phone.registry.open(item.appId);
      return;
    }

    if (item.desktopEntry)
      item.desktopEntry.execute();

    phone.panelOpen = false;
  }

  function launchSelected() {
    if (webSearch) {
      openWeb();
      return;
    }

    launch(menuItems[selected]);
  }

  function resolveIcon(icon) {
    if (!icon || icon === "")
      return "";

    if (icon.startsWith("file://") || icon.startsWith("image://"))
      return icon;

    if (icon.startsWith("/"))
      return "file://" + icon;

    return Quickshell.iconPath(icon, "application-x-executable");
  }
}
