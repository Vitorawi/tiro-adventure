extends SceneTree
## Álbum: a trava das fotos antes da aula (`lais_photo`), as páginas e a caixinha de cada uma. Só regra, sem tela.

var state: Node
var db: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(60).timeout.connect(func() -> void:
		print("ALBUM LOCK TEST: TIMEOUT")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Trava do Álbum: " + message)


## Save novo, com a caixinha aberta e a foto da chegada tirada pela história.
func fresh() -> void:
	state.reset()
	state.dev_reset_album()
	state.progress.stats["arrival_box"] = 1
	var keys: Array[String] = ["intro"]
	state.mark_seen(keys)


func reach_photo_step() -> void:
	for id: String in db.quests:
		var quest: Dictionary = db.quests[id]
		if quest.get("kind", "") == "main" and (int(quest.chapter) < 2 or (int(quest.chapter) == 2 and int(quest.order) < int(db.quests.lais_photo.order))):
			state.dev_complete_quest(id)


func reload() -> void:
	state.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	check(db.album_problems().is_empty(), "álbum válido: " + str(db.album_problems()))
	_lock()
	_old_saves()
	_pages()
	print("ALBUM LOCK TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _lock() -> void:
	fresh()
	check(state.album.has_photo("h_arrival"), "a chegada tira a primeira foto")
	state._take_photo("f_bath")
	check(not state.album_unlocked() and not state.album_available(), "começo: Álbum ainda não existe")
	for id: String in ["h_arrival", "f_bath"]:
		check(state.open_photo_card(id) != "" and state.photo_rarity(id) == 0 and state.photo_sealed(id) == 1, "antes da missão %s não se revela" % id)
	check(state.welcome_ready_lines().all(func(line: Dictionary) -> bool: return line.kind != "photo"), "boas-vindas calada antes da missão")
	reach_photo_step()
	if not state.album.has_photo("f_bath"): state._take_photo("f_bath")
	check(state.quest_unlocked("lais_photo") and state.album_available(), "a missão da foto abre o Álbum")
	check(not state.album_unlocked() and state.open_photo_card_error("f_bath") != "", "na aula, outra foto continua trancada")
	check(state.open_photo_card("h_arrival") == "" and state.photo_rarity("h_arrival") == 1, "a da chegada se revela (1 estrela)")
	check(state.open_photo_card_error("f_bath") != "", "as outras esperam a aula acabar")
	reload()
	check(not state.album_unlocked() and state.open_photo_card_error("f_bath") != "", "recarregar no meio da aula mantém a trava")
	state.finish_album_tutorial()
	check(state.progress.claimed_quests.has("lais_photo"), "o fim da aula cumpre a missão")
	check(state.album_unlocked() and state.open_photo_card("f_bath") == "", "depois dela as outras se revelam")


func _old_saves() -> void:
	# Quem já tinha aberto outra foto antes da missão (o bug antigo) não fica preso.
	fresh()
	state._take_photo("f_bath")
	state._take_photo("h_growth_puppy")
	state.dev_take_photo("f_bath", 2)
	check(state.album_unlocked() and state.open_photo_card_error("h_growth_puppy") == "", "outra foto já aberta: livre")
	check(state.open_photo_card_error("h_arrival") == "", "e a da chegada também se revela")
	# Quem já recebeu a missão, ou nem tem a foto da chegada.
	fresh()
	state._take_photo("f_bath")
	state.progress.claimed_quests["lais_photo"] = true
	check(state.open_photo_card_error("f_bath") == "", "missão recebida: livre")
	fresh()
	state.dev_reset_album()
	state._take_photo("f_bath")
	check(state.open_photo_card_error("f_bath") == "", "sem a foto da chegada: livre")
	# Nada se perde: estrelas, versão mostrada e capa de antes continuam.
	fresh()
	state.dev_take_photo("h_arrival", 3)
	state.set_photo_variant("h_arrival", 2)
	state.feature_photo("h_arrival")
	var old: Dictionary = state.to_dict()
	old.album.merge({"hints": {"s_begging": 1}, "lupa_day": "2025-01-01", "lupas_used": 1}, true)
	state.from_dict(JSON.parse_string(JSON.stringify(old)))
	check(state.photo_rarity("h_arrival") == 3 and state.photo_shown_rarity("h_arrival") == 2 and state.featured_photos() == ["h_arrival"], "save com lupas antigas carrega igual")


func _pages() -> void:
	fresh()
	var pages: Array = state.album_pages()
	check(pages.size() == 11, "onze páginas")
	var total := 0
	for page: Dictionary in pages: total += (page.photos as Array).size()
	var hidden: int = db.album.photos.filter(func(photo: Dictionary) -> bool: return state.secret_hidden(str(photo.id))).size()
	check(total == db.album.photos.size() - hidden, "todas as fotos têm página (menos a do peixe dourado, desligado por enquanto)")
	check(state.album_page_open(0) and not state.album_page_open(1), "começo: só a primeira página")
	state.growth.phase = "puppy"
	check(state.album_page_open(1) and not state.album_page_open(4), "Filhotinho abre o Sítio")
	state._take_photo("h_first_walk")
	check(state.album_page_open(4), "foto tirada abre a página dela")
	var first: Array = pages[0].photos
	state.finish_album_tutorial()
	state.coins = 0
	for i in first.size() - 1: state.dev_take_photo(str(first[i]), 1)
	check(not state.album_page_full(0) and state.claim_album_page(0) != "" and state.album_gifts().is_empty(), "faltando uma, a caixinha não abre")
	if not state.album.has_photo(str(first[-1])): state._take_photo(str(first[-1]))
	check(not state.album_page_full(0), "foto ainda não revelada não conta")
	state.dev_take_photo(str(first[-1]), 1)
	check(state.album_page_full(0) and state.album_gifts() == [0] and state.coins == 0, "página cheia espera o toque")
	check(state.claim_album_page(0) == "" and state.coins == int(state.album_page_rewards().coins), "a caixinha paga")
	var coins: int = state.coins
	check(state.claim_album_page(0) != "" and state.coins == coins, "uma vez só")
	reload()
	check(state.album_page_paid(0) and state.claim_album_page(0) != "" and state.coins == coins, "recarregar não paga de novo")
	# O que falta, em palavras curtas, para toda foto.
	for entry: Dictionary in db.album.photos:
		var hint: Dictionary = state.photo_hint(str(entry.id))
		check(str(hint.todo) != "" and str(hint.text) != "" and str(hint.who) in ["lais", "bloblo", "nina"], str(entry.id) + " diz o que falta")
