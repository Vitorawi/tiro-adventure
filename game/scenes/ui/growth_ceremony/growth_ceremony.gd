class_name GrowthCeremony
extends CanvasLayer
## Cerimônia de crescimento "Marca na porta": o Tiro corre até o batente, senta, a mão risca a altura dele, a luz o faz
## crescer na frente da régua e a mão risca a marca nova, mais alta. No fim a sala inteira encolhe e vira a foto da caixa
## "Cresceu!", no meio da tela e sem escurecer o jogo (padrão de pop-up, `PopBox`): a foto continua viva.
## Tocar em qualquer lugar pula para a caixa; com "Menos animação" ela abre direto. Uma revelação por fase, serializada
## pela casca; o recibo só é visto ao fechar (nenhuma regra mora aqui: `GameState.acknowledge_growth`).
##
## O corpo `puppy` é animado com clipes desenhados quadro a quadro (`DogArt`); os outros usam o desenho parado da fase e
## trocam de corpo dentro da luz, até terem as poses deles.
##
## A sala (`CeremonyRoom`) é medida em px da fonte do fundo (1088×2352); quem a põe na tela é a câmera (`_cam`, `_zoom`).
## Nós da cena: `CeremonyScene`, `CeremonyView` (recorte), `CeremonyRoom`, `CeremonyDog`, `CeremonyMarks`, `CeremonyHand`,
## `CeremonyTag_old`/`_new`, `SpeakerStrip`, `CeremonyHint`. Nós da caixa: `CeremonyBox`, `RibbonTitle`, `CeremonyPhase`,
## `CeremonyAge`, `CeremonyWeight`, `CeremonyGift`, `CeremonyOpened`, `CloseCeremony`, `CloseButton`.
signal closed

const DIR := "res://assets/sprites/ui/ceremony/"
const TRANSFORMATION_SECONDS := 2.5
const MAX_SWITCHES_PER_SECOND := 3.0
const SWITCH_INTERVALS := [0.54, 0.48, 0.42, 0.38, 0.34, 0.34]  # só quando o corpo muda (silhuetas)

const ROOM := Vector2(1088, 2352)
const RULER_LEFT := 860.0
const RULER_RIGHT := 980.0
const RUG := Vector2(300, 1850)       # onde ele espera
const DOOR := Vector2(706, 1606)      # onde ele senta, encostado na régua
const SIZE_OLD := 232.0               # altura sentado (px da sala), antes e depois
const SIZE_NEW := 338.0
const HAND_W := 250.0
const HAND_TIP := Vector2(0.0022, 0.388)
const TAG_W := 236.0
const INK := Color8(76, 38, 14)
const GOLD := Color8(255, 196, 60)
const PHOTO_ROOM := Vector2(560, 400)  # o pedaço da sala que fica na foto
const PHOTO_AT := Vector2(748, 1420)
const CONFETTI := [Color8(255, 122, 122), Color8(255, 200, 70), Color8(120, 200, 110), Color8(110, 180, 240), Color8(240, 150, 210)]

const LINES := {
	"come": "Vem, Tiro! Hora de medir você.",
	"still": "Paradinho, que eu marco aqui...",
	"glow": "Ué... que luz é essa?",
	"grown": "Olha como você cresceu!",
}

var phase: String = ""
var switching := false
var stage_name := ""
var _before: Dictionary
var _after: Dictionary
var _record: Dictionary
var _skip := false
var _card_shown := false
var _turn := 0  # cada abertura tem o seu número: uma cena antiga nunca mexe na nova
var _sz := Vector2(360, 780)
var _k := 1.0
var _scene: Control
var _view: Control
var _room: Node2D
var _bg: Sprite2D
var _light: Node2D
var _halo: Sprite2D
var _marks: Node2D
var _dog: Pup
var _hand: Sprite2D
var _back_fx: Fx
var _front_fx: Fx
var _strip: SpeakerStrip
var _hint: Control
var _box: Control
var _confetti: Fx
var _tags: Dictionary = {}
var _tweens: Array[Tween] = []
var _mark_lines: Dictionary = {}   # "old"/"new" → 0..1
var _gain := 0.0                   # 0..1: a fita dourada entre as duas marcas
var _level := 0.0                  # 0..1: a luz que sobe na régua com ele
var _shine := 0.0                  # 0..1: a luz em volta dele
var _clock := 0.0
var _cam := Vector2(500, 1470)
var _zoom := 0.5


