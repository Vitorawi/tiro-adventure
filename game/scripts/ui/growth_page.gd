class_name GrowthPage
extends Control
## A tela de crescimento (página inteira do `FramePanel`, nó `GrowthPanel`): em cima, no gramado, o Tiro de hoje, o
## próximo e quanto falta; embaixo, TODOS os pedidos ao mesmo tempo, cada um no lugar em que se faz (`GrowthPlaces`).
## Não há ordem nem "o próximo": a pessoa toca no que quiser e um balão nasce dali com o como fazer e um botão.
## As lições (`lesson`) são contadas pela Laís na própria tela (`PageTalk`), no toque da pessoa.
## Os textos e o destino de cada pedido vêm de `GrowthUi.step_view`; as regras, do `GameState`.

const CHECK := preload("res://assets/sprites/ui/home/step_done.png")
const DIR := "res://assets/sprites/ui/growth/"
const MEADOW := preload("res://assets/sprites/ui/growth/meadow.webp")
const STAR := preload("res://assets/sprites/ui/missions/star.png")
const PAW := preload("res://assets/sprites/ui/day/paw_gold.png")
const GIFT := "res://assets/sprites/ui/missions/gift.png"
const PAPER := Color("fff6e6")
const TILE := Color("fffdf7")
const TILE_EDGE := Color("e6cda4")
const TILE_DONE := Color("e2f3cd")
const TILE_DONE_EDGE := Color("8fc458")
const SKETCH := preload("res://assets/shaders/growth_sketch.gdshader")
const DOG := Vector2(400.0, 488.0)  # folha dos três Tiros: todos com os pés na mesma linha
const DOG_MAX := 206.0    # altura do próximo quando sobra gramado
const LAWN := 0.25        # onde começa a grama no desenho do gramado
const COUNT_TOP := 7.0    # o quadro do alto, na linha dos dois botões redondos
const COUNT_TALL := 44.0
const HERO := 200.0       # o alto da tela nos celulares pequenos
const EDGE := 12.0        # margem dos lados
const UNDER := 9.0        # folga entre os lugares e as abas
const TAG_ROOM := 15.0    # a etiqueta do primeiro lugar sobe um pouco
const TALK_UNDER := 166.0 # até onde vai a faixa da Laís nas conversas

## Passos feitos com a tela fechada: carimbam na frente da pessoa quando ela abre (o `LessonGuide` preenche).
static var fresh: Array[String] = []

var info: Dictionary = {}
var steps: Array = []  # requisitos à vista, na ordem do JSON (ou os da seda)
var selected := ""     # o pedido com o balão aberto
var lesson := ""  # "", "first", "list", "tour", "check"
var leaves := false  # abriu sozinha (depois da festa): quando a conversa acaba, volta para o Tiro
var talk: PageTalk

var _anim := HomeAnim.new()
var _bottom := 0.0
var _back := TextureRect.new()
var _hero := Control.new()
var _butterflies: Array[TextureRect] = []
var _glow: TextureRect
var _now_spot := Control.new()
var _next_spot := Control.new()
var _now: TextureRect
var _next: TextureRect  # o próximo: a lápis, com a cor subindo conforme os pedidos ficam prontos
var _paint := ShaderMaterial.new()
var _level := -1.0  # quanto da cor já subiu, de 0 a 1
var _card := Control.new()
var _header := Control.new()
var _places := GrowthPlaces.new()
var _balloon: Balloon
var _was_ready := false
var _signature := ""
var _phase := ""
var _held: Array[String] = []  # passos feitos que a tela ainda mostra por fazer (carimbam já já)
var _show_next := true
var _board_on := true
var _grow_on := true  # na primeira aula o "Crescer!" só aparece na última fala
var _entered := false
var _clock := 0.0
var _paying := false  # as estrelas estão voando até a patinha: a tela espera elas chegarem
var _star_mark: Control  # a estrelinha em cima das patinhas quando já dá para pular um dia


## O balão do pedido: papel creme de borda dourada, com o rabinho na coisa tocada.
class Balloon:
	extends Control
	const EDGE_COLOR := Color("f2b930")
	const BACK := Color("fffdf6")
	var tail := Vector2.ZERO  # ponta, nas medidas do balão

	func _draw() -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = BACK
		style.border_color = EDGE_COLOR
		style.set_border_width_all(3)
		style.set_corner_radius_all(20)
		style.shadow_color = Color(0.30, 0.18, 0.02, 0.32)
		style.shadow_size = 9
		style.shadow_offset = Vector2(0, 4)
		draw_style_box(style, Rect2(Vector2.ZERO, size))
		var below := tail.y > size.y / 2.0
		var root := size.y - 3.0 if below else 3.0
		var x := clampf(tail.x, 32.0, size.x - 32.0)
		var way := 1.0 if below else -1.0
		draw_colored_polygon(PackedVector2Array([Vector2(x - 13.0, root), Vector2(x + 13.0, root), tail]), EDGE_COLOR)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 9.0, root - way), Vector2(x + 9.0, root - way), tail - Vector2(0.0, 5.0 * way)]), BACK)


func _init() -> void:
	name = "GrowthPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	add_child(_anim)
	_paint.shader = SKETCH
	_back.name = "GrowthMeadow"
	_back.texture = MEADOW
	_back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back.stretch_mode = TextureRect.STRETCH_SCALE
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	_hero.name = "GrowthHeroCard"
	_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hero)
	for i in 2:
		var butterfly := art(_hero, load(DIR + "butterfly_%d.png" % i), Rect2(0, 0, 19, 19), "Butterfly_%d" % i)
		butterfly.pivot_offset = butterfly.size / 2.0
		_butterflies.append(butterfly)
	_next_spot.name = "NextSilhouette"
	_next_spot.gui_input.connect(_touch_dog.bind(false))
	_hero.add_child(_next_spot)
	_now_spot.name = "CurrentDog"
	_now_spot.gui_input.connect(_touch_dog.bind(true))
	_hero.add_child(_now_spot)
	_card.name = "GrowthCount"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero.add_child(_card)
	add_child(_places)
	_places.picked.connect(choose)
	_header.name = "GrowthHeader"
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_header)
	talk = PageTalk.new()
	add_child(talk)
	Events.state_changed.connect(refresh)


