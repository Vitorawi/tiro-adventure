extends Control
## Cartão do fim, compacto, na própria lagoa (o Tiro no deque continua à vista). "Pegou!": faixa mordendo a
## borda, o peixe nadando na vinheta com a fala num balão, nome e apelido, tamanho com régua fina e recorde, três
## patinhas + ganhos, prêmios à parte e uma linha de botões (almanaque redondo, "De novo" e "Continuar"). Tocar adianta.
## "Cará escapou!", no mesmo molde: o peixe indo embora, o motivo com a patinha da cor, a ajuda sugerida e os mesmos botões.
## Com a geladeira cheia: "Abrir espaço" ou "Soltar". O X da lagoa fica por cima (é do `LakeGame`).
## Nós (testes): `ResultCard`, `ResultFish`, `ResultName`, `ResultSays`, `ResultCm`, `ResultNew`, `ResultRecord`,
## `ResultPaws`, `ResultGains`, `ResultAgain`, `ResultMap` (Continuar), `ResultAlmanac`, `ResultRoom`, `ResultRelease`, `ResultStreak`, `ResultWhy`,
## `ResultTry`, `ResultXp`, `ResultCoins`.

const COIN := "res://assets/sprites/ui/home/step_coin.png"
const ALMANAC := "res://scripts/ui/fish_almanac.gd"
const PAW_AT := [0.6, 0.78, 0.96]
const WATER_H := 132.0
const FIRST_FISH := "Seu primeiro peixe! Eu sabia!"  ## a vovó, na primeira pescaria
const BLUE := Color("2b8fd6")
const BLUE_EDGE := Color("123f63")
const TRY_FILL := Color("eaf7d4")
const TRY_EDGE := Color("2f6a12")
const STAR_EDGE := Color("9a6430")
const BOOK := 52.0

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


func setup(p_game: LakeGame, p_out: Dictionary) -> void:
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
	_veil()
	if not bool(out.caught):
		_build_escape(id, legend)
		return
	var extras: Array[Array] = []
	if not full:
		extras = _extras()
	var tall := WATER_H + 122.0 + extras.size() * 36.0 + (26.0 if full else 0.0) + 56.0
	var body := _open(_head(), tall)
	var first_ever := game.tutorial
	_scene_top(body, id, legend, FIRST_FISH if first_ever else str(_data.says), clampf(112.0 + float(out.cm) * 0.3, 116.0, 148.0))
	if first_ever:
		var face := TextureRect.new()
		face.texture = ProgressionUi.npc_portrait("bloblo")
		var frame := StepCardUi.portrait_frame(face, 46.0, "ResultGranny")
		frame.position = Vector2(_width - 50.0, 76.0)
		frame.size = Vector2(46, 46)
		body.add_child(frame)
	elif int(out.streak) >= 2:
		_streak(body)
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
		_book_and_again(body, "" if legend else id, row_y)
	else:
		_button(body, "Pescar de novo", "green", 232.0, "ResultAgain", game.again, Vector2(_width * 0.5, row_y))
	if bool(out.first) and not full and not legend:
		_tag("ResultNew", "Novo no almanaque!")
	if Motion.reduced:
		_t = 9.0
		_lit = int(out.paws)
		_show_paws()
	tick(0.0)


func _veil() -> void:
	FrameCard.dim(self).gui_input.connect(_gui_input)


func _open(title_text: String, tall: float) -> Control:
	_window = LakeWindow.open(self, title_text, tall, Callable(), false)
	_window.name = "ResultCard"
	var title := _window.find_child("RibbonTitle", true, false) as Label
	if title != null and title.text.length() > 14:
		title.position.y += 3.0  # letra menor: desce para o meio da placa
	_window.gui_input.connect(_gui_input)
	# A faixa do meio da moldura é curta: com mipmap a madeira dos lados vira um borrão.
	var art := _window.get_node_or_null("Art") as Control
	if art != null:
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Logo abaixo da linha d'água (o Tiro no deque fica à vista), sem sair da tela.
	var under := game.to_screen(Vector2(0.0, game.scene.surface)).y - game.global_position.y - 40.0
	_window.position.y = roundf(minf(maxf(_window.position.y, under), size.y - _window.size.y - 24.0))
	_window.position.x -= game.global_position.x
	_width = FrameCard.inner_width()
	return _window.body


