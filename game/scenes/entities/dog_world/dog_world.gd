class_name DogWorld
extends Node2D
## Tiro pequeno no Mundo. A origem do nó fica nas patas (usada na ordenação por Y).
## Anda sozinho pelo piso desviando dos móveis (caminho calculado pela sala),
## vai à tigela quando está com fome, dorme no sofá, senta e late de vez em quando.
##
## Sprites (PixelLab) na pasta retornada por GameState.dog_look().dir_world:
##   rotations/<direção>.png               pose parada por direção
##   <ação>/<direção>/frame_XX.png         animações (walk, idle, sit, bark, sleep, eat)
## Direções que faltam usam o espelho (oeste <-> leste) ou qualquer outra disponível.
##
## Em sala com `iso_figures` (a Casa) quem desenha é o boneco ilustrado (`IsoFigure`, corpo e altura de
## `DogLook.figure()`); só `_play` e `_body()` sabem qual dos dois está em uso. Corpo com desenhos quadro a quadro
## (`IsoPet`, hoje o bebê) usa o boneco em qualquer sala: no Sítio e na Praça ele fica do tamanho do sprite.

var sprite_dir: String = ""
## Distância (px) do centro do canvas do sprite até as patas.
const FEET_OFFSET := 26.0
const HUNGRY := 30.0
## Ações em loop; as demais (sit, sleep, bark) tocam uma vez e param na última pose.
const LOOPING := ["walk", "idle", "eat", "sniff", "dig"]
const MIRROR := { "west": "east", "east": "west" }
## Sombra oval sob as patas (raio em px e achatamento vertical).
const SHADOW_RADIUS := 17.0
const SHADOW_SQUASH := 0.4
const SHADOW_COLOR := Color(0.12, 0.05, 0.02, 0.5)
## Velocidade de cruzeiro no chão (unidades de sala/s), do cansado ao descansado.
const SPEED_TIRED := 42.0
const SPEED_RESTED := 70.0
## Velocidade em que a animação das patas toca no ritmo original.
const PAW_SPEED := 55.0
## Pulinho para subir no sofá/caminha.
const HOP_SECONDS := 0.28
const HOP_HEIGHT := 12.0
## Tamanho do corpo do sprite em unidades de sala (com dog_scale 1,35) e a cabeça dele nas coordenadas do nó.
const SPRITE_BODY := Vector2(46.0, 62.0)
const SPRITE_HEAD_Y := -54.0
## Boneco: largura em fração da altura e folga do toque (unidades de sala).
const FIGURE_WIDE := 0.72
## Fora das salas `iso_figures`, o boneco quadro a quadro tem esta parte da altura da Casa, vezes `dog_scale`.
const FIGURE_FLAT := 1.0
## Cavando com o boneco quadro a quadro: a entrada e o laço precisam de pelo menos este tempo.
const PET_DIG_SECONDS := 1.5
const RUSH_SECONDS := 1.3  # corrida até o montinho
const RUSH_TOP := 230.0
const RUSH_REACH := 420.0
const TOUCH_SLACK := 6.0
## Parado de costas sem motivo por este tempo: vira de frente.
const TURN_FRONT_SECONDS := 2.0
## Com que rapidez o que fica preso à cabeça a acompanha.
const CROWN_FOLLOW := 12.0
## Chapéu de festa no boneco: largura em fração da altura.
const HAT_WIDE := 0.34
const HAT_ART := "res://assets/sprites/ui/trick/play/hat_party.png"
## Quanto a base do chapéu entra no pelo (fração da altura).
const HAT_SINK := 0.07
## Chamado pela Laís: senta e espera no máximo isto.
const CARESS_WAIT := 5.0

var room: RoomView
var bowl_point := Vector2.INF
## Lugar de dormir (em cima do sofá) e o ponto no chão, na frente dele, por onde sobe/desce.
var sleep_point := Vector2.INF
var sleep_spot: String = "floor"
var _album_sleep_spot: String = ""
var sleep_approach := Vector2.INF

var _zooming := false
var _rush := 0.0  # velocidade mínima da corrida até o montinho (0 = andar normal)

## Movimento (posição, velocidade, lado) para quem desenha o personagem.
var mover := WalkMover.new()
var _facing := "south"
var _action := "idle"
var _last_spot := -1
var _on_sofa := false
var _party_hat: Sprite2D
var _sprite: AnimatedSprite2D
var _figure: IsoFigure
var _figure_height := 0.0  # altura em pé, unidades de sala
## Segue o topo da cabeça: balão, fala, chapéu e coração são filhos dele.
var _crown: Node2D
var _back_time := 0.0
var _caress_from := Vector2.ZERO
var _caress_seconds := 0.0
var _waiting_caress := false
var _balloon_fade: Tween
var _reacting := false
var _reaction: Dictionary = {}
## Balãozinho do desejo sobre a cabeça (some dormindo ou sem pedido).
var _balloon: Node2D
var _balloon_icon: Sprite2D
var _balloon_wish := ""