## Um cachorro com os pés no chão da sala. `height` = altura dele sentado, igual em toda pose.
## Todo movimento é desenhado quadro a quadro (clipes feitos no Scenario, `tools/tiro_jogo_art.py`): aqui a imagem nunca é
## esticada, torta ou inclinada. Os quadros de um clipe têm a mesma caixa, então as patas ficam sempre no mesmo lugar.
class Pup extends Node2D:
	signal landed

	## `enter` toca uma vez, `cycle` fica em laço, `leave` toca ao sair. Os números são os quadros do clipe.
	const CLIPS := {
		"wag": {"enter": [], "cycle": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], "leave": [], "fps": 15.0},
		"look": {"enter": [0, 1, 2, 3, 4, 5], "cycle": [6, 7, 8, 9, 10, 11, 12], "leave": [5, 4, 3, 2, 1, 0], "fps": 13.0},
		"bliss": {"enter": [0, 1, 2, 3, 4], "cycle": [5, 6, 7, 8, 9, 10, 11, 12, 13], "leave": [3, 1], "fps": 15.0},
		"hop": {"enter": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14], "then": "wag", "fps": 15.0},
		"sitdown": {"enter": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12], "then": "wag", "fps": 16.0},
		"getup": {"from": "sitdown", "enter": [8, 7, 6, 5, 4, 3, 2, 1, 0], "then": "run", "fps": 22.0},
	}
	const BLINK := [10, 11, 12, 13]  # quadros do "wag" em que ele pisca, com o rabo recolhido
	const HURRY := 26.0              # termina a abanada começada antes de mudar de movimento
	const AIR := Vector2(5.4, 10.0)  # quadros do pulinho em que ele está no ar
	const STRIDE := 300.0            # chão que um ciclo de corrida cobre
	const COUNT := {"wag": 14, "hop": 15, "run": 8, "sitdown": 13, "look": 13, "bliss": 14}

	var art := Sprite2D.new()
	var height := 200.0
	var lift := 0.0
	var drawn := false      # tem os clipes?
	var who := ""           # a fase que ele está mostrando
	var still := false      # "Menos animação": o primeiro quadro, parado
	var running := false    # o passo segue o chão andado
	var clip := ""
	var _shown := ""
	var _line: Array = []   # [pose, quadros por segundo] até chegar ao laço
	var _cycle: Array = []
	var _at := 0.0          # quadro do laço (com fração)
	var _step := 0.0        # fração do quadro da fila
	var _turns := 0
	var _leap := 0.0
	var _flying := false
	var _plain := -1.0      # pulinho do corpo sem clipes: 0..1
	var _ran := 0.0
	var _last := Vector2.ZERO
	var _foot := Vector2.ZERO
	var _unit := 1.0
	var _shadow := Node2D.new()
	var _kept: Dictionary = {}  # desenhos já abertos: a cena não relê o arquivo a cada quadro
	var _queue: Array[String] = []  # os que ainda vão abrir, um por quadro

	func _init() -> void:
		name = "CeremonyDog"
		_shadow.draw.connect(func() -> void:
			var far := clampf(1.0 - lift / 260.0, 0.35, 1.0)
			_shadow.draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.2))
			for ring in 9:
				_shadow.draw_circle(Vector2.ZERO, height * (0.48 - ring * 0.035) * far, Color(0.28, 0.12, 0.03, 0.045 * far)))
		add_child(_shadow)
		art.centered = false
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(art)

	## O corpo desta fase: os clipes do conjunto, ou o desenho parado.
	func dress(def: Dictionary) -> void:
		drawn = DogArt.has_own_game(str(def.id))
		if drawn:
			var grew := who != str(def.id)
			who = str(def.id)
			art.material = null
			if clip == "":
				rest()
			elif grew and _shown != "":
				_show(_shown)   # o mesmo quadro do movimento, no corpo novo
			return
		clip = ""
		art.texture = DogLook.pose_texture(str(def.body))
		var image := art.texture.get_image()
		if image.is_compressed():
			image.decompress()
		var used := Rect2(image.get_used_rect())
		_foot = Vector2(used.get_center().x, used.end.y)
		_unit = 1.0 / used.size.y
		var material := DogLook.material()
		material.set_shader_parameter("coat", float(def.coat))
		art.material = material

	## Ainda tem quadro de passagem para mostrar?
	func busy() -> bool:
		return drawn and not _line.is_empty()

	## Abre aos poucos os desenhos dos próximos movimentos.
	func prepare(names: Array, phase_id: String) -> void:
		if not DogArt.has_own_game(phase_id):
			return
		for id: String in names:
			for i in int(COUNT[id]):
				_queue.append("%s:%s_%d" % [phase_id, id, i])

	## Solta da memória um movimento que não volta mais.
	func forget(id: String) -> void:
		for key: String in _kept.keys():
			if key.get_slice(":", 1).begins_with(id + "_"):
				_kept.erase(key)

	## Sentado no lugar, abanando o rabo e piscando.
	func rest() -> void:
		act("wag")

	## Direto para o lugar, sem terminar o que estava fazendo.
	func settle() -> void:
		if not drawn:
			return
		clip = ""
		running = false
		lift = 0.0
		_flying = false
		rest()

	## Troca de movimento sem pulo de desenho: termina a abanada, sai do clipe atual e entra no novo.
	func act(id: String) -> void:
		if not drawn or clip == id:
			return
		var line: Array = []
		if CLIPS.has(clip) and not running:
			if _line.is_empty():
				for i in range(int(_at) + 1, _cycle.size()):
					line.append([_cycle[i], HURRY])
				for i: int in CLIPS[clip].get("leave", []):
					line.append(["%s_%d" % [clip, i], float(CLIPS[clip].fps)])
			else:
				line = _line
		running = false
		clip = id
		_line = line
		_step = 0.0
		for i: int in CLIPS[id].enter:
			_line.append(["%s_%d" % [str(CLIPS[id].get("from", id)), i], float(CLIPS[id].fps)])
		if CLIPS[id].has("then"):
			clip = str(CLIPS[id].then)
		if clip == "run":
			_cycle = ["run_0"]
		else:
			_cycle = (CLIPS[clip].cycle as Array).map(func(i: int) -> String: return "%s_%d" % [clip, i])
		_at = 0.0
		_turns = 0
		_show(str(_line[0][0] if not _line.is_empty() else _cycle[0]))

	## Pulinho desenhado; `high` = quanto ele sobe além do desenho. Avisa `landed` ao pousar.
	func jump(high: float) -> void:
		_leap = high
		if drawn:
			act("hop")
		else:
			_plain = 0.0

	func run() -> void:
		if not drawn:
			return
		clip = "run"
		running = true
		_line = []
		_ran = 0.0
		_last = position

	func _show(pose_id: String) -> void:
		_shown = pose_id
		art.texture = _open("%s:%s" % [who, pose_id])
		_foot = DogArt.pose_point(pose_id, "foot", who)
		_unit = DogArt.pose_scale(pose_id, 1.0, who)

	func _open(key: String) -> Texture2D:
		if not _kept.has(key):
			_kept[key] = DogArt.pose(key.get_slice(":", 1), key.get_slice(":", 0))
		return _kept[key]

	func _process(delta: float) -> void:
		if not _queue.is_empty():
			_open(_queue.pop_front())
		if running:
			_ran += position.distance_to(_last)
			_last = position
			_show("run_%d" % (int(_ran / STRIDE * 8.0) % 8))
		elif drawn and not still:
			_play(delta)
		elif _plain >= 0.0:
			_plain += delta / 0.5
			lift = _leap * maxf(0.0, 4.0 * _plain * (1.0 - _plain))
			if _plain >= 1.0:
				_plain = -1.0
				landed.emit()
		var size := height * _unit
		art.scale = Vector2.ONE * size
		art.position = -_foot * size - Vector2(0, lift)
		_shadow.queue_redraw()

	func _play(delta: float) -> void:
		if _line.is_empty():
			if clip == "run":
				_show("run_0")
				return
			_at += delta * float(CLIPS[clip].fps)
			if _at >= _cycle.size():
				_at -= _cycle.size()
				_turns += 1
				if clip == "wag" and _turns % 3 == 2:
					for i: int in BLINK:
						_line.append(["wag_%d" % i, 15.0])
					_step = 0.0
			if _line.is_empty():
				_show(str(_cycle[int(_at)]))
				return
		_step += delta * float(_line[0][1])
		while _step >= 1.0 and not _line.is_empty():
			_step -= 1.0
			_line.pop_front()
		if _line.is_empty():
			_at = 0.0
			_show(str(_cycle[0]))
			return
		var pose_id := str(_line[0][0])
		_show(pose_id)
		var t := -1.0
		if pose_id.begins_with("hop_"):
			t = (int(pose_id.trim_prefix("hop_")) + _step - AIR.x) / (AIR.y - AIR.x)
		lift = _leap * 4.0 * t * (1.0 - t) if t > 0.0 and t < 1.0 else 0.0
		if t > 0.0 and t < 1.0:
			_flying = true
		elif _flying:
			_flying = false
			landed.emit()


