extends CanvasLayer
## A aula da vovó, aprender fazendo: o tempo congela em cada passo até a pessoa fazer, o resto da tela escurece e sobra
## um buraco no que importa. Também a apresentação do peixe fisgado e a primeira vez de cada golpe. Nada aqui entra no
## relatório do motor. Camada própria, por cima do almanaque. Passos salvos em `fishing.tutorial`; a parte do
## personagem e cada dica ficam em `progress.seen["lake_tip:<id>"]`.
## Nós (testes): `GuideBalloon` (metas `text`, `phase`, `tap`), `GuideSkip` (retângulo em `skip_rect`).

const FONT := "res://assets/fonts/font_wood.tres"
const ALMANAC := "res://scripts/ui/fish_almanac.gd"
const INK := Color("4a2408")
const SOFT := Color("8a5a2c")
const CREAM := Color("fff6dc")
const SUN := Color("ffd93b")
const DIM := Color(0.01, 0.05, 0.1, 0.55)
const MOUSE_ID := -2
const PERSONALITY := "lake_tip:personality"
const PARTS := 9
const TIP_MAX := 6.0
const CHANGED := "ui:lake_control_2"  ## folha "Mudou: agora a isca segue o seu dedo" (uma vez)
const CHANGED_MAX := 10.0

## passo -> [parte (bolinhas), frase, toca para continuar?]
const STEPS := {
	"rod": [1, "A vara diz até onde a isca vai.", true],
	"bait": [1, "A isca chama o peixe certo.", true],
	"piece": [1, "A ajuda é um truque a mais.", true],
	"aim": [1, "Arraste para escolher onde a isca cai. Solte!", false],
	"drag": [2, "Arraste o dedo: a isca vai junto!", false],
	"hops": [2, "Agora dê pulinhos com ela!", false],
	"ring": [3, "Olha o ?: ele está gostando!", true],
	"wait": [4, "Beliscou! Espere...", false],
	"bite": [4, "Puxe para cima!", false],
	"haul": [5, "Segure para puxar ele para cima.", false],
	"heat": [5, "Linha vermelha? Solte um pouquinho!", false],
	"knots": [5, "São três nós. Se soltarem todos, ele foge.", true],
	"pull": [6, "Ele correu para lá? Puxe para o outro lado!", false],
	"reel": [7, "Ele cansou! Segure e recolha.", false],
	"net": [8, "Toque quando ele passar no aro.", false],
	"nature": [9, "", true],
	"book": [9, "O livro guarda tudo. Toque nele!", true],
	"page": [9, "Aqui fica o truque de cada um. Já vem quando o peixe aparece!", true],
	"trio": [9, "Uns correm, uns se escondem, uns até fingem. Descubra!", true],
}
## dica -> [frase, o que a pessoa faz]
const TIPS := {
	"jump": ["Pulou? Solte!", "release"],
	"jerk": ["Tranco! Puxe para o outro lado.", "lean"],
	"mud": ["Lodo: siga a linha.", "tap"],
	"wrap": ["Enrolou? Puxe para o meio.", "lean"],
	"stuck": ["Grudou! Puxe de um lado e do outro.", "drag"],
	"shock": ["Brilhou? Solte antes do choque!", "release"],
	"cry": ["Ele chora só para dar pena. Puxe!", "hold"],
	"sleep": ["Dormiu? Recolha rápido!", "hold"],
	"feint": ["Era fingimento! Espere ele correr de verdade.", "tap"],
	"turtle": ["Toque nela, senão rói a linha!", "press"],
	"otter": ["Espante a lontra!", "press"],
}
const TRIO := [["fish_mandi", "Buááá!"], ["fish_cascudo", "Daqui eu não saio!"], ["fish_pirarara", "Zzz..."]]

var game: LakeGame
## Aula da primeira pesca (ou revista pelo "?") em andamento.
var active := false
var phase := ""
var tip := ""
var skip_rect := Rect2()

var _view: Control
var _balloon: Control
var _font: Font
var _face: Texture2D
var _time := 0.0
var _since := 0.0
var _progress := 0.0
var _done := {}
var _fish := ""
var _banner := {}
var _banner_left := 0.0
var _small := ""
var _small_left := 0.0
var _card_wait := -1.0
var _changed := false
var _moved := 0.0
var _pressed := false
var _taps := {}  ## dedos engolidos (para engolir também a saída deles)


