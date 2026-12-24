extends Control
## Cartão do peixe, na própria lagoa: o peixe grande pulando, nome e apelido, a fala dele, a régua que cresce, o
## recorde, três patinhas acendendo e "Pescar mais" / "Almanaque". Com a geladeira cheia: abrir espaço ou soltar.
## Nós (testes): `ResultFish`, `ResultName`, `ResultSays`, `ResultCm`, `ResultNew`, `ResultRecord`, `ResultPaws`,
## `ResultGains`, `ResultAgain`, `ResultAlmanac`, `ResultRoom`, `ResultRelease`.

const FONT := "res://assets/fonts/font_wood.tres"
const COIN := "res://assets/sprites/ui/home/step_coin.png"
const PAPER := Color("fff3d6")
const WOOD := Color("9a6430")
const INK := Color("4a2408")
const SOFT := Color("7a5430")
const SUN := Color("ffd93b")
const ALMANAC := "res://scripts/ui/fish_almanac.gd"
const PAW_AT := [0.95, 1.2, 1.45]
## O balão do almanaque (rabinho embaixo, virado para a boca do peixe) e a posição dele no cartão.
const SPEECH := Rect2(52.0, 122.0, 204.0, 96.0)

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
var _top := 0.0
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
	_top = maxf(0.0, (height_u - 780.0) * 0.5)
	var id := str(out.fish)
	var legend := bool(out.get("legend", false))
	_data = Database.fishing.legends[id] if legend else Database.fishing.fish[id]
	_art = Control.new()
	_art.name = "Art"
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	add_child(_art)
	_fish = LakeFishView.new(id, clampf(168.0 + float(out.cm) * 0.5, 172.0, 222.0))
	_fish.name = "ResultFish"
	add_child(_fish)
	_front = Control.new()
	_front.name = "Front"
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	add_child(_front)
	_says = _wrap(str(_data.says), 16, 160.0)
	_tag("ResultName", _name())
	_tag("ResultSays", str(_data.says))
	_tag("ResultCm", "%s cm" % _number(float(out.cm)))
	if bool(out.first) and not full and not legend:
		_tag("ResultNew", "Novo no almanaque!")
	if bool(out.record) and not bool(out.first):
		_tag("ResultRecord", "Recorde!")
	_tag("ResultPaws", str(out.paws))
	_tag("ResultGains", _gains())
	if full:
		_button("Abrir espaço", "green", 216.0, "ResultRoom", game.make_room, 606.0)
		_button("Soltar", "yellow", 160.0, "ResultRelease", game.release_fish, 668.0)
	else:
		_button("Pescar mais", "green", 232.0, "ResultAgain", game.again, 626.0)
		if ResourceLoader.exists(ALMANAC):
			_button("Almanaque", "yellow", 176.0, "ResultAlmanac", func() -> void: game.open_almanac("" if legend else id), 684.0)
	if Motion.reduced:
		_t = 9.0
		_lit = 3
	tick(0.0)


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


func _button(caption: String, kind: String, width: float, node_name: String, action: Callable, y: float) -> void:
	var button := FrameCard.button(caption, kind, width, node_name, action)
	add_child(button)
	button.reset_size()
	button.position = Vector2(180.0 - button.size.x * 0.5, _top + y)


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
	var enter := clampf(_t / 0.5, 0.0, 1.0)
	var k := 1.0 - pow(1.0 - enter, 3.0)
	_fish.position = Vector2(174.0, _top + 262.0 + lerpf(150.0, 0.0, k) - sin(PI * enter) * 46.0)
	if enter >= 1.0 and not Motion.reduced:
		_fish.position.y += sin(_t * 2.2) * 5.0
	_fish.rotation = lerpf(-0.7, 0.0, k) + (0.0 if Motion.reduced else sin(_t * 1.7) * 0.03)
	_fish.facing = 1.0
	_fish.swim(delta, 70.0 if _t < 1.4 else 30.0, 1.3)
	_art.queue_redraw()
	_front.queue_redraw()


func _box(fill: Color, edge: Color, radius: int, border: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(radius)
	box.shadow_color = Color(0.05, 0.03, 0.0, 0.3)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0, 4)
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


