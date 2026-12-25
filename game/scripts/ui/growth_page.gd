class_name GrowthPage
extends Control
## A tela de crescimento (página inteira do `FramePanel`, nó `GrowthPanel`). Uma ideia só: cada coisa que vocês fazem
## pinta mais um pedaço do Tiro de amanhã.
##  - em cima, a sala da régua na porta: o Tiro de hoje e, do lado, o próximo, que é uma silhueta pintada dos pés às
##    orelhas; a régua sobe junto (3/12);
##  - embaixo, uma folha com UM pedido em destaque (o que fazer agora, com o botão) e um quadradinho por pedido. Tocar num
##    quadradinho troca o pedido em destaque. Nada rola, nada abre janela.
## As lições (`lesson`) são contadas pela Laís na própria tela (`PageTalk`), no toque da pessoa.
## Os textos e o destino de cada pedido vêm de `GrowthUi.step_view`; as regras, do `GameState`.

const DOOR := preload("res://assets/sprites/ui/ceremony/door_bg.webp")
const CEREMONY := "res://assets/sprites/ui/ceremony/"
const CHECK := preload("res://assets/sprites/ui/home/step_done.png")
const PAINT := preload("res://assets/shaders/growth_paint.gdshader")
const BG_SIZE := Vector2(720, 1556)
const SOURCE_K := 720.0 / 1088.0
const RULER := Vector2(856, 982)  # face da régua na arte da cerimônia (x)
const FEET := 1600.0  # pés do Tiro junto ao batente (y), na mesma arte
const SHEET := 346.0
const PAPER := Color("fff6e6")
const TILE := Color("fffdf7")
const TILE_EDGE := Color("e6cda4")
const TILE_DONE := Color("e2f3cd")
const TILE_DONE_EDGE := Color("8fc458")
const FILL_LOW := Color(0.36, 0.71, 0.18, 0.9)
const FILL_TOP := Color(0.62, 0.88, 0.32, 0.9)
const CARD_H := 96.0

## Passos feitos com a tela fechada: carimbam na frente da pessoa quando ela abre (o `LessonGuide` preenche).
static var fresh: Array[String] = []

var info: Dictionary = {}
var steps: Array = []  # requisitos à vista, na ordem do JSON (ou os da seda)
var selected := ""
var lesson := ""  # "", "first", "list", "tour", "check"
var leaves := false  # abriu sozinha (depois da festa): quando a conversa acaba, volta para o Tiro
var talk: PageTalk

var _anim := HomeAnim.new()
var _bottom := 0.0
var _scene := Control.new()
var _bg := TextureRect.new()
var _ruler := Control.new()
var _now: IsoFigure
var _next: IsoFigure
var _paint := ShaderMaterial.new()
var _now_spot := Control.new()
var _next_spot := Control.new()
var _header := Control.new()
var _sheet := Control.new()
var _tiles: Dictionary = {}
var _level := 0.0  # quanto do próximo Tiro está pintado agora (anda até `_goal_level`)
var _signature := ""
var _phase := ""
var _held: Array[String] = []  # passos feitos que a tela ainda mostra por fazer (carimbam já já)
var _show_next := true
var _sheet_on := true
var _grow_on := true  # na primeira aula o "Crescer!" só aparece na última fala
var _feet := 0.0  # linha do chão: desce quando a folha não está na tela
var _entered := false


func _init() -> void:
	name = "GrowthPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	add_child(_anim)
	_scene.name = "GrowthHeroCard"
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scene)
	_bg.name = "GrowthRoom"
	_bg.texture = DOOR
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(_bg)
	_ruler.name = "GrowthRuler"
	_ruler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ruler.draw.connect(_draw_ruler)
	_scene.add_child(_ruler)
	_paint.shader = PAINT
	_next_spot.name = "NextSilhouette"
	_next_spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(_next_spot)
	_now_spot.name = "CurrentDog"
	_now_spot.gui_input.connect(_pet_him)
	_scene.add_child(_now_spot)
	_header.name = "GrowthHeader"
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_header)
	_sheet.name = "GrowthSheet"
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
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


