class_name FishAlmanac
extends Control
## Almanaque dos peixes (pesca v2): livro ilustrado por cima da lagoa ou do jogo, com o menu do jogo embaixo
## (docs/plans/pesca_v2/02_PEIXES.md). `open(host, peixe, on_close)`, `current()`, `close()`.
## Índice (marcadores Raso · Meio · Fundo · Lendas, grade de cartões) e página de cada peixe, que se vira
## arrastando de lado ou pelas setas. O que aparece depende do conhecimento (`GameState.fish_known`, 0–3).
## Tudo é montado em unidades de 360 de largura; a altura extra vira respiro entre os blocos.
##
## Nós (testes): `AlmanacRoot`, `AlmanacClose`, `AlmanacBack`, `AlmanacTab_<fundo>`, `AlmanacIndex_<fundo>`,
## `AlmanacCard_<id>`, `AlmanacPage_<id>`, `PagePrev`, `PageNext`, `Take_rod|bait|piece`, `CallCard`, `FightCard`,
## `AlmanacRuler`, `AlmanacNote`, `AlmanacSpeech`, `AlmanacStamp`, `WherePop`. Toque = meta `on_tap`.

const W := 360.0
const BASE_H := 780.0
const BANDS := ["raso", "meio", "fundo", "lendas"]
const BAND_NAME := {"raso": "Raso", "meio": "Meio", "fundo": "Fundo", "lendas": "Lendas"}
const BAND_ICON := {"raso": "lily", "meio": "log_small", "fundo": "rock_cave", "lendas": "trophy"}
const BAND_FLOAT := {"raso": "float_leaf", "meio": "float_wave", "fundo": "float_stars", "lendas": "float_gold"}
const ROD_SHORT := {"bamboo_rod": "Bambu", "reel_rod": "Molinete", "angler_rod": "Pescador"}
const BAIT_SHORT := {"bait_worm": "Minhoca", "bait_dough": "Massa", "bait_lure": "Artificial", "golden_worm": "Minhoca gorda"}
const LEGEND_NICK := {"legend_barriguda": "tambaqui gigante", "legend_relampago": "tucunaré prateado", "legend_vovo": "pintado velhinho"}
## Onde começa cada bloco da página do peixe na tela mais baixa (o guia aponta para eles).
const Y_TITLE := 184.0
const Y_TAKES := 247.0
const Y_TRICKS := 336.0
const Y_RULER := 504.0
const Y_NOTE := 582.0
const INK := Color("4a2a10")
const SOFT := Color("7a5430")
const ORANGE := Color("a9500a")
const CREAM := Color("fff6e0")
const PAPER_LINE := Color(0.55, 0.40, 0.24, 0.38)
const TABLE := Color("5a3019")
const TURN := 0.25

static var _current: FishAlmanac
static var _last_band := "raso"

var band := "raso"
var page_id := ""        ## "" = índice
var _on_close := Callable()
var _casca: Node
var _root: Control
var _book: Control
var _leaf: Control
var _tabs: Control       ## os quatro fundos, marcadores na beirada da folha
var _under: Array[CanvasItem] = []  ## telas de trás, escondidas enquanto o livro está aberto
var _chrome: Control
var _pop: Control
var _shade: ColorRect
var _page: Control       ## página (ou índice) à vista
var _other: Control      ## vizinha, durante o arrasto
var _other_dir := 0
var _tween: Tween
var _down := false
var _dragging := false
var _press := Vector2.ZERO
var _drag := 0.0
var _height := BASE_H
var _closed := false
var _to_lake := false  ## aberto por um toque num peixe da lagoa: o voltar fecha o livro


# --- API --------------------------------------------------------------------------------------------------------

static func open(host: Node, fish_id := "", on_close := Callable()) -> FishAlmanac:
	if not Packs.has_all(["lagoa"]):
		PackGate.open(["lagoa"], func() -> void: FishAlmanac.open(host, fish_id, on_close), on_close)
		return null
	if is_instance_valid(_current) and not _current._closed:
		_current._shut()
	var almanac := FishAlmanac.new()
	almanac._on_close = on_close
	almanac._casca = _find_casca(host)
	_current = almanac
	var parent: Node = host if host != null else (Engine.get_main_loop() as SceneTree).root
	Events.sheet_close_requested.emit()
	for screen: CanvasItem in [LakeGame.current, NotebookScreen.current()]:
		if is_instance_valid(screen) and screen.visible:
			screen.hide()
			almanac._under.append(screen)
	parent.add_child(almanac)
	if fish_id != "" and not _entry(fish_id).is_empty():
		almanac.show_page(fish_id)
	else:
		almanac.show_index(_last_band)
	if AlmanacGuide.due():
		AlmanacGuide.start(almanac)
	return almanac


static func current() -> FishAlmanac:
	return _current if is_instance_valid(_current) and not _current._closed else null


static func close() -> void:
	var almanac := current()
	if almanac != null:
		almanac._shut()


static func _find_casca(host: Node) -> Node:
	var node := host
	while node != null and not node.has_method("set_hud_hidden"):
		node = node.get_parent()
	if node == null and host != null and host.is_inside_tree():
		node = host.get_tree().root.get_node_or_null("Main")
	return node


## Peixes na ordem do livro: os três fundos e, nas Lendas, o dourado e os três lendários.
static func entries() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var golden: Array[String] = []
	for zone: String in ["raso", "meio", "fundo"]:
		for id: String in Database.fishing.fish:
			var def: Dictionary = Database.fishing.fish[id]
			if bool(def.get("secret", false)):
				if id not in golden and not GameState.secret_hidden(id):
					golden.append(id)
			elif str(def.zone) == zone:
				list.append({"id": id, "band": zone, "kind": "fish"})
	for id in golden:
		list.append({"id": id, "band": "lendas", "kind": "fish"})
	for id: String in Database.fishing.get("legends", {}):
		list.append({"id": id, "band": "lendas", "kind": "legend"})
	return list


static func _entry(id: String) -> Dictionary:
	for entry in entries():
		if str(entry.id) == id:
			return entry
	return {}


static func level_of(id: String) -> int:
	if Database.fishing.get("legends", {}).has(id):
		var saved: Dictionary = GameState.fishing.legends.get(id, {})
		return 2 if int(saved.get("count", 0)) > 0 else (1 if not saved.is_empty() else 0)
	return GameState.fish_known(id)


