class_name RoomView
extends Control
## Um ambiente do Mundo (casa, sítio...), montado a partir de data/rooms/<room_id>.json:
## fundo + objetos separados (PixelLab), cada um com uma área no chão (footprint)
## que o Tiro contorna. Objetos com "plot" são canteiros de horta.
## O Tiro só aparece se a sala tiver o ponto "dog_start"; sem "floor" não há caminho
## (sala só de toques). Ações: "plot" ou "place:<id>"/"npc:<id>" (Places).
##
## Arrastar move a câmera; tocar num objeto abre o menu dele (toque preciso no
## desenho, não num retângulo); tocar no Tiro abre a Tela do Pet.
## Coordenadas do JSON estão em pixels da imagem de fundo.

## Qual sala montar (nome do arquivo em data/rooms/).
@export var room_id := "house"
## Mundo dono da sala (data/worlds.json), usado para abrir os lugares ("place:<id>"). Vazio = room_id.
@export var world_id := ""

const MAX_ZOOM := 2.0
const ZOOM_STEP := 1.25
## Duplo toque em área vazia: aproxima até este zoom (ou volta ao enquadramento se já está perto).
const DOUBLE_TAP_ZOOM := 1.6
const DOUBLE_TAP_LIMIT := 1.4
const DOUBLE_TAP_MS := 300
const DOUBLE_TAP_DISTANCE := 24.0
## Quanto dá para arrastar além da borda do mundo (volta sozinho ao soltar).
const OVERSCROLL := 48.0
## Bandeja `pick`: topo do objeto no terço de cima (abaixo da linha 2), base no máximo a 250 px e rodapé de 84 + 8.
const TRAY_OBJECT_TOP := 150.0
const TRAY_BASE_MAX := 250.0
const TRAY_NAV_SPACE := 92.0
const PIN_ROOM := 90.0  # perto do alfinete do guia a plaquinha do lugar dá licença
## Inércia: velocidade dos últimos 80 ms, que perde 10% por quadro (a 60 fps) até parar.
const INERTIA_WINDOW_MS := 80
const INERTIA_DECAY := 0.9
const INERTIA_STOP := 10.0
## O botão de centralizar aparece quando a câmera se afasta do enquadramento inicial.
const RECENTER_ZOOM_DELTA := 0.15
const RECENTER_DISTANCE := 120.0
## Painel aberto a partir de um objeto: se ele ficaria atrás do painel, a câmera o sobe.
const SHEET_COVER_FROM := 0.45
const SHEET_LIFT_TO := 0.30
## Folga das etiquetas em relação às laterais da tela.
## Fundo: velocidade das nuvens (px/s) e altura do horizonte (fração da tela, na posição inicial).
const CLOUD_SPEED_MIN := 6.0
const CLOUD_SPEED_MAX := 12.0
const HORIZON_DEFAULT := 0.42
const TAP_SLOP := 12.0
const NAV_CELL := 8
const SAME_FINGER_DISTANCE := 24.0
const TOUCH_STALE_MS := 1000
const SLICE_WIDTH := 4
## Quadros por segundo das animações de móveis (ex.: fogão cozinhando).
const OBJECT_FPS := 8.0
## `dog_scale` da Casa. As alturas dos bonecos (DogLook, npcs.json) valem nela e acompanham o `dog_scale` das outras salas.
const HOME_SCALE := 1.35
## Lugar de parar (ver docs/plans/isometrico/01_ANDAR.md): corpo parado em unidades de sala (vezes dog_scale/HOME_SCALE),
## fração máxima de um móvel de uso que ele pode cobrir e folga mínima de outro personagem (de lado e de fundo, no chão).
const DOG_BODY := Vector2(46.0, 62.0)
const NPC_BODY := Vector2(44.0, 112.0)
const REST_COVER_MAX := 0.12
const REST_SIDE := 52.0
const REST_DEPTH := 40.0
const REST_TRIES := 60
## Bonecos ilustrados (`iso_figures`): 4 em cada 5 vezes o passeio fica na parte da sala que está na tela,
## com esta margem em unidades de sala e sem contar o HUD nem as abas (px de tela).
const NEAR_CHANCE := 0.8
const NEAR_MARGIN := 30.0
const NEAR_HUD := 84.0
## Fumacinha da estação que produz (`busy_steam`): vida, subida e diâmetro em unidades de sala.
const STEAM_AMOUNT := 6
const STEAM_LIFE := 1.6
const STEAM_RISE := 26.0
const STEAM_SIZE := Vector2(5.0, 13.0)
const STEAM_TEXTURE_PX := 32
const STEAM_COLOR := Color(1.0, 0.96, 0.86, 0.55)
## Tremidinha de quem produz (`busy_shake`): rotação máxima (rad) e frequência (Hz).
const SHAKE_ANGLE := 0.012
const SHAKE_HZ := 14.0
## Bolinha do "?" da receita a descobrir (unidades de sala).
const SNIFF_SIZE := 38.0

var _room: Dictionary = {}
var _zoom := 1.0
var _touches: Dictionary = {}  # índice do dedo -> { "pos": Vector2, "time": ms } (para a pinça)
var _pinch_distance := 0.0
var _objects: Array[Sprite2D] = []
## Móveis que tremem (`busy_shake`) e fumacinhas (`busy_steam`, por nome do móvel).
var _shakers: Array[Sprite2D] = []
var _steams: Dictionary = {}
static var _steam_texture: GradientTexture2D
## Chão andável dentro do que a tela mostra (só com bonecos ilustrados): refeito quando a câmera ou o chão mudam.
var _near_points := PackedVector2Array()
var _near_key: Array = []
## Construções ordenadas pelo chão que ocupam (sala com "depth_sort"): quem anda ao lado e à frente aparece na frente.
var _depth_sprites: Array[Sprite2D] = []
var _dog: DogWorld
var _dig_spot: DigSite
var _life: RoomLife
var _walk_marker: WalkIndicator
var _find_reacted_seed := -1
## Só DEV: desenha os pontos candidatos para revisar o chão.
var dev_show_dig_spots := false
var _npcs: Array[NpcWorld] = []
var _nav := AStarGrid2D.new()
var _walkable: Array[Vector2i] = []
## Chão livre em máscara plana (x * altura + y), refeita junto com a navegação (usada por segment_free).
var _free_mask := PackedByteArray()
var _free_size := Vector2i.ZERO
var _press_position := Vector2.ZERO
var _dragged := false
var _object_frame := 0
var _owned_snapshot: Dictionary = {}
var _animals_snapshot: Dictionary = {}
var _region_open_snapshot: Array[bool] = []
var _gated_snapshot: Array[String] = []
var _projects_snapshot: Array[String] = []
var _quests_snapshot := -1
var _labels: Array[Label] = []
var _regions: Array[Node2D] = []
## Até onde o alto da tela está ocupado (HUD e, quando há, a faixa do pedido). Quem escreve é a `WorldsScreen`.
static var head_room := 86.0
var _route_markers: Array[RouteIndicator] = []
var _ready_counts: Dictionary = {}
## Brilho de pista do álbum por objeto, calculado no recálculo lento.
var _glow_map: Dictionary = {}
var navigation_revision: int = 0
## A sala já foi enquadrada (zoom inicial aplicado com tamanho de tela válido).
var _framed := false
## Enquadramento inicial (zoom, ponto da sala no meio da tela e posição do conteúdo): referência do
## botão de centralizar e do parallax do fundo.
var _home_zoom := 1.0
var _home_center := Vector2.ZERO
var _home_position := Vector2.ZERO
## Arrasto com inércia: velocidade atual (px/s) e amostras [ms, deslocamento] dos últimos quadros.
var _velocity := Vector2.ZERO
var _drag_samples: Array = []
var _camera_tween: Tween
var _camera_target := Vector2.INF
var _settle_tween: Tween
## Duplo toque: o primeiro toque só vale se caiu em área vazia.
var _last_tap_ms := -100000
var _last_tap_position := Vector2.ZERO
var _last_tap_empty := false
var _recenter: Button
## A câmera subiu um objeto para ele não ficar atrás do painel aberto.
var _lifted := false
var _tray_lifted := false  # a câmera subiu um objeto para a bandeja e pode estar além do limite do mundo
var _frame_back := {}  # câmera de antes do `frame_plots` ({center, zoom}); vazio = nada a devolver
var _unframing := {}
var _sheet_open := false
## Fundo (céu, paisagem, nuvens) vindo de "backdrop" no JSON; parallax = fração do movimento da câmera.
var _has_backdrop := false
var _parallax := 0.25
var _horizon := HORIZON_DEFAULT
var _far_texture: Texture2D
var _ground_detail: WorldGround
var _clouds: Array[Sprite2D] = []
var _cloud_speeds: Array[float] = []
var _clouds_ready := false
## Seta do "Ir": pulsa sobre o objeto do destino até o próximo toque (ou alguns segundos).
var _pointer: Node2D
var _label_intro_until := 0.0
var _hold_timer: Timer
var _held_label: WorldLabel
var _held_until := 0.0
var _sparks: Dictionary = {}
var _places_initialized := false
var _label_tick := 0.0
const SPOT_ZOOM := 1.35  # quanto a câmera chega perto do que está à venda
const SPOT_SECONDS := 0.48
## A bandeja de ação está arrastando um item: o mundo não move a câmera nem trata toques.
var tray_dragging := false
## Toque que fechou a bandeja: some junto com o resto do gesto (não planta nem arrasta sem querer).
var _swallow_touch := false
## Pesca na lagoa (só no Sítio): o fluxo (painel, boia, minigame, resultado) e as bolhas quentes.
var _has_lake := false
const LAKE_APPROACH := 0.35
var _lake_opening := false
var _hands: FarmHands  # só em sala com canteiros
var _npc_intro_waiting := false

@onready var _content: Control = %Content
@onready var _background: TextureRect = %Background
@onready var _world: Node2D = %World
var _behind_layer: Node2D


func _ready() -> void:
	var perf_ready := PerfRecorder.begin()
	_hold_timer = Timer.new()
	_hold_timer.one_shot = true
	_hold_timer.wait_time = 0.5
	_hold_timer.timeout.connect(_hold_name)
	add_child(_hold_timer)
	add_to_group("room_views")  # o "Ir" de uma receita acha a sala do mundo (open_station_tray)
	_room = Database.room(room_id)
	var perf_part := PerfRecorder.begin()
	_background.texture = load(_room["background"])
	PerfRecorder.end("room.load_background", perf_part)
	_content.size = _vec(_room.background_size) if _room.has("background_size") else _background.texture.get_size()
	_background.size = _content.size
	var bleed := _bleed()
	if not bleed.is_empty():
		_background.position = -Vector2(bleed[0], bleed[1])
		_background.size += Vector2(bleed[0] + bleed[2], bleed[1] + bleed[3])
	perf_part = PerfRecorder.begin()
	_setup_backdrop()
	PerfRecorder.end("room.setup_backdrop", perf_part)
	perf_part = PerfRecorder.begin()
	_spawn_edge_cover()
	PerfRecorder.end("room.spawn_edge_cover", perf_part)
	var perf := PerfRecorder.begin()
	_spawn_objects()
	PerfRecorder.end("room.spawn_objects", perf)
	if _room.has("life"):
		perf = PerfRecorder.begin()
		_spawn_life()
		PerfRecorder.end("room.spawn_life", perf)
	perf = PerfRecorder.begin()
	_build_navigation()
	PerfRecorder.end("room.build_navigation", perf)
	perf_part = PerfRecorder.begin()
	_spawn_dog()
	PerfRecorder.end("room.spawn_dog", perf_part)
	if world_id == "":
		world_id = room_id
	perf_part = PerfRecorder.begin()
	_spawn_npcs()
	PerfRecorder.end("room.spawn_npcs", perf_part)
	_sync_friends()
	Events.state_changed.connect(_sync_friends)
	var friend_timer := Timer.new()
	friend_timer.wait_time = 60.0
	friend_timer.autostart = true
	friend_timer.timeout.connect(_sync_friends)
	add_child(friend_timer)
	perf_part = PerfRecorder.begin()
	_spawn_labels()
	PerfRecorder.end("room.spawn_labels", perf_part)
	perf_part = PerfRecorder.begin()
	_spawn_regions()
	PerfRecorder.end("room.spawn_regions", perf_part)
	for data: Dictionary in _room.get("route_markers", []):
		var indicator := RouteIndicator.new()
		indicator.group = data.get("group", "")
		indicator.site = data.get("site", "")
		indicator.position = _vec(data.pos)
		indicator.z_index = 4
		_world.add_child(indicator)
		_route_markers.append(indicator)
	if _room.get("points", {}).has("walk_marker"):
		_walk_marker = WalkIndicator.new()
		_walk_marker.position = _point("walk_marker")
		_walk_marker.z_index = 4
		_world.add_child(_walk_marker)
	perf_part = PerfRecorder.begin()
	_setup_fishing()
	PerfRecorder.end("room.setup_fishing", perf_part)
	Events.state_changed.connect(_refresh_ownership)
	Events.state_changed.connect(_refresh_gated)
	Events.state_changed.connect(_refresh_projects)
	Events.project_gathered.connect(_on_project_gathered)
	Events.state_changed.connect(_refresh_find)
	Events.state_changed.connect(_refresh_world)
	Events.state_changed.connect(_refresh_buy_marks)
	visibility_changed.connect(_refresh_buy_marks)
	Events.world_activity.connect(_on_world_activity)
	visibility_changed.connect(_check_npc_intro)
	_check_npc_intro.call_deferred()  # a sala pode nascer já visível (primeira viagem ao mundo)
	_refresh_ownership()
	PerfRecorder.end("room.ready", perf_ready)
	PerfRecorder.mark("room_ready", room_id)
	_refresh_gated()
	_refresh_projects()
	_refresh_find()
	# Botões +/− saíram (a pinça, o duplo toque e a roda do mouse bastam); os nós ficam escondidos.
	$ZoomControls.visible = false
	%ZoomIn.pressed.connect(func() -> void: _zoom_at(size / 2.0, _zoom * ZOOM_STEP))
	%ZoomOut.pressed.connect(func() -> void: _zoom_at(size / 2.0, _zoom / ZOOM_STEP))
	_build_recenter_button()
	Events.sheet_closed.connect(_on_sheet_closed)
	Events.sheet_requested.connect(_on_sheet_requested)
	Events.plot_tray_requested.connect(_on_plot_tray_requested)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_hold_timer.stop()
			_still_busy_effects()
			if is_instance_valid(_held_label): _held_label.hide()
			_held_label = null
			if CookTogether.current() == null and not KitchenPanel.covering():  # a cozinha e o Cozinhar junto só escondem a sala
				close_tray())
	resized.connect(_on_resized)
	_show_whole_room.call_deferred()
	var timer := Timer.new()
	timer.wait_time = 1.0 / OBJECT_FPS
	timer.timeout.connect(_animate_fast)
	add_child(timer)
	timer.start()
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree(): _refresh_world.call_deferred())


# --- Navegação (usada pelo DogWorld) -----------------------------------------

## Caminho pelo piso, desviando dos móveis. Pontos em pixels do fundo.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if _walkable.is_empty():
		return PackedVector2Array()
	return _nav.get_point_path(_nearest_walkable(from), _nearest_walkable(to))


## Caminho liso (o que quem anda percorre de fato): `find_path` esticado, arredondado e amostrado a cada 3 px.
func walk_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var perf := PerfRecorder.begin()
	var path := WalkPath.build(find_path(from, to), from, segment_free)
	PerfRecorder.end("room.walk_path", perf)
	return path


## O segmento inteiro está no chão livre? Percorre todas as células atravessadas (não só amostras).
func segment_free(a: Vector2, b: Vector2) -> bool:
	var width := _free_size.x
	var height := _free_size.y
	var x := floori(a.x / NAV_CELL)
	var y := floori(a.y / NAV_CELL)
	var end_x := floori(b.x / NAV_CELL)
	var end_y := floori(b.y / NAV_CELL)
	var delta := b - a
	var step_x := 1 if delta.x > 0.0 else -1
	var step_y := 1 if delta.y > 0.0 else -1
	var next_x := INF if delta.x == 0.0 else (float((x + maxi(step_x, 0)) * NAV_CELL) - a.x) / delta.x
	var next_y := INF if delta.y == 0.0 else (float((y + maxi(step_y, 0)) * NAV_CELL) - a.y) / delta.y
	var across_x := INF if delta.x == 0.0 else NAV_CELL / absf(delta.x)
	var across_y := INF if delta.y == 0.0 else NAV_CELL / absf(delta.y)
	for i in absi(end_x - x) + absi(end_y - y) + 1:
		if x < 0 or y < 0 or x >= width or y >= height or _free_mask[x * height + y] == 0:
			return false
		if x == end_x and y == end_y:
			break
		if next_x < next_y:
			next_x += across_x
			x += step_x
		else:
			next_y += across_y
			y += step_y
	return true


## Esta sala desenha os bonecos ilustrados (`iso_figures`) no lugar dos sprites?
func iso_figures() -> bool:
	return bool(_room.get("iso_figures", false))


## Quanto a tela achata a vertical do chão nesta sala.
func floor_squash() -> float:
	return float(_room.get("floor_squash", WalkMover.DEFAULT_SQUASH))


# --- Onde dá para parar -------------------------------------------------------

## Móvel que o jogador usa: estação, criação, canteiro, depósito (geladeira, baú, silo, armazém) ou "use_first".
## Coisas do Tiro (caminha, sofá, tigela) e enfeites ficam de fora.
func _is_use_object(sprite: Sprite2D) -> bool:
	if not sprite.visible or sprite.texture == null or sprite.has_meta("house_item"):
		return false
	if sprite.has_meta("upgrade") and not GameState.has_upgrade(sprite.get_meta("upgrade")):
		return false
	if sprite.has_meta("use_first") or sprite.has_meta("station") or sprite.has_meta("animal_station") or sprite.has_meta("plot"):
		return true
	var action := str(sprite.get_meta("action", ""))
	if not action.begins_with("place:"):
		return false
	var panel := str(Database.worlds.get(world_id, {}).get("places", {}).get(action.trim_prefix("place:"), {}).get("panel", ""))
	return panel == "fridge" or panel.begins_with("storage:")


func _use_objects() -> Array[Sprite2D]:
	var result: Array[Sprite2D] = []
	for sprite: Sprite2D in _objects:
		if _is_use_object(sprite):
			result.append(sprite)
	return result


## Maior fração de um móvel de uso que o corpo parado em `point` cobriria estando na frente dele.
func _use_cover(point: Vector2, walker: Node2D, objects: Array[Sprite2D]) -> float:
	var body_size := _body_size(walker, (DOG_BODY if walker is DogWorld else NPC_BODY) * float(_room.get("dog_scale", 1.0)) / HOME_SCALE)
	var body := Rect2(point.x - body_size.x / 2.0, point.y - body_size.y, body_size.x, body_size.y)
	var worst := 0.0
	for sprite: Sprite2D in objects:
		var drawing := Rect2(sprite.position + sprite.offset * sprite.scale, sprite.texture.get_size() * sprite.scale)
		var area := drawing.grow_individual(-drawing.size.x * 0.1, -drawing.size.y * 0.1, -drawing.size.x * 0.1, -drawing.size.y * 0.1)
		if not body.intersects(area):
			continue
		var front := _front_y(sprite.get_meta("footprint"), point.x) if sprite.has_meta("footprint") else drawing.end.y
		if point.y > front:
			worst = maxf(worst, body.intersection(area).get_area() / area.get_area())
	return worst


## Parado em `point` ele taparia um móvel que se usa?
func covers_use_object(point: Vector2, walker: Node2D) -> bool:
	return _use_cover(point, walker, _use_objects()) > REST_COVER_MAX


## Outro personagem está parado (ou indo parar) colado em `point`?
func crowded(point: Vector2, walker: Node2D) -> bool:
	var others: Array[Node2D] = []
	if is_instance_valid(_dog) and _dog.visible:
		others.append(_dog)
	for npc: NpcWorld in _npcs:
		if is_instance_valid(npc) and npc.visible:
			others.append(npc)
	var squash := floor_squash()
	for other: Node2D in others:
		if other == walker:
			continue
		var mover: WalkMover = other.get("mover")
		var spot := mover.goal if mover.active() else other.position
		if absf(spot.x - point.x) < REST_SIDE and absf(spot.y - point.y) / squash < REST_DEPTH:
			return true
	return false


## Dá para ficar parado ali?
func rest_clear(point: Vector2, walker: Node2D) -> bool:
	return not crowded(point, walker) and not covers_use_object(point, walker)


## Ponto livre para descansar: perto de `near` (até `radius`), ou no chão todo a 70 px de quem anda.
## Sem nenhum livre, devolve o menos pior.
func rest_point(walker: Node2D, near := Vector2.INF, radius := 0.0) -> Vector2:
	if _walkable.is_empty():
		return walker.position
	var objects := _use_objects()
	var best := walker.position
	var best_cost := INF
	var on_screen := _stroll_points() if near == Vector2.INF else PackedVector2Array()
	for attempt in REST_TRIES:
		var point: Vector2
		if near != Vector2.INF:
			# Sem lugar no raio pedido, a segunda metade das tentativas procura mais longe.
			point = floor_point_near(near, maxf(radius, 12.0) * (1.0 if attempt < REST_TRIES / 2 else 2.0))
		else:
			# Sem lugar bom na parte à vista, a segunda metade das tentativas vale o chão todo.
			if not on_screen.is_empty() and attempt < REST_TRIES / 2:
				point = on_screen[randi() % on_screen.size()]
			else:
				point = _nav.get_point_position(_walkable.pick_random())
			if point.distance_to(walker.position) < 70.0:
				continue
		var cost := _use_cover(point, walker, objects)
		cost = (cost if cost > REST_COVER_MAX else 0.0) + (1.0 if crowded(point, walker) else 0.0)
		if cost < best_cost and not find_path(walker.position, point).is_empty():
			best = point
			best_cost = cost
			if cost == 0.0:
				break
	return best


## Lugares de vida da sala ("spots" no JSON) já liberados.
func life_spots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for spot: Dictionary in _room.get("spots", []):
		if not spot.has("upgrade") or GameState.has_upgrade(spot.upgrade):
			result.append(spot)
	return result


func random_floor_point(from: Vector2) -> Vector2:
	if _walkable.is_empty():
		return from
	var on_screen := _stroll_points()
	for attempt in 20:
		var target := on_screen[randi() % on_screen.size()] if not on_screen.is_empty() and attempt < 10 else _nav.get_point_position(_walkable.pick_random())
		if not find_path(from, target).is_empty():
			return target
	return from


## Parte da sala que está na tela (unidades de sala), sem HUD, abas e a margem.
func visible_floor_rect() -> Rect2:
	var inset := _cover_inset()
	var top := inset.x if inset.x > 0.0 else NEAR_HUD
	var bottom := inset.y if inset.y > 0.0 else NEAR_HUD
	var from := (Vector2(0.0, top) - _content.position) / _zoom
	var to := (Vector2(size.x, size.y - bottom) - _content.position) / _zoom
	return Rect2(from, to - from).grow(-NEAR_MARGIN)


## Chão à vista para o passeio "por perto"; vazio = vale o chão todo (1 em 5, sala sem bonecos ou sem câmera).
func _stroll_points() -> PackedVector2Array:
	if not iso_figures() or not _framed or randf() >= NEAR_CHANCE:
		return PackedVector2Array()
	return _visible_floor_points()


