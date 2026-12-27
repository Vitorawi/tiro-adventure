class_name NpcWorld
extends Node2D
## Personagem (NPC) pequeno no Mundo: passeia sozinho perto de casa pelo piso da sala
## (mesma grade de caminho do Tiro) e mostra um balão sobre a cabeça:
##   "!" amarelo = passo novo ainda não conversado;  "✓" verde = missão pronta para receber.
## Tocar abre a conversa (RoomView → Places.open_npc). A origem do nó fica nos pés.
##
## Sprites (PixelLab) em npcs.json → "sprite_dir":
##   rotations/<direção>.png        pose parada por direção
##   walk/<direção>/frame_XX.png    caminhada (opcional)
##
## Em sala com `iso_figures` (a Casa), quem tem `npcs.json → iso` ({body, height, speed}) é desenhado: gente quadro a
## quadro (`IsoPerson`), outros corpos pelo boneco `IsoFigure`; a visita de um amigo usa `IsoFriend`. Sem corpo ilustrado,
## segue o sprite.

const MIRROR := { "west": "east", "east": "west" }
## Distância máxima (px da sala) que o NPC se afasta do ponto de casa.
const ROAM_RADIUS := 140.0
## "follow": distância máxima (px da sala) do personagem que ele acompanha.
const FOLLOW_RADIUS := 40.0
const SPEED := 40.0
## Velocidade em que a animação das pernas toca no ritmo original.
const PAW_SPEED := 55.0
const SHADOW_RADIUS := 15.0
const SHADOW_COLOR := Color(0.12, 0.05, 0.02, 0.45)
## Tamanho do corpo do sprite em unidades de sala (com dog_scale 1,35).
const SPRITE_BODY := Vector2(44.0, 112.0)
## Boneco: largura em fração da altura (amigo cachorro e gente) e folga do toque.
const DOG_WIDE := 0.72
const PERSON_WIDE := 0.36
const TOUCH_SLACK := 6.0
const CROWN_FOLLOW := 12.0
## Gestos da Laís (só visuais): aceno e carinho no Tiro parado por perto.
const WAVE_SECONDS := 1.2
const CARESS_SECONDS := 2.5
## Ela chama o Tiro de até `CARESS_CALL`, para ao lado (`CARESS_SIDE`) e só agacha a até `CARESS_REACH`.
const CARESS_CALL := 260.0
const CARESS_SIDE := 44.0
const CARESS_REACH := 60.0
const CARESS_CHANCE := 0.25
const CARESS_COOLDOWN := 40.0
## Andando até ele, chega antes de ele desistir de esperar.
const CARESS_ARRIVE := 4.0
const CARESS_SPEED_MAX := 95.0

var npc_id := ""
var friend_id := ""
var friend_visit := false
var room: RoomView
var home := Vector2.ZERO

## Movimento (posição, velocidade, lado) para quem desenha o personagem.
var mover := WalkMover.new()
var _facing := "south"
var _action := "idle"
var _sprite: AnimatedSprite2D
var _figure: Node2D  # IsoPerson, IsoFigure ou IsoFriend (visita)
var _figure_height := 0.0  # altura em pé, unidades de sala
## Segue o topo da cabeça: selo e petisco são filhos dele.
var _crown: Node2D
var _gesture := ""
var _gesture_left := 0.0
var _talks := 0
var _caressing := false
var _caress_rest := 0.0  # espera até o próximo carinho
var _walk_token := 0
var _stroll := SPEED  # velocidade de passeio (`iso.speed`)
var _speed := SPEED
var _badge_seen := false
const BADGE_PX := 38.0
## Selo sobre a cabeça: Node2D com a arte de madeira (! vermelho = passo novo, medalha verde = pronto).
var _badge: Node2D
var _badge_art: Sprite2D
var _badge_state := ""
var _feet := 26.0
var _hopping := false
var _snack: Sprite2D


func _ready() -> void:
	if room != null and room.iso_figures():
		_build_figure()
	if _figure == null:
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = _build_frames()
		add_child(_sprite)
		_sprite.position = Vector2(0.0, -_feet)
	_crown = Node2D.new()
	_crown.name = "Crown"
	_crown.position = _crown_target()
	add_child(_crown)
	_talks = GameState.progress.stat("talk:" + npc_id) if npc_id != "" else 0
	_badge = Node2D.new()
	_badge.position = Vector2(0.0, -24.0)
	_badge_art = Sprite2D.new()
	_badge_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_badge.add_child(_badge_art)
	_crown.add_child(_badge)
	_snack = Sprite2D.new()
	_snack.position = Vector2(0, -22.0)
	_crown.add_child(_snack)
	var bounce := _badge.create_tween().set_loops()
	bounce.tween_property(_badge, "position:y", _badge.position.y - 6.0, 0.4).set_trans(Tween.TRANS_SINE)
	bounce.tween_property(_badge, "position:y", _badge.position.y, 0.4).set_trans(Tween.TRANS_SINE)
	Events.state_changed.connect(_refresh_badge)
	_refresh_badge()
	if room != null:
		room.visibility_changed.connect(func() -> void:
			if _badge_stale and room.is_visible_in_tree(): _refresh_badge())
	_play("idle", "south")
	_brain()


