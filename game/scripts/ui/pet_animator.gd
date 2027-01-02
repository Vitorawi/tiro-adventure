class_name PetAnimator
extends Node
## Toca as animações do Tiro detalhado (Tela do Pet) num TextureRect.
## Fica em "respirar" parado, sorteia travessuras de vez em quando, reage às ações
## do jogador, ao sono e ao carinho com o dedo (cabeça, barriga ou patinhas).
## Às vezes ele rola de barriga para cima para ganhar carinho na barriga.

const DIR := "res://assets/sprites/characters/tiro_pet/" # apenas roupas/âncoras originais
const IDLE := &"idle_breathe"
const SLEEP := &"sleep"
const ROLL := &"roll_over"
const CLOTHES_CACHE_LIMIT := 48
const WEAR_SHADER := preload("res://assets/shaders/dog_wear.gdshader")
const ANIMAREF := preload("res://scripts/ui/animaref_clips.gd")
const FEEDING := [&"eat_enter", &"eat_loop", &"eat_exit"]
const SLEEP_SEQUENCE := [&"sleep_enter", &"sleep_loop", &"sleep_exit"]
const BELLY_SEQUENCE := [&"belly_enter", &"belly_loop", &"belly_exit"]
const CARE_SEQUENCE := [&"eat_enter", &"eat_loop", &"eat_exit", &"bath", &"play_ball", &"sleep_enter", &"sleep_loop", &"sleep_exit", &"belly_enter", &"belly_loop", &"belly_exit"]
## No legacy clip may render on the illustrated puppy's home screen.
const PUPPY_ALIASES := {&"sniff": &"head_tilt", &"stretch": &"head_tilt", &"bark": &"head_tilt",
	&"happy_jump": &"close_eyes", &"shake_off": &"head_tilt", &"look_around": &"head_tilt",
	&"chase_tail": &"head_tilt", &"give_paw": &"pet_head", &"wag_excited": &"pet_head",
	&"pet_paw": &"pet_head", &"roll_over": &"belly_enter", &"belly_rub": &"belly_loop",
	&"belly_kick": &"belly_loop", &"sleep": IDLE, &"eat": IDLE}
var _animaref_frames: Dictionary = {}
var _set: Dictionary = {}   # animações ilustradas desta fase (`DogArt.home_clips`); vazio = as do filhote
var _animaref_used: Array[StringName] = []
const ANIMAREF_KEEP := 3
## Folhas que devem tocar logo (`warm`): entram uma por vez, com o Tiro parado e sem dedo na tela.
const WARM_WAIT := 0.55  ## a animação de quem chamou acaba antes
const WARM_GAP := 0.2
var _warm: Array[StringName] = []
var _warm_in := 0.0
var allow_animaref := true
static var _portrait_bounds: Dictionary = {}
var _portrait_holder: Control
## O Tiro grande da aba Tiro (as lições esperam o carinho dele terminar).
static var home: PetAnimator
## Clipes do carinho: enquanto um deles toca, o Tiro ainda não levantou.
const PETTING_CLIPS := [&"roll_over", &"belly_rub", &"belly_kick", &"pet_head", &"pet_paw", &"wag_excited", &"belly_enter", &"belly_loop", &"belly_exit"]
## Quadros por segundo de cada animação.
const FPS := {
	&"idle_breathe": 6.0, &"head_tilt": 7.0, &"scratch": 8.0, &"yawn": 6.0, &"sniff": 7.0,
	&"stretch": 7.0, &"bark": 8.0, &"eat": 8.0, &"happy_jump": 9.0, &"shake_off": 10.0,
	&"sleep": 5.0, &"look_around": 7.0, &"chase_tail": 9.0, &"lick_paw": 7.0,
	&"give_paw": 7.0, &"wag_excited": 9.0, &"sad": 6.0, &"roll_over": 11.0,
	&"pet_head": 8.0, &"pet_paw": 9.0, &"belly_rub": 9.0, &"belly_kick": 10.0,
}
## Travessuras sorteadas quando ele está parado (peso maior = mais comum).
## Ação do jogador -> [animação, repetições].
const REACTIONS := {
	&"feed": [&"eat", 3], &"play": [&"happy_jump", 3], &"bathe": [&"shake_off", 3],
	&"pet": [&"wag_excited", 1],
	&"wish": [&"happy_jump", 2], &"brush": [&"wag_excited", 2],
}
## Reação ao paladar -> clipes depois de comer (o segundo, se houver, vem em seguida).
const TASTE_CLIPS := {
	"loved": [&"happy_jump"], "liked": [&"wag_excited"], "odd": [&"head_tilt", &"lick_paw"], "grimace": [&"shake_off"],
}
## Quanto carinho (segundos de dedo na barriga/cabeça) até ele rolar de barriga.
const ROLL_AFTER := 1.6
## Segundos de barriga para cima sem carinho até ele levantar.
const BELLY_IDLE := 4.0

