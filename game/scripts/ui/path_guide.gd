class_name PathGuide
extends Control
## A Laís explica o caminho do quintal por dentro dele, na hora em que cada coisa importa, uma conversa por visita:
## "first" (o que é o caminho e a primeira fase), "retry" (voltou sem estrela), "stars" (a primeira estrela abre a próxima;
## jogar de novo; o portão), "gate" (o portão já abre) e "garden" (o que tem depois), "grow" (estrelas fazem o Tiro crescer),
## "skip" (já dá para pular um dia de comida) e "progress" (a aba Progresso). O desafio de cada fase NÃO é contado aqui: é
## o aviso da própria fase (`YardGoal.Intro`), e o gesto é a aula da Bolinha e da Chuva.
## Falas em week_story.json → path_lesson. Cada uma é contada uma vez (`progress.seen["path:<conversa>"]`); quem sai no meio
## vê de novo. Quem já tinha estrelas não ouve o começo. Só mostra: nenhuma regra mora aqui.

const SEEN := "path:"
const HUD_KEY := "path_guide"

static var enabled := true        # testes que só querem jogar desligam

var lesson := ""
var talk: PageTalk
var _path: YardPath
var _went := {}                   # de onde a pessoa voltou (`YardPath._went`)
var _asked := true                # olhar de novo se há o que contar
var _told := false                # uma conversa por visita
var _age := 0.0
var _card: Control


func setup(path: YardPath, went: Dictionary) -> void:
	name = "PathGuide"
	_path = path
	_went = went
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 8
	z_as_relative = false
	talk = PageTalk.new()
	add_child(talk)
	talk.finished.connect(_finished)


func talking() -> bool:
	return lesson != ""


## Algo mudou (abriu o portão, trocou de aba): veja se há o que contar.
func ask() -> void:
	_asked = true


## Saiu no meio: conta de novo na próxima.
func stop() -> void:
	if lesson == "":
		return
	lesson = ""
	talk.stop()
	_drop_card()
	_hide_hud(false)
	_path._head.visible = true


static func seen(which: String) -> bool:
	return GameState.progress.seen.has(SEEN + which)


## A conversa de agora ("" = nenhuma).
func due() -> String:
	var path: Dictionary = _path._path
	var stars := int(path.stars)
	if _path._progress.visible:
		return "progress" if stars > 0 and not seen("progress") else ""
	if stars == 0:
		if not seen("first"):
			return "first"
		return "retry" if not _went.is_empty() and not seen("retry") else ""
	var gates := GameState.yard_gates_open()
	if gates == 0 and not seen("gate") and bool(path.gates[0].ready):
		return "gate"
	if gates == 1 and seen("gate") and not seen("garden") and lesson == "":
		return "garden"
	if _told:
		return ""
	if gates == 0 and not seen("stars") and not _went.is_empty() and _path._here() < 5:
		return "stars"
	if not seen("grow") and not _star_wish().is_empty():
		return "grow"
	if not seen("skip") and not GameState.progress.seen.has(LessonGuide.SKIP_SEEN) and GameState.star_paw_error() == "" and _avatar() != null:
		return "skip"
	return ""


func _process(delta: float) -> void:
	_age += delta
	if not enabled or not _asked or lesson != "" or _age < 0.95:
		return
	if _path.closing or _path._picked or _path._busy or _path._dog_walks or _path._balloon != null or _path._drag != Vector2.INF:
		return
	_asked = false
	var which := due()
	if which != "":
		_begin(which)


func _begin(which: String) -> void:
	lesson = which
	_told = true
	_path._speed = 0.0
	# A fala toma o lugar do cabeçalho da caixa. Na do atalho o rostinho do alto fica à vista: é nele que se toca.
	_hide_hud(which != "skip")
	_path._head.visible = false
	var box := _path._rest_y
	talk.top = box - 30.0
	talk.hint_spot = Vector2((_path.size.x - 186.0) / 2.0, box + _path._high - 62.0)
	talk.place(Vector2(_path.size.x, box + _path._high))
	talk.start(str(Database.week_story.path_lesson.npc), _beats())


func _finished() -> void:
	var done := lesson
	lesson = ""
	_drop_card()
	_hide_hud(false)
	_path._head.visible = true
	GameState.mark_seen([SEEN + done] as Array[String])


