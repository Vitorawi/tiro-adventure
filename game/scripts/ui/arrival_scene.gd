class_name ArrivalScene
extends Control
## A chegada do Tiro, no próprio quarto (contrato: docs/plans/home/etapas/E1B_CAIXA_PRIMEIRO_DIA.md, seção 2).
## Mora no `World` da `PetScreen`, por cima do Tiro: caixinha fechada (toque), carinho (ele sobe), pulo para fora e a
## caixa sai andando. Tempos, distâncias e curvas são os do protótipo (`arrival`, `boxTick`, `stroke`).
## Quem a solta antes da hora não precisa arrumar nada: `_exit_tree` devolve HUD, abas, cuidados e o Tiro.

signal finished

const NPC := "lais"
const ART := "res://assets/sprites/ui/intro/arrival_%s.png"
const BOX_SIZE := Vector2(323.0, 328.0)
const BOX_FOOT := 317.4  ## base desenhada da caixa, contada do topo dela
const AIR_SIZE := Vector2(233.0, 263.0)
const HEAD_ABOVE_PAWS := 274.0
const LOW := 78.0  ## quanto ele fica escondido logo que a caixa abre
const HIDDEN := 120.0
const FULL := 560.0  ## carinho (px de dedo) até ele sair
const HEART_EVERY := 74.0
const RAYS_MS := 14000.0
const OUTLINE := Color("6a3214")
const CREAM := Color("fffaf0")

enum State { CLOSED, OPENING, PET, OUT }

var pet: Control  ## a `PetScreen` (quem hospeda)
var state := State.CLOSED
var _main: Control
var _anim: HomeAnim
var _dim: TextureRect
var _rays: TextureRect
var _shadow: TextureRect
var _box: Control
var _pup: TextureRect
var _lid: TextureRect
var _peek: TextureRect
var _air: TextureRect
var _fx: Control
var _hand: GuideHand
var _box_target: Control
var _head_target: Control
var _tiro_target: Control
var _sway: Timer
var _cx := 180.0
var _paws := 598.0
var _box_home := Vector2.ZERO
var _rubbing := false
var _finger := Vector2.ZERO
var _sum := 0.0
var _since_heart := 0.0
var _half := false
var _y := HIDDEN
var _to := HIDDEN
var _r := 0.0
var _to_r := 0.0
var _clock := 0.0
var _done := false
var _dog_pivot := Vector2.ZERO


## Só num jogo novo, antes de qualquer conversa com a Laís.
static func should_show() -> bool:
	return not GameState.progress.seen.has("intro") and GameState.progress.stat("talk:" + NPC) == 0


func _ready() -> void:
	name = "ArrivalScene"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_main = get_tree().root.find_child("Main", true, false) as Control
	_dog_pivot = (pet.get("_dog_sprite") as Control).pivot_offset
	_build()
	resized.connect(_layout)
	_layout()
	_layout.call_deferred()
	_main.call("set_tabs_hidden", "arrival", true)
	_hud().call("set_corner_shown", false)
	var step := clampi(int(GameState.week.tutorial.get("arrival_step", 0)), 0, 2)
	_hide_home()
	(pet.get("_care") as Control).visibility_changed.connect(_hide_care)
	match step:
		0: _begin_closed()
		1: _begin_pet()
		_: _begin_out()
	# Depois da fala entrar na fila: a faixa continua à vista enquanto o resto da linha 2 se recolhe.
	_main.call_deferred("_check_row2")


