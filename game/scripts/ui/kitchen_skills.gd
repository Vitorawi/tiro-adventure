class_name KitchenSkills
extends Control
## As habilidades do cozinheiro, dentro da própria cozinha: o Tiro e a panela ficam onde estão e as peças em volta
## trocam de assunto. No alto, quanto falta para a próxima; ao lado do Tiro, o que a escolhida faz (uma cena que se
## repete, uma frase); no lugar da fila, como ganhar pontos; na caixa, as nove medalhas, todas à vista.
## Só mostra: os pontos e os níveis são do `GameState` (`chef_info`, `chef_levels`).

signal earn(id: String)  # "cook" | "together" | "new"
signal chosen(id: String, got: bool)

const KDIR := "res://assets/sprites/ui/kitchen/"
const BOOK := "res://assets/sprites/ui/recipe_book/"
const WOOD := Color("6a3214")
const INK := Color("5a2c12")
const SOFT := Color("8a4f24")
const GREEN := Color("4c7d17")
const CREAM := Color("fff3dc")
const DARK := Color("2c0f02")
const GOLD := Color("ffc93c")
const HEAD := Vector2(290, 74)  # a seta de voltar fica à esquerda
const EARN := Vector2(344, 61)
const CELL := Vector2(113, 97)
const EARNS: Array[Dictionary] = [
	{"id": "cook", "text": "Cozinhar", "points": "+1", "icon": KDIR + "tab_cook.png"},
	{"id": "together", "text": "Junto", "points": "até +3", "icon": KDIR + "skill_together.png"},
	{"id": "new", "text": "Inventar", "points": "+2", "icon": KDIR + "tab_invent.png"},
]
const RISE := [0.25, 1.14, 0.45, 1.0]
const AWAY := [0.5, 0.0, 0.8, 0.6]

var selected := ""
var medals: Array[Medal] = []

var _panel: Control  # a cozinha (botões com o jeito de apertar dela)
var _anim: HomeAnim
var _fx: KitchenFx
var _head := Control.new()
var _title: Label
var _left: Label
var _bar: Bar
var _level: Label
var _prize: TextureRect
var _card := Control.new()
var _name: Label
var _line: Label
var _chip: Panel
var _chip_text: Label
var _chip_check: TextureRect
var _demo := Demo.new()
var _earn := Control.new()
var _box := Control.new()
var _wood: TextureRect
var _v := Vector2(360, 737)
var _spots := {}  # peça -> lugar de descanso
var _score := -1


## Fundo de papel, igual ao cartão da receita.
static func paper(radius: int = 20, color: Color = Color("fff7e8")) -> StyleBoxFlat:
	var style := SeedBox._pill(color, radius, WOOD, 3)
	style.shadow_color = Color(0.27, 0.11, 0.02, 0.32)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	return style


static func skill_art(id: String) -> Texture2D:
	var path := KDIR + "skill_%s.png" % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## O caminho até a próxima habilidade, com a estrela na ponta do que já encheu.
class Bar:
	extends Control
	var shown := 0.0

	func _draw() -> void:
		var r := int(size.y / 2.0)
		draw_style_box(SeedBox._pill(Color("d9b17d"), r, WOOD, 2), Rect2(Vector2.ZERO, size))
		var inner := size.x - 6.0
		var wide := maxf(size.y - 6.0, inner * clampf(shown, 0.0, 1.0))
		draw_style_box(SeedBox._pill(Color("ffb52b"), r - 3, Color.TRANSPARENT, 0), Rect2(3, 3, wide, size.y - 6.0))
		draw_style_box(SeedBox._pill(Color(1.0, 0.95, 0.7, 0.75), 3, Color.TRANSPARENT, 0), Rect2(8, 5, maxf(0.0, wide - 12.0), 4))
		var star := KitchenFx.art("res://assets/sprites/ui/horta/star.png")
		if star != null:
			draw_texture_rect(star, Rect2(Vector2(3.0 + wide - 15.0, size.y / 2.0 - 15.0), Vector2(30, 30)), false)


