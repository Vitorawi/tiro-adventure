class_name LakeArt
extends RefCounted
## Arte da lagoa (pesca v2): texturas de `ui/lake/`, medidas e âncoras de `data/lake_art.json`. 3 px = 1 u.
## Não depende de autoload.

const DIR := "res://assets/sprites/ui/lake/"
const META := "res://data/lake_art.json"
const PUP := "pup_"
const PX := 3.0  ## pixels da peça por unidade de tela (360 u de largura)

static var _meta: Dictionary = {}
static var _tex: Dictionary = {}
static var _swim: Shader
## O Tiro da lagoa ("pup_<pose>", "pup_<pose>_blink" e o rabo em "pup_tail_0" a "_7") vem do conjunto do cachorro, na fase em que ele está.
static var _dog := DogPoses.new("lake")


static func meta(id: String) -> Dictionary:
	if id.begins_with(PUP):
		return _dog.table().get(id.trim_prefix(PUP), {})
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string(META)) as Dictionary
	return _meta.get(id, {})


static func has(id: String) -> bool:
	return not meta(id).is_empty()


static func tex(id: String) -> Texture2D:
	if id.begins_with(PUP):
		return _dog.texture(id.trim_prefix(PUP)) if has(id) else null
	if not _tex.has(id):
		var path := DIR + id + ".png"
		if not ResourceLoader.exists(path):
			path = DIR + id + ".webp"
		_tex[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex[id]


## O que aparece em toda pescaria (a ajuda, a vara e os peixes entram por `want_plan`).
const SCENE := ["water", "shore", "jetty", "rod_holder", "bait_worm", "bait_dough", "bait_lure", "wood_box", "wood_card", "wood_card_on", "wood_disc",
		"wood_disc_on", "wood_pill", "wood_ok", "wood_close", "window_raso", "window_meio", "window_fundo", "book", "bubble", "coin", "splash",
		"bubbles", "hold", "hand", "arena", "duel_ring", "duel_ring_ok", "duel_ring_gold", "duel_knob", "duel_paw_tired", "duel_paw_red", "mark_x",
		"spark", "paw_on", "paw_off", "eyes_dark"]
const POSES := ["wag", "curious", "watch", "alert", "pull_0", "pull_1", "pull_2", "pull_3"]
## O que só um jeito de briga, um baú ou o fim usa: vem depois, com a lagoa já na tela.
const LATER := ["anger", "steam", "chest_closed", "chest_open", "mud", "duel_goal", "duel_rail", "duel_stump", "fake", "orb_on", "orb_off", "boulder"]
const BLINKS := ["wag", "curious", "watch", "alert", "sad", "pull_0"]  ## poses que têm o desenho de olhos fechados
const LATER_POSES := ["super", "drag", "joy", "proud", "sad"]

static var shiny := ""  ## o peixe raro desta pescaria: a mesma arte, com a cor dele
static var _queue: Array[String] = []
static var _later: Array[String] = []


## Põe na fila o que a pescaria `plan` pode mostrar com a isca do fundo `band`: a cena, os peixes dela e, dos que podem
## dançar com essa isca, também a cara de frente e a força.
static func want_plan(plan: Dictionary, band: String) -> void:
	var list: Array = SCENE.duplicate()
	list.append("rod_flat_" + str(plan.rod))
	if str(plan.get("piece", "")) != "":
		list.append("piece_" + str(plan.piece))
	for row: Dictionary in plan.fish:
		list.append(fish_piece(str(row.id)))
	for i: int in plan.front.get(band, []):
		var id := str(plan.fish[i].id)
		list.append(face_piece(id))
		list.append(fish_piece(id, true))
	for pose: String in POSES:
		list.append("pup_" + pose)
	for i in 8:
		list.append("pup_tail_%d" % i)
	_put(_queue, list)
	list = LATER.duplicate()
	for pose: String in LATER_POSES:
		list.append("pup_" + pose)
	for pose: String in BLINKS:
		list.append("pup_" + pose + "_blink")
	_put(_later, list)


## Outras figuras que a tela vai mostrar já (o mapa das estrelas).
static func want(list: Array) -> void:
	_put(_queue, list)


static func _put(queue: Array[String], list: Array) -> void:
	for id: String in list:
		if not _tex.has(id) and not queue.has(id) and has(id):
			queue.append(id)


## Carrega da fila por até `budget` µs (pelo menos uma). Verdadeiro = acabou.
static func load_some(budget: int) -> bool:
	var until := Time.get_ticks_usec() + budget
	while not _queue.is_empty():
		tex(_queue.pop_front())
		if Time.get_ticks_usec() >= until:
			break
	return _queue.is_empty()


## Uma das que podem esperar (com a lagoa já na tela).
static func load_later() -> void:
	if not _later.is_empty():
		tex(_later.pop_front())


## Unidades de tela por pixel da peça.
static func grain(id: String) -> float:
	return float(meta(id).get("k", 1.0 / PX))


## Tamanho da peça em unidades de tela.
static func size(id: String) -> Vector2:
	var s: Array = meta(id).get("size", [0, 0])
	return Vector2(float(s[0]), float(s[1])) * grain(id)


## Âncora em unidades de tela, a partir do canto de cima à esquerda da peça.
static func anchor(id: String, key: String, fallback := Vector2.ZERO) -> Vector2:
	var a: Variant = meta(id).get(key)
	if a is Array and (a as Array).size() >= 2:
		return Vector2(float(a[0]), float(a[1])) * grain(id)
	return fallback


const RARITY_NAMES := ["Comum", "Incomum", "Raro", "Muito raro"]


static func rarity_name(tier: int) -> String:
	return RARITY_NAMES[clampi(tier, 0, 3)]


## Selo (concha, estrela, pérola) com o nome, num papel creme; `pos` = canto de cima à esquerda. Devolve o nó.
static func rarity_badge(tier: int, pos: Vector2, px := 26.0) -> Control:
	var font := load("res://assets/fonts/font_wood.tres") as Font
	var word := rarity_name(tier)
	var size_px := 14
	var wide := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var box := Panel.new()
	box.name = "RarityBadge"
	box.set_meta("rarity", tier)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fff3d6")
	style.border_color = Color("9a6430")
	style.set_border_width_all(2)
	style.set_corner_radius_all(int(px * 0.5))
	box.add_theme_stylebox_override("panel", style)
	box.position = pos
	box.size = Vector2(wide + px + 16.0, px)
	var seal := TextureRect.new()
	seal.texture = tex("rare_%d" % tier)
	seal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.position = Vector2(3, -1)
	seal.size = Vector2(px + 2.0, px + 2.0)
	box.add_child(seal)
	var label := Label.new()
	label.text = word
	label.theme = HomeUi.theme(size_px, Color("4a2408"))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = Vector2(px + 8.0, 0)
	label.size = Vector2(wide + 4.0, px)
	box.add_child(label)
	return box


static func swim_shader() -> Shader:
	if _swim == null:
		_swim = load("res://assets/shaders/lake_swim.gdshader") as Shader
	return _swim


## Nome da peça de arte de um peixe ("fish_carp" ou "legend_vovo"), calmo ou fazendo força.
static func fish_piece(id: String, pull := false) -> String:
	var base := id if has(id) else "fish_" + id
	if base == shiny and has("shiny_" + base.trim_prefix("fish_")):
		base = "shiny_" + base.trim_prefix("fish_")
	return base + "_pull" if pull and has(base + "_pull") else base


## Tamanho de cada peixe sobre a própria arte: nadando na lagoa e na briga (a arte das lendas e do dourado é bem maior).
const SWIM_SCALE := {"fish_lambari": 0.64, "fish_barrigudinho": 0.52, "fish_cara": 0.64, "fish_tilapia": 0.7, "fish_piau": 0.68, "fish_mandi": 0.68,
		"fish_golden": 0.4, "fish_carp": 0.7, "fish_pacu": 0.68, "fish_tambaqui": 0.72, "fish_curimbata": 0.69, "fish_matrinxa": 0.68, "fish_cascudo": 0.64,
		"fish_traira": 0.7, "fish_tucunare": 0.7, "fish_pintado": 0.72, "fish_aruana": 0.73, "fish_pirarara": 0.76, "fish_poraque": 0.72,
		"legend_barriguda": 0.6, "legend_relampago": 0.6, "legend_vovo": 0.64}
const FIGHT_SCALE := {"fish_golden": 0.62, "legend_barriguda": 0.76, "legend_relampago": 0.76, "legend_vovo": 0.78}


static func swim_scale(id: String) -> float:
	return float(SWIM_SCALE.get(id, 0.7))


static func fight_scale(id: String) -> float:
	return float(FIGHT_SCALE.get(id, 1.0))


const FLOATS := {"cork": "float_classic", "duck": "float_duck", "lily": "float_leaf", "frog": "float_wave", "firefly": "float_stars",
		"apple": "float_strawberry", "crown": "float_paw", "golden": "float_gold"}


## Desenho da boia escolhida (`GameState.lake_float()`).
static func float_piece(id: String) -> String:
	return str(FLOATS.get(id, "float_classic"))


## A cara de frente, de quando ele encara na lagoa.
static func face_piece(id: String) -> String:
	var name := id.trim_prefix("fish_")
	return "shiny_face_" + name if id == shiny and has("shiny_face_" + name) else "face_" + name


## Solta as texturas (ao sair da lagoa: a memória do celular é pouca).
static func release() -> void:
	shiny = ""
	_tex.clear()
	_dog.release()
	_queue.clear()
	_later.clear()