func _exit_tree() -> void:
	var care: Variant = pet.get("_care") if is_instance_valid(pet) else null
	if is_instance_valid(care) and (care as Control).visibility_changed.is_connected(_hide_care):
		(care as Control).visibility_changed.disconnect(_hide_care)
	for node: Variant in [_box, _shadow]:
		if is_instance_valid(node) and (node as Node).get_parent() != self:
			(node as Node).queue_free()
	if is_instance_valid(_main) and not _main.is_queued_for_deletion():
		var hud := _hud()
		if is_instance_valid(hud):
			hud.call("set_corner_shown", true)
			(hud.get("next_step") as NextStep).clear_voice()
		_main.call("set_tabs_hidden", "arrival", false)
		_main.call_deferred("_check_row2")
	if is_instance_valid(pet) and not pet.is_queued_for_deletion():
		_show_home()


func _hud() -> Control:
	return _main.get("_hud") as Control


## ---------- o que fica escondido ----------

## A bandeja de cuidados volta a se mostrar sozinha a cada mudança do jogo: ela é recolhida na mesma hora.
func _hide_care() -> void:
	var care := pet.get("_care") as Control
	if care.visible: care.visible = false


## Roda a cada quadro: nada do que mora na home aparece durante a chegada.
func _hide_home() -> void:
	_hide_care()
	var side := pet.get("_side") as Control
	if side.visible: side.visible = false
	(pet.get("feeder") as Control).modulate.a = 0.0
	(pet.get("_ask") as Control).modulate.a = 0.0
	if state != State.OUT: _show_dog(false)


func _show_dog(on: bool) -> void:
	(pet.get("_dog_sprite") as Control).modulate.a = 1.0 if on else 0.0
	(pet.get("_shadow") as Control).modulate.a = 1.0 if on else 0.0


func _show_home() -> void:
	pet.set("arrival", null)
	var dog := pet.get("_dog_sprite") as Control
	dog.scale = Vector2.ONE
	dog.pivot_offset = _dog_pivot
	_show_dog(true)
	(pet.get("feeder") as Control).modulate.a = 1.0
	(pet.get("_ask") as Control).modulate.a = 1.0
	(pet.get("_side") as Control).visible = true
	(pet.get("_care") as Object).call("refresh")
	pet.call_deferred("_refresh")


## ---------- montagem ----------

func _build() -> void:
	_anim = HomeAnim.new()
	add_child(_anim)
	_dim = _soft(Color(Color8(52, 18, 36), 0.0), Color(Color8(52, 18, 36), 0.7), 0.045, 0.175, "ArrivalDim")
	_rays = _picture("rays", self, Vector2(760, 760), "ArrivalRays")
	_rays.modulate.a = 0.0
	_shadow = _soft(Color(Color8(86, 36, 8), 0.5), Color(Color8(86, 36, 8), 0.0), 0.0, 0.5, "ArrivalShadow")
	_box = Control.new()
	_box.name = "ArrivalBoxArt"
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.size = BOX_SIZE
	_box.pivot_offset = BOX_SIZE * Vector2(0.5, 0.96)
	add_child(_box)
	_picture("open", _box, BOX_SIZE, "BoxOpen")
	# Ele sobe por dentro, recortado na borda da frente.
	var clip := Control.new()
	clip.name = "BoxInside"
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.clip_contents = true
	clip.position = Vector2(0, -HIDDEN)
	clip.size = Vector2(BOX_SIZE.x, 302.0)
	_box.add_child(clip)
	_pup = _picture("pup", clip, BOX_SIZE, "BoxPup")
	_pup.pivot_offset = BOX_SIZE * Vector2(0.5, 0.6)
	_pup.hide()
	_lid = _picture("lid", _box, BOX_SIZE, "BoxLid")
	_lid.pivot_offset = BOX_SIZE * Vector2(0.5, 0.6)
	_peek = _picture("peek", _box, BOX_SIZE, "BoxPeek")
	_peek.pivot_offset = BOX_SIZE * 0.5
	_peek.hide()
	_air = _picture("jump", self, AIR_SIZE, "ArrivalJump")
	_air.pivot_offset = Vector2(AIR_SIZE.x * 0.5, AIR_SIZE.y)
	_air.hide()
	# Alvos invisíveis dos gestos (o roteiro de teste usa o retângulo deles).
	_box_target = _target("ArrivalBox")
	_head_target = _target("ArrivalHead")
	_tiro_target = _target("ArrivalTiro")
	_fx = Control.new()
	_fx.name = "ArrivalFx"
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fx)
	_hand = GuideHand.new()
	_hand.name = "ArrivalHand"
	add_child(_hand)