func goal_level() -> float:
	return 1.0 if steps.is_empty() else float(count_done()) / steps.size()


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
	_signature = ""
	_feet = _feet_target()
	refresh()
	if not _entered:
		_entered = true
		_enter()


func refresh() -> void:
	if size.x <= 0.0 or is_queued_for_deletion():
		return
	_read()
	if _phase != "" and _phase != str(info.phase):
		selected = ""
		_held.clear()
	var rows: Array = steps.map(func(req: Dictionary) -> Array: return [req.id, req.have, done(req), req.get("types_have", 0)])
	var gifts := GameState.deliverable_gifts()
	var next := str([info.phase, rows, selected, info.ready, info.wait, gifts, size, _sheet_on])
	if next == _signature:
		return
	_signature = next
	if _phase != str(info.phase):
		_phase = str(info.phase)
		_build_dogs()
		_level = goal_level()
	_layout_scene()
	_build_header()
	_build_sheet()
	_climb()


func _build_dogs() -> void:
	for old: IsoFigure in [_now, _next]:
		if old != null: old.queue_free()
	_next = null
	_now = figure(str(info.phase))
	_now_spot.add_child(_now)
	if info.over:
		return
	_next = figure(str(info.phase) if info.shining else str(info.next.id))
	_next.material = _paint
	_next.auto_advance = false
	_next_spot.add_child(_next)


static func figure(phase: String) -> IsoFigure:
	var figure := IsoFigure.new()
	figure.setup(str(DogLook.figure(phase).body))
	figure.pose("sit", &"se")
	for i in 2: figure.advance(IsoFigure.POSE_SECONDS)  # já sentado, sem mostrar a troca de pose
	return figure


## A sala inteira cabe na tela; com a folha embaixo ela sobe, e só a parte dos dois Tiros fica à vista.
func _room_scale() -> float:
	return maxf(size.x / BG_SIZE.x, size.y / BG_SIZE.y)


func _feet_target() -> float:
	return _sheet_top() - 27.0 if _sheet_on else size.y - (BG_SIZE.y - FEET * SOURCE_K) * _room_scale()


## Os dois lado a lado, com os pés na mesma linha; o próximo é bem maior, para dar vontade.
func _layout_scene() -> void:
	var feet := _feet
	var k := clampf((_bottom - SHEET - 27.0 - 146.0) / 150.0, 1.0, 1.3)
	var scale_bg := _room_scale()
	_scene.size = size
	_bg.size = BG_SIZE * scale_bg
	_bg.position = Vector2(size.x - _bg.size.x, feet - FEET * SOURCE_K * scale_bg)
	var x0 := _bg.position.x + RULER.x * SOURCE_K * scale_bg
	var x1 := _bg.position.x + RULER.y * SOURCE_K * scale_bg
	var tall := 150.0 * k
	var small := tall * 0.72
	_ruler.position = Vector2(x0, feet - tall)
	_ruler.size = Vector2(x1 - x0, tall)
	_paint.set_shader_parameter("tall", tall)
	_next_spot.position = Vector2(x0 - tall * 0.45 - tall * 0.4, feet - tall)
	_next_spot.size = Vector2(tall * 0.8, tall)
	_next_spot.visible = _show_next and _next != null
	_ruler.visible = _show_next and _next != null
	var now_x := _next_spot.position.x * 0.5 if _show_next and _next != null else size.x * 0.42
	if _next == null: small = tall
	_now_spot.position = Vector2(now_x - small * 0.4, feet - small)
	_now_spot.size = Vector2(small * 0.8, small)
	_now.set_height(small)
	_now.position = Vector2(small * 0.42, small)
	if _next != null:
		_next.set_height(tall)
		_next.position = Vector2(tall * 0.43, tall)
		_next.advance(0.0)
	_name_tag(_now_spot, "NowTag", str(info.current.name), Palette.WOOD_INK, Palette.WOOD_CREAM)
	if _next != null:
		_name_tag(_next_spot, "NextTag", str(info.silk.next.name if info.shining else info.next.name), Palette.HONEY, Palette.WOOD_INK)


