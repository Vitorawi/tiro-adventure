class_name LevelBalloon
extends MissionBalloon
## O balão das Missões com a trilha dos níveis em cima: é o mesmo para tudo o que se amplia (depósitos, filas, abrigos, banca,
## caminha). Sem `levels` no conteúdo ele é o `MissionBalloon` de sempre.
## `levels`: {title, owned, icons: [Texture2D], marks: ["32", "56"...], says: ["Nível 1: cabem 32"...]} (`BuyInfo.levels`).

const TRACK_END := 116.0            # onde a trilha acaba e o texto começa
const PEEK := 2200.0                # quanto a frase de um nível tocado fica
const MARGIN := 150                 # canto da arte do balão que não estica (px do arquivo)
const NAME_LEVEL := "nível %d de %d"


## A trilha: um desenho por nível, maior a cada um. Colorido = já tem, saltitando = o próximo, a lápis = ainda falta.
class Track extends Control:
	signal tapped(index: int)

	const FEET := 74.0
	const KNOB_Y := 86.0
	const NUMBER_Y := 94.0
	const DONE := preload("res://assets/sprites/ui/home/step_done.png")
	const GOLD := Color("ffb31f")
	const GREEN := Color("6cc02c")
	const PALE := Color("a58a68")

	var data: Dictionary = {}
	var _anim := HomeAnim.new()
	var _pics: Array[SketchPic] = []
	var _numbers: Array[Label] = []
	var _owned := 0
	var _fill := 0.0      # até onde a linha está pintada, em níveis
	var _won := false     # acabou de subir: ninguém mais saltita
	var _clock := 0.0
	var _press := Vector2.INF
	var _bed := UiKit.surface(MissionBalloon.LINE_COLOR, 4)
	var _paint := UiKit.surface(GREEN, 4)

	func _init() -> void:
		name = "LevelTrack"
		size = Vector2(MissionBalloon.SIZE.x, LevelBalloon.TRACK_END)
		mouse_filter = Control.MOUSE_FILTER_PASS
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(_anim)

	func _ready() -> void:
		visibility_changed.connect(_wake)

	func total() -> int:
		return (data.get("icons", []) as Array).size()

	func at(index: float) -> float:
		var count := total()
		var step := minf(104.0, 256.0 / maxi(1, count - 1))
		return size.x / 2.0 + (index - (count - 1) / 2.0) * step

	func center_of(index: int) -> Vector2:
		return _pics[index].get_global_rect().get_center()

	func dress(levels: Dictionary) -> void:
		data = levels
		_won = false
		_owned = int(levels.owned)
		_fill = _owned - 1.0
		for i in maxi(total(), _pics.size()):
			if i >= _pics.size():
				_pics.append(SketchPic.new(self, Rect2(), "Level_%d" % (i + 1)))
				_numbers.append(HomeUi.text(self, "", Rect2(), 15, Palette.WOOD_INK, Palette.WOOD_INK, 0, "LevelMark_%d" % (i + 1)))
			_anim.stop(_pics[i])
			_pics[i].visible = i < total()
			_numbers[i].visible = i < total()
			if i < total():
				_put_level(i)
		_wake()
		queue_redraw()

	func _put_level(i: int) -> void:
		var next := i == _owned
		var px := lerpf(40.0, 56.0, float(i) / maxi(1, total() - 1)) * (1.16 if next else 1.0)
		var pic := _pics[i]
		pic.size = Vector2(px, px)
		pic.position = Vector2(at(i) - px / 2.0, FEET - px)
		pic.pivot_offset = Vector2(px / 2.0, px)
		pic.scale = Vector2.ONE
		pic.modulate = Color.WHITE if i <= _owned else Color(0.9, 0.81, 0.69)  # o lápis pede contraste no papel claro
		pic.dress(levels_icon(i), 1.0 if i <= _owned else 0.0)
		var number := _numbers[i]
		number.text = str((data.marks as Array)[i])
		number.position = Vector2(at(i) - 32.0, NUMBER_Y)
		number.size = Vector2(64.0, 24.0)
		number.pivot_offset = number.size / 2.0
		number.scale = Vector2.ONE
		number.theme = HomeUi.theme(21 if next else 15, Color("c25a00") if next else (Palette.WOOD_INK if i < _owned else PALE))

	func levels_icon(i: int) -> Texture2D:
		return (data.icons as Array)[i]

	## A linha se pinta até onde a pessoa está e os desenhos saltam um depois do outro.
	func enter(delay: float) -> void:
		if Motion.reduced:
			return
		_fill = 0.0
		_anim.run(&"fill", 90.0 + 110.0 * _owned, func(p: float) -> void:
			_fill = (_owned - 1.0) * p
			queue_redraw(), HomeAnim.EASE, delay + 120.0)
		for i in total():
			_pop(_pics[i], 1.0, 1.18, 300.0, delay + 60.0 + i * 55.0)
			_pop(_numbers[i], 1.0, 1.15, 240.0, delay + 130.0 + i * 55.0)

	func _pop(node: Control, _full: float, peak: float, ms: float, delay: float) -> void:
		_anim.run(node, ms, func(p: float) -> void:
			node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.65, 1.0], [0.0, peak, 1.0], p)), HomeAnim.EASE_OUT, delay)

	func hop(index: int) -> void:
		if Motion.reduced:
			return
		var node := _pics[index]
		var rest := FEET - node.size.y
		_anim.run(node, 380.0, func(p: float) -> void:
			var keys := [0.0, 0.18, 0.5, 0.82, 1.0]
			node.scale = Vector2(float(HomeAnim.keys(keys, [1.0, 1.14, 0.94, 1.08, 1.0], p)), float(HomeAnim.keys(keys, [1.0, 0.84, 1.08, 0.92, 1.0], p)))
			node.position.y = rest - float(HomeAnim.keys(keys, [0.0, 0.0, 11.0, 0.0, 0.0], p)), HomeAnim.EASE)

	## Subiu: a linha corre até o próximo, que assenta com um pulo e ganha o certo.
	func level_up(landed: Callable) -> void:
		var won := _owned
		_won = true
		if won >= total():
			return
		var done := func() -> void:
			_owned = won + 1
			_fill = won
			_numbers[won].theme = HomeUi.theme(21, Color("3f8a12"))
			hop(won)
			if not Motion.reduced:
				_pop(_numbers[won], 1.0, 1.4, 320.0, 0.0)
			queue_redraw()
			landed.call(center_of(won))
		if Motion.reduced:
			done.call()
			return
		_anim.run(&"fill", 420.0, func(p: float) -> void:
			_fill = won - 1.0 + p
			queue_redraw(), HomeAnim.EASE, 0.0, done)

	func _wake() -> void:
		set_process(is_visible_in_tree() and not Motion.reduced and not _won and _owned < total())

	## O próximo respira, com um anel que se abre em volta da bolinha dele.
	func _process(delta: float) -> void:
		_clock += delta
		if _won or _owned >= total():
			set_process(false)
			return
		var pic := _pics[_owned]
		if not _anim.busy(pic):
			var p := fmod(_clock, 1.5) / 1.5
			var keys := [0.0, 0.12, 0.34, 0.52, 0.62, 1.0]
			pic.position.y = FEET - pic.size.y - float(HomeAnim.keys(keys, [0.0, 0.0, 6.0, 0.0, 0.0, 0.0], p))
			pic.scale = Vector2(float(HomeAnim.keys(keys, [1.0, 1.06, 0.98, 1.05, 1.0, 1.0], p)), float(HomeAnim.keys(keys, [1.0, 0.93, 1.04, 0.95, 1.0, 1.0], p)))
		queue_redraw()

	func _draw() -> void:
		if total() == 0:
			return
		draw_style_box(_bed, Rect2(at(0) - 4.0, KNOB_Y - 4.0, at(total() - 1) - at(0) + 8.0, 8.0))
		if _fill > 0.0:
			draw_style_box(_paint, Rect2(at(0) - 4.0, KNOB_Y - 4.0, at(_fill) - at(0) + 8.0, 8.0))
		for i in total():
			var spot := Vector2(at(i), KNOB_Y)
			if i < _owned:
				draw_texture_rect(DONE, Rect2(spot - Vector2(10.0, 10.0), Vector2(20.0, 20.0)), false)
			elif i == _owned:
				var p := fmod(_clock, 1.5) / 1.5
				if not Motion.reduced and not _won:
					draw_circle(spot, 9.0 + 9.0 * p, Color(GOLD, 0.5 * (1.0 - p)), true, -1.0, true)
				draw_circle(spot, 9.5, Palette.WOOD_INK, true, -1.0, true)
				draw_circle(spot, 7.5, GOLD, true, -1.0, true)
				draw_circle(spot, 3.0, Color("fff6d8"), true, -1.0, true)
			else:
				draw_circle(spot, 7.0, Color("c9a878"), true, -1.0, true)
				draw_circle(spot, 5.0, Color("fff3d9"), true, -1.0, true)

	func _gui_input(event: InputEvent) -> void:
		if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_press = event.position
		elif _press.is_finite() and _press.distance_to(event.position) < 10.0:
			var best := 0
			for i in total():
				if absf(at(i) - event.position.x) < absf(at(best) - event.position.x):
					best = i
			tapped.emit(best)


