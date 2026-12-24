extends Control
## Cartão do peixe, compacto, na própria lagoa (o Tiro comemorando no deque continua à vista): faixa mordendo a
## borda, o peixe nadando na vinheta com a fala num balão, nome e apelido, tamanho com régua fina e recorde, três
## patinhas + ganhos, prêmios à parte e uma linha de botões (almanaque redondo + "Pescar mais"). Tocar adianta.
## Com a geladeira cheia: "Abrir espaço" ou "Soltar". O X da lagoa fica por cima (é do `LakeGame`).
## Nós (testes): `ResultCard`, `ResultFish`, `ResultName`, `ResultSays`, `ResultCm`, `ResultNew`, `ResultRecord`,
## `ResultPaws`, `ResultGains`, `ResultAgain`, `ResultAlmanac`, `ResultRoom`, `ResultRelease`.

const COIN := "res://assets/sprites/ui/home/step_coin.png"
const ALMANAC := "res://scripts/ui/fish_almanac.gd"
const PAW_AT := [0.6, 0.78, 0.96]
const WATER_H := 132.0

var game: LakeGame
var out: Dictionary = {}
var full := false
var _window: FrameCard
var _fish: LakeFishView
var _bar: Control
var _record: Control
var _paws: Array[TextureRect] = []
var _late: Array[Control] = []  ## ganhos e prêmios que entram depois das patinhas
var _home := Vector2.ZERO
var _width := 340.0
var _t := 0.0
var _lit := 0
var _data: Dictionary = {}


func setup(p_game: LakeGame, p_out: Dictionary, _k: float, height_u: float) -> void:
	game = p_game
	out = p_out
	full = str(out.get("full", "")) != ""
	position = Vector2.ZERO
	size = game.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var id := str(out.fish)
	var legend := bool(out.get("legend", false))
	_data = Database.fishing.legends[id] if legend else Database.fishing.fish[id]
	var dim := FrameCard.dim(self)
	dim.gui_input.connect(_gui_input)
	var extras: Array[Array] = []
	if not full:
		extras = _extras()
	var tall := WATER_H + 122.0 + extras.size() * 36.0 + (26.0 if full else 0.0) + 56.0
	_window = LakeWindow.open(self, _head(), tall, Callable(), false)
	_window.name = "ResultCard"
	var title := _window.find_child("RibbonTitle", true, false) as Label
	if title != null and title.text.length() > 14:
		title.position.y += 3.0  # letra menor: desce para o meio da placa
	_window.gui_input.connect(_gui_input)
	# Logo abaixo da linha d'água (o Tiro no deque fica à vista), sem sair da tela.
	var under := LakeStage.surface_for(height_u) * (size.x / 360.0) - 40.0
	_window.position.y = roundf(minf(maxf(_window.position.y, under), size.y - _window.size.y - 24.0))
	_window.position.x -= game.global_position.x
	var body := _window.body
	_width = FrameCard.inner_width()
	var zone := "lendas" if legend else str(_data.get("zone", "raso"))
	LakeWindow.water(body, Rect2(0, 0, _width, WATER_H), zone)
	_fish = LakeFishView.new(id, clampf(112.0 + float(out.cm) * 0.3, 116.0, 148.0))
	_fish.name = "ResultFish"
	body.add_child(_fish)
	_home = Vector2(_width * 0.34, 72.0)
	# A fala dele, num cartãozinho.
	var say := Rect2(_width - 128.0, 8.0, 120.0, 64.0)
	LakeWindow.card(body, say)
	LakeWindow.txt(body, str(_data.says), say.grow_individual(-7, -5, -7, -5), 13, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 3,
			"ResultSays")
	_rarity(body, 3 if legend else int(_data.get("rarity", 0)))
	_name_row(body, WATER_H + 6.0)
	_size_row(body, WATER_H + 40.0)
	_paw_row(body, WATER_H + 78.0)
	var y := WATER_H + 122.0
	for row: Array in extras:
		var pill := FrameCard.pill("%s  +%d" % [str(row[1]), int(row[2])], load(COIN) as Texture2D, "gold", "", Callable(), 15)
		_center(body, pill, y + 16.0)
		_late.append(pill)
		y += 36.0
	if full:
		LakeWindow.txt(body, "O peixe espera na linha.", Rect2(0, y, _width, 22), 15, LakeWindow.SOFT, HORIZONTAL_ALIGNMENT_CENTER)
		y += 26.0
	var row_y := y + 30.0
	if full:
		_button(body, "Abrir espaço", "green", 172.0, "ResultRoom", game.make_room, Vector2(_width * 0.5 - 62.0, row_y))
		_button(body, "Soltar", "yellow", 108.0, "ResultRelease", game.release_fish, Vector2(_width * 0.5 + 88.0, row_y))
	elif ResourceLoader.exists(ALMANAC):
		_book_button(body, Vector2(30.0, row_y), "" if legend else id)
		_button(body, "Pescar mais", "green", 210.0, "ResultAgain", game.again, Vector2(_width * 0.5 + 30.0, row_y))
	else:
		_button(body, "Pescar mais", "green", 232.0, "ResultAgain", game.again, Vector2(_width * 0.5, row_y))
	if bool(out.first) and not full and not legend:
		_tag("ResultNew", "Novo no almanaque!")
	if Motion.reduced:
		_t = 9.0
		_lit = int(out.paws)
		_show_paws()
	tick(0.0)