func _visible_floor_points() -> PackedVector2Array:
	var area := visible_floor_rect()
	var key: Array = [area, navigation_revision]
	if key != _near_key:
		_near_key = key
		_near_points = PackedVector2Array()
		for cell: Vector2i in _walkable:
			var point := _nav.get_point_position(cell)
			if area.has_point(point):
				_near_points.append(point)
	return _near_points


## Largura × altura do corpo em pé (unidades de sala): o boneco informa; sem boneco (outros mundos) vale `fallback`.
func _body_size(walker: Node2D, fallback: Vector2) -> Vector2:
	return walker.call("body_size") if iso_figures() and walker.has_method("body_size") else fallback


## Ponto do chão a até `radius` px de `center` (quem acompanha alguém usa isto).
func floor_point_near(center: Vector2, radius: float) -> Vector2:
	if _walkable.is_empty():
		return center
	for attempt in 16:
		var point := center + Vector2.from_angle(randf() * TAU) * randf_range(10.0, radius)
		var cell := Vector2i((point / NAV_CELL).floor())
		if _nav.is_in_boundsv(cell) and not _nav.is_point_solid(cell):
			return _nav.get_point_position(cell)
	return nearest_floor_point(center)


## Personagem do mundo pelo id (null se não estiver nesta sala).
func npc_node(npc_id: String) -> NpcWorld:
	for npc: NpcWorld in _npcs:
		if npc.npc_id == npc_id:
			return npc
	# Visitante da Praça (o Fred): o mesmo nome "dog_<amigo>" dos cães de enfeite acha quem está lá agora.
	for npc: NpcWorld in _npcs:
		if npc.friend_id != "" and npc_id == "dog_" + npc.friend_id:
			return npc
	return null


## Reutiliza a IA, escala e navegação dos NPCs. Só recria quem entrou/saiu da janela.
func _sync_friends() -> void:
	var perf := PerfRecorder.begin()
	_sync_friends_inner()
	PerfRecorder.end("room.sync_friends", perf)


func _sync_friends_inner() -> void:
	var desired: Array[String] = []
	if world_id == "park":
		for id: String in GameState.friends_present():
			if str(GameState.friend_def(id).get("npc", "")) == "":
				desired.append(id)
	elif world_id == "house":
		for id: String in Database.friends.friends:
			if bool(GameState.friend_state.entry(id).visit_pending):
				desired.append(id)
	for npc: NpcWorld in _npcs.duplicate():
		if npc.npc_id != "":
			continue
		if npc.friend_id not in desired:
			_npcs.erase(npc)
			npc.react()
			var goodbye := npc.create_tween()
			goodbye.tween_property(npc, "modulate:a", 0.0, 0.5)
			goodbye.tween_callback(npc.queue_free)
		else:
			desired.erase(npc.friend_id)
	for id: String in desired:
		var npc := NpcWorld.new()
		npc.friend_id = id
		npc.friend_visit = world_id == "house"
		npc.room = self
		npc.scale = Vector2.ONE * float(_room.get("dog_scale", 1.0))
		npc.home = nearest_floor_point(_point("friend_visit" if npc.friend_visit else "friend_1"))
		npc.position = floor_point_near(npc.home, 24.0)
		_world.add_child(npc)
		_npcs.append(npc)


func nearest_floor_point(point: Vector2) -> Vector2:
	return _nav.get_point_position(_nearest_walkable(point)) if not _walkable.is_empty() else point


## Máscaras do chão guardadas por sala (vale para o processo todo, e entre visitas): { cells, floor: PackedByteArray
## (1 = o centro da célula está dentro do chão), polys: { chave do polígono: PackedInt32Array com as células
## cujo centro cai dentro dele } }. O chão e cada polígono bloqueado são estáticos; só o CONJUNTO de bloqueios muda
## com as compras, então recalcular a navegação vira subtrair listas prontas em vez de testar ~70 mil pontos.
static var _nav_masks: Dictionary = {}
## Assinatura do que bloqueia na última montagem: igual = nada a refazer (o `_ready` chamava 3× por sala).
var _nav_signature := ""


func _build_navigation() -> void:
	if not _room.has("floor"):
		return  # sala sem chão andável: só toques
	var perf_nav := PerfRecorder.begin()
	var cells := Vector2i((_content.size / NAV_CELL).ceil())
	_nav.region = Rect2i(Vector2i.ZERO, cells)
	_nav.cell_size = Vector2.ONE * NAV_CELL
	_nav.offset = Vector2.ONE * NAV_CELL / 2.0
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.update()

	var floor_area := _polygon(_room["floor"])
	var margin: float = float(_room.get("navigation_margin", NAV_CELL / 2.0))
	var blocked: Array[PackedVector2Array] = []
	for obstacle: Dictionary in _room.get("obstacles", []):
		blocked.append(_polygon(obstacle["polygon"]))
	for region: Dictionary in _room.get("regions", []):
		if region_error(region) != "":
			blocked.append(_polygon(region.polygon))
	for data: Dictionary in _room.get("objects", []):
		if data.has("footprint"):
			if data.has("animal_station") and int(data.animal_slot) >= GameState.animal_count(data.animal_station):
				continue
			if data.has("upgrade") and not GameState.has_upgrade(data.upgrade):
				continue
			if data.has("requirements") and GameState.requirement_error(data.requirements) != "":
				continue
			if data.has("hide_seen") and GameState.progress.seen.get(data.hide_seen, false):
				continue
			if _replaced(data.get("hidden_by", [])):
				continue
			if data.has("project") and GameState.project_visual(data.project) == "":
				continue
			blocked.append(_polygon(data["footprint"]))

	# Caixa de cada polígono: só testa o polígono quando o ponto cai dentro dela (mapas grandes, como o Sítio,
	# têm muitas células e dezenas de obstáculos).
	var boxes: Array[Rect2] = []
	for area in blocked:
		boxes.append(_poly_box(area))
	var floor_box := _poly_box(floor_area)
	var is_open := func(sample: Vector2) -> bool:
		if not floor_box.has_point(sample) or not point_in_polygon(sample, floor_area):
			return false
		for i in blocked.size():
			if boxes[i].has_point(sample) and point_in_polygon(sample, blocked[i]):
				return false
		return true
	var keys: Array[String] = []
	for area in blocked:
		keys.append(str(hash(area)))
	var signature := "%s|%s|%d|%s" % [room_id, cells, hash(floor_area), ",".join(keys)]
	if signature == _nav_signature and not _walkable.is_empty():
		# O conjunto de bloqueios é o mesmo da montagem anterior: o chão não muda, não há o que recalcular. A revisão
		# ainda avança (quem anda reavalia o caminho, como antes) e os testes seguem contando o pedido.
		navigation_revision += 1
		PerfRecorder.end("room.nav_skip", perf_nav)
		return
	_nav_signature = signature
	_walkable.clear()
	if is_equal_approx(margin, NAV_CELL):
		# Margem de uma célula: os pontos de amostra caem sobre os centros das células vizinhas, então cada centro é
		# testado uma vez só. `navigation_full_cell` exige também os vizinhos dos lados (bloco 3x3), para que nem um
		# obstáculo pequeno (placa, poste) fique entre dois pontos testados e seja cortado na diagonal.
		var masks := _nav_masks_for(cells, floor_area, floor_box)
		var open: PackedByteArray = (masks.floor as PackedByteArray).duplicate()
		for i in blocked.size():
			var covered: PackedInt32Array = _nav_poly_cells(masks, keys[i], blocked[i], boxes[i], cells)
			for index: int in covered:
				open[index] = 0
		# Índice plano (x * altura + y): uma célula só é livre se ela e os vizinhos do padrão estão abertos (e dentro
		# do mapa). Tudo começa sólido de uma vez só; só as livres são liberadas (poucas chamadas ao AStarGrid2D).
		var h := cells.y
		var full_cell := bool(_room.get("navigation_full_cell", false))
		_nav.fill_solid_region(_nav.region, true)
		for x in range(1, cells.x - 1):
			var base := x * h
			for y in range(1, h - 1):
				var c := base + y
				if open[c] == 0 or open[c - h - 1] == 0 or open[c + h - 1] == 0 or open[c - h + 1] == 0 or open[c + h + 1] == 0:
					continue
				if full_cell and (open[c - 1] == 0 or open[c + 1] == 0 or open[c - h] == 0 or open[c + h] == 0):
					continue
				var cell := Vector2i(x, y)
				_nav.set_point_solid(cell, false)
				_walkable.append(cell)
	else:
		var offsets: Array[Vector2] = [Vector2.ZERO, Vector2(-margin, -margin), Vector2(margin, -margin), Vector2(-margin, margin), Vector2(margin, margin)]
		for x in cells.x:
			for y in cells.y:
				var cell := Vector2i(x, y)
				var center := _nav.get_point_position(cell)
				var solid := false
				# Margem das patas nos mapas externos; inclui os cantos da célula
				# para os segmentos diagonais não cortarem as bordas dos obstáculos.
				for offset: Vector2 in offsets:
					if not is_open.call(center + offset):
						solid = true
						break
				_nav.set_point_solid(cell, solid)
				if not solid:
					_walkable.append(cell)
	if bool(_room.get("main_floor_only", false)):
		_keep_main_floor()
	_free_size = cells
	_free_mask = PackedByteArray()
	_free_mask.resize(cells.x * cells.y)
	for cell: Vector2i in _walkable:
		_free_mask[cell.x * cells.y + cell.y] = 1
	navigation_revision += 1
	PerfRecorder.end("room.nav_build", perf_nav)


## Máscara do chão (centros das células dentro do polígono do chão), calculada uma vez por sala.
func _nav_masks_for(cells: Vector2i, floor_area: PackedVector2Array, floor_box: Rect2) -> Dictionary:
	var masks: Dictionary = _nav_masks.get(room_id, {})
	var floor_key := str(hash(floor_area))
	if masks.is_empty() or masks.cells != cells or masks.floor_key != floor_key:
		var floor_mask := PackedByteArray()
		floor_mask.resize(cells.x * cells.y)
		var half := NAV_CELL / 2.0
		for x in cells.x:
			var px := x * NAV_CELL + half
			if px < floor_box.position.x or px >= floor_box.end.x:
				continue
			for y in cells.y:
				var sample := Vector2(px, y * NAV_CELL + half)
				if floor_box.has_point(sample) and point_in_polygon(sample, floor_area):
					floor_mask[x * cells.y + y] = 1
		masks = {"cells": cells, "floor_key": floor_key, "floor": floor_mask, "polys": {}}
		_nav_masks[room_id] = masks
	return masks


## Células (índice x * altura + y) cujo centro cai dentro de um polígono bloqueado; calculado uma vez por polígono.
func _nav_poly_cells(masks: Dictionary, key: String, poly: PackedVector2Array, box: Rect2, cells: Vector2i) -> PackedInt32Array:
	var polys: Dictionary = masks.polys
	if polys.has(key):
		return polys[key]
	var covered := PackedInt32Array()
	var half := NAV_CELL / 2.0
	var x0 := maxi(0, floori(box.position.x / NAV_CELL) - 1)
	var x1 := mini(cells.x - 1, ceili(box.end.x / NAV_CELL) + 1)
	var y0 := maxi(0, floori(box.position.y / NAV_CELL) - 1)
	var y1 := mini(cells.y - 1, ceili(box.end.y / NAV_CELL) + 1)
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			var sample := Vector2(x * NAV_CELL + half, y * NAV_CELL + half)
			if box.has_point(sample) and point_in_polygon(sample, poly):
				covered.append(x * cells.y + y)
	polys[key] = covered
	return covered


static func _poly_box(poly: PackedVector2Array) -> Rect2:
	var box := Rect2(poly[0], Vector2.ZERO)
	for point in poly:
		box = box.expand(point)
	return box


## Ponto dentro do polígono. O Geometry2D erra a conta quando a reta interna do teste passa exatamente por um
## vértice (polígonos com muitos vértices, como o contorno do rio): um ponto longe pode sair "dentro". Três
## pontinhos quase iguais votam, e o erro de um só não decide.
static func point_in_polygon(point: Vector2, poly: PackedVector2Array) -> bool:
	var a := Geometry2D.is_point_in_polygon(point, poly)
	var b := Geometry2D.is_point_in_polygon(point + Vector2(0.0137, 0.0071), poly)
	if a == b:
		return a
	return Geometry2D.is_point_in_polygon(point + Vector2(-0.0093, 0.0119), poly)


## Só a maior região conectada do chão fica andável: frestas e cantos isolados (que dependem do que já foi
## construído) viram parede, assim o Tiro e os NPCs nunca sorteiam um destino onde ficariam presos.
func _keep_main_floor() -> void:
	# Busca em largura/profundidade por índice plano (x * altura + y) em vetores compactos: o mesmo resultado da
	# versão com dicionários de Vector2i, bem mais barato em mapas grandes.
	var h := _nav.region.size.y
	var free := PackedByteArray()
	free.resize(_nav.region.size.x * h)
	for cell in _walkable:
		free[cell.x * h + cell.y] = 1
	var comp := PackedInt32Array()
	comp.resize(free.size())
	var best_id := 0
	var best_size := 0
	var next_id := 0
	var stack := PackedInt32Array()
	for cell in _walkable:
		var start := cell.x * h + cell.y
		if comp[start] != 0:
			continue
		next_id += 1
		comp[start] = next_id
		stack.clear()
		stack.append(start)
		var count := 0
		while not stack.is_empty():
			var c := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			count += 1
			var y := c % h
			var n := c + 1
			if y + 1 < h and free[n] == 1 and comp[n] == 0:
				comp[n] = next_id
				stack.append(n)
			n = c - 1
			if y > 0 and free[n] == 1 and comp[n] == 0:
				comp[n] = next_id
				stack.append(n)
			n = c + h
			if n < free.size() and free[n] == 1 and comp[n] == 0:
				comp[n] = next_id
				stack.append(n)
			n = c - h
			if n >= 0 and free[n] == 1 and comp[n] == 0:
				comp[n] = next_id
				stack.append(n)
		if count > best_size:
			best_size = count
			best_id = next_id
	if best_size == _walkable.size():
		return
	var kept: Array[Vector2i] = []
	for cell in _walkable:
		if comp[cell.x * h + cell.y] == best_id:
			kept.append(cell)
		else:
			_nav.set_point_solid(cell, true)
	_walkable = kept


func _nearest_walkable(point: Vector2) -> Vector2i:
	var cell := Vector2i((point / NAV_CELL).floor())
	if _nav.is_in_boundsv(cell) and not _nav.is_point_solid(cell):
		return cell
	var best := _walkable[0]
	for candidate in _walkable:
		if Vector2(candidate).distance_squared_to(Vector2(cell)) < Vector2(best).distance_squared_to(Vector2(cell)):
			best = candidate
	return best


# --- Montagem ----------------------------------------------------------------

func _spawn_objects() -> void:
	PlotView.px = float(_room.get("plot_px", PlotView.DEFAULT_PX))
	for data: Dictionary in _room.get("objects", []):
		if data.get("slice", false):
			_spawn_sliced(load(data["sprite"]), _vec(data["pos"]))
			continue
		var sprite := Sprite2D.new()
		sprite.name = data["id"]
		sprite.texture = load(data["sprite"])
		# Origem no meio da base do sprite: é o ponto usado na ordenação por Y.
		sprite.centered = false
		# Arte em alta resolução: "scale" < 1 (2 px por unidade da sala). Precisa vir antes do `sort_shift`.
		sprite.scale = Vector2.ONE * float(data.get("scale", 1.0))
		# Tapete e afins ficam no chão, mas ordenam como se estivessem mais ao fundo (o Tiro passa por cima).
		var sort_shift := float(data.get("sort_shift", 0.0))
		sprite.set_meta("sort_shift", sort_shift)
		sprite.position = _vec(data["pos"]) - Vector2(0.0, sort_shift)
		sprite.offset = _base_offset(sprite)
		if data.has("hidden_by"):
			sprite.set_meta("hidden_by", data.hidden_by)
		if data.get("silhouette", false):
			sprite.set_meta("silhouette", true)
		if data.has("decor"):
			var decor := HouseDecor.new()
			decor.name = "Decor"
			decor.configure(data, sprite.texture.get_size())
			sprite.add_child(decor)
		# Objetos apoiados em móveis podem ficar acima das fatias do cenário.
		sprite.z_index = int(data.get("z_index", 0))
		sprite.set_meta("action", data.get("action", ""))
		if data.has("touch_minimum"):
			sprite.set_meta("touch_minimum", float(data.touch_minimum))
		sprite.set_meta("decoration", data.get("decoration", false))
		# Recorte de algo pintado no fundo (casa, árvore): só serve para o Tiro passar atrás; o toque vai para o que
		# estiver embaixo (zona da casa, banca...).
		sprite.set_meta("pass_tap", data.get("pass_tap", false))
		if data.has("animal_station"):
			if _room.get("depth_sort", false):
				sprite.z_index = 1  # o pátio desenhado na construção fica atrás dos bichos
			sprite.set_meta("animal_station", data.animal_station)
			sprite.set_meta("animal_slot", int(data.animal_slot))
		if data.has("route_group"):
			var indicator := RouteIndicator.new()
			indicator.name = "RouteIndicator"
			indicator.group = data.route_group
			indicator.z_index = 2
			if _room.has("background_bleed"):
				indicator.anchor = Vector2(0, minf(-48.0, _top_of(sprite) - 16.0))
			sprite.add_child(indicator)
		if data.get("animal_idle", false):
			sprite.set_meta("idle_offset", sprite.offset)
		sprite.set_meta("approach", _vec(data.get("approach", data["pos"])))
		if data.has("footprint"):
			sprite.set_meta("footprint", _polygon(data.footprint))
		if data.get("use_first", false):
			sprite.set_meta("use_first", true)
		if data.has("region"):
			sprite.set_meta("region", data.region)
		if data.has("requirements"):
			sprite.set_meta("requirements", data.requirements)
		if data.has("seen_sprite"):
			sprite.set_meta("seen_sprite", data.seen_sprite)
		if data.has("hide_seen"):
			sprite.set_meta("hide_seen", data.hide_seen)
		if data.has("project"):
			# Obra comunitária: o desenho muda a cada fase entregue (`project_sprites[visual_state]`).
			sprite.set_meta("project", data.project)
			sprite.set_meta("project_sprites", data.get("project_sprites", {}))
			sprite.set_meta("base_texture_path", data.sprite)
			var project_marker := WorldBalloon.new()
			project_marker.name = "ProjectMarker"
			project_marker.show_caption = true
			sprite.add_child(project_marker)
		if data.get("greenhouse_indicator", false):
			var greenhouse_balloon := GreenhouseIndicator.new()
			greenhouse_balloon.name = "GreenhouseIndicator"
			greenhouse_balloon.z_index = 2
			greenhouse_balloon.anchor = Vector2(0, minf(-48.0, _top_of(sprite) - 16.0))
			sprite.add_child(greenhouse_balloon)
		if data.has("station"):
			sprite.set_meta("station", data.station)
			var indicator := StationIndicator.new()
			indicator.name = "ProductionIndicator"
			indicator.station_id = data.station
			indicator.z_index = 2
			if _room.has("background_bleed"):  # apartamento: o balão fica em cima do móvel, não no meio dele
				indicator.anchor = Vector2(0, minf(-48.0, _top_of(sprite) - 16.0))
			if data.has("balloon_at"):  # onde os botões da tela não cobrem o balão (px do desenho)
				indicator.anchor = Vector2(float(data.balloon_at[0]), float(data.balloon_at[1]))
			sprite.add_child(indicator)
		if data.has("upgrade"):
			sprite.set_meta("upgrade", data.upgrade)
			var marker := BuyMark.new()
			marker.name = "PurchaseMarker"
			marker.price = _buy_price(data.upgrade)
			marker.z_as_relative = false
			marker.z_index = 4  # acima das plantas e do capim da frente
			if data.has("buy_at"):  # o lugar vazio onde a coisa vai ficar: o balão pousa no chão dele
				marker.anchor = _vec(data.buy_at) - sprite.position - BuyMark.TIP
			sprite.add_child(marker)
			for depot: String in Database.progression.storage:
				if Database.progression.storage[depot].building == data.upgrade:
					sprite.set_meta("depot", depot)
					var higher := BuyMark.new()
					higher.name = "UpMark"
					higher.up = true
					higher.anchor = Vector2(0.0, _top_of(sprite) - 14.0)
					if data.has("up_at"):  # onde os botões da tela não cobrem a seta (px do desenho)
						higher.anchor = Vector2(float(data.up_at[0]), float(data.up_at[1]))
					higher.hide()
					sprite.add_child(higher)
		if data.has("busy_frames"):
			# Estação com animação enquanto produz (ex.: fogão cozinhando).
			sprite.set_meta("station", data["station"])
			sprite.set_meta("base_texture", sprite.texture)
			sprite.set_meta("busy_frames", _load_frames(data["busy_frames"]))
		if data.has("station") and data.has("busy_sprite"):
			sprite.set_meta("base_texture", sprite.texture)
			sprite.set_meta("busy_sprite", load(data.busy_sprite))
		if data.has("plot"):
			# Canteiro: as camadas (terra, planta, sinais) são do `PlotView`, criado abaixo.
			sprite.set_meta("plot", int(data["plot"]))
			# Centro e meia-largura/altura do losango no chão: achar o canteiro sob o dedo (plot_at).
			var diamond := _polygon(data.get("footprint", []))
			if not diamond.is_empty():
				var bounds := Rect2(diamond[0], Vector2.ZERO)
				for corner in diamond:
					bounds = bounds.expand(corner)
				sprite.set_meta("plot_center", bounds.get_center())
				sprite.set_meta("plot_half", bounds.size / 2.0)
		if data.get("always_behind", false):
			# Canteiros: camada própria logo abaixo do mundo, então Tiro e personagens sempre passam na frente.
			if _behind_layer == null:
				_behind_layer = Node2D.new()
				_behind_layer.name = "BehindLayer"
				_world.get_parent().add_child(_behind_layer)
				_world.get_parent().move_child(_behind_layer, _world.get_index())
			_behind_layer.add_child(sprite)
		else:
			_world.add_child(sprite)
			if data.has("station") and data.has("busy_steam"):
				_steams[sprite.name] = _spawn_steam(sprite, _vec(data.busy_steam))
			if data.has("station") and data.get("busy_shake", false):
				_shakers.append(sprite)
			if _room.get("depth_sort", false) and data.has("footprint") and not data.has("animal_station") and not data.has("plot"):
				sprite.set_meta("depth_footprint", _polygon(data.footprint))
				_depth_sprites.append(sprite)
		_objects.append(sprite)
		if data.has("plot"):
			_add_plot_view(sprite, int(data["plot"]))


## Horta: as camadas de um canteiro e, na primeira vez, as mãos (gestos, botões e o que voa).
func _add_plot_view(sprite: Sprite2D, index: int) -> void:
	if _hands == null:
		_hands = FarmHands.new()
		add_child(_hands)
		_hands.setup(self)
	var view := PlotView.new()
	sprite.add_child(view)
	view.setup(index, sprite.get_meta("plot_center", sprite.position), _world)
	view.fx = _hands.fx


## Canto de cima à esquerda do desenho em pixels do PNG: origem no meio da base, descontado o `sort_shift`
## (que é dado em unidades de sala, por isso dividido pela escala do objeto).
func _base_offset(sprite: Sprite2D) -> Vector2:
	var shift := float(sprite.get_meta("sort_shift", 0.0)) / maxf(absf(sprite.scale.y), 0.001)
	return Vector2(-sprite.texture.get_width() / 2.0, shift - sprite.texture.get_height())


