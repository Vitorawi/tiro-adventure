class_name PhotoCard
extends RefCounted
## Polaroide do álbum (06 G): moldura + recorte do cenário + quadro do Tiro no corpo e pelo gravados na foto
## + adereços + legenda. `photo.illustration` pode substituir a cena por arte pronta; nas demais, o Tiro usa os mesmos quadros e o mesmo
## `tiro_coat` do jogo; a foto guarda a fase e o pelo do dia, então continua mostrando aquele corpo depois de crescer.

const BASE := Vector2(176, 176)
const WINDOW := Rect2(12, 12, 152, 128)
const FRAME := preload("res://assets/sprites/ui/album/polaroid.png")
const FRAMES_DIR := "res://assets/sprites/ui/album/frames/"
const FOIL := preload("res://assets/shaders/photo_foil.gdshader")
const LEVEL_NAMES := {1: "Comum", 2: "Brilhante", 3: "Rara", 4: "Holográfica"}
const MONTHS := ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]


## `options`: `locked` (silhueta cinza), `secret` ("?" no lugar da silhueta), `caption` (título e data na moldura), `thumb` (miniatura da grade: sem a faixa de fase),
## `level` (versão a mostrar; padrão = a escolhida pelo jogador), `effects` (padrão true: brilho/foil dos níveis 3–4), `still` (efeito parado), `tilt` (Vector2 −1..1).
static func make(id: String, width: float = 104.0, options: Dictionary = {}) -> Control:
	var entry := Database.photo(id)
	var info := GameState.photo_info(id)
	var locked: bool = bool(options.get("locked", info.is_empty()))
	var scale_factor := width / BASE.x
	var root := Control.new()
	root.name = "PhotoCard"
	root.custom_minimum_size = BASE * scale_factor
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.set_meta("photo", id)
	var canvas := Control.new()
	canvas.name = "Canvas"
	canvas.size = BASE
	canvas.scale = Vector2.ONE * scale_factor
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(canvas)
	var frame := NinePatchRect.new()
	frame.name = "Frame"
	frame.texture = FRAME
	for side: String in ["left", "top", "right", "bottom"]:
		frame.set("patch_margin_" + side, 8)
	frame.size = BASE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(frame)
	var window := Control.new()
	window.name = "Window"
	window.position = WINDOW.position
	window.size = WINDOW.size
	window.clip_contents = true
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(window)
	var photo_def: Dictionary = entry.get("photo", {})
	# Ilustrações completas substituem a montagem de cenário/cachorro/adereços.
	# Fotos ainda bloqueadas continuam com a silhueta ou o segredo habitual.
	# Versão a exibir: `options.level` ou a escolhida pelo jogador; carta fechada (0) fica com a ilustração base.
	var level := int(options.get("level", GameState.photo_shown_rarity(id)))
	# `lazy` (grades longas): a imagem só entra na memória enquanto a carta está na tela.
	var lazy := bool(options.get("lazy", false))
	var art_file := art_resource_path(id, level)
	# Sem a arte no `res://` (jogo publicado) ela é baixada: a carta nasce no papel e recebe a textura quando chega.
	if not locked and art_file != "":
		if not AlbumArt.local(art_file):
			window.add_child(art_paper(WINDOW.size))
		var picture := TextureRect.new()
		picture.name = "Illustration"
		picture.set_meta("level", level)
		if lazy:
			picture.set_meta("art_path", art_file)
			picture.set_meta("wanted", false)
			var watcher := VisibleOnScreenNotifier2D.new()
			watcher.name = "ArtWatcher"
			watcher.rect = Rect2(Vector2.ZERO, root.custom_minimum_size)
			watcher.screen_entered.connect(_want_art.bind(weakref(picture), art_file))
			watcher.screen_exited.connect(_drop_art.bind(weakref(picture)))
			root.add_child(watcher)
		else:
			AlbumArt.request(art_file, _apply_art.bind(weakref(picture)))
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.size = WINDOW.size
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		window.add_child(picture)
		return _finish(root, entry, info, width, options)
	var scene := _scene_texture(str(photo_def.get("scene", "")))
	if scene != null and not locked:
		var picture := TextureRect.new()
		picture.name = "Scene"
		picture.texture = scene
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_SCALE
		picture.size = WINDOW.size
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		window.add_child(picture)
	else:
		var blank := ColorRect.new()
		blank.color = Palette.SUNKEN
		blank.size = WINDOW.size
		blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		window.add_child(blank)
	if bool(options.get("secret", false)) and locked:
		return _finish(root, entry, info, width, options)
	var dog := _dog(photo_def, info, locked)
	if not locked:
		for prop: Variant in photo_def.get("props", []):
			if bool(Database.album.get("props", {}).get(str(prop), {}).get("behind", false)):
				var backdrop := _prop(str(prop))
				if backdrop: window.add_child(backdrop)
	if dog != null:
		window.add_child(dog)
	if not locked:
		for prop: Variant in photo_def.get("props", []):
			if bool(Database.album.get("props", {}).get(str(prop), {}).get("behind", false)): continue
			var node := _prop(str(prop))
			if node != null:
				window.add_child(node)
		var friend := _friend(str(photo_def.get("friend", "")), id == "p_pipoca")
		if friend != null:
			window.add_child(friend)
		var people: Array = photo_def.get("friends", [])
		for index in people.size():
			var person := _friend(str(people[index]))
			if person:
				person.position = Vector2(4 + index * 44, 4)
				window.add_child(person)
	return _finish(root, entry, info, width, options)


