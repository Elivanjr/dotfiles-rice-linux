-- Dialogos inteligentes: janelas marcadas pelo toolkit como modais
-- flutuam e ficam centralizadas sem precisar de regras por titulo.

local modal_rule = hl.window_rule({
	name = "smart-modal-dialogs",
	match = {
		modal = true,
	},
	float = true,
	center = true,
	size = "900 650",
})

-- Mantem a regra como um handle nomeado para podermos desliga-la
-- futuramente pelo REPL/IPC sem duplicar regras no arquivo.
return modal_rule