func _head() -> String:
	if full:
		return "Geladeira cheia"
	if bool(out.get("legend", false)):
		return "Uma lenda!"
	if bool(out.first):
		return "Novo no almanaque!"
	match str(out["class"]):
		"giant":
			return "Gigante!"
		"large":
			return "Grande!"
	return "Perfeito!" if bool(out.perfect) else "Pegou!"


func _rarity(body: Control, tier: int) -> void:
	var word := LakeArt.rarity_name(tier)
	var wide := FrameCard.text_w(word, 13) + 40.0
	CookV2.box(body, "pill_neutral", Rect2(10, WATER_H - 32.0, wide, 24), 38, 0.3)
	LakeWindow.pic(body, LakeArt.tex("rare_%d" % tier), Vector2(24, WATER_H - 21.0), Vector2(26, 26))
	LakeWindow.txt(body, word, Rect2(39, WATER_H - 32.0, wide - 34.0, 23), 13)


## Nome grande e o apelido ao lado.
func _name_row(body: Control, y: float) -> void:
	var nick := "voltou à água" if bool(out.get("legend", false)) else str(_data.get("nick", ""))
	var title := _name()
	var px := 22
	while px > 16 and FrameCard.text_w(title, px) + 8.0 + FrameCard.text_w(nick, 14) > _width:
		px -= 1
	var title_w := FrameCard.text_w(title, px) + 2.0
	var nick_w := FrameCard.text_w(nick, 14) + 2.0
	var x := maxf(0.0, (_width - title_w - nick_w - 8.0) * 0.5)
	LakeWindow.txt(body, title, Rect2(x, y, title_w, 30), px, CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 1, "ResultName")
	LakeWindow.txt(body, nick, Rect2(x + title_w + 8.0, y + 3.0, nick_w, 26), 14, LakeWindow.SOFT)


## Centímetros, a régua fina e o selo de recorde.
func _size_row(body: Control, y: float) -> void:
	var record := bool(out.record) and not bool(out.first)
	var label := "%s cm" % _number(float(out.cm))
	var label_w := FrameCard.text_w(label, 22) + 4.0
	var bar_w := 90.0 if record else 130.0
	var width := label_w + 10.0 + bar_w + (96.0 if record else 0.0)
	var x := (_width - width) * 0.5
	LakeWindow.txt(body, label, Rect2(x, y, label_w, 30), 22, Color("a9500a"), HORIZONTAL_ALIGNMENT_LEFT, 1, "ResultCm")
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.position = Vector2(x + label_w + 10.0, y + 9.0)
	_bar.size = Vector2(bar_w, 12)
	_bar.draw.connect(_draw_bar)
	body.add_child(_bar)
	if record:
		_record = FrameCard.pill("Recorde!", null, "gold", "ResultRecord", Callable(), 14)
		body.add_child(_record)
		_record.reset_size()
		_record.position = Vector2(_bar.position.x + bar_w + 10.0, y + 15.0 - _record.size.y * 0.5)