# --- Dados -----------------------------------------------------------------------------------------------------

## Junta o que a tela mostra: a próxima fase ou, no adulto, o próximo brilho do pelo.
func _read() -> void:
	info = GameState.growth_info()
	var silk := GameState.silk_info()
	info["silk"] = silk
	info["shining"] = info.next.is_empty() and bool(silk.adult) and not silk.next.is_empty()
	info["over"] = info.next.is_empty() and not info.shining
	if info.shining:
		steps = silk.requirements
		info["ready"] = bool(silk.ready)
	else:
		steps = info.requirements.filter(func(req: Dictionary) -> bool: return str(req.type) != "given")
	info["wait"] = GameState.week_growth_error(str(info.next.id)) if not info.next.is_empty() else ""


func view_of(req: Dictionary) -> Dictionary:
	return GrowthUi.silk_step(req) if info.get("shining", false) else GrowthUi.step_view(req)


func done(req: Dictionary) -> bool:
	return bool(req.done) and not _held.has(str(req.id))


func count_done() -> int:
	return steps.filter(done).size()


func recommended() -> Dictionary:
	if info.get("shining", false):
		for req: Dictionary in steps:
			if not req.done: return req
		return {}
	return GrowthUi.recommended(info)


# --- Montagem --------------------------------------------------------------------------------------------------

## O papel passa por trás das abas, mas o toque ali é delas.
func _has_point(point: Vector2) -> bool:
	return point.y < _bottom


func place(area: Vector2, bottom: float) -> void:
	size = area
	_bottom = bottom
	talk.place(area)
	var k := maxf(area.x / MEADOW.get_width(), area.y / MEADOW.get_height())
	_back.size = MEADOW.get_size() * k
	_back.position = Vector2((area.x - _back.size.x) / 2.0, 0.0)
	_header.size = area
	var close := round_button(_header, "CloseButton", "close", Vector2(area.x - 26.0, 28.0))
	close.pressed.connect(func() -> void: FramePanel.close_current())
	var book := round_button(_header, "GrowthHistoryButton", "book", Vector2(26.0, 28.0))
	book.pressed.connect(func() -> void: GrowthUi.history())
	_signature = ""
	refresh()
	if not _entered:
		_entered = true
		_enter()


func refresh() -> void:
	if size.x <= 0.0 or is_queued_for_deletion() or _paying:
		return
	_read()
	if _phase != "" and _phase != str(info.phase):
		selected = ""
		_held.clear()
	var rows: Array = steps.map(func(req: Dictionary) -> Array: return [req.id, req.have, done(req), req.get("missing", [])])
	var gifts := GameState.deliverable_gifts()
	var next := str([info.phase, rows, info.ready, info.wait, gifts, size, _board_on, _show_next, _grow_on, lesson, GameState.star_paw_error(), GameState.stars_to_trade()])
	if next == _signature:
		return
	_signature = next
	if _can_grow() and lesson == "" and not _was_ready: selected = ""  # o último ficou pronto: o balão sai da frente do Crescer!
	_was_ready = _can_grow()
	if _phase != str(info.phase):
		_phase = str(info.phase)
		_build_dogs()
	_header.visible = lesson == ""
	_build_places(gifts)
	_mark_days()
	_layout_hero()
	_build_count()
	_color_next()
	_open_balloon()


## Os lugares ocupam o que precisam, a partir de baixo; o que sobra é do gramado com os dois Tiros.
func _build_places(gifts: Array) -> void:
	_places.visible = _board_on and not steps.is_empty()
	if steps.is_empty(): return
	var views: Dictionary = {}
	for req: Dictionary in steps:
		var step := view_of(req)
		var item := str(step.get("item", step.get("give", "")))
		views[str(req.id)] = {"icon": GrowthUi.step_art(req), "short": step.short, "have": mini(int(step.have), int(step.need) - 1) if _held.has(str(req.id)) else int(step.have), "need": int(step.need), "done": done(req),
			"gift": not done(req) and str(step.give) != "" and (gifts.has(str(step.give)) or gifts.has(item))}
	var coming := str(info.next.get("id", _phase))  # a tabela fala da fase para onde ele vai
	var rows := GrowthPlaces.plan(steps.map(func(req: Dictionary) -> String: return str(req.id)), coming)
	var wide := minf(size.x - EDGE * 2.0, 420.0)
	var cell := GrowthPlaces.cell_for(rows, _bottom - UNDER - TAG_ROOM - HERO)
	_places.build(rows, views, coming, wide, cell, "SilkReq_" if info.shining else "GrowthReq_")
	_places.position = Vector2((size.x - wide) / 2.0, _bottom - UNDER - _places.size.y)


## Altura do gramado: até a primeira etiqueta de lugar.
func _hero_tall() -> float:
	return _places.position.y - TAG_ROOM if _board_on and not steps.is_empty() else minf(_bottom - 90.0, 430.0)


func _build_dogs() -> void:
	for host: Control in [_now_spot, _next_spot]:
		for old: Node in host.get_children():
			host.remove_child(old)
			old.queue_free()
	_next = null
	_level = -1.0
	_shadow(_now_spot)
	_now = art(_now_spot, load(DogArt.home(body_of(str(info.phase)), "growth")), Rect2(), "NowDog")
	if info.over: return
	_glow = art(_next_spot, load(DIR + "glow.png"), Rect2(), "Glow")
	_shadow(_next_spot)
	var coming := body_of(str(info.phase) if info.shining else str(info.next.id))
	_next = art(_next_spot, load(DogArt.home(coming, "growth")), Rect2(), "NextDog")
	_paint.set_shader_parameter("pencil", load(DogArt.home(coming, "growth_pencil")))
	_next.material = _paint


## Qual dos três desenhos é o Tiro desta fase.
static func body_of(phase: String) -> String:
	if phase in ["newborn", "puppy"]: return "puppy"
	return "adult" if phase in ["young", "adult"] else "young"


## Sombra macia na grama, embaixo dos pés.
func _shadow(host: Control) -> void:
	var shade := Control.new()
	shade.name = "Shadow"
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(shade)
	shade.draw.connect(func() -> void:
		var wide := shade.size.x * 0.40
		shade.draw_set_transform(Vector2(shade.size.x * 0.53, shade.size.y * 0.955), 0.0, Vector2(1.0, 0.2))
		for i in 5: shade.draw_circle(Vector2.ZERO, wide * (1.0 - i * 0.11), Color(0.16, 0.30, 0.04, 0.075), true, -1.0, true))