func _ready() -> void:
	sprite_dir = GameState.dog_look().dir_world
	_setup_body()
	_crown = Node2D.new()
	_crown.name = "Crown"
	_crown.position = _crown_target()
	add_child(_crown)
	_party_hat = Sprite2D.new()
	_party_hat.name = "PartyHat"
	_crown.add_child(_party_hat)
	_dress_hat()
	_party_hat.visible = GameState.tiro_party()
	Events.state_changed.connect(_refresh_look)
	_play("idle", "south")
	if position.is_equal_approx(sleep_point):
		_set_on_sofa(true)
	Events.dog_action.connect(_on_care)
	_build_balloon()
	Events.tiro_said.connect(_on_tiro_said)
	Events.state_changed.connect(_refresh_balloon)
	_refresh_balloon()
	_brain()


## Quem desenha o Tiro nesta sala: o boneco (sala `iso_figures`, ou corpo com desenhos quadro a quadro) ou os sprites.
func _wants_figure() -> bool:
	return room != null and (room.iso_figures() or _wants_pet())


func _wants_pet() -> bool:
	return IsoPet.has_pet(str(DogLook.figure().body))


## Altura do boneco nesta sala, em unidades de sala.
func _figure_units() -> float:
	return float(DogLook.figure().height) * (scale.y / RoomView.HOME_SCALE if room.iso_figures() else FIGURE_FLAT * scale.y)


## Monta (ou troca, quando a fase muda de tipo de desenho) o boneco ou o sprite.
func _setup_body() -> void:
	if _figure != null:
		remove_child(_figure)
		_figure.queue_free()
		_figure = null
	if _sprite != null:
		remove_child(_sprite)
		_sprite.queue_free()
		_sprite = null
	if _wants_figure():
		_figure = IsoPet.new() if _wants_pet() else IsoFigure.new()
		add_child(_figure)
		move_child(_figure, 0)
		_build_figure()
	else:
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = _build_frames()
		_sprite.position = Vector2(0.0, -FEET_OFFSET)
		add_child(_sprite)
		move_child(_sprite, 0)
		DogLook.tint(_sprite)
	queue_redraw()


func _dress_hat() -> void:
	_party_hat.texture = load(HAT_ART if _figure != null else "res://assets/sprites/ui/album/prop_party_hat.png")
	_fit_hat()


func _refresh_look() -> void:
	if _party_hat: _party_hat.visible = GameState.tiro_party() and not GameState.dog.sleeping and _action != "sleep"
	var folder := str(GameState.dog_look().dir_world)
	if _wants_figure() != (_figure != null) or (_figure != null and _wants_pet() != (_figure is IsoPet)):
		# Fase nova com outro tipo de desenho (quadro a quadro, boneco de peças ou sprite): mesmo lugar, mesmo lado.
		sprite_dir = folder
		_setup_body()
		_dress_hat()
		_action = ""
		_play("idle", _facing)
		Motion.pop_in(_figure if _figure != null else _sprite)
		return
	if _figure != null:
		sprite_dir = folder
		var spec := DogLook.figure()
		if _figure.body_name != str(spec.body) or not is_equal_approx(_figure_height, _figure_units()):
			# Fase nova com a sala aberta: mesmo lugar, mesmo lado.
			_build_figure()
			_fit_hat()
			_play(_action, _facing)
			Motion.pop_in(_figure)
		return
	if sprite_dir != folder:
		sprite_dir = folder
		var animation := _sprite.animation
		var frame := _sprite.frame
		_sprite.sprite_frames = _build_frames()
		if _sprite.sprite_frames.has_animation(animation):
			_sprite.play(animation)
			_sprite.frame = mini(frame, _sprite.sprite_frames.get_frame_count(animation) - 1)
		Motion.pop_in(_sprite)
	DogLook.tint(_sprite)


func _build_figure() -> void:
	var spec := DogLook.figure()
	_figure_height = _figure_units()
	_figure.floor_squash = room.floor_squash()
	_figure.setup(str(spec.body))
	_figure.set_height(_figure_height / maxf(scale.y, 0.01))
	_figure.advance(0.0)


## Tira o corpo do chão (pulinhos); no boneco a sombra fica embaixo.
func _raise(units: float) -> void:
	if _figure != null:
		_figure.set_lift(units)
	else:
		_sprite.position.y = -FEET_OFFSET - units


## Largura e altura do corpo em pé, em unidades de sala.
func body_size() -> Vector2:
	if _figure != null:
		return Vector2(_figure_height * FIGURE_WIDE, _figure_height)
	return SPRITE_BODY * scale.x / RoomView.HOME_SCALE


## Ponto acima da cabeça, coordenadas da sala.
func head_point() -> Vector2:
	return position + (_crown_target() + Vector2(0.0, -4.0)) * scale


func _crown_target() -> Vector2:
	if _figure != null:
		var top := _figure.position + _figure.head_top()
		if _party_hat != null and _party_hat.visible:
			# Balão e fala ficam acima do chapéu.
			var used := UiKit.used_rect(_party_hat.texture)
			var peak := _figure.position.y + _figure.head_skull().y + _figure_height / maxf(scale.y, 0.01) * HAT_SINK - used.size.y * _party_hat.scale.y
			top.y = minf(top.y, peak)
		return top
	return Vector2(0.0, SPRITE_HEAD_Y)