## Já apareceu na água (cor, nome, onde vive e "Para chamar"); a lenda segue o próprio registro.
static func _seen(id: String) -> bool:
	if Database.fishing.get("legends", {}).has(id):
		return level_of(id) > 0
	return LakeGame.seen(id)


static func _seen_key(id: String) -> String:
	return "almanac:%s:%d" % [id, level_of(id)]


static func is_new(id: String) -> bool:
	return level_of(id) > 0 and not GameState.progress.seen.has(_seen_key(id))


static func any_new() -> bool:
	return entries().any(func(entry: Dictionary) -> bool: return is_new(str(entry.id)))


# --- Casca ------------------------------------------------------------------------------------------------------

func _init() -> void:
	name = "FishAlmanac"
	z_index = 4  # abaixo da barra de abas, como as outras telas
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root = Control.new()
	_root.name = "AlmanacRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.offset_bottom = -ScreenBar.tall(get_viewport_rect().size.x)  # dali para baixo o dedo é das abas
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_root.gui_input.connect(_on_input)
	add_child(_root)
	_height = maxf(BASE_H, _root.get_viewport_rect().size.y)
	var table := ColorRect.new()
	table.color = TABLE
	table.set_anchors_preset(Control.PRESET_FULL_RECT)
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(table)
	move_child(table, 0)
	_book = _node(_root, "Book", Rect2(0, 0, W, _height))
	_build_paper()
	_leaf = _node(_book, "Leaf", Rect2(18, 20, 320, _height - ScreenBar.tall(_root.get_viewport_rect().size.x) - 20.0))
	_leaf.clip_contents = true
	_shade = ColorRect.new()
	_shade.color = Color(0.35, 0.2, 0.08, 0.22)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.visible = false
	_leaf.add_child(_shade)
	_tabs = _node(_book, "Tabs", Rect2(0, 0, W, _height))
	_chrome = _node(_book, "Chrome", Rect2(0, 0, W, _height))
	_pop = _node(_book, "Pop", Rect2(0, 0, W, _height))
	_root.resized.connect(_center)
	_center()
	Events.world_requested.connect(_on_world)
	if _casca != null:
		_casca.call("set_hud_hidden", "fish_almanac", true)
		_casca.call("set_tabs_over", true)


func _center() -> void:
	if _book != null:
		_book.position = Vector2(floorf((_root.size.x - W) / 2.0), 0)


## Onde a página começa na tela (o guia soma isto às medidas dela).
func page_at() -> Vector2:
	return _book.position


## A página de papel: estica só o miolo liso (espiral, cantos e desenhos ficam como foram pintados).
func _build_paper() -> void:
	var tex := LakeArt.tex("page")
	var k := W / tex.get_width()
	var paper := NinePatchRect.new()
	paper.name = "Paper"
	paper.texture = tex
	paper.patch_margin_top = 900
	paper.patch_margin_bottom = 470
	paper.scale = Vector2(k, k)
	paper.size = Vector2(tex.get_width(), _height / k)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(paper)


func _shut() -> void:
	if _closed:
		return
	_closed = true
	if Events.world_requested.is_connected(_on_world):
		Events.world_requested.disconnect(_on_world)
	if _casca != null and is_instance_valid(_casca):
		_casca.call("set_hud_hidden", "fish_almanac", false)
		_casca.call("set_tabs_over", false)
	for node in _under:
		if is_instance_valid(node):
			node.show()
	_under.clear()
	if _current == self:
		_current = null
	visible = false
	queue_free()
	if _on_close.is_valid():
		_on_close.call()


func _exit_tree() -> void:
	if not _closed:
		_shut()


func _on_world(_world: String, _place: String = "") -> void:
	_shut()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_shut()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		_shut()


func _process(delta: float) -> void:
	if Motion.reduced or _page == null or not is_instance_valid(_page):
		return
	for step: Callable in _page.get_meta("anim", []):
		step.call(delta)


# --- Toque e virar a página -------------------------------------------------------------------------------------

func _on_input(event: InputEvent) -> void:
	_root.accept_event()
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_finish_turn()
			_down = true
			_dragging = false
			_press = button.global_position
			_drag = 0.0
		elif _down:
			_down = false
			if _dragging:
				_release()
			elif button.global_position.distance_to(_press) < 14.0:
				_click(button.global_position)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _down and page_id != "":
		var moved := motion.global_position - _press
		if not _dragging and absf(moved.x) > 12.0 and absf(moved.x) > absf(moved.y):
			_dragging = true
			_clear_pop()
		if _dragging:
			_drag_to(moved.x)


func _click(at: Vector2) -> void:
	if _pop.get_child_count() > 0:
		_clear_pop()
		return
	for holder: Control in [_chrome, _tabs, _page]:
		var hit := _hit(holder, at)
		if hit != null:
			(hit.get_meta("on_tap") as Callable).call()
			return


func _hit(node: Node, at: Vector2) -> Control:
	if node == null:
		return null
	for i in range(node.get_child_count() - 1, -1, -1):
		var child := node.get_child(i) as Control
		if child == null or not child.visible:
			continue
		var found := _hit(child, at)
		if found != null:
			return found
		if child.has_meta("on_tap") and child.get_global_rect().has_point(at):
			return child
	return null


func _neighbor(dir: int) -> String:
	var list := entries()
	for i in list.size():
		if str(list[i].id) == page_id:
			return str(list[i + dir].id) if i + dir >= 0 and i + dir < list.size() else ""
	return ""


func _drag_to(amount: float) -> void:
	var dir := -1 if amount > 0.0 else 1
	var id := _neighbor(dir)
	if dir != _other_dir:
		_drop_other()
		if id != "":
			_other = _make_page(id)
			_leaf.add_child(_other)
			_other_dir = dir
	_drag = amount if id != "" else amount * 0.25
	_place(_drag)


func _rest() -> Vector2:
	return -_leaf.position


func _place(amount: float) -> void:
	var rest := _rest()
	_page.position = rest + Vector2(amount, 0)
	if _other != null:
		_other.position = rest + Vector2(amount + _other_dir * _leaf.size.x, 0)
	_shade.visible = _other != null and absf(amount) > 1.0
	_shade.position = Vector2(amount + (_leaf.size.x if _other_dir > 0 else 0.0) - 3.0, 0)
	_shade.size = Vector2(6, _leaf.size.y)


func _release() -> void:
	_dragging = false
	if _other != null and absf(_drag) > 64.0:
		_commit()
		return
	_animate(0.0, func() -> void: _drop_other())