## Plaquinha com o nome da fase, embaixo dos pés.
func _name_tag(host: Control, node_name: String, words: String, back: Color, ink: Color) -> void:
	var old := host.find_child(node_name, false, false)
	if old != null:
		host.remove_child(old)
		old.queue_free()
	var width := HomeText.width_of(words, 14) + 18.0
	var left := maxf(host.size.x / 2.0 - width / 2.0, 6.0 - host.position.x)
	var tag := HomeUi.patch(host, Rect2(left, host.size.y + 3.0, width, 21.0), back, 11)
	tag.name = node_name
	HomeUi.text(tag, words, Rect2(0, 0, width, 21), 14, ink, ink, 0, "Name")


func _sheet_top() -> float:
	return _bottom - SHEET if _sheet_on else _bottom


# --- Cena ------------------------------------------------------------------------------------------------------

## A régua enche do chão até a altura do próximo Tiro; a plaquinha escura diz quantos pedidos já foram.
func _draw_ruler() -> void:
	var area := _ruler.size
	var top := area.y * (1.0 - _level)
	if _level > 0.0:
		var inside := Rect2(3.0, top, area.x - 6.0, area.y - top)
		_ruler.draw_polygon(PackedVector2Array([inside.position, Vector2(inside.end.x, top), inside.end, Vector2(inside.position.x, inside.end.y)]),
			PackedColorArray([FILL_TOP, FILL_TOP, FILL_LOW, FILL_LOW]))
		_ruler.draw_line(Vector2(3.0, top), Vector2(area.x - 3.0, top), Color("fff2a8"), 3.0)
	# A meta: um risco tracejado das orelhas do próximo até a régua.
	var x := -area.y * 0.52
	while x < area.x - 2.0:
		_ruler.draw_line(Vector2(x, 0.0), Vector2(minf(x + 7.0, area.x - 2.0), 0.0), Color(Palette.WOOD_INK, 0.75), 2.0)
		x += 12.0
	if steps.is_empty():
		return
	var words := "%d/%d" % [count_done(), steps.size()]
	var font := HomeText.font()
	var wide := HomeText.width_of(words, 15) + 12.0
	var center := Vector2(area.x / 2.0, clampf(top, 12.0, area.y - 12.0))
	var pill := StyleBoxFlat.new()
	pill.bg_color = Palette.WOOD_INK
	pill.set_corner_radius_all(11)
	_ruler.draw_style_box(pill, Rect2(center - Vector2(wide / 2.0, 11.0), Vector2(wide, 22.0)))
	_ruler.draw_string(font, center + Vector2(-wide / 2.0, 5.5), words, HORIZONTAL_ALIGNMENT_CENTER, wide, 15, Palette.WOOD_CREAM)


func _set_level(value: float) -> void:
	_level = value
	_paint.set_shader_parameter("level", value)
	_ruler.queue_redraw()


## A tinta e a régua sobem até onde os pedidos feitos mandam.
func _climb() -> void:
	var target := goal_level()
	if is_equal_approx(target, _level) or not is_visible_in_tree():
		_set_level(target)
		_wake_next()
		return
	var from := _level
	_anim.run(&"climb", 620, func(p: float) -> void: _set_level(lerpf(from, target, p)), HomeAnim.EASE_OUT, 0.0, _wake_next)


## Completo: o próximo Tiro ganha vida.
func _wake_next() -> void:
	if _next == null: return
	var alive := _level >= 0.999 and not steps.is_empty()
	if alive and not _next.auto_advance:
		_next.react("hop")
	_next.auto_advance = alive


func _pet_him(event: InputEvent) -> void:
	var touch := event as InputEventMouseButton
	if touch != null and touch.pressed and touch.button_index == MOUSE_BUTTON_LEFT:
		Haptics.tap()
		_now.react("hop")


# --- Alto da tela ----------------------------------------------------------------------------------------------