func _fit_hat() -> void:
	if _figure == null:
		_party_hat.scale = Vector2.ONE * 0.3
		_party_hat.position = Vector2(0.0, 3.0)
		return
	var used := UiKit.used_rect(_party_hat.texture)
	var factor := _figure_height / maxf(scale.y, 0.01) * HAT_WIDE / maxf(used.size.x, 1.0)
	_party_hat.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_party_hat.scale = Vector2.ONE * factor
	_seat_hat()


## Chapéu entre as orelhas, com a base um pouco dentro do pelo (acompanha a cabeça, sem atraso).
func _seat_hat() -> void:
	if _figure == null or not _party_hat.visible:
		return
	var used := UiKit.used_rect(_party_hat.texture)
	var bottom := (used.end.y - _party_hat.texture.get_height() / 2.0) * _party_hat.scale.y
	var seat := _figure.position + _figure.head_skull() + Vector2(0.0, _figure_height / maxf(scale.y, 0.01) * HAT_SINK)
	_party_hat.position = seat - _crown.position - Vector2(0.0, bottom)


func _draw() -> void:
	if _figure != null:
		return  # o boneco tem a própria sombra
	# Desenhada antes dos filhos, então fica embaixo do sprite.
	draw_set_transform(Vector2(0.0, -1.0), 0.0, Vector2(1.0, SHADOW_SQUASH))
	draw_circle(Vector2.ZERO, SHADOW_RADIUS, SHADOW_COLOR, true, -1.0, false)
	draw_set_transform(Vector2.ZERO)


## O Tiro está com um desejo no balão (tocar nele abre a aba Desejos)?
func has_balloon() -> bool:
	return _balloon.visible


## Área de toque em volta do Tiro (coordenadas do mundo).
func hit_test(point: Vector2) -> bool:
	if balloon_hit(point):
		return true
	if _figure != null:
		var body := body_size()
		return Rect2(position - Vector2(body.x / 2.0, body.y), body).grow(TOUCH_SLACK).has_point(point)
	return Rect2(Vector2(-24.0, -54.0), Vector2(48.0, 58.0)).has_point((point - position) / scale)


## O toque caiu no balão do pedido?
func balloon_hit(point: Vector2) -> bool:
	if not _balloon.visible:
		return false
	var screen_scale := get_global_transform_with_canvas().get_scale().abs()
	var half := Vector2(maxf(24.0 / maxf(screen_scale.x, 0.01), 18.0 * _balloon.scale.x), maxf(24.0 / maxf(screen_scale.y, 0.01), 18.0 * _balloon.scale.y))
	return Rect2(_crown.position + _balloon.position - half, half * 2.0).has_point((point - position) / scale)



## Balãozinho de fala sobre a cabeça (Events.tiro_said): só com a sala à vista e o Tiro acordado; some em ~2,6 s.
var _say: Label
var _say_tween: Tween


func _on_tiro_said(text: String) -> void:
	if text == "" or room == null or not room.is_visible_in_tree() or not visible or GameState.dog.sleeping or GameState.walking():
		return
	if _say == null:
		_say = Label.new()
		_say.name = "SayBubble"
		_say.z_as_relative = false  # mesma regra do balão do desejo: abaixo das bandejas
		_say.z_index = 4
		_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_say.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_say.add_theme_font_size_override("font_size", 15)
		_say.add_theme_color_override("font_color", Palette.WOOD_INK)
		var style := UiKit.surface(Color(Palette.PAPER, 0.96), 14)
		style.border_color = Color("c9935f")
		style.set_border_width_all(2)
		style.content_margin_left = 10.0
		style.content_margin_right = 10.0
		style.content_margin_top = 5.0
		style.content_margin_bottom = 5.0
		_say.add_theme_stylebox_override("normal", style)
		_crown.add_child(_say)
	_say.text = text
	_say.reset_size()
	# O mundo é pequeno (dog_scale): o balão compensa a escala para ficar legível, como o balão do desejo.
	var factor := 1.0 / maxf(get_global_transform_with_canvas().get_scale().abs().x, 0.05)
	_say.scale = Vector2.ONE * factor
	_say.position = Vector2(-_say.size.x * factor / 2.0, -(16.0 + _say.size.y * factor))
	_say.modulate.a = 1.0
	_say.show()
	if _say_tween != null and _say_tween.is_valid():
		_say_tween.kill()
	_say_tween = create_tween()
	_say_tween.tween_interval(2.6)
	_say_tween.tween_property(_say, "modulate:a", 0.0, 0.3)
	_say_tween.tween_callback(_say.hide)