## Topo do desenho em unidades de sala, a partir da origem do sprite (negativo).
func _top_of(sprite: Sprite2D) -> float:
	return sprite.offset.y * absf(sprite.scale.y) if sprite.texture else -40.0


## Fumacinha em `at` (ponto da sala). O nó que ordena por Y fica logo à frente do móvel; quem passa na frente
## dele também passa na frente da fumaça, e os balões (z 2) continuam por cima.
func _spawn_steam(sprite: Sprite2D, at: Vector2) -> CPUParticles2D:
	var holder := Node2D.new()
	holder.name = "Steam_" + str(sprite.name)
	holder.position = Vector2(at.x, sprite.position.y + 1.0)
	holder.z_index = sprite.z_index
	var steam := CPUParticles2D.new()
	steam.name = "Particles"
	steam.position = Vector2(0.0, at.y - holder.position.y)
	steam.emitting = false
	steam.local_coords = true
	steam.amount = STEAM_AMOUNT
	steam.lifetime = STEAM_LIFE
	steam.texture = _soft_circle()
	steam.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	steam.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	steam.emission_sphere_radius = 3.0
	steam.direction = Vector2.UP
	steam.spread = 14.0
	steam.gravity = Vector2.ZERO
	steam.initial_velocity_min = STEAM_RISE / STEAM_LIFE * 0.9
	steam.initial_velocity_max = STEAM_RISE / STEAM_LIFE * 1.1
	steam.scale_amount_min = STEAM_SIZE.y / STEAM_TEXTURE_PX
	steam.scale_amount_max = STEAM_SIZE.y / STEAM_TEXTURE_PX
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, STEAM_SIZE.x / STEAM_SIZE.y))
	grow.add_point(Vector2(1.0, 1.0))
	steam.scale_amount_curve = grow
	steam.color = STEAM_COLOR
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.55, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	steam.color_ramp = fade
	holder.add_child(steam)
	_world.add_child(holder)
	return steam


static func _soft_circle() -> GradientTexture2D:
	if _steam_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
		_steam_texture = GradientTexture2D.new()
		_steam_texture.gradient = gradient
		_steam_texture.fill = GradientTexture2D.FILL_RADIAL
		_steam_texture.fill_from = Vector2(0.5, 0.5)
		_steam_texture.fill_to = Vector2(1.0, 0.5)
		_steam_texture.width = STEAM_TEXTURE_PX
		_steam_texture.height = STEAM_TEXTURE_PX
	return _steam_texture


## Liga/desliga o que mostra que a estação está produzindo: desenho aceso, quadros, fumaça e tremidinha.
func _refresh_busy(sprite: Sprite2D) -> void:
	var busy := GameState.station(sprite.get_meta("station")).is_busy(GameState.now())
	sprite.set_meta("busy", busy)
	if sprite.has_meta("busy_sprite"):
		sprite.texture = sprite.get_meta("busy_sprite" if busy else "base_texture")
	elif sprite.has_meta("busy_frames") and not busy:
		sprite.texture = sprite.get_meta("base_texture")
	if _steams.has(sprite.name):
		# Parou: `emitting` falso deixa as últimas partículas terminarem.
		(_steams[sprite.name] as CPUParticles2D).emitting = busy and not Motion.reduced and is_visible_in_tree()
	if not busy:
		_shake(sprite, 0.0)


## Gira em volta da base; os balões filhos ficam parados.
func _shake(sprite: Sprite2D, angle: float) -> void:
	if sprite.rotation == angle:
		return
	sprite.rotation = angle
	for child: Node in sprite.get_children():
		if child is WorldBalloon:
			(child as WorldBalloon).rotation = -angle


## Sala escondida: nada treme nem solta fumaça.
func _still_busy_effects() -> void:
	for sprite: Sprite2D in _shakers:
		_shake(sprite, 0.0)
	for steam: CPUParticles2D in _steams.values():
		steam.emitting = false


## PNGs de uma pasta, em ordem de nome (frame_00.png, frame_01.png...).
func _load_frames(folder: String) -> Array[Texture2D]:
	var files := Array(ResourceLoader.list_directory(folder))
	files.sort()
	var frames: Array[Texture2D] = []
	for file: String in files:
		if file.ends_with(".png"):
			frames.append(load(folder + file))
	return frames


## Recalcula tudo de uma vez (usado por quem precisa do estado em dia, como testes e capturas).
func _animate_objects() -> void:
	_refresh_world()
	_animate_fast()


## Tique de 8 Hz: o que se mexe (quadros das estações ocupadas, balanço dos animais, piscar do brilho)
## e uma fatia do recálculo lento: cada objeto é recalculado uma vez por segundo, espalhado pelos oito
## tiques para não criar um quadro lento por segundo.
func _animate_fast() -> void:
	if not is_visible_in_tree():
		return
	var perf := PerfRecorder.begin()
	_object_frame += 1
	for sprite in _objects:
		if sprite.has_meta("idle_offset"):
			var phase := float(_object_frame) / OBJECT_FPS + sprite.position.x
			sprite.offset = (sprite.get_meta("idle_offset") as Vector2) + Vector2(sin(phase * 1.5) * 1.3, sin(phase) * 0.8)
		if sprite.has_meta("glowing"):
			var opacity := sprite.self_modulate.a
			sprite.self_modulate = Color(1.12, 1.09, 1.0, opacity) if Motion.reduced or _object_frame % 12 < 6 else Color(1, 1, 1, opacity)
		if sprite.has_meta("busy_frames") and sprite.get_meta("busy", false):
			var frames: Array[Texture2D] = sprite.get_meta("busy_frames")
			if not frames.is_empty(): sprite.texture = frames[_object_frame % frames.size()]
	var slices := int(OBJECT_FPS)
	var slice := _object_frame % slices
	if slice == 0:
		_refresh_find()
		_refresh_markers()
	for i: int in range(slice, _objects.size(), slices):
		_refresh_object(_objects[i])
	if slice == slices / 2:
		_update_bouncer()
	PerfRecorder.end("room.animate_fast", perf)


## Recalcula tudo de uma vez: em state_changed (full: também etiquetas e regiões) e para quem precisa do
## estado em dia na hora, como testes e capturas.
func _refresh_world(full := true) -> void:
	var perf := PerfRecorder.begin()
	_refresh_find()
	if not is_visible_in_tree():
		PerfRecorder.end("room.refresh_world", perf)
		return
	_refresh_markers()
	for sprite in _objects:
		_refresh_object(sprite)
	if full: _place_labels()
	_update_bouncer()
	PerfRecorder.end("room.refresh_world", perf)


## Marcadores que não pertencem a um objeto da sala e o mapa de brilhos do álbum (uma passada só).
func _refresh_markers() -> void:
	var perf := PerfRecorder.begin()
	if _walk_marker:
		_walk_marker.refresh()
	for indicator: RouteIndicator in _route_markers:
		indicator.refresh()
	# Brilho de pista do álbum desligado por enquanto (pedido do Vitor: a pista não é clara para o jogador).
	# Para religar: _glow_map = GameState.album_hint_glow_map()
	_glow_map = {}
	PerfRecorder.end("room.refresh_markers", perf)


## Um objeto: brilho de pista, indicadores, canteiro e quadros de estação ocupada.
func _refresh_object(sprite: Sprite2D) -> void:
	var hint_id := "plot" if sprite.has_meta("plot") else str(sprite.name)
	var glowing := sprite.visible and bool(_glow_map.get(hint_id, false)) and not sprite.has_meta("plot")
	if glowing:
		sprite.set_meta("glowing", true)
	elif sprite.has_meta("glowing"):
		sprite.remove_meta("glowing")
		sprite.self_modulate = Color(1, 1, 1, sprite.self_modulate.a)
	if sprite.has_node("RouteIndicator"):
		(sprite.get_node("RouteIndicator") as RouteIndicator).refresh()
	if sprite.has_node("GreenhouseIndicator"):
		(sprite.get_node("GreenhouseIndicator") as GreenhouseIndicator).refresh()
	if sprite.has_meta("station") and (not sprite.has_meta("upgrade") or GameState.has_upgrade(sprite.get_meta("upgrade"))):
		(sprite.get_node("ProductionIndicator") as StationIndicator).refresh()
		var station_id: String = sprite.get_meta("station")
		var ready := GameState.station(station_id).ready_count(GameState.now())
		if ready > int(_ready_counts.get(station_id, 0)) and _dog:
			_dog.react_at(&"ready", sprite.get_meta("approach"))
		_ready_counts[station_id] = ready
		if station_id == "stove":
			_refresh_recipe_sniff(sprite)
	if sprite.has_meta("plot"):
		_update_plot(sprite)
	if sprite.has_meta("station") and (sprite.has_meta("busy_frames") or sprite.has_meta("busy_sprite") or _steams.has(sprite.name) or sprite in _shakers):
		_refresh_busy(sprite)


func _refresh_recipe_sniff(sprite: Sprite2D) -> void:
	var possible := GameState.recipe_can_sniff()
	var marker := sprite.get_node_or_null("RecipeSniff") as Control
	if marker == null and possible:
		marker = Marks.sniff(SNIFF_SIZE, "RecipeSniff")
		sprite.add_child(marker)
	if marker != null:
		# O focinho é filho do móvel: desfaz a escala dele (mesmo tamanho em qualquer arte), acima do canto direito.
		var factor := 1.0 / maxf(absf(sprite.scale.x), 0.001)
		var half := sprite.texture.get_width() * absf(sprite.scale.x) / 2.0
		marker.scale = Vector2.ONE * factor
		marker.size = Vector2.ONE * SNIFF_SIZE
		marker.position = Vector2(half - 10.0 - SNIFF_SIZE / 2.0, _top_of(sprite) - 10.0 - SNIFF_SIZE / 2.0) * factor
		marker.visible = possible
		if possible and not bool(marker.get_meta("reacted", false)) and _dog != null and not GameState.dog.sleeping:
			marker.set_meta("reacted", true)
			_dog.react_at(&"sniff", sprite.get_meta("approach", sprite.position))
		elif not possible:
			marker.set_meta("reacted", false)


## Orçamento de atenção: só um balão pronto pula por sala (o mais antigo); os outros ficam verdes e parados.
func _update_bouncer() -> void:
	var chosen: WorldBalloon = null
	var balloons: Array[WorldBalloon] = []
	for member: Node in get_tree().get_nodes_in_group("world_balloons"):
		if not is_ancestor_of(member): continue
		var balloon := member as WorldBalloon
		balloons.append(balloon)
		if balloon.state == "ready" and balloon.is_visible_in_tree() and (chosen == null or balloon.ready_since < chosen.ready_since):
			chosen = balloon
	for balloon: WorldBalloon in balloons:
		balloon.bounces = balloon == chosen


## Canteiro: o `PlotView` lê o estado e anima só o que mudou.
func _update_plot(sprite: Sprite2D) -> void:
	var view := PlotView.of(sprite)
	if view != null:
		view.refresh()


## Algum dos upgrades de `hidden_by` já foi comprado? (objeto substituído por outro melhor)
func _replaced(upgrades: Array) -> bool:
	for id: Variant in upgrades:
		if GameState.has_upgrade(str(id)):
			return true
	return false


## Moeda ou material que chega (ou sai) muda o balãozinho de compra na hora: cadeado ou "+".
func _refresh_buy_marks() -> void:
	if not is_visible_in_tree(): return
	for sprite: Sprite2D in _objects:
		if sprite.has_meta("upgrade") and sprite.get_node("PurchaseMarker").visible:
			(sprite.get_node("PurchaseMarker") as BuyMark).can_buy = _payable(sprite.get_meta("upgrade"))
		if sprite.has_meta("depot"):
			(sprite.get_node("UpMark") as BuyMark).visible = _payable_level(sprite) != ""


## O que se compra pronto na banca (o kit do galinheiro) tem o preço e as regras da loja; o resto, os da construção.
func _kit_of(upgrade: String) -> String:
	return str(Database.progression.upgrades.get(upgrade, {}).get("kit", ""))


func _buy_price(upgrade: String) -> int:
	var kit := _kit_of(upgrade)
	return int(Database.progression.shop_items[kit].price if kit != "" else Database.progression.upgrades.get(upgrade, {}).get("cost", 0))


func _payable(upgrade: String) -> bool:
	var kit := _kit_of(upgrade)
	return (GameState.buy_shop_item_error(kit) if kit != "" else GameState.upgrade_error(upgrade)) == ""


## O meio do balãozinho de compra de um objeto, na sala.
func _buy_point(sprite: Sprite2D) -> Vector2:
	return sprite.position + (sprite.get_node("PurchaseMarker") as BuyMark).anchor


## O próximo nível deste depósito, se já dá para pagar ("" = ainda não).
func _payable_level(sprite: Sprite2D) -> String:
	if not GameState.ato2_done() or not GameState.has_upgrade(str(sprite.get_meta("upgrade"))):
		return ""
	var next := GameState.storage_next_upgrade(str(sprite.get_meta("depot")))
	return next if next != "" and GameState.upgrade_error(next) == "" else ""


func _refresh_ownership() -> void:
	var perf := PerfRecorder.begin()
	_refresh_ownership_inner()
	PerfRecorder.end("room.refresh_ownership", perf)


func _refresh_ownership_inner() -> void:
	_sync_dog()
	for npc: NpcWorld in _npcs:
		npc.visible = GameState.progress.npc_visible(npc.npc_id) if npc.npc_id != "" else true
	var opened: Array[bool] = []
	for data: Dictionary in _room.get("regions", []):
		opened.append(region_error(data) == "")
	if _owned_snapshot == GameState.progress.owned and _animals_snapshot == GameState.animals and _region_open_snapshot == opened and _quests_snapshot == GameState.progress.claimed_quests.size() and has_meta("ownership_ready"):
		return
	set_meta("ownership_ready", true)
	_owned_snapshot = GameState.progress.owned.duplicate()
	_animals_snapshot = GameState.animals.duplicate()
	_region_open_snapshot = opened
	_quests_snapshot = GameState.progress.claimed_quests.size()
	for sprite: Sprite2D in _objects:
		if sprite.has_meta("hidden_by"):
			sprite.visible = not _replaced(sprite.get_meta("hidden_by"))  # a caminha/tigela nova toma o lugar
		if sprite.has_meta("upgrade"):
			var purchased := GameState.has_upgrade(sprite.get_meta("upgrade"))
			var silhouette: bool = not purchased and sprite.get_meta("silhouette", false) and GameState.farm_week_active()
			sprite.self_modulate = Color("#534632ba") if silhouette else Color(1, 1, 1, float(purchased))
			var region_locked := false
			for data: Dictionary in _room.get("regions", []):
				if data.id == sprite.get_meta("region", ""):
					region_locked = region_error(data) != ""
			# "+" só aparece quando a história já libera a compra (revelar aos poucos).
			var available := GameState.requirement_error(Database.progression.upgrades.get(sprite.get_meta("upgrade"), {}).get("requirements", {})) == ""
			# Nos Atos 1 e 2 só o "+" dos presentes (caminha e fogão da vovó): os outros marcadores esperam o capítulo 2.
			var ato1_ok: bool = GameState.ato2_done() or sprite.get_meta("upgrade") in ["dog_bed", "stove"]
			var mark := sprite.get_node("PurchaseMarker") as BuyMark
			mark.can_buy = available and not purchased and _payable(sprite.get_meta("upgrade"))
			mark.visible = ato1_ok and not purchased and not region_locked and available and not sprite.get_meta("decoration", false)
		if sprite.has_meta("animal_station"):
			var roster := GameState.animal_roster(sprite.get_meta("animal_station"))
			var slot: int = sprite.get_meta("animal_slot")
			sprite.visible = slot < roster.size()
			if sprite.visible:
				var animal: Dictionary = Database.animals[roster[slot]]
				sprite.texture = load(animal.sprite)
				sprite.offset = -Vector2(sprite.texture.get_width() / 2.0, sprite.texture.get_height())
				sprite.set_meta("idle_offset", sprite.offset)
				sprite.scale = Vector2.ONE * float(animal.map_scale) * float(_room.get("animal_scale", 1.0))
	for region: Node2D in _regions:
		region.visible = region_error(region.get_meta("data")) != ""
		if region.has_node("PurchaseMarker"):
			(region.get_node("PurchaseMarker") as BuyMark).can_buy = GameState.upgrade_error(region.get_meta("data").upgrade) == ""
		# Placa "Em breve" só no capítulo anterior ao da área (`plaque_from`); antes disso ela não aparece.
		var board := region.get_node_or_null("PlaqueBoard")
		if board != null:
			board.visible = GameState.content_day() >= int(region.get_meta("data").get("plaque_from", 9999))
	for tag: Label in _labels:
		var label_data: Dictionary = tag.get_meta("tap_data", {})
		if label_data.has("label_levels"):
			tag.text = str(label_data.label)
			for token: String in label_data.label_levels:
				if GameState.has_upgrade(token):
					tag.text = str(label_data.label_levels[token])
		# Elegibilidade não mostra o nome: só a consulta por segurar controla a apresentação.
	_place_labels()
	_build_navigation()
	refresh_sleep_points()


## Onde o Tiro dorme: caminha (no chão) > sofá > chão perto do sofá.
func refresh_sleep_points() -> void:
	if _dog == null:
		return
	var points: Dictionary = _room.get("points", {})
	if world_id == "house":
		var cake := _world.get_node_or_null("PartyCake") as Sprite2D
		if cake == null and GameState.tiro_party():
			cake = Sprite2D.new()
			cake.name = "PartyCake"
			cake.texture = load("res://assets/sprites/ui/album/prop_cake.png")
			cake.position = _point("bowl") + Vector2(28, -16)
			_world.add_child(cake)
		if cake: cake.visible = GameState.tiro_party()
	if GameState.dog.sleeping and GameState.album_sleep_spot == "sofa" and points.has("sleep"):
		_dog.sleep_spot = "sofa"
		_dog.sleep_point = _point("sleep")
		_dog.sleep_approach = _point("sleep_approach")
	elif GameState.has_upgrade("dog_bed") and points.has("bed_sleep") and points.has("bed_approach"):
		_dog.sleep_spot = "bed"
		_dog.sleep_point = _point("bed_sleep")
		_dog.sleep_approach = _point("bed_approach")
	elif points.has("sleep") and points.has("sleep_approach"):
		_dog.sleep_spot = "sofa" if GameState.has_upgrade("sofa") else "floor"
		_dog.sleep_approach = _point("sleep_approach")
		_dog.sleep_point = _point("sleep") if GameState.has_upgrade("sofa") else _point("sleep_approach")


## Regiões podem abrir por compra ou por requisitos da aventura/história.
func region_error(data: Dictionary) -> String:
	var requirements: Dictionary = data.get("requirements", {}).duplicate(true)
	if data.has("upgrade"):
		var owned: Array = requirements.get("owned", []).duplicate()
		owned.append(data.upgrade)
		requirements["owned"] = owned
	return GameState.requirement_error(requirements)


## Etiquetas sobre o que dá para tocar ("label" + "label_pos" em zonas e objetos):
## aparecem somente ao tocar e segurar; os alvos físicos continuam recebendo o toque comum.
func _spawn_labels() -> void:
	for data: Dictionary in _room.get("zones", []) + _room.get("objects", []) + _room.get("regions", []):
		if not data.has("label"):
			continue
		var tag := WorldLabel.new()
		tag.text = str(data.label).get_slice(" · ", 0)
		tag.world_id = world_id
		var action: String = data.get("action", "")
		var place: Dictionary = Database.worlds.get(world_id, {}).get("places", {}).get(action.trim_prefix("place:"), {})
		tag.icon = UiKit.ctl_icon("lock") if data.get("locked_label", false) else UiKit.ui_icon(place.get("icon", ""))
		tag.restyle()
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.z_index = 4
		tag.z_as_relative = false
		tag.set_meta("anchor", _vec(data.get("label_pos", data.get("pos", [0, 0]))))
		tag.set_meta("detail_label", data.get("detail_label", false))
		tag.set_meta("overview_label", data.get("overview_label", false))
		tag.set_meta("tap_data", data)
		if data.has("hide_seen"):
			tag.set_meta("hide_seen", data.hide_seen)
		if data.has("requirements"):
			tag.set_meta("requirements", data.requirements)
			tag.set_meta("locked_label", data.get("locked_label", false))
		if data.has("upgrade"):
			tag.set_meta("locked_upgrade" if data.get("locked_label", false) else "upgrade", data.upgrade)
		_world.add_child(tag)
		tag.reset_size()
		_labels.append(tag)
	_place_labels()


## Áreas laterais fechadas: chão escurecido e cerca sobre a divisa.
func _spawn_regions() -> void:
	for data: Dictionary in _room.get("regions", []):
		var region := Node2D.new()
		region.name = "Region_" + str(data.id)
		region.z_index = 0  # sombra e cerca ficam atrás dos objetos (galinheiro, plantas, Tiro)
		region.set_meta("data", data)
		if _room.get("region_shade", true):  # a Natureza fica sem sombra: só cerca e "+"
			var shade := Polygon2D.new()
			shade.polygon = _polygon(data.polygon)
			shade.color = Color(0.16, 0.12, 0.08, 0.45)
			region.add_child(shade)
		var gate := _polygon(data.gate)
		var fenced: bool = _room.get("region_fence", true)  # o Sítio em ilha não desenha cerca por código
		for height: float in ([-12.0, -22.0] if fenced else []):
			var rail := Line2D.new()
			for point: Vector2 in gate:
				rail.add_point(point + Vector2(0, height))
			rail.width = 4.0
			rail.default_color = Palette.FENCE_RAIL
			region.add_child(rail)
		var posts := maxi(2, ceili(gate[0].distance_to(gate[1]) / 24.0))
		for i in range(posts + 1 if fenced else 0):
			var foot := gate[0].lerp(gate[1], float(i) / posts)
			var post := Line2D.new()
			post.points = PackedVector2Array([foot, foot - Vector2(0, 30)])
			post.width = 5.0
			post.default_color = Palette.FENCE_POST
			region.add_child(post)
		_world.add_child(region)
		_world.move_child(region, 0)
		_regions.append(region)
		if data.has("plaque"):
			var plaque := StationWood.text(str(data.text), 17, Palette.WOOD_CREAM, 3)
			plaque.name = "WeekPlaque"
			plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
			plaque.autowrap_mode = TextServer.AUTOWRAP_OFF
			plaque.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var wood := StationWood.board(plaque)
			wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wood.reset_size()
			wood.position = _vec(data.plaque) - Vector2(wood.get_combined_minimum_size().x / 2.0, 0)
			wood.z_index = 3
			wood.name = "PlaqueBoard"
			region.add_child(wood)
		if data.has("upgrade"):
			var marker := BuyMark.new()
			marker.name = "PurchaseMarker"
			marker.position = _vec(data.get("label_pos", data.gate[0]))
			marker.anchor = Vector2.ZERO
			marker.price = int(Database.progression.upgrades.get(data.upgrade, {}).get("cost", 0))
			region.add_child(marker)


