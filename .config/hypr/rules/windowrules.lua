-- Regras de janelas organizadas por grupos.

local function exact(value)
	return "^(" .. value .. ")$"
end

local floating = {
	{ class = "eden", center = true, opacity = 1 },
	{ class = "blueman-manager", center = true, size = "800 600", opacity = 1 },
	{ class = "blueman-sendto", center = true, size = "800 600", opacity = 1 },
	{ class = "hyprland-share-picker", center = true, size = "800 600", opacity = 1 },
	{ class = "org.kde.ark", center = true, size = "800 600", opacity = 1 },
	{ class = "xdg-desktop-portal-gtk", center = true, size = "800 600", opacity = 1 },
	{ class = "nm-connection-editor", center = true, size = "800 600" },
	{ class = "mpv", center = true, size = "1024 576" },
	{ class = "vlc", center = true, size = "1024 576", max_size = "1024 576" },
	{ class = "re.fossplant.songrec", center = true, size = "1050 600" },
	{ class = "waypaper", center = true },
	{ class = "org.pulseaudio.pavucontrol" },
	{ class = "nwg-look" },
	{ class = "com.interversehq.qView", center = true, size = "1080 620" },
	{ class = "file-png" },
	{ class = "file-jpeg" },
	{ class = "dolphin-emu" },
	{ class = "org.kde.gwenview", center = true, opacity = 1 },
	{ class = "Xdg-desktop-portal-gtk", center = true, opacity = 1 },
	{ class = "org.gnome.Terminal", center = true },
	{ class = "steam_app_0", center = true },
	{ class = "explorer.exe", center = true },
}

for _, rule in ipairs(floating) do
	local class = rule.class
	rule.class = nil
	rule.match = { class = exact(class) }
	rule.float = true
	hl.window_rule(rule)
end

-- Dialogos, portais e janelas auxiliares devem flutuar sobre a janela principal.
-- As janelas principais dos aplicativos continuam em tiling por padrao.
local function centered_float(match, size)
	hl.window_rule({
		match = match,
		float = true,
		center = true,
		size = size or "900 650",
	})
end

-- Portais e seletores de arquivo.
centered_float({ class = "^(xdg-desktop-portal-gtk|Xdg-desktop-portal-gtk)$" }, "900 650")
centered_float({ class = "^(xdg-desktop-portal-kde|org\\.kde\\.xdg-desktop-portal-kde)$" }, "900 650")
centered_float({
	title = "(?i)(Open File|Save File|Salvar arquivo|Abrir arquivo|Salvar como|Selecionar arquivo)",
}, "900 650")

-- Steam: a janela principal (class steam, title Steam) permanece em tiling.
-- O Steam pode manter a mesma class e mudar o titulo depois que a janela abre.
-- Por isso usamos initial_class/initial_title e excluimos somente a principal.
centered_float({
	initial_class = "^(steam)$",
	initial_title = "(?i)^(?!Steam$).*$",
}, "900 650")

-- Steam atual em português: a janela de configurações aparece como
-- "Steam — Configurações".
centered_float({
	class = "^(steam)$",
	title = "(?i)^(Steam.*(Configurações|Settings|Preferences|Properties|Propriedades)|Lista de amigos|Friends|Amigos e conversas)$",
}, "900 650")

-- A Steam altera o título depois de criar a janela. float é um efeito estático,
-- então tratamos esses títulos no evento window.title e aplicamos à janela exata.
local steam_tiling_titles = {
	"Servidores",
	"Gravações e capturas de tela",
	"GRAVAÇÕES E CAPTURAS DE TELA",
	"Jogadores",
	"Adicionar um jogo não Steam",
	"Relatório do sistema",
	"Informações do sistema",
	"Ambiente de execução do Steam — Informações do sistema",
}

local steam_float_titles = {
	"Ofertas especiais",
}

local function steam_title_action(window)
	if window == nil or window.class ~= "steam" or window.title == nil then
		return
	end

	local title = window.title
	local should_tile = false
	for _, target in ipairs(steam_tiling_titles) do
		if title == target or title == string.upper(target) then
			should_tile = true
			break
		end
	end

	if should_tile then
		hl.dispatch(hl.dsp.window.float({ action = "unset", window = window }))
		return
	end

	for _, target in ipairs(steam_float_titles) do
		if title == target or title == string.upper(target) then
			hl.dispatch(hl.dsp.window.float({ action = "set", window = window }))
			hl.dispatch(hl.dsp.window.resize({ x = 900, y = 650, window = window }))
			hl.dispatch(hl.dsp.window.center({ window = window }))
			return
		end
	end