## A frase da placa: quanto falta, sem falar em "passos" nem "requisitos".
static func title(missing: int, ready: bool, wait: String, over: bool) -> String:
	if over: return "Ele cresceu com você!"
	if ready: return "Pronto para crescer!" if wait == "" else "Falta só a história!"
	return "Falta 1 para crescer!" if missing == 1 else "Faltam %d para crescer" % missing


func _build_header() -> void:
	for old: Node in _header.get_children():
		_header.remove_child(old)
		old.queue_free()
	_header.size = Vector2(size.x, 130.0)
	_header.visible = lesson == ""
	var wide := 236.0
	var plaque := art(_header, load(CEREMONY + "plaque.png"), Rect2(size.x / 2.0 - wide / 2.0, 6.0, wide, wide * 96.0 / 302.0), "GrowthPlaque")
	var words := title(steps.size() - count_done(), bool(info.ready) and _held.is_empty(), str(info.wait), bool(info.over))
	var label := HomeUi.text(plaque, "", Rect2(18.0, 10.0, wide - 36.0, 46.0), 20, CookV2.PLAQUE_TEXT, CookV2.PLAQUE_OUTLINE, 3, "GrowthPhrase")
	HomeText.fit(label, words, wide - 40.0, [21, 20, 19, 18] as Array[int], 1)
	var close := round_button(_header, "CloseButton", "close", Vector2(size.x - 28.0, 36.0))
	close.pressed.connect(func() -> void: FramePanel.close_current())
	var book := round_button(_header, "GrowthHistoryButton", "book", Vector2(28.0, 36.0))
	book.pressed.connect(func() -> void: GrowthUi.history())
	var prize := _prize_text()
	if prize != "" and _next != null:
		var chip := HomeUi.patch(_header, Rect2(), Color(1.0, 0.97, 0.89, 0.94), 14)
		chip.name = "GrowthUnlocks"
		var line := HomeUi.text(chip, "", Rect2(), 14, Palette.WOOD_INK, Palette.WOOD_INK, 0, "UnlocksText")
		var plan := HomeText.fit(line, prize, 190.0, [15, 14] as Array[int], 2)
		var tall := maxf(28.0, HomeText.height_of(int(plan.lines), int(plan.px)) + 8.0)
		var whole := 34.0 + ceilf(float(plan.width)) + 12.0
		chip.size = Vector2(whole, tall)
		chip.position = Vector2(clampf(_now_spot.position.x, 12.0, size.x - whole - 90.0), 84.0)
		line.position = Vector2(34.0, 0.0)
		line.size = Vector2(whole - 44.0, tall)
		art(chip, load("res://assets/sprites/ui/missions/gift.png"), Rect2(7.0, tall / 2.0 - 11.0, 22.0, 22.0), "UnlocksIcon")


## O que ele ganha quando crescer.
func _prize_text() -> String:
	if info.next.is_empty(): return ""
	var texts: PackedStringArray = []
	for text: String in info.next.get("unlocks_text", []):
		for prize: String in text.split(" · "): texts.append(prize)
	return texts[0] if not texts.is_empty() else ""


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


# --- Folha -----------------------------------------------------------------------------------------------------

func _build_sheet() -> void:
	for old: Node in _sheet.get_children():
		_sheet.remove_child(old)
		old.queue_free()
	_tiles.clear()
	_sheet.position = Vector2(0.0, _sheet_top())
	_sheet.size = Vector2(size.x, SHEET)
	_sheet.visible = _sheet_on
	paper(_sheet, size.y - _sheet.position.y)
	var wide := minf(size.x - 24.0, 404.0)
	var left := (size.x - wide) / 2.0
	if info.over:
		_build_over(Rect2(left, 20.0, wide, SHEET - 40.0))
		return
	var ready := bool(info.ready) and _held.is_empty() and _grow_on
	var top := Rect2(left, 13.0, wide, CARD_H)
	if ready and (str(info.wait) == "" or lesson == "first"):  # a aula cumpre o passo da história quando acaba
		_build_grow(top)
	elif ready:
		_build_wait(top)
	else:
		_build_card(top)
	_build_tiles(Rect2(left, 13.0 + CARD_H + 13.0, wide, SHEET - CARD_H - 32.0))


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