## Roupas só experimentadas (loja): {lugar: id}, por cima das vestidas. Não muda o save.
var try_on: Dictionary = {}:
	set(value):
		try_on = value
		_show()
var _party_hat: TextureRect
var _puppy_bow: TextureRect
var _target: TextureRect
var _look: Dictionary = {}
var _clothes: Dictionary = {}
var _anchors: Dictionary = {}
var _clothes_cache: Dictionary = {}
## Só a instância da aba Tiro participa do teste; retratos ficam originais.
var allow_illustrated_puppy := false
## Prévia local de sprites externos; nulo mantém o animador normal.
var preview_texture: Texture2D
var _frames: Dictionary = {}  # nome -> Array[Texture2D]
var _clip: StringName = IDLE
var _frame := 0
var _clock := 0.0
var _loops_left := 0
var _reverse := false
var _next: StringName = &""
var _chain: Array[StringName] = []
var _taste: Array = []
var _fidget_in := 5.0
var _sleeping := false
var _sad := false
var _belly_up := false
var _belly_released := false
var _belly_timer := 0.0
var _stroke_time := 0.0  # carinho acumulado (sentado) para decidir rolar
var _stroke_age := 0.0   # tempo desde o último carinho


## Retrato vestido com recorte do canvas transparente; o Tiro continua legível em 64 px.
static func portrait(px: int = 64) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(px, px + 20)
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var target := TextureRect.new()
	target.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	target.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(target)
	var animator := PetAnimator.new()
	animator._portrait_holder = holder
	animator.allow_illustrated_puppy = not DogArt.home_clips().is_empty()
	holder.add_child(animator)
	animator.setup(target)
	animator.set_sleeping(GameState.dog.sleeping)
	return holder


func setup(target: TextureRect) -> void:
	_target = target
	_party_hat = TextureRect.new()
	_party_hat.name = "PartyHat"
	_party_hat.texture = load("res://assets/sprites/ui/album/prop_party_hat.png")
	_party_hat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_party_hat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_party_hat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_party_hat.z_index = 2
	target.add_child(_party_hat)
	_puppy_bow = UiKit.icon(UiKit.ui_icon("outfit_yellow_bow"), 24)
	_puppy_bow.name = "PuppyBow"
	target.add_child(_puppy_bow)
	_anchors = JSON.parse_string(FileAccess.get_file_as_string(DIR + "overlay_anchors.json"))
	for slot: String in ["body", "neck", "head"]:
		var layer := TextureRect.new()
		layer.name = "Outfit_" + slot
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = target.stretch_mode
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		target.add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_clothes[slot] = layer
	Events.state_changed.connect(_refresh_look)
	Events.grew.connect(_on_grew)
	_refresh_look()
	Events.dog_action.connect(react)
	Events.taste_reacted.connect(func(_item: String, reaction: String) -> void: _taste = TASTE_CLIPS.get(reaction, []).duplicate())
	_show()


func _on_grew(_phase: String) -> void:
	_refresh_look()


func _refresh_look() -> void:
	var look := GameState.dog_look()
	var clips := DogArt.home_clips()
	if _look.get("body", "") != look.body or _set != clips:
		_set = clips
		_animaref_frames.clear()
		_animaref_used.clear()
		if _clip in CARE_SEQUENCE:
			_clip = SLEEP if _sleeping and (_clip in SLEEP_SEQUENCE or _clip in BELLY_SEQUENCE) else IDLE
			_belly_up = false
			_chain.clear()
		_look = look
		_frames.clear()
		_clothes_cache.clear()
		for clip: StringName in FPS:
			if not _animaref_enabled() or _look.body == "puppy": _load_clip(clip)
		_frame = 0
	else:
		_look = look
	DogLook.tint(_target)
	_show()


func _load_clip(clip: StringName) -> void:
	if _look.get("body", "") == "puppy":
		_frames[clip] = [DogLook.pose_texture("puppy")]
		return
	var folder := str(_look.dir_pet)
	var resolved := str(_look.clip_fallback.get(str(clip), str(clip)))
	var list: Array[Texture2D] = []
	var index := 0
	while ResourceLoader.exists("%s%s/frame_%02d.png" % [folder, resolved, index]):
		list.append(load("%s%s/frame_%02d.png" % [folder, resolved, index]))
		index += 1
	_frames[clip] = list


