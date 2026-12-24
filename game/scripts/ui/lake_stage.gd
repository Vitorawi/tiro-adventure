class_name LakeStage
extends Node2D
## O mundo da lagoa (pesca v2, docs/plans/pesca_v2/05_TELA.md). Só DESENHA a `LakeFishing.Run`: céu e margem, deque,
## Tiro, vara que enverga, água com a câmera que desce, peixes que nadam, linha que é o medidor, isca, bichos e puçá.
## Efeitos, indicadores e palavras ficam em `lake_fx.gd`. Tudo em `u` (360 u = largura da tela); o nó tem escala
## `k = largura / 360`. Sem criar nós por quadro: os peixes nascem em `setup` e o resto sai em `_draw`.

const FX := "res://scripts/ui/lake_fx.gd"
const ICON_DIR := "res://assets/sprites/ui/"
const COIN := "res://assets/sprites/ui/home/step_coin.png"
const DECK_Y := -62.0
const TIRO_FEET := Vector2(-104.0, -60.0)
const TIP_CALM := Vector2(-20.0, -190.0)
const HOLDER := Vector2(-150.0, -62.0)
const WATER_H := 1080.0
const DUEL_FISH_UP := 360.0  ## briga nova: o peixe nunca passa de altura - isto
const ROD_SEGMENTS := 40
const ROD_LENGTH := 196.0
## A imagem da água (360 x 1080 u) é ampliada por igual: o fundo nunca acaba numa faixa lisa.
const WATER_DRAW := 1.2
const LINE_POINTS := 22
const NIGHT_BG := Color(0.42, 0.50, 0.82)
const NIGHT_WATER := Color(0.55, 0.62, 0.86)
const NIGHT_DOG := Color(0.70, 0.74, 0.95)
const DEEP := Color(0.03, 0.12, 0.27)
const LINE_STOPS := [[0.0, Color("fff6d2")], [0.34, Color("ffe14d")], [0.62, Color("ff9a2e")], [0.86, Color("ff3628")]]
const FLOATS := {"cork": "float_classic", "duck": "float_duck", "lily": "float_leaf", "frog": "float_wave",
		"firefly": "float_stars", "apple": "float_strawberry", "crown": "float_paw", "golden": "float_gold"}
## Plantas de enfeite da frente, nas beiradas: [x, y da base, escala, espelhada].
const FRONT_PLANTS := [[-176.0, 384.0, 1.0, false], [184.0, 262.0, 0.8, true], [-190.0, 760.0, 1.2, true],
		[184.0, 690.0, 1.05, false], [-180.0, 1092.0, 1.3, false], [178.0, 1090.0, 1.25, true]]

var run: LakeFishing.Run
var night := false
var morning := false
var reduced := false
var float_id := "cork"
var known := {}                ## id da espécie -> já pegou (senão é só um vulto)
var height_u := 780.0          ## altura visível em u
var surface := 236.0           ## y (u de tela) da superfície com a câmera parada no topo
## A câmera tem duas partes: `cam` desce a cena inteira (atrair) e `dive` rola SÓ a água, abaixo da linha d'água
## (briga e rede: o céu, o deque, o Tiro e a vara ficam parados na tela). `scroll` = as duas somadas.
var cam := 0.0
var dive := 0.0
var scroll := 0.0
var base_scale := 1.0          ## u -> px (o zoom do impacto multiplica isto)
var alpha := 1.0
var time := 0.0
var demo_lure := Vector2.INF   ## tutorial: sem uso no motor, só desenho
var zoom := 1.0
var zoom_focus := Vector2.ZERO
var shake := 0.0
var fx: Node2D
var wet_left := 0.0
var tug_left := 0.0  ## briga nova: o Tiro dá o puxão
var joy_left := 0.0
var hop_left := 0.0
var alert_left := 0.0  ## um muito raro apareceu: o Tiro fica de orelha em pé

var _bg: Node2D
var _snag_root: Node2D
var _deck: Node2D
var _fish_root: Node2D
var _gear: Node2D
var _views: Array[LakeFishView] = []
var _ghost: LakeFishView       ## vulto da lenda que cruza a tela
var _ghost_left := 0.0
var _ghost_dir := 1.0
var _glows: Array[Node2D] = []
var _critters: Node2D
var _clip: Control             ## recorte do que está debaixo d'água
var _water: Node2D             ## dentro do recorte, nas coordenadas do mundo desenhado
var _prizes: Node2D
var _front: Node2D
var _split := 0.0
var _flee := 0.0
var _apart := {}               ## peixe -> quanto o desenho se afasta dos outros
var _guides := [0.44, 0.62, 0.76, 0.88]
var _rod_pts := PackedVector2Array()
var _rod_uvs := PackedVector2Array()
var _rod_idx := PackedInt32Array()
var _rod_col := PackedColorArray()
var _line_pts := PackedVector2Array()
var _quad := PackedVector2Array()
var _quad_col := PackedColorArray()
var _wave := PackedVector2Array()
var _tip := TIP_CALM
var _rod_butt := HOLDER
var _rod_ctrl := Vector2.ZERO
var _rod_bend := 0.0
var _line_end := Vector2.ZERO
var _float_at := Vector2.INF
var _pose := "tiro_watch"
var _pose_time := 0.0
var _feet := TIRO_FEET
var _bubbles_amb: Array[Vector3] = []   # x, y, raio
var _shake_offset := Vector2.ZERO


func setup(p_run: LakeFishing.Run, p_height_u: float, p_known: Dictionary, hour: String, p_float: String) -> void:
	run = p_run
	height_u = p_height_u
	known = p_known
	night = hour == "night"
	morning = hour == "morning"
	float_id = p_float
	surface = surface_for(height_u)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _bg == null:
		_bg = _layer("Water", _draw_bg)
		_deck = _layer("Deck", _draw_deck)
		_clip = Control.new()
		_clip.name = "WaterClip"
		_clip.clip_contents = true
		_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_clip)
		_water = Node2D.new()
		_water.name = "Underwater"
		_clip.add_child(_water)
		_snag_root = Node2D.new()
		_snag_root.name = "Snags"
		_water.add_child(_snag_root)
		_critters = Node2D.new()  # atrás dos peixes: nunca cobrem o fisgado
		_critters.name = "Critters"
		_critters.draw.connect(_draw_critters)
		_water.add_child(_critters)
		_prizes = Node2D.new()
		_prizes.name = "Prizes"
		_prizes.draw.connect(_draw_bubbles)
		_water.add_child(_prizes)
		_fish_root = Node2D.new()
		_fish_root.name = "Fish"
		_water.add_child(_fish_root)
		_front = Node2D.new()
		_front.name = "FrontPlants"
		_front.draw.connect(_draw_front_plants)
		_water.add_child(_front)
		_gear = _layer("Gear", _draw_gear)
		fx = (load(FX) as GDScript).new()
		fx.name = "LakeFx"
		add_child(fx)
		_prepare_buffers()
		_seed_bubbles()
	fx.call("setup", self)
	cam = 0.0
	dive = 0.0
	scroll = 0.0
	_split = 0.0
	_flee = 0.0
	_apart.clear()
	zoom = 1.0
	shake = 0.0
	wet_left = 0.0
	joy_left = 0.0
	hop_left = 0.0
	_ghost_left = 0.0
	_pose = "tiro_watch"
	_feet = TIRO_FEET
	_tip = TIP_CALM
	_float_at = Vector2.INF
	_build_fish()
	_build_snags()
	render(1.0, 0.0)


