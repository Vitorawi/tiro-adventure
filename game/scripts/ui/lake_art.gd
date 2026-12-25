class_name LakeArt
extends RefCounted
## Arte da lagoa (pesca v2): texturas de `ui/lake/`, medidas e âncoras de `data/lake_art.json`. 3 px = 1 u.
## Não depende de autoload.

const DIR := "res://assets/sprites/ui/lake/"
const META := "res://data/lake_art.json"
const PX := 3.0  ## pixels da peça por unidade de tela (360 u de largura)

static var _meta: Dictionary = {}
static var _tex: Dictionary = {}
static var _swim: Shader


static func meta(id: String) -> Dictionary:
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string(META)) as Dictionary
	return _meta.get(id, {})


static func has(id: String) -> bool:
	return not meta(id).is_empty()


static func tex(id: String) -> Texture2D:
	if not _tex.has(id):
		var path := DIR + id + ".png"
		if not ResourceLoader.exists(path):
			path = DIR + id + ".webp"
		_tex[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex[id]


## Tamanho da peça em unidades de tela.
static func size(id: String) -> Vector2:
	var s: Array = meta(id).get("size", [0, 0])
	return Vector2(float(s[0]), float(s[1])) / PX


## Âncora em unidades de tela, a partir do canto de cima à esquerda da peça.
static func anchor(id: String, key: String, fallback := Vector2.ZERO) -> Vector2:
	var a: Variant = meta(id).get(key)
	if a is Array and (a as Array).size() >= 2:
		return Vector2(float(a[0]), float(a[1])) / PX
	return fallback


## O que dizer para cada jeito que o peixe quer (etiqueta do cartãozinho).
const WANT_WORDS := {"hops": "Dê pulinhos", "near_top": "Fique em cima", "slow_rise": "Suba devagar", "still_bottom": "Pare no chão",
		"drag_bottom": "Arraste no chão", "still_plants": "Pare na planta", "still_rock": "Pare na pedra",
		"still_wood": "Pare no tronco", "fast_side": "Vai e vem rápido", "flee": "Fuja dele", "fast_flee": "Fuja dele",
		"still_then_pull": "Pare e puxe"}
const HATE_WORDS := {"fast": "Devagar!", "deep": "Mais raso!", "off_bottom": "No chão!", "still": "Mexa a isca!"}


## Desenho do jeito (cartãozinho, plaquinha e almanaque); "" = não há desenho (lenda).
static func want_piece(likes: String) -> String:
	var piece := "want_flee" if likes == "fast_flee" else "want_" + likes
	return piece if has(piece) else ""


static func want_word(likes: String) -> String:
	return str(WANT_WORDS.get(likes, ""))


static func hate_word(hates: String) -> String:
	return str(HATE_WORDS.get(hates, "Devagar!"))


## Onde está o dedo da mão fantasma fazendo o jeito `likes` (u, a partir do começo; `t` 0..1 em laço). `aim` é o rumo
## do lugar marcado (ou para longe do peixe).
static func hand_offset(likes: String, t: float, aim := Vector2.ZERO) -> Vector2:
	var go := smoothstep(0.0, 1.0, minf(1.0, t * 1.6))
	match likes:
		"hops":
			return Vector2(0.0, -30.0 * absf(sin(t * TAU)))
		"slow_rise":
			return Vector2(0.0, -56.0 * t)
		"near_top", "still_plants", "still_rock", "still_wood", "still_bottom":
			return aim.limit_length(80.0) * go
		"drag_bottom":
			return Vector2(42.0 * sin(t * TAU), aim.limit_length(60.0).y * go)
		"fast_side":
			return Vector2(46.0 * sin(t * TAU * 2.0), 0.0)
		"flee", "fast_flee":
			return aim.normalized() * 70.0 * go
		"still_then_pull":
			return Vector2(0.0, -54.0 * smoothstep(0.55, 0.75, t))
		"pull_up":
			return Vector2(0.0, -70.0 * smoothstep(0.15, 0.55, t))
	return Vector2.ZERO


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
	return "face_" + id.trim_prefix("fish_")


## Solta as texturas (ao sair da lagoa: a memória do celular é pouca).
static func release() -> void:
	_tex.clear()