## Os dois juntos no meio do gramado, com os pés e os nomes na mesma linha; igual em todas as fases. Na conversa a
## faixa da Laís ocupa o alto: eles descem e, se não couberem, dão licença.
func _layout_hero() -> void:
	var tall := _hero_tall()
	_hero.size = Vector2(size.x, tall)
	var talking := lesson != ""
	var top := TALK_UNDER + 6.0 if talking else COUNT_TOP + COUNT_TALL + 5.0
	var feet := tall - 24.0
	var fits := feet - top >= 74.0
	var next_tall := clampf(feet - top, 74.0, DOG_MAX)
	var now_tall := next_tall * (1.0 if info.shining or _next == null else 0.8)
	var both := _show_next and _next != null
	if next_tall == DOG_MAX: feet = minf(feet, top + DOG_MAX + (feet - top - DOG_MAX) * 0.6)
	var now_name := str(info.current.name)
	var next_name := "" if _next == null else str(info.silk.next.name if info.shining else info.next.name)
	var now_wide := now_tall * DOG.x / DOG.y
	var next_wide := next_tall * DOG.x / DOG.y
	var apart := maxf((now_wide + next_wide) / 2.0 + 16.0, (_tag_wide(now_name) + _tag_wide(next_name)) / 2.0 + 12.0)
	if talking and _can_grow(): apart = maxf(apart, size.x - 12.0 - (now_wide + next_wide) / 2.0)  # o botão cabe entre os dois
	var left := (size.x - apart - now_wide / 2.0 - next_wide / 2.0) / 2.0 + now_wide / 2.0  # o par inteiro no meio
	_spot(_now_spot, left if both else size.x * 0.5, feet, now_tall)
	_now.size = _now_spot.size
	_now.pivot_offset = _now_spot.pivot_offset
	_name_tag(_now_spot, "NowTag", now_name, CookV2.PLAQUE_OUTLINE, Palette.WOOD_CREAM)
	_now_spot.visible = fits or not talking
	_next_spot.visible = both and (fits or not talking)
	if _next != null:
		_spot(_next_spot, left + apart, feet, next_tall)
		_glow.size = Vector2.ONE * next_tall * 1.42
		_glow.pivot_offset = _glow.size / 2.0
		_glow.position = _next_spot.size / 2.0 - _glow.size / 2.0
		_next.size = _next_spot.size
		_next.pivot_offset = _next_spot.pivot_offset
		_name_tag(_next_spot, "NextTag", next_name, Palette.HONEY, Palette.WOOD_INK)
	for spot: Control in [_now_spot, _next_spot]:
		var shade := spot.find_child("Shadow", false, false) as Control
		if shade != null: shade.size = spot.size
	# a grama começa sempre atrás deles, nunca abaixo dos pés
	var ground := clampf(feet - next_tall * 0.3 - _back.size.y * LAWN, size.y - _back.size.y, 0.0)
	_back.position.y = ground


func _spot(spot: Control, center: float, feet: float, tall: float) -> void:
	spot.size = Vector2(tall * DOG.x / DOG.y, tall)
	spot.position = Vector2(center - spot.size.x / 2.0, feet - tall)
	spot.pivot_offset = Vector2(spot.size.x / 2.0, tall)


## Quanto do próximo já está pintado: cada pedido vale o mesmo, e os de contar enchem aos poucos.
func painted() -> float:
	if steps.is_empty() or (bool(info.ready) and _held.is_empty()): return 1.0
	var sum := 0.0
	for req: Dictionary in steps:
		if done(req):
			sum += 1.0
			continue
		var step := view_of(req)
		var need := maxi(1, int(step.need))
		var have := mini(int(step.have), need - 1) if _held.has(str(req.id)) else int(step.have)
		sum += clampf(float(have) / need, 0.0, 0.95)
	return sum / steps.size()


## A cor sobe até onde a pessoa chegou, com a beirada brilhando.
func _color_next() -> void:
	if _next == null: return
	var to := painted()
	var from := 0.0 if _level < 0.0 else _level
	if is_equal_approx(to, _level): return
	_level = to
	var delay := 420.0 if from == 0.0 and not _held.is_empty() or not _entered else 0.0
	_anim.run(&"paint", 900, func(p: float) -> void:
		_paint.set_shader_parameter("level", lerpf(from, to, p))
		_paint.set_shader_parameter("gleam", sin(p * PI))
		if _glow != null: _glow.modulate = Color(1.0, 0.95, 0.66, 0.35 + 0.6 * lerpf(from, to, p)), HomeAnim.EASE_OUT, delay)


func _tag_wide(words: String) -> float:
	return 0.0 if words == "" else HomeText.width_of(words, 14) + 18.0


## Plaquinha com o nome da fase, embaixo dos pés, sempre inteira na tela.
func _name_tag(host: Control, node_name: String, words: String, back: Color, ink: Color) -> void:
	var old := host.find_child(node_name, false, false)
	if old != null:
		host.remove_child(old)
		old.queue_free()
	var width := _tag_wide(words)
	var left := clampf(host.size.x / 2.0 - width / 2.0, 6.0 - host.position.x, size.x - 6.0 - width - host.position.x)
	var tag := HomeUi.patch(host, Rect2(left, host.size.y - 1.0, width, 21.0), back, 11)
	tag.name = node_name
	HomeUi.text(tag, words, Rect2(0, 0, width, 21), 14, ink, ink, 0, "Name")


# --- Alto da tela ----------------------------------------------------------------------------------------------

## A frase da placa: quanto falta, sem falar em "passos" nem "requisitos".
static func title(missing: int, ready: bool, wait: String, over: bool) -> String:
	if over: return "Ele cresceu com você!"
	if ready: return "Pronto para crescer!" if wait == "" else "Falta só a história!"
	return "Falta 1 para crescer!" if missing == 1 else "Faltam %d para crescer" % missing


## Tudo feito e nada segurando: a tela mostra o botão de crescer.
func _can_grow() -> bool:
	return bool(info.ready) and _held.is_empty() and _grow_on and (str(info.wait) == "" or lesson == "first")