## Balão do desejo: fundo + ícone; ~40 px no mundo, ~25 px no enquadramento inicial do sítio.
func _build_balloon() -> void:
	_balloon = Node2D.new()
	_balloon.name = "WishBalloon"
	var factor := 1.25 / maxf(scale.x, 0.1)
	_balloon.scale = Vector2.ONE * factor
	_balloon.position = Vector2(0.0, -16.0 * factor - 4.0)
	# Camada absoluta: acima do mundo, mas abaixo das bandejas (ActionTray z 5), senão o balão vaza por cima delas.
	_balloon.z_as_relative = false
	_balloon.z_index = 4
	var bubble := Sprite2D.new()
	bubble.texture = UiKit.ui_icon("wish_bubble")
	_balloon.add_child(bubble)
	_balloon_icon = Sprite2D.new()
	_balloon_icon.position = Vector2(0.0, -2.0)
	_balloon.add_child(_balloon_icon)
	_balloon.visible = false
	_crown.add_child(_balloon)
	var bob := create_tween().set_loops()
	bob.tween_property(_balloon, "position:y", _balloon.position.y - 2.0, 0.7)
	bob.tween_property(_balloon, "position:y", _balloon.position.y, 0.7)


func _refresh_balloon() -> void:
	var wish := "" if GameState.dog.sleeping else GameState.balloon_wish()
	_balloon.visible = wish != ""
	if wish != "" and wish != _balloon_wish:
		# Ícones de itens têm canvases diferentes; cabem no mesmo espaço, sem distorcer.
		UiKit.fit_sprite(_balloon_icon, WishUi.icon(wish), 19.2)
	_balloon_wish = wish

# --- Comportamento -----------------------------------------------------------

func _brain() -> void:
	await get_tree().process_frame
	while is_inside_tree():
		var dog := GameState.dog
		if not room.is_visible_in_tree():
			_reaction.clear()
			await get_tree().create_timer(0.2).timeout
			continue
		if dog.sleeping:
			_reaction.clear()
			if sleep_point == Vector2.INF:
				await _settle()
				await _clear_spot()
				_note_album_sleep("floor")
				_play("sleep", _facing)
				await _wait(2.0)
				continue
			# Sofá ou caminha: o Tiro é desenhado na frente do móvel (z_index) enquanto dorme.
			if not _on_sofa:
				await _go_to(sleep_approach)
				_set_on_sofa(true)
			if position.distance_to(sleep_point) > 4.0:
				await _step_to(sleep_point)
			_note_album_sleep(sleep_spot)
			_play("sleep", "east")
			await _wait(2.0)
			continue
		_album_sleep_spot = ""
		if _on_sofa:
			await _step_to(sleep_approach)
			_set_on_sofa(false)
		if not _reaction.is_empty():
			var reaction := _reaction.duplicate()
			_reaction.clear()
			_zooming = reaction.kind in [&"specialty", &"dig"]
			_reacting = true
			var target: Vector2 = reaction.target
			if reaction.kind == &"caress":
				await _wait_caress()
				_reacting = false
				continue
			if reaction.kind == &"dig":
				_show_balloon(false)
				_start_rush(target)
			elif room.crowded(target, self):
				target = room.rest_point(self, target, 70.0)
			await _go_to(target)
			_zooming = false
			_rush = 0.0
			if not _reaction.is_empty() or GameState.dog.sleeping:
				if reaction.kind == &"dig": _show_balloon(true)
				_reacting = false
				continue
			# Só conta quando ele chegou: ponto inalcançável não gasta a "primeira vez".
			if reaction.on_start.is_valid() and position.distance_to(target) <= 12.0:
				reaction.on_start.call()
			await _show_reaction(reaction.kind)
			if reaction.kind == &"dig": _show_balloon(true)
			# Reagiu: sai da frente do móvel.
			if _reaction.is_empty() and not GameState.dog.sleeping and is_inside_tree():
				await _clear_spot()
			_reacting = false
			continue
		if bowl_point != Vector2.INF and dog.get_need("hunger", GameState.now()) < HUNGRY and randf() < 0.6:
			await _go_to(bowl_point)
			_play("eat", "east")
			await _wait(3.0)
			continue
		await _clear_spot()
		if not _reaction.is_empty() or GameState.dog.sleeping:
			continue
		await _idle_moment()
		if is_inside_tree() and _reaction.is_empty():
			await _wander()


## Uma reação por vez; uma ação nova substitui a anterior sem somar caminhos.
## `on_start` (opcional) roda quando a reação realmente começa, já no ponto alcançado.
func react_at(kind: StringName, target: Vector2, on_start: Callable = Callable()) -> void:
	if GameState.dog.sleeping or not room.is_visible_in_tree():
		return
	_reaction = {"kind": kind, "target": room.nearest_floor_point(target), "on_start": on_start}
	set_meta("last_reaction", kind)


## Corre para o ponto (o montinho do faro): quem espera na tela não fica olhando a terra parada.
func rush_to(kind: StringName, target: Vector2, on_start: Callable) -> void:
	react_at(kind, target, on_start)


## Vindo de fora da tela ele já entra pela borda, no caminho certo; à vista, só corre mais.
func _start_rush(target: Vector2) -> void:
	var path := room.walk_path(position, target)
	if path.size() < 2:
		return
	var view := Rect2(Vector2.ZERO, room.size).grow(40.0)
	var seen := func(point: Vector2) -> bool: return view.has_point(room.world_to_screen(point) - room.global_position)
	if not seen.call(position):
		var left := path.size() - 1
		var gone := 0.0
		while left > 0 and seen.call(path[left]) and gone < RUSH_REACH:
			gone += path[left].distance_to(path[left - 1])
			left -= 1
		if left > 0:
			mover.halt()
			position = room.nearest_floor_point(path[left])
			path = room.walk_path(position, target)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	_rush = clampf(length / RUSH_SECONDS, 0.0, RUSH_TOP)