func _commit() -> void:
	var target := -_other_dir * _leaf.size.x
	_animate(target, func() -> void:
		var old := _page
		_page = _other
		_other = null
		_other_dir = 0
		page_id = str(_page.get_meta("fish"))
		old.queue_free()
		_shade.visible = false
		_place(0.0)
		_after_page())


func _animate(target: float, done: Callable) -> void:
	_finish_turn()
	if Motion.reduced:
		_place(target)
		done.call()
		return
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_place, _drag, target, TURN)
	_tween.tween_callback(done)


func _finish_turn() -> void:
	if _tween != null and _tween.is_valid() and _tween.is_running():
		_tween.custom_step(TURN)
	_tween = null


func _drop_other() -> void:
	if _other != null:
		_other.queue_free()
	_other = null
	_other_dir = 0
	_shade.visible = false


## Vira uma folha pelas setas (`dir` -1 anterior, 1 próxima).
func turn(dir: int) -> void:
	_finish_turn()
	var id := _neighbor(dir)
	if page_id == "" or id == "":
		return
	_clear_pop()
	_drop_other()
	_other = _make_page(id)
	_leaf.add_child(_other)
	_other_dir = dir
	_drag = 0.0
	_place(0.0)
	_commit()


# --- Trocar de tela ---------------------------------------------------------------------------------------------

## O voltar da página passa a devolver à lagoa (na mesma mira), em vez de ir ao índice.
func back_to_lake() -> void:
	_to_lake = true
	_build_chrome()


func show_index(to_band: String) -> void:
	_finish_turn()
	_drop_other()
	_clear_pop()
	band = to_band if to_band in BANDS else "raso"
	_last_band = band
	page_id = ""
	_swap(_make_index(band))
	_sync_tabs()
	_build_chrome()


func show_page(id: String) -> void:
	_finish_turn()
	_drop_other()
	_clear_pop()
	page_id = id
	_swap(_make_page(id))
	_after_page()


func _swap(node: Control) -> void:
	if _page != null:
		_leaf.remove_child(_page)
		_page.queue_free()
	_page = node
	_leaf.add_child(node)
	_page.position = _rest()


func _after_page() -> void:
	band = str(_entry(page_id).band)
	_last_band = band
	if is_new(page_id):
		GameState.mark_seen([_seen_key(page_id)] as Array[String])  # antes dos marcadores: o ponto já some
	_sync_tabs()
	_build_chrome()


## Os quatro fundos, na beirada da folha: o da vez sai mais para fora, e a novidade fica no canto.
func _sync_tabs() -> void:
	_clear(_tabs)
	for i in BANDS.size():
		var id: String = BANDS[i]
		var on := id == band
		var holder := _node(_tabs, "AlmanacTab_" + id, Rect2(307.0 if on else 313.0, 96.0 + i * 68.0, 47, 62))
		var art := _pic(holder, LakeArt.tex("tab_%d" % i), Rect2(0, 0, 47, 62), "", TextureRect.STRETCH_SCALE)
		art.modulate = Color.WHITE if on else Color(0.86, 0.84, 0.82)
		_pic(holder, LakeArt.tex(str(BAND_ICON[id])), Rect2(10, 6, 30, 30), "Icon")
		var label := _label(holder, BAND_NAME[id], Rect2(-3, 38, 50, 18), 12, CREAM, 1, "Name", 12)
		label.add_theme_color_override("font_outline_color", Color("3b2008"))
		label.add_theme_constant_override("outline_size", 4)
		if entries().any(func(entry: Dictionary) -> bool: return str(entry.band) == id and is_new(str(entry.id))):
			_dot(holder, Vector2(12, 11))
		holder.set_meta("selected", on)
		holder.set_meta("on_tap", show_index.bind(id))


func _build_chrome() -> void:
	_clear(_chrome)
	if page_id == "":
		_round(_chrome, "AlmanacClose", "btn_back", Vector2(22, 20)).set_meta("on_tap", _shut)
		return
	_round(_chrome, "AlmanacBack", "btn_back", Vector2(22, 20)).set_meta("on_tap", func() -> void:
		if _to_lake:
			_shut()
		else:
			show_index(band))
	if _neighbor(-1) != "":
		_chevron("PagePrev", Vector2(24, 96), -1)
	if _neighbor(1) != "":
		_chevron("PageNext", Vector2(264, 96), 1)


func _round(parent: Control, node_name: String, art: String, at: Vector2) -> Control:
	var holder := _node(parent, node_name, Rect2(at, Vector2(46, 46)))
	_pic(holder, LakeArt.tex(art), Rect2(0, 0, 46, 46), "Art")
	return holder


## Seta pequena de virar a folha, na beirada da vinheta (alvo de 44, disco menor que o voltar).
func _chevron(node_name: String, at: Vector2, dir: int) -> void:
	var holder := _node(_chrome, node_name, Rect2(at, Vector2(44, 44)))
	holder.draw.connect(func() -> void:
		var c := Vector2(22, 22)
		holder.draw_circle(c, 15.0, Color(0.23, 0.12, 0.03, 0.55), true, -1.0, true)
		holder.draw_circle(c, 13.0, Color("fff3d8"), true, -1.0, true)
		var tip := c + Vector2(4.0 * dir, 0)
		holder.draw_polyline(PackedVector2Array([tip + Vector2(-7.0 * dir, -7), tip, tip + Vector2(-7.0 * dir, 7)]), Color("5b3417"), 4.0, true))
	holder.set_meta("on_tap", turn.bind(dir))


# --- Índice -----------------------------------------------------------------------------------------------------

func _make_index(of_band: String) -> Control:
	var page := _node(null, "AlmanacIndex_" + of_band, Rect2(0, 0, W, _height))
	var anim: Array[Callable] = []
	var extra := _height - BASE_H
	_label(page, "Almanaque dos peixes", Rect2(70, 25, 232, 36), 22, INK, 1, "Title", 18)
	_pic(page, LakeArt.tex("vignette_" + of_band), Rect2(22, 60 + extra * 0.15, 288, 180), "Vignette")
	var list := entries().filter(func(entry: Dictionary) -> bool: return str(entry.band) == of_band)
	_counter(page, of_band, list, 132.0 + extra * 0.15)
	var top := 248.0 + extra * 0.3
	var bottom := 664.0 + extra * 0.9
	var rows := ceili(list.size() / 2.0)
	var card_h := minf(188.0 if rows == 2 else 150.0, (bottom - top - (rows - 1) * 8.0) / rows)
	var offset := (bottom - top - rows * card_h - (rows - 1) * 8.0) / 2.0
	for i in list.size():
		var rect := Rect2(27.0 + (i % 2) * 142.0, top + offset + (i / 2) * (card_h + 8.0), 137.0, card_h)
		_card(page, list[i], rect, anim, i)
	page.set_meta("anim", anim)
	return page


