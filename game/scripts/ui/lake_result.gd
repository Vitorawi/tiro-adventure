extends Control
## Cartão do peixe, compacto, na própria lagoa (o Tiro comemorando no deque continua à vista): faixa mordendo a
## borda, o peixe nadando na vinheta com a fala num balão, nome e apelido, tamanho com régua fina e recorde, três
## patinhas + ganhos, prêmios à parte e uma linha de botões (almanaque redondo + "Pescar mais"). Tocar adianta.
## Com a geladeira cheia: "Abrir espaço" ou "Soltar". O X da lagoa fica por cima (é do `LakeGame`).
## Nós (testes): `ResultCard`, `ResultFish`, `ResultName`, `ResultSays`, `ResultCm`, `ResultNew`, `ResultRecord`,
## `ResultPaws`, `ResultGains`, `ResultAgain`, `ResultAlmanac`, `ResultRoom`, `ResultRelease`.

const FONT := "res://assets/fonts/font_wood.tres"
const COIN := "res://assets/sprites/ui/home/step_coin.png"
const WOOD := Color("9a6430")
const INK := Color("4a2408")
const SOFT := Color("7a5430")
const SUN := Color("ffd93b")
const ALMANAC := "res://scripts/ui/fish_almanac.gd"
const PAW_AT := [0.6, 0.78, 0.96]
const WIDTH := 300.0
const VIGNETTE := Rect2(20.0, 26.0, 216.0, 136.0)
const BALLOON := Rect2(166.0, 20.0, 128.0, 88.0)

var game: LakeGame
var out: Dictionary = {}
var full := false
var _height := 780.0
var _font: Font
var _art: Control
var _front: Control
var _fish: LakeFishView
var _t := 0.0
var _lit := 0
var _rect := Rect2()
var _extra_rows: Array[Array] = []
var _data: Dictionary = {}
var _says: Array[String] = []


func setup(p_game: LakeGame, p_out: Dictionary, k: float, height_u: float) -> void:
	game = p_game
	out = p_out
	_height = height_u
	full = str(out.get("full", "")) != ""
	scale = Vector2.ONE * k
	size = Vector2(360.0, height_u)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_font = load(FONT) as Font
	var id := str(out.fish)
	var legend := bool(out.get("legend", false))
	_data = Database.fishing.legends[id] if legend else Database.fishing.fish[id]
	if full:
		_extra_rows = []
	else:
		_extra_rows = _extras()
	# Logo abaixo da linha d'água (o Tiro no deque fica à vista) e nunca colado embaixo.
	var tall := 352.0 if full else 336.0 + 26.0 * _extra_rows.size()
	var y := clampf((height_u - tall) * 0.5 + 60.0, minf(LakeStage.surface_for(height_u) - 16.0, height_u - tall - 30.0), height_u - tall - 30.0)
	_rect = Rect2((360.0 - WIDTH) * 0.5, roundf(y), WIDTH, tall)
	var holder := Control.new()
	holder.name = "ResultCard"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = _rect.position
	holder.size = _rect.size
	add_child(holder)
	_art = Control.new()
	_art.name = "Art"
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	add_child(_art)
	_fish = LakeFishView.new(id, clampf(124.0 + float(out.cm) * 0.3, 128.0, 156.0))
	_fish.name = "ResultFish"
	add_child(_fish)
	_front = Control.new()
	_front.name = "Front"
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	add_child(_front)
	_says = _wrap(str(_data.says), 13, 100.0)
	_tag("ResultName", _name())
	_tag("ResultSays", str(_data.says))
	_tag("ResultCm", "%s cm" % _number(float(out.cm)))
	if bool(out.first) and not full and not legend:
		_tag("ResultNew", "Novo no almanaque!")
	if bool(out.record) and not bool(out.first):
		_tag("ResultRecord", "Recorde!")
	_tag("ResultPaws", str(out.paws))
	_tag("ResultGains", _gains())
	var row := _rect.end.y - 34.0
	if full:
		_button("Abrir espaço", "green", 162.0, "ResultRoom", game.make_room, Vector2(_rect.position.x + 98.0, row))
		_button("Soltar", "yellow", 100.0, "ResultRelease", game.release_fish, Vector2(_rect.end.x - 66.0, row))
	elif ResourceLoader.exists(ALMANAC):
		_book_button(Vector2(_rect.position.x + 44.0, row), "" if legend else id)
		_button("Pescar mais", "green", 196.0, "ResultAgain", game.again, Vector2(_rect.position.x + 182.0, row))
	else:
		_button("Pescar mais", "green", 232.0, "ResultAgain", game.again, Vector2(180.0, row))
	if Motion.reduced:
		_t = 9.0
		_lit = int(out.paws)
	tick(0.0)