var track := Track.new()
## Onde o balão fica: recebe a altura e devolve o y (a altura muda de uma oferta para a outra). Vazio = quem abriu decide.
var place := Callable()
var _tall := NinePatchRect.new()
## O balão está em cima do que explica: o rabinho sai do pé.
var above := false
var _said := ""


func _init() -> void:
	super()
	_tall.name = "TallArt"
	_tall.texture = BALLOON
	_tall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tall.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tall.scale = Vector2.ONE / 3.0
	_tall.position = Vector2(-12.0, -12.0)
	for side: String in ["left", "right", "top", "bottom"]:
		_tall.set("patch_margin_" + side, MARGIN)
	_tall.visible = false
	_holder.add_child(_tall)
	_holder.move_child(_tall, _art.get_index() + 1)
	track.visible = false
	_holder.add_child(track)
	_holder.move_child(track, _inside.get_index() + 1)
	track.tapped.connect(_on_level)


## Quanto o texto e os botões descem para dar lugar à trilha.
static func _lift(content: Dictionary) -> float:
	if (content.get("levels", {}) as Dictionary).is_empty():
		return 0.0
	var top := 64.0
	if (content.get("slots", []) as Array).size() > 1:
		top = 14.0
	elif _picture_need(content) > 0:
		top = 18.0
	elif str(content.get("btn", "")) != "":
		top = 58.0
	return TRACK_END - top