func setup(p_game: LakeGame) -> void:
	game = p_game
	layer = 27
	_font = load(FONT) as Font
	_face = ProgressionUi.npc_portrait("bloblo")
	_view = Control.new()
	_view.name = "GuideView"
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_view.draw.connect(_draw)
	add_child(_view)
	_balloon = Control.new()
	_balloon.name = "GuideBalloon"
	_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(_balloon)
	visible = false


## Começo de cada linha.
func start(on: bool) -> void:
	active = on
	phase = ""
	tip = ""
	_done = {}
	_banner = {}
	_small_left = 0.0
	_card_wait = -1.0
	_progress = 0.0
	visible = false
	_changed = not on and not game.practice and GameState.fishing_tutorial_done() and not GameState.progress.seen.has(CHANGED)
	if on or _changed:
		GameState.mark_seen([CHANGED] as Array[String])
		_since = 0.0
	if on:
		var steps: Array[String] = ["rod", "bait"]
		if not GameState.fishing.pieces.is_empty():
			steps.append("piece")
		_go(steps[0])


func showing() -> bool:
	return visible


func _go(next: String) -> void:
	if next == phase:
		return
	if phase != "":
		_done[phase] = true
	phase = next
	_since = 0.0
	_progress = 0.0
	_moved = 0.0
	if next == "":
		return
	var saved: Dictionary = {"aim": 2, "drag": 3, "bite": 6, "pull": 10, "reel": 11, "net": 12}
	if saved.has(next):
		GameState.advance_fishing_tutorial(int(saved[next]))


## O dedo encostou num passo de fazer: a mãozinha some por um instante.
func touched() -> void:
	_pressed = true


# --- O que congela ------------------------------------------------------------------------------------------------

func frozen(run: LakeFishing.Run) -> bool:
	if not _banner.is_empty() or _changed:
		return true
	if tip != "":
		return not _tip_done(run)
	if not active:
		return false
	match phase:
		"ring", "knots":
			return true
		"bite":
			return not run.holding and not _pressed
		"haul", "reel":
			return not run.holding
		"heat":
			return run.holding
		"pull":
			var dir := _side(run)
			return dir != 0 and not (run.holding and run.fight.lean * float(dir) <= -0.5)
	return false


func _side(run: LakeFishing.Run) -> int:
	if run.fight.warn_left > 0.0 and run.fight.warn_kind in ["run", "jerk", "wrap"]:
		return run.fight.warn_dir
	if run.fight.run_dir != 0 and run.fight.mood in ["run", "jerk", "wrap"]:
		return run.fight.run_dir
	return 0


func _tip_done(run: LakeFishing.Run) -> bool:
	if _since < 0.7 or run.state != "fight":
		return run.state != "fight"
	var done := false
	match str(TIPS[tip][1]):
		"release":
			done = not run.holding
		"hold":
			done = run.holding
		"lean":
			var dir := run.fight.warn_dir if run.fight.warn_left > 0.0 else run.fight.run_dir
			done = run.holding and run.fight.lean * float(dir) <= -0.4
		"drag":
			done = run.holding and _moved > 40.0
		_:
			done = _pressed
	# Ninguém fica preso numa dica: depois de alguns segundos o jogo anda.
	if done or _since > TIP_MAX:
		tip = ""
		return true
	return false


# --- Ganchos da tela ------------------------------------------------------------------------------------------------

## Fisgou: quem é este? Quem nunca foi pego para a cena com o nome, a fala e a dica da briga.
func hooked(species: String, known: int, legend: bool, extra_knots := 0) -> void:
	_fish = species
	_banner = {}
	if active or legend:
		return
	var def: Dictionary = Database.fishing.fish.get(species, {})
	if def.is_empty():
		return
	var title := "%s, %s" % [Database.item_name(species), str(def.get("nick", ""))]
	var reinforced := extra_knots > 0 and not GameState.progress.seen.has("lake_tip:reinforce")
	if reinforced:
		GameState.mark_seen(["lake_tip:reinforce"] as Array[String])
	if known < 2:
		_banner = {"id": species, "title": title, "says": str(def.get("says", "")), "tip": str(def.get("tip_fight", "")),
				"extra": "Reforcei a linha para você!" if reinforced else ""}
		_banner_left = 3.2 if reinforced else 2.4
		_since = 0.0
	else:
		_small = title
		_small_left = 1.5