func _build_card(rect: Rect2) -> void:
	var req := _chosen()
	if req.is_empty(): return
	var step := view_of(req)
	var finished := done(req)
	var card := box(_sheet, rect, "GrowthNextCard")
	card.set_meta("step", str(req.id))
	card.pivot_offset = rect.size / 2.0
	var inside := Control.new()
	inside.name = "GrowthNextStep"
	inside.size = rect.size
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(inside)
	var disc := HomeUi.pic(inside, "nova_disc", Rect2(9.0, 13.0, 70.0, 70.0), "StepDisc")
	art(disc, GrowthUi.step_art(req), Rect2(11.0, 10.0, 48.0, 48.0), "StepIcon")
	var action := not finished and lesson != "first"
	var words := rect.size.x - 90.0 - (104.0 if action else 14.0)
	var head := HomeUi.text(inside, "", Rect2(90.0, 9.0, words, 24.0), 20, Palette.WOOD_INK, Palette.WOOD_INK, 0, "StepTitle")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HomeText.fit(head, str(step.title), words, [20, 19, 18, 17, 16, 15] as Array[int], 1)
	var counted := not finished and int(step.need) > 1
	var line := HomeUi.text(inside, "", Rect2(90.0, 32.0, words, 34.0 if counted else 52.0), 15, Color(Palette.WOOD_INK, 0.86), Palette.WOOD_INK, 0, "GrowthHint_" + str(step.id))
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.vertical_alignment = VERTICAL_ALIGNMENT_TOP if counted else VERTICAL_ALIGNMENT_CENTER
	HomeText.fit(line, "Feito! Isso já ajudou ele a crescer." if finished else GrowthUi.how(req, step), words, [15, 14, 13] as Array[int], 2 if counted else 3)
	if finished:
		art(inside, CHECK, Rect2(56.0, 56.0, 28.0, 28.0), "StepDone")
		return
	if counted:
		var bar := StepCardUi.bar(float(step.have) / maxf(1.0, float(step.need)), 16.0, "StepBar")
		bar.custom_minimum_size.x = words - 46.0
		inside.add_child(bar)
		bar.position = Vector2(90.0, 69.0)
		bar.size = Vector2(words - 46.0, 16.0)
		var amount := HomeUi.text(inside, "%d/%d" % [step.have, step.need], Rect2(90.0 + words - 42.0, 67.0, 42.0, 20.0), 16, Palette.WOOD_INK, Palette.WOOD_INK, 0, "StepCount")
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not action: return
	var gift := str(step.give) != ""
	var button := go_button(inside, Rect2(rect.size.x - 99.0, 27.0, 90.0, 42.0), str(step.get("action_short", step.action)), gift, 19)
	button.name = "GiveGrowth_" + str(step.give) if gift else "GrowthNextAction"
	button.pressed.connect(step.callback)


## O pedido em destaque: o que a pessoa tocou ou, sem escolha, o que vale fazer agora.
func _chosen() -> Dictionary:
	for req: Dictionary in steps:
		if str(req.id) == selected: return req
	var best := recommended()
	if not best.is_empty() and not _held.has(str(best.id)): return best
	return steps[0] if not steps.is_empty() else {}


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


## Tudo feito: o botão que faz ele crescer, sozinho no lugar do pedido.
func _build_grow(rect: Rect2) -> void:
	var wide := minf(270.0, rect.size.x)
	var button := go_button(_sheet, Rect2(rect.get_center() - Vector2(wide / 2.0, 34.0), Vector2(wide, 68.0)),
		"Mais brilho!" if info.shining else "Crescer!", true, 30)
	button.name = "SilkButton" if info.shining else "GrowButton"
	button.pressed.connect(func() -> void:
		var error := GameState.brighten() if info.shining else GameState.grow()
		if error != "": Events.toast_requested.emit(error))