func _layer(node_name: String, painter: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = node_name
	node.draw.connect(painter)
	add_child(node)
	return node


func _prepare_buffers() -> void:
	var n := ROD_SEGMENTS + 1
	_rod_pts.resize(n * 2)
	_rod_uvs.resize(n * 2)
	_rod_col.resize(n * 2)
	_rod_col.fill(Color.WHITE)
	for i in n:
		var u := float(i) / ROD_SEGMENTS
		_rod_uvs[i] = Vector2(u, 0.0)
		_rod_uvs[n + i] = Vector2(u, 1.0)
	for i in ROD_SEGMENTS:
		for v: int in [i, i + 1, n + i + 1, i, n + i + 1, n + i]:
			_rod_idx.append(v)
	_line_pts.resize(LINE_POINTS)
	_quad.resize(4)
	_quad_col.resize(4)
	_wave.resize(31)


func _seed_bubbles() -> void:
	for i in 26:
		_bubbles_amb.append(Vector3(randf_range(-170.0, 170.0), randf_range(10.0, 1040.0), randf_range(1.6, 4.2)))


# --- Conversões ----------------------------------------------------------------------------------------------------

## Aula da vovó: a linha aparece vermelha sem mexer no motor (-1 = a tensão de verdade).
var heat_show := -1.0


## O Tiro está segurando firme? (na briga nova, só com a argola na patinha)
func _gripping() -> bool:
	return run.duel.on if run.duel != null and run.state == "fight" else run.holding


func _heat() -> float:
	return maxf(run.line.heat, heat_show)


## Ponto do mundo (u do motor) -> u de tela deste nó.
func to_view(at: Vector2) -> Vector2:
	# Debaixo d'água o ponto rola também com o mergulho; o que está na superfície ou acima, não.
	return Vector2(at.x + 180.0, at.y + surface - cam - (dive if at.y > 0.5 else 0.0))


## Ponto de tela (u deste nó, sem zoom) -> mundo.
func to_world(at: Vector2) -> Vector2:
	var y := at.y - surface + cam
	return Vector2(at.x - 180.0, y + dive if y > 0.5 else y)


func surface_y() -> float:
	return surface - cam


func fish_view(i: int) -> LakeFishView:
	return _views[i] if i >= 0 and i < _views.size() else null


## Superfície da água (u de tela) com a câmera no topo: a ponta da vara fica abaixo do placar.
static func surface_for(tall: float) -> float:
	return clampf(tall * 0.30 + 24.0, 260.0, 322.0)


const LEGEND_LENGTH := 215.0

## Comprimento do desenho de um peixe (u) pelo tamanho real. O fisgado cresce só 15% (até 175).
static func length_for(cm: float) -> float:
	return clampf(52.0 + cm * 0.85, 62.0, 150.0)


func is_shadow(i: int) -> bool:
	return i != run.hooked and not bool(known.get(run.fish[i].id, false))


## Retângulo (u de tela) do Tiro, para o toque.
func dog_rect() -> Rect2:
	var at := to_view(_feet)
	return Rect2(at + Vector2(-48.0, -92.0), Vector2(100.0, 96.0))


func dog_mouth() -> Vector2:
	return to_view(_feet) + LakeArt.anchor(_pose, "mouth") - LakeArt.anchor(_pose, "feet")


func pose_name() -> String:
	return _pose


func rod_tip() -> Vector2:
	return to_view(_tip)


func line_end() -> Vector2:
	return _line_end


func camera_target() -> float:
	if run == null:
		return 0.0
	match run.state:
		"lure", "nibble", "bite":
			return clampf(run.lure.y + surface - height_u * 0.60, 0.0, maxf(0.0, WATER_H - (height_u - surface) + 90.0))
		"fight":
			# A água rola até o peixe ficar no meio do que sobra abaixo da linha d'água.
			var window := height_u - surface
			if run.duel != null:
				# Briga nova: o peixe fica sempre acima do quadro da patinha.
				var limit := height_u - _duel_up(run)
				return clampf(run.fish[run.hooked].pos.y - (limit - surface) * 0.7, 0.0, WATER_H)
			return clampf(run.fish[run.hooked].pos.y - window * 0.42, 0.0, maxf(0.0, WATER_H - window + 180.0))
		_:
			return 0.0


func _step_camera(delta: float) -> void:
	var fighting := run.state in ["fight", "net", "caught", "escaped"]
	var target := camera_target()
	if delta <= 0.0:
		scroll = target
		_split = 1.0 if fighting else 0.0
	else:
		scroll = lerpf(scroll, target, 1.0 - exp(-delta * (7.0 if fighting else 3.4)))
		_split = move_toward(_split, 1.0 if fighting else 0.0, delta / 0.35)
		if run.duel != null and run.state == "fight":
			# Sem atraso da câmera: nunca passa da faixa de cima.
			scroll = maxf(scroll, run.fish[run.hooked].pos.y + surface - (height_u - _duel_up(run)))
	# A troca é um deslize: o que sai de um entra no outro, o peixe não pula.
	var share := smoothstep(0.0, 1.0, _split)
	dive = scroll * share
	cam = scroll - dive
	var top := surface_y() - 2.0
	var cut_off := dive > 2.0 and not (run.state == "fight" and run.hooked >= 0 and run.fish[run.hooked].pos.y < 70.0)
	if not cut_off:
		top = -420.0
	_clip.position = Vector2(-10.0, top)
	_clip.size = Vector2(380.0, height_u + 30.0 - top)
	_water.position = -_clip.position


# --- Quadro --------------------------------------------------------------------------------------------------------

func render(p_alpha: float, delta: float) -> void:
	if run == null:
		return
	alpha = p_alpha
	time += delta
	wet_left = maxf(0.0, wet_left - delta)
	tug_left = maxf(0.0, tug_left - delta)
	joy_left = maxf(0.0, joy_left - delta)
	hop_left = maxf(0.0, hop_left - delta)
	alert_left = maxf(0.0, alert_left - delta)
	_step_camera(delta)
	_step_dog(delta)
	_step_fish(delta)
	_step_rod(delta)
	_step_line()
	_step_ambient(delta)
	_step_shake(delta)
	# Tremendo, a cena cresce um pouco: a borda do desenho nunca aparece.
	var grow := maxf(zoom, 1.0 + minf(shake, 0.3) * 0.14)
	var focus := zoom_focus if zoom > 1.0 else Vector2(180.0, height_u * 0.5)
	focus = focus.clamp(Vector2.ZERO, Vector2(360.0, height_u))
	scale = Vector2.ONE * base_scale * grow
	position = (focus * (1.0 - grow) + _shake_offset) * base_scale
	_bg.queue_redraw()
	_deck.queue_redraw()
	_gear.queue_redraw()
	_snag_root.position = to_view(Vector2(0.0, 1.0)) - Vector2(0.0, 1.0)
	_step_snags()
	_critters.queue_redraw()
	_prizes.queue_redraw()
	_front.queue_redraw()
	fx.call("tick", delta)


func zoom_scale() -> Vector2:
	return Vector2.ONE * zoom


func _step_shake(delta: float) -> void:
	if shake <= 0.0 or reduced:
		shake = 0.0
		_shake_offset = Vector2.ZERO
		return
	shake = maxf(0.0, shake - delta)
	_shake_offset = Vector2(sin(time * 71.0), cos(time * 57.0) * 0.6) * shake * 16.0
	if zoom != 1.0:
		zoom = maxf(1.0, zoom)


func _step_ambient(delta: float) -> void:
	if reduced:
		return
	for i in _bubbles_amb.size():
		var one := _bubbles_amb[i]
		one.y -= (14.0 + one.z * 6.0) * delta
		one.x += sin(time * 1.7 + i) * 6.0 * delta
		if one.y < 8.0:
			one.y = minf(WATER_H - 30.0, scroll + height_u - surface + randf_range(10.0, 260.0))
			one.x = randf_range(-170.0, 170.0)
		_bubbles_amb[i] = one
	if _ghost_left > 0.0:
		_ghost_left -= delta
		_ghost.position.x += _ghost_dir * 92.0 * delta
		_ghost.swim(delta, 40.0)
		if _ghost_left <= 0.0:
			_ghost.hide()


# --- Peixes --------------------------------------------------------------------------------------------------------

func _build_fish() -> void:
	for view in _views:
		_fish_root.remove_child(view)
		view.queue_free()
	_views.clear()
	for row: Dictionary in run.plan.fish:
		var view := LakeFishView.new(str(row.id), LEGEND_LENGTH if bool(row.get("legend", false)) else length_for(float(row.cm)))
		view.name = "LakeFish_%d" % int(row.i)
		view.set_meta("base", view.length)
		_fish_root.add_child(view)
		_views.append(view)


func _step_fish(delta: float) -> void:
	var lure_at := run.lure_prev.lerp(run.lure, alpha)
	var fighting := run.hooked >= 0 and run.state in ["fight", "net", "caught"]
	_flee = move_toward(_flee, 1.0 if fighting else 0.0, 1.0 if delta <= 0.0 else delta / 0.5)
	for i in _views.size():
		var view := _views[i]
		var one := run.fish[i]
		var at := one.prev.lerp(one.pos, alpha)
		var hooked := i == run.hooked
		var wanted := float(view.get_meta("base"))
		if hooked:
			wanted = maxf(wanted, minf(wanted * 1.15, 175.0))
		if not is_equal_approx(view.length, wanted):
			view.resize(wanted)
		var speed := one.vel.length()
		view.facing = float(one.dir)
		var pulling := false
		if hooked and run.state == "fight":
			pulling = run.fight.mood in ["run", "jerk", "wrap", "dive", "jump", "stuck", "shock"] or _heat() > 0.6
			if run.duel != null:
				pulling = run.duel.pull > 0.55 or _heat() > 0.6
		elif hooked:
			pulling = run.state == "net"
		view.pull = pulling
		view.position = to_view(at)
		# O fisgado fica inteiro na tela (só o desenho): nunca sai pela metade pela beirada.
		if hooked and run.state in ["fight", "net"]:
			var half := minf(view.length * 0.46, 150.0)
			view.position.x = clampf(view.position.x, half, 360.0 - half)
		var tilt := 0.0
		if speed > 6.0:
			tilt = clampf(atan2(one.vel.y, absf(one.vel.x) + 30.0), -0.44, 0.44)
		if hooked and run.state == "fight" and run.fight.mood == "dive":
			tilt = 0.55
		elif hooked and run.state == "fight" and run.fight.mood == "jump" and run.fight.warn_left <= 0.0:
			tilt = clampf(one.vel.y / 320.0, -0.8, 0.8)
		view.rotation = lerp_angle(view.rotation, tilt * float(one.dir), 1.0 if delta <= 0.0 else minf(1.0, delta * 10.0))
		view.swim(delta, speed + (60.0 if hooked and run.state == "fight" else 0.0), 1.5 if pulling else 1.0)
		# Perto da isca, a boca encosta nela (só o desenho).
		if i == run.suitor and run.state in ["lure", "nibble", "bite"]:
			var weight := 1.0 if run.state != "lure" else clampf(1.0 - (one.pos.distance_to(run.lure) - 8.0) / 70.0, 0.0, 1.0)
			view.position = view.position.lerp(to_view(lure_at) - (view.mouth() - view.position), weight)
		var shadow := is_shadow(i)
		view.set_dark((0.74 if night else 0.86) if shadow else 0.0)
		view.set_rim((0.9 if night else 0.45) if shadow else 0.0)
		var far := 0.0
		if not shadow:
			far = clampf((at.y - 240.0) / 900.0, 0.0, 0.34)
			if not one.ok or (run.state == "fight" and not hooked):
				far = maxf(far, 0.42)
		view.set_water(far)
		view.modulate.a = 1.0
		var bend := 0.0
		var glow := 0.0
		var glow_color := Color(1.0, 0.86, 0.2)
		view.set_marks(false)
		if hooked and run.state == "fight":
			var f := run.fight
			if f.warn_left > 0.0 and f.warn_dir != 0:
				bend = 0.9 * sin(time * 26.0) * 0.4 + 0.8
			# Choque: só as marcas claras do corpo acendem (nunca um bloco amarelo).
			if f.mood == "shock":
				glow = 0.32 + (0.0 if reduced else 0.13 * sin(time * 14.0))
				view.set_marks(true)
			elif f.warn_left > 0.0 and f.warn_kind == "shock":
				glow = 0.18 + (0.0 if reduced else 0.10 * sin(time * 12.0))
				view.set_marks(true)
			elif f.mood == "tired":
				view.modulate = Color(0.86, 0.9, 1.0)
			if f.mood != "tired":
				view.modulate = Color(1, 1, 1, 1)
			if f.hidden:
				view.modulate.a = 0.0
		view.set_bend(bend)
		view.set_glow(glow_color, glow)
		view.visible = one.present and absf(view.position.y - height_u * 0.5) < height_u * 0.5 + 160.0
		if night and not hooked and not shadow:
			view.modulate = Color(0.78, 0.82, 1.0, view.modulate.a)
	if fighting:
		_shoo()
	else:
		_keep_apart(delta)


## Na briga os outros correm para as beiradas, quase somem e nunca ficam na frente (nem atrás) do fisgado.
func _shoo() -> void:
	var star := _views[run.hooked]
	for i in _views.size():
		if i == run.hooked:
			continue
		var view := _views[i]
		var side := 1.0 if run.fish[i].pos.x >= run.fish[run.hooked].pos.x else -1.0
		view.position.x = lerpf(view.position.x, 180.0 + side * 196.0, ease(_flee, 0.5) * 0.85)
		if _flee > 0.2:
			view.facing = side
		var alpha_now := lerpf(1.0, 0.16, _flee)
		var gap := (view.position - star.position).abs()
		var reach := (view.length + star.length) * 0.5
		if gap.x < reach and gap.y < reach * 0.55:
			alpha_now *= 1.0 - _flee
		view.modulate.a = alpha_now


## Em volta da isca, quem chegou depois sobe ou desce um pouco (só o desenho). O mais interessado fica onde está.
func _keep_apart(delta: float) -> void:
	var order: Array[int] = []
	for i in _views.size():
		if i == run.suitor:
			order.push_front(i)
		else:
			order.append(i)
	var placed: Array[int] = []
	for i in order:
		var view := _views[i]
		if not run.fish[i].present:
			continue
		var push := 0.0
		if i != run.suitor:
			for other: int in placed:
				var there := _views[other].position
				var reach := (view.length + _views[other].length) * 0.5
				var gap := view.position + Vector2(0.0, push) - there
				# Folga de meia altura do maior entre um e outro (altura do desenho ~ 45% do comprimento).
				var tall := reach * 0.45 + maxf(view.length, _views[other].length) * 0.22
				if absf(gap.x) < reach * 0.95 and absf(gap.y) < tall:
					push += (tall - absf(gap.y)) * (1.0 if gap.y >= 0.0 else -1.0)
		var now := float(_apart.get(i, 0.0))
		now = push if delta <= 0.0 else lerpf(now, push, minf(1.0, delta * 5.0))
		_apart[i] = now
		view.position.y += now
		placed.append(i)


## Vulto enorme cruzando a tela (avisa que há uma lenda por perto).
func show_legend_ghost(id: String) -> void:
	if reduced:
		return
	if _ghost == null:
		_ghost = LakeFishView.new("", 300.0)
		_ghost.name = "LegendGhost"
		add_child(_ghost)
		move_child(_ghost, _deck.get_index())
	_ghost.set_fish(id)
	_ghost.resize(330.0)
	_ghost_dir = 1.0 if randf() < 0.5 else -1.0
	_ghost.facing = _ghost_dir
	_ghost.position = Vector2(180.0 - _ghost_dir * 350.0, surface + 190.0)
	_ghost.set_dark(1.0)
	_ghost.modulate.a = 0.7
	_ghost.show()
	_ghost_left = 7.6


# --- Galhos e pedras -------------------------------------------------------------------------------------------------

func _build_snags() -> void:
	for child in _snag_root.get_children():
		_snag_root.remove_child(child)
		child.queue_free()
	_glows.clear()
	var halo := ShaderMaterial.new()
	halo.shader = load("res://assets/shaders/flat_silhouette.gdshader") as Shader
	halo.set_shader_parameter("tint", Color(1.0, 0.74, 0.28, 0.20))
	for snag: Dictionary in run.plan.get("snags", []):
		var piece := "log_small" if str(snag.kind) == "branch" else "rocks"
		var holder := Node2D.new()
		holder.name = "Snag"
		holder.position = Vector2(float(snag.x), float(snag.y))
		_snag_root.add_child(holder)
		var width := 92.0
		var texture := LakeArt.tex(piece)
		var unit := width / maxf(1.0, float(texture.get_width()))
		var offset := Vector2(-width * 0.5, -float(texture.get_height()) * unit * 0.5)
		var glow := Node2D.new()
		glow.name = "Glow"
		glow.visible = false
		holder.add_child(glow)
		_glows.append(glow)
		for i in 16:
			var copy := Sprite2D.new()
			copy.texture = texture
			copy.centered = false
			copy.scale = Vector2.ONE * unit
			copy.position = offset + Vector2.from_angle(TAU * i / 8.0) * (3.0 if i < 8 else 6.5)
			copy.material = halo
			glow.add_child(copy)
		var top := Sprite2D.new()
		top.texture = texture
		top.centered = false
		top.scale = Vector2.ONE * unit
		top.position = offset
		holder.add_child(top)


## O brilho acende quando a isca (ou o peixe fisgado) chega perto do galho ou da pedra.
func _step_snags() -> void:
	var at := Vector2.INF
	if run.state in ["lure", "nibble", "bite"]:
		at = run.lure
	elif run.state == "fight" and run.hooked >= 0:
		at = run.fish[run.hooked].pos
	for glow in _glows:
		var near := 0.0
		if at != Vector2.INF:
			near = clampf((120.0 - at.distance_to((glow.get_parent() as Node2D).position)) / 55.0, 0.0, 1.0)
		glow.visible = near > 0.01
		glow.modulate.a = near * (0.85 if reduced else 0.65 + 0.35 * sin(time * 6.0))


# --- Tiro, vara e linha ----------------------------------------------------------------------------------------------

func _step_dog(delta: float) -> void:
	_pose_time += delta
	var pose := "tiro_watch"
	var feet := TIRO_FEET
	match run.state:
		"aim":
			pose = "tiro_alert" if alert_left > 0.0 else ("tiro_wag" if fmod(time, 5.0) > 3.2 else "tiro_watch")
		"cast":
			pose = "tiro_reach_0"
		"lure":
			var look := run.suitor >= 0 and run.fish[run.suitor].interest >= 0.35
			pose = "tiro_curious" if look else ("tiro_wag" if fmod(time, 6.0) > 4.6 else "tiro_watch")
			if alert_left > 0.0:
				pose = "tiro_alert"
		"nibble":
			pose = "tiro_alert"
		"bite":
			pose = "tiro_alert"
			if not reduced:
				feet.y -= absf(sin(time * 14.0)) * 7.0
		"fight":
			var f := run.fight
			if f.power_left > 0.0:
				pose = "tiro_super"
			elif _heat() > 0.7:
				pose = "tiro_drag"
				feet.x += 12.0 + (0.0 if reduced else sin(time * 40.0) * 2.0)
			elif tug_left > 0.0:
				pose = "tiro_pull_%d" % (int(time * 14.0) % 3)
				feet.x -= 12.0 * sin(PI * clampf(tug_left / 0.6, 0.0, 1.0))
			elif _gripping():
				var frames := [0, 1, 2, 1]
				pose = "tiro_pull_%d" % frames[int(time * (9.0 if f.countering else 6.0)) % frames.size()]
				if not reduced:
					feet.x -= absf(sin(time * 9.0)) * 3.0
			else:
				pose = "tiro_pull_3"
				feet.x += 5.0
		"net":
			pose = "tiro_reach_%d" % (int(time * 3.0) % 2)
			feet.x += 14.0
		"caught":
			pose = "tiro_joy" if joy_left > 0.0 else "tiro_proud"
			if joy_left > 0.0 and not reduced:
				feet.y -= absf(sin(time * 10.0)) * 22.0
		"escaped":
			pose = "tiro_sad" if run.state_time < 1.4 else "tiro_watch"
	if wet_left > 0.0 and run.state != "bite":
		pose = "tiro_wet"
	if hop_left > 0.0 and not reduced:
		feet.y -= sin(clampf(1.0 - hop_left / 0.35, 0.0, 1.0) * PI) * 16.0
	_feet = feet
	_pose = pose


func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)