## Tocar no cartão adianta tudo.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		_t = maxf(_t, 1.3)
		_lit = int(out.paws)
		accept_event()


## O livro redondo: abre a página dele no almanaque.
func _book_button(center: Vector2, page: String) -> void:
	var button := BagUi.plain_button(func() -> void: game.open_almanac(page))
	button.name = "ResultAlmanac"
	button.custom_minimum_size = Vector2(52, 52)
	button.size = button.custom_minimum_size
	button.position = center - button.size * 0.5
	button.draw.connect(func() -> void:
		button.draw_circle(Vector2(26, 28), 26.0, Color(0.05, 0.03, 0.0, 0.25), true, -1.0, true)
		button.draw_circle(Vector2(26, 26), 26.0, Color("c2780a"), true, -1.0, true)
		button.draw_circle(Vector2(26, 26), 23.0, Color("ffd66b"), true, -1.0, true)
		var icon := LakeArt.tex("book")
		var box := icon.get_size() * (38.0 / maxf(icon.get_width(), icon.get_height()))
		button.draw_texture_rect(icon, Rect2(Vector2(26, 26) - box * 0.5, box), false))
	add_child(button)


## Nó sem desenho só para testes e leitores: o texto do que está pintado.
func _tag(node_name: String, value: String) -> void:
	var node := Control.new()
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.set_meta("text", value)
	add_child(node)


func _name() -> String:
	return str(_data.name) if _data.has("name") else Database.item_name(str(out.fish))


func _number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else ("%.1f" % value).replace(".", ",")


func _button(caption: String, kind: String, width: float, node_name: String, action: Callable, center: Vector2) -> void:
	var button := FrameCard.button(caption, kind, width, node_name, action)
	add_child(button)
	button.reset_size()
	button.position = (center - button.size * 0.5).round()


## Só o que veio deste peixe (os prêmios do almanaque e do desafio vão em linhas próprias).
func _gains() -> String:
	var list: Array[String] = []
	if int(out.qty) > 1:
		list.append("×%d" % int(out.qty))
	if int(out.xp) > 0:
		list.append("+%d XP" % int(out.xp))
	if _own_coins() > 0:
		list.append("+%d" % _own_coins())
	return "  ".join(list)


## Linhas dos prêmios que não são do peixe: [ícone, texto, moedas].
func _extras() -> Array[Array]:
	var rows: Array[Array] = []
	var bands: Array = out.get("almanac", [])
	if not bands.is_empty():
		var names := {"raso": "Raso", "meio": "Meio", "fundo": "Fundo"}
		var which := str(names.get(str(bands[0]), str(bands[0]))) + " completo!" if bands.size() == 1 else "Almanaque completo!"
		rows.append(["book", which, int(LakeFishing.data().rewards.almanac_coins) * bands.size()])
	var challenge: Dictionary = out.get("challenge", {})
	if bool(challenge.get("done_now", false)):
		rows.append(["stamp", "Desafio do dia!", int(LakeFishing.data().challenge.coins)])
	return rows


func _own_coins() -> int:
	var coins := int(out.coins)
	for row in _extras():
		coins -= int(row[2])
	return maxi(0, coins)