## Tudo feito, mas a história ainda tem um passo antes.
func _build_wait(rect: Rect2) -> void:
	var card := box(_sheet, rect, "LockHint")
	card.set_meta("reason", str(info.wait))
	var disc := HomeUi.pic(card, "nova_disc", Rect2(9.0, 13.0, 70.0, 70.0), "StepDisc")
	art(disc, load("res://assets/sprites/ui/missions/note.png"), Rect2(11.0, 10.0, 48.0, 48.0), "StepIcon")
	var step := GameState.progress.displayed_main_quest()
	var target: Dictionary = Places.quest_target(step) if step != "" else {}
	var go := lesson == "" and not target.is_empty() and not target.has("growth")
	var words := rect.size.x - 90.0 - (104.0 if go else 14.0)
	var line := HomeUi.text(card, "", Rect2(90.0, 6.0, words, rect.size.y - 14.0), 17, Palette.WOOD_INK, Palette.WOOD_INK, 0, "LockText")
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HomeText.fit(line, str(info.wait), words, [18, 17, 16] as Array[int], 2)
	if go:
		var button := go_button(card, Rect2(rect.size.x - 99.0, 27.0, 90.0, 42.0), "Ir", false, 19)
		button.name = "GrowthNextAction"
		button.pressed.connect(func() -> void: Places.go(target))


func _build_over(rect: Rect2) -> void:
	var line := HomeUi.text(_sheet, "", rect, 22, Palette.WOOD_INK, Palette.WOOD_INK, 0, "GrowthOver")
	HomeText.fit(line, "O Tiro já é grande! Continue cuidando dele todo dia.", rect.size.x - 30.0, [22, 20, 18] as Array[int], 3)


## Colunas para caber tudo sem rolar: poucos pedidos ganham quadradinhos grandes.
static func columns(count: int) -> int:
	return 3 if count <= 6 else (4 if count <= 12 else 5)


func _build_tiles(rect: Rect2) -> void:
	var grid := Control.new()
	grid.name = "GrowthSteps"
	grid.position = rect.position
	grid.size = rect.size
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(grid)
	var cols := columns(steps.size())
	var rows := ceili(float(steps.size()) / cols)
	var gap := 8.0
	var cell := Vector2((rect.size.x - gap * (cols - 1)) / cols, minf((rect.size.y - gap * (rows - 1)) / rows, 112.0))
	var chosen := "" if info.ready else str(_chosen().get("id", ""))
	for i in steps.size():
		var in_row := mini(cols, steps.size() - (i / cols) * cols)
		var shift := (rect.size.x - in_row * cell.x - (in_row - 1) * gap) / 2.0
		var at := Vector2(shift + (i % cols) * (cell.x + gap), (i / cols) * (cell.y + gap))
		var tile := _tile(steps[i], cell, str(steps[i].id) == chosen)
		tile.position = at
		grid.add_child(tile)
		_tiles[str(steps[i].id)] = tile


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


func _tile(req: Dictionary, cell: Vector2, chosen: bool) -> Button:
	var step := view_of(req)
	var finished := done(req)
	var tile := plain_tile(cell, finished, chosen)
	tile.name = ("SilkReq_" if info.shining else "GrowthReq_") + str(req.id)
	tile.set_meta("done", finished)
	var big := cell.y > 90.0
	var name_h := 20.0 if big else 17.0
	var side := minf(cell.x - 14.0, cell.y - name_h - 11.0)
	art(tile, GrowthUi.step_art(req), Rect2((cell.x - side) / 2.0, 6.0, side, side), "StepIcon")
	var label := HomeUi.text(tile, "", Rect2(2.0, cell.y - name_h - 4.0, cell.x - 4.0, name_h), 13, Palette.WOOD_INK, Palette.WOOD_INK, 0, "StepName")
	var sizes: Array[int] = [13, 12]
	if big: sizes = [16, 15, 14, 13]
	HomeText.fit(label, str(step.short), cell.x - 7.0, sizes, 1)
	if finished:
		var medal := 28.0 if big else 23.0
		art(tile, CHECK, Rect2(cell.x - medal + 4.0, -5.0, medal, medal), "StepCheck")
	elif int(step.need) > 1:
		var words := "%d/%d" % [step.have, step.need]
		var wide := HomeText.width_of(words, 13) + 10.0
		var pill := HomeUi.patch(tile, Rect2(cell.x - wide + 3.0, -5.0, wide, 19.0), Palette.WOOD_INK, 9)
		pill.name = "StepCount"
		HomeUi.text(pill, words, Rect2(0, 0, wide, 19), 13, Palette.WOOD_CREAM, Palette.WOOD_INK, 0, "Count")
	tile.pressed.connect(func() -> void: choose(str(req.id)))
	return tile