func event(data: Dictionary) -> void:
	var run := game.run
	var key := ""
	match str(data.type):
		"warn":
			var kind := str(data.kind)
			key = "mud" if kind == "dive" else kind
		"mud":
			key = "mud"
		"critter":
			key = str(data.get("kind", "turtle"))
	if active or not TIPS.has(key) or tip != "" or not _banner.is_empty():
		return
	if run == null or (run.state != "fight" and key not in ["turtle", "otter"]):
		return
	var seen := "lake_tip:" + key
	if GameState.progress.seen.has(seen):
		return
	GameState.mark_seen([seen] as Array[String])
	if key in ["turtle", "otter"] and run.state != "fight":
		_small = str(TIPS[key][0])
		_small_left = 2.6
		return
	tip = key
	_since = 0.0
	_moved = 0.0
	_pressed = false


## O cartão do peixe apareceu (ou o treino acabou): a parte da personalidade, uma vez.
func card(species: String) -> void:
	_fish = species
	if game.practice or not GameState.progress.seen.has(PERSONALITY):
		_card_wait = 0.0 if game.practice else 1.3
		active = true
		phase = ""


# --- Entrada --------------------------------------------------------------------------------------------------------

func _tap_step() -> bool:
	return visible and (_changed or not _banner.is_empty() or (active and STEPS.has(phase) and bool(STEPS[phase][2])))


## Verdadeiro = o toque é da aula (ninguém mais recebe). O X de cima passa sempre.
func feed(input: InputEvent) -> bool:
	var id := 0
	var point := Vector2.ZERO
	var down := false
	var up := false
	if input is InputEventScreenTouch:
		var touch := input as InputEventScreenTouch
		id = touch.index
		point = touch.position
		down = touch.pressed
		up = not touch.pressed
	elif input is InputEventMouseButton:
		var button := input as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return false
		id = MOUSE_ID
		point = button.position
		down = button.pressed
		up = not button.pressed
	elif input is InputEventScreenDrag:
		_moved += absf((input as InputEventScreenDrag).relative.x) / game.stage.base_scale
		return _taps.has((input as InputEventScreenDrag).index)
	else:
		return false
	if up:
		if not _taps.has(id):
			return false
		var what: String = _taps[id]
		_taps.erase(id)
		if what == "skip":
			skip()
		elif what == "tap":
			_next()
		return true
	if not down or not visible or game.confirming:
		return false
	var at := point / game.stage.base_scale
	if LakeGame.EXIT_RECT.grow(4.0).has_point(at):
		return false
	if active and skip_rect.has_point(at):
		_taps[id] = "skip"
		return true
	if _tap_step():
		# A tela só muda quando o dedo sai. O mouse emulado do toque só é engolido (não conta outra vez).
		_taps[id] = "held" if input.device == InputEvent.DEVICE_ID_EMULATION else "tap"
		return true
	return false


func _next() -> void:
	if _changed:
		if _since >= 0.4:
			_changed = false
		return
	if not _banner.is_empty():
		_banner = {}
		return
	if _since < 0.25:
		return
	match phase:
		"rod":
			_go("bait")
		"bait":
			_go("piece" if not GameState.fishing.pieces.is_empty() else "aim")
		"piece":
			_go("aim")
		"ring", "knots":
			_go("")
		"nature":
			_go("book")
		"book":
			_go("page")
			game.open_almanac(_fish)
		"page":
			_go("trio")
		"trio":
			_finish()


func skip() -> void:
	if not game.practice:
		GameState.finish_fishing_tutorial()
		GameState.mark_seen([PERSONALITY] as Array[String])
	var was_card := phase in ["nature", "book", "page", "trio"] or _card_wait >= 0.0
	_end()
	if was_card:
		_leave_book()


func _finish() -> void:
	if not game.practice:
		GameState.mark_seen([PERSONALITY] as Array[String])
	_end()
	_leave_book()


func _end() -> void:
	active = false
	phase = ""
	tip = ""
	_card_wait = -1.0
	visible = false
	game.stage.heat_show = -1.0


func _leave_book() -> void:
	if game.almanac_open():
		(load(ALMANAC) as GDScript).call("close")
	if game.phase in ["card", "lesson"]:
		if game.phase == "lesson":
			game.new_round()
		else:
			game.again()


