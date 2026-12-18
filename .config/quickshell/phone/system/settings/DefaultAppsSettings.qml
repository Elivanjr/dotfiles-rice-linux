// system/settings/DefaultAppsSettings.qml — estado e ações de Apps Padrão

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
  id: self

  required property var settings
  required property var phone

  property var groups: []
  property bool loading: false
  property string error: ""
  property string selectedGroupId: ""
  property string selectedMime: ""

  readonly property string helperPath:
    decodeURIComponent(String(Qt.resolvedUrl("helper/default-apps-helper.py")).replace("file://", ""))

  readonly property var selectedGroup: {
    for (const group of groups) {
      if (group.id === selectedGroupId)
        return group;
    }
    return null;
  }

  readonly property var selectedFormat: {
    if (!selectedGroup)
      return null;
    for (const format of selectedGroup.mimes) {
      if (format.mime === selectedMime)
        return format;
    }
    return null;
  }

  readonly property string title:
    settings.setPage === "defaultapps-apps" && selectedFormat
      ? selectedFormat.mime
      : (settings.setPage === "defaultapps-mimes" && selectedGroup
          ? selectedGroup.title : "Apps Padrão")

  readonly property string hint: loading ? "Lendo aplicativos instalados…"
    : error !== "" ? error
    : settings.setPage === "defaultapps-apps" && selectedFormat
      ? "Escolha o aplicativo para " + selectedFormat.mime
    : settings.setPage === "defaultapps-mimes" && selectedGroup
      ? "Escolha um formato para ver os aplicativos compatíveis"
    : "Aplicativo padrão por formato de arquivo"

  readonly property var rows: {
    const result = [];
    if (loading)
      return [{ k: "info", t: "Carregando aplicativos…", d: "", kind: "info" }];
    if (error !== "")
      return [{ k: "info", t: "Não foi possível ler os aplicativos", d: error, kind: "info" }];

    if (settings.setPage === "defaultapps") {
      for (const group of groups) {
        const defaults = [];
        for (const format of group.mimes) {
          if (!format.default)
            continue;
          const app = format.apps.find(candidate => candidate.id === format.default);
          const name = app ? app.name : format.default.replace(/\.desktop$/, "");
          if (defaults.indexOf(name) < 0)
            defaults.push(name);
        }
        result.push({
          k: "defaults:group:" + group.id,
          t: group.title,
          d: group.extensions.split(" ").slice(0, 6).join(" ") + " …",
          side: defaults.length === 0 ? "Sem padrão"
            : defaults.length === 1 ? defaults[0] : "Vários",
          kind: "nav"
        });
      }
    } else if (settings.setPage === "defaultapps-mimes" && selectedGroup) {
      for (const format of selectedGroup.mimes) {
        const app = format.apps.find(candidate => candidate.id === format.default);
        const defaultName = format.default
          ? (app ? app.name : format.default.replace(/\.desktop$/, ""))
          : "Sem padrão definido";
        result.push({
          k: "defaults:mime:" + format.mime,
          t: format.mime,
          d: defaultName,
          kind: "nav"
        });
      }
    } else if (settings.setPage === "defaultapps-apps" && selectedFormat) {
      if (selectedFormat.default && !selectedFormat.apps.some(app => app.id === selectedFormat.default)) {
        result.push({
          k: "info", t: selectedFormat.default.replace(/\.desktop$/, ""),
          d: "Padrão atual · não encontrado na lista de aplicativos instalados", kind: "info"
        });
      }
      for (const app of selectedFormat.apps) {
        result.push({
          k: "defaults:set:" + app.id,
          t: app.name,
          d: app.origin + (app.package ? " · " + app.package : "")
            + (app.id === selectedFormat.default ? " · Padrão atual" : ""),
          kind: "radio",
          on: app.id === selectedFormat.default
        });
      }
      if (selectedFormat.apps.length === 0)
        result.push({ k: "info", t: "Nenhum aplicativo compatível", d: "Os .desktop instalados não declaram este MIME type.", kind: "info" });
    }
    return result;
  }

  function refresh() {
    if (listProc.running)
      return;
    loading = true;
    error = "";
    settings.setStatus = "";
    listProc.command = ["python3", helperPath, "list"];
    listProc.running = true;
  }

  function acceptList(text) {
    try {
      const data = JSON.parse(text);
      groups = data.groups || [];
      error = data.error || "";
    } catch (e) {
      error = "Resposta inválida do helper Python.";
    }
    loading = false;
    settings.setSel = 0;
  }

  function activate(row) {
    if (!row || row.kind === "info")
      return;
    if (row.k.indexOf("defaults:group:") === 0) {
      selectedGroupId = row.k.slice("defaults:group:".length);
      settings.setPage = "defaultapps-mimes";
      settings.setSel = 0;
    } else if (row.k.indexOf("defaults:mime:") === 0) {
      selectedMime = row.k.slice("defaults:mime:".length);
      settings.setPage = "defaultapps-apps";
      settings.setSel = 0;
    } else if (row.k.indexOf("defaults:set:") === 0) {
      setDefault(row.k.slice("defaults:set:".length));
    }
  }

  function back() {
    if (settings.setPage === "defaultapps-apps") {
      settings.setPage = "defaultapps-mimes";
      settings.setSel = 0;
    } else if (settings.setPage === "defaultapps-mimes") {
      settings.setPage = "defaultapps";
      settings.setSel = 0;
    } else if (settings.setPage === "defaultapps") {
      settings.setPage = "home";
      settings.setSel = 0;
    }
  }

  function setDefault(desktopId) {
    if (!selectedFormat || setProc.running)
      return;
    loading = true;
    error = "";
    setProc.command = ["python3", helperPath, "set", selectedFormat.mime, desktopId];
    setProc.running = true;
  }

  Process {
    id: listProc
    stdout: StdioCollector {
      onStreamFinished: self.acceptList(this.text)
    }
    onExited: (code, status) => {
      if (code !== 0 && self.error === "") {
        self.loading = false;
        self.error = "O helper não conseguiu consultar os aplicativos. Confira Python 3, pacman e xdg-utils.";
      }
    }
  }

  Process {
    id: setProc
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const result = JSON.parse(this.text);
          if (!result.ok)
            self.error = result.error || "Não foi possível salvar a associação.";
          else {
            self.settings.setStatus = "Padrão alterado para " + result.default;
            self.settings.setStatusClear.restart();
          }
        } catch (e) {
          self.error = "Resposta inválida ao alterar o padrão.";
        }
      }
    }
    onExited: (code, status) => {
      self.loading = false;
      if (code === 0)
        self.refresh();
      else if (self.error === "")
        self.error = "Não foi possível alterar o aplicativo padrão.";
    }
  }
}
