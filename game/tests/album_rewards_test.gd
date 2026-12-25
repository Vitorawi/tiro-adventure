extends SceneTree
## Prêmios de coleção do Álbum (foto completa, 5/15/30 raras, primeira holográfica): pagos uma vez, recibo quando não
## cabem e festa dentro do próprio Álbum (nenhum cartão depois). A caixinha das páginas está no `album_lock_test`.
##   godot --headless --path game -s res://tests/album_rewards_test.gd

var state: Node
var db: Node
var main: Control
var failures := 0
var milestones: Array = []
var all_photos: Array = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(120).timeout.connect(func() -> void:
		print("ALBUM REWARDS TEST: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Recompensas do álbum: " + message)


func _fresh() -> void:
	state.reset()
	state.progress.seen["intro"] = true
	state.dev_reset_album()
	state.coins = 0
	milestones.clear()


func _reload() -> void:
	state.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))


func _kinds(kind: String) -> Array:
	return milestones.filter(func(m: Array) -> bool: return m[0] == kind).map(func(m: Array) -> String: return str(m[1]))


func _story(count: int) -> Array:
	var result: Array = []
	for entry: Dictionary in all_photos:
		if str(entry.section) == "story" and str(entry.id) != "h_arrival":
			result.append(entry)
			if result.size() == count: break
	return result


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	root.get_node("Events").album_milestone.connect(func(kind: String, key: String) -> void: milestones.append([kind, key]))
	all_photos = db.album.photos.duplicate()
	_fresh()

	# Dados
	var rewards: Dictionary = db.album.cards.rewards
	check(int(rewards.page.coins) == 35 and int(rewards.styles.coins) == 25 and int(rewards.holo_first.coins) == 100, "tabela do desenho")
	check(int(rewards.rare["5"].coins) == 40 and int(rewards.rare["15"].coins) == 80 and int(rewards.rare["30"].coins) == 150, "marcos de Raras")

	var pair := _story(2)
	db.album.photos = pair
	var a := str(pair[0].id)
	var b := str(pair[1].id)

	# 2. Quatro versões de uma foto + primeira Holográfica
	_fresh()
	state.dev_take_photo(a, 1)
	state.dev_take_photo(a, 2)
	state.dev_take_photo(a, 3)
	check(_kinds("styles").is_empty() and _kinds("holo").is_empty(), "três versões não pagam")
	state.dev_take_photo(a, 4)
	check(_kinds("styles") == [a] and _kinds("holo") == ["first"], "quatro versões e a primeira Holográfica pagam")
	check(state.coins == 25 + 100, "25 + 100 moedas (sem seção: a outra carta está fechada)")
	state.dev_take_photo(a, 4)
	state.dev_take_photo(b, 4)
	state.dev_take_photo(b, 1)
	check(_kinds("holo") == ["first"] and _kinds("styles") == [a, b], "outra Holográfica não paga a primeira de novo; a Holográfica completa as versões de baixo")
	var before: int = state.coins
	_reload()
	state._check_album_rewards()
	check(_kinds("styles") == [a, b] and state.coins == before, "recarregar não repaga")

	# 3. Marcos de 5/15/30 fotos Raras+
	db.album.photos = all_photos
	_fresh()
	var opened := 0
	for entry: Dictionary in all_photos:
		state.dev_take_photo(str(entry.id), 3)
		opened += 1
		if opened == 4: check(_kinds("rare").is_empty(), "4 Raras ainda não pagam")
		if opened == 5: check(_kinds("rare") == ["5"], "5 Raras pagam o primeiro marco")
		if opened == 14: check(_kinds("rare") == ["5"], "14 Raras não pagam o segundo")
		if opened == 15: check(_kinds("rare") == ["5", "15"], "15 Raras pagam o segundo")
		if opened == 30: break
	check(_kinds("rare") == ["5", "15", "30"], "30 Raras pagam o terceiro")
	state.dev_take_photo(str(all_photos[0].id), 4)
	state.dev_take_photo(str(all_photos[1].id), 4)
	check(_kinds("holo") == ["first"] and _kinds("rare") == ["5", "15", "30"], "Holográfica paga uma vez; Raras não repetem")
	_reload()
	state._check_album_rewards()
	check(_kinds("holo") == ["first"] and _kinds("rare").size() == 3, "recarregar não repaga os marcos")
	# 4. Itens que não cabem viram recibo
	db.album.photos = pair
	_fresh()
	state.unlimited_storage = false
	state.progress.owned["fridge"] = true
	for upgrade: String in ["fridge_2", "fridge_3", "fridge_4", "fridge_5"]: state.progress.owned.erase(upgrade)
	state.economy.storage_floor.clear()
	state.inventory.counts.clear()
	state.inventory.add("egg", 24)
	var saved_reward: Dictionary = (db.album.cards.rewards.holo_first as Dictionary).duplicate(true)
	db.album.cards.rewards.holo_first = {"coins": 10, "items": {"carrot_snack": 2}}
	state.dev_take_photo(a, 4)
	check(_kinds("holo") == ["first"] and state.coins == 10 + 25, "moedas entram mesmo sem espaço (prêmio + as 4 versões)")
	check(state.economy.pending.has("album:holo:first") and int(state.pending_reward_total()) == 2, "itens esperam em 'Presentes para guardar'")
	check(str(state.economy.pending["album:holo:first"].label) == "Álbum de fotos", "recibo diz de onde veio")
	db.album.cards.rewards.holo_first = saved_reward
	state.dev_take_photo(b, 4)
	check(_kinds("holo") == ["first"], "o recibo não é repetido")

	# 5. A festa é no Álbum: nenhum cartão entra na fila da casca.
	db.album.photos = all_photos
	_fresh()
	state.finish_album_tutorial()
	state.finish_album_stars()
	state.dev_take_photo("h_arrival", 3)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.get("_modal_queue").clear()
	for key in ["_welcome", "_celebration", "_walk_result", "_growth_ceremony"]: (main.get(key) as CanvasLayer).hide()
	var book: Control = load("res://scripts/ui/album_book.gd").call("open", "h_arrival")
	await process_frame
	await process_frame
	var cost: Dictionary = state.upgrade_cost("h_arrival")
	for item: String in cost.items: state.inventory.add(item, int(cost.items[item]))
	state.coins = int(cost.coins)
	var card: Control = book.get("card")
	card.call("_upgrade")
	for i in 200:
		await create_timer(0.05).timeout
		if book.find_child("Loot", true, false) != null: break
	check(state.photo_rarity("h_arrival") == 4 and state.coins == 125, "Melhorar completa a foto e paga 25 + 100: %d" % state.coins)
	check(book.find_child("Loot", true, false) != null, "as moedas aparecem no Álbum")
	check(main.get("_modal_queue").is_empty() and not (main.get("_celebration") as CanvasLayer).visible, "sem cartão de festa por cima")
	print("ALBUM REWARDS TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures > 0 else 0)