## O quadro do alto, entre os dois botões: quanto falta. Tudo feito, ele vira o botão de crescer.
func _build_count() -> void:
	for old: Node in _card.get_children():
		_card.remove_child(old)
		old.queue_free()
	var ready := bool(info.ready) and _held.is_empty() and _grow_on
	var talking := lesson != ""
	_card.visible = not talking or ready
	var left := steps.size() - count_done()
	var words := title(left, ready, str(info.wait), bool(info.over))
	_card.set_meta("text", words)
	var wide := minf(size.x - 104.0, 280.0)
	if info.over:
		_card_box(Rect2((size.x - wide) / 2.0, COUNT_TOP, wide, COUNT_TALL))
		HomeText.fit(HomeUi.text(_card, "", Rect2(8, 0, wide - 16.0, COUNT_TALL), 18, Palette.WOOD_INK, Palette.WOOD_INK, 0, "GrowthOver"),
			words, wide - 18.0, [20, 18, 16] as Array[int], 1)
		return
	if _can_grow():  # a aula cumpre o passo da história quando acaba
		_build_grow(talking)
		return
	if ready:
		_build_wait(wide)
		return
	var ink := Color("e0831a")
	var many := str(left)
	var first := "Falta" if left == 1 else "Faltam"
	var number := HomeText.width_of(many, 36)
	var before := HomeText.width_of(first, 19)
	var after := HomeText.width_of("para crescer", 19)
	wide = before + number + after + 48.0
	_card_box(Rect2((size.x - wide) / 2.0, COUNT_TOP, wide, COUNT_TALL))
	HomeUi.text(_card, first, Rect2(18.0, 0.0, before + 2.0, COUNT_TALL), 19, Palette.WOOD_INK, Palette.WOOD_INK, 0, "GrowthPhrase")
	var big := HomeUi.text(_card, many, Rect2(before + 24.0, -2.0, number + 2.0, COUNT_TALL), 36, ink, ink, 0, "GrowthNumber")
	big.pivot_offset = big.size / 2.0
	HomeUi.text(_card, "para crescer", Rect2(before + number + 30.0, 0.0, after + 2.0, COUNT_TALL), 19, Palette.WOOD_INK, Palette.WOOD_INK, 0, "PhraseEnd")


func _card_box(rect: Rect2) -> void:
	_card.position = rect.position
	_card.size = rect.size
	_card.pivot_offset = rect.size / 2.0
	var back := HomeUi.patch(_card, Rect2(Vector2.ZERO, rect.size), Color(1.0, 0.985, 0.94, 0.95), 22)
	back.name = "CountBack"
	var style := back.get_theme_stylebox("panel") as StyleBoxFlat
	style.border_color = Color.WHITE
	style.set_border_width_all(3)
	style.shadow_color = Color(0.25, 0.25, 0.05, 0.22)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)


## Tudo feito: o botão que faz ele crescer, no lugar do quadro.
func _build_grow(talking: bool) -> void:
	var box := Vector2(clampf(size.x - 212.0, 146.0, 170.0), 50.0) if talking else Vector2(196.0, 54.0)
	_card.size = box
	_card.position = Vector2((size.x - box.x) / 2.0, COUNT_TOP - 3.0)
	if talking:
		var gap := _now_spot.position.x + _now_spot.size.x + _next_spot.position.x
		_card.position = Vector2((gap - box.x) / 2.0, _hero.size.y - 92.0)
	_card.pivot_offset = box / 2.0
	var button := go_button(_card, Rect2(Vector2.ZERO, box), "Mais brilho!" if info.shining else "Crescer!", true, 24 if talking else 27)
	button.name = "SilkButton" if info.shining else "GrowButton"
	button.pressed.connect(func() -> void:
		var error := GameState.brighten() if info.shining else GameState.grow()
		if error != "": Events.toast_requested.emit(error))


## Tudo feito, mas a história ainda tem um passo antes.
func _build_wait(wide: float) -> void:
	var step := GameState.progress.displayed_main_quest()
	var target: Dictionary = Places.quest_target(step) if step != "" else {}
	var go := lesson == "" and not target.is_empty() and not target.has("growth")
	_card_box(Rect2((size.x - wide) / 2.0, COUNT_TOP - 1.0, wide, 48.0))
	_card.set_meta("reason", str(info.wait))
	var room := wide - (86.0 if go else 20.0)
	var line := HomeUi.text(_card, "", Rect2(10.0, 0.0, room, 48.0), 16, Palette.WOOD_INK, Palette.WOOD_INK, 0, "LockHint")
	line.set_meta("reason", str(info.wait))
	HomeText.fit(line, str(info.wait), room, [17, 16, 15, 14] as Array[int], 2)
	if go:
		var button := go_button(_card, Rect2(wide - 74.0, 4.0, 68.0, 40.0), "Ir", false, 19)
		button.name = "GrowthNextAction"
		button.pressed.connect(func() -> void: Places.go(target))


## O que ele ganha quando crescer.
func _prize_text() -> String:
	if info.next.is_empty(): return ""
	var texts: PackedStringArray = []
	for text: String in info.next.get("unlocks_text", []):
		for prize: String in text.split(" · "): texts.append(prize)
	return texts[0] if not texts.is_empty() else ""


# --- O balão do pedido -----------------------------------------------------------------------------------------