static func _want_art(ref: WeakRef, path: String) -> void:
	var picture := ref.get_ref() as TextureRect
	if picture != null:
		picture.set_meta("wanted", true)
		AlbumArt.request(path, _apply_art.bind(ref))


static func _drop_art(ref: WeakRef) -> void:
	var picture := ref.get_ref() as TextureRect
	if picture != null:
		picture.set_meta("wanted", false)
		picture.texture = null


static func _apply_art(texture: Texture2D, ref: WeakRef) -> void:
	var picture := ref.get_ref() as TextureRect
	if picture == null or texture == null or not bool(picture.get_meta("wanted", true)):
		return
	picture.texture = texture
	# Carta dentro de um SubViewport parado (visualizador): pede mais um desenho.
	if picture.is_inside_tree():
		var viewport := picture.get_viewport() as SubViewport
		if viewport != null and viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Fundo de papel com a patinha do verso bem clara: o que se vê enquanto a arte não chega (ou sem internet).
static func art_paper(size: Vector2) -> Control:
	var paper := ColorRect.new()
	paper.name = "ArtPaper"
	paper.color = Palette.SUNKEN
	paper.size = size
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paw := TextureRect.new()
	paw.texture = load("res://assets/sprites/ui/album/card_back.png")
	paw.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	paw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paw.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	paw.size = Vector2.ONE * minf(size.x, size.y) * 0.55
	paw.position = (size - paw.size) * 0.5
	paw.modulate.a = 0.22
	paw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(paw)
	return paper


## Arte instalada por raridade (etapa 02 das Fotos): nível → chave do catálogo. Mapeamento explícito.
const ART_KEYS := {1: "common", 2: "shiny", 3: "rare", 4: "holographic"}
const ART_ROOT := "res://assets/sprites/ui/album/rarities/"


## Caminho da arte instalada do nível, ou "" se a foto não tem essa versão revisada.
static func art_path(id: String, level: int) -> String:
	if not ART_KEYS.has(level):
		return ""
	var path := "%s%s/%s.png" % [ART_ROOT, id, ART_KEYS[level]]
	return path if AlbumArt.known(path) else ""


## Imagem da versão `level` da foto `id`; sem arte revisada (ou nível 0/fechada), a ilustração atual da PRÓPRIA foto.
## Nunca devolve a imagem de outra foto. Devolve null se a foto nem ilustração tem (cena montada) ou se a arte não está
## no `res://` (jogo publicado: use `AlbumArt.request` com `art_resource_path`).
static func art_for(id: String, level: int) -> Texture2D:
	var path := art_resource_path(id, level)
	return load(path) as Texture2D if path != "" and AlbumArt.local(path) else null


## Caminho da imagem que `art_for` carregaria (sem carregar), ou "" se não houver.
static func art_resource_path(id: String, level: int) -> String:
	var path := art_path(id, level)
	if path == "":
		path = str(Database.photo(id).get("photo", {}).get("illustration", ""))
	return path if AlbumArt.known(path) else ""


static func _finish(root: Control, entry: Dictionary, info: Dictionary, width: float, options: Dictionary) -> Control:
	var locked: bool = info.is_empty()
	var scale_factor := width / BASE.x
	if bool(options.get("secret", false)) and locked:
		var mark := UiKit.label("?", &"TitleLabel")
		mark.name = "SecretMark"
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.size = WINDOW.size * scale_factor
		mark.position = WINDOW.position * scale_factor + Vector2(0, WINDOW.size.y * scale_factor * 0.18)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(mark)
	# Nenhum texto sobre a foto: a faixa de fase ("Filhotinho") saiu; o nome da fase aparece fora da carta.
	if bool(options.get("caption", false)):
		var title := UiKit.label(str(entry.get("title", "")) if not locked or not bool(options.get("secret", false)) else "???", &"PhotoCaptionLabel")
		title.name = "PhotoTitle"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.position = Vector2(WINDOW.position.x, 143) * scale_factor
		title.size = Vector2(WINDOW.size.x, 18)
		title.scale = Vector2.ONE * scale_factor
		title.clip_text = true
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(title)
		if not locked:
			var date := UiKit.label(date_text(float(info.at)), &"PhotoDateLabel", Palette.INK_SOFT)
			date.name = "PhotoDate"
			date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			date.position = Vector2(WINDOW.position.x, 158) * scale_factor
			date.size = Vector2(WINDOW.size.x, 14)
			date.scale = Vector2.ONE * scale_factor
			date.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(date)
	_decorate(root, info, options)
	return root