func _text(node: Control, at: Vector2, text: String, size_px: int, color: Color = INK, outline := 0, outline_color := INK) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var pos := Vector2(at.x - width * 0.5, at.y + size_px * 0.35)
	if outline > 0:
		node.draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, outline, outline_color)
	node.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _draw_art() -> void:
	var fade := 1.0 if Motion.reduced else clampf(_t / 0.25, 0.0, 1.0)
	_art.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.08, 0.18, 0.62 * fade))
	# A página do livro, como no almanaque.
	var page := LakeArt.tex("page")
	_art.draw_texture_rect(page, Rect2(12, _top + 92, 336, 660), false)
	# A casa dele: a vinheta do habitat.
	var zone := "lendas" if bool(out.get("legend", false)) else str(_data.get("zone", "raso"))
	var vignette := LakeArt.tex("vignette_" + zone)
	_art.draw_texture_rect(vignette, Rect2(30, _top + 116, 300, 196), false)


func _ribbon(y: float, text: String, fill: Color, icon: Texture2D) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + (78.0 if icon != null else 40.0)
	var pop := 1.0
	if not Motion.reduced:
		var k := clampf((_t - 0.35) / 0.2, 0.0, 1.0)
		pop = k * (1.0 + 0.2 * sin(PI * k))
	if pop <= 0.01:
		return
	_front.draw_set_transform(Vector2(180, y), 0.0, Vector2.ONE * pop)
	_front.draw_style_box(_box(fill, Color("7a3c06"), 20, 3), Rect2(-width * 0.5, -22, width, 44))
	if icon != null:
		_front.draw_texture_rect(icon, Rect2(-width * 0.5 + 10, -18, 36, 36), false)
	_text(_front, Vector2(18.0 if icon != null else 0.0, 0.0), text, 24, Color("fff6dc"), 6, Color("5a2c04"))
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
	if head != "":
		_ribbon(_top + 100, head, fill, icon)
	_text(_front, Vector2(180, _top + 330), _name(), 30)
	var nick := "voltou para a água" if legend else str(_data.get("nick", ""))
	_text(_front, Vector2(180, _top + 357), nick, 17, SOFT)
	# Balão da fala, espelhado para o rabinho descer até a boca.
	var say := Rect2(SPEECH.position + Vector2(0.0, _top), SPEECH.size)
	_front.draw_set_transform(Vector2(say.end.x, say.position.y), 0.0, Vector2(-1.0, 1.0))
	_front.draw_texture_rect(LakeArt.tex("speech"), Rect2(Vector2.ZERO, say.size), false)
	_front.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in _says.size():
		_text(_front, Vector2(say.get_center().x, say.position.y + say.size.y * 0.42 + (i - (_says.size() - 1) * 0.5) * 18.0), _says[i], 16)
	_draw_ruler(_top + 374)
	_draw_paws(_top + 494)
	_draw_gains(_top + 541)
	if full:
		_text(_front, Vector2(180, _top + 545), "O peixe espera na linha.", 17, SOFT)