func _mouth_world() -> Vector2:
	return _feet + LakeArt.anchor(_pose, "mouth") - LakeArt.anchor(_pose, "feet")


## Onde a ponta, o cabo e a curva da vara ficam agora (mundo).
func _step_rod(delta: float) -> void:
	var butt := HOLDER + Vector2(0.0, -52.0)
	var tip := TIP_CALM
	var ctrl := (butt + tip) * 0.5 + Vector2(-10.0, -20.0)
	var bend := 0.0
	match run.state:
		"aim":
			tip += Vector2(0.0, sin(time * 1.8) * 2.5)
		"cast":
			var k := clampf(run.state_time / float(run.d.cast.seconds), 0.0, 1.0)
			tip += Vector2(-60.0, -6.0).lerp(Vector2(20.0, 30.0), k) * (1.0 - absf(k * 2.0 - 1.0) * 0.4)
			ctrl += Vector2(-24.0 * (1.0 - k), -16.0)
		"lure":
			tip += Vector2(0.0, 6.0 + sin(time * 2.0) * 2.0)
		"nibble":
			tip += Vector2(3.0, 10.0 + sin(time * 34.0) * 5.0)
		"bite":
			tip += Vector2(14.0, 42.0 + sin(time * 40.0) * 3.0)
			bend = 0.8
		"fight":
			butt = _mouth_world() + Vector2(-4.0, 3.0)
			bend = clampf(0.25 + _heat(), 0.25, 1.2) if _gripping() or run.fight.mood == "run" else 0.14
			if tug_left > 0.0:
				bend = 1.2
			tip = Vector2(-10.0, -172.0) + Vector2(18.0, 74.0) * bend + Vector2(run.fight.lean * 16.0, 0.0)
			if _heat() > 0.74 and not reduced:
				tip += Vector2(sin(time * 63.0), cos(time * 49.0)) * 3.2
			ctrl = Vector2(lerpf(butt.x, tip.x, 0.55) - 6.0, tip.y - 26.0 + 2.0 * bend)
	var blend := 1.0 if delta <= 0.0 else minf(1.0, delta * 16.0)
	_tip = _tip.lerp(tip, blend)
	_rod_butt = butt
	_rod_ctrl = ctrl
	_rod_bend = bend