## `settled`: já dormia quando a tela abriu, então aparece deitado, sem a cena de deitar.
func set_sleeping(value: bool, settled := false) -> void:
	if value == _sleeping:
		return
	_sleeping = value
	_care_next = &""
	if _clip in CARE_SEQUENCE: _chain.clear()
	_belly_up = false
	_next = &""
	if _clip in BELLY_SEQUENCE and _belly_available():
		# Finish standing up before changing to the seated sleep entrance.
		if _clip == &"belly_loop": _play(&"belly_exit", 1)
		return
	if _sleep_available():
		# Finish the current transition before honoring a rapid toggle.
		# This preserves pose continuity instead of restarting another clip.
		if _clip in [&"sleep_enter", &"sleep_exit"]: return
		if value:
			_play(&"sleep_loop" if settled else &"sleep_enter", 1)
		elif _clip == &"sleep_loop":
			_play(&"sleep_exit", 1)
		else:
			_play(IDLE, 1)
		return
	if _animaref_enabled():
		_play(IDLE, 1)
		return
	_play(SLEEP if value else IDLE, 1)
	if not value:
		_fidget_in = 3.0


## Triste (necessidade baixa): as travessuras passam a ser carinhas tristes.
func set_sad(value: bool) -> void:
	_sad = value


## Ainda no meio do carinho (de barriga para cima, rolando ou abanando)?
func petting() -> bool:
	return _belly_up or not _chain.is_empty() or _next != &"" or _clip in PETTING_CLIPS


static func home_petting() -> bool:
	return is_instance_valid(home) and home.is_inside_tree() and home.petting()


const CARE_WINDOW := 8000  # só espera logo depois de um cuidado de verdade
const CARE_CLIPS := [&"eat_enter", &"eat_loop", &"eat_exit", &"bath", &"play_ball", &"eat", &"happy_jump", &"shake_off"]

const CARES := [&"feed", &"bathe", &"play"]

var _care_started := -100000
var _care: StringName = &""       ## o cuidado que ele está curtindo agora ("" = nenhum)
var _care_next: StringName = &""  ## outro cuidado dado no meio: ele termina este e curte o outro em seguida

## Ainda no meio de um cuidado que o jogador acabou de dar (comendo, no banho, brincando ou no carinho)?
func caring() -> bool:
	if _care != &"" or _care_next != &"": return true
	if Time.get_ticks_msec() - _care_started > CARE_WINDOW: return false
	return petting() or _clip in CARE_CLIPS


## Quanto falta (s) para ele terminar de curtir o cuidado, já contando o que vem em seguida (0 = nada tocando).
func care_left() -> float:
	if _care == &"": return _care_seconds(_care_next)
	var left := _seconds_from(_clip, _frame) - _clock + maxi(_loops_left - 1, 0) * _seconds_from(_clip, 0)
	for clip: StringName in _chain: left += _seconds_from(clip, 0)
	return maxf(left, 0.01) + _care_seconds(_care_next)


func _care_seconds(action: StringName) -> float:
	var total := 0.0
	for clip: StringName in {&"feed": FEEDING, &"bathe": [&"bath"], &"play": [&"play_ball"]}.get(action, []): total += _seconds_from(clip, 0)
	return total


## Duração de um clipe a partir de um quadro.
func _seconds_from(clip: StringName, frame: int) -> float:
	if _animaref_enabled():
		var total := 0.0
		for i in range(frame, _beats(clip)): total += _beat(clip, i)
		return total
	return maxi((_frames.get(clip, []) as Array).size() - frame, 0) / float(FPS.get(clip, 6.0))


## O Tiro da tela inicial ainda está curtindo um cuidado (ou a bolinha ainda está voando até ele).
static func home_caring() -> bool:
	if not (is_instance_valid(home) and home.is_inside_tree()):
		return false
	var screen := home.get_parent() as CanvasItem
	if screen != null and not screen.is_visible_in_tree():
		return false
	return home.caring() or home.get_tree().root.find_child("ThrownBall", true, false) != null


func play_lesson_pose(clip: StringName) -> void:
	_next = &""
	_chain.clear()
	_belly_up = false
	_belly_released = true
	_play(clip, 1)


