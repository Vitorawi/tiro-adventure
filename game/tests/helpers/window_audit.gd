extends RefCounted
## Auditoria das janelas v2 (comemoração, boas-vindas, volta do passeio, compra): mede o que a regra de qualidade exige e devolve a
## lista de falhas (texto). Uso em um script `-s`: `load("res://tests/helpers/window_audit.gd").call("audit", root, janela, "nome")`.
## Mede: janela dentro da tela e entre o HUD e as abas, texto >= 12 px (nomes/títulos >= 14), alvo de toque >= 44, no máximo UM
## botão verde, imagem sem distorção (razão da fonte) e ícone pixel em escala inteira, nenhum "✓" em texto.

const HUD_BOTTOM := 128.0   # Hud.SHEET_TOP (em teste -s o Hud depende de autoload)
const NAME_NODES := ["RibbonTitle", "UpgradeName", "RowName", "ChapterName", "ItemName", "FoundName", "ResultName"]


static func audit(tree_root: Window, window: Control, shot_name: String, tab_top: float = -1.0) -> Array[String]:
	var fails: Array[String] = []
	if window == null or not is_instance_valid(window):
		fails.append("%s: janela não encontrada" % shot_name)
		return fails
	var screen := tree_root.get_visible_rect().size
	var rect := window.get_global_rect()
	if rect.position.x < -0.5 or rect.end.x > screen.x + 0.5:
		fails.append("%s: janela sai dos lados da tela (%s)" % [shot_name, rect])
	if rect.end.y > screen.y + 0.5:
		fails.append("%s: janela passa da base (%s)" % [shot_name, rect])
	if rect.position.y < HUD_BOTTOM - 1.0:
		fails.append("%s: janela sob o HUD (topo %.1f)" % [shot_name, rect.position.y])
	if tab_top > 0.0 and rect.end.y > tab_top + 1.0:
		fails.append("%s: janela sob a barra de abas (base %.1f, abas %.1f)" % [shot_name, rect.end.y, tab_top])
	var greens := 0
	for node: Node in window.find_children("*", "", true, false):
		var control := node as Control
		if control == null or not control.is_visible_in_tree() or control.size.x <= 0.0 or control.size.y <= 0.0:
			continue
		var r := control.get_global_rect()
		if control is BaseButton:
			if control.size.x < 43.5 or control.size.y < 43.5:
				fails.append("%s: alvo %s menor que 44 px (%s)" % [shot_name, control.name, control.size])
			if control.has_meta("wood_primary") or String(control.name) == "Primary":
				greens += 1
		if control is Label:
			var label := control as Label
			var px := label.get_theme_font_size("font_size")
			if label.text != "" and px < 12:
				fails.append("%s: texto %s com %d px (< 12)" % [shot_name, label.name, px])
			if label.text != "" and String(label.name) in NAME_NODES and px < 14:
				fails.append("%s: nome/título %s com %d px (< 14)" % [shot_name, label.name, px])
			if label.text.contains("✓"):
				fails.append("%s: glifo ✓ em texto (%s)" % [shot_name, label.name])
			if label.clip_text and label.get_minimum_size().x > label.size.x + 1.0:
				fails.append("%s: texto cortado em %s ('%s')" % [shot_name, label.name, label.text])
			if label.autowrap_mode != TextServer.AUTOWRAP_OFF and label.max_lines_visible > 0 and label.get_line_count() > label.max_lines_visible:
				fails.append("%s: texto %s passa do limite de linhas ('%s')" % [shot_name, label.name, label.text])
		elif control is Button:
			var button := control as Button
			var bpx := button.get_theme_font_size("font_size")
			if button.text != "" and bpx < 12:
				fails.append("%s: botão %s com %d px (< 12)" % [shot_name, button.name, bpx])
			if button.text.contains("✓"):
				fails.append("%s: glifo ✓ no botão %s" % [shot_name, button.name])
		if control is TextureRect:
			var picture := control as TextureRect
			# `Wood` = moldura do retrato (`MissionUi.portrait`, quadrada por desenho; razão da fonte 229x226: 1,3%, fora desta janela).
			if picture.texture != null and picture.stretch_mode == TextureRect.STRETCH_SCALE and String(picture.name) != "Wood" and String(picture.name) != "ScrollFade":
				var natural := picture.texture.get_size()
				if absf((r.size.x / r.size.y) / (natural.x / natural.y) - 1.0) > 0.01:
					fails.append("%s: %s desenhada com razão diferente da fonte (%s vs %s)" % [shot_name, picture.name, r.size, natural])
			if picture.texture != null and picture.texture.get_width() <= 32 and picture.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST:
				var scale_x := r.size.x / picture.texture.get_width()
				if picture.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_CENTERED and absf(scale_x - roundf(scale_x)) > 0.02:
					fails.append("%s: ícone pixel %s em escala %.2f (não inteira)" % [shot_name, picture.name, scale_x])
				elif picture.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
					var fit := minf(r.size.x / picture.texture.get_width(), r.size.y / picture.texture.get_height())
					if fit >= 1.0 and absf(fit - roundf(fit)) > 0.02 and absf(fit - 1.0) > 0.02:
						fails.append("%s: ícone pixel %s em escala %.2f (não inteira)" % [shot_name, picture.name, fit])
	if greens > 1:
		fails.append("%s: %d botões verdes (máximo 1)" % [shot_name, greens])
	return fails