func _draw_bar() -> void:
	var grow := 1.0 if Motion.reduced else clampf((_t - 0.2) / 0.6, 0.0, 1.0)
	grow = 1.0 - pow(1.0 - grow, 2.0)
	var top_cm := maxf(1.0, float((_data.cm as Array)[1]))
	var w := _bar.size.x
	_bar.draw_rect(Rect2(0, 0, w, 12), Color("9a6430"))
	_bar.draw_rect(Rect2(2, 2, w - 4.0, 8), Color("f3d99a"))
	_bar.draw_rect(Rect2(2, 2, (w - 4.0) * clampf(float(out.cm) * grow / top_cm, 0.04, 1.0), 8), Color("ff9a2e"))
	var previous := float(out.previous_cm)
	if previous > 0.0:
		var mark := 2.0 + (w - 4.0) * clampf(previous / top_cm, 0.0, 1.0)
		_bar.draw_line(Vector2(mark, -3), Vector2(mark, 15), Color("c0392b"), 2.0)


## As três patinhas e a pílula do que veio deste peixe.
func _paw_row(body: Control, y: float) -> void:
	var holder := Control.new()
	holder.name = "ResultPaws"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(holder)
	var gains := _gains()
	var coins := _own_coins()
	var pill: Control = null
	if not full and gains != "":
		pill = FrameCard.pill(gains, load(COIN) as Texture2D if coins > 0 else null, "neutral", "ResultGains", Callable(), 16)
		body.add_child(pill)
		pill.reset_size()
		_late.append(pill)
	var paws_w := 120.0
	var x := (_width - paws_w - (10.0 + pill.size.x if pill != null else 0.0)) * 0.5
	for i in 3:
		var paw := LakeWindow.pic(holder, LakeArt.tex("paw_off"), Vector2(x + 18.0 + i * 41.0, y + 18.0), Vector2(36, 36))
		paw.pivot_offset = paw.size * 0.5
		_paws.append(paw)
	if pill != null:
		pill.position = Vector2(x + paws_w + 10.0, y + 18.0 - pill.size.y * 0.5)


func _center(body: Control, node: Control, y: float) -> void:
	body.add_child(node)
	node.reset_size()
	node.position = Vector2((_width - node.size.x) * 0.5, y - node.size.y * 0.5)


func _show_paws() -> void:
	for i in _paws.size():
		_paws[i].texture = LakeArt.tex("paw_on" if i < _lit else "paw_off")


## Tocar no cartão adianta tudo.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		_t = maxf(_t, 1.3)
		_lit = int(out.paws)
		_show_paws()
		accept_event()


## O livro redondo: abre a página dele no almanaque.
func _book_button(body: Control, center: Vector2, page: String) -> void:
	var button := BagUi.plain_button(func() -> void: game.open_almanac(page))
	button.name = "ResultAlmanac"
	button.size = Vector2(52, 52)
	button.position = center - button.size * 0.5
	CookV2.contained(button, "tab", button.size * 0.5, 50.0)
	LakeWindow.pic(button, LakeArt.tex("book"), button.size * 0.5, Vector2(36, 36))
	body.add_child(button)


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


func _button(body: Control, caption: String, kind: String, width: float, node_name: String, action: Callable, center: Vector2) -> void:
	var button := FrameCard.button(caption, kind, width, node_name, action)
	body.add_child(button)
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
	_show_paws()
	for i in _paws.size():
		var k := clampf((_t - float(PAW_AT[i])) / 0.2, 0.0, 1.0)
		_paws[i].scale = Vector2.ONE * (1.0 + (0.4 * sin(PI * k) if i < _lit and not Motion.reduced else 0.0))
	for node in _late:
		node.modulate.a = 1.0 if _t >= 0.9 else 0.0
	if _record != null:
		_record.visible = _t >= 0.8
	# O peixe entra num salto e depois fica nadando.
	var enter := clampf(_t / 0.45, 0.0, 1.0)
	var k := 1.0 - pow(1.0 - enter, 3.0)
	_fish.position = _home + Vector2(0.0, lerpf(70.0, 0.0, k) - sin(PI * enter) * 20.0)
	_fish.scale = Vector2.ONE * lerpf(0.4, 1.0, k)
	if enter >= 1.0 and not Motion.reduced:
		_fish.position.y += sin(_t * 2.2) * 3.0
	_fish.rotation = lerpf(-0.7, 0.0, k) + (0.0 if Motion.reduced else sin(_t * 1.7) * 0.03)
	_fish.facing = 1.0
	_fish.swim(delta, 70.0 if _t < 1.2 else 30.0, 1.3)
	_bar.queue_redraw()