# --- Quadro ---------------------------------------------------------------------------------------------------------

func _advance_step(delta: float, run: LakeFishing.Run) -> void:
	if phase in ["rod", "bait", "piece"]:
		return
	if _card_wait >= 0.0:
		_card_wait -= delta
		if _card_wait < 0.0:
			_go("nature")
		return
	if phase in ["nature", "book", "page", "trio"] or game.phase != "play":
		if phase not in ["nature", "book", "page", "trio"]:
			_go("")
		return
	match run.state:
		"aim":
			_go("aim")
		"cast":
			_go("")
		"lure", "nibble":
			_lure_step(delta, run)
		"bite":
			if phase != "bite":
				_pressed = false
			_go("bite")
		"fight":
			_fight_step(delta, run)
		"net":
			_go("net")
		_:
			_go("")


func _lure_step(_delta: float, run: LakeFishing.Run) -> void:
	var interest := 0.0
	if run.suitor >= 0:
		interest = run.fish[run.suitor].interest
	if run.state == "nibble":
		_go("wait")
	elif not _done.has("drag"):
		_go("drag")
		if run.holding:
			_progress += run.lure.distance_to(run.lure_prev)
		if _progress >= 70.0:
			_go("hops")
	elif not _done.has("ring"):
		if phase != "ring":
			_go("hops")
			if interest >= 0.34:
				_go("ring")
	elif interest < 0.34:
		_go("hops")
	else:
		_go("")


func _fight_step(delta: float, run: LakeFishing.Run) -> void:
	game.stage.heat_show = 0.95 if phase == "heat" else -1.0
	if phase == "knots":
		return
	if not _done.has("haul"):
		if _side(run) == 0 or phase == "haul":
			_go("haul")
			if run.holding:
				_progress += delta
			if _progress >= 1.0:
				_go("heat")
		return
	if not _done.has("heat"):
		_go("heat")
		if not run.holding:
			_progress += delta
		if _progress >= 0.5:
			_go("knots")
		return
	if _side(run) != 0 and not _done.has("pull"):
		_go("pull")
		if run.holding and run.fight.lean * float(_side(run)) <= -0.5:
			_progress += delta
		if _progress >= 0.6:
			_go("")
	elif phase == "pull":
		_go("")
	elif run.fight.mood == "tired":
		_go("reel")
	else:
		_go("")


func tick(delta: float) -> void:
	var run := game.run
	if run == null or game.stage == null or game.confirming:
		visible = false
		return
	_time += delta
	_since += delta
	_small_left = maxf(0.0, _small_left - delta)
	if not _banner.is_empty():
		_banner_left -= delta
		if _banner_left <= 0.0:
			_banner = {}
	if _changed and _since > CHANGED_MAX:
		_changed = false
	if active:
		_advance_step(delta, run)
	var talking := _changed or (active and phase != "") or tip != ""
	visible = game.phase != "box" and (talking or not _banner.is_empty() or _small_left > 0.0)
	_pressed = _pressed and (tip != "" or phase == "bite")
	if not visible:
		return
	var k := game.stage.base_scale
	_view.scale = Vector2.ONE * k
	_view.size = Vector2(360.0, game.stage.height_u)
	_balloon.set_meta("phase", "changed" if _changed else (phase if active else tip))
	_balloon.set_meta("text", _text())
	_balloon.set_meta("tap", _tap_step())
	_view.queue_redraw()


func _text() -> String:
	if _changed:
		return "Mudou: agora a isca segue o seu dedo"
	if tip != "":
		return str(TIPS[tip][0])
	if not active or phase == "":
		return ""
	if phase == "nature":
		var def: Dictionary = Database.fishing.fish.get(_fish, {})
		var nick := str(def.get("nick", "o peixe"))
		var article := "Essa é a" if nick.begins_with("a ") else "Esse é o"
		return "%s %s, %s. Cada peixe tem um jeito!" % [article, Database.item_name(_fish), nick]
	return str(STEPS[phase][1])


# --- Desenho --------------------------------------------------------------------------------------------------------

