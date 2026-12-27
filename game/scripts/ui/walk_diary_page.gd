class_name WalkDiaryPage
extends NotebookPage
## Uma folha dupla do Diário de passeios. À esquerda, a foto do lugar com o Tiro correndo; à direita, o que ele trouxe de lá.
## Achado a lápis = falta, colorido = já trouxe; o raro vai ganhando cor a cada passeio, até a garantia.
## `view` = {t: "walk"|"legend", id, reason, seal, fresh (achados que ganham cor agora), arriving}.

const PHOTO := Vector2(128, 136)
const SCENE := Rect2(8, 8, 112, 84)
const RIGHT := HALF + 10.0
const ROOM := HALF - 24.0         # largura útil da folha da direita
const SPEED := 30.0
const STRIDE := 25.0
const OFF := Color8(233, 214, 178)
const EDGE := Color8(185, 138, 85)

var _view_back: WalkStage.Backdrop
var _dog: TextureRect
var _ran := 0.0
var _waiting: Array[InkPic] = []  # achados novos, esperando a cor
var _rare: InkPic
var _rare_part := 1.0
var _anim: HomeAnim


func _build_other() -> void:
	if view.t == "legend":
		_build_legend()
	else:
		_build_walk()


## A folha nasce com estas partes a lápis (`arriving`) e a cor entra quando ela assenta.
func enter(anim: HomeAnim) -> void:
	if not _arriving():
		return
	_anim = anim
	for i in _waiting.size():
		var one := _waiting[i]
		anim.run("find_%d" % i, 620, func(p: float) -> void: one.part = p, HomeAnim.EASE_IN_OUT, 160 + i * 200, func() -> void:
			one.part = 1.0
			NotebookKit.squash(one, 1.24))
	if _rare != null:
		anim.run("rare", 700, func(p: float) -> void: _rare.part = _rare_part * p, HomeAnim.EASE_OUT, 160)


func drop() -> void:
	if _anim != null:
		for i in _waiting.size():
			_anim.stop("find_%d" % i)
		_anim.stop("rare")
	super()


func _arriving() -> bool:
	return bool(view.get("arriving", false)) and not Motion.reduced


## O que ainda falta para vir vai ganhando cor até onde a garantia já chegou.
func _grow_rare(pic: InkPic, part: float) -> void:
	_rare = pic
	_rare_part = part
	pic.part = 0.0 if _arriving() else part


func _process(delta: float) -> void:
	if _view_back == null or _dog == null or Motion.reduced:
		return
	var step := minf(delta, 0.05) * SPEED
	_ran += step
	_view_back.advance(step)
	_dog.texture = WalkStage.dog_frame(_ran, STRIDE)


# --- O que cada passeio tem ------------------------------------------------------------------

## Os achados do passeio, sem o lendário (que tem folha própria).
static func finds(id: String) -> Array[Dictionary]:
	return WalksUi._finds(id).filter(func(entry: Dictionary) -> bool: return entry.kind != "legend")


static func count(id: String) -> Vector2i:
	var list := finds(id)
	return Vector2i(list.filter(func(entry: Dictionary) -> bool: return entry.have).size(), list.size())


static func legend_open() -> bool:
	return not (Database.walks.get("legendary", {}) as Dictionary).is_empty() and GameState.progress.feature_unlocked("legendary_walks")


# --- A folha de um passeio -------------------------------------------------------------------