func _counter(page: Control, of_band: String, list: Array, y: float) -> void:
	var caught := list.filter(func(entry: Dictionary) -> bool:
		return level_of(str(entry.id)) >= 2 and (of_band != "lendas" or str(entry.kind) == "legend")).size()
	var total := list.size() if of_band != "lendas" else list.filter(func(entry: Dictionary) -> bool: return str(entry.kind) == "legend").size()
	var done := caught >= total
	var holder := _node(page, "AlmanacCounter", Rect2(58, y, 216, 46))
	_patch(holder, "card_gold" if done else "card", Rect2(0, 0, 216, 46))
	_label(holder, "%d/%d" % [caught, total], Rect2(10, 8, 52, 30), 22, INK, 1, "Count")
	var line := ColorRect.new()
	line.color = PAPER_LINE
	line.position = Vector2(68, 11)
	line.size = Vector2(1.5, 24)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(line)
	if done:
		_pic(holder, LakeArt.tex("paw_on"), Rect2(78, 8, 30, 30), "Done")
		_label(holder, "Completo!", Rect2(112, 8, 94, 30), 15, ORANGE, 0, "PrizeText")
		return
	_label(holder, "Prêmio", Rect2(76, 8, 54, 30), 14, SOFT, 0, "PrizeText", 12)
	if of_band == "lendas":
		_pic(holder, LakeArt.tex("trophy"), Rect2(132, 8, 30, 30), "PrizeTrophy")
		_pic(holder, LakeArt.tex("float_gold"), Rect2(170, 6, 34, 34), "PrizeFloat")
		return
	_pic(holder, UiKit.ui_icon("coin"), Rect2(130, 12, 22, 22), "PrizeCoin")
	_label(holder, str(int(LakeFishing.data().rewards.almanac_coins)), Rect2(153, 8, 26, 30), 15, INK, 0, "PrizeCoins")
	_pic(holder, LakeArt.tex(BAND_FLOAT[of_band]), Rect2(178, 6, 30, 34), "PrizeFloat")


func _card(page: Control, entry: Dictionary, rect: Rect2, anim: Array[Callable], index: int) -> void:
	var id := str(entry.id)
	var level := level_of(id)
	var legend := str(entry.kind) == "legend"
	var card := _node(page, "AlmanacCard_" + id, rect)
	card.set_meta("level", level)
	card.set_meta("on_tap", show_page.bind(id))
	_patch(card, "card_grey" if level == 0 else ("card_gold" if level >= 3 or (legend and level >= 2) else "card"), Rect2(Vector2.ZERO, rect.size))
	var art_h := rect.size.y - 62.0
	var size_u := LakeArt.size(LakeArt.fish_piece(id))
	var length := minf(rect.size.x - 24.0, (art_h + 14.0) * size_u.x / size_u.y)
	var fish := _fish(card, id, Vector2(rect.size.x / 2.0, 8.0 + art_h / 2.0), length, level < 2)
	_swim(anim, fish, Vector2(rect.size.x / 2.0, 8.0 + art_h / 2.0), 3.0, float(index) * 1.3, false)
	var title := "???" if not _seen(id) else _name_of(id)
	_label(card, title, Rect2(6, rect.size.y - 52.0, rect.size.x - 12.0, 22), 15, INK if _seen(id) else SOFT, 1, "Caption", 14)
	if legend:
		var cup := _pic(card, LakeArt.tex("trophy"), Rect2(rect.size.x / 2.0 - 13.0, rect.size.y - 30.0, 26, 22), "Trophy")
		cup.modulate = Color.WHITE if level >= 2 else Color(0.35, 0.3, 0.3, 0.35)
	else:
		_paws(card, Vector2(rect.size.x / 2.0 - 31.0, rect.size.y - 29.0), 20.0, level, id)
	if is_new(id):
		_dot(card, Vector2(rect.size.x - 15.0, 15.0))


# --- Página -----------------------------------------------------------------------------------------------------

func _make_page(id: String) -> Control:
	var entry := _entry(id)
	var legend := str(entry.kind) == "legend"
	var level := level_of(id)
	var page := _node(null, "AlmanacPage_" + id, Rect2(0, 0, W, _height))
	page.set_meta("fish", id)
	page.set_meta("level", level)
	var anim: Array[Callable] = []
	var gap := (_height - BASE_H) / 5.0
	_hero(page, entry, level, anim)
	_title(page, entry, level, gap)
	_takes(page, entry, level, Y_TAKES + gap)
	_tricks(page, entry, level, Y_TRICKS + gap * 2.0, anim)
	_ruler(page, entry, level, Y_RULER + gap * 3.0)
	_note(page, entry, level, Y_NOTE + gap * 4.0)
	page.set_meta("anim", anim)
	return page


static func _def(id: String) -> Dictionary:
	if Database.fishing.get("legends", {}).has(id):
		return Database.fishing.legends[id]
	return Database.fishing.fish[id]


static func _species(id: String) -> String:
	return str(Database.fishing.legends[id].species) if Database.fishing.get("legends", {}).has(id) else id


static func _name_of(id: String) -> String:
	if Database.fishing.get("legends", {}).has(id):
		return str(Database.fishing.legends[id].name)
	return Database.item_name(id)