## Uma medalha: `state` = "got" (já tem), "next" (a da vez, com o anel do quanto falta) ou "locked".
class Medal:
	extends Control
	var id := ""
	var state := ""
	var level := 0
	var ratio := 0.0
	var picked := false
	var fresh := false  # ainda não mostrada: fica escura até a festa
	var spin := 0.0
	var image: Texture2D
	var button: Button
	var label: Label
	const DISC := 66.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func centre() -> Vector2:
		return Vector2(size.x / 2.0, 36.0)

	func _process(delta: float) -> void:
		if state == "next" and not Motion.reduced and is_visible_in_tree():
			spin += delta
			queue_redraw()

	func _draw() -> void:
		var at := centre()
		var locked := state == "locked" or fresh
		var beat := 1.0 + (0.03 * sin(spin * 3.2) if state == "next" else 0.0)
		if state == "next":
			var rays := KitchenFx.art("res://assets/sprites/ui/missions/rays.png")
			draw_set_transform(at, spin * 0.35, Vector2.ONE)
			draw_texture_rect(rays, Rect2(-46, -46, 92, 92), false, Color(1.0, 0.87, 0.45, 0.75))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(at + Vector2(0, 3), DISC / 2.0 + 1.0, Color(0.17, 0.06, 0.01, 0.35), true, -1.0, true)
		if picked:
			draw_circle(at, DISC / 2.0 + 5.0, Color("fffdf4"), true, -1.0, true)
			draw_circle(at, DISC / 2.0 + 2.0, Color("e0671c"), true, -1.0, true)
		var disc := KitchenFx.art("res://assets/sprites/ui/recipe_book/rb_tab.png")
		draw_texture_rect(disc, Rect2(at - Vector2.ONE * DISC / 2.0, Vector2.ONE * DISC), false, Color(0.8, 0.66, 0.53) if locked else Color.WHITE)
		if state == "next":
			draw_arc(at, DISC / 2.0 - 3.0, 0.0, TAU, 48, Color(0.42, 0.2, 0.08, 0.35), 6.0, true)
			if ratio > 0.01:
				draw_arc(at, DISC / 2.0 - 3.0, -PI / 2.0, -PI / 2.0 + TAU * minf(ratio, 1.0), 48, Color("ffb01f"), 6.0, true)
		if image != null:
			var px := (52.0 if state != "next" else 46.0) * beat
			draw_texture_rect(image, Rect2(at - Vector2.ONE * px / 2.0 - Vector2(0, 1), Vector2.ONE * px), false,
				Color(0.5, 0.33, 0.22, 0.72) if locked else Color.WHITE)
		if state == "got" and not fresh:
			draw_texture_rect(KitchenFx.art("res://assets/sprites/ui/cook_v2/cv_check.png"), Rect2(at + Vector2(14, 12), Vector2(23, 23)), false)