func _picture(art: String, host: Control, area: Vector2, node_name: String) -> TextureRect:
	var picture := TextureRect.new()
	picture.name = node_name
	picture.texture = load(ART % art)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size = area
	picture.pivot_offset = area * 0.5
	host.add_child(picture)
	return picture


## Mancha redonda (o escuro do quarto e a sombra da caixa): `from` até `near`, `to` a partir de `far` (frações do lado).
func _soft(from: Color, to: Color, near: float, far: float, node_name: String) -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([near * 2.0, far * 2.0])
	gradient.colors = PackedColorArray([from, to])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 256
	texture.height = 256
	var rect := TextureRect.new()
	rect.name = node_name
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


func _target(node_name: String) -> Control:
	var control := Control.new()
	control.name = node_name
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.hide()
	add_child(control)
	return control


func _layout() -> void:
	_cx = size.x * 0.5
	_paws = float(pet.call("paws_y")) - pet.global_position.y
	var base := _paws - 10.0
	_box_home = Vector2(_cx - BOX_SIZE.x * 0.5, base - BOX_FOOT)
	if not _anim.busy(&"box") and not _anim.busy(&"leave"):
		_box.position = _box_home
	_rays.position = Vector2(_cx - 380.0, base - 510.0)
	_shadow.position = Vector2(_cx - 136.0, base - 19.0)
	_shadow.size = Vector2(272, 36)
	_air.position = Vector2(_cx - AIR_SIZE.x * 0.5, _paws - AIR_SIZE.y)
	_dim.size = Vector2(2000, 2000)
	_dim.position = Vector2(_cx, base - 90.0) - _dim.size * 0.5
	_box_target.position = Vector2(_cx - 150.0, _paws - 350.0)
	_box_target.size = Vector2(300, 370)
	_head_target.position = Vector2(_cx - 150.0, _paws - 350.0)
	_head_target.size = Vector2(300, 290)
	_tiro_target.position = Vector2(_cx - 100.0, _paws - 230.0)
	_tiro_target.size = Vector2(200, 230)


## ---------- momentos ----------

func _say(line: int, key: String = "text") -> void:
	var data: Dictionary = Database.week_story.arrival.lines[line]
	(_hud().get("next_step") as NextStep).show_voice(str(data.get("npc", NPC)), str(data[key]))


## Espera sem deixar rastro: o `Tween` morre junto com a cena.
func _after(seconds: float, then: Callable) -> void:
	var tween := create_tween()
	tween.tween_interval(maxf(seconds, 0.001))
	tween.tween_callback(then)


func _begin_closed() -> void:
	state = State.CLOSED
	_dim.modulate.a = 0.75
	_box_target.show()
	_say(0)
	_hand.tap(Vector2(_cx, _paws - 150.0), 1.5)
	# Ela treme sozinha com um "Au!" até alguém tocar.
	_sway = Timer.new()
	_sway.wait_time = 1.7
	_sway.autostart = true
	_sway.timeout.connect(func() -> void:
		if state != State.CLOSED: return
		_sway.wait_time = 2.3
		_sway.start()
		_shake(1.0)
		var right := randf() < 0.5
		_bark(_cx + (92.0 if right else -94.0), _paws - (240.0 if right else 236.0), "Au!", 9.0 if right else -9.0))
	add_child(_sway)