func _line_color(heat: float) -> Color:
	var result: Color = LINE_STOPS[0][1]
	for i in range(1, LINE_STOPS.size()):
		var at: float = LINE_STOPS[i][0]
		var from: float = LINE_STOPS[i - 1][0]
		if heat >= at:
			result = LINE_STOPS[i][1]
		elif heat > from:
			result = (LINE_STOPS[i - 1][1] as Color).lerp(LINE_STOPS[i][1], (heat - from) / (at - from))
	return result


func _lure_ring_offset() -> Vector2:
	var id := _bait_piece()
	return (LakeArt.anchor(id, "ring") - Vector2(LakeArt.size(id).x * 0.5, LakeArt.size(id).y * 0.55)) * _lure_scale(id)


## A isca tem o maior lado com 34 u: dá para ver qual é.
func _lure_scale(id: String) -> float:
	return 34.0 / maxf(LakeArt.size(id).x, LakeArt.size(id).y)


func _bait_piece() -> String:
	var id := str(run.plan.bait)
	return id if LakeArt.has(id) else "bait_worm"


## Pontos da linha, da ponta da vara até a isca ou a boca do peixe (u de tela).
func _step_line() -> void:
	var from := to_view(_tip)
	var to := from + Vector2(6.0, 40.0)
	var sag := Vector2.ZERO
	match run.state:
		"aim":
			to = from + Vector2(sin(time * 1.6) * 7.0, 66.0)
		"cast", "lure", "nibble":
			var lure_at := to_view(run.lure_prev.lerp(run.lure, alpha))
			if run.state == "nibble":
				lure_at += Vector2(sin(time * 46.0) * 2.0, 0.0)
			to = lure_at + _lure_ring_offset()
			sag = Vector2(sin(time * 1.4) * 5.0 - run.lure_vel.x * 0.07, 0.0 if run.state == "cast" else 6.0)
		"bite", "fight":
			var i := run.suitor if run.state == "bite" else run.hooked
			if i >= 0:
				to = _views[i].mouth()
			if run.state == "fight":
				var slack := 1.0 - clampf(_heat() * 1.6, 0.0, 1.0)
				sag = Vector2(run.fight.lean * -10.0, slack * (16.0 if _gripping() else 64.0))
				if not _gripping():
					sag.x += 26.0
		"net":
			to = _views[run.hooked].mouth()
			sag = Vector2(20.0, 14.0)
		"caught", "escaped":
			to = from + Vector2(sin(time * 3.0) * 16.0, 74.0)
	_line_end = to
	var ctrl := (from + to) * 0.5 + sag
	for i in LINE_POINTS:
		_line_pts[i] = _bezier(from, ctrl, to, float(i) / (LINE_POINTS - 1))
	if run.state == "fight" and _heat() > 0.8 and not reduced:
		for i in range(1, LINE_POINTS - 1):
			_line_pts[i].x += sin(time * 70.0 + i * 1.7) * 2.2 * sin(PI * float(i) / (LINE_POINTS - 1))
	_float_at = Vector2.INF
	if run.state in ["lure", "nibble", "bite"]:
		var y := surface_y()
		for i in range(1, LINE_POINTS):
			if _line_pts[i - 1].y <= y and _line_pts[i].y >= y:
				var k := (y - _line_pts[i - 1].y) / maxf(0.001, _line_pts[i].y - _line_pts[i - 1].y)
				_float_at = _line_pts[i - 1].lerp(_line_pts[i], k)
				break