## Moldura, selo e efeito do nível mostrado (etapa 03). Nível 0 (carta fechada), foto bloqueada ou segredo: nada muda
## (continua a polaroide simples). Níveis 1–2 só moldura/selo; 3–4 ganham também o `CardFoil` por cima da carta inteira.
static func _decorate(root: Control, info: Dictionary, options: Dictionary) -> void:
	var id := str(root.get_meta("photo", ""))
	if info.is_empty() or bool(options.get("locked", false)):
		return
	var level := int(options.get("level", GameState.photo_shown_rarity(id)))
	if not ART_KEYS.has(level):
		return
	var canvas := root.get_node("Canvas") as Control
	var legacy := canvas.get_node_or_null("Frame") as CanvasItem
	if legacy != null:
		legacy.visible = false
	var frame := TextureRect.new()
	frame.name = "CardFrame"
	frame.set_meta("level", level)
	frame.texture = load("%sframe_%d.png" % [FRAMES_DIR, level]) as Texture2D
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE  # textura e carta são quadradas: escala uniforme
	frame.size = BASE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(frame)
	if level == 2 or level == 3:  # a Holográfica fica sem selo sobre a foto
		var seal := TextureRect.new()
		seal.name = "CardSeal"
		seal.texture = load("%sseal_%d.png" % [FRAMES_DIR, level]) as Texture2D
		seal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		seal.size = Vector2(20, 20)
		seal.position = WINDOW.end - seal.size - Vector2(5, 5)
		seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(seal)
	if level >= 3 and bool(options.get("effects", true)):
		var foil := ColorRect.new()
		foil.name = "CardFoil"
		foil.color = Color.WHITE
		foil.size = BASE
		foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var material := ShaderMaterial.new()
		material.shader = FOIL
		material.set_shader_parameter("level", level)
		material.set_shader_parameter("still", bool(options.get("still", false)) or Motion.reduced)
		material.set_shader_parameter("tilt", options.get("tilt", Vector2.ZERO))
		foil.material = material
		canvas.add_child(foil)


## Selo pequeno com o nome do nível (Comum/Brilhante/Rara/Holográfica) para as telas da carta. `px` = altura.
static func rarity_badge(level: int, px: int = 24) -> Control:
	var box := HBoxContainer.new()
	box.name = "RarityBadge"
	box.set_meta("level", level)
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not LEVEL_NAMES.has(level):
		return box
	if level >= 2:
		var icon := TextureRect.new()
		icon.name = "BadgeSeal"
		icon.texture = load("%sseal_%d.png" % [FRAMES_DIR, level]) as Texture2D
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(px, px)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
	var colors := {1: Palette.INK_SOFT, 2: Palette.HONEY_EDGE, 3: Palette.GO_INK, 4: Color("8a4fd0")}
	var text := UiKit.label(str(LEVEL_NAMES[level]), &"StrongLabel", colors[level])
	text.name = "BadgeName"
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.custom_minimum_size.y = px
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(text)
	return box


## "12 de março, 19h" no relógio do aparelho.
static func date_text(at: float) -> String:
	var parts := Time.get_datetime_dict_from_unix_time(GameState._local_time(at))
	return "%d de %s, %dh" % [int(parts.day), MONTHS[int(parts.month) - 1], int(parts.hour)]


static func _scene_texture(scene_id: String) -> Texture2D:
	var def: Dictionary = Database.album.get("scenes", {}).get(scene_id, {})
	if def.is_empty():
		return null
	var image := load(str(def.image)) as Texture2D
	if image == null:
		return null
	var region: Array = def.region
	var atlas := AtlasTexture.new()
	atlas.atlas = image
	atlas.region = Rect2(float(region[0]), float(region[1]), float(region[2]), float(region[3]))
	return atlas