func _open_balloon() -> void:
	if _balloon != null:
		remove_child(_balloon)
		_balloon.queue_free()
		_balloon = null
	_places.mark("")
	if selected == "" or not _places.visible: return
	var req := _chosen()
	if req.is_empty() or not _places.things.has(selected): return
	_places.mark(selected)
	var step := view_of(req)
	var finished := done(req)
	var action := not finished and lesson in ["", "skip"]
	var counted := not finished and int(step.need) > 1
	var wide := minf(size.x - 28.0, 300.0)
	var inner := wide - 32.0
	_balloon = Balloon.new()
	_balloon.name = "GrowthNextCard"
	_balloon.mouse_filter = Control.MOUSE_FILTER_STOP
	_balloon.set_meta("step", selected)
	add_child(_balloon)
	move_child(_balloon, talk.get_index())
	var inside := Control.new()
	inside.name = "GrowthNextStep"
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balloon.add_child(inside)
	var head := HomeUi.text(inside, "", Rect2(16.0, 10.0, inner, 26.0), 20, Palette.WOOD_INK, Palette.WOOD_INK, 0, "StepTitle")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HomeText.fit(head, str(step.title), inner, [20, 19, 18, 17, 16] as Array[int], 1)
	var line := HomeUi.text(inside, "", Rect2(16.0, 37.0, inner, 20.0), 16, Color(Palette.WOOD_INK, 0.88), Palette.WOOD_INK, 0, "GrowthHint_" + str(step.id))
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var plan := HomeText.fit(line, "Feito! Isso já ajudou ele a crescer." if finished else GrowthUi.how(req, step), inner, [16, 15] as Array[int], 3)
	line.size.y = HomeText.height_of(int(plan.lines), int(plan.px)) + 2.0
	var y := 37.0 + line.size.y + 9.0
	if counted:
		var bar_wide := inner - (112.0 if action else 0.0) - 44.0
		var middle := y + (22.0 if action else 9.0)
		var bar := StepCardUi.bar(float(step.have) / maxf(1.0, float(step.need)), 16.0, "StepBar")
		bar.custom_minimum_size.x = bar_wide
		inside.add_child(bar)
		bar.position = Vector2(16.0, middle - 8.0)
		bar.size = Vector2(bar_wide, 16.0)
		var amount := HomeUi.text(inside, "%d/%d" % [step.have, step.need], Rect2(16.0 + bar_wide + 5.0, middle - 11.0, 44.0, 22.0), 17, Palette.WOOD_INK, Palette.WOOD_INK, 0, "StepCount")
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if action:
		var gift := str(step.give) != ""
		var button_wide := 104.0 if counted else 132.0
		var left := wide - 16.0 - button_wide if counted else (wide - button_wide) / 2.0
		var button := go_button(inside, Rect2(left, y, button_wide, 44.0), str(step.get("action_short", step.action)), gift, 20)
		button.name = "GiveGrowth_" + str(step.give) if gift else "GrowthNextAction"
		button.pressed.connect(step.callback)
	var tall := y + (57.0 if action else (32.0 if counted else 5.0))
	if action and _stars_pay(req): tall = _build_star_way(inside, tall + 3.0, wide)
	_balloon.size = Vector2(wide, tall)
	inside.size = _balloon.size
	# Nasce da coisa tocada: por cima dela se couber, senão embaixo da plaquinha.
	var thing := _places.things[selected] as Control
	var at := _places.position + _places.middle(selected)
	var top_edge := TALK_UNDER + 8.0 if lesson != "" else 54.0
	var above := at.y - 34.0
	var under := _places.position.y + _places.get_global_transform().affine_inverse().basis_xform(thing.global_position - _places.global_position).y + thing.size.y + 14.0
	var up := above - 12.0 - tall >= top_edge
	_balloon.position = Vector2(clampf(at.x - wide / 2.0, 14.0, size.x - 14.0 - wide), above - 12.0 - tall if up else minf(under, _bottom - tall - 8.0))
	_balloon.tail = Vector2(at.x, above if up else under - 12.0) - _balloon.position
	_balloon.pivot_offset = _balloon.tail
	_balloon.queue_redraw()


# --- Estrelas no lugar de um dia -------------------------------------------------------------------------------

## As patinhas têm dois caminhos: dar comida de dia e de noite, ou pagar com as estrelas do quintal e da lagoa. O segundo
## só aparece depois que a pessoa já sabe o que são as estrelas.
func _stars_pay(req: Dictionary) -> bool:
	return str(req.get("counter", "")) == "well_fed_day" and GameState.food_lesson_done() \
			and (GameState.progress.stat("play_stars") > 0 or GameState.yard_open("ball"))


func _days_id() -> String:
	for req: Dictionary in steps:
		if str(req.get("counter", "")) == "well_fed_day": return str(req.id)
	return ""


## Já dá para pular um dia: uma estrela em cima das patinhas, pulsando, chama a pessoa.
func _mark_days() -> void:
	_star_mark = null
	var thing := _places.things.get(_days_id()) as Control
	if thing == null or GameState.star_paw_error() != "": return
	_star_mark = art(thing, STAR, Rect2(thing.size.x / 2.0 + 12.0, -7.0, 27.0, 27.0), "StarMark")
	_star_mark.pivot_offset = _star_mark.size / 2.0


## A faixa das estrelas, embaixo do pedido. Devolve a altura nova do balão.
func _build_star_way(inside: Control, top: float, wide: float) -> float:
	var price := GameState.star_paw_price()
	var have := GameState.stars_to_trade()
	var enough := have >= price
	var row := HomeUi.patch(inside, Rect2(8.0, top, wide - 16.0, 64.0), Color("ffe9b0") if enough else Color("f6e6c8"), 16)
	row.name = "StarWay"
	var star := art(row, STAR, Rect2(9.0, 14.0, 36.0, 36.0), "WayStar")
	star.pivot_offset = star.size / 2.0
	var button_wide := 92.0
	var words := row.size.x - 52.0 - button_wide - 14.0
	var title_label := HomeUi.text(row, "", Rect2(51.0, 9.0, words, 24.0), 18, Palette.WOOD_INK, Palette.WOOD_INK, 0, "WayTitle")
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HomeText.fit(title_label, "%d = 1 dia" % price, words, [19, 18, 17, 16] as Array[int], 1)
	var note := HomeUi.text(row, "", Rect2(51.0, 33.0, words, 20.0), 15, Color(Palette.WOOD_INK, 0.88), Palette.WOOD_INK, 0, "WayNote")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HomeText.fit(note, "Você tem %d" % have if enough else ("Falta 1" if price - have == 1 else "Faltam %d" % (price - have)), words, [15, 14] as Array[int], 1)
	var go := go_button(row, Rect2(row.size.x - button_wide - 9.0, 10.0, button_wide, 44.0), "Pular" if enough else "Jogar", enough, 20)
	go.name = "SkipDay" if enough else "EarnStars"
	if enough:
		go.pressed.connect(_skip_day)
	else:
		go.pressed.connect(func() -> void: TaskHelp._go(Places.goal_target({"type": "stat", "key": "play_stars"})))
	return top + 72.0