## Pedacinhos no ar: desenho (ou papelzinho colorido), com velocidade, peso e vida.
class Fx extends Node2D:
	var bits: Array[Dictionary] = []

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func add(bit: Dictionary) -> void:
		bit["age"] = -float(bit.get("late", 0.0))
		bits.append(bit)

	func _process(delta: float) -> void:
		if bits.is_empty():
			return
		for bit: Dictionary in bits:
			bit.age += delta
			if bit.age < 0.0: continue
			if bit.has("orbit"):
				continue
			bit.v = (bit.v as Vector2) * pow(float(bit.get("drag", 0.35)), delta) + Vector2(0, float(bit.get("g", 0.0)) * delta)
			bit.at = (bit.at as Vector2) + (bit.v as Vector2) * delta
		bits = bits.filter(func(bit: Dictionary) -> bool: return bit.age < bit.life)
		queue_redraw()

	func _draw() -> void:
		for bit: Dictionary in bits:
			if bit.age < 0.0: continue
			var t := float(bit.age) / float(bit.life)
			var at: Vector2 = bit.at
			if bit.has("orbit"):  # sobe em espiral em volta dele
				var radius := float(bit.orbit) * (0.55 + 0.45 * sin(t * PI))
				var angle := float(bit.turn) + t * 7.5
				at += Vector2(cos(angle) * radius, sin(angle) * radius * 0.28 - t * float(bit.rise))
			var side := float(bit.size) * (minf(1.0, t * 7.0) * (1.0 if t < 0.65 else 1.0 - (t - 0.65) / 0.35 * 0.6))
			var tint := Color(bit.get("color", Color.WHITE), minf(1.0, (1.0 - t) * 3.0) * float(bit.get("alpha", 1.0)))
			draw_set_transform(at, float(bit.get("spin", 0.0)) * float(bit.age) + float(bit.get("tilt", 0.0)))
			if bit.has("art"):
				var art: Texture2D = bit.art
				var area := Vector2(side, side * art.get_height() / art.get_width())
				draw_texture_rect(art, Rect2(-area / 2.0, area), false, tint)
			elif bit.has("paper"):
				var flat := absf(cos(float(bit.age) * 7.0 + float(bit.tilt)))
				draw_rect(Rect2(-side / 2.0, -side * 0.35 * flat, side, side * 0.7 * flat + 1.0), tint)
			else:
				draw_circle(Vector2.ZERO, side / 2.0, tint)


func _init() -> void:
	name = "GrowthCeremony"
	layer = 32
	visible = false


func open(id: String) -> void:
	if id == "teething" and WeekTutorial.enrolled():
		WeekTutorial.finish("ceremony")
	if visible: return
	_clear()
	phase = id
	_record = GameState.growth.ceremonies.get(id, {}).duplicate(true)
	if bool(_record.get("seen", true)): return
	var index := GameState.growth.phase_index(id)
	_after = Database.growth.phases[index].duplicate(true)
	_before = Database.growth.phases[maxi(0, index - 1)].duplicate(true)
	_before["coat"] = float(_record.get("before_coat", _before.coat))
	_after["coat"] = float(_record.get("after_coat", _after.coat))
	_skip = false
	_card_shown = false
	show()
	await _play()


func _clear() -> void:
	_turn += 1
	_stop_tweens()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_scene = null
	_box = null
	_confetti = null
	_mark_lines.clear()
	_tags.clear()
	_gain = 0.0
	_level = 0.0
	_shine = 0.0
	switching = false


func _stop_tweens() -> void:
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()


func _tween() -> Tween:
	var tween := _scene.create_tween()
	_tweens.append(tween)
	return tween


static func art(file: String) -> Texture2D:
	return load(DIR + file + ".png") as Texture2D


# --- A sala --------------------------------------------------------------------------------------------