## O que fica aceso (u). Vazio = sem escurecer (a pessoa precisa ver a lagoa toda).
func _hole() -> Rect2:
	if not active:
		return Rect2()
	var run := game.run
	match phase:
		"rod", "bait", "piece":
			return (game.bench.call("rect_u", phase) as Rect2).grow(5.0)
		"ring":
			if run.suitor >= 0:
				return Rect2(game.stage.to_view(run.fish[run.suitor].pos) - Vector2(70, 80), Vector2(140, 130))
		"bite":
			return Rect2(game.stage.to_view(run.lure) - Vector2(70, 112), Vector2(140, 172))
		"knots":
			return Rect2(4, 6, 122, 52)
		"book":
			return _node_rect(game.card, "ResultAlmanac").grow(6.0)
		"page":
			var book: Node = (load(ALMANAC) as GDScript).call("current")
			var top := _node_rect(book, "CallCard")
			if top.has_area():
				return top.merge(_node_rect(book, "FightCard")).grow(5.0)
	return Rect2()


func _node_rect(root_node: Node, node_name: String) -> Rect2:
	if root_node == null or not is_instance_valid(root_node):
		return Rect2()
	var found := root_node.find_children(node_name, "", true, false)
	if found.is_empty():
		return Rect2()
	var rect := (found.back() as Control).get_global_rect()
	var k := game.stage.base_scale
	return Rect2(rect.position / k, rect.size / k)