## Paga na hora; depois as estrelas voam até as patinhas, a conta sobe e a cor do próximo Tiro sobe junto.
func _skip_day() -> void:
	if _paying: return
	var id := _days_id()
	var star := _balloon.find_child("WayStar", true, false) as Control
	var from := star.global_position - global_position + star.size / 2.0
	_paying = true
	var error := GameState.buy_star_paw()
	if error != "":
		_paying = false
		refresh()
		Events.toast_requested.emit(error)
		return
	Haptics.success()
	if Motion.reduced:
		_skipped(id)
		return
	_balloon.visible = false
	var to := _places.position + _places.middle(id)
	var flock: Array[Control] = []
	for i in 7:
		var one := art(self, STAR, Rect2(from - Vector2(13, 13), Vector2(26, 26)), "FlyingStar")
		one.pivot_offset = one.size / 2.0
		flock.append(one)
	_anim.run(&"skip", 860, func(p: float) -> void:
		for i in flock.size():
			if not is_instance_valid(flock[i]): continue
			var t := clampf(p * 1.55 - i * 0.09, 0.0, 1.0)
			var ease_t := t * t * (3.0 - 2.0 * t)
			var side := sin(t * PI) * (26.0 if i % 2 == 0 else -26.0) * (1.0 + i * 0.16)
			flock[i].position = from.lerp(to, ease_t) + Vector2(side, -sin(t * PI) * 54.0) - flock[i].size / 2.0
			flock[i].rotation = t * 5.0
			flock[i].modulate.a = 1.0 if t < 0.98 else 0.0, HomeAnim.LINEAR, 0.0, func() -> void:
			for one in flock:
				if is_instance_valid(one): one.queue_free()
			_skipped(id))


func _skipped(id: String) -> void:
	_paying = false
	selected = ""
	refresh()
	Haptics.success()
	_places.celebrate(id)
	if Motion.reduced or not _places.things.has(id): return
	# A patinha ganha sobe do lugar, para ficar claro o que as estrelas compraram.
	var at := _places.position + _places.middle(id)
	var paw := art(self, PAW, Rect2(at - Vector2(29, 29), Vector2(58, 58)), "WonPaw")
	paw.pivot_offset = paw.size / 2.0
	var tag := HomeUi.patch(paw, Rect2(-19.0, -31.0, 96.0, 30.0), Palette.GO, 15)
	tag.name = "WonTag"
	HomeUi.text(tag, "+1 dia", Rect2(0.0, 1.0, 96.0, 28.0), 19, Color.WHITE, Palette.WOOD_INK, 0, "WonText")
	_anim.run(&"won", 1500, func(p: float) -> void:
		if not is_instance_valid(paw): return
		paw.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.16, 0.28, 1.0], [0.2, 1.25, 1.0, 1.0], p))
		paw.position.y = at.y - 29.0 - 46.0 * minf(1.0, p * 2.2)
		paw.modulate.a = clampf((1.0 - p) * 5.0, 0.0, 1.0), HomeAnim.LINEAR, 0.0, func() -> void:
		if is_instance_valid(paw): paw.queue_free())


func _chosen() -> Dictionary:
	for req: Dictionary in steps:
		if str(req.id) == selected: return req
	return {}


## Tocar numa coisa abre o balão dela; tocar de novo, ou fora, fecha.
func choose(id: String) -> void:
	if selected == id:
		put_away()
		return
	Haptics.tap()
	selected = id
	_open_balloon()
	_places.hop(id, 13.0)
	if _balloon == null: return
	var balloon := _balloon.get_instance_id()
	_anim.run(&"card", 260, func(p: float) -> void:
		var card := instance_from_id(balloon) as Control
		if card == null: return
		card.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.25, 1.05, 1.0], p))
		card.modulate.a = minf(1.0, p * 3.0))


func put_away() -> void:
	if selected == "": return
	selected = ""
	_open_balloon()


func _gui_input(event: InputEvent) -> void:
	var touch := event as InputEventMouseButton
	if touch != null and touch.pressed and touch.button_index == MOUSE_BUTTON_LEFT and lesson == "": put_away()


## Tocar nele: um pulinho. Tocar no próximo: ele também, e conta o que vem com ele.
func _touch_dog(event: InputEvent, today: bool) -> void:
	var touch := event as InputEventMouseButton
	if touch == null or not touch.pressed or touch.button_index != MOUSE_BUTTON_LEFT: return
	Haptics.tap()
	_hop(_now if today else _next)
	if not today:
		if lesson == "" and _prize_text() != "": Events.notice_requested.emit("info", "Ele ganha: " + _prize_text(), "")


func tile(id: String) -> Button:
	return _places.things.get(id) as Button


## Pedido num ponto da tela (a lição deixa a pessoa tocar num de verdade).
func tile_at(point: Vector2) -> String:
	for id: String in _places.things:
		if (_places.things[id] as Control).get_global_rect().has_point(global_position + point): return id
	return ""


# --- Entrada e carimbos ----------------------------------------------------------------------------------------

func _enter() -> void:
	if lesson != "":
		_begin_lesson()
		return
	# O que ficou pronto desde a última visita ainda aparece por fazer: carimba agora, na frente da pessoa.
	for req: Dictionary in steps:
		if bool(req.done) and fresh.has(str(req.id)): _held.append(str(req.id))
	fresh.clear()
	if not _held.is_empty():
		_signature = ""
		refresh()
	_places.enter(60.0)
	if not Motion.reduced:
		for spot: Control in [_now_spot, _next_spot]:
			_pop(spot, 90.0 if spot == _now_spot else 190.0)
		_pop(_card, 280.0)
		if _balloon != null: _pop(_balloon, 620.0)
	_stamp_held(980.0)


func _pop(piece: Control, delay: float) -> void:
	_anim.run([&"pop", piece.get_instance_id()], 380, func(p: float) -> void:
		piece.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.4, 1.06, 1.0], p))
		piece.modulate.a = minf(1.0, p * 2.5), HomeAnim.EASE_OUT, delay)


func _stamp_held(delay: float) -> void:
	if _held.is_empty(): return
	_anim.run(&"stamp", 1, func(_p: float) -> void: pass, HomeAnim.LINEAR, delay, func() -> void:
		if _held.is_empty(): return
		stamp(_held[0])
		_stamp_held(560.0))