func _build_figure() -> void:
	if friend_id != "":
		if not IsoFriend.HEIGHTS.has(friend_id):
			return
		_figure = IsoFriend.new()
		add_child(_figure)
		_figure.call("setup", friend_id)
		_figure_height = float(_figure.call("height")) * scale.y / RoomView.HOME_SCALE
	else:
		var spec: Dictionary = Database.npcs.get(npc_id, {}).get("iso", {})
		var body := str(spec.get("body", ""))
		if IsoPerson.has_body(body):
			_figure = IsoPerson.new()
		elif IsoFigure.has_body(body):
			_figure = IsoFigure.new()
		else:
			return
		_stroll = float(spec.get("speed", SPEED))
		_speed = _stroll
		add_child(_figure)
		_figure.call("setup", body)
		_figure_height = float(spec.height) * scale.y / RoomView.HOME_SCALE
	_figure.set("floor_squash", room.floor_squash())
	_figure.call("set_height", _figure_height / maxf(scale.y, 0.01))
	_figure.call("advance", 0.0)


## Largura e altura do corpo em pé, em unidades de sala.
func body_size() -> Vector2:
	if _figure != null:
		return Vector2(_figure_height * (DOG_WIDE if friend_id != "" else PERSON_WIDE), _figure_height)
	return SPRITE_BODY * scale.x / RoomView.HOME_SCALE


func _crown_target() -> Vector2:
	if _figure != null:
		return _figure.position + (_figure.call("head_top") as Vector2)
	return Vector2(0.0, -_feet * 2.0)


func _draw() -> void:
	if _figure != null:
		return  # o boneco tem a própria sombra
	draw_set_transform(Vector2(0.0, -1.0), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, SHADOW_RADIUS, SHADOW_COLOR, true, -1.0, false)
	draw_set_transform(Vector2.ZERO)


## Área de toque em volta do personagem (coordenadas da sala).
func hit_test(point: Vector2) -> bool:
	if _figure != null:
		var body := body_size()
		return Rect2(position - Vector2(body.x / 2.0, body.y), body).grow(TOUCH_SLACK).has_point(point)
	return Rect2(Vector2(-22.0, -_feet * 2.0 - 6.0), Vector2(44.0, _feet * 2.0 + 10.0)).has_point((point - position) / scale)


## Tem selo ("!", ✓ ou segredo)? Então o toque é dele mesmo na frente de um móvel.
func has_badge() -> bool:
	return _badge.visible


## Parado, vira para um ponto da sala.
func face_point(target: Vector2) -> void:
	if mover.active():
		return
	mover.face_towards(position, target)
	_facing = mover.cardinal_facing
	_play(_action, _facing)


## Ponto acima da cabeça (para a seta do "Ir").
func head_point() -> Vector2:
	return position + (_crown_target() + Vector2(0.0, -4.0)) * scale


var _badge_stale := false


func _refresh_badge() -> void:
	var perf := PerfRecorder.begin()
	_refresh_badge_inner()
	PerfRecorder.end("npc.refresh_badge", perf)


func _refresh_badge_inner() -> void:
	# Sala escondida (outro mundo ou outra aba): o selo se atualiza quando ela reaparecer.
	if room != null and is_inside_tree() and not room.is_visible_in_tree():
		_badge_stale = true
		return
	_badge_stale = false
	if friend_id != "" and GameState.friend_unlocked(friend_id):
		_set_badge("ready" if friend_visit else "")
		UiKit.fit_sprite(_snack, Database.item_icon(GameState.friend_like_item(friend_id)), 32.0)
		_snack.visible = not friend_visit and str(GameState.friend_state.entry(friend_id).last_window) != GameState.friend_window()
		return
	_snack.visible = false
	_set_badge(Places.npc_badge(npc_id))