func _shake(force: float) -> void:
	var at: Array = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
	_anim.run(&"box", 440, func(p: float) -> void:
		_box.position = _box_home + Vector2(float(HomeAnim.keys(at, [0.0, -4.0, 4.0, -3.0, 2.0, 0.0], p)), 0.0)
		_box.rotation_degrees = float(HomeAnim.keys(at, [0.0, -2.2, 2.0, -1.6, 1.0, 0.0], p)), HomeAnim.EASE_IN_OUT)
	var lid_at: Array = [0.0, 0.3, 0.5, 0.72, 1.0]
	_anim.run(&"lid", 440, func(p: float) -> void:
		_lid.position.y = float(HomeAnim.keys(lid_at, [0.0, -7.0 * force, 0.0, -4.0 * force, 0.0], p))
		_lid.rotation_degrees = float(HomeAnim.keys(lid_at, [0.0, -1.6, 0.0, 1.2, 0.0], p)))


func _open_box() -> void:
	state = State.OPENING
	_hand.rest()
	_sway.stop()
	_box_target.hide()
	_save_step(1)
	Haptics.tap()
	_shake(2.0)
	_after(0.0 if Motion.reduced else 0.43, _burst)


## A tampa voa girando, a luz sai e aparecem as orelhinhas.
func _burst() -> void:
	_spin_rays()
	var at: Array = [0.0, 0.38, 0.66, 1.0]
	_anim.run(&"lid", 900, func(p: float) -> void:
		_lid.position = HomeAnim.keys(at, [Vector2.ZERO, Vector2(34, -170), Vector2(150, -150), Vector2(300, 40)], p)
		_lid.rotation_degrees = float(HomeAnim.keys(at, [0.0, 22.0, 64.0, 130.0], p))
		_lid.modulate.a = float(HomeAnim.keys(at, [1.0, 1.0, 1.0, 0.0], p)), [0.2, 0.7, 0.6, 1.0])
	_anim.run(&"box", 380, func(p: float) -> void:
		_box.position = _box_home
		_box.rotation = 0.0
		_box.scale = HomeAnim.keys([0.0, 0.3, 0.65, 1.0], [Vector2.ONE, Vector2(1.05, 0.93), Vector2(0.98, 1.04), Vector2.ONE], p))
	_sparks(Vector2(_cx, _paws - 150.0), 14, 150.0)
	_fade_dim(0.35)
	Haptics.tap()
	_pup.show()
	_after(0.0 if Motion.reduced else 0.26, func() -> void:
		_to = LOW
		_after(0.0 if Motion.reduced else 0.42, _ask_pet))


func _spin_rays() -> void:
	var at: Array = [0.0, 0.16, 1.0]
	_anim.run(&"rays", RAYS_MS, func(p: float) -> void:
		_rays.modulate.a = float(HomeAnim.keys(at, [0.0, 1.0, 0.85], p))
		_rays.scale = Vector2.ONE * float(HomeAnim.keys(at, [0.2, 1.05, 1.0], p))
		_rays.rotation_degrees = float(HomeAnim.keys(at, [0.0, 24.0, 150.0], p)), HomeAnim.LINEAR)


func _fade_dim(alpha: float) -> void:
	_anim.to(_dim, ^"modulate:a", alpha, 1000)


func _begin_pet() -> void:
	_dim.modulate.a = 0.35
	_lid.hide()
	_pup.show()
	_y = LOW
	_to = LOW
	_spin_rays()
	_ask_pet()


func _ask_pet() -> void:
	state = State.PET
	_head_target.show()
	_say(1)
	_hand.pat(Vector2(_cx, _paws - 196.0), 52.0, 0.7)


func _stroke(length: float, at: Vector2) -> void:
	if state != State.PET or at.y < _paws - 352.0 or at.y > _paws - 60.0: return
	_sum += minf(length, 40.0)
	_since_heart += length
	_to_r = clampf((at.x - _cx) * 0.045, -5.0, 5.0)
	_to = maxf(0.0, LOW * (1.0 - _sum / FULL))
	if _since_heart > HEART_EVERY:
		_since_heart = 0.0
		_finger_heart(at - Vector2(0, 22))
		Haptics.tap()
	if _sum > FULL * 0.5 and not _half:
		_half = true
		_say(1, "text_mid")
		_hand.rest()
		_hand.pat(Vector2(_cx, _paws - 232.0), 52.0, 2.6)
	if _sum >= FULL:
		_come_out()