func _build_scene() -> void:
	_sz = get_viewport().get_visible_rect().size
	_k = _sz.x / 360.0
	_scene = Control.new()
	_scene.name = "CeremonyScene"
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scene.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scene)
	_scene.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and not _card_shown:
			_skip = true)
	_view = Control.new()
	_view.name = "CeremonyView"
	_view.clip_contents = true
	_view.size = _sz
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(_view)
	_room = Node2D.new()
	_room.name = "CeremonyRoom"
	_view.add_child(_room)
	_bg = Sprite2D.new()
	_bg.texture = load(DIR + "door_bg.webp") as Texture2D
	_bg.centered = false
	_bg.scale = ROOM / _bg.texture.get_size()
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_room.add_child(_bg)
	_light = Node2D.new()
	_light.name = "CeremonyLight"
	_light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_room.add_child(_light)
	_halo = Sprite2D.new()
	_halo.texture = art("burst")
	_halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_light.add_child(_halo)
	_marks = Node2D.new()
	_marks.name = "CeremonyMarks"
	_marks.draw.connect(_draw_marks)
	_room.add_child(_marks)
	_back_fx = Fx.new()
	_room.add_child(_back_fx)
	_dog = Pup.new()
	_dog.dress(_before)
	_dog.height = SIZE_OLD
	_dog.position = RUG
	_room.add_child(_dog)
	_front_fx = Fx.new()
	_room.add_child(_front_fx)
	_hand = Sprite2D.new()
	_hand.name = "CeremonyHand"
	_hand.texture = art("hand")
	_hand.centered = false
	_hand.scale = Vector2.ONE * HAND_W / _hand.texture.get_width()
	_hand.offset = -HAND_TIP * _hand.texture.get_size()
	_hand.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_hand.hide()
	_room.add_child(_hand)
	_frame()


func _build_voice() -> void:
	var holder := Control.new()
	holder.name = "CeremonyVoice"
	holder.position = Vector2(PageTalk.MARGIN, PageTalk.TOP)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(holder)
	_strip = SpeakerStrip.new()
	holder.add_child(_strip)
	_strip.set_width(minf(_sz.x - PageTalk.MARGIN * 2.0, 404.0))
	_hint = HomeUi.patch(_scene, Rect2((_sz.x - 150.0) / 2.0, _sz.y - 58.0, 150, 30), Color(Palette.WOOD_INK, 0.72), 15)
	_hint.name = "CeremonyHint"
	HomeUi.text(_hint, "Toque para pular", Rect2(0, 0, 150, 30), 15, Palette.WOOD_CREAM)
	_hint.modulate.a = 0.0


func _say(line: String) -> void:
	var content := NextStep.speaker("lais")
	content["text"] = LINES[line]
	_strip.set_content(content)


## Câmera: o ponto `_cam` da sala no meio do recorte, sem nunca mostrar além do fundo.
func _frame() -> void:
	if not is_instance_valid(_view):
		return
	var zoom := maxf(_zoom, maxf(_view.size.x / ROOM.x, _view.size.y / ROOM.y))
	var half := _view.size / 2.0 / zoom
	var at := _cam.clamp(half, ROOM - half)
	_room.scale = Vector2.ONE * zoom
	_room.position = _view.size / 2.0 - at * zoom


