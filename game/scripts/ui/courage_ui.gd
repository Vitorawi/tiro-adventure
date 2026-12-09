class_name CourageUi
extends RefCounted
## Régua de coragem (plano Praça e mata, etapa 00): barra de madeira com cinco medalhões nas posições
## dos degraus. Peça compartilhada (Passeios, volta do passeio, Para crescer, "Como fazer").
## Medalhões ilustrados (`ui/courage/courage_medal_<n>.png`, Scenario, etapa 09); patinhas `paw_gold`/`paw_empty` em `ui/leash/`.

const MEDAL_PX := 28
const ART := "res://assets/sprites/ui/"

static var _tex: Dictionary = {}
const BAR_H := 14.0
const TEXT_H := 18.0
const GAP := 4.0


## Textura de `ui/<pasta>/<nome>.png` (cache; nula se faltar).
static func art(folder: String, file: String) -> Texture2D:
	var path := ART + folder + "/" + file + ".png"
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


## Patinha dourada (conquistada) ou só o contorno (ainda não).
static func paw_texture(earned: bool) -> Texture2D:
	var tex := art("leash", "paw_gold" if earned else "paw_empty")
	return tex if tex != null else UiKit.ui_icon("find_paw")


## Patinha dourada com brilho (coragem cheia do período).
static func ready_texture() -> Texture2D:
	var tex := art("courage", "courage_ready")
	return tex if tex != null else UiKit.ui_icon("find_paw")


## Altura total da régua (medalhões + linha de texto).
static func height() -> float:
	return float(MEDAL_PX) + GAP + TEXT_H


## Nome do degrau ("Curioso", "Valente"...).
static func level_text(n: int) -> String:
	return GameState.courage_name(n)


## Medalhão do degrau `n`: conquistado = colorido, próximo = anel dourado, futuro = apagado.
static func medal(n: int, px: int = MEDAL_PX) -> Control:
	var info := GameState.courage_info()
	var done := int(info.level) >= n
	var is_next := int(info.next_level) == n
	var medal_tex := art("courage", "courage_medal_%d" % n)
	var node: Control
	if medal_tex != null:
		node = Control.new()
		node.name = "CourageMedal_%d" % n
		node.custom_minimum_size = Vector2(px, px)
		node.size = Vector2(px, px)
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var picture := UiKit.icon(medal_tex, px)
		picture.name = "Medal"
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		node.add_child(picture)
		if is_next:
			var ring := UiKit.icon(art("leash", "buddy_ring"), px + 8)
			ring.name = "Ring"
			ring.position = Vector2(-4, -4)
			ring.size = Vector2(px + 8, px + 8)
			node.add_child(ring)
	else:
		node = FrameCard.disc(null, float(px), "CourageMedal_%d" % n, is_next)
		CookV2.txt(node, str(n), Rect2(0, 0, px, px), 14, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, Color(0, 0, 0, 0), 0, "Number")
	node.set_meta("state", "done" if done else ("next" if is_next else "future"))
	if not done and not is_next:
		node.modulate = Color(1, 1, 1, 0.45)
	return node


## Régua com `width` px. `before` >= 0: a barra anima de `before` pontos até o valor de agora e o medalhão que virou pisca.
static func bar(width: float, before: int = -1) -> Control:
	var levels: Array = GameState.courage_levels()
	var info := GameState.courage_info()
	var top := float(int(levels[levels.size() - 1].points))
	var points := int(info.points)
	var root := Control.new()
	root.name = "CourageBar"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.custom_minimum_size = Vector2(width, height())
	root.size = root.custom_minimum_size
	var bar_y := (float(MEDAL_PX) - BAR_H) * 0.5
	var fraction := clampf(float(points) / top, 0.0, 1.0)
	var track := CookV2.progress_bar(root, Rect2(0, bar_y, width, BAR_H), fraction, "CourageTrack")
	for i in range(1, levels.size()):
		var x := clampf(width * float(int(levels[i].points)) / top, MEDAL_PX * 0.5, width - MEDAL_PX * 0.5)
		var medal_node := medal(i, MEDAL_PX)
		medal_node.position = Vector2(x - MEDAL_PX * 0.5, 0)
		root.add_child(medal_node)
		if str(medal_node.get_meta("state")) == "next":
			Motion.pulse(medal_node)
		if before >= 0 and before < int(levels[i].points) and points >= int(levels[i].points):
			Motion.pop_in(medal_node)
	var text := _text(info)
	CookV2.txt(root, text, Rect2(0, MEDAL_PX + GAP, width, TEXT_H), 13, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, Color(0, 0, 0, 0), 0, "CourageText")
	if before >= 0 and before != points and not Motion.reduced:
		_animate_fill(track, width, before, points, top)
	return root


static func _text(info: Dictionary) -> String:
	var left := int(info.next_points) - int(info.points)
	var word := "falta" if left == 1 else "faltam"
	if int(info.next_level) >= 0:
		return "%s · %s %d para %s" % [str(info.name), word, left, str(info.next_name)]
	if str(info.beyond_next) != "":
		return "%s · %s %d para %s" % [str(info.name), word, left, str(info.beyond_next)]
	return str(info.name)


static func _animate_fill(track: Control, width: float, before: int, points: int, top: float) -> void:
	var fill := track.get_node_or_null("Fill") as Control
	if fill == null:
		return
	var inset := maxf(1.5, track.size.y * 0.2)
	var inner := width - inset * 2.0
	var from := inner * clampf(float(before) / top, 0.0, 1.0)
	var to := fill.size.x
	fill.size.x = maxf(from, 1.0)
	var tween := fill.create_tween()
	tween.tween_property(fill, "size:x", to, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