## Quadro do Tiro no corpo daquela fase: mesma pasta de clipes que o `PetAnimator` usa para o corpo.
static func dog_frame(phase_id: String, clip: String, frame: int) -> Texture2D:
	var phases: Array = Database.growth.phases
	var body := "adult"
	for phase: Dictionary in phases:
		if str(phase.id) == phase_id:
			body = str(phase.body)
	var art: Dictionary = Database.growth.bodies[body]
	if body == "puppy": return DogLook.pose_texture(body)
	var folder := str(art.dir.pet)
	var resolved := str(art.get("clip_fallback", {}).get(clip, clip))
	if clip == "sleep":
		# O primeiro quadro é a transição em pé; a foto usa a pose de sono concluída.
		var frames: Array = Array(ResourceLoader.list_directory(folder + resolved + "/")).filter(func(file: String) -> bool: return file.ends_with(".png"))
		frames.sort()
		if not frames.is_empty(): return load(folder + resolved + "/" + str(frames.back())) as Texture2D
	var path := "%s%s/frame_%02d.png" % [folder, resolved, frame]
	if not ResourceLoader.exists(path):
		path = "%s%s/frame_00.png" % [folder, resolved]
	if not ResourceLoader.exists(path):
		path = "%s%s/frame_00.png" % [folder, "idle_breathe"]
	return load(path) as Texture2D


static func _dog(photo_def: Dictionary, info: Dictionary, locked: bool) -> Control:
	var pose: Dictionary = photo_def.get("pose", {})
	var phase_id := str(info.get("phase", GameState.growth.phase))
	var body := "adult"
	for phase: Dictionary in Database.growth.phases:
		if str(phase.id) == phase_id: body = str(phase.body)
	var texture := dog_frame(phase_id, str(pose.get("clip", "idle_breathe")), int(pose.get("frame", 0)))
	if texture == null:
		return null
	var dog := TextureRect.new()
	dog.name = "Tiro"
	dog.texture = texture
	dog.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dog.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dog.size = Vector2(150, 126.5)
	dog.position = Vector2(1, WINDOW.size.y - 126.5 + 6)
	dog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if locked:
		var flat := ShaderMaterial.new()
		flat.shader = load("res://assets/shaders/flat_silhouette.gdshader")
		dog.material = flat
	elif body != "puppy":
		dog.material = DogLook.material()
		(dog.material as ShaderMaterial).set_shader_parameter("coat", float(info.get("coat", 0.0)))
	if body == "puppy": dog.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not locked and body != "puppy":
		var anchors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PetAnimator.DIR + "overlay_anchors.json"))
		var clip := str(pose.get("clip", "idle_breathe"))
		for slot: String in info.get("equipped", {}):
			if slot == "head" and "party_hat" in photo_def.get("props", []): continue
			var outfit := str(info.equipped[slot])
			var path := str(Database.collections.get(outfit, {}).get("overlay", ""))
			if path == "" or clip not in Database.collections.get(outfit, {}).get("show_in", anchors.get("show_in", [])): continue
			var variant := PetAnimator.DIR + "overlays/%s/%s/frame_%02d.png" % [outfit, clip, int(pose.get("frame", 0))]
			if ResourceLoader.exists(variant): path = variant
			var layer := TextureRect.new()
			layer.name = "Outfit_" + slot
			layer.texture = load(path)
			layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			layer.stretch_mode = dog.stretch_mode
			layer.size = dog.size
			layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var anchor: Dictionary = anchors.get("bodies", {}).get(body, {}).get(clip, {}).get(slot, {})
			layer.scale = Vector2.ONE * float(anchor.get("scale", 1.0))
			var offset: Array = anchor.get("offset", [0, 0])
			layer.position = Vector2(float(offset[0]), float(offset[1])) * dog.size / Vector2(256, 216)
			dog.add_child(layer)
	return dog


static func _prop(id: String) -> Control:
	var def: Dictionary = Database.album.get("props", {}).get(id, {})
	if def.is_empty() or not ResourceLoader.exists(str(def.image)):
		return null
	var node := TextureRect.new()
	node.name = "Prop_" + id
	node.texture = load(str(def.image))
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var px := float(def.get("size", 48))
	node.size = Vector2(px, px)
	node.position = Vector2(float(def.pos[0]) * WINDOW.size.x, float(def.pos[1]) * WINDOW.size.y) - node.size * 0.5
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## Retrato pequeno de um personagem ou amigo no canto da foto.
static func _friend(id: String, sleeping: bool = false) -> Control:
	if id == "":
		return null
	var path := str(Database.npcs.get(id, {}).get("portrait", ""))
	if path == "":
		path = str(GameState.friend_def(id).get("portrait", ""))
	if sleeping and id == "pipoca":
		var sleep_path := "res://assets/sprites/ui/album/pipoca_sleep.png"
		if ResourceLoader.exists(sleep_path): path = sleep_path
	if path == "" or not ResourceLoader.exists(path):
		return null
	var node := TextureRect.new()
	node.name = "Friend_" + id
	node.texture = load(path)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.size = Vector2(40, 40)
	node.position = Vector2(WINDOW.size.x - 44, 4)
	if sleeping:
		node.position = Vector2(108, 79)
		node.pivot_offset = node.size * 0.5
		node.rotation = 0.0
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node