## Patas na borda, "Au!", e o pulo.
func _come_out() -> void:
	state = State.OUT
	_show_dog(false)
	_rubbing = false
	_hand.rest()
	_head_target.hide()
	_save_step(2)
	_to = 0.0
	_to_r = 0.0
	_after(0.0 if Motion.reduced else 0.2, func() -> void:
		_pup.hide()
		_peek.show()
		_hearts(5, Vector2(_cx, _paws - 250.0))
		Haptics.success()
		_anim.run(&"peek", 260, func(p: float) -> void:
			_peek.position.y = float(HomeAnim.keys([0.0, 0.6, 1.0], [5.0, -3.0, 0.0], p)))
		_bark(_cx + 98.0, _paws - 300.0, "Au!", 8.0)
		_after(0.0 if Motion.reduced else 0.85, _crouch))


func _crouch() -> void:
	_anim.run(&"peek", 150, func(p: float) -> void:
		_peek.position.y = 9.0 * p
		_peek.scale.y = lerpf(1.0, 0.97, p), HomeAnim.EASE_OUT, 0.0, _jump)


func _jump() -> void:
	_peek.hide()
	_anim.run(&"rays", 900, func(p: float) -> void: _rays.modulate.a = 0.85 * (1.0 - p))
	_fade_dim(0.0)
	_anim.run(&"box", 260, func(p: float) -> void:
		_box.position = _box_home
		_box.scale = Vector2(1.03, 0.95).lerp(Vector2.ONE, p))
	_air.show()
	var rest := _air.position
	_anim.run(&"air", 640, func(p: float) -> void:
		var rise := p / 0.42
		var fall := HomeAnim.bezier(HomeAnim.EASE_IN, (p - 0.42) / 0.58)
		var up := p <= 0.42
		_air.position.y = rest.y + (lerpf(-52.0, -176.0, rise) if up else lerpf(-176.0, 0.0, fall))
		_air.scale = Vector2.ONE * (lerpf(0.86, 0.98, rise) if up else lerpf(0.98, 1.0, fall))
		_air.rotation_degrees = lerpf(0.0, -5.0, rise) if up else lerpf(-5.0, 3.0, fall), HomeAnim.EASE_OUT, 0.0, _land)


## Cai com amassadinho e poeira; dali em diante é o Tiro de verdade.
func _land() -> void:
	_tiro_target.show()
	_box_behind()
	_show_dog(true)
	var dog := pet.get("_dog_sprite") as Control
	dog.pivot_offset = dog.size * Vector2(0.5, 0.853)
	_anim.run(&"dog", 360, func(p: float) -> void:
		dog.scale = HomeAnim.keys([0.0, 0.5, 1.0], [Vector2(1.07, 0.88), Vector2(0.97, 1.04), Vector2.ONE], p))
	_anim.run(&"air", 110, func(p: float) -> void:
		_air.rotation = 0.0
		_air.scale = Vector2(1.07, 0.88).lerp(Vector2(1.02, 0.94), p)
		_air.modulate.a = 1.0 - p)
	_sparks(Vector2(_cx, _paws - 6.0), 8, 90.0)
	_hearts(9, Vector2(_cx, _paws - HEAD_ABOVE_PAWS + 70.0))
	Haptics.success()
	_say(2)
	(pet.get("_animator") as PetAnimator).react(&"pet")
	_bark(_cx + 82.0, _paws - HEAD_ABOVE_PAWS + 24.0, "Au au!", 7.0)
	_after(2.3, _leave)