## Acordado, à vista, sem reação e sem tapar móvel: pode ser chamado para um carinho (só visual).
func can_be_caressed() -> bool:
	return visible and room.is_visible_in_tree() and not GameState.dog.sleeping and not GameState.walking() and not _on_sofa \
		and not _reacting and _reaction.is_empty() and not room.covers_use_object(position, self)


## Alguém vem vindo: para, senta virado para `from` e espera (no máximo `CARESS_WAIT`).
## Qualquer reação nova (cuidado, coleta) ou sair da sala cancela.
func call_over(from: Vector2) -> bool:
	if not can_be_caressed():
		return false
	_caress_from = from
	_caress_seconds = 0.0
	_waiting_caress = true
	mover.brake()
	_reaction = {"kind": &"caress", "target": position, "on_start": Callable()}
	return true


## Ainda indo ver (ou festejando) o que acabou de acontecer na sala?
func reacting() -> bool:
	return _reacting or not _reaction.is_empty()


func is_waiting_caress() -> bool:
	return _waiting_caress


func begin_caress(from: Vector2, seconds: float) -> void:
	if not _waiting_caress:
		return
	_waiting_caress = false
	_caress_from = from
	_caress_seconds = seconds
	face_point(from)
	_play("sit", _facing)
	_pop_heart()
	_show_balloon(false)


func cancel_caress() -> void:
	_waiting_caress = false
	_caress_seconds = 0.0


func _wait_caress() -> void:
	await _settle()
	if _waiting_caress:
		face_point(_caress_from)
		_play("sit", _facing)
	var waited := 0.0
	while _waiting_caress and waited < CARESS_WAIT and _reaction.is_empty() and room.is_visible_in_tree() and not GameState.dog.sleeping:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		waited += get_process_delta_time()
	_waiting_caress = false
	if _caress_seconds > 0.0:
		await _wait(_caress_seconds)
		_show_balloon(true)
	_caress_seconds = 0.0


## O balão do pedido some durante o carinho e enquanto ele cava, para não tapar os dois, e volta depois.
func _show_balloon(shown: bool) -> void:
	if not is_inside_tree():
		_balloon.modulate.a = 1.0
		return
	if _balloon_fade != null and _balloon_fade.is_valid():
		_balloon_fade.kill()
	_balloon_fade = create_tween()
	_balloon_fade.tween_property(_balloon, "modulate:a", 1.0 if shown else 0.0, 0.2)


func _on_care(action: StringName) -> void:
	if action in [&"pet", &"play", &"feed", &"bathe", &"wish"]:
		react_at(&"happy", position)


func _show_reaction(kind: StringName) -> void:
	if kind == &"sniff":
		_play("sniff", _facing)
		await _wait(2.0)
		if not _reaction.is_empty() or GameState.dog.sleeping: return
		# Espera a receita sem tapar o fogão: senta num lugar livre, virado para onde cheirou.
		var sniffed := position
		await _clear_spot()
		if not _reaction.is_empty() or GameState.dog.sleeping: return
		face_point(sniffed + Vector2(0.0, -40.0))
		_play("sit", _facing)
		await _wait(20.0)
		return
	if kind == &"found":
		# Achou um cheiro: fareja a terra, late e fica sentado apontando o lugar.
		_play("sniff", _facing)
		await _wait(1.8)
		if not _reaction.is_empty() or GameState.dog.sleeping: return
		_play("bark", _facing)
		await _wait(0.9)
		if not _reaction.is_empty() or GameState.dog.sleeping: return
		_play("sit", _facing)
		await _wait(20.0)
		return
	if kind == &"bench":
		# Senta ao lado do banco um instante e comemora (animações já existentes).
		_play("sit", _facing)
		await _wait(2.5)
		if not _reaction.is_empty() or GameState.dog.sleeping:
			return
	if kind == &"garden":
		# Fareja as plantas de perto e depois comemora.
		_play("sniff", _facing)
		await _wait(2.5)
		if not _reaction.is_empty() or GameState.dog.sleeping:
			return
	if kind == &"festival":
		# Comemora com a turma: senta, late de alegria e ainda pula (o fecho comum da reação).
		_play("sit", _facing)
		await _wait(1.2)
		if not _reaction.is_empty() or GameState.dog.sleeping:
			return
		_play("bark", "south")
		await _wait(1.0)
		if not _reaction.is_empty() or GameState.dog.sleeping:
			return
	if kind == &"picnic":
		# Senta na toalha, mordisca o petisco do encontro e comemora.
		_play("sit", _facing)
		await _wait(1.5)
		if not _reaction.is_empty() or GameState.dog.sleeping:
			return
		_play("eat", _facing)
		await _wait(1.5)
		if not _reaction.is_empty() or GameState.dog.sleeping:
			return
	if kind == &"dig":
		_play("dig", _facing)
		var dig_seconds := float(Database.finds.settings.get("dig_seconds", 0.8))
		await _wait(maxf(dig_seconds, PET_DIG_SECONDS) if _figure is IsoPet else maxf(dig_seconds, 1.25))
		if not _reaction.is_empty() or GameState.dog.sleeping:
			return
	if kind == &"harvest" or kind == &"ready":
		# A animação de focinho da comida também serve para cheirar de perto.
		_play("eat", _facing)
		await _wait(1.2)
		if not _reaction.is_empty() or GameState.dog.sleeping:
			return
	_play("bark", "south")
	_pop_heart()
	var hop := create_tween()
	for repeat in 2:
		if _figure != null:
			hop.tween_callback(_figure.react.bind("hop"))
			hop.tween_interval(0.45)
		else:
			hop.tween_property(_sprite, "position:y", -FEET_OFFSET - 7.0, 0.16)
			hop.tween_property(_sprite, "position:y", -FEET_OFFSET, 0.16)
	await _wait(0.9)
	if hop.is_running():
		await hop.finished
	_play("idle", _facing)