func _on_world_activity(kind: StringName, subject: String, plot_index: int) -> void:
	if not _dog or not is_visible_in_tree():
		return
	if kind == &"specialty" and _room.get("points", {}).has("bowl"):
		_dog.react_at(kind, _point("bowl"))
		return
	# Início da história: o Tiro é solto na porta e corre para dentro de casa.
	if kind == &"arrive" and _room.get("points", {}).has("door_in"):
		_dog.position = nearest_floor_point(_point("door_in"))
		_dog.react_at(&"happy", _point("dog_start"))
		return
	for sprite: Sprite2D in _objects:
		var matches: bool = (kind == &"harvest" and sprite.get_meta("plot", -1) == plot_index) or (kind in [&"collect", &"feed_animal"] and sprite.get_meta("station", "") == subject) or (kind == &"build" and sprite.get_meta("upgrade", "") == subject)
		if matches:
			_dog.react_at(kind, sprite.get_meta("approach", sprite.position))
			return


## Etiquetas mantêm o mesmo tamanho na tela em qualquer zoom (escala 1/zoom),
## centradas no ponto "label_pos".
func _place_labels() -> void:
	for tag: WorldLabel in _labels:
		tag.set_world_zoom(_zoom)
		tag.reveal(_label_eligible(tag) and tag == _held_label and Time.get_ticks_msec() / 1000.0 < _held_until)
		tag.position = (tag.get_meta("anchor") as Vector2) - tag.size * tag.scale / 2.0
	for region: Node2D in _regions:
		if region.has_node("PurchaseMarker"):
			var data: Dictionary = region.get_meta("data")
			region.get_node("PurchaseMarker").visible = GameState.requirement_error(Database.progression.upgrades.get(data.upgrade, {}).get("requirements", {})) == ""
	_refresh_sparks()


func _label_eligible(tag: Label) -> bool:
	var data: Dictionary = tag.get_meta("tap_data")
	var upgrade: String = data.get("upgrade", "")
	if upgrade != "" and GameState.has_upgrade(upgrade) == bool(data.get("locked_label", false)): return false
	if data.has("requirements"):
		var blocked := GameState.requirement_error(data.requirements) != ""
		if blocked != bool(data.get("locked_label", false)): return false
	return not GameState.progress.seen.get(str(data.get("hide_seen", "")), false)


## Na primeira entrada, só os lugares que já estão abertos nascem vistos.
func present_labels() -> void:
	GameState.note_label_visit(world_id)
	_places_initialized = true
	var key := "ui:places_entered:" + world_id
	if not GameState.progress.seen.get(key, false):
		var keys: Array[String] = [key]
		for tag: Label in _labels:
			var action: String = tag.get_meta("tap_data").get("action", "")
			if _place_available(tag): keys.append(_place_seen_key(action))
		GameState.mark_seen(keys)
	_place_labels()


func _place_seen_key(action: String) -> String:
	return "ui:place_tapped:%s:%s" % [world_id, action.trim_prefix("place:")]


func _place_available(tag: Label) -> bool:
	var action: String = tag.get_meta("tap_data").get("action", "")
	if not action.begins_with("place:") or not _label_eligible(tag): return false
	var place: Dictionary = Database.worlds.get(world_id, {}).get("places", {}).get(action.trim_prefix("place:"), {})
	var upgrade: String = place.get("upgrade", "")
	return not place.is_empty() and Places.place_error(place) == "" and (upgrade == "" or GameState.has_upgrade(upgrade))


## O lugar já serve para alguma coisa e nenhum outro balão (pronto, produzindo, ampliar, alfinete do guia) fala por ele?
func place_ready(action: String) -> bool:
	if action.begins_with("npc:"):
		if not GameState.progress.npc_visible(action.trim_prefix("npc:")): return false
	else:
		var place: Dictionary = Database.worlds.get(world_id, {}).get("places", {}).get(action.trim_prefix("place:"), {})
		var upgrade: String = place.get("upgrade", "")
		if place.is_empty() or Places.place_error(place) != "" or (upgrade != "" and not GameState.has_upgrade(upgrade)): return false
	for sprite: Sprite2D in _objects:
		if sprite.get_meta("action", "") != action or sprite.get_meta("decoration", false): continue
		if not sprite.visible: return false
		for child: Node in sprite.get_children():
			if child is WorldBalloon and child.visible: return false
	var mark := _life.mark_of(action)
	return not is_instance_valid(_pointer) or mark == null or _pointer.position.distance_to(mark.home) > PIN_ROOM


## Lugar aberto depois da primeira visita ao mapa e ainda não tocado: a plaquinha leva a flor das novidades.
func is_new_place(action: String) -> bool:
	return _places_initialized and action.begins_with("place:") and not GameState.progress.seen.get(_place_seen_key(action), false)


## Zoom em que o mapa abre.
func home_zoom() -> float:
	return _initial_zoom()


func _refresh_sparks() -> void:
	if not _places_initialized: return
	for spark: WorldBalloon in _sparks.values(): spark.hide()
	for tag: Label in _labels:
		if not _place_available(tag): continue
		var action: String = tag.get_meta("tap_data").get("action", "")
		if _life != null and _life.mark_of(action) != null: continue  # a plaquinha do lugar já leva a flor
		if GameState.progress.seen.get(_place_seen_key(action), false): continue
		if not _sparks.has(action):
			var spark := WorldBalloon.new()
			spark.name = "PlaceSpark_" + action.trim_prefix("place:")
			spark.state = "spark"
			spark.anchor = Vector2.ZERO
			spark.z_index = 4
			_world.add_child(spark)
			_sparks[action] = spark
		var spark: WorldBalloon = _sparks[action]
		spark.position = tag.get_meta("anchor")
		spark.set_zoom(_zoom)
		spark.show()


## O ponto cai num móvel de uso ou num canteiro? Ali o toque é dele, mesmo com alguém passando na frente.
func _use_hit(point: Vector2) -> bool:
	for sprite: Sprite2D in _objects:
		if sprite.get_meta("pass_tap", false) or not _is_use_object(sprite):
			continue
		if _hits(sprite, point - sprite.position):
			return true
	return bool(_room.get("plot_signs", false)) and plot_at(point) >= 0


## Consulta pura: a ordem acompanha os alvos físicos do toque, sem disparar nenhuma ação.
func _target_at(point: Vector2) -> Dictionary:
	if is_instance_valid(_dig_spot) and _dig_spot.touched(point, _zoom): return {}
	var mark := _life.mark_at(point) if _life != null else null
	if mark != null: return _named_target(mark.action)
	for action: String in _sparks:
		var spark: WorldBalloon = _sparks[action]
		if spark.visible and spark.hit_rect.has_point(point - spark.position): return _named_target(action)
	if _walk_marker and _walk_marker.active() and _walk_marker.hit_rect.has_point(point - _walk_marker.position): return _named_target("place:walk")
	for indicator: RouteIndicator in _route_markers:
		if indicator.active() and indicator.hit_rect.has_point(point - indicator.position): return _named_target("place:" + indicator.site)
	for sprite: Sprite2D in _objects:
		for marker_name: String in ["ProjectMarker", "RouteIndicator", "GreenhouseIndicator", "ProductionIndicator"]:
			if not sprite.has_node(marker_name): continue
			var balloon := sprite.get_node(marker_name) as WorldBalloon
			if balloon.is_visible_in_tree() and balloon.hit_rect.has_point((point - sprite.position) / sprite.scale): return _named_target(str(sprite.get_meta("action", "")), sprite)
	for region: Dictionary in _room.get("regions", []):
		if region_error(region) != "" and point_in_polygon(point, _polygon(region.polygon)):
			return _named_target(str(region.get("action", "")), null, region)
	var on_use := _use_hit(point)
	for npc: NpcWorld in _npcs:
		if npc.visible and _walker_hit(npc, point) and (not on_use or npc.has_badge()): return _named_target("npc:" + npc.npc_id)
	if _dog and _walker_hit(_dog, point) and (not on_use or _dog.balloon_hit(point)): return {}
	var ordered := _objects.duplicate()
	ordered.sort_custom(func(a: Sprite2D, b: Sprite2D) -> bool: return a.position.y > b.position.y)
	for sprite: Sprite2D in ordered:
		if sprite.get_meta("pass_tap", false): continue
		if sprite.has_meta("upgrade") and not GameState.has_upgrade(sprite.get_meta("upgrade")): continue
		if _hits(sprite, point - sprite.position):
			return _named_target(str(sprite.get_meta("action", "")), sprite)
	for zone: Dictionary in _room.get("zones", []):
		if point_in_polygon(point, _polygon(zone.polygon)):
			return _named_target(str(zone.get("action", "")), null, zone)
	var nearby := _small_touch_target(point)
	if nearby:
		return _named_target(str(nearby.get_meta("action")), nearby)
	return {}


func _named_target(action: String, sprite: Sprite2D = null, data: Dictionary = {}) -> Dictionary:
	for tag: WorldLabel in _labels:
		var source: Dictionary = tag.get_meta("tap_data")
		if not _label_eligible(tag): continue
		if not data.is_empty() and source == data: return {"label": tag, "sprite": sprite}
		if action != "" and source.get("action", "") == action:
			if sprite != null and source.has("pos") and str(source.get("id", "")) != sprite.name: continue
			return {"label": tag, "sprite": sprite}
	return {}


func _hold_name() -> void:
	if _dragged or tray_dragging or _is_pinching() or not is_visible_in_tree(): return
	var target := _target_at((_press_position - _content.position) / _zoom)
	if target.is_empty(): return
	_held_label = target.label
	_held_until = Time.get_ticks_msec() / 1000.0 + 1.5
	_swallow_touch = true
	_place_labels()
	Haptics.tap()


func _zoom_balloons() -> void:
	# Só esta sala: um call_group global mudaria também os mundos ocultos em outro zoom.
	for balloon: Node in get_tree().get_nodes_in_group("world_balloons"):
		if is_ancestor_of(balloon): balloon.call("set_zoom", _zoom)


## Peça comprida em diagonal (ex.: ilha recortada do fundo): um único ponto de
## ordenação erraria de um lado. Fatia em colunas, cada uma ordenada pela própria
## base, para o Tiro passar atrás/na frente certo. Não é tocável.
func _spawn_sliced(texture: Texture2D, pos: Vector2) -> void:
	var image := texture.get_image()
	var top_left := pos - Vector2(texture.get_width() / 2.0, texture.get_height())
	for x0 in range(0, image.get_width(), SLICE_WIDTH):
		var width := mini(SLICE_WIDTH, image.get_width() - x0)
		var base := -1
		for x in range(x0, x0 + width):
			for y in range(image.get_height() - 1, base, -1):
				if image.get_pixel(x, y).a > 0.1:
					base = y
					break
		if base < 0:
			continue  # coluna vazia
		var strip := Sprite2D.new()
		strip.texture = texture
		strip.centered = false
		strip.region_enabled = true
		strip.region_rect = Rect2(x0, 0, width, image.get_height())
		strip.position = top_left + Vector2(x0, base)
		strip.offset = Vector2(0, -base)
		_world.add_child(strip)


## O Tiro sai da sala enquanto passeia e reaparece no "dog_start" quando volta.
func _sync_dog() -> void:
	if GameState.walking() and is_instance_valid(_dog):
		_dog.queue_free()
		_dog = null
	elif not GameState.walking() and _dog == null:
		_spawn_dog()


func dog_node() -> DogWorld:
	return _dog


## Sala com vida própria (a Praça e o Sítio): chão, plantas, água e vento montados pelo RoomLife dela.
func _spawn_life() -> void:
	var ground := Node2D.new()
	ground.name = "LifeGround"
	_background.add_sibling(ground)
	_life = RoomLife.make(str(_room.life))
	_world.add_child(_life)
	_life.setup(self, ground, Database.room_life(str(_room.life)))
	for mark: Dictionary in _room.get("marks", []):
		_life.add_mark(mark, ground)
	_background.visible = false  # o chão vivo cobre a sala toda: a grama lisa seria desenhada à toa


## Este objeto da sala está à vista agora? (construção ainda não comprada fica transparente, não some)
func has_object(id: String) -> bool:
	for sprite: Sprite2D in _objects:
		if sprite.name == id:
			return sprite.visible and sprite.self_modulate.a > 0.0
	return false


func _spawn_dog() -> void:
	if not _room.get("points", {}).has("dog_start") or GameState.walking():
		return  # sala sem o Tiro (ou o Tiro está passeando)
	_dog = DogWorld.new()
	_dog.name = "Tiro"
	_dog.room = self
	_dog.scale = Vector2.ONE * float(_room.get("dog_scale", 1.0))
	var points: Dictionary = _room["points"]
	if points.has("bowl"):
		_dog.bowl_point = _point("bowl")
	refresh_sleep_points()
	_dog.position = _dog.sleep_point if GameState.dog.sleeping and _dog.sleep_point != Vector2.INF else nearest_floor_point(_point("dog_start"))
	_world.add_child(_dog)


## Personagens do mundo (worlds.json → npcs) que têm ponto "npc_<id>" nesta sala.
func _spawn_npcs() -> void:
	var points: Dictionary = _room.get("points", {})
	for npc_id: String in Database.worlds.get(world_id, {}).get("npcs", []):
		if not points.has("npc_" + npc_id):
			continue
		var npc := NpcWorld.new()
		npc.name = "Npc_" + npc_id
		npc.npc_id = npc_id
		for id: String in Database.friends.friends:
			if GameState.friend_def(id).get("npc", "") == npc_id:
				npc.friend_id = id
		npc.room = self
		npc.scale = Vector2.ONE * float(_room.get("dog_scale", 1.0)) * float(Database.npcs.get(npc_id, {}).get("world_scale", 1.0))
		# Quem ainda usa o sprite antigo entra na altura das pessoas desenhadas da mesma sala.
		if npc.friend_id == "" and not Database.npcs.get(npc_id, {}).has("iso"):
			npc.scale *= float(_room.get("sprite_scale", 1.0))
		npc.home = nearest_floor_point(_point("npc_" + npc_id))
		npc.position = npc.home
		npc.visible = GameState.progress.npc_visible(npc_id)
		_world.add_child(npc)
		_npcs.append(npc)


# --- Toque e câmera ----------------------------------------------------------

## Pinça com dois dedos. Toques chegam aqui antes do _gui_input.
##
## O rastreio é defensivo porque navegadores (Safari/iOS) podem avisar o mesmo
## dedo duas vezes ou soltar com outro identificador; um dedo "fantasma" na
## lista transformaria todo arrastar em zoom e bloquearia os toques.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or tray_dragging:
		return  # durante o arrasto da bandeja o mundo não trata pinça nem toques
	var touch := event as InputEventScreenTouch
	if touch:
		_prune_stale_touches()
		if touch.pressed:
			_erase_touch_near(touch.position, SAME_FINGER_DISTANCE)  # mesmo dedo avisado de novo
			if get_global_rect().has_point(touch.position):
				_set_touch(touch.index, touch.position)
		elif _touches.has(touch.index):
			_touches.erase(touch.index)
		else:
			_erase_touch_near(touch.position, INF)  # soltou com outro identificador
		if _is_pinching():
			_dragged = true  # pinça não conta como toque
		_pinch_distance = _current_pinch_distance()
		return
	var drag := event as InputEventScreenDrag
	if drag and (_touches.has(drag.index) or get_global_rect().has_point(drag.position)):
		if not _touches.has(drag.index):
			_erase_touch_near(drag.position, SAME_FINGER_DISTANCE)  # é o mesmo dedo com outro id
		_set_touch(drag.index, drag.position)
		if _is_pinching():
			var distance := _current_pinch_distance()
			if _pinch_distance > 0.0:
				var points := _touch_positions()
				_zoom_at((points[0] + points[1]) / 2.0 - global_position, _zoom * distance / _pinch_distance)
			_pinch_distance = distance


func _is_pinching() -> bool:
	return _touches.size() >= 2


func _set_touch(index: int, position_on_screen: Vector2) -> void:
	_touches[index] = { "pos": position_on_screen, "time": Time.get_ticks_msec() }


func _touch_positions() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for entry: Dictionary in _touches.values():
		result.append(entry["pos"])
	return result


## Remove o dedo registrado mais perto de `point` (até `max_distance`).
func _erase_touch_near(point: Vector2, max_distance: float) -> void:
	var nearest: Variant = null
	var best := max_distance
	for index: int in _touches:
		var distance: float = (_touches[index]["pos"] as Vector2).distance_to(point)
		if distance <= best:
			best = distance
			nearest = index
	if nearest != null:
		_touches.erase(nearest)


## Dedos sem notícia há muito tempo provavelmente já saíram da tela.
func _prune_stale_touches() -> void:
	var now := Time.get_ticks_msec()
	for index: int in _touches.keys():
		if now - int(_touches[index]["time"]) > TOUCH_STALE_MS:
			_touches.erase(index)


func _current_pinch_distance() -> float:
	if not _is_pinching():
		return 0.0
	var points := _touch_positions()
	return points[0].distance_to(points[1])


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var factor := ZOOM_STEP if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP
		_zoom_at(button.position, _zoom * factor)
		return
	if _hands != null and _hands.handle(event, _is_pinching() or tray_dragging or ActionTray.is_open(self)):
		# O dedo começou numa planta (ou a caixa de sementes está aberta): a câmera não mexe.
		_hold_timer.stop()
		_swallow_touch = false
		_velocity = Vector2.ZERO
		accept_event()
		return
	if _is_pinching() or tray_dragging:
		return  # durante a pinça (ou o arrasto da bandeja), não arrasta nem toca
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and ActionTray.is_open(self):
			# Tocar fora da bandeja só a fecha: o toque não age no mundo (evita plantar sem querer).
			close_tray()
			_swallow_touch = true
			return
		if not button.pressed: _hold_timer.stop()
		if not button.pressed and _swallow_touch:
			_swallow_touch = false
			return
		if button.pressed:
			_swallow_touch = false
			_stop_camera()  # qualquer toque para a inércia e o retorno elástico
			_press_position = button.position
			_dragged = false
			_drag_samples.clear()
			_hold_timer.start()
		elif _dragged:
			_launch_inertia()
		else:
			_on_tap_released(button.position)
		return
	var motion := event as InputEventMouseMotion
	if motion and motion.button_mask & MOUSE_BUTTON_MASK_LEFT and not _swallow_touch:
		if motion.position.distance_to(_press_position) > TAP_SLOP:
			_dragged = true
			_frame_back.clear()  # a pessoa mexeu na câmera: não devolver depois
			_hold_timer.stop()
		if _dragged:
			_content.position += motion.relative
			_clamp_content(_drag_margin())
			_drag_samples.append([Time.get_ticks_msec(), motion.relative])
			_camera_changed()


## Toque solto sem arrastar: age na hora; dois toques seguidos em área vazia dão zoom.
func _on_tap_released(local: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var empty := not _handle_tap((local - _content.position) / _zoom)
	var double_tap := empty and _last_tap_empty and now - _last_tap_ms <= DOUBLE_TAP_MS and local.distance_to(_last_tap_position) <= DOUBLE_TAP_DISTANCE
	if double_tap:
		_last_tap_empty = false
		_double_tap(local)
		return
	_last_tap_empty = empty
	_last_tap_ms = now
	_last_tap_position = local


## Perto do enquadramento: aproxima no ponto; já aproximado: volta ao enquadramento inicial.
func _double_tap(local: Vector2) -> void:
	if _zoom < DOUBLE_TAP_LIMIT:
		_tween_camera((local - _content.position) / _zoom, DOUBLE_TAP_ZOOM)
	else:
		recenter()


## Soltou o dedo depois de arrastar: continua deslizando com a velocidade dos últimos 80 ms.
func _launch_inertia() -> void:
	var now := Time.get_ticks_msec()
	var total := Vector2.ZERO
	for sample: Array in _drag_samples:
		if now - int(sample[0]) <= INERTIA_WINDOW_MS:
			total += sample[1] as Vector2
	_drag_samples.clear()
	_velocity = total / (INERTIA_WINDOW_MS / 1000.0)
	if _velocity.length() <= INERTIA_STOP:
		_velocity = Vector2.ZERO
		_settle_content()
	elif _clamped_position(_content.position, 0.0) != _content.position:
		_velocity = Vector2.ZERO  # soltou além da borda: só volta, sem lançar
		_settle_content()


## Para qualquer movimento de câmera em andamento (inércia, retorno elástico, animação).
func _stop_camera() -> void:
	_velocity = Vector2.ZERO
	_camera_target = Vector2.INF
	for tween: Tween in [_camera_tween, _settle_tween]:
		if tween and tween.is_valid():
			tween.kill()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var perf := PerfRecorder.begin()
	if _velocity != Vector2.ZERO:
		_content.position += _velocity * delta
		var hard := _clamped_position(_content.position, 0.0)
		for axis in 2:
			if not is_equal_approx(hard[axis], _content.position[axis]):
				_velocity[axis] = 0.0  # bateu na borda: para só neste eixo
		_content.position = hard
		_velocity *= pow(INERTIA_DECAY, delta * 60.0)
		if _velocity.length() <= INERTIA_STOP:
			_velocity = Vector2.ZERO
		_camera_changed()
	_drift_clouds(delta)
	_sort_walkers()
	if not _shakers.is_empty():
		var angle := 0.0 if Motion.reduced else SHAKE_ANGLE * sin(Time.get_ticks_msec() / 1000.0 * TAU * SHAKE_HZ)
		for sprite: Sprite2D in _shakers:
			if sprite.get_meta("busy", false):
				_shake(sprite, angle)
	if is_instance_valid(_held_label) and Time.get_ticks_msec() / 1000.0 >= _held_until:
		_held_label.reveal(false)
		_held_label = null
	PerfRecorder.end("room.process", perf)


## Quem anda (Tiro e personagens) é desenhado na frente de uma construção quando está além da borda da frente do chão
## dela, mesmo ao lado e acima da base (a ordenação por Y sozinha o colocaria atrás). Só vale se não estiver, ao mesmo
## tempo, atrás de outra construção que o cobre. Só o z_index do personagem muda.
func _sort_walkers() -> void:
	if _depth_sprites.is_empty():
		return
	var perf := PerfRecorder.begin()
	var walkers: Array[Node2D] = []
	if is_instance_valid(_dog) and _dog.visible:
		walkers.append(_dog)
	for npc: NpcWorld in _npcs:
		if is_instance_valid(npc) and npc.visible:
			walkers.append(npc)
	for walker in walkers:
		if walker == _dog and _dog.get("_on_sofa"):
			continue  # dormindo no sofá/caminha o Tiro já é desenhado na frente (z_index próprio)
		var p := walker.position
		# Caixa do corpo (acima das patas): só conta o desenho que de fato cobre essa área.
		var tall := 34.0 * float(_room.get("dog_scale", 1.0)) / 0.7 if walker == _dog else 56.0 * float(_room.get("dog_scale", 1.0)) / 0.7
		var box := _body_size(walker, Vector2(24.0, tall))
		var body := Rect2(p.x - box.x / 2.0, p.y - box.y, box.x, box.y)
		var in_front := false
		var behind := false
		for sprite in _depth_sprites:
			if not sprite.visible or sprite.self_modulate.a < 0.5:
				continue
			var rect := Rect2(sprite.position + sprite.offset * sprite.scale, sprite.texture.get_size() * sprite.scale)
			if not rect.intersects(body) or not _covers(sprite, body):
				continue
			if p.y > _front_y(sprite.get_meta("depth_footprint"), p.x):
				in_front = true
			else:
				behind = true
		walker.z_index = 1 if in_front and not behind else 0
	PerfRecorder.end("room.sort_walkers", perf)


## Toque em quem anda (Tiro, personagem): não vale onde ele está escondido atrás de um desenho (casa, banca,
## construção); ali o toque é do desenho que aparece na tela.
func _walker_hit(walker: Node2D, point: Vector2) -> bool:
	if not walker.call("hit_test", point):
		return false
	if walker.z_index > 0:
		return true  # desenhado na frente de tudo
	for sprite in _depth_sprites:
		if not sprite.visible or sprite.self_modulate.a < 0.5:
			continue
		var local := (point - sprite.position) / sprite.scale
		if not sprite.get_rect().has_point(local) or not sprite.is_pixel_opaque(local):
			continue
		if walker.position.y < sprite.position.y and walker.position.y <= _front_y(sprite.get_meta("depth_footprint"), walker.position.x):
			return false  # o desenho está na frente dele neste ponto
	return true


## O desenho tem pixel opaco em algum ponto de uma grade 3x3 da caixa do corpo?
func _covers(sprite: Sprite2D, body: Rect2) -> bool:
	for fx: float in [0.1, 0.5, 0.9]:
		for fy: float in [0.1, 0.5, 0.9]:
			var local := (body.position + body.size * Vector2(fx, fy) - sprite.position) / sprite.scale
			if sprite.get_rect().has_point(local) and sprite.is_pixel_opaque(local):
				return true
	return false


## Y da borda da frente de um polígono (o ponto mais baixo) na coluna x; fora do polígono vale o da ponta mais próxima.
func _front_y(poly: PackedVector2Array, x: float) -> float:
	var left := INF
	var right := -INF
	for point in poly:
		left = minf(left, point.x)
		right = maxf(right, point.x)
	x = clampf(x, left, right)
	var best := -INF
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		if (a.x - x) * (b.x - x) > 0.0:
			continue
		if is_equal_approx(a.x, b.x):
			best = maxf(best, maxf(a.y, b.y))
		else:
			best = maxf(best, a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x))
	return best


