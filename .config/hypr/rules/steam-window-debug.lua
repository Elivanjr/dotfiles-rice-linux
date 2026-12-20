-- Diagnostico temporario de janelas para a automacao Steam.
-- Nao move, minimiza, fecha ou altera janelas.
-- Ative temporariamente com:
--   require("rules.steam-window-debug")
-- Remova/comente o require depois de coletar os logs.
local function value_or_dash(value)
	if value == nil or value == "" then
		return "-"
	end
	return tostring(value)
end

local function describe(window)
	if window == nil then
		return "window=nil"
	end

	local workspace = window.workspace
	local workspace_id = "-"
	if workspace ~= nil then
		workspace_id = value_or_dash(workspace.id or workspace.name)
	end

	return table.concat({
		"class=" .. value_or_dash(window.class),
		"title=" .. value_or_dash(window.title),
		"content_type=" .. value_or_dash(window.content_type),
		"workspace=" .. workspace_id,
	}, " | ")
end

local function log_event(event_name, window)
	print("[steam-window-debug] " .. event_name .. " | " .. describe(window))
end

-- Abertura e encerramento: eventos principais para acompanhar o ciclo de vida.
hl.on("window.open", function(window)
	log_event("OPEN", window)
end)

hl.on("window.close", function(window)
	log_event("CLOSE", window)
end)

hl.on("window.destroy", function(window)
	log_event("DESTROY", window)
end)

-- Mudancas de foco ajudam a identificar qual janela representa o jogo.
hl.on("window.active", function(window)
	log_event("ACTIVE", window)
end)

-- Steam/jogos podem alterar classe ou titulo depois da criacao inicial.
hl.on("window.class", function(window)
	log_event("CLASS", window)
end)

hl.on("window.title", function(window)
	log_event("TITLE", window)
end)

print("[steam-window-debug] carregado; somente observacao, nenhuma janela sera alterada")