func react(action: StringName) -> void:
	if action in [&"feed", &"bathe", &"play", &"pet"]:
		_care_started = Time.get_ticks_msec()
	if action in CARES and not _sleeping and action != _care and (_care != &"" or _belly_up or _clip in BELLY_SEQUENCE):
		_care_next = action  # nada se perde: ele termina o que está fazendo e curte este em seguida
		end_stroke()
		return
	if _clip in CARE_SEQUENCE: return
	for id: String in Database.progression.tricks:
		if action == StringName(Database.progression.tricks[id].animation) and not _sleeping:
			_belly_up = false
			_next = &""
			_play(action, 1)
			return
	if _sleeping or _belly_up or not REACTIONS.has(action):
		return
	if action == &"pet" and _clip != IDLE:
		return  # o carinho com o dedo já está animando
	if action in CARES: _care = action
	if action == &"pet" and _reaction_available(&"pet_head"):
		_chain.clear()
		_play(&"pet_head", 1)
		return
	if action == &"bathe" and _bath_available():
		_chain.clear()
		_next = &""
		_play(&"bath", 1)
		return
	if action == &"play" and _ball_available():
		_chain.clear()
		_next = &""
		_play(&"play_ball", 1)
		return
	if action == &"feed" and _feeding_available():
		_next = &""
		_chain.assign([&"eat_loop", &"eat_exit"])
		# The new sequence includes its own satisfied return to idle.
		# Taste discovery/feedback remains handled by the gameplay and UI.
		_taste.clear()
		_play(&"eat_enter", 1)
		return
	if _animaref_enabled() and action in [&"feed", &"bathe", &"play"]:
		_chain.clear()
		_next = &""
		_play(StringName(_set.get("reactions", {}).get(str(action), str(IDLE))), 1)
		return
	var info: Array = REACTIONS[action]
	_play(info[0], info[1])
	_chain.clear()
	if action == &"feed":
		for clip: StringName in _taste: _chain.append(clip)
	_taste = []


## Escovando: balança o rabo enquanto o dedo passa pelas costas.
func scrub() -> void:
	if _sleeping or _belly_up or _clip != IDLE:
		return
	_play(&"wag_excited", 1)


## Lugar favorito acariciado: rola de barriga para cima na hora.
func love() -> void:
	if _sleeping or _belly_up or _clip == ROLL or _clip in CARE_SEQUENCE:
		return
	_stroke_time = 0.0
	if _belly_available():
		_next = &""
		_belly_released = false
		_chain.clear()
		_play(&"belly_enter", 1)
		return
	if _animaref_enabled():
		_chain.clear()
		_next = &""
		_play(&"pet_head", 1)
		return
	_next = &"belly_rub"
	if _clip == &"pet_head" and _reaction_available(&"pet_head"):
		# Finish the illustrated head reaction before offering the belly.
		_chain.assign([ROLL])
		return
	_play(ROLL, 1)


## Carinho com o dedo. `zone`: &"head", &"belly" ou &"paw"; `seconds` = tempo desde o último aviso.
func stroke(zone: StringName, seconds: float) -> void:
	if _sleeping: return
	if _clip == &"belly_enter":
		_belly_released = false
		return
	if _clip == &"belly_loop":
		_belly_released = false
		_stroke_age = 0.0
		_belly_up = true
		_belly_timer = BELLY_IDLE
		return
	if _clip in CARE_SEQUENCE:
		return
	_stroke_age = 0.0
	if _belly_up:
		_belly_timer = BELLY_IDLE
		return
	if _clip == ROLL or _clip == &"eat" or _clip == &"shake_off":
		return
	if zone == &"belly" and _belly_available():
		love()
		return
	_stroke_time += seconds
	var wants_roll := zone == &"belly" and _stroke_time > ROLL_AFTER * 0.5
	wants_roll = wants_roll or (zone == &"head" and _stroke_time > ROLL_AFTER * 3.0 and randf() < 0.5)
	if wants_roll:
		love()
		return
	var clip: StringName = {&"head": &"pet_head", &"belly": &"wag_excited", &"paw": &"pet_paw"}.get(zone, IDLE)
	if _clip == _stand_in(clip):
		_loops_left = maxi(_loops_left, 1)  # continua enquanto houver carinho
	else:
		_play(clip, 1)


## Soltar encerra o carinho; a saída espera a borda do movimento atual.
func end_stroke() -> void:
	_stroke_time = 0.0
	if _clip in BELLY_SEQUENCE:
		_belly_released = true
		_belly_up = false
		_belly_timer = 0.0


## Toca `clip` `loops` vezes e depois volta ao descanso (ou segue para `_next`).
func _play(clip: StringName, loops: int, reverse := false) -> void:
	if _animaref_enabled():
		if clip == ROLL and reverse:
			clip = &"belly_exit"
			reverse = false
		else:
			clip = _stand_in(clip)
		if not _has_clip(clip) or not _reaction_available(clip): clip = IDLE
	_clip = clip
	if clip not in CARE_CLIPS and _chain.is_empty(): _care = &""
	_frame = 0
	_clock = 0.0
	_loops_left = loops
	_reverse = reverse
	_show()


