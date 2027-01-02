class_name AlmanacGuide
extends Control
## A missão "O almanaque dos peixes" é um guia: a vovó abre o livro e mostra cada parte, uma fala por toque
## (`PageTalk`, nada escurece). A missão só fica pronta no fim da conversa; fechar no meio recomeça na próxima vez.
## Nós: `AlmanacGuide`, `AlmanacTalk`, `AlmanacMark` (contorno em volta do que ela mostra).

const QUEST := "almanac_open"
const MARK := Color("ffd23c")

var book: FishAlmanac
var talk: PageTalk
var _marks: Array[Callable] = []
var _ring: Control
var _pen := LakePen.new()
var _clock := 0.0


## A missão está aberta e a conversa ainda não foi até o fim?
static func due() -> bool:
	return GameState.progress.stat(QUEST) == 0 and QUEST in GameState.progress.active_steps().values()


static func start(p_book: FishAlmanac) -> AlmanacGuide:
	var guide := AlmanacGuide.new()
	guide.name = "AlmanacGuide"
	guide.book = p_book
	guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_book._root.add_child(guide)
	guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	guide._begin()
	return guide


func _begin() -> void:
	_ring = Control.new()
	_ring.name = "AlmanacMark"
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	talk = PageTalk.new()
	talk.name = "AlmanacTalk"
	add_child(talk)
	talk.finished.connect(_done)
	var fish := _sample()
	var beats: Array = [
		_beat("Este é o meu livro dos peixes!", Rect2(), book.show_index.bind(str(FishAlmanac._entry(fish).band))),
		_beat("Cada aba é um fundo da lagoa.", Rect2()),
		_beat("Sombra é peixe que falta achar.", Rect2(24, 248, 282, 276), Callable(), true),
	]
	_marks[1] = _tabs_rect
	var gap := (book._height - FishAlmanac.BASE_H) / 5.0
	beats.append(_beat("Esta é a isca e a vara de que ele gosta.", Rect2(26, FishAlmanac.Y_TAKES + gap, 282, 82), book.show_page.bind(fish)))
	beats.append(_beat("Aqui, como ele briga na linha.", Rect2(26, FishAlmanac.Y_TRICKS + gap * 2.0, 282, 164)))
	beats.append(_beat("A régua guarda o maior que você pegou.", Rect2(26, FishAlmanac.Y_RULER + gap * 3.0, 282, 72)))
	if FishAlmanac._seen(fish):
		beats.append(_beat("Usar já deixa a linha pronta para ele!", Rect2(26, FishAlmanac.Y_TITLE + 30.0 + gap * 0.5, 66, 34)))
	resized.connect(_place)
	talk.start("bloblo", beats)
	_place.call_deferred()


## Uma fala e o pedaço da folha que ela mostra (nas medidas do livro). `tall` acompanha a tela alta.
func _beat(text: String, mark: Rect2, enter := Callable(), tall := false) -> Dictionary:
	if tall:
		var extra := book._height - FishAlmanac.BASE_H
		mark.position.y += extra * 0.3
		mark.size.y += extra * 0.6
	_marks.append(func() -> Rect2: return Rect2(mark.position + book.page_at(), mark.size) if mark.has_area() else mark)
	var beat := {"text": text}
	if enter.is_valid():
		beat["enter"] = enter
	return beat


## Os quatro fundos na barra de baixo.
func _tabs_rect() -> Rect2:
	var rect := Rect2()
	for id: String in FishAlmanac.BANDS:
		var one := (book._faces["AlmanacTab_" + id] as ScreenTab).button.get_global_rect()
		rect = one if not rect.has_area() else rect.merge(one)
	return rect.grow_individual(-2, -4, -2, -2)


## O peixe mais conhecido: a folha dele tem tudo para mostrar.
func _sample() -> String:
	var best := ""
	var level := -1
	for entry: Dictionary in FishAlmanac.entries():
		var id := str(entry.id)
		if str(entry.kind) != "legend" and FishAlmanac.level_of(id) > level:
			best = id
			level = FishAlmanac.level_of(id)
	return best


## Ela fala embaixo: o peixe, o nome e as abas ficam à vista enquanto ela mostra.
func _place() -> void:
	talk.top = size.y - ScreenBar.tall(size.x) - 84.0
	talk.hint_spot = Vector2(size.x - 200.0, talk.top - 36.0)
	talk.place(size)


func _done() -> void:
	GameState.note_almanac_open()
	queue_free()


func _process(delta: float) -> void:
	_clock += delta
	_ring.queue_redraw()


func _draw_ring() -> void:
	if not talk.running():
		return
	var rect: Rect2 = _marks[talk.index].call()
	if not rect.has_area():
		return
	var beat := 0.0 if Motion.reduced else 0.5 + 0.5 * sin(_clock * 5.0)
	rect = rect.grow(2.0 + 2.0 * beat)
	_pen.begin(_ring)
	_pen.box(rect.position.x, rect.position.y, rect.size.x, rect.size.y, 16.0, Color(1.0, 0.86, 0.3, 0.08), 8.0, Color(1.0, 0.82, 0.24, 0.32))
	_pen.box(rect.position.x, rect.position.y, rect.size.x, rect.size.y, 16.0, Color(1, 1, 1, 0.0), 3.5, MARK)
