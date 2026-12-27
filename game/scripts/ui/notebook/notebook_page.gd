class_name NotebookPage
extends Node
## Uma folha dupla do Caderno do Tiro, montada em duas metades (`sides`) para poder virar: o livro põe cada uma no lugar.
## `view` = {t: "place"|"item"|"wear"|"trick"|"day"|"demo", id, m (qual origem), g (qual uso)}. As contas estão nas medidas da
## folha inteira (308 de largura); `_side(x)` escolhe a metade. Quem age é a tela: a folha só avisa por `act`.

signal act(kind: String, value: Variant)

const WIDE := 308.0
const HALF := 154.0
const BIG := 92.0  # o desenho grande nunca passa disto: maior, encosta no Tiro e no nome e perde a nitidez no celular
const ROW_X := 7.0  # as faixas da folha da direita: a mesma sobra dos dois lados
const ROW := 140.0
const IN := 10.0  # do papelzinho até o que está escrito nele

var view: Dictionary = {}
var tall := 180.0
var sides: Array[Control] = []
var figure: InkPic  # o desenho grande da esquerda (item, roupa)
var spot := Vector2(77, 74)  # meio do desenho grande, na folha
var wide := 100.0  # tamanho dele
var stage: NotebookDemo
var dog: NotebookTrick
var _scenes: Array[InkPic] = []
var _tag: Label
var _pill: Panel


func _init(what: Dictionary = {}, height: float = 180.0) -> void:
	view = what
	tall = height
	for i in 2:
		var side := Control.new()
		side.name = ["LeftPage", "RightPage"][i]
		side.size = Vector2(HALF, tall)
		side.clip_contents = true
		side.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		NotebookKit.fill(side, NotebookKit.art(["page_left.webp", "page_right.webp"][i]), Rect2(0, 0, HALF, tall), "Sheet")
		sides.append(side)
	if view.is_empty():
		return
	match str(view.t):
		"place": _build_place()
		"item": _build_item()
		"wear": _build_item()
		"trick": _build_trick()
		"medal": _build_medal()
		"day": _build_day()
		"demo": _build_demo()
		_: _build_other()
	for i in 2:
		var shade := NotebookKit.fill(sides[i], NotebookKit.fade("spine", [Color(0.51, 0.306, 0.133, 0.0), Color(0.51, 0.306, 0.133, 0.3)], [0.0, 1.0], Vector2(0, 0.5), Vector2(1, 0.5)),
			Rect2(HALF - 18.0, 0, 18, tall) if i == 0 else Rect2(0, 0, 18, tall), "Spine")
		shade.flip_h = i == 1


## Folha de outro livro: quem estende a classe monta aqui.
func _build_other() -> void:
	pass


func drop() -> void:
	for side: Control in sides:
		if is_instance_valid(side):
			side.queue_free()
	queue_free()