func tick(delta: float) -> void:
	_t += delta
	while _lit < int(out.paws) and _t >= float(PAW_AT[_lit]):
		_lit += 1
		Haptics.tap()
	# O peixe entra num salto e depois fica nadando.
	var enter := clampf(_t / 0.45, 0.0, 1.0)
	var k := 1.0 - pow(1.0 - enter, 3.0)
	_fish.position = _rect.position + Vector2(112.0, VIGNETTE.position.y + 84.0 + lerpf(70.0, 0.0, k) - sin(PI * enter) * 24.0)
	_fish.scale = Vector2.ONE * lerpf(0.4, 1.0, k)
	if enter >= 1.0 and not Motion.reduced:
		_fish.position.y += sin(_t * 2.2) * 4.0
	_fish.rotation = lerpf(-0.7, 0.0, k) + (0.0 if Motion.reduced else sin(_t * 1.7) * 0.03)
	_fish.facing = 1.0
	_fish.swim(delta, 70.0 if _t < 1.2 else 30.0, 1.3)
	_art.queue_redraw()
	_front.queue_redraw()


func _box(fill: Color, edge: Color, radius: int, border: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(radius)
	box.shadow_color = Color(0.05, 0.03, 0.0, 0.3)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0, 3)
	return box


func _wrap(text: String, size_px: int, width: float) -> Array[String]:
	var lines: Array[String] = [""]
	for word: String in text.split(" "):
		var trial: String = (lines[lines.size() - 1] + " " + word).strip_edges()
		if lines[lines.size() - 1] != "" and _font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
			lines.append(word)
		else:
			lines[lines.size() - 1] = trial
	return lines


func _wide(text: String, size_px: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x


func _text(node: Control, at: Vector2, text: String, size_px: int, color: Color = INK, outline := 0, outline_color := INK) -> void:
	var pos := Vector2(at.x - _wide(text, size_px) * 0.5, at.y + size_px * 0.35)
	if outline > 0:
		node.draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, outline, outline_color)
	node.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _draw_art() -> void:
	var fade := 1.0 if Motion.reduced else clampf(_t / 0.25, 0.0, 1.0)
	_art.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.08, 0.18, 0.35 * fade))
	# Papel do almanaque, inteiro e com cantos próprios (nove fatias da peça `card`).
	var paper := StyleBoxTexture.new()
	paper.texture = LakeArt.tex("card")
	var margins: Array = LakeArt.meta("card").margins
	paper.texture_margin_left = float(margins[0])
	paper.texture_margin_top = float(margins[1])
	paper.texture_margin_right = float(margins[2])
	paper.texture_margin_bottom = float(margins[3])
	_art.draw_style_box(_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 22, 0), _rect.grow(-4.0))
	_art.draw_set_transform(_rect.position, 0.0, Vector2.ONE * 0.45)
	_art.draw_style_box(paper, Rect2(Vector2.ZERO, _rect.size / 0.45))
	_art.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# A casa dele: a vinheta do habitat.
	var zone := "lendas" if bool(out.get("legend", false)) else str(_data.get("zone", "raso"))
	_art.draw_texture_rect(LakeArt.tex("vignette_" + zone), Rect2(_rect.position + VIGNETTE.position, VIGNETTE.size), false)


