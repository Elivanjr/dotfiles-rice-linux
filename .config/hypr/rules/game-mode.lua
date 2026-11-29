-- Modo jogo: reduz a decoração e mantém o compositor acordado para jogos.

local active = false

local function is_game(window)
	if window == nil then
		return false
	end

	if window.content_type == "game" then
		return true
	end

	return window.class ~= nil and window.class:match("^(steam_app_|com.heroicgameslauncher|gamescope)") ~= nil
end

local function set_game_mode(enabled)
	if active == enabled then
		return
	end

	active = enabled

	if enabled then
		hl.config({ ["general.gaps_in"] = 0, ["general.gaps_out"] = 0, ["decoration.rounding"] = 0 })
	else
		hl.config({ ["general.gaps_in"] = 5, ["general.gaps_out"] = 10, ["decoration.rounding"] = 10 })
	end
end

hl.window_rule({
	name = "biscoito-game-performance",
	match = { content = "game" },
	immediate = true,
	idle_inhibit = "always",
	border_size = 0,
	rounding = 0,
	opacity = 1,
})

hl.on("window.active", function(window)
	set_game_mode(is_game(window))
end)

hl.on("window.close", function(window)
	if is_game(window) then
		set_game_mode(false)
	end
end)