func _hero(page: Control, entry: Dictionary, level: int, anim: Array[Callable]) -> void:
	var id := str(entry.id)
	var species: Dictionary = Database.fishing.fish[_species(id)]
	var vignette: String = "lendas" if str(entry.band) == "lendas" else str(species.zone)
	_pic(page, LakeArt.tex("vignette_" + vignette), Rect2(22, 20, 288, 172), "Vignette", TextureRect.STRETCH_SCALE)
	var size_u := LakeArt.size(LakeArt.fish_piece(id))
	var length := minf(156.0, 100.0 * size_u.x / size_u.y)
	var center := Vector2(166, 130)
	var fish := _fish(page, id, center, length, not _seen(id))
	fish.name = "HeroFish"
	_swim(anim, fish, center, 18.0, 0.0, true)
	if _seen(id):
		var speech := _node(page, "AlmanacSpeech", Rect2(86, 14, 164, 76))
		_pic(speech, LakeArt.tex("speech"), Rect2(0, 0, 164, 76), "", TextureRect.STRETCH_SCALE)
		var says := str(_def(id).get("says", "…")) if level >= 2 else "?"
		_label(speech, says, Rect2(14, 6, 136, 54), 14 if says.length() < 24 else 13, INK, 1, "Says", 12, 3)
		speech.modulate = Color(1, 1, 1, 1.0 if level >= 2 else 0.65)
	var tier := 3 if str(entry.kind) == "legend" else int(species.get("rarity", 0))
	page.add_child(LakeArt.rarity_badge(tier, Vector2(32, 156), 28.0))
	var hour := str(species.get("hour", "any"))
	if hour != "any":
		_pic(page, LakeArt.tex("badge_moon" if hour == "night" else "badge_sun"), Rect2(260, 150, 40, 40), "HourBadge")


