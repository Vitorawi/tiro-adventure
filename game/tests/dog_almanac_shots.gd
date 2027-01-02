extends "res://tests/screen_map_shots.gd"
## Almanaque do Tiro: fotografa todo lugar do jogo em que ele aparece, numa fase. NÃO é teste.
## xvfb-run -a godot --path game --resolution 360x780 --fixed-fps 60 -s res://tests/dog_almanac_shots.gd -- --fase=puppy|teething [--only=a,b] [--part=1/3]
## Sai em build/screenshots/almanaque/<fase>/; a página é montada por tools/tiro_almanaque.py (a lista de lugares, o estilo e o texto moram lá).
## Lugar novo com o Tiro: uma linha em `_mine()` e uma em LUGARES do tools/tiro_almanaque.py.

const FROM_MAP := ["aba_tiro", "aba_mapa_casa", "aba_mapa_sitio", "aba_mapa_vale", "aba_missoes", "crescimento", "dia_e_noite", "caderninho", "album",
	"caminho_quintal", "conversa", "fogao", "fogao_inventar", "fogao_habilidades", "roda_comida", "roda_banho", "bolinha_jogo", "aula_truque", "show_truques",
	"palco_truques", "lagoa_mapa", "almoco", "cerimonia", "caderneta", "cartao_capitulo"]


func _phase() -> String:
	return _arg("fase", "puppy")


func _setup() -> void:
	await super()
	state.call("dev_set_phase", _phase())
	await wait(0.3)


func _arg(name: String, fallback: String) -> String:
	return "almanaque/" + _phase() if name == "out" else super(name, fallback)


func _cases() -> Dictionary:
	var all := super()
	var out := {}
	for id: String in FROM_MAP:
		out[id] = all[id]
	out.merge(_mine(), true)
	var part := _arg("part", "1/1").split("/")
	var keys := out.keys()
	for i in keys.size():
		if i % int(part[1]) != int(part[0]) - 1:
			out.erase(keys[i])
	return out


func _care(action: Callable, seconds: float) -> Callable:
	return func() -> void:
		main.call("show_screen", &"pet")
		await wait(0.8)
		action.call()
		await wait(seconds)


## Começa uma brincadeira do quintal e passa da tela de preparo.
func _yard(kind: String) -> void:
	print("  ", kind, ": ", state.call("yard_error", kind))
	ui("yard_play").call("start", kind)
	await wait(0.8)
	var game: Node = (load(UI + "yard_play.gd") as GDScript).get("current")
	if game != null and game.has_method("skip_start"):
		game.call("skip_start")
	await wait(1.0)


func _mine() -> Dictionary:
	return {
		"aula_truque": func() -> void:
			state.call("dev_lesson_ready", "sit")
			ui("trick_lesson").call("open", main, "sit")
			await wait(4.0),
		"show_truques": func() -> void:
			state.call("dev_show_ready", 2)
			ui("trick_lesson").call("open_show", main, 0)
			await wait(3.0),
		"comer": _care(func() -> void:
			state.get("dog").needs["hunger"] = 30.0
			state.get("inventory").call("add", "carrot_mash", 1)
			state.call("feed", "carrot_mash"), 0.2),
		"banho": _care(func() -> void: state.call("bathe"), 0.2),
		"brincar_home": _care(func() -> void: state.call("play"), 0.2),
		"carinho": _care(func() -> void: state.call("pet"), 0.1),
		"dormindo": _care(func() -> void: state.call("set_sleeping", true), 1.0),
		"praca": func() -> void:
			state.call("dev_unlock_everything")
			state.call("dev_set_phase", _phase())
			state.call("_mark_all_seen")
			await _travel("park")
			await wait(2.5),
		"chuva_jogo": func() -> void:
			state.call("dev_rain_ready", 1)
			await _yard("catch")
			await wait(2.0),
		"corrida_jogo": func() -> void:
			state.call("dev_run_ready", 1)
			await _yard("run")
			await wait(2.0),
		"pega_no_ar": func() -> void:
			state.get("growth").delivered["puppy"] = {"stick_chew": 1}
			await _yard("air"),
		"menu_nina": func() -> void:
			await _travel("farm")
			ui("trick_ui").call("open_nina"),
		"treino_nina": func() -> void:
			state.call("dev_unlock_everything")
			state.call("_mark_all_seen")
			state.call("dev_set_phase", _phase())
			state.get("progress").tricks.clear()
			print("  treino: ", state.call("learn_trick_error", "talk"))
			main.call("show_screen", &"pet")
			ui("trick_ui").call("start", "talk"),
		"copinhos": func() -> void:
			state.get("inventory").call("add", "carrot_snack", 2)
			state.call("dev_content_day", 9)
			main.call("show_screen", &"pet")
			var game: Control = (load(UI + "hide_seek_ui.gd") as GDScript).new()
			events.sheet_requested.emit("Esconde-esconde", game)
			print("  copinhos: ", game.call("start", "carrot_snack"))
			await wait(0.4),
		"lagoa_pesca": func() -> void:
			state.call("dev_week_goto", 3)
			state.call("dev_week_hour", 14)
			state.call("dev_content_day", 6)
			await (super._cases()["lagoa_mapa"] as Callable).call()
			await wait(3.0)
			var game: Control = (load(UI + "lake_game.gd") as GDScript).get("current")
			for target: String in ["fish:fish_lambari", "go"]:
				var spots: Dictionary = game.get("map").get("spots")
				if not spots.has(target):
					print("  lagoa sem ", target, " em ", spots.keys())
					return
				var at: Vector2 = game.call("to_screen", (spots[target] as Rect2).get_center())
				for down: bool in [true, false]:
					var touch := InputEventScreenTouch.new()
					touch.position = at
					touch.pressed = down
					root.push_input(touch, true)
					await wait(0.12)
				await wait(2.0),
		"cozinhar_junto_jogo": func() -> void:
			await (super._cases()["cozinhar_junto"] as Callable).call()
			await wait(0.8)
			_press("CookButton")
			await wait(1.5),
		"cerimonia": func() -> void:
			state.call("dev_set_phase", "newborn" if _phase() == "puppy" else "puppy")
			state.call("dev_complete_growth_reqs")
			main.set("_modal_queue", [] as Array[Callable])
			state.call("grow")
			main.set("_modal_queue", [] as Array[Callable])
			main.get("_growth_ceremony").call("open", _phase())
			await wait(12.0),
		"passeios_menu": func() -> void: await open("passeios"),
		"passeio_plataforma": func() -> void:
			state.call("dev_leash_ready", "park_loop")
			ui("leash_walk").call("start", "park_loop"),
		"passeio_antigo": func() -> void:
			state.call("dev_leash_ready", "sunset_walk")
			ui("leash_walk").call("start", "sunset_walk"),
		"passeando_home": func() -> void:
			state.call("dev_leash_ready", "park_loop")
			state.call("start_walk", "park_loop")
			main.call("show_screen", &"pet"),
		"caderno_tiro": func() -> void: ui("pet_notebook").call("open", "tiro:paladar"),
		"caderno_passeios": func() -> void: ui("pet_notebook").call("open", "place:passeios"),
		"loja_roupas": func() -> void:
			state.call("dev_unlock_everything")
			state.call("dev_set_phase", _phase())
			state.call("_mark_all_seen")
			state.get("progress").set("coins", 900)
			main.call("show_screen", &"pet")
			await wait(0.4)
			(load(UI + "buy_shop.gd") as GDScript).call("open_shop", "petshop"),
	}