static func same(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and a.t == b.t and str(a.id) == str(b.id) and int(a.get("m", 0)) == int(b.get("m", 0)) and int(a.get("g", 0)) == int(b.get("g", 0))


func _side(x: float) -> Control:
	return sides[0] if x < HALF else sides[1]


func _at(box: Rect2) -> Rect2:
	return box if box.position.x < HALF else Rect2(box.position - Vector2(HALF, 0), box.size)


func _text(value: String, box: Rect2, sizes: Array[int], color: Color = NotebookKit.INK, node_name: String = "Text", lines: int = 1, align: int = 0, edge: int = 0) -> Label:
	return NotebookKit.text(_side(box.position.x), value, _at(box), sizes, color, node_name, lines, align, Color8(253, 246, 228), edge)


func _pic(texture: Texture2D, box: Rect2, node_name: String = "Picture") -> InkPic:
	return NotebookKit.pic(_side(box.position.x), texture, _at(box), node_name)


func _tap(node_name: String, box: Rect2, action: Callable) -> Button:
	return NotebookKit.tap(_side(box.position.x), node_name, _at(box), action)


## O botão laranja de ir até lá; lugar que ainda não abriu mostra o cadeado e o Tiro explica.
func _go(value: String, box: Rect2, target: Dictionary, closed: String = "") -> void:
	if closed == "":
		NotebookKit.go(_side(box.position.x), value, _at(box), func() -> void: act.emit("go", target))
		return
	var button := _tap("NotebookClosed", box, Callable())
	NotebookKit.panel(button, Rect2(Vector2.ZERO, box.size), NotebookKit.paper(Color8(241, 224, 190), int(box.size.y / 2.0), Color8(178, 128, 76), 2), "Plate")
	var lock := Padlock.put(button, Vector2(21, box.size.y / 2.0), 25.0, "Lock")
	NotebookKit.text(button, "Mais tarde", Rect2(36, -1, box.size.x - 46, box.size.y), [15, 14, 13], NotebookKit.LIGHT, "Caption")
	NotebookKit.on(button, func() -> void:
		lock.rattle()
		act.emit("say", closed))


# --- Lugar: a cena que ganha cor ---------------------------------------------------------------

func _build_place() -> void:
	var data := NotebookModel.place(view.id)
	_scene(str(view.id), NotebookPage.share(view.id), 1.0)
	var have := NotebookModel.count(view.id)
	var name := str(data.name)
	_tag = _text(name, Rect2(12, tall - 61, 138, 30), [25, 23, 21], NotebookKit.INK, "PlaceName", 1, -1, 7)
	_count_pill(have)
	if str(view.id) == "lagoa" and GameState.progress.feature_unlocked("fish_book"):
		_almanac_button()
	var prize := NotebookModel.prize(view.id)
	if prize != "":
		var button := NotebookKit.go(sides[1], "Pegar prêmio", _at(Rect2(156, tall - 45, 142, 40)), func() -> void: act.emit("claim", prize))
		button.name = "ClaimFind_" + prize
		return
	var closed := NotebookModel.closed(data.go.to)
	var wide_go := minf(138.0, 38.0 + NotebookKit.wide(str(data.go.text), 16) + 10.0) if closed == "" else 130.0
	_go(str(data.go.text), Rect2(298 - wide_go, tall - 43, wide_go, 38), data.go.to, closed)


## Na Lagoa, o livro dos peixes (tamanhos, recordes e segredos) é outra tela: abre por cima daqui.
func _almanac_button() -> void:
	var holder := NotebookKit.group(sides[1], "Almanac", Rect2(HALF - 56, 6, 50, 50))
	NotebookKit.panel(holder, Rect2(0, 0, 50, 50), NotebookKit.paper(Color8(255, 246, 224), 25, Color8(138, 74, 32), 3), "AlmanacDisc")
	NotebookKit.pic(holder, NotebookModel.icon("mission:almanac"), Rect2(7, 7, 36, 36), "AlmanacIcon")
	if FishAlmanac.any_new():
		Marks.pin_novelty(holder, Vector2(45, 6), 22.0)
	NotebookKit.tap(holder, "AlmanacBook", Rect2(0, 0, 50, 50), func() -> void:
		NotebookKit.squash(holder)
		act.emit("almanac", ""))


## O maior que ele já pescou; tocar abre a página deste peixe no livro dos peixes.
func _record_row(y: float, a: float, id: String) -> void:
	var box := _row(y, a, "Record")
	NotebookKit.pic(box, NotebookModel.icon("mission:almanac"), Rect2(IN, (a - 28.0) / 2.0, 28, 28), "RecordIcon")
	NotebookKit.text(box, "Maior: " + CodexSections.fish_cm(float(GameState.fishing.record(id).get("best_cm", 0.0))), Rect2(44, 0, ROW - 44.0 - IN, a), [14, 13, 12], NotebookKit.INK, "RecordText", 1, -1)
	NotebookKit.tap(box, "FishRecord", Rect2(0, 0, ROW, a), func() -> void: act.emit("almanac", id))


func _count_pill(have: Vector2i) -> void:
	if is_instance_valid(_pill):
		_pill.queue_free()
	var full := have.x >= have.y
	var words := "%d de %d" % [have.x, have.y]
	var w := NotebookKit.wide(words, 14) + 22.0
	_pill = NotebookKit.panel(sides[0], Rect2(11, tall - 31, w, 23), NotebookKit.paper(Color8(255, 210, 89) if full else Color8(111, 174, 53), 12, Color8(255, 250, 232), 2), "PlaceCount")
	NotebookKit.text(_pill, words, Rect2(0, -1, w, 23), [14], NotebookKit.INK if full else Color8(255, 251, 233), "CountText", 1, 0, Color8(60, 96, 20), 0 if full else 3)


## Quanto da cena já tem cor: a lápis enquanto não conhece nada, inteira quando conhece tudo.
static func share(place_id: String) -> float:
	var have := NotebookModel.count(place_id)
	if have.x <= 0:
		return 0.0
	return 1.0 if have.x >= have.y else 0.14 + 0.8 * have.x / have.y


func _scene(place_id: String, part: float, strength: float) -> void:
	var box := Vector2(304, tall - 2.0)
	var art := NotebookModel.scene(place_id)
	var w := maxf(box.x, box.y * art.get_width() / art.get_height())
	var h := w * art.get_height() / art.get_width()
	var off := Vector2((w - box.x) / 2.0, (h - box.y) * 0.55)
	for i in 2:
		var node := InkPic.new(sides[i], art, Rect2(2.0 - off.x - i * HALF, 1.0 - off.y, w, h), part, "Scene")
		node.stretch_mode = TextureRect.STRETCH_SCALE
		node.crop(Rect2(off.x / w, off.y / h, box.x / w, box.y / h), Vector2(0.045, 0.075))
		node.modulate.a = strength
		_scenes.append(node)


func paint_scene(part: float) -> void:
	for node: InkPic in _scenes:
		node.part = part


## Entrou uma coisa nova: a cor avança e o número sobe, sem remontar a folha.
func refresh_place(anim: HomeAnim) -> void:
	if view.get("t") != "place" or _scenes.is_empty():
		return
	var from := _scenes[0].part
	var to := NotebookPage.share(view.id)
	anim.run("scene_ink", 700, func(p: float) -> void: paint_scene(lerpf(from, to, p)))
	_count_pill(NotebookModel.count(view.id))
	NotebookKit.squash(_pill, 1.2)


## A folha acabou de ficar à vista: a cor da cena cresce do lápis.
func enter(anim: HomeAnim) -> void:
	match str(view.get("t", "")):
		"place":
			var part := NotebookPage.share(view.id)
			if part > 0.0 and not Motion.reduced:
				paint_scene(0.0)
				anim.run("scene_ink", 780, func(p: float) -> void: paint_scene(part * p), HomeAnim.EASE_OUT, 60)
		"trick":
			if dog != null: dog.enter()
		"demo":
			if stage != null: stage.play()


# --- Uma coisa: o desenho grande e de onde ela vem -----------------------------------------------

func _build_item() -> void:
	var id := str(view.id)
	var known := NotebookModel.known(id)
	var bare := NotebookModel.bare(id)
	var name := NotebookModel.title(id)
	var long := NotebookKit.wide(name, 19) > HALF - 24.0
	var kind := id[0]
	var have := GameState.inventory.count(id) if kind not in ["#", "&", "!", "@"] else 0
	if kind == "&": have = int(GameState.animals.get(bare, 0))
	var words := "tem %d" % have if have > 0 else ""
	if kind == "#" and known: words = "é do Tiro"
	# desenho, nome e quantidade formam um grupo só, no meio da folha
	var letters: Array[int] = [19, 18]
	if long:
		letters = [16, 15, 14]
	var title := _text(name, Rect2(12, 0, HALF - 24.0, 24), letters, NotebookKit.INK, "ItemName", 2 if long else 1)
	var name_tall := 40.0 if int(title.get_meta("plan").lines) > 1 else 24.0
	var below := 5.0 + name_tall + (28.0 if words != "" else 0.0)
	wide = minf(BIG, tall - below - 24.0)
	spot = Vector2(77, maxf(14.0, (tall - wide - below) / 2.0) + wide / 2.0)
	NotebookKit.glow(sides[0], Rect2(spot - Vector2(wide * 0.72, wide * 0.62), Vector2(wide * 1.44, wide * 1.24)), Color(1.0, 0.78, 0.33, 0.62 if known else 0.2))
	var holder := NotebookKit.group(sides[0], "Figure", Rect2(spot - Vector2.ONE * wide / 2.0, Vector2.ONE * wide))
	figure = InkPic.new(holder, NotebookModel.picture(id), Rect2(0, 0, wide, wide), 1.0, "Picture")
	figure.turn = absi(hash(id)) % 4
	figure.part = 1.0 if known and not NotebookModel.is_new(id) else 0.0
	_tap("FigureTap", Rect2(spot - Vector2.ONE * wide / 2.0, Vector2.ONE * wide), func() -> void:
		NotebookKit.squash(holder)
		act.emit("poke", spot))
	var name_y := spot.y + wide / 2.0 + 5.0
	title.position.y = name_y
	title.size.y = name_tall
	if words != "":
		var w := NotebookKit.wide(words, 14) + 22.0
		var pill := NotebookKit.panel(sides[0], Rect2(77 - w / 2.0, name_y + name_tall + 5.0, w, 23), NotebookKit.paper(Color8(111, 174, 53), 12, Color8(255, 250, 232), 2), "HavePill")
		NotebookKit.text(pill, words, Rect2(0, -1, w, 23), [14], Color8(255, 251, 233), "HaveText", 1, 0, Color8(60, 96, 20), 3)
	_build_facts(id, known)


func _build_facts(id: String, known: bool) -> void:
	var ways := NotebookModel.origins(id)
	var way: Dictionary = ways[posmod(int(view.get("m", 0)), ways.size())]
	var kind := id[0]
	var bare := NotebookModel.bare(id)
	var rows: Array[Array] = []  # [altura, monta(y, a)]
	if kind == "#" and known:
		var slot := str(Database.collections[bare].slot)
		var worn := str(GameState.progress.equipped.get(slot, "")) == bare
		var fits := GameState.has_overlay(bare)
		rows.append([44.0, _origin_row.bind(way, ways.size())])
		rows.append([42.0, _note_row.bind("Ele está usando!" if worn else ("Já é do Tiro. Quer ver nele?" if fits else "Já é do Tiro!"))])
		_place_rows(rows, tall - 48.0 if fits else tall)
		if fits:
			NotebookKit.go(sides[1], "Tirar" if worn else "Vestir", _at(_go_box()), func() -> void: act.emit("wear", bare), "WearButton")
		return
	rows.append([44.0, _origin_row.bind(way, ways.size())])
	if Database.fishing.fish.has(id) and not GameState.fishing.record(id).is_empty():
		rows.append([42.0, _record_row.bind(id)])
	if not (way.needs as Array).is_empty():
		rows.append([40.0 if (way.needs as Array).size() == 1 else 46.0, _needs_row.bind(way.needs)])
	if str(way.kind) == "person":
		if str(way.note) != "":
			rows.append([42.0, _note_row.bind(str(way.note))])
	elif str(way.note) != "" and not _note_fits(way, ways.size()):
		rows.append([28.0, _note_row.bind(str(way.note))])
	if kind == "#":
		rows.append([42.0, _note_row.bind("Ele vai ficar lindo!")])
	var uses: Array = NotebookModel.uses(id) if kind not in ["#", "&", "!", "@"] else []
	if not uses.is_empty():
		rows.append([40.0, _uses_row.bind(uses)])
	_place_rows(rows, tall - 47.0)
	_go(str(way.go) if str(way.go) != "" else "Ir até lá", _go_box(), way.target, str(way.closed))


## Espalha as linhas no espaço da folha; faltando altura, todas encolhem juntas (e a última sai se nem assim couber).
func _place_rows(rows: Array[Array], free: float) -> void:
	var total := func() -> float: return rows.reduce(func(sum: float, row: Array) -> float: return sum + float(row[0]) + 4.0, -4.0)
	while rows.size() > 2 and (free - 10.0) / float(total.call()) < 0.82:
		rows.pop_back()
	var k := minf(1.0, (free - 10.0) / float(total.call()))
	var spare := minf(14.0, maxf(0.0, free - 10.0 - float(total.call())) / rows.size())
	var used: float = float(total.call()) * k + spare * rows.size()
	var y := 5.0 + maxf(0.0, (free - 10.0 - used) / 2.0)
	for row: Array in rows:
		var a: float = float(row[0]) * k + spare
		(row[1] as Callable).call(y, a)
		y += a + 4.0 * k


func _row(y: float, a: float, node_name: String) -> Control:
	var box := NotebookKit.group(sides[1], node_name, Rect2(ROW_X, y, ROW, a))
	NotebookKit.panel(box, Rect2(0, 0, ROW, a), NotebookKit.paper(Color(0.871, 0.667, 0.392, 0.22), 13), "RowPaper")
	return box


## O botão no pé da folha da direita, no mesmo eixo das faixas.
func _go_box(left: float = 0.0) -> Rect2:
	return Rect2(HALF + ROW_X + 4.0 + left, tall - 47.0, ROW - 8.0 - left, 37)


static func _note_fits(way: Dictionary, count: int) -> bool:
	return NotebookKit.wide(str(way.note), 12) <= (60.0 if count > 1 else ROW - 48.0 - IN)


## De onde vem: o lugar, com uma nota curta. Havendo outro jeito, a setinha troca.
func _origin_row(y: float, a: float, way: Dictionary, count: int) -> void:
	var box := _row(y, a, "Origin")
	var l := minf(30.0 if count > 1 else 34.0, a - 8.0)
	var disc := NotebookKit.pic(box, way.icon, Rect2(IN - 2.0, (a - l) / 2.0, l, l), "OriginIcon")
	var x := IN + l + 4.0
	var w := (104.0 if count > 1 else ROW - IN) - x
	var name := str(way.name)
	var note := str(way.note) if str(way.kind) != "person" and _note_fits(way, count) else ""
	if str(way.kind) == "gift":
		if note == "":
			note = NotebookModel.of(name)
			name = "Presente"
	if note == "":
		NotebookKit.text(box, name, Rect2(x, 0, w, a), [16, 15, 14, 13], NotebookKit.INK, "OriginName", 2, -1)
	else:
		NotebookKit.text(box, name, Rect2(x, a / 2.0 - 19.0, w, 21), [16, 15, 14, 13], NotebookKit.INK, "OriginName", 1, -1)
		NotebookKit.text(box, note, Rect2(x, a / 2.0 + 1.0, w, 16), [13, 12], NotebookKit.LIGHT, "OriginNote", 1, -1)
	var touch := NotebookKit.tap(box, "OriginTap", Rect2(0, 0, ROW if count < 2 else 100.0, a), func() -> void:
		NotebookKit.squash(disc)
		act.emit("say", str(way.say)))
	touch.set_meta("kind", way.kind)
	if count > 1:
		var next := NotebookKit.tap(box, "OtherWay", Rect2(ROW - 42.0, a / 2.0 - 22.0, 44, 44), func() -> void: act.emit("way", 1))
		NotebookKit.pic(next, KitchenFx.art(CookV2.DIR + "cv_arrow.png"), Rect2(8, 8, 28, 28), "Arrow")


## O que precisa. Uma coisa só fica na mesma linha da palavra: desenho e número lado a lado. Várias viram colunas, com o
## número embaixo; nos dois jeitos o conjunto fica no meio da altura da faixa.
func _needs_row(y: float, a: float, needs: Array) -> void:
	var box := _row(y, a, "Needs")
	NotebookKit.text(box, "Precisa", Rect2(IN, 0, 46, a), [13, 12], NotebookKit.LIGHT, "NeedsLabel", 1, -1)
	var alone := needs.size() == 1
	var step := ROW - 62.0 - IN if alone else minf(38.0, (ROW - 60.0 - 6.0) / needs.size())
	var side := minf(28.0, a - 10.0) if alone else minf(a - 20.0, minf(step - 2.0, 26.0))
	var x := 62.0 if alone else 60.0 + (ROW - 66.0 - step * needs.size()) / 2.0
	for i in needs.size():
		var need: Dictionary = needs[i]
		var one := NotebookKit.tap(box, "Need_%s" % (str(need.id) if str(need.id) != "" else "coins"), Rect2(x + i * step, 0, step, a), func() -> void:
			if bool(need.coins): act.emit("say", NotebookModel.line("coins"))
			else: act.emit("item", str(need.id)))
		var enough := int(need.have) >= int(need.need)
		var words := str(int(need.need)) if bool(need.coins) else "%d/%d" % [mini(int(need.have), 99), int(need.need)]
		var color := NotebookKit.GREEN if enough else NotebookKit.RED
		if alone:
			NotebookKit.pic(one, need.texture, Rect2(0, (a - side) / 2.0, side, side), "NeedIcon")
			NotebookKit.text(one, words, Rect2(side + 6.0, 0, step - side - 6.0, a), [16, 15, 14, 13, 12], color, "NeedCount", 1, -1)
			continue
		var top := (a - side - 14.0) / 2.0
		NotebookKit.pic(one, need.texture, Rect2((step - side) / 2.0, top, side, side), "NeedIcon")
		NotebookKit.text(one, words, Rect2(-2, top + side, step + 4.0, 14), [13, 12], color, "NeedCount")


func _uses_row(y: float, a: float, uses: Array) -> void:
	var box := _row(y, a, "Uses")
	NotebookKit.text(box, "Serve", Rect2(IN, 0, 36, a), [13, 12], NotebookKit.LIGHT, "UsesLabel", 1, -1)
	var first := posmod(int(view.get("g", 0)) * 2, maxi(1, uses.size())) if uses.size() > 3 else 0
	var shown: Array = []
	for i in (2 if uses.size() > 3 else uses.size()):
		if first + i < uses.size():
			shown.append(uses[first + i])
	var side := minf(a - 8.0, 30.0 if shown.size() == 1 else 26.0)
	var x := 50.0 if uses.size() == 1 else 51.0
	for use: Dictionary in shown:
		var one := NotebookKit.tap(box, "Use_%s" % str(use.id).trim_prefix("*"), Rect2(x, 0, ROW - x if shown.size() == 1 else 28.0, a), Callable())
		var icon := NotebookKit.pic(one, use.texture, Rect2(0 if shown.size() == 1 else (28.0 - side) / 2.0, (a - side) / 2.0, side, side), "UseIcon")
		NotebookKit.on(one, func() -> void:
			NotebookKit.squash(icon)
			act.emit("use", str(use.id)))
		if shown.size() == 1:
			NotebookKit.text(one, str(use.name), Rect2(side + 4.0, 0, ROW - x - side - 9.0, a), [14, 13, 12], NotebookKit.INK, "UseName", 2, -1)
		x += 28.0
	if uses.size() > 3:
		var more := NotebookKit.tap(box, "MoreUses", Rect2(ROW - 42.0, a / 2.0 - 22.0, 44, 44), func() -> void: act.emit("uses", 1))
		NotebookKit.panel(more, Rect2(5, 11, 30, 22), NotebookKit.paper(Color8(255, 250, 236), 11, Color8(178, 128, 76), 2), "MorePlate")
		NotebookKit.text(more, "+%d" % (uses.size() - 2), Rect2(5, 10, 30, 22), [13, 12], NotebookKit.INK, "MoreText")


func _note_row(y: float, a: float, words: String) -> void:
	var box := _row(y, a, "Note")
	NotebookKit.text(box, words, Rect2(IN, 0, ROW - 2.0 * IN, a), [14, 13, 12], NotebookKit.INK, "NoteText", 2)


## O desenho ganha cor em pinceladas; `done` quando termina.
func paint(anim: HomeAnim, done: Callable) -> void:
	if figure == null:
		done.call()
		return
	var brush := NotebookKit.pic(sides[0], NotebookKit.art("part_brush.png"), Rect2(0, 0, wide * 0.55, wide * 0.55), "Brush")
	brush.pivot_offset = brush.size * Vector2(0.15, 0.85)
	brush.visible = not Motion.reduced
	var corner := spot - Vector2.ONE * wide / 2.0
	anim.run("paint", 1000, func(p: float) -> void:
		figure.part = p
		var line := minf(p * 4.0, 3.999)
		var u := fmod(line, 1.0)
		var across := (1.0 - u) if int(line) % 2 == 1 else u
		brush.position = corner + Vector2(across * wide * 0.84 - wide * 0.02, line / 4.0 * wide * 0.8 + wide * 0.16) - brush.pivot_offset
		brush.rotation = deg_to_rad(-8.0 if int(line) % 2 == 1 else 6.0),
		HomeAnim.EASE_IN_OUT, 0, func() -> void:
			brush.queue_free()
			figure.part = 1.0
			NotebookKit.squash(figure.get_parent() as Control, 1.24)
			done.call())


# --- Tiro: truque e lembrança ---------------------------------------------------------------------

func _build_trick() -> void:
	var id := str(view.id)
	var data: Dictionary = Database.progression.tricks[id]
	var level := GameState.trick_level(id)
	var known := level > 0 or GameState.progress.tricks.has(id)
	if known:
		NotebookKit.glow(sides[0], Rect2(0, tall * 0.1, 154, tall * 0.86), Color(0.557, 0.816, 0.353, 0.55))
	dog = NotebookTrick.new(sides[0], id, known, Vector2(77, tall - 21.0), minf(112.0, tall - 26.0))
	_tap("DogTap", Rect2(10, 14, 134, tall - 20), func() -> void: act.emit("trick", id))
	_text(str(data.name), Rect2(160, 12, 142, 30), [23, 21, 19], NotebookKit.INK, "TrickName", 1)
	if known:
		if level > 0:
			for i in 3:
				var star := _pic(KitchenFx.art("res://assets/sprites/ui/album/book/star%s.png" % ("" if i < level else "_off")), Rect2(231 - 33 + i * 22, 41, 22, 22), "Star_%d" % i)
				star.modulate.a = 1.0 if i < level else 0.7
		var box := Rect2(160, 66, 142, tall - 66 - 50)
		dog.show_gesture(sides[1], _at(box), str(data.get("gesture", "")))
		NotebookKit.go(sides[1], "Fazer de novo", Rect2(8, tall - 46, 138, 38), func() -> void: act.emit("trick", id), "TrickAgain")
		return
	var lesson := GameState.trick_is_lesson(id)
	var paper := NotebookKit.panel(sides[1], Rect2(6, 52, 142, 54), NotebookKit.paper(Color(0.871, 0.667, 0.392, 0.22), 13), "Teacher")
	NotebookKit.pic(paper, NotebookModel.icon("mission:open_palco") if lesson else NotebookModel.face("nina"), Rect2(4, 5, 44, 44), "TeacherFace")
	NotebookKit.text(paper, "No palco" if lesson else "Nina", Rect2(52, 7, 86, 21), [17, 16, 15], NotebookKit.INK, "TeacherName", 1, -1)
	NotebookKit.text(paper, "a gente treina" if lesson else "ensina na Praça", Rect2(52, 28, 88, 16), [13, 12], NotebookKit.LIGHT, "TeacherNote", 1, -1)
	var target: Dictionary = {"tricks": true} if lesson else {"world": "park", "place": "training"}
	_go("Ir ao palco" if lesson else "Ir à Praça", Rect2(162, tall - 46, 138, 38), target, _trick_closed(lesson, target))


static func _trick_closed(lesson: bool, target: Dictionary) -> String:
	if lesson:
		return NotebookModel.closed(TrickUi.lesson_target())
	return NotebookModel.closed(target)


func _build_medal() -> void:
	var data := NotebookModel.medal(str(view.id))
	if data.is_empty():
		return
	var side := minf(94.0, tall - 52.0)
	var ring := Rect2(77 - side / 2.0, tall / 2.0 - side / 2.0, side, side)
	if data.done:
		NotebookKit.glow(sides[0], ring.grow(26.0), Color(1.0, 0.82, 0.3, 0.75))
	var plate := NotebookKit.panel(sides[0], ring, NotebookKit.paper(Color8(255, 214, 92) if data.done else Color8(250, 238, 214), int(side / 2.0),
		Color8(222, 154, 38) if data.done else Color8(205, 170, 122), 5), "Medal")
	var small := side * 0.68
	var pic := NotebookKit.pic(plate, NotebookModel.icon(str(Database.codex.medals.get(data.id, "mission:star"))),
		Rect2((side - small) / 2.0, (side - small) / 2.0, small, small), "MedalPicture") as InkPic
	pic.part = 1.0 if data.done else 0.0
	_text(str(data.name), Rect2(160, 10, 142, 42), [20, 19, 18, 17, 16], NotebookKit.INK, "MedalName", 2)
	_text(str(data.label), Rect2(160, 54, 142, tall - 54 - 80), [15, 14, 13, 12], NotebookKit.LIGHT, "MedalText", 5)
	var gifts := QuestArt.prizes(data.get("rewards", {}), 0, 2)
	if data.done:
		var tag := NotebookKit.panel(sides[1], Rect2(8, tall - 45, 100, 30), NotebookKit.paper(Color8(111, 174, 53), 15, Color8(255, 250, 232), 2), "MedalDone")
		NotebookKit.text(tag, "Conquistou!", Rect2(0, -1, 100, 30), [15, 14], Color8(255, 251, 233), "DoneText", 1, 0, Color8(60, 96, 20), 3)
		return
	var bar := NotebookKit.panel(sides[1], Rect2(8, tall - 72, 92, 13), NotebookKit.paper(Color8(226, 200, 158), 7, Color8(178, 128, 76), 1), "MedalBar")
	var share := clampf(float(int(data.value)) / maxi(1, int(data.target)), 0.0, 1.0)
	if share > 0.0:
		NotebookKit.panel(bar, Rect2(1, 1, maxf(11.0, 90.0 * share), 11), NotebookKit.paper(Color8(111, 174, 53), 6), "MedalFill")
	_text("%d de %d" % [int(data.value), int(data.target)], Rect2(254, tall - 77, 48, 22), [14, 13, 12], NotebookKit.INK, "MedalCount")
	var wide := 138.0
	for i in gifts.size():
		var gift := NotebookKit.group(sides[1], "MedalPrize_%d" % i, Rect2(108 - i * 46.0, tall - 48, 40, 42))
		NotebookKit.pic(gift, gifts[i].icon, Rect2(6, -2, 28, 28), "PrizePicture")
		NotebookKit.text(gift, "+%d" % int(gifts[i].amount), Rect2(0, 22, 40, 17), [14, 13, 12], NotebookKit.INK, "PrizeAmount", 1, 0)
		wide = 96.0 - i * 46.0
	if wide > 60.0:
		_go("Ir" if wide < 130.0 else "Ir até lá", Rect2(162, tall - 46, wide, 38), data.go, NotebookModel.line("closed") if data.locked else "")


func _build_day() -> void:
	var entries := NotebookTray.diary()
	var entry: Dictionary = entries[clampi(int(view.id), 0, entries.size() - 1)] if not entries.is_empty() else {}
	var side := minf(82.0, tall - 68.0)
	var photo := NotebookKit.group(sides[0], "Photo", Rect2(77 - side / 2.0 - 9.0, tall / 2.0 - side / 2.0 - 19.0, side + 18.0, side + 34.0))
	photo.rotation = deg_to_rad(-4.0)
	NotebookKit.panel(photo, Rect2(Vector2.ZERO, photo.size), NotebookKit.paper(Color8(255, 253, 246), 7, Color8(201, 154, 99), 2), "Polaroid")
	NotebookKit.panel(photo, Rect2(9, 9, side, side), NotebookKit.paper(Color8(216, 236, 214), 5), "Sky")
	NotebookKit.pic(photo, day_picture(entry), Rect2(9 + side * 0.09, 9 + side * 0.09, side * 0.82, side * 0.82), "DayPicture")
	NotebookKit.text(photo, day_when(entry), Rect2(4, side + 9.0, side + 10.0, 22), [14, 13, 12], NotebookKit.LIGHT, "DayWhen")
	var words := str(entry.get("text", "As lembranças dele vão aparecer aqui."))
	_text(words.left(1).to_upper() + words.substr(1), Rect2(164, 10, 134, tall - 20), [19, 18, 17, 16, 15, 14], NotebookKit.INK, "DayText", 5)
	_tap("PhotoTap", Rect2(20, 10, 114, tall - 20), func() -> void:
		NotebookKit.squash(photo)
		act.emit("say", NotebookModel.line("diary")))


static func day_picture(entry: Dictionary) -> Texture2D:
	match str(entry.get("kind", "")):
		"walk": return NotebookModel.icon("mission:leash")
		"rare": return NotebookModel.icon("mission:gift")
		"photo": return NotebookModel.icon("mission:photo")
		"taste": return NotebookModel.icon("mission:plate")
	return NotebookKit.art("part_tiro.png")


static func day_when(entry: Dictionary) -> String:
	var date := str(entry.get("day", "")).split("-")
	return "%s/%s" % [date[2], date[1]] if date.size() == 3 else "Um dia"


# --- Ajuda: a cena com a mãozinha mostrando --------------------------------------------------------

func _build_demo() -> void:
	for help: Dictionary in Database.codex.helps:
		if str(help.id) == str(view.id):
			_scene(str(help.scene), 1.0, 0.32)
	stage = NotebookDemo.new(str(view.id), Vector2(WIDE, tall))
	stage.name = "Demo"
