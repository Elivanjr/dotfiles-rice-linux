-- Wallpapers por workspace com paletas pré-geradas.
-- A troca normal não executa Matugen: apenas ativa um JSON em cache.

local home = os.getenv("HOME")
local wallpaper_dir = home .. "/Imagens/hyprlandWallpapers/"
local cache_root = home .. "/.cache/hypr/workspace-themes/"
local generated_colors = home .. "/.local/state/quickshell/generated/colors.json"
local mode_file = home .. "/.local/state/quickshell/theme-mode"
local vscode_cache_dir = home .. "/.cache/matugen"
local kitty_colors = home .. "/.config/kitty/colors.conf"

local wallpapers = {
	[1] = "aestheric2.jpg",
	[2] = "cerydra1.jpg",
	[3] = "kita.png",
	[4] = "toki.png",
	[5] = "cute.jpg",
	[6] = "shana.jpg",
	[7] = "goth.jpg",
	[8] = "aestheric.jpeg",
	[9] = "cerydra2.jpg",
	[10] = "sparxie.jpg",
	[11] = "ellen.jpg",
	[12] = "kita.png",
}

local last_workspace

local function shell_quote(value)
	return "'" .. value:gsub("'", "'\\''") .. "'"
end

local function current_mode()
	local file = io.open(mode_file, "r")
	if file == nil then
		return "dark"
	end

	local mode = file:read("*l") or "dark"
	file:close()
	return mode == "light" and "light" or "dark"
end

local function apply_cached_borders(cache_path)
	local ok, colors = pcall(dofile, cache_path)
	if not ok or type(colors) ~= "table" then
		return
	end

	hl.config({
		general = {
			col = {
				active_border = colors.active_border,
				inactive_border = colors.inactive_border,
			},
		},
	})
end

local function is_vscode_window(window)
	return window ~= nil and window.class == "codium"
end

local function vscode_is_open()
	for _, window in ipairs(hl.get_windows()) do
		if is_vscode_window(window) then
			return true
		end
	end

	return false
end

local function vscode_sync_command(workspace)
	if workspace == nil or workspace.id == nil then
		return nil
	end

	local cache_dir = cache_root .. current_mode() .. "/"
	local vscode_raw_cache = cache_dir .. workspace.id .. ".vscode-colors"
	local vscode_json_cache = cache_dir .. workspace.id .. ".vscode-colors.json"
	local vscode_dir_q = shell_quote(vscode_cache_dir)

	return " && cp "
		.. shell_quote(vscode_raw_cache)
		.. " "
		.. vscode_dir_q
		.. "/vscode-colors.tmp"
		.. " && mv "
		.. vscode_dir_q
		.. "/vscode-colors.tmp "
		.. vscode_dir_q
		.. "/vscode-colors"
		.. " && cp "
		.. shell_quote(vscode_json_cache)
		.. " "
		.. vscode_dir_q
		.. "/vscode-colors.json.tmp"
		.. " && mv "
		.. vscode_dir_q
		.. "/vscode-colors.json.tmp "
		.. vscode_dir_q
		.. "/vscode-colors.json"
end

local function sync_vscode(workspace)
	local command = vscode_sync_command(workspace)
	if command ~= nil then
		hl.exec_cmd("mkdir -p " .. shell_quote(vscode_cache_dir) .. command)
	end
end

local function apply_workspace_theme(workspace)
	if workspace == nil or workspace.special or workspace.id == nil then
		return
	end

	local filename = wallpapers[workspace.id]
	if filename == nil or workspace.id == last_workspace then
		return
	end

	last_workspace = workspace.id
	local wallpaper = wallpaper_dir .. filename
	local cache_path = cache_root .. current_mode() .. "/" .. workspace.id .. ".lua"
	local kitty_cache_path = cache_root .. current_mode() .. "/" .. workspace.id .. ".kitty.conf"
	local wallpaper_q = shell_quote(wallpaper)
	local cache_q = shell_quote(cache_root)
	local generated_q = shell_quote(generated_colors)
	local mode_q = shell_quote(mode_file)
	local kitty_q = shell_quote(kitty_colors)

	apply_cached_borders(cache_path)

	-- O wallpaper muda imediatamente. O JSON pronto é copiado de forma
	-- atômica, para o QuickShell nunca observar um arquivo incompleto.
	local command =
		"awww img --transition-type fade --transition-duration 0.45 --resize crop "
			.. wallpaper_q
			.. " && mode=$(cat "
			.. mode_q
			.. " 2>/dev/null || echo dark)"
			.. " && cache="
			.. cache_q
			.. "/$mode/"
			.. workspace.id
			.. ".json"
			.. " && [ -f \"$cache\" ]"
			.. " && mkdir -p "
			.. shell_quote(home .. "/.local/state/quickshell/generated")
			.. " && cp \"$cache\" "
			.. generated_q
			.. ".tmp"
			.. " && mv "
			.. generated_q
			.. ".tmp "
			.. generated_q
			.. " && mkdir -p "
			.. shell_quote(home .. "/.config/kitty")
			.. " && cp "
			.. shell_quote(kitty_cache_path)
			.. " "
			.. kitty_q
			.. ".tmp"
			.. " && mv "
			.. kitty_q
			.. ".tmp "
			.. kitty_q
			.. " && (pkill -SIGUSR1 -x kitty >/dev/null 2>&1 || true)"

	if vscode_is_open() then
		command = command .. vscode_sync_command(workspace)
	end

	hl.exec_cmd(command)
end

hl.on("workspace.active", apply_workspace_theme)
hl.on("window.open", function(window)
	if is_vscode_window(window) then
		sync_vscode(window.workspace or hl.get_active_workspace())
	end
end)
apply_workspace_theme(hl.get_active_workspace())