func _process(delta: float) -> void:
	if preview_texture != null:
		_show()
		return
	if _target == null:
		return
	if _clip in SLEEP_SEQUENCE and not _sleep_available():
		_play(SLEEP if _sleeping else IDLE, 1)
		return
	if _clip in BELLY_SEQUENCE and not _belly_available():
		_belly_up = false
		_chain.clear()
		_next = &""
		_play(SLEEP if _sleeping else IDLE, 1)
		return
	_stroke_age += delta
	if _stroke_age > 2.0:
		_stroke_time = 0.0
	if _belly_up:
		_belly_timer -= delta
		if _belly_timer <= 0.0 and _clip != ROLL:
			_belly_up = false
			if _clip != &"belly_loop":
				_play(ROLL, 1, true)  # levanta (rola de volta)
				return
	var list: Array = _clip_frames()
	var resting := _clip == IDLE
	if resting and _care_next != &"":
		var next_care := _care_next
		_care_next = &""
		react(next_care)
		return
	if resting and not _warm.is_empty():
		_warm_next(delta)
	if resting and not _sleeping:
		_fidget_in -= delta
		if _fidget_in <= 0.0 and (not _uses_animaref() or _frame == 0):
			_fidget_in = _fidget_delay()
			_play(_pick_fidget(), 1)
			return
	if _clip == SLEEP and _frame >= list.size() - 1:
		if not _sleeping:
			_fidget_in -= delta
			if _fidget_in <= 0: _finish_clip()
		return  # dormindo: segura o último quadro
	_clock += delta
	var step: float = _frame_seconds()
	while _clock >= step:
		_clock -= step
		_frame += 1
		if _frame >= list.size():
			_frame = 0
			if resting or (_clip == &"sleep_loop" and _sleeping) or (_clip == &"belly_loop" and _belly_up):
				continue
			if _clip == SLEEP:
				_frame = list.size() - 1
				break
			if _belly_up and _clip != ROLL:
				_play(&"belly_kick" if _clip == &"belly_rub" and randf() < 0.5 else &"belly_rub", 1)
				return
			_loops_left -= 1
			if _loops_left <= 0:
				_finish_clip()
				return
		step = _frame_seconds()
	_show()


func _finish_clip() -> void:
	if _clip in BELLY_SEQUENCE:
		if _clip == &"belly_enter":
			if _sleeping or _belly_released:
				_play(&"belly_exit", 1)
			else:
				_belly_up = true
				_belly_timer = BELLY_IDLE
				_play(&"belly_loop", 1)
		elif _clip == &"belly_loop":
			_play(&"belly_loop" if _belly_up and not _sleeping else &"belly_exit", 1)
		else:
			_belly_up = false
			_play((&"sleep_enter" if _sleep_available() else SLEEP) if _sleeping else IDLE, 1)
			_fidget_in = _fidget_delay()
		return
	if _clip in SLEEP_SEQUENCE:
		if _clip == &"sleep_enter":
			_play(&"sleep_loop" if _sleeping else &"sleep_exit", 1)
		elif _clip == &"sleep_loop":
			_play(&"sleep_loop" if _sleeping else &"sleep_exit", 1)
		elif _sleeping:
			_play(&"sleep_enter", 1)
		else:
			_play(IDLE, 1)
			_fidget_in = _fidget_delay()
		return
	if not _chain.is_empty():
		_play(_chain.pop_front(), 1)
		return
	if _next != &"":
		var clip := _next
		_next = &""
		if clip == &"belly_rub":
			_belly_up = true
			_belly_timer = BELLY_IDLE
		_play(clip, 1)
		return
	_play(IDLE, 1)
	_fidget_in = _fidget_delay()


func _pick_fidget() -> StringName:
	if _uses_animaref():
		if _sad and _reaction_available(&"sad") and randf() < 0.6:
			return &"sad"
		var choices: Array[StringName] = [&"head_tilt", &"close_eyes"]
		if _reaction_available(&"lick_paw"): choices.append(&"lick_paw")
		return choices.pick_random()
	if _sad and randf() < 0.6:
		return &"sad"
	var weights: Dictionary = PersonalityRules.behavior(GameState.growth).fidgets
	var total := 0.0
	for clip: String in weights: total += float(weights[clip])
	var roll := randf() * total
	for clip: String in weights:
		roll -= float(weights[clip])
		if roll < 0:
			if clip == "sleep": _fidget_in = float(Database.growth.behaviors.short_sleep_seconds)
			return StringName(clip)
	return &"head_tilt"