## Tocar num quadradinho: o pedido em destaque passa a ser ele.
func choose(id: String) -> void:
	if info.get("ready", false) or id == str(_chosen().get("id", "")):
		_bump(_sheet.find_child("GrowthNextCard", false, false) as Control)
		return
	Haptics.tap()
	selected = id
	refresh()
	_bump(_sheet.find_child("GrowthNextCard", false, false) as Control)


func _bump(card: Control) -> void:
	if card == null: return
	_anim.run(&"card", 240, func(p: float) -> void:
		if is_instance_valid(card): card.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.45, 1.0], [0.94, 1.03, 1.0], p)))


func tile(id: String) -> Button:
	return _tiles.get(id) as Button


## Quadradinho num ponto da tela (a lição deixa a pessoa tocar num de verdade).
func tile_at(point: Vector2) -> String:
	for id: String in _tiles:
		if (_tiles[id] as Control).get_global_rect().has_point(global_position + point): return id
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
		_level = goal_level()
		refresh()
	_slide_in(0.0)
	_stamp_held(520.0)


## A folha sobe e os quadradinhos chegam em fila.
func _slide_in(delay: float) -> void:
	if Motion.reduced: return
	var top := _sheet_top()
	_anim.run(&"sheet", 300, func(p: float) -> void: _sheet.position.y = top + 60.0 * (1.0 - p), HomeAnim.EASE_OUT, delay)
	var order := 0
	for id: String in _tiles:
		var tile_node := _tiles[id] as Control
		_anim.run([&"tile", id], 260, func(p: float) -> void:
			if is_instance_valid(tile_node):
				tile_node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.6, 1.06, 1.0], p))
				tile_node.modulate.a = minf(1.0, p * 2.0), HomeAnim.EASE_OUT, delay + 90.0 + order * 34.0)
		order += 1


func _stamp_held(delay: float) -> void:
	if _held.is_empty(): return
	_anim.run(&"stamp", 1, func(_p: float) -> void: pass, HomeAnim.LINEAR, delay, func() -> void:
		if _held.is_empty(): return
		stamp(_held[0])
		_stamp_held(430.0))


## Um quadradinho ganha o carimbo verde; a régua e a pintura sobem um pedaço.
func stamp(id: String) -> void:
	if not _held.has(id): return
	_held.erase(id)
	refresh()
	Haptics.success()
	var node := _tiles.get(id) as Control
	if node == null: return
	node.z_index = 1
	var check := node.find_child("StepCheck", false, false) as Control
	if check != null: check.pivot_offset = check.size / 2.0
	_anim.run([&"tile", id], 380, func(p: float) -> void:
		if not is_instance_valid(node): return
		node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [1.0, 1.16, 0.97, 1.0], p))
		if check != null: check.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 0.75, 1.0], [2.4, 0.85, 1.1, 1.0], p)))


# --- Lições ----------------------------------------------------------------------------------------------------

## Segura a tela no começo da história: nada feito, folha fora, próximo Tiro ainda não apareceu.
func _begin_lesson() -> void:
	_held.clear()
	fresh.clear()
	for req: Dictionary in steps:
		if bool(req.done) and lesson == "first": _held.append(str(req.id))
	_show_next = lesson != "first"
	_grow_on = lesson != "first"
	_sheet_on = lesson == "check"
	_signature = ""
	_feet = _feet_target()
	_level = goal_level()
	refresh()
	talk.finished.connect(_lesson_done, CONNECT_ONE_SHOT)
	talk.start("lais", _beats())