## Posição (u de tela) de uma conta de nó `i` na linha.
func knot_at(i: int) -> Vector2:
	var t := 0.16 + 0.17 * i
	var f := t * (LINE_POINTS - 1)
	var a := int(f)
	return _line_pts[a].lerp(_line_pts[mini(a + 1, LINE_POINTS - 1)], f - a)


# --- Desenho: água e margem -----------------------------------------------------------------------------------------

func _quad_fill(node: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	_quad[0] = rect.position
	_quad[1] = Vector2(rect.end.x, rect.position.y)
	_quad[2] = rect.end
	_quad[3] = Vector2(rect.position.x, rect.end.y)
	_quad_col[0] = top
	_quad_col[1] = top
	_quad_col[2] = bottom
	_quad_col[3] = bottom
	node.draw_polygon(_quad, _quad_col)


func _draw_bg() -> void:
	var sy := surface_y()
	var water_top := sy
	var tint := NIGHT_WATER if night else Color.WHITE
	# Água (a imagem cobre os três fundos).
	var wide := 368.0 * WATER_DRAW
	var tall := (WATER_H + 24.0) * WATER_DRAW
	water_top = sy - dive
	_bg.draw_texture_rect(LakeArt.tex("water"), Rect2(180.0 - wide * 0.5, water_top, wide, tall), false, tint)
	var bottom := water_top + tall
	if bottom < height_u + 20.0:
		_bg.draw_rect(Rect2(-4.0, bottom, 368.0, height_u + 20.0 - bottom), DEEP)
		# Peixe do fundo na briga nova: o chão continua (a ponta de baixo da água espelhada), sem faixa lisa.
		if run.duel != null:
			var water := LakeArt.tex("water")
			var more := height_u + 20.0 - bottom
			var piece := more / tall * water.get_height()
			_bg.draw_set_transform(Vector2(0.0, bottom), 0.0, Vector2(1.0, -1.0))
			_bg.draw_texture_rect_region(water, Rect2(180.0 - wide * 0.5, -more, wide, more),
					Rect2(0.0, water.get_height() - piece, water.get_width(), piece), tint)
			_bg.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_rays(sy)
	_draw_scenery()
	# Fundo mais escuro lá embaixo.
	_quad_fill(_bg, Rect2(-4.0, height_u - 190.0, 368.0, 200.0), Color(DEEP, 0.0), Color(DEEP, 0.46))
	if sy > -30.0:
		_draw_shore(sy)
	if not reduced:
		for one in _bubbles_amb:
			var at := to_view(Vector2(one.x, one.y))
			if at.y > sy + 6.0 and at.y < height_u + 6.0:
				_bg.draw_circle(at, one.z, Color(1, 1, 1, 0.12), true, -1.0, true)
				_bg.draw_arc(at, one.z, 0.0, TAU, 14, Color(0.86, 0.98, 1.0, 0.55), 0.8, true)


func _draw_rays(sy: float) -> void:
	var strength := 0.035 if night else 0.085
	var top := maxf(sy, -20.0)
	var fade := clampf(1.0 - scroll / 520.0, 0.0, 1.0)
	if fade <= 0.0:
		return
	for i in 4:
		var x := 40.0 + i * 92.0 + (0.0 if reduced else sin(time * 0.5 + i * 2.1) * 16.0)
		var width := 18.0 + 8.0 * (i % 2)
		_quad[0] = Vector2(x, top)
		_quad[1] = Vector2(x + width, top)
		_quad[2] = Vector2(x + width - 50.0, top + 430.0)
		_quad[3] = Vector2(x - width - 70.0, top + 430.0)
		var glow := Color(0.88, 1.0, 1.0, strength * fade * (1.0 if reduced else 0.75 + 0.25 * sin(time * 1.3 + i)))
		_quad_col[0] = glow
		_quad_col[1] = glow
		_quad_col[2] = Color(glow, 0.0)
		_quad_col[3] = Color(glow, 0.0)
		_bg.draw_polygon(_quad, _quad_col)


func _piece(node: CanvasItem, id: String, base: Vector2, width: float, tint: Color = Color.WHITE, mirrored: bool = false, sway: float = 0.0) -> void:
	var texture := LakeArt.tex(id)
	if texture == null:
		return
	var unit := width / float(texture.get_width())
	var size_u := Vector2(width, float(texture.get_height()) * unit)
	var anchor := LakeArt.anchor(id, "base", Vector2(LakeArt.size(id).x * 0.5, LakeArt.size(id).y)) * LakeArt.PX * unit
	if base.y - size_u.y > height_u + 10.0 or base.y < -10.0:
		return
	node.draw_set_transform(base, sway, Vector2(-1.0 if mirrored else 1.0, 1.0))
	node.draw_texture_rect(texture, Rect2(-anchor, size_u), false, tint)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _sway(seed_value: float, amount: float = 0.05) -> float:
	return 0.0 if reduced else sin(time * 1.15 + seed_value) * amount


func _draw_scenery() -> void:
	var back := Color(0.50, 0.70, 0.86, 0.92) if not night else Color(0.35, 0.45, 0.72, 0.92)
	for rock: Array in run.plan.rocks:
		_piece(_bg, "rocks", to_view(Vector2(float(rock[0]), float(rock[1]) + 42.0)), 128.0, back)
	var logs: Array = run.plan.logs
	for i in logs.size():
		var at := Vector2(float(logs[i][0]), float(logs[i][1]) + 42.0)
		_piece(_bg, "log_big" if i == 0 else "log_small", to_view(at), 168.0 if i == 0 else 104.0, back, i == 1)
	var plants: Array = run.plan.plants
	for i in plants.size():
		var at := Vector2(float(plants[i][0]), float(plants[i][1]) + 74.0)
		var near := run.state == "lure" and absf(run.lure.x - at.x) < 55.0 and absf(run.lure.y - float(plants[i][1])) < 90.0
		_piece(_bg, "plant_%d" % (i % 3), to_view(at), 54.0 + 6.0 * (i % 2), Color(0.80, 0.94, 0.90) if not night else back,
				i == 2, _sway(i * 2.0, 0.09 if near else 0.05))
	_piece(_bg, "rock_cave", to_view(Vector2(132.0, 1072.0)), 110.0, back)


func _draw_shore(sy: float) -> void:
	var texture := LakeArt.tex("shore")
	# 890 px da arte = linha d'água da frente; cobre do topo da tela até ela.
	var unit := maxf(360.0 / float(texture.get_width()), surface / 890.0)
	var width := float(texture.get_width()) * unit
	var origin := Vector2((360.0 - width) * 0.72, sy - 890.0 * unit)
	var tint := NIGHT_BG if night else Color.WHITE
	_bg.draw_texture_rect_region(texture, Rect2(origin, Vector2(width, 890.0 * unit)), Rect2(0, 0, texture.get_width(), 890), tint)
	if night:
		var moon := Vector2(262.0, sy - surface + 92.0)
		_bg.draw_circle(moon, 26.0, Color(1.0, 0.96, 0.75, 0.18), true, -1.0, true)
		_bg.draw_circle(moon, 15.0, Color(1.0, 0.96, 0.80), true, -1.0, true)
		_bg.draw_circle(moon + Vector2(6, -4), 12.0, Color(0.20, 0.34, 0.72, 0.55), true, -1.0, true)
	elif morning:
		_quad_fill(_bg, Rect2(-4.0, sy - 96.0, 368.0, 96.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.55))
	# Brilho que desce a cachoeira.
	if not reduced:
		for i in 9:
			var fall := fposmod(time * 1.35 + i * 0.37, 1.0)
			var x := 1290.0 + 13.0 * i + sin(i * 9.0) * 6.0
			var y := 668.0 + 190.0 * fall
			var a := origin + Vector2(x - fall * 16.0, y) * unit
			_bg.draw_line(a, a + Vector2(-1.2, 9.0), Color(1, 1, 1, 0.75 * sin(PI * fall)), 2.0, true)


# --- Desenho: deque e Tiro ------------------------------------------------------------------------------------------

func _draw_deck() -> void:
	var sy := surface_y()
	if sy < -40.0:
		return
	var tint := NIGHT_DOG if night else Color.WHITE
	var end := to_view(Vector2(-58.0, DECK_Y))
	var jetty_size := LakeArt.size("jetty")
	var jetty_at := end - LakeArt.anchor("jetty", "end")
	# Sombra do deque na água.
	_deck.draw_set_transform(Vector2(to_view(Vector2(-110.0, 0.0)).x, sy + 8.0), 0.0, Vector2(1.0, 0.16))
	_deck.draw_circle(Vector2.ZERO, 92.0, Color(0.02, 0.22, 0.34, 0.28), true, -1.0, true)
	_deck.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_piece(_deck, "plant_2", to_view(Vector2(-168.0, 2.0)), 44.0, tint, false, _sway(4.0))
	_deck.draw_texture_rect(LakeArt.tex("jetty"), Rect2(jetty_at, jetty_size), false, tint)
	var bucket := LakeArt.size("bucket") * 0.82
	_deck.draw_texture_rect(LakeArt.tex("bucket"), Rect2(to_view(Vector2(-176.0, DECK_Y)) - Vector2(0.0, bucket.y - 6.0), bucket), false, tint)
	var holder := LakeArt.size("rod_holder") * 0.9
	_deck.draw_texture_rect(LakeArt.tex("rod_holder"), Rect2(to_view(HOLDER) - Vector2(holder.x * 0.5, holder.y - 6.0), holder), false, tint)
	var at := to_view(_feet)
	# Sombra do Tiro.
	_deck.draw_set_transform(Vector2(at.x + 2.0, to_view(Vector2(0.0, DECK_Y + 2.0)).y), 0.0, Vector2(1.0, 0.22))
	_deck.draw_circle(Vector2.ZERO, 34.0, Color(0.16, 0.08, 0.02, 0.34), true, -1.0, true)
	_deck.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var size_u := LakeArt.size(_pose)
	var squash := 1.0
	if not reduced and run.state in ["aim", "lure"]:
		squash = 1.0 + sin(time * 3.0) * 0.012
	var feet := LakeArt.anchor(_pose, "feet")
	_deck.draw_set_transform(at, 0.0, Vector2(2.0 - squash, squash))
	_deck.draw_texture_rect(LakeArt.tex(_pose), Rect2(-feet, size_u), false, tint)
	_deck.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- Desenho: vara, linha, isca, bichos -----------------------------------------------------------------------------

func _draw_rod() -> void:
	var id := "rod_" + str(run.plan.rod)
	if not LakeArt.has(id):
		id = "rod_bamboo_rod"
	var texture := LakeArt.tex(id)
	var h := float(texture.get_height())
	var axis := float(LakeArt.meta(id).get("axis_y", h * 0.5))
	var butt := to_view(_rod_butt)
	var tip := to_view(_tip)
	var ctrl := to_view(_rod_ctrl)
	if maxf(butt.y, tip.y) < -20.0:
		return
	var unit := ROD_LENGTH / float(texture.get_width())
	var n := ROD_SEGMENTS + 1
	var normal := Vector2.UP
	for i in n:
		var t := float(i) / ROD_SEGMENTS
		var p := _bezier(butt, ctrl, tip, t)
		var d := (ctrl - butt).lerp(tip - ctrl, t)
		if d.length_squared() > 0.001:
			normal = d.orthogonal().normalized()
			if normal.y > 0.0 and d.x >= 0.0:
				normal = -normal
		var grip := clampf((0.22 - t) / 0.05, 0.0, 1.0)
		var band := lerpf(14.0, 9.0, t)
		var above := lerpf(minf(axis, band), axis, grip)
		var below := lerpf(minf(h - axis, band), h - axis, grip)
		var thick := lerpf(1.2, 0.85, t)
		_rod_pts[i] = p + normal * above * unit * thick
		_rod_pts[n + i] = p - normal * below * unit * thick
		_rod_uvs[i] = Vector2(t, (axis - above) / h)
		_rod_uvs[n + i] = Vector2(t, (axis + below) / h)
	RenderingServer.canvas_item_add_triangle_array(_gear.get_canvas_item(), _rod_idx, _rod_pts, _rod_col, _rod_uvs,
			PackedInt32Array(), PackedFloat32Array(), texture.get_rid())
	# Passadores de linha, redondos e limpos, por dentro da curva.
	for t: float in _guides:
		var at := _bezier(butt, ctrl, tip, t)
		var d := ((ctrl - butt).lerp(tip - ctrl, t)).normalized()
		var under := d.orthogonal() if d.orthogonal().y > 0.0 else -d.orthogonal()
		var ring := at + under * 4.2
		_gear.draw_arc(ring, 2.6, 0.0, TAU, 14, Color("5a3608"), 2.2, true)
		_gear.draw_arc(ring, 2.6, 0.0, TAU, 14, Color("f0b437"), 1.1, true)
	_gear.draw_circle(tip, 2.2, Color("5a3608"), true, -1.0, true)


func _draw_gear() -> void:
	var sy := surface_y()
	_draw_surface(sy)
	_draw_rod()
	_draw_line()
	_draw_lure()
	_draw_float(sy)
	_draw_net()


func _draw_surface(sy: float) -> void:
	if sy < -12.0:
		return
	_quad_fill(_gear, Rect2(-4.0, sy, 368.0, 24.0), Color(0.86, 1.0, 1.0, 0.34), Color(0.86, 1.0, 1.0, 0.0))
	for i in _wave.size():
		var x := -6.0 + i * 12.4
		_wave[i] = Vector2(x, sy + (0.0 if reduced else sin(time * 2.4 + i * 0.75) * 2.0 + sin(time * 1.3 + i * 1.9) * 0.8))
	_gear.draw_polyline(_wave, Color(1, 1, 1, 0.92), 2.4, true)
	if not reduced:
		for i in 6:
			var phase := fposmod(time * 0.6 + i * 0.37, 1.0)
			var x := fposmod(i * 71.0 + floorf(time * 0.6 + i * 0.37) * 53.0, 340.0) + 10.0
			var a := sin(PI * phase)
			_gear.draw_line(Vector2(x - 5.0 * a, sy + 5.0), Vector2(x + 5.0 * a, sy + 5.0), Color(1, 1, 1, 0.8 * a), 1.6, true)
	# Vitórias-régias na beirada.
	for row: Array in [["lily_flower", 318.0, 36.0], ["lily", 254.0, 30.0]]:
		var id := str(row[0])
		var size_u := LakeArt.size(id) * (float(row[2]) * 1.4 / LakeArt.size(id).x)
		var water_y := float(LakeArt.meta(id).get("water_y", 30)) / float(LakeArt.meta(id).size[1]) * size_u.y
		var bob := 0.0 if reduced else sin(time * 1.6 + float(row[1])) * 1.4
		_gear.draw_texture_rect(LakeArt.tex(id), Rect2(float(row[1]) - size_u.x * 0.5, sy - water_y + bob, size_u.x, size_u.y), false,
				NIGHT_WATER if night else Color.WHITE)


func _draw_line() -> void:
	var heat := _heat() if run.state == "fight" else 0.0
	var color := _line_color(heat)
	var width := 1.8 + (1.2 * clampf(heat * 1.4, 0.0, 1.0))
	_gear.draw_polyline(_line_pts, Color(0.05, 0.14, 0.25, 0.45), width + 2.0, true)
	_gear.draw_polyline(_line_pts, color, width, true)
	if heat > 0.62:
		_gear.draw_polyline(_line_pts, Color(color, 0.26 + 0.12 * sin(time * 24.0)), width + 7.0, true)
	if run.state == "fight":
		for i in run.line.knots:
			var at := knot_at(i)
			_gear.draw_circle(at, 6.4, Color("7a4a12"), true, -1.0, true)
			_gear.draw_circle(at, 4.8, Color("ffc02e"), true, -1.0, true)
			_gear.draw_circle(at + Vector2(-1.4, -1.6), 1.6, Color("fff0b0"), true, -1.0, true)


func _draw_lure() -> void:
	if run.state not in ["aim", "cast", "lure", "nibble"]:
		return
	var id := _bait_piece()
	var at := _line_end - _lure_ring_offset()
	var size_u := LakeArt.size(id) * _lure_scale(id)
	var moving := run.state == "lure" and run.lure_vel.length() > 30.0
	if run.state != "aim":
		var pulse := 1.0 if reduced else 1.0 + 0.12 * sin(time * 5.0)
		# O brilho fica atrás e bem leve, sem virar uma bolinha.
		for ring in 4:
			_gear.draw_circle(at, (30.0 - ring * 4.0) * pulse, Color(1.0, 0.99, 0.82, 0.055), true, -1.0, true)
		if str(run.plan.piece) == "glow":
			_gear.draw_circle(at, 46.0 * pulse, Color(0.75, 1.0, 0.45, 0.16), true, -1.0, true)
	var wiggle := 0.0
	if not reduced:
		wiggle = sin(time * 3.0) * 0.10 + (sin(time * 22.0) * 0.22 if moving or run.state == "nibble" else 0.0)
	_gear.draw_set_transform(at, wiggle, Vector2.ONE)
	_gear.draw_texture_rect(LakeArt.tex(id), Rect2(-size_u * Vector2(0.5, 0.55), size_u), false)
	_gear.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if moving or run.state == "nibble":
		for side: float in [-1.0, 1.0]:
			var from := 0.0 if side > 0.0 else PI
			for r: float in [21.0, 27.0]:
				_gear.draw_arc(at, r + fmod(time * 16.0, 3.0), from - 0.55, from + 0.55, 10, Color(1, 1, 1, 0.9 if r < 24.0 else 0.55), 2.0, true)


func _draw_float(_sy: float) -> void:
	if _float_at == Vector2.INF:
		return
	var id := str(FLOATS.get(float_id, "float_classic"))
	var size_u := LakeArt.size(id) * 0.72
	var dip := 0.0 if reduced else sin(time * 3.2) * 1.6
	if run.state == "nibble":
		dip = sin(time * 30.0) * 4.0
	elif run.state == "bite":
		dip = 13.0
	var at := _float_at + Vector2(0.0, dip)
	_gear.draw_set_transform(Vector2(at.x, _float_at.y + 2.0), 0.0, Vector2(1.0, 0.28))
	var ring := fposmod(time * 1.3, 1.0)
	_gear.draw_arc(Vector2.ZERO, 11.0 + ring * 16.0, 0.0, TAU, 26, Color(1, 1, 1, 0.8 * (1.0 - ring)), 2.4, true)
	_gear.draw_set_transform(at, 0.0 if reduced else sin(time * 2.0) * 0.10, Vector2.ONE)
	_gear.draw_texture_rect(LakeArt.tex(id), Rect2(Vector2(-size_u.x * 0.5, -size_u.y * 0.68), size_u), false)
	_gear.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_bubbles() -> void:
	var texture := LakeArt.tex("bubble")
	if run.state in ["caught", "escaped"]:
		return
	for bubble: Dictionary in run.bubbles:
		if bool(bubble.taken):
			continue
		var at := to_view(Vector2(float(bubble.x), float(bubble.y)))
		if at.y < -40.0 or at.y > height_u + 40.0:
			continue
		at.y += 0.0 if reduced else sin(time * 2.0 + float(bubble.id)) * 3.0
		if bool(bubble.chest):
			var chest := LakeArt.size("chest_closed") * 0.95
			_prizes.draw_circle(at, 30.0, Color(1.0, 0.86, 0.3, 0.24), true, -1.0, true)
			_prizes.draw_texture_rect(LakeArt.tex("chest_closed"), Rect2(at - chest * 0.5, chest), false)
			continue
		_prizes.draw_circle(at, 22.0, Color(1.0, 0.92, 0.45, 0.20), true, -1.0, true)
		var icon := _icon_of("", COIN)
		var items: Dictionary = bubble.items
		if not items.is_empty():
			icon = _icon_of(str(items.keys()[0]), COIN)
		if icon != null:
			var box := icon.get_size() * (26.0 / maxf(icon.get_width(), icon.get_height()))
			_prizes.draw_texture_rect(icon, Rect2(at - box * 0.5, box), false)
		_prizes.draw_texture_rect(texture, Rect2(at - Vector2(23, 23), Vector2(46, 46)), false)


## Plantas de enfeite da frente, nas beiradas da água.
func _draw_front_plants() -> void:
	var tint := Color(0.86, 0.95, 0.92) if not night else Color(0.45, 0.55, 0.82)
	for i in FRONT_PLANTS.size():
		var row: Array = FRONT_PLANTS[i]
		var base := to_view(Vector2(float(row[0]), float(row[1])))
		var texture := LakeArt.tex("plant_%d" % (i % 3))
		var size_u := LakeArt.size("plant_%d" % (i % 3)) * float(row[2])
		if base.y - size_u.y > height_u or base.y < surface_y():
			continue
		var sway := 0.0 if reduced else sin(time * 0.9 + i * 1.7) * 0.06
		_front.draw_set_transform(base, sway, Vector2(-1.0 if bool(row[3]) else 1.0, 1.0))
		_front.draw_texture_rect(texture, Rect2(Vector2(-size_u.x * 0.5, -size_u.y), size_u), false, tint)
		_front.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_critters() -> void:
	for critter in run.critters:
		if not critter.active:
			continue
		var at := to_view(critter.prev.lerp(critter.pos, alpha))
		var size_u := LakeArt.size(critter.kind)
		var wobble := 0.0 if reduced else sin(time * 6.0) * 0.09
		_critters.draw_set_transform(at, wobble * critter.dir, Vector2(float(critter.dir), 1.0))
		_critters.draw_texture_rect(LakeArt.tex(critter.kind), Rect2(-size_u * 0.5, size_u), false)
		_critters.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if not critter.leaving:
			var beat := fposmod(time * 1.4, 1.0)
			_critters.draw_arc(at, 34.0 + beat * 14.0, 0.0, TAU, 32, Color(1.0, 0.96, 0.8, 0.9 * (1.0 - beat)), 3.0, true)


func _draw_net() -> void:
	if not (run.state == "net" or run.state == "caught"):
		return
	var at := to_view(Vector2(run.net.center, 0.0))
	var half := run.net.half
	var inside := run.in_net()
	if run.state == "net":
		var ring := Color("5ee05a") if inside else Color(1.0, 0.97, 0.85, 0.95)
		_gear.draw_set_transform(at + Vector2(0.0, 6.0), 0.0, Vector2(1.0, 0.42))
		_gear.draw_circle(Vector2.ZERO, half + 8.0, Color(ring, 0.30 if inside else 0.12), true, -1.0, true)
		for i in 14:
			var from := TAU * i / 14.0 + time * 1.4
			_gear.draw_arc(Vector2.ZERO, half + 10.0, from, from + 0.28, 6, ring, 5.0, true)
		_gear.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var id := "net_full" if run.state == "caught" else "net"
	var unit := (half * 2.0 + 8.0) / 160.0
	var size_u := LakeArt.size(id) * LakeArt.PX * unit
	var hoop := LakeArt.anchor(id, "hoop") * LakeArt.PX * unit
	var lift := 0.0
	if run.state == "caught":
		lift = -58.0 * ease(clampf(run.state_time + _caught_time * 2.2, 0.0, 1.0), 0.4)
	var bob := Vector2(0.0, lift + (0.0 if reduced else sin(time * 5.0) * 1.5))
	_gear.draw_texture_rect(LakeArt.tex(id), Rect2(at + Vector2(0.0, 10.0) - hoop + bob, size_u), false)


var _caught_time := 0.0


func set_caught_time(value: float) -> void:
	_caught_time = value


var _icons: Dictionary = {}


## Ícone do prêmio da bolha (guardado: nada de carregar a cada quadro).
func _icon_of(item: String, fallback: String) -> Texture2D:
	var key := item if item != "" else fallback
	if not _icons.has(key):
		var path := str(Database.items.get(item, {}).get("icon", fallback))
		_icons[key] = UiKit.ui_icon(path) if ResourceLoader.exists(path) else load(fallback) as Texture2D
	return _icons[key]


## Na roda a patinha sobe mais (e a palavra com ela): o peixe fica um pouco mais alto.
func _duel_up(run: LakeFishing.Run) -> float:
	return DUEL_FISH_UP + (40.0 if run.duel != null and run.duel.trick == "orbit" else 0.0)
