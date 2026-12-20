-- =========================================================
--____  _               _ _
-- |  _ \(_)             (_) |
-- | |_) |_| ___  ___ ___  _| |_ ___
-- |  _  | |/ __|/ __/ _ \| | __/ _ \
-- | |_) | |\__ \ (__ (_) | | |_ (_) |
-- |____/|_|____/\___\___/|_|\__\___/
-- Hyprland config - Lua Version
--
-- CENTRAL --

-- VARIAVEIS --
local variables = require("core.variables")

-- DECORATION
require("core.decoration")

-- INPUT --
require("core.input")

-- AUTOSTART --
require("core.autostart")

-- ATALHOS --
require("input.bindings")

-- WINDOW RULES --
require("rules.windowrules")

-- FALLBACK DE WORKSPACE
require("workspaces.workspace")

-- MODO JOGO
require("rules.game-mode")

-- TAGS DINAMICAS
require("rules.window-tags")

-- DIALOGOS INTELIGENTES
if variables.smart_dialogs then
	require("rules.smart-dialogs")
end

-- ANIMATIONS --
require("core.animations")

-- GESTOS --
require("input.gestures")

-- WALLPAPERS E PALETAS EM CACHE
if variables.dynamic_workspace_themes then
	require("workspaces.workspace-themes")
end

-- Teste
require("rules.steam-window-debug")