func _draw() -> void:
	var h := _view.size.y
	if _changed:
		_draw_changed(h)
		return
	if not _banner.is_empty():
		_draw_banner(h)
		return
	if _small_left > 0.0 and tip == "" and (not active or phase == ""):
		_draw_small()
		return
	var text := _text()
	if text == "":
		return
	var hole := _hole()
	if hole.has_area():
		_view.draw_rect(Rect2(0, 0, 360, hole.position.y), DIM)
		_view.draw_rect(Rect2(0, hole.end.y, 360, h - hole.end.y), DIM)
		_view.draw_rect(Rect2(0, hole.position.y, hole.position.x, hole.size.y), DIM)
		_view.draw_rect(Rect2(hole.end.x, hole.position.y, 360 - hole.end.x, hole.size.y), DIM)
		var beat := 0.0 if Motion.reduced else 2.0 * sin(_time * 6.0)
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = SUN
		ring.set_border_width_all(4)
		ring.set_corner_radius_all(18)
		_view.draw_style_box(ring, hole.grow(beat))
	var tap := _tap_step()
	var extra := 66.0 if active and phase == "trio" else 0.0
	var tall := 92.0 + extra + (28.0 if active else 0.0)
	var y := _balloon_y(hole, tall, h)
	var rect := Rect2(10, y, 340, tall)
	_balloon.position = rect.position
	_balloon.size = rect.size
	_draw_paper(rect)
	var face_at := rect.position + Vector2(36, 46)
	_view.draw_circle(face_at, 31.0, SOFT, true, -1.0, true)
	_view.draw_circle(face_at, 28.0, Color("ffe9b8"), true, -1.0, true)
	_view.draw_texture_rect(_face, Rect2(face_at - Vector2(28, 28), Vector2(56, 56)), false)
	var size_px := 18
	var area := 250.0
	var lines := _wrap(text, size_px, area)
	while lines.size() > 3 and size_px > 15:
		size_px -= 1
		lines = _wrap(text, size_px, area)
	var top := rect.position.y + 46.0 - (lines.size() - 1) * 11.0
	for i in lines.size():
		_view.draw_string(_font, Vector2(rect.position.x + 76.0, top + i * 22.0 + 6.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, INK)
	if extra > 0.0:
		_draw_trio(rect.position + Vector2(0, 86))
	if active:
		_draw_footer(rect, int(STEPS[phase][0]) if tip == "" else 0, tap)
	else:
		skip_rect = Rect2()
	_draw_hand()


## Longe do que está aceso; sem buraco, acima da bancadinha.
func _balloon_y(hole: Rect2, tall: float, h: float) -> float:
	if hole.has_area():
		if hole.get_center().y > h * 0.5:
			return maxf(70.0, hole.position.y - tall - 16.0)
		return minf(h - tall - 30.0, hole.end.y + 20.0)
	if phase == "nature":
		return 70.0
	if phase in ["trio", "drag", "hops", "wait"]:
		return h - tall - 30.0
	if phase in ["pull", "reel", "haul", "heat"] or tip != "":
		return 70.0
	return h - tall - 126.0


func _draw_paper(rect: Rect2) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = CREAM
	box.border_color = SOFT
	box.set_border_width_all(3)
	box.set_corner_radius_all(22)
	box.shadow_color = Color(0.05, 0.03, 0.0, 0.4)
	box.shadow_size = 5
	_view.draw_style_box(box, rect)


func _wrap(text: String, size_px: int, width: float) -> Array[String]:
	var lines: Array[String] = []
	var line := ""
	for word: String in text.split(" "):
		var next := word if line == "" else line + " " + word
		if line != "" and _font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
			lines.append(line)
			line = word
		else:
			line = next
	lines.append(line)
	return lines


func _draw_footer(rect: Rect2, part: int, tap: bool) -> void:
	var y := rect.end.y - 18.0
	for i in PARTS:
		var at := Vector2(rect.position.x + 20.0 + i * 13.0, y)
		_view.draw_circle(at, 4.6 if i == part - 1 else 3.6, Color("f59a23") if i < part else Color("e3cfa3"), true, -1.0, true)
	skip_rect = Rect2(rect.end.x - 80.0, rect.end.y - 38.0, 72.0, 44.0)
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color("f1dfb5")
	pill.set_corner_radius_all(12)
	_view.draw_style_box(pill, Rect2(rect.end.x - 72.0, rect.end.y - 30.0, 62.0, 24.0))
	_view.draw_string(_font, Vector2(rect.end.x - 62.0, rect.end.y - 13.0), "Pular", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, SOFT)
	if tap:
		var x := rect.end.x - 92.0
		var bob := 0.0 if Motion.reduced else 3.0 * sin(_time * 7.0)
		_view.draw_string(_font, Vector2(x - 92.0, y + 5.0), "Toque", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("2c8a3a"))
		_view.draw_colored_polygon(PackedVector2Array([Vector2(x - 44.0 + bob, y - 7), Vector2(x - 32.0 + bob, y), Vector2(x - 44.0 + bob, y + 7)]), Color("2c8a3a"))


## Três peixinhos, cada um com a sua mania.
func _draw_trio(at: Vector2) -> void:
	for i in TRIO.size():
		var center := at + Vector2(64.0 + i * 106.0, 14.0)
		var texture := LakeArt.tex(LakeArt.fish_piece(str(TRIO[i][0])))
		var box := texture.get_size() * (66.0 / texture.get_width())
		var bob := 0.0 if Motion.reduced else 2.0 * sin(_time * 4.0 + i * 2.0)
		_view.draw_texture_rect(texture, Rect2(center - box * 0.5 + Vector2(0, bob), box), false)
		var text := str(TRIO[i][1])
		var size_px := 14
		while size_px > 12 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > 102.0:
			size_px -= 1
		var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		_view.draw_string(_font, Vector2(center.x - width * 0.5, at.y + 45.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, SOFT)


## Primeiro encontro: o nome, a fala e a dica da briga.
func _draw_banner(h: float) -> void:
	var pop := 1.0 if Motion.reduced else clampf(_since / 0.2, 0.0, 1.0)
	_view.draw_rect(Rect2(0, 0, 360, h), Color(DIM, 0.4 * pop))
	var tip_lines := _wrap(str(_banner.tip), 16, 300.0)
	var extra := str(_banner.get("extra", ""))
	var tall := 172.0 + tip_lines.size() * 20.0 + (30.0 if extra != "" else 0.0)
	var rect := Rect2(14, h * 0.5 - 60.0, 332, tall)
	_balloon.position = rect.position
	_balloon.size = rect.size
	_draw_paper(rect)
	var texture := LakeArt.tex(LakeArt.fish_piece(str(_banner.id)))
	var box := texture.get_size() * (110.0 / texture.get_width())
	_view.draw_texture_rect(texture, Rect2(Vector2(180.0 - box.x * 0.5, rect.position.y + 48.0 - box.y * 0.5), box), false)
	_center_text(str(_banner.title), rect.position.y + 108.0, 23, INK, 310.0)
	_center_text("\"%s\"" % str(_banner.says), rect.position.y + 134.0, 17, Color("a9500a"), 310.0)
	_view.draw_line(Vector2(rect.position.x + 30, rect.position.y + 146), Vector2(rect.end.x - 30, rect.position.y + 146), Color("e3cfa3"), 2.0)
	for i in tip_lines.size():
		_center_text(tip_lines[i], rect.position.y + 168.0 + i * 20.0, 16, INK, 320.0)
	if extra != "":
		_center_text(extra, rect.end.y - 14.0, 17, Color("2c8a3a"), 310.0)


func _center_text(text: String, baseline: float, size_px: int, color: Color, room: float) -> void:
	while size_px > 12 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > room:
		size_px -= 1
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	_view.draw_string(_font, Vector2(180.0 - width * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


## Peixe já conhecido: só o nome e o apelido, pequenos, sob o placar.
func _draw_small() -> void:
	var width := minf(340.0, _font.get_string_size(_small, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 32.0)
	var rect := Rect2(180.0 - width * 0.5, 66, width, 32)
	_balloon.position = rect.position
	_balloon.size = rect.size
	_draw_paper(rect)
	_center_text(_small, rect.position.y + 22.0, 17, INK, 320.0)


## Quem já fez a aula: o controle mudou. Duas mãos mostram os dois gestos (arrastar e puxar para cima).
func _draw_changed(h: float) -> void:
	var rect := Rect2(14, h * 0.5 - 164.0, 332, 328)
	_view.draw_rect(Rect2(0, 0, 360, h), DIM)
	_balloon.position = rect.position
	_balloon.size = rect.size
	_draw_paper(rect)
	_center_text("Mudou!", rect.position.y + 34.0, 24, Color("a9500a"), 300.0)
	_center_text("Agora a isca segue o seu dedo", rect.position.y + 60.0, 17, INK, 312.0)
	var k := 0.3 if Motion.reduced else fposmod(_time / 1.6, 1.0)
	var bait := LakeArt.tex(str(game.run.plan.bait))
	var box := bait.get_size() * (30.0 / maxf(bait.get_width(), bait.get_height()))
	var hand := LakeArt.tex("hand")
	var unit := LakeArt.size("hand") * 0.66
	var finger := LakeArt.anchor("hand", "finger") * 0.66
	var fish := LakeArt.tex(LakeArt.fish_piece("fish_lambari"))
	var fish_size := fish.get_size() * (44.0 / fish.get_width())
	var arrow := LakeArt.tex("arrow_go")
	var words := ["Arraste a isca", "Puxe para cima"]
	for i in words.size():
		var frame := Rect2(rect.position.x + 14.0 + i * 156.0, rect.position.y + 74.0, 148.0, 154.0)
		_water(frame)
		var center := frame.get_center()
		_view.draw_texture_rect(fish, Rect2(Vector2(frame.position.x + 8.0, frame.end.y - fish_size.y - 10.0), fish_size), false)
		var move := Vector2(sin(k * TAU) * 24.0, cos(k * TAU) * 16.0)
		var at := center + Vector2(0.0, -8.0) + move
		if i == 0:
			# Setas nos dois eixos.
			for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				_tip_arrow(center + Vector2(0.0, -8.0) + side * Vector2(62.0, 62.0), side, 9.0)
		else:
			var rise := ease(minf(1.0, k * 1.5), 0.6)
			at = center + Vector2(-6.0, 24.0 - rise * 46.0)
			var big := arrow.get_size() * (44.0 / arrow.get_width())
			_view.draw_set_transform(Vector2(frame.end.x - 30.0, center.y + 14.0 - rise * 24.0), -PI * 0.5, Vector2.ONE)
			_view.draw_texture_rect(arrow, Rect2(-big * 0.5, big), false)
			_view.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var mark := frame.position + Vector2(26.0, 28.0)
			_view.draw_circle(mark, 17.0, INK, true, -1.0, true)
			_view.draw_circle(mark, 14.5, Color("ffd83d"), true, -1.0, true)
			_view.draw_string(_font, mark + Vector2(-5.0, 9.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("c4261c"))
		_view.draw_texture_rect(bait, Rect2(at + Vector2(-box.x * 0.5, -box.y), box), false)
		_view.draw_texture_rect(hand, Rect2(at - finger, unit), false)
		var wide := _font.get_string_size(words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_view.draw_string(_font, Vector2(center.x - wide * 0.5, frame.end.y + 22.0), words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	var ok := Rect2(rect.position.x + 101.0, rect.end.y - 58.0, 130.0, 44.0)
	var button := StyleBoxFlat.new()
	button.bg_color = Color("3faa46")
	button.border_color = Color("1f6a27")
	button.set_border_width_all(3)
	button.border_width_bottom = 6
	button.set_corner_radius_all(16)
	_view.draw_style_box(button, ok)
	var label_wide := _font.get_string_size("Entendi", HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	_view.draw_string(_font, Vector2(ok.get_center().x - label_wide * 0.5, ok.position.y + 27.0), "Entendi",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)


## Um quadrinho de água: degradê, bolhinhas e cantos redondos.
func _water(frame: Rect2) -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = Color("1f6f9e")
	back.border_color = Color("9a6430")
	back.set_border_width_all(3)
	back.set_corner_radius_all(16)
	_view.draw_style_box(back, frame)
	var inner := frame.grow(-8.0)
	_view.draw_polygon(PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]),
			PackedColorArray([Color("58c2e0"), Color("58c2e0"), Color("1f6f9e"), Color("1f6f9e")]))
	for bubble: Vector3 in [Vector3(20, 40, 3.5), Vector3(128, 92, 4.5), Vector3(116, 30, 2.5), Vector3(40, 96, 2.5)]:
		_view.draw_arc(frame.position + Vector2(bubble.x, bubble.y), bubble.z, 0.0, TAU, 14, Color(1, 1, 1, 0.55), 1.3, true)


func _tip_arrow(at: Vector2, dir: Vector2, size_u: float) -> void:
	var side := dir.orthogonal()
	var points := PackedVector2Array([at + dir * size_u, at + side * size_u, at - side * size_u])
	_view.draw_colored_polygon(points, Color("ffe27a"))
	_view.draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[0]]), INK, 2.0, true)


## A mãozinha faz o gesto em laço; some enquanto a pessoa está fazendo.
func _draw_hand() -> void:
	var run := game.run
	var which := phase if tip == "" else str(TIPS[tip][1])
	if which == "drag" and tip != "":
		which = "rub"
	if _since < 0.35 or (run.holding and which not in ["pull", "lean", "release", "heat", "rub", "hops"]):
		return
	var k := 0.5 if Motion.reduced else fposmod(_time / 1.5, 1.0)
	var h := _view.size.y
	var at := Vector2(180.0, h - 190.0)
	var press := 1.0
	match which:
		"aim":
			var target := game.stage.to_view(Vector2(run.aim_x, 0.0))
			at = Vector2(100.0 + 140.0 * minf(1.0, k * 1.5), target.y + 130.0)
			press = 1.0 if k < 0.72 else 0.35
		"haul", "reel":
			at.y += 8.0 if k < 0.8 else -20.0
		"drag":
			var lure := game.stage.to_view(run.lure)
			at = lure + Vector2(10.0, 34.0) + Vector2(sin(k * TAU) * 60.0, cos(k * TAU) * 26.0)
		"hops":
			at = game.stage.to_view(run.lure) + Vector2(16.0, 34.0) + LakeArt.hand_offset("hops", k)
		"release":
			at.y = h - 230.0 - 36.0 * minf(1.0, k * 1.6)
			press = 1.0 - k * 0.7
		"heat":
			at.y -= 36.0 * minf(1.0, k * 1.6)
			press = 1.0 - k * 0.7
		"bite":
			at = game.stage.to_view(run.lure) + Vector2(26.0, 80.0) + LakeArt.hand_offset("pull_up", k)
			press = 1.0
		"pull", "lean":
			var dir := _side(run) if _side(run) != 0 else (run.fight.warn_dir if run.fight.warn_dir != 0 else 1)
			var want := -float(dir)
			at = Vector2(180.0 - want * 50.0 + want * 120.0 * minf(1.0, k * 1.4), h - 100.0)
		"rub":
			at = Vector2(180.0 + 80.0 * sin(k * TAU), h - 110.0)
		"net":
			at = game.stage.to_view(Vector2(run.net.center, 0.0)) + Vector2(8.0, 14.0 + (12.0 if k < 0.5 else 0.0))
		_:
			return
	var texture := LakeArt.tex("hand")
	var unit := LakeArt.size("hand")
	var finger := LakeArt.anchor("hand", "finger")
	_view.draw_texture_rect(texture, Rect2(at - finger * 0.9, unit * 0.9), false, Color(1, 1, 1, press))
	if press > 0.9:
		_view.draw_arc(at, 16.0 + k * 8.0, 0.0, TAU, 28, Color(1, 1, 1, 1.0 - k), 3.0, true)