func _exit_tree() -> void:
	_hide_hud(false)


func _hide_hud(on: bool) -> void:
	if _path != null and is_instance_valid(_path._main) and _path._main.has_method("set_hud_hidden"):
		_path._main.call("set_hud_hidden", HUD_KEY, on)


# --- Falas ------------------------------------------------------------------------------

func _say(key: String) -> String:
	var need := int(_path._path.gates[0].need)
	var text := str(Database.week_story.path_lesson[lesson][key])
	text = text.replace("{need}", str(need)).replace("{here}", str(_path._here() + 1)).replace("{price}", str(GameState.star_paw_price()))
	if text.contains("{stars}"):
		var wish := _star_wish()
		text = text.replace("{stars}", str(int(wish.get("need", 0)))).replace("{have}", str(int(wish.get("have", 0))))
	return text


func _beats() -> Array:
	match lesson:
		"first":
			return [
				{"text": _say("way"), "enter": _show_way, "hold": 1.5},
				{"text": _say("stages"), "enter": _show_stages, "hold": 1.5},
				{"text": _say("start"), "target": _stage_rect.bind(0), "hit": _tap_stage.bind(0), "hold": 0.3},
				{"text": _say("play"), "enter": _show_needs, "target": _play_rect, "hit": _tap_play, "hold": 1.4}]
		"retry":
			return [{"text": _say("again"), "target": _stage_rect.bind(0), "hit": _tap_stage.bind(0), "hold": 0.4}]
		"stars":
			var last := int(_went.index)
			var list := [{"text": _say("next"), "enter": _hop_stage.bind(_path._here()), "hold": 0.9}]
			if int(_path._path.stages[last].stars) < 3:
				list.append({"text": _say("more"), "enter": _show_empty.bind(last), "hold": 1.0})
			list.append({"text": _say("gate"), "enter": _show_gate.bind(0), "hold": 1.2})
			list.append({"text": _say("go"), "enter": _go_to.bind(_path._here()), "target": _stage_rect.bind(_path._here()), "hit": _tap_stage.bind(_path._here()), "hold": 0.9})
			return list
		"gate":
			return [{"text": _say("open"), "enter": _show_gate.bind(0), "target": _gate_rect.bind(0), "hit": _tap_gate.bind(0), "hold": 0.8}]
		"garden":
			return [
				{"text": _say("new"), "enter": _show_garden, "hold": 1.5},
				{"text": _say("more"), "enter": _show_gate.bind(1), "hold": 1.2}]
		"grow":
			var rows := [
				{"text": _say("help"), "enter": _show_grow, "hold": 1.6},
				{"text": _say("count"), "enter": _hop_grow, "hold": 1.0}]
			if GameState.lake_star_total() > 0:
				rows.append({"text": _say("lake"), "hold": 0.8})
			return rows
		"skip":
			return [
				{"text": _say("can"), "enter": _hop_face, "hold": 1.0},
				{"text": _say("where"), "target": _avatar_rect, "hit": _tap_avatar, "hold": 0.4}]
		"progress":
			return [{"text": _say("here"), "hold": 0.9}, {"text": _say("dark"), "hold": 0.9}]
	return []


# --- O que a tela mostra com cada fala ------------------------------------------------------

## A câmera sai da fase 1, sobe até o portão e mostra para onde o caminho vai.
func _show_way() -> void:
	_path._scroll_to(_path._gate_spots[0].y, false, 1.2)
	_hop(_path._dog, 0.0)


func _show_stages() -> void:
	_path._scroll_to(_path._stand(0).y, false, 1.0)
	for i in 5:
		_hop(_path._stages[i], 0.25 + (4 - i) * 0.16)