## O pedido vira dourado na frente da pessoa e o número do alto desce.
func stamp(id: String) -> void:
	if not _held.has(id): return
	_held.erase(id)
	refresh()
	Haptics.success()
	_places.celebrate(id)
	var number := _card.find_child("GrowthNumber", false, false) as Control
	if number == null: return
	var which := number.get_instance_id()
	_anim.run(&"number", 420, func(p: float) -> void:
		var node := instance_from_id(which) as Control
		if node != null: node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [0.6, 1.3, 0.95, 1.0], p)))


## O gramado respira: borboletas, o brilho atrás do próximo e o botão de crescer pulsando.
func _process(delta: float) -> void:
	if Motion.reduced or not is_visible_in_tree(): return
	_clock += delta
	if is_instance_valid(_star_mark):
		_star_mark.scale = Vector2.ONE * (1.0 + 0.12 * sin(_clock * 4.2))
		_star_mark.rotation = 0.14 * sin(_clock * 2.1)
	for i in _butterflies.size():
		var t := _clock * (0.5 + i * 0.13) + i * 2.4
		var center := Vector2(size.x * (0.30 + i * 0.36), minf(_hero.size.y * 0.24, 70.0) + i * 9.0)
		_butterflies[i].position = center + Vector2(sin(t) * 34.0, sin(t * 2.3) * 11.0)
		_butterflies[i].scale.x = 0.45 + 0.55 * absf(sin(_clock * 9.0 + i))
	if _next != null and _next_spot.visible:
		_glow.rotation = _clock * 0.12
		for dog: TextureRect in [_now, _next]:
			if not _anim.busy([&"hop", dog.get_instance_id()]):
				var breath := sin(_clock * 2.1 + (0.0 if dog == _next else 1.3)) * 0.011
				dog.scale = Vector2(1.0 - breath * 0.6, 1.0 + breath)
	var grow := _card.find_child("*Button", false, false) as Control
	if grow != null and not _anim.busy([&"pop", _card.get_instance_id()]) and not _anim.busy(&"grow"):
		_card.scale = Vector2.ONE * (1.0 + maxf(0.0, sin(_clock * 4.0)) * 0.045)


# --- Lições ----------------------------------------------------------------------------------------------------

## Segura a tela no começo da história: nada feito, só o gramado com ele (na primeira, nem o próximo apareceu).
func _begin_lesson() -> void:
	_held.clear()
	fresh.clear()
	selected = ""
	for req: Dictionary in steps:
		if bool(req.done) and lesson == "first": _held.append(str(req.id))
	_show_next = lesson != "first"
	_grow_on = lesson != "first"
	_board_on = false
	_signature = ""
	refresh()
	talk.finished.connect(_lesson_done, CONNECT_ONE_SHOT)
	talk.start("lais", _beats())


func _say(key: String) -> String:
	var texts: Dictionary = Database.week_story.growth_lesson[lesson]
	return str(texts[key]).replace("{price}", str(GameState.star_paw_price())).replace("{now}", str(info.current.name)).replace("{next}", str(info.next.get("name", ""))).replace("{left}", str(steps.size() - count_done()))


func _beats() -> Array:
	match lesson:
		"first":
			return [
				{"text": _say("today")},
				{"text": _say("tomorrow"), "enter": _reveal_next, "hold": 0.9},
				{"text": _say("steps"), "enter": _reveal_board, "hold": 1.0},
				{"text": _say("stamp"), "enter": _stamp_all, "hold": 2.8},
				{"text": _say("grow"), "enter": _reveal_grow, "hold": 0.8}]
		"list":
			return [
				{"text": _say("next"), "enter": _hop_next, "hold": 0.7},
				{"text": _say("steps"), "enter": _reveal_board, "hold": 1.0},
				{"text": _say("tap"), "target": _some_tile, "hit": _tap_tile, "hold": 0.5},
				{"text": _say("back")}]
		"tour":
			return [
				{"text": _say("next"), "enter": _hop_next, "hold": 0.7},
				{"text": _say("steps"), "enter": _reveal_board, "hold": 1.0},
				{"text": _say("tap"), "target": _some_tile, "hit": _tap_tile, "hold": 0.5}]
		"skip":
			return [
				{"text": _say("tap"), "enter": _reveal_board, "target": _days_tile, "hit": _tap_days, "hold": 0.9},
				{"text": _say("price"), "enter": _hop_star, "hold": 1.0},
				{"text": _say("keep"), "enter": _hop_star, "hold": 0.8}]
	return [{"text": _say("next"), "enter": _hop_next, "hold": 0.6}, {"text": _say("steps"), "enter": _reveal_board, "hold": 1.0}]


func _reveal_next() -> void:
	var from := _now_spot.position.x
	_show_next = true
	_signature = ""
	refresh()
	var slide := _now_spot.position.x
	_anim.run(&"now", 420, func(p: float) -> void: _now_spot.position.x = lerpf(from, slide, p))
	_pop(_next_spot, 160.0)


func _hop_next() -> void:
	_hop(_next)


## Pulinho com os pés voltando ao mesmo lugar.
func _hop(dog: Control) -> void:
	if dog == null: return
	var which := dog.get_instance_id()
	_anim.run([&"hop", which], 460, func(p: float) -> void:
		var node := instance_from_id(which) as Control
		if node == null: return
		node.scale = Vector2(float(HomeAnim.keys([0.0, 0.2, 0.55, 0.85, 1.0], [1.0, 1.08, 0.96, 1.05, 1.0], p)),
			float(HomeAnim.keys([0.0, 0.2, 0.55, 0.85, 1.0], [1.0, 0.9, 1.06, 0.95, 1.0], p)))
		node.position.y = -sin(clampf((p - 0.2) / 0.6, 0.0, 1.0) * PI) * 12.0, HomeAnim.LINEAR)


func _reveal_board() -> void:
	_board_on = true
	_signature = ""
	refresh()
	_places.enter(0.0)
	for spot: Control in [_now_spot, _next_spot]:
		if spot.visible: _pop(spot, 0.0)


## A última fala: o botão de crescer aparece com ela, não antes.
func _reveal_grow() -> void:
	_held.clear()
	_grow_on = true
	_signature = ""
	refresh()
	_pop(_card, 0.0)


func _stamp_all() -> void:
	_stamp_held(300.0)