func _ribbon(y: float, text: String, fill: Color, icon: Texture2D) -> void:
	var width := _wide(text, 20) + (68.0 if icon != null else 36.0)
	var pop := 1.0
	if not Motion.reduced:
		var k := clampf((_t - 0.25) / 0.2, 0.0, 1.0)
		pop = k * (1.0 + 0.2 * sin(PI * k))
	if pop <= 0.01:
		return
	_front.draw_set_transform(Vector2(180, y), 0.0, Vector2.ONE * pop)
	_front.draw_style_box(_box(fill, Color("7a3c06"), 18, 3), Rect2(-width * 0.5, -18, width, 36))
	if icon != null:
		_front.draw_texture_rect(icon, Rect2(-width * 0.5 + 9, -15, 30, 30), false)
	_text(_front, Vector2(16.0 if icon != null else 0.0, 0.0), text, 20, Color("fff6dc"), 6, Color("5a2c04"))
	_front.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_front() -> void:
	var legend := bool(out.get("legend", false))
	var head := ""
	var fill := Color("ef7d1a")
	var icon: Texture2D = null
	if full:
		head = "Geladeira cheia"
		fill = Color("c0392b")
	elif legend:
		head = "Uma lenda!"
		fill = Color("b8860b")
		icon = LakeArt.tex("trophy")
	elif bool(out.first):
		head = "Novo no almanaque!"
		icon = LakeArt.tex("book")
	elif str(out["class"]) == "giant":
		head = "Gigante!"
	elif str(out["class"]) == "large":
		head = "Grande!"
	elif bool(out.perfect):
		head = "Perfeito!"
		fill = Color("2f9b45")
	var top := _rect.position.y
	var tier := 3 if legend else int(_data.get("rarity", 0))
	var seal := LakeArt.tex("rare_%d" % tier)
	var word := LakeArt.rarity_name(tier)
	var pill := Rect2(_rect.position + VIGNETTE.position + Vector2(5.0, VIGNETTE.size.y - 29.0), Vector2(_wide(word, 14) + 40.0, 24.0))
	_front.draw_style_box(_box(Color("fff3d6"), Color("9a6430"), 12, 2), pill)
	_front.draw_texture_rect(seal, Rect2(pill.position + Vector2(3.0, -2.0), Vector2(28, 28)), false)
	_front.draw_string(_font, pill.position + Vector2(33.0, 17.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	if head != "":
		_ribbon(top + 2.0, head, fill, icon)
	# Balão pequeno ao lado da boca (rabinho embaixo, à esquerda).
	var say := Rect2(_rect.position + BALLOON.position, BALLOON.size)
	_front.draw_texture_rect(LakeArt.tex("speech"), say, false)
	for i in _says.size():
		_text(_front, Vector2(say.get_center().x, say.position.y + say.size.y * 0.42 + (i - (_says.size() - 1) * 0.5) * 15.0), _says[i], 13)
	_draw_name(top + 178.0)
	_draw_size(top + 210.0)
	_draw_paws_and_gains(top + 248.0)
	for index in _extra_rows.size():
		_draw_extra(top + 278.0 + index * 26.0, _extra_rows[index])
	if full:
		# No lugar dos prêmios (que ainda não saíram).
		_text(_front, Vector2(180, top + 278.0), "O peixe espera na linha.", 15, SOFT)


## Uma linha: nome grande e o apelido ao lado.
func _draw_name(y: float) -> void:
	var nick := "voltou à água" if bool(out.get("legend", false)) else str(_data.get("nick", ""))
	var title := _name()
	var px := 24
	while px > 16 and _wide(title, px) + 8.0 + _wide(nick, 15) > WIDTH - 28.0:
		px -= 1
	var width := _wide(title, px) + 8.0 + _wide(nick, 15)
	var x := 180.0 - width * 0.5
	_front.draw_string(_font, Vector2(x, y + 8.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)
	_front.draw_string(_font, Vector2(x + _wide(title, px) + 8.0, y + 8.0), nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, SOFT)


## Uma linha: centímetros, a régua fina e o selo de recorde.
func _draw_size(y: float) -> void:
	var grow := 1.0 if Motion.reduced else clampf((_t - 0.2) / 0.6, 0.0, 1.0)
	grow = 1.0 - pow(1.0 - grow, 2.0)
	var range_cm: Array = _data.cm
	var top_cm := maxf(1.0, float(range_cm[1]))
	var cm := float(out.cm) * grow
	var record := bool(out.record) and not bool(out.first)
	var label := "%s cm" % _number(float(out.cm))
	var label_w := _wide(label, 22)
	var bar_w := 84.0 if record else 120.0
	var width := label_w + 10.0 + bar_w + (84.0 if record else 0.0)
	var x := 180.0 - width * 0.5
	var shown := "%s cm" % _number(snappedf(cm, 0.5) if grow < 1.0 else float(out.cm))
	_text(_front, Vector2(x + label_w * 0.5, y), shown, 22, Color("a9500a"))
	var bar := Rect2(x + label_w + 10.0, y - 6.0, bar_w, 12.0)
	_front.draw_style_box(_box(Color("f3d99a"), Color("9a6430"), 6, 2), bar)
	var fill := (bar.size.x - 6.0) * clampf(cm / top_cm, 0.04, 1.0)
	_front.draw_style_box(_box(Color("ff9a2e"), Color("ff9a2e"), 3, 0), Rect2(bar.position + Vector2(3, 3), Vector2(fill, 6)))
	for i in range(1, 6):
		var tick_x := bar.position.x + bar.size.x * i / 6.0
		_front.draw_line(Vector2(tick_x, bar.position.y + 1), Vector2(tick_x, bar.position.y + 5), Color("9a6430"), 1.0)
	var previous := float(out.previous_cm)
	if previous > 0.0:
		var mark := bar.position.x + 3.0 + (bar.size.x - 6.0) * clampf(previous / top_cm, 0.0, 1.0)
		_front.draw_line(Vector2(mark, bar.position.y - 3), Vector2(mark, bar.end.y + 3), Color("c0392b"), 2.0)
	if record and grow >= 1.0:
		_front.draw_set_transform(Vector2(bar.end.x + 45.0, y), -0.12, Vector2.ONE)
		_front.draw_style_box(_box(Color("e8402f"), Color("7a1a10"), 9, 2), Rect2(-38, -13, 76, 26))
		_text(_front, Vector2.ZERO, "Recorde!", 15, Color.WHITE)
		_front.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Uma linha: as três patinhas e a pílula do que veio deste peixe.
func _draw_paws_and_gains(y: float) -> void:
	var parts: Array[String] = []
	if int(out.qty) > 1:
		parts.append("×%d" % int(out.qty))
	if int(out.xp) > 0:
		parts.append("+%d XP" % int(out.xp))
	if bool(out.get("level_up", false)):
		parts = ["Nível %d!" % int(out.level)]
	var coins := _own_coins()
	if coins > 0:
		parts.append("+%d" % coins)
	var text := "  ".join(parts)
	var pill := 0.0 if full or text == "" else _wide(text, 17) + (24.0 if coins > 0 else 0.0) + 20.0
	var paws_w := 3.0 * 34.0 + 2.0 * 6.0
	var x := 180.0 - (paws_w + (12.0 + pill if pill > 0.0 else 0.0)) * 0.5
	for i in 3:
		var at := Vector2(x + 17.0 + i * 40.0, y)
		var on := i < _lit
		var pop := 1.0
		if on and not Motion.reduced:
			var k := clampf((_t - float(PAW_AT[i])) / 0.2, 0.0, 1.0)
			pop = 1.0 + 0.4 * sin(PI * k)
		var side := 36.0 * pop
		_front.draw_texture_rect(LakeArt.tex("paw_on" if on else "paw_off"), Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false)
	if pill <= 0.0 or _t < 0.9:
		return
	var rect := Rect2(x + paws_w + 12.0, y - 14.0, pill, 28.0)
	_front.draw_style_box(_box(Color("fde6ad"), Color("c2780a"), 14, 2), rect)
	_text(_front, Vector2(rect.get_center().x - (12.0 if coins > 0 else 0.0), y), text, 17)
	if coins > 0:
		_front.draw_texture_rect(load(COIN) as Texture2D, Rect2(rect.end.x - 28.0, y - 10, 20, 20), false)


## Prêmio à parte: o livro (almanaque) ou o selo (desafio), o nome e as moedas.
func _draw_extra(y: float, row: Array) -> void:
	if full or _t < 1.0:
		return
	var caption := "%s  +%d" % [str(row[1]), int(row[2])]
	var width := _wide(caption, 15) + 54.0
	var x := 180.0 - width * 0.5
	_front.draw_style_box(_box(Color.WHITE, Color("d9b97e"), 12, 2), Rect2(x - 6, y - 12, width + 12, 24))
	var icon := LakeArt.tex(str(row[0]))
	var box := icon.get_size() * (24.0 / maxf(icon.get_width(), icon.get_height()))
	_front.draw_texture_rect(icon, Rect2(Vector2(x + 12, y) - box * 0.5, box), false)
	_text(_front, Vector2(x + 28.0 + (width - 52.0) * 0.5, y), caption, 15)
	_front.draw_texture_rect(load(COIN) as Texture2D, Rect2(x + width - 20, y - 9, 18, 18), false)