func _show() -> void:
	if _target == null:
		return
	_puppy_bow.hide()
	if _portrait_holder != null and _look.get("body", "") == "puppy":
		_target.texture = DogLook.pose_texture("puppy")
		_target.material = null
		_target.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_party_hat.hide()
		for layer: TextureRect in _clothes.values(): layer.hide()
		_fit_portrait([_target.texture])
		return
	if preview_texture != null:
		_target.texture = preview_texture
		_target.material = null
		_target.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_party_hat.hide()
		for layer: TextureRect in _clothes.values(): layer.hide()
		return
	_party_hat.visible = not _animaref_enabled() and GameState.tiro_party() and _clip in [IDLE, &"head_tilt", &"wag_excited"]
	_party_hat.size = _target.size * Vector2(0.24, 0.28)
	_party_hat.position = _target.size * Vector2(0.38, 0.10)
	var list: Array = _clip_frames()
	var external: bool = _animaref_enabled() and not list.is_empty()
	if list.is_empty():
		return
	if external:
		_target.material = null
		_target.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		if _target.material == null: DogLook.tint(_target)
		_target.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var index := mini(_frame, list.size() - 1)
	_target.texture = list[list.size() - 1 - index if _reverse else index]
	_fit_portrait(list)
	if external and _set.is_empty() and _clip == IDLE and str(GameState.progress.equipped.head) == "yellow_bow":
		var canvas: Vector2 = _target.texture.get_size()
		var fit := canvas * minf(_target.size.x / canvas.x, _target.size.y / canvas.y)
		_puppy_bow.size = Vector2.ONE * 24.0 * fit.y / 284.0
		_puppy_bow.position = (_target.size - fit) * 0.5 + fit * Vector2(0.41, 0.26) - _puppy_bow.size * 0.5
		_puppy_bow.show()
	var drawn := list.size() - 1 - index if _reverse else index
	if external and not _set.is_empty():
		_dress(drawn)
		return
	for slot: String in _clothes:
		var layer: TextureRect = _clothes[slot]
		if layer.material != null:
			layer.material = null
			layer.pivot_offset = Vector2.ZERO
			layer.rotation = 0.0
			layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var id := str(try_on.get(slot, GameState.progress.equipped.get(slot, "")))
		var path := str(Database.collections.get(id, {}).get("overlay", ""))
		layer.visible = not external and _look.body != "puppy" and path != "" and str(_clip) in Database.collections.get(id, {}).get("show_in", _anchors.get("show_in", []))
		if slot == "head" and GameState.tiro_party(): layer.visible = false
		if not layer.visible:
			continue
		var variant := DIR + "overlays/%s/%s/frame_%02d.png" % [id, _clip, drawn]
		if ResourceLoader.exists(variant):
			path = variant
		if not _clothes_cache.has(path):
			if _clothes_cache.size() >= CLOTHES_CACHE_LIMIT:
				_clothes_cache.erase(_clothes_cache.keys().front())
			_clothes_cache[path] = load(path)
		layer.texture = _clothes_cache[path]
		var anchor: Dictionary = _anchors.get("bodies", {}).get(str(_look.body), {}).get(str(_clip), {}).get(slot, {})
		layer.scale = Vector2.ONE * float(anchor.get("scale", 1.0))
		var offset: Array = anchor.get("offset", [0, 0])
		# Âncoras expressas no canvas 256×216, independentes do tamanho da tela.
		layer.position = Vector2(float(offset[0]), float(offset[1])) * _target.size / Vector2(256, 216)