## Seta pulsando sobre o objeto/zona com a ação ("place:stove", "npc:bloblo", "market:orders"
## ou "plot" = primeiro canteiro). Mostra o jogador ONDE fica a coisa. Devolve se achou o alvo.
func point_at(action: String, seconds: float = 5.0) -> bool:
	clear_pointer()
	var requested_action := action
	var anchor := Vector2.INF
	if action == "find":
		_refresh_find()
		if is_instance_valid(_dig_spot):
			anchor = _dig_spot.position + Vector2(0.0, -34.0) * _dig_spot.scale  # logo acima da terra, sem tapar a patinha
	if action == "dog" and is_instance_valid(_dog):
		anchor = _dog.call("head_point") if _dog.has_method("head_point") else _dog.position - Vector2(0.0, 52.0 * _dog.scale.y)
	for npc: NpcWorld in _npcs:
		if npc.visible and (action == "npc:" + npc.npc_id or (npc.friend_id != "" and action in ["friend:" + npc.friend_id, "friend_visit:" + npc.friend_id, "place:friends"])):
			anchor = npc.head_point()
	if action.begins_with("buy:"):
		# Compra: a seta vai no "+" do objeto (sprite com "upgrade" ainda não comprado).
		var upgrade_id := action.trim_prefix("buy:")
		for sprite in _objects:
			if sprite.get_meta("upgrade", "") == upgrade_id and not GameState.has_upgrade(upgrade_id) and not sprite.get_meta("decoration", false):
				anchor = _buy_point(sprite) + Vector2(0, 4)
				break
		if anchor == Vector2.INF:
			action = Places.upgrade_place_action(upgrade_id)
	for sprite in _objects:
		if anchor != Vector2.INF:
			break
		if action == "plot" and sprite.has_meta("plot") or sprite.get_meta("action", "") == action or action == "plot:%d" % int(sprite.get_meta("plot", -1)):
			anchor = sprite.position + Vector2(0, _top_of(sprite))
			break
	if anchor == Vector2.INF:
		for zone: Dictionary in _room.get("zones", []):
			if zone.get("action", "") == action:
				anchor = _vec(zone.get("label_pos", [0, 0])) if zone.has("label_pos") else _polygon(zone.polygon)[0]
				anchor.y -= 12  # acima da etiqueta
				break
	if anchor == Vector2.INF:
		return false
	# Em mapas maiores, o destino pode estar fora da parte visível da câmera. Numa sala recém-aberta
	# o tamanho e o enquadramento inicial só se acertam depois de alguns quadros: confere de novo.
	_reveal(anchor)
	get_tree().create_timer(0.2).timeout.connect(func() -> void:
		if is_instance_valid(_pointer):
			_reveal(anchor))
	var pin := WorldPin.new()
	pin.texture = WorldPin.destination_icon(world_id, requested_action)
	pin.name = "Pointer"
	pin.z_index = 4  # 4 = o mesmo dos painéis v2 (FramePanel, Cozinha...): por tempo de árvore eles ficam por cima
	pin.z_as_relative = false
	pin.position = anchor
	pin.scale = Vector2.ONE / _zoom
	_pointer = pin
	_world.add_child(pin)
	var base := anchor
	for sprite: Sprite2D in _objects:
		if sprite.get_meta("action", "") == action or (requested_action.begins_with("buy:") and sprite.get_meta("upgrade", "") == requested_action.trim_prefix("buy:")) or (action == "plot" and sprite.has_meta("plot")) or action == "plot:%d" % int(sprite.get_meta("plot", -1)):
			base = sprite.position
			break
	for npc: NpcWorld in _npcs:
		if action == "npc:" + npc.npc_id: base = npc.position
	if base == anchor and iso_figures():
		base = _zone_foot(action, base)  # porta: a argola fica no chão dela, não no telhado
	pin.set_meta("ground_base", base)
	pin.ground_offset = (base - anchor) * _zoom
	if seconds > 0:
		var expiry := pin.create_tween()
		expiry.tween_interval(seconds)
		expiry.tween_callback(_expire_pointer.bind(pin.get_instance_id()))
	return true


## Meio da borda de baixo da zona com essa ação (os dois pontos mais baixos do polígono).
func _zone_foot(action: String, fallback: Vector2) -> Vector2:
	for zone: Dictionary in _room.get("zones", []):
		if zone.get("action", "") != action:
			continue
		var points: Array = Array(_polygon(zone.polygon))
		points.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)
		return (points[0] + points[1]) / 2.0
	return fallback


## Leva a câmera até `anchor` (coordenadas da sala) se ele estiver fora da parte visível.
func _reveal(anchor: Vector2) -> void:
	var on_screen := _content.position + anchor * _zoom
	if size.x > 72.0 and size.y > 96.0 and not Rect2(Vector2(36, 48), size - Vector2(72, 96)).has_point(on_screen):
		if _camera_target != anchor:  # a segunda conferência do point_at não reinicia a animação
			_tween_camera(anchor, _zoom)


## Desliza a câmera até o lugar com essa ação, sem seta (o guia fala dele). `false` = o lugar não existe nesta sala.
func show_place(action: String) -> bool:
	for sprite in _objects:
		if str(sprite.get_meta("action", "")) == action and sprite.is_visible_in_tree():
			_reveal(sprite.position)
			return true
	var box := zone_bounds(action)
	if box.has_area():
		_reveal(box.get_center())
		return true
	return false


func _expire_pointer(id: int) -> void:
	if is_instance_valid(_pointer) and _pointer.get_instance_id() == id:
		clear_pointer()


func clear_pointer() -> void:
	if is_instance_valid(_pointer):
		_pointer.queue_free()
	_pointer = null


func _handle_tap(point: Vector2) -> bool:
	clear_pointer()
	if is_instance_valid(_dig_spot):
		if _dig_spot.touched(point, _zoom) or (_dog and _dig_spot.near(_dog.position) and _dog.hit_test(point)):
			_dig_find()
			return true
	if _tap_balloon(point): return true
	# Móvel de uso ou canteiro sob o dedo: quem passa na frente não rouba o toque (salvo selo ou balão de pedido).
	var on_use := _use_hit(point)
	# A etiqueta de Amigos pode cruzar o visitante; tocar no cachorro dá o petisco direto.
	for npc: NpcWorld in _npcs:
		if npc.visible and not npc.friend_visit and npc.friend_id != "" and GameState.friend_unlocked(npc.friend_id) and _walker_hit(npc, point) and (not on_use or npc.has_badge()):
			npc.react()
			FriendUi.open(npc.friend_id)
			return true
	for region: Node2D in _regions:
		if region.visible and region.has_node("PurchaseMarker"):
			var marker := region.get_node("PurchaseMarker") as WorldBalloon
			if marker.visible and marker.hit_rect.has_point(point - marker.position):
				var data: Dictionary = region.get_meta("data")
				Events.sheet_requested.emit(_purchase_title(str(data.upgrade), str(data.get("label", "Abrir área")).get_slice(" · ", 0)), ProgressionUi.purchase(data.upgrade))
				return true
	for region: Dictionary in _room.get("regions", []):
		if region_error(region) != "" and point_in_polygon(point, _polygon(region.polygon)):
			if region.has("action"):
				Places.run(world_id, region.action)
			elif region.has("upgrade"):
				Events.sheet_requested.emit(_purchase_title(str(region.upgrade), str(region.get("label", "Abrir área"))), ProgressionUi.purchase(region.upgrade))
			else:
				Places.run(world_id, region.get("action", ""))
			return true
	for npc: NpcWorld in _npcs:
		if npc.visible and _walker_hit(npc, point) and (not on_use or npc.has_badge()):
			if npc.friend_visit:
				var reason := GameState.collect_friend_visit(npc.friend_id)
				if reason != "":
					Events.toast_requested.emit(reason)
			elif npc.is_decor():
				npc.react()
			else:
				Places.run(world_id, "npc:" + npc.npc_id)
			return true
	if _dog and _walker_hit(_dog, point) and (not on_use or _dog.balloon_hit(point)):
		GameState.note_dog_tapped(world_id)
		Events.screen_requested.emit(&"pet")
		return true
	# Do mais à frente (maior Y) para o mais ao fundo.
	var ordered := _objects.duplicate()
	ordered.sort_custom(func(a: Sprite2D, b: Sprite2D) -> bool: return a.position.y > b.position.y)
	for sprite: Sprite2D in ordered:
		if sprite.get_meta("pass_tap", false):
			continue
		if sprite.has_meta("upgrade") and not GameState.has_upgrade(sprite.get_meta("upgrade")):
			if sprite.get_meta("decoration", false) or not sprite.get_node("PurchaseMarker").visible:
				continue
			if (sprite.get_node("PurchaseMarker") as WorldBalloon).hit_rect.has_point((point - sprite.position) / sprite.scale):
				if _kit_of(sprite.get_meta("upgrade")) != "":
					Places.run(world_id, "shop:" + _kit_of(sprite.get_meta("upgrade")))
					return true
				Events.sheet_requested.emit(str(Database.progression.upgrades.get(sprite.get_meta("upgrade"), {}).get("name", "Construir")), ProgressionUi.purchase(sprite.get_meta("upgrade")))
				return true
			continue
		if _hits(sprite, point - sprite.position):
			_flash(sprite)
			_on_object_tapped(sprite.get_meta("action"), sprite)
			return true
	# Canteiros desenhados no fundo (sem desenho próprio): o toque vale pelo losango do chão.
	if bool(_room.get("plot_signs", false)):
		var tapped_plot := plot_at(point)
		if tapped_plot >= 0:
			_on_plot_tapped(tapped_plot)
			return true
	# Zonas: partes tocáveis do próprio fundo (ex.: porta).
	for zone: Dictionary in _room.get("zones", []):
		if point_in_polygon(point, _polygon(zone["polygon"])):
			_on_object_tapped(zone["action"])
			return true
	var nearby := _small_touch_target(point)
	if nearby:
		_flash(nearby)
		_on_object_tapped(nearby.get_meta("action"), nearby)
		return true
	if _life != null and _life.lit_at(point) != "":
		_on_object_tapped(_life.lit_at(point))
		return true
	return _life != null and _life.tap(point)


## Balões ficam acima do cenário: seu toque tem prioridade sobre etiquetas e personagens.
func _tap_balloon(point: Vector2) -> bool:
	for sprite: Sprite2D in _objects:
		if not sprite.has_meta("depot") or not sprite.visible:
			continue
		var higher := sprite.get_node("UpMark") as BuyMark
		if higher.visible and higher.hit_rect.has_point((point - sprite.position) / sprite.scale):
			var next := _payable_level(sprite)
			if next != "":
				BuyBalloon.open(next)
				return true
	if _life != null and _life.tap_mark(point):
		return true
	if _life != null and _life.callout_at(point) != "":
		_on_object_tapped(_life.callout_at(point))
		return true
	for action: String in _sparks:
		var spark: WorldBalloon = _sparks[action]
		if spark.visible and spark.hit_rect.has_point(point - spark.position):
			_on_object_tapped(action)
			return true
	if _walk_marker and _walk_marker.active() and _walk_marker.hit_rect.has_point(point - _walk_marker.position):
		_collect_walk()
		return true
	for indicator: RouteIndicator in _route_markers:
		if indicator.active() and indicator.hit_rect.has_point(point - indicator.position):
			# Pronto só recolhe; sem produtos prontos, abre a bandeja/compra do local.
			_on_object_tapped("place:" + indicator.site)
			return true
	for sprite: Sprite2D in _objects:
		if sprite.has_node("ProjectMarker"):
			var project_marker := sprite.get_node("ProjectMarker") as WorldBalloon
			if project_marker.visible and project_marker.hit_rect.has_point((point - sprite.position) / sprite.scale):
				_on_object_tapped(sprite.get_meta("action"), sprite)
				return true
		if sprite.has_node("RouteIndicator"):
			var indicator := sprite.get_node("RouteIndicator") as RouteIndicator
			if indicator.active() and indicator.hit_rect.has_point((point - sprite.position) / sprite.scale):
				_on_object_tapped(sprite.get_meta("action"), sprite)
				return true
		if sprite.has_node("GreenhouseIndicator"):
			var greenhouse_balloon := sprite.get_node("GreenhouseIndicator") as GreenhouseIndicator
			if greenhouse_balloon.visible and greenhouse_balloon.hit_rect.has_point((point - sprite.position) / sprite.scale):
				_on_object_tapped(sprite.get_meta("action"), sprite)
				return true
		if sprite.has_node("ProductionIndicator"):
			var indicator := sprite.get_node("ProductionIndicator") as StationIndicator
			if GameState.has_upgrade(indicator.station_id) and not GameState.station(indicator.station_id).queue.is_empty() and indicator.hit_rect.has_point((point - sprite.position) / sprite.scale):
				_on_object_tapped(sprite.get_meta("action"), sprite)
				return true
	return false


## Tocar na etiqueta de um lugar (ex.: "Caverna") faz o mesmo que tocar no objeto dele.
## A área de toque ganha folga para o polegar. Devolve true se tratou o toque.
func _tap_label(point: Vector2) -> bool:
	for i in range(_labels.size() - 1, -1, -1):
		var tag := _labels[i]
		if not tag.visible or not tag.has_meta("tap_data"):
			continue
		var pad := Vector2(8, 8) / _zoom
		var rect := Rect2(tag.position - pad, tag.size * tag.scale + pad * 2.0)
		if not rect.has_point(point):
			continue
		var data: Dictionary = tag.get_meta("tap_data")
		var upgrade: String = data.get("upgrade", "")
		if data.has("polygon") and data.has("gate"):  # região fechada
			if data.has("action"):
				Places.run(world_id, data.action)
			elif upgrade != "":
				Events.sheet_requested.emit(_purchase_title(upgrade, str(data.get("label", "Abrir área"))), ProgressionUi.purchase(upgrade))
			else:
				continue
			return true
		if upgrade != "" and not GameState.has_upgrade(upgrade):
			Events.sheet_requested.emit(str(Database.progression.upgrades.get(upgrade, {}).get("name", "Construir")), ProgressionUi.purchase(upgrade))
			return true
		var action: String = data.get("action", "")
		if action == "":
			continue
		var target: Sprite2D = null
		if data.has("pos"):
			var pos := _vec(data.pos)
			for sprite: Sprite2D in _objects:
				if sprite.get_meta("action", "") == action and sprite.position.distance_to(pos) < 1.0:
					target = sprite
					break
		if target:
			_flash(target)
		_on_object_tapped(action, target)
		return true
	return false


## Toque num canteiro (colher e regar também saem arrastando, pelas `FarmHands`): pronto colhe, com sede rega, vazio
## abre a caixa de sementes, crescendo mostra o tempo e o próximo à venda abre a compra. Fechado sem venda: nada.
func _on_plot_tapped(index: int) -> void:
	if not SeedBox.is_open_for(self):
		close_tray()
	if GameState.plot_status(index) == "ready":
		harvest_plot(index)
		return
	if GameState.water_error(index) == "":
		water_plot(index)
		return
	if GameState.plot_status(index) == "locked":
		if _hands != null and index == GameState.unlocked_plots and GameState.plot_can_buy(index):
			_hands.open_sale()
		return
	if GameState.plot_status(index) == "growing":
		if _hands != null:
			_hands.look(index)
		return
	open_plot_tray(index)


## Título da folha de compra: o nome da coisa (Estufa, Pomar...), nunca o verbo genérico do rótulo.
func _purchase_title(upgrade: String, fallback: String) -> String:
	var data: Dictionary = Database.progression.upgrades.get(upgrade, {})
	return str(data.get("name", fallback))


# --- Horta ------------------------------------------------------------------------

## Abre o que combina com o canteiro: vazio = caixa de sementes, crescendo = tempo que falta, pronto = leva a câmera
## (e colhe, se `harvest_on_open`). `focus` = planta pedida pelo "Ir"; `center_camera` leva a câmera até ele antes.
## Abrir a caixa nunca planta.
func open_plot_tray(index: int, focus: String = "", center_camera: bool = false, harvest_on_open: bool = true) -> void:
	if _plot_sprite(index) == null or GameState.plot_status(index) == "locked":
		return
	clear_pointer()
	if GameState.plot_status(index) == "empty" and SeedBox.is_open_for(self):
		SeedBox.current().aim_at(index)
		return
	close_tray()
	if not await _bring_into_view(plot_center(index), center_camera, 0.0):
		return
	match GameState.plot_status(index):
		"empty":
			SeedBox.open(self, index, focus)
		"growing":
			if _hands != null:
				_hands.look(index)
		"ready":
			if harvest_on_open:
				harvest_plot(index)


func _plot_sprite(index: int) -> Sprite2D:
	for sprite: Sprite2D in _objects:
		if sprite.get_meta("plot", -1) == index and sprite.visible:
			return sprite
	return null


## Meio do losango do canteiro no chão (ponto da sala).
func plot_center(index: int) -> Vector2:
	var sprite := _plot_sprite(index)
	if sprite == null:
		return Vector2.ZERO
	return sprite.get_meta("plot_center", sprite.position - Vector2(0, 25))


## Pontos da sala onde a bandeja aponta: `above` = em cima da planta, `below` = embaixo do losango.
func plot_anchor(index: int) -> Dictionary:
	var sprite := _plot_sprite(index)
	var center := plot_center(index)
	var half: Vector2 = sprite.get_meta("plot_half", Vector2(37, 25)) if sprite else Vector2(37, 25)
	return {"above": center - Vector2(0, half.y + 24.0), "below": center + Vector2(0, half.y)}


## Losango do chão do canteiro (pontos da sala), para marcar os alvos do gesto.
func plot_diamond(index: int) -> PackedVector2Array:
	var sprite := _plot_sprite(index)
	var center := plot_center(index)
	var half: Vector2 = sprite.get_meta("plot_half", Vector2(37, 25)) if sprite else Vector2(37, 25)
	return PackedVector2Array([center + Vector2(0, -half.y), center + Vector2(half.x, 0), center + Vector2(0, half.y), center + Vector2(-half.x, 0)])


## Leva a câmera até o ponto da sala se ele estiver fora da área confortável (ou se `force`), antes de abrir
## uma bandeja. Devolve false se a sala deixou de estar à mostra no meio do caminho.
func _bring_into_view(center: Vector2, force: bool = false, bottom_extra: float = 0.0) -> bool:
	var on_screen := _content.position + center * _zoom
	var comfortable := Rect2(Vector2(48, 150), size - Vector2(96, 260 + bottom_extra))
	if size.x > 0.0 and (force or not comfortable.has_point(on_screen)):
		_tween_camera(center, _zoom)
		if not Motion.reduced and is_inside_tree():
			await get_tree().create_timer(Motion.CAMERA + 0.05).timeout
		if not is_inside_tree() or not is_visible_in_tree() or tray_dragging:
			return false
	return true


## Antes de abrir uma bandeja `pick` (estação, criação, Natureza): leva o objeto ao terço de cima da sala (topo
## abaixo da linha 2, base a tempo de a bandeja inteira caber embaixo dele) para o objeto e o anel do lote
## ficarem visíveis. Se a borda da sala não deixa subir, a bandeja abre em cima dele (regra do `ActionTray`).
## Mexe na câmera ANTES de abrir: `_camera_changed` fecharia a bandeja nova.
func _raise_for_tray(anchor: Dictionary, force: bool = false) -> bool:
	if size.x <= 0.0 or size.y <= 0.0:
		return true
	var below_world: Vector2 = anchor.below
	var top_world: Vector2 = anchor.get("top", anchor.above)
	var base := _content.position + below_world * _zoom
	var top := _content.position + top_world * _zoom
	var base_target := minf(minf(TRAY_OBJECT_TOP + (base.y - top.y), TRAY_BASE_MAX), size.y - TRAY_NAV_SPACE - ActionTray.PICK_HEIGHT - 20.0)
	var in_band := base.x > 48.0 and base.x < size.x - 48.0 and top.y >= TRAY_OBJECT_TOP - 8.0 and base.y <= base_target + 8.0
	if not force and in_band:
		return true
	var target_x := base.x if base.x > 48.0 and base.x < size.x - 48.0 else size.x / 2.0
	var center := below_world + Vector2((size.x / 2.0 - target_x) / _zoom, (size.y / 2.0 - base_target) / _zoom)
	# Sala menor que a tela (a Casa) ou objeto perto da borda: pode passar do limite o quanto for preciso, a
	# bandeja cobre o que aparecer ali; ao fechar, `_settle_after_tray` devolve a câmera ao limite do mundo.
	var margin := clampf(absf(base.y - base_target) + 4.0, OVERSCROLL, size.y * 0.5)
	_tray_lifted = true
	_tween_camera(center, _zoom, Motion.CAMERA, margin)
	# Espera o último quadro da câmera (o tempo corrido pode acabar antes dele e `_camera_changed` fecharia a bandeja).
	if _camera_tween != null and _camera_tween.is_valid() and is_inside_tree():
		await _camera_tween.finished
	return is_inside_tree() and is_visible_in_tree() and not tray_dragging


## Quando a bandeja que subiu o objeto sai, a câmera volta ao limite do mundo (a menos que outra bandeja,
## um painel ou um gesto já esteja mexendo nela).
func _watch_tray(tray: ActionTray) -> void:
	if tray == null or not _tray_lifted:
		return
	tray.tree_exited.connect(func() -> void:
		if not _tray_lifted or not is_inside_tree():
			return
		await get_tree().process_frame
		if not is_inside_tree() or ActionTray.is_open(self) or _sheet_open or tray_dragging or _lifted:
			return
		_tray_lifted = false
		_settle_content())


func close_tray() -> void:
	if ActionTray.is_open(self):
		ActionTray.close_current()
	if SeedBox.is_open_for(self):
		SeedBox.current().close()
	if CookPanel.is_open_for(self):
		CookPanel.close_current()