func _build_walk() -> void:
	var id := str(view.id)
	var data := GameState.walk_def(id)
	var open := str(view.reason) == ""
	var leash := WalkBox.has_leash(id)
	var walks := GameState.progress.stat("walk:" + id)
	var record := int((GameState.park.leash_record.get(id, {}) as Dictionary).get("score", 0))
	var tail := 74.0 if not open else (30.0 + (30.0 if leash else 0.0) + (24.0 if record > 0 else 0.0))
	var y := maxf(15.0, (tall - PHOTO.y - 12.0 - tail) / 2.0)
	_photo(id, str(data.get("name", "")), Vector2(11, y), open)
	y += PHOTO.y + 12.0
	if not open:
		_text(str(view.reason), Rect2(12, y, 130, 70), [17, 16, 15, 14, 13], NotebookKit.LIGHT, "DiaryReason", 3)
	else:
		_text("Ainda não foi" if walks == 0 else ("1 passeio" if walks == 1 else "%d passeios" % walks), Rect2(8, y, 138, 28), [21, 20, 19], NotebookKit.INK, "DiaryWalks")
		if leash:
			WalkBox.paws(sides[0], Vector2(77.0 - 39.0, y + 30.0), int(GameState.park.leash_best.get(id, 0)), 24.0, "DiaryPaws", 3.0)
		if record > 0:
			_text("Recorde %d" % record, Rect2(8, y + 57.0, 138, 22), [15, 14], NotebookKit.LIGHT, "DiaryRecord")
	_build_finds(id, open)


## Foto colada um pouco torta, com o lugar vivo dentro.
func _photo(id: String, title: String, at: Vector2, open: bool) -> void:
	var card := NotebookKit.group(sides[0], "Photo", Rect2(at, PHOTO))
	card.rotation = -0.045
	var paper := NotebookKit.paper(Color8(255, 252, 243), 5, Color8(214, 190, 150), 1)
	paper.shadow_color = Color8(80, 40, 10, 70)
	paper.shadow_size = 5
	paper.shadow_offset = Vector2(1, 3)
	NotebookKit.panel(card, Rect2(Vector2.ZERO, PHOTO), paper)
	var scene := ColorRect.new()
	scene.name = "Scene"
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.position = SCENE.position
	scene.size = SCENE.size
	_view_back = WalkStage.Backdrop.new(SCENE.size, 4.0)
	_view_back.show(id, "card")
	_view_back.paint.set_shader_parameter("pencil", 0.0 if open else 1.0)
	scene.material = _view_back.paint
	card.add_child(scene)
	if open:
		_dog = NotebookKit.pic(card, WalkStage.dog_frame(0.0, STRIDE), Rect2(SCENE.get_center().x - 27.0, SCENE.end.y - 47.0, 54, 44), "Dog")
	else:
		Padlock.put(card, SCENE.get_center(), 34.0).alive = true
	var one_line := (load(HomeUi.FONT) as Font).get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= PHOTO.x - 16.0
	var sizes: Array[int] = [15, 14, 13]
	if one_line:
		sizes = [18, 17, 16]
	NotebookKit.text(card, title, Rect2(8, SCENE.end.y + 2.0, PHOTO.x - 16.0, PHOTO.y - SCENE.end.y - 6.0), sizes, NotebookKit.INK, "WalkName", 1 if one_line else 2)
	var tape := NotebookKit.panel(card, Rect2(PHOTO.x / 2.0 - 24.0, -9, 48, 17), NotebookKit.paper(Color8(246, 196, 88, 215), 2), "Tape")
	tape.pivot_offset = tape.size / 2.0
	tape.rotation = 0.03
	if open and WalkBox.has_leash(id):
		var medal: Control = WalkBox.LevelUi.medal(GameState.leash_level(id), 40.0, "DiaryLevel")
		medal.position = Vector2(PHOTO.x - 32.0, SCENE.end.y - 41.0)
		card.add_child(medal)