## Roupas da home ilustrada: cada peça é um desenho só, presa à cabeça, ao pescoço ou ao peito deste quadro. Anda e gira junto,
## nunca estica. Deitado de barriga para cima a roupa de corpo não aparece (não há o desenho dela assim).
func _dress(drawn: int) -> void:
	var wear := DogArt.home_wear()
	var clip: Dictionary = wear.get("clips", {}).get(str(_clip), {})
	if clip.has("same"): clip = wear.clips[clip.same]
	var points: Array = clip.get("points", [])
	var order: Array = _set.clips.get(str(_clip), {}).get("order", [])
	var at := int(order[mini(drawn, order.size() - 1)]) if not order.is_empty() else 0
	var canvas: Vector2 = Vector2(wear.canvas[0], wear.canvas[1]) if wear.has("canvas") else Vector2.ONE
	var zoom := minf(_target.size.x / canvas.x, _target.size.y / canvas.y)
	var corner := (_target.size - canvas * zoom) * 0.5
	for slot: String in _clothes:
		var layer: TextureRect = _clothes[slot]
		var id := str(try_on.get(slot, GameState.progress.equipped.get(slot, "")))
		if slot == "head" and GameState.tiro_party(): id = "party_hat"
		var item: Dictionary = wear.get("items", {}).get(id, {})
		var spot: Variant = points[at].get(item.part) if not item.is_empty() and at < points.size() else null
		layer.visible = spot != null
		if spot == null: continue
		var path := str(wear.dir) + id + ".png"
		if not _clothes_cache.has(path): _clothes_cache[path] = load(path)
		var paint := layer.material as ShaderMaterial
		if paint == null:
			paint = ShaderMaterial.new()
			paint.shader = WEAR_SHADER
			paint.set_shader_parameter("area", Vector4(wear.over_area[0], wear.over_area[1], wear.over_area[2] - wear.over_area[0], wear.over_area[3] - wear.over_area[1]))
			layer.material = paint
			layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			layer.set_anchors_preset(Control.PRESET_TOP_LEFT)
		layer.texture = _clothes_cache[path]
		layer.size = layer.texture.get_size()
		var hub := Vector2(item.hub[0], item.hub[1])
		var big := float(item.k) * float(spot[3])
		var angle := deg_to_rad(float(spot[2]))
		layer.pivot_offset = hub
		layer.scale = Vector2.ONE * big * zoom
		layer.rotation = angle
		layer.position = corner + Vector2(spot[0], spot[1]) * zoom - hub
		var masked: bool = item.part != "head" and clip.has("over")
		paint.set_shader_parameter("masked", masked)
		if masked:
			var over := str(wear.dir) + str(clip.over) + ".png"
			if not _clothes_cache.has(over): _clothes_cache[over] = load(over)
			paint.set_shader_parameter("over", _clothes_cache[over])
			paint.set_shader_parameter("hub", hub)
			paint.set_shader_parameter("place", Vector4(spot[0], spot[1], cos(angle) * big, sin(angle) * big))
			paint.set_shader_parameter("cell", Vector4(at % int(clip.columns), at / int(clip.columns), int(clip.columns), int(clip.rows)))


## Usa a união dos quadros do clipe: cabe inteiro sem oscilar a cada quadro.
## O canvas varia entre corpos/poses; o recorte antigo pressupunha o adulto em pé.
func _fit_portrait(frames: Array) -> void:
	if _portrait_holder == null: return
	var key := str(_look.dir_pet) + str(_clip)
	if _look.get("body", "") == "puppy": key = "puppy_reference_portrait"
	if _animaref_enabled() and not _set.is_empty():
		# Sentado, com espaço para o chapéu: o mesmo recorte em todos os clipes.
		key = "home_" + str(_set.dir)
		var tall: Vector2 = _target.texture.get_size()
		_portrait_bounds[key] = Rect2(tall * Vector2(0.27, 0.08), tall * Vector2(0.47, 0.79))
	if not _portrait_bounds.has(key):
		var bounds := Rect2()
		for texture: Texture2D in frames:
			var used := Rect2(texture.get_image().get_used_rect())
			if used.has_area(): bounds = bounds.merge(used) if bounds.has_area() else used
		_portrait_bounds[key] = bounds
	var bounds: Rect2 = _portrait_bounds[key]
	if not bounds.has_area(): return
	var area := _portrait_holder.custom_minimum_size
	var factor := minf((area.x - 8.0) / bounds.size.x, (area.y - 8.0) / bounds.size.y)
	_target.size = _target.texture.get_size() * factor
	_target.position = (area - bounds.size * factor) * 0.5 - bounds.position * factor
	_party_hat.size = _target.size * Vector2(0.24, 0.28)
	_party_hat.position = _target.size * Vector2(0.38, 0.10)


func _fidget_delay() -> float:
	if _uses_animaref(): return randf_range(9.0, 16.0)
	var seconds: Array = PersonalityRules.behavior(GameState.growth).idle_seconds
	return randf_range(float(seconds[0]), float(seconds[1]))


func _uses_animaref() -> bool:
	return _animaref_enabled() and _has_clip(_clip)


func _animaref_enabled() -> bool:
	return allow_animaref and allow_illustrated_puppy and (_look.get("body", "") == "puppy" or not _set.is_empty())


## As animações ilustradas vêm da ficha da fase (`_set`) ou, no filhote, do Animaref.
func _has_clip(clip: StringName) -> bool:
	return ANIMAREF.CLIPS.has(clip) if _set.is_empty() else _set.clips.has(str(clip))


func _beats(clip: StringName) -> int:
	return (ANIMAREF.CLIPS.get(clip, []) as Array).size() if _set.is_empty() else (_set.clips.get(str(clip), {}).get("order", []) as Array).size()


func _beat(clip: StringName, frame: int) -> float:
	return float(ANIMAREF.CLIPS[clip][frame]) if _set.is_empty() else float(_set.clips[str(clip)].seconds)


## O clipe que toca no lugar deste quando a fase não tem o desenho dele.
func _stand_in(clip: StringName) -> StringName:
	if not _animaref_enabled(): return clip
	return StringName(_set.get("aliases", {}).get(str(clip), str(PUPPY_ALIASES.get(clip, clip))))