func _title(page: Control, entry: Dictionary, level: int, gap: float) -> void:
	var id := str(entry.id)
	var legend := str(entry.kind) == "legend"
	var y := Y_TITLE + gap * 0.5
	var species: Dictionary = Database.fishing.fish[_species(id)]
	var seen := _seen(id)
	var title := "???" if not seen else _name_of(id)
	var golden := str(entry.band) == "lendas" and seen
	var heading := _label(page, title, Rect2(27, y, 278, 36), 29, Color("8a5200") if golden else INK, 1, "FishName", 20)
	if golden:
		heading.add_theme_color_override("font_outline_color", Color("ffd45a"))
		heading.add_theme_constant_override("outline_size", 7)
	var nick := ""
	if not seen:
		var zone: String = BAND_NAME[str(species.zone)]
		var when: String = {"night": " à noite", "morning": " de manhã"}.get(str(species.get("hour", "any")), "")
		var lure := str(BAIT_SHORT.get(str(species.bait), "isca")).to_lower()
		nick = "um vulto enorme no %s" % zone if legend else "%s%s · %s" % [zone, when, lure]
	else:
		nick = str(LEGEND_NICK.get(id, "gigante")) if legend else str(species.get("nick", ""))
	var label := _label(page, nick, Rect2(94, y + 37.0, 144, 22) if seen else Rect2(30, y + 37.0, 202, 22), 16, ORANGE, 1, "Nick", 12)
	var width := minf(label.size.x, _font().get_string_size(nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
	var stroke := ColorRect.new()
	stroke.name = "Stroke"
	stroke.color = Color(ORANGE, 0.6)
	stroke.position = Vector2(166.0 - width * 0.35, y + 59.0)
	stroke.size = Vector2(width * 0.7, 2)
	stroke.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(stroke)
	if legend:
		var cup := _pic(page, LakeArt.tex("trophy"), Rect2(262, y + 32.0, 34, 28), "PawRow")
		cup.modulate = Color.WHITE if level >= 2 else Color(0.35, 0.3, 0.3, 0.35)
	else:
		_paws(page, Vector2(240, y + 38.0), 20.0, level, id).name = "PawRow"
	if seen:
		_use_button(page, id, y)


## "Usar": deixa na linha a isca e a ajuda deste peixe (a vara é sempre a melhor que a pessoa tem).
func _use_button(page: Control, id: String, y: float) -> void:
	var holder := _node(page, "UseKit", Rect2(28, y + 22.0, 62, 44))
	var back := _node(holder, "Back", Rect2(0, 10, 62, 29))
	_round_box(back, Color("5cc05a"), 13, Color("2c6e33"))
	var label := _label(holder, "Usar", Rect2(0, 13, 62, 22), 15, Color.WHITE, 1, "Text", 14)
	label.add_theme_color_override("font_outline_color", Color("1f5a26"))
	label.add_theme_constant_override("outline_size", 5)
	holder.set_meta("on_tap", use_kit.bind(id, Vector2(59.0, y + 30.0)))


func use_kit(id: String, at: Vector2) -> void:
	var species := LakeFishing.species_def(id)
	var bait := str(species.bait)
	var piece := str(species.get("piece", ""))
	var lake := LakeGame.current if LakeGame.running() and LakeGame.current.phase == "play" else null
	if lake != null and (lake.run == null or lake.run.state != "lake"):
		lake = null
	var missing: Array[String] = []
	var where := ""
	var allowed := GameState.bait_allowed(GameState.current_rod(), bait)
	if not allowed:
		var rod := TackleKit.rod_for(bait)
		missing.append(str(Database.fishing.rods[rod].name))
		where = str(TackleKit.where("rod", rod).text)
	if GameState.bait_resting(bait):
		missing.append(Database.item_name(bait))
		if where == "":
			where = "Só volta amanhã"
	elif GameState.inventory.count(bait) <= 0:
		missing.append(Database.item_name(bait))
		if where == "":
			where = str(TackleKit.where("bait", bait).text)
	elif allowed:
		if lake != null:
			lake.pick_bait(bait)
		else:
			GameState.choose_bait(bait)
	if piece != "":
		if not GameState.has_piece(piece):
			missing.append(str(Database.fishing.pieces[piece].name))
			if where == "":
				where = str(TackleKit.where("piece", piece).text)
		elif lake != null:
			lake.pick_help(piece)
		else:
			GameState.choose_piece(piece)
	Haptics.tap()
	show_page(page_id)  # os certos e errados mudam na hora
	if missing.is_empty():
		_show_where("Pronto!", "Isca e ajuda na linha.", at + Vector2(100, 0))
	else:
		_show_where("Falta: " + ", ".join(missing), where, at + Vector2(100, 0))


func _takes(page: Control, entry: Dictionary, level: int, y: float) -> void:
	var id := str(entry.id)
	var species_id := _species(id)
	var species: Dictionary = Database.fishing.fish[species_id]
	var bait := str(species.bait)
	var rod := CodexSections.fish_rod(species_id)
	if rod == "":
		rod = str(Database.fishing.rods.keys()[0])
	var piece := str(species.get("piece", ""))
	var slots := ["rod", "bait", "piece"]
	for i in 3:
		var slot: String = slots[i]
		var holder := _node(page, "Take_" + slot, Rect2(27.0 + i * 94.5, y, 89, 86))
		if not _seen(id):
			_patch(holder, "card_grey", Rect2(0, 0, 89, 86))
			_label(holder, "?", Rect2(0, 8, 89, 52), 30, Color(SOFT, 0.6), 1, "Unknown")
			_dash(holder, Rect2(21, 68, 47, 0))
			continue
		_patch(holder, "card", Rect2(0, 0, 89, 86))
		var text := ""
		var where_name := ""
		var where := ""
		match slot:
			"rod":
				text = str(ROD_SHORT.get(rod, "Vara"))
				where_name = str(Database.fishing.rods[rod].name)
				where = _where_rod(rod)
				var tex := AtlasTexture.new()  # só o cabo e o molinete: maior e mais grosso no quadradinho
				tex.atlas = LakeArt.tex("rod_" + rod)
				tex.region = Rect2(0, 0, 600, tex.atlas.get_height())
				tex.filter_clip = true
				var length := 77.0
				var thick := length * tex.region.size.y / tex.region.size.x
				var pic := _pic(holder, tex, Rect2(0, 0, length, thick), "Picture", TextureRect.STRETCH_SCALE)
				pic.pivot_offset = pic.size / 2.0
				pic.position = Vector2(44.5, 33) - pic.size / 2.0
				pic.rotation = deg_to_rad(-34.0)
			"bait":
				text = str(BAIT_SHORT.get(bait, "Isca"))
				where_name = Database.item_name(bait)
				where = _where_item(bait)
				_pic(holder, LakeArt.tex(bait), Rect2(16.5, 8, 56, 48), "Picture")
			"piece":
				if piece == "":
					text = "Sem ajuda"
					var faded := _pic(holder, LakeArt.tex("hook"), Rect2(16.5, 8, 56, 48), "Picture")
					faded.modulate = Color(1, 1, 1, 0.3)
				else:
					text = str(Database.fishing.pieces[piece].name)
					where_name = text
					where = str(LakeFishing.data().helps[piece].text) if GameState.has_piece(piece) else str(Database.fishing.pieces[piece].how)
					_pic(holder, LakeArt.tex("piece_" + piece), Rect2(16.5, 8, 56, 48), "Picture")
					var seal := _node(holder, "HelpSeal", Rect2(46, -6, 46, 20))
					_round_box(seal, Color("ffd45a"), 10, Color("8a5a12"))
					_label(seal, "ajuda", Rect2(0, 1, 46, 17), 12, INK, 1, "Text")
		var two := _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > 82.0
		_gear_mark(holder, slot, rod if slot == "rod" else (bait if slot == "bait" else piece), bait)
		_label(holder, text, Rect2(3, 54.0 if two else 60.0, 83, 30.0 if two else 22.0), 12 if two else 13, INK, 1, "Caption", 12, 2 if two else 1)
		if where != "":
			holder.set_meta("where", where)
			holder.set_meta("on_tap", _show_where.bind(where_name, where, Vector2(27.0 + i * 94.5 + 44.5, y)))


## Certo ou errado agora, comparando com o que está na linha (sem ajuda não há o que marcar).
func _gear_mark(holder: Control, slot: String, id: String, bait: String) -> void:
	if id == "":
		return
	var ok := false
	match slot:
		"rod":
			ok = GameState.current_rod() != "" and GameState.bait_allowed(GameState.current_rod(), bait)
		"bait":
			ok = GameState.fishing.bait == id and GameState.inventory.count(id) > 0
		"piece":
			ok = GameState.fishing.piece == id
	_pic(holder, LakeArt.tex("mark_ok" if ok else "mark_x"), Rect2(-3, -5, 24, 24), "Mark_ok" if ok else "Mark_x")


func _show_where(title: String, where: String, at: Vector2) -> void:
	_clear_pop()
	var width := 232.0
	var x := clampf(at.x - width / 2.0, 27.0, 305.0 - width)
	var holder := _node(_pop, "WherePop", Rect2(x, at.y - 58.0, width, 62))
	_patch(holder, "card_gold", Rect2(0, 0, width, 62))
	_label(holder, title, Rect2(10, 8, width - 20.0, 22), 15, INK, 1, "Title", 14)
	_label(holder, where, Rect2(10, 32, width - 20.0, 20), 13, SOFT, 1, "Text", 12)


func _clear_pop() -> void:
	if _pop != null:
		_clear(_pop)


static func _where_rod(rod: String) -> String:
	if rod == "bamboo_rod":
		return "Presente da vovó"
	for recipe_id: String in Database.recipes:
		if str(Database.recipes[recipe_id].get("output_rod", "")) == rod:
			return "Faça: " + str(Database.stations[str(Database.recipes[recipe_id].station)].name)
	for pack: String in Database.progression.shop_items:
		var item: Dictionary = Database.progression.shop_items[pack]
		if rod in item.get("rods", []):
			return "Compre: " + str(Database.progression.shops[str(item.shop)].name)
	return "A vovó mostra"


static func _where_item(id: String) -> String:
	if id == "golden_worm":
		return "Só na missão secreta da vovó"
	var places: Array[String] = []
	for pack: String in Database.progression.shop_items:
		var item: Dictionary = Database.progression.shop_items[pack]
		if item.get("items", {}).has(id):
			places.append("Compre: " + str(Database.progression.shops[str(item.shop)].name))
			break
	for recipe_id: String in Database.recipes:
		if str(Database.recipes[recipe_id].get("output", "")) == id:
			places.append("Faça: " + str(Database.stations[str(Database.recipes[recipe_id].station)].name))
			break
	return places[0] if not places.is_empty() else "Colhendo no Sítio"


func _tricks(page: Control, entry: Dictionary, level: int, y: float, anim: Array[Callable]) -> void:
	var id := str(entry.id)
	var legend := str(entry.kind) == "legend"
	var species := LakeFishing.species_def(id)
	var tips := GameState.fish_tips(id)
	var hidden := legend and level == 0  # a lenda que ainda não apareceu passa só como vulto
	var cards := [
		{"name": "CallCard", "art": "card_blue", "head": "Como aparece" if hidden else "Para chamar", "color": Color("13557d"),
			"show": str(tips.call) != "" or legend, "kind": "call",
			"text": "Do nível 5, um por dia. Use %s." % str(BAIT_SHORT.get(str(species.bait), "isca")).to_lower() if hidden else str(species.tip_call)},
		{"name": "FightCard", "art": "card_orange", "head": "Para vencer", "color": Color("9a4a06"), "show": str(tips.fight) != "",
			"kind": "fight", "text": str(species.tip_fight)},
	]
	for i in 2:
		var data: Dictionary = cards[i]
		var holder := _node(page, str(data.name), Rect2(27, y + i * 83.0, 278, 81))
		if not bool(data.show):
			_patch(holder, "card_grey", Rect2(0, 0, 278, 81))
			_label(holder, "?", Rect2(14, 8, 136, 62), 34, Color(SOFT, 0.55), 1, "Unknown")
			_dash(holder, Rect2(164, 32, 96, 0))
			_dash(holder, Rect2(164, 50, 74, 0))
			continue
		_patch(holder, str(data.art), Rect2(0, 0, 278, 81))
		var art := FishAlmanacTrick.new()
		art.name = "Trick"
		art.position = Vector2(4, 2)
		art.size = Vector2(160, 76)
		art.dim = hidden
		holder.add_child(art)
		art.setup(id, str(data.kind), Motion.reduced)
		anim.append(art.tick)
		_label(holder, str(data.head), Rect2(164, 6, 108, 17), 13, data.color, 1, "Head", 12)
		_label(holder, str(data.text), Rect2(164, 25, 108, 54), 13, INK, 1, "Tip", 12, 3)


func _ruler(page: Control, entry: Dictionary, level: int, y: float) -> void:
	var id := str(entry.id)
	var legend := str(entry.kind) == "legend"
	var low := 0.0
	var high := 200.0
	var best := 0.0
	var giants := 0
	if legend:
		best = float(_def(id).cm[1]) if level >= 2 else 0.0
	else:
		var cm: Array = _def(id).cm
		low = float(cm[0])
		high = float(cm[1])
		var record := GameState.fishing.record(id)
		best = float(record.get("best_cm", 0.0)) if level >= 2 else 0.0
		giants = int(record.get("gigantes", 0))
	var holder := _node(page, "AlmanacRuler", Rect2(27, y, 278, 76))
	var art := _pic(holder, LakeArt.tex("ruler"), Rect2(0, 24, 278, 34), "Wood", TextureRect.STRETCH_SCALE)
	var first := 278.0 * float(LakeArt.meta("ruler").first_tick) / 944.0
	var last := 278.0 * float(LakeArt.meta("ruler").last_tick) / 944.0
	for i in 3:
		var value := lerpf(low, high, i / 2.0)
		var at := lerpf(first, last, i / 2.0)
		var text := str(roundi(value)) + (" cm" if i == 2 else "")
		var number := _label(holder, text if _seen(id) else "?", Rect2(clampf(at - 24.0, 2.0, 230.0), 40, 48, 18), 13, INK, 1, "Number%d" % i, 12)
		number.add_theme_color_override("font_outline_color", Color("f6c985"))
		number.add_theme_constant_override("outline_size", 6)
	if not _seen(id):
		art.modulate = Color(1, 1, 1, 0.45)
	if best > 0.0:
		var at := lerpf(first, last, clampf((best - low) / maxf(0.1, high - low), 0.0, 1.0))
		_pic(holder, LakeArt.tex("marker"), Rect2(at - 10.0, 18, 20, 19), "Marker")
		var text := CodexSections.fish_cm(best).replace(",0", "")
		var width := _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24.0
		var x := clampf(at - width / 2.0, 0.0, 278.0 - width)
		_pic(holder, LakeArt.tex("trophy"), Rect2(x, 0, 20, 18), "RecordCup")
		_label(holder, text, Rect2(x + 22.0, -1, width - 20.0, 20), 15, INK, 0, "Record", 12)
	elif _seen(id):
		_label(holder, "Recorde: ?", Rect2(0, 0, 278, 20), 13, Color(SOFT, 0.85), 1, "Record", 12)
	if not legend:
		var giant_at := clampf(lerpf(first, last, 0.9) - 40.0, 0.0, 194.0)
		var giant := _node(holder, "GiantSeal", Rect2(giant_at, 59, 84, 19))
		_round_box(giant, Color("ffd45a") if giants > 0 else Color("e8d9b8"), 9, Color("8a5a12") if giants > 0 else Color("a98f66"))
		_pic(giant, UiKit.ui_icon("rare_star"), Rect2(5, 2, 15, 15), "Star").modulate = Color.WHITE if giants > 0 else Color(1, 1, 1, 0.45)
		_label(giant, "Gigante", Rect2(20, 0, 60, 18), 12, INK if giants > 0 else SOFT, 1, "Text", 12)


func _note(page: Control, entry: Dictionary, level: int, y: float) -> void:
	var id := str(entry.id)
	var legend := str(entry.kind) == "legend"
	var holder := _node(page, "AlmanacNote", Rect2(28, y, 216, 88))
	var art := _pic(holder, LakeArt.tex("note"), Rect2(0, 0, 216, 88), "Paper", TextureRect.STRETCH_SCALE)
	var text := ""
	if legend:
		text = "Na estante: o troféu dele, com foto no Álbum." if level >= 2 else "Quem pegar ganha foto, troféu e %d moedas." % int(LakeFishing.data().rewards.legend_first_coins)
	elif level >= 2:
		text = str(_def(id).fact)
	var last := str(GameState.fish_tips(id).last)
	if last != "":
		text = "Da última vez: " + last.substr(0, 1).to_lower() + last.substr(1)
	if text != "":
		_label(holder, text, Rect2(14, 12, 188, 70), 14, INK, 1, "LastTime" if last != "" else "Fact", 12, 4 if last != "" else 3)
	else:
		art.modulate = Color(1, 1, 1, 0.55)
		for i in 3:
			_dash(holder, Rect2(28, 32.0 + i * 16.0, 168.0 - i * 26.0, 0))
	var complete := level >= (2 if legend else 3)
	if complete:
		var stamp := _pic(page, LakeArt.tex("stamp"), Rect2(246, y + 6.0, 60, 60), "AlmanacStamp")
		stamp.pivot_offset = stamp.size / 2.0
		stamp.rotation = deg_to_rad(-12.0)
	else:
		var empty := _node(page, "StampSpace", Rect2(246, y + 6.0, 60, 60))
		empty.draw.connect(func() -> void:
			for i in 14:
				empty.draw_arc(Vector2(30, 30), 26.0, i * TAU / 14.0, i * TAU / 14.0 + 0.26, 6, PAPER_LINE, 2.0, true))
		if legend:
			var cup := _pic(empty, LakeArt.tex("trophy"), Rect2(13, 16, 34, 30), "Cup")
			cup.modulate = Color(1, 1, 1, 0.5)
	var count := 0
	if legend:
		count = int(GameState.fishing.legends.get(id, {}).get("count", 0))
	else:
		count = int(GameState.fishing.record(id).get("count", 0))
	if count > 0:
		_label(page, "%d pego%s" % [count, "" if count == 1 else "s"], Rect2(240, y + 66.0, 72, 20), 13, SOFT, 1, "CaughtCount", 12)


# --- Peças ------------------------------------------------------------------------------------------------------

static func _font() -> Font:
	return load(HomeUi.FONT) as Font


func _node(parent: Node, node_name: String, rect: Rect2) -> Control:
	var control := Control.new()
	control.name = node_name
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.position = rect.position
	control.size = rect.size
	if parent != null:
		parent.add_child(control)
	return control


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _pic(parent: Node, tex: Texture2D, rect: Rect2, node_name: String = "",
		mode: TextureRect.StretchMode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var pic := TextureRect.new()
	if node_name != "":
		pic.name = node_name
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = mode
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.position = rect.position
	pic.size = rect.size
	parent.add_child(pic)
	return pic


## Cartão em nove pedaços (arte em 3x): devolve o suporte, com o NinePatch dentro.
func _patch(parent: Node, piece: String, rect: Rect2, node_name: String = "Back") -> Control:
	var holder := _node(parent, node_name, rect)
	var patch := NinePatchRect.new()
	patch.texture = LakeArt.tex(piece)
	var margins: Array = LakeArt.meta(piece).margins
	patch.patch_margin_left = int(margins[0])
	patch.patch_margin_top = int(margins[1])
	patch.patch_margin_right = int(margins[2])
	patch.patch_margin_bottom = int(margins[3])
	patch.scale = Vector2.ONE / 3.0
	patch.size = rect.size * 3.0
	patch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(patch)
	return holder


## Texto na fonte da madeira dentro de `rect` (`align` 0 = à esquerda, 1 = centro). Encolhe até `min_px` para caber.
func _label(parent: Node, value: String, rect: Rect2, px: int, color: Color, align: int, node_name: String,
		min_px: int = 14, lines: int = 1) -> Label:
	var font := _font()
	var size_px := px
	while size_px > mini(min_px, px):
		if lines <= 1:
			if font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x <= rect.size.x:
				break
		elif font.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, size_px).y <= minf(rect.size.y, font.get_height(size_px) * lines) + 0.5:
			break
		size_px -= 1
	var label := Label.new()
	label.name = node_name
	label.text = value
	label.theme = HomeUi.theme(size_px, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if align == 0 else HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if lines > 1:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing", -2)
	label.position = rect.position
	label.size = rect.size
	label.set_meta("box", rect.size)
	parent.add_child(label)
	return label


func _round_box(parent: Control, color: Color, radius: int, edge: Color) -> void:
	var panel := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size = parent.size
	parent.add_child(panel)


## Espaço apagado: uma linha tracejada no lugar do que ainda falta descobrir.
func _dash(parent: Node, rect: Rect2) -> void:
	var line := _node(parent, "Dash", Rect2(rect.position, Vector2(rect.size.x, 4)))
	line.draw.connect(func() -> void:
		var x := 0.0
		while x < line.size.x - 4.0:
			line.draw_line(Vector2(x, 2), Vector2(minf(x + 7.0, line.size.x), 2), PAPER_LINE, 3.0, true)
			x += 12.0)


func _dot(parent: Node, center: Vector2) -> void:
	Marks.pin_novelty(parent, center, 24.0, "NewDot")


## As três estrelas do peixe e, depois delas, o raro (apagado até ser pego). Peixe sem estrelas mostra as patinhas.
func _paws(parent: Node, at: Vector2, size_px: float, lit: int, fish_id := "") -> Control:
	if LakeStars.active() and not LakeStars.goals(fish_id).is_empty():
		var got: Array = GameState.fishing.stars.get(fish_id, [0, 0, 0])
		var line := _node(parent, "Stars", Rect2(at - Vector2(size_px * 0.5, 0), Vector2(size_px * 4.0 + 6.0, size_px)))
		for i in 3:
			_pic(line, LakeArt.tex("star_on" if int(got[i]) > 0 else "star_off"), Rect2(i * (size_px + 1.0), 0, size_px, size_px), "Star%d" % i)
		var rare := int(GameState.fishing.shiny.get("caught", {}).get(fish_id, 0)) > 0
		var gem := _pic(line, LakeArt.tex("rare_3"), Rect2(3.0 * (size_px + 1.0) + 2.0, 0, size_px, size_px), "Rare")
		if not rare:
			gem.modulate = Color(0.6, 0.55, 0.5, 0.4)
		line.set_meta("lit", lit)
		return line
	var row := _node(parent, "Paws", Rect2(at, Vector2(size_px * 3.0 + 4.0, size_px)))
	for i in 3:
		var paw := _pic(row, LakeArt.tex("paw_on" if i < lit else "paw_off"), Rect2(i * (size_px + 2.0), 0, size_px, size_px), "Paw%d" % i)
		if i >= lit:
			paw.modulate = Color(1, 1, 1, 0.5)
	row.set_meta("lit", lit)
	return row


func _fish(parent: Node, id: String, center: Vector2, length: float, dark: bool) -> LakeFishView:
	var fish := LakeFishView.new(id, length)
	fish.position = center
	fish.set_dark(1.0 if dark else 0.0)
	fish.set_meta("dark", dark)
	parent.add_child(fish)
	fish.swim(0.0, 30.0)
	return fish


## O peixe passeia de um lado para o outro (`turns` = vira quando volta).
func _swim(anim: Array[Callable], fish: LakeFishView, center: Vector2, reach: float, phase: float, turns: bool) -> void:
	var clock := [phase]
	anim.append(func(delta: float) -> void:
		clock[0] = float(clock[0]) + delta * (0.55 if turns else 0.9)
		var t := float(clock[0])
		fish.position = center + Vector2(sin(t) * reach, sin(t * 1.7) * 2.5)
		if turns:
			fish.facing = 1.0 if cos(t) >= 0.0 else -1.0
		fish.swim(delta, 28.0 + absf(cos(t)) * 30.0))