func _pop_heart() -> void:
	var heart := Sprite2D.new()
	heart.name = "Heart"
	heart.texture = UiKit.ui_icon("need_happiness")
	heart.position = Vector2(0, -12)
	heart.scale = Vector2.ONE * 0.7
	_crown.add_child(heart)
	var float_up := heart.create_tween()
	float_up.tween_property(heart, "position:y", -28.0, 0.8)
	float_up.parallel().tween_property(heart, "modulate:a", 0.0, 0.8)
	float_up.tween_callback(heart.queue_free)


## Escolhas só visuais; não chamam set_sleeping, prêmios ou contadores de cuidado.
func idle_choice(roll: float) -> String:
	var weights: Dictionary = PersonalityRules.behavior(GameState.growth).world
	for kind: String in ["nap", "sit", "sniff"]:
		roll -= float(weights.get(kind, 0))
		if roll < 0: return kind
	return "idle"


func _idle_moment() -> void:
	var data: Dictionary = Database.growth.behaviors.world
	var kind := idle_choice(randf())
	var interval: Array = data.idle_seconds
	match kind:
		"nap":
			_play("sleep", _facing)
			interval = data.nap_seconds
		"sit":
			_play("sit", _facing)
			interval = data.sit_seconds
		"sniff":
			_play("sniff", _facing)
			await _wait(float(data.sniff_seconds))
			return
		_:
			_play("bark" if randf() < float(data.bark) else "idle", _facing)
	await _wait(randf_range(float(interval[0]), float(interval[1])))


func _wander() -> void:
	if GameState.dog.sleeping or not room.is_visible_in_tree(): return
	var weights: Dictionary = PersonalityRules.behavior(GameState.growth).world
	var data: Dictionary = Database.growth.behaviors.world
	if randf() < float(weights.zoomies):
		_zooming = true
		for step in int(data.zoomies_steps):
			await _go_to(room.rest_point(self, position, float(data.zoomies_radius)))
			if not _reaction.is_empty() or GameState.dog.sleeping or not room.is_visible_in_tree(): break
		_zooming = false
		return
	var spots := room.life_spots()
	if not spots.is_empty() and randf() < 0.5:
		await _visit_spot(spots)
		return
	var near := Vector2.INF
	var radius := 0.0
	if sleep_approach != Vector2.INF and randf() < float(weights.get("home", 0)):
		near = sleep_approach
		radius = float(data.social_radius)
	var friend: Node2D = null
	if randf() < float(weights.social):
		var company: Array[Node2D] = []
		for npc: NpcWorld in room._npcs:
			if npc.visible: company.append(npc)
		if not company.is_empty():
			friend = company.pick_random()
			near = friend.position
			radius = float(data.social_radius)
	await _go_to(room.rest_point(self, near, radius))
	if not _reaction.is_empty() or GameState.dog.sleeping:
		return
	if is_instance_valid(friend):
		# Perto de alguém: senta virado para a pessoa.
		face_point(friend.position)
		_play("sit", _facing)
		await _wait(float(data.sit_seconds[0]))
	elif GameState.growth.phase == "adult":
		_play("sit", _facing)
		await _wait(float(data.sit_seconds[0]))


## Vai a um lugar de vida da sala (sem repetir o último) e faz o que ele pede.
func _visit_spot(spots: Array[Dictionary]) -> void:
	var choices: Array[int] = []
	for i in spots.size():
		var point := Vector2(spots[i].pos[0], spots[i].pos[1])
		if (i != _last_spot or spots.size() == 1) and room.rest_clear(point, self):
			choices.append(i)
	if choices.is_empty():
		await _go_to(room.rest_point(self))
		return
	_last_spot = choices.pick_random()
	var spot: Dictionary = spots[_last_spot]
	await _go_to(Vector2(spot.pos[0], spot.pos[1]))
	if not _reaction.is_empty() or GameState.dog.sleeping or not room.is_visible_in_tree():
		return
	if spot.has("face"):
		mover.face(str(spot.face))
		_facing = mover.cardinal_facing
	var data: Dictionary = Database.growth.behaviors.world
	var actions := {"sit": ["sit", data.sit_seconds], "lie": ["sleep", data.nap_seconds], "nap": ["sleep", data.nap_seconds], "sniff": ["sniff", [data.sniff_seconds, data.sniff_seconds]]}
	var doing := str(spot.get("do", "look"))
	var action: Array = actions.get(doing, ["idle", data.idle_seconds])
	if _figure != null:
		# O boneco deita acordado, cochila de olhos fechados ou fica olhando (sem virar de frente).
		match doing:
			"lie":
				action = ["belly" if GameState.growth.phase == "adult" and randf() < 1.0 / 6.0 else "lie", data.nap_seconds]
			"look":
				action = ["look", data.idle_seconds]
	_play(action[0], _facing)
	await _wait(randf_range(float(action[1][0]), float(action[1][1])))