## Troca a arte do selo: medalha verde (pronto) ou "!" vermelho de madeira (passo novo); vazio esconde.
func _set_badge(state: String) -> void:
	# Selo novo (ou um toque, que conta a conversa): a Laís acena.
	var talks := GameState.progress.stat("talk:" + npc_id) if npc_id != "" else 0
	if _badge_seen and ((state != "" and state != _badge_state) or talks > _talks):
		_start_gesture("wave", WAVE_SECONDS)
	_talks = talks
	_badge_seen = true
	_badge_state = state
	_badge.visible = state == "ready" or state == "new" or state == "secret"
	var tag := _badge.get_node_or_null("SecretTag")
	if tag != null:
		tag.visible = state == "secret"
	if not _badge.visible:
		return
	if state == "secret":
		_badge_art.texture = null
		if tag == null:
			tag = UiKit.secret_tag()
			tag.position = Vector2(-29.0, -10.0)
			_badge.add_child(tag)
		return
	var texture := (load("res://assets/sprites/ui/home/step_done.png") if state == "ready" else load("res://assets/sprites/ui/home/mission_tab_badge.png")) as Texture2D
	_badge_art.texture = texture
	_badge_art.scale = Vector2.ONE * (BADGE_PX / float(texture.get_width()))


# --- Comportamento -----------------------------------------------------------

func _brain() -> void:
	await get_tree().process_frame
	while is_inside_tree():
		if not room.is_visible_in_tree():
			await get_tree().create_timer(0.3).timeout
			continue
		if friend_visit and friend_id == "pipoca" and GameState.dog.sleeping:
			_play("sleep", "east")
			await get_tree().create_timer(0.3).timeout
			continue
		while _caressing or _gesture != "":
			await get_tree().process_frame
		# Nunca fica parado na frente de móvel de uso.
		if room.covers_use_object(position, self):
			await _go_to(room.rest_point(self, position, 90.0))
		_play("idle", _facing)
		if _is_person() and randf() < CARESS_CHANCE:
			go_caress()
		# O SceneTreeTimer respeita Engine.time_scale.
		await get_tree().create_timer(randf_range(2.0, 5.0)).timeout
		if not is_inside_tree():
			return
		if _caressing or _gesture != "":
			continue
		await _go_to(_roam_target())


## Gesto só da Laís ilustrada; andando, ela freia, faz e segue o caminho.
func _start_gesture(gesture: String, seconds: float) -> void:
	if not _is_person() or Motion.reduced or (_gesture == "crouch" and gesture == "wave"):
		return
	_gesture = gesture
	_gesture_left = seconds
	if mover.active():
		mover.hold(seconds)
	else:
		_play("idle", _facing)


func _is_person() -> bool:
	return _figure != null and friend_id == ""


## Chama o Tiro, anda até o lado dele, agacha e faz carinho; ele solta um coração. Só visual: nenhum contador,
## prêmio ou estado. Devolve se começou (o resto acontece sozinho; se não der certo, cada um segue a vida).
func go_caress() -> bool:
	if not _is_person() or Motion.reduced or _caressing or _gesture != "" or _caress_rest > 0.0 or not room.is_visible_in_tree():
		return false
	var dog: DogWorld = room.get("_dog")
	if not is_instance_valid(dog) or not dog.can_be_caressed() or dog.position.distance_to(position) > CARESS_CALL:
		return false
	var spot := _caress_spot(dog)
	if spot == Vector2.INF or not dog.call_over(spot):
		return false
	_caressing = true
	_caress_rest = CARESS_COOLDOWN
	_run_caress(dog, spot)
	return true


## Ponto livre ao lado dele (o lado de onde ela vem primeiro), sem tapar móvel e com caminho até lá.
func _caress_spot(dog: DogWorld) -> Vector2:
	var near := 1.0 if position.x >= dog.position.x else -1.0
	var squash := room.floor_squash()
	for offset: Vector2 in [Vector2(near, 0.0), Vector2(near, 0.25), Vector2(near, -0.25), Vector2(-near, 0.0), Vector2(-near, 0.25), Vector2(-near, -0.25)]:
		var point := dog.position + offset * CARESS_SIDE
		var spot := room.nearest_floor_point(point)
		if spot.distance_to(point) > 8.0 or spot.distance_to(dog.position) > CARESS_REACH - 8.0 or room.covers_use_object(spot, self):
			continue
		var taken := false
		for other: NpcWorld in room.get("_npcs"):
			if other != self and other.visible and absf(other.position.x - spot.x) < 52.0 and absf(other.position.y - spot.y) / squash < 40.0:
				taken = true
		if not taken and (spot.distance_to(position) < 4.0 or room.walk_path(position, spot).size() >= 2):
			return spot
	return Vector2.INF