func _look(at: Vector2, zoom: float, seconds: float, ease_type: Tween.EaseType = Tween.EASE_IN_OUT) -> void:
	var from := _cam
	var from_zoom := _zoom
	_tween().tween_method(func(t: float) -> void:
		_cam = from.lerp(at, t)
		_zoom = lerpf(from_zoom, zoom * _k, t), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(ease_type)


func _process(delta: float) -> void:
	if not visible or not is_instance_valid(_scene):
		return
	_clock += delta
	_frame()
	_marks.queue_redraw()
	_light.visible = _shine > 0.0
	_pose_light()
	_bg.modulate = Color.WHITE.lerp(Color(0.80, 0.70, 0.66), _shine)  # a luz dele manda na sala, sem apagar tudo


static func _mark_y(key: String) -> float:
	return DOOR.y - (SIZE_NEW if key == "new" else SIZE_OLD) - 4.0


func _draw_marks() -> void:
	var left := RULER_LEFT
	var right := RULER_RIGHT
	if _gain > 0.0:  # quanto ele cresceu: a fita dourada sobe da marca velha até a nova
		var low := _mark_y("old")
		var high := lerpf(low, _mark_y("new"), _gain)
		var glow := 0.84 + 0.08 * sin(_clock * 3.0)
		_marks.draw_rect(Rect2(left, high, right - left, low - high), Color(GOLD, glow))
		if _gain > 0.95:
			var tip := Vector2((left + right) / 2.0, (low + high) / 2.0 - 20.0 - 5.0 * absf(sin(_clock * 2.6)))
			var arrow := PackedVector2Array([tip, tip + Vector2(30, 32), tip + Vector2(11, 32), tip + Vector2(11, 54), tip + Vector2(-11, 54), tip + Vector2(-11, 32), tip + Vector2(-30, 32)])
			_marks.draw_colored_polygon(arrow, Color.WHITE)
			arrow.append(arrow[0])
			_marks.draw_polyline(arrow, Color8(190, 120, 20), 4.0, true)
	if _level > 0.0 and _shine > 0.0:  # a linha de luz na altura da cabeça, com o rastro dela
		var y := DOOR.y - lerpf(SIZE_OLD, SIZE_NEW, _level) - 4.0
		var base := _mark_y("old")
		_marks.draw_rect(Rect2(left, y, right - left, maxf(0.0, base - y)), Color(GOLD, 0.35 * _shine))
		for wide: Array in [[22.0, 0.25], [12.0, 0.45], [5.0, 1.0]]:
			_marks.draw_line(Vector2(left - 6.0, y), Vector2(right, y), Color(1.0, 0.95, 0.7, float(wide[1]) * _shine), float(wide[0]))
	for key: String in _mark_lines:
		var progress := float(_mark_lines[key])
		if progress <= 0.0: continue
		var points := PackedVector2Array()
		for i in 13:
			var t := minf(progress, i / 12.0)
			points.append(Vector2(lerpf(right, left, t), _mark_y(key) + sin(i * 0.9 + (0.0 if key == "old" else 2.0)) * 2.2))
			if t >= progress: break
		if points.size() > 1:
			_marks.draw_polyline(points, Color(INK, 0.35), 12.0, true)
			_marks.draw_polyline(points, INK, 7.0, true)


## A luz em volta dele: um clarão que gira devagar e respira.
func _pose_light() -> void:
	if _shine <= 0.0:
		return
	var tall := _dog.height
	var mid := _dog.position - Vector2(0, tall * 0.5 + _dog.lift)
	_halo.position = mid
	_halo.rotation = _clock * 0.45
	_halo.scale = Vector2.ONE * tall * 2.5 * (1.0 + 0.05 * sin(_clock * 7.0)) / _halo.texture.get_width()
	_halo.modulate = Color(1, 1, 1, 0.95 * _shine)


# --- Os passos ---------------------------------------------------------------------------------------------

## Espera contando os quadros (o toque corta).
func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not _skip:
		await get_tree().process_frame
		left -= get_process_delta_time()


func _play() -> void:
	var turn := _turn
	_build_scene()
	if Motion.reduced:
		show_card()
		return
	_build_voice()
	for step: Callable in [_step_intro, _step_walk, _step_mark_old, _step_grow, _step_mark_new, _step_hold]:
		if _skip: break
		await step.call()
		if turn != _turn: return
	show_card()


func _step_intro() -> void:
	stage_name = "intro"
	_cam = Vector2(470, 1500)
	_zoom = 0.50 * _k
	_scene.modulate.a = 0.0
	_tween().tween_property(_scene, "modulate:a", 1.0, 0.4)
	_dog.prepare(["wag", "hop", "run", "sitdown", "look", "bliss"], str(_before.id))
	if str(_after.id) != str(_before.id):
		_dog.prepare(["bliss", "wag", "hop"], str(_after.id))
	_look(Vector2(480, 1500), 0.53, 1.5)
	_say("come")
	_tween().tween_property(_hint, "modulate:a", 1.0, 0.4).set_delay(1.4)
	await _wait(0.55)
	# O que ele ganhou para crescer voa até ele (só a lembrança: a entrega já foi feita).
	var index := 0
	for item: String in _record.get("delivered", {}):
		if index >= 3: break
		_front_fx.add({"art": Database.item_icon(item), "at": RUG + Vector2(-90 + index * 90, -470), "v": Vector2(0, 430), "drag": 0.8, "size": 86.0, "life": 0.75, "late": index * 0.18})
		index += 1
	if index > 0:
		await _wait(0.5)
	await _jump(30.0)
	await _wait(0.15)


## Corre do tapete até a régua, vira e senta.
func _step_walk() -> void:
	stage_name = "walk"
	_dog.act("getup")  # levanta e vira para a régua
	while _dog.busy() and not _skip:
		await get_tree().process_frame
	if _skip: return
	_look(Vector2(735, 1410), 0.66, 1.05)
	_dog.run()
	_tween().tween_property(_dog, "position", DOOR, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if not _dog.drawn:
		for i in 3:
			_tween().tween_method(func(t: float) -> void: _dog.lift = 34.0 * 4.0 * t * (1.0 - t), 0.0, 1.0, 0.3).set_delay(i * 0.33)
	for i in 5:
		_dust(0.12 + i * 0.17, RUG.lerp(DOOR, 0.06 + i * 0.19))
	await _wait(0.94)
	_dog.act("sitdown")  # desacelera andando, vira de frente e senta
	_dust(0.0, DOOR + Vector2(40, 0))
	await _wait(0.75)
	Haptics.tap()


func _step_mark_old() -> void:
	stage_name = "mark_old"
	_say("still")
	_look(Vector2(770, 1390), 0.74, 0.9)
	_dog.act("look")
	await _mark("old", str(_before.name))
	await _wait(0.35)


func _step_mark_new() -> void:
	stage_name = "mark_new"
	_say("grown")
	_look(Vector2(762, 1370), 0.72, 0.6)
	_dog.act("look")
	await _mark("new", str(_after.name))
	if _skip: return
	_tween().tween_property(self, "_gain", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in 8:
		_front_fx.add({"art": art("spark_big" if i % 2 else "spark_small"), "at": Vector2(lerpf(RULER_LEFT, RULER_RIGHT, (i % 4) / 3.0), lerpf(_mark_y("old"), _mark_y("new"), i / 7.0)),
			"v": Vector2(randf_range(-60, 60), randf_range(-150, -60)), "size": 46.0, "life": 0.8, "late": i * 0.05})


func _step_hold() -> void:
	stage_name = "hold"
	_dog.forget("bliss")
	_hearts(5)
	await _jump(0.0)
	await _wait(0.45)


## A mão entra pela direita, encosta o lápis na altura da cabeça, risca com um tremidinho e sai.
func _mark(key: String, label: String) -> void:
	var y := _mark_y(key)
	var away := Vector2(RULER_RIGHT + 330.0, y - 170.0)
	_hand.position = away
	_hand.rotation = 0.35
	_hand.show()
	var enter := _tween().set_parallel()
	enter.tween_property(_hand, "position", Vector2(RULER_RIGHT, y), 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	enter.tween_property(_hand, "rotation", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _wait(0.5)
	if _skip: return
	_mark_lines[key] = 0.0
	Haptics.tap()
	_tween().tween_method(func(t: float) -> void:
		_mark_lines[key] = t
		_hand.position = Vector2(lerpf(RULER_RIGHT, RULER_LEFT, t), y + sin(t * 26.0) * 3.0)
		_hand.rotation = sin(t * 26.0) * 0.03
		if randf() < 0.5:
			_front_fx.add({"at": _hand.position + Vector2(0, 4), "v": Vector2(randf_range(-40, 40), randf_range(0, 50)), "g": 500.0, "size": 7.0, "color": INK, "life": 0.45}),
		0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	await _wait(0.5)
	if _skip: return
	_place_tag(key, label)
	Haptics.success()
	var leave := _tween().set_parallel()
	leave.tween_property(_hand, "position", away, 0.4).set_delay(0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	leave.tween_property(_hand, "rotation", 0.3, 0.4).set_delay(0.1)
	await _wait(0.5)
	_hand.hide()


## A etiqueta com o nome da fase, presa na marca, em cima da cabeça dele.
func _place_tag(key: String, label: String) -> void:
	var tag := Sprite2D.new()
	tag.name = "CeremonyTag_" + key
	tag.texture = art("tag")
	var ratio := TAG_W / tag.texture.get_width()
	tag.position = Vector2(RULER_LEFT - 8.0, _mark_y(key) - 14.0)
	tag.offset = Vector2(-tag.texture.get_width(), -tag.texture.get_height()) / 2.0
	tag.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var text := CookV2.txt(tag, label, Rect2(50 - 300, 8 - 93, 212, 72), 32, Palette.WOOD_INK, HORIZONTAL_ALIGNMENT_CENTER, 24, 1, Color(0, 0, 0, 0), 0, "CeremonyTagText")
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room.add_child(tag)
	_tags[key] = tag
	tag.scale = Vector2.ONE * 0.01
	tag.rotation = 0.35
	var pop := _tween().set_parallel()
	pop.tween_property(tag, "scale", Vector2.ONE * ratio, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(tag, "rotation", 0.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Ele cresce na frente da régua: uma subida só, lisa, com a luz subindo junto.
func _step_grow() -> void:
	stage_name = "glow"
	_say("glow")
	Haptics.big()
	_look(Vector2(752, 1400), 0.64, 0.8)
	if _tags.has("old"):
		var gone := _tween().set_parallel()
		gone.tween_property(_tags.old, "modulate:a", 0.0, 0.35)
		gone.tween_property(_tags.old, "position:y", _tags.old.position.y - 60.0, 0.35)
	_tween().tween_property(self, "_shine", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	_swirl()
	_dog.act("bliss")  # fecha os olhos e sente a luz
	await _wait(0.7)
	if _skip: return
	if str(_before.body) != str(_after.body):
		await _switch_body()
	else:
		# Sobe de uma vez só, devagar e liso, com as patas no mesmo lugar.
		_level_to(1.0, 1.15)
		for i in 3:
			_ring()
			Haptics.tap()
			await _wait(0.38)
			if _skip: return
	# No fim, um salto de alegria, já do tamanho novo.
	await _jump(90.0)
	if _skip: return
	_dust(0.0, DOOR + Vector2(90, 0))
	_dust(0.0, DOOR - Vector2(90, 0))
	Haptics.success()
	_burst()
	_tween().tween_property(self, "_shine", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	await _wait(0.6)


func _level_to(value: float, seconds: float) -> void:
	var from := _level
	_tween().tween_method(func(t: float) -> void:
		_level = lerpf(from, value, t)
		_dog.height = lerpf(SIZE_OLD, SIZE_NEW, _level), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Corpos diferentes: silhuetas claras alternam dentro da luz, no máximo três por segundo.
func _switch_body() -> void:
	var white := Shader.new()
	white.code = "shader_type canvas_item; void fragment(){vec4 c=texture(TEXTURE,UV); COLOR=vec4(1.0,0.96,0.78,c.a);}"
	var paint := ShaderMaterial.new()
	paint.shader = white
	switching = true
	var old := true
	_level_to(1.0, TRANSFORMATION_SECONDS)
	_dog.art.material = paint
	for interval: float in SWITCH_INTERVALS:
		await _wait(interval)
		if _skip: break
		old = not old
		_dog.dress(_before if old else _after)
		_dog.art.material = paint
		_ring()
	switching = false
	if is_instance_valid(_dog):
		_dog.dress(_after)


# --- Movimentos e enfeites -------------------------------------------------------------------------------

## Pulinho desenhado; volta quando ele pousa (o toque corta).
func _jump(high: float) -> void:
	var down := [false]
	_dog.landed.connect(func() -> void: down[0] = true, CONNECT_ONE_SHOT)
	_dog.jump(high)
	while not down[0] and not _skip:
		await get_tree().process_frame


func _dust(late: float, at: Vector2) -> void:
	for i in 3:
		_back_fx.add({"at": at + Vector2(randf_range(-30, 10), randf_range(-8, 6)), "v": Vector2(randf_range(-90, 20), randf_range(-60, -15)), "size": randf_range(24, 44),
			"color": Color8(255, 240, 214), "alpha": 0.5, "life": 0.55, "late": late})


func _ring() -> void:
	for i in 10:
		var angle := TAU * i / 10.0 + randf() * 0.4
		_front_fx.add({"at": _dog.position + Vector2(cos(angle) * 110, -_dog.height * 0.5 + sin(angle) * 120), "v": Vector2(cos(angle), sin(angle)) * 340.0, "drag": 0.05,
			"size": randf_range(12, 24), "color": Color(1.0, 0.93, 0.62), "life": 0.6})


func _swirl() -> void:
	var kinds := ["leaf_1", "spark_small", "heart_small", "leaf_1", "spark_big", "leaf_1"]
	for i in 30:
		var bit := {"art": art(kinds[i % kinds.size()]), "at": DOOR - Vector2(0, 10), "orbit": randf_range(150, 250), "turn": TAU * i / 7.0, "rise": randf_range(360, 620),
			"size": randf_range(34, 58), "spin": randf_range(-2.5, 2.5), "life": randf_range(1.5, 2.1), "late": i * 0.055}
		(_back_fx if i % 4 else _front_fx).add(bit)  # quase tudo por trás: o rosto fica livre


func _burst() -> void:
	for i in 22:
		var angle := -PI * (0.08 + 0.84 * i / 21.0)
		_back_fx.add({"art": art(["heart_big", "spark_big", "leaf_1", "heart_small", "leaf_1"][i % 5]), "at": DOOR - Vector2(0, 150), "v": Vector2(cos(angle), sin(angle)) * randf_range(500, 860),
			"drag": 0.16, "g": 520.0, "size": randf_range(38, 62), "spin": randf_range(-4, 4), "life": randf_range(1.0, 1.5)})


func _hearts(count: int) -> void:
	for i in count:
		_front_fx.add({"art": art("heart_big" if i % 2 else "heart_small"), "at": DOOR + Vector2(randf_range(-130, 60), -SIZE_NEW * 0.9), "v": Vector2(randf_range(-50, 50), -170), "drag": 0.5,
			"size": 50.0, "life": 1.1, "late": i * 0.1})


## Tudo como fica no fim, de onde quer que a cena tenha sido cortada.
func _settle() -> void:
	_stop_tweens()
	switching = false
	_scene.modulate.a = 1.0
	_hand.hide()
	for tag: Node in _tags.values():
		tag.queue_free()
	_tags.clear()
	_mark_lines = {"old": 1.0, "new": 1.0}
	_gain = 1.0
	_level = 1.0
	_shine = 0.0
	_dog.dress(_after)
	_dog.position = DOOR
	_dog.height = SIZE_NEW
	_dog.lift = 0.0
	_dog.still = Motion.reduced
	for clip: String in ["run", "sitdown", "bliss"]:
		_dog.forget(clip)
	_dog.settle()
	for node: Node in [_hint, _strip]:
		if is_instance_valid(node):
			node.queue_free()


# --- A caixa do fim -----------------------------------------------------------------------------------------

## A sala vira a foto viva da caixa "Cresceu!".
func show_card() -> void:
	if _card_shown: return
	_card_shown = true
	_skip = true  # quem chamou direto também encerra os passos
	stage_name = "card"
	if not is_instance_valid(_scene):
		_build_scene()
	_settle()
	var width := PopBox.width(_sz.x)
	var photo := _build_box(width)
	_scene.move_child(_box, 0)
	var ring := Panel.new()  # cantos redondos e borda da foto
	ring.name = "CeremonyPhotoEdge"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.border_color = PopBox.PAPER
	edge.set_border_width_all(8)
	edge.set_corner_radius_all(20)
	ring.add_theme_stylebox_override("panel", edge)
	ring.position = photo.position - Vector2.ONE * 7.0
	ring.size = photo.size + Vector2.ONE * 14.0
	_scene.add_child(ring)
	var line := Panel.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	var thin := StyleBoxFlat.new()
	thin.draw_center = false
	thin.border_color = Color8(224, 184, 128)
	thin.set_border_width_all(2)
	thin.set_corner_radius_all(14)
	line.add_theme_stylebox_override("panel", thin)
	ring.add_child(line)
	var photo_zoom := photo.size.x / PHOTO_ROOM.x
	if Motion.reduced:
		_view.position = photo.position
		_view.size = photo.size
		_cam = PHOTO_AT
		_zoom = photo_zoom
		_frame()
		return
	ring.modulate.a = 0.0
	_box.modulate.a = 0.0
	_box.scale = Vector2.ONE * 0.86
	var from := _cam
	var from_zoom := _zoom
	Haptics.big()
	var snap := ColorRect.new()  # o clique da foto
	snap.color = Color(1.0, 0.98, 0.92, 0.7)
	snap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	snap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(snap)
	var shrink := _tween().set_parallel()
	shrink.tween_property(snap, "color:a", 0.0, 0.35)
	shrink.tween_method(func(t: float) -> void:
		_view.position = photo.position * t
		_view.size = _sz.lerp(photo.size, t)
		_cam = from.lerp(PHOTO_AT, t)
		_zoom = lerpf(from_zoom, photo_zoom, t), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	shrink.tween_property(_box, "modulate:a", 1.0, 0.2).set_delay(0.22)
	shrink.tween_property(_box, "scale", Vector2.ONE, 0.42).set_delay(0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	shrink.tween_property(ring, "modulate:a", 1.0, 0.16).set_delay(0.46)
	shrink.tween_callback(_party).set_delay(0.4)
	_live_photo(_turn)


## Monta a caixa e devolve onde a foto fica (na tela).
func _build_box(width: float) -> Rect2:
	var inner := width - 2.0 * (PopBox.EDGE + 14.0)
	var left := PopBox.EDGE + 14.0
	var photo_h := roundf(inner * PHOTO_ROOM.y / PHOTO_ROOM.x)
	var unlocked: Array = _after.get("unlocks_text", [])
	var y := PopBox.TOP + 4.0
	_box = Control.new()
	_box.name = "CeremonyBox"
	_scene.add_child(_box)
	var wood := PopBox.wood()
	_box.add_child(wood)
	CookV2.txt(_box, "Cresceu!", Rect2(PopBox.EDGE + 26.0, PopBox.EDGE + PopBox.TITLE_Y, width - 2.0 * (PopBox.EDGE + 26.0), PopBox.TITLE_H), 24, Palette.WOOD_INK,
		HORIZONTAL_ALIGNMENT_CENTER, 18, 1, Color.TRANSPARENT, 0, "RibbonTitle")
	var photo := Rect2(left, y, inner, photo_h)
	y += photo_h + 12.0
	CookV2.txt(_box, str(_after.name), Rect2(left, y, inner, 32), 26, Palette.WOOD_INK, HORIZONTAL_ALIGNMENT_CENTER, 18, 1, Color.TRANSPARENT, 0, "CeremonyPhase")
	y += 38.0
	_build_facts(Rect2(left, y, inner, 50))
	y += 60.0
	if not unlocked.is_empty():
		CookV2.txt(_box, "Abriu: " + " · ".join(PackedStringArray(unlocked)), Rect2(left, y, inner, 36), 15, CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 13, 2, Color.TRANSPARENT, 0, "CeremonyOpened")
		y += 42.0
	var go := FrameCard.button("Que lindo!", "green", 190.0, "CloseCeremony", _close)
	go.position = Vector2((width - 190.0) / 2.0, y)
	go.size = Vector2(190.0, FrameCard.TAP)
	_box.add_child(go)
	y += FrameCard.TAP + 14.0 + PopBox.EDGE
	var cross := BagUi.plain_button(_close)
	cross.name = "CloseButton"
	cross.custom_minimum_size = Vector2.ONE * PopBox.CLOSE
	cross.size = Vector2.ONE * PopBox.CLOSE
	cross.position = PopBox.close_at(width)
	PopBox.close_art(cross)
	_box.add_child(cross)
	_box.size = Vector2(width, y)
	wood.size = _box.size
	_box.pivot_offset = _box.size / 2.0
	_box.position = Vector2(roundf((_sz.x - width) / 2.0), FrameCard.rest_y(y))
	return Rect2(_box.position + photo.position, photo.size)


## Idade, peso e presente, lado a lado: os dois primeiros andam do valor de antes para o de agora.
func _build_facts(area: Rect2) -> void:
	var gifts: Array = []
	var rewards: Dictionary = _after.get("rewards", {})
	if int(rewards.get("coins", 0)) > 0:
		gifts.append([StepCardUi.tex("coin"), "+%d" % int(rewards.coins)])
	for item: String in rewards.get("items", {}):
		gifts.append([Database.item_icon(item), "×%d" % int(rewards.items[item])])
	var columns := 3 if not gifts.is_empty() else 2
	var wide := area.size.x / columns
	_fact(Rect2(area.position, Vector2(wide, area.size.y)), "Idade", str(_before.age), str(_after.age), "CeremonyAge")
	_fact(Rect2(area.position + Vector2(wide, 0), Vector2(wide, area.size.y)), "Peso", str(_before.weight), str(_after.weight), "CeremonyWeight")
	for i in range(1, columns):
		var rule := ColorRect.new()
		rule.color = Color(Palette.WOOD_INK, 0.14)
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rule.position = area.position + Vector2(wide * i - 1.0, 6)
		rule.size = Vector2(2, area.size.y - 10)
		_box.add_child(rule)
	if gifts.is_empty():
		return
	var at := area.position.x + wide * 2.0
	_caption("Presente", Rect2(at, area.position.y, wide, 18))
	var row := UiKit.hbox(3)
	row.name = "CeremonyGift"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gift: Array in gifts:
		row.add_child(UiKit.icon(gift[0], 24 if gifts.size() > 1 else 28))
		var count := StepCardUi.wood(str(gift[1]), 16 if gifts.size() > 1 else 18, Palette.WOOD_INK)
		count.autowrap_mode = TextServer.AUTOWRAP_OFF
		if not (gifts.size() > 1 and gift[1] == "×1"):
			row.add_child(count)
	row.position = Vector2(at, area.position.y + 19)
	row.size = Vector2(wide, 30)
	_box.add_child(row)


func _caption(text: String, area: Rect2) -> void:
	CookV2.txt(_box, text, area, 13, CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 12)


func _fact(area: Rect2, caption: String, before: String, after: String, node_name: String) -> void:
	_caption(caption, Rect2(area.position, Vector2(area.size.x, 18)))
	var label := CookV2.txt(_box, after, Rect2(area.position + Vector2(3, 19), Vector2(area.size.x - 6, 30)), 19, Palette.WOOD_INK, HORIZONTAL_ALIGNMENT_CENTER, 13, 1, Color.TRANSPARENT, 0, node_name)
	label.pivot_offset = label.size / 2.0
	if Motion.reduced:
		return
	# Só números simples andam ("0,4 kg"); "1 ano e meio" troca direto.
	var unit := after.get_slice(" ", 1)
	var counts := before.get_slice_count(" ") == 2 and after.get_slice_count(" ") == 2 and before.get_slice(" ", 1) == unit
	label.text = before
	var tween := _tween()
	tween.tween_interval(0.7)
	if counts:
		var low := before.get_slice(" ", 0).replace(",", ".").to_float()
		var high := after.get_slice(" ", 0).replace(",", ".").to_float()
		var decimal := after.contains(",")
		tween.tween_method(func(value: float) -> void:
			label.text = (("%.1f" % value).replace(".", ",") if decimal else str(roundi(value))) + " " + unit, low, high, 0.6)
	tween.tween_callback(func() -> void:
		label.text = after
		Motion.bounce(label))


func _party() -> void:
	_confetti = Fx.new()
	_confetti.name = "Confetti"
	_scene.add_child(_confetti)
	_scene.move_child(_confetti, 0)  # por trás da caixa
	Haptics.success()
	for side in 2:
		var at := _box.position + Vector2(_box.size.x * side, _box.size.y * 0.08)
		for i in 26:
			var angle := lerpf(-1.9, -0.9, randf()) if side else lerpf(-2.25, -1.25, randf())
			_confetti.add({"paper": true, "at": at + Vector2(-16 if side else 16, 0), "v": Vector2(cos(angle), sin(angle)) * randf_range(260, 620), "drag": 0.35, "g": 420.0, "size": randf_range(7, 11),
				"color": CONFETTI[i % CONFETTI.size()], "spin": randf_range(-4, 4), "tilt": randf() * TAU, "life": randf_range(1.6, 2.4)})


## A foto não para: sentado no lugar, ele abana o rabo e pisca; de vez em quando dá um pulinho ou olha para a marca nova.
func _live_photo(turn: int) -> void:
	var index := 0
	while turn == _turn and is_instance_valid(_dog):
		_dog.rest()
		await get_tree().create_timer(1.3 if index == 0 else 3.4).timeout
		if turn != _turn: return
		if index % 2:
			_dog.act("look")
		else:
			_dog.jump(0.0)
		_hearts(2)
		await get_tree().create_timer(1.9 if index % 2 else 1.2).timeout
		index += 1


func _close() -> void:
	GameState.acknowledge_growth(phase)
	_skip = true
	hide()
	_clear()
	closed.emit()