## Parado na frente de um móvel que se usa: vai para um lugar livre.
func _clear_spot() -> void:
	if is_inside_tree() and room.is_visible_in_tree() and room.covers_use_object(position, self):
		await _go_to(room.rest_point(self, position, 90.0))


## Em cima do sofá o Tiro é desenhado na frente dele (z_index), inclusive
## enquanto sobe e desce pelo ponto da frente. Atenção: z_index vale para a tela
## toda; por isso painéis, avisos e botões por cima da casa têm z_index maior (5+).
func _set_on_sofa(value: bool) -> void:
	_on_sofa = value
	z_index = 1 if value else 0


## Anda até o ponto pelo piso, desviando dos móveis. Uma reação nova encerra a espera sem parar o passo:
## a próxima caminhada continua com a velocidade que já tinha.
func _go_to(target: Vector2) -> void:
	if not is_inside_tree():
		return
	if position.distance_to(target) < 4.0:
		await _settle()
		return
	# Destino final é a célula livre retornada pela sala. Um alvo bloqueado
	# ou sem caminho nunca vira um trecho direto atravessando o cenário.
	var path := room.walk_path(position, target)
	if path.size() < 2:
		mover.halt()
		return
	_start_walk(path)
	var revision := room.navigation_revision
	var data: Dictionary = Database.growth.behaviors.world
	var stumble := not _on_sofa and not _zooming and mover.path_length() > float(data.stumble_min_distance) and randf() < float(PersonalityRules.behavior(GameState.growth).world.stumble)
	var halfway := mover.travelled + mover.path_length() * 0.5
	while mover.active():
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if not room.is_visible_in_tree():
			mover.halt()
			return
		if not _reaction.is_empty():
			return
		if GameState.dog.sleeping and not _on_sofa and sleep_point == Vector2.INF:
			await _settle()
			return
		if revision != room.navigation_revision:
			# O chão mudou no meio: novo caminho para o mesmo destino.
			revision = room.navigation_revision
			if not _on_sofa and not room.segment_free(position, position):
				position = room.nearest_floor_point(position)
				mover.halt()
			path = room.walk_path(position, target)
			if path.size() < 2:
				mover.halt()
				break
			_start_walk(path)
		if stumble and mover.travelled >= halfway and not room.covers_use_object(position, self):
			stumble = false
			var seconds := float(data.stumble_seconds)
			mover.hold(seconds)
			var hop := create_tween()
			hop.tween_method(_raise, 0.0, float(data.stumble_hop), seconds * 0.5)
			hop.tween_method(_raise, float(data.stumble_hop), 0.0, seconds * 0.5)
	_play("idle", _facing)


func _cruise_speed() -> float:
	var energy := GameState.dog.get_need("energy", GameState.now())
	var speed := lerpf(SPEED_TIRED, SPEED_RESTED, energy / 100.0)
	if _zooming: speed *= float(Database.growth.behaviors.world.zoomies_speed)
	return maxf(speed, _rush)


func _start_walk(path: PackedVector2Array) -> void:
	mover.position = position
	mover.start(path, _cruise_speed(), room.floor_squash())
	position = mover.position
	_facing = mover.cardinal_facing


## Freia (se estava andando) e espera parar.
func _settle() -> void:
	if not mover.active():
		return
	mover.brake()
	while is_inside_tree() and mover.active() and room.is_visible_in_tree():
		await get_tree().process_frame
	mover.halt()
	if is_inside_tree():
		_play("idle", _facing)


func _process(delta: float) -> void:
	if not room.is_visible_in_tree():
		return
	_follow_crown(delta)
	_turn_to_front(delta)
	if not mover.active():
		if _figure != null and _action == "walk":
			_play("idle", _facing)  # parado por outro código no meio do passo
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


func _follow_crown(delta: float) -> void:
	_crown.position = _crown.position.lerp(_crown_target(), 1.0 - exp(-CROWN_FOLLOW * delta))
	_seat_hat()


## Boneco parado de costas sem motivo não fica assim: vira de frente, mantendo o lado.
func _turn_to_front(delta: float) -> void:
	if _figure == null or mover.active() or _action != "idle" or not String(mover.facing).begins_with("n"):
		_back_time = 0.0
		return
	_back_time += delta
	if _back_time < TURN_FRONT_SECONDS:
		return
	_back_time = 0.0
	mover.face("s" + String(mover.facing).substr(1))
	_facing = mover.cardinal_facing
	_play("idle", _facing)