func _build_finds(id: String, open: bool) -> void:
	var list := finds(id)
	var have := count(id)
	var title := "O que tem lá?"
	if open:
		title = "Achou tudo!" if have.x >= have.y else ("O que tem lá?" if have.x == 0 else "Achou %d de %d" % [have.x, have.y])
	_text(title, Rect2(RIGHT, 9, ROOM + 4.0, 28), [20, 19, 18, 17], NotebookKit.INK, "DiaryTitle")
	var simple: Array[Dictionary] = []
	var rare: Dictionary = {}
	for entry in list:
		if entry.kind == "rare":
			rare = entry
		else:
			simple.append(entry)
	const BOTTOM := 96.0
	var space := tall - 40.0 - BOTTOM
	var rows := ceili(simple.size() / 2.0)
	var cell := minf(62.0, space / maxf(1.0, rows))
	var top := 38.0 + (space - cell * rows) / 2.0
	for i in simple.size():
		var alone := i == simple.size() - 1 and simple.size() % 2 == 1
		var x := RIGHT + ROOM / 2.0 + (-cell / 2.0 if alone else (cell + 4.0) * (i % 2) - cell - 2.0)
		_find(simple[i], Rect2(x, top + floorf(i / 2.0) * cell, cell, cell), "Material_")
	if not rare.is_empty():
		_build_rare(id, rare, Rect2(RIGHT, tall - BOTTOM + 2.0, ROOM, BOTTOM - 14.0))


## Um achado; tocar diz o nome (ou que ainda falta).
func _find(entry: Dictionary, box: Rect2, prefix: String) -> InkPic:
	var button := _tap(prefix + str(entry.id), box, func() -> void:
		act.emit("say", {"node": prefix + str(entry.id), "text": str(entry.name) if bool(entry.have) else "Ele ainda não achou"}))
	var side := minf(box.size.x, box.size.y) - 12.0
	var pic := InkPic.new(button, entry.icon as Texture2D, Rect2((box.size - Vector2(side, side)) / 2.0, Vector2(side, side)), 1.0 if entry.have else 0.0, "Icon")
	if entry.have and str(entry.id) in (view.get("fresh", []) as Array):
		_waiting.append(pic)
		if _arriving():
			pic.part = 0.0
	return pic


## O raro: a cor sobe junto com a barra, um pedaço por passeio.
func _build_rare(id: String, entry: Dictionary, box: Rect2) -> void:
	var limit := maxi(1, int(GameState.walk_def(id).loot.rare.get("pity", 1)))
	var steps := clampi(int(GameState.walk_state.pity.get(id, 0)), 0, limit - 1)
	var line := "em até %d passeios" % (limit - steps) if limit - steps > 1 else "no próximo passeio!"
	_treasure(entry, box, "Raro", line if str(view.reason) == "" else "", steps, limit)


func _treasure(entry: Dictionary, box: Rect2, word: String, line: String, steps: int, limit: int) -> void:
	var have := bool(entry.have)
	NotebookKit.panel(_side(box.position.x), _at(box), NotebookKit.paper(Color8(255, 226, 140) if have else Color8(255, 244, 214), 16, Color8(214, 150, 48), 2), "RareCard")
	var side := box.size.y - (8.0 if have or line == "" else 20.0)
	var pic := _find(entry, Rect2(box.position + Vector2(2, 2), Vector2(side, side)), "Rare_")
	if not have:
		_grow_rare(pic, 0.85 * steps / limit)
	var x := box.position.x + side + 2.0
	var wide_text := box.end.x - x - 5.0
	NotebookKit.pic(_side(x), load("res://assets/sprites/ui/missions/star.png") as Texture2D, _at(Rect2(x, box.position.y + 8.0, 18, 18)), "RareStar")
	_text(word, Rect2(x + 20.0, box.position.y + 6.0, wide_text - 18.0, 22), [16, 15, 14, 13], NotebookKit.INK, "RareWord", 1, -1)
	if have:
		_text(str(entry.name), Rect2(x, box.position.y + 28.0, wide_text, 48), [15, 14, 13, 12], NotebookKit.INK, "RareName", 3, -1)
		return
	if line == "":
		return
	_text(line, Rect2(x, box.position.y + 27.0, wide_text, 36), [14, 13, 12], NotebookKit.INK, "Pity", 2, -1)
	_bar(Rect2(box.position.x + 9.0, box.end.y - 17.0, box.size.x - 18.0, 10), steps, limit, "PityBar")