## A cena que mostra o que a habilidade faz. Desenha o tempo `t`; nada de nós por quadro.
class Demo:
	extends Control
	const SPAN := {"together": 3.4, "sniff": 3.2, "queue3": 3.0, "quick_fire": 3.2, "preview": 3.4, "light_hand": 4.0, "thrifty": 3.0, "big_pot": 4.2, "chef_hat": 3.6}
	const UI := "res://assets/sprites/ui/"
	var id := ""
	var t := 0.0

	func _init() -> void:
		name = "Demo"
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_skill(skill: String) -> void:
		id = skill
		t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if id == "" or not is_visible_in_tree():
			return
		if Motion.reduced:
			if t == 0.0:
				t = float(SPAN.get(id, 3.0)) * 0.8
				queue_redraw()
			return
		t = fmod(t + delta, float(SPAN.get(id, 3.0)))
		queue_redraw()

	## 0 a 1 entre dois instantes, com um pulinho no fim (`pop`) ou macio.
	func _in(from: float, ms: float = 0.3) -> float:
		return clampf((t - from) / ms, 0.0, 1.0)

	func _pop(from: float) -> float:
		return float(HomeAnim.keys([0.0, 0.6, 1.0], [0.0, 1.2, 1.0], _in(from, 0.32)))

	func _img(texture: Texture2D, at: Vector2, wide: float, tint: Color = Color.WHITE, angle: float = 0.0) -> void:
		if texture == null or wide <= 0.5:
			return
		var box := Vector2(wide, wide * texture.get_height() / float(texture.get_width()))
		draw_set_transform(at, angle, Vector2.ONE)
		draw_texture_rect(texture, Rect2(-box / 2.0, box), false, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _art(path: String) -> Texture2D:
		return KitchenFx.art(UI + path)

	## O Tiro cozinheiro, com as patinhas na beirada de baixo da cena.
	func _chef(pose: String, x: float, wide: float, hop: float = 0.0) -> void:
		var texture := KitchenFx.art("res://assets/sprites/ui/cook_together/v3/chef_%s.png" % pose)
		if texture != null:
			draw_texture_rect(texture, Rect2(x - wide / 2.0, size.y - wide + 1.0 - hop, wide, wide), false)

	func _word(text: String, at: Vector2, px: int, color: Color, scale_by: float = 1.0) -> void:
		if scale_by <= 0.05:
			return
		var font := HomeText.font()
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_set_transform(at, 0.0, Vector2.ONE * scale_by)
		draw_string_outline(font, Vector2(-wide / 2.0, px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color("fffdf4"))
		draw_string(font, Vector2(-wide / 2.0, px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _puffs(at: Vector2) -> void:
		for i in 3:
			var p := fmod(t * 0.8 + i * 0.33, 1.0)
			draw_circle(at + Vector2(sin(p * 6.0 + i * 2.0) * 4.0 + (i - 1) * 9.0, -p * 24.0), 3.0 + p * 5.0, Color(1, 1, 1, 0.75 * (1.0 - p)), true, -1.0, true)

	func _check(at: Vector2, from: float) -> void:
		_img(_art("cook_v2/cv_check.png"), at, 24.0 * _pop(from))

	func _draw() -> void:
		draw_style_box(SeedBox._pill(Color("ffe3b0"), 13, Color.TRANSPARENT, 0), Rect2(Vector2.ZERO, size))
		var m := size / 2.0
		match id:
			"together":
				_chef("happy" if t < 2.0 else "laugh", 36.0, 68.0)
				_puffs(Vector2(88, 38))
				_img(_art("kitchen/pan_open_r.png"), Vector2(88, 56 + sin(t * 9.0) * 1.0), 52.0, Color.WHITE, sin(t * 9.0) * 0.04)
				for i in 3:
					var at := Vector2(106 + i * 21.0, 22.0 - (6.0 if i == 1 else 0.0))
					_img(_art("horta/star.png"), at, 24.0, Color(0.55, 0.4, 0.28, 0.4))
					_img(_art("horta/star.png"), at, 28.0 * _pop(0.6 + i * 0.6))
			"sniff":
				var smell := t > 0.5 and t < 1.9
				_img(_art("cook_v2/cv_mystery_bowl.png"), Vector2(98, 52), 46.0)
				_chef(("sniff_1" if fmod(t, 0.44) < 0.22 else "sniff_2") if smell else ("idle" if t < 0.5 else "happy"), 38.0, 72.0)
				if smell:
					for i in 3:
						var p := fmod(t * 1.3 + i * 0.33, 1.0)
						draw_circle(Vector2(lerpf(92.0, 54.0, p), 36.0 - sin(p * PI) * 9.0 + i * 3.0), 2.6, Color(0.78, 0.45, 0.18, 1.0 - p), true, -1.0, true)
				var pop := _pop(1.9)
				if pop > 0.0:
					draw_circle(Vector2(117, 40), 4.0 * pop, Color("fffdf4"), true, -1.0, true)
					draw_circle(Vector2(138, 24), 21.0 * pop, Color("fffdf4"), true, -1.0, true)
					_img(KitchenPanel.ingredient_art("carrot"), Vector2(138, 24), 33.0 * pop)
			"queue3", "chef_hat":
				var count := 3 if id == "queue3" else 4
				var hat := id == "chef_hat"
				var left := 66.0 if hat else 0.0
				var step := (size.x - left) / count
				for i in count:
					var x := left + step * (i + 0.5)
					var born := _pop(0.2 + i * (0.22 if i < count - 1 else 0.42))
					var wide := (25.0 if hat else 46.0)
					if i == count - 1 and born > 0.0:
						draw_circle(Vector2(x, 42), (15.0 if hat else 28.0) * born, Color(1.0, 0.8, 0.25, 0.75), true, -1.0, true)
					_img(_art("kitchen/pan_%s.png" % ["r", "b", "g", "y"][i]), Vector2(x, 42), wide * born)
					if born >= 1.0 and not hat:
						_puffs(Vector2(x, 24))
				if hat:
					var fall := _in(1.3, 0.45)
					_chef("idle" if fall < 0.7 else "laugh", 36.0, 70.0)
					var y := float(HomeAnim.keys([0.0, 0.7, 0.85, 1.0], [-26.0, 18.0, 13.0, 15.0], fall))
					_img(_art("kitchen/skill_chef_hat.png"), Vector2(28, y), 38.0)
				else:
					_word("+1", Vector2(size.x - 14.0, 15), 17, Color("d2521a"), _pop(1.3))
			"quick_fire":
				var p := clampf(t / 2.4, 0.0, 1.0)
				for i in 2:
					var y := 21.0 + i * 33.0
					var fast := i == 1
					var done := minf(1.0, p * (1.25 if fast else 1.0))
					_img(_art("kitchen/pan_%s.png" % ("y" if fast else "b")), Vector2(22, y), 34.0, Color.WHITE, sin(t * 14.0) * 0.05 if done < 1.0 else 0.0)
					var bar := Rect2(44, y - 7.0, 92, 14)
					draw_style_box(SeedBox._pill(Color("d9b17d"), 7, Color.TRANSPARENT, 0), bar)
					draw_style_box(SeedBox._pill(Color("ff9a1f") if fast else Color("b98a5c"), 7, Color.TRANSPARENT, 0), Rect2(bar.position, Vector2(maxf(14.0, bar.size.x * done), 14)))
					if fast and done < 1.0:
						_img(_art("kitchen/flame.png"), Vector2(44.0 + bar.size.x * done, y - 3.0 + sin(t * 20.0)), 22.0)
					if done >= 1.0:
						_check(Vector2(152, y), 1.92 if fast else 2.4)
			"preview":
				var x := lerpf(20.0, m.x, _in(0.4, 0.7))
				var clear := _in(1.2, 0.3)
				_img(_art("cook_v2/cv_mystery_bowl.png"), Vector2(m.x, 48), 54.0, Color(1, 1, 1, 1.0 - clear))
				_img(CookV2.bowl_texture("sopinha"), Vector2(m.x, 48), 54.0, Color(1, 1, 1, clear))
				for i in 3:
					_img(_art("horta/star.png"), Vector2(m.x + (i - 1) * 22.0, 13.0), 21.0 * _pop(1.5 + i * 0.14))
				var glass := Vector2(x + sin(t * 2.0) * 3.0, 44)
				draw_line(glass + Vector2(19, 19), glass + Vector2(33, 32), Color("8a4a1c"), 8.0, true)
				draw_circle(glass, 27.0, Color(0.8, 0.95, 1.0, 0.25), true, -1.0, true)
				draw_arc(glass, 27.0, 0.0, TAU, 40, Color("c98a2b"), 5.0, true)
			"light_hand":
				var wide := lerpf(24.0, 62.0, _in(1.5, 0.5))
				var bar := Rect2(12, 36, size.x - 24.0, 22)
				draw_style_box(SeedBox._pill(Color("d9b17d"), 11, WOOD, 2), bar)
				draw_style_box(SeedBox._pill(Color("7cc832"), 8, Color.TRANSPARENT, 0), Rect2(m.x - wide / 2.0, 39, wide, 16))
				var at := m.x + sin(t * 3.4) * 62.0
				var good := absf(at - m.x) < wide / 2.0
				draw_style_box(SeedBox._pill(Color("fffdf4"), 4, INK, 2), Rect2(at - 4.5, 31, 9, 32))
				_img(_art("kitchen/skill_light_hand.png"), Vector2(clampf(at, 22.0, size.x - 22.0), 17), 30.0)
				if good and t > 2.0:
					_img(_art("horta/star.png"), Vector2(m.x, 47), 22.0)
			"thrifty":
				_puffs(Vector2(40, 32))
				_img(_art("kitchen/pan_open_b.png"), Vector2(40, 50), 64.0)
				var fly := _in(0.7, 0.8)
				var hop := 1.0 + 0.14 * sin(_in(1.5, 0.3) * PI)
				_img(_art("kitchen/basket.png"), Vector2(124, 48), 50.0 * hop)
				if t > 0.6 and fly < 1.0:
					_img(KitchenPanel.ingredient_art("carrot"), Vector2(lerpf(42.0, 124.0, fly), lerpf(40.0, 40.0, fly) - sin(fly * PI) * 34.0), 32.0, Color.WHITE, fly * 5.0)
				_word("+1", Vector2(140, 15), 19, GREEN, _pop(1.5) if t < 2.8 else 0.0)
			"big_pot":
				for i in 5:
					var full := _pop(0.2 + i * 0.4)
					var at := Vector2(17.0 + i * 17.0, 60.0 if i % 2 == 0 else 46.0)
					draw_circle(at, 6.5, Color(0.6, 0.4, 0.22, 0.35), true, -1.0, true)
					draw_circle(at, 7.5 * full, Color("ff9a1f"), true, -1.0, true)
				_img(_art("kitchen/pan_g.png"), Vector2(46, 22), 40.0)
				var out := _pop(2.3)
				_img(CookV2.bowl_texture("sopinha"), Vector2(126, 46), 54.0 * out)
				_word("+1", Vector2(150, 15), 20, GREEN, _pop(2.6))


# --- Montagem -----------------------------------------------------------------------------

func _init() -> void:
	name = "Skills"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func setup(panel: Control, anim: HomeAnim, fx: KitchenFx) -> void:
	_panel = panel
	_anim = anim
	_fx = fx
	_make_head()
	_make_box()
	_make_earn()
	_make_card()


func _part(node: Control, node_name: String, box: Vector2, style: StyleBox = null) -> void:
	node.name = node_name
	node.size = box
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	if style != null:
		var back := Panel.new()
		back.name = "Paper"
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_theme_stylebox_override("panel", style)
		back.size = box
		node.add_child(back)


func _make_head() -> void:
	_part(_head, "SkillsHead", HEAD, paper(24))
	SeedBox.pic(_head, CookV2.tex("chef_badge"), Rect2(4, 5, 62, 61), "Hat")
	var bubble := Panel.new()
	bubble.add_theme_stylebox_override("panel", SeedBox._pill(Color("e0671c"), 13, Color("fffdf4"), 2))
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.position = Vector2(43, 43)
	bubble.size = Vector2(26, 26)
	_head.add_child(bubble)
	_level = HomeUi.text(bubble, "", Rect2(0, 0, 26, 25), 16, Color("fffdf4"), WOOD, 0, "Level")
	_title = HomeUi.text(_head, "", Rect2(74, 7, 154, 28), 20, INK, INK, 0, "ChefTitle")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bar = Bar.new()
	_bar.name = "ChefProgress"
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.position = Vector2(74, 41)
	_bar.size = Vector2(154, 20)
	_head.add_child(_bar)
	_left = HomeUi.text(_head, "", Rect2(130, 11, 98, 22), 13, SOFT, SOFT, 0, "ChefLeft")
	_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_prize = SeedBox.pic(_head, null, Rect2(230, 8, 56, 56), "Prize")
	_prize.pivot_offset = Vector2(28, 28)


func _make_card() -> void:
	_part(_card, "SkillCard", KitchenRecipe.BOX, paper())
	_name = HomeUi.text(_card, "", Rect2(8, 7, 166, 24), 18, INK, INK, 0, "SkillName")
	_demo.position = Vector2(8, 33)
	_demo.size = Vector2(166, 74)
	_card.add_child(_demo)
	_line = HomeUi.text(_card, "", Rect2(9, 108, 164, 38), 14, INK, INK, 0, "SkillLine")
	_chip = Panel.new()
	_chip.name = "SkillState"
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_chip)
	_chip_check = SeedBox.pic(_chip, CookV2.tex("check"), Rect2(3, 1, 21, 21), "Check")
	_chip_text = HomeUi.text(_chip, "", Rect2(), 14, INK, INK, 0, "StateText")


func _make_earn() -> void:
	var stove := SeedBox._pill(Color("4b2e22"), 17, Color("2c160d"), 3)
	stove.shadow_color = Color(0.2, 0.07, 0.01, 0.35)
	stove.shadow_size = 4
	stove.shadow_offset = Vector2(0, 3)
	_part(_earn, "SkillsEarn", EARN, stove)
	HomeUi.text(_earn, "Ganhe", Rect2(3, 8, 50, 18), 14, CREAM, Color("2c160d"), 3, "Title")
	SeedBox.pic(_earn, SeedBox.art("star"), Rect2(14, 27, 28, 28), "Star")
	var list: Array[Dictionary] = []
	for data in EARNS:
		if str(data.id) != "new" or GameState.invent_open():
			list.append(data)
	var step := 288.0 / list.size()
	for i in list.size():
		var data := list[i]
		var button: Button = _panel.call("_button", _earn, "Earn_" + str(data.id), Rect2(53.0 + i * step, 5, step - 3.0, 51), func() -> void: earn.emit(str(data.id)))
		var back := Panel.new()
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_theme_stylebox_override("panel", SeedBox._pill(Color("fff7e8"), 13, Color("7a3f1c"), 2))
		back.size = button.size
		button.add_child(back)
		var left := (button.size.x - 93.0) / 2.0
		SeedBox.pic(button, load(str(data.icon)) as Texture2D, Rect2(left + 3.0, 9, 32, 34), "Icon")
		HomeUi.text(button, str(data.text), Rect2(left + 34.0, 6, 57, 18), 13, INK, INK, 0, "Text")
		HomeUi.text(button, str(data.points), Rect2(left + 34.0, 23, 57, 23), 17, Color("d2521a"), INK, 0, "Points")


func _make_box() -> void:
	_part(_box, "SkillsBox", Vector2(356, 323))
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_wood = SeedBox.pic(_box, SeedBox.art("box2"), Rect2(), "Wood")
	_wood.stretch_mode = TextureRect.STRETCH_SCALE
	var rows: Array = GameState.chef_levels()
	for i in rows.size():
		var skill: Dictionary = rows[i].skill
		var medal := Medal.new()
		medal.name = "Medal"
		medal.id = str(skill.id)
		medal.level = i
		medal.image = skill_art(medal.id)
		medal.size = CELL - Vector2(4, 3)
		medal.button = _panel.call("_button", _box, "Skill_" + medal.id, Rect2(Vector2.ZERO, medal.size), choose.bind(medal.id, true))
		medal.button.add_child(medal)
		medal.label = HomeUi.text(medal, str(skill.name), Rect2(-4, 71, medal.size.x + 8.0, 20), 14, CREAM, DARK, 5, "Text")
		var plan := HomeText.fit(medal.label, str(skill.name), CELL.x - 6.0, [14, 13, 12] as Array[int], 1)
		medal.label.theme = HomeUi.theme(int(plan.px), CREAM, DARK, 5)  # fora da árvore, o `fit` não acha a cor
		medals.append(medal)


# --- Medidas ------------------------------------------------------------------------------

func place(view: Vector2, card_at: Vector2, queue_at: Vector2, box_at: Rect2) -> void:
	size = view
	_v = view
	_spots = {
		_head: Vector2(view.x / 2.0 - 119.0, 10.0),
		_card: card_at,
		_earn: queue_at,
		_box: box_at.position,
	}
	for part: Control in _spots:
		part.position = _spots[part]
	_box.size = box_at.size
	_wood.size = box_at.size
	var top := 13.0
	var tall := (box_at.size.y - 24.0 - top) / 3.0
	for i in medals.size():
		medals[i].button.position = Vector2(178.0 + (i % 3 - 1) * CELL.x - medals[i].size.x / 2.0, top + (i / 3) * tall)


# --- O que mostra -------------------------------------------------------------------------

func info() -> Dictionary:
	return GameState.chef_info()


func medal_of(id: String) -> Medal:
	for medal in medals:
		if medal.id == id:
			return medal
	return null


## A habilidade nova que ainda não foi festejada aqui ("" = nenhuma).
static func unseen() -> String:
	var level := int(GameState.chef_info().level)
	if level < 1:
		return ""
	var id := str(GameState.chef_levels()[level].skill.id)
	return "" if GameState.progress.seen.has("ui:chef_skill:" + id) else id


func refresh(animate: bool = true) -> void:
	var data := info()
	var level := int(data.level)
	var rows: Array = GameState.chef_levels()
	var score := int(data.score)
	var base := int(data.points)
	var next := int(data.next)
	var ratio := 1.0 if next <= 0 else clampf(float(score - base) / maxf(1.0, next - base), 0.0, 1.0)
	_level.text = str(level + 1)
	_left.visible = next > 0
	_left.text = "" if next <= 0 else ("Falta 1" if next - score == 1 else "Faltam %d" % (next - score))
	HomeText.fit(_title, str(data.name), 154.0 if next <= 0 else 148.0 - HomeText.width_of(_left.text, 13), [20, 18, 16, 15] as Array[int], 1)
	_prize.texture = skill_art(str(rows[mini(level + 1, rows.size() - 1)].skill.id))
	if _score != score:
		var from := _bar.shown if _score >= 0 else 0.0
		_score = score
		if animate and is_visible_in_tree():
			_fill_bar(from, ratio)
		else:
			_bar.shown = ratio
			_bar.queue_redraw()
	for medal in medals:
		medal.state = "got" if medal.level <= level else ("next" if medal.level == level + 1 else "locked")
		medal.ratio = ratio
		medal.button.set_meta("state", medal.state)
		medal.queue_redraw()
	if selected == "":
		selected = str(rows[mini(level + 1, rows.size() - 1)].skill.id)
	_show_card()


func _fill_bar(from: float, ratio: float) -> void:
	_anim.run(&"sk_bar", 700, func(p: float) -> void:
		_bar.shown = lerpf(from, ratio, p)
		_bar.queue_redraw(), [0.2, 0.8, 0.3, 1.0], 260.0)


func _show_card() -> void:
	var medal := medal_of(selected)
	if medal == null:
		return
	var data := info()
	var row: Dictionary = GameState.chef_levels()[medal.level]
	var skill: Dictionary = row.skill
	HomeText.fit(_name, str(skill.name), 164.0, [18, 17, 16, 15] as Array[int], 1)
	HomeText.fit(_line, str(skill.get("short", skill.text)), 162.0, [14, 13] as Array[int], 2)
	if _demo.id != medal.id:
		_demo.show_skill(medal.id)
	for other in medals:
		if other.picked != (other == medal):
			other.picked = other == medal
			other.queue_redraw()
	var got := medal.state == "got" and not medal.fresh
	var text := "Você já tem!"
	var ink := GREEN
	var back := Color("e2f3c4")
	if not got:
		var left := maxi(0, int(row.points) - int(data.score))
		text = "Falta 1 ponto" if left == 1 else "Faltam %d pontos" % left
		if medal.fresh:
			text = "Nova!"
		ink = Color("9a4a10")
		back = Color("ffe2a3")
	_chip_text.text = text
	_chip_text.add_theme_color_override("font_color", ink)
	_chip.add_theme_stylebox_override("panel", SeedBox._pill(back, 12, Color.TRANSPARENT, 0))
	var wide := HomeText.width_of(text, 14) + (40.0 if got else 24.0)
	_chip.size = Vector2(wide, 23)
	_chip.position = Vector2((KitchenRecipe.BOX.x - wide) / 2.0, 147)
	_chip_check.visible = got
	_chip_text.position = Vector2(24.0 if got else 0.0, 0)
	_chip_text.size = Vector2(wide - (30.0 if got else 0.0), 22)


## Tocou numa medalha: o desenho dela voa para o cartão, que vira para mostrar.
func choose(id: String, by_hand: bool = false) -> void:
	var medal := medal_of(id)
	if medal == null:
		return
	if by_hand:
		Haptics.tap()
	var same := selected == id
	selected = id
	if same or Motion.reduced or not is_visible_in_tree():
		_show_card()
		if by_hand:
			chosen.emit(id, medal.state == "got")
		return
	for other in medals:
		other.picked = other == medal
		other.queue_redraw()
	var to: Vector2 = _card.position + _demo.position + _demo.size / 2.0
	_fx.toss(medal.image, medal_point(medal), to, {"px": 52.0, "end": 0.9, "up": 46.0, "turn": 360.0, "ms": 300.0})
	_card.pivot_offset = _card.size / 2.0
	_anim.run(&"sk_flip", 340, func(p: float) -> void:
		_card.scale = Vector2(float(HomeAnim.keys([0.0, 0.5, 0.8, 1.0], [1.0, 0.05, 1.05, 1.0], p)), 1.0)
		if p >= 0.5 and _demo.id != selected:
			_show_card(), HomeAnim.EASE_IN_OUT, 120.0, _show_card)
	if by_hand:
		chosen.emit(id, medal.state == "got")


func medal_point(medal: Medal) -> Vector2:
	return _box.position + medal.button.position + medal.centre()


# --- Entrada, saída e festa ---------------------------------------------------------------

func enter() -> void:
	visible = true
	refresh(false)
	if Motion.reduced:
		return
	var data := info()
	var goal := _bar.shown
	_bar.shown = 0.0
	var spots := _spots
	var down := _v.y - float((spots[_earn] as Vector2).y) + 40.0
	_anim.run(&"sk_head", 380, func(p: float) -> void: _head.position.y = lerpf(-100.0, (_spots[_head] as Vector2).y, p), RISE, 60.0)
	_anim.run(&"sk_card", 380, func(p: float) -> void: _card.position.x = (_spots[_card] as Vector2).x + 200.0 * (1.0 - p), RISE, 110.0)
	_anim.run(&"sk_earn", 400, func(p: float) -> void: _earn.position.y = (_spots[_earn] as Vector2).y + down * (1.0 - p), RISE, 60.0)
	_anim.run(&"sk_box", 420, func(p: float) -> void: _box.position.y = (_spots[_box] as Vector2).y + down * (1.0 - p), RISE, 20.0)
	for i in medals.size():
		var button := medals[i].button
		_anim.run([button, "in"], 300, func(p: float) -> void:
			button.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.0, 1.12, 1.0], p)), HomeAnim.EASE_OUT, 200.0 + i * 45.0)
	if not data.is_empty():
		_anim.run(&"sk_bar", 700, func(p: float) -> void:
			_bar.shown = goal * p
			_bar.queue_redraw(), [0.2, 0.8, 0.3, 1.0], 380.0)