## A vinheta com o peixe, a fala dele e a raridade.
func _scene_top(body: Control, id: String, legend: bool, says: String, length: float) -> void:
	LakeWindow.water(body, Rect2(0, 0, _width, WATER_H), "lendas" if legend else str(_data.get("zone", "raso")))
	_fish = LakeFishView.new(id, length)
	_fish.name = "ResultFish"
	body.add_child(_fish)
	_home = Vector2(_width * 0.34, 72.0)
	var say := Rect2(_width - 128.0, 8.0, 120.0, 64.0)
	LakeWindow.card(body, say)
	LakeWindow.txt(body, says, say.grow_individual(-7, -5, -7, -5), 13, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 3,
			"ResultSays")
	_rarity(body, 3 if legend else int(_data.get("rarity", 0)))


## "3 seguidos", pílula azul no canto da água.
func _streak(body: Control) -> void:
	var word := "%d seguidos" % int(out.streak)
	var wide := FrameCard.text_w(word, 14) + 22.0
	var pill := _flat(body, Rect2(_width - 10.0 - wide, WATER_H - 32.0, wide, 24.0), BLUE, BLUE_EDGE, 12)
	pill.name = "ResultStreak"
	LakeWindow.txt(pill, word, Rect2(0, 0, wide, 23), 14, LakePen.CREAM, HORIZONTAL_ALIGNMENT_CENTER)


func _flat(parent: Control, rect: Rect2, fill: Color, edge: Color, radius: int) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	panel.add_theme_stylebox_override("panel", style)
	panel.position = rect.position
	panel.size = rect.size
	parent.add_child(panel)
	return panel


func _build_escape(id: String, legend: bool) -> void:
	var help := str(out.get("help", ""))
	var who := _name() + " escapou!"
	var body := _open(who if who.length() <= 19 else "Escapou!", WATER_H + 54.0 + (74.0 if help != "" else 0.0) + (38.0 if int(out.get("xp", 0)) > 0 else 0.0) + 62.0)
	_scene_top(body, id, legend, str(_data.says), 120.0)
	_home = Vector2(_width * 0.32, 66.0)
	# O motivo, com a patinha da cor certa.
	var why := str(out.get("why", ""))
	var reason := str(GameState.LAKE_WHY.get(why, "Ele fugiu"))
	var text_w := minf(FrameCard.text_w(reason, 16) + 4.0, _width - 46.0)
	var x := roundf((_width - 46.0 - text_w) * 0.5)
	LakeWindow.pic(body, LakeArt.tex("duel_paw_red" if why == "red" else "hold"), Vector2(x + 19.0, WATER_H + 28.0), Vector2(38, 38))
	LakeWindow.txt(body, reason, Rect2(x + 46.0, WATER_H + 8.0, text_w, 40), 16, CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 2, "ResultWhy")
	var y := WATER_H + 54.0
	if help != "":
		_suggestion(body, help, y)
		y += 74.0
	var xp := int(out.get("xp", 0))
	if xp > 0:
		_center(body, _xp_pill(xp, "ResultXp"), y + 17.0)
		y += 38.0
	if ResourceLoader.exists(ALMANAC):
		_book_and_again(body, "" if legend else id, y + 32.0)
	else:
		_button(body, "Tentar de novo", "green", 232.0, "ResultAgain", game.again, Vector2(_width * 0.5, y + 32.0))
	if Motion.reduced:
		_t = 9.0
	tick(0.0)


## "Tente com: <ajuda>": o cartão de papel que já leva a ajuda.
func _suggestion(body: Control, help: String, y: float) -> void:
	var rect := Rect2(0, y, _width, 66)
	_flat(body, rect, TRY_FILL, TRY_EDGE, 14)
	LakeWindow.pic(body, LakeArt.tex("piece_" + help), rect.position + Vector2(28, 33), Vector2(40, 48))
	var text_w := _width - 58.0
	var says := str(LakeFishing.data().helps[help].text)
	var two := FrameCard.text_w(says, 14) > text_w
	LakeWindow.txt(body, "Tente com: " + str(Database.fishing.pieces[help].name), Rect2(52, y + (5.0 if two else 10.0), text_w, 22), 16, CookV2.INK)
	LakeWindow.txt(body, says, Rect2(52, y + (27.0 if two else 34.0), text_w, 34 if two else 20), 14, LakeWindow.SOFT, HORIZONTAL_ALIGNMENT_LEFT, 2 if two else 1)
	var button := BagUi.plain_button(game.again.bind(help))
	button.name = "ResultTry"
	button.position = rect.position
	button.size = rect.size
	body.add_child(button)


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
	var title := _name() + (" ×%d" % int(out.qty) if int(out.qty) > 1 else "")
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