func _bar(box: Rect2, have: int, limit: int, node_name: String) -> void:
	var bar := ShopV2.plain(_side(box.position.x), node_name, _at(box))
	bar.set_meta("have", have)
	bar.draw.connect(func() -> void:
		bar.draw_style_box(SeedBox._pill(OFF, 5, EDGE, 1), Rect2(Vector2.ZERO, box.size))
		if have > 0:
			bar.draw_style_box(SeedBox._pill(WalkBox.HONEY, 5, EDGE, 1), Rect2(0, 0, maxf(10.0, box.size.x * have / limit), box.size.y)))


# --- O lendário ------------------------------------------------------------------------------

## As duas peças do conjunto, uma em cada folha, e quanto falta.
func _build_legend() -> void:
	var data: Dictionary = Database.walks.legendary
	var pieces: Array = data.get("collections", [])
	var limit := maxi(1, int(data.get("pity", 1)))
	var steps := clampi(int(GameState.walk_state.pity.get("legendary", 0)), 0, limit - 1)
	var full := true
	var next := ""
	for piece: String in pieces:
		if not GameState.progress.collection.has(piece):
			full = false
			if next == "":
				next = piece
	_text("Lendário", Rect2(8, 14, 138, 32), [25, 23], NotebookKit.INK, "DiaryTitle")
	for i in mini(2, pieces.size()):
		var id := str(pieces[i])
		var entry := {"id": id, "name": Database.item_name(id), "icon": UiKit.ui_icon(str(Database.collections.get(id, {}).get("icon", ""))), "have": GameState.progress.collection.has(id)}
		var box := Rect2(17.0 + i * HALF, 54, 120, 120)
		NotebookKit.glow(sides[i], Rect2(4, 41, 146, 146), Color(1.0, 0.82, 0.32, 0.75 if entry.have else 0.3))
		var pic := _find(entry, box, "Legend_")
		if id == next and str(view.reason) == "":
			_grow_rare(pic, 0.85 * steps / limit)
		if entry.have:
			_text(str(entry.name), Rect2(8.0 + i * HALF, 176, 138, 40), [16, 15, 14, 13], NotebookKit.INK, "LegendName_" + id, 2)
	NotebookKit.pic(sides[1], load("res://assets/sprites/ui/missions/star.png") as Texture2D, Rect2(HALF / 2.0 - 17.0, 13, 34, 34), "RareStar")
	var y := tall - 46.0
	if full:
		_text("Conjunto completo!", Rect2(RIGHT, y, ROOM + 4.0, 24), [15, 14, 13], NotebookKit.INK, "Pity")
	elif str(view.reason) != "":
		var walks := int((data.requirements.get("stats", {}) as Dictionary).get("walk", 0))
		var done := mini(walks, GameState.progress.stat("walk"))
		if walks > 0 and done < walks:
			_text("%d de %d passeios" % [done, walks], Rect2(RIGHT, y - 8.0, ROOM + 4.0, 24), [15, 14, 13], NotebookKit.INK, "Pity")
			_bar(Rect2(RIGHT + 4.0, y + 19.0, ROOM - 8.0, 11), done, walks, "PityBar")
		else:
			_text(str(view.reason), Rect2(RIGHT, y - 8.0, ROOM + 4.0, 42), [15, 14, 13], NotebookKit.INK, "Pity", 2)
	else:
		_text("em até %d passeios" % (limit - steps) if limit - steps > 1 else "no próximo passeio!", Rect2(RIGHT, y - 8.0, ROOM + 4.0, 24), [15, 14, 13], NotebookKit.INK, "Pity")
		_bar(Rect2(RIGHT + 4.0, y + 19.0, ROOM - 8.0, 11), steps, limit, "PityBar")