static func height_of(content: Dictionary) -> float:
	return SIZE.y + _lift(content)


func _put(content: Dictionary) -> void:
	var levels: Dictionary = content.get("levels", {})
	var before: Dictionary = _content.get("levels", {})
	super(content)
	var down := _lift(content)
	_inside.position.y = down
	size = Vector2(SIZE.x, SIZE.y + down)
	_art.visible = levels.is_empty()
	_tall.visible = not levels.is_empty()
	_tall.size = (size + Vector2(24.0, 24.0)) * 3.0
	track.visible = not levels.is_empty()
	if not levels.is_empty() and (levels != before or track.data != levels):
		track.dress(levels)
	if place.is_valid():
		position.y = float(place.call(size.y))


## Sem nada entre a frase e o botão, ela fica no meio.
func _put_text(content: Dictionary) -> void:
	super(content)
	if not (content.get("levels", {}) as Dictionary).is_empty() and str(content.get("btn", "")) != "" \
			and (content.get("slots", []) as Array).size() < 2 and _picture_need(content) == 0:
		_text.position.y = 68.0


func aim(x: float) -> void:
	_tail.flip_v = above
	_tail.position.y = size.y - 5.0 if above else -13.0
	if not above:
		super(x)
		return
	_tail.visible = true
	_tail.position.x = clampf(x, 40.0, SIZE.x - 40.0) - _tail.size.x / 2.0


