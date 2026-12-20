// Colors.qml — paleta gerada pelo matugen (Material You a partir do wallpaper)
//
// Baseado no template oficial de Quickshell do InioX/matugen-themes:
// https://github.com/InioX/matugen-themes (seção "Quickshell")
//
// Como funciona:
//   1. O matugen roda (manual ou num post_hook do seu trocador de wallpaper)
//      e escreve ~/.local/state/quickshell/generated/colors.json
//   2. Esse singleton observa esse arquivo (FileView + watchChanges) e
//      recarrega sozinho sempre que ele muda — sem precisar reiniciar o
//      quickshell.
//   3. Se o arquivo ainda não existir (matugen nunca rodou), os valores
//      default abaixo são usados, então a barra não quebra visualmente.
//
// Uso no shell.qml: Colors.md3.primary, Colors.md3.on_surface, etc.
// (string com hex — atribui direto numa property do tipo "color", que
// converte sozinha)
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
	property alias md3: jsonAdapter.md3

	FileView {
		path: Quickshell.env("HOME") + "/.local/state/quickshell/generated/colors.json"
		watchChanges: true
		onFileChanged: reload()

		JsonAdapter {
			id: jsonAdapter
			readonly property Md3 md3: Md3 {}
		}
	}

	// Papéis semânticos do Material 3. `source_color` é a cor-semente do
	// wallpaper e não deve ser usada como texto em temas claros.
	component Md3: JsonObject {
		property string surface: "#12141a"
		property string surface_container: "#1c1e26"
		property string on_surface: "#f2f0ea"
		property string on_surface_variant: "#c5c6c9"
		property string source_color: "#f2f0ea"
		property string outline: "#9aa08f"
		property string primary: "#8fbf6b"
		property string secondary: "#8f9a86"
		property string surface_container_high: "#262932"
		property string surface_container_highest: "#31343d"
		property string on_primary: "#1a3a0a"
		property string on_secondary: "#182017"
		property string outline_variant: "#44483f"
		property string error: "#ffb4ab"
		property string on_error: "#3b0907"
	}
}