## Ele saiu pela frente: a caixa vazia passa para trás do Tiro de verdade (no mundo, mesmas coordenadas).
func _box_behind() -> void:
	var world := pet.get("_world") as Control
	var under := pet.get("_shadow") as Control
	for node: Control in [_shadow, _box]:
		node.reparent(world, false)
		world.move_child(node, under.get_index())


## Reaberto depois de ele sair: sem repetir o pulo.
func _begin_out() -> void:
	state = State.OUT
	_dim.modulate.a = 0.0
	_lid.hide()
	_box_behind()
	_show_dog(true)
	_tiro_target.show()
	_say(2)
	_after(2.3, _leave)


## A caixa sai andando pela esquerda.
func _leave() -> void:
	var at: Array = [0.0, 0.35, 1.0]
	var far := -250.0 - (_cx - 180.0)  # tela mais larga: anda o mesmo tanto a mais
	_anim.run(&"shadow", 400, func(p: float) -> void: _shadow.modulate.a = 1.0 - p)
	_anim.run(&"leave", 620, func(p: float) -> void:
		_box.position = _box_home + (HomeAnim.keys(at, [Vector2.ZERO, Vector2(-26, -34), Vector2(far, 10)], p) as Vector2)
		_box.rotation_degrees = float(HomeAnim.keys(at, [0.0, -5.0, -16.0], p))
		_box.modulate.a = clampf((1.0 - p) / 0.3, 0.0, 1.0),  # some no fim do caminho, sem piscar
		HomeAnim.EASE_IN, 0.0, _finish)


func _save_step(step: int) -> void:
	GameState.week.tutorial["arrival_step"] = step
	Events.week_tutorial_changed.emit()


func _finish() -> void:
	if _done: return
	_done = true
	_box.hide()
	WeekTutorial.finish("arrival")
	GameState.finish_week_arrival()
	GameState.finish_home_tour()
	finished.emit()
	queue_free()
	Events.sheet_close_requested.emit()
	Events.screen_requested.emit(&"pet")
	var tree := Engine.get_main_loop() as SceneTree
	tree.create_timer(0.4).timeout.connect(func() -> void:
		Events.world_activity.emit(&"arrive", "", -1))


## ---------- dedo ----------

func _gui_input(event: InputEvent) -> void:
	accept_event()
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_rubbing = false
		if not button.pressed or not _box_target.get_rect().merge(_head_target.get_rect()).has_point(button.position):
			return
		if state == State.CLOSED:
			_open_box()
		elif state == State.PET:
			_rubbing = true
			_finger = button.position
			_stroke(46.0, button.position)
	elif motion != null and _rubbing:
		var moved := motion.position.distance_to(_finger)
		_finger = motion.position
		_stroke(moved, motion.position)


func _process(delta: float) -> void:
	_hide_home()
	_clock += delta
	if not _pup.visible: return
	var q := 1.0 if Motion.reduced else 1.0 - exp(-delta * 1000.0 / 90.0)
	_y += (_to - _y) * q
	_r += (_to_r - _r) * q
	var bob := sin(_clock * 2.6) * 1.4 if state == State.PET and not Motion.reduced else 0.0
	_pup.position.y = HIDDEN + _y + bob
	_pup.rotation_degrees = _r


## ---------- efeitos (nada com "Menos animação") ----------

func _drop(node: Control, ms: float, apply: Callable, delay: float = 0.0) -> void:
	_anim.run(node, ms, apply, HomeAnim.EASE_OUT, delay, node.queue_free)


func _sprite(texture: Texture2D, centre: Vector2, side: float, node_name: String) -> TextureRect:
	var picture := TextureRect.new()
	picture.name = node_name
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size = Vector2(side, side)
	picture.pivot_offset = picture.size * 0.5
	picture.position = centre - picture.size * 0.5
	_fx.add_child(picture)
	return picture