# --- Bandeja de ação das estações, criações e Natureza (Etapa 08) -------------------

## Estação (ou criação) a que o sprite pertence ("" se não for de produção).
func _station_of(sprite: Node) -> String:
	return str(sprite.get_meta("station", sprite.get_meta("animal_station", "")))


## Sprite da estação (o do galinheiro/curral, não o de cada bicho) desta sala, pelo id.
func station_sprite(station_id: String) -> Sprite2D:
	var fallback: Sprite2D = null
	for sprite: Sprite2D in _objects:
		if not sprite.visible or str(sprite.get_meta("station", "")) != station_id:
			continue
		return sprite
	for sprite: Sprite2D in _objects:
		if sprite.visible and str(sprite.get_meta("animal_station", "")) == station_id:
			fallback = sprite
			break
	return fallback


## Pontos da sala onde a bandeja aponta: `above` = em cima do sprite, `below` = embaixo dele.
func object_anchor(sprite: Sprite2D) -> Dictionary:
	var height := -_top_of(sprite)
	return {"above": sprite.position - Vector2(0, height * 0.9), "below": sprite.position + Vector2(0, 6), "top": sprite.position - Vector2(0, height)}


## Estufa: a bandeja de 4 espaços substitui os canteiros no mapa. Só existe com a estufa comprada e visível na sala.
func _greenhouse_sprite() -> Sprite2D:
	for sprite: Sprite2D in _objects:
		if sprite.visible and str(sprite.get_meta("upgrade", "")) == "greenhouse":
			return sprite
	return null


## Colhe tudo o que está pronto na estufa (os que não couberem no depósito avisam e ficam). Devolve se havia algo pronto.
func _collect_greenhouse(sprite: Sprite2D) -> bool:
	var balloon := sprite.get_node_or_null("GreenhouseIndicator") as GreenhouseIndicator
	if balloon == null:
		return false
	var ready := balloon.ready_indices()
	if ready.is_empty():
		return false
	var total: Dictionary = {}
	for index in ready:
		var error := GameState.harvest_error(index)
		if error != "":
			Events.toast_requested.emit(error)
			continue
		var got := GameState.harvest(index)
		for item: String in got:
			total[item] = int(total.get(item, 0)) + int(got[item])
	if not total.is_empty():
		Events.items_gained.emit(total, 0, world_to_screen(sprite.position))
	return true


func open_orchard_tray() -> bool:
	if GameState.requirement_error(Database.worlds.farm.places.orchard.requirements) != "":
		return false
	for sprite: Sprite2D in _objects:
		if sprite.name == &"orchard":
			close_tray()
			clear_pointer()
			Events.sheet_close_requested.emit()
			StationTray.orchard(self, object_anchor(sprite))
			return true
	return false


func can_open_greenhouse_tray() -> bool:
	return _greenhouse_sprite() != null and GameState.has_upgrade("greenhouse")


func open_greenhouse_tray(focus: String = "") -> void:
	var home := _greenhouse_sprite()
	if home == null or not GameState.has_upgrade("greenhouse"):
		return
	close_tray()
	clear_pointer()
	StationTray.greenhouse(self, object_anchor(home), focus)


## Esta sala tem a estação (já comprada) para mostrar a bandeja?
func can_open_station_tray(station_id: String) -> bool:
	return station_sprite(station_id) != null and GameState.has_upgrade(station_id)


## Amigos presentes na Praça usam a bandeja de petiscos, sem passar por um painel.
func open_friend_tray(id: String) -> bool:
	if world_id != "park" or not GameState.friend_unlocked(id):
		return false
	for npc: NpcWorld in _npcs:
		if npc.visible and npc.friend_id == id and not npc.friend_visit:
			Events.sheet_close_requested.emit()
			close_tray()
			clear_pointer()
			if not GameState.friend_met(id):
				# 1º encontro: sem bandeja. Aviso "Conheceu...", pulinho do amigo, câmera nos dois e o Tiro tímido com a mão.
				GameState.greet_friend(id)  # (já conhecido: só conta em silêncio) o carinho no Tiro vem antes da bandeja
				Motion.bounce(npc)
				if is_instance_valid(_dog):
					_tween_camera((_dog.position + npc.position) / 2.0, clampf(maxf(_zoom, 1.3), 0.9, 1.6))
				return true
			FriendUi.tray(self, id, npc.position)
			return true
	return false


## Abre a bandeja da estação (receitas em grade; criações: ração). `focus` = receita pedida pelo "Ir".
## `sprite` = o objeto tocado (senão a estação desta sala com esse id).
func open_station_tray(station_id: String, focus: String = "", center_camera: bool = false, sprite: Sprite2D = null) -> void:
	var home := sprite if sprite != null else station_sprite(station_id)
	if home == null or not GameState.has_upgrade(station_id):
		return
	close_tray()
	clear_pointer()
	if str(Database.stations.get(station_id, {}).get("kind", "")) != "animal":
		CookPanel.open(self, station_id, focus)  # fogão e estações de fazer coisas: painel v2 (criações seguem na bandeja)
		return
	if PenScreen.handles(station_id):
		PenScreen.open_for(self, station_id, home)  # galinheiro: o quintal vivo
		return
	var anchor := object_anchor(home)
	# A bandeja "madeira ilustrada" fica presa embaixo, acima das abas: a câmera não precisa subir o objeto.
	StationTray.station(self, station_id, anchor, focus)


## Local da Natureza aberto: bandeja com as coletas e os materiais. `focus` = material pedido.
func can_open_nature_tray(site: String) -> bool:
	return _nature_marker(site) != null and GameState.progress.nature_level(site) > 0


func open_nature_tray(site: String, focus: String = "") -> void:
	var marker := _nature_marker(site)
	if marker == null:
		return
	close_tray()
	clear_pointer()
	var anchor := {"above": marker.position - Vector2(0, 26), "below": marker.position + Vector2(0, 12), "top": marker.position - Vector2(0, 52)}
	StationTray.nature(self, site, anchor, focus)


## Marcador de coleta da Natureza deste local (é onde a bandeja aponta).
func _nature_marker(site: String) -> RouteIndicator:
	for indicator: RouteIndicator in _route_markers:
		if indicator.site == site:
			return indicator
	return null


## "Ir"/painel de canteiros: `plot_index` −1 = o primeiro canteiro vazio que aceite a planta.
func _on_plot_tray_requested(crop_id: String, plot_index: int) -> void:
	if not is_visible_in_tree() or plot_indices().is_empty():
		return
	# Plantas delicadas só crescem na estufa: o "Ir" abre a bandeja dela já com a planta escolhida.
	if crop_id != "" and str(Database.crops.get(crop_id, {}).get("greenhouse", "")) == "only" and can_open_greenhouse_tray():
		open_greenhouse_tray(crop_id)
		return
	var index := plot_index
	if index < 0 and crop_id != "":
		var waiting := _crop_waiting(crop_id)
		if waiting >= 0:
			if GameState.plot_status(waiting) == "ready":
				point_at("plot:%d" % waiting)
			else:
				open_plot_tray(waiting, crop_id)
			return
	if index < 0:
		for candidate in plot_indices():
			if GameState.plot_status(candidate) == "empty" and (crop_id == "" or GameState.crop_plot_error(candidate, crop_id) == ""):
				index = candidate
				break
		if index < 0:
			point_at("plot:%d" % plot_indices()[0])
			Events.toast_requested.emit("Todos os canteiros estão ocupados")
			return
	open_plot_tray(index, crop_id, plot_index >= 0)


## O "Ir" de uma planta que já está na terra: a pronta é colhida; crescendo, mostra quanto falta quando o que cresce
## já basta para os pedidos (senão a caixa de sementes abre para plantar mais). -1 = plantar.
func _crop_waiting(crop_id: String) -> int:
	var growing := -1
	var plots := 0
	var items := 0
	for i in plot_indices():
		if str(GameState.plot(i).get("crop", "")) != crop_id:
			continue
		match GameState.plot_status(i):
			"ready":
				return i
			"growing":
				plots += 1
				items += int(GameState.plot_job(i).get("yield", {}).get(crop_id, 0))
				if growing < 0:
					growing = i
	if growing < 0:
		return -1
	var asked := false
	for id: String in Places.active_step_set():
		for goal: Dictionary in Database.quests[id].goals:
			var missing := int(goal.get("target", 1)) - GameState.goal_value(goal)
			if missing <= 0:
				continue
			if str(goal.key) == "harvest:" + crop_id:
				asked = true
				if plots < missing:
					return -1
			elif str(goal.key) == crop_id:
				asked = true
				if items < missing:
					return -1
	return growing if asked else -1


## Canteiros desta sala visíveis (a estufa só aparece depois de comprada).
func plot_indices() -> Array[int]:
	var result: Array[int] = []
	for sprite: Sprite2D in _objects:
		if sprite.has_meta("plot") and sprite.visible:
			result.append(int(sprite.get_meta("plot")))
	result.sort()
	return result


## Desenho do canteiro (`PlotView`); null se ele não está nesta sala.
func plot_view(index: int) -> PlotView:
	return PlotView.of(_plot_sprite(index))


## As mãos na horta (gestos, botões de canto e o que voa); null em sala sem canteiros.
func farm_hands() -> FarmHands:
	return _hands


## Leva a câmera para os canteiros abertos (com a altura da planta em cima) caberem entre as duas alturas da tela
## (caixa de sementes aberta). Mexe só o necessário e só afasta se não couber.
func frame_plots(top_y: float, bottom_y: float) -> void:
	if size.x <= 0.0 or size.y <= 0.0 or bottom_y - top_y < 40.0:
		return
	var bounds := Rect2()
	for index in plot_indices():
		if GameState.plot_status(index) == "locked":
			continue
		var diamond := plot_diamond(index)
		var area := Rect2(plot_center(index) + Vector2(0, -60.0 * PlotView.px), Vector2.ZERO)
		for point in diamond:
			area = area.expand(point)
		bounds = area if bounds.size == Vector2.ZERO else bounds.merge(area)
	if bounds.size == Vector2.ZERO:
		return
	if _camera_tween != null and _camera_tween.is_valid() and _camera_tween.is_running() and not _unframing.is_empty():
		_frame_back = _unframing.duplicate()  # reabriu enquanto a câmera voltava
	_unframing.clear()
	var center := (size / 2.0 - _content.position) / _zoom
	if _frame_back.is_empty():
		_frame_back = {"center": center, "zoom": _zoom}
	var wanted := _zoom
	var fit := minf((bottom_y - top_y) / bounds.size.y, (size.x - 16.0) / bounds.size.x)
	if fit < wanted:
		wanted = maxf(fit, _min_zoom())
	var middle := global_position + size / 2.0
	var top := middle.y + (bounds.position.y - center.y) * wanted
	var bottom := middle.y + (bounds.end.y - center.y) * wanted
	if bottom > bottom_y:
		center.y += (bottom - bottom_y) / wanted
		top -= bottom - bottom_y
	if top < top_y:
		center.y -= (top_y - top) / wanted
	var left := middle.x + (bounds.position.x - center.x) * wanted
	var right := middle.x + (bounds.end.x - center.x) * wanted
	if left < 8.0:
		center.x -= (8.0 - left) / wanted
	elif right > size.x - 8.0:
		center.x += (right - size.x + 8.0) / wanted
	_tween_camera(center, wanted, Motion.CAMERA, 170.0)


## Devolve a câmera para onde estava antes do `frame_plots`, se a pessoa não mexeu nela.
func unframe_plots() -> void:
	if _frame_back.is_empty() or not is_inside_tree():
		return
	_unframing = _frame_back.duplicate()
	_frame_back.clear()
	_tween_camera(_unframing.center, float(_unframing.zoom), Motion.CAMERA, 170.0)


# --- Compra no próprio lugar (`BuyBalloon` + `BuyGhost`) ---------------------------------------

var _buying := false  # a câmera está emprestada: sem o botão de voltar ao enquadramento


func zoom() -> float:
	return _zoom


## O próximo canteiro à venda: a câmera vai até a placa e a faixa da horta mostra o preço.
func sell_plot() -> void:
	if _hands == null:
		return
	close_tray()
	_tween_camera(plot_center(GameState.unlocked_plots), _zoom, Motion.CAMERA)
	_hands.open_sale()


## O desenho de uma construção nesta sala, comprada ou não (null = ela não aparece aqui).
func buy_sprite(upgrade: String) -> Sprite2D:
	for sprite: Sprite2D in _objects:
		if str(sprite.get_meta("upgrade", "")) == upgrade and not sprite.has_meta("animal_station") and sprite.texture != null:
			return sprite
	return null


## A caixa, na sala, da zona pintada que faz `action` (vazio = não há ou ainda não abriu).
func zone_bounds(action: String) -> Rect2:
	for zone: Dictionary in _room.get("zones", []):
		if str(zone.get("action", "")) == action and zone.has("polygon") and GameState.requirement_error(zone.get("requirements", {})) == "":
			var box := Rect2(_polygon(zone.polygon)[0], Vector2.ZERO)
			for point: Vector2 in _polygon(zone.polygon):
				box = box.expand(point)
			return box
	return Rect2()


## Onde está, na sala, o desenho do lugar `place_id` (vazio = não está à vista).
func place_bounds(place_id: String) -> Rect2:
	for sprite: Sprite2D in _objects:
		if str(sprite.get_meta("action", "")) == "place:" + place_id and sprite.visible and sprite.texture != null:
			return BuyGhost.bounds_of(sprite)
	return Rect2()


## O que está à venda agora nesta sala (o balãozinho de compra à vista), da esquerda para a direita.
func buy_spots() -> Array[String]:
	var spots: Array[Sprite2D] = []
	for sprite: Sprite2D in _objects:
		var id := str(sprite.get_meta("upgrade", ""))
		if id == "" or GameState.has_upgrade(id) or sprite.has_meta("animal_station"):
			continue
		if (sprite.get_node("PurchaseMarker") as WorldBalloon).visible:
			spots.append(sprite)
	spots.sort_custom(func(a: Sprite2D, b: Sprite2D) -> bool: return a.position.x < b.position.x)
	var result: Array[String] = []
	for sprite: Sprite2D in spots:
		var id := str(sprite.get_meta("upgrade"))
		if id not in result and not Database.progression.upgrades[id].has("kit") and not Database.progression.upgrades[id].has("auto_grant"):
			result.append(id)
	return result


## O próximo nível de cada coisa desta sala que já é da pessoa e já pode crescer, da esquerda para a direita.
func upgrade_spots() -> Array[String]:
	var found: Array[Dictionary] = []
	for id: String in BuyInfo.next_levels():
		var sprite := buy_sprite(BuyInfo.base_of(id))
		if sprite != null:
			found.append({"id": id, "x": sprite.position.x})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x < b.x)
	var result: Array[String] = []
	for entry: Dictionary in found:
		result.append(entry.id)
	return result


## O que sai da vista enquanto a coisa nova é mostrada: a peça que ela substitui.
func buy_covers(upgrade: String) -> Array[Sprite2D]:
	var result: Array[Sprite2D] = []
	for sprite: Sprite2D in _objects:
		if sprite.visible and upgrade in sprite.get_meta("hidden_by", []):
			result.append(sprite)
	return result


## Os balões do mundo ("+", avisos, produção) saem da vista enquanto a compra fala, e voltam depois.
func hush_balloons(on: bool, at_once: bool = false) -> void:
	_buying = on
	_update_recenter()
	for member: Node in get_tree().get_nodes_in_group("world_balloons") + get_tree().get_nodes_in_group("world_callouts"):
		if is_ancestor_of(member):
			(member as CanvasItem).create_tween().tween_property(member, "modulate:a", 0.0 if on else 1.0, 0.0 if at_once or Motion.reduced else 0.16)


## Leva a câmera até `bounds` (sala) assentar no pé de `area` (tela), chegando um pouco mais perto. `unframe_plots` devolve.
func frame_spot(bounds: Rect2, area: Rect2) -> void:
	if size.x <= 0.0 or size.y <= 0.0 or bounds.size.x <= 0.0:
		return
	if _camera_tween != null and _camera_tween.is_valid() and _camera_tween.is_running() and not _unframing.is_empty():
		_frame_back = _unframing.duplicate()  # reabriu enquanto a câmera voltava
	_unframing.clear()
	if _frame_back.is_empty():
		_frame_back = {"center": (size / 2.0 - _content.position) / _zoom, "zoom": _zoom}
	var fit := minf(area.size.x / bounds.size.x, area.size.y / bounds.size.y)
	var wanted := clampf(minf(fit, float(_frame_back.zoom) * SPOT_ZOOM), _min_zoom(), MAX_ZOOM)
	var foot := Vector2(bounds.get_center().x, bounds.end.y)
	var target := Vector2(area.get_center().x, area.end.y - maxf(0.0, (area.size.y - bounds.size.y * wanted) * 0.3)) - global_position
	_tween_camera(foot - (target - size / 2.0) / wanted, wanted, SPOT_SECONDS, size.y * 0.5)


## Canteiro sob um ponto da sala (−1 = nenhum). Usa o losango do chão ampliado 20% (arrastar tem que ser fácil);
## quando dois se tocam vence o mais perto do centro. Sem losango, vale o retângulo da planta.
func plot_at(world_point: Vector2) -> int:
	var best := -1
	var best_score := INF
	for sprite: Sprite2D in _objects:
		if not sprite.has_meta("plot") or not sprite.visible:
			continue
		var score := INF
		if sprite.has_meta("plot_center"):
			var half: Vector2 = sprite.get_meta("plot_half")
			var offset := (world_point - (sprite.get_meta("plot_center") as Vector2)).abs()
			var distance := offset.x / maxf(half.x, 1.0) + offset.y / maxf(half.y, 1.0)
			if distance <= 1.2:
				score = distance
		var view := PlotView.of(sprite)
		if score == INF and view != null and view.hit_plant(world_point):
			score = 5.0
		if score < best_score:
			best_score = score
			best = int(sprite.get_meta("plot"))
	return best


## Canteiros crescendo que ainda dá para regar / prontos para colher (só os desta sala).
func waterable_plots() -> Array[int]:
	var result: Array[int] = []
	for index in plot_indices():
		if GameState.water_error(index) == "":
			result.append(index)
	return result


func ready_plots() -> Array[int]:
	var result: Array[int] = []
	for index in plot_indices():
		if GameState.plot_status(index) == "ready":
			result.append(index)
	return result


## Planta com efeito no canteiro. Devolve "" ou o motivo (a bandeja mostra).
func plant_plot(index: int, crop_id: String) -> String:
	var reason := GameState.plant(index, crop_id)
	if reason == "":
		plot_feedback(index, &"plant")
		_show_first_water_hint.call_deferred(index)
	return reason


## Antes da primeira rega, mostra onde tocar sem regar nem abrir outra bandeja sozinho.
func _show_first_water_hint(index: int) -> void:
	if not is_visible_in_tree() or not GameState.quest_unlocked("bloblo_more_crops") or GameState.progress.stat("water") > 0 or GameState.progress.claimed_quests.has("bloblo_more_crops"):
		return
	if GameState.water_error(index) == "":
		point_at("plot:%d" % index, 0.0)
		Events.toast_requested.emit("Toque na plantinha para regar!")


func water_plot(index: int) -> String:
	var reason := GameState.water(index)
	if reason == "":
		clear_pointer()
		plot_feedback(index, &"water")
	return reason


## Colhe: a planta agacha e some, os legumes saltam para o cesto (`FarmFx`) e só as moedas vão pelo voo de sempre.
## Não coube no depósito? O GameState avisa, o canteiro balança e fica pronto. Com "Menos animação" é como antes.
func harvest_plot(index: int) -> bool:
	if GameState.plot_status(index) != "ready":
		return false
	var view := plot_view(index)
	var reward := int(GameState.plot_job(index).get("coins", 0))
	var expected: Dictionary = GameState.plot_job(index).get("yield", {}).duplicate()
	var origin := world_to_screen(plot_center(index)) if _plot_sprite(index) else Vector2(-1.0, -1.0)
	var fx: FarmFx = _hands.fx if _hands != null else null
	var animate := fx != null and view != null and not Motion.reduced
	var whole: bool = GameState.harvest_error(index) == "" and (GameState.fitting_items(expected).left as Dictionary).is_empty()
	var harvested := {"items": {}, "star": false}
	if animate and whole:
		# Antes de colher: a planta sai da terra na vez dela, e os legumes saltam quando ela some.
		view.pull(func() -> void: fx.burst(harvested.items, origin, harvested.star), fx.queue_wait())
	var received := GameState.harvest(index)
	if GameState.plot_status(index) == "ready" and received.is_empty():  # nada coube: continua pronto
		if view != null:
			view.shake()
		return false
	var total := 0
	for id: String in received:
		total += int(received[id])
	var base := 0
	for id: String in expected:
		base += int(expected[id])
	harvested.items = received
	harvested.star = total > base  # o Tiro ajudou
	if not animate:
		Events.items_gained.emit(received, reward, origin)
	else:
		if reward > 0:
			Events.items_gained.emit({}, reward, origin)
		_hands.offer(received)
		if not whole:
			fx.burst(received, origin, harvested.star)
			view.kick(randf_range(-160.0, 160.0))
	plot_feedback(index, &"harvest")
	return true


## Resposta visual a uma ação no canteiro: o desenho lê o estado novo e se anima sozinho.
func plot_feedback(index: int, _kind: StringName) -> void:
	var sprite := _plot_sprite(index)
	if sprite != null:
		_update_plot(sprite)


## Rola a câmera (arrasto perto da borda): `delta` em pixels de tela, respeitando os limites do mundo.
func scroll_by(delta: Vector2) -> void:
	_content.position -= delta
	_clamp_content()
	_camera_changed()


## Ponto da sala (coordenadas do mundo) na tela, de onde saltam as miniaturas de recolher.
func _refresh_find() -> void:
	var entry: Dictionary = GameState.finds.worlds.get(world_id, {})
	var spots: Array = _room.get("dig_spots", [])
	if entry.is_empty() or int(entry.pending) <= 0 or spots.is_empty():
		if is_instance_valid(_dig_spot):
			_dig_spot.queue_free()
		_dig_spot = null
		_find_reacted_seed = -1
		return
	if not is_instance_valid(_dig_spot):
		_dig_spot = DigSite.new()
		_dig_spot.name = "DigSpot"
		_dig_spot.position = _vec(spots[int(entry.spot) % spots.size()])
		# Do mesmo tamanho na tela em qualquer mundo, no enquadramento em que a sala abre.
		_dig_spot.scale = Vector2.ONE / clampf(_initial_zoom(), 0.3, 2.0)
		_world.add_child(_dig_spot)
	if _dog and is_visible_in_tree() and not GameState.dog.sleeping and _find_reacted_seed != int(entry.seed):
		_find_reacted_seed = int(entry.seed)
		# Ele fareja, senta ao lado e fica mostrando o lugar.
		var spot := _dig_spot.position
		_dog.react_at(&"found", _dig_side(_dig_spot), func() -> void: _dog.face_point(spot))


## Ponto livre ao lado do montinho, do lado mais perto do Tiro.
func _dig_side(site: DigSite) -> Vector2:
	if _dog == null:
		return site.position
	var side := 1.0 if _dog.position.x >= site.position.x else -1.0
	var here := nearest_floor_point(site.side_point(side))
	var there := nearest_floor_point(site.side_point(-side))
	site.facing = side
	if here.distance_to(site.side_point(side)) > there.distance_to(site.side_point(-side)) + 12.0:
		site.facing = -side
		return there
	return here


