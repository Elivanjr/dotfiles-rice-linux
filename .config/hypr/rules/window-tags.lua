-- Tags dinâmicas para a janela ativa.
-- SUPER + CTRL + 1: aparência suave
-- SUPER + CTRL + 2: modo foco
-- SUPER + CTRL + 3: janela flutuante

local tags = {
	soft = "biscoito-soft",
	focus = "biscoito-focus",
	float = "biscoito-float",
}

local function has_tag(window, tag)
	if window == nil or window.tags == nil then
		return false
	end

	if type(window.tags) == "string" then
		for current in window.tags:gmatch("[^,%s]+") do
			if current == tag then
				return true
			end
		end
		return false
	end

	for _, current in ipairs(window.tags) do
		if current == tag then
			return true
		end
	end

	return false
end

local function toggle_tag(tag)
	local window = hl.get_active_window()
	if window == nil then
		return
	end

	local prefix = has_tag(window, tag) and "-" or "+"
	hl.dispatch(hl.dsp.window.tag({ window = window, tag = prefix .. tag }))
end

hl.window_rule({
	name = "biscoito-soft-tag",
	match = { tag = tags.soft },
	opacity = "0.88 override 0.88 override 1.0 override",
})

hl.window_rule({
	name = "biscoito-focus-tag",
	match = { tag = tags.focus },
	dim_around = true,
	border_color = "rgba(bfcbadee)",
})

hl.window_rule({
	name = "biscoito-float-tag",
	match = { tag = tags.float },
	float = true,
	center = true,
})

hl.bind("SUPER + CTRL + 1", function()
	toggle_tag(tags.soft)
end)

hl.bind("SUPER + CTRL + 2", function()
	toggle_tag(tags.focus)
end)

hl.bind("SUPER + CTRL + 3", function()
	toggle_tag(tags.float)
end)