func _heart(centre: Vector2, side: float) -> TextureRect:
	return _sprite(load(HomeUi.DIR + "home_care_heart.png"), centre, side, "ArrivalHeart")


## Coração que sai do dedo enquanto faz carinho.
func _finger_heart(at: Vector2) -> void:
	if Motion.reduced: return
	var heart := _heart(at, 22.0)
	var rest := heart.position
	var keys: Array = [0.0, 0.3, 1.0]
	_drop(heart, 900, func(p: float) -> void:
		heart.position.y = rest.y + float(HomeAnim.keys(keys, [0.0, -14.0, -64.0], p))
		heart.scale = Vector2.ONE * float(HomeAnim.keys(keys, [0.0, 1.15, 0.7], p))
		heart.modulate.a = float(HomeAnim.keys(keys, [1.0, 1.0, 0.0], p)))


func _hearts(count: int, centre: Vector2) -> void:
	if Motion.reduced: return
	for i in count:
		var heart := _heart(centre + Vector2((randf() - 0.5) * 120.0, (randf() - 0.5) * 50.0), 18.0 + randf() * 16.0)
		var rest := heart.position
		var drift := (randf() - 0.5) * 40.0
		var keys: Array = [0.0, 0.25, 1.0]
		_drop(heart, 1300.0 + randf() * 500.0, func(p: float) -> void:
			heart.position = rest + (HomeAnim.keys(keys, [Vector2(0, 16), Vector2.ZERO, Vector2(drift, -84)], p) as Vector2)
			heart.scale = Vector2.ONE * float(HomeAnim.keys(keys, [0.0, 1.15, 0.8], p))
			heart.modulate.a = float(HomeAnim.keys(keys, [0.0, 1.0, 0.0], p)), i * 90.0)


func _sparks(centre: Vector2, count: int, far: float) -> void:
	if Motion.reduced: return
	for i in count:
		var spark := _sprite(load(HomeUi.DIR + "step_sparkle.png"), centre, 20.0, "ArrivalSpark")
		var rest := spark.position
		var way := Vector2.from_angle(float(i) / count * TAU) * far
		var keys: Array = [0.0, 0.6, 1.0]
		_drop(spark, 950, func(p: float) -> void:
			spark.position = rest + way * float(HomeAnim.keys(keys, [0.0, 0.78, 1.0], p))
			spark.scale = Vector2.ONE * float(HomeAnim.keys(keys, [0.2, 1.0, 0.0], p)))


## Balãozinho de latido.
func _bark(x: float, y: float, text: String, tilt: float) -> void:
	if Motion.reduced: return
	var bubble := PanelContainer.new()
	bubble.name = "ArrivalBark"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.surface(CREAM, 17)
	style.border_color = OUTLINE
	style.set_border_width_all(3)
	style.content_margin_left = 13
	style.content_margin_right = 13
	style.content_margin_top = 3
	style.content_margin_bottom = 4
	bubble.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text
	label.theme = HomeUi.theme(19, Palette.WOOD_INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(label)
	_fx.add_child(bubble)
	bubble.size = bubble.get_combined_minimum_size()
	bubble.pivot_offset = bubble.size * 0.5
	bubble.position = Vector2(clampf(x - bubble.size.x * 0.5, 4.0, size.x - bubble.size.x - 4.0), y)
	bubble.rotation_degrees = tilt
	var keys: Array = [0.0, 0.2, 0.75, 1.0]
	_drop(bubble, 1100, func(p: float) -> void:
		bubble.scale = Vector2.ONE * float(HomeAnim.keys(keys, [0.0, 1.15, 1.0, 0.9], p))
		bubble.modulate.a = float(HomeAnim.keys(keys, [0.0, 1.0, 1.0, 0.0], p))
		bubble.position.y = y + float(HomeAnim.keys(keys, [0.0, 0.0, 0.0, -12.0], p)))
