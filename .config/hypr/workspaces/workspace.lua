-- Fallback de workspace em Lua.
-- Quando o workspace atual fica vazio, escolhe o workspace ocupado mais proximo.

local function is_regular_workspace(ws)
	return ws ~= nil and ws.id ~= nil and ws.id > 0
end

local function workspace_has_windows(ws)
	if not is_regular_workspace(ws) then
		return false
	end

	local windows = hl.get_workspace_windows(ws)
	return windows ~= nil and #windows > 0
end

local function find_destination(current_id)
	local previous
	local next_workspace

	for _, ws in ipairs(hl.get_workspaces()) do
		if is_regular_workspace(ws) and workspace_has_windows(ws) then
			if ws.id < current_id and (previous == nil or ws.id > previous.id) then
				previous = ws
			elseif ws.id > current_id and (next_workspace == nil or ws.id < next_workspace.id) then
				next_workspace = ws
			end
		end
	end

	return previous or next_workspace
end

local function check_empty_workspace()
	local current = hl.get_active_workspace()
	if not is_regular_workspace(current) or workspace_has_windows(current) then
		return
	end

	local destination = find_destination(current.id)
	if destination ~= nil then
		hl.dispatch(hl.dsp.focus({ workspace = destination.id }))
	end
end

local function schedule_check()
	hl.timer(check_empty_workspace, { timeout = 80, type = "oneshot" })
end

hl.on("window.destroy", schedule_check)
hl.on("window.move_to_workspace", schedule_check)