func _sheet_path(clip: StringName) -> String:
	return str(_set.dir) + str(_set.clips[str(clip)].sheet) + ".png"


func _sheet_frames(clip: StringName) -> Array[Texture2D]:
	if _set.is_empty(): return ANIMAREF.frames(clip)
	var result: Array[Texture2D] = []
	if not _animaref_has(clip): return result
	var info: Dictionary = _set.clips[str(clip)]
	var sheet: Texture2D = load(_sheet_path(clip))
	var cell := Vector2(info.cell[0], info.cell[1])
	for i: int in info.order:
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(Vector2(i % int(info.columns), i / int(info.columns)) * cell, cell)
		frame.margin = Rect2(Vector2(info.at[0], info.at[1]), Vector2(info.canvas[0], info.canvas[1]) - cell)
		frame.filter_clip = true
		result.append(frame)
	return result


func _clip_frames() -> Array:
	if _animaref_enabled():
		var frames := _animaref_load(_clip)
		if not frames.is_empty(): return frames
		frames = _animaref_load(IDLE)
		if not frames.is_empty(): return frames
		return [DogLook.pose_texture(str(_look.body))]
	return _frames.get(_clip, _frames.get(IDLE, []))


## Carrega a folha do clipe só quando ele toca. Cada folha ocupa 18–32 MB na
## memória; no celular guardar todas derruba a aba. Ficam a idle, o clipe atual
## e os ANIMAREF_KEEP usados mais recentemente (cobre a refeição de 3 partes).
func _animaref_load(clip: StringName) -> Array:
	if not _animaref_frames.has(clip):
		_animaref_frames[clip] = _sheet_frames(clip)
	_animaref_used.erase(clip)
	_animaref_used.append(clip)
	var keep: Array[StringName] = [IDLE, _clip, clip]
	for index: int in range(_animaref_used.size() - 1, -1, -1):
		if keep.size() >= ANIMAREF_KEEP + 3: break
		if _animaref_used[index] not in keep: keep.append(_animaref_used[index])
	for cached: StringName in _animaref_frames.keys():
		if cached not in keep and not _animaref_frames[cached].is_empty():
			_animaref_frames.erase(cached)
			_animaref_used.erase(cached)
	return _animaref_frames[clip]


## Cada folha custa um engasgo ao carregar: a de um cuidado que está para acontecer entra antes do gesto. Vale o mesmo
## limite de memória das outras.
func warm(clips: Array) -> void:
	_warm.clear()
	if not _animaref_enabled():
		return
	for clip: StringName in clips:
		if _has_clip(clip) and not _animaref_frames.has(clip):
			_warm.append(clip)
	_warm_in = WARM_WAIT


func _warm_next(delta: float) -> void:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or not _target.is_visible_in_tree():
		return
	_warm_in -= delta
	if _warm_in > 0.0:
		return
	_warm_in = WARM_GAP
	_animaref_load(_warm.pop_front())


## Escondido (outra aba ou minijogo de tela cheia por cima): ficam só a idle e o clipe atual.
## As outras folhas (10–17 MB cada) voltam sozinhas quando o clipe tocar de novo.
func drop_hidden_clips() -> void:
	for cached: StringName in _animaref_frames.keys():
		if cached != IDLE and cached != _clip and not _animaref_frames[cached].is_empty():
			_animaref_frames.erase(cached)
			_animaref_used.erase(cached)


## Existe e é válido, sem carregar a folha (checagens de disponibilidade).
func _animaref_has(clip: StringName) -> bool:
	if _animaref_frames.has(clip): return not _animaref_frames[clip].is_empty()
	return ANIMAREF.exists(clip) if _set.is_empty() else _has_clip(clip) and ResourceLoader.exists(_sheet_path(clip))


func _frame_seconds() -> float:
	if _animaref_enabled():
		var clip: StringName = _clip if _animaref_has(_clip) else IDLE
		return _beat(clip, mini(_frame, _beats(clip) - 1))
	return 1.0 / float(FPS.get(_clip, 6.0))


func _animaref_group(clips: Array) -> bool:
	if not _animaref_enabled(): return false
	for clip: StringName in clips:
		if not _animaref_has(clip): return false
	return true


func _feeding_available() -> bool:
	return _animaref_group(FEEDING)


func _bath_available() -> bool:
	return _animaref_group([&"bath"])


func _ball_available() -> bool:
	return _animaref_group([&"play_ball"])


func _sleep_available() -> bool:
	return _animaref_group(SLEEP_SEQUENCE)


func _reaction_available(clip: StringName) -> bool:
	return _animaref_group([clip])


func _belly_available() -> bool:
	return _animaref_group(BELLY_SEQUENCE)