func leave() -> void:
	if Motion.reduced or not is_visible_in_tree():
		visible = false
		return
	var down := _v.y - (_spots[_earn] as Vector2).y + 40.0
	_anim.run(&"sk_head", 200, func(p: float) -> void: _head.position.y = lerpf((_spots[_head] as Vector2).y, -100.0, p), AWAY)
	_anim.run(&"sk_card", 200, func(p: float) -> void: _card.position.x = (_spots[_card] as Vector2).x + 200.0 * p, AWAY)
	_anim.run(&"sk_earn", 230, func(p: float) -> void: _earn.position.y = (_spots[_earn] as Vector2).y + down * p, AWAY)
	_anim.run(&"sk_box", 230, func(p: float) -> void: _box.position.y = (_spots[_box] as Vector2).y + down * p, AWAY, 0.0, func() -> void: visible = false)


## A habilidade nova aparece na frente da pessoa: a medalha acende, brilha e vai para o cartão.
func party(id: String) -> void:
	var medal := medal_of(id)
	if medal == null:
		return
	selected = id
	if Motion.reduced:
		_show_card()
		return
	medal.fresh = true
	medal.queue_redraw()
	_show_card()
	_anim.run(&"sk_party", 900, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, func() -> void:
		if not is_inside_tree() or not visible:
			medal.fresh = false
			return
		medal.fresh = false
		medal.queue_redraw()
		var at := medal_point(medal)
		Haptics.big()
		_fx.ring(at, 40.0)
		_fx.sparks(at, 14, 70.0)
		_anim.run([medal.button, "in"], 460, func(p: float) -> void:
			medal.button.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [0.8, 1.35, 0.95, 1.0], p)))
		_fx.toss(medal.image, at, _card.position + _demo.position + _demo.size / 2.0, {"px": 58.0, "end": 1.1, "up": 60.0, "turn": 360.0, "ms": 420.0, "delay": 0.26}, func() -> void:
			if is_inside_tree():
				_fx.sparks(_card.position + KitchenRecipe.BOX / 2.0, 10, 80.0)
				_demo.show_skill(id)
				_show_card()))


func hat_point() -> Vector2:
	return (_spots[_head] as Vector2) + Vector2(38, 36)


## Tirar no meio de uma festa: nada fica escuro.
func settle() -> void:
	for medal in medals:
		medal.fresh = false
		medal.button.scale = Vector2.ONE
		medal.queue_redraw()