func _arrive(delay: float = 0.0) -> void:
	super(delay)
	if track.visible:
		track.enter(delay)


func _deal(direction: int) -> void:
	super(direction)
	if not (_latest.get("levels", {}) as Dictionary).is_empty():
		_anim.run(&"track", 1.0, func(_p: float) -> void: pass, HomeAnim.LINEAR, 142.0, func() -> void:
			if track.visible: track.enter(0.0))


## O nome e, em dourado, em que nível está.
func _put_tag(content: Dictionary) -> void:
	var levels: Dictionary = content.get("levels", {})
	if levels.is_empty() or str(content.get("name", "")) == "":
		super(content)
		return
	var room := (_plate.position.x - PLATE_GAP if _plate.visible else SIZE.x - 12.0) - NAME_AT.x
	var owned := int(levels.owned)
	var total := (levels.icons as Array).size()
	var part := NAME_LEVEL % [owned, total]
	var px := NAME_SIZES[-1]
	for candidate: int in NAME_SIZES:
		if _tag_width(str(content.name), part, false, candidate) <= room:
			px = candidate
			break
	if _tag_width(str(content.name), part, false, px) > room:
		part = "%d/%d" % [owned, total]
		px = NAME_SIZES[1]
	var width := _tag_width(str(content.name), part, false, px)
	_tag.visible = true
	_tag.scale = Vector2.ONE
	_tag.size = Vector2(width, 45.0)
	_tag.pivot_offset = _tag.size / 2.0
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_tag.get_node("Back") as Panel).size = Vector2(width, 25.0)
	_tag_clock.visible = false
	_tag_count.visible = true
	var x := 14.0
	for pair: Array in [[_tag_name, str(content.name)], [_tag_count, part]]:
		var label := pair[0] as Label
		HomeUi.resize(label, px)
		label.text = pair[1]
		label.position = Vector2(x, TAG_PAD)
		label.size = Vector2(ceilf(HomeText.width_of(pair[1], px)), 25.0)
		x += label.size.x + 7.0


## Tocou num nível: ele pula e o balão diz o que ele dá; depois a frase de antes volta.
func _on_level(index: int) -> void:
	if track._won:
		return
	Haptics.tap()
	track.hop(index)
	if not _anim.busy(&"peek"):
		_said = str(_content.get("text", ""))
	phrase(str((track.data.says as Array)[index]))
	var back := _said
	_anim.run(&"peek", 1.0, func(_p: float) -> void: pass, HomeAnim.LINEAR, PEEK, func() -> void:
		if visible and not track._won and str(_content.get("text", "")) == str((track.data.says as Array)[index]):
			phrase(back))


## Pagou: a trilha anda um nível e a frase conta a novidade.
func level_up(text: String, landed: Callable) -> void:
	_anim.stop(&"peek")
	track.level_up(func(at: Vector2) -> void:
		_put_level_name()
		if _plate.visible:
			_vanish(_plate, func() -> void: _plate.visible = false)
		_anim.stop(&"phrase")
		_content["text"] = text
		_text.modulate.a = 1.0
		var middle := (TRACK_END + size.y) / 2.0 - _inside.position.y
		_fit(text, Rect2(12.0, middle - 26.0, 316.0, 40.0), [28, 26, 24, 22, 20, 18] as Array[int], 1, 0.0)
		_text.pivot_offset = _text.size / 2.0
		_pop(_text, 1.16, 300.0, 0.0)
		landed.call(at))


func _put_level_name() -> void:
	if not _tag.visible:
		return
	var next := _content.duplicate()
	next["levels"] = (track.data as Dictionary).duplicate()
	next.levels["owned"] = int(track.data.owned) + 1
	_put_tag(next)
	if not Motion.reduced:
		_pop(_tag, 1.16, 260.0, 0.0)