func _say(key: String) -> String:
	var texts: Dictionary = Database.week_story.growth_lesson[lesson]
	return str(texts[key]).replace("{now}", str(info.current.name)).replace("{next}", str(info.next.get("name", ""))).replace("{left}", str(steps.size() - count_done()))


func _beats() -> Array:
	match lesson:
		"first":
			return [
				{"text": _say("today")},
				{"text": _say("tomorrow"), "enter": _reveal_next, "hold": 0.9},
				{"text": _say("steps"), "enter": _reveal_sheet, "hold": 0.9},
				{"text": _say("stamp"), "enter": _stamp_all, "hold": 2.4},
				{"text": _say("grow"), "enter": _reveal_grow, "hold": 0.8}]
		"list":
			return [
				{"text": _say("next"), "enter": _hop_next, "hold": 0.7},
				{"text": _say("steps"), "enter": _reveal_sheet, "hold": 0.9},
				{"text": _say("tap"), "target": _some_tile, "hit": _tap_tile, "hold": 0.5},
				{"text": _say("back")}]
		"tour":
			return [
				{"text": _say("next"), "enter": _hop_next, "hold": 0.7},
				{"text": _say("steps"), "enter": _reveal_sheet, "hold": 0.9},
				{"text": _say("tap"), "target": _some_tile, "hit": _tap_tile, "hold": 0.5}]
	return [{"text": _say("next"), "enter": _hop_next, "hold": 0.6}, {"text": _say("steps")}]


func _reveal_next() -> void:
	_show_next = true
	_layout_scene()
	var spot := _next_spot
	spot.pivot_offset = Vector2(spot.size.x / 2.0, spot.size.y)
	_anim.run(&"next", 480, func(p: float) -> void:
		spot.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.3, 1.07, 1.0], p))
		spot.modulate.a = minf(1.0, p * 2.5)
		_ruler.modulate.a = p)
	var slide := _now_spot.position.x
	_anim.run(&"now", 420, func(p: float) -> void: _now_spot.position.x = lerpf(size.x * 0.42 - _now_spot.size.x / 2.0, slide, p))


func _hop_next() -> void:
	if _next == null: return
	var spot := _next_spot
	spot.pivot_offset = Vector2(spot.size.x / 2.0, spot.size.y)
	_anim.run(&"next", 420, func(p: float) -> void:
		spot.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [0.9, 1.08, 1.0], p)))


func _reveal_sheet() -> void:
	_sheet_on = true
	_signature = ""
	refresh()
	_slide_in(120.0)
	var from := _feet
	_anim.run(&"room", 420, func(p: float) -> void:
		_feet = lerpf(from, _feet_target(), p)
		_layout_scene(), HomeAnim.EASE_IN_OUT)


## A última fala: o botão de crescer aparece com ela, não antes.
func _reveal_grow() -> void:
	_grow_on = true
	_signature = ""
	refresh()
	for piece: String in ["GrowButton", "LockHint"]:
		var node := _sheet.find_child(piece, false, false) as Control
		if node == null: continue
		node.pivot_offset = node.size / 2.0
		_anim.run(&"grow", 460, func(p: float) -> void:
			if is_instance_valid(node): node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.55, 1.0], [0.3, 1.1, 1.0], p)))


func _stamp_all() -> void:
	_stamp_held(300.0)


## O quadradinho que a mãozinha mostra: um que não é o do cartão, para a troca aparecer.
func _some_tile() -> Rect2:
	var now := str(_chosen().get("id", ""))
	for req: Dictionary in steps:
		if not done(req) and str(req.id) != now and str(req.type) != "deliver" and tile(str(req.id)) != null:
			return tile(str(req.id)).get_global_rect()
	return Rect2()


func _tap_tile(point: Vector2) -> bool:
	var id := tile_at(point)
	if id == "": return false
	choose(id)
	return true


func _lesson_done() -> void:
	var finished := lesson
	lesson = ""
	_held.clear()
	_grow_on = true
	_sheet_on = true
	_feet = _feet_target()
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