## O achado já é da pessoa no toque; o Tiro corre, cava e só então ele sai da terra e voa para a Mochila.
func _dig_find() -> void:
	if _dig_spot.busy():
		return
	var error := GameState.dig_error(world_id)
	if error != "":
		Events.toast_requested.emit(error)
		return
	var site := _dig_spot
	var reward := GameState.find_reward(world_id)
	if not Motion.reduced and _hands != null:
		_hands.hold_strip(DigSite.HOLE_AT + DigSite.SHOW + 1.4)
	# O montinho sai da conta da sala antes de pagar (`_refresh_find` o apagaria) e termina a dança sozinho.
	_dig_spot = null
	var result := GameState.dig(world_id, world_to_screen(site.position), false)
	site.done.connect(func(at: Vector2) -> void:
		result["origin"] = world_to_screen(at)
		GameState.show_find(result))
	var icons: Array[Texture2D] = []
	var first: Array = result.new
	for id: String in first + (reward.get("items", {}) as Dictionary).keys().filter(func(id: String) -> bool: return id not in first):
		icons.append(FindBubble.picture(id))
	if int(result.coins) > 0:
		icons.append(UiKit.ui_icon("coin"))
	if icons.is_empty():
		icons.append(UiKit.ui_icon(str(result.icon)) if str(result.icon) != "" else Marks.art("paw"))
	Haptics.tap()
	var beside := _dig_side(site)
	site.call_dog(icons)
	if _dog and is_visible_in_tree() and not GameState.dog.sleeping:
		_dog.rush_to(&"dig", beside, _start_digging.bind(site.get_instance_id()))
	else:
		site.dig(1.0)


## O Tiro chegou ao lado do montinho (se ele não vier a tempo, a terra já se abriu sozinha).
func _start_digging(site_id: int) -> void:
	var site := instance_from_id(site_id) as DigSite
	if site == null:
		return
	_dog.face_point(site.position)
	site.dig(-1.0 if _dog.position.x < site.position.x else 1.0)


func show_dig_spots() -> void:
	if not BuildInfo.is_dev(): return
	for index in _room.get("dig_spots", []).size():
		var marker := Polygon2D.new()
		marker.position = _vec(_room.dig_spots[index])
		marker.polygon = PackedVector2Array([Vector2(-6,-6),Vector2(6,-6),Vector2(6,6),Vector2(-6,6)])
		marker.color = Color(1, 0.2, 0.1, 0.8)
		marker.z_index = 4
		_world.add_child(marker)

## Ponto da sala → coordenadas da tela (de onde saltam as miniaturas e onde a bandeja aponta).
func world_to_screen(point: Vector2) -> Vector2:
	return _world.get_global_transform_with_canvas() * point


## Coordenadas da tela → ponto da sala (o caminho de volta de `world_to_screen`).
func screen_to_world(screen: Vector2) -> Vector2:
	return _world.get_global_transform_with_canvas().affine_inverse() * screen


## Recolhe direto no mapa as coletas prontas de um local da Natureza.
func _collect_site(site: String, point: Vector2) -> void:
	var data: Dictionary = Database.progression.nature_sites[site]
	var previous_level := GameState.progress.nature_level(site)
	var error := GameState.collect_gathering_all(site)
	if error != "":
		if error.ends_with("sem espaço"):
			Events.toast_requested.emit(error)
		return
	Events.items_gained.emit(GameState.last_gain, GameState.last_coins, world_to_screen(point))
	var level := GameState.progress.nature_level(site)
	if level > previous_level:
		Events.notice_requested.emit("gold", "%s nível %d!" % [data.name, level], str(data.levels[level - 1].materials[0]))


## Recolhe direto no mapa os lotes prontos de uma estação/criação. Devolve true se recolheu.
func _collect_station(station_id: String, point: Vector2) -> bool:
	if station_id == "" or not GameState.has_upgrade(station_id) or GameState.station(station_id).ready_count(GameState.now()) <= 0:
		return false
	Events.items_gained.emit(GameState.collect(station_id), 0, world_to_screen(point))
	return true


## Pega do mapa o que os animais deixaram pronto: os ovos saltam do abrigo para o cesto da horta, passam em quem pediu e vão
## à Mochila. false = nada pronto ou nada coube (o aviso já saiu): quem chama entra no abrigo.
func _pick_shelter(station_id: String) -> bool:
	if GameState.station(station_id).ready_count(GameState.now()) <= 0:
		return false
	var received := GameState.collect(station_id)
	if received.is_empty():
		return false
	var home := station_sprite(station_id) as Sprite2D
	var origin := world_to_screen(home.position - Vector2(0.0, 46.0)) if home != null else size / 2.0
	if _hands == null or Motion.reduced:
		Events.items_gained.emit(received, 0, origin)
		return true
	var product := str(Database.pens[station_id].product)
	if not _hands.fx.looks.has(product):
		_hands.fx.looks[product] = PenScreen.unit_art(station_id)
	_hands.offer(received)
	_hands.fx.burst(received, origin)
	_hands.fx.dust(origin + Vector2(0.0, 30.0) * _zoom)
	Haptics.tap()
	if home != null:
		if not home.has_meta("rest_scale"):
			home.set_meta("rest_scale", home.scale)
		var rest: Vector2 = home.get_meta("rest_scale")
		home.scale = rest
		var hop := home.create_tween()
		hop.tween_property(home, "scale", rest * Vector2(1.05, 0.94), 0.09)
		hop.tween_property(home, "scale", rest * Vector2(0.98, 1.04), 0.12)
		hop.tween_property(home, "scale", rest, 0.14).set_trans(Tween.TRANS_SINE)
	return true


## Objetos com "requirements" (ex.: baú da Clareira) só existem depois que a história os revela;
## "seen_sprite" troca o desenho quando a marca em progress.seen existe (baú aberto).
func _refresh_gated() -> void:
	var perf := PerfRecorder.begin()
	_refresh_gated_inner()
	PerfRecorder.end("room.refresh_gated", perf)


func _refresh_gated_inner() -> void:
	var states: Array[String] = []
	for sprite: Sprite2D in _objects:
		if sprite.has_meta("project"):
			continue  # quem mostra/esconde a obra é _refresh_projects
		if not sprite.has_meta("requirements") and not sprite.has_meta("seen_sprite") and not sprite.has_meta("hide_seen"):
			continue
		var open := GameState.requirement_error(sprite.get_meta("requirements", {})) == ""
		var seen_data: Dictionary = sprite.get_meta("seen_sprite", {})
		var seen := not seen_data.is_empty() and bool(GameState.progress.seen.get(seen_data.key, false))
		var gone := bool(GameState.progress.seen.get(sprite.get_meta("hide_seen", ""), false))
		states.append("%s:%s:%s:%s" % [sprite.name, open, seen, gone])
		sprite.visible = open and not gone and not _replaced(sprite.get_meta("hidden_by", []))
		if not seen_data.is_empty():
			if not sprite.has_meta("base_texture_path"):
				sprite.set_meta("base_texture_path", sprite.texture.resource_path)
			sprite.texture = load(seen_data.sprite if seen else sprite.get_meta("base_texture_path"))
			sprite.offset = _base_offset(sprite)
	if states == _gated_snapshot:
		return
	_gated_snapshot = states
	_build_navigation()
	refresh_sleep_points()


## Obras comunitárias: mostram a marcação do lugar, o desenho da última fase entregue ou a obra pronta,
## com balão de entrada (moedas) ou de progresso. Muda o chão que o Tiro pisa: recalcula a navegação.
func _refresh_projects() -> void:
	var perf := PerfRecorder.begin()
	_refresh_projects_inner()
	PerfRecorder.end("room.refresh_projects", perf)


func _refresh_projects_inner() -> void:
	var states: Array[String] = []
	for sprite: Sprite2D in _objects:
		if not sprite.has_meta("project"):
			continue
		var id: String = sprite.get_meta("project")
		var visual := GameState.project_visual(id)
		var paths: Dictionary = sprite.get_meta("project_sprites", {})
		var path: String = str(paths.get(visual, sprite.get_meta("base_texture_path")))
		var marker := sprite.get_node("ProjectMarker") as WorldBalloon
		var completed := GameState.project_completed(id)
		sprite.visible = visual != ""
		sprite.self_modulate.a = 0.5 if visual == "ghost" else 1.0
		if sprite.texture.resource_path != path:
			sprite.texture = load(path)
			sprite.offset = _base_offset(sprite)
		marker.visible = sprite.visible and not completed
		if not GameState.project_started(id):
			marker.state = "buy"
			marker.caption = str(int(Database.project(id).get("start_coins", 0)))
		else:
			marker.state = "progress"
			marker.progress = float(GameState.project_stage(id).total_progress)
			marker.texture = UiKit.ui_icon(str(Database.project(id).get("icon", "tab_park")))
			marker.caption = ""
		marker.anchor = Vector2(0, _top_of(sprite) - 6.0)
		marker.refresh()
		states.append("%s:%s" % [id, visual])
	if states == _projects_snapshot:
		return
	_projects_snapshot = states
	_build_navigation()


## Ciclo do encontro confirmado no painel: o Tiro vai até a obra e participa (conta o primeiro uso).
func _on_project_gathered(id: String, _cycle: int) -> void:
	if _dog == null:
		return
	for sprite: Sprite2D in _objects:
		if sprite.has_meta("project") and sprite.get_meta("project") == id and sprite.visible:
			_dog.react_at(StringName(str(Database.project(id).get("interaction", {}).get("kind", "bench"))), sprite.get_meta("approach"), func() -> void: GameState.use_project(id))
			return


## Toque na obra pronta: convida o Tiro. O uso só conta quando a reação do Tiro realmente começa.
func _use_project(sprite: Sprite2D) -> void:
	var id: String = sprite.get_meta("project")
	var error := GameState.project_use_error(id)
	if error != "":
		Events.toast_requested.emit(error + (". Quando ele puder, é só tocar de novo!" if GameState.dog.sleeping or GameState.walking() else ""))
		return
	if _dog == null:
		return
	_dog.react_at(StringName(str(Database.project(id).get("interaction", {}).get("kind", "bench"))), sprite.get_meta("approach"), func() -> void: GameState.use_project(id))


## Toque no baú: abre uma vez (festa na casca) e troca para o desenho aberto.
func _open_treasure(sprite: Sprite2D) -> void:
	var error := GameState.open_treasure()
	if error != "":
		Events.toast_requested.emit(error)
		return
	var rewards: Dictionary = Database.progression.treasure.rewards
	Events.items_gained.emit(rewards.get("items", {}), int(rewards.get("coins", 0)), world_to_screen(sprite.position + Vector2(0, _top_of(sprite) / 2.0)))


## Toque preciso: dentro do retângulo e num pixel não transparente do desenho.
func _hits(sprite: Sprite2D, local: Vector2) -> bool:
	var unscaled := local / sprite.scale
	return sprite.visible and sprite.texture != null and sprite.get_rect().has_point(unscaled) and sprite.is_pixel_opaque(unscaled)


## Amplia alvos pequenos só no espaço livre, depois dos toques diretos.
func _small_touch_target(point: Vector2) -> Sprite2D:
	var best: Sprite2D
	var distance := INF
	for sprite: Sprite2D in _objects:
		if not sprite.has_meta("touch_minimum") or not sprite.visible or sprite.self_modulate.a == 0.0:
			continue
		var rect := sprite.transform * sprite.get_rect()
		var minimum := Vector2.ONE * float(sprite.get_meta("touch_minimum")) / _zoom
		var extent := rect.size.max(minimum)
		var center := rect.get_center()
		if Rect2(center - extent / 2.0, extent).has_point(point) and center.distance_squared_to(point) < distance:
			best = sprite
			distance = center.distance_squared_to(point)
	return best


## Guarda direto no mapa os achados que o Tiro trouxe; senão abre o painel de passeios.
func _collect_walk() -> void:
	GameState.return_due_walk()
	if GameState.walk_ready():
		var error := GameState.walk_baggage_error()
		if error != "":
			# Não cabe: avisa o motivo e abre o painel, que tem o caminho até o depósito.
			Events.toast_requested.emit(error)
			Places.run(world_id, "place:walk")
		else:
			GameState.claim_walk_baggage()
	else:
		Places.run(world_id, "place:walk")


## `target` é o sprite tocado (quando houver), para ações que dependem dele (canteiros).
func _on_object_tapped(action: String, target: Node = null) -> void:
	clear_pointer()
	if action.begins_with("place:"):
		GameState.mark_seen([_place_seen_key(action)])
		_refresh_sparks()
	var album_object := action.get_slice(":", 1) if ":" in action else action
	if target != null and target.has_meta("house_item"): album_object = str(target.get_meta("house_item"))
	GameState.note_object_tapped(album_object, world_id)
	if action == "place:walk" and _life != null:
		_life.open_gate()
	if action == "place:sofa" and GameState.has_upgrade("sofa"):
		GameState.set_sleeping(true, "sofa")
	if target is Sprite2D and target.has_meta("project") and GameState.project_completed(target.get_meta("project")):
		_use_project(target)
		return
	if action == "place:walk" and GameState.walk_ready():
		_collect_walk()
		return
	var activity: Dictionary = GameState.progress.activity
	var route: Dictionary = Database.progression.activities.get(str(activity.get("id", "")), {})
	if not activity.is_empty() and GameState.activity_remaining() == 0 and action == "place:" + str(route.get("place", "")):
		var error := GameState.collect_activity()
		if error != "":
			Events.toast_requested.emit(error)
		else:
			var origin := world_to_screen(target.position) if target is Node2D else Vector2(-1, -1)
			Events.items_gained.emit(route.get("rewards", {}).get("items", {}), int(route.get("rewards", {}).get("coins", 0)), origin)
		return
	# Abrigo com tela própria: com ovo pronto o toque já pega tudo daqui do mapa; sem ovo (ou sem espaço), entra.
	if target is Sprite2D and PenScreen.handles(_station_of(target)) and GameState.has_upgrade(_station_of(target)):
		if not _pick_shelter(_station_of(target)):
			open_station_tray(_station_of(target), "", false, target)
		return
	if target is Sprite2D and _collect_station(_station_of(target), target.position):
		return  # Coleta no mapa termina aqui, inclusive quando o depósito está cheio.
	if target is Sprite2D and str(target.get_meta("upgrade", "")) == "greenhouse" and GameState.has_upgrade("greenhouse"):
		if _collect_greenhouse(target):
			return  # colheu o que estava pronto; o balão passa para a próxima cultura
		open_greenhouse_tray()
		return
	# Estação, criação e local da Natureza abrem a bandeja perto do objeto (o painel fica em "Ver tudo").
	if target is Sprite2D and _station_of(target) != "" and GameState.has_upgrade(_station_of(target)):
		open_station_tray(_station_of(target), "", false, target)
		return
	var site := Places.nature_site(world_id, action.trim_prefix("place:")) if action.begins_with("place:") else ""
	if site != "" and GameState.progress.nature_level(site) > 0 and _nature_marker(site) != null:
		if GameState.gathering_ready_count(site) > 0:
			_collect_site(site, _nature_marker(site).position)
			return
		open_nature_tray(site)
		return
	if action == "place:fishing":
		open_fishing()
		return
	if action == "place:orchard" and open_orchard_tray():
		return
	match action:
		"plot":
			_on_plot_tapped(int(target.get_meta("plot")) if target else 0)
		"treasure":
			if target is Sprite2D:
				_open_treasure(target)
		_ when action.begins_with("house:"):
			HouseUi.open(action.trim_prefix("house:"))
		_:
			if target is Sprite2D:
				_lift_for_sheet(target)
			if target is Sprite2D and action.begins_with("place:"):
				Places.open(world_id, action.trim_prefix("place:"), true)
			else:
				Places.run(world_id, action)  # "place:<id>" ou "npc:<id>" (data/worlds.json)


func _flash(sprite: Sprite2D) -> void:
	sprite.modulate = Color(1.35, 1.35, 1.35)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.25)


# --- Pesca na lagoa ------------------------------------------------------------------------------

## A sala tem lagoa (ponto `fishing_spot`; só o Sítio). A pesca em si é a tela `LakeGame`.
func _setup_fishing() -> void:
	_has_lake = _room.get("points", {}).has("fishing_spot")
	if not _has_lake:
		return
	var hint: Node2D = preload("res://scripts/ui/pond_hint.gd").new()
	hint.name = "PondHint"
	var water := PackedVector2Array()
	for obstacle: Dictionary in _room.get("obstacles", []):
		if str(obstacle.get("id", "")) == "lake":
			for point: Array in obstacle.polygon:
				water.append(_vec(point))
	_world.add_child(hint)
	hint.call("setup", lake_center(), water)


## A casca (`Main`): o minigame e o bloqueio da linha 2 do HUD ficam nela. Em teste sem casca devolve null.
func main_host() -> Control:
	var node := get_parent()
	while node != null:
		if node.has_method("set_row2_blocker") and node is Control:
			return node as Control
		node = node.get_parent()
	return null


## Centro da água (label_pos da zona `lake`).
func lake_center() -> Vector2:
	for zone: Dictionary in _room.get("zones", []):
		if str(zone.get("action", "")) == "place:fishing":
			return _vec(zone.get("label_pos", [0, 0]))
	return Vector2.ZERO


## Toque na lagoa: sem vara, só um aviso curto da vovó; com vara, a câmera chega perto da água e a tela da pesca
## (`LakeGame`) sobe. Ao sair, a câmera volta para onde estava.
func open_fishing() -> void:
	if not _has_lake or _lake_opening or LakeGame.running():
		return
	if not GameState.farm_lake_open():
		Events.toast_requested.emit(GameState.fishing_error())
		return
	if GameState.current_rod() == "":
		_lake_locked_notice()
		return
	var error := GameState.fishing_error()
	if error != "":
		Events.toast_requested.emit(error)
		return
	if world_id == "farm":
		GameState.note_week_pier()
	close_tray()
	clear_pointer()
	Events.sheet_close_requested.emit()
	var back_center := (size / 2.0 - _content.position) / _zoom
	var back_zoom := _zoom
	_tween_camera(lake_center(), maxf(_zoom, 0.9), LAKE_APPROACH)
	var enter := func() -> void:
		_lake_opening = false
		if not is_inside_tree() or not is_visible_in_tree() or LakeGame.running():
			return
		LakeGame.open(main_host(), {"on_close": func() -> void:
			if is_inside_tree():
				_tween_camera(back_center, back_zoom)})
	if Motion.reduced or not is_visible_in_tree():
		enter.call()
	else:
		_lake_opening = true
		get_tree().create_timer(LAKE_APPROACH).timeout.connect(enter)


## Primeira chegada ao mundo: o personagem com `"auto_intro": true` se apresenta sozinho
## (espera a viagem, folhas e cartões acabarem; desiste se o jogador sair da sala).
func _check_npc_intro() -> void:
	if not is_visible_in_tree() or _npc_intro_waiting:
		return
	var npc_id := _auto_intro_npc()
	if npc_id == "":
		return
	_npc_intro_waiting = true
	for _i in 40:
		await get_tree().create_timer(0.5).timeout
		if not is_visible_in_tree() or _auto_intro_npc() != npc_id:
			break
		if _intro_blocked():
			continue
		await get_tree().create_timer(0.4).timeout  # um respiro para ver o lugar antes da conversa
		if is_visible_in_tree() and not _intro_blocked() and _auto_intro_npc() == npc_id:
			Places.open_npc(npc_id)
		break
	_npc_intro_waiting = false


func _auto_intro_npc() -> String:
	for npc_id: String in Database.worlds.get(world_id, {}).get("npcs", []):
		var npc: Dictionary = Database.npcs.get(npc_id, {})
		if npc.get("auto_intro", false) and not npc.get("introduction", []).is_empty() \
				and not GameState.progress.seen.has("npc_intro:" + npc_id) and GameState.progress.npc_visible(npc_id):
			return npc_id
	return ""


func _intro_blocked() -> bool:
	var main := get_tree().root.get_node_or_null("Main")
	if main == null:
		return true
	if main.has_method("notice_blocked") and main.call("notice_blocked"):
		return true
	var sheet := main.find_child("Sheet", true, false)
	if sheet != null and sheet.has_method("is_open") and sheet.call("is_open"):
		return true
	var worlds := main.find_child("WorldsScreen", true, false)
	if worlds != null and (worlds.call("is_traveling") or worlds.call("is_map_open")):
		return true
	# Janelas v2 (compras, menus do quintal/truques, lojas e painéis) também seguram a apresentação.
	if PurchaseCard.current() != null or BuyBalloon.current() != null or PlayBox.current() != null or WalkBox.current() != null or BagPage.overlay() != null or FramePanel.current() != null or MarketStall.current() != null or MissionTalk.current() != null or PenScreen.current() != null:
		return true
	return AlbumScreen.is_open() or NotebookScreen.current() != null


func _lake_locked_notice() -> void:
	var text := str(Database.npcs.get("bloblo", {}).get("lines", {}).get("lake_locked", "Um dia eu te ensino a pescar aqui!"))
	for node: Node in get_tree().root.find_children("*", "Notice", true, false):
		node.call("notify", "info", text, ProgressionUi.npc_portrait("bloblo"))
		return
	Events.toast_requested.emit(text)


## Menor zoom em que a sala inteira cabe na tela.
func _fit_zoom() -> float:
	return minf(size.x / _content.size.x, size.y / _content.size.y)


## Zoom da abertura: "initial_zoom" do JSON; senão pelo "framing" (padrão "width" = a maquete
## ocupa a largura toda; "height" = a altura toda; "fit" = a sala inteira).
func _initial_zoom() -> float:
	if _room.has("initial_zoom"):
		return float(_room.initial_zoom)
	match str(_room.get("framing", "width")):
		"content_width":
			return size.x / float(_room.framing_width)
		"height":
			return size.y / _content.size.y
		"fit":
			return _fit_zoom()
		_:
			return size.x / _content.size.x


## Zoom mínimo: "min_zoom" do JSON ou o menor entre a sala inteira e a abertura (dá para afastar
## até ver tudo; o fundo cobre o resto). O máximo é MAX_ZOOM.
func _min_zoom() -> float:
	var base := minf(float(_room.min_zoom), _initial_zoom()) if _room.has("min_zoom") else minf(_fit_zoom(), _initial_zoom())
	if bool(_room.get("zoom_cover", false)):
		return maxf(base, _cover_zoom())
	return base


## O que a câmera mostra além da sala: [esquerda, cima, direita, baixo], ou nada. `view_bleed` é a paisagem que a vida da
## sala desenha em volta; `background_bleed`, a fotografia maior que o lugar (Casa).
func _bleed() -> Array:
	return _room.get("view_bleed", _room.get("background_bleed", []))


## Menor zoom em que a fotografia ainda cobre a tela inteira (`zoom_cover`): afastar além disso mostraria o
## fundo de céu/grama atrás da foto.
func _cover_zoom() -> float:
	var extent := _content.size
	var bleed := _bleed()
	if not bleed.is_empty():
		extent += Vector2(bleed[0] + bleed[2], bleed[1] + bleed[3])
	if extent.x <= 0.0 or extent.y <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return 0.0
	var inset := _cover_inset()
	return maxf(size.x / extent.x, maxf(size.y - inset.x - inset.y, 0.0) / extent.y)


## "zoom_cover_inset": [cima, baixo] em px de tela. No menor zoom a pintura só precisa cobrir a faixa entre eles
## (em cima sobra o céu da mesma cor; embaixo fica a barra de abas).
func _cover_inset() -> Vector2:
	return _vec(_room.zoom_cover_inset) if _room.has("zoom_cover_inset") else Vector2.ZERO