end

hl.on("window.open", steam_title_action)
hl.on("window.title", steam_title_action)

-- Brave Origin reaproveita a janela ao navegar para telas de login; o título
-- muda depois da abertura, então ativamos o floating pelo evento de título.
local function brave_login_title_action(window)
	if window == nil or window.class ~= "brave-origin" or window.title == nil then
		return
	end

	local title = window.title
	local is_login = title:match("Fazer login nas Contas do Google")
		or title:match("Inicie sessão na Conta Apple")
		or title:match("Facebook")

	if is_login then
		hl.dispatch(hl.dsp.window.float({ action = "set", window = window }))
		hl.dispatch(hl.dsp.window.resize({ x = 800, y = 600, window = window }))
		hl.dispatch(hl.dsp.window.center({ window = window }))
	end
end

hl.on("window.open", brave_login_title_action)
hl.on("window.title", brave_login_title_action)

-- Navegadores: janela principal em tiling; popups, PiP e ferramentas auxiliares flutuam.
centered_float({
	class = "(?i)^(google-chrome|chromium|brave.*|firefox|zen|librewolf|vivaldi|microsoft-edge)$",
	title = "(?i)(Picture.in.Picture|Picture-in-Picture|Task Manager|Gerenciador de tarefas|Extension|Extensão|DevTools|Developer Tools|Popup|Pop-up)",
}, "900 650")

-- Aplicativos presentes na configuração: diálogos auxiliares sem alterar a janela principal.
centered_float({
	class = "^(discord|codium)$",
	title = "(?i)(Settings|Configurações|Preferences|Preferências|Open File|Save File|Salvar|Abrir)",
}, "900 650")

hl.window_rule({ match = { class = exact("pavucontrol") }, center = true, size = "800 600" })
hl.window_rule({ match = { class = exact("discord") }, center = true })

local workspaces = {
	{ "codium", 1 },
	{ "brave-browser", 2 },
	{ "brave-origin", 2 },
	{ "discord", 5 },
	{ "brave-cadlkienfkclaiaibeoongdcgmdikeeg-Default", 3 },
	{ "brave-fmpnliohjhemenmnlpbfagaolkdacoja-Default", 3 },
	{ "org.gnome.Nautilus", 8 },
	{ "gimp", 12 },
	{ "Spotify", 4 },
	{ "brave-agimnkijcaahngcdmfeangaknmldooml-Default", 6 },
	{ "brave-lodlkdfmihgonocnmddehnfgiljnadcf-Default", 7 },
	{ "brave-akpamiohjfcnimfljfndmaldlcfphjmp-Default", 2 },
	{ "brave-hnpfjngllnobngcgfapefoaidbinmjnm-Default", 10 },
	{ "steam", 9 },
	{ "steam_app_0", 10 },
	{ "com.heroicgameslauncher.hgl", 9 },
	{ "kopuz", 4 },
	{ "ai.storyteller.photocraft", 12 },
	{ "ai.storyteller.filmcraft", 11 },
	{ "ai.storyteller.artcraft-launcher", 12 },
}

for _, entry in ipairs(workspaces) do
	hl.window_rule({ match = { class = exact(entry[1]) }, workspace = entry[2] })
end

hl.window_rule({ match = { title = "^(VSCodium)$" }, workspace = 1 })

local opacity = {
	{ class = "discord", value = 1 },
	{ class = "codium", value = 0.99 },
	{ class = "Spotify", value = 0.87 },
	{ class = "org.kde.dolphin", value = 1 },
	{ class = "brave-lodlkdfmihgonocnmddehnfgiljnadcf-Default", value = 1 },
}

for _, rule in ipairs(opacity) do
	hl.window_rule({ match = { class = exact(rule.class) }, opacity = rule.value })
end

hl.window_rule({ match = { class = exact("Xdg-desktop-portal-gtk") }, border_size = 0 })
hl.window_rule({ match = { title = "Selecionar arquivo|Salvar como|Abrir arquivo" }, border_size = 0 })