## Parado, vira para um ponto da sala.
func face_point(target: Vector2) -> void:
	if mover.active():
		return
	mover.face_towards(position, target)
	_facing = mover.cardinal_facing
	_play(_action, _facing)


## Subir e descer do sofá/caminha: pulinho em arco (só a altura do desenho; `position` ordena por Y).
func _step_to(point: Vector2) -> void:
	mover.halt()
	if position.distance_to(point) < 1.0:
		return
	mover.face_towards(position, point)
	_facing = mover.cardinal_facing
	_play("walk", _facing)
	var from := position
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		position = from.lerp(point, t)
		_raise(sin(PI * t) * HOP_HEIGHT), 0.0, 1.0, HOP_SECONDS)
	await tween.finished


## Espera em tempo de jogo (soma dos quadros), interrompida por uma reação ou pela sala escondida.
func _wait(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		if not _reaction.is_empty() or not room.is_visible_in_tree():
			return


# --- Animação ----------------------------------------------------------------

## Toca "<ação>_<direção>"; sem ela, tenta o espelho e depois qualquer direção.
func _play(action: String, direction: String) -> void:
	var changed := action != _action
	_action = action
	if _party_hat: _party_hat.visible = GameState.tiro_party() and not GameState.dog.sleeping and action != "sleep"
	if _figure != null:
		_pose_figure(action, direction, changed)
		return
	if action != "walk": _sprite.speed_scale = 1.0
	var frames := _sprite.sprite_frames
	var flip := false
	var anim := "%s_%s" % [action, direction]
	if not frames.has_animation(anim) and MIRROR.has(direction):
		anim = "%s_%s" % [action, MIRROR[direction]]
		flip = true
	if not frames.has_animation(anim):
		flip = false
		anim = ""
		for candidate in frames.get_animation_names():
			if candidate.begins_with(action + "_"):
				anim = candidate
				break
	if anim == "":
		anim = "pose_" + direction
	if not frames.has_animation(anim):
		return
	if _sprite.animation == anim and _sprite.flip_h == flip:
		return  # já está tocando/parado nessa pose (não reinicia "deitar", "sentar")
	_sprite.flip_h = flip
	_sprite.play(anim)


## O lado do boneco: o do movimento, ou o pedido ("south", "east"...) quando é outro.
func _diagonal(direction: String) -> StringName:
	if direction == mover.cardinal_facing:
		return mover.facing
	var side := String(mover.facing).substr(1)
	match direction:
		"east":
			return &"se"
		"west":
			return &"sw"
		"south":
			return StringName("s" + side)
	return StringName("n" + side)


func _pose_figure(action: String, direction: String, changed: bool) -> void:
	var facing := _diagonal(direction)
	match action:
		"walk":
			# A distância vai na escala do boneco (o nó é escalado), senão a pata escorrega.
			_figure.walk(mover.facing, mover.heading, mover.travelled / maxf(scale.x, 0.01), mover.ratio)
		"sit":
			_figure.pose("sit_back" if String(facing).begins_with("n") else "sit", facing)
		"sleep", "lie", "belly":
			_figure.pose(action, facing)
		"eat", "sniff", "dig":
			_figure.pose("sniff", facing)
			if action == "dig" and changed:
				_figure.react("dig")
		"bark":
			_figure.stand(facing)
			if changed:
				_figure.react("bark")
		_:
			_figure.stand(facing)


## Quadros já montados por pasta de sprite (as salas compartilham: só ler, nunca alterar depois de montado).
static var _frames_cache: Dictionary = {}


func _build_frames() -> SpriteFrames:
	if _frames_cache.has(sprite_dir):
		return _frames_cache[sprite_dir]
	var frames := SpriteFrames.new()
	_frames_cache[sprite_dir] = frames
	for file in ResourceLoader.list_directory(sprite_dir + "rotations/"):
		if file.ends_with(".png"):
			var anim := "pose_" + file.get_basename()
			frames.add_animation(anim)
			frames.add_frame(anim, load(sprite_dir + "rotations/" + file))
	for action in ResourceLoader.list_directory(sprite_dir):
		if not action.ends_with("/") or action == "rotations/":
			continue
		action = action.trim_suffix("/")
		for direction in ResourceLoader.list_directory(sprite_dir + action + "/"):
			if direction.ends_with("/"):
				_add_animation(frames, action, direction.trim_suffix("/"))
	return frames


func _add_animation(frames: SpriteFrames, action: String, direction: String) -> void:
	var folder := "%s%s/%s/" % [sprite_dir, action, direction]
	var files := Array(ResourceLoader.list_directory(folder))
	files.sort()
	var anim := "%s_%s" % [action, direction]
	frames.add_animation(anim)
	frames.set_animation_speed(anim, 8.0)
	frames.set_animation_loop(anim, action in LOOPING)
	for file: String in files:
		if file.ends_with(".png"):
			frames.add_frame(anim, load(folder + file))


func _note_album_sleep(spot: String) -> void:
	if _album_sleep_spot == spot: return
	_album_sleep_spot = spot
	GameState.note_sleep_spot(spot)