func _run_caress(dog: DogWorld, spot: Vector2) -> void:
	var length := WalkPath.length(room.walk_path(position, spot))
	_speed = clampf(length / CARESS_ARRIVE, _stroll, maxf(_stroll, CARESS_SPEED_MAX))
	await _go_to(spot, dog)
	_speed = _stroll
	if is_instance_valid(dog) and dog.is_waiting_caress() and position.distance_to(dog.position) <= CARESS_REACH \
			and is_inside_tree() and room.is_visible_in_tree():
		face_point(dog.position)
		_start_gesture("crouch", CARESS_SECONDS)
		dog.begin_caress(position, CARESS_SECONDS)
		while is_inside_tree() and _gesture == "crouch" and room.is_visible_in_tree():
			await get_tree().process_frame
		if _gesture == "crouch":
			_gesture = ""  # saiu da sala no meio
	elif is_instance_valid(dog):
		dog.cancel_caress()
	_caressing = false


## Personagem "decor" (ex.: Pipoca): sem conversa nem balão; tocar faz pulinhos.
func is_decor() -> bool:
	if friend_id != "" and GameState.friend_unlocked(friend_id):
		return false
	return bool(Database.npcs.get(npc_id, {}).get("decor", false))


## Pulinhos de alegria (reação ao toque de personagens decor).
func react() -> void:
	if _hopping:
		return
	_hopping = true
	var tween := create_tween()
	for i in 2:
		if _figure != null:
			tween.tween_callback(Callable(_figure, "react").bind("hop"))
			tween.tween_interval(0.45)
		else:
			tween.tween_property(_sprite, "position:y", -_feet - 10.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tween.tween_property(_sprite, "position:y", -_feet, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished
	_hopping = false


## Destino perto de casa (o NPC não atravessa o mapa todo), num lugar onde dá para parar. Quem tem "follow"
## escolhe destinos perto do personagem que acompanha.
func _roam_target() -> Vector2:
	if friend_visit:
		var dog: DogWorld = room.get("_dog")
		return room.rest_point(self, dog.position if is_instance_valid(dog) else home, FOLLOW_RADIUS)
	if friend_id != "" and npc_id == "":
		return room.rest_point(self, home, FOLLOW_RADIUS)
	var leader := room.npc_node(str(Database.npcs.get(npc_id, {}).get("follow", "")))
	if leader != null:
		return room.rest_point(self, leader.position, FOLLOW_RADIUS)
	for attempt in 24:
		var target := room.random_floor_point(position)
		if target.distance_to(home) <= ROAM_RADIUS and room.rest_clear(target, self):
			return target
	return room.rest_point(self, home, ROAM_RADIUS * 0.5)


## `waiting`: o Tiro que ela foi buscar; se ele desistir de esperar, ela freia.
func _go_to(target: Vector2, waiting: DogWorld = null) -> void:
	_walk_token += 1
	var token := _walk_token
	var path := room.walk_path(position, target)
	if path.size() < 2:
		mover.halt()
		return
	_start_walk(path)
	var revision := room.navigation_revision
	while mover.active():
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if token != _walk_token:
			return  # outro destino assumiu
		if not room.is_visible_in_tree():
			mover.halt()
			return
		if waiting != null and (not is_instance_valid(waiting) or not waiting.is_waiting_caress()):
			mover.brake()
		if revision != room.navigation_revision:
			revision = room.navigation_revision
			if not room.segment_free(position, position):
				position = room.nearest_floor_point(position)
				mover.halt()
			path = room.walk_path(position, target)
			if path.size() < 2:
				mover.halt()
				break
			_start_walk(path)
	if token == _walk_token:
		_play("idle", _facing)


func _start_walk(path: PackedVector2Array) -> void:
	mover.position = position
	mover.start(path, _speed, room.floor_squash())
	position = mover.position
	_facing = mover.cardinal_facing
	if mover.speed() <= 0.0:
		_turn_first()


## Gente ilustrada vira no lugar para onde vai antes de sair andando.
func _turn_first() -> void:
	if _figure is IsoPerson:
		mover.hold((_figure as IsoPerson).turn_time(mover.heading))


func _process(delta: float) -> void:
	if not room.is_visible_in_tree():
		return
	_crown.position = _crown.position.lerp(_crown_target(), 1.0 - exp(-CROWN_FOLLOW * delta))
	_caress_rest = maxf(0.0, _caress_rest - delta)
	if _gesture != "":
		_gesture_left -= delta
		if _gesture_left <= 0.0:
			_gesture = ""
			if mover.active():
				_turn_first()
			else:
				_play("idle", _facing)
	if not mover.active():
		if _figure != null and _action == "walk":
			_play("idle", _facing)
		return
	if position.distance_squared_to(mover.position) > 0.25:
		mover.halt()  # outro código o mudou de lugar: esquece o caminho
		_play("idle", _facing)
		return
	mover.advance(delta)
	position = mover.position
	_facing = mover.cardinal_facing
	if mover.ratio > 0.02:
		_play("walk", _facing)
		if _sprite != null:
			_sprite.speed_scale = clampf(mover.ratio * mover.cruise / PAW_SPEED, 0.35, 1.6)
	else:
		_play("idle", _facing)


# --- Animação ----------------------------------------------------------------

## "<ação>_<direção>"; sem ela, o espelho (leste/oeste) ou a pose parada da direção.
func _play(action: String, direction: String) -> void:
	_action = action
	if _figure != null:
		_pose_figure(action)
		return
	if action != "walk": _sprite.speed_scale = 1.0
	var frames := _sprite.sprite_frames
	var flip := false
	var anim := "%s_%s" % [action, direction]
	if not frames.has_animation(anim) and MIRROR.has(direction) and frames.has_animation("%s_%s" % [action, MIRROR[direction]]):
		anim = "%s_%s" % [action, MIRROR[direction]]
		flip = true
	if not frames.has_animation(anim):
		anim = "pose_" + direction
		flip = false
	if not frames.has_animation(anim):
		anim = "pose_south"
	if not frames.has_animation(anim) or (_sprite.animation == anim and _sprite.flip_h == flip and _sprite.is_playing()):
		return
	_sprite.flip_h = flip
	_sprite.play(anim)


func _pose_figure(action: String) -> void:
	var person := _figure as IsoPerson
	match action:
		"walk":
			if person != null:
				person.set_remaining(mover.remaining() / maxf(scale.x, 0.01))
			_figure.call("walk", mover.facing, mover.heading, mover.travelled / maxf(scale.x, 0.01), mover.ratio)
		"sleep":
			_figure.call("pose", "sit", &"se")  # só a visita dorme junto, e amigo não tem pose deitada
		_:
			if _gesture != "":
				_figure.call("pose", _gesture, mover.facing)
				return
			if person != null:
				person.stand_heading(mover.heading, not mover.active())  # parada de vez, nunca fica de costas
				return
			# O boneco de gente parado olha sempre para a frente.
			if _is_person() and not mover.active() and String(mover.facing).begins_with("n"):
				mover.face("s" + String(mover.facing).substr(1))
				_facing = mover.cardinal_facing
			_figure.call("stand", mover.facing)


## Quadros e altura dos pés por pasta de sprite (os personagens repetidos entre salas compartilham; só leitura).
static var _frames_cache: Dictionary = {}


func _build_frames() -> SpriteFrames:
	var dir: String = GameState.friend_def(friend_id).get("sprite_dir", "") if friend_id != "" else Database.npcs.get(npc_id, {}).get("sprite_dir", "")
	var cache_key := dir + "|" + friend_id
	if _frames_cache.has(cache_key):
		_feet = float(_frames_cache[cache_key].feet)
		return _frames_cache[cache_key].frames
	var frames := SpriteFrames.new()
	if dir == "" or ResourceLoader.list_directory(dir + "rotations/").is_empty():
		return frames
	for file in ResourceLoader.list_directory(dir + "rotations/"):
		if file.ends_with(".png"):
			var texture: Texture2D = load(dir + "rotations/" + file)
			var anim := "pose_" + file.get_basename()
			frames.add_animation(anim)
			frames.add_frame(anim, texture)
			if file == "south.png":
				# Pés = última linha opaca do desenho (o canvas do PixelLab tem sobra embaixo).
				var used := texture.get_image().get_used_rect()
				_feet = used.end.y - texture.get_height() / 2.0
	for action in ResourceLoader.list_directory(dir):
		if not action.ends_with("/") or action == "rotations/":
			continue
		action = action.trim_suffix("/")
		for direction in ResourceLoader.list_directory(dir + action + "/"):
			if not direction.ends_with("/"):
				continue
			var folder := "%s%s/%s" % [dir, action, direction]
			var anim := "%s_%s" % [action, direction.trim_suffix("/")]
			frames.add_animation(anim)
			frames.set_animation_speed(anim, 8.0)
			var files := Array(ResourceLoader.list_directory(folder))
			files.sort()
			for file: String in files:
				if file.ends_with(".png"):
					frames.add_frame(anim, load(folder + file))
	if friend_id == "pipoca":
		frames.add_animation("sleep_east")
		frames.add_frame("sleep_east", load("res://assets/sprites/ui/album/pipoca_sleep.png"))
	_frames_cache[cache_key] = {"frames": frames, "feet": _feet}
	return frames