## As três patinhas e as pílulas do que veio deste peixe.
func _paw_row(body: Control, y: float) -> void:
	var holder := Control.new()
	holder.name = "ResultPaws"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(holder)
	var gains: HBoxContainer = null
	if not full and (int(out.xp) > 0 or _own_coins() > 0):
		gains = UiKit.hbox(4)
		gains.name = "ResultGains"
		gains.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if int(out.xp) > 0:
			gains.add_child(_xp_pill(int(out.xp), "ResultXp"))
		if _own_coins() > 0:
			gains.add_child(_small_pill("+%d" % _own_coins(), load(COIN) as Texture2D, "ResultCoins"))
		body.add_child(gains)
		gains.reset_size()
		_late.append(gains)
	var paws_w := 118.0
	var x := (_width - paws_w - (8.0 + gains.size.x if gains != null else 0.0)) * 0.5
	for i in 3:
		var paw := LakeWindow.pic(holder, LakeArt.tex("paw_off"), Vector2(x + 18.0 + i * 41.0, y + 18.0), Vector2(36, 36))
		paw.pivot_offset = paw.size * 0.5
		_paws.append(paw)
	if gains != null:
		gains.position = Vector2(x + paws_w + 8.0, y + 18.0 - gains.size.y * 0.5).round()


## Pílula pequena: ícone + número.
func _small_pill(value: String, icon: Texture2D, node_name: String) -> PanelContainer:
	var pill := FrameCard.pill(value, icon, "neutral", node_name, Callable(), 16)
	pill.add_theme_stylebox_override("panel", FrameCard.style("pill_neutral", 0.5, 38, 9.0, 2.0))
	pill.custom_minimum_size.y = 34.0
	if icon != null:
		(pill.get_node("Row").get_child(0) as Control).custom_minimum_size = Vector2(22, 22)
	return pill


## O XP é a estrela do "Nv." do HUD, sem a palavra.
func _xp_pill(xp: int, node_name: String) -> PanelContainer:
	var pill := _small_pill("+%d" % xp, null, node_name)
	var star := Control.new()
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.custom_minimum_size = Vector2(22, 22)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star.draw.connect(func() -> void:
		var points := PackedVector2Array()
		for i in 10:
			points.append(Vector2(11.0, 12.0) + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * (11.0 if i % 2 == 0 else 5.3))
		star.draw_colored_polygon(points, LakePen.SUN)
		points.append(points[0])
		star.draw_polyline(points, STAR_EDGE, 1.8, true))
	var row := pill.get_node("Row")
	row.add_child(star)
	row.move_child(star, 0)
	return pill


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


## O livro, "De novo" e "Continuar" (o verde, que leva ao mapa ou fecha a lagoa), centrados juntos no miolo.
func _book_and_again(body: Control, page: String, y: float) -> void:
	var left := 104.0
	var right := minf(150.0, _width - BOOK - left - 14.0)
	var x := roundf((_width - BOOK - left - right - 14.0) * 0.5)
	_book_button(body, Vector2(x + BOOK * 0.5, y), page)
	x += BOOK + 7.0
	_button(body, "De novo", "yellow", left, "ResultAgain", game.again, Vector2(x + left * 0.5, y))
	_button(body, "Continuar", "green", right, "ResultMap", game.go_on, Vector2(x + left + 7.0 + right * 0.5, y))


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


## Só as moedas deste peixe (as do almanaque e do desafio vão em linhas próprias).
func _own_coins() -> int:
	var coins := int(out.coins)
	for row in _extras():
		coins -= int(row[2])
	return maxi(0, coins)


func tick(delta: float) -> void:
	_t += delta
	if _fish != null and not bool(out.caught):
		# Indo embora, de costas para o balão: entra e sai de leve.
		var away := 0.0 if Motion.reduced else sin(_t * 1.1)
		_fish.position = _home + Vector2(-away * 18.0, 0.0 if Motion.reduced else sin(_t * 2.2) * 3.0)
		_fish.scale = Vector2(-1.0, 1.0) * (1.0 - 0.06 * away)
		_fish.facing = -1.0
		_fish.swim(delta, 40.0)
		return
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