## O pedido que a mãozinha mostra: um que ainda falta fazer.
func _some_tile() -> Rect2:
	for req: Dictionary in steps:
		if not done(req) and str(req.type) != "deliver" and tile(str(req.id)) != null:
			return tile(str(req.id)).get_global_rect()
	return Rect2()


func _tap_tile(point: Vector2) -> bool:
	var id := tile_at(point)
	if id == "": return false
	if id != selected: choose(id)
	return true


func _days_tile() -> Rect2:
	var thing := tile(_days_id())
	return thing.get_global_rect() if thing != null else Rect2()


## Só o pedido das patinhas responde: é nele que mora o atalho das estrelas.
func _tap_days(point: Vector2) -> bool:
	if tile_at(point) != _days_id(): return false
	if selected != _days_id(): choose(_days_id())
	return true


func _hop_star() -> void:
	var star := find_child("WayStar", true, false) as Control
	if star == null or Motion.reduced: return
	var hop := star.create_tween()
	for i in 2:
		hop.tween_property(star, "scale", Vector2.ONE * 1.35, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(star, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _lesson_done() -> void:
	var finished := lesson
	lesson = ""
	if finished != "skip": selected = ""  # o atalho fica aberto: pular ou não é com a pessoa
	_held.clear()
	_grow_on = true
	_board_on = true
	_show_next = true
	_signature = ""
	refresh()
	LessonGuide.growth_lesson_done(finished)
	if leaves: FramePanel.close_current()


## Para teste e para quem fecha a tela no meio: a lição ainda está falando?
func teaching() -> bool:
	return lesson != "" and talk.running()


## Começa uma conversa com a tela já aberta (ele acabou de crescer: a lista nova chega aqui mesmo).
func teach(which: String) -> void:
	lesson = which
	_begin_lesson()


## A página aberta agora, se houver.
static func current() -> GrowthPage:
	var panel := FramePanel.current()
	return panel.body() as GrowthPage if panel != null else null


# --- Peças que outras páginas também usam (a do dia e noite) ---------------------------------------------------

static func round_button(host: Control, node_name: String, piece: String, center: Vector2) -> Button:
	var button := _bare_button()
	button.name = node_name
	button.size = Vector2(48, 48)
	button.position = center - Vector2(24, 24)
	host.add_child(button)
	CookV2.contained(button, piece, Vector2(24, 24), 38.0, "Art")
	Motion.press(button)
	return button


## Botão sem desenho próprio (o desenho entra como filho).
static func _bare_button() -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	return button


static func art(host: Control, texture: Texture2D, rect: Rect2, node_name: String) -> TextureRect:
	var picture := TextureRect.new()
	picture.name = node_name
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture_filter = UiKit.filter_for(texture)
	picture.position = rect.position
	picture.size = rect.size
	host.add_child(picture)
	return picture


## O papel creme de cantos redondos que sobe até as abas.
static func paper(host: Control, tall: float) -> void:
	var sheet := Panel.new()
	sheet.name = "Paper"
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE  # quem segura o toque é a página, que para nas abas
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = Palette.WOOD_INK
	style.border_width_top = 3
	style.corner_radius_top_left = 26
	style.corner_radius_top_right = 26
	style.shadow_color = Color(0.27, 0.11, 0.02, 0.22)
	style.shadow_size = 6
	sheet.add_theme_stylebox_override("panel", style)
	sheet.position = Vector2(-3.0, 0.0)
	sheet.size = Vector2(host.size.x + 6.0, tall + 90.0)
	host.add_child(sheet)


## Caixa branca de contorno marrom, igual à faixa da home.
static func box(host: Control, rect: Rect2, node_name: String) -> Control:
	var holder := Control.new()
	holder.name = node_name
	holder.position = rect.position
	holder.size = rect.size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(holder)
	var art := NinePatchRect.new()
	art.name = "Box"
	art.texture = HomeUi.tex("nova_strip")
	for side: String in ["left", "right", "top", "bottom"]:
		art.set("patch_margin_" + side, SpeakerStrip.BALLOON_MARGIN)
	art.scale = Vector2.ONE / 3.0
	art.position = -Vector2.ONE * SpeakerStrip.BALLOON_PAD
	art.size = (rect.size + Vector2.ONE * SpeakerStrip.BALLOON_PAD * 2.0) * 3.0
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(art)
	return holder


static func go_button(host: Control, rect: Rect2, caption: String, green: bool, px: int) -> Button:
	var button := _bare_button()
	button.position = rect.position - Vector2(0, 3)
	button.size = rect.size + Vector2(0, 6)
	button.pivot_offset = button.size / 2.0
	host.add_child(button)
	var art := NinePatchRect.new()
	art.name = "Art"
	art.texture = load(HomeUi.DIR + ("mission_claim.png" if green else "mission_go.png"))
	var k := rect.size.y / art.texture.get_height()
	art.patch_margin_left = 60
	art.patch_margin_right = 60
	art.scale = Vector2.ONE * k
	art.position = Vector2(0, 3)
	art.size = Vector2(rect.size.x / k, art.texture.get_height())
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(art)
	var ink := Color("2f6a08") if green else Color("8a3f00")
	var label := HomeUi.text(button, "", Rect2(5.0, 1.0, rect.size.x - 10.0, rect.size.y), px, Color.WHITE, ink, 3, "Caption")
	var sizes: Array[int] = [px, px - 1, px - 2, px - 3, px - 4, px - 5]
	HomeText.fit(label, caption, rect.size.x - 14.0, sizes, 1)
	button.set_meta("caption", caption)
	Motion.press(button)
	return button


## Quadradinho de papel: branco, verde (feito) ou com a moldura dourada (escolhido).
static func plain_tile(cell: Vector2, finished: bool, chosen: bool) -> Button:
	var tile := Button.new()
	tile.focus_mode = Control.FOCUS_NONE
	tile.size = cell
	tile.pivot_offset = cell / 2.0
	var style := StyleBoxFlat.new()
	style.bg_color = TILE_DONE if finished else TILE
	style.border_color = Palette.HONEY if chosen else (TILE_DONE_EDGE if finished else TILE_EDGE)
	style.set_border_width_all(4 if chosen else 2)
	style.set_corner_radius_all(15)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		tile.add_theme_stylebox_override(state, style)
	Motion.press(tile)
	return tile