func _draw_ruler(y: float) -> void:
	var ruler := LakeArt.tex("ruler")
	var rect := Rect2(34, y + 34, 292, 31)
	_front.draw_texture_rect(ruler, rect, false)
	var meta := LakeArt.meta("ruler")
	var first := rect.position.x + rect.size.x * float(meta.first_tick) / 944.0
	var last := rect.position.x + rect.size.x * float(meta.last_tick) / 944.0
	var grow := 1.0 if Motion.reduced else clampf((_t - 0.35) / 0.65, 0.0, 1.0)
	grow = 1.0 - pow(1.0 - grow, 2.0)
	var range_cm: Array = _data.cm
	var top_cm := float(range_cm[1])
	var cm := float(out.cm) * grow
	var at := lerpf(first, last, clampf(cm / maxf(1.0, top_cm), 0.0, 1.0))
	_front.draw_style_box(_box(Color("ff9a2e"), Color("8a4a06"), 6, 2), Rect2(first - 3, rect.position.y + 3, at - first + 6, 11))
	var previous := float(out.previous_cm)
	if previous > 0.0:
		var mark := lerpf(first, last, clampf(previous / maxf(1.0, top_cm), 0.0, 1.0))
		_front.draw_line(Vector2(mark, rect.position.y - 4), Vector2(mark, rect.end.y), Color("c0392b"), 2.5)
	_text(_front, Vector2(180, y + 12), "%s cm" % _number(snappedf(cm, 0.5) if grow < 1.0 else float(out.cm)), 34, Color("a9500a"), 5, Color.WHITE)
	if bool(out.record) and not bool(out.first) and grow >= 1.0:
		_front.draw_set_transform(Vector2(288, y + 10), -0.18, Vector2.ONE)
		_front.draw_style_box(_box(Color("e8402f"), Color("7a1a10"), 10, 2), Rect2(-42, -15, 84, 30))
		_text(_front, Vector2.ZERO, "Recorde!", 17, Color.WHITE)
		_front.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_paws(y: float) -> void:
	var names := ["fisgada", "nós", "rede"]
	for i in 3:
		var at := Vector2(180 + (i - 1) * 68.0, y)
		var on := i < _lit
		var pop := 1.0
		if on and not Motion.reduced:
			var k := clampf((_t - float(PAW_AT[i])) / 0.22, 0.0, 1.0)
			pop = 1.0 + 0.45 * sin(PI * k)
		var side := 50.0 * pop
		_front.draw_texture_rect(LakeArt.tex("paw_on" if on else "paw_off"), Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false)
	# A terceira patinha é a soma das três: mostra o que faltou.
	if int(out.paws) == 3 and _lit >= 3:
		for i in 3:
			var spark := LakeArt.tex("spark")
			var beat := 0.0 if Motion.reduced else sin(_t * 6.0 + i)
			_front.draw_texture_rect(spark, Rect2(Vector2(68 + i * 112.0, y - 34.0 + beat * 4.0), Vector2(22, 22)), false, SUN)
	names.clear()


func _draw_gains(y: float) -> void:
	if full or _t < 1.0:
		return
	var text := "+%d XP" % int(out.xp) if int(out.xp) > 0 else ""
	if bool(out.get("level_up", false)):
		text = "Nível %d!  %s" % [int(out.level), text]
	var many := "×%d" % int(out.qty) if int(out.qty) > 1 else ""
	var coins := _own_coins()
	if coins > 0:
		text += "  +%d" % coins
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + (26.0 if coins > 0 else 0.0)
	var extra := _font.get_string_size(many, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 44.0 if many != "" else 0.0
	var total := width + extra
	if total > 0.0:
		_front.draw_style_box(_box(Color("fde6ad"), Color("c2780a"), 15, 2), Rect2(180 - total * 0.5 - 14, y - 15, total + 28, 30))
		var x := 180.0 - total * 0.5
		if many != "":
			# Vieram dois: o peixe e a conta, sem deixar o "x2" solto.
			var icon := LakeArt.tex(LakeArt.fish_piece(str(out.fish)))
			var box := icon.get_size() * (34.0 / icon.get_width())
			_front.draw_texture_rect(icon, Rect2(Vector2(x, y - box.y * 0.5), box), false)
			_text(_front, Vector2(x + 36.0 + (extra - 44.0) * 0.5, y), many, 20)
			x += extra
		_text(_front, Vector2(x + (width - (26.0 if coins > 0 else 0.0)) * 0.5, y), text, 20)
		if coins > 0:
			_front.draw_texture_rect(load(COIN) as Texture2D, Rect2(x + width - 23, y - 12, 24, 24), false)
	var rows := _extras()
	for index in rows.size():
		_draw_extra(y + 31.0 + index * 29.0, rows[index])


## Prêmio à parte: o livro (almanaque) ou o selo (desafio), o nome e as moedas.
func _draw_extra(y: float, row: Array) -> void:
	var caption := "%s  +%d" % [str(row[1]), int(row[2])]
	var width := _font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 58.0
	var x := 180.0 - width * 0.5
	_front.draw_style_box(_box(Color.WHITE, Color("d9b97e"), 13, 2), Rect2(x - 8, y - 13, width + 16, 26))
	var icon := LakeArt.tex(str(row[0]))
	var box := icon.get_size() * (28.0 / maxf(icon.get_width(), icon.get_height()))
	_front.draw_texture_rect(icon, Rect2(Vector2(x + 14, y) - box * 0.5, box), false)
	_text(_front, Vector2(x + 32.0 + (width - 58.0) * 0.5, y), caption, 17)
	_front.draw_texture_rect(load(COIN) as Texture2D, Rect2(x + width - 22, y - 10, 20, 20), false)