## Os três cortes do balão entram um por um.
func _show_needs() -> void:
	if Motion.reduced or not is_instance_valid(_path._balloon):
		return
	for i in 3:
		var pill := _path._balloon.get_node_or_null("Need_%d" % (i + 1)) as Control
		if pill == null:
			continue
		pill.pivot_offset = pill.size / 2.0
		pill.scale = Vector2.ZERO
		var tween := pill.create_tween()
		tween.tween_interval(0.35 + i * 0.3)
		tween.tween_callback(Haptics.tap)
		tween.tween_property(pill, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hop_stage(index: int) -> void:
	_hop(_path._stages[index], 0.05)


## As estrelas que ficaram apagadas na fase `index` chamam.
func _show_empty(index: int) -> void:
	_path._scroll_to(_path._spots[index].y, false, 0.7)
	for star in range(int(_path._path.stages[index].stars), 3):
		_hop(_path._stages[index].get_node("Star_%d" % star) as Control, 0.5 + star * 0.14, 1.7)


func _show_gate(index: int) -> void:
	_path._scroll_to(_path._gate_spots[index].y, false, 0.95)
	_hop(_path._gates[index].get_node("Need") as Control, 0.9, 1.25)
	_hop(_path._gates[index].get_node("Chest") as Control, 1.1, 1.3)


func _go_to(index: int) -> void:
	_path._scroll_to(_path._stand(index).y, false, 0.8)


func _show_garden() -> void:
	_path._scroll_to(_path._spots[7].y, false, 1.4)
	for i in range(5, 10):
		_hop(_path._stages[i], 0.5 + (i - 5) * 0.16)


func _hop_face() -> void:
	_hop(_avatar(), 0.4, 1.2)


## Cartão do crescer: o Tiro de hoje, o próximo ganhando cor e as estrelas que voam para a conta.
func _show_grow() -> void:
	var wish := _star_wish()
	var info := GameState.growth_info()
	var wide := 262.0
	var at := Vector2((_path.size.x - wide) / 2.0, _path._rest_y + minf(150.0, _path._high * 0.24))
	_card = _path._plain("GrowCard", Rect2(at, Vector2(wide, 212)), self)
	_card.pivot_offset = _card.size / 2.0
	move_child(_card, 0)
	var sheet := YardPath._paper(_card, Rect2(Vector2.ZERO, _card.size), 26, 4, "Paper")
	var style := sheet.get_theme_stylebox("panel") as StyleBoxFlat
	style.shadow_color = Color(0.2, 0.08, 0.0, 0.35)
	style.shadow_size = 9
	style.shadow_offset = Vector2(0, 5)
	var now := GrowthPage.body_of(str(info.phase))
	var next := GrowthPage.body_of(str(info.next.id))
	var small := SeedBox.pic(_card, load(GrowthPage.DIR + "dog_%s.png" % now) as Texture2D, Rect2(24, 52, 84, 88), "NowDog")
	small.pivot_offset = Vector2(42, 86)
	var big := SeedBox.pic(_card, load(GrowthPage.DIR + "dog_%s.png" % next) as Texture2D, Rect2(130, 18, 112, 122), "NextDog")
	big.pivot_offset = Vector2(56, 120)
	var paint := ShaderMaterial.new()
	paint.shader = GrowthPage.SKETCH
	paint.set_shader_parameter("pencil", load(GrowthPage.DIR + "dog_%s_pencil.png" % next))
	paint.set_shader_parameter("level", 0.0)
	big.material = paint
	var have := mini(int(wish.have), int(wish.need))
	var part := float(have) / maxf(1.0, float(wish.need))
	var star := SeedBox.pic(_card, YardPath._art("star"), Rect2(18, 152, 42, 40), "Star")
	star.pivot_offset = Vector2(21, 20)
	var trough := Panel.new()
	trough.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trough.add_theme_stylebox_override("panel", SeedBox._pill(Color("b98550"), 9, Color("8a4a1e"), 2))
	trough.position = Vector2(66, 163)
	trough.size = Vector2(106, 18)
	_card.add_child(trough)
	var fill := Panel.new()
	fill.name = "Fill"
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_theme_stylebox_override("panel", SeedBox._pill(Color("ffc531"), 9, Color("8a4a1e"), 2))
	trough.add_child(fill)
	var count := HomeUi.text(_card, "0/%d" % int(wish.need), Rect2(176, 156, 74, 32), 20, YardPath.INK, YardPath.INK, 0, "Count")
	var show_part := func(p: float) -> void:
		fill.visible = p > 0.0
		fill.size = Vector2(maxf(18.0, 106.0 * part * p), 18)
		paint.set_shader_parameter("level", part * p)
		count.text = "%d/%d" % [roundi(have * p), int(wish.need)]
	show_part.call(1.0 if Motion.reduced else 0.0)
	if Motion.reduced:
		return
	_card.scale = Vector2.ONE * 0.3
	_card.create_tween().tween_property(_card, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# As estrelas saem da conta do caminho e caem na do crescer.
	var source := _path._head.get_node("Star") as Control
	var from := source.global_position - global_position
	var to := at + star.position
	var many := clampi(have, 1, 6)
	for i in many:
		var fly := SeedBox.pic(self, YardPath._art("star"), Rect2(from, Vector2(30, 29)), "Fly_%d" % i)
		fly.hide()
		var bend := Vector2(lerpf(from.x, to.x, 0.5) + 46.0 - i * 18.0, minf(from.y, to.y) + 30.0)
		var tween := fly.create_tween()
		tween.tween_interval(0.35 + i * 0.1)
		tween.tween_callback(fly.show)
		tween.tween_method(func(p: float) -> void:
			fly.position = from.lerp(bend, p).lerp(bend.lerp(to, p), p), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(func() -> void:
			Haptics.tap()
			_hop(star, 0.0, 1.3))
		tween.tween_callback(fly.queue_free)
	var rise := _card.create_tween()
	rise.tween_interval(0.9)
	rise.tween_method(show_part, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _hop_grow() -> void:
	if is_instance_valid(_card):
		_hop(_card.get_node("NextDog") as Control, 0.0, 1.1)
		_hop(_card.get_node("Count") as Control, 0.15, 1.3)


func _drop_card() -> void:
	if not is_instance_valid(_card):
		return
	var card := _card
	_card = null
	if Motion.reduced or not is_inside_tree():
		card.queue_free()
		return
	var away := card.create_tween()
	away.tween_property(card, "scale", Vector2.ONE * 0.2, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	away.tween_callback(card.queue_free)


## Cresce e volta, com um amassadinho: "é disto que estou falando".
func _hop(what: Control, late: float, big: float = 1.18) -> void:
	if Motion.reduced or what == null:
		return
	if what.pivot_offset == Vector2.ZERO:
		what.pivot_offset = what.size / 2.0
	var tween := what.create_tween()
	tween.tween_interval(maxf(0.01, late))
	tween.tween_property(what, "scale", Vector2(big, big), 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(what, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# --- Onde se toca -------------------------------------------------------------------------

func _stage_rect(index: int) -> Rect2:
	var rect := _path._stages[index].get_global_rect()
	return Rect2(rect.position + Vector2(8, 0), Vector2(72, 68))


func _tap_stage(point: Vector2, index: int) -> bool:
	if not _path._stages[index].get_global_rect().grow(8.0).has_point(point + global_position):
		return false
	_path._moved = false
	_path._tap_stage(index)
	return true


func _play_rect() -> Rect2:
	if not is_instance_valid(_path._balloon) or not _path._balloon.has_node("StagePlay"):
		return Rect2()
	return (_path._balloon.get_node("StagePlay") as Control).get_global_rect()


func _tap_play(point: Vector2) -> bool:
	if not _play_rect().grow(8.0).has_point(point + global_position):
		return false
	_path.play_stage.call_deferred(0)   # depois que a conversa fecha
	return true


func _gate_rect(index: int) -> Rect2:
	return _path._gates[index].get_global_rect()


func _tap_gate(point: Vector2, index: int) -> bool:
	if not _gate_rect(index).grow(10.0).has_point(point + global_position):
		return false
	_path._moved = false
	_path._tap_gate.call_deferred(index)
	return true


func _avatar() -> Control:
	return _path._main.find_child("HudAvatar", true, false) as Control if is_instance_valid(_path._main) else null


func _avatar_rect() -> Rect2:
	var face := _avatar()
	return face.get_global_rect() if face != null else Rect2()


## Ir ver é opcional: um toque em outro lugar só termina a conversa.
func _tap_avatar(point: Vector2) -> bool:
	if _avatar_rect().grow(8.0).has_point(point + global_position):
		_open_growth.call_deferred()
	return true


func _open_growth() -> void:
	_path.close(true)
	GrowthUi.open()


## O pedido de estrelas do crescer, se ele está valendo agora e ainda falta.
func _star_wish() -> Dictionary:
	for req: Dictionary in GameState.growth_info().requirements:
		if str(req.get("counter", "")) == "play_stars" and not bool(req.done):
			return req
	return {}