func _show_whole_room() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return  # ainda sem layout: _on_resized tenta de novo quando a sala ganhar tamanho
	_framed = true
	_zoom_at(size / 2.0, _initial_zoom())
	var center := _vec(_room.view_center) if _room.has("view_center") else _content.size / 2.0
	_content.position = size / 2.0 - center * _zoom
	_clamp_content()
	_home_zoom = _zoom
	_home_position = _content.position
	_home_center = (size / 2.0 - _content.position) / _zoom
	_camera_changed()


## Volta animada ao enquadramento inicial (botão de centralizar e duplo toque).
func recenter() -> void:
	_tween_camera(_home_center, _home_zoom)


## Para quem leva a câmera a um lugar e depois a devolve (a fonte de perto).
func camera_center() -> Vector2:
	return (size / 2.0 - _content.position) / _zoom


func camera_zoom() -> float:
	return _zoom


func fly_to(center: Vector2, target_zoom: float, seconds: float) -> void:
	_tween_camera(center, target_zoom, seconds)


## Muda o zoom mantendo fixo o ponto da sala sob `pivot` (coordenadas desta tela).
func _zoom_at(pivot: Vector2, new_zoom: float) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return  # ainda sem layout
	new_zoom = clampf(new_zoom, _min_zoom(), MAX_ZOOM)
	var room_point := (pivot - _content.position) / _zoom
	_zoom = new_zoom
	_content.scale = Vector2.ONE * _zoom
	_zoom_balloons()
	_content.position = pivot - room_point * _zoom
	_clamp_content()
	_update_filter()
	_place_labels()
	if is_instance_valid(_pointer):
		_pointer.scale = Vector2.ONE / _zoom
		(_pointer as WorldPin).ground_offset = ((_pointer.get_meta("ground_base", _pointer.position) as Vector2) - _pointer.position) * _zoom
	_camera_changed()


## Mesma coisa de `_zoom_at`, com animação suave (`seconds` 0 = na hora).
func zoom_to(pivot: Vector2, new_zoom: float, seconds: float = Motion.CAMERA) -> void:
	new_zoom = clampf(new_zoom, _min_zoom(), MAX_ZOOM)
	var room_point := (pivot - _content.position) / _zoom
	var target_position := pivot - room_point * new_zoom
	_tween_camera((size / 2.0 - target_position) / new_zoom, new_zoom, seconds)


## Desliza a câmera até `center` (ponto da sala que fica no meio da tela) com o zoom pedido.
## `margin` = quanto pode passar da borda do mundo ao terminar.
func _tween_camera(center: Vector2, target_zoom: float, seconds: float = Motion.CAMERA, margin: float = 0.0) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_stop_camera()
	target_zoom = clampf(target_zoom, _min_zoom(), MAX_ZOOM)
	var from_center := (size / 2.0 - _content.position) / _zoom
	var from_zoom := _zoom
	if seconds <= 0.0 or Motion.reduced or not is_inside_tree():
		_set_camera(center, target_zoom, margin)
		return
	_camera_target = center
	_camera_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_camera_tween.tween_method(func(t: float) -> void:
		_set_camera(from_center.lerp(center, t), lerpf(from_zoom, target_zoom, t), margin), 0.0, 1.0, seconds)
	_camera_tween.finished.connect(func() -> void: _camera_target = Vector2.INF)


## Aplica um quadro da câmera: `center` no meio da tela com o zoom dado.
func _set_camera(center: Vector2, new_zoom: float, margin: float = 0.0) -> void:
	_zoom = new_zoom
	_content.scale = Vector2.ONE * _zoom
	_zoom_balloons()
	_content.position = size / 2.0 - center * _zoom
	_clamp_content(margin)
	_update_filter()
	_place_labels()
	if is_instance_valid(_pointer):
		_pointer.scale = Vector2.ONE / _zoom
		(_pointer as WorldPin).ground_offset = ((_pointer.get_meta("ground_base", _pointer.position) as Vector2) - _pointer.position) * _zoom
	_camera_changed()


## Depois de qualquer movimento: etiquetas dentro da tela, fundo com parallax, botão de centralizar.
func _camera_changed() -> void:
	if not tray_dragging and ActionTray.is_open(self):
		ActionTray.close_current()  # a bandeja aponta para um ponto da tela: se a câmera mexe, ela fecha (a barra da horta não)
	_layout_backdrop()
	_update_recenter()


## Pixel art em escala quebrada (ex.: 1,9 pixel de tela por pixel) com filtro "nearest"
## fica serrilhada: uns pixels saem com 1 de largura e outros com 2. Nesses casos usa
## filtro suave (com mipmaps ao reduzir); em escala inteira mantém os pixels nítidos.
func _update_filter() -> void:
	var screen_scale := _zoom * get_viewport().get_final_transform().get_scale().x
	# Salas ilustradas (bonecos em `iso_figures`) nunca usam "nearest": não há pixel art para preservar.
	var whole := not iso_figures() and absf(screen_scale - roundf(screen_scale)) < 0.05 and screen_scale >= 1.0
	_content.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if whole else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _on_resized() -> void:
	if not _framed:
		_show_whole_room()
		return
	_zoom_at(size / 2.0, _zoom)


## Posição do conteúdo presa aos limites (maquete menor que a tela fica centrada). `margin` = folga
## para passar da borda (arrasto elástico).
func _clamped_position(pos: Vector2, margin: float) -> Vector2:
	# Salas com paisagem em volta: a câmera fica presa ao desenho inteiro (sem folga elástica).
	var origin := Vector2.ZERO
	var extent := _content.size
	var bleed := _bleed()
	if not bleed.is_empty():
		origin = -Vector2(bleed[0], bleed[1])
		extent = _content.size + Vector2(bleed[0] + bleed[2], bleed[1] + bleed[3])
		margin = 0.0
	var scaled := extent * _content.scale
	var offset := origin * _content.scale
	var inset := _cover_inset()
	for axis in 2:
		if axis == 1 and inset != Vector2.ZERO and scaled.y < size.y:
			# Menor que a tela: o topo não desce além de "cima" e a base não sobe além de "baixo".
			var low := size.y - inset.y - scaled.y
			var high := inset.x
			if low > high:
				low = (low + high) / 2.0
				high = low
			pos.y = clampf(pos.y, low - offset.y - margin, high - offset.y + margin)
		elif scaled[axis] <= size[axis]:
			var centered := (size[axis] - scaled[axis]) / 2.0 - offset[axis]
			pos[axis] = clampf(pos[axis], centered - margin, centered + margin)
		else:
			pos[axis] = clampf(pos[axis], size[axis] - scaled[axis] - offset[axis] - margin, -offset[axis] + margin)
	return pos


## Quanto o dedo pode puxar além da borda. Num mundo pintado de ponta a ponta (`zoom_cover`) é zero: passar da borda
## mostraria a cor lisa que existe atrás do desenho.
func _drag_margin() -> float:
	return 0.0 if bool(_room.get("zoom_cover", false)) else OVERSCROLL


## O desenho tampa a tela inteira? Então o que está atrás dele não precisa ser desenhado.
func _covers_screen() -> bool:
	if not bool(_room.get("zoom_cover", false)):
		return false
	var drawn := Rect2(_content.position + _background.position * _zoom, _background.size * _zoom)
	return drawn.grow(0.01).encloses(Rect2(Vector2.ZERO, size))


func _clamp_content(margin: float = 0.0) -> void:
	_content.position = _clamped_position(_content.position, margin)


## Soltou além da borda: volta ao limite com um tween curto.
func _settle_content() -> void:
	var target := _clamped_position(_content.position, 0.0)
	if target.is_equal_approx(_content.position):
		return
	if Motion.reduced or not is_inside_tree():
		_content.position = target
		_camera_changed()
		return
	_settle_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_settle_tween.tween_method(func(p: Vector2) -> void:
		_content.position = p
		_camera_changed(), _content.position, target, Motion.SETTLE)


# --- Botão de centralizar ----------------------------------------------------

func _build_recenter_button() -> void:
	_recenter = UiKit.icon_button(UiKit.ctl_icon("recenter"), recenter, 44)
	_recenter.name = "RecenterButton"
	_recenter.mouse_filter = Control.MOUSE_FILTER_STOP  # o botão do UiKit deixa o toque passar; aqui ele chegaria ao mapa
	_recenter.visible = false
	_recenter.z_index = 4
	_recenter.anchor_left = 1.0
	_recenter.anchor_right = 1.0
	_recenter.anchor_top = 1.0
	_recenter.anchor_bottom = 1.0
	# A barra de abas cobre os 22 px de baixo da tela: o botão fica acima dela.
	_recenter.offset_left = -56.0
	_recenter.offset_right = -12.0
	_recenter.offset_top = -80.0
	_recenter.offset_bottom = -36.0
	add_child(_recenter)


## Só aparece quando a câmera está longe do enquadramento inicial (zoom ou posição).
func _update_recenter() -> void:
	if _recenter == null:
		return
	var center := (size / 2.0 - _content.position) / _zoom
	var away := _framed and not _buying and (absf(_zoom - _home_zoom) > _home_zoom * RECENTER_ZOOM_DELTA or (center - _home_center).length() * _zoom > RECENTER_DISTANCE)
	if PenScreen.current() != null:
		away = false  # a câmera só chegou perto para entrar no galinheiro
	if away and not _recenter.visible:
		_recenter.visible = true
		Motion.pop_in(_recenter)
	elif not away:
		_recenter.visible = false


# --- Painel aberto a partir de um objeto ---------------------------------------

## Se o objeto ficaria escondido atrás do painel (parte de baixo da tela), a câmera o sobe.
## Ao fechar o painel a câmera não volta: o jogador já está ali.
func _lift_for_sheet(sprite: Sprite2D) -> void:
	var middle := sprite.position + Vector2(0, _top_of(sprite) / 2.0)
	var on_screen_y := _content.position.y + middle.y * _zoom
	if on_screen_y <= size.y * SHEET_COVER_FROM:
		return
	var target_y := size.y * SHEET_LIFT_TO
	var center_y := (size.y / 2.0 - (target_y - middle.y * _zoom)) / _zoom
	var center_x := (size.x / 2.0 - _content.position.x) / _zoom
	# Pode passar da borda do mundo o quanto for preciso (o painel cobre o que aparecer ali).
	var margin := clampf(on_screen_y - target_y + 4.0, OVERSCROLL, size.y * 0.5)
	_lifted = true
	_tween_camera(Vector2(center_x, center_y), _zoom, Motion.CAMERA, margin)


func _on_sheet_requested(_title: String, _content: Control) -> void:
	_sheet_open = true
	close_tray()


## Painel fechou: a câmera não volta ao lugar de antes, só ao limite do mundo se tinha passado dele.
## (Trocar de painel fecha e abre no mesmo quadro: espera um quadro para saber se ficou aberto.)
func _on_sheet_closed() -> void:
	_sheet_open = false
	if not _lifted:
		return
	await get_tree().process_frame
	if _lifted and not _sheet_open:
		_lifted = false
		_settle_content()


# --- Fundo: céu, paisagem e nuvens -------------------------------------------

## Monta o fundo de tela cheia a partir de "backdrop" no JSON da sala. Sem ele, fica a cor escura
## de antes (salas futuras não quebram).
func _setup_backdrop() -> void:
	var data: Dictionary = _room.get("backdrop", {})
	if data.is_empty():
		return
	_has_backdrop = true
	_parallax = float(data.get("parallax", 0.25))
	_horizon = float(data.get("horizon", HORIZON_DEFAULT))
	$Backdrop/Void.visible = false
	var sky: Array = data.get("sky", ["#8fd3f4", "#d8f1e4"])
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(str(sky[0])), Color(str(sky[1]))])
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	var sky_texture := GradientTexture2D.new()
	sky_texture.gradient = gradient
	sky_texture.fill_from = Vector2(0.0, 0.0)
	sky_texture.fill_to = Vector2(0.0, 1.0)
	sky_texture.width = 4
	sky_texture.height = 256
	%Sky.texture = sky_texture
	%Sky.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	%Sky.visible = true
	# A cor do chão também tinge a textura e a cobertura da lateral da maquete.
	%Ground.color = Color(str(data.get("ground", "#6fa046")))
	%Ground.visible = true
	var ground_path := str(data.get("ground_texture", ""))
	if ground_path != "" and ResourceLoader.exists(ground_path):
		%Ground.clip_contents = true
		_ground_detail = WorldGround.new()
		_ground_detail.name = "GroundDetail"
		%Ground.add_child(_ground_detail)
		_ground_detail.configure(load(ground_path), %Ground.color)
	var far_path := str(data.get("texture", ""))
	if far_path != "" and ResourceLoader.exists(far_path):
		_far_texture = load(far_path)
		%Far.texture = _far_texture
		%Far.visible = true
	var clouds = data.get("clouds", false)
	if clouds is String and clouds == "mist":
		_spawn_clouds(3, 4.0, 0.2, 3.0, 5.0)  # névoa: poucas nuvens grandes, bem transparentes e lentas
	elif clouds:
		_spawn_clouds(4, 2.0, 0.9, CLOUD_SPEED_MIN, CLOUD_SPEED_MAX)


func _spawn_clouds(count: int, cloud_scale: float, alpha: float, speed_min: float, speed_max: float) -> void:
	var textures: Array[Texture2D] = []
	for path: String in ["res://assets/sprites/areas/common/cloud_1.png", "res://assets/sprites/areas/common/cloud_2.png"]:
		if ResourceLoader.exists(path):
			textures.append(load(path))
	if textures.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(room_id)  # sempre o mesmo céu em cada mundo
	for i in count:
		var cloud := Sprite2D.new()
		cloud.texture = textures[i % textures.size()]
		cloud.centered = false
		cloud.scale = Vector2.ONE * cloud_scale
		cloud.modulate.a = alpha
		cloud.set_meta("band", rng.randf())  # onde na faixa do céu (0 = alto, 1 = baixo)
		cloud.set_meta("phase", rng.randf())  # onde começa na largura da tela
		%Clouds.add_child(cloud)
		_clouds.append(cloud)
		_cloud_speeds.append(rng.randf_range(speed_min, speed_max))


## Fundo acompanha a câmera devagar: o horizonte e a paisagem andam `parallax` do que o mundo anda.
func _layout_backdrop() -> void:
	if not _has_backdrop or size.x <= 0.0:
		return
	$Backdrop.visible = not _covers_screen()
	if not $Backdrop.visible:
		return
	var moved := _content.position - _home_position
	var horizon := size.y * _horizon + moved.y * _parallax
	var edge := clampf(horizon, 0.0, size.y)
	%Sky.position = Vector2.ZERO
	%Sky.size = Vector2(size.x, edge)
	%Ground.position = Vector2(0.0, edge)
	%Ground.size = Vector2(size.x, size.y - edge)
	if _ground_detail:
		_ground_detail.size = %Ground.size
		_ground_detail.set_camera(_content.position - %Ground.position, _zoom)
	if _far_texture:
		# Escala inteira que cubra a largura (com sobra para o parallax andar sem mostrar buraco).
		var far_scale := maxi(1, ceili(size.x * 1.15 / _far_texture.get_width()))
		%Far.size = _far_texture.get_size() * far_scale
		var spare: float = (%Far.size.x - size.x) / 2.0
		var dx: float = clampf(moved.x * _parallax, -spare, spare)
		%Far.position = Vector2(-spare + dx, horizon - %Far.size.y)
	if not _clouds_ready and not _clouds.is_empty():
		_clouds_ready = true
		for cloud in _clouds:
			var band: float = cloud.get_meta("band")
			cloud.position = Vector2(float(cloud.get_meta("phase")) * (size.x + cloud.texture.get_width() * cloud.scale.x) - cloud.texture.get_width() * cloud.scale.x, size.y * (0.1 + 0.25 * band))


## Nuvens passam para a direita e voltam pela esquerda (por quadro, sem tween infinito).
func _drift_clouds(delta: float) -> void:
	if not _clouds_ready:
		return
	for i in _clouds.size():
		var cloud := _clouds[i]
		cloud.position.x += _cloud_speeds[i] * delta
		var width := cloud.texture.get_width() * cloud.scale.x
		if cloud.position.x > size.x:
			cloud.position.x = -width


## Faixa de terra da borda da maquete coberta por um polígono da cor do chão ("edge_cover" em
## coordenadas do fundo; lista de polígonos ou um só). Fica acima do fundo e abaixo dos objetos.
func _spawn_edge_cover() -> void:
	var cover: Array = _room.get("edge_cover", [])
	if cover.is_empty():
		return
	var polygons: Array = cover if cover[0][0] is Array else [cover]
	var color := Color(str(_room.get("edge_cover_color", _room.get("backdrop", {}).get("ground", "#6fa046"))))
	for points: Array in polygons:
		var shape := Polygon2D.new()
		shape.name = "EdgeCover"
		shape.polygon = _polygon(points)
		if _ground_detail:
			shape.texture = _ground_detail.texture
			shape.uv = shape.polygon
			shape.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		else:
			shape.color = color
		_content.add_child(shape)
		_content.move_child(shape, _background.get_index() + 1)


# --- Helpers -----------------------------------------------------------------

func _point(id: String) -> Vector2:
	return _vec(_room["points"][id])


func _vec(value: Array) -> Vector2:
	return Vector2(value[0], value[1])


func _polygon(points: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for value: Array in points:
		result.append(_vec(value))
	return result


## Alvos do guia em coordenadas de tela, calculados com a câmera atual.
func week_tutorial_rect(kind: String, include_planted: bool = false) -> Rect2:
	if kind in ["plot", "harvest"]:
		for index in plot_indices():
			if kind == "harvest" and index not in ready_plots():
				continue
			if kind == "plot" and not include_planted:
				if index >= GameState.plots.size() or str(GameState.plots[index].get("crop", "")) != "":  # canteiro vazio = sem cultura
					continue
			var diamond := plot_diamond(index)
			var rect := Rect2(world_to_screen(diamond[0]), Vector2.ZERO)
			for point in diamond:
				rect = rect.expand(world_to_screen(point))
			if get_global_rect().grow(-24).has_point(rect.get_center()):
				return rect
		return Rect2()
	if kind.begins_with("friend:"):
		# Amigo visitante da Praça (mão do tutorial): região em volta da cabeça dele.
		var friend := kind.trim_prefix("friend:")
		for npc: NpcWorld in _npcs:
			if npc.friend_id == friend and not npc.friend_visit and npc.visible and npc.is_visible_in_tree():
				var friend_head := world_to_screen(npc.head_point())
				if get_global_rect().grow(-24).has_point(friend_head):
					return Rect2(friend_head - Vector2(40, 20), Vector2(80, 90))
		return Rect2()
	if kind.begins_with("npc:"):
		# Personagem do mundo (balão "!" e mão do tutorial): região em volta da cabeça dele.
		var npc := npc_node(kind.trim_prefix("npc:"))
		if npc != null and npc.visible and npc.is_visible_in_tree():
			var head := world_to_screen(npc.head_point())
			if get_global_rect().grow(-24).has_point(head):
				return Rect2(head - Vector2(40, 20), Vector2(80, 90))
		return Rect2()
	if kind == "dog":
		# O Tiro da Praça (cabeça e corpo): a mão do carinho quando ele fica tímido.
		if is_instance_valid(_dog) and _dog.visible and is_visible_in_tree():
			var spot := world_to_screen(_dog.position + Vector2(0, -20))
			if _dog.has_method("head_point"):
				# Do alto da cabeça às patas do boneco, no mínimo do tamanho do dedo.
				var head: Vector2 = world_to_screen(_dog.call("head_point"))
				var feet := world_to_screen(_dog.position)
				spot = (head + feet) / 2.0
				var box := Vector2(maxf(80.0, _body_size(_dog, Vector2.ZERO).x * _zoom), maxf(90.0, feet.y - head.y))
				return Rect2(spot - box / 2.0, box) if get_global_rect().grow(-24).has_point(spot) else Rect2()
			if get_global_rect().grow(-24).has_point(spot):
				return Rect2(spot - Vector2(40, 44), Vector2(80, 90))
		return Rect2()
	if kind == "dig":
		# Montinho do faro (DigSpot): a mão do tutorial aponta para ele.
		if is_instance_valid(_dig_spot) and is_visible_in_tree():
			var mound := world_to_screen(_dig_spot.position + Vector2(0.0, -14.0) * _dig_spot.scale)
			if get_global_rect().grow(-24).has_point(mound):
				return Rect2(mound - Vector2(44, 40), Vector2(88, 80))
		return Rect2()
	if kind.begins_with("place:"):
		# Lugar tocável (sprite ou zona) com esta ação: a mão do guia aponta para ele.
		var action := kind
		for sprite in _objects:
			if str(sprite.get_meta("action", "")) != action or not sprite.is_visible_in_tree():
				continue
			if sprite.has_meta("upgrade") and not GameState.has_upgrade(sprite.get_meta("upgrade")):
				continue  # ainda é só o "+" de compra: o lugar não existe para tocar
			if iso_figures():
				# Móvel ilustrado: o recorte é o desenho dele (mínimo de 64 px para o dedo).
				var drawn: Rect2 = sprite.get_transform() * sprite.get_rect()
				var area := Rect2(world_to_screen(drawn.position), Vector2.ZERO).expand(world_to_screen(drawn.end))
				if get_global_rect().grow(-24).has_point(area.get_center()):
					var side := Vector2(maxf(area.size.x, 64.0), maxf(area.size.y, 64.0))
					return Rect2(area.get_center() - side / 2.0, side)
				continue
			var at := world_to_screen(sprite.position)
			if get_global_rect().grow(-24).has_point(at):
				return Rect2(at - Vector2(45, 65), Vector2(90, 90))
		for zone: Dictionary in _room.get("zones", []):
			if str(zone.get("action", "")) != action or not zone.has("polygon"):
				continue
			if not GameState.requirement_error(zone.get("requirements", {})) == "":
				continue
			var box := Rect2()
			var first := true
			for point: Vector2 in _polygon(zone.polygon):
				var screen := world_to_screen(point)
				box = Rect2(screen, Vector2.ZERO) if first else box.expand(screen)
				first = false
			if box.has_area() and get_global_rect().grow(-24).has_point(box.get_center()):
				return box
		return Rect2()
	if kind.begins_with("buy:"):
		# Marcador "+" (compra) do objeto: sprite com `upgrade` ainda não adquirido.
		var wanted := kind.trim_prefix("buy:")
		for sprite in _objects:
			if sprite.get_meta("upgrade", "") != wanted or GameState.has_upgrade(wanted) or sprite.get_meta("decoration", false):
				continue
			var spot := world_to_screen(_buy_point(sprite) + Vector2(0, 14))
			if get_global_rect().grow(-24).has_point(spot):
				return Rect2(spot - Vector2(34, 34), Vector2(68, 68))
		return Rect2()
	for sprite in _objects:
		var action := str(sprite.get_meta("action", ""))
		if not sprite.is_visible_in_tree() or (kind == "coop" and action != "place:chicken_coop") or (kind == "trail" and action != "place:trail") or (kind == "orchard" and action not in ["week:orchard", "place:orchard"]):
			continue
		var at := world_to_screen(sprite.position)
		if not get_global_rect().grow(-24).has_point(at):
			continue
		return Rect2(at - Vector2(45, 65), Vector2(90, 90))
	return Rect2()
