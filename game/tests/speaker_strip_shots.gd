extends SceneTree
## Vitrine da faixa "o jogo fala" nos estados novos, no lugar em que o jogo a põe (8, 86). NÃO é teste.
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/speaker_strip_shots.gd
## PNGs em build/screenshots/speaker_strip/ (2x, como as fotos-alvo, sobre o quarto). Prancha alvo x jogo: py -I build/missoes_jogo/prancha_faixa.py

const OUT := "res://../build/screenshots/speaker_strip/"


func _initialize() -> void:
	_run.call_deferred()


## Os estados, com os dados das fotos-alvo (16 e 17) e dos casos do contrato.
static func states() -> Dictionary:
	var art: GDScript = load("res://scripts/ui/quest_art.gd")
	var look: Dictionary = art.call("look", "bloblo")
	var vovo := {"key": "bloblo", "tag": "Vovó", "tint": look.tint, "bust": art.call("person", "bloblo")}
	var carrot: Texture2D = art.call("item", "carrot")
	var paid: Array = art.call("prizes", {"coins": 15}, 1)
	var many: Array = art.call("prizes", {"coins": 65, "items": {"bolt": 2, "carrot": 3, "egg": 1}}, 2)
	var lais := {"key": "lais", "tag": "Laís", "tint": art.call("look", "lais").tint, "bust": art.call("person", "lais")}
	var merchant := {"key": "merchant", "tag": "Feirante", "tint": art.call("look", "merchant").tint, "bust": art.call("person", "merchant")}
	return {
		"feirante_duas_linhas": merchant.merged({"text": "Entregar o pedido especial", "prizes": paid, "btn": "go", "btn_text": "Ir"}),
		"feirante_caixa": merchant.merged({"text": "Mandar a primeira caixa", "prizes": paid, "btn": "go", "btn_text": "Ir"}),
		"16_faixa_pedido": vovo.merged({"text": "Colher cenouras", "pips": carrot, "have": 1, "need": 4, "prizes": paid,
			"btn": "", "btn_text": ""}),
		"17_faixa_pronta": vovo.merged({"text": "Completou!", "gold": true, "prizes": paid, "btn": "claim", "btn_text": "Pegar"}),
		"varias_prontas": lais.merged({"text": "3 prontas!", "gold": true, "many": true, "prizes": many, "btn": "claim",
			"btn_text": "Pegar tudo"}),
		"fim_capitulo": lais.merged({"text": "Fim do capítulo!", "gold": true, "btn": "open", "btn_text": "Abrir"}),
		"pedido_ir": vovo.merged({"text": "Colher cenouras", "pips": carrot, "have": 1, "need": 4, "prizes": paid,
			"btn": "go", "btn_text": "Ir"}),
		"conta_grande": vovo.merged({"text": "Colher cenouras", "pips": carrot, "have": 3, "need": 8, "prizes": paid,
			"btn": "go", "btn_text": "Ir"}),
		"passos": vovo.merged({"text": "Conhecer a mata", "pips": [{"icon": carrot, "done": true},
			{"icon": art.call("item", "wheat"), "done": false}, {"icon": art.call("item", "milk"), "done": false}], "prizes": many,
			"btn": "give", "btn_text": "Dar"}),
		"frase_comprida": lais.merged({"text": "Dar uma refeição com ovo na fase Filhotinho", "pips": carrot, "have": 0, "need": 2,
			"prizes": paid, "btn": "help", "btn_text": "Ver"}),
		"novidade": {"key": "news", "text": "A Praça abriu!", "picture": load("res://assets/sprites/ui/missions/open_praca.png"),
			"btn": "go", "btn_text": "Ir"},
		"presente": {"key": "gift", "text": "É para o Tiro!", "picture": art.call("item", "stick_chew"), "btn": "give", "btn_text": "Dar"},
		"tiro_hoje": {"key": "tiro", "tag": "Hoje", "text": "Colher cenouras", "pips": carrot, "have": 1, "need": 4,
			"prizes": art.call("prizes", {"coins": 20}), "btn": "go", "btn_text": "Ir"},
	}


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.get_node("GameState").call("reset")
	root.get_node("GameState").call("dev_set_phase", "puppy")
	var folder := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(folder)
	var view := SubViewport.new()
	view.size = Vector2i(720, 400)
	view.size_2d_override = Vector2i(360, 200)
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(view)
	var back := TextureRect.new()
	back.texture = load("res://assets/sprites/ui/home/home_room.png")
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.size = Vector2(360.0, 200.0)
	view.add_child(back)
	var strip: Control = load("res://scripts/ui/speaker_strip.gd").new()
	# A faixa mexe na própria posição (entrada, tremida): quem a põe no lugar é o pai, como o `NextStep`.
	var place := Control.new()
	place.position = Vector2(8.0, 86.0)
	view.add_child(place)
	place.add_child(strip)
	var all := states()
	for id: String in all:
		# Parado no estado final (brilho e laços fora), e a dourada também em movimento.
		for moving: bool in ([false, true] if bool(all[id].get("gold", false)) else [false]):
			load("res://scripts/ui/motion.gd").set("reduced", not moving)
			strip.call("reset")
			strip.call("set_content", all[id])
			await create_timer(1.9 if moving else 0.15).timeout
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png(folder + id + ("_vivo" if moving else "") + ".png")
	print("vitrine pronta")
	quit()
