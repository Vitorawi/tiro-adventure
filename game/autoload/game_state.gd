extends Node
## Estado global do jogador (autoload "GameState").
##
## Única fonte da verdade para dados que sobrevivem entre cenas e sessões,
## e ponto de entrada das ações do jogo (alimentar, plantar, cozinhar, comprar,
## entregar pedidos, concluir missões...). Toda ação valida, altera e emite
## Events.state_changed (o SaveManager salva sozinho).
## Não acessa disco: o SaveManager usa to_dict()/from_dict().
## Regras numéricas e conteúdo vêm do Database (game/data/*.json).
##
## Convenção das ações: devolvem "" quando deu certo ou o motivo da falha
## (texto pronto para toast). Cada ação tem um *_error() que a UI usa para
## desabilitar botões com o mesmo motivo.

var dog := DogState.new()
var inventory := Inventory.new()
var stations: Dictionary = {}  # station_id -> StationState
var animals: Dictionary = {}  # variedade -> quantidade comprada
## Canteiros: crop, planted_at e ready_at (Unix). Quantidade em config "farm.plots".
var plots: Array[Dictionary] = []
## Terrenos comprados (em ordem fixa). Só valem depois da escritura do sítio ("farm").
var unlocked_plots: int = 0
var coins: int = 0
## Identidade deste jogo: nasce com ele, vai no save e é a mesma em qualquer aparelho (nuvem e histórico).
var game_id := ""
## Quem quer saber dos contadores que andam (Cloud). Vazio = ninguém; não entra no save.
var count_tap := Callable()
## Quem quer saber de cada partida, missão e capítulo (Cloud). Vazio = ninguém; não entra no save.
var play_tap := Callable()
## Segundos de jogo de verdade deste jogo (com a pessoa mexendo). Quem soma é a Cloud; vai no save como campo a mais.
var played_s := 0.0
## Quando saiu o último aviso de retirada parcial (não salvo): avisos seguidos viram um só.
var _partial_notice_at := -100000
## Último recolhimento de coletas da Natureza (não salvo): alimenta a animação de recolher.
var last_gain: Dictionary = {}
var last_coins: int = 0
var xp: int = 0
var level: int = 1
## Atributos, aquisições, missões, coleção, contadores e rota em andamento.
var progress := ProgressionState.new()
## Desejos do Tiro (até três espaços).
var wishes := WishState.new()
var finds := FindState.new()
## Passeio em andamento (o Tiro sai de casa).
var walk_state := WalkState.new()
var friend_state := FriendState.new()
## Praça e mata: coragem (marcas), caminhos, Passear junto.
var park := ParkState.new()
## Obras comunitárias (contribuições persistentes; catálogo em Database.projects).
var projects := ProjectState.new()
var growth := GrowthState.new()
## Pesca na lagoa: varas, iscas, recordes e a partida em andamento (plano docs/plans/pesca).
var fishing := FishingState.new()
var week := WeekState.new()
var _yard_round: Dictionary = {}
var _yard_pick := {}              # brincadeira -> nível da fase tocada por último (só na sessão)
var _yard_serial := 0
## Refeição guardada (Deixar pronto) sendo comida: período e dia do jogo (só dentro de `_eat_stored`).
var _forced_meal: String = ""
## Pista de receita contada na conversa aberta agora (por personagem; não vai no save): a conversa mostra no lugar de um aviso.
var _talk_hints: Dictionary = {}
var _forced_day: int = 0
## Álbum de recordações: fotos tiradas e janelas de eventos (etapa 13 do plano Tiro).
var album := AlbumState.new()
var album_world: String = "house"
## Rodada do esconde-esconde em andamento (só em memória: o petisco já foi gasto).
var hide_pending := false
var album_sleep_spot: String:
	get: return album.sleep_spot
	set(value): album.sleep_spot = value
var album_water_drag: bool = false
## Economia protegida: revisão, piso legado de capacidade, presentes a guardar e recompensas já pagas.
var economy := EconomyState.new()
## O que o Caderno do Tiro já conhece e já mostrou.
var notebook := NotebookState.new()
## Prêmios que esperam o toque (missões, Hoje, caixinha...) e novidades por anunciar ("chapter:N", "step:<passo>" ou
## chave de `news.text`).
var prizes := PrizeQueue.new()
var news: Array[String] = []
var _news_signature := ""
var _news_muted := false  # atalhos DEV: o que abrir com eles já nasce visto, sem novidade
var _dev_instant := 0  # > 0 dentro do atalho que conclui missões: tudo o que completar ali paga na hora
var _just_completed: Array[String] = []  # passos completados desde o começo da chamada de fora de `_changed`
var _changed_depth := 0
var _week_story_clock := ""
## Metade do dia (dia local:período) em que o aviso de fome já foi dado (só na sessão; vazio = ainda não olhou).
var _hunger_key := ""
## DEV/testes: desliga a Barriga no relógio para provar o modelo antigo (queda por hora). Não é salvo; `reset()` religa.
var _dev_belly_off := false


func _ready() -> void:
	# Desejos novos aparecem com o tempo, mesmo sem nenhuma ação do jogador.
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(func() -> void:
		var perf_tick := PerfRecorder.begin()
		var week_changed := update_week()
		var changed_wishes := update_wishes()
		# A volta do passeio não depende de nenhuma tela aberta: o tick liquida a viagem vencida.
		return_due_walk()
		_auto_store_baggage()
		changed_wishes = _recover_projects() or changed_wishes
		var finds_changed := update_finds()
		if sync_friend_window() or finds_changed or changed_wishes or week_changed:
			_changed()
		PerfRecorder.end("game_state.tick", perf_tick))
	add_child(timer)


func now() -> float:
	return Time.get_unix_time_from_system()


## Soma ao contador e grava a primeira vez (alimenta o "Ritmo" do painel DEV).
func _count(key: String, amount: int = 1) -> void:
	if count_tap.is_valid():
		count_tap.call(key, amount)
	if progress.stat(key) == 0 and amount > 0 and not progress.firsts.has(key):
		progress.firsts[key] = now()
	progress.count(key, amount)
	_count_week_challenge(key, amount)
	_count_week_routine(key, amount)
	PersonalityRules.record(growth, key, amount, routine_period("daily"))

## Conta ao histórico o porquê de uma mudança que nenhum contador do jogo explica (não vira contador nem vai no save).
func _tell(key: String) -> void:
	if count_tap.is_valid():
		count_tap.call(key, 1)


## Conta ao histórico uma partida de minijogo: `open` ao começar, `end` com o resultado, `quit` se a pessoa desistiu.
## `what` = o jogo ("bolinha") ou o jogo e o que se jogou ("passeio:park_loop"). Minijogo novo: só chamar isto.
func note_play(phase: String, what: String, data: Dictionary = {}) -> void:
	if play_tap.is_valid():
		play_tap.call(phase, what, data)


## Os nomes das brincadeiras do quintal no histórico.
const YARD_NAMES := {"ball": "bolinha", "catch": "chuva", "run": "corrida", "air": "pega_no_ar", "hide": "esconde"}


func _note_yard(phase: String, kind: String, level: int, result: Dictionary = {}) -> void:
	var data := {}
	if level > 0:
		data["nivel"] = level
	if phase == "end":
		data["pontos"] = int(result.get("score", 0))
		if result.has("paws"):
			data["estrelas"] = int(result.paws)
			data["objetivo"] = str((result.get("goal", {}) as Dictionary).get("name", ""))
			data["feito"] = int(result.get("goal_have", 0))
			data["novas"] = maxi(0, int(result.get("stars", 0)) - int(result.get("stars_before", 0)))
			data["recorde"] = int(bool(result.get("new_record", false)))
			data["subiu"] = int(bool(result.get("level_up", false)))
		if result.has("duo"):
			data["amigo"] = str(result.duo)
	note_play(phase, str(YARD_NAMES.get(kind, kind)), data)


## Missão feita: quanto tempo ela ficou aberta (`aberta`, de relógio) e quanto disso foi jogando (`jogo`).
func _note_mission(id: String, chapter: int) -> void:
	if not play_tap.is_valid():
		return
	var quest: Dictionary = Database.quests[id]
	var data := {"cap": chapter, "tipo": str(quest.get("kind", "side")), "quem": str(quest.get("npc", "")), "t": int(played_s)}
	if quest.has("shared_with"):
		data["junto"] = str(quest.shared_with)
	for line: String in progress.steps:
		var step: Dictionary = progress.steps[line]
		if str(step.get("quest", "")) == id and step.has("at"):
			data["aberta"] = maxi(0, int(now()) - int(step.at))
			data["jogo"] = maxi(0, int(played_s) - int(step.get("t", 0)))
	note_play("mission", id, data)


## Capítulo fechado: o retrato do jogo naquele momento (a diferença entre dois capítulos é o que se fez num deles).
func _note_chapter(chapter: int) -> void:
	if not play_tap.is_valid():
		return
	var done := {}
	for key: String in progress.stats:
		var parts := key.split(":")
		if parts.size() == 1 or (parts.size() == 2 and parts[0] in ["harvest", "produce", "feed"]):
			done[key] = progress.stat(key)
	note_play("chapter", str(chapter), {"cap": chapter, "t": int(played_s), "moedas": coins, "fase": growth.phase, "feito": done})


static func _new_game_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


func reset() -> void:
	game_id = _new_game_id()
	played_s = 0.0
	_week_story_clock = ""
	_hunger_key = ""
	_dev_belly_off = false
	_yard_round.clear()
	_yard_pick.clear()
	_trick_lesson.clear()
	_trick_show.clear()
	_dev_show_open = false
	_dev_lesson_open = false
	_dev_moment_offset = 0.0
	hide_pending = false
	album_world = "house"
	album_sleep_spot = ""
	album_water_drag = false
	prizes = PrizeQueue.new()
	news.clear()
	_news_signature = ""
	_news_muted = false
	_just_completed.clear()
	dog = DogState.new()
	dog.setup(now())
	inventory = Inventory.new()
	notebook = NotebookState.new()
	inventory.met = notebook.met
	var start_items: Dictionary = Database.start.get("inventory", {})
	for id: String in start_items:
		inventory.add(id, int(start_items[id]))
	stations = {}
	animals = {}
	_ensure_stations()
	plots = []
	unlocked_plots = int(Database.farm.get("initial_plots", 3))
	_ensure_plots()
	coins = int(Database.start.get("coins", 0))
	xp = 0
	level = 1
	progress = ProgressionState.new()
	progress.setup()
	progress.started_at = now()
	wishes = WishState.new()
	finds = FindState.new()
	walk_state = WalkState.new()
	friend_state = FriendState.new()
	park = ParkState.new()
	projects = ProjectState.new()
	growth = GrowthState.new()
	growth.reset()
	fishing = FishingState.new()
	week = WeekState.new()
	week.started_day = week_day_number()
	week.high_day = week.started_day
	_anchor_arrival()
	_week_init_settle()
	growth.firsts["care_actions_v1"] = true
	album = AlbumState.new()
	album.reset()
	growth.taste_seed = maxi(1, randi())
	growth.phase_since = now()
	growth.phase_stats = progress.stats.duplicate(true)
	economy = EconomyState.new()
	economy.reset()
	_mark_all_seen()
	_changed()


# --- Faro do Tiro ---------------------------------------------------------

## A missão garante o item que falta em cada mundo acessível, inclusive em saves antigos.
func _quest_find_item(world: String) -> String:
	var def: Dictionary = Database.finds.worlds.get(world, {}).get("quest_find", {})
	if def.is_empty() or not quest_unlocked(str(def.quest)):
		return ""
	if requirement_error(Database.worlds.get(world, {}).get("requirements", {})) != "":
		return ""
	var item := str(def.item)
	return item if inventory.count(item) == 0 else ""


## Só um achado pendente por mundo, mesmo após dias fora. A semente pertence ao montinho,
## separada do próximo horário, e não muda ao avançar tempo ou recarregar.
func update_finds() -> bool:
	var changed := false
	var period := moment_period()
	if finds.bonus_period != period:
		finds.bonus_period = period
		finds.bonus_used = 0
		changed = true
	for world: String in Database.finds.get("worlds", {}):
		var def: Dictionary = Database.finds.worlds[world]
		var quest_item := _quest_find_item(world)
		if quest_item == "" and requirement_error(def.get("requirements", {})) != "":
			continue
		# O primeiro montinho espera a missão que ensina o faro; com ela aberta, ele aparece na hora.
		var teach := str(def.get("teach", ""))
		var teaching := teach != "" and not progress.claimed_quests.has(teach) and quest_unlocked(teach)
		if not finds.worlds.has(world):
			finds.worlds[world] = {"next_at": now() + float(Database.finds.settings.first_delay), "pending": 0, "spot": 0, "dug": 0, "seed": 0}
			changed = true
		var entry: Dictionary = finds.worlds[world]
		if int(entry.pending) >= mini(1, int(def.get("max_pending", 1))): continue
		if teach != "" and not teaching and int(entry.dug) == 0 and not progress.claimed_quests.has(teach): continue
		var bonus := quest_item == "" and not teaching and float(entry.next_at) > now() and int(entry.dug) > 0 and tiro_animated() and finds.bonus_used < int(Database.mood.animated.dig_extra_per_period) and requirement_error(Database.worlds.get(world, {}).get("requirements", {})) == ""
		if quest_item == "" and not teaching and float(entry.next_at) > now() and not bonus: continue
		var spots: Array = Database.room(str(Database.worlds.get(world, {}).get("room", world))).get("dig_spots", [])
		if spots.is_empty():
			continue
		if bonus: finds.bonus_used += 1
		entry.seed = int(entry.next_at) + (7919 * finds.bonus_used if bonus else 0)
		# Na missão que ensina, sempre o mesmo lugar: aberto, sem árvore nem placa por cima.
		entry.spot = int(def.get("teach_spot", 0)) % spots.size() if teaching else Loot.amount([0, spots.size() - 1], int(entry.seed))
		entry.pending = 1
		entry["animated_bonus"] = bonus
		if not bonus: entry.next_at = now() + float(def.interval)
		changed = true
	return changed

func find_reward(world: String) -> Dictionary:
	if not finds.worlds.has(world) or not Database.finds.worlds.has(world):
		return {}
	var entry: Dictionary = finds.worlds[world]
	var def: Dictionary = Database.finds.worlds[world]
	var guaranteed: Array = def.get("guaranteed", [])
	var reward: Dictionary = guaranteed[int(entry.dug)].duplicate(true) if int(entry.dug) < guaranteed.size() else Loot.roll(def.get("table", []), 1, int(entry.seed))
	var quest_item := _quest_find_item(world)
	if quest_item != "":
		var items: Dictionary = reward.get("items", {}).duplicate()
		items[quest_item] = maxi(1, int(items.get(quest_item, 0)))
		reward["items"] = items
	if _milk_tooth_due():
		var with_tooth: Dictionary = reward.get("items", {}).duplicate()
		with_tooth["milk_tooth"] = 1
		reward["items"] = with_tooth
	if _golden_worm_due(entry):
		var with_worm: Dictionary = reward.get("items", {}).duplicate()
		with_worm[str(secret_config().bait)] = 1
		reward["items"] = with_worm
	return reward


# --- Missão secreta da vovó: o Ensopado Dourado (F04b) ---------------------------------

func secret_config() -> Dictionary:
	return Database.meals.get("secret", {})


## A missão secreta existe só para quem fez toda a lista do Dentinhos e espera as patinhas (fase Filhotinho).
func secret_open() -> bool:
	return secret_active() and growth.phase == "puppy" and only_paws_left()


## Interruptor do pedido dourado (`config.json → meals.secret.active`). Desligado (Vitor, 01/01/2027), a minhoca, o peixe,
## o ensopado e a foto somem de todo lugar, menos para quem já tem: o que a pessoa ganhou continua valendo.
func secret_active() -> bool:
	return bool(secret_config().get("active", true))


## Coisa do pedido dourado que não deve aparecer: o pedido está desligado e a pessoa nunca teve aquilo.
func secret_hidden(id: String) -> bool:
	if secret_active():
		return false
	var config := secret_config()
	if id == str(config.get("bait", "")):
		return inventory.count(id) == 0 and progress.stat("find_item:" + id) == 0
	if id == str(config.get("fish", "")):
		return inventory.count(id) == 0 and progress.stat("fish:" + id) == 0 and inventory.count(str(config.bait)) == 0
	if id == str(config.get("stew", "")):
		return inventory.count(id) == 0 and progress.stat("produce:" + id) == 0 and inventory.count(str(config.fish)) == 0
	return id == "s_golden_fish" and not album.has_photo(id) and secret_hidden(str(config.fish))


## Patinhas extras já ganhas com o Ensopado Dourado nesta fase.
func secret_bonus_total() -> int:
	var total := 0
	for key: String in week.bonus_paws:
		total += int(week.bonus_paws[key])
	return total


## A minhoca gorda pode cair: missão aberta e ainda cabem patinhas extras.
func _golden_worm_context() -> bool:
	var config := secret_config()
	return not config.is_empty() and secret_open() and secret_bonus_total() < int(config.max_extra)


## Linha extra sob um objetivo de missão (só leitura). Hoje: o andamento da minhoca gorda.
func goal_note(goal: Dictionary) -> String:
	var config := secret_config()
	if config.is_empty() or str(goal.get("key", "")) != "find_item:%s" % str(config.bait):
		return ""
	if goal_value(goal) >= int(goal.get("target", 1)) or not _golden_worm_context():
		return ""
	var text := "Montinhos cavados: %d/%d" % [mini(int(week.worm_digs), int(config.worm_pity)), int(config.worm_pity)]
	var farm: Dictionary = finds.worlds.get("farm", {})
	if int(farm.get("pending", 0)) > 0:
		return text + " · tem um no Sítio!"
	if farm.has("next_at"):
		return text + " · próximo em " + TimeText.short(maxi(1, int(float(farm.next_at) - now())))
	return text


func _golden_worm_due(entry: Dictionary) -> bool:
	if not _golden_worm_context() or inventory.count(str(secret_config().bait)) > 0:
		return false
	if week.worm_digs >= int(secret_config().worm_pity) - 1:
		return true
	return float(absi(hash("%d:worm" % int(entry.seed))) % 1000) / 1000.0 < float(secret_config().worm_chance)


## O peixe dourado já mordeu hoje (dia do Tiro, virada às 6 h)?
func golden_bitten_today() -> bool:
	return week.golden_day == week_day()


## Isca descansando até o dia do Tiro virar: a minhoca gorda depois da mordida do dourado. O limite é só dela;
## as outras iscas pescam à vontade.
func bait_resting(bait: String) -> bool:
	return bait != "" and bait == str(secret_config().get("bait", "")) and golden_bitten_today()


## Isca aceita pela vara: as da vara e a minhoca gorda (secreta, vale em qualquer vara).
func bait_allowed(rod: String, bait: String) -> bool:
	return bait in Database.fishing.rods[rod].baits or bait == str(secret_config().get("bait", ""))


## Patinha extra do Ensopado Dourado: ao vivo na janela, uma por dia, teto por fase. Chamada pelo `_register_meal`.
func _secret_paw(item_id: String, day: int) -> void:
	var config := secret_config()
	if config.is_empty() or item_id != str(config.stew) or growth.phase != "puppy":
		return
	if week.bonus_paws.has(str(day)) or secret_bonus_total() >= int(config.max_extra):
		return
	week.bonus_paws[str(day)] = 1
	_count("well_fed_day")
	_count("secret_paw")
	Events.paw_earned.emit(day)


## O primeiro montinho a partir da fase Dentinhos garante o dentinho de leite (uma vez só por save).
func _milk_tooth_due() -> bool:
	return growth.phase_index() >= growth.phase_index("teething") and progress.stat("find_item:milk_tooth") == 0

func dig_error(world: String) -> String:
	if walking():
		return away_text()
	if not finds.worlds.has(world) or int(finds.worlds[world].pending) <= 0:
		return "Nada para cavar aqui"
	if _quest_find_item(world) == "" and requirement_error(Database.finds.worlds.get(world, {}).get("requirements", {})) != "":
		return "Nada para cavar aqui"
	return storage_error(find_reward(world).get("items", {}))

## Verdadeiro enquanto o Tiro cava um achado que já foi pago: os avisos da cavada esperam `Events.find_shown`.
var find_waiting := false


## `show` falso: o achado já entra, mas quem chamou anuncia depois da animação, por `show_find(resultado)`.
func dig(world: String, origin: Vector2 = Vector2(-1, -1), show: bool = true) -> Dictionary:
	if dig_error(world) != "":
		return {}
	find_waiting = not show
	if world == "farm":
		_recipe_source("dig")
	var reward := find_reward(world)
	if _golden_worm_context() and inventory.count(str(secret_config().bait)) == 0:
		week.worm_digs = 0 if reward.get("items", {}).has(str(secret_config().bait)) else week.worm_digs + 1
	var fresh: Array[String] = []
	for id: String in reward.get("items", {}):
		if progress.stat("find_item:" + id) == 0:
			fresh.append(id)
		_count("find_item:" + id, int(reward.items[id]))
		if Database.items.get(id, {}).get("rare", false): _diary("rare", Database.item_name(id))
	_apply_rewards(reward)
	finds.worlds[world].pending = 0
	finds.worlds[world].dug = int(finds.worlds[world].dug) + 1
	# O montinho normal reinicia o relógio; o extra preserva esse prazo.
	if not bool(finds.worlds[world].get("animated_bonus", false)):
		finds.worlds[world].next_at = now() + float(Database.finds.worlds[world].interval)
	_count("find")
	_count("find:" + world)
	for found: String in fresh:
		_moment_source("dig", found)
	_album_event("dug", {"world": world})
	for found: String in reward.get("items", {}):
		_album_event("dug", {"world": world, "item": found})
	_changed()
	var result := {"items": reward.get("items", {}), "coins": int(reward.get("coins", 0)), "label": reward.get("label", ""), "icon": reward.get("icon", ""), "new": fresh}
	result["announcement"] = reward.get("announcement", "")
	result["unlock_label"] = reward.get("unlock_label", "")
	result["origin"] = origin
	if show:
		show_find(result)
	return result


## O achado voa para a Mochila e, se for novidade, ganha o balão.
func show_find(result: Dictionary) -> void:
	Events.items_gained.emit(result.items, result.coins, result.origin)
	if not (result.new as Array).is_empty() or result.label != "":
		Events.find_discovered.emit(result)
	find_waiting = false
	Events.find_shown.emit()


func find_album_count() -> int:
	var total := 0
	for items: Array in Database.finds.get("album_groups", {}).values():
		for id: String in items:
			total += 1 if progress.stat("find_item:" + id) > 0 else 0
	return total

func find_set_progress(id: String) -> int:
	var total := 0
	for item: String in Database.finds.get("sets", {}).get(id, {}).get("items", []):
		total += 1 if progress.stat("find_item:" + item) > 0 else 0
	return total

func find_set_error(id: String) -> String:
	if not Database.finds.get("sets", {}).has(id):
		return "Conjunto desconhecido"
	if id in finds.claimed_sets:
		return "Já pegou"
	var def: Dictionary = Database.finds.sets[id]
	if find_set_progress(id) < def.items.size():
		return "Encontre todos os achados"
	return storage_error(def.get("rewards", {}).get("items", {}))

func claim_find_set(id: String) -> String:
	var error := find_set_error(id)
	if error != "":
		return error
	_apply_rewards(Database.finds.sets[id].rewards)
	finds.claimed_sets.append(id)
	_changed()
	return ""

# --- Baú da Clareira (tesouro) ----------------------------------------------

func treasure_opened() -> bool:
	return bool(progress.seen.get("treasure_opened", false))


## Baú aparece com a missão "O mapa completo" e abre uma vez só.
func open_treasure_error() -> String:
	if treasure_opened():
		return "Já aberto"
	var def: Dictionary = Database.progression.get("treasure", {})
	var reason := requirement_error(def.get("requirements", {}))
	if reason != "":
		return reason
	return storage_error(def.get("rewards", {}).get("items", {}))


func open_treasure() -> String:
	var error := open_treasure_error()
	if error != "":
		return error
	var rewards: Dictionary = Database.progression.treasure.rewards
	_apply_rewards(rewards)
	progress.seen["treasure_opened"] = true
	_count("treasure")
	_changed()
	Events.treasure_opened.emit(rewards)
	return ""


func dev_spawn_finds() -> void:
	if not BuildInfo.is_dev(): return
	update_finds()
	for world: String in finds.worlds:
		if requirement_error(Database.finds.worlds.get(world, {}).get("requirements", {})) == "":
			finds.worlds[world].pending = 1
			if int(finds.worlds[world].seed) == 0:
				finds.worlds[world].seed = int(finds.worlds[world].next_at)
	_changed()


func dev_grant_cosmetics() -> void:
	if not BuildInfo.is_dev():
		return
	for id: String in Database.collections:
		progress.collection[id] = true
	_changed()

# --- Passeios ---------------------------------------------------------------
# Viagem e bagagem são estados diferentes (etapa 03): `walk_state.current` é a viagem; quando o tempo
# acaba, `return_due_walk` sorteia e congela o resultado UMA vez, aplica o que não é item (moedas, XP,
# afeto, coleção, cuidados do Tiro), conta o passeio e move os achados para `walk_state.pending_return`.
# O Tiro volta para casa mesmo que a bagagem não caiba; guardar os achados é uma ação à parte.

func walk_def(id: String) -> Dictionary:
	return Database.walks.get("walks", {}).get(id, {})


## O Tiro está fora de casa de verdade: viagem com tempo restante. Bagagem esperando NÃO conta.
func walking() -> bool:
	return walk_state.traveling(now())


func away_text() -> String:
	return str(Database.walks.get("settings", {}).get("away_text", "Tiro está passeando"))


## Motivo de o cuidado direto estar bloqueado ("" se o Tiro está em casa).
func away_error() -> String:
	return away_text() if walking() else ""


func walk_remaining() -> int:
	return walk_state.remaining(now())


## Há achados do passeio esperando para serem guardados (o Tiro já está em casa).
func walk_ready() -> bool:
	return walk_state.baggage_count() > 0


func walk_error(id: String) -> String:
	var def := walk_def(id)
	if def.is_empty():
		return "Passeio desconhecido"
	if bool(def.get("leash_only", false)):
		return "Só dá para ir junto, na guia"
	if walk_state.active():
		return "O Tiro já está passeando"
	if walk_ready():
		var hint := walk_baggage_hint()
		return hint if hint != "" else "Guarde os achados do último passeio"
	var closed := walk_lock_error(id)
	if closed != "":
		return closed
	var hours := walk_hours_error(id)
	if hours != "":
		return hours
	if dog.sleeping:
		return "Tiro está dormindo"
	if dog.get_need("energy", now()) < float(def.get("energy", 0)) + 5.0:
		return "Tiro está cansado: deixe ele dormir"
	return ""


## Caminho escondido da lista que volta a aparecer depois do primeiro Passear junto nele (flag `list_after_junto` em walks.json:
## o Mirante e a ida à Praça), para poder ser rejogado e subir de nível. A Trilha tem a entrada própria na Praça.
func walk_listed_later(id: String) -> bool:
	return bool(walk_def(id).get("list_after_junto", false)) and progress.stat("leash_walk:" + id) > 0


## Requisitos do passeio sem o horário ("" = liberado; o horário só impede de começar).
func walk_lock_error(id: String) -> String:
	var requirements: Dictionary = walk_def(id).get("requirements", {}).duplicate()
	requirements.erase("hours")
	return requirement_error(requirements)


## "Abre às 17h" se o passeio tem janela de horário e agora está fora dela.
func walk_hours_error(id: String, local_hour: int = -1) -> String:
	var hours: Array = walk_def(id).get("requirements", {}).get("hours", [])
	if hours.is_empty():
		return ""
	var hour := int(Time.get_datetime_dict_from_unix_time(_local_time()).hour) if local_hour < 0 else local_hour
	var from_hour := int(hours[0])
	var to_hour := int(hours[1])
	var inside := from_hour <= hour and hour < to_hour if from_hour < to_hour else hour >= from_hour or hour < to_hour
	if inside:
		return ""
	return "Abre às %dh" % int(hours[0])


## Quantos passeios faltam, no máximo, para o raro vir com certeza (0 se o raro já é do jogador).
func walk_pity_left(id: String) -> int:
	var rare: Dictionary = walk_def(id).get("loot", {}).get("rare", {})
	if rare.is_empty() or progress.collection.has(str(rare.get("collection", ""))):
		return 0
	return maxi(1, int(rare.get("pity", 1)) - int(walk_state.pity.get(id, 0)))


## Passeios que valem "Novo!": liberados (fora o horário) e não silenciosos.
func walk_unlock_keys() -> Array[String]:
	var keys: Array[String] = []
	for id: String in Database.walks.get("walks", {}):
		if not walk_def(id).get("silent", false) and walk_lock_error(id) == "":
			keys.append("walk:" + id)
	return keys


func start_walk(id: String) -> String:
	return_due_walk()
	var error := walk_error(id)
	if error != "":
		return error
	var animated := tiro_animated()
	var def := walk_def(id)
	dog.apply({"energy": -float(def.get("energy", 0))}, now())
	var snapshot := WorkJobs.walk(id, Database.walks, Database.finds.get("worlds", {}))
	snapshot["animated"] = animated
	snapshot["animated_rolls"] = int(Database.mood.animated.walk_extra_rolls) if animated else 0
	# Uma bagagem já vazia (só o cartão dela ficou) não impede o próximo passeio.
	walk_state.pending_return = {}
	walk_state.current = {
		"id": id,
		"started_at": now(),
		"ready_at": now() + float(def.get("seconds", 60)),
		"seed": int(now()),
		"energy": int(def.get("energy", 0)),
		"snapshot": snapshot,
	}
	_changed()
	return ""


## Liquida a viagem cujo tempo acabou: idempotente (sem viagem vencida não faz nada). Roda no tick, ao
## carregar o save e antes de começar/cancelar/recolher; a interface nunca é dona do retorno.
## `announce` = emitir o resumo para a fila de cartões (falso ao carregar: o cartão sai da marca persistida).
## Devolve true se liquidou agora.
func return_due_walk(announce: bool = true) -> bool:
	if not walk_state.due(now()):
		return false
	var trip: Dictionary = walk_state.current
	var id := str(trip.get("id", ""))
	var snapshot := _walk_snapshot(trip)
	var def: Dictionary = snapshot.get("def", walk_def(id))
	var loot := _roll_walk(trip)
	var returned_at := minf(float(trip.get("ready_at", 0.0)), now())
	var fresh: Array[String] = []
	for item: String in loot.items:
		var category: String = Database.items.get(item, {}).get("category", "")
		if category == "find" and progress.stat("find_item:" + item) == 0:
			fresh.append(item)
		elif category == "trail" and progress.stat("walk_item:" + item) == 0:
			fresh.append(item)
	var costumes: Array[String] = []
	if str(loot.rare) != "":
		costumes.append(str(loot.rare))
	var legendary := str(loot.get("legendary", ""))
	if legendary != "":
		costumes.append(legendary)
	# Os cuidados do Tiro entram no instante da volta; o tempo depois dele segue normal.
	dog.apply(def.get("needs", {}), maxf(returned_at, dog.updated_at))
	var rewards: Dictionary = def.get("rewards", {}).duplicate(true)
	# Decisão do Vitor (08/12): onde dá para Passear junto, deixar sozinho rende menos experiência.
	if def.has("leash"):
		var factor := float(Database.leash.get("free_xp_factor", 1.0))
		var xp: Dictionary = rewards.get("skill_xp", {})
		for skill: String in xp:
			xp[skill] = int(floor(float(xp[skill]) * factor))
	rewards["coins"] = int(rewards.get("coins", 0)) + int(loot.coins)
	rewards["collections"] = costumes
	rewards.erase("items")
	_apply_rewards(rewards)
	if legendary != "":
		_count("walk_legendary")
		walk_state.pity["legendary"] = 0
	elif requirement_error(snapshot.legendary.get("requirements", {})) == "" and snapshot.legendary.get("collections", []).any(func(collection: String) -> bool: return not progress.collection.has(collection)):
		walk_state.pity["legendary"] = int(walk_state.pity.get("legendary", 0)) + 1
	walk_state.history[id] = {"count": int(walk_state.history.get(id, {}).get("count", 0)) + 1}
	walk_state.pity[id] = 0 if str(loot.rare) != "" or bool(loot.rare_duplicate) else int(walk_state.pity.get(id, 0)) + 1
	_count("walk")
	_count("walk:" + id)
	_diary("walk", str(def.get("name", id)))
	_moment_source("walk", id)
	if str(loot.rare) != "":
		_diary("rare", Database.item_name(str(loot.rare)))
		_count("walk_rare")
		_count("walk_rare:" + id)
	_album_event("walk_returned", {"route": id, "rare": str(loot.rare) != ""})
	var result := {"id": id, "name": str(walk_def(id).get("name", id)), "postcard": walk_postcard(id), "items": loot.items.duplicate(), "coins": int(rewards.coins),
			"loot_coins": int(loot.coins), "needs": def.get("needs", {}).duplicate(), "new": fresh, "new_items": fresh,
			"first": bool(loot.first), "rare": str(loot.rare), "rare_item": str(loot.rare_item), "rare_duplicate": bool(loot.rare_duplicate), "legendary": legendary, "collections": costumes}
	walk_state.pending_return = {
		"id": id, "started_at": float(trip.get("started_at", returned_at)), "ready_at": float(trip.get("ready_at", returned_at)), "returned_at": returned_at, "seed": int(trip.get("seed", 0)),
		"result": result, "left": loot.items.duplicate(), "rewards_applied": true, "result_shown": false,
	}
	walk_state.current = {}
	# Regra do Vitor: o que o Tiro traz vai direto para a Mochila/depósitos; só o que não cabe espera na sacola.
	_auto_store_baggage()
	# Coragem só depois de a volta estar toda liquidada (uma vez: a viagem já saiu de `current`).
	_note_route(id)
	_gain_courage("free_walk")
	if announce:
		_changed()
		if int(rewards.coins) > 0:
			Events.items_gained.emit({}, int(rewards.coins), Vector2(-1.0, -1.0))
		if str(loot.rare) != "":
			Events.dog_action.emit(&"wish")
		Events.walk_collected.emit(walk_result_view())
	return true


## Resumo da última volta para o cartão (itens = tudo o que veio; `left` = o que ainda espera). {} sem bagagem.
func walk_result_view() -> Dictionary:
	if not walk_state.has_baggage():
		return {}
	var view: Dictionary = (walk_state.pending_return.result as Dictionary).duplicate(true)
	view["left"] = walk_state.baggage_left().duplicate()
	view["items_claimed"] = walk_state.baggage_left().is_empty()
	view["result_shown"] = bool(walk_state.pending_return.result_shown)
	return view


## O cartão da volta foi apresentado: reabrir o resumo não premia de novo. Bagagem vazia some.
func mark_walk_result_shown() -> void:
	if not walk_state.has_baggage() or bool(walk_state.pending_return.result_shown):
		return
	walk_state.pending_return["result_shown"] = true
	if walk_state.baggage_left().is_empty():
		walk_state.pending_return = {}
	_changed()


## Há um resultado de volta que ainda não foi mostrado (carregar o save, outro slot...).
func walk_result_unseen() -> bool:
	return walk_state.has_baggage() and not bool(walk_state.pending_return.result_shown)


## Sorteio do passeio, estável: depende só da semente guardada, do contrato congelado e do que já foi
## recolhido (histórico e garantia só mudam na volta). Devolve moedas, itens, "first", "rare"
## (id do apetrecho, "" se não veio) e "rare_duplicate" (já era do jogador: vira prêmio de consolo).
## Com bagagem esperando devolve o resultado congelado; com viagem em curso, uma prévia do sorteio.
func walk_loot() -> Dictionary:
	if walk_state.active():
		return _roll_walk(walk_state.current)
	if walk_state.has_baggage():
		var frozen: Dictionary = (walk_state.pending_return.result as Dictionary).duplicate(true)
		frozen["coins"] = int(frozen.get("loot_coins", 0))
		return frozen
	return {"coins": 0, "items": {}, "first": false, "rare": "", "rare_item": "", "rare_duplicate": false}


func _roll_walk(trip: Dictionary) -> Dictionary:
	var id := str(trip.get("id", ""))
	var snapshot := _walk_snapshot(trip)
	var def: Dictionary = snapshot.def
	var loot: Dictionary = def.get("loot", {})
	var seed := int(trip.get("seed", 0))
	var coins := 0
	var items := {}
	var first := int(walk_state.history.get(id, {}).get("count", 0)) == 0 and loot.has("first")
	if first:
		coins += int(loot.first.get("coins", 0))
		_add_amounts(items, loot.first.get("items", {}))
	for i in int(loot.get("rolls", 1)) + (1 if has_upgrade("walk_bag") else 0) + friend_walk_bonus() + int(snapshot.get("animated_rolls", 0)):
		var entry := Loot.pick_weighted(loot.get("table", []), seed + i * 7919)
		var drop := Loot.roll([entry], 1, seed + i * 104729 + 1)
		if entry.has("find"):
			drop = Loot.roll(snapshot.find_tables.get(str(entry.find), Database.finds.get("worlds", {}).get(str(entry.find), {}).get("table", [])), 1, seed + i * 15485863 + 2)
		coins += int(drop.coins)
		_add_amounts(items, drop.items)
	# Garantia da rota inicial: até o baú existir, a volta completa os gravetos que ele pede (sem sorteio).
	var guarantee: Dictionary = loot.get("guarantee", {})
	if not guarantee.is_empty() and not has_upgrade(str(guarantee.get("until_owned", ""))):
		var guaranteed := str(guarantee.get("item", ""))
		var short := int(guarantee.get("count", 0)) - inventory.count(guaranteed) - int(items.get(guaranteed, 0))
		if short > 0:
			items[guaranteed] = int(items.get(guaranteed, 0)) + short
	var rare := ""
	var rare_item := ""
	var duplicate := false
	var rare_def: Dictionary = loot.get("rare", {})
	if not rare_def.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = seed + 999331
		if rng.randf() < float(rare_def.get("chance", 0.0)) + friend_rare_bonus() or int(walk_state.pity.get(id, 0)) + 1 >= int(rare_def.get("pity", 1)):
			rare = str(rare_def.collection)
			rare_item = rare
			duplicate = progress.collection.has(rare)
			if duplicate:
				coins += int(rare_def.get("duplicate", {}).get("coins", 0))
				_add_amounts(items, rare_def.get("duplicate", {}).get("items", {}))
				rare = ""
	return {"coins": coins, "items": items, "first": first, "rare": rare, "rare_item": rare_item, "rare_duplicate": duplicate, "legendary": _walk_legendary(seed, snapshot.legendary)}


## Contrato da viagem: o que valia quando o Tiro saiu (sem snapshot, a tabela viva).
func _walk_snapshot(trip: Dictionary = walk_state.current) -> Dictionary:
	var stored: Dictionary = trip.get("snapshot", {})
	if not stored.is_empty():
		return stored
	var live := WorkJobs.walk(str(trip.get("id", "")), Database.walks, Database.finds.get("worlds", {}))
	return live if not live.is_empty() else {"def": {}, "legendary": {}, "find_tables": {}}


## Sorteio independente: nunca ocupa o lugar do raro nem gasta a garantia dele.
func _walk_legendary(seed: int, data: Dictionary = Database.walks.get("legendary", {})) -> String:
	if data.is_empty() or requirement_error(data.get("requirements", {})) != "":
		return ""
	var missing: Array[String] = []
	for id: String in data.get("collections", []):
		if not progress.collection.has(id):
			missing.append(id)
	if missing.is_empty():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 130363
	if rng.randf() < float(data.get("chance", 0.01)) or int(walk_state.pity.get("legendary", 0)) + 1 >= int(data.get("pity", 30)):
		return missing[0]
	return ""


func _add_amounts(target: Dictionary, amounts: Dictionary) -> void:
	for item: String in amounts:
		target[item] = int(target.get(item, 0)) + int(amounts[item])


## Quanto de `items` cabe agora, por parcelas, sem alterar nada (vários itens no mesmo depósito dividem o espaço):
## { moved: {item: qtd}, left: {item: qtd}, blocked: depósito, item e missing: o primeiro item que não coube e
## quantas unidades faltam de espaço }. Consulta pura: é a conta única da bagagem, das coletas e das colheitas.
func fitting_items(items: Dictionary) -> Dictionary:
	var moved := {}
	var left := {}
	var blocked := ""
	var blocked_item := ""
	var missing := 0
	var space := {}
	for item_id: String in items:
		var amount := int(items[item_id])
		var depot := storage_of(item_id)
		var fits := amount
		if depot != "" and storage_active(depot):
			fits = mini(amount, int(space.get(depot, storage_space(depot))))
			space[depot] = int(space.get(depot, storage_space(depot))) - fits
		if fits > 0:
			moved[item_id] = fits
		if fits < amount:
			left[item_id] = amount - fits
			if blocked == "":
				blocked = depot
				blocked_item = item_id
				missing = amount - fits + storage_excess(depot)
	return {"moved": moved, "left": left, "blocked": blocked, "item": blocked_item, "missing": missing}


## Quanto da bagagem cabe agora, por parcelas, sem alterar nada: { moved: {item: qtd}, blocked: depósito,
## item e missing: o primeiro item que não coube e quantas unidades faltam de espaço }.
func walk_baggage_plan() -> Dictionary:
	return fitting_items(walk_state.baggage_left())


## Aviso único da retirada parcial: "Pegou 5 de 8. Pilha de materiais sem espaço: o resto fica aqui."
## Vários avisos seguidos (foice em muitos canteiros, "Tudo" da Natureza) viram um só.
func _partial_text(moved: Dictionary, left: Dictionary, depot: String) -> String:
	var got := 0
	var total := 0
	for item_id: String in moved:
		got += int(moved[item_id])
		total += int(moved[item_id])
	for item_id: String in left:
		total += int(left[item_id])
	return "Pegou %d de %d. %s sem espaço: o resto fica aqui." % [got, total, storage_name(depot)]


func _notify_partial(text: String) -> void:
	var tick := Time.get_ticks_msec()
	if tick - _partial_notice_at < 1500:
		return
	_partial_notice_at = tick
	Events.toast_requested.emit(text)


## "Baú sem espaço: abra lugar para Graveto ×3" ("" se tudo cabe ou não há bagagem).
func walk_baggage_hint() -> String:
	var plan := walk_baggage_plan()
	return pending_blocked_text(plan) if plan.blocked != "" else ""


## Depósito que impede guardar a bagagem ("" se cabe).
func walk_baggage_depot() -> String:
	return str(walk_baggage_plan().blocked)


func walk_baggage_error() -> String:
	if not walk_ready():
		return "Nenhum achado para guardar"
	var plan := walk_baggage_plan()
	if not plan.moved.is_empty():
		return ""
	return pending_blocked_text(plan)


const PRIZE_SOURCES := ["quest", "chapter", "today", "recipe", "weekly", "week_line", "week_challenge", "daily"]  # recibos de prêmio da faixa

## Guarda sozinho o que cabe da bagagem (ao voltar, ao carregar o save e a cada tick, assim que houver espaço). O que não
## couber continua seguro em `pending_return.left`. Idempotente: sem bagagem ou sem espaço não faz nada.
func _auto_store_baggage() -> void:
	if walk_ready() and walk_baggage_error() == "":
		claim_walk_baggage()
	_store_waiting_prizes()


## O prêmio de missão que não coube entra assim que abre espaço: o passo seguinte pode precisar dele. Os achados dos
## passeios que sobraram esperam o toque: entrando sozinhos, tomavam para sempre o lugar que a pessoa abre no baú.
func _store_waiting_prizes() -> void:
	for id: String in economy.pending.keys():
		if str(economy.pending[id].get("source", "")) in PRIZE_SOURCES and pending_reward_error(id) == "":
			claim_pending_rewards(id)


## Guarda na Mochila o que cabe da bagagem; o resto continua esperando, sem perder nem repetir nada.
## Os contadores de itens (`walk_item`, `find_item`) só andam com o que entrou. Devolve {item: qtd} guardados.
func claim_walk_baggage() -> Dictionary:
	if walk_baggage_error() != "":
		return {}
	var plan := walk_baggage_plan()
	var stored: Dictionary = plan.moved
	var total := 0
	for item: String in stored:
		var amount := int(stored[item])
		inventory.add(item, amount)
		if Database.items.get(item, {}).get("category", "") == "find":
			_count("find_item:" + item, amount)
		_count("walk_item:" + item, amount)
		total += amount
		var remaining_amount := int(walk_state.pending_return.left[item]) - amount
		if remaining_amount > 0:
			walk_state.pending_return.left[item] = remaining_amount
		else:
			walk_state.pending_return.left.erase(item)
	_count("walk_item", total)
	if walk_state.baggage_left().is_empty() and bool(walk_state.pending_return.result_shown):
		walk_state.pending_return = {}
	_changed()
	Events.items_gained.emit(stored, 0, Vector2(-1.0, -1.0))
	return stored


## Compatibilidade: motivo de não conseguir terminar o passeio e guardar os achados ("" = pode).
func collect_walk_error() -> String:
	if walk_state.traveling(now()):
		return "O passeio ainda não terminou"
	if walk_state.due(now()):
		return ""
	if not walk_state.has_baggage():
		return "Nenhum passeio"
	return walk_baggage_error() if walk_ready() else ""


## Compatibilidade: liquida a volta (se preciso) e tenta guardar a bagagem. Devolve o resumo da volta
## (vazio se nada foi guardado). O Tiro volta para casa mesmo quando a bagagem não cabe.
func collect_walk() -> Dictionary:
	var returned_now := return_due_walk()
	if walk_state.traveling(now()) or not walk_state.has_baggage() or (not returned_now and not walk_ready()):
		return {}
	var view := walk_result_view()
	if walk_ready() and claim_walk_baggage().is_empty():
		return {}
	view["left"] = walk_state.baggage_left().duplicate()
	return view


## Chama o Tiro de volta antes da hora: devolve a energia, sem prêmio. Só durante a viagem.
func cancel_walk() -> String:
	if not walk_state.traveling(now()):
		return "O Tiro já voltou" if walk_state.has_baggage() or walk_state.active() else "Nenhum passeio"
	dog.apply({"energy": float(walk_state.current.get("energy", 0))}, now())
	walk_state.current = {}
	_changed()
	return ""


func walk_postcard(id: String) -> String:
	var settings: Dictionary = Database.walks.get("settings", {})
	return str(settings.get("postcard_dir", "")) + str(walk_def(id).get("postcard", ""))


# --- Truques --------------------------------------------------------------

var _trick_lesson: Dictionary = {}
var _trick_show: Dictionary = {}
var _dev_show_open := false
var _dev_lesson_open := false


func trick_is_lesson(id: String) -> bool:
	return Database.progression.tricks.get(id, {}).has("lesson")


func trick_lesson_period() -> int:
	# Madrugada ainda é a noite do dia anterior.
	return week_day_number() * 3 + mini(floori(fposmod(_game_seconds(), 86400.0) / 21600.0), 2)


func trick_lesson_cookies() -> Array[String]:
	var ids: Array[String] = []
	var type := str(Database.progression.trick_settings.lesson.cookie_type)
	for id: String in inventory.counts:
		if str(dish_of_item(id).get("type", "")) == type:
			ids.append(id)
	ids.sort()
	return ids


func trick_lesson_error(id: String) -> String:
	if not trick_is_lesson(id):
		return "Truque desconhecido"
	var error := trick_available_error(id)
	if error != "" and not (_dev_lesson_open and not walking() and not dog.sleeping):
		return error
	return "Falta Biscoito ×1" if trick_lesson_cookies().is_empty() else ""


## A aula é uma partida do motor (`TrickPlay`): o plano sai aqui e o relatório volta em `trick_lesson_finish`.
## Sair no meio não gasta nada e o treino recomeça do zero.
func start_trick_lesson(id: String) -> String:
	if not _trick_lesson.is_empty() or not _trick_show.is_empty():
		return "Já tem um treino ou show em andamento"
	var error := trick_lesson_error(id)
	if error == "":
		var seed := randi() % 1000000000
		var teach: Array[String] = []
		for kind: String in ["tap", "pops", "cat", "rub", "stay", "double", "butterfly"]:
			if not bool(progress.seen.get("trick_teach:" + kind, false)):
				teach.append(kind)
		# Quem já sabe o truque treina um pouco mais rápido e com cortes maiores.
		_trick_lesson = {"id": id, "plan": TrickPlay.plan("lesson", trick_level(id) + 1, seed, {"trick": id,
				"tricks": learned_lesson_tricks(), "teach": teach, "fresh": trick_level(id) == 0,
				"first_ever": learned_lesson_tricks().is_empty()})}
		note_play("open", "aula:" + id, {"nivel": trick_level(id) + 1})
	return error


## Plano da aula aberta ({} sem aula).
func trick_lesson_plan() -> Dictionary:
	return (_trick_lesson.get("plan", {}) as Dictionary).duplicate(true)


func cancel_trick_lesson(id: String) -> void:
	if _trick_lesson.get("id", "") == id:
		_trick_lesson.clear()
		note_play("quit", "aula:" + id)


## Confere o relatório e refaz a partida (usa a `Run` da tela só se for a mesma semente e estiver terminada).
func _trick_replay(plan: Dictionary, report: Dictionary, live: TrickPlay.Run) -> TrickPlay.Run:
	if TrickPlay.validate(plan, report) != "" or not bool(report.get("done", false)):
		return null
	if live != null and live.done and int(live.plan.get("seed", -1)) == int(plan.seed) and live.mode == str(plan.mode) \
			and live.level == int(plan.level):
		return live
	return TrickPlay.replay(plan, report)


## Fecha o treino: gasta 1 biscoito (só aqui), dá as estrelas pelos pontos e ensina o truque.
## Devolve {stars, points, hits, perfect, chain, level, level_up, learned, have, need, results} ou {error}.
func trick_lesson_finish(id: String, report: Dictionary, live: TrickPlay.Run = null) -> Dictionary:
	if _trick_lesson.get("id", "") != id:
		return {"error": "A aula ainda não começou"}
	var error := trick_lesson_error(id)
	if error != "":
		cancel_trick_lesson(id)
		return {"error": error}
	var plan: Dictionary = _trick_lesson.plan
	var run := _trick_replay(plan, report, live)
	if run == null:
		return {"error": "Essa aula não valeu. Tente de novo."}
	var stars := TrickPlay.paws(plan, run)
	var points := run.score
	for kind: Variant in run.get("_taught"):
		progress.seen["trick_teach:" + str(kind)] = true
	var results := run.results.duplicate()
	_trick_lesson.clear()
	var items := trick_lesson_cookies()
	if items.is_empty() or not inventory.remove(items[0]):
		return {"error": "Falta Biscoito ×1"}
	var previous := trick_level(id)
	_count("trick:" + id, stars)
	_count("trick_lesson")
	var level := trick_level(id)
	var learned := previous == 0 and level > 0
	if learned:
		_record_trick_learned(id)
	if wish_id() == "train" and wish_error() == "":
		fulfill_wish()
	else:
		_changed()
	if learned:
		Events.trick_learned.emit(id)
	var thresholds: Array = Database.growth.trick_levels.thresholds
	var need := int(thresholds[mini(level, thresholds.size() - 1)])
	note_play("end", "aula:" + id, {"nivel": previous + 1, "estrelas": stars, "pontos": points, "acertos": int(run.counts.hits),
			"perfeitos": int(run.counts.perfect), "subiu": int(previous < level)})
	return {"stars": stars, "points": points, "hits": int(run.counts.hits), "perfect": int(run.counts.perfect), "chain": int(run.counts.chain), "level": level, "level_up": previous < level, "learned": learned,
			"have": mini(progress.stat("trick:" + id), need), "need": need, "results": results}


func learned_lesson_tricks() -> Array[String]:
	var learned: Array[String] = []
	for id: String in Database.progression.tricks:
		if trick_is_lesson(id) and bool(progress.tricks.get(id, false)):
			learned.append(id)
	return learned


## Oferta para o prato colocado na tigela, válida só para a janela atual.
func meal_trick_offer(item_id: String) -> Dictionary:
	var rules: Dictionary = Database.progression.trick_settings.meal
	var period := meal_period_now()
	if content_day() < int(rules.day) or period == "" or _forced_meal != "" or walking() or dog.sleeping:
		return {}
	if inventory.count(item_id) < 1 or meal_error(item_id) != "":
		return {}
	var learned := learned_lesson_tricks()
	if learned.is_empty():
		return {}
	var index := posmod((week_day() - int(rules.day)) * 2 + int(period == "moon"), learned.size())
	return {"id": learned[index], "day": week_day(), "period": period, "item": item_id}


## Todos os truques que o Tiro já sabe (os da aula e os da Nina), na ordem do `progression.json`.
func trick_show_tricks() -> Array[String]:
	var ids: Array[String] = []
	for id: String in Database.progression.tricks:
		if bool(progress.tricks.get(id, false)):
			ids.append(id)
	if _dev_show_open and ids.size() < 3:
		ids.assign(Database.progression.tricks.keys())
	return ids


## "" se dá para fazer show (o argumento antigo, o tamanho, não vale mais).
func trick_show_error(_length: int = 0) -> String:
	var rules: Dictionary = Database.progression.trick_settings.show
	if not _dev_show_open:
		if content_day() < int(rules.day):
			return "Continue a História"
		if has_upgrade("dairy"):
			return "O tapete deu lugar à queijaria"
	if walking(): return away_text()
	if dog.sleeping: return "Shh... ele está dormindo."
	if not _dev_show_open and learned_lesson_tricks().size() < int(rules.learned):
		return "Aprenda Senta, Dá a pata e Deita"
	return ""


## {plan, level, first_today} ou {error}.
func start_trick_show(_length: int = 0) -> Dictionary:
	if not _trick_show.is_empty() or not _trick_lesson.is_empty():
		return {"error": "Já tem um treino ou show em andamento"}
	var error := trick_show_error()
	if error != "":
		return {"error": error}
	var level := trick_show_level()
	var teach: Array[String] = []
	for kind: String in ["butterfly", "pair", "stay", "double", "hen", "memory", "tap", "cat", "rub", "pops"]:
		if not bool(progress.seen.get("trick_teach:" + kind, false)):
			teach.append(kind)
	var plan := TrickPlay.plan("show", level, randi() % 1000000000, {"tricks": trick_show_tricks(), "teach": teach})
	_trick_show = {"plan": plan}
	note_play("open", "show", {"nivel": level})
	return {"plan": plan.duplicate(true), "level": level, "first_today": _show_first_today()}


func cancel_trick_show() -> void:
	if not _trick_show.is_empty():
		note_play("quit", "show")
	_trick_show.clear()


func _show_first_today() -> bool:
	return int(week.last_trick_show_day) < week_day()


## Fecha o show: refaz a partida pelo relatório. O primeiro completo do dia paga as moedas de hoje; repetir vale
## recorde, barra do nível e desafio. Devolve {score, best, new_record, paws, played_level, level, level_up,
## level_coins, first_today, coins (todas), show_coins, biscuits, photo, xp_before, xp_after, xp_gain, missing
## (pontos para a próxima patinha), challenge {kind, text, icon, before, after, need, done_now}, challenge_coins,
## new_hats, master_now, counts} ou {error}.
func trick_show_finish(report: Dictionary, live: TrickPlay.Run = null) -> Dictionary:
	if _trick_show.is_empty():
		return {"error": "O show ainda não começou"}
	var plan: Dictionary = _trick_show.plan
	var run := _trick_replay(plan, report, live)
	if run == null:
		return {"error": "Esse show não valeu. Tente de novo."}
	_trick_show.clear()
	var rules: Dictionary = Database.progression.trick_settings.show
	var data := TrickPlay.data()
	var level := int(plan.level)
	var paws := TrickPlay.paws(plan, run)
	var cuts: Array = TrickPlay.level_cfg(level).paws
	var first_today := _show_first_today()
	var owned_before := _show_owned_ids()
	var best := int(week.play.get("show_best", 0))
	var new_record := run.score > best
	week.play["show_best"] = maxi(best, run.score)
	for kind: Variant in run.get("_taught"):
		progress.seen["trick_teach:" + str(kind)] = true
	# Desafio antes de subir de nível (é o que valia na partida).
	var entry := _show_challenge_entry()
	var goal := _show_challenge_def(str(entry.kind))
	var moved := {"kind": str(entry.kind), "text": _show_challenge_text(goal), "icon": str(entry.kind),
			"before": int(entry.have), "after": int(entry.have), "need": int(goal.need), "done_now": false}
	var challenge_coins := 0
	if not bool(entry.done):
		var made := int(run.counts.get(str(entry.kind), 0))
		# "Seguidos" é a melhor sequência de um show; os outros somam entre shows.
		entry["have"] = mini(int(goal.need), maxi(int(entry.have), made) if str(entry.kind) == "chain" else int(entry.have) + made)
		moved.after = int(entry.have)
		if int(entry.have) >= int(goal.need):
			entry["done"] = true
			moved.done_now = true
			challenge_coins = int(data.challenge.coins)
			week.play["show_seals"] = _show_seals() + 1
			coins += challenge_coins
	# Barra do nível: 3 patinhas sobem na hora; 2 e 1 enchem a barra (1 só com acertos suficientes). Nunca desce.
	var top := (data.levels as Array).size()
	var xp_before := 0 if trick_show_level() >= top else _show_xp()
	var xp_gain := 0
	if level < top and level >= trick_show_level():
		if paws >= 3:
			xp_gain = 100 - xp_before
		elif paws == 2 or (paws == 1 and int(run.counts.hits) >= int(data.progress.min_hits)):
			xp_gain = int(data.progress.paws_xp[paws - 1])
	var level_up := xp_gain > 0 and xp_before + xp_gain >= 100
	var level_coins := 0
	if level_up:
		week.play["show_level"] = level + 1
		week.play["show_xp"] = 0
		level_coins = (level + 1) * int(data.rewards.level_coins)
		coins += level_coins
	elif xp_gain > 0:
		week.play["show_xp"] = xp_before + xp_gain
	var master_now := level >= top and run.score >= _show_master_score() and not _show_master()
	if master_now:
		week.play["show_master"] = true
	for used: String in plan.tricks:
		_count("trick_show_use:" + used)
	_count("trick_show")
	var show_coins := 0
	var photo := false
	if first_today:
		week.last_trick_show_day = week_day()
		show_coins = int(rules.rewards.coins)
		_grant_automatic("trick_show:%d" % week_day(), rules.rewards)
		photo = not _album_event("trick_show", {"world": "farm"}).is_empty()
	var biscuits := 0
	if paws >= 3:
		_count("trick_show_perfect")
		if _grant_automatic("trick_show_perfect", rules.perfect_rewards).paid:
			biscuits = int(rules.perfect_rewards.items.apple_biscuit)
	var new_hats: Array[String] = []
	for owned: String in _show_owned_ids():
		if owned not in owned_before:
			new_hats.append(owned)
	note_play("end", "show", {"nivel": level, "estrelas": paws, "pontos": run.score, "recorde": int(new_record),
			"subiu": int(trick_show_level() > level)})
	_changed()
	return {"score": run.score, "best": int(week.play.show_best), "new_record": new_record, "paws": paws,
			"played_level": level, "level": trick_show_level(), "level_up": level_up, "level_coins": level_coins,
			"first_today": first_today, "coins": show_coins + level_coins + challenge_coins, "show_coins": show_coins,
			"biscuits": biscuits, "photo": photo, "xp_before": xp_before,
			"xp_after": 0 if level_up or trick_show_level() >= top else _show_xp(), "xp_gain": xp_gain,
			"missing": 0 if paws >= 3 else maxi(0, int(cuts[paws]) - run.score), "challenge": moved,
			"challenge_coins": challenge_coins, "new_hats": new_hats, "master_now": master_now,
			"counts": run.counts.duplicate()}


# --- Show: barra de nível, desafio do dia e fantasias (mesmo molde da Chuva) ---

func trick_show_level() -> int:
	return clampi(int(week.play.get("show_level", 1)), 1, (TrickPlay.data().levels as Array).size())


func trick_show_best() -> int:
	return maxi(0, int(week.play.get("show_best", 0)))


func _show_xp() -> int:
	return clampi(int(week.play.get("show_xp", 0)), 0, 99)


func _show_seals() -> int:
	return maxi(0, int(week.play.get("show_seals", 0)))


func _show_master() -> bool:
	return bool(week.play.get("show_master", false))


func _show_master_score() -> int:
	return int(TrickPlay.data().progress.master_score)


## {level, xp (0 a 99), max, next_text, master, master_score}.
func show_progress() -> Dictionary:
	var levels: Array = TrickPlay.data().levels
	var level := trick_show_level()
	var top := level >= levels.size()
	var next_text := ""
	if not top:
		next_text = str(levels[level].text)
	elif _show_master():
		next_text = "Mestre do palco!"
	else:
		next_text = "Mestre: %d pontos" % _show_master_score()
	return {"level": level, "xp": 0 if top else _show_xp(), "max": top, "next_text": next_text,
			"master": _show_master(), "master_score": _show_master_score()}


func _show_challenge_def(kind: String) -> Dictionary:
	for def: Dictionary in TrickPlay.data().challenge.list:
		if str(def.kind) == kind:
			return def
	return {}


func _show_challenge_text(def: Dictionary) -> String:
	return "%d %s" % [int(def.need), str(def.text)]


func _show_challenge_pool() -> Array:
	var pool: Array = []
	for def: Dictionary in TrickPlay.data().challenge.list:
		if trick_show_level() >= int(def.min_level):
			pool.append(str(def.kind))
	return pool


## Desafio de hoje, sorteado uma vez por dia do Tiro entre o que o nível já tem (relógio atrasado não reabre).
func _show_challenge_entry() -> Dictionary:
	var saved: Dictionary = week.play.get("show_challenge", {})
	var day := week_day_number()
	if not saved.is_empty() and day <= int(saved.get("day", 0)) and not _show_challenge_def(str(saved.get("kind", ""))).is_empty():
		return saved
	var pool := _show_challenge_pool()
	saved = {"day": day, "kind": pool[absi(hash("show:%d:%d" % [growth.taste_seed, day])) % pool.size()], "have": 0, "done": false}
	week.play["show_challenge"] = saved
	return saved


## {kind, text, icon, have, need, done, seals}.
func show_challenge() -> Dictionary:
	var saved := _show_challenge_entry()
	var def := _show_challenge_def(str(saved.kind))
	return {"kind": str(def.kind), "text": _show_challenge_text(def), "icon": str(def.kind),
			"have": int(saved.have), "need": int(def.need), "done": bool(saved.done), "seals": _show_seals()}


func _show_hat_def(id: String) -> Dictionary:
	for hat: Dictionary in TrickPlay.data().hats:
		if str(hat.id) == id:
			return hat
	return {}


## [have, need] de uma fantasia; é dele quando have >= need.
func _show_hat_goal(hat: Dictionary) -> Array[int]:
	if hat.has("level"):
		return [mini(trick_show_level(), int(hat.level)), int(hat.level)]
	if hat.has("seals"):
		return [mini(_show_seals(), int(hat.seals)), int(hat.seals)]
	if hat.has("master"):
		return [1 if _show_master() else 0, 1]
	return [1, 1]


func _show_owned_ids() -> Array[String]:
	var ids: Array[String] = []
	for hat: Dictionary in TrickPlay.data().hats:
		var goal := _show_hat_goal(hat)
		if goal[0] >= goal[1]:
			ids.append(str(hat.id))
	return ids


## [{id, name, owned, how_text, have, need, new}] na ordem da grade.
func show_hats() -> Array:
	var list := []
	var seen: Array = week.play.get("show_seen", [])
	for hat: Dictionary in TrickPlay.data().hats:
		var id := str(hat.id)
		var goal := _show_hat_goal(hat)
		var owned := goal[0] >= goal[1]
		var how := str(hat.how)
		if not owned and hat.has("seals"):
			how = "Desafios do dia: %d/%d" % [goal[0], goal[1]]
		list.append({"id": id, "name": str(hat.name), "owned": owned, "how_text": how, "have": goal[0], "need": goal[1],
				"new": owned and id != "bandana" and id not in seen})
	return list


## Fantasia em uso: "none" = sem fantasia; escolha inválida ou perdida (o antigo lacinho) = a bandana.
func show_hat() -> String:
	var id := str(week.play.get("show_hat", "bandana"))
	return id if id == "none" or id in _show_owned_ids() else "bandana"


func use_show_hat(id: String) -> String:
	if id != "none":
		if _show_hat_def(id).is_empty():
			return "Essa fantasia não existe."
		for hat: Dictionary in show_hats():
			if hat.id == id and not bool(hat.owned):
				return str(hat.how_text)
	week.play["show_hat"] = id
	_changed()
	return ""


func see_show_hats() -> void:
	week.play["show_seen"] = _show_owned_ids()
	_changed()


func trick_available_error(id: String) -> String:
	if not Database.progression.tricks.has(id):
		return "Truque desconhecido"
	if walking():
		return away_text()
	if dog.sleeping:
		return "Shh... ele está dormindo."
	return requirement_error(Database.progression.tricks[id].get("requirements", {}))


## Por que o cartão do truque está trancado ("" = aberto), curto. Dormindo, passeando ou sem biscoito não tranca.
func trick_closed_text(id: String) -> String:
	if not trick_is_lesson(id):
		for previous: String in Database.progression.tricks:
			if previous == id:
				break
			if not trick_is_lesson(previous) and not bool(progress.tricks.get(previous, false)):
				return "Primeiro o " + str(Database.progression.tricks[previous].name)
	var rules: Dictionary = Database.progression.tricks[id].get("requirements", {})
	if requirement_error(rules) == "" or (_dev_lesson_open and trick_is_lesson(id)):
		return ""
	if rules.has("growth") and requirement_error({"growth": rules.growth}) != "":
		for phase: Dictionary in Database.growth.phases:
			if str(phase.id) == str(rules.growth):
				return "Na fase " + str(phase.name)
	if rules.has("courage_level") and requirement_error({"courage_level": rules.courage_level}) != "":
		return "Precisa de coragem"
	return "Continue a História"


## O mesmo para o cartão do Show.
func trick_show_closed_text() -> String:
	var rules: Dictionary = Database.progression.trick_settings.show
	if _dev_show_open:
		return ""
	if content_day() < int(rules.day):
		return "Continue a História"
	if has_upgrade("dairy"):
		return "Deu lugar à queijaria"
	return "Aprenda os três" if learned_lesson_tricks().size() < int(rules.learned) else ""


func learn_trick_error(id: String) -> String:
	if trick_is_lesson(id):
		return "Aprenda na Aula do Tiro"
	var error := trick_available_error(id)
	if error != "":
		return error
	if bool(progress.tricks.get(id, false)):
		return "Truque já aprendido"
	for previous: String in Database.progression.tricks:
		if previous == id:
			break
		if trick_is_lesson(previous):
			continue
		if not bool(progress.tricks.get(previous, false)):
			return "Aprenda " + str(Database.progression.tricks[previous].name)
	return ""


func learn_trick(id: String) -> String:
	var error := learn_trick_error(id)
	if error != "":
		return error
	_record_trick_learned(id)
	_changed()
	Events.trick_learned.emit(id)
	return ""


func _record_trick_learned(id: String) -> void:
	progress.tricks[id] = true
	if growth.phase_index() >= growth.phase_index("teething"):
		_gain_courage("trick_learned")
	_count("trick_learned")
	_count("trick_learned:" + id)
	_moment_source("learn_trick", id)
	_album_event("trick_learned", {"trick": id})


func perform_trick_error(id: String) -> String:
	if trick_is_lesson(id):
		return "Pratique na Aula do Tiro"
	var error := trick_available_error(id)
	if error != "":
		return error
	if not bool(progress.tricks.get(id, false)):
		return "Aprenda com a Nina na Praça"
	var wait := progress.cooldown_left("trick:" + id, now())
	return "Descansa por " + TimeText.short(wait) if wait > 0 else ""


func perform_trick(id: String) -> String:
	var error := perform_trick_error(id)
	if error != "":
		return error
	var settings: Dictionary = Database.progression.trick_settings
	var effects: Dictionary = settings.perform.duplicate(true)
	dog.apply(effects, now())
	progress.cooldowns["trick:" + id] = now() + float(settings.cooldown)
	_count("trick")
	_count("trick:" + id)
	_moment_source("trick")
	_changed()
	Events.dog_action.emit(StringName(Database.progression.tricks[id].animation))
	return ""


# --- Ações do Tiro ---------------------------------------------------------

func feed(item_id: String, trick_offer: Dictionary = {}) -> bool:
	var useful := _need_is_low("hunger")
	var effects: Dictionary = Database.items.get(item_id, {}).get("feed", {})
	if (walking() and _forced_meal == "") or effects.is_empty() or inventory.count(item_id) < 1:
		return false
	# `quality` ("perfect") vem do gesto desenhado e não faz parte da oferta: só decide o tamanho do bônus.
	var plain_offer := trick_offer.duplicate()
	plain_offer.erase("quality")
	var trick := str(trick_offer.id) if not trick_offer.is_empty() and plain_offer == meal_trick_offer(item_id) else ""
	var perfect_trick := trick != "" and str(trick_offer.get("quality", "")) == "perfect"
	inventory.remove(item_id)
	dog.apply(effects, now())
	var dessert := meal_dessert(item_id)
	_register_meal(item_id, trick, perfect_trick)
	if dessert:
		Events.tiro_said.emit(str(Database.week_story.get("food_lesson", {}).get("dessert", "Sobremesa! Não vale patinha.")))
	if not is_meal_item(item_id) and food_lesson_done() and not progress.seen.has("snack_note"):
		progress.seen["snack_note"] = true  # primeira vez que ele ganha um lanche: ele não conta como refeição
		Events.tiro_said.emit(str(Database.week_story.get("food_lesson", {}).get("snack", "")))
	_count("feed")
	_count("feed:" + item_id)
	growth.firsts["food:" + item_id] = true
	_note_fed_dish(item_id)
	_taste(item_id)
	_album_event("fed", {"item": item_id, "growth_food": Database.items.get(item_id, {}).has("growth")})
	_care_useful("feed", useful)
	_care_reward("feed", useful)
	if item_id == "herb_fish":
		_moment_source("herb_fish")  # o ômega-3 deixa o pelo brilhante: 1 momento de Pelagem (com teto)
	_changed()
	Events.dog_action.emit(&"feed")
	return true


## Carinho útil rende um momento; devolve o ganho efetivo (0 ou 1). `zone` = onde o dedo ficou
## (`head`, `chin`, `belly`); o lugar favorito dá mais Felicidade, rola de barriga para cima e é revelado na 1ª vez.
func pet(zone: String = "") -> int:
	if walking(): return 0
	var useful := _need_is_low("happiness")
	var loved := zone != "" and zone == favorite_spot()
	dog.apply(Database.actions.get("pet_favorite" if loved else "pet", {}), now())
	_count("pet")
	_album_event("petted")
	var gained := 0
	if _care_useful("pet", useful):
		gained = _moment_source("pet")
	if loved:
		var first := not growth.firsts.has("fav_spot")
		var where := str(Database.growth.gestures.spots[zone])
		if first:
			growth.firsts["fav_spot"] = true
			_diary("spot", where)
			Events.tiro_said.emit("Ama carinho %s!" % where)
		Events.favorite_spot_loved.emit(zone, first)
	_changed()
	Events.dog_action.emit(&"pet")
	return gained


## Lugar favorito deste save, fixo pela semente (como a comida favorita).
func favorite_spot() -> String:
	var spots: Array = Database.growth.gestures.spots.keys()
	return str(spots[absi(hash("spot:%d" % growth.taste_seed)) % spots.size()])


func favorite_spot_found() -> bool:
	return growth.firsts.has("fav_spot")


# --- Esconde-esconde (Cuidar é crescer, etapa 04) ---

## Petiscos (`treat: true`) que há na mochila, na ordem do catálogo.
func hide_treats() -> Array[String]:
	var result: Array[String] = []
	for id: String in Database.items:
		if Database.items[id].get("treat", false) and inventory.count(id) > 0: result.append(id)
	return result


func hide_unlocked() -> bool:
	return growth.phase_index() >= growth.phase_index(str(Database.growth.gestures.hide_seek.phase))


## Trocas dos copinhos na fase atual.
func hide_swaps() -> int:
	return int(Database.growth.gestures.hide_seek.swaps.get(growth.phase, 0))


func hide_and_seek_error(item: String) -> String:
	if walking(): return away_text()
	if dog.sleeping: return "Shh... ele está dormindo."
	if not hide_unlocked(): return "Ele ainda é pequeno para esse jogo."
	if not Database.items.get(item, {}).get("treat", false): return "Isso não é um petisco."
	if inventory.count(item) < 1: return "Falta o petisco."
	return ""


## Começa uma rodada: consome 1 petisco e deixa a rodada pendente até `finish_hide_and_seek`.
func hide_and_seek(item: String) -> String:
	var error := hide_and_seek_error(item)
	if error != "": return error
	inventory.remove(item)
	hide_pending = true
	note_play("open", "copinhos")
	_changed()
	return ""


## Fim da rodada (acertando ou não): o Tiro come o petisco, ganha Felicidade e o momento de Esperteza
## (respeita o teto do período). Devolve o momento ganho (0 ou 1); sem rodada pendente não faz nada.
func finish_hide_and_seek(found: bool) -> int:
	if not hide_pending: return 0
	hide_pending = false
	dog.apply(Database.actions.get("hide", {}), now())
	_count("hide")
	if found: _count("hide_found")
	note_play("end", "copinhos", {"estrelas": int(found)})
	var gained := _moment_source("hide")
	_changed()
	Events.dog_action.emit(&"hide")
	return gained


func pet_growth_info() -> Dictionary:
	return _care_moment_info("brave", "Carinho", "happiness")


func play_growth_info() -> Dictionary:
	return _care_moment_info("smart", "Brincar", "happiness")


var _dev_ball_open := false
var _dev_rain_open := false
var _dev_run_open := false


func yard_rules() -> Dictionary:
	return Database.growth.week_play


## Brincadeiras ligadas a um objeto (`week_play.opens`): abrem por algo que o Tiro ganhou, não pelo capítulo.
func yard_open(kind: String) -> bool:
	if _dev_ball_open and kind == "ball":
		return true
	if _dev_rain_open and kind == "catch":
		return true
	if _dev_run_open and kind == "run":
		return true
	var opens: Dictionary = yard_rules().get("opens", {})
	if opens.has(kind):
		var rule: Dictionary = opens[kind]
		if rule.has("delivered"):
			return goal_value({"type": "week_delivered", "key": str(rule.delivered)}) >= 1
		if rule.has("stat"):
			# `or_stat`: quem já está no passo da história que pede a brincadeira nunca fica preso.
			return progress.stat(str(rule.stat)) >= int(rule.get("min", 1)) or (rule.has("or_stat") and progress.stat(str(rule.or_stat)) >= 1)
		return false
	return content_day() >= int(yard_rules().days.get(kind, 999999))


## Por que a brincadeira ainda está trancada (curto, para o cartão e o aviso).
func yard_lock_text(kind: String) -> String:
	var rule: Dictionary = yard_rules().get("opens", {}).get(kind, {})
	return str(rule.get("reason", "Continue a História"))


func yard_error(kind: String) -> String:
	if kind not in ["ball", "catch", "run", "air"]: return "Brincadeira desconhecida."
	if not yard_open(kind): return yard_lock_text(kind)
	if walking(): return away_text()
	if dog.sleeping: return "Shh... ele está dormindo."
	return ""


func _yard_period() -> String:
	return moment_period(week_now())


func yard_rewards_left(kind: String) -> int:
	var used := int(week.play.get("used", {}).get(_yard_period(), {}).get(kind, 0))
	return maxi(0, int(yard_rules().limit) - used)


func yard_record(kind: String = "ball") -> int:
	# A Bolinha nova tem outra escala de pontos: o recorde antigo não vale.
	if kind == "ball" and int(week.play.get("ball_v", 0)) < 4:
		return 0
	# A Chuva nova também.
	if kind == "catch" and int(week.play.get("rain_v", 0)) < 1:
		return 0
	if kind == "run" and int(week.play.get("run_v", 0)) < 1:
		return 0
	return int(week.play.get("best" if kind == "ball" else "best_" + kind, 0))


## Nível da Bolinha (1 a 10); 3 patinhas sobem, nunca desce.
func yard_ball_level() -> int:
	return clampi(int(week.play.get("ball_level", 1)), 1, (YardBall.data().levels as Array).size())


func yard_ball_tutorial_seen() -> bool:
	return bool(progress.seen.get("yard_ball_tutorial", false))


func see_yard_ball_tutorial() -> void:
	mark_seen(["yard_ball_tutorial"] as Array[String])


# --- Bolinha: barra de nível, coleção de bolinhas e desafio do dia ---

func _ball_xp() -> int:
	return clampi(int(week.play.get("ball_xp", 0)), 0, 99)


func _ball_seals() -> int:
	return maxi(0, int(week.play.get("ball_seals", 0)))


func _ball_master() -> bool:
	return bool(week.play.get("ball_master", false))


func _ball_master_score() -> int:
	return int(YardBall.data().progress.master_score)


## {level, xp (0 a 99), max, next_text, master, master_score}.
func ball_progress() -> Dictionary:
	var levels: Array = YardBall.data().levels
	var level := yard_ball_level()
	var top := level >= levels.size()
	var next_text := ""
	if not top:
		next_text = str(levels[_yard_next_level("ball", level) - 1].text)
	elif _ball_master():
		next_text = "Mestre das bolinhas!"
	else:
		next_text = "Mestre: %d pontos" % _ball_master_score()
	return {"level": level, "xp": 0 if top else _ball_xp(), "max": top, "next_text": next_text,
			"master": _ball_master(), "master_score": _ball_master_score()}


## Desafio de hoje, sorteado uma vez por dia do Tiro (relógio atrasado não reabre).
func _ball_challenge_entry() -> Dictionary:
	var saved: Dictionary = week.play.get("ball_challenge", {})
	var day := week_day_number()
	if not saved.is_empty() and day <= int(saved.get("day", 0)) and not _ball_challenge_def(str(saved.get("kind", ""))).is_empty():
		return saved
	var pool: Array = []
	for def: Dictionary in YardBall.data().challenge.list:
		if yard_ball_level() >= int(def.min_level):
			pool.append(str(def.kind))
	var salt := int(week.play.get("ball_salt", 0))
	saved = {"day": day, "kind": pool[absi(hash("ball:%d:%d:%d" % [growth.taste_seed, day, salt])) % pool.size()], "have": 0, "done": false}
	week.play["ball_challenge"] = saved
	return saved


func _ball_challenge_def(kind: String) -> Dictionary:
	for def: Dictionary in YardBall.data().challenge.list:
		if str(def.kind) == kind:
			return def
	return {}


## {kind, text, icon (imagem de yard_ball_art.json), have, need, done, seals}.
func ball_challenge() -> Dictionary:
	var saved := _ball_challenge_entry()
	var def := _ball_challenge_def(str(saved.kind))
	return {"kind": str(def.kind), "text": "%d %s" % [int(def.need), str(def.text)], "icon": str(def.icon),
			"have": int(saved.have), "need": int(def.need), "done": bool(saved.done), "seals": _ball_seals()}


func _ball_skin_def(id: String) -> Dictionary:
	for skin: Dictionary in YardBall.data().skins:
		if str(skin.id) == id:
			return skin
	return {}


## [have, need] de uma bolinha; é dela quando have >= need.
func _ball_skin_goal(skin: Dictionary) -> Array[int]:
	var unlock: Dictionary = skin.get("unlock", {})
	if unlock.has("level"):
		return [mini(yard_ball_level(), int(unlock.level)), int(unlock.level)]
	if unlock.has("seals"):
		return [mini(_ball_seals(), int(unlock.seals)), int(unlock.seals)]
	if unlock.has("master"):
		return [1 if _ball_master() else 0, 1]
	return [1, 1]


func _ball_skin_owned(id: String) -> bool:
	var skin := _ball_skin_def(id)
	if skin.is_empty():
		return false
	var goal := _ball_skin_goal(skin)
	return goal[0] >= goal[1]


func _ball_owned_ids() -> Array[String]:
	var ids: Array[String] = []
	for skin: Dictionary in YardBall.data().skins:
		if _ball_skin_owned(str(skin.id)):
			ids.append(str(skin.id))
	return ids


## [{id, name, owned, how_text, have, need, new}] na ordem da grade.
func ball_skins() -> Array:
	var list := []
	var seen: Array = week.play.get("ball_seen", [])
	for skin: Dictionary in YardBall.data().skins:
		var id := str(skin.id)
		var goal := _ball_skin_goal(skin)
		var owned := goal[0] >= goal[1]
		var how := str(skin.how)
		if not owned and (skin.unlock as Dictionary).has("seals"):
			how = "Desafios do dia: %d/%d" % [goal[0], goal[1]]
		list.append({"id": id, "name": str(skin.name), "owned": owned, "how_text": how, "have": goal[0], "need": goal[1],
				"new": owned and id != "red" and id not in seen})
	return list


## Bolinha em uso (escolha inválida ou perdida = a vermelhinha).
func ball_skin() -> String:
	var id := str(week.play.get("ball_skin", "red"))
	return id if _ball_skin_owned(id) else "red"


func use_ball_skin(id: String) -> String:
	if _ball_skin_def(id).is_empty():
		return "Essa bolinha não existe."
	for skin: Dictionary in ball_skins():
		if skin.id == id and not bool(skin.owned):
			return str(skin.how_text)
	week.play["ball_skin"] = id
	_changed()
	return ""


func see_ball_skins() -> void:
	week.play["ball_seen"] = _ball_owned_ids()
	_changed()


## `level` > 0 = uma fase do caminho (`yard_path`): precisa estar aberta. 0 = a fase escolhida por último ou a da frente.
func start_yard_round(kind: String, level: int = 0) -> Dictionary:
	var error := yard_error(kind)
	if error != "": return {"error": error}
	if level > 0:
		error = yard_stage_error(kind, level)
		if error != "": return {"error": error}
		_yard_pick[kind] = level
	if not _yard_round.is_empty(): return {"error": "Termine a brincadeira aberta."}
	_yard_serial += 1
	var variant_day := {"squeak": yard_open("squeak") and inventory.count("squeaky_ball") > 0}
	_yard_round = {
		"id": _yard_serial, "kind": kind, "variant": variant_day, "turn": 0, "score": 0,
		"hideout": randi_range(0, yard_rules().hideouts.size() - 1),
		"since": _yard_seconds(),
	}
	if kind == "ball":
		_plan_yard_ball("")
	elif kind == "catch":
		_plan_yard_rain()
	elif kind == "run":
		_plan_yard_run()
	_note_yard("open", kind, int(_yard_round.get("level", 0)))
	return _yard_round.duplicate(true)


## Sorteia a partida da Bolinha (nível atual, semente nova) e guarda na rodada: `level`, `seed`, `plan` e `tutorial`.
func _plan_yard_ball(friend: String) -> void:
	var balls: Dictionary = YardBall.data().balls
	var opts := {"balls": int(balls.squeak if _yard_round.variant.squeak else balls.normal), "duo": friend,
			"avoid": str(week.play.get("ball_scene", ""))}
	_yard_round["level"] = yard_stage_level("ball")
	_yard_round["seed"] = randi() % 1000000000
	_yard_round["plan"] = YardBall.plan(int(_yard_round.level), int(_yard_round.seed), opts)
	_yard_round["tutorial"] = not yard_ball_tutorial_seen()


## Plano da rodada aberta ({} se o id não é a Bolinha aberta).
func yard_ball_plan(id: int) -> Dictionary:
	if _yard_round.get("id") != id or _yard_round.get("kind") != "ball":
		return {}
	return (_yard_round.plan as Dictionary).duplicate(true)


## Fecha a Bolinha: refaz a partida pelo relatório (`YardBall.Run.report()`) sobre o plano da rodada. Relatório vazio =
## 0 ponto; de outra semente ou nível é recusado ({}). Devolve {done, score, record, new_record, paws, level, level_up,
## coins (todas as ganhas), level_coins, happiness, smart, rewarded, brought, friend_brought, xp_before, xp_after,
## xp_gain, missing (pontos para a próxima patinha; 0 com 3), challenge {before, after, need, done_now},
## challenge_coins, new_skins, master_now}.
func yard_ball_finish(id: int, report: Dictionary, live: YardBall.Run = null) -> Dictionary:
	if _yard_round.get("id") != id or not _yard_valid(id, "ball"):
		return {}
	if not report.is_empty() and (int(report.get("seed", -1)) != int(_yard_round.seed) or int(report.get("level", -1)) != int(_yard_round.level)):
		return {}
	var plan: Dictionary = _yard_round.plan
	# A tela entrega a partida que acabou de rodar (`live`, mesmo motor): refazer tudo aqui congelaria um celular fraco
	# por mais de um segundo. Sem ela (robô, testes), a partida é refeita pelos toques.
	var run := live
	if run == null or not run.done or int(run.plan.get("seed", -1)) != int(_yard_round.seed) or run.level != int(_yard_round.level):
		run = YardBall.replay(plan, report)
	var level := int(_yard_round.level)
	_yard_round.score = run.score
	_yard_round.turn = run.throws
	if _yard_round.has("duo"):
		_yard_round["friend_score"] = run.friend_brought
	# A primeira partida nova zera o recorde antigo.
	if int(week.play.get("ball_v", 0)) < 4:
		week.play.erase("best")
		week.play.erase("daily")
		week.play["ball_v"] = 4
	var previous := yard_record()
	var owned_before := _ball_owned_ids()
	var paws := YardBall.paws_of(run)
	var top := (YardBall.data().levels as Array).size()
	var progression: Dictionary = YardBall.data().progress
	# Desafio antes de subir de nível (é o que valia na partida).
	var challenge := _ball_challenge_entry()
	var goal := _ball_challenge_def(str(challenge.kind))
	var challenge_result := {"before": int(challenge.have), "after": int(challenge.have), "need": int(goal.need), "done_now": false}
	var challenge_coins := 0
	if not bool(challenge.done):
		challenge["have"] = mini(int(goal.need), int(challenge.have) + int(run.tally().get(str(challenge.kind), 0)))
		challenge_result.after = int(challenge.have)
		if int(challenge.have) >= int(goal.need):
			challenge["done"] = true
			challenge_result.done_now = true
			challenge_coins = int(YardBall.data().challenge.coins)
			week.play["ball_seals"] = _ball_seals() + 1
			coins += challenge_coins
	# Barra do nível: 3 patinhas sobem na hora; 2 e 1 enchem a barra (partida completa).
	var xp_before := 0 if yard_ball_level() >= top else _ball_xp()
	var xp_gain := 0
	if level < top and level >= yard_ball_level():
		if paws >= 3:
			xp_gain = 100 - xp_before
		elif run.done and paws > 0 and (paws == 2 or not YardBall.goal(level).is_empty() or run.hits >= int(progression.min_hits)):
			xp_gain = int(progression.paws_xp[paws - 1])
	var stars_before := yard_stage_stars("ball", level)
	_note_stage_stars("ball", level, paws if paws >= 3 or (run.done and (paws == 2 or not YardBall.goal(level).is_empty() or run.hits >= int(progression.min_hits))) else 0)
	var level_up := xp_gain > 0 and xp_before + xp_gain >= 100
	var level_coins := 0
	if level_up:
		week.play["ball_level"] = _yard_next_level("ball", level)
		week.play["ball_xp"] = 0
		level_coins = (level + 1) * int(YardBall.data().rewards.level_coins)
		coins += level_coins
	elif xp_gain > 0:
		week.play["ball_xp"] = xp_before + xp_gain
	var master_now := level >= top and run.done and run.score >= _ball_master_score() and not _ball_master()
	if master_now:
		week.play["ball_master"] = true
	if yard_ball_level() >= top:
		_album_event("ball_level", {"ball_level": yard_ball_level()})
	var new_skins: Array[String] = []
	for owned_id: String in _ball_owned_ids():
		if owned_id not in owned_before:
			new_skins.append(owned_id)
	week.play["ball_scene"] = str(plan.waves[0].scene)
	var result := _finish_yard_round()
	result.coins = int(result.coins) + level_coins + challenge_coins
	result.merge({"xp_before": xp_before, "xp_after": 0 if level_up or yard_ball_level() >= top else _ball_xp(), "xp_gain": xp_gain,
			"missing": 0 if paws >= 3 else maxi(0, int(YardBall.cuts(level)[paws]) - run.value()),
			"goal": YardBall.goal(level), "goal_have": run.value(),
			"challenge": challenge_result, "challenge_coins": challenge_coins, "new_skins": new_skins, "master_now": master_now,
			"paws": paws, "level": yard_ball_level(), "played_level": level, "level_up": level_up, "level_coins": level_coins,
			"stars": yard_stage_stars("ball", level), "stars_before": stars_before,
			"new_record": run.score > previous, "brought": run.tiro_brought, "friend_brought": run.friend_brought, "throws": run.throws}, true)
	_note_yard("end", "ball", level, result.merged({"score": run.score}))
	return result


func cancel_yard_round(id: int) -> void:
	if _yard_round.get("id") == id:
		_note_yard("quit", str(_yard_round.kind), 0)
		_yard_round.clear()


func _yard_valid(id: int, kind: String) -> bool:
	return _yard_round.get("id") == id and _yard_round.get("kind") == kind and yard_error(kind) == ""


func _yard_seconds() -> float:
	return Time.get_ticks_msec() / 1000.0


# --- Caminho do quintal: fases, estrelas e porteiras (docs/plans/caminho_quintal) ---
## Cada fase é a Bolinha ou a Chuva num nível (alternadas: Bolinha 1, Chuva 1, Bolinha 2...). As patinhas da melhor
## partida são as estrelas da fase; 1 estrela abre a próxima; a cada `per_gate` fases há uma porteira que pede um total
## de estrelas e guarda um baú. Números em `growth.json → week_play.path`.

## As três brincadeiras do caminho. A ordem das fases é a lista `growth.json → week_play.path.stages` ([jogo, nível]).
const PATH_KINDS: Array[String] = ["ball", "catch", "run"]


func yard_path_rules() -> Dictionary:
	return yard_rules().path


func _yard_kind_data(kind: String) -> Dictionary:
	match kind:
		"ball": return YardBall.data()
		"catch": return YardRain.data()
	return YardRun.data()


func _yard_kind_top(kind: String) -> int:
	return (_yard_kind_data(kind).levels as Array).size()


## Nível em que a pessoa está naquela brincadeira.
func _yard_kind_level(kind: String) -> int:
	match kind:
		"ball": return yard_ball_level()
		"catch": return yard_rain_level()
	return yard_run_level()


func yard_stage_count() -> int:
	return (yard_path_rules().stages as Array).size()


func yard_stage_kind(index: int) -> String:
	return str(yard_path_rules().stages[index][0])


func yard_stage_game_level(index: int) -> int:
	return int(yard_path_rules().stages[index][1])


## Lugar da fase no caminho (0 = a primeira); -1 se não é do caminho.
func yard_stage_index(kind: String, level: int) -> int:
	var stages: Array = yard_path_rules().stages
	for i in stages.size():
		if str(stages[i][0]) == kind and int(stages[i][1]) == level:
			return i
	return -1


## Nível que se ganha ao passar de `level`: o da próxima fase daquela brincadeira no caminho (ele pula alguns).
func _yard_next_level(kind: String, level: int) -> int:
	if yard_stage_index(kind, level) >= 0:
		for next in range(level + 1, _yard_kind_top(kind) + 1):
			if yard_stage_index(kind, next) >= 0:
				return next
	return mini(level + 1, _yard_kind_top(kind))


## Melhor nota da fase (0 a 3). Quem já tinha passado do nível antes do caminho existir fica com 2.
func yard_stage_stars(kind: String, level: int) -> int:
	var key := "%s:%d" % [kind, level]
	var stored: Dictionary = week.play.get("path_stars", {})
	if stored.has(key):
		return clampi(int(stored[key]), 0, 3)
	return 2 if level < _yard_kind_level(kind) else 0


func _note_stage_stars(kind: String, level: int, stars: int) -> void:
	if yard_stage_index(kind, level) < 0 or stars <= yard_stage_stars(kind, level):
		return
	var stored: Dictionary = week.play.get("path_stars", {})
	stored["%s:%d" % [kind, level]] = stars
	week.play["path_stars"] = stored


## Estrelas somadas. As de fases que saíram do caminho continuam contando: o total nunca desce.
func yard_stars_total() -> int:
	var total := 0
	for index in yard_stage_count():
		total += yard_stage_stars(yard_stage_kind(index), yard_stage_game_level(index))
	var stored: Dictionary = week.play.get("path_stars", {})
	for key: String in stored:
		var parts := key.split(":")
		if parts.size() == 2 and yard_stage_index(parts[0], int(parts[1])) < 0:
			total += clampi(int(stored[key]), 0, 3)
	return mini(total, yard_stage_count() * 3)


## Fase mais adiante que já dá para jogar (1 a 20): é o "chegue à fase 3" das missões.
func yard_stage_reached() -> int:
	var reached := 1
	while reached < yard_stage_count() and yard_stage_open(reached):
		reached += 1
	return reached


## O caminho visto pelas missões e pelo crescer: três contadores calculados (nunca somados à mão).
## `path_stage` = fase alcançada, `path_stars` = estrelas somadas, `path_gate` = portões abertos.
func _sync_path_stats() -> void:
	progress.stats["path_stage"] = yard_stage_reached()
	progress.stats["path_stars"] = yard_stars_total()
	progress.stats["path_gate"] = yard_gates_open()
	progress.stats["lake_stars"] = lake_star_total()
	var kinds := lake_star_kinds()
	progress.stats["lake_well"] = kinds.well
	progress.stats["lake_giant"] = kinds.giant
	progress.stats["lake_rare"] = kinds.rare
	progress.stats["box_level"] = box_level()
	progress.stats["play_stars"] = yard_stars_total() + lake_star_total()  # quintal e lagoa juntos: o crescer pede estrelas, não o lugar


## Estrelas do quintal e da lagoa que ainda dá para trocar. O total (`play_stars`), que abre lugares e conta para crescer,
## nunca diminui: o que já foi trocado fica anotado à parte, em `week.star_paws`.
func stars_to_trade() -> int:
	var spent := 0
	for key: String in week.star_paws:
		spent += int(week.star_paws[key])
	return maxi(0, yard_stars_total() + lake_star_total() - spent)


func star_paw_price() -> int:
	return int(Database.growth.get("star_paw", {}).get("stars", 10))


## Estrelas no lugar de um dia de prato: cada troca dá uma patinha. Só enquanto a fase pede patinhas; pode pular quantos
## dias as estrelas pagarem (pedido do Vitor, 01/01/2027).
func star_paw_error() -> String:
	if not food_lesson_done():
		return "Primeiro aprenda o dia e a noite"
	var missing := false
	for req: Dictionary in growth_info().requirements:
		if str(req.get("counter", "")) == "well_fed_day" and not bool(req.done):
			missing = true
	if not missing:
		return "Não falta patinha agora"
	var short := star_paw_price() - stars_to_trade()
	return "" if short <= 0 else ("Falta 1 estrela" if short == 1 else "Faltam %d estrelas" % short)


func buy_star_paw() -> String:
	var error := star_paw_error()
	if error != "":
		return error
	_week_touch()
	var day := _routine_day_number()
	# Chave = o dia; da segunda troca do mesmo dia em diante, "12#2", "12#3"...
	var key := str(day)
	var turn := 1
	while week.star_paws.has(key):
		turn += 1
		key = "%d#%d" % [day, turn]
	week.star_paws[key] = star_paw_price()
	_count("well_fed_day")
	_count("star_paw")
	Events.paw_earned.emit(day)
	_changed()
	return ""


## Atalho DEV: pega peixes de verdade no mapa da lagoa (2 estrelas em cada) até ter `target`, e abre os cantos no caminho.
func _dev_lake(counter: String, target: int) -> void:
	if counter == "lake_rare" and progress.stat(counter) < target:
		fishing.stars["fish_lambari"] = [1, 1, 0]
		fishing.shiny["caught"] = {"fish_lambari": 1}
	for place: Dictionary in LakeStars.places():
		for id: String in place.fish:
			_sync_path_stats()
			if progress.stat(counter) >= target:
				return
			if not LakeStars.goals(id).is_empty() and lake_star_total() < 18:
				fishing.stars[id] = [1, 1, int(counter == "lake_giant")]
			_sync_path_stats()
			while lake_place_ready() != "":
				if open_lake_place(lake_place_ready()).is_empty():
					break


## Atalho DEV: a próxima fase do quintal ainda sem `stars` estrelas (ou a fase `index`) fica jogada, com essas estrelas.
## Devolve {error} ou {index}.
func dev_skip_stage(stars: int, index: int = -1) -> Dictionary:
	if not BuildInfo.is_dev():
		return {"error": "Só na versão DEV"}
	if index >= 0 and not yard_stage_open(index):
		index = -1
	# Primeiro o que ainda não tem nenhuma estrela; depois, o que dá para melhorar.
	for want: int in [1, stars]:
		if index >= 0:
			break
		for i in yard_stage_count():
			if yard_stage_open(i) and yard_stage_stars(yard_stage_kind(i), yard_stage_game_level(i)) < want:
				index = i
				break
	if index < 0:
		return {"error": "Nada para pular: abra o portão" if yard_gates_open() < (yard_path_rules().gates as Array).size() else "O caminho já está completo"}
	var kind := yard_stage_kind(index)
	_note_stage_stars(kind, yard_stage_game_level(index), stars)
	_count("play")
	_count("yard:" + kind)
	if kind != "ball":
		_count("play_" + kind)
	_sync_path_stats()
	_changed()
	return {"index": index}


## Atalho DEV: pesca de verdade (entrega, recordes, missões) o peixe `id`, ou o próximo que ainda não tem `stars` estrelas.
## `rare` = o raro dele também. Devolve {error} ou o resultado de `lake_finish`.
func dev_skip_fish(stars: int, id: String = "", rare: bool = false) -> Dictionary:
	if not BuildInfo.is_dev():
		return {"error": "Só na versão DEV"}
	if not LakeStars.active() or current_rod() == "":
		return {"error": "A lagoa ainda não abriu"}
	# Primeiro quem ainda não tem estrela nenhuma; depois, quem dá para melhorar.
	for star: int in [0, stars - 1]:
		for one: Dictionary in LakeStars.places():
			for fish_id: String in one.fish:
				if id == "" and lake_fish_open(fish_id) and not LakeStars.goals(fish_id).is_empty() \
						and (not lake_fish_rare(fish_id) if rare else lake_fish_stars(fish_id)[star] == 0):
					id = fish_id
	if id == "" or LakeStars.goals(id).is_empty():
		return {"error": "Nada para pular: abra o próximo canto"}
	if not lake_fish_open(id):
		return {"error": "Esse canto ainda está fechado"}
	var size: float = [0.3, 0.6, 0.9][stars - 1]
	var index := LakeFishing.class_index(size)
	fishing.cast = {"lake": true, "state": "fighting", "fish": id, "bait": str(LakeFishing.species_def(id).bait)}
	return _lake_deliver({"caught": true, "fish": id, "legend": false, "cm": LakeGrowth.cm_of(id, size), "class": str(Database.fishing.classes[index].id),
		"class_index": index, "qty": 1 if storage_error({id: 1}) == "" else 0, "perfect": stars == 3, "paws": stars, "knots_lost": 3 - stars,
		"q": [0.3, 0.7, 0.95][stars - 1], "size": size, "weak": "", "first": false, "record": false, "previous_cm": 0.0, "xp": 0,
		"level": fishing_level(), "level_up": false, "streak": fishing.streak, "bubbles": 0, "items": {}, "chest": {}, "coins": 0, "full": "",
		"reason": "", "why": "", "help": "", "piece": "", "challenge": {}, "almanac": [], "new_floats": [], "quick": false, "calm": true,
		"night": false, "shiny": rare, "stars": [], "new_stars": [], "visit": ""})


## Atalho DEV: enche a caixa do Feirante com três pratos novos que fecham, valendo `stars` estrelas. Quem manda é `box_send`.
func dev_fill_box(stars: int) -> String:
	if not BuildInfo.is_dev():
		return "Só na versão DEV"
	if not box_open():
		return "A caixa ainda não chegou"
	var order := _box_order()
	var dishes: Variant = BoxRules.plan(order, {}, {}, week.box.get("seen", {}), int(order.day))
	if dishes == null:
		dishes = BoxRules.plan(order, {}, {}, {}, int(order.day))
	if dishes == null:
		return "Esta caixa não fecha"
	week.box["inside"] = {}
	for dish: Dictionary in dishes:
		var item := DishRules.make_id(str(dish.t), dish.it)
		inventory.add(item, 1)
		week.box.inside[str(dish.t)] = item
	week.box["paid"] = maxi(0, int(Database.merchant_box.value) - stars)
	_changed()
	return ""


## Atalho DEV: anda no caminho de verdade até o contador valer `target` (2 estrelas em cada fase).
func _dev_path(counter: String, target: int) -> void:
	for index in yard_stage_count():
		_sync_path_stats()
		if progress.stat(counter) >= target:
			return
		var per := int(yard_path_rules().per_gate)
		if index > 0 and index % per == 0:
			week.play["path_gates"] = maxi(yard_gates_open(), index / per)
			_sync_path_stats()
			if progress.stat(counter) >= target:
				return
		_note_stage_stars(yard_stage_kind(index), yard_stage_game_level(index), 2)
	_sync_path_stats()


func yard_gates_open() -> int:
	return clampi(int(week.play.get("path_gates", 0)), 0, (yard_path_rules().gates as Array).size())


## A fase `index` dá para jogar? A primeira sempre; as outras com 1 estrela na anterior e a porteira do trecho aberta.
func yard_stage_open(index: int) -> bool:
	if index <= 0:
		return index == 0
	if index >= yard_stage_count():
		return false
	var kind := yard_stage_kind(index)
	var level := yard_stage_game_level(index)
	if yard_stage_stars(kind, level) > 0:
		return true
	var per := int(yard_path_rules().per_gate)
	if index % per == 0 and yard_gates_open() < index / per:
		return false
	return yard_stage_stars(yard_stage_kind(index - 1), yard_stage_game_level(index - 1)) > 0


func yard_stage_error(kind: String, level: int) -> String:
	var index := yard_stage_index(kind, level)
	if index < 0: return "Essa fase não existe."
	return "" if yard_stage_open(index) else "Ganhe uma estrela na fase anterior."


## Nível da próxima partida sem escolha: o da fase tocada por último, senão a fase aberta mais adiante.
func yard_stage_level(kind: String) -> int:
	var picked := int(_yard_pick.get(kind, 0))
	if picked > 0 and yard_stage_error(kind, picked) == "":
		return picked
	if (kind == "ball" and _dev_ball_open) or (kind == "catch" and _dev_rain_open) or (kind == "run" and _dev_run_open):
		return _yard_kind_level(kind)
	var best := 1
	for level in range(1, _yard_kind_top(kind) + 1):
		if yard_stage_open(yard_stage_index(kind, level)):
			best = level
	return best


## O caminho inteiro para a tela: {stages [{index, kind, level, stars, open, text}], gates [{index (da porteira),
## after (fase antes dela), need, coins, name, open, ready}], stars, max_stars, here (fase da frente),
## next_gate (-1 = todas abertas)}.
func yard_path() -> Dictionary:
	var stages: Array[Dictionary] = []
	var here := 0
	for index in yard_stage_count():
		var kind := yard_stage_kind(index)
		var level := yard_stage_game_level(index)
		var cfg: Dictionary = _yard_kind_data(kind).levels[level - 1]
		var open := yard_stage_open(index)
		if open:
			here = index
		stages.append({"index": index, "kind": kind, "level": level, "stars": yard_stage_stars(kind, level), "open": open, "text": str(cfg.get("text", ""))})
	var total := yard_stars_total()
	var gates: Array[Dictionary] = []
	var per := int(yard_path_rules().per_gate)
	var next_gate := -1
	var list: Array = yard_path_rules().gates
	for i in list.size():
		var opened := i < yard_gates_open()
		if not opened and next_gate < 0:
			next_gate = i
		gates.append({"index": i, "after": (i + 1) * per - 1, "need": int(list[i].stars), "coins": int(list[i].coins), "name": str(list[i].name),
				"open": opened, "ready": not opened and i == yard_gates_open() and total >= int(list[i].stars)})
	return {"stages": stages, "gates": gates, "stars": total, "max_stars": yard_stage_count() * 3, "here": here, "next_gate": next_gate}


func open_yard_gate_error(index: int) -> String:
	var list: Array = yard_path_rules().gates
	if index < 0 or index >= list.size(): return "Esse portão não existe."
	if index < yard_gates_open(): return "Já está aberto."
	if index > yard_gates_open(): return "Abra o portão anterior primeiro."
	var missing := int(list[index].stars) - yard_stars_total()
	if missing > 0: return "Falta %d estrela." % missing if missing == 1 else "Faltam %d estrelas." % missing
	return ""


## Abre a porteira e entrega o baú (uma vez). Devolve {error} ou {coins}.
func open_yard_gate(index: int) -> Dictionary:
	var error := open_yard_gate_error(index)
	if error != "": return {"error": error}
	week.play["path_gates"] = index + 1
	var prize := int(yard_path_rules().gates[index].coins)
	_grant_automatic("yard_gate:%d" % index, {"coins": prize})
	_count("yard_gate")
	_sync_path_stats()
	_changed()
	return {"coins": prize}


# --- Chuva de petiscos "A torre do Tiro" (motor `YardRain`, docs/plans/chuva) ---

func yard_rain_level() -> int:
	return clampi(int(week.play.get("rain_level", 1)), 1, (YardRain.data().levels as Array).size())


func yard_rain_tutorial_seen() -> bool:
	return bool(progress.seen.get("yard_rain_tutorial", false))


func see_yard_rain_tutorial() -> void:
	mark_seen(["yard_rain_tutorial"] as Array[String])


## Sorteia a partida da Chuva (nível atual, semente nova) e guarda na rodada: `level`, `seed`, `plan` e `tutorial`.
func _plan_yard_rain() -> void:
	_yard_round["level"] = yard_stage_level("catch")
	_yard_round["seed"] = randi() % 1000000000
	_yard_round["plan"] = YardRain.plan(int(_yard_round.level), int(_yard_round.seed))
	_yard_round["tutorial"] = not yard_rain_tutorial_seen()


## Plano da rodada aberta ({} se o id não é a Chuva aberta).
func yard_rain_plan(id: int) -> Dictionary:
	if _yard_round.get("id") != id or _yard_round.get("kind") != "catch":
		return {}
	return (_yard_round.plan as Dictionary).duplicate(true)


func _rain_xp() -> int:
	return clampi(int(week.play.get("rain_xp", 0)), 0, 99)


func _rain_seals() -> int:
	return maxi(0, int(week.play.get("rain_seals", 0)))


func _rain_master() -> bool:
	return bool(week.play.get("rain_master", false))


func _rain_master_score() -> int:
	return int(YardRain.data().progress.master_score)


## {level, xp (0 a 99), max, next_text, master, master_score}.
func rain_progress() -> Dictionary:
	var levels: Array = YardRain.data().levels
	var level := yard_rain_level()
	var top := level >= levels.size()
	var next_text := ""
	if not top:
		next_text = str(levels[_yard_next_level("catch", level) - 1].text)
	elif _rain_master():
		next_text = "Mestre dos petiscos!"
	else:
		next_text = "Mestre: %d pontos" % _rain_master_score()
	return {"level": level, "xp": 0 if top else _rain_xp(), "max": top, "next_text": next_text,
			"master": _rain_master(), "master_score": _rain_master_score()}


func _rain_challenge_def(kind: String) -> Dictionary:
	for def: Dictionary in YardRain.data().challenge.list:
		if str(def.kind) == kind:
			return def
	return {}


## Desafio de hoje, sorteado uma vez por dia do Tiro (relógio atrasado não reabre).
func _rain_challenge_entry() -> Dictionary:
	var saved: Dictionary = week.play.get("rain_challenge", {})
	var day := week_day_number()
	if not saved.is_empty() and day <= int(saved.get("day", 0)) and not _rain_challenge_def(str(saved.get("kind", ""))).is_empty():
		return saved
	var pool: Array = []
	for def: Dictionary in YardRain.data().challenge.list:
		if yard_rain_level() >= int(def.min_level):
			pool.append(str(def.kind))
	saved = {"day": day, "kind": pool[absi(hash("rain:%d:%d" % [growth.taste_seed, day])) % pool.size()], "have": 0, "done": false}
	week.play["rain_challenge"] = saved
	return saved


## {kind, text, icon, have, need, done, seals}.
func rain_challenge() -> Dictionary:
	var saved := _rain_challenge_entry()
	var def := _rain_challenge_def(str(saved.kind))
	return {"kind": str(def.kind), "text": "%d %s" % [int(def.need), str(def.text)], "icon": str(def.icon),
			"have": int(saved.have), "need": int(def.need), "done": bool(saved.done), "seals": _rain_seals()}


func _rain_skin_def(id: String) -> Dictionary:
	for skin: Dictionary in YardRain.data().skins:
		if str(skin.id) == id:
			return skin
	return {}


## [have, need] de um cestinho; é dele quando have >= need.
func _rain_skin_goal(skin: Dictionary) -> Array[int]:
	var unlock: Dictionary = skin.get("unlock", {})
	if unlock.has("level"):
		return [mini(yard_rain_level(), int(unlock.level)), int(unlock.level)]
	if unlock.has("seals"):
		return [mini(_rain_seals(), int(unlock.seals)), int(unlock.seals)]
	if unlock.has("master"):
		return [1 if _rain_master() else 0, 1]
	return [1, 1]


func _rain_skin_owned(id: String) -> bool:
	var skin := _rain_skin_def(id)
	if skin.is_empty():
		return false
	var goal := _rain_skin_goal(skin)
	return goal[0] >= goal[1]


func _rain_owned_ids() -> Array[String]:
	var ids: Array[String] = []
	for skin: Dictionary in YardRain.data().skins:
		if _rain_skin_owned(str(skin.id)):
			ids.append(str(skin.id))
	return ids


## [{id, name, owned, how_text, have, need, new}] na ordem da grade.
func rain_skins() -> Array:
	var list := []
	var seen: Array = week.play.get("rain_seen", [])
	for skin: Dictionary in YardRain.data().skins:
		var id := str(skin.id)
		var goal := _rain_skin_goal(skin)
		var owned := goal[0] >= goal[1]
		var how := str(skin.how)
		if not owned and (skin.unlock as Dictionary).has("seals"):
			how = "Desafios do dia: %d/%d" % [goal[0], goal[1]]
		list.append({"id": id, "name": str(skin.name), "owned": owned, "how_text": how, "have": goal[0], "need": goal[1],
				"new": owned and id != "wicker" and id not in seen})
	return list


## Cestinho em uso (escolha inválida ou perdida = o de palha trançada).
func rain_skin() -> String:
	var id := str(week.play.get("rain_skin", "wicker"))
	return id if _rain_skin_owned(id) else "wicker"


func use_rain_skin(id: String) -> String:
	if _rain_skin_def(id).is_empty():
		return "Esse cestinho não existe."
	for skin: Dictionary in rain_skins():
		if skin.id == id and not bool(skin.owned):
			return str(skin.how_text)
	week.play["rain_skin"] = id
	_changed()
	return ""


func see_rain_skins() -> void:
	week.play["rain_seen"] = _rain_owned_ids()
	_changed()


## Fecha a Chuva: refaz a partida pelo relatório (`YardRain.Run.report()`) sobre o plano da rodada. Relatório vazio =
## 0 ponto; de outra semente ou nível é recusado ({}). Devolve {done, score, record, new_record, paws, level,
## played_level, level_up, coins (todas as ganhas), level_coins, happiness, smart, rewarded, xp_before, xp_after,
## xp_gain, missing (pontos para a próxima patinha; 0 com 3), challenge {before, after, need, done_now},
## challenge_coins, new_skins, master_now, pot (coisas no pote), deliveries}.
func yard_rain_finish(id: int, report: Dictionary, live: YardRain.Run = null) -> Dictionary:
	if _yard_round.get("id") != id or not _yard_valid(id, "catch"):
		return {}
	if not report.is_empty() and (int(report.get("seed", -1)) != int(_yard_round.seed) or int(report.get("level", -1)) != int(_yard_round.level)):
		return {}
	var plan: Dictionary = _yard_round.plan
	var run := live
	if run == null or not run.done or int(run.plan.get("seed", -1)) != int(_yard_round.seed) or run.level != int(_yard_round.level) \
			or bool(run.plan.get("tutorial", false)):
		run = YardRain.replay(plan, report)
	var level := int(_yard_round.level)
	_yard_round.score = run.score
	_yard_round.turn = run.deliveries
	# A primeira partida nova zera o recorde antigo (outra escala).
	if int(week.play.get("rain_v", 0)) < 1:
		week.play.erase("best_catch")
		week.play.erase("daily_catch")
		week.play["rain_v"] = 1
	var previous := yard_record("catch")
	var owned_before := _rain_owned_ids()
	var paws := YardRain.paws_of(run)
	var top := (YardRain.data().levels as Array).size()
	var progression: Dictionary = YardRain.data().progress
	# Desafio antes de subir de nível (é o que valia na partida).
	var challenge := _rain_challenge_entry()
	var goal := _rain_challenge_def(str(challenge.kind))
	var challenge_result := {"before": int(challenge.have), "after": int(challenge.have), "need": int(goal.need), "done_now": false}
	var challenge_coins := 0
	if not bool(challenge.done):
		challenge["have"] = mini(int(goal.need), int(challenge.have) + int(run.tally().get(str(challenge.kind), 0)))
		challenge_result.after = int(challenge.have)
		if int(challenge.have) >= int(goal.need):
			challenge["done"] = true
			challenge_result.done_now = true
			challenge_coins = int(YardRain.data().challenge.coins)
			week.play["rain_seals"] = _rain_seals() + 1
			coins += challenge_coins
	# Barra do nível: 3 patinhas sobem na hora; 2 e 1 enchem a barra (1 só com coisas no pote).
	var xp_before := 0 if yard_rain_level() >= top else _rain_xp()
	var xp_gain := 0
	if level < top and level >= yard_rain_level():
		if paws >= 3:
			xp_gain = 100 - xp_before
		elif run.done and paws > 0 and (paws == 2 or not YardRain.goal(level).is_empty() or run.pot_items >= int(progression.min_pot)):
			xp_gain = int(progression.paws_xp[paws - 1])
	var stars_before := yard_stage_stars("catch", level)
	_note_stage_stars("catch", level, paws if paws >= 3 or (run.done and (paws == 2 or not YardRain.goal(level).is_empty() or run.pot_items >= int(progression.min_pot))) else 0)
	var level_up := xp_gain > 0 and xp_before + xp_gain >= 100
	var level_coins := 0
	if level_up:
		week.play["rain_level"] = _yard_next_level("catch", level)
		week.play["rain_xp"] = 0
		level_coins = (level + 1) * int(YardRain.data().rewards.level_coins)
		coins += level_coins
	elif xp_gain > 0:
		week.play["rain_xp"] = xp_before + xp_gain
	var master_now := level >= top and run.done and run.score >= _rain_master_score() and not _rain_master()
	if master_now:
		week.play["rain_master"] = true
	var new_skins: Array[String] = []
	for owned_id: String in _rain_owned_ids():
		if owned_id not in owned_before:
			new_skins.append(owned_id)
	var result := _finish_yard_round()
	result.coins = int(result.coins) + level_coins + challenge_coins
	result.merge({"xp_before": xp_before, "xp_after": 0 if level_up or yard_rain_level() >= top else _rain_xp(), "xp_gain": xp_gain,
			"missing": 0 if paws >= 3 else maxi(0, int(YardRain.cuts(level)[paws]) - run.value()),
			"goal": YardRain.goal(level), "goal_have": run.value(),
			"challenge": challenge_result, "challenge_coins": challenge_coins, "new_skins": new_skins, "master_now": master_now,
			"paws": paws, "level": yard_rain_level(), "played_level": level, "level_up": level_up, "level_coins": level_coins,
			"stars": yard_stage_stars("catch", level), "stars_before": stars_before,
			"new_record": run.score > previous, "pot": run.pot_items, "deliveries": run.deliveries}, true)
	_note_yard("end", "catch", level, result.merged({"score": run.score}))
	return result


# --- Corrida do quintal (três pistas) ---

func yard_run_level() -> int:
	return clampi(int(week.play.get("run_level", 1)), 1, (YardRun.data().levels as Array).size())


func yard_run_tutorial_seen() -> bool:
	return bool(progress.seen.get("yard_run_tutorial", false))


func see_yard_run_tutorial() -> void:
	mark_seen(["yard_run_tutorial"] as Array[String])


## Sorteia a partida da Corrida (nível atual, semente nova) e guarda na rodada: `level`, `seed`, `plan` e `tutorial`.
func _plan_yard_run() -> void:
	_yard_round["level"] = yard_stage_level("run")
	_yard_round["seed"] = randi() % 1000000000
	_yard_round["plan"] = YardRun.plan(int(_yard_round.level), int(_yard_round.seed))
	_yard_round["tutorial"] = not yard_run_tutorial_seen()


## Plano da rodada aberta ({} se o id não é a Corrida aberta).
func yard_run_plan(id: int) -> Dictionary:
	if _yard_round.get("id") != id or _yard_round.get("kind") != "run":
		return {}
	return (_yard_round.plan as Dictionary).duplicate(true)


func _run_xp() -> int:
	return clampi(int(week.play.get("run_xp", 0)), 0, 99)


func _run_seals() -> int:
	return maxi(0, int(week.play.get("run_seals", 0)))


func _run_master() -> bool:
	return bool(week.play.get("run_master", false))


func _run_master_score() -> int:
	return int(YardRun.data().progress.master_score)


## {level, xp (0 a 99), max, next_text, master, master_score}.
func run_progress() -> Dictionary:
	var levels: Array = YardRun.data().levels
	var level := yard_run_level()
	var top := level >= levels.size()
	var next_text := ""
	if not top:
		next_text = str(levels[_yard_next_level("run", level) - 1].text)
	elif _run_master():
		next_text = "Mestre da corrida!"
	else:
		next_text = "Mestre: %d pontos" % _run_master_score()
	return {"level": level, "xp": 0 if top else _run_xp(), "max": top, "next_text": next_text,
			"master": _run_master(), "master_score": _run_master_score()}


func _run_challenge_def(kind: String) -> Dictionary:
	for def: Dictionary in YardRun.data().challenge.list:
		if str(def.kind) == kind:
			return def
	return {}


## Desafio de hoje, sorteado uma vez por dia do Tiro (relógio atrasado não reabre).
func _run_challenge_entry() -> Dictionary:
	var saved: Dictionary = week.play.get("run_challenge", {})
	var day := week_day_number()
	if not saved.is_empty() and day <= int(saved.get("day", 0)) and not _run_challenge_def(str(saved.get("kind", ""))).is_empty():
		return saved
	var pool: Array = []
	for def: Dictionary in YardRun.data().challenge.list:
		if yard_run_level() >= int(def.min_level):
			pool.append(str(def.kind))
	saved = {"day": day, "kind": pool[absi(hash("run:%d:%d" % [growth.taste_seed, day])) % pool.size()], "have": 0, "done": false}
	week.play["run_challenge"] = saved
	return saved


## {kind, text, icon, have, need, done, seals}.
func run_challenge() -> Dictionary:
	var saved := _run_challenge_entry()
	var def := _run_challenge_def(str(saved.kind))
	return {"kind": str(def.kind), "text": str(def.text), "icon": str(def.icon),
			"have": int(saved.have), "need": int(def.need), "done": bool(saved.done), "seals": _run_seals()}


func yard_run_finish(id: int, report: Dictionary, live: YardRun.Run = null) -> Dictionary:
	if _yard_round.get("id") != id or not _yard_valid(id, "run"):
		return {}
	if not report.is_empty() and (int(report.get("seed", -1)) != int(_yard_round.seed) or int(report.get("level", -1)) != int(_yard_round.level)):
		return {}
	var plan: Dictionary = _yard_round.plan
	var run := live
	if run == null or not run.done or int(run.plan.get("seed", -1)) != int(_yard_round.seed) or run.level != int(_yard_round.level) \
			or bool(run.plan.get("tutorial", false)):
		run = YardRun.replay(plan, report)
	var level := int(_yard_round.level)
	_yard_round.score = run.score
	_yard_round.turn = 1
	# A primeira partida nova zera o recorde antigo (outra escala).
	if int(week.play.get("run_v", 0)) < 1:
		week.play.erase("best_run")
		week.play.erase("daily_run")
		week.play["run_v"] = 1
	var previous := yard_record("run")
	var paws := YardRun.paws_of(run)
	var top := (YardRun.data().levels as Array).size()
	var progression: Dictionary = YardRun.data().progress
	# Desafio antes de subir de nível (é o que valia na partida).
	var challenge := _run_challenge_entry()
	var goal := _run_challenge_def(str(challenge.kind))
	var challenge_result := {"before": int(challenge.have), "after": int(challenge.have), "need": int(goal.need), "done_now": false}
	var challenge_coins := 0
	if not bool(challenge.done):
		challenge["have"] = mini(int(goal.need), int(challenge.have) + int(run.tally().get(str(challenge.kind), 0)))
		challenge_result.after = int(challenge.have)
		if int(challenge.have) >= int(goal.need):
			challenge["done"] = true
			challenge_result.done_now = true
			challenge_coins = int(YardRun.data().challenge.coins)
			week.play["run_seals"] = _run_seals() + 1
			coins += challenge_coins
	# Barra do nível: 3 patinhas sobem na hora; 2 e 1 enchem a barra (1 só com coisas no pote).
	var xp_before := 0 if yard_run_level() >= top else _run_xp()
	var xp_gain := 0
	if level < top and level >= yard_run_level():
		if paws >= 3:
			xp_gain = 100 - xp_before
		elif run.done and paws > 0:
			xp_gain = int(progression.paws_xp[paws - 1])
	var stars_before := yard_stage_stars("run", level)
	_note_stage_stars("run", level, paws if run.done else 0)
	var level_up := xp_gain > 0 and xp_before + xp_gain >= 100
	var level_coins := 0
	if level_up:
		week.play["run_level"] = _yard_next_level("run", level)
		week.play["run_xp"] = 0
		level_coins = (level + 1) * int(YardRun.data().rewards.level_coins)
		coins += level_coins
	elif xp_gain > 0:
		week.play["run_xp"] = xp_before + xp_gain
	var master_now := level >= top and run.done and run.score >= _run_master_score() and not _run_master()
	if master_now:
		week.play["run_master"] = true
	var result := _finish_yard_round()
	result.coins = int(result.coins) + level_coins + challenge_coins
	result.merge({"xp_before": xp_before, "xp_after": 0 if level_up or yard_run_level() >= top else _run_xp(), "xp_gain": xp_gain,
			"missing": 0 if paws >= 3 else maxi(0, int(YardRun.cuts(level)[paws]) - run.value()),
			"goal": YardRun.goal(level), "goal_have": run.value(),
			"challenge": challenge_result, "challenge_coins": challenge_coins, "new_skins": [] as Array[String], "master_now": master_now,
			"paws": paws, "level": yard_run_level(), "played_level": level, "level_up": level_up, "level_coins": level_coins,
			"stars": yard_stage_stars("run", level), "stars_before": stars_before,
			"new_record": run.score > previous, "game": "run", "hearts": run.hearts, "words": run.words}, true)
	_note_yard("end", "run", level, result.merged({"score": run.score}))
	return result


## Pega no ar!: a partida roda na tela (sorteio pela semente da rodada) e termina aqui. O placar
## é limitado pelo tempo jogado (`max_per_second`), e a rodada precisa de pelo menos `min_seconds`.
func yard_arcade_rules(kind: String) -> Dictionary:
	return yard_rules().get(kind, {})


func yard_arcade_finish(id: int, score: int) -> Dictionary:
	var kind := str(_yard_round.get("kind", ""))
	if kind != "air" or not _yard_valid(id, kind): return {}
	var rules := yard_arcade_rules(kind)
	var elapsed := _yard_seconds() - float(_yard_round.since)
	if elapsed < float(rules.get("min_seconds", 3.0)): return {}
	var cap := ceili(minf(elapsed, float(rules.seconds) + 5.0) * float(rules.max_per_second))
	_yard_round.score = clampi(score, 0, cap)
	_yard_round.turn = 1
	var points := int(_yard_round.score)
	var result := _finish_yard_round()
	_note_yard("end", kind, 0, result.merged({"score": points}))
	return result


func yard_find(id: int, spot: int) -> Dictionary:
	if not _yard_valid(id, "hide") or spot < 0 or spot >= yard_rules().hideouts.size():
		return {}
	if _yard_seconds() - float(_yard_round.since) < 1.1: return {}
	if spot != int(_yard_round.hideout): return {"found": false}
	var result := _finish_yard_round()
	result.found = true
	_note_yard("end", "hide", 0, result)
	return result


func _finish_yard_round() -> Dictionary:
	var kind := str(_yard_round.kind)
	var score := int(_yard_round.score)
	var duo := str(_yard_round.get("duo", ""))
	var friend_score := int(_yard_round.get("friend_score", 0))
	var squeak := bool(_yard_round.variant.squeak)
	_yard_round.clear()
	var left := yard_rewards_left(kind)
	var result := {"done": true, "rewarded": left > 0, "happiness": 0, "smart": 0, "coins": 0}
	if left > 0:
		var periods: Dictionary = week.play.get_or_add("used", {})
		var period := _yard_period()
		var oldest := Time.get_date_string_from_unix_time(_local_time(week_now()) - 86400)
		for key: String in periods.keys():
			if key < oldest: periods.erase(key)
		var usage: Dictionary = periods.get_or_add(period, {})
		usage[kind] = int(yard_rules().limit) - left + 1
		if true:
			var happiness := int(yard_rules().happiness["squeak" if kind == "ball" and squeak else kind])
			var before := dog.get_need("happiness", now())
			dog.apply({"happiness": happiness}, now())
			result.happiness = roundi(dog.get_need("happiness", now()) - before)
			_care_useful("play", before < float(Database.needs.happiness.get("ask_below", 50)) and int(result.happiness) > 0)
			result.smart = _gain_moment("smart", "hide" if kind == "hide" else "play", true, true)
			_count("play")
			_count("yard:" + kind)
			if kind in ["catch", "run", "air"]: _count("play_" + kind)
			if kind == "hide":
				_count("hide")
				_count("hide_found")
			_album_event("played")
	if kind in ["ball", "catch", "run", "air"]:
		var day := maxi(week.high_day, week_day_number())
		var daily_key := "daily" if kind == "ball" else "daily_" + kind
		var daily: Dictionary = week.play.get(daily_key, {})
		if day > int(daily.get("day", -1)):
			daily = {"day": day, "score": 0, "paid": false}
			week.play[daily_key] = daily
		week.play["best" if kind == "ball" else "best_" + kind] = maxi(yard_record(kind), score)
		if day == int(daily.day) and score > int(daily.score):
			daily.score = score
			if left > 0 and not daily.paid:
				var payout := int(yard_rules().record_coins)
				daily.paid = true
				coins += payout
				result.coins = payout
		result.record = yard_record(kind)
		result.score = score
	if duo != "":
		duo_finish(duo, friend_score, result)
	_changed()
	return result


func _care_moment_info(pillar: String, action: String, need: String) -> Dictionary:
	var asking := _need_is_low(need)
	var left := maxi(0, int(Database.growth.moments.period_cap) - int(growth.period_moments.get(moment_period() + ":" + pillar, 0)))
	var hint := action + (" pode render um momento." if asking else ": ele está satisfeito.")
	if _moments_uncapped(): left = 99
	if left == 0: hint ="Momentos deste período completos. Conheça novidades ou volte no próximo período."
	return {"have": int(growth.phase_moments.get(pillar, 0)), "need": growth.phase_need(pillar), "asking": asking, "left": left, "hint": hint, "status": hint}


func play() -> bool:
	if walking() or dog.sleeping or dog.get_need("energy", now()) < 15.0:
		return false
	var useful := _need_is_low("happiness")
	dog.apply(Database.actions.get("play", {}), now())
	_count("play")
	_album_event("played")
	if _care_useful("play", useful):
		_moment_source("play")
	_care_reward("play", useful)
	_changed()
	Events.dog_action.emit(&"play")
	return true


const SHAMPOOS: Array[String] = ["puppy_shampoo", "herb_shampoo"]


func bath_shampoo() -> String:
	return "puppy_shampoo" if inventory.count("puppy_shampoo") > 0 else "herb_shampoo"


## `chosen` = o xampu que a pessoa escolheu ("" = o melhor que houver).
func bathe(with_shampoo: bool = false, chosen: String = "") -> bool:
	var shampoo := "" if not with_shampoo else chosen if chosen in SHAMPOOS else bath_shampoo()
	if walking() or (with_shampoo and inventory.count(shampoo) < 1):
		return false
	var useful := _need_is_low("hygiene")
	if with_shampoo: inventory.remove(shampoo)
	dog.apply(Database.actions.get("bathe", {}), now())
	_count("bathe")
	_album_event("bathed")
	var useful_bath := _care_useful("bathe", useful)
	if shampoo == "puppy_shampoo":
		_moment_source("puppy_shampoo_bath")
	elif useful_bath:
		_moment_source("shampoo_bath" if with_shampoo else "bath")
	if with_shampoo: _count("shampoo_bath")
	_care_reward("bathe", useful)
	_changed()
	Events.dog_action.emit(&"bathe")
	return true


func set_sleeping(value: bool, spot: String = "") -> void:
	if value and walking():
		return
	var started := value and not dog.sleeping
	if not value:
		album_sleep_spot = ""
	dog.set_sleeping(value, now())
	if value and not started and spot != "" and album_sleep_spot != spot:
		album_sleep_spot = spot
		_album_event("slept", {"spot": spot})
	if started:
		_count("sleep_started")
		album_sleep_spot = spot if spot != "" else default_sleep_spot()
		_album_event("slept", {"spot": album_sleep_spot})
	_changed()


## Ajuda sem moedas para nunca travar o cuidado com o Tiro (recarga em progression.json).
func emergency_food() -> String:
	var wait := progress.cooldown_left("emergency_food", now())
	if wait > 0:
		return "A ajuda volta em " + TimeText.short(wait)
	var settings: Dictionary = Database.progression.settings
	inventory.add("dog_food", int(settings.emergency_food_amount))
	progress.cooldowns["emergency_food"] = now() + float(settings.emergency_food_cooldown)
	_changed()
	return ""


# Cuidado útil (etapa 16): só conta quando recupera de verdade ou cumpre um pedido que ainda falta.
const CARE_NEEDS: Array[String] = ["hunger", "happiness", "hygiene", "energy"]





func _care_useful(action: String, useful: bool) -> bool:
	if not useful: return false
	_count("care_useful")
	_count("care_useful:" + action)
	return true


func _need_is_low(need_id: String) -> bool:
	return dog.get_need(need_id, now()) < float(Database.needs[need_id].get("ask_below", 50))


## Estado calculado: acordado e nenhuma necessidade pedindo.
func tiro_animated() -> bool:
	return not dog.sleeping and asking_need() == ""


func animated_help() -> String:
	return "Ajuda na horta, passeio e faro."


## A necessidade está pedindo cuidado (abaixo do `ask_below` dela)?
func need_asking(need_id: String) -> bool:
	return Database.needs.has(need_id) and _need_is_low(need_id)


## Pilar que o cuidado desta necessidade faz crescer ("" = nenhum): felicidade vai para o que mais falta
## (Coragem no empate); higiene é Pelagem; fome é Corpo; energia não rende momento.
func need_pillar(need_id: String) -> String:
	match need_id:
		"happiness": return "smart" if _pillar_missing("smart") > _pillar_missing("brave") else "brave"
		"hygiene": return "coat"
		"hunger": return "body"
	return ""


## A necessidade que mais pede cuidado agora ("" = nenhuma), a mais baixa primeiro.
func asking_need() -> String:
	var result := ""
	var lowest := 1000.0
	for need_id: String in CARE_NEEDS:
		var value := dog.get_need(need_id, now())
		if need_asking(need_id) and value < lowest:
			result = need_id
			lowest = value
	return result


func _care_reward(action_id: String, useful: bool) -> void:
	if useful: _gain_xp(action_id)


# --- Produção (fogão, bancada, forno, ateliê) ----------------------------------

func station(station_id: String) -> StationState:
	_ensure_stations()
	return stations[station_id]


## Ampliações de espaço da estação ainda não compradas, na ordem do config.json.
func pending_slot_upgrades(id: String) -> Array[String]:
	var result: Array[String] = []
	for upgrade_id: String in Database.stations.get(id, {}).get("slot_upgrades", {}):
		if not has_upgrade(upgrade_id):
			result.append(upgrade_id)
	return result


## Espaços na fila: base de config.json + melhorias em "slot_upgrades".
func station_slots(id: String) -> int:
	var data: Dictionary = Database.stations.get(id, {})
	if data.get("kind", "") == "animal":
		return animal_count(id)  # um animal = um espaço próprio
	var result := int(data.get("slots", 1))
	for upgrade_id: String in data.get("slot_upgrades", {}):
		if has_upgrade(upgrade_id):
			result += int(data["slot_upgrades"][upgrade_id])
	return maxi(result, int(chef_info().get("slots", 0))) if id == "stove" else result


## Coloca uma receita na fila. Retorna "" se deu certo ou o motivo da falha.
func cook(recipe_id: String) -> String:
	return cook_many(recipe_id, 1)


## Prepara N lotes iguais de uma vez (Etapa 12): cada um é um trabalho próprio na fila, com os
## ingredientes e o snapshot dele, começando quando o anterior termina. Tudo ou nada: se faltar
## vaga ou ingrediente para qualquer um dos N, nada é consumido nem enfileirado.
func cook_many(recipe_id: String, count: int, stars: int = 1, together: bool = false, slot: int = -1) -> String:
	var error := cook_many_error(recipe_id, count, slot)
	if error != "":
		return error
	var recipe: Dictionary = Database.recipes[recipe_id]
	var secret_cfg := secret_config()
	if not secret_cfg.is_empty() and recipe_id == str(secret_cfg.stew) \
			and not (together and stars >= int(secret_cfg.stew_stars)):
		# Errou o Cozinhar junto: nada é consumido, os ingredientes ficam na Mochila para tentar de novo.
		return str(secret_cfg.fallback_text)
	var station_id: String = recipe.station
	var animal: bool = Database.stations[station_id].get("kind", "") == "animal"
	var target := station(station_id)
	var paid := recipe_inputs(recipe_id)
	var tracked := station_id == "stove" and not bool(recipe.get("hidden", false))
	var free_animals: Array[int] = []
	var roster: Array[String] = []
	if animal:
		free_animals = animal_free_slots(station_id)
		roster = animal_roster(station_id)
	var started := now()  # os lotes de abrigo alimentados juntos terminam juntos
	for i in count:
		var mastery := _recipe_preparation("recipe:" + recipe_id, stars, together) if tracked else {}
		var seconds := recipe_seconds(recipe_id) * float(mastery.get("time", 1.0)) * (_quick_fire() if station_id == "stove" else 1.0)
		var qty := recipe_quantity(recipe_id) + int(mastery.get("gift", 0))
		inventory.remove_all(paid)
		var animal_slot := -1
		if animal:
			# Abrigo: cada animal tem o próprio lote, em paralelo e começando na hora.
			animal_slot = slot if slot >= 0 else free_animals[i]
			target.enqueue_parallel(recipe_id, seconds, started, animal_slot)
		else:
			target.enqueue(recipe_id, seconds, now())
		target.queue.back()["qty"] = qty
		var job := WorkJobs.batch(recipe_id, Database.recipes, Database.xp, Database.stations, qty, paid)
		job["seconds"] = seconds
		var secret := secret_config()
		if not secret.is_empty() and str(job.get("output", "")) == str(secret.stew) \
				and not (together and stars >= int(secret.stew_stars)):
			job["output"] = str(secret.stew_fallback)  # só o Cozinhar junto com 3 estrelas faz o Ensopado Dourado
			Events.toast_requested.emit(str(secret.fallback_text))
		if tracked:
			job["dish"] = {"stars": mastery.stars, "gift": mastery.gift, "specialty": mastery.specialty}
			_note_recipe(recipe_id, int(mastery.stars))
			if together:
				_count("together:" + recipe_id)
			if int(mastery.stars) >= 3:
				_count("week_three_stars")
			_record_recipe_preparation("recipe:" + recipe_id, mastery)
			_chef_dish_points(int(mastery.stars), together)
			if int(dish_record("recipe:" + recipe_id).get("made", 0)) == 1 and not week.dishes.has("dish:" + str(dish_of_item(str(job.output)).get("key", ""))):
				chef_add(int(Database.recipe_book.chef_points.new_dish))
			var fixed := dish_of_item(str(job.output))
			var book_key := "dish:" + str(fixed.get("key", ""))
			if not fixed.is_empty():
				var fresh := int(dish_record("recipe:" + recipe_id).get("made", 0)) == 1 and not week.dishes.has(book_key)
				_note_daily_ingredient(fixed.ingredients, fresh)
				_note_routine_cooked(str(fixed.type), fixed.ingredients, int(mastery.stars))
				_count_dish_use("cook", str(fixed.type), fixed.ingredients)
		target.queue.back()["job"] = job
		if animal:
			target.queue.back()["animals"] = [roster[animal_slot]]
	_count("queued:" + recipe_id, count)  # o guia da bancada termina ao pôr na fila (o produzido só conta ao recolher)
	_changed()
	if animal:
		Events.world_activity.emit(&"feed_animal", station_id, -1)
	return ""


## Aba Inventar do fogão: receita do fogão (já liberada) cujos ingredientes são EXATAMENTE os escolhidos
## (multiconjunto {item: quantidade}); "" se nenhuma bate. Consulta pura.
func invent_match(chosen: Dictionary) -> String:
	if chosen.is_empty():
		return ""
	for id in Database.recipes_for("stove"):
		var recipe: Dictionary = Database.recipes[id]
		if Database.recipe_unique(recipe) or content_error("recipe", id, recipe) != "":
			continue
		var inputs := recipe_inputs(id)
		if inputs.size() != chosen.size():
			continue
		var same := true
		for item_id: String in inputs:
			if int(chosen.get(item_id, 0)) != int(inputs[item_id]):
				same = false
				break
		if same:
			return id
	return ""


## Consulta pura de `cook_invented`: "" ou o motivo (sem fogão, tipo fechado, regra do prato, fila cheia, falta ingrediente).
func cook_invented_error(chosen: Dictionary, type_id: String) -> String:
	if not has_upgrade("stove"):
		return "Abra o fogão pela História"
	if not invent_open():
		return "Continue a História"
	var recipe_id := dish_recipe_match(type_id, chosen)
	if recipe_id != "" and dish_plan(type_id, _expand_picks(chosen)).error == "":
		return cook_many_error(recipe_id, 1)
	return cook_dish_error(type_id, _expand_picks(chosen))


## Aba Inventar do fogão: cozinha o prato do tipo escolhido pelo motor de pratos (`DishRules`). Se a combinação é a de uma
## receita fixa do fogão do mesmo tipo (p. ex. a papinha de cenoura e batata), faz essa receita, para os pedidos e o
## crescimento que contam o item dela continuarem valendo. Devolve "" ou o motivo.
func cook_invented(chosen: Dictionary, type_id: String, stars: int = 1, together: bool = false) -> String:
	var error := cook_invented_error(chosen, type_id)
	if error != "":
		return error
	var picks := _expand_picks(chosen)
	var plan := dish_plan(type_id, picks)
	var recipe_id := dish_recipe_match(type_id, chosen)
	var key := dish_key(type_id, plan.ingredients)
	var novel: bool = plan.state == "dish" and not week.dishes.has(key) and (recipe_id == "" or not week.dishes.has("recipe:" + recipe_id))
	if recipe_id != "" and plan.state == "dish":
		error = cook_many(recipe_id, 1, stars, together)
	else:
		error = cook_dish(type_id, picks, stars, together)
	if error == "" and plan.state == "dish":
		_count("routine_invent")
		if novel:
			_count("week_invention")
		_changed()
	return error


## Receita fixa do fogão (já liberada) do MESMO tipo de prato cujos ingredientes são exatamente os escolhidos; "" se nenhuma.
func dish_recipe_match(type_id: String, chosen: Dictionary) -> String:
	var recipe_id := invent_match(chosen)
	if recipe_id != "" and str(Database.recipes[recipe_id].get("dish_type", "")) == type_id:
		return recipe_id
	return ""


# --- Motor de pratos (Primeira semana, E02) ---------------------------------------------------------------------
# Um prato é TIPO + INGREDIENTES + ESTRELAS e vira o item dinâmico `dish_<tipo>_<ingredientes>_<estrelas>`
# (ver `DishRules`). `Database.ensure_dish` registra o item quando ele entra no jogo; depois disso inventário,
# depósito, venda, Mochila e alimentação o tratam como qualquer item. Combinação que não forma o prato do tipo
# vira Gororoba (item fixo) e devolve 1 ingrediente.

## {item: quantidade} -> lista de itens (um por unidade), na ordem do dicionário.
func _expand_picks(chosen: Dictionary) -> Array:
	var picks: Array = []
	for item_id: String in chosen:
		for i in int(chosen[item_id]):
			picks.append(item_id)
	return picks


## Plano de um prato (consulta pura): {error, state, type, ingredients, stars, output, name, seconds, consume, refund}.
## `picks` = itens escolhidos, um por ingrediente (o mesmo item pode repetir). `error` vazio = dá para cozinhar
## (falta checar fogão, fila e estoque: `cook_dish_error`).
func dish_plan(type_id: String, picks: Array, stars: int = 1) -> Dictionary:
	var plan := {"error": "", "state": "", "type": type_id, "ingredients": [], "stars": clampi(stars, 1, 3), "output": "",
		"name": "", "seconds": 0.0, "consume": {}, "refund": {}}
	var def := DishRules.type_def(type_id)
	if def.is_empty():
		plan.error = "Prato desconhecido"
		return plan
	if picks.is_empty():
		plan.error = "Escolha ingredientes"
		return plan
	var ingredients: Array = []
	for pick: Variant in picks:
		var ingredient := DishRules.ingredient_of_item(str(pick))
		if ingredient == "":
			plan.error = "Ingrediente inválido"
			return plan
		ingredients.append(ingredient)
	var day := content_day()
	if DishRules.opens(type_id) > day:
		plan.error = "Continue a História"
		return plan
	if picks.size() > DishRules.max_count(type_id, day):
		plan.error = "Só cabem %d ingredientes" % DishRules.max_count(type_id, day)
		return plan
	var verdict := DishRules.evaluate(type_id, ingredients)
	plan.state = str(verdict.state)
	plan.ingredients = DishRules.canon(ingredients)
	if plan.state in ["incomplete", "invalid", "blocked"]:
		plan.error = str(verdict.reason)
		return plan
	var consume := {}
	for pick: Variant in picks:
		consume[str(pick)] = int(consume.get(str(pick), 0)) + 1
	plan.consume = consume
	plan.seconds = _first_box_seconds(float(def.get("seconds", 60)))
	if plan.state == "gororoba":
		plan.output = str(Database.dishes.get("gororoba", {}).get("item", "gororoba"))
		plan.name = Database.item_name(plan.output)
		# Sem desperdício: volta o ingrediente que quebrou a regra (o último escolhido dessa família).
		var refund := {}
		var culprit := str(verdict.get("culprit", ""))
		for index in range(picks.size() - 1, -1, -1):
			if DishRules.ingredient_of_item(str(picks[index])) == culprit:
				refund[str(picks[index])] = int(Database.dishes.get("gororoba", {}).get("refund", 1))
				break
		if refund.is_empty() and bool(chef_info().get("save_ingredient", false)):
			refund[str(picks.back())] = 1
		elif chef_skill("thrifty"):
			# Economia: na Gororoba sobra mais um ingrediente (sempre deixa pelo menos um gasto).
			var paid_total := 0
			for item_id: String in consume:
				paid_total += int(consume[item_id]) - int(refund.get(item_id, 0))
			if paid_total > 1:
				for pick: Variant in picks:
					var item := str(pick)
					if int(consume.get(item, 0)) - int(refund.get(item, 0)) >= 1:
						refund[item] = int(refund.get(item, 0)) + 1
						break
		plan.refund = refund
	else:
		plan.output = DishRules.make_id(type_id, ingredients, plan.stars)
		plan.name = DishRules.name_of(type_id, ingredients)
	return plan


## Motivo de não dar para cozinhar o prato agora ("" se dá): fogão, fila, regras do tipo e estoque.
func cook_dish_error(type_id: String, picks: Array, stars: int = 1) -> String:
	if not has_upgrade("stove"):
		return "Compre %s no seu lugar do mapa" % Database.stations.get("stove", {}).get("name", "o fogão")
	var plan := dish_plan(type_id, picks, stars)
	if plan.error != "":
		return str(plan.error)
	if station("stove").queue.size() >= station_slots("stove"):
		return "Fila cheia"
	if not inventory.has_all(plan.consume):
		return _missing_text(plan.consume, "Faltam ingredientes")
	return ""


## Cozinha o prato: gasta os ingredientes (menos o que volta, na Gororoba) e põe UM lote na fila do fogão pelo mesmo
## caminho do `cook_many` (snapshot do lote; `collect` entrega igual, com a saída guardada no `job`). Devolve ""
## ou o motivo. O lote conta como trabalho do fogão (maestria `station_jobs`).
func cook_dish(type_id: String, picks: Array, stars: int = 1, together: bool = false) -> String:
	var error := cook_dish_error(type_id, picks, stars)
	if error != "":
		return error
	var plan := dish_plan(type_id, picks, stars)
	var key := dish_key(type_id, plan.ingredients)
	var mastery := {}
	if str(plan.state) == "dish":
		mastery = _recipe_preparation(key, stars, together)
		plan.stars = mastery.stars
		plan.output = DishRules.make_id(type_id, plan.ingredients, int(plan.stars))
		plan.seconds = float(plan.seconds) * float(mastery.time)
	plan.seconds = float(plan.seconds) * _quick_fire()
	var recipe_id := Database.dish_recipe_id()
	if not Database.recipes.has(recipe_id) or not Database.ensure_dish(str(plan.output)):
		return "Receita desconhecida"
	var paid: Dictionary = (plan.consume as Dictionary).duplicate()
	for item_id: String in plan.refund:
		paid[item_id] = int(paid[item_id]) - int(plan.refund[item_id])
		if int(paid[item_id]) <= 0:
			paid.erase(item_id)
	var target := station("stove")
	inventory.remove_all(paid)
	target.enqueue(recipe_id, float(plan.seconds), now())
	var qty := 1 + int(mastery.get("gift", 0))
	var job := WorkJobs.batch(recipe_id, Database.recipes, Database.xp, Database.stations, qty, paid)
	job["output"] = str(plan.output)
	job["seconds"] = float(plan.seconds)
	job["dish"] = {"type": type_id, "stars": int(plan.stars), "state": str(plan.state), "gift": int(mastery.get("gift", 0)),
		"specialty": bool(mastery.get("specialty", false))}
	target.queue.back()["qty"] = qty
	target.queue.back()["job"] = job
	if str(plan.state) == "dish":
		_note_dish(type_id, plan.ingredients, int(plan.stars))
		_note_routine_cooked(type_id, plan.ingredients, int(plan.stars))
		_count_dish_use("cook", type_id, plan.ingredients)
		if int(plan.stars) >= 3:
			_count("week_three_stars")
		_record_recipe_preparation(key, mastery)
		_chef_dish_points(int(plan.stars), together)
	_changed()
	return ""


## Fogo esperto: pratos do fogão ficam prontos 10% mais rápido (só valem para lotes novos).
func _quick_fire() -> float:
	return 0.9 if chef_skill("quick_fire") else 1.0


# --- Pratos conhecidos, prévia e estrelas (Primeira semana, E03) ------------------------------------------------
# O jogo lembra cada prato do motor (tipo + ingredientes, SEM estrelas) e cada receita fixa do fogão que já foi
# feita, com as melhores estrelas (1 por padrão; o minigame da E04 sobe até 3). O estado fica em `week.dishes`.

func dish_record(key: String) -> Dictionary:
	return week.dishes.get(key, {})


func dish_key(type_id: String, ingredients: Array) -> String:
	var key := DishRules.key_of(type_id, ingredients)
	return "dish:" + key if key != "" else ""


func dish_known(type_id: String, ingredients: Array) -> bool:
	return week.dishes.has(dish_key(type_id, ingredients))


## Melhores estrelas do prato (0 = nunca feito).
func dish_stars(type_id: String, ingredients: Array) -> int:
	return int(dish_record(dish_key(type_id, ingredients)).get("stars", 0))


## Estrelas da receita fixa do fogão (0 = nunca feita).
func recipe_stars(recipe_id: String) -> int:
	return int(dish_record("recipe:" + recipe_id).get("stars", 0))


## Pratos do motor já feitos, na ordem em que foram descobertos: [{key, type, ingredients, stars, made, day}].
func known_dishes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: String in week.dishes:
		if not key.begins_with("dish:"):
			continue
		var parsed := DishRules.parse_key(key.substr(5))
		if parsed.is_empty():
			continue
		var record: Dictionary = week.dishes[key]
		result.append({"key": key, "type": parsed.type, "ingredients": parsed.ingredients, "stars": int(record.get("stars", 1)),
			"made": int(record.get("made", 1)), "day": int(record.get("day", 1))})
	return result


## Quantos pratos diferentes já foram feitos (de um tipo, ou de todos com `type_id` vazio).
func dishes_known_count(type_id: String = "") -> int:
	var total := 0
	for entry: Dictionary in known_dishes():
		if int(entry.made) > 0 and (type_id == "" or str(entry.type) == type_id):
			total += 1
	return total


func _note_dish(type_id: String, ingredients: Array, stars: int) -> void:
	var key := dish_key(type_id, ingredients)
	if key == "":
		return
	var fresh := _discover_book_dish(type_id, ingredients, "invent")
	var record := dish_record(key)
	record["stars"] = maxi(int(record.get("stars", 0)), clampi(stars, 1, 3))
	record["made"] = int(record.get("made", 0)) + 1
	week.dishes[key] = record
	_note_daily_ingredient(ingredients, fresh)
	_sync_recipe_titles(type_id)


## Receita fixa do fogão preparada (uma vez por pedido de preparo).
func _note_recipe(recipe_id: String, stars: int = 1) -> void:
	var key := "recipe:" + recipe_id
	var record: Dictionary = week.dishes.get(key, {"stars": 0, "made": 0, "day": week_day()})
	record["stars"] = maxi(int(record.get("stars", 0)), clampi(stars, 1, 3))
	record["made"] = int(record.get("made", 0)) + 1
	week.dishes[key] = record
	_sync_recipe_titles(str(Database.recipes.get(recipe_id, {}).get("dish_type", "")))


## Tipo está aberto no dia do jogo (`dishes.json → types.<tipo>.opens`).
func dish_type_open(type_id: String) -> bool:
	return DishRules.opens(type_id) <= content_day()


## Itens de inventário que pagam os ingredientes de um prato conhecido: de cada ingrediente, o item que mais tem
## (sem estoque, o item principal, para a lista mostrar o que falta).
func dish_inputs(ingredients: Array) -> Dictionary:
	var result := {}
	for ingredient_id: String in DishRules.canon(ingredients):
		var best := DishRules.main_item(ingredient_id)
		var best_left := -1
		for item: Variant in DishRules.ingredient(ingredient_id).get("items", []):
			var left := inventory.count(str(item)) - int(result.get(str(item), 0))
			if left > best_left:
				best_left = left
				best = str(item)
		result[best] = int(result.get(best, 0)) + 1
	return result


## "" ou o motivo de não dar para cozinhar de novo um prato já conhecido (chave de `known_dishes`).
func cook_known_dish_error(key: String) -> String:
	var parsed := DishRules.parse_key(key.trim_prefix("dish:"))
	if parsed.is_empty():
		return "Prato desconhecido"
	return cook_invented_error(dish_inputs(parsed.ingredients), str(parsed.type))


func cook_known_dish(key: String) -> String:
	var parsed := DishRules.parse_key(key.trim_prefix("dish:"))
	if parsed.is_empty():
		return "Prato desconhecido"
	return cook_invented(dish_inputs(parsed.ingredients), str(parsed.type))


## Prévia ao vivo do que está na panela (consulta pura). `state`: empty (nada), incomplete (faltam ingredientes),
## blocked (tipo fechado/regra), gororoba, new (prato novo!) ou known (já conhecido). Tem nome, item de saída,
## estrelas, nutrientes, se é refeição, notas de ingrediente-chave, o que volta (gororoba), tempo e o motivo.
func dish_preview(type_id: String, picks: Array) -> Dictionary:
	var preview := {"state": "empty", "type": type_id, "name": "", "output": "", "stars": 0, "nutrients": {}, "meal": false,
		"notes": [], "reason": "", "refund": {}, "counts_as": "", "seconds": 0.0, "recipe": ""}
	if picks.is_empty():
		return preview
	var plan := dish_plan(type_id, picks)
	preview.meal = DishRules.is_meal(type_id)
	if str(plan.error) != "":
		preview.state = "incomplete" if str(plan.state) == "incomplete" else "blocked"
		preview.reason = str(plan.error)
		return preview
	preview.output = str(plan.output)
	Database.ensure_dish(str(plan.output))  # o ícone e o nome do prato dinâmico dependem do registro
	preview.name = str(plan.name)
	preview.seconds = float(plan.seconds)
	if str(plan.state) == "gororoba":
		preview.state = "gororoba"
		preview.refund = plan.refund
		var ingredients: Array = []
		for pick: Variant in picks:
			ingredients.append(DishRules.ingredient_of_item(str(pick)))
		preview.reason = str(DishRules.evaluate(type_id, ingredients).get("reason", "Não forma o prato"))
		return preview
	var ingredients_list: Array = plan.ingredients
	var chosen := {}
	for pick: Variant in picks:
		chosen[str(pick)] = int(chosen.get(str(pick), 0)) + 1
	var recipe_id := dish_recipe_match(type_id, chosen)
	var stars := dish_stars(type_id, ingredients_list)
	if recipe_id != "":
		stars = maxi(stars, recipe_stars(recipe_id))
		preview.output = Database.recipe_output(Database.recipes[recipe_id])
		preview.seconds = float(Database.recipes[recipe_id].get("seconds", preview.seconds))
		preview.recipe = recipe_id
	var known := dish_known(type_id, ingredients_list) or stars > 0
	preview.state = "known" if known else "new"
	var named := DishRules.named(type_id, ingredients_list)
	if bool(named.get("secret", false)) and not known:
		preview.name = "Receita secreta"
		preview.output = DishRules.type_def(type_id).get("icon_item", "")
	var book_key := "recipe:" + recipe_id if recipe_id != "" else dish_key(type_id, ingredients_list)
	preview["mastery_key"] = book_key
	preview.seconds = float(preview.seconds) * float(recipe_mastery(book_key).time)
	preview.stars = maxi(stars, 1)
	preview.nutrients = DishRules.nutrients(type_id, ingredients_list, 1, growth.phase)
	preview.notes = DishRules.key_notes(type_id, ingredients_list)
	preview.counts_as = DishRules.counts_as(type_id, ingredients_list)
	return preview


## Prato pronto do Cozinhar junto. Recolhe o lote para oferecer na tigela.
func cook_plate_now(station_id: String, index: int) -> Dictionary:
	var queue := station(station_id).queue
	if index < 0 or index >= queue.size():
		return {"error": "Esse prato já saiu da fila"}
	if walking():
		return {"error": away_text()}
	if dog.sleeping:
		return {"error": "Shh... ele está dormindo."}
	var output := Database.entry_output(queue[index])
	queue[index]["ready_at"] = now()
	var got := collect(station_id)
	if int(got.get(output, 0)) < 1:
		return {"error": "Não coube na geladeira"}
	return {"item": output}


## Frase da prova do Tiro depois de comer `item` (a reação gravada em `growth.tastes`).
func taste_line(item: String) -> String:
	var name := Database.item_name(item)
	match str(growth.tastes.get(item, "")):
		"loved": return "Ele ama %s!" % name
		"liked": return "Ele gostou!"
		"odd": return "Hmm... tanto faz."
		"grimace": return "Eca! Mas foi engraçado."
	return ""


## Dados do prato de um item (`dish_...`): {type, ingredients, stars, name, meal, taste, nutrients (na fase atual)}; {} se não é prato.
func dish_info(item_id: String) -> Dictionary:
	var info := DishRules.parse(item_id)
	if info.is_empty():
		return {}
	var type := str(info.type)
	return {"type": type, "ingredients": info.ingredients, "stars": info.stars, "name": DishRules.name_of(type, info.ingredients),
		"meal": DishRules.is_meal(type), "taste": DishRules.taste(info.ingredients),
		"nutrients": DishRules.nutrients(type, info.ingredients, int(info.stars), growth.phase)}


## Registra os pratos dinâmicos que já estão nos lotes da fila (ao carregar o save; o inventário registra sozinho).
func _register_dishes() -> void:
	for id: String in stations:
		for entry: Dictionary in stations[id].queue:
			Database.ensure_dish(str(entry.get("job", {}).get("output", "")))


## DEV: um punhado de cada um dos 13 ingredientes (o primeiro item de cada). Devolve o aviso; "" fora da versão dev.
func dev_give_ingredients(each: int = 5) -> String:
	if not BuildInfo.is_dev(): return ""
	for ingredient: String in DishRules.order():
		inventory.add(DishRules.main_item(ingredient), each)
	_changed()
	return "13 ingredientes ×%d na Mochila" % each


## Primeiro item que falta, como "Falta Cenoura ×2"; sem faltar nada devolve o texto geral.
func _missing_text(amounts: Dictionary, fallback: String) -> String:
	for id: String in amounts:
		var lack := int(amounts[id]) - inventory.count(id)
		if lack > 0:
			return "Falta %s ×%d" % [Database.item_name(id), lack]
	return fallback


## A mesma validação para alimentação dos animais e fabricação nas estações.
func cook_error(recipe_id: String) -> String:
	return cook_many_error(recipe_id, 1)


## Vagas livres da estação (as prontas e ainda não pegas continuam ocupando a vaga).
func station_free_slots(station_id: String) -> int:
	if Database.stations.get(station_id, {}).get("kind", "") == "animal":
		return animal_free_slots(station_id).size()
	return maxi(0, station_slots(station_id) - station(station_id).queue.size())


## Quantos lotes dá para preparar agora: o menor entre vagas livres e lotes que os ingredientes pagam.
## Criações e costura de coleção são sempre um por vez. 0 = não dá nem um (ver `cook_error`).
func cook_max(recipe_id: String) -> int:
	if not Database.recipes.has(recipe_id) or cook_many_error(recipe_id, 1) != "":
		return 0
	var recipe: Dictionary = Database.recipes[recipe_id]
	if Database.recipe_unique(recipe):
		return 1
	var result := station_free_slots(str(recipe.station))
	var inputs := recipe_inputs(recipe_id)
	for id: String in inputs:
		result = mini(result, inventory.count(id) / maxi(1, int(inputs[id])))
	return result


## Ingredientes totais de N lotes.
func cook_inputs(recipe_id: String, count: int) -> Dictionary:
	var result := recipe_inputs(recipe_id)
	for id: String in result:
		result[id] = int(result[id]) * count
	return result


## Quando o último dos N lotes ficaria pronto (Unix), contando o que já está na fila.
func cook_finish_at(recipe_id: String, count: int) -> float:
	if Database.stations[Database.recipes[recipe_id].station].get("kind", "") == "animal":
		return now() + recipe_seconds(recipe_id)  # lotes em paralelo: todos terminam juntos
	var queue := station(str(Database.recipes[recipe_id].station)).queue
	var start := now()
	if not queue.is_empty():
		start = maxf(start, float(queue.back()["ready_at"]))
	var seconds := recipe_seconds(recipe_id)
	if str(Database.recipes[recipe_id].station) == "stove":
		var key := "recipe:" + recipe_id
		var points := int(dish_record(key).get("points", 0))
		var rows: Array = Database.recipe_book.mastery
		for i in count:
			start += seconds * float(_recipe_tier(rows, points + i).time)
		return start
	return start + seconds * count


func recipe_seconds(recipe_id: String) -> float:
	var recipe: Dictionary = Database.recipes[recipe_id]
	if recipe.has("dish_type"):
		return _first_box_seconds(_recipe_seconds(recipe))
	return _recipe_seconds(recipe)


func _recipe_seconds(recipe: Dictionary) -> float:
	if farm_week_active():
		if recipe.has("first_seconds") and week_day() <= int(Database.farm.early_through) and progress.stat("produce:" + Database.recipe_output(recipe)) == 0:
			return float(recipe.first_seconds)
		return float(recipe.get("week_seconds", recipe.seconds))
	return float(recipe.seconds)


## Consulta pura da ação `cook_many`: devolve "" ou o motivo, sem alterar nada.
func cook_many_error(recipe_id: String, count: int, slot: int = -1) -> String:
	if not Database.recipes.has(recipe_id):
		return "Receita desconhecida"
	var recipe: Dictionary = Database.recipes[recipe_id]
	var station_id: String = recipe.get("station", "")
	if not has_upgrade(station_id):
		return "Compre %s no seu lugar do mapa" % Database.stations.get(station_id, {}).get("name", station_id)
	var reason := content_error("recipe", recipe_id, recipe)
	if reason != "":
		return reason
	var target := station(station_id)
	var cosmetic := str(recipe.get("output_collection", ""))
	var animal: bool = Database.stations[station_id].get("kind", "") == "animal"
	var rod := str(recipe.get("output_rod", ""))
	var piece := str(recipe.get("output_piece", ""))
	if count < 1:
		return "Escolha quantos"
	if rod != "":
		if fishing.has_rod(rod):
			return "Você já tem"
		for queue_state: StationState in stations.values():
			for entry: Dictionary in queue_state.queue:
				if str(Database.recipes.get(str(entry.recipe), {}).get("output_rod", "")) == rod:
					return "Já está sendo feita"
	if piece != "":
		if fishing.pieces.has(piece):
			return "Você já tem"
		for queue_state: StationState in stations.values():
			for entry: Dictionary in queue_state.queue:
				if str(Database.recipes.get(str(entry.recipe), {}).get("output_piece", "")) == piece:
					return "Já está sendo feita"
	if cosmetic != "":
		if progress.collection.has(cosmetic):
			return "Você já tem"
		for queue_state: StationState in stations.values():
			for entry: Dictionary in queue_state.queue:
				if str(Database.recipes.get(str(entry.recipe), {}).get("output_collection", "")) == cosmetic:
					return "Já está sendo costurado"
	if animal and animal_count(station_id) == 0:
		return "Compre um animal para começar"
	if animal:
		var free := animal_free_slots(station_id)
		if free.is_empty():
			return "Todos já estão comendo"
		if slot >= 0:
			if slot >= animal_count(station_id):
				return "Esse animal não existe"
			if slot not in free:
				return "Já está comendo"
			if count != 1:
				return "Um por vez"
		if count > free.size():
			return "Só cabem %d" % free.size()
	elif target.queue.size() >= station_slots(station_id):
		return "Fila cheia"
	if not animal and count > 1 and (cosmetic != "" or rod != "" or piece != ""):
		return "Um por vez"
	if not animal and count > station_free_slots(station_id):
		return "Só cabem %d na fila" % station_free_slots(station_id)
	var needed := cook_inputs(recipe_id, count)
	if not inventory.has_all(needed):
		return _missing_text(needed, "Faltam ingredientes")
	return ""


## Coleta tudo o que está pronto na estação. Retorna os itens recebidos.
## `slot` >= 0: só o lote do animal daquele lugar (a tela do abrigo pega ninho por ninho).
func collect(station_id: String, slot: int = -1) -> Dictionary:
	var specialty := false
	var received := {}
	var blocked := ""
	var partial_text := ""
	var kept: Array[Dictionary] = []
	for entry: Dictionary in station(station_id).take_ready_batches(now(), slot):
		var recipe_id: String = entry.recipe
		# O contrato do lote vale o que foi pago ao começar; sem snapshot (entrada montada à mão), a receita atual.
		var job: Dictionary = entry.get("job", {})
		if job.is_empty():
			var live: Dictionary = Database.recipes.get(recipe_id, {})
			job = WorkJobs.batch(recipe_id, Database.recipes, Database.xp, Database.stations, int(entry.get("qty", live.get("qty", 1))), {})
		if job.is_empty():
			continue  # receita removida do JSON e sem snapshot: descarta sem travar a fila
		var output := str(job.output)
		if bool(job.get("rod", false)):
			# Vara: sem item no inventário; entrega pela mesma regra da loja e das missões.
			if give_rod(output):
				_count("produce:" + output)
				_count("produce")
				_count("production_jobs")
				_discover("recipe:" + recipe_id, str(job.skill), int(job.skill_xp))
				_add_player_xp(int(job.player_xp))
				received[output] = 1
				Events.notice_requested.emit("gold", "Vara nova: %s!" % Database.item_name(output), output)
			continue
		if bool(job.get("piece", false)):
			if give_piece(output):
				_count("produce:" + output)
				_count("produce")
				_count("production_jobs")
				_discover("recipe:" + recipe_id, str(job.skill), int(job.skill_xp))
				_add_player_xp(int(job.player_xp))
				received[output] = 1
				Events.notice_requested.emit("gold", "Ajuda nova: %s!" % Database.item_name(output), output)
			continue
		if bool(job.collection):
			if not progress.collection.has(output):
				progress.collection[output] = true
				_count("sew")
				_count("produce:" + output)
				_count("produce")
				_count("production_jobs")
				_discover("recipe:" + recipe_id, str(job.skill), int(job.skill_xp))
				Events.cosmetic_received.emit(output)
				_changed()
			continue
		var qty := int(job.qty)
		# Leva o que couber; o resto fica na fila como lote pronto (`job.qty` = o que falta, `job.partial`).
		# O que vale "por lote" (XP, maestria, descoberta, produção) sai UMA vez, na primeira retirada.
		var first := not bool(job.get("partial", false))
		var plan := fitting_items({output: qty})
		if int(plan.moved.get(output, 0)) <= 0:
			kept.append(entry)
			blocked = storage_error({output: qty})
			continue
		var moved_qty := int(plan.moved[output])
		var extra := 0
		# Panelão: a cada 5 pratos do fogão recolhidos, uma porção extra; só entra se couber junto, sem travar o lote.
		if first and station_id == "stove" and job.has("dish") and chef_skill("big_pot"):
			var every := int(Database.recipe_book.get("pot_every", 5))
			var due := (int(_chef_data().get("pot_count", 0)) + 1) % every == 0
			_chef_data()["pot_count"] = int(_chef_data().get("pot_count", 0)) + 1
			if due and plan.left.is_empty() and fitting_items({output: qty + 1}).left.is_empty():
				extra = 1
		var got := moved_qty + extra
		inventory.add(output, got)
		if not plan.left.is_empty():
			var rest := entry.duplicate(true)
			var rest_job := job.duplicate(true)
			rest_job["qty"] = qty - moved_qty
			rest_job["partial"] = true
			rest["job"] = rest_job
			if rest.has("qty"):
				rest["qty"] = qty - moved_qty
			kept.append(rest)
			partial_text = _partial_text(plan.moved, plan.left, str(plan.blocked))
		specialty = specialty or (first and bool(job.get("dish", {}).get("specialty", false)))
		if first and output == "egg" and station_id == "chicken_coop":
			_recipe_source("eggs")
		_count("produce:" + output, got)
		_count("produce", got)
		var dish := dish_of_item(output)
		if first:
			_link_key_quests(dish, output, "produce")
		if not dish.is_empty():
			_count("dish_ready", got)  # prato pronto recolhido (o pedido da carroça pede um prato feito na hora)
		if dish.get("type") == "biscoito" and "aveia" in dish.ingredients:
			_count("week_oat_biscuit", got)
		if dish.get("type") == "sopinha":
			_count("week_soup", got)
		if dish.get("type") == "mingau":
			_count("week_mingau", got)
		if first:
			_count("production_jobs")  # um lote = 1, mesmo que saiam 2 ou 3 unidades
			if int(job.get("dish", {}).get("stars", 1)) >= 2:
				_count("dish_stars:2")  # lote com 2+ estrelas recolhido (pedido "Capricha no tempero" da vovó)
			_count_station_job(station_id, recipe_id)
			_discover("recipe:" + recipe_id, str(job.skill), int(job.skill_xp))
			_add_player_xp(int(job.player_xp))
		received[output] = int(received.get(output, 0)) + got
	# Os restos voltam NA FRENTE, na ordem: o próximo lote enfileirado continua contando depois do que ainda cozinha.
	var line: Array[Dictionary] = station(station_id).queue
	for i in kept.size():
		line.insert(i, kept[i])
	if partial_text != "":
		_notify_partial(partial_text)
	elif blocked != "":
		Events.toast_requested.emit(blocked)
	if not received.is_empty():
		_changed()
		if specialty:
			Events.world_activity.emit(&"specialty", station_id, -1)
		Events.world_activity.emit(&"collect", station_id, -1)
	return received


# --- Maestria das estações (etapa 18) -----------------------------------------------------------
# Reconhecimento de uso diverso, derivado de lotes concluídos e recolhidos (um lote = 1, qualquer que seja a
# saída). Sem XP farmável e sem efeito na produção: só selo e uma recompensa única por patamar.

func mastery_enabled(station_id: String) -> bool:
	return station_id in Database.progression.get("mastery", {}).get("stations", [])


func mastery_tiers() -> Array:
	return Database.progression.get("mastery", {}).get("tiers", [])


## Lotes recebidos nesta estação (sem animais nem costura de coleção).
func mastery_jobs(station_id: String) -> int:
	return progress.stat("station_jobs:" + station_id)


## Receitas da estação que já foram feitas ao menos uma vez.
func mastery_kinds_done(station_id: String) -> int:
	var done := 0
	for recipe_id: String in Database.recipes_for(station_id):
		if progress.stat("station_recipe_jobs:%s:%s" % [station_id, recipe_id]) > 0:
			done += 1
	return done


## Catálogo elegível: receitas comuns que já estão abertas para o jogador ou que ele já fez.
## Cosméticos únicos (costura de coleção) ficam de fora.
func mastery_catalog_size(station_id: String) -> int:
	var total := 0
	for recipe_id: String in Database.recipes_for(station_id):
		var recipe: Dictionary = Database.recipes[recipe_id]
		if Database.recipe_unique(recipe):
			continue
		if progress.stat("station_recipe_jobs:%s:%s" % [station_id, recipe_id]) > 0 or content_error("recipe", recipe_id, recipe) == "":
			total += 1
	return total


## Variedade pedida pelo patamar (índice 0..2): min(meta, catálogo elegível), nunca menos de 1.
func mastery_kinds_needed(station_id: String, index: int) -> int:
	var tiers := mastery_tiers()
	return maxi(1, mini(int(tiers[index].kinds), mastery_catalog_size(station_id)))


func _mastery_reached(station_id: String, index: int) -> bool:
	if economy.granted.has("mastery:%s:%d" % [station_id, index + 1]):
		return true  # o que já foi recebido não retrocede (receita nova no catálogo, por exemplo)
	return mastery_jobs(station_id) >= int(mastery_tiers()[index].jobs) 			and mastery_kinds_done(station_id) >= mastery_kinds_needed(station_id, index)


## Patamar atual (0 = nenhum, 3 = ouro).
func mastery_level(station_id: String) -> int:
	if not mastery_enabled(station_id):
		return 0
	var level := 0
	for index in mastery_tiers().size():
		if _mastery_reached(station_id, index):
			level = index + 1
	return level


## Conta um lote recebido (uma vez, no recolhimento) e paga os patamares novos.
func _count_station_job(station_id: String, recipe_id: String) -> void:
	if not mastery_enabled(station_id):
		return
	_count("station_jobs:" + station_id)
	_count("station_recipe_jobs:%s:%s" % [station_id, recipe_id])
	_pay_mastery(station_id)


func _pay_mastery(station_id: String) -> void:
	var tiers := mastery_tiers()
	var newest := -1
	for index in tiers.size():
		var auto_id := "mastery:%s:%d" % [station_id, index + 1]
		if economy.granted.has(auto_id) or not _mastery_reached(station_id, index):
			continue
		_grant_automatic(auto_id, tiers[index].rewards)
		newest = index
	if newest >= 0:
		pass  # o selo mora no medidor de maestria da estação (e o prêmio chega como moedas)


## Save anterior à maestria: o histórico de `produce:<item>` conta unidades, não lotes. Registra o MÍNIMO
## comprovável (unidades ÷ maior rendimento conhecido, arredondado para cima); nunca supõe um lote por unidade.
## Saída produzida por mais de uma receita da estação (tábua: bancada comum e madeira de lei) não diz qual
## receita foi feita: só o total da estação sobe e o medidor de variedade fica em 0 para ela.
## Não paga nada aqui: os patamares alcançados saem no próximo lote recolhido da estação.
func _seed_mastery() -> void:
	if economy.mastery_method != "":
		return
	var legacy_recipes: Dictionary = Database.legacy.get("recipes", {})
	var seeded := {}
	for station_id: String in Database.progression.get("mastery", {}).get("stations", []):
		var by_output := {}
		for recipe_id: String in Database.recipes_for(station_id):
			var recipe: Dictionary = Database.recipes[recipe_id]
			if Database.recipe_unique(recipe):
				continue
			var output := Database.recipe_output(recipe)
			if not by_output.has(output):
				by_output[output] = []
			by_output[output].append(recipe_id)
		var total := 0
		for output: String in by_output:
			var units := progress.stat("produce:" + output)
			var best := 1
			for recipe_id: String in by_output[output]:
				var recipe: Dictionary = Database.recipes[recipe_id]
				best = maxi(best, int(legacy_recipes.get(recipe_id, recipe).get("qty", recipe.get("qty", 1))))
			var jobs := ceili(float(units) / best) if units > 0 else 0
			if by_output[output].size() == 1:
				var key := "station_recipe_jobs:%s:%s" % [station_id, by_output[output][0]]
				if jobs > progress.stat(key):
					progress.stats[key] = jobs
				total += progress.stat(key)
			else:
				total += jobs
		var jobs_key := "station_jobs:" + station_id
		if total > progress.stat(jobs_key):
			progress.stats[jobs_key] = total
		seeded[station_id] = float(progress.stat(jobs_key))  # como o JSON devolve: o estado não muda ao recarregar
	economy.mastery_method = "min_units_v1"
	economy.legacy["mastery"] = {"method": "min_units_v1", "jobs": seeded}


func farm_week_active() -> bool:
	return growth.phase_index() < growth.phase_index("teething")


## Lugares do abrigo: base de config.json + ampliações em "capacity_upgrades".
func animal_capacity(station_id: String) -> int:
	var data: Dictionary = Database.stations[station_id]
	var result := int(data.animal_capacity)
	for upgrade_id: String in data.get("capacity_upgrades", {}):
		if has_upgrade(upgrade_id):
			result += int(data.capacity_upgrades[upgrade_id])
	return result


## Ampliações de lugares ainda não compradas do abrigo, na ordem do JSON.
func animal_pending_expansions(station_id: String) -> Array[String]:
	var result: Array[String] = []
	for upgrade_id: String in Database.stations.get(station_id, {}).get("capacity_upgrades", {}):
		if not has_upgrade(upgrade_id):
			result.append(upgrade_id)
	return result


## Índices (posição em `animal_roster`) dos animais sem lote, prontos ou não. Consulta pura.
func animal_free_slots(station_id: String) -> Array[int]:
	var busy := {}
	for entry: Dictionary in station(station_id).queue:
		busy[int(entry.get("slot", -1))] = true
	var result: Array[int] = []
	for i in animal_count(station_id):
		if not busy.has(i):
			result.append(i)
	return result


## O lote do animal de índice `slot` (ou {} se está livre).
func animal_batch(station_id: String, slot: int) -> Dictionary:
	for entry: Dictionary in station(station_id).queue:
		if int(entry.get("slot", -1)) == slot:
			return entry
	return {}


## O elenco é ordenado por variedade: um animal comprado antes na ordem desloca os seguintes. Cada lote em andamento
## acompanha o animal dele (o N-ésimo da variedade) para o espaço não pular de bicho.
func _remap_animal_slots(station_id: String, old_roster: Array[String]) -> void:
	var new_roster := animal_roster(station_id)
	for entry: Dictionary in station(station_id).queue:
		var slot := int(entry.get("slot", -1))
		if slot < 0 or slot >= old_roster.size():
			continue
		var nth := 0
		for i in slot:
			if old_roster[i] == old_roster[slot]:
				nth += 1
		var seen := 0
		for i in new_roster.size():
			if new_roster[i] == old_roster[slot]:
				if seen == nth:
					entry["slot"] = i
					break
				seen += 1


## Preço do próximo animal da variedade: tabela do abrigo (quantos já tem) + acréscimo da variedade.
func animal_price(id: String) -> int:
	var data: Dictionary = Database.animals[id]
	var prices: Array = Database.stations[data.station].get("animal_prices", [0])
	var base := int(prices[mini(animal_count(data.station), prices.size() - 1)])
	return base + int(data.get("price_extra", 0))


## Preço do animal mais barato já liberado do abrigo para o lugar `offset` à frente (0 = o próximo a comprar).
## É o preço mostrado nos "+ Comprar" da bandeja.
func animal_next_price(station_id: String, offset: int = 0) -> int:
	var prices: Array = Database.stations[station_id].get("animal_prices", [0])
	var base := int(prices[mini(animal_count(station_id) + offset, prices.size() - 1)])
	var extra := -1
	for id: String in Database.animals:
		var data: Dictionary = Database.animals[id]
		if data.station == station_id and requirement_error(data.get("requirements", {})) == "":
			extra = int(data.get("price_extra", 0)) if extra < 0 else mini(extra, int(data.get("price_extra", 0)))
	return base + maxi(0, extra)


## Alimenta só o animal de índice `slot` (consulta pura / ação).
func cook_animal_error(recipe_id: String, slot: int) -> String:
	return cook_many_error(recipe_id, 1, maxi(0, slot))


func cook_animal(recipe_id: String, slot: int) -> String:
	return cook_many(recipe_id, 1, 1, false, maxi(0, slot))


func animal_count(station_id: String) -> int:
	return animal_roster(station_id).size()


func animal_roster(station_id: String) -> Array[String]:
	var result: Array[String] = []
	for id: String in Database.animals:
		if Database.animals[id].station == station_id:
			for i in int(animals.get(id, 0)):
				result.append(id)
	return result


func buy_animal_error(id: String) -> String:
	if not Database.animals.has(id):
		return "Animal desconhecido"
	var data: Dictionary = Database.animals[id]
	if not has_upgrade(data.station):
		return "Compre o abrigo primeiro"
	var reason := requirement_error(data.get("requirements", {}))
	if reason != "":
		return reason
	if animal_count(data.station) >= animal_capacity(data.station):
		return "Abrigo cheio"
	if coins < animal_price(id):
		return "Faltam moedas"
	return ""


func buy_animal(id: String) -> String:
	var error := buy_animal_error(id)
	if error != "":
		return error
	var station_id: String = Database.animals[id].station
	var old_roster := animal_roster(station_id)
	coins -= animal_price(id)
	animals[id] = int(animals.get(id, 0)) + 1
	_remap_animal_slots(station_id, old_roster)
	_count("buy_animal:" + station_id)
	_count("buy_animal")
	_changed()
	Events.world_activity.emit(&"buy_upgrade", str(Database.animals[id].station), -1)
	return ""


func recipe_quantity(recipe_id: String) -> int:
	var recipe: Dictionary = Database.recipes[recipe_id]
	var qty := int(recipe.get("qty", 1))
	return int(recipe.get("week_qty", qty)) if farm_week_active() else qty  # por animal


func recipe_inputs(recipe_id: String) -> Dictionary:
	var recipe: Dictionary = Database.recipes[recipe_id]
	var inputs: Dictionary = recipe.get("inputs", {})
	if farm_week_active():
		inputs = recipe.get("week_inputs", inputs)
	return inputs.duplicate()  # por animal


# --- Horta (sítio) ---------------------------------------------------------

func plot(index: int) -> Dictionary:
	_ensure_plots()
	return plots[index]


## Os canteiros da horta são sequenciais. O canteiro de milho vem junto com o galinheiro.
func accessible_plots() -> int:
	return mini(unlocked_plots, int(Database.farm.corn_plot)) + int(has_upgrade("chicken_coop"))


func plot_can_buy(index: int) -> bool:
	return ato2_done() and index >= unlocked_plots and index < int(Database.farm.corn_plot) and (
		index < int(Database.farm.week_extra_until) or has_upgrade("farm"))


func plot_open(index: int) -> bool:
	if index == int(Database.farm.corn_plot):
		return has_upgrade("chicken_coop")
	return index >= 0 and index < unlocked_plots


## Canteiros da estufa vêm depois dos do sítio (índices a partir de farm.plots) e só valem com a estufa comprada.
func is_greenhouse_plot(index: int) -> bool:
	return index >= int(Database.farm.get("plots", 0)) and index < int(Database.farm.get("plots", 0)) + int(Database.farm.get("greenhouse_plots", 0))


## Canteiros do sítio liberados + os da estufa (quando comprada), na ordem do jogo.
func usable_plot_indices() -> Array[int]:
	var result: Array[int] = []
	for i in mini(unlocked_plots, int(Database.farm.corn_plot)):
		result.append(i)
	if has_upgrade("chicken_coop"):
		result.append(int(Database.farm.corn_plot))
	if has_upgrade("greenhouse"):
		for i in int(Database.farm.get("greenhouse_plots", 0)):
			result.append(int(Database.farm.get("plots", 0)) + i)
	return result


## "locked", "empty", "growing" ou "ready".
func plot_status(index: int) -> String:
	if is_greenhouse_plot(index):
		if not has_upgrade("greenhouse"):
			return "locked"
	elif not plot_open(index):
		return "locked"
	var target := plot(index)
	if target["crop"] == "":
		return "empty"
	return "ready" if float(target["ready_at"]) <= now() else "growing"


## Por que não dá para plantar `crop_id` no canteiro ("" = pode). Mesmas checagens, na mesma ordem, de `plant`.
func plant_error(index: int, crop_id: String) -> String:
	if plot_status(index) == "locked":
		return "Compre este terreno primeiro"
	if not Database.crops.has(crop_id):
		return "Semente desconhecida"
	var reason := content_error("crop", crop_id, Database.crops[crop_id])
	if reason != "":
		return reason
	if plot_status(index) != "empty":
		return "Canteiro ocupado"
	return crop_plot_error(index, crop_id)


## Tempo real de crescimento no canteiro (estufa x0,7 aplicado UMA vez, aqui; a rega age depois sobre o que falta).
func crop_seconds(index: int, crop_id: String) -> float:
	var crop: Dictionary = Database.crops.get(crop_id, {})
	var seconds := float(crop.get("seconds", 60))
	if week_day() <= int(Database.farm.early_through):
		seconds = float(crop.get("early_seconds", seconds))
	if index >= 0 and is_greenhouse_plot(index):
		seconds *= float(Database.farm.get("greenhouse_speed", 1.0))
	return seconds


## Planta no canteiro. Retorna "" se deu certo ou o motivo da falha.
func plant(index: int, crop_id: String) -> String:
	var reason := plant_error(index, crop_id)
	if reason != "":
		return reason
	var planted_at := now()
	var seconds := crop_seconds(index, crop_id)
	plots[index] = { "crop": crop_id, "planted_at": planted_at, "ready_at": planted_at + seconds, "watered": false, "job": WorkJobs.crop(crop_id, Database.crops, Database.xp) }
	var seed := str(Database.week_routine.seed_items.get(crop_id, ""))
	if seed != "" and inventory.count(seed) > 0:
		inventory.remove(seed)
		plots[index].job["routine_seed_bonus"] = int(Database.week_routine.seed_bonus)
	_count("plant:" + crop_id)
	_changed()
	return ""


const REPLANT_SECONDS := 120.0


## Por que não dá para trocar a semente do canteiro por `crop_id` ("" = pode): só plantio novo (menos de 2 minutos),
## ainda crescendo e sem rega. A caixa de sementes só oferece isto para o que foi plantado com ela aberta.
func replant_error(index: int, crop_id: String) -> String:
	if not Database.crops.has(crop_id):
		return "Semente desconhecida"
	if plot_status(index) != "growing":
		return "Não dá mais para trocar"
	var target := plot(index)
	if bool(target.get("watered", false)):
		return "Já foi regado"
	if now() - float(target.get("planted_at", 0.0)) >= REPLANT_SECONDS:
		return "Não dá mais para trocar"
	if str(target.crop) == crop_id:
		return "Já é essa planta"
	var reason := content_error("crop", crop_id, Database.crops[crop_id])
	return reason if reason != "" else crop_plot_error(index, crop_id)


## Troca a semente errada: tira a antiga (devolve a semente da rotina e desfaz o contador) e planta a nova.
func replant(index: int, crop_id: String) -> String:
	var reason := replant_error(index, crop_id)
	if reason != "":
		return reason
	var target := plot(index)
	_tell("replant:" + crop_id)
	var old := str(target.crop)
	var seed := str(Database.week_routine.seed_items.get(old, ""))
	if seed != "" and int(target.get("job", {}).get("routine_seed_bonus", 0)) > 0:
		inventory.add(seed, 1)
	_count("plant:" + old, -1)
	plots[index] = {"crop": "", "ready_at": 0.0}
	return plant(index, crop_id)


## Culturas com "greenhouse": "only" (delicadas) só crescem na estufa; "any" cresce nos dois (mais rápido na estufa).
func crop_plot_error(index: int, crop_id: String) -> String:
	if index == int(Database.farm.corn_plot) and crop_id != "corn":
		return "Este canteiro é para milho"
	var mode := str(Database.crops.get(crop_id, {}).get("greenhouse", ""))
	if mode == "only" and not is_greenhouse_plot(index):
		return "Esta planta só cresce na estufa"
	if is_greenhouse_plot(index) and mode == "":
		return "A estufa é para plantas delicadas"
	return ""


## Por que não dá para regar ("" = pode). Uma rega por plantio.
func water_error(index: int) -> String:
	if plot_status(index) == "locked":
		return "Compre este terreno primeiro"
	if plot_status(index) == "empty":
		return "Canteiro vazio"
	if plot_status(index) == "ready":
		return "Já está pronto"
	if bool(plot(index).get("watered", false)):
		return "Já foi regado"
	return ""


## Rega uma planta crescendo: o tempo que falta cai (config farm.water.speedup), uma vez por plantio.
func water(index: int) -> String:
	var reason := water_error(index)
	if reason != "":
		return reason
	var target := plot(index)
	var left := float(target.ready_at) - now()
	target.ready_at = now() + left * (1.0 - float(Database.farm.water.speedup))
	target.watered = true
	_count("water")
	if album_water_drag:
		album.note("water_drag", now())
		_album_event("watered")
	_add_player_xp(int(Database.farm.water.get("xp", 0)))
	_changed()
	Events.world_activity.emit(&"water", str(target.crop), index)
	return ""


## Contrato da colheita: o que valia quando foi plantada (canteiro sem snapshot usa a tabela viva).
func plot_job(index: int) -> Dictionary:
	var target := plot(index)
	if target.get("job", {}).is_empty():
		return WorkJobs.crop(str(target.crop), Database.crops, Database.xp)
	return target.job


## Por que não dá para colher agora ("" = pode): não está pronto ou NADA da colheita cabe no depósito
## (se couber ao menos uma parte, colhe o que dá e o resto espera no canteiro).
func harvest_error(index: int) -> String:
	if plot_status(index) != "ready":
		return "Ainda não está pronto"
	var yield_items: Dictionary = plot_job(index).get("yield", {})
	var plan := fitting_items(yield_items)
	if not plan.moved.is_empty() or plan.left.is_empty():
		return ""
	# "Cesto da horta sem espaço: abra lugar para Cenoura ×4": a falta real, não o tamanho do lote.
	return "%s sem espaço: abra lugar para %s ×%d" % [storage_name(str(plan.blocked)), Database.item_name(str(plan.item)), int(plan.missing)]


## Colhe um canteiro pronto. Retorna os itens recebidos (vazio se não estava pronto). O que não couber fica no canteiro
## (`job.yield` = o resto, `job.partial`); moedas, XP, contadores e bônus saem UMA vez, na primeira retirada.
func harvest(index: int) -> Dictionary:
	if plot_status(index) != "ready":
		return {}
	var crop_id: String = plot(index)["crop"]
	var job := plot_job(index)
	var first := not bool(job.get("partial", false))
	var received: Dictionary = job.get("yield", {}).duplicate()
	var full := harvest_error(index)
	if full != "":
		Events.toast_requested.emit(full)
		return {}
	var product_id := str(Database.crops[crop_id].get("item", crop_id))
	var seed_pending := 0
	if first:
		# Semente fixa do plantio: esperar, lotar o silo ou recarregar não refaz o sorteio.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("harvest:%s:%s:%s" % [growth.taste_seed, index, int(float(plot(index).get("planted_at", 0)) * 1000)])
		if tiro_animated() and rng.randf() < float(Database.mood.animated.harvest_chance):
			var extra := received.duplicate()
			var product := product_id
			if not received.has(product) and not received.is_empty(): product = str(received.keys()[0])
			extra[product] = int(extra.get(product, 0)) + 1
			if storage_error(extra) == "":
				received = extra
				Events.tiro_said.emit("Ajudou na colheita!")
		# Minhoca na terra: só com a vara de bambu; mesma semente do plantio (recarregar não refaz o sorteio).
		if fishing.has_rod("bamboo_rod") and rng.randf() < float(Database.fishing.get("harvest_worm_chance", 0.0)):
			var with_worm := received.duplicate()
			with_worm["bait_worm"] = int(with_worm.get("bait_worm", 0)) + 1
			if storage_error(with_worm) == "":
				received = with_worm
		var seed_bonus := int(job.get("routine_seed_bonus", 0))
		if seed_bonus > 0:
			var with_seed := received.duplicate()
			with_seed[product_id] = int(with_seed.get(product_id, 0)) + seed_bonus
			if storage_error(with_seed) == "":
				received = with_seed
			else:
				seed_pending = seed_bonus
	var plan := fitting_items(received)
	var moved: Dictionary = plan.moved
	_count("routine_harvest", int(moved.get(product_id, 0)))
	if first:
		_count("harvest")
		_count("harvest:" + crop_id)
		_album_event("harvested", {"crop": crop_id})
		_discover("crop:" + crop_id, str(job.get("skill", "agriculture")), int(job.get("skill_xp", 10)))
		coins += int(job.get("coins", 0))
		_add_player_xp(int(job.get("player_xp", 0)))
	for item_id: String in moved:
		inventory.add(item_id, int(moved[item_id]))
	if seed_pending > 0:
		_grant_automatic("week_seed:%s:%s" % [index, plot(index).get("planted_at", 0)], {"items": {product_id: seed_pending}})
	if plan.left.is_empty():
		plots[index] = { "crop": "", "ready_at": 0.0 }
	else:
		var rest := plot(index).duplicate(true)
		var rest_job := job.duplicate(true)
		rest_job["yield"] = (plan.left as Dictionary).duplicate()
		rest_job["partial"] = true
		rest_job["routine_seed_bonus"] = 0
		rest["job"] = rest_job
		plots[index] = rest
		_notify_partial(_partial_text(moved, plan.left, str(plan.blocked)))
	_changed()
	Events.world_activity.emit(&"harvest", crop_id, index)
	return received if plan.left.is_empty() else moved


## Progresso calculado por timestamps; continua com o jogo fechado.
func plot_progress(index: int) -> float:
	if plot_status(index) in ["locked", "empty"]:
		return 0.0
	var target := plot(index)
	var end := float(target["ready_at"])
	var start := float(target.get("planted_at", end - float(Database.crops.get(target["crop"], {}).get("seconds", 60))))
	return clampf((now() - start) / maxf(end - start, 0.001), 0.0, 1.0)


## Quanto a planta já cresceu para o DESENHO da horta (0 a 1): o que falta sobre a duração inteira do plantio. A rega corta
## 30% do que falta, então o desenho salta na hora; sem rega é igual a `plot_progress`.
func plot_growth(index: int) -> float:
	var status := plot_status(index)
	if status in ["locked", "empty"]:
		return 0.0
	if status == "ready":
		return 1.0
	var target := plot(index)
	var end := float(target.ready_at)
	var start := float(target.get("planted_at", end - crop_seconds(index, str(target.crop))))
	var total := end - start
	if bool(target.get("watered", false)):
		total = maxf(total, crop_seconds(index, str(target.crop)))
	return clampf(1.0 - (end - now()) / maxf(total, 0.001), 0.0, 1.0)


func plot_cost(index: int) -> int:
	if index >= int(Database.farm.initial_plots) and index < int(Database.farm.week_extra_until):
		return int(shop_pack("week_plot").price)
	var costs: Array = Database.farm.get("unlock_costs", [])
	return int(costs[index]) if index >= 0 and index < costs.size() else -1


## Expansão em ordem fixa. Valida novamente no momento da compra.
func buy_plot(index: int) -> String:
	if index < 0 or index >= int(Database.farm.corn_plot):
		return "Terreno inválido"
	if index >= int(Database.farm.week_extra_until) and not has_upgrade("farm"):
		return "Compre a escritura do sítio primeiro"
	if index < unlocked_plots:
		return "Este terreno já é seu"
	if index != unlocked_plots:
		return "Compre o terreno %d primeiro" % (unlocked_plots + 1)
	var cost := plot_cost(index)
	if cost < 0:
		return "Terreno indisponível"
	if coins < cost:
		return "Faltam %d moedas" % (cost - coins)
	coins -= cost
	unlocked_plots += 1
	_tell("buy_plot:%d" % index)
	_changed()
	return ""


func _ensure_plots() -> void:
	while plots.size() < int(Database.farm.get("plots", 0)) + int(Database.farm.get("greenhouse_plots", 0)):
		plots.append({ "crop": "", "ready_at": 0.0 })


# --- Nível do jogador e atributos ------------------------------------------------

func xp_to_next_level() -> int:
	return int(Database.xp.get("per_level", 100)) * level


func skill_info(id: String) -> Dictionary:
	return progress.skill_info(id)


func _gain_xp(action: String) -> void:
	_add_player_xp(int(Database.xp.get(action, 0)))


## Contador interno preservado para snapshots e ferramentas; não sobe nível nem paga presentes.
func _add_player_xp(amount: int) -> void:
	xp += amount

func level_reward(target_level: int) -> Dictionary:
	var table: Dictionary = Database.progression.get("level_rewards", {})
	if table.has(str(target_level)):
		return table[str(target_level)].duplicate(true)
	var fallback: Dictionary = table.get("default", {})
	var amount := int(fallback.get("coins_base", 0)) + int(fallback.get("coins_per_level", 0)) * target_level
	return {"coins": mini(amount, int(fallback.get("coins_max", amount)))}


func _award_skill(id: String, amount: int) -> void:
	if not Database.progression.skills.has(id) or amount <= 0:
		return
	progress.skills[id] = int(progress.skills.get(id, 0)) + amount


## Primeira vez (colher uma cultura, fazer uma receita) vale XP multiplicado.
func _discover(key: String, skill: String, amount: int) -> void:
	var multiplier := 1 if progress.discoveries.has(key) else int(Database.progression.settings.first_discovery_multiplier)
	progress.discoveries[key] = true
	_award_skill(skill, amount * multiplier)


func _apply_rewards(rewards: Dictionary) -> void:
	coins += int(rewards.get("coins", 0))
	for id: String in rewards.get("items", {}):
		inventory.add(id, int(rewards["items"][id]))
	for id: String in rewards.get("skill_xp", {}):
		_award_skill(id, int(rewards["skill_xp"][id]))
	for id: String in rewards.get("collections", []):
		progress.collection[id] = true
	for id: String in rewards.get("upgrades", []):
		_grant_upgrade(id)
	for id: String in rewards.get("rods", []):
		give_rod(id)
	for id: String in rewards.get("pieces", []):
		give_piece(id)
	for id: String in rewards.get("unlocks", []):
		progress.unlocks[id] = true
	if rewards.has("needs"):
		dog.apply(rewards.needs, now())


# --- Aquisições (Construir) -------------------------------------------------------

func has_upgrade(id: String) -> bool:
	return progress.has_upgrade(Database.station_upgrade(id))


## Só entra na Coleção o que já dá para vestir (tem arte de sobreposição no Tiro).
func has_overlay(id: String) -> bool:
	var path := str(Database.collections.get(id, {}).get("overlay", ""))
	return path != "" and ResourceLoader.exists(path)


func equip_error(id: String) -> String:
	if not Database.collections.has(id) or not progress.collection.has(id):
		return "Você ainda não tem esse apetrecho"
	var path := str(Database.collections[id].get("overlay", ""))
	if path == "" or not ResourceLoader.exists(path):
		return "Em breve no Tiro"
	if not progress.equipped.has(str(Database.collections[id].get("slot", ""))):
		return "Lugar de roupa desconhecido"
	return ""


func equip(id: String) -> String:
	var error := equip_error(id)
	if error != "":
		return error
	var slot := str(Database.collections[id].slot)
	if progress.equipped[slot] == id:
		return ""
	progress.equipped[slot] = id
	_count("equip")
	_album_event("equipped", {"item": id})
	_changed()
	return ""


func unequip_error(slot: String) -> String:
	return "" if progress.equipped.has(slot) else "Lugar de roupa desconhecido"


func unequip(slot: String) -> String:
	var error := unequip_error(slot)
	if error != "":
		return error
	progress.equipped[slot] = ""
	_changed()
	return ""


func buy_cosmetic_error(id: String) -> String:
	var data: Dictionary = Database.collections.get(id, {})
	if data.get("shop", "") != "petshop":
		return "Apetrecho não está à venda"
	if not has_upgrade("petshop"):
		return "Monte o pet shop"
	if progress.collection.has(id):
		return "Você já tem"
	return "Faltam moedas" if coins < int(data.get("price", 0)) else ""


func buy_cosmetic(id: String) -> String:
	var error := buy_cosmetic_error(id)
	if error != "":
		return error
	coins -= int(Database.collections[id].price)
	progress.collection[id] = true
	_count("buy_cosmetic")
	_changed()
	return ""


# --- Lojas (banca da vovó, Feirante, pet shop): `progression.json → shops` e `shop_items` ---

## Motivo de a loja estar fechada ("" = aberta). Pet shop também exige a construção.
func shop_error(shop_id: String) -> String:
	var shop: Dictionary = Database.shop(shop_id)
	if shop.is_empty():
		return "Loja desconhecida"
	if shop_id == "petshop" and not has_upgrade("petshop"):
		return "Monte o pet shop"
	return requirement_error(shop.get("requirements", {}))


## Pacotes da loja: os revelados (requisitos ok) na ordem do JSON, mais UM bloqueado como dica.
func shop_items(shop_id: String) -> Array[String]:
	var result: Array[String] = []
	if shop_error(shop_id) != "":
		return result
	var hinted := false
	var items: Dictionary = Database.progression.get("shop_items", {})
	for id: String in items:
		if str(items[id].get("shop", "")) != shop_id:
			continue
		if _shop_pack_owned(id, items[id]):
			continue
		if shop_item_locked(id) == "":
			result.append(id)
		elif not hinted:
			hinted = true
			result.append(id)
	return result


## Pacote ainda não liberado (só dica na banca).
func shop_item_locked(id: String) -> String:
	return requirement_error(Database.progression.get("shop_items", {}).get(id, {}).get("requirements", {}))


func _shop_pack_owned(id: String, data: Dictionary) -> bool:
	var pieces: Array = data.get("pieces", [])
	if not pieces.is_empty() and pieces.all(func(piece: Variant) -> bool: return fishing.pieces.has(str(piece))):
		return true
	if data.has("crop") and content_error("crop", str(data.crop), Database.crops[str(data.crop)]) == "":
		return true
	if data.get("plot", false):
		return unlocked_plots >= int(Database.farm.week_extra_until)
	var upgrade := str(data.get("upgrade", ""))
	if progress.collection.has(str(data.get("collection", ""))):
		return true
	return (upgrade != "" and has_upgrade(upgrade)) or (data.get("unique", false) and progress.stat("buy:" + id) > 0)


func _shop_today(shop_id: String = "") -> int:
	if shop_id == "week_cart":
		return cart_day()
	return maxi(int(floor(_local_time() / 86400.0)), progress.shop_day_max)


## Pacote como vale AGORA. Pacote com `rotation` (oferta do dia) devolve a entrada do dia — escolhida pelo dia local e
## pela semente do Tiro, pulando as entradas cujos requisitos ainda não valem — por cima dos campos do pacote.
func shop_pack(id: String) -> Dictionary:
	var data: Dictionary = Database.progression.get("shop_items", {}).get(id, {})
	var rotation: Array = data.get("rotation", [])
	if rotation.is_empty():
		return data
	var start := (_shop_today(str(data.shop)) + absi(hash(str(growth.taste_seed)))) % rotation.size()
	for step in rotation.size():
		var entry: Dictionary = rotation[(start + step) % rotation.size()]
		if requirement_error(entry.get("requirements", {})) == "":
			var merged: Dictionary = data.duplicate()
			merged.erase("rotation")
			merged.erase("requirements")
			merged["requirements"] = data.get("requirements", {})
			for key: String in entry:
				if key != "requirements":
					merged[key] = entry[key]
			return merged
	return data


## Quantos ainda hoje (-1 = sem limite).
func shop_daily_left(id: String) -> int:
	var data: Dictionary = Database.progression.get("shop_items", {}).get(id, {})
	if not data.has("daily"):
		return -1
	var entry: Dictionary = progress.shop_daily.get(id, {})
	var used := int(entry.get("n", 0)) if int(entry.get("day", -1)) == _shop_today(str(data.shop)) else 0
	return maxi(0, int(data.daily) - used)


## Maior quantidade que dá para comprar agora (0 = nenhuma).
func shop_max_qty(id: String) -> int:
	var data: Dictionary = shop_pack(id)
	if data.is_empty():
		return 0
	var best := int(data.get("max", 10))
	var left := shop_daily_left(id)
	if left >= 0:
		best = mini(best, left)
	best = mini(best, coins / maxi(1, int(data.price)))
	while best > 0 and (storage_error(_pack_items(data, best)) != "" or not inventory.has_all(_pack_materials(data, best))):
		best -= 1
	if best > 0 and buy_shop_item_error(id, best) == "Você já tem":
		return 0
	return best


func _pack_items(data: Dictionary, qty: int) -> Dictionary:
	var result := {}
	for item: String in data.get("items", {}):
		result[item] = int(data.items[item]) * qty
	return result


## Materiais cobrados junto com o preço (vara de molinete: fibras).
func _pack_materials(data: Dictionary, qty: int) -> Dictionary:
	var result := {}
	for item: String in data.get("materials", {}):
		result[item] = int(data.materials[item]) * qty
	return result


func buy_shop_item_error(id: String, qty: int = 1) -> String:
	var data: Dictionary = shop_pack(id)
	if data.is_empty():
		return "Produto desconhecido"
	var closed := shop_error(str(data.get("shop", "")))
	if closed != "":
		return closed
	var locked := requirement_error(data.get("requirements", {}))
	if locked != "":
		return locked
	if qty < 1 or qty > int(data.get("max", 10)):
		return "Quantidade inválida"
	var left := shop_daily_left(id)
	if left == 0:
		return "Volta amanhã"
	if left >= 0 and qty > left:
		return "Só mais %d hoje" % left
	var rods: Array = data.get("rods", [])
	if not rods.is_empty() and rods.all(func(rod: Variant) -> bool: return fishing.has_rod(str(rod))):
		return "Você já tem"
	if _shop_pack_owned(id, data):
		return "Você já tem"
	var cost := int(data.price) * qty
	if coins < cost:
		return "Faltam %d moedas" % (cost - coins)
	var materials := _pack_materials(data, qty)
	if not inventory.has_all(materials):
		return _missing_text(materials, "Faltam materiais")
	return storage_error(_pack_items(data, qty))


func buy_shop_item(id: String, qty: int = 1, expected_day: int = -1, announce: bool = true) -> String:
	if expected_day >= 0 and expected_day != cart_day():
		return "A oferta de hoje mudou"
	var error := buy_shop_item_error(id, qty)
	if error != "":
		return error
	var data: Dictionary = shop_pack(id)
	coins -= int(data.price) * qty
	if data.get("plot", false):
		unlocked_plots += 1
	inventory.remove_all(_pack_materials(data, qty))
	if data.has("purchase_rewards"):
		_grant_automatic("purchase:" + id, data.purchase_rewards)
	_apply_shop_pack(id, data, qty, announce)
	return ""


## `announce` falso = quem chamou (a tela da banca) faz o voo dos itens até a Mochila por conta própria.
func _apply_shop_pack(id: String, data: Dictionary, qty: int, announce: bool = true) -> void:
	var upgrade := str(data.get("upgrade", ""))
	if upgrade != "":
		_build_upgrade(upgrade)
	if data.has("crop"):
		progress.unlocks["crop:" + str(data.crop)] = true
	var gained := _pack_items(data, qty)
	for item: String in gained:
		inventory.add(item, int(gained[item]))
		_count("bought:" + item, int(gained[item]))
	for rod: String in data.get("rods", []):
		give_rod(rod)
	for piece: String in data.get("pieces", []):
		give_piece(piece)
	var collection := str(data.get("collection", ""))
	if collection != "":
		progress.collection[collection] = true
	_count("bought_shop:" + str(data.shop), qty)
	_count("buy:" + id, qty)
	if data.has("daily"):
		var today := _shop_today(str(data.shop))
		if data.shop == "week_cart":
			_week_touch()
		else:
			progress.shop_day_max = today
		var entry: Dictionary = progress.shop_daily.get(id, {})
		var used := int(entry.get("n", 0)) if int(entry.get("day", -1)) == today else 0
		progress.shop_daily[id] = {"day": today, "n": used + qty}
	_changed()
	if announce and not gained.is_empty():
		Events.items_gained.emit(gained, 0, Vector2(-1, -1))
	if upgrade != "":
		Events.world_activity.emit(&"build", upgrade, -1)


# --- Armazenamento ----------------------------------------------------------------
# Cada item mora num depósito (items.json "storage" ou a categoria em progression.json → storage).
# O limite só vale depois de construir o depósito, ou desde já quando o depósito tem
# `prebuild_capacity` no JSON (a etapa de cada depósito liga o campo; sem ele vale a regra antiga).
# Capacidade = max(curva do estágio, piso legado COMPRADO). Excesso de estoque nunca some: só bloqueia
# novas entradas; consumir, vender e entregar continuam funcionando.
# Níveis de ampliação são melhorias comuns (`owned`) com "storage_capacity": sem estado novo no save.

## Depósito do item ("" = sem limite: ração, itens fora de qualquer categoria).
func storage_of(item_id: String) -> String:
	var item: Dictionary = Database.items.get(item_id, {})
	var forced := str(item.get("storage", ""))
	if forced != "":
		return "" if forced == "none" or not Database.progression.storage.has(forced) else forced
	var category := str(item.get("category", "product"))
	for id: String in Database.progression.storage:
		if category in Database.progression.storage[id].get("categories", []):
			return id
	return ""


## Desliga os limites (só testes automatizados que enchem a mochila).
var unlimited_storage := false


## O depósito tem limite agora? Construído ou com capacidade provisória (`prebuild_capacity`).
func storage_active(id: String) -> bool:
	if unlimited_storage:
		return false
	var data: Dictionary = Database.progression.storage.get(id, {})
	if data.is_empty():
		return false
	return data.has("prebuild_capacity") or has_upgrade(str(data.building))


## Capacidade provisória antes do prédio (0 = o depósito ainda não tem limite provisório).
func storage_prebuild(id: String) -> int:
	return int(Database.progression.storage.get(id, {}).get("prebuild_capacity", 0))


## Curva do estágio atual: base e ampliações compradas (ou a capacidade provisória sem o prédio).
func storage_curve(id: String) -> int:
	var data: Dictionary = Database.progression.storage.get(id, {})
	if not has_upgrade(str(data.get("building", ""))):
		return storage_prebuild(id)
	var total := int(data.get("base", 0))
	for upgrade_id: String in data.get("levels", []):
		if has_upgrade(upgrade_id):
			total += int(Database.progression.upgrades[upgrade_id].get("storage_capacity", 0))
	return total


## Piso legado: o que o save já tinha COMPRADO pela tabela congelada (nunca o estoque). Só sobe.
## Vem SÓ do que a migração gravou em `economy.storage_floor` (e do que foi comprado antes de a etapa
## do depósito trocar a curva): comprar agora, num jogo novo, vale a curva R1 (silo 32, não 40).
func storage_floor(id: String) -> int:
	return economy.floor_of(id)


## Nome do depósito para o jogador: "Cesto da horta" até o prédio existir (`prebuild_name`).
func storage_name(id: String) -> String:
	var data: Dictionary = Database.progression.storage.get(id, {})
	if not has_upgrade(str(data.get("building", ""))) and data.has("prebuild_name"):
		return str(data.prebuild_name)
	return str(data.get("name", id))


func storage_capacity(id: String) -> int:
	if not Database.progression.storage.has(id):
		return 0
	return maxi(storage_curve(id), storage_floor(id))


func storage_used(id: String) -> int:
	var total := 0
	for item_id: String in inventory.counts:
		if storage_of(item_id) == id:
			total += inventory.count(item_id)
	return total


func storage_space(id: String) -> int:
	return maxi(0, storage_capacity(id) - storage_used(id))


## Quantas unidades passam do limite (excesso legado ou de uma curva nova menor).
func storage_excess(id: String) -> int:
	return maxi(0, storage_used(id) - storage_capacity(id))


## Quanto o depósito passa a caber com esta compra ({} se a melhoria não mexe em depósito): "16 → 32".
func storage_upgrade_preview(upgrade_id: String) -> Dictionary:
	for depot: String in Database.progression.storage:
		var data: Dictionary = Database.progression.storage[depot]
		if upgrade_id != str(data.get("building", "")) and not upgrade_id in data.get("levels", []):
			continue
		var total := int(data.get("base", 0))
		for level_id: String in data.get("levels", []):
			if level_id == upgrade_id or has_upgrade(level_id):
				total += int(Database.progression.upgrades[level_id].get("storage_capacity", 0))
		return {"depot": depot, "from": storage_capacity(depot), "to": maxi(total, storage_floor(depot))}
	return {}


## Ampliações (`_2` em diante) já compradas, de qualquer depósito; o edifício inicial não conta.
## Derivado da posse (saves antigos entram sozinhos; comprar conta uma vez, abrir painel nunca).
func storage_upgrades_owned() -> int:
	var total := 0
	for depot: String in Database.progression.storage:
		for upgrade_id: String in Database.progression.storage[depot].get("levels", []):
			if has_upgrade(upgrade_id):
				total += 1
	return total


## Próxima ampliação do depósito ("" se já está no máximo).
func storage_next_upgrade(id: String) -> String:
	for upgrade_id: String in Database.progression.storage.get(id, {}).get("levels", []):
		if not has_upgrade(upgrade_id):
			return upgrade_id
	return ""


## VALIDAÇÃO ÚNICA do inventário projetado: depois de tirar `outgoing` e pôr `incoming`, cada depósito
## limitado ainda cabe? Consulta pura (sem RNG, contador, recarga nem efeito). Soma por depósito, e quem só
## consome ou vende nunca é bloqueado, mesmo acima do limite. Devolve {} se cabe ou
## {depot, missing}: `missing` é a falta REAL de espaço (não o tamanho do lote).
func storage_shortage(incoming: Dictionary, outgoing: Dictionary = {}) -> Dictionary:
	var gain := {}
	for item_id: String in incoming:
		var id := storage_of(item_id)
		if id != "" and storage_active(id) and int(incoming[item_id]) > 0:
			gain[id] = int(gain.get(id, 0)) + int(incoming[item_id])
	for id: String in gain:
		var loss := 0
		for item_id: String in outgoing:
			if storage_of(item_id) == id:
				loss += mini(int(outgoing[item_id]), inventory.count(item_id))
		var projected := storage_used(id) - loss + int(gain[id])
		if projected > storage_capacity(id):
			return {"depot": id, "missing": projected - storage_capacity(id)}
	return {}


## Nome do depósito que não comporta a entrada ("" se cabe).
func storage_full(items: Dictionary, outgoing: Dictionary = {}) -> String:
	return str(storage_shortage(items, outgoing).get("depot", ""))


## Texto pronto para toast quando os itens não cabem ("" se cabem).
func storage_error(items: Dictionary, outgoing: Dictionary = {}) -> String:
	var full := storage_full(items, outgoing)
	if full == "":
		return ""
	return "%s sem espaço" % storage_name(full)


## Transação manual: consome `take` e recebe `give` (e/ou gasta `coin_cost`) numa só validação.
## Falta de moeda/ingrediente ou de espaço projetado: nada é aplicado.
func transaction_error(take: Dictionary = {}, give: Dictionary = {}, coin_cost: int = 0) -> String:
	if coins < coin_cost:
		return "Faltam %d moedas" % (coin_cost - coins)
	if not inventory.has_all(take):
		return _missing_text(take, "Faltam itens")
	return storage_error(give, take)


# --- Presentes para guardar (recibos de recompensas automáticas) -------------------------------

## Recompensa AUTOMÁTICA (nível, capítulo, vínculo, cliente, projeto): `auto_id` é a identidade estável
## ("level:8", "chapter:6", "customer:lais:2", "project:park_bench"). Moedas, XP, coleções e
## desbloqueios saem UMA vez; só os itens que não cabem esperam num recibo persistente.
## Devolve {"paid": bool, "items": itens guardados agora, "pending": itens no recibo}.
func _grant_automatic(auto_id: String, rewards: Dictionary) -> Dictionary:
	if economy.granted.has(auto_id):
		return {"paid": false, "items": {}, "pending": {}}
	economy.granted[auto_id] = true
	_tell("prize:" + auto_id)
	var stored := {}
	var waiting := {}
	var space := {}
	var wanted: Dictionary = rewards.get("items", {})
	for item_id: String in wanted:
		var amount := int(wanted[item_id])
		var depot := storage_of(item_id)
		var fits := amount
		if depot != "" and storage_active(depot):
			fits = mini(amount, int(space.get(depot, storage_space(depot))))
			space[depot] = int(space.get(depot, storage_space(depot))) - fits
		if fits > 0:
			stored[item_id] = fits
		if amount > fits:
			waiting[item_id] = amount - fits
	var effects := rewards.duplicate(true)
	effects["items"] = stored
	_apply_rewards(effects)
	if not waiting.is_empty():
		economy.pending[auto_id] = {"items": waiting, "label": _receipt_label(auto_id), "source": auto_id.get_slice(":", 0)}
	return {"paid": true, "items": stored, "pending": waiting}


func _receipt_label(auto_id: String) -> String:
	var kind := auto_id.get_slice(":", 0)
	var number := int(auto_id.get_slice(":", 1)) if auto_id.get_slice(":", 1).is_valid_int() else 0
	match kind:
		"week_challenge":
			return "Desafio da vovó"
		"quest":
			return str(Database.quests.get(auto_id.get_slice(":", 1), {}).get("name", "Missão"))
		"today":
			return "Hoje no Sítio"
		"recipe":
			return "Ingrediente do dia"
		"daily":
			return "Presente do dia"
		"weekly":
			return str(Database.routines.get("weekly", {}).get("missions", {}).get(auto_id.get_slice(":", 2), {}).get("name", "Semanal"))
		"purchase":
			return str(shop_pack(auto_id.trim_prefix("purchase:")).get("name", "Compra na banca"))
		"level":
			return "Nível %d" % number
		"chapter":
			var chapters: Array = Database.progression.get("chapters", [])
			return str(chapters[number - 1].name) if number >= 1 and number <= chapters.size() else "Capítulo %d" % number
		"customer":
			return str(Database.npcs.get(auto_id.get_slice(":", 1), {}).get("name", auto_id.get_slice(":", 1)))
		"project":
			return "Projeto da vila"
		"album":
			return "Álbum de fotos"
		"leash_level":
			return "Nível do passeio"
		"fish_chest":
			return "Baú da lagoa"
		"lake_bubbles":
			return "Bolhas da lagoa"
		"box":
			return "Nível %d da caixa" % number
		"box_gift":
			return "Presente do Feirante"
		"almanac":
			return "Almanaque dos peixes"
		"week_bait":
			return "Iscas da vovó"
		"week_daily":
			return str(Database.week_routine.daily.get(auto_id.get_slice(":", 2), {}).get("label", Database.week_routine.text.list))
		"week_line":
			return str(_week_line_definition(auto_id.get_slice(":", 1)).get("name", Database.week_routine.text.open_lines))
		"week_seed":
			return str(Database.week_routine.text.seed) % int(Database.week_routine.seed_bonus)
		"trick_show", "trick_show_perfect":
			return "Show de truques"
	return auto_id.get_slice(":", 1) if ":" in auto_id else auto_id


func pending_reward_count() -> int:
	return economy.pending_count()


func pending_reward_total() -> int:
	return economy.pending_total()


## Por que nada do(s) presente(s) pode ser guardado agora ("" = ao menos uma unidade cabe).
func pending_reward_error(receipt_id: String = "") -> String:
	var plan := _pending_plan(receipt_id)
	if not plan.moved.is_empty():
		return ""
	if plan.blocked == "":
		return "Nenhum presente para guardar"
	return pending_blocked_text(plan)


## "Armazém sem espaço: abra lugar para Tábua ×3" (a falta real do primeiro item que não coube).
func pending_blocked_text(plan: Dictionary) -> String:
	return "%s sem espaço: abra lugar para %s ×%d" % [storage_name(str(plan.blocked)),Database.item_name(str(plan.item)), int(plan.missing)]


## Aviso do que ainda não cabe ("" = tudo cabe ou nada pendente). Usado pela Mochila.
func pending_reward_hint(receipt_id: String = "") -> String:
	var plan := _pending_plan(receipt_id)
	return pending_blocked_text(plan) if plan.blocked != "" else ""


## Quanto de cada recibo cabe agora (sem alterar nada): {moved: {id: {item: qtd}}, blocked: depósito,
## item e missing: o primeiro item que não coube e quantas unidades faltam de espaço}.
func _pending_plan(receipt_id: String) -> Dictionary:
	var moved := {}
	var blocked := ""
	var blocked_item := ""
	var missing := 0
	var space := {}
	for id: String in economy.pending:
		if receipt_id != "" and id != receipt_id:
			continue
		for item_id: String in economy.pending[id].items:
			var amount := int(economy.pending[id].items[item_id])
			var depot := storage_of(item_id)
			var fits := amount
			if depot != "" and storage_active(depot):
				fits = mini(amount, int(space.get(depot, storage_space(depot))))
				space[depot] = int(space.get(depot, storage_space(depot))) - fits
			if fits > 0:
				if not moved.has(id):
					moved[id] = {}
				moved[id][item_id] = fits
			if fits < amount and blocked == "":
				blocked = depot
				blocked_item = item_id
				missing = amount - fits + storage_excess(depot)
	return {"moved": moved, "blocked": blocked, "item": blocked_item, "missing": missing}


## Guarda na Mochila o que cabe de cada presente (todos, ou só `receipt_id`). O restante continua no
## recibo, sem perda nem pagamento repetido. Devolve {item: qtd} guardados ({} se nada coube).
func claim_pending_rewards(receipt_id: String = "") -> Dictionary:
	if pending_reward_error(receipt_id) != "":
		return {}
	var plan := _pending_plan(receipt_id)
	var total := {}
	for id: String in plan.moved:
		for item_id: String in plan.moved[id]:
			var amount := int(plan.moved[id][item_id])
			inventory.add(item_id, amount)
			total[item_id] = int(total.get(item_id, 0)) + amount
			var left := int(economy.pending[id].items[item_id]) - amount
			if left > 0:
				economy.pending[id].items[item_id] = left
			else:
				economy.pending[id].items.erase(item_id)
		if economy.pending[id].items.is_empty():
			economy.pending.erase(id)
	_changed()
	Events.items_gained.emit(total, 0, Vector2(-1, -1))
	return total


## Requisitos que dependem de fora do ProgressionState (afeto do Tiro e hora local) são checados
## aqui; os demais vão para o `progress`. Todo conteúdo passa por este embrulho (content_error também).
func requirement_error(requirements: Dictionary) -> String:
	if requirements.has("story_day") and content_day() < int(requirements.story_day):
		return "Continue a História"
	if requirements.has("album_photo") and not album.has_photo(str(requirements.album_photo)):
		return "No Dia do Tiro"
	if requirements.has("rod") and not fishing.has_rod(str(requirements.rod)):
		return "Ganhe a " + str(Database.fishing.get("rods", {}).get(str(requirements.rod), {}).get("name", requirements.rod)).to_lower()
	if requirements.has("piece") and not fishing.pieces.has(str(requirements.piece)):
		return "Ganhe a ajuda: " + str(Database.fishing.get("pieces", {}).get(str(requirements.piece), {}).get("name", requirements.piece))
	for item_id: String in requirements.get("items", {}):
		if inventory.count(item_id) < int(requirements["items"][item_id]):
			return "Falta " + Database.item_name(item_id)
	if requirements.has("courage") and courage() < int(requirements.courage):
		return "Coragem: faltam %d" % (int(requirements.courage) - courage())
	if requirements.has("courage_level") and courage_level() < int(requirements.courage_level):
		return "Coragem: " + courage_name(int(requirements.courage_level))
	# Amigo apresentado por outro: o outro precisa estar com todos os corações (`friends.json → <amigo>.introduces`).
	if requirements.has("introduced_by"):
		var introducer := str(requirements.introduced_by)
		if friend_hearts(introducer) < Database.friends.settings.hearts.size():
			return "%s apresenta" % str(friend_def(introducer).get("name", introducer))
	if requirements.has("fishing_level") and fishing_level() < int(requirements.fishing_level):
		return "Pesca nível %d" % int(requirements.fishing_level)
	if requirements.has("growth"):
		var target := growth.phase_index(str(requirements.growth))
		if target < 0:
			return "Fase desconhecida"
		if growth.phase_index() < target:
			return "Quando ele for " + str(Database.growth.phases[target].name)
	for house_id: String in requirements.get("house", []):
		if not house_has(house_id):
			return "Ainda não chegou: " + house_item_name(house_id)
	var reason := progress.requirement_error(requirements)
	if reason != "":
		return reason
	for project_id: String in requirements.get("projects", []):
		if not Database.projects.get("projects", {}).has(project_id):
			return "Projeto desconhecido"
		if not projects.is_completed(project_id):
			return "Depois de: " + str(Database.project(project_id).get("name", project_id))
	if requirements.has("hours"):
		var from_hour := int(requirements.hours[0])
		var to_hour := int(requirements.hours[1])
		var hour := int(Time.get_datetime_dict_from_unix_time(_local_time()).hour)
		var inside := from_hour <= hour and hour < to_hour if from_hour < to_hour else hour >= from_hour or hour < to_hour
		if not inside:
			return "Só das %dh às %dh" % [from_hour, to_hour]
	return ""

func content_error(kind: String, id: String, data: Dictionary) -> String:
	if progress.unlocks.has(kind + ":" + id):
		return ""
	return requirement_error(data.get("requirements", {}))


func current_chapter() -> Dictionary:
	return progress.current_chapter()


func upgrade_error(id: String) -> String:
	var data: Dictionary = Database.progression.upgrades.get(id, {})
	if data.is_empty():
		return "Melhoria desconhecida"
	if has_upgrade(id):
		return "Já adquirido"
	if data.has("auto_grant"):
		return "Abre sozinho: " + str(data.get("auto_hint", ""))
	if data.has("kit"):
		var kit_error := requirement_error(data.get("requirements", {}))
		return kit_error if kit_error != "" else "Compre o kit na banca da vovó"
	if data.has("nature_unlock"):
		var unlock: Dictionary = data.nature_unlock
		return "Busque em %s até o nível %d" % [Database.progression.nature_sites[unlock.site].name, int(unlock.level)]
	var reason := requirement_error(data.get("requirements", {}))
	if reason != "":
		return reason
	if coins < int(data.get("cost", 0)):
		return "Faltam %d moedas" % (int(data.cost) - coins)
	if not inventory.has_all(data.get("materials", {})):
		return _missing_text(data.get("materials", {}), "Faltam materiais")
	return ""


func buy_upgrade(id: String) -> String:
	var reason := upgrade_error(id)
	if reason != "":
		return reason
	var data: Dictionary = Database.progression.upgrades[id]
	inventory.remove_all(data.get("materials", {}))
	coins -= int(data.get("cost", 0))
	_build_upgrade(id)
	_changed()
	Events.world_activity.emit(&"build", id, -1)
	return ""


func _build_upgrade(id: String) -> void:
	var data: Dictionary = Database.progression.upgrades[id]
	_grant_upgrade(id)
	_apply_rewards({"skill_xp": data.get("skill_xp", {})})
	_tell("build:" + id)
	_count("build")
	_add_player_xp(int(data.get("player_xp", 10)))


func _grant_upgrade(id: String) -> void:
	if has_upgrade(id):
		return
	progress.owned[id] = true
	var data: Dictionary = Database.progression.upgrades[id]
	if data.has("nature_unlock"):
		var site: String = data.nature_unlock.site
		var target := int(data.nature_unlock.level) - 1
		progress.nature_xp[site] = maxi(int(progress.nature_xp.get(site, 0)), int(Database.progression.nature_sites[site].levels[target].xp))
	for site: String in Database.progression.nature_sites:
		_sync_nature_unlocks(site)


# --- Feira (venda direta e encomendas) --------------------------------------------

func sale_price(item_id: String, world_id: String = "") -> int:
	var price := int(Database.items.get(item_id, {}).get("sell_price", 0))
	if world_id == "farm" and farm_week_active():
		return int(Database.farm.week_sell_prices.get(item_id, price))
	return price


func sell(item_id: String, amount: int = 1, world_id: String = "") -> String:
	if world_id not in ["", "farm", "village"]:
		return "Lugar de venda desconhecido"
	if world_id != "":
		var reason := requirement_error(Database.worlds[world_id].get("requirements", {}))
		if reason != "": return reason
	var price := sale_price(item_id, world_id)
	if amount <= 0 or price <= 0:
		return "Venda inválida"
	if not inventory.remove(item_id, amount):
		return "Você não tem essa quantidade"
	coins += price * amount
	_count("trade")
	_count("sold", amount)
	if world_id != "":
		_count("sold:" + world_id, amount)
		_count("sold:%s:%s" % [world_id, item_id], amount)
	_award_skill("commerce", int(Database.items[item_id].get("trade_xp", 1)) * amount)
	_changed()
	return ""


func cart_day() -> int:
	return maxi(week_day_number(), week.high_day)


# --- A caixa do Feirante (docs/plans/feirante) ------------------------------------------------
# A caixa pede três pratos e diz o que pode ir neles (`BoxRules`, data/merchant_box.json). O prato posto na caixa só sai
# da geladeira quando ela vai embora: até lá dá para trocar à vontade. Guardado em `week.box`.

## A caixa já chegou? (o Feirante está na estrada e já se apresentou)
func box_open() -> bool:
	return shop_error("week_cart") == "" and not merchant_intro_due() and not _box_order().is_empty()


## Na primeira caixa o fogão tem um lugar só: prato não faz esperar, para a pessoa fechar a caixa na mesma visita.
func _first_box_seconds(seconds: float) -> float:
	if progress.stat("box_closed") > 0 or not week.box.has("order"):
		return seconds
	return minf(seconds, float(Database.merchant_box.get("first_seconds", seconds)))


func box_stars() -> int:
	return int(week.box.get("stars", 0))


func box_level() -> int:
	return int(BoxRules.progress(box_stars()).level)


## Dá para a pessoa conseguir o ingrediente hoje? Só entra na caixa o que ela tem ou já sabe plantar, criar ou pescar.
func _box_reach(ingredient_id: String) -> bool:
	for item: String in DishRules.ingredient(ingredient_id).get("items", []):
		if inventory.count(item) > 0:
			return true
		if Database.crops.has(item):
			if requirement_error(Database.crops[item].get("requirements", {})) == "":
				return true
		elif ingredient_id == "leite":
			if progress.stat("produce:milk") > 0:
				return true
		elif ingredient_id == "ovo":
			if progress.stat("produce:egg") > 0:
				return true
		elif ingredient_id in ["peixe", "peixe_grande"]:
			if progress.stat("fish:" + item) > 0:
				return true
		else:
			return true
	return false


## O que a pessoa já abriu: {have, types, day}. A caixa só nasce disto.
func box_pantry() -> Dictionary:
	var day := content_day()
	var have: Array[String] = []
	for id: String in DishRules.available(day):
		if _box_reach(id):
			have.append(id)
	return {"have": have, "types": DishRules.open_types(day), "day": day}


## Pratos que é bom a primeira caixa aceitar: os que já estão prontos e os que a pessoa inventou por último.
func _box_mine() -> Array:
	var mine: Array = []
	for item_id: String in inventory.counts:
		var ready := dish_of_item(item_id) if inventory.count(item_id) > 0 else {}
		if not ready.is_empty() and not ready.ingredients.is_empty():
			mine.append({"t": str(ready.type), "it": ready.ingredients})
	var known: Array = week.dishes.keys()
	known.reverse()
	for id: String in known:
		if id.begins_with("dish:"):
			var info := DishRules.parse_key(id.trim_prefix("dish:"))
			if not info.is_empty():
				mine.append({"t": str(info.type), "it": info.ingredients})
	return mine


## O pedido aberto; monta o próximo quando não há nenhum. Nasce sempre igual para o mesmo save.
func _box_order() -> Dictionary:
	var box: Dictionary = week.box
	if box.get("order", {}).is_empty():
		var pantry := box_pantry()
		var number := int(box.get("n", 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("box:%d:%d" % [number, growth.taste_seed])
		var before: Dictionary = box.get("pantry", {})
		var fresh := {}
		if number > 0 and not before.is_empty():
			fresh = {"have": pantry.have.filter(func(id: String) -> bool: return id not in before.have),
				"types": pantry.types.filter(func(id: String) -> bool: return id not in before.types)}
		var made := BoxRules.order(box_level(), pantry, box.get("seen", {}), rng, _box_mine() if number == 0 else [], fresh)
		if made.is_empty():
			return {}
		for key: String in made.forgot:
			box.seen.erase(key)
		made.erase("forgot")
		made["day"] = pantry.day
		made["who"] = str(_box_client(number).npc)
		box["order"] = made
		box["pantry"] = {"have": pantry.have, "types": pantry.types}
		box["inside"] = {}
		box["tips"] = {}
		box["paid"] = 0
	return box.order


func _box_client(number: int) -> Dictionary:
	var list: Array = (Database.merchant_box.clients as Array).filter(func(client: Dictionary) -> bool:
		return not client.has("quest") or progress.claimed_quests.has(str(client.quest)))
	return list[number % list.size()]


## Ingredientes de cada prato dentro da caixa: {tipo: [ingredientes]}. Prato que saiu da geladeira (comeram, venderam)
## sai da caixa também.
func _box_inside() -> Dictionary:
	var result := {}
	var inside: Dictionary = week.box.get("inside", {})
	for type: String in inside.keys():
		var item := str(inside[type])
		if inventory.count(item) <= 0:
			inside.erase(type)
			continue
		result[type] = dish_of_item(item).ingredients
	return result


## Tudo o que a tela precisa. {} enquanto a caixa não chegou.
func box_view() -> Dictionary:
	if not box_open():
		return {}
	var order := _box_order()
	var box: Dictionary = week.box
	var inside := _box_inside()
	var seen: Dictionary = box.get("seen", {})
	var dishes := {}
	var left: Dictionary = order.limits
	var old := 0
	for type: String in inside:
		left = BoxRules.minus(left, inside[type])
		var known: bool = seen.has(BoxRules.key(type, inside[type]))
		old += int(known)
		dishes[type] = {"item": str(box.inside[type]), "it": inside[type], "old": known}
	var level := BoxRules.progress(box_stars())
	return {"n": int(box.get("n", 0)), "level": level.level, "have": level.have, "need": level.need, "total": box_stars(),
		"who": str(order.who), "client": _box_client_of(str(order.who)), "types": order.types, "limits": BoxRules.arranged(order.limits), "one": order.one,
		"ways": order.ways, "left": left, "inside": dishes, "tips": box.get("tips", {}), "paid": int(box.get("paid", 0)),
		"worth": BoxRules.worth(int(box.get("paid", 0)), old), "full": dishes.size() == 3,
		"stuck": BoxRules.stuck(order, inside, int(order.day)), "gift": box.get("gift", {})}


func _box_client_of(npc: String) -> Dictionary:
	for client: Dictionary in Database.merchant_box.clients:
		if str(client.npc) == npc:
			return client
	return Database.merchant_box.clients[0]


## Por que o prato não entra ({} = entra). Ver `BoxRules.barred`.
func box_barred(item_id: String) -> Dictionary:
	var dish := dish_of_item(item_id)
	return {"type": true} if dish.is_empty() or not box_open() else BoxRules.barred(_box_order(), _box_inside(), str(dish.type), dish.ingredients)


## Por que um prato com estes ingredientes não entra, e se já foi mandado: {barred, old}. Para a cozinha, antes de fazer.
func box_check(type: String, ingredients: Array) -> Dictionary:
	if not box_open():
		return {"barred": {"type": true}, "old": false}
	return {"barred": BoxRules.barred(_box_order(), _box_inside(), type, ingredients), "old": week.box.get("seen", {}).has(BoxRules.key(type, ingredients))}


## Pratos prontos na geladeira, na ordem da prateleira: o que cabe e é novo, o que cabe, o que não cabe.
## [{item, qty, type, it, stars, old, barred}]
func box_shelf() -> Array[Dictionary]:
	var shelf: Array[Dictionary] = []
	if not box_open():
		return shelf
	var order := _box_order()
	var inside := _box_inside()
	for item_id: String in inventory.counts:
		var qty := inventory.count(item_id) - int(item_id in week.box.inside.values())
		var dish := dish_of_item(item_id) if qty > 0 else {}
		if dish.is_empty() or dish.ingredients.is_empty():
			continue
		shelf.append({"item": item_id, "qty": qty, "type": str(dish.type), "it": dish.ingredients,
			"stars": int(DishRules.parse(item_id).get("stars", 1)) if item_id.begins_with(DishRules.PREFIX) else 1,
			"old": week.box.get("seen", {}).has(BoxRules.key(str(dish.type), dish.ingredients)),
			"barred": BoxRules.barred(order, inside, str(dish.type), dish.ingredients)})
	var rank := func(dish: Dictionary) -> int:
		return (0 if not dish.old else 1) if dish.barred.is_empty() else (3 if dish.barred.has("type") else 2)
	shelf.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var first: int = rank.call(a)
		var second: int = rank.call(b)
		if first != second:
			return first < second
		return str(a.item) < str(b.item))
	return shelf


## Põe um prato pronto na caixa (troca o do mesmo tipo). "" = entrou.
func box_put(item_id: String) -> String:
	if not box_open():
		return "A caixa ainda não chegou"
	if inventory.count(item_id) <= 0:
		return "Você não tem esse prato"
	if not box_barred(item_id).is_empty():
		return "Não cabe nesta caixa"
	var type := str(dish_of_item(item_id).type)
	week.box.inside.erase(type)
	week.box.inside[type] = item_id  # o último posto fica no fim: é o primeiro que a dica manda tirar
	_count("box_put")
	_changed()
	return ""


func box_take(type: String) -> void:
	if week.box.get("inside", {}).erase(type):
		_changed()


## Ele conta um ingrediente (vale uma estrela) ou, de graça, aponta o prato que não deixa fechar. Ver `BoxRules.next_tip`.
func box_tip(looking: String = "") -> Dictionary:
	if not box_open():
		return {}
	var box: Dictionary = week.box
	return _told(BoxRules.next_tip(_box_order(), _box_inside(), box.tips, box.get("seen", {}), int(box.order.day), looking))


## A mesma dica, pedida no alto do Inventar: conta também o que está na geladeira, no fogo e na panela, e fala só do
## prato da vez. {} = não há o que contar (e não cobra).
func box_tip_cooking(type: String, pot: Array) -> Dictionary:
	if not box_open() or type not in _box_order().types or box_made().has(type):
		return {}
	var box: Dictionary = week.box
	var order := _box_order()
	var seen: Dictionary = box.get("seen", {})
	var inside := {}
	for other: String in box_made():
		inside[other] = box_made()[other].it
	if BoxRules.plan(order, inside, box.tips, seen, int(order.day)) == null:
		inside = _box_inside()  # um prato da geladeira não pode atrapalhar a dica: só o que está na caixa manda
	var told: Dictionary = box.tips.duplicate(true)
	var with_pot := told.duplicate(true)
	with_pot[type] = (told.get(type, []) as Array).duplicate()
	for id: Variant in pot:
		if str(id) not in with_pot[type]:
			with_pot[type].append(str(id))
	var fits := BoxRules.plan(order, inside, with_pot, seen, int(order.day)) != null
	var tip := BoxRules.next_tip(order, inside, with_pot if fits else told, seen, int(order.day), type)
	return _told(tip) if not tip.has("i") or str(tip.t) == type else {}


func _told(tip: Dictionary) -> Dictionary:
	if not tip.has("i"):
		return tip
	var box: Dictionary = week.box
	if not box.tips.has(tip.t):
		box.tips[tip.t] = []
	box.tips[tip.t].append(tip.i)
	box.paid = int(box.paid) + (0 if _first_tip() else 1)
	_count("box_tip")
	_changed()
	return tip


## A primeira dica da primeira caixa é de graça: é com ela que a pessoa aprende.
func _first_tip() -> bool:
	return progress.stat("box_tip") == 0 and progress.stat("box_closed") == 0


## Com este prato dentro, a caixa ainda fecha com três pratos novos?
func box_keeps(item_id: String) -> bool:
	for dish: Dictionary in box_shelf():
		if str(dish.item) != item_id or not (dish.barred as Dictionary).is_empty():
			continue
		var inside := _box_inside()
		inside[str(dish.type)] = dish.it
		return BoxRules.plan(_box_order(), inside, {}, week.box.get("seen", {}), int(week.box.order.day)) != null
	return false


var _box_memo: Dictionary = {}


## Os lugares da caixa contando o que já está feito: dentro dela, na geladeira ("bag") ou no fogão ("stove").
## Só vale prato novo para o Feirante que ainda deixa fechar os outros. {tipo: {item, it, where}}. Para a cozinha.
func box_made() -> Dictionary:
	if not box_open():
		return {}
	var order := _box_order()
	var day := int(order.day)
	var key := hash([week.box, inventory.counts, station("stove").queue, day])
	if _box_memo.get("key", 0) == key:
		return _box_memo.made
	var inside := _box_inside()
	var made := {}
	for type: String in inside:
		made[type] = {"item": str(week.box.inside[type]), "it": inside[type], "where": "box"}
	var seen: Dictionary = week.box.get("seen", {})
	var ready: Array[Dictionary] = []
	for dish: Dictionary in box_shelf():
		if not dish.old and (dish.barred as Dictionary).is_empty():
			ready.append({"item": str(dish.item), "type": str(dish.type), "it": dish.it, "where": "bag"})
	for entry: Dictionary in station("stove").queue:
		var item := Database.entry_output(entry)
		var dish := dish_of_item(item)
		if not dish.is_empty() and not dish.ingredients.is_empty() and not seen.has(BoxRules.key(str(dish.type), dish.ingredients)):
			ready.append({"item": item, "type": str(dish.type), "it": dish.ingredients, "where": "stove"})
	for dish: Dictionary in ready:
		if inside.has(dish.type) or not BoxRules.barred(order, inside, dish.type, dish.it).is_empty():
			continue
		inside[dish.type] = dish.it
		if BoxRules.plan(order, inside, {}, seen, day) == null:
			inside.erase(dish.type)
			continue
		made[dish.type] = {"item": dish.item, "it": dish.it, "where": dish.where}
	_box_memo = {"key": key, "made": made, "fits": {}}
	return made


## O que a caixa ainda aceita num prato deste tipo, descontando os outros lugares (com o que já está feito).
func box_left(type: String) -> Dictionary:
	if not box_open():
		return {}
	var left: Dictionary = _box_order().limits
	var made := box_made()
	for other: String in made:
		if other != type:
			left = BoxRules.minus(left, made[other].it)
	return left


## O que o Feirante diria de um prato, antes de cozinhar: {fits, why, who, old}. `why`: "type" (não pediu), "much" (já usou o
## `who`), "never" (a caixa não leva `who`), "swap" (troca um feito), "jam" (o tipo `who` fica sem jeito), "again" (outro
## vai repetir) ou "" (certinho).
func box_fit(type: String, ingredients: Array) -> Dictionary:
	if not box_open() or type not in (_box_order().types as Array):
		return {"fits": false, "why": "type", "who": type, "old": false}
	var made := box_made()
	var memo := "%s|%s" % [type, ingredients]
	if _box_memo.fits.has(memo):
		return _box_memo.fits[memo]
	var order := _box_order()
	var day := int(order.day)
	var seen: Dictionary = week.box.get("seen", {})
	var old: bool = seen.has(BoxRules.key(type, ingredients))
	var result := {"fits": true, "why": "", "who": "", "old": old}
	var left := box_left(type)
	var used := BoxRules.counts(ingredients)
	for id: String in used:
		if int(used[id]) > int(left.get(id, 0)):
			result.merge({"fits": false, "why": "much" if (order.limits as Dictionary).has(id) else "never", "who": id}, true)
			break
	if result.fits:
		var inside := {}
		for other: String in made:
			inside[other] = made[other].it
		inside[type] = ingredients
		var jam := BoxRules.stuck(order, inside, day)
		if jam != "":
			result.merge({"why": "jam", "who": jam}, true)
		elif not old and BoxRules.plan(order, inside, {}, seen, day) == null:
			result.why = "again"
		elif made.has(type):
			result.why = "swap"
	_box_memo.fits[memo] = result
	return result


func box_tip_price() -> int:
	if _first_tip():
		return 0
	var worth := BoxRules.worth(int(week.box.get("paid", 0)), 0)
	return int(Database.merchant_box.tip_cost) if worth > 1 else 0


func box_send_error(few: bool = false) -> String:
	if not box_open():
		return "A caixa ainda não chegou"
	var inside := _box_inside()
	if inside.size() == 3 or (few and inside.size() == 2):
		return ""
	return "Faltam pratos na caixa"


## Fecha e manda. {error} ou o que a tela conta: {stars, coins, tips, old: [tipos], short, dishes, who, before, after, up, rewards, gift}.
func box_send(few: bool = false) -> Dictionary:
	var reason := box_send_error(few)
	if reason != "":
		return {"error": reason}
	var view := box_view()
	var box: Dictionary = week.box
	var old: Array[String] = []
	var total := 0
	for type: String in view.inside:
		var dish: Dictionary = view.inside[type]
		if dish.old:
			old.append(type)
		total += sale_price(str(dish.item))
	var short: int = 3 - view.inside.size()
	var stars := BoxRules.worth(int(view.paid), old.size(), short)
	var pay := BoxRules.coins(total, stars)
	for type: String in view.inside:
		inventory.remove(str(view.inside[type].item), 1)
		if not box.has("seen"):
			box["seen"] = {}
		box.seen[BoxRules.key(type, view.inside[type].it)] = int(view.n)
	coins += pay
	box["stars"] = box_stars() + stars
	box["n"] = int(view.n) + 1
	box["order"] = {}
	box["inside"] = {}
	box["tips"] = {}
	box["paid"] = 0
	var after := BoxRules.progress(box_stars())
	var rewards := {}
	for level in range(int(view.level) + 1, int(after.level) + 1):
		rewards = _box_rewards(level)
		_grant_automatic("box:%d" % level, rewards)
	if stars == int(Database.merchant_box.value):
		box["gift"] = _box_gift(int(view.n))
		_count("box_full")
	_count("box_closed")
	note_play("end", "caixa", {"nivel": int(view.level), "estrelas": stars, "moedas": pay, "dicas": int(view.paid),
			"faltou": int(short), "subiu": int(int(after.level) > int(view.level))})
	# A caixa também é uma entrega: o que já contava as entregas dele continua contando.
	for counter: String in ["cart_delivery", "trade", "orders"]:
		_count(counter)
	_recipe_source("cart")
	_album_event("customer_delivery")
	_sync_path_stats()
	_changed()
	return {"stars": stars, "coins": pay, "tips": int(view.paid), "old": old, "short": short, "dishes": view.inside, "who": view.who,
		"client": view.client, "level": view.level, "before": {"have": view.have, "need": view.need}, "after": after,
		"up": int(after.level) > int(view.level), "rewards": rewards, "gift": box.get("gift", {})}


## Prêmio de um nível. O mordedor vem uma vez só: quem já tem (ou já deu ao Tiro) ganha moedas no lugar.
func _box_rewards(level: int) -> Dictionary:
	var rewards: Dictionary = BoxRules.level_def(level).get("rewards", {}).duplicate(true)
	if rewards.get("items", {}).has("chew_ring") and (inventory.count("chew_ring") > 0 or goal_value({"type": "week_delivered", "key": "chew_ring"}) > 0):
		rewards.items.erase("chew_ring")
		rewards["coins"] = int(rewards.get("coins", 0)) + 30
	return rewards


## Prêmio do próximo nível, para mostrar na barra ({} no último).
func box_next_rewards() -> Dictionary:
	return _box_rewards(box_level() + 1) if box_level() < BoxRules.max_level() else {}


## O presente surpresa da caixa de 6 estrelas: moedas ou três de um ingrediente que ela já usa.
func _box_gift(number: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("box_gift:%d:%d" % [number, growth.taste_seed])
	var gifts: Array = Database.merchant_box.gifts
	var gift: Dictionary = Loot.pick_weighted(gifts, rng.randi())
	if gift.has("coins"):
		return {"id": number, "coins": int(gift.coins)}
	var options: Array[String] = []
	for id: String in box_pantry().have:
		var item := str(DishRules.ingredient(id).items[0])
		if Database.crops.has(item):
			options.append(item)
	if options.is_empty():
		return {"id": number, "coins": int(gifts[0].coins)}
	return {"id": number, "items": {options[rng.randi_range(0, options.size() - 1)]: int(gift.ingredient)}}


## Abre o presente que ficou esperando. Devolve o que veio ({} = não há presente).
func box_open_gift() -> Dictionary:
	var gift: Dictionary = week.box.get("gift", {})
	if gift.is_empty():
		return {}
	week.box.erase("gift")
	var rewards := gift.duplicate(true)
	rewards.erase("id")
	_grant_automatic("box_gift:%d" % int(gift.id), rewards)
	_count("box_gift")
	_changed()
	return rewards


## Atalho DEV: soma estrelas (ou caixas) até o contador valer `target`.
func _dev_box(counter: String, target: int) -> void:
	if counter == "box_level":
		week.box["stars"] = maxi(box_stars(), BoxRules.stars_at(target))
		if target >= 4 and not economy.granted.has("box:4"):
			_grant_automatic("box:4", _box_rewards(4))
		week.box["order"] = {}
	else:
		progress.stats[counter] = maxi(progress.stat(counter), target)
	_sync_path_stats()


## O pedido de madeira do dia (no máximo um). Os pratos vão na caixa de encomenda.
func cart_order_ids() -> Array[String]:
	var ids: Array[String] = []
	if shop_error("week_cart") != "":
		return ids
	for id: String in Database.progression.cart_catalog:
		if requirement_error(Database.progression.cart_catalog[id].get("requirements", {})) == "":
			ids.append(id)
	if ids.is_empty():
		return ids
	# Enquanto o passo do caixote espera, o caixote é o pedido de todo dia (senão o sorteio poderia nunca trazê-lo).
	if "cart_wood_crate" in ids and not progress.claimed_quests.has("cart_crate"):
		return ["cart_wood_crate"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cart:%d:%d" % [cart_day(), growth.taste_seed])
	return [ids[rng.randi_range(0, ids.size() - 1)]]


## Pedido de itens (madeira) da carroça: `kind: wood` e `items` no lugar de `dishes`.
func cart_is_wood(id: String) -> bool:
	return str(Database.progression.cart_catalog.get(id, {}).get("kind", "")) == "wood"


func cart_order_delivered(id: String) -> bool:
	return int(week.cart_deliveries.get(id, -1)) == cart_day()


## Estrelas (1–3) com que o item atende a linha `{type?, with?, count}` de um pedido da carroça; 0 = não atende.
## Vale prato do motor e receita fixa do mesmo tipo (mesma leitura do Para crescer: `dish_of_item` + `_dish_in_group`);
## Gororoba e ração não são prato. Receita fixa conta 1 estrela.
func cart_line_stars(line: Dictionary, item_id: String) -> int:
	var dish := dish_of_item(item_id)
	if dish.is_empty():
		return 0
	var type_id := str(line.get("type", ""))
	if type_id != "" and str(dish.type) != type_id:
		return 0
	var key := str(line.get("with", ""))
	if key != "":
		var group := {"ingredient": key} if not DishRules.ingredient(key).is_empty() else {"category": key}
		if not _dish_in_group(dish.ingredients, group):
			return 0
	if item_id.begins_with(DishRules.PREFIX):
		return int(DishRules.parse(item_id).get("stars", 1))
	return 1


## Quanto o pedido paga com `stars` (uma por prato entregue): moedas × média dos bônus de estrela.
func cart_payout(def: Dictionary, stars: Array) -> int:
	var base := int(def.get("coins", 0))
	if stars.is_empty():
		return base
	var bonus: Dictionary = Database.progression.get("cart_star_bonus", {})
	var sum := 0.0
	for count: Variant in stars:
		sum += float(bonus.get(str(clampi(int(count), 1, 3)), 1.0))
	return roundi(float(base) * sum / float(stars.size()))


## Quais pratos do estoque pagam o pedido: cada linha pega os de MAIS estrelas que servem, sem usar o mesmo prato
## duas vezes (a linha mais restrita escolhe primeiro). Consulta pura.
## {complete, picks: {item: qtd}, stars: [estrelas por prato], have: [por linha], payout}.
func _cart_plan(def: Dictionary) -> Dictionary:
	if def.has("items"):
		# Pedido de itens: sem estrelas, o pagamento é o fixo do modelo.
		var item_have: Array[int] = []
		var item_picks := {}
		var item_complete := true
		for item_id: String in def.items:
			var want := int(def.items[item_id])
			var got := mini(want, inventory.count(item_id))
			item_have.append(got)
			item_picks[item_id] = got
			if got < want:
				item_complete = false
		return {"complete": item_complete, "picks": item_picks, "stars": [], "have": item_have, "payout": int(def.get("coins", 0))}
	var lines: Array = def.get("dishes", [])
	var left := {}
	for item_id: String in inventory.counts:
		if inventory.count(item_id) > 0 and not dish_of_item(item_id).is_empty():
			left[item_id] = inventory.count(item_id)
	var candidates: Array = []
	for line: Dictionary in lines:
		var options: Array[Dictionary] = []
		for item_id: String in left:
			var stars := cart_line_stars(line, item_id)
			if stars > 0:
				options.append({"item": item_id, "stars": stars})
		options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.stars) > int(b.stars) or (int(a.stars) == int(b.stars) and str(a.item) < str(b.item)))
		candidates.append(options)
	var order: Array[int] = []
	for i in lines.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return candidates[a].size() < candidates[b].size())
	var picks := {}
	var stars_list: Array[int] = []
	var have: Array[int] = []
	have.resize(lines.size())
	for i in order:
		var need := int(lines[i].get("count", 1))
		var got := 0
		for option: Dictionary in candidates[i]:
			var take := mini(need - got, int(left.get(str(option.item), 0)))
			for n in take:
				stars_list.append(int(option.stars))
			if take > 0:
				left[str(option.item)] = int(left[str(option.item)]) - take
				picks[str(option.item)] = int(picks.get(str(option.item), 0)) + take
				got += take
			if got >= need:
				break
		have[i] = got
	var complete := true
	for i in lines.size():
		if have[i] < int(lines[i].get("count", 1)):
			complete = false
	return {"complete": complete, "picks": picks, "stars": stars_list, "have": have, "payout": cart_payout(def, stars_list)}


const _CART_NUMBERS := {
	"m": ["um", "dois", "três", "quatro"],
	"f": ["uma", "duas", "três", "quatro"],
}


## "uma sopinha com ovo", "2 pratos com ovo": o que a linha pede, em palavras.
func cart_line_label(line: Dictionary, count: int = -1) -> String:
	var amount := int(line.get("count", 1)) if count < 0 else count
	var type_id := str(line.get("type", ""))
	var noun := "prato"
	var feminine := false
	if type_id != "":
		noun = str(DishRules.type_def(type_id).get("name", type_id)).to_lower()
		feminine = noun.ends_with("a")
	var text := noun if amount == 1 else noun + "s"
	var number := str(_CART_NUMBERS["f" if feminine else "m"][amount - 1]) if amount >= 1 and amount <= 4 else str(amount)
	var key := str(line.get("with", ""))
	if key != "":
		var name := str(DishRules.ingredient(key).get("name", Database.dishes.get("categories", {}).get(key, key))).to_lower()
		text += " com " + name
	return "%s %s" % [number, text]


## Tudo que a interface precisa de um pedido da carroça (consulta pura):
## {name, special, coins_base, coins_now, stars, ready, lines: [{type, with, count, have, icon, with_icon, label}]}.
func cart_order_view(id: String) -> Dictionary:
	var def: Dictionary = Database.progression.cart_catalog.get(id, {})
	if def.is_empty():
		return {}
	var plan := _cart_plan(def)
	var lines: Array[Dictionary] = []
	if def.has("items"):
		var index := 0
		for item_id: String in def.items:
			lines.append({"type": "", "with": "", "count": int(def.items[item_id]), "have": int(plan.have[index]), "icon": item_id, "with_icon": "",
				"with_name": "", "label": Database.item_name(item_id).to_lower(), "item": item_id})
			index += 1
		return {"mult": 1.0, "name": str(def.name), "special": bool(def.get("special", false)), "wood": true, "coins_base": int(def.coins),
			"coins_now": int(plan.payout), "stars": 0.0, "ready": bool(plan.complete), "lines": lines}
	var source: Array = def.get("dishes", [])
	for i in source.size():
		var line: Dictionary = source[i]
		var type_id := str(line.get("type", ""))
		var key := str(line.get("with", ""))
		var with_icon := ""
		if key != "":
			with_icon = DishRules.main_item(key) if not DishRules.ingredient(key).is_empty() else "apple"
		lines.append({
			"type": type_id, "with": key, "count": int(line.get("count", 1)), "have": int(plan.have[i]),
			"icon": str(DishRules.type_def(type_id).get("icon_item", "")) if type_id != "" else with_icon,
			"with_icon": with_icon,
			"with_name": str(DishRules.ingredient(key).get("name", Database.dishes.get("categories", {}).get(key, key))) if key != "" else "",
			"label": cart_line_label(line),
		})
	var total := 0.0
	var mult := 0.0
	var star_bonus: Dictionary = Database.progression.get("cart_star_bonus", {})
	for count: Variant in plan.stars:
		total += float(count)
		mult += float(star_bonus.get(str(clampi(int(count), 1, 3)), 1.0))
	mult = mult / float(plan.stars.size()) if not plan.stars.is_empty() else 1.0
	return {
		"mult": mult, "name": str(def.name), "special": bool(def.get("special", false)), "coins_base": int(def.coins),
		"coins_now": int(plan.payout), "stars": total / float(plan.stars.size()) if not plan.stars.is_empty() else 0.0,
		"ready": bool(plan.complete), "lines": lines,
	}


func cart_order_offer(id: String) -> Dictionary:
	var order: Dictionary = Database.progression.cart_catalog.get(id, {})
	var trick := str(order.get("trick", ""))
	if trick == "" or trick not in learned_lesson_tricks() or walking() or dog.sleeping:
		return {}
	if order_error(id) != "":
		return {}
	return {"id": trick, "order": id, "day": cart_day(), "tip": int(order.tip)}


func _order_def(id: String) -> Dictionary:
	return Database.progression.orders.get(id, Database.progression.cart_catalog.get(id, {}))


func order_error(id: String) -> String:
	var order := _order_def(id)
	if order.is_empty():
		return "Pedido desconhecido"
	var reason := requirement_error(order.get("requirements", {}))
	if reason != "":
		return reason
	if Database.progression.cart_catalog.has(id):
		if id not in cart_order_ids(): return "Esse pedido ficou para outro dia"
		if cart_order_delivered(id): return "Já entregue"
		var plan := _cart_plan(order)
		if not bool(plan.complete) and order.has("items"):
			var index := 0
			for item_id: String in order.items:
				var short := int(order.items[item_id]) - int(plan.have[index])
				if short > 0:
					return "Falta %d %s" % [short, Database.item_name(item_id).to_lower()]
				index += 1
		if not bool(plan.complete):
			var lines: Array = order.dishes
			for i in lines.size():
				var missing := int(lines[i].get("count", 1)) - int(plan.have[i])
				if missing > 0:
					return "Falta %s" % cart_line_label(lines[i], missing)
		return ""
	var wait := progress.cooldown_left("order:" + id, now())
	if wait > 0:
		return "Novo pedido em " + TimeText.short(wait)
	if not inventory.has_all(order.inputs):
		return _missing_text(order.inputs, "Faltam produtos")
	return storage_error(order.get("rewards", {}).get("items", {}), order.inputs)


## Entrega um pedido. Na carroça paga as moedas do modelo × média das estrelas dos pratos entregues (+ gorjeta do truque).
func fulfill_order(id: String, offer: Dictionary = {}, expected_day: int = -1) -> String:
	if expected_day >= 0 and expected_day != cart_day():
		return "As encomendas de hoje mudaram"
	var reason := order_error(id)
	if reason != "":
		return reason
	var order := _order_def(id)
	if Database.progression.cart_catalog.has(id):
		# Confere o gesto antes de gravar o recibo. O pagamento e a baixa saem juntos.
		var plan := _cart_plan(order)
		var tip := 0
		if not offer.is_empty() and offer == cart_order_offer(id):
			tip = int(offer.tip)
		_week_touch()
		week.cart_deliveries[id] = cart_day()
		inventory.remove_all(plan.picks)
		coins += int(plan.payout) + tip
		_count("cart_delivery")
		if order.has("items"):
			for item_id: String in order.items:
				_count("cart_item", int(order.items[item_id]))
				_count("cart_item:" + item_id, int(order.items[item_id]))
			if cart_is_wood(id):
				_count("cart_wood")
		elif bool(order.get("special", false)):
			_count("cart_special")
			if not plan.stars.is_empty() and int(plan.stars.min()) >= 3:
				_count("cart_special_3stars")  # especial entregue só com pratos de 3 estrelas
		if not order.has("items"):
			_recipe_source("cart")  # a página da receita secreta é de pratos entregues, não de madeira
		if tip > 0:
			_count("cart_tip")
		_count("trade")
		_count("orders")
		_count("order:" + id)
		_album_event("customer_delivery")
		_changed()
		return ""
	progress.cooldowns["order:" + id] = now() + float(order.get("cooldown", 0))
	inventory.remove_all(order.inputs)
	_count("trade")
	_count("orders")
	_count("order:" + id)
	if str(order.get("channel", "neighbors")) == "contracts":
		_count("contracts")
	_apply_rewards(order.rewards)
	_pay_customer_tiers(str(order.get("customer", "")))
	_album_event("customer_delivery")
	_changed()
	return ""


## Patamares de confiança do cliente ainda não pagos (id estável `customer:<npc>:<n>`, recibo se não couber).
## Histórico antigo só ganha o que nunca recebeu; avisa o mais alto alcançado agora.
func _pay_customer_tiers(customer: String) -> void:
	if customer == "":
		return
	var tiers: Array = Database.progression.get("customer_tiers", [])
	var reached := progress.customer_level(customer)
	var newest := 0
	for index in reached:
		var auto_id := "customer:%s:%d" % [customer, index + 1]
		if economy.granted.has(auto_id):
			continue
		_grant_automatic(auto_id, tiers[index].rewards)
		newest = index + 1
	if newest > 0:
		Events.notice_requested.emit("gold", "%s: %s" % [str(Database.npcs.get(customer, {}).get("name", customer)), str(tiers[newest - 1].name)], "")


# --- Rotas (passeios e mineração) --------------------------------------------------

func activity_error(id: String) -> String:
	if not progress.activity.is_empty():
		return "Termine o que está fazendo"
	var data: Dictionary = Database.progression.activities.get(id, {})
	if data.is_empty():
		return "Rota desconhecida"
	return requirement_error(data.get("requirements", {}))


func start_activity(id: String) -> String:
	var reason := activity_error(id)
	if reason != "":
		return reason
	var start := now()
	var job := WorkJobs.route(id, Database.progression.activities)
	progress.activity = {"id": id, "started_at": start, "ready_at": start + float(Database.progression.activities[id].seconds), "rewards": job.rewards, "player_xp": job.player_xp, "nature_xp": route_nature_xp(id)}
	_changed()
	return ""


## Segundos até a rota em andamento terminar (0 = pronta ou nenhuma).
func activity_remaining() -> int:
	if progress.activity.is_empty():
		return 0
	return maxi(0, int(ceil(float(progress.activity.ready_at) - now())))


func collect_activity_error() -> String:
	if progress.activity.is_empty():
		return "Nada em andamento"
	if activity_remaining() > 0:
		return "Ainda não terminou"
	var data: Dictionary = Database.progression.activities.get(str(progress.activity.id), {})
	if data.is_empty():
		return ""  # rota removida: collect_activity encerra sem prêmio
	return storage_error(progress.activity.get("rewards", data.rewards).get("items", {}))


func collect_activity() -> String:
	var error := collect_activity_error()
	if error != "":
		return error
	var id: String = progress.activity.id
	var data: Dictionary = Database.progression.activities.get(id, {})
	var job: Dictionary = progress.activity
	progress.activity = {}
	if data.is_empty():
		_changed()
		return "Rota indisponível"
	_count("activity:" + id)
	_count("explore")
	_apply_rewards(job.get("rewards", data.rewards))
	var site := Database.gathering_site(id)
	_award_nature_xp(site, int(job.get("nature_xp", Database.progression.nature_sites[site].xp_per_collection)) if site != "" else 0)
	_add_player_xp(int(job.get("player_xp", data.get("player_xp", 5))))
	_changed()
	return ""


# --- Coleta por local ---------------------------------------------------------------

## Coletas independentes da Natureza: um a três espaços em cada local.
func gathering_slots(site: String) -> int:
	if not Database.progression.nature_sites.has(site):
		return 0
	var level := progress.nature_level(site)
	return int(Database.progression.nature_sites[site].levels[maxi(0, level - 1)].slots) if level > 0 else 0


func _sync_nature_unlocks(site: String) -> void:
	progress.sync_nature_tokens(site)


## XP local que a rota dá ao local (fixado ao começar). Rota sem local (pomar) não dá nada;
## rota sem "nature_xp" usa o valor antigo do local (compatibilidade).
func route_nature_xp(route_id: String) -> int:
	var site := Database.gathering_site(route_id)
	if site == "":
		return 0
	var data: Dictionary = Database.progression.activities.get(route_id, {})
	return int(data.get("nature_xp", Database.progression.nature_sites[site].xp_per_collection))


## Rota padrão de um material: a elegível mais curta (ou, se nenhuma vale ainda, a mais curta do material).
func default_gathering_route(resource: String, site: String = "") -> String:
	var routes: Array = Database.progression.get("nature_resources", {}).get(resource, {}).get("routes", [])
	var best := ""
	var best_open := ""
	for id: String in routes:
		if site != "" and Database.gathering_site(id) != site:
			continue  # a mesma pedra vem do riacho do Bosque e da Caverna: cada local usa as rotas dele
		var seconds := int(Database.progression.activities[id].seconds)
		if best == "" or seconds < int(Database.progression.activities[best].seconds):
			best = id
		if requirement_error(Database.progression.activities[id].get("requirements", {})) == "" and (best_open == "" or seconds < int(Database.progression.activities[best_open].seconds)):
			best_open = id
	return best_open if best_open != "" else best


func _award_nature_xp(site: String, amount: int = -1) -> void:
	if site == "":
		return
	var reward := int(Database.progression.nature_sites[site].xp_per_collection) if amount < 0 else amount
	progress.nature_xp[site] = maxi(0, int(progress.nature_xp.get(site, 0))) + maxi(0, reward)
	_sync_nature_unlocks(site)


func gathering_entry(site: String, index: int) -> Dictionary:
	var jobs: Array = progress.gathering.get(site, [])
	return jobs[index] if index >= 0 and index < jobs.size() else {}


func gathering_jobs(site: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in progress.gathering.get(site, []):
		if not entry.is_empty():
			result.append(entry)
	return result


func gathering_remaining(site: String, index: int) -> int:
	var entry := gathering_entry(site, index)
	return maxi(0, ceili(float(entry.get("ready_at", 0)) - now()))


func gathering_ready_count(site: String) -> int:
	var count := 0
	for entry: Dictionary in gathering_jobs(site):
		if float(entry.ready_at) <= now():
			count += 1
	return count


func gathering_free_count(site: String) -> int:
	var count := 0
	for i in gathering_slots(site):
		if gathering_entry(site, i).is_empty():
			count += 1
	return count


## `route_id` vazio = rota padrão do material (a elegível mais curta); chamadas antigas continuam valendo.
func gathering_error(site: String, index: int, route_id: String = "", resource: String = "") -> String:
	if route_id == "":
		route_id = default_gathering_route(resource, site)
	if not Database.progression.activities.has(route_id) or not Database.progression.nature_sites.has(site) or Database.gathering_site(route_id) != site:
		return "Este material não é deste local"
	if index < 0 or index >= gathering_slots(site):
		return "Libere este espaço primeiro"
	if not gathering_entry(site, index).is_empty():
		return "Espaço ocupado"
	if resource != "" and (not resource in Database.progression.nature_sites[site].resources or not Database.progression.activities[route_id].rewards.get("items", {}).has(resource)):
		return "Este material não vem desta busca"
	var reason := requirement_error(Database.worlds.nature.get("requirements", {}))
	return reason if reason != "" else requirement_error(Database.progression.activities[route_id].get("requirements", {}))


func start_gathering(site: String, index: int, route_id: String = "", resource: String = "") -> String:
	var error := gathering_error(site, index, route_id, resource)
	if error != "":
		return error
	if route_id == "":
		route_id = default_gathering_route(resource, site)
	var data: Dictionary = Database.progression.activities[route_id]
	var jobs: Array = progress.gathering.get(site, []).duplicate(true)
	while jobs.size() <= index:
		jobs.append({})
	var start := now()
	jobs[index] = {"id": route_id, "resource": resource, "started_at": start, "ready_at": start + float(data.seconds), "rewards": data.rewards.duplicate(true), "player_xp": int(data.get("player_xp", 5)), "nature_xp": route_nature_xp(route_id)}
	progress.gathering[site] = jobs
	_count("gather_started")
	_changed()
	return ""


## Um toque no material preenche só a primeira vaga livre, sem escolher o espaço.
func next_gathering_error(site: String, route_id: String = "", resource: String = "") -> String:
	if not Database.progression.nature_sites.has(site):
		return "Local de busca inválido"
	if progress.nature_level(site) == 0:
		return "Desbloqueie %s primeiro" % Database.progression.nature_sites[site].name
	for index in gathering_slots(site):
		if gathering_entry(site, index).is_empty():
			return gathering_error(site, index, route_id, resource)
	return "Todos os espaços estão ocupados"


func start_next_gathering(site: String, route_id: String = "", resource: String = "") -> String:
	var error := next_gathering_error(site, route_id, resource)
	if error != "":
		return error
	for index in gathering_slots(site):
		if gathering_entry(site, index).is_empty():
			return start_gathering(site, index, route_id, resource)
	return "Todos os espaços estão ocupados"


func start_gathering_all(site: String, route_id: String = "", resource: String = "") -> String:
	var started := false
	var reason := "Todos os espaços estão ocupados"
	for index in gathering_slots(site):
		if gathering_entry(site, index).is_empty():
			reason = start_gathering(site, index, route_id, resource)
			if reason != "":
				return reason
			started = true
	return "" if started else reason


func collect_gathering_error(site: String, index: int) -> String:
	if gathering_entry(site, index).is_empty():
		return "Nada pronto ainda"
	if gathering_remaining(site, index) > 0:
		return "Ainda não terminou"
	var entry := gathering_entry(site, index)
	var data: Dictionary = Database.progression.activities.get(entry.get("id", ""), {})
	var items: Dictionary = entry.get("rewards", data.get("rewards", {})).get("items", {})
	# Só bloqueia se NADA couber: o que sobrar espera na vaga.
	if not fitting_items(items).moved.is_empty():
		return ""
	return storage_error(items)


## Recolhe o que cabe. Sobrou? A vaga continua ocupada e pronta com o resto (`rewards.items`, `partial`); moedas, XP e
## contadores saem UMA vez, na primeira retirada.
func collect_gathering(site: String, index: int) -> String:
	var error := collect_gathering_error(site, index)
	if error != "":
		return error
	var entry := gathering_entry(site, index).duplicate(true)
	var data: Dictionary = Database.progression.activities[entry.id]
	var rewards: Dictionary = entry.get("rewards", data.rewards)
	var first := not bool(entry.get("partial", false))
	var plan := fitting_items(rewards.get("items", {}))
	if plan.left.is_empty():
		progress.gathering[site][index] = {}
	else:
		var rest := entry.duplicate(true)
		rest["rewards"] = {"items": (plan.left as Dictionary).duplicate()}
		rest["partial"] = true
		progress.gathering[site][index] = rest
	if first:
		_count("activity:" + str(entry.id))
		_count("explore")
	for id: String in plan.moved:
		last_gain[id] = int(last_gain.get(id, 0)) + int(plan.moved[id])
	var paid: Dictionary = rewards.duplicate(true)
	paid["items"] = plan.moved
	if first:
		last_coins += int(rewards.get("coins", 0))
	else:
		paid = {"items": plan.moved}
	_apply_rewards(paid)
	if first:
		_award_nature_xp(site, int(entry.get("nature_xp", Database.progression.nature_sites[site].xp_per_collection)))
		_add_player_xp(int(entry.get("player_xp", data.get("player_xp", 5))))
	if not plan.left.is_empty():
		_notify_partial(_partial_text(plan.moved, plan.left, str(plan.blocked)))
	_changed()
	return ""


## Recolhe todas as coletas prontas do local; o que veio fica em last_gain/last_coins
## (para a animação de recolher).
func collect_gathering_all(site: String) -> String:
	last_gain = {}
	last_coins = 0
	var done := false
	var blocked := ""
	for index in gathering_slots(site):
		var error := collect_gathering_error(site, index)
		if error == "":
			collect_gathering(site, index)
			done = true
		elif error.ends_with("sem espaço"):
			blocked = error
	return "" if done else (blocked if blocked != "" else "Nada pronto ainda")

# --- Prêmios esperando o toque ----------------------------------------------------
# O passo completa na hora; o prêmio fica em `prizes` até o toque. O recibo continua sendo `economy.granted`,
# então cada id só é pago uma vez (`_grant_automatic`).

## Já pago (recibo) ou já na lista.
func prize_done(id: String) -> bool:
	return economy.granted.has(id) or prizes.has(id)


func prize_waiting(id: String) -> bool:
	return prizes.has(id)


## Cópias na ordem em que ficaram prontos, sem as caixinhas de capítulo.
func prizes_waiting() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in prizes.list:
		if str(entry.kind) != "chapter":
			result.append(entry.duplicate(true))
	return result


func prizes_total(ids: Array = []) -> Dictionary:
	var entries: Array = []
	for entry: Dictionary in prizes_waiting():
		if ids.is_empty() or str(entry.id) in ids:
			entries.append(entry)
	return PrizeQueue.total(entries)


## Entrega o que espera ([] = tudo menos as caixinhas). O que não cabe vira "Presentes para guardar": nunca dá erro.
## Devolve a soma + "entries" (cada uma com `stored` e `pending`), ou {} se não havia nada.
func take_prizes(ids: Array = []) -> Dictionary:
	var taken: Array = []
	for id: String in prizes.ids():
		if not ids.is_empty() and not id in ids:
			continue
		var entry := prizes.remove(id)
		var paid := _grant_automatic(id, entry.rewards)
		entry["stored"] = paid.items
		entry["pending"] = paid.pending
		taken.append(entry)
	if taken.is_empty():
		return {}
	var result := PrizeQueue.total(taken)
	result["entries"] = taken
	Events.prizes_taken.emit(result)
	_changed()
	return result


## A caixinha da vez: espera enquanto houver ossinho do capítulo dela para pegar.
func chapter_box() -> Dictionary:
	for entry: Dictionary in prizes.list:
		if str(entry.kind) != "chapter":
			continue
		for other: Dictionary in prizes.list:
			if bool(other.bone) and int(other.chapter) == int(entry.chapter):
				return {}
		return entry.duplicate(true)
	return {}


func open_chapter_box() -> Dictionary:
	var box := chapter_box()
	if box.is_empty():
		return {}
	var chapter := int(box.chapter)
	prizes.remove(str(box.id))
	var paid := _grant_automatic(str(box.id), box.rewards)
	if chapter < Database.progression.chapters.size() and not news.has(str(box.id)):
		news.append(str(box.id))
	var result := {"chapter": chapter, "coins": int(box.rewards.get("coins", 0)), "items": paid.items,
		"pending": paid.pending, "opens": _chapter_opens(chapter)}
	Events.chapter_box_opened.emit(result)
	_changed()
	return result


## A trilha: capítulo mostrado (o da caixinha, senão o do primeiro ossinho esperando, senão o atual), ossinhos já
## pegos (`have`) de `need` e se a caixinha já pode ser aberta (`box`).
func story_road() -> Dictionary:
	var chapter := 0
	for entry: Dictionary in prizes.list:
		if str(entry.kind) == "chapter":
			chapter = int(entry.chapter)
			break
	if chapter == 0:
		for entry: Dictionary in prizes.list:
			if bool(entry.bone):
				chapter = int(entry.chapter)
				break
	if chapter == 0:
		chapter = progress.chapter_index()
	var steps := progress.main_quests(chapter)
	var have := 0
	for id: String in steps:
		have += int(progress.claimed_quests.has(id))
	for entry: Dictionary in prizes.list:
		if bool(entry.bone) and int(entry.chapter) == chapter:
			have -= 1
	var box := chapter_box()
	return {"chapter": chapter, "have": maxi(have, 0), "need": steps.size(),
		"box": not box.is_empty() and int(box.chapter) == chapter}


## A novidade da vez: {"key", "text", "icon", "go"} ou {}. `icon` e `go` só vêm quando o JSON diz (aqui não se
## conhecem telas: quem completa desenho e destino é o quadro de pedidos).
func news_now() -> Dictionary:
	for key: String in news:
		if key.begins_with("chapter:"):
			var opens := _chapter_opens(int(key.trim_prefix("chapter:")))
			return {"key": key, "text": opens.text, "icon": opens.icon, "go": opens.go}
		if key.begins_with("step:"):
			# Novidade de um passo da história (`opens` na missão): o Ir é o do próprio passo.
			var step: Dictionary = Database.quests.get(key.trim_prefix("step:"), {}).get("opens", {})
			if step.is_empty():
				continue
			return {"key": key, "text": str(step.text), "icon": str(step.icon), "go": {}}
		var text := str(Database.progression.get("news", {}).get("text", {}).get(key, ""))
		if text != "":
			return {"key": key, "text": text, "icon": "", "go": {}}
	return {}


func dismiss_news(key: String) -> void:
	if not news.has(key):
		return
	news.erase(key)
	_changed()


## O que a caixinha do capítulo terminado revela (sem `opens`: o nome do capítulo seguinte).
func _chapter_opens(chapter: int) -> Dictionary:
	var chapters: Array = Database.progression.chapters
	var opens: Dictionary = chapters[chapter - 1].get("opens", {}) if chapter >= 1 and chapter <= chapters.size() else {}
	var text := str(opens.get("text", ""))
	if text == "" and chapter >= 0 and chapter < chapters.size():
		text = str(chapters[chapter].name) + "!"
	return {"text": text, "icon": str(opens.get("icon", "res://assets/sprites/ui/missions/open_vila.png")),
		"go": (opens.get("go", {}) as Dictionary).duplicate(true)}


## Põe um prêmio na fila. Sem nada para dar, sem ossinho e sem ser caixinha, só grava o recibo.
func _queue_prize(entry: Dictionary) -> void:
	var id := str(entry.id)
	if prize_done(id):
		return
	var full := {"id": id, "kind": "quest", "npc": "tiro", "title": "", "quest": "", "bone": false, "main": "", "chapter": 0, "rewards": {}}
	full.merge(entry, true)
	full["rewards"] = (full.rewards as Dictionary).duplicate(true)
	var gives := false
	for key: String in ["coins", "items", "collections", "skill_xp", "rods", "pieces", "unlocks", "upgrades", "needs"]:
		var value: Variant = full.rewards.get(key)
		if value is Dictionary or value is Array:
			gives = gives or not value.is_empty()
		else:
			gives = gives or (value != null and int(value) != 0)
	if not gives and not bool(full.bone) and str(full.kind) != "chapter":
		_grant_automatic(id, {})
		return
	prizes.add(full)
	Events.prize_ready.emit(full.duplicate(true))


## Soma de várias recompensas, só com o que existe (para juntar as coisas do dia num prêmio).
func _sum_rewards(list: Array) -> Dictionary:
	var entries: Array = []
	for rewards: Dictionary in list:
		entries.append({"rewards": rewards})
	var result := PrizeQueue.total(entries)
	result.erase("bones")
	for key: String in result.keys():
		if (key == "coins" and int(result[key]) == 0) or (key != "coins" and result[key].is_empty()):
			result.erase(key)
	return result


# --- Hoje, semanais e ingrediente do dia -------------------------------------------
# As coisas do dia valem um prêmio só (a soma). `week.routine["today"] = {key, earned: {linha: prêmio}, paid}`.

## {} antes da aula da comida e do Ato 2; senão {"key", "rows", "rewards" (soma), "done", "paid"}.
func today_request() -> Dictionary:
	if not food_lesson_done() or not ato2_done():
		return {}
	var source := _today_source()
	if source.is_empty():
		return {}
	var stored: Dictionary = week.routine.get("today", {})
	if str(stored.get("key", "")) != str(source.key):
		stored = {}
	var earned: Dictionary = stored.get("earned", {})
	var rewards: Array = []
	var done := 0
	for row: Dictionary in source.rows:
		rewards.append(earned.get(row.id, row.rewards))
		done += int(row.done)
	return {"key": source.key, "rows": source.rows, "rewards": _sum_rewards(rewards), "done": done,
		"paid": bool(stored.get("paid", false))}


## Linhas do dia e a chave dele: as da semana do filhote ("w:<dia civil>") ou as diárias ("d:<período>").
func _today_source() -> Dictionary:
	var rows: Array[Dictionary] = []
	var week_rows := week_daily_rows()
	if not week_rows.is_empty():
		for row: Dictionary in week_rows:
			rows.append({"id": row.id, "label": row.label, "target": int(row.target), "value": int(row.value),
				"done": row.done, "rewards": row.get("rewards", {}), "go": row.get("go", {})})
		return {"key": "w:%d" % (week.started_day + _routine_day_number() - 1), "rows": rows}
	if not food_lesson_done() or not ato2_done() or not routines_unlocked("daily"):
		return {}
	for id: String in routine_ids("daily"):
		if id == "recipe_ingredient":
			continue
		var data := routine_data("daily", id)
		var target := routine_target("daily", id)
		var value := mini(target, routine_value("daily", id))
		rows.append({"id": id, "label": str(data.get("name", id)), "target": target, "value": value, "done": value >= target,
			"rewards": data.get("rewards", {}), "go": data.get("go", {}), "player_xp": int(data.get("player_xp", 10))})
	if rows.is_empty():
		return {}
	return {"key": "d:%s" % progress.routines.daily.period, "rows": rows}


func _sync_today() -> void:
	var source := _today_source()
	var key := str(source.get("key", ""))
	var stored: Dictionary = week.routine.get("today", {})
	if not stored.is_empty() and str(stored.key) != key and (key != "" or _today_stale(str(stored.key))):
		# Virou o dia: o que foi feito e não saiu ainda vai para a fila.
		week.routine.erase("today")
		if not bool(stored.paid) and not stored.earned.is_empty():
			_queue_prize({"id": "today:" + str(stored.key), "kind": "today", "title": "Prêmio de ontem!",
				"rewards": _sum_rewards(stored.earned.values())})
		stored = {}
	if key == "":
		return
	if stored.is_empty():
		stored = {"key": key, "earned": {}, "paid": false}
		week.routine["today"] = stored
	var complete := true
	for row: Dictionary in source.rows:
		if stored.earned.has(row.id):
			continue
		if not row.done:
			complete = false
			continue
		# Feita antes do fim do Ato 2, ou já paga pelo recibo antigo (atualização no meio do dia): não paga.
		var rewards: Dictionary = row.rewards if ato2_done() else {}
		if key.begins_with("w:"):
			if economy.granted.has("week_daily:%s:%s" % [key.substr(2), row.id]):
				rewards = {}
		else:
			if progress.routines.daily.claimed.has(row.id):
				rewards = {}
			progress.routines.daily.claimed[row.id] = true
		stored.earned[row.id] = rewards.duplicate(true)
		_count("routines")
		_add_player_xp(int(row.get("player_xp", 0)))
	if complete and not bool(stored.paid):
		stored["paid"] = true
		_queue_prize({"id": "today:" + key, "kind": "today", "rewards": _sum_rewards(stored.earned.values())})


func _today_stale(key: String) -> bool:
	if key.begins_with("w:"):
		return int(key.substr(2)) != week.started_day + _routine_day_number() - 1
	return key.substr(2) != routine_period("daily", week_now())


func _sync_weeklies() -> void:
	if not routines_unlocked("weekly"):
		return
	for id: String in routine_ids("weekly"):
		if routine_claimed("weekly", id) or routine_value("weekly", id) < routine_target("weekly", id):
			continue
		var data := routine_data("weekly", id)
		var entry: Dictionary = progress.routines.weekly
		entry.claimed[id] = true
		_count("routines")
		_add_player_xp(int(data.get("player_xp", 30)))
		_queue_prize({"id": "weekly:%s:%s" % [entry.period, id], "kind": "weekly", "npc": str(data.get("npc", "tiro")),
			"rewards": data.get("rewards", {})})


func _sync_recipe_prize() -> void:
	var section: Dictionary = week.recipe_book.get("daily", {})
	if int(section.get("day", 0)) == int(section.get("claimed_day", 0)):
		return
	var daily := recipe_ingredient_day()
	if daily.is_empty() or int(section.get("day", 0)) != int(daily.day):
		return
	_recipe_book_section("daily")["claimed_day"] = int(daily.day)
	_count("routines")
	_add_player_xp(10)
	_queue_prize({"id": "recipe:%d" % int(daily.day), "kind": "recipe", "npc": "bloblo", "rewards": {"coins": int(daily.coins)}})


# --- Novidades em frases curtas ----------------------------------------------------

## Só olha quando algo que abre coisas mudou. O que não tem frase em `news.text` é marcado como visto em silêncio.
## O passo da história que traz `opens` também é anunciado, uma vez, quando chega a vez dele.
func _sync_news() -> void:
	var muted := _news_muted
	_news_muted = false
	if not ato2_done():
		return
	var signature := "%d|%d|%s|%d|%d" % [progress.claimed_quests.size(), progress.owned.size(), growth.phase, courage_level(), progress.stat("walk")]
	if signature == _news_signature:
		return
	_news_signature = signature
	var texts: Dictionary = Database.progression.get("news", {}).get("text", {})
	for key: String in new_unlocks():
		progress.seen[key] = true
		if not muted and texts.has(key) and not news.has(key):
			news.append(key)
	for key: String in news.filter(func(waiting: String) -> bool: return waiting.begins_with("step:")):
		if progress.claimed_quests.has(key.trim_prefix("step:")):
			news.erase(key)  # o passo já passou: não há mais o que anunciar
	for key: String in news.filter(func(waiting: String) -> bool: return waiting.begins_with("chapter:")):
		# A caixinha do capítulo N mostra o que abre no N + 1: com um passo dele já feito, a pessoa já foi lá.
		var opened := int(key.trim_prefix("chapter:")) + 1
		if progress.claimed_quests.keys().any(func(id: String) -> bool: return _story_chapter(id) == opened):
			news.erase(key)
	var step := progress.current_main_quest()
	if Database.quests.get(step, {}).has("opens") and not progress.seen.has("step:" + step):
		progress.seen["step:" + step] = true
		if not muted:
			news.append("step:" + step)


func _story_chapter(id: String) -> int:
	var quest: Dictionary = Database.quests.get(id, {})
	return int(quest.get("chapter", 0)) if str(quest.get("kind", "")) == "main" else 0


# --- Missões ----------------------------------------------------------------------

func quest_unlocked(id: String) -> bool:
	return progress.quest_unlocked(id)


## Valor atual de um objetivo de missão (tipos: owned, skill, deliver, stat).
func goal_value(goal: Dictionary) -> int:
	match str(goal.type):
		"week_plots":
			return unlocked_plots
		"week_delivered":
			# O item pode ter sido dado em qualquer fase (a coleira, no Dentinhos, é dada para o Aventureiro).
			var given := 0
			for phase_id: String in growth.delivered:
				given = maxi(given, int((growth.delivered[phase_id] as Dictionary).get(goal.key, 0)))
			return given
		"week_dish":
			return int(week_dish_made(str(goal.key)))
		"owned":
			return 1 if has_upgrade(goal.key) else 0
		"skill":
			return progress.skill_level(goal.key)
		"deliver", "have":
			return inventory.count(goal.key)
		"coins":
			return coins
		"chapter":
			return progress.chapter_index()
		"quest":
			return 1 if progress.claimed_quests.has(goal.key) else 0
		"courage":
			return courage()
		"project":
			return 1 if projects.is_completed(str(goal.key)) else 0
		"growth":
			# Cumprido quando o Tiro já está nessa fase ou além (inclusive se cresceu antes da missão).
			var target := growth.phase_index(str(goal.key))
			return 1 if target >= 0 and growth.phase_index() >= target else 0
		"stat":
			# "fresh": conta só o que foi feito depois que o passo da linha começou.
			if goal.get("fresh", false):
				return maxi(0, progress.stat(goal.key) - int(_step_base(goal).get(goal.key, progress.stat(goal.key))))
			# Objetivos históricos podem aceitar outras rotas equivalentes já registradas no save.
			var total := progress.stat(goal.key)
			for key: String in goal.get("also_counts", []):
				total += progress.stat(key)
			return total
	return 0


## Base dos contadores do passo ativo que contém este objetivo (cada linha tem o seu).
func _step_base(goal: Dictionary) -> Dictionary:
	for line: String in progress.steps:
		var id: String = progress.steps[line].get("quest", "")
		if id != "" and Database.quests.has(id) and Database.quests[id].goals.has(goal):
			return progress.steps[line].get("base", {})
	return {}


## Conversa aberta com o personagem (objetivos "Falar com…").
func talk_to(npc_id: String) -> void:
	_talk_hints.erase(npc_id)
	if recipe_book_open():
		note_recipe_hint(npc_id)  # antes do Livro a pista não diz nada e atrasa o pedido
	var first_talk := progress.stat("talk:" + npc_id) == 0
	_count("talk:" + npc_id)
	if first_talk and npc_id in Database.courage.get("npc_first_ids", []):
		_gain_courage("npc_first")
	if Database.npcs.has(npc_id) and not Database.npcs[npc_id].get("decor", false):
		_moment_source("talk", npc_id)
	# Passos atuais deste personagem deixam de ser "novos" (balão "!" no mapa).
	for id: String in progress.active_steps().values():
		if Database.quests[id].get("npc", "") == npc_id:
			progress.seen["quest:" + id] = true
	_changed()


## Tela aberta pelo jogador (objetivo "Abrir a Mochila" = "open:bag").
func note_screen_opened(screen: String) -> void:
	if screen == "pet": album_world = "house"
	var key := "open:" + screen
	if progress.stat(key) > 0:
		return
	_count(key)
	_changed()


## O passo ativo completa assim que os objetivos valem (a história anda, o próximo já conta). Missão com `deliver`
## nunca completa sozinha: entregar é o toque. Passo quieto (`auto_claim`) paga na hora; os outros esperam na fila.
func _complete_quests() -> bool:
	var any := false
	for _i in 12:
		var done := false
		for id: String in progress.active_steps().values():
			var quest: Dictionary = Database.quests[id]
			if not _quest_deliveries(id).is_empty() or quest_objectives_error(id) != "":
				continue
			_finish_quest(id)
			if quest.get("auto_claim", false):
				# Entrega sozinha: as moedas e os itens voam até o HUD/Mochila (sem folha, sem Pegar).
				var granted: Dictionary = quest.get("rewards", {})
				if not quest.has("shared_with") and (int(granted.get("coins", 0)) > 0 or not granted.get("items", {}).is_empty()):
					Events.items_gained.emit(granted.get("items", {}), int(granted.get("coins", 0)), Vector2(-1.0, -1.0))
				_mark_next_step_seen(str(quest.get("npc", "")))
			_sync_shared_quests()
			done = true
			any = true
			break
		if not done:
			break
	return any


## O próximo passo do mesmo personagem não ganha o "!" (a conversa ou a entrega quieta já o apresentou).
func _mark_next_step_seen(npc_id: String) -> void:
	for next: String in progress.active_steps().values():
		if npc_id != "" and Database.quests[next].get("npc", "") == npc_id:
			progress.seen["quest:" + next] = true


## Objetivos e entregas separados do espaço para receber o prêmio.
func quest_objectives_error(id: String) -> String:
	if not quest_unlocked(id):
		return "Termine as missões anteriores"
	if progress.claimed_quests.has(id):
		return "Prêmio já pego"
	for goal: Dictionary in Database.quests[id].goals:
		if goal_value(goal) < int(goal.get("target", 1)):
			return "Falta cumprir os objetivos"
	if not inventory.has_all(_quest_deliveries(id)):
		return _missing_text(_quest_deliveries(id), "Faltam itens")
	return ""


## Prêmio não pede mais espaço (o que não cabe vira presente para guardar). Fica até a M5 porque as telas chamam.
func quest_reward_shortage(_id: String) -> Dictionary:
	return {}


## "" = dá para tocar: o prêmio espera, ou os objetivos valem (e há o que entregar).
func quest_error(id: String) -> String:
	if prize_waiting("quest:" + id):
		return ""
	return quest_objectives_error(id)


func claim_quest(id: String) -> String:
	if prize_waiting("quest:" + id):
		take_prizes(["quest:" + id])
		return ""
	var reason := quest_objectives_error(id)
	if reason != "":
		return reason
	inventory.remove_all(_quest_deliveries(id))
	_finish_quest(id)
	# Recebeu conversando com o personagem: o próximo passo dele já aparece na mesma conversa.
	_mark_next_step_seen(str(Database.quests[id].get("npc", "")))
	_changed()
	if prize_waiting("quest:" + id):
		take_prizes(["quest:" + id])
	return ""


## O que espera um toque: prêmios, a caixinha da vez e as entregas já na mão.
func ready_quest_count() -> int:
	var total := prizes.ids().size() + int(not chapter_box().is_empty())
	# active_steps omite a principal com shared_with; quest_unlocked ainda a considera ativa (a da linha já conta).
	for id: String in progress.active_steps().values():
		if not _quest_deliveries(id).is_empty() and quest_objectives_error(id) == "":
			total += 1
	return total


func _quest_deliveries(id: String) -> Dictionary:
	var deliveries := {}
	for goal: Dictionary in Database.quests[id].goals:
		if goal.type == "deliver":
			deliveries[goal.key] = int(deliveries.get(goal.key, 0)) + int(goal.target)
	return deliveries


## Marca a missão como completada. `instant` (atalhos DEV) paga tudo na hora, sem fila nem caixinha.
func _finish_quest(id: String, grant_reward: bool = true, instant: bool = false) -> void:
	instant = instant or _dev_instant > 0
	var chapter := progress.chapter_index()
	var quest: Dictionary = Database.quests[id]
	# Ossinho: passo principal, ou a missão do personagem que o passo principal de agora aponta. Ver antes de marcar.
	var main_step := ""
	if quest.get("kind", "side") == "main":
		main_step = id
	else:
		var current := progress.current_main_quest()
		if current != "" and str(Database.quests[current].get("shared_with", "")) == id:
			main_step = current
	progress.claimed_quests[id] = true
	if not instant:
		_note_mission(id, chapter)
	_just_completed.append(id)
	if grant_reward and not quest.has("shared_with"):
		if instant:
			_apply_rewards(quest.rewards)
		elif quest.get("auto_claim", false):
			_grant_automatic("quest:" + id, quest.rewards)
		_count("quests")
		_add_player_xp(int(quest.get("player_xp", 15)))
		Events.quest_completed.emit(id)
		if not instant and not quest.get("auto_claim", false):
			_queue_prize({"id": "quest:" + id, "kind": "quest", "npc": str(quest.get("npc", "")), "quest": id,
				"bone": main_step != "", "main": main_step,
				"chapter": int(Database.quests[main_step].get("chapter", 0)) if main_step != "" else 0, "rewards": quest.rewards})
	_album_event("quest_claimed", {"quest": id})
	_week_story_milestone(id)
	if instant:
		_news_muted = true
	if quest.get("kind", "side") == "main" and progress.chapter_index() > chapter:
		_album_event("chapter_done", {"chapter": chapter, "chapter_last": chapter >= Database.progression.chapters.size()})
		var box := "chapter:%d" % chapter
		if not prize_done(box):
			var rewards: Dictionary = Database.progression.chapters[chapter - 1].get("rewards", {})
			if instant:
				_grant_automatic(box, rewards)
			else:
				var steps := progress.main_quests(chapter)
				_queue_prize({"id": box, "kind": "chapter", "chapter": chapter,
					"npc": str(Database.quests[steps.back()].get("npc", "")), "rewards": rewards})
			if not instant:
				_note_chapter(chapter)
			Events.chapter_completed.emit(chapter)


# --- Novidades (revelar aos poucos) ---------------------------------------------------

## O que a história acabou de revelar e o jogador ainda não viu (chaves de ProgressionState.unlocked_keys).
func _visible_unlock_keys() -> Array[String]:
	var keys := progress.unlocked_keys() + walk_unlock_keys()
	if PersonalityRules.id(growth) != "": keys.append("personality:revealed")
	return keys


## Já estavam à vista na tela do Tiro antes da fase: não há o que anunciar, só marcam como vistos.
## O Ato 1 (novo fluxo) revela os cuidados e as abas pelo passo da história, sem cartão "Novo!": a mão e a pílula
## do próximo passo já apresentam cada coisa.
const SILENT_UNLOCKS: Array[String] = ["feature:wishes", "feature:growth_tab", "feature:care_food", "feature:care_bath",
	"feature:care_play", "feature:care_sleep", "feature:tab_map", "feature:tab_tasks", "feature:bag"]


func new_unlocks() -> Array[String]:
	var result: Array[String] = []
	for key in _visible_unlock_keys():
		if progress.seen.has(key): continue
		if key in SILENT_UNLOCKS:
			progress.seen[key] = true
			continue
		# Do Dentinhos em diante a novidade que o próprio passo já levou o jogador a usar não é anunciada.
		if growth.phase_index() >= growth.phase_index("teething") and _unlock_used(key):
			progress.seen[key] = true
			continue
		result.append(key)
	return result


## O jogador já usou/visitou isto? (mundo, personagem, passeio, lugar ou amigo/truque) Então "Novo!" não diz nada.
func _unlock_used(key: String) -> bool:
	var kind := key.get_slice(":", 0)
	var id := key.get_slice(":", 1)
	match kind:
		"world":
			if progress.seen.get("ui:places_entered:" + id, false):
				return true
			for stat_key: String in Database.worlds.get(id, {}).get("requirements", {}).get("stats", {}):
				if stat_key.begins_with("leash_walk:") and progress.stat(stat_key) > 0:
					return true
		"npc":
			return progress.stat("talk:" + id) > 0
		"walk":
			return progress.stat("walk:" + id) > 0 or progress.stat("leash_walk:" + id) > 0
		"place":
			return progress.seen.get("ui:place_tapped:%s:%s" % [id.get_slice("/", 0), id.get_slice("/", 1)], false)
		"feature":
			if id == "friends":
				for friend_id: String in Database.friends.get("friends", {}):
					if friend_met(friend_id):
						return true
			elif id == "tricks":
				return not progress.tricks.is_empty()
	return false


## Novidades do cartão de capítulo: no máximo 3, as que mais pesam primeiro; o resto fica visto em silêncio.
func chapter_unlock_list(keys: Array[String], limit: int = 3) -> Array[String]:
	var order := ["world", "npc", "feature", "walk", "place"]
	var sorted: Array[String] = keys.duplicate()
	sorted.sort_custom(func(a: String, b: String) -> bool: return order.find(a.get_slice(":", 0)) < order.find(b.get_slice(":", 0)))
	return sorted.slice(0, limit)


## Conta apenas as duas apresentações de etiquetas, sem tocar nas regras de progressão.
func note_label_visit(world_id: String) -> bool:
	var key := "ui:labels:" + world_id
	var visits := int(progress.seen.get(key, 0))
	if visits >= 2: return false
	progress.seen[key] = visits + 1
	_changed()
	return true


func mark_seen(keys: Array[String]) -> void:
	for key in keys:
		progress.seen[key] = true
	if "intro" in keys:
		_album_event("intro_done")
	_changed()


func _mark_all_seen() -> void:
	for key in _visible_unlock_keys():
		progress.seen[key] = true


# --- Diárias e semanais -------------------------------------------------------------
# Modelos em data/routines.json. A cada dia (ou semana, a partir de segunda) sorteia
# `count` modelos liberados; o sorteio usa o período como semente, então é o mesmo
# ao reabrir o jogo. O progresso é o contador do objetivo menos o valor no início.

## Período atual em hora local: "AAAA-MM-DD" do dia ou da segunda-feira da semana.
func routine_period(kind: String, at: float = -1.0) -> String:
	var local := _local_time(at)
	if kind == "weekly":
		local -= _days_into_week(local) * 86400
	return Time.get_date_string_from_unix_time(local)


## Segundos até as missões do tipo se renovarem.
func routine_seconds_left(kind: String) -> int:
	var local := _local_time()
	var left := 86400 - local % 86400
	if kind == "weekly":
		left += (6 - _days_into_week(local)) * 86400
	return left


func routines_unlocked(kind: String) -> bool:
	if kind == "weekly" and farm_week_active():
		return false
	return progress.feature_unlocked(kind) or (kind == "daily" and not recipe_ingredient_day().is_empty())


## Missões do período (sorteia ao virar o dia ou a semana).
func routine_ids(kind: String) -> Array[String]:
	_ensure_routines(kind)
	var ids: Array[String] = []
	ids.assign(progress.routines.get(kind, {}).get("ids", []))
	return ids


## Modelo da rotina do catálogo atual (saves zerados).
func routine_data(kind: String, id: String) -> Dictionary:
	if kind == "daily" and id == "recipe_ingredient":
		var daily := recipe_ingredient_day()
		if daily.is_empty():
			return {}
		return {"name": "Ingrediente do dia", "text": "Faça um prato inédito com %s." % daily.name,
			"goal": {"type": "stat", "key": "ingredient_of_day", "target": 1},
			"rewards": {"coins": daily.coins}, "icon": "station_stove"}
	return Database.routines.get(kind, {}).get("missions", {}).get(id, {})


## Fase da jornada para as faixas de meta: começo (a semana e a Vila, até o capítulo 12), meio (13–17), comunidade (18+).
func routine_phase() -> String:
	var chapter := progress.chapter_index()
	return "start" if chapter <= 12 else ("middle" if chapter <= 17 else "community")


## Meta da rotina: a quantidade congelada na geração (fase) ou, em sorteio antigo, a do modelo.
func routine_target(kind: String, id: String) -> int:
	var frozen: Dictionary = progress.routines.get(kind, {}).get("targets", {})
	if frozen.has(id):
		return int(frozen[id])
	return int(routine_data(kind, id).get("goal", {}).get("target", 1))


func routine_value(kind: String, id: String) -> int:
	if kind == "daily" and id == "recipe_ingredient":
		return int(int(week.recipe_book.get("daily", {}).get("day", 0)) == int(recipe_ingredient_day().get("day", -1)))
	var key: String = routine_data(kind, id).get("goal", {}).get("key", "")
	var base: Dictionary = progress.routines.get(kind, {}).get("base", {})
	return maxi(0, progress.stat(key) - int(base.get(key, 0)))


func routine_claimed(kind: String, id: String) -> bool:
	if kind == "daily" and id == "recipe_ingredient":
		return int(week.recipe_book.get("daily", {}).get("claimed_day", 0)) == int(recipe_ingredient_day().get("day", -1))
	return progress.routines.get(kind, {}).get("claimed", {}).has(id)


## "" = há prêmio dela esperando o toque. As rotinas se pagam sozinhas na fila: as do dia juntas (Hoje).
func routine_error(kind: String, id: String) -> String:
	if _routine_prize_id(kind, id) != "":
		return ""
	if not id in routine_ids(kind):
		return "Esta missão já passou"
	if routine_claimed(kind, id):
		return "Prêmio já pego"
	if routine_value(kind, id) < routine_target(kind, id):
		return "Falta cumprir o objetivo"
	return "O prêmio vem com as outras do dia" if kind == "daily" and id != "recipe_ingredient" else ""


func claim_routine(kind: String, id: String) -> String:
	# Feita e ainda não registrada (contador mudado por fora): o `_changed` a põe na fila.
	if _routine_prize_id(kind, id) == "" and id in routine_ids(kind) and not routine_claimed(kind, id) \
			and routine_value(kind, id) >= routine_target(kind, id):
		_changed()
	var prize := _routine_prize_id(kind, id)
	if prize != "":
		take_prizes([prize])
		return ""
	return routine_error(kind, id)


## Id do prêmio desta rotina que está esperando ("" se nenhum).
func _routine_prize_id(kind: String, id: String) -> String:
	var prize := ""
	if kind == "weekly":
		prize = "weekly:%s:%s" % [progress.routines.get(kind, {}).get("period", ""), id]
	elif id == "recipe_ingredient":
		prize = "recipe:%d" % int(recipe_ingredient_day().get("day", -1))
	else:
		var key := "d:%s" % progress.routines.get(kind, {}).get("period", "")
		if not progress.routines.get(kind, {}).get("claimed", {}).has(id):
			return ""
		prize = "today:" + key
	return prize if prize_waiting(prize) else ""


# --- Desejos do Tiro ----------------------------------------------------------------
# Modelos em data/wishes.json; estado em `wishes` (WishState). Um desejo por período
# (manhã, tarde, noite). Atender dá um momento do pilar do desejo, fora do teto do período.

func wish_settings() -> Dictionary:
	return Database.wishes.get("settings", {})


func wish_def(id: String) -> Dictionary:
	return Database.wishes.get("wishes", {}).get(id, {})


## Os desejos aparecem depois da caminha (Novo! "Desejos").
func wishes_open() -> bool:
	return progress.feature_unlocked("wishes") and (progress.stat("arrival_box") == 0 or content_day() >= 3)


## Período em que um desejo novo chega ("" = madrugada).
func _wish_period() -> String:
	var period := moment_period()
	var id := period.get_slice(":", period.get_slice_count(":") - 1)
	return "" if id not in wish_settings().get("periods", []) else period


## Nenhum desejo atendido ainda e a história pede o primeiro (ou o jogo começou pela caixinha): ele é o carinho.
func _first_wish_due() -> bool:
	return wishes.done_count == 0 and (progress.stat("arrival_box") > 0 or progress.current_main_quest() == "lais_first_wish")


## Cria o desejo do período, se ainda não houve um. Devolve true se algo mudou (sem emitir `state_changed`).
func update_wishes() -> bool:
	if not wishes_open():
		return false
	var changed := false
	if _first_wish_due():
		if str(wishes.current.get("id", "")) == str(wish_settings().get("first", "")):
			return false
		# O primeiro desejo é sempre o carinho: qualquer outro que tenha entrado antes sai daqui.
		wishes.current = {}
		wishes.first_done = false
		wishes.period = ""
		changed = true
	if wishes.has_current() and wish_def(str(wishes.current.id)).is_empty():  # desejo removido do JSON
		wishes.current = {}
		changed = true
	var first := not wishes.first_done and not wish_def(str(wish_settings().get("first", ""))).is_empty()
	var period := moment_period() if first else _wish_period()
	if period == "" or period == wishes.period:
		return changed
	var pick := _pick_wish(period)
	if pick.is_empty():
		return changed
	var def := _resolved_wish(str(pick.id), str(pick.get("item", "")))
	wishes.period = period
	wishes.first_done = true
	wishes.current = {
		"id": str(pick.id), "item": str(pick.get("item", "")), "period": period, "since": now(),
		"progress": progress.stat(str(def.goal.key)) if str(def.type) == "action" else 0,
	}
	Events.wish_changed.emit()
	return true


## Momentos que ainda faltam num pilar para a próxima fase (Corpo: porções da refeição da fase).
func _pillar_missing(pillar: String) -> int:
	if pillar == "body":
		for row: Dictionary in growth_info().requirements:
			if str(row.type) == "feed" and not row.done:
				return int(row.need) - int(row.have)
		return 0
	var data: Dictionary = growth_info().pillars.get(pillar, {})
	return maxi(0, int(data.get("need", 0)) - int(data.get("have", 0)))


## O desejo vale agora? Requisitos, item na mochila (`have_item`) e, para comida, uma fonte alcançável.
func _wish_available(id: String) -> bool:
	var def := wish_def(id)
	if def.is_empty() or requirement_error(def.get("requirements", {})) != "":
		return false
	if def.has("have_item") and inventory.count(str(def.have_item)) < 1:
		return false
	if bool(def.get("needs_lesson", false)):
		if has_upgrade("dairy"):
			return false
		for trick: String in Database.progression.tricks:
			if trick_is_lesson(trick) and trick_lesson_error(trick) == "":
				return true
		return false
	return id != "recipe_novelty" and (str(def.get("item", "")) == "meal" or str(def.get("type", "")) != "feed" or wish_item_reachable(def))


## A fase que o Tiro está buscando (a próxima); no fim, a última.
func _wish_phase() -> String:
	var next: Dictionary = growth_info().next
	return str(next.id) if not next.is_empty() else growth.phase


func _wish_in_phase(id: String) -> bool:
	return _wish_phase() in wish_def(id).get("phases", [])


## Escolhe o desejo do período (02 D): o primeiro é carinho; depois, necessidade pedindo, pilar que mais falta, qualquer da fase.
func _pick_wish(period: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = growth.taste_seed + hash(period)
	var ids: Array = Database.wishes.wishes.keys()
	var recent: Array = wishes.last_ids.slice(maxi(0, wishes.last_ids.size() - int(wish_settings().get("keep_last", 2))))
	var first := str(wish_settings().get("first", ""))
	if wishes.done_count == 0 and not wishes.first_done:
		return {"id": first}
	# 1) Necessidade pedindo: a mais baixa; felicidade escolhe o pilar com mais falta.
	var asking := ""
	var lowest := 1000.0
	for need_id: String in CARE_NEEDS:
		var value := dog.get_need(need_id, now())
		if _need_is_low(need_id) and value < lowest:
			asking = need_id
			lowest = value
	if asking != "":
		var best := ""
		var best_missing := -1
		for id: String in ids:
			if str(wish_def(id).get("need", "")) != asking or id in recent or not _wish_available(id):
				continue
			var missing := _pillar_missing(str(wish_def(id).pillar))
			if missing > best_missing:
				best = id
				best_missing = missing
		if best != "":
			return {"id": best, "item": _meal_item() if best == "meal" else ""}
	var novelty: Dictionary = Database.recipe_book.novelty
	if content_day() >= int(novelty.from_chapter) and "recipe_novelty" not in recent and rng.randf() < float(novelty.chance):
		var tastes: Array = Database.dishes.tastes.keys()
		var start := rng.randi_range(0, tastes.size() - 1)
		for i in tastes.size():
			var taste := str(tastes[(start + i) % tastes.size()])
			if _novel_food(taste) != "" or not recipe_novelty([], taste).is_empty():
				return {"id": "recipe_novelty", "item": taste}
	# 2) O pilar com mais momentos faltando; 3) qualquer desejo da fase.
	var pillars: Array = ["brave", "smart", "coat"]
	pillars.sort_custom(func(a: String, b: String) -> bool: return _pillar_missing(a) > _pillar_missing(b))
	for pass_index in 2:
		for pillar: String in (pillars if pass_index == 0 else [""]):
			if pillar != "" and _pillar_missing(pillar) <= 0:
				continue
			var pool: Array[String] = []
			for id: String in ids:
				if (pillar == "" or str(wish_def(id).pillar) == pillar) and _wish_in_phase(id) and not id in recent and _wish_available(id):
					pool.append(id)
			if not pool.is_empty():
				var chosen := pool[rng.randi() % pool.size()]
				return {"id": chosen, "item": _meal_item() if chosen == "meal" else ""}
	# Só sobrou o que ele pediu há pouco: aceita repetir.
	var again: Array[String] = []
	for id: String in ids:
		if _wish_in_phase(id) and _wish_available(id):
			again.append(id)
	if again.is_empty():
		return {}
	var repeated := again[rng.randi() % again.size()]
	return {"id": repeated, "item": _meal_item() if repeated == "meal" else ""}


## A comida da refeição da fase, se dá para fazê-la; "" = qualquer comida.
func _meal_item() -> String:
	for row: Dictionary in growth_info().requirements:
		if str(row.type) != "feed" or row.done:
			continue
		var item := favorite_food() if str(row.item) == "favorite" and favorite_found() else str(row.item)
		if item not in ["any", "favorite", ""] and wish_item_reachable({"type": "feed", "item": item}):
			return item
	return ""


## O desejo como ele vale agora: a comida da refeição vira "Quero <comida>" ou "Tô com fome".
func _resolved_wish(id: String, item: String) -> Dictionary:
	var def := wish_def(id).duplicate(true)
	if id == "recipe_novelty":
		var taste := str(Database.dishes.tastes.get(item, "novo"))
		def["taste"] = item
		def["name"] = "Quero provar algo %s" % taste.to_lower()
		def["item"] = _novel_food(item)
	if id == "meal":
		if item == "":
			def["type"] = "action"
			def["name"] = "Tô com fome"
			def["goal"] = {"key": "feed", "target": 1}
			def["go"] = "screen:pet"
		else:
			def["item"] = item
			def["name"] = "Quero " + Database.item_name(item).to_lower()
	return def


## O item pedido existe na mochila ou tem uma fonte que já dá para usar agora (planta liberada ou receita com estação e requisitos).
## Itens de passeio/achado dependem só dos requisitos do próprio desejo. Desejos de ação sempre valem.
func wish_item_reachable(def: Dictionary) -> bool:
	if str(def.get("type", "")) == "action":
		return true
	var item := str(def.get("item", ""))
	if inventory.count(item) > 0:
		return true
	var gated := false
	for id: String in Database.crops:
		if Database.crops[id].get("yield", {}).has(item):
			gated = true
			if requirement_error(Database.crops[id].get("requirements", {})) == "":
				return true
	for id: String in Database.recipes:
		var recipe: Dictionary = Database.recipes[id]
		if Database.recipe_output(recipe) != item:
			continue
		gated = true
		var owner := Database.station_upgrade(str(recipe.get("station", "")))
		if (owner == "" or has_upgrade(owner)) and requirement_error(recipe.get("requirements", {})) == "":
			return true
	return not gated


## Desejo de agora, já resolvido (vazio se não há).
func wish_now() -> Dictionary:
	if not wishes_open() or not wishes.has_current():
		return {}
	return _resolved_wish(str(wishes.current.id), str(wishes.current.item))


## Id do desejo de agora ("" = nenhum).
func wish_id() -> String:
	return str(wishes.current.id) if wishes.has_current() and not wish_now().is_empty() else ""


## Pilar que o desejo faz crescer ("brave", "smart", "coat" ou "body").
func wish_pillar() -> String:
	return str(wish_now().get("pillar", ""))


## Quanto já foi feito (ação: contador desde o início; comida/item: quanto tem).
func wish_value() -> int:
	var def := wish_now()
	if def.is_empty():
		return 0
	if def.type == "action":
		return maxi(0, progress.stat(str(def.goal.key)) - int(wishes.current.progress))
	return mini(inventory.count(str(def.item)), 1)


func wish_target() -> int:
	var def := wish_now()
	return int(def.goal.get("target", 1)) if def.get("type", "") == "action" else 1


func wish_error() -> String:
	var def := wish_now()
	if def.is_empty():
		return "Espere"
	if def.type != "action" and walking():
		return "Quando ele voltar"
	if wish_value() >= wish_target():
		return ""
	if def.type == "action":
		return "Faça: " + str(def.name)
	return "Prepare um prato novo desse sabor" if def.has("taste") else "Falta " + Database.item_name(str(def.item))


## Atende o desejo: entrega a comida (se for o caso), dá o momento do pilar e espera o próximo período.
func fulfill_wish(trick_offer: Dictionary = {}, item: String = "") -> String:
	var error := wish_error()
	if error != "":
		return error
	var def := wish_now()
	var id := wish_id()
	if str(def.type) == "feed":
		var chosen := str(def.item) if item == "" else item
		if not wish_wants_item(chosen) or not feed(chosen, trick_offer):
			return "Ele não quer isso agora"
		_count("wish_item:" + chosen)
	_count("wish")
	_count("wish:" + id)
	_gain_moment(str(def.pillar), "wish:" + id, false)
	wishes.done_count += 1
	wishes.last_ids.append(id)
	while wishes.last_ids.size() > 4:
		wishes.last_ids.pop_front()
	wishes.current = {}
	_changed()
	Events.wish_changed.emit()
	Events.dog_action.emit(&"wish")
	return ""


## Quantos desejos dá para atender agora (0 ou 1).
func fulfillable_wish_count() -> int:
	return 1 if not wish_now().is_empty() and wish_error() == "" else 0


## Id do desejo do balão ("" = nenhum).
func balloon_wish() -> String:
	return wish_id()


## O desejo de agora pede exatamente esta comida e dá para atender: "Ele quer!" no seletor de comida.
func wish_wants_item(item_id: String) -> bool:
	var def := wish_now()
	if def.has("taste"):
		return not walking() and inventory.count(item_id) > 0 and _novel_food_matches(item_id, str(def.taste))
	return def.get("type", "") == "feed" and str(def.item) == item_id and wish_error() == ""


# --- Presente do dia ----------------------------------------------------------------
# Ciclo de progression.json → daily_gift, um por DIA JOGADO (nunca zera por faltar).

## O presente que vale hoje (vazio se o ciclo não existe).
func daily_gift_rewards() -> Dictionary:
	var cycle: Array = Database.progression.get("daily_gift", [])
	if cycle.is_empty():
		return {}
	return cycle[int(progress.daily_gift.count) % cycle.size()].duplicate(true)


func daily_gift_error() -> String:
	if requirement_error(Database.progression.settings.get("welcome_requirements", {})) != "":
		return "Ainda não disponível"
	if daily_gift_rewards().is_empty():
		return "Sem presente"
	if str(progress.daily_gift.period) == routine_period("daily"):
		return "Já pegou hoje"
	return storage_error(daily_gift_rewards().get("items", {}))


func claim_daily_gift() -> String:
	var reason := daily_gift_error()
	if reason != "":
		return reason
	var rewards := daily_gift_rewards()
	_apply_rewards(rewards)
	progress.daily_gift = {"period": routine_period("daily"), "count": int(progress.daily_gift.count) + 1}
	_changed()
	return ""


## Põe o presente de hoje na fila de prêmios: ele espera o toque na faixa dourada, atrás do que já estava lá. Um por
## vez: enquanto o de outro dia não for pego, o de hoje não entra (nem o ciclo anda).
func offer_daily_gift() -> void:
	var period := routine_period("daily")
	var id := "daily:" + period
	var rewards := daily_gift_rewards()
	if rewards.is_empty() or str(progress.daily_gift.period) == period or prize_done(id) \
			or requirement_error(Database.progression.settings.get("welcome_requirements", {})) != "" \
			or prizes.list.any(func(entry: Dictionary) -> bool: return str(entry.kind) == "daily"):
		return
	progress.daily_gift = {"period": period, "count": int(progress.daily_gift.count) + 1}
	_queue_prize({"id": id, "kind": "daily", "npc": "lais", "title": "Presente de hoje!", "rewards": rewards})
	_changed()


## Coletas prontas por mundo, contadas por canteiro/lote/vaga, sem missões nem novidades.
func world_ready_counts() -> Dictionary:
	var counts: Dictionary = {}
	var farm_at := Database.place_with_panel("farm")
	for i: int in usable_plot_indices():
		if plot_status(i) == "ready":
			_add_world_ready(counts, farm_at[0], 1)
	for id: String in Database.stations:
		if has_upgrade(id):
			var at := Database.place_with_panel("station:" + id)
			_add_world_ready(counts, at[0], station(id).ready_count(now()))
	for site: String in Database.progression.get("nature_sites", {}):
		if gathering_slots(site) > 0:
			var at := Database.place_with_panel("routes:" + str(Database.progression.nature_sites[site].groups[0]))
			_add_world_ready(counts, at[0], gathering_ready_count(site))
	if walk_ready():
		_add_world_ready(counts, Database.place_with_panel("walks")[0], 1)
	if not progress.activity.is_empty() and activity_remaining() == 0:
		var route: Dictionary = Database.progression.activities.get(str(progress.activity.get("id", "")), {})
		var route_at := Database.place_with_panel("routes:" + str(route.get("place", "")))
		if route_at[0] == "":
			route_at = Database.place_with_panel(str(route.get("place", "")))  # ex.: o pomar tem painel próprio no Sítio
		_add_world_ready(counts, route_at[0], 1)
	for id: String in Database.friends.friends:
		if bool(friend_state.entry(id).visit_pending):
			_add_world_ready(counts, "house", 1)
	for world: String in finds.worlds:
		if int(finds.worlds[world].pending) > 0:
			_add_world_ready(counts, world, 1)
	return counts


func _add_world_ready(counts: Dictionary, world: String, count: int) -> void:
	if count <= 0 or not Database.worlds.has(world): return
	if requirement_error(Database.worlds[world].get("requirements", {})) != "": return
	counts[world] = int(counts.get(world, 0)) + count


## Boas-vindas: visitas, passeio, achados agrupados e produções prontas por mundo.
## Todas trazem { kind, count, icon, world, target } (o destino do "Ir").
func welcome_ready_lines(limit: int = 5) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var info := growth_info()
	if growth.pending_reveal != "" or (info.ready and growth.ready_seen != str(info.next.id)):
		lines.append({"kind": "growth", "count": 1, "world": "", "target": "", "sleeping": growth.pending_reveal != ""})
	var new_photos := sealed_photos()
	if photo_alerts_enabled() and album_unlocked() and not new_photos.is_empty():
		lines.append({"kind": "photo", "count": _sealed_photo_count(new_photos), "world": "", "target": ""})
	for id: String in Database.friends.friends:
		if bool(friend_state.entry(id).visit_pending):
			lines.append({"kind": "friend_visit", "count": 1, "icon": "", "friend": id, "world": "house", "target": "friend_visit:" + id})
	if walk_ready():
		var park_at := Database.place_with_panel("walks")
		lines.append({"kind": "walk", "count": 1, "icon": "", "world": park_at[0], "target": park_at[1]})
	var dig_worlds: Array[String] = []
	for world: String in finds.worlds:
		if int(finds.worlds[world].pending) > 0:
			dig_worlds.append(world)
	if not dig_worlds.is_empty():
		lines.append({"kind": "dig", "count": dig_worlds.size(), "icon": "", "worlds": dig_worlds, "world": dig_worlds[0], "target": "find"})
	var groups: Dictionary = {}  # mundo -> { count, icons, target }
	var farm_at := Database.place_with_panel("farm")
	var ripe := 0
	var crop_item := ""
	for i in plots.size():
		if plot_status(i) == "ready":
			ripe += 1
			if crop_item == "":
				crop_item = str(Database.crops.get(plot(i).crop, {}).get("yield", {}).keys().front())
	if ripe > 0:
		_welcome_group(groups, farm_at[0], farm_at[1], ripe, crop_item)
	for id: String in Database.stations:
		if not has_upgrade(id) or station(id).ready_count(now()) == 0:
			continue
		var at := Database.place_with_panel("station:" + id)
		var output := ""
		for entry: Dictionary in station(id).queue:
			if output == "" and float(entry.ready_at) <= now():
				output = Database.entry_output(entry)
		_welcome_group(groups, at[0], at[1], station(id).ready_count(now()), output)
	for site: String in Database.progression.get("nature_sites", {}):
		if gathering_slots(site) > 0 and gathering_ready_count(site) > 0:
			var at := Database.place_with_panel("nature:" + str(Database.progression.nature_sites[site].groups[0]))
			_welcome_group(groups, at[0], at[1], gathering_ready_count(site), "")
	for world: String in groups:
		var group: Dictionary = groups[world]
		lines.append({"kind": "ready", "count": group.count, "icon": group.icons[0] if not group.icons.is_empty() else "", "icons": group.icons, "world": world, "target": group.target})
	return lines.slice(0, limit)


## Soma o que está pronto num mundo (o destino é o primeiro lugar que apareceu; até 3 ícones diferentes).
func _welcome_group(groups: Dictionary, world: String, target: String, count: int, icon: String) -> void:
	if not groups.has(world):
		groups[world] = {"count": 0, "icons": [], "target": target}
	var group: Dictionary = groups[world]
	group.count = int(group.count) + count
	if icon != "" and not icon in group.icons and group.icons.size() < 3:
		group.icons.append(icon)


## O que dá para fazer agora (consulta pura). Cada item: { kind, world, target }; `target` é o
## lugar do mundo (mesmo alvo de Events.world_requested) ou a tela ("pet", "tasks") quando world = "".
func available_actions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in friends_present():
		if give_friend_error(id) == "":
			result.append({"kind": "friend", "world": "park", "target": "friend:" + id})
	for id: String in Database.friends.friends:
		if collect_friend_visit_error(id) == "":
			result.append({"kind": "friend_visit", "world": "house", "target": "friend_visit:" + id})
	var walk_at := Database.place_with_panel("walks")
	if walk_ready():
		result.append({"kind": "walk_ready", "world": walk_at[0], "target": walk_at[1]})
	elif not walking() and Database.walks.get("walks", {}).keys().any(func(id: String) -> bool: return walk_error(id) == ""):
		result.append({"kind": "walk", "world": walk_at[0], "target": walk_at[1]})
	for world: String in finds.worlds:
		if dig_error(world) == "":
			result.append({"kind": "dig", "world": world, "target": "find"})
	var farm_at := Database.place_with_panel("farm")
	var can_plant := Database.crops.keys().any(func(id: String) -> bool: return content_error("crop", id, Database.crops[id]) == "")
	var planted := false
	var ready := false
	var thirsty := false
	for i in plots.size():
		match plot_status(i):
			"empty":
				planted = planted or can_plant
			"ready":
				ready = true
		thirsty = thirsty or water_error(i) == ""
	if planted:
		result.append({"kind": "plant", "world": farm_at[0], "target": farm_at[1]})
	if thirsty:
		result.append({"kind": "water", "world": farm_at[0], "target": farm_at[1]})
	if ready:
		result.append({"kind": "harvest", "world": farm_at[0], "target": farm_at[1]})
	for id: String in Database.stations:
		if not has_upgrade(id):
			continue
		var at := Database.place_with_panel("station:" + id)
		if station(id).ready_count(now()) > 0:
			result.append({"kind": "collect", "world": at[0], "target": at[1]})
		if Database.recipes.keys().any(func(r: String) -> bool: return Database.recipes[r].get("station", "") == id and cook_error(r) == ""):
			result.append({"kind": "cook", "world": at[0], "target": at[1]})
	for site: String in Database.progression.get("nature_sites", {}):
		if gathering_slots(site) == 0:
			continue
		var at := Database.place_with_panel("nature:" + str(Database.progression.nature_sites[site].groups[0]))
		if gathering_ready_count(site) > 0:
			result.append({"kind": "gather_ready", "world": at[0], "target": at[1]})
		if gathering_free_count(site) > 0:
			result.append({"kind": "gather", "world": at[0], "target": at[1]})
	if ready_quest_count() > 0:
		result.append({"kind": "quest_ready", "world": "", "target": "tasks"})
	if ready_routine_count() > 0:
		result.append({"kind": "routine_ready", "world": "", "target": "tasks"})
	if fulfillable_wish_count() > 0:
		result.append({"kind": "wish", "world": "", "target": "pet"})
	for need: String in dog.needs:
		if dog.get_need(need, now()) < 60.0:
			result.append({"kind": "care", "world": "", "target": "pet"})
			break
	return result


## As rotinas entram na fila de prêmios (contada em `ready_quest_count`). Sai na M5.
func ready_routine_count() -> int:
	return 0


func _ensure_routines(kind: String) -> void:
	if not routines_unlocked(kind):
		return
	var period := routine_period(kind, week_now()) if kind == "daily" else routine_period(kind)
	if progress.routines.get(kind, {}).get("period", "") == period:
		return
	var missions: Dictionary = Database.routines[kind].missions.duplicate()
	var daily := recipe_ingredient_day() if kind == "daily" else {}
	if kind == "daily" and not progress.feature_unlocked(kind):
		missions.clear()
	if not daily.is_empty():
		missions["recipe_ingredient"] = routine_data(kind, "recipe_ingredient")
	var pool: Array[String] = []
	for id: String in missions:
		if requirement_error(missions[id].get("requirements", {})) == "":
			pool.append(id)
	pool.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind + period)
	var ids: Array[String] = []
	if not daily.is_empty():
		pool.erase("recipe_ingredient")
		ids.append("recipe_ingredient")
	while ids.size() < int(Database.routines[kind].get("count", 3)) and not pool.is_empty():
		ids.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	var base := {}
	var targets := {}
	var phase := routine_phase()
	for id in ids:
		var goal: Dictionary = missions[id].goal
		base[str(goal.key)] = progress.stat(str(goal.key))
		targets[id] = int(goal.get("targets", {}).get(phase, goal.get("target", 1)))
	progress.routines[kind] = {"period": period, "ids": ids, "base": base, "targets": targets, "catalog": 2, "claimed": {}}
	# Adiado: pode ser chamado durante a montagem de uma tela.
	_changed.call_deferred()


## Hora do relógio local ("14:35") de um instante Unix, para "pronto às ...".
func clock_text(at: float) -> String:
	var parts := Time.get_datetime_dict_from_unix_time(_local_time(at))
	return "%02d:%02d" % [int(parts.hour), int(parts.minute)]


func _local_time(at: float = -1.0) -> int:
	return int(now() if at < 0.0 else at) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60


## 0 = segunda ... 6 = domingo.
func _days_into_week(local: int) -> int:
	return (int(Time.get_datetime_dict_from_unix_time(local).weekday) + 6) % 7


# --- Ferramentas de desenvolvimento (só na versão dev) --------------------------------
# Usadas pelo painel DEV (scripts/ui/dev_panel.gd). Na versão publicada (prod) não fazem
# nada. Alteram o estado por aqui para respeitar a regra "estado só no GameState".

func dev_add_coins(amount: int) -> void:
	if not BuildInfo.is_dev():
		return
	coins = maxi(0, coins + amount)
	_changed()


## Soma a quantidade em todos os itens da categoria ("" = todos).
func dev_add_items(amount: int, category: String = "") -> void:
	if not BuildInfo.is_dev():
		return
	for id: String in Database.items:
		if category == "" or Database.items[id].get("category", "") == category:
			inventory.add(id, amount)
	_changed()


## Cria um presente automático de teste esperando na Mochila (sem moedas): serve para ver a seção
## "Presentes para guardar" e o botão Guardar mesmo com os depósitos vazios.
func dev_add_pending_gift() -> void:
	if not BuildInfo.is_dev():
		return
	var number := 1
	while economy.granted.has("dev:%d" % number):
		number += 1
	var id := "dev:%d" % number
	economy.granted[id] = true
	economy.pending[id] = {"items": {"carrot_snack": 2, "plank": 3}, "label": "Presente de teste", "source": "dev"}
	_changed()


## Passeio que acabou de voltar, com a bagagem esperando (só a versão dev; sorteio normal, sem prêmio extra).
## Libera o mínimo para passear (a Praça e a conversa com a Nina) quando o save ainda não chegou lá.
func dev_walk_return() -> void:
	if not BuildInfo.is_dev():
		return
	return_due_walk()
	if walk_state.active() or walk_ready():
		return
	for quest: String in ["park_leash", "park_training", "park_tour", "park_meet_nina", "park_first_walk", "nina_meet", "nina_walk"]:
		progress.claimed_quests[quest] = true
	progress.stats["leash_training"] = maxi(1, progress.stat("leash_training"))
	dog.set_sleeping(false, now())
	dog.apply({"energy": 100.0}, now())
	if start_walk("park_loop") != "":
		return
	walk_state.current["ready_at"] = now() - 1.0
	return_due_walk()


## Sobe todos os atributos para pelo menos este nível.
func dev_set_skills(target_level: int) -> void:
	if not BuildInfo.is_dev():
		return
	for id: String in Database.progression.skills:
		_dev_skill_at_least(id, target_level)
	_changed()


func dev_fill_needs() -> void:
	if not BuildInfo.is_dev():
		return
	var full := {}
	for id: String in Database.needs:
		full[id] = 100.0
	dog.apply(full, now())
	_changed()


## Libera uma melhoria e tudo o que ela exige (melhorias, missões e atributos), sem custo.
func dev_grant_upgrade(id: String) -> void:
	if not BuildInfo.is_dev():
		return
	_dev_satisfy_upgrade(id)
	_changed()


## Pula para o começo do capítulo: tudo dos capítulos anteriores fica liberado.
func dev_jump_to_chapter(index: int) -> void:
	if not BuildInfo.is_dev():
		return
	var chapters: Array = Database.progression.chapters
	for i in mini(index, chapters.size()):
		_dev_satisfy_upgrade(str(chapters[i].target))
		for id in progress.main_quests(i + 1):
			_dev_complete_quest(id)
	_changed()


## Protótipo "Praça e mata": ZERA o save e deixa o jogo como um jogador real no começo do capítulo 12
## (capítulos 1–11 concluídos, Dentinhos de verdade, coleira na Mochila, lições da semana dispensadas).
func dev_start_praca() -> void:
	if not BuildInfo.is_dev():
		return
	reset()
	finish_week_arrival()
	finish_home_tour()
	dev_jump_to_chapter(11)
	_dev_week_things()
	# Fase Dentinhos "de verdade": cerimônias vistas, nada pendente.
	dev_set_phase("teething")
	for id: String in ["puppy", "teething"]:
		growth.ceremonies[id] = {"at": now(), "seen": true, "before": "newborn" if id == "puppy" else "puppy", "before_coat": 0.0,
			"delivered": growth.delivered.get(id, {}).duplicate(true), "summary": {}, "after_coat": 0.0}
	growth.pending_reveal = ""
	growth.ready_seen = "teething"
	_dev_close_old_lines()
	_dev_week_finish()


## Protótipo "Praça e mata": ZERA o save e para EXATAMENTE antes de o Tiro virar Dentinhos. É o jogador do último passo
## principal do capítulo 11 (virar Dentinhos) com todos os requisitos feitos; quem aperta Crescer! é o jogador.
func dev_start_teething() -> void:
	if not BuildInfo.is_dev():
		return
	reset()
	finish_week_arrival()
	finish_home_tour()
	dev_jump_to_chapter(10)
	# Capítulo 11: todos os passos menos o de crescer (que fica ativo).
	var last := str(Database.week_story.growth_steps.get("teething", ""))
	for id: String in progress.main_quests(11):
		if id == last:
			break
		_dev_complete_quest(id)
	if growth.phase != "puppy":
		dev_set_phase("puppy")
	_dev_week_things()
	growth.ceremonies["puppy"] = {"at": now(), "seen": true, "before": "newborn", "before_coat": 0.0,
		"delivered": growth.delivered.get("puppy", {}).duplicate(true), "summary": {}, "after_coat": 0.0}
	growth.pending_reveal = ""
	_dev_teething_requirements()
	_dev_close_old_lines()
	_dev_week_finish()
	_sync_growth()
	_changed()


## Protótipo: marca como recebidas, SEM prêmio, as missões secundárias das linhas da vovó dos capítulos 1–11
## (pedidos antigos que só atrapalham a Praça). Ficam de fora as ligadas ao capítulo 12+ (`shared_with`, `quest`),
## as do curral/leite e as que dependem de requisitos além de capítulo/missões antigas.
func _dev_close_old_lines() -> void:
	var used := {}
	for id: String in Database.quests:
		var quest: Dictionary = Database.quests[id]
		if quest.get("kind", "") == "main" and int(quest.get("chapter", 0)) >= 12:
			if quest.has("shared_with"):
				used[str(quest.shared_with)] = true
			for goal: Dictionary in quest.get("goals", []):
				if goal.get("type", "") == "quest":
					used[str(goal.key)] = true
	var closed := {}
	var changed := true
	while changed:
		changed = false
		for id: String in Database.quests:
			var quest: Dictionary = Database.quests[id]
			if quest.get("kind", "") != "line" or closed.has(id) or used.has(id) or not str(quest.line) in ["bloblo", "flavors"]:
				continue
			var text := JSON.stringify(quest)
			if "cow" in text or "milk" in text or "barn" in text:
				continue
			var req: Dictionary = quest.get("requirements", {})
			var fits := int(req.get("chapter", 1)) <= 11
			for key: String in req:
				if key not in ["chapter", "quests"]:
					fits = false
			for required: String in req.get("quests", []):
				var needed: Dictionary = Database.quests.get(required, {})
				if not (needed.get("kind", "") == "main" and int(needed.get("chapter", 0)) <= 11) and not closed.has(required):
					fits = false
			if fits:
				closed[id] = true
				changed = true
	for id: String in closed:
		if not progress.claimed_quests.has(id):
			_finish_quest(id, false)

## Cumpre de verdade cada requisito do Dentinhos nos contadores que o `growth_info` lê.
func _dev_teething_requirements() -> void:
	# O mordedor chega à Mochila e é entregue pelo caminho normal.
	inventory.add("chew_ring")
	deliver_growth("chew_ring")
	progress.stats["well_fed_day"] = maxi(progress.stat("well_fed_day"), 6)
	# Oito pratos de refeição (3 tipos), com ovo, fruta e peixe.
	var pool: Array[Dictionary] = []
	for combo: Dictionary in DishRules.combinations(11):
		if str(combo.type) in ["papinha", "sopinha", "mingau"] and DishRules.is_meal(str(combo.type)):
			pool.append(combo)
	var picked: Array[Dictionary] = []
	for group: String in ["egg", "fruit", "fish"]:
		for combo: Dictionary in pool:
			if combo not in picked and _dish_in_group(combo.ingredients, Database.growth.key_groups[group]):
				picked.append(combo)
				break
	for type: String in ["papinha", "sopinha", "mingau"]:
		for combo: Dictionary in pool:
			if combo not in picked and str(combo.type) == type:
				picked.append(combo)
				break
	for combo: Dictionary in pool:
		if picked.size() >= 8:
			break
		if combo not in picked:
			picked.append(combo)
	for i in picked.size():
		var combo: Dictionary = picked[i]
		var key := DishRules.key_of(str(combo.type), combo.ingredients)
		growth.phase_dishes[key] = {"type": combo.type, "ingredients": DishRules.canon(combo.ingredients), "meal": true}
		week.dishes["dish:" + key] = {"stars": 2 if i == 0 else 1, "made": 1, "day": 1}
	for req: Dictionary in Database.growth.phases[growth.phase_index("teething")].requirements:
		if str(req.get("counter", "")).begins_with("path_") or str(req.get("counter", "")) == "play_stars":
			_dev_path(str(req.counter), int(req.qty))
	progress.stats["trick_learned"] = maxi(progress.stat("trick_learned"), 3)
	progress.stats["trick:sit"] = maxi(progress.stat("trick:sit"), 8)
	# Almoço de despedida servido (vovó, Laís e Tiro).
	for role: String in Database.week_story.farewell.roles:
		week.farewell[role] = "puppy_mash"


## Compras, contadores, presentes e truques que os passos 1–11 pedem (o atalho DEV só marca os passos).
func _dev_week_things() -> void:
	for id: String in ["dog_bed", "stove", "silo", "fridge", "chicken_coop"]:
		_dev_satisfy_upgrade(id)
	# Contadores que os passos 1–11 deixam para trás (abrem a Mochila, o Álbum etc., como num jogo de verdade).
	for id: String in Database.quests:
		var quest: Dictionary = Database.quests[id]
		if str(quest.get("kind", "")) != "main" or int(quest.get("chapter", 99)) > 11:
			continue
		for goal: Dictionary in quest.goals:
			if str(goal.type) == "stat" and str(goal.key).begins_with("path_"):
				_dev_path(str(goal.key), int(goal.get("target", 1)))
			elif str(goal.type) == "stat" and str(goal.key).begins_with("lake_"):
				_dev_lake(str(goal.key), int(goal.get("target", 1)))
			elif str(goal.type) == "stat":
				progress.stats[str(goal.key)] = maxi(progress.stat(str(goal.key)), int(goal.get("target", 1)))
	# Presentes de montar já foram postos (cama e fogão), não sobram na Mochila.
	for gift: String in ["bed_gift", "stove_gift"]:
		inventory.remove(gift, inventory.count(gift))
	unlocked_plots = maxi(unlocked_plots, 4)
	_ensure_plots()
	if animal_count("chicken_coop") == 0 and Database.animals.has("chicken_white"):
		animals["chicken_white"] = 1
	give_rod("bamboo_rod")
	finish_fishing_tutorial()
	for id: String in ["sit", "paw", "lie_down"]:
		progress.tricks[id] = true
		progress.stats["trick:" + id] = maxi(progress.stat("trick:" + id), 3)


## Aulas e lições dadas, moedas, Tiro acordado e alimentado, nada de "Novo!" pendente (fecha os dois atalhos).
func _dev_week_finish() -> void:
	# Aulas e lições da semana já dadas; só as da Praça (`late`) ficam para quando chegar a hora.
	finish_food_lesson()
	note_growth_lesson()
	finish_album_tutorial()
	finish_album_stars()
	week.tutorial["arrival"] = {"done": true, "skipped": true}
	for lesson: Dictionary in Database.week_tutorials:
		if not bool(lesson.get("late", false)):
			week.tutorial[str(lesson.id)] = {"done": true, "skipped": true}
	coins = 300
	dog.sleeping = false
	# Alimentado de verdade (a refeição de agora, pelo mesmo caminho do jogo), senão a barriga do relógio o deixa com fome.
	if inventory.count("puppy_mash") > 0:
		feed("puppy_mash")
	dev_fill_needs()
	_mark_all_seen()
	_changed()


## Conclui a missão (e as anteriores), dando as recompensas, sem cumprir objetivos.
func dev_complete_quest(id: String) -> void:
	if not BuildInfo.is_dev():
		return
	_dev_complete_quest(id)
	_changed()


## Tudo liberado: melhorias, terrenos, missões e atributos no máximo.
func dev_unlock_everything() -> void:
	if not BuildInfo.is_dev():
		return
	for id: String in Database.progression.upgrades:
		_dev_satisfy_upgrade(id)
	for id: String in Database.quests:
		if Database.quests[id].get("kind") != "retired":
			_dev_complete_quest(id)
	for id: String in Database.animals:
		_dev_satisfy(Database.animals[id].get("requirements", {}))
	for id: String in Database.progression.skills:
		_dev_skill_at_least(id, int(Database.progression.settings.max_skill_level))
	# Roupas também vêm das semanais (sorteadas): entrega a coleção inteira.
	for id: String in Database.collections:
		progress.collection[id] = true
	unlocked_plots = int(Database.farm.corn_plot)
	_changed()


## Recomeça as diárias e semanais do período (mesmas missões, progresso e recompensas zerados).
func dev_restart_routines() -> void:
	if not BuildInfo.is_dev():
		return
	progress.routines.clear()
	_changed()


## Sorteia agora o desejo do período (esquece o período do último).
func dev_refresh_wishes() -> void:
	if not BuildInfo.is_dev():
		return
	wishes.period = ""
	wishes.current = {}
	update_wishes()
	_changed()


## Termina agora plantações, estações, rota e recargas.
func dev_finish_timers() -> void:
	if not BuildInfo.is_dev():
		return
	var t := now()
	for item: String in week.orchard_ready:
		week.orchard_ready[item] = minf(float(week.orchard_ready[item]), t)
	for entry: Dictionary in plots:
		if entry["crop"] != "":
			entry["ready_at"] = minf(float(entry["ready_at"]), t)
			entry["planted_at"] = minf(float(entry.get("planted_at", t)), float(entry["ready_at"]) - 1.0)
	for id: String in stations:
		for entry: Dictionary in stations[id].queue:
			entry["ready_at"] = minf(float(entry["ready_at"]), t)
	if not progress.activity.is_empty():
		progress.activity["ready_at"] = minf(float(progress.activity.ready_at), t)
	for jobs: Array in progress.gathering.values():
		for entry: Dictionary in jobs:
			if not entry.is_empty():
				entry["ready_at"] = minf(float(entry.ready_at), t)
	if walking():
		walk_state.current["ready_at"] = minf(float(walk_state.current.ready_at), t)
	progress.cooldowns.clear()
	_changed()


## Viagem no tempo: tudo acontece como se `seconds` tivessem passado com o jogo fechado
## (necessidades caem, plantas crescem, filas andam).
func dev_advance_time(seconds: float) -> void:
	if not BuildInfo.is_dev():
		return
	# O tempo andou com o jogo fechado: o Tiro vive isso como ausência protegida.
	dog.commit(now())
	dog.updated_at -= seconds
	dog.away_since = dog.updated_at
	dog.end_absence(now())
	for item: String in week.orchard_ready:
		week.orchard_ready[item] = float(week.orchard_ready[item]) - seconds
	for entry: Dictionary in plots:
		if entry["crop"] != "":
			entry["ready_at"] = float(entry["ready_at"]) - seconds
			if entry.has("planted_at"):
				entry["planted_at"] = float(entry["planted_at"]) - seconds
	for id: String in stations:
		for entry: Dictionary in stations[id].queue:
			entry["ready_at"] = float(entry["ready_at"]) - seconds
	progress.shift_time(seconds)
	finds.shift_time(seconds)
	walk_state.shift_time(seconds)
	projects.shift_time(seconds)
	_changed()


func _dev_skill_at_least(id: String, target_level: int) -> void:
	progress.skills[id] = maxi(int(progress.skills.get(id, 0)), progress.xp_for_level(target_level))


func _dev_satisfy(requirements: Dictionary) -> void:
	for item: String in requirements.get("produced", {}):
		progress.stats["produce:" + item] = maxi(progress.stat("produce:" + item), int(requirements.produced[item]))
	if progress.chapter_index() < int(requirements.get("chapter", 1)):
		dev_jump_to_chapter(int(requirements.chapter) - 1)
	for id: String in requirements.get("owned", []):
		_dev_satisfy_upgrade(id)
	for id: String in requirements.get("quests", []):
		_dev_complete_quest(id)
	for id: String in requirements.get("skills", {}):
		_dev_skill_at_least(id, int(requirements["skills"][id]))


func _dev_satisfy_upgrade(id: String) -> void:
	if has_upgrade(id) or not Database.progression.upgrades.has(id):
		return
	_dev_satisfy(Database.progression.upgrades[id].get("requirements", {}))
	_grant_upgrade(id)


func _dev_complete_quest(id: String) -> void:
	# Passos que completam sozinhos no meio do atalho (crescer, coragem) também pagam na hora.
	_dev_instant += 1
	_dev_complete_quest_steps(id)
	_dev_instant -= 1


func _dev_complete_quest_steps(id: String) -> void:
	if progress.claimed_quests.has(id) or not Database.quests.has(id):
		return
	var quest: Dictionary = Database.quests[id]
	if quest.get("kind", "side") == "main":
		for chapter in range(1, int(quest.chapter) + 1):
			for previous in progress.main_quests(chapter):
				if previous == id:
					break
				if not progress.claimed_quests.has(previous):
					_dev_complete_quest(previous)
	elif quest.get("kind", "side") == "line":
		_dev_satisfy(quest.get("requirements", {}))
		for previous in progress.line_quests(str(quest.line)):
			if previous == id:
				break
			_dev_complete_quest(previous)
	else:
		_dev_satisfy(quest.get("requirements", {}))
		for required: String in quest.get("requires", []):
			_dev_complete_quest(required)
	# Cruzamento entre linhas: o passo da outra linha também é concluído.
	for goal: Dictionary in quest.goals:
		if goal.type == "quest":
			_dev_complete_quest(goal.key)
		elif goal.type == "growth" and growth.phase_index() < growth.phase_index(str(goal.key)):
			dev_set_phase(str(goal.key))
		elif goal.type == "stat" and (str(goal.key).begins_with("leash_walk:") or str(goal.key) in ["leash_training", "park_tour", "courage_tour", "growth_tour", "forest_tour", "growth_check"] or str(goal.key).begins_with("photo_open:")):
			# Praça e mata: o atalho DEV também conta o Passear junto que abre a Praça e a trilha.
			progress.stats[str(goal.key)] = maxi(int(progress.stats.get(str(goal.key), 0)), int(goal.get("target", 1)))
		elif goal.type == "stat" and str(goal.key).begins_with("path_"):
			_dev_path(str(goal.key), int(goal.get("target", 1)))
		elif goal.type == "stat" and str(goal.key).begins_with("box_"):
			_dev_box(str(goal.key), int(goal.get("target", 1)))
		elif goal.type == "stat" and (str(goal.key) == "fish_well" or str(goal.key).begins_with("fish_place:")):
			progress.stats[str(goal.key)] = progress.stat(str(goal.key)) + int(goal.get("target", 1))
		elif goal.type == "stat" and str(goal.key).begins_with("lake_"):
			_dev_lake(str(goal.key), int(goal.get("target", 1)))
		elif goal.type == "courage" and courage() < int(goal.get("target", 0)):
			dev_add_courage(int(goal.get("target", 0)) - courage())
	if not progress.claimed_quests.has(id):
		_finish_quest(id, true, true)
		if id == "cart_meet":
			progress.seen["npc_intro:merchant"] = true  # o atalho pulou a conversa: a carroça já abre os pedidos
		_sync_shared_quests(true)



# --- Projetos comunitários (etapa 19) ------------------------------------------------------------
# Contrato estável para a interface das etapas 20–22: consultas puras (`project_*`), erros (`*_error`
# devolvem "" se vale) e ações. Taxa só ao começar; material entregue sai do inventário e vira
# contribuição no mesmo passo; a última entrega conclui e premia (uma vez) sem passo intermediário salvo.

## Projeto existe, tem definição coerente e os requisitos valem (a UI só mostra o que passa aqui ou já começou).
func project_available(id: String) -> bool:
	return Database.project_issue(id) == "" and (projects.entry(id).started or requirement_error(Database.project(id).get("requirements", {})) == "")


func project_started(id: String) -> bool:
	return bool(projects.entry(id).started)


func project_completed(id: String) -> bool:
	return projects.is_completed(id)


## Estágio atual (consulta pura): índice, id da fase, material pedido/entregue/restante e progressos 0..1.
## Obra inteira entregue (aguardando ou já concluída) devolve `done` verdadeiro e fase vazia.
func project_stage(id: String) -> Dictionary:
	var def := Database.project(id)
	if def.is_empty():
		return {}
	var phases: Array = def.get("phases", [])
	var entry := projects.entry(id)
	var index := clampi(int(entry.phase_index), 0, phases.size())
	var total := 0
	var delivered := 0
	for position: int in phases.size():
		var items: Dictionary = phases[position].get("items", {})
		for item: String in items:
			total += int(items[item])
			if position <= index:
				delivered += mini(int(items[item]), projects.given(id, str(phases[position].id), item))
	var stage := {"index": index, "count": phases.size(), "phase": "", "needed": {}, "given": {}, "remaining": {}, "progress": 1.0, "done": index >= phases.size(), "total_progress": float(delivered) / float(maxi(1, total))}
	if index >= phases.size():
		return stage
	var phase: Dictionary = phases[index]
	var needed: Dictionary = phase.get("items", {})
	var given := {}
	var remaining := {}
	var needed_total := 0
	var given_total := 0
	for item: String in needed:
		var have := mini(int(needed[item]), projects.given(id, str(phase.id), item))
		given[item] = have
		remaining[item] = int(needed[item]) - have
		needed_total += int(needed[item])
		given_total += have
	stage["phase"] = str(phase.id)
	stage["needed"] = needed
	stage["given"] = given
	stage["remaining"] = remaining
	stage["progress"] = float(given_total) / float(maxi(1, needed_total))
	return stage


## Desenho da obra no mapa (consulta pura): "" = ainda não existe para o jogador; "ghost" = marcação do
## lugar (nada entregue); senão o `visual_state` da última fase já entregue (obra concluída = o da última).
func project_visual(id: String) -> String:
	if not project_available(id):
		return ""
	var phases: Array = Database.project(id).get("phases", [])
	var done := phases.size() if projects.is_completed(id) else clampi(int(projects.entry(id).phase_index), 0, phases.size())
	if done <= 0:
		return "ghost"
	return str(phases[done - 1].get("visual_state", "ghost"))


## Todas as fases entregues e a conclusão/prêmio ainda por registrar (só acontece numa interrupção: recuperável).
func project_ready(id: String) -> bool:
	var entry := projects.entry(id)
	return bool(entry.started) and bool(project_stage(id).get("done", false)) and not (bool(entry.completed) and bool(entry.completion_rewarded))


func project_error(id: String) -> String:
	if Database.project(id).is_empty():
		return "Projeto desconhecido"
	if Database.project_issue(id) != "":
		return "Obra indisponível"
	var entry := projects.entry(id)
	if bool(entry.completed):
		return "Obra concluída"
	if bool(entry.started):
		return "A obra já começou"
	var reason := requirement_error(Database.project(id).get("requirements", {}))
	if reason != "":
		return reason
	var fee := int(Database.project(id).get("start_coins", 0))
	if coins < fee:
		return "Faltam %d moedas" % (fee - coins)
	return ""


## Começa a obra: valida requisitos e moedas e cobra a taxa numa só passada. Sem taxa por fase.
func start_project(id: String) -> String:
	var error := project_error(id)
	if error != "":
		return error
	coins -= int(Database.project(id).get("start_coins", 0))
	var entry := projects.entry(id)
	entry["started"] = true
	entry["paid_start"] = true
	projects.projects[id] = entry
	_count("project_start")
	_changed()
	return ""


## Quantidade inteira positiva (decimal só se for inteiro, ex. 2.0 vindo de JSON); senão 0.
func _whole_quantity(qty: Variant) -> int:
	if typeof(qty) == TYPE_INT:
		return maxi(0, int(qty))
	if typeof(qty) == TYPE_FLOAT and is_finite(float(qty)) and float(qty) == floorf(float(qty)):
		return maxi(0, int(qty))
	return 0


func project_contribution_error(id: String, item: String, qty: Variant) -> String:
	if Database.project(id).is_empty():
		return "Projeto desconhecido"
	if Database.project_issue(id) != "":
		return "Obra indisponível"
	var entry := projects.entry(id)
	if not bool(entry.started):
		return "Comece a obra primeiro"
	var stage := project_stage(id)
	if bool(entry.completed) or bool(stage.done):
		return "Obra concluída"
	var amount := _whole_quantity(qty)
	if amount <= 0:
		return "Escolha uma quantidade"
	var missing := int(stage.remaining.get(item, 0))
	if missing <= 0:
		return "Esta fase não precisa de " + Database.item_name(item)
	if amount > missing:
		return "Só faltam %d" % missing
	if inventory.count(item) < amount:
		return "Falta %s ×%d" % [Database.item_name(item), amount - inventory.count(item)]
	return ""


## Entrega `qty` de `item` à fase atual. Erro não consome nem avança. Fase completa avança uma vez; a última
## conclui e premia no mesmo passo (recibo se o prêmio não couber; nunca bloqueia a obra).
func contribute_project(id: String, item: String, qty: Variant) -> String:
	var error := project_contribution_error(id, item, qty)
	if error != "":
		return error
	var amount := _whole_quantity(qty)
	var phase_id := str(project_stage(id).phase)
	inventory.remove(item, amount)
	var entry := projects.entry(id)
	var contributions: Dictionary = entry.contributions
	var phase_given: Dictionary = contributions.get(phase_id, {})
	phase_given[item] = int(phase_given.get(item, 0)) + amount
	contributions[phase_id] = phase_given
	entry["contributions"] = contributions
	projects.projects[id] = entry
	_count("project_contribution", amount)
	var events := _advance_project(id)
	_changed()
	_emit_project_events(events)
	return ""


## Avança as fases cheias e conclui a obra se acabou. Devolve os eventos a emitir DEPOIS de salvar.
func _advance_project(id: String) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var phases: Array = Database.project(id).get("phases", [])
	var entry := projects.entry(id)
	var index := clampi(int(entry.phase_index), 0, phases.size())
	while index < phases.size():
		var phase: Dictionary = phases[index]
		var complete := true
		for item: String in phase.get("items", {}):
			if projects.given(id, str(phase.id), item) < int(phase.items[item]):
				complete = false
		if not complete:
			break
		events.append({"kind": "phase", "id": id, "phase": str(phase.id), "index": index})
		index += 1
	entry["phase_index"] = index
	projects.projects[id] = entry
	if index >= phases.size() and bool(entry.started):
		var finished := _finish_project(id)
		if not finished.is_empty():
			events.append({"kind": "completed", "id": id, "result": finished})
	return events


func _emit_project_events(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		if event.kind == "phase":
			Events.project_phase_completed.emit(event.id, event.phase, event.index)
		else:
			Events.project_completed.emit(event.id, event.result)


## Conclusão + prêmio idempotentes: `completed`/`completion_rewarded` e o id `project:<id>` em
## `economy.granted` impedem pagar duas vezes. Devolve {} se já estava tudo registrado.
func _finish_project(id: String) -> Dictionary:
	var entry := projects.entry(id)
	if bool(entry.completed) and bool(entry.completion_rewarded):
		return {}
	var first := not bool(entry.completed)
	var rewards: Dictionary = Database.project(id).get("rewards", {})
	var paid := _grant_automatic("project:" + id, rewards)
	if bool(paid.paid) and int(rewards.get("xp", 0)) > 0:
		_add_player_xp(int(rewards.xp))
	entry = projects.entry(id)
	entry["completed"] = true
	entry["completion_rewarded"] = true
	if first:
		entry["completed_at"] = now()
	projects.projects[id] = entry
	if first:
		_moment_source("project", id)
		_count("projects")
	return paid


## Conclui uma obra cujas fases já estão todas entregues (interrupção). Idempotente: "" se já concluída.
func complete_project(id: String) -> String:
	if Database.project(id).is_empty():
		return "Projeto desconhecido"
	if not project_ready(id):
		return "" if projects.is_completed(id) else "A obra ainda não está pronta"
	var events := _advance_project(id)
	_changed()
	_emit_project_events(events)
	return ""


## Repara obras interrompidas entre a última entrega e o registro do prêmio (e fases cheias sem avanço).
## Roda ao carregar e no tick de 1 s; devolve se mudou algo. Projeto fora do catálogo é preservado intacto.
func _recover_projects() -> bool:
	var changed := false
	var events: Array[Dictionary] = []
	for id: String in projects.projects.keys():
		if Database.project_issue(id) != "" or not bool(projects.entry(id).started):
			continue
		var before: Dictionary = projects.entry(id).duplicate(true)
		events.append_array(_advance_project(id))
		if projects.entry(id) != before:
			changed = true
	_emit_project_events(events)
	return changed


func project_use_error(id: String) -> String:
	if Database.project(id).is_empty():
		return "Projeto desconhecido"
	if not projects.is_completed(id):
		return "A obra ainda não terminou"
	if walking():
		return away_text()
	if dog.sleeping:
		return "Tiro está dormindo"
	return ""


## Usar a obra pronta. Primeira vez: `used_once` + contador `project_use:<id>`; repetir só repete o visual
## (sem moedas, XP, afeto nem necessidades). A UI chama quando a reação do Tiro realmente começa.
func use_project(id: String) -> String:
	var error := project_use_error(id)
	if error != "":
		return error
	var entry := projects.entry(id)
	var first := not bool(entry.used_once)
	if first:
		entry["used_once"] = true
		projects.projects[id] = entry
		_count("project_use:" + id)
		_changed()
	_album_event("project_used", {"world": str(Database.project(id).get("world", album_world)), "object": id})
	_changed()
	Events.project_used.emit(id, first)
	return ""

## Encontro repetível depois da obra (`gathering` no projeto): intervalo mínimo desde a última conclusão,
## material da definição e XP pequeno. Sem afeto, moedas nem material de ampliação.
func meeting_def(id: String) -> Dictionary:
	return Database.project(id).get("gathering", {})


## Quando o encontro pode acontecer (Unix); 0 = a qualquer momento.
func meeting_ready_at(id: String) -> float:
	var def := meeting_def(id)
	if def.is_empty() or not projects.is_completed(id):
		return 0.0
	return projects.last_done_at(id) + float(def.get("hours", 24)) * 3600.0


func meeting_error(id: String) -> String:
	var def := meeting_def(id)
	if def.is_empty():
		return "Esta obra não tem encontro"
	if Database.project_issue(id) != "":
		return "Obra indisponível"
	if not projects.is_completed(id):
		return "A obra ainda não terminou"
	if walking():
		return away_text()
	if dog.sleeping:
		return "Tiro está dormindo"
	var wait := meeting_ready_at(id) - now()
	if wait > 0.0:
		return "Disponível em " + TimeText.short(int(ceil(wait)))
	for item: String in def.items:
		var missing := int(def.items[item]) - inventory.count(item)
		if missing > 0:
			return "Falta %s ×%d" % [Database.item_name(item), missing]
	return ""


## Confirma um ciclo: valida tudo antes, consome o material e registra o ciclo e o prêmio (id estável por
## ciclo em `economy.granted`) no mesmo passo salvo. Erro não consome nada.
func gather_project(id: String) -> String:
	var error := meeting_error(id)
	if error != "":
		return error
	var def := meeting_def(id)
	for item: String in def.items:
		inventory.remove(item, int(def.items[item]))
	var entry := projects.entry(id)
	var cycle := projects.cycle_count(id) + 1
	var cycles: Dictionary = entry.cycles
	cycles[str(cycle)] = {"at": now()}
	entry["cycles"] = cycles
	projects.projects[id] = entry
	var rewards: Dictionary = def.get("rewards", {})
	var paid := _grant_automatic("project_gather:%s:%d" % [id, cycle], rewards)
	if bool(paid.paid) and int(rewards.get("xp", 0)) > 0:
		_add_player_xp(int(rewards.xp))
	_count("project_gather")
	_count("project_gather:" + id)
	_changed()
	_album_event("project_gathered")
	Events.project_gathered.emit(id, cycle)
	return ""

# --- Crescimento do Tiro ---------------------------------------------------

## Requisitos pertencem à fase de destino; contadores têm a base da fase atual.
## Aparência única para todas as telas; consulta pura, inclusive a pelagem dinâmica do Mocinho.
func dog_look() -> Dictionary:
	var phase: Dictionary = Database.growth.phases[maxi(0, growth.phase_index())]
	var body := str(phase.body)
	var art: Dictionary = DogArt.body(body)
	var coat := float(phase.coat)
	if growth.phase == "young":
		var total := 0.0
		for id: String in ["brave", "smart", "coat"]:
			total += minf(1.0, float(growth.phase_moments.get(id, 0)) / maxf(1.0, growth.phase_need(id)))
		coat = 0.3 + 0.4 * total / 3.0
	return {"body": body, "dir_pet": art.home.clips, "dir_world": art.map.sprites,
		"portrait": DogArt.head(), "idle_front": DogArt.front(), "coat": coat,
		"clip_fallback": art.home.clip_fallback, "sheen": silk_sheen()}


## Brilho da Pelagem de seda (0 sem seda); só existe no adulto.
func silk_sheen() -> float:
	if growth.phase != "adult" or growth.silk <= 0:
		return 0.0
	return float(Database.growth.silk.levels[growth.silk - 1].sheen)


## Próximo nível da seda com requisitos (n/m) e se já dá para pedir "Mais brilho!". Consulta pura.
func silk_info() -> Dictionary:
	var levels: Array = Database.growth.get("silk", {}).get("levels", [])
	var adult: bool = growth.phase == "adult"
	var result := {"level": growth.silk, "max": levels.size(), "adult": adult, "next": {}, "requirements": [], "ready": false}
	if not adult or growth.silk >= levels.size():
		return result
	var def: Dictionary = levels[growth.silk]
	var rows: Array[Dictionary] = [
		{"id": "coat", "label": "Momentos de Pelagem", "have": int(growth.moments.get("coat", 0)), "need": int(def.coat)},
		{"id": "brush_days", "label": "Escovar em dias diferentes", "have": growth.brush_days.size(), "need": int(def.brush_days)},
		{"id": "shampoo", "label": "Banho com xampu", "have": progress.stat("shampoo_bath"), "need": int(def.shampoo)}]
	var ready := true
	for row: Dictionary in rows:
		row["done"] = int(row.have) >= int(row.need)
		ready = ready and bool(row.done)
	result["next"] = def
	result["requirements"] = rows
	result["ready"] = ready
	return result


func silk_error() -> String:
	var info := silk_info()
	if not info.adult:
		return "Só depois de adulto"
	if info.next.is_empty():
		return "A pelagem já está de seda"
	for row: Dictionary in info.requirements:
		if not row.done:
			return "Falta: " + str(row.label)
	return ""


func brighten() -> String:
	var reason := silk_error()
	if reason != "":
		return reason
	var def: Dictionary = silk_info().next
	growth.silk += 1
	_grant_automatic("silk:" + str(def.id), def.get("rewards", {}))
	_diary("silk", str(def.name), "silk:" + str(def.id))
	_changed()
	Events.silk_up.emit(growth.silk)
	return ""


func growth_info() -> Dictionary:
	var index := growth.phase_index()
	var phases: Array = Database.growth.get("phases", [])
	var next: Dictionary = phases[index + 1] if index >= 0 and index + 1 < phases.size() else {}
	var rows: Array[Dictionary] = []
	var ready := not next.is_empty()
	for req: Dictionary in next.get("requirements", []):
		if req.has("hook") and not growth_hook_live(str(req.hook)):
			continue
		var row := req.duplicate(true)
		row["label"] = _growth_label(req)
		row["need"] = int(req.get("qty", 1))
		row["have"] = _growth_have(req, str(next.id))
		row["done"] = bool(growth.done.get(str(next.id), {}).get(str(req.id), false)) or int(row.have) >= int(row.need)
		if str(req.type) == "dish_types":
			# Quais tipos ainda faltam: a tela diz o nome ("Falta um mingau").
			var eaten := _phase_dish_types(req)
			row["missing"] = (req.type_pool as Array).filter(func(type: String) -> bool: return type not in eaten)
		ready = ready and bool(row.done)
		rows.append(row)
	var pillars := {}
	for id: String in Database.growth.get("pillars", {}):
		pillars[id] = {"have": int(growth.phase_moments.get(id, 0)), "need": growth.phase_need(id), "total": int(growth.moments.get(id, 0)), "title": str(Database.growth.pillars[id].name), "icon": str(Database.growth.pillars[id].icon)}
	var catalog: Array[Dictionary] = []
	for i in phases.size():
		var phase: Dictionary = phases[i].duplicate(true)
		phase["art"] = DogArt.body(str(phase.body)).home.duplicate(true)
		phase["visited"] = i <= index
		phase["at"] = float(growth.ceremonies.get(str(phase.id), {}).get("at", 0.0))
		if i == index: phase["at"] = growth.phase_since
		catalog.append(phase)
	return {"phase": growth.phase, "current": catalog[index], "phases": catalog,
		"next": catalog[index + 1] if not next.is_empty() else {}, "requirements": rows, "pillars": pillars, "ready": ready}


func _growth_label(req: Dictionary) -> String:
	if req.has("label"): return str(req.label)
	match str(req.type):
		"moments": return str(Database.growth.pillars[req.pillar].name)
		"owned": return str(Database.progression.upgrades[req.upgrade].name)
		"feed":
			if req.item == "any": return "Dar comida"
			if req.item == "favorite": return "Comer " + Database.item_name(favorite_food()) if favorite_found() else "Descubra a favorita"
			return "Comer " + Database.item_name(str(req.item))
		"deliver": return Database.item_name(str(req.item))
		"quest": return str(Database.quests[req.quest].name)
		"project": return str(Database.project(str(req.project)).name)
		"collection": return str(Database.collections[req.collection].name)
		"stat": return str(Database.progression.settings.stat_labels.get(str(req.counter), "Passeios" if req.counter == "walk" else req.counter))
	return str(req.id)


## Gancho de um sistema que ainda vai chegar (`growth.json → hooks`): sem `live`, o requisito não aparece.
func growth_hook_live(hook: String) -> bool:
	return bool(Database.growth.get("hooks", {}).get(hook, {}).get("live", true))


## Nível do truque (0 = nenhum) pelos acertos contados em `trick:<id>` (limiares em `growth.json → trick_levels`).
## A Aula do Tiro (E07) passa a contar os acertos nesse mesmo contador.
func trick_level(id: String) -> int:
	var total := progress.stat("trick:" + id)
	var level := 0
	var thresholds: Array = Database.growth.get("trick_levels", {}).get("thresholds", [3, 8, 15])
	for i in thresholds.size():
		if total >= int(thresholds[i]):
			level = i + 1
	return level


## Onde o truque está e o que falta para subir: {level, top, have, need, left}. `have`/`need` em estrelas da aula.
func trick_progress(id: String) -> Dictionary:
	var thresholds: Array = Database.growth.trick_levels.thresholds
	var level := trick_level(id)
	var top := level >= thresholds.size()
	var need := int(thresholds[mini(level, thresholds.size() - 1)])
	var have := mini(progress.stat("trick:" + id), need)
	return {"level": level, "top": top, "have": have, "need": need, "left": need - have}


## Prato que o item representa (`{key, type, ingredients}`); `{}` se não é prato (ração, Gororoba, ingredientes).
## O prato do motor e a receita fixa de mesmos ingredientes têm a MESMA chave.
func dish_of_item(item_id: String) -> Dictionary:
	if item_id.begins_with(DishRules.PREFIX):
		var info := DishRules.parse(item_id)
		if info.is_empty():
			return {}
		return {"key": DishRules.key_of(str(info.type), info.ingredients), "type": str(info.type), "ingredients": info.ingredients}
	for recipe_id: String in Database.recipes:
		var recipe: Dictionary = Database.recipes[recipe_id]
		if str(recipe.get("dish_type", "")) == "" or Database.recipe_output(recipe) != item_id:
			continue
		var ingredients: Array[String] = []
		for input: Variant in recipe.get("inputs", {}):
			var ingredient_id := DishRules.ingredient_of_item(str(input))
			if ingredient_id == "":
				ingredients.clear()
				break
			ingredients.append(ingredient_id)
		var key := DishRules.key_of(str(recipe.dish_type), ingredients) if not ingredients.is_empty() else "recipe:" + recipe_id
		return {"key": key, "type": str(recipe.dish_type), "ingredients": DishRules.canon(ingredients)}
	return {}


func _dish_in_group(ingredients: Array, group: Dictionary) -> bool:
	for ingredient_id: Variant in ingredients:
		if group.has("ingredient") and DishRules.matches_key(str(ingredient_id), str(group.ingredient)):
			return true
		if group.has("category") and str(DishRules.ingredient(str(ingredient_id)).get("category", "")) == str(group.category):
			return true
	return false


## Tipos diferentes (dentro do `type_pool` do requisito) entre os pratos comidos na fase.
func _phase_dish_types(req: Dictionary) -> Array[String]:
	var types: Array[String] = []
	var pool: Array = req.get("type_pool", [])
	for key: String in growth.phase_dishes:
		var type := str(growth.phase_dishes[key].get("type", ""))
		if (pool.is_empty() or type in pool) and type not in types:
			types.append(type)
	return types


## Prato comido (chamado pelo `feed`): conta uma vez por fase, avisa o progresso e liga o prato-chave à missão.
func _note_fed_dish(item_id: String) -> void:
	var dish := dish_of_item(item_id)
	if dish.is_empty():
		return
	var key := str(dish.key)
	_count_dish_use("feed", str(dish.type), dish.ingredients)
	_note_book_taste(dish, item_id)
	if not growth.phase_dishes.has(key):
		growth.phase_dishes[key] = {"type": dish.type, "ingredients": dish.ingredients, "meal": DishRules.is_meal(str(dish.type))}
	_link_key_quests(dish, item_id, "feed")



## Fazer já cumpre a missão, mas crescer pede que ele prove: lembra uma vez por ingrediente, sem virar obrigação.
func _offer_key_dish(group_id: String, dish: Dictionary) -> void:
	if not DishRules.is_meal(str(dish.type)) or progress.seen.has("key_dish:" + group_id):
		return
	for row: Dictionary in growth_info().requirements:
		if str(row.type) == "dish_key" and str(row.group) == group_id and not row.done:
			progress.seen["key_dish:" + group_id] = true
			Events.key_dish_ready.emit(group_id)
			return


## O prato-chave e a missão são a mesma coisa: um prato com peixe vale também como a papinha de peixe da missão.
## `event` = "feed" (comeu) ou "produce" (recolheu). Só refeições.
func _link_key_quests(dish: Dictionary, item_id: String, event: String) -> void:
	if dish.is_empty():
		return
	# Missão "fazer um prato com ovo": qualquer prato com o ingrediente vale, e fazer já basta.
	for group_id: String in Database.growth.get("key_groups", {}):
		if _dish_in_group(dish.ingredients, Database.growth.key_groups[group_id]):
			_count("dish_made:" + group_id)
			if event == "produce":
				_offer_key_dish(group_id, dish)
	if not DishRules.is_meal(str(dish.type)):
		return
	for group_id: String in Database.growth.get("key_groups", {}):
		var group: Dictionary = Database.growth.key_groups[group_id]
		var quest_item := str(group.get("quest_item", ""))
		if quest_item != "" and quest_item != item_id and _dish_in_group(dish.ingredients, group):
			_count(event + ":" + quest_item)


## Grupos dos pratos-chave (ovo, fruta, peixe) que o próximo crescimento ainda pede.
func growth_pending_groups() -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	for row: Dictionary in growth_info().requirements:
		if str(row.type) == "dish_key" and not bool(row.done):
			groups.append(Database.growth.get("key_groups", {}).get(str(row.group), {}))
	return groups


## A refeição (tipo + ingredientes) serve a algum dos grupos pendentes (`growth_pending_groups`).
func dish_serves_groups(type_id: String, ingredients: Array, groups: Array[Dictionary]) -> bool:
	if groups.is_empty() or not DishRules.is_meal(type_id):
		return false
	for group: Dictionary in groups:
		if _dish_in_group(ingredients, group):
			return true
	return false


## Resumo congelado na cerimônia: o que a fase teve (dias, pratos, brincadeiras, truques).
func growth_summary() -> Dictionary:
	var result := {}
	for def: Dictionary in Database.growth.get("week_summary", []):
		var id := str(def.id)
		if id == "dishes":
			result[id] = growth.phase_dishes.size()
		else:
			var key := str(def.counter)
			# As patinhas contam desde o dia da chegada (requisito `total` do Dentinhos): o resumo mostra o mesmo número.
			var base := 0 if key == "well_fed_day" else int(growth.phase_stats.get(key, 0))
			result[id] = maxi(0, progress.stat(key) - base)
	return result


func _growth_have(req: Dictionary, target: String) -> int:
	match str(req.get("type", "")):
		"given": return 1
		"dishes": return growth.phase_dishes.size()
		"dish_types": return _phase_dish_types(req).size()
		"dish_stars":
			var starred := 0
			for key: String in week.dishes:
				if int(week.dishes[key].get("stars", 1)) >= int(req.get("stars", 2)):
					starred += 1
			return starred
		"invented_dish": return dishes_known_count()
		"dish_key":
			var group: Dictionary = Database.growth.get("key_groups", {}).get(str(req.group), {})
			var served := 0
			for key: String in growth.phase_dishes:
				var entry: Dictionary = growth.phase_dishes[key]
				if bool(entry.get("meal", false)) and _dish_in_group(entry.get("ingredients", []), group):
					served += 1
			return served
		"trick_level": return trick_level(str(req.trick))
		"courage": return courage()
		"friends": return friends_with_hearts(int(req.get("hearts", 1)))
		"owned": return int(has_upgrade(str(req.upgrade)))
		"quest": return int(progress.claimed_quests.has(str(req.quest)))
		"project": return int(projects.is_completed(str(req.project)))
		"collection": return int(progress.collection.has(str(req.collection)))
		"deliver": return int(growth.delivered.get(target, {}).get(str(req.item), 0))
		"moments": return int(growth.phase_moments.get(str(req.pillar), 0))
		"feed", "stat":
			var key := str(req.get("counter", ""))
			if str(req.type) == "feed":
				key = "feed" if str(req.item) == "any" else "feed:" + (favorite_food() if str(req.item) == "favorite" else str(req.item))
			return maxi(0, progress.stat(key) - (0 if req.get("total", false) else int(growth.phase_stats.get(key, 0))))
	return 0


## Chamado nas mutações, nunca nas consultas. Um requisito visto cumprido fica definitivo.
func _sync_growth() -> void:
	_sync_meal_body()
	var info := growth_info()
	if info.next.is_empty():
		return
	var target := str(info.next.id)
	if not growth.done.has(target):
		growth.done[target] = {}
	var was_ready := true
	for row: Dictionary in info.requirements:
		was_ready = was_ready and bool(growth.done[target].get(str(row.id), false))
		if row.done and not growth.done[target].get(str(row.id), false):
			growth.done[target][str(row.id)] = true
			Events.growth_requirement_done.emit(target, str(row.id))
	if info.ready and not was_ready:
		Events.growth_ready.emit(target)


## Refeições e Corpo formam uma única tarefa. Completar as porções garante o patamar,
## sem moeda ou prêmio repetido ao recarregar.
func _sync_meal_body() -> void:
	var index := growth.phase_index() + 1
	if index <= 0 or index >= Database.growth.phases.size(): return
	var phase: Dictionary = Database.growth.phases[index]
	var receipt := "meal_body:" + str(phase.id)
	if growth.firsts.has(receipt): return
	for req: Dictionary in phase.requirements:
		if req.type != "feed" or not req.has("body_level"): continue
		var complete := bool(growth.done.get(str(phase.id), {}).get(str(req.id), false)) or _growth_have(req, str(phase.id)) >= int(req.qty)
		if not complete: return
		growth.firsts[receipt] = true
		growth.body_level = maxi(growth.body_level, int(req.body_level))


func grow_error() -> String:
	var info := growth_info()
	if info.next.is_empty():
		return "O Tiro já cresceu tudo"
	for row: Dictionary in info.requirements:
		if not row.done:
			return "Falta: " + str(row.get("label", row.id))
	return week_growth_error(str(info.next.id))


func grow() -> String:
	var reason := grow_error()
	if reason != "":
		return reason
	_sync_growth()
	var next: Dictionary = growth_info().next
	var target := str(next.id)
	# Mesmo um clique repetido não cresce duas vezes com os mesmos requisitos.
	if growth.ceremonies.has(target):
		return "Já cresceu"
	growth.ceremonies[target] = {"at": now(), "seen": false, "before": growth.phase, "before_coat": dog_look().coat,
		"delivered": growth.delivered.get(target, {}).duplicate(true), "summary": growth_summary()}
	if dog.sleeping and target in ["young", "adult"]:
		growth.pending_reveal = target
	growth.phase = target
	growth.phase_since = now()
	growth.phase_stats = progress.stats.duplicate(true)
	growth.phase_moments.clear()
	growth.phase_dishes.clear()
	_grant_automatic("growth:" + target, next.get("rewards", {}))
	growth.ceremonies[target]["after_coat"] = dog_look().coat
	_diary("grew", str(next.name), "growth:" + target)
	_album_event("grew", {"grew_to": target})
	_changed()
	Events.grew.emit(target)
	return ""


## Recibo confirmado apenas ao fechar o cartão: fechar o jogo durante a cena retoma uma única revelação.
func acknowledge_growth(phase: String) -> void:
	if not growth.ceremonies.has(phase): return
	growth.ceremonies[phase]["seen"] = true
	if growth.pending_reveal == phase: growth.pending_reveal = ""
	_changed()


func reveal_sleeping_growth() -> void:
	if growth.pending_reveal == "": return
	growth.pending_reveal = ""
	_changed()


func mark_growth_ready_seen() -> void:
	var info := growth_info()
	if info.ready:
		growth.ready_seen = str(info.next.id)
		_changed()


## Itens que o crescimento pede AGORA e que já estão na mão (mesma conta de `deliver_growth_error`, sem montar o
## `growth_info` inteiro): na ordem dos requisitos, sem repetir. Consulta pura e barata.
func deliverable_gifts() -> Array[String]:
	var result: Array[String] = []
	var phases: Array = Database.growth.get("phases", [])
	var index := growth.phase_index()
	if index < 0 or index + 1 >= phases.size():
		return result
	var next: Dictionary = phases[index + 1]
	var target := str(next.id)
	for req: Dictionary in next.get("requirements", []):
		if str(req.get("type", "")) != "deliver":
			continue
		if req.has("hook") and not growth_hook_live(str(req.hook)):
			continue
		var item := str(req.item)
		if item in result or inventory.count(item) <= 0:
			continue
		var have := _growth_have(req, target)
		if bool(growth.done.get(target, {}).get(str(req.id), false)) or have >= int(req.get("qty", 1)):
			continue
		result.append(item)
	return result


func deliver_growth_error(item: String) -> String:
	for row: Dictionary in growth_info().requirements:
		if str(row.type) == "deliver" and str(row.item) == item:
			if row.done:
				return "Já entregue"
			return "" if inventory.count(item) > 0 else "Falta " + Database.item_name(item)
	return "O Tiro não precisa disso para crescer"


func deliver_growth(item: String) -> String:
	var reason := deliver_growth_error(item)
	if reason != "":
		return reason
	# A entrega inteira é uma chamada só (a coragem da coleira já roda um `_changed`): `_just_completed` junta tudo.
	_just_completed.clear()
	_changed_depth += 1
	var info := growth_info()
	var target := str(info.next.id)
	if not growth.delivered.has(target):
		growth.delivered[target] = {}
	for row: Dictionary in info.requirements:
		if str(row.type) == "deliver" and str(row.item) == item:
			var amount := mini(inventory.count(item), int(row.need) - int(row.have))
			inventory.remove(item, amount)
			growth.delivered[target][item] = int(row.have) + amount
			_tell("give:" + item)
			break
	if item == "first_leash":
		_gain_courage("first_leash")  # pôr a coleira já é coragem: o capítulo 12 fecha mesmo para quem pula o passeio
	_changed()
	_changed_depth -= 1
	_take_given_prizes(item)
	return ""


## Dar já é o toque: o passo que pedia este presente e completou agora sai da fila na mesma chamada.
func _take_given_prizes(item: String) -> void:
	var ids: Array = []
	for id: String in _just_completed:
		var goals: Array = (Database.quests[id].goals as Array).duplicate()
		for alias: String in Database.quests:
			if str(Database.quests[alias].get("shared_with", "")) == id:
				goals.append_array(Database.quests[alias].goals)
		if prize_waiting("quest:" + id) and goals.any(func(goal: Dictionary) -> bool: return goal.type == "week_delivered" and goal.key == item):
			ids.append("quest:" + id)
	if not ids.is_empty():
		take_prizes(ids)


# --- Álbum de recordações (etapa 13) -----------------------------------------------

## Único avaliador do álbum: as ações do jogo avisam o evento e as fotos cujas condições valem são tiradas.
## Foto tirada uma vez (`album.photos[id]`); devolve os ids novos. Quem chama grava (`_changed`) depois.
func _album_event(event: String, ctx: Dictionary = {}) -> Array[String]:
	var taken: Array[String] = []
	if not Database.album.has("photos"):
		return taken
	var at := now()
	ctx = ctx.duplicate()
	if not ctx.has("world"): ctx["world"] = album_world
	ctx["dog_world"] = "" if walking() else album_world
	if not ctx.has("spot"): ctx["spot"] = album_sleep_spot if album_sleep_spot != "" else default_sleep_spot()
	if event == "album_opened" and album.has_photo(str(ctx.get("photo", ""))) and friend_hearts("pipoca") >= 1 and not album.has_photo("s_photobomb"):
		album.photobomb_pity += 1
		var chance: Dictionary = Database.photo("s_photobomb").get("when", {}).get("chance", {})
		ctx["photobomb"] = album.photobomb_pity >= int(chance.get("pity", 8)) or randi_range(1, maxi(1, int(chance.get("one_in", 8)))) == 1
	album.note(event, at)
	var active: Array = Database.album.get("active_sections", [])
	for entry: Dictionary in Database.album.photos:
		var id := str(entry.id)
		if str(entry.section) not in active:
			continue
		var owned := album.has_photo(id)
		if owned and not photo_can_retake(id): continue
		if event == "app_opened" and str(entry.section) == "sleep" and not dog.sleeping: continue
		if AlbumRules.matches(entry, event, ctx, at):
			if owned:
				_seal_photo(id)
			else:
				_take_photo(id)
				taken.append(id)
	return taken


## Tira a foto pela primeira vez: a carta chega FECHADA (sem nível) e só ganha nível ao abrir.
func _take_photo(id: String) -> void:
	var at := now()
	album.photos[id] = {"at": at, "phase": growth.phase, "coat": dog_look().coat, "seen": false, "equipped": progress.equipped.duplicate(),
		"rarity": 0, "variants": [], "shown": 0, "rolls": 0, "rerolls": 0, "best_at": 0.0, "rolled_at": 0.0,
		"sealed": 1, "sealed_at": at, "upgrades": 0, "opened_at": 0.0}
	_diary("photo", str(Database.photo(id).get("title", id)), "photo:" + id)
	_count("photos")
	Events.photo_taken.emit(id)


## Retomada natural de uma foto repetível: mais uma carta fechada esperando para abrir.
func _seal_photo(id: String) -> void:
	var entry: Dictionary = album.photos[id]
	entry["sealed"] = int(entry.get("sealed", 0)) + 1
	entry["sealed_at"] = now()
	Events.photo_sealed.emit(id)


# --- Cartas das fotos (Fotos do Tiro, etapa 01) ------------------------------------------

## Regras das cartas em `album.json → cards`.
func _cards() -> Dictionary:
	return Database.album.get("cards", {})


func album_rarity_def(level: int) -> Dictionary:
	for def: Dictionary in _cards().get("levels", []):
		if int(def.get("level", 0)) == level:
			return def.duplicate()
	return {}


## Melhor nível da foto (1..4); 0 se a carta nunca foi aberta.
func photo_rarity(id: String) -> int:
	return int(album.photos.get(id, {}).get("rarity", 0))


## Cartas fechadas esperando para abrir.
func photo_sealed(id: String) -> int:
	return int(album.photos.get(id, {}).get("sealed", 0))


func _sealed_photo_count(ids: Array[String]) -> int:
	var count := 0
	for id in ids: count += photo_sealed(id)
	return count


func sealed_photos() -> Array[String]:
	var result: Array[String] = []
	for id: String in album.photos:
		if photo_sealed(id) > 0: result.append(id)
	return result


## Quantas fotos têm cada raridade (melhor versão): {1: n, 2: n, 3: n, 4: n}.
func rarity_counts() -> Dictionary:
	var counts := {1: 0, 2: 0, 3: 0, 4: 0}
	for id: String in album.photos:
		var level := photo_rarity(id)
		if counts.has(level): counts[level] += 1
	return counts


## Versões (níveis) já obtidas da foto, em ordem.
func photo_variants(id: String) -> Array:
	return (album.photos.get(id, {}).get("variants", []) as Array).duplicate()


func photo_styles_complete(id: String) -> bool:
	return album.has_photo(id) and photo_variants(id).size() >= (_cards().get("levels", []) as Array).size()


func styles_complete_count() -> int:
	var total := 0
	for id: String in album.photos:
		if photo_styles_complete(id): total += 1
	return total


## Versão mostrada (a escolhida, ou a melhor).
func photo_shown_rarity(id: String) -> int:
	var entry: Dictionary = album.photos.get(id, {})
	var shown := int(entry.get("shown", 0))
	return shown if shown > 0 and shown in entry.get("variants", []) else int(entry.get("rarity", 0))


func set_photo_variant_error(id: String, level: int) -> String:
	if not album.has_photo(id): return "Você ainda não tem essa foto"
	if level not in album.photos[id].get("variants", []): return "Você ainda não tem essa versão"
	return ""


func set_photo_variant(id: String, level: int) -> String:
	var error := set_photo_variant_error(id, level)
	if error != "": return error
	album.photos[id]["shown"] = 0 if level == photo_rarity(id) else level
	_changed()
	return ""


## Foto de momento repetível, já aberta, fora do tempo de espera e ainda com versões por conseguir.
func photo_can_retake(id: String) -> bool:
	if not album.has_photo(id) or not bool(Database.photo(id).get("repeatable", false)):
		return false
	var entry: Dictionary = album.photos[id]
	if float(entry.get("opened_at", 0.0)) <= 0.0 or photo_styles_complete(id): return false
	var hours := float(Database.photo(id).get("repeat_cooldown_hours", _cards().get("repeat_cooldown_hours", 20)))
	var last := maxf(float(entry.get("rolled_at", 0.0)), float(entry.get("sealed_at", 0.0)))
	return now() - last >= hours * 3600.0


## Sorteia o nível com semente salva, tabela da seção (ou da foto) e garantias.
func _roll_rarity(id: String) -> int:
	var data := _cards()
	var photo := Database.photo(id)
	var table: Dictionary = photo.get("rarity_weights", data.get("section_weights", {}).get(str(photo.get("section", "")), {}))
	var entries: Array = []
	for def: Dictionary in data.get("levels", []):
		var weight := float(table.get(str(int(def.level)), def.get("weight", 1)))
		entries.append({"level": int(def.level), "weight": weight})
	if entries.is_empty(): return 1
	if album.rarity_seed == 0: album.rarity_seed = (randi() & 0x7fffffff) | 1
	album.rarity_seed = (album.rarity_seed * 1103515245 + 12345) & 0x7fffffff
	var level := int(Loot.pick_weighted(entries, album.rarity_seed ^ hash(id)).get("level", 1))
	var pity: Dictionary = data.get("pity", {})
	if album.pity_holo >= int(pity.get("holo", 30)):
		level = 4
	elif album.pity_rare >= int(pity.get("rare_plus", 10)):
		level = maxi(level, 3)
	album.pity_rare = 0 if level >= 3 else album.pity_rare + 1
	album.pity_holo = 0 if level >= 4 else album.pity_holo + 1
	return level


## Aplica um nível a uma foto que existe: soma a versão e só sobe o melhor. `draw` = veio de um sorteio
## (abrir/tentar a sorte); Melhorar não é sorteio. `kind`: open, reroll, upgrade ou tutorial.
func _apply_photo_roll(id: String, level: int, kind: String, draw: bool = true, action: String = "") -> Dictionary:
	var entry: Dictionary = album.photos[id]
	var previous := int(entry.get("rarity", 0))
	var first := float(entry.get("opened_at", 0.0)) <= 0.0
	var variants: Array = entry.get("variants", [])
	var is_new := level not in variants
	if is_new:
		variants.append(level)
		variants.sort()
		if level == 4: _count("photo_holo")
	# Tirar uma raridade destrava também todas as versões abaixo dela.
	for lower in range(1, level):
		if lower not in variants: variants.append(lower)
	variants.sort()
	entry["variants"] = variants
	if draw:
		entry["rolls"] = int(entry.get("rolls", 0)) + 1
		entry["rolled_at"] = now()
	if first: entry["opened_at"] = now()
	var improved := level > previous
	if improved:
		entry["rarity"] = level
		entry["best_at"] = now()
	var result := {"rarity": maxi(level, previous), "previous": previous, "new_photo": first, "improved": improved,
		"new_variant": is_new, "rolled": level, "kind": kind, "action": action if action != "" else kind}
	Events.photo_rolled.emit(id, result)
	_check_album_rewards()
	_changed()
	return result


## Nível forçado pelo tutorial da carta (0 = nenhum). Só vale com o tutorial ativo, na foto da chegada
## e no passo da ação; nunca mexe nas garantias nem cobra. É o único caminho que força um nível.
func _tutorial_level(id: String, action: String) -> int:
	var config: Dictionary = _cards().get("tutorial", {})
	var forced: Array = config.get("forced", [])
	if id != str(config.get("photo", "")) or forced.is_empty():
		return 0
	if action == "open":
		return int(forced[0]) if not album_tutorial_done() and album_tutorial_step() > 0 else 0
	# A aula das estrelas: um Melhorar e uma Sorte de presente, nesta ordem, uma vez cada.
	if not album_stars_pending(): return 0
	var improved := bool(album.tutorial.get("gift_upgrade", false))
	return photo_rarity(id) + 1 if (action == "upgrade" and not improved) or (action == "reroll" and improved) else 0


## A foto da aula do Álbum (a da chegada).
func album_lesson_photo() -> String:
	return str(_cards().get("tutorial", {}).get("photo", ""))


## O Álbum já foi apresentado? Existe quando a história chega na missão da foto (`lais_photo`).
func album_available() -> bool:
	if photo_count() == 0: return false
	if progress.stat("arrival_box") == 0: return true
	return progress.claimed_quests.has("lais_photo") or progress.quest_unlocked("lais_photo")


## As outras fotos só se revelam depois da aula. Quem já abriu uma foto, já recebeu a missão ou nem tem a foto da aula
## nunca fica preso.
func album_unlocked() -> bool:
	var lesson := album_lesson_photo()
	if album_tutorial_done() or not album.has_photo(lesson) or progress.claimed_quests.has("lais_photo"): return true
	for id: String in album.photos:
		if id != lesson and photo_rarity(id) > 0: return true
	return false


func open_photo_card_error(id: String) -> String:
	if not album.has_photo(id): return "Você ainda não tem essa foto"
	if photo_sealed(id) <= 0: return "Essa foto já está revelada"
	if not album_unlocked() and (id != album_lesson_photo() or not album_available()): return "A Laís vai mostrar o Álbum"
	return ""


## Abrir: gasta uma carta fechada e sorteia o nível (ou o nível do tutorial).
func open_photo_card(id: String) -> String:
	var error := open_photo_card_error(id)
	if error != "": return error
	# Abrir a carta da chegada antes de o tutorial começar também conta como o passo 1.
	if id == album_lesson_photo() and not album_tutorial_done() and album_tutorial_step() == 0:
		advance_album_tutorial(1)
	var forced := _tutorial_level(id, "open")
	var level := forced if forced > 0 else _roll_rarity(id)
	album.photos[id]["sealed"] = photo_sealed(id) - 1
	_count("photo_opens")
	_count("photo_open:" + id)  # passos da história pedem uma foto em particular (ex.: a do primeiro passeio)
	_apply_photo_roll(id, level, "tutorial" if forced > 0 else "open", true, "open")
	return ""


## Custo de "Tentar a sorte": só moedas, sobe a cada tentativa daquela foto até o teto (`cards.reroll`).
func reroll_cost(id: String) -> Dictionary:
	var data: Dictionary = _cards().get("reroll", {})
	var step := int(album.photos.get(id, {}).get("rerolls", 0))
	var coins := int(data.get("coins", 0)) + int(data.get("coins_step", 0)) * step
	return {"coins": mini(coins, int(data.get("coins_max", coins))), "items": {}}


func reroll_photo_error(id: String) -> String:
	if not album.has_photo(id): return "Você ainda não tem essa foto"
	if photo_rarity(id) <= 0: return "Revele a foto primeiro"
	if photo_styles_complete(id): return "Essa foto já tem todas as versões"
	if photo_luck_free(id): return ""
	var cost := reroll_cost(id)
	return transaction_error(cost.items, {}, int(cost.coins))


## A primeira Sorte da foto da chegada é presente da Laís (logo depois do Melhorar de presente).
func photo_luck_free(id: String) -> bool:
	return _tutorial_level(id, "reroll") > 0


## Tentar a sorte: paga moedas e sorteia outra versão (mesmas chances e garantias).
func reroll_photo(id: String) -> String:
	var error := reroll_photo_error(id)
	if error != "": return error
	var forced := _tutorial_level(id, "reroll")
	if forced > 0:
		_count("photo_rerolls")
		_apply_photo_roll(id, forced, "tutorial", false, "reroll")
		return ""
	coins -= int(reroll_cost(id).coins)
	album.photos[id]["rerolls"] = int(album.photos[id].get("rerolls", 0)) + 1
	_count("photo_rerolls")
	_apply_photo_roll(id, _roll_rarity(id), "reroll")
	return ""


## Custo de Melhorar: o do nível de destino (melhor + 1) em `cards.upgrade`; {} se não há destino.
func upgrade_cost(id: String) -> Dictionary:
	var target := photo_rarity(id) + 1
	var row: Dictionary = _cards().get("upgrade", {}).get(str(target), {})
	if photo_rarity(id) <= 0 or row.is_empty(): return {}
	return {"level": target, "coins": int(row.get("coins", 0)), "items": (row.get("items", {}) as Dictionary).duplicate()}


func upgrade_photo_error(id: String) -> String:
	if not album.has_photo(id): return "Você ainda não tem essa foto"
	if photo_rarity(id) <= 0: return "Revele a foto primeiro"
	var cost := upgrade_cost(id)
	if cost.is_empty(): return "Essa foto já é a melhor versão"
	if photo_upgrade_free(id): return ""
	return transaction_error(cost.items, {}, int(cost.coins))


## O primeiro Melhorar da foto da chegada é presente da Laís.
func photo_upgrade_free(id: String) -> bool:
	return _tutorial_level(id, "upgrade") > 0


## Melhorar: paga e sobe exatamente um nível acima do melhor (sem sorteio, sem mexer nas garantias).
func upgrade_photo(id: String) -> String:
	var error := upgrade_photo_error(id)
	if error != "": return error
	var cost := upgrade_cost(id)
	var free := photo_upgrade_free(id)
	if not free:
		inventory.remove_all(cost.items)
		coins -= int(cost.coins)
	album.photos[id]["upgrades"] = int(album.photos[id].get("upgrades", 0)) + 1
	_count("photo_upgrades")
	if free: album.tutorial["gift_upgrade"] = true
	_apply_photo_roll(id, int(cost.level), "tutorial" if free else "upgrade", false, "upgrade")
	return ""


# --- Recompensas de coleção (Fotos do Tiro, etapa 10) -------------------------------------

func _album_reward_table() -> Dictionary:
	return _cards().get("rewards", {})


## As páginas do Álbum (`album.json → pages`): {id, name, requirements, opens, photos}.
func album_pages() -> Array:
	if not secret_hidden("s_golden_fish"):
		return Database.album.get("pages", [])
	var pages: Array = []
	for page: Dictionary in Database.album.get("pages", []):
		var shown := page.duplicate()
		shown["photos"] = (page.photos as Array).filter(func(id: String) -> bool: return not secret_hidden(id))
		pages.append(shown)
	return pages


## Página onde a foto mora (-1 = nenhuma).
func album_page_of(photo: String) -> int:
	var pages := album_pages()
	for i in pages.size():
		if photo in pages[i].photos: return i
	return -1


## Aberta pela história ou porque já tem uma foto dela.
func album_page_open(index: int) -> bool:
	var page: Dictionary = album_pages()[index]
	for id: String in page.photos:
		if album.has_photo(id): return true
	return requirement_error(page.get("requirements", {})) == ""


## Quantas fotos da página já foram reveladas.
func album_page_have(index: int) -> int:
	var have := 0
	for id: String in album_pages()[index].photos:
		if photo_rarity(id) > 0: have += 1
	return have


func album_page_full(index: int) -> bool:
	return album_page_have(index) >= (album_pages()[index].photos as Array).size()


func album_page_paid(index: int) -> bool:
	return economy.granted.has("album:page:" + str(album_pages()[index].id))


func album_page_rewards() -> Dictionary:
	return (_album_reward_table().get("page", {}) as Dictionary).duplicate(true)


## Páginas cheias com a caixinha ainda fechada.
func album_gifts() -> Array[int]:
	var result: Array[int] = []
	for i in album_pages().size():
		if album_page_full(i) and not album_page_paid(i): result.append(i)
	return result


func claim_album_page_error(index: int) -> String:
	if index < 0 or index >= album_pages().size(): return "Página desconhecida"
	if album_page_paid(index): return "Essa caixinha já foi aberta"
	if not album_page_full(index): return "Ainda faltam fotos nesta página"
	return ""


## A caixinha da página cheia: paga uma vez.
func claim_album_page(index: int) -> String:
	var error := claim_album_page_error(index)
	if error != "": return error
	_grant_automatic("album:page:" + str(album_pages()[index].id), album_page_rewards())
	_changed()
	return ""


## Fotos cuja melhor versão é Rara ou melhor.
func rare_plus_count() -> int:
	var total := 0
	for id: String in album.photos:
		if photo_rarity(id) >= 3: total += 1
	return total


func holo_owned() -> bool:
	for id: String in album.photos:
		if 4 in photo_variants(id): return true
	return false


## Prêmio de um marco (`kind`: styles | rare | holo; `key` = foto ou quantidade).
func album_milestone_rewards(kind: String, key: String = "") -> Dictionary:
	var table := _album_reward_table()
	match kind:
		"styles": return (table.get("styles", {}) as Dictionary).duplicate(true)
		"rare": return (table.get("rare", {}).get(key, {}) as Dictionary).duplicate(true)
		"holo": return (table.get("holo_first", {}) as Dictionary).duplicate(true)
	return {}


## Quantidades de Raras+ que têm prêmio, em ordem.
func rare_milestones() -> Array[int]:
	var result: Array[int] = []
	for key: String in _album_reward_table().get("rare", {}):
		result.append(int(key))
	result.sort()
	return result


## Id estável do recibo/pagamento de um marco.
func album_milestone_id(kind: String, key: String) -> String:
	match kind:
		"styles": return "album:styles:" + key
		"rare": return "album:rare:" + key
	return "album:holo:first"


func album_milestone_paid(kind: String, key: String) -> bool:
	return economy.granted.has(album_milestone_id(kind, key))


func _pay_album_milestone(kind: String, key: String) -> void:
	var rewards := album_milestone_rewards(kind, key)
	if rewards.is_empty() or album_milestone_paid(kind, key): return
	if _grant_automatic(album_milestone_id(kind, key), rewards).paid:
		Events.album_milestone.emit(kind, key)


## Paga cada marco uma vez (abrir, tentar a sorte, melhorar e tutorial passam por aqui).
func _check_album_rewards() -> void:
	for id: String in album.photos:
		if photo_styles_complete(id): _pay_album_milestone("styles", id)
	var rare := rare_plus_count()
	for need in rare_milestones():
		if rare >= need: _pay_album_milestone("rare", str(need))
	if holo_owned(): _pay_album_milestone("holo", "first")


# --- Varal da home (até `cards.featured_slots` fotos) -------------------------------------

func feature_photo_error(id: String) -> String:
	if not album.has_photo(id): return "Você ainda não tem essa foto"
	if photo_rarity(id) <= 0: return "Revele a foto primeiro"
	if id in album.featured: return "Ela já está na Home"
	return ""


## Pôr na Home: um lugar só (o botão do Álbum no quarto do Tiro, a capa do Álbum e, quando existe, a moldura dourada).
## A foto nova entra direto no lugar da que estava.
func feature_photo(id: String) -> String:
	var error := feature_photo_error(id)
	if error != "": return error
	album.featured.append(id)
	while album.featured.size() > int(_cards().get("featured_slots", 1)):
		album.featured.pop_front()
	if house_has("gold_frame"): album.main_photo = id
	_changed()
	return ""


func unfeature_photo(id: String) -> String:
	if id not in album.featured: return "Ela não está na Home"
	album.featured.erase(id)
	_changed()
	return ""


## Só o que cabe na parede (saves com três fotos no varal mostram a mais nova).
func featured_photos() -> Array[String]:
	var result: Array[String] = []
	for id: String in album.featured:
		if photo_rarity(id) > 0: result.append(id)
	var slots := int(_cards().get("featured_slots", 1))
	while result.size() > slots:
		result.pop_front()
	return result


# --- Tutorial das cartas (roteiro na etapa 09; aqui só o passo salvo) ---------------------

## Passo atual (0 = ainda não começou); a tela avança com `advance_album_tutorial`.
func album_tutorial_step() -> int:
	return int(album.tutorial.get("step", 0))


func album_tutorial_done() -> bool:
	return bool(album.tutorial.get("done", false))


## Só avança (nunca volta) e só enquanto o tutorial não terminou.
func advance_album_tutorial(step: int) -> void:
	if album_tutorial_done() or step <= album_tutorial_step(): return
	album.tutorial["step"] = clampi(step, 0, 6)
	_changed()


func finish_album_tutorial() -> void:
	if album_tutorial_done(): return
	album.tutorial["done"] = true
	_count("album_tutorial")
	_changed()


## A lição do painel de crescimento terminou (ou foi pulada): cumpre o passo "Como ele cresce" (que se entrega sozinho).
func note_growth_lesson() -> void:
	if progress.stat("growth_lesson") > 0: return
	_count("growth_lesson")
	_changed()


## A aula das estrelas (espiar, Melhorar e Sorte, na foto da chegada) ainda não terminou? Vem logo depois de revelar a
## primeira foto; quem fez a aula antiga, sem ela, recebe o convite no Álbum. Com quatro estrelas não há o que ensinar.
func album_stars_pending() -> bool:
	return not bool(album.tutorial.get("more_done", false)) and photo_rarity(album_lesson_photo()) in [1, 2, 3]


func finish_album_stars() -> void:
	if bool(album.tutorial.get("more_done", false)): return
	album.tutorial["more_done"] = true
	_changed()


## Local escolhido para a soneca. No mapa, DogWorld confirma o lugar ao chegar.
func default_sleep_spot() -> String:
	if album_world == "house":
		return "bed" if has_upgrade("dog_bed") else "box"
	return "sofa" if has_upgrade("sofa") else "floor"


func note_sleep_spot(spot: String) -> void:
	if not dog.sleeping: return
	album_sleep_spot = spot
	_album_event("slept", {"spot": spot})
	if bool(friend_state.entry("pipoca").get("visit_pending", false)):
		_album_event("friend_visit", {"item": "pipoca", "world": "house"})
	_changed()


func note_dog_tapped(world: String) -> void:
	album_world = world
	_album_event("tapped_dog", {"world": world})
	_changed()


func note_object_tapped(id: String, world: String) -> void:
	album_world = world
	album.note("tapped_object:" + id, now())
	_album_event("tapped_object", {"object": id, "world": world})
	_changed()


## Só o arrasto atual conta; toque em Tudo e arrastos separados não se somam.
func begin_album_water_drag() -> void:
	album.recent.erase("water_drag")
	album_water_drag = true


func end_album_water_drag() -> void:
	album_water_drag = false
	album.recent.erase("water_drag")


func note_app_opened() -> void:
	update_week()
	var window := float(Database.photo("d_gotcha").get("when", {}).get("anniversary", 7))
	var year := AlbumRules.anniversary_year(now(), window)
	if year > int(album.years.get("gotcha", 0)):
		album.years["gotcha"] = year
		album.party_from = now()
		var local := _local_time()
		var date := Time.get_datetime_dict_from_unix_time(local)
		var started := Time.get_datetime_dict_from_unix_time(_local_time(progress.started_at))
		var day := int(started.day)
		if int(started.month) == 2 and day == 29 and not (year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)): day = 28
		var anniversary := Time.get_unix_time_from_datetime_dict({"year": date.year, "month": started.month, "day": day, "hour": 0, "minute": 0, "second": 0})
		album.party_until = now() + anniversary + window * 86400.0 - local
		Events.notice_requested.emit("gold", "É o Dia do Tiro! Vamos comemorar juntos.", "")
	_album_event("app_opened")
	if dog.sleeping and bool(friend_state.entry("pipoca").get("visit_pending", false)):
		_album_event("friend_visit", {"item": "pipoca", "world": "house"})
	_changed()


func tiro_party() -> bool:
	return album.party_from > 0.0 and now() >= album.party_from and now() < album.party_until


## O Álbum foi aberto: conta a visita e desde quando a pessoa vê cada foto que falta (as dicas dos amigos esperam isso).
func note_album_opened() -> void:
	note_screen_opened("album")
	var changed := false
	for i in album_pages().size():
		if not album_page_open(i): continue
		for id: String in album_pages()[i].photos:
			if not album.has_photo(id) and not album.opened_at.has(id):
				album.opened_at[id] = now()
				changed = true
	if changed: _changed()


## O que falta fazer para a foto: {text, icon, have, need, go, todo, who}.
func photo_hint(id: String) -> Dictionary:
	var entry := Database.photo(id)
	if entry.is_empty(): return {}
	var goal: Dictionary = entry.get("goal_hint", {})
	var words: Dictionary = entry.get("album", {})
	var counter: Dictionary = goal.get("progress", {})
	var stat := str(counter.get("stat", ""))
	var have := 0
	var need := maxi(0, int(counter.get("target", 0)))
	if stat != "" and need > 0:
		have = int(progress.customer_orders(stat.trim_prefix("customer_orders:")).count) if stat.begins_with("customer_orders:") else progress.stat(stat)
	return {"text": str(words.get("say", goal.get("text", ""))), "todo": str(words.get("todo", "")), "who": str(words.get("who", "lais")),
		"icon": str(goal.get("icon", "")), "have": clampi(have, 0, need), "need": need, "go": goal.get("go", {}).duplicate(true)}


## Uma fala por conversa; recibo persistido antes de exibir, inclusive após recarregar.
func album_talk(npc: String) -> String:
	for entry: Dictionary in Database.album.photos:
		var id := str(entry.id)
		var key := "photo:" + id + ":" + npc
		var people: Array = entry.get("photo", {}).get("friends", []).duplicate()
		people.append(str(entry.get("photo", {}).get("friend", "")))
		if album.has_photo(id) and npc in people and entry.has("photo_talk") and not album.spoken.has(key):
			album.spoken[key] = true
			_changed()
			return str(entry.photo_talk)
	var config: Dictionary = Database.album_config
	if album.count() < int(config.get("hint_photos", 5)): return ""
	for entry: Dictionary in Database.album.photos:
		var id := str(entry.id)
		if album.has_photo(id) or str(entry.get("hint_npc", "")) != npc or album.spoken.has("hint:" + id): continue
		var opened := float(album.opened_at.get(id, now()))
		if now() - opened < float(config.get("hint_days", 3)) * 86400.0: continue
		album.spoken["hint:" + id] = true
		_changed()
		return str(entry.get("hint_talk", entry.get("hint", "")))
	return ""


func album_hint_glow(object: String) -> bool:
	return bool(album_hint_glow_map().get(object, false))


## {objeto: brilha} de todas as fotos com pista, numa só passada (a sala guarda o resultado
## e só o recalcula em state_changed e a cada segundo).
func album_hint_glow_map() -> Dictionary:
	var glow := {}
	var dog_world := "" if walking() else album_world
	var moment := now()
	for entry: Dictionary in Database.album.photos:
		var object := str(entry.get("hint_object", ""))
		if object == "" or glow.has(object) or album.has_photo(str(entry.id)): continue
		var when: Dictionary = entry.get("when", {})
		if when.size() != 3: continue
		var ctx := {"world": album_world, "dog_world": dog_world, "object": object, "spot": album_sleep_spot}
		var valid := 0
		for key: String in when:
			valid += int(AlbumRules.holds(key, when[key], ctx, "", moment))
		if valid == 2: glow[object] = true
	return glow


## Foto tirada ({} se ainda não): data, fase e pelo gravados no dia.
func photo_info(id: String) -> Dictionary:
	var info: Dictionary = album.photos.get(id, {}).duplicate(true)
	if not info.is_empty():
		info["rarity"] = photo_rarity(id)
		info["shown_rarity"] = photo_shown_rarity(id)
		info["sealed"] = photo_sealed(id)
		info["opened"] = float(info.get("opened_at", 0.0)) > 0.0
		info["variants"] = photo_variants(id)
	return info


func photo_count() -> int:
	return album.count()


## Fotos novas que o jogador ainda não abriu.
func photos_unseen() -> Array[String]:
	return album.unseen()


## Fotos são registradas desde a chegada; avisos começam só depois de conhecer o Álbum.
## Saves que já têm fotos vistas/seções exploradas preservam essa descoberta.
func photo_alerts_enabled() -> bool:
	return progress.stat("open:album") > 0 or not album.opened_at.is_empty() or album.photos.values().any(func(photo: Dictionary) -> bool: return bool(photo.get("seen", false)))


# --- A Casa que cresce (etapa 14) --------------------------------------------------

## Última lenda pega na lagoa ("" = nenhuma ainda).
func latest_legend() -> String:
	var last := ""
	for id: String in fishing.legends:
		var entry: Dictionary = fishing.legends[id]
		if int(entry.get("count", 0)) > 0 and (last == "" or float(entry.get("best_at", 0.0)) >= float(fishing.legends[last].get("best_at", 0.0))):
			last = id
	return last


## O objeto da Casa já chegou? Regra viva, em `data/house.json` (fase, fotos, lembranças entregues ou melhoria).
func house_has(id: String) -> bool:
	var def: Dictionary = Database.house.get("items", {}).get(id, {})
	if def.is_empty():
		return false
	var rule: Dictionary = def.get("rule", {})
	if rule.has("growth") and growth.phase_index() < growth.phase_index(str(rule.growth)):
		return false
	if rule.has("keepsakes") and keepsakes_delivered().size() < int(rule.keepsakes):
		return false
	if rule.has("legend") and latest_legend() != str(rule.legend):
		return false  # troféu de lenda: um só na sala, o da última pega
	if rule.has("photos") and album.count() < int(rule.photos):
		return false
	if rule.has("upgrade") and not has_upgrade(str(rule.upgrade)):
		return false
	return true


func house_item_name(id: String) -> String:
	return str(Database.house.get("items", {}).get(id, {}).get("name", id))


## Lembrança entregue ao Tiro (item-chave dado ao crescer).
func keepsake_delivered(item: String) -> bool:
	for phase: String in growth.delivered:
		if int((growth.delivered[phase] as Dictionary).get(item, 0)) > 0:
			return true
	return false


func keepsakes_delivered() -> Array[String]:
	var result: Array[String] = []
	for entry: Dictionary in Database.house.get("shelf", []):
		var id := str(entry.id)
		if Database.items.get(id, {}).get("category", "") == "keepsake" and keepsake_delivered(id):
			result.append(id)
	return result


## Bônus de energia dormindo da melhor caminha comprada (0 / 0,1 / 0,2).
func house_sleep_bonus() -> float:
	var best := 0.0
	var bonuses: Dictionary = Database.house.get("sleep_bonus", {})
	for id: String in bonuses:
		if has_upgrade(id):
			best = maxf(best, float(bonuses[id]))
	return best


## Anuncia cada objeto uma vez só e mantém o bônus da caminha no `DogState`.
func _sync_house() -> void:
	if Database.house.is_empty():
		return
	var bonus := house_sleep_bonus()
	if not is_equal_approx(dog.sleep_bonus, bonus):
		dog.commit(now())  # o trecho anterior vale com o bônus antigo
		dog.sleep_bonus = bonus
	var arrived: Dictionary = progress.house.arrived
	for id: String in Database.house.items:
		if arrived.has(id) or not house_has(id):
			continue
		arrived[id] = now()
		if not bool(Database.house.items[id].get("silent", false)):
			Events.house_item_arrived.emit(id)


func toy_basket_count() -> int:
	return mini(progress.house.toys.size(), int(Database.house.get("toy_basket_max", 3)))


func give_toy_error(item: String) -> String:
	if not bool(Database.items.get(item, {}).get("toy", false)):
		return "Esse não é um brinquedo"
	if not house_has("toy_basket"):
		return "Falta o cesto de brinquedos"
	if progress.house.toys.has(item):
		return "Esse já está no cesto"
	if inventory.count(item) < 1:
		return "Falta " + Database.item_name(item)
	return ""


func give_toy(item: String) -> String:
	var reason := give_toy_error(item)
	if reason != "":
		return reason
	inventory.remove(item)
	progress.house.toys.append(item)
	progress.seen["house:" + item] = true
	_count("toy")
	_changed()
	return ""


func hang_photo_error(id: String, slot: int = -1) -> String:
	if not house_has("photo_wall"):
		return "Falta a parede de fotos"
	if not album.has_photo(id):
		return "Essa foto ainda não existe"
	if album.wall.has(id):
		return "Já está na parede"
	var slots := int(Database.house.get("wall_slots", 3))
	if slot >= slots:
		return "A parede só tem %d lugares" % slots
	if slot < 0 and album.wall.filter(func(entry: Variant) -> bool: return str(entry) != "").size() >= slots:
		return "A parede está cheia"
	return ""


## Pendura a foto no lugar `slot` (ou no primeiro vazio). Trocar um lugar ocupado substitui a foto.
func hang_photo(id: String, slot: int = -1) -> String:
	var reason := hang_photo_error(id, slot)
	if reason != "":
		return reason
	var slots := int(Database.house.get("wall_slots", 3))
	while album.wall.size() < slots:
		album.wall.append("")
	if slot < 0:
		slot = album.wall.find("")
	album.wall[slot] = id
	_changed()
	return ""


func unhang_photo(id: String) -> void:
	var index := album.wall.find(id)
	if index < 0:
		return
	album.wall[index] = ""
	_changed()


func main_photo_error(id: String) -> String:
	if not house_has("gold_frame"):
		return "Falta a moldura dourada"
	if id != "" and not album.has_photo(id):
		return "Essa foto ainda não existe"
	return ""


## Foto principal do cantinho do Tiro ("" tira a escolha).
func set_main_photo(id: String) -> String:
	var reason := main_photo_error(id)
	if reason != "":
		return reason
	album.main_photo = id
	_changed()
	return ""


func open_album_photo(id: String) -> void:
	if not album.has_photo(id): return
	note_screen_opened("album")
	_album_event("album_opened", {"photo": id})
	mark_photo_seen(id)
	_changed()


func mark_photo_seen(id: String) -> void:
	if album.photos.has(id) and not bool(album.photos[id].get("seen", false)):
		album.photos[id]["seen"] = true
		_changed()


func dev_take_photo(id: String, rarity: int = 0) -> void:
	if not BuildInfo.is_dev(): return
	if Database.photo(id).is_empty(): return
	var level := clampi(rarity, 0, 4)
	if not album.has_photo(id): _take_photo(id)
	if level == 0:
		if photo_rarity(id) > 0: return
		level = _roll_rarity(id)
	elif level in photo_variants(id):
		return
	if photo_rarity(id) <= 0 and photo_sealed(id) > 0:
		album.photos[id]["sealed"] = photo_sealed(id) - 1
	_apply_photo_roll(id, level, "open", true)


## Cria uma carta fechada (ou soma mais uma) sem esperar o momento da foto.
func dev_seal_photo(id: String) -> void:
	if not BuildInfo.is_dev(): return
	if Database.photo(id).is_empty(): return
	if album.has_photo(id): _seal_photo(id)
	else: _take_photo(id)
	_changed()


func dev_reset_album_tutorial() -> void:
	if not BuildInfo.is_dev(): return
	album.tutorial = {"step": 0, "done": false}
	_changed()


func dev_reset_album() -> void:
	if not BuildInfo.is_dev(): return
	album = AlbumState.new()
	album.reset()
	progress.stats.erase("photos")
	_changed()


func dev_set_phase(id: String) -> void:
	if not BuildInfo.is_dev(): return
	if growth.phase_index(id) < 0:
		return
	growth.phase = id
	growth.phase_since = now()
	growth.phase_stats = progress.stats.duplicate(true)
	_changed()


## DEV muda somente a consulta de período; produção e necessidades mantêm o relógio real.
var _dev_moment_offset: float = 0.0


func moment_period(at: float = -1.0) -> String:
	var local := _local_time(week_now() + _dev_moment_offset if at < 0 else at)
	var date := Time.get_date_string_from_unix_time(local)
	var hour := int(Time.get_time_dict_from_unix_time(local).hour)
	var period := ""
	for entry: Dictionary in Database.growth.moments.periods:
		if hour >= int(entry.start): period = str(entry.id)
	return date + ":" + period


# --- Coragem (plano Praça e mata, etapa 00) ----------------------------------------
## Pontos de coragem: é o contador `courage` (só sobe). Toda coragem do jogo entra por `_gain_courage`.
func courage() -> int:
	return progress.stat("courage")


func courage_levels() -> Array:
	return Database.courage.get("levels", [])


## Degrau (0 a 5) de uma quantidade de pontos (padrão: os pontos de agora).
func courage_level(points: int = -1) -> int:
	var value := courage() if points < 0 else points
	var level := 0
	var levels := courage_levels()
	for i in levels.size():
		if value >= int(levels[i].points):
			level = i
	return level


func courage_name(level: int) -> String:
	var levels := courage_levels()
	if level < 0 or level >= levels.size():
		return ""
	return str(levels[level].name)


func courage_points_for(level: Variant) -> int:
	var levels := courage_levels()
	for i in levels.size():
		if (level is String and str(levels[i].id) == level) or (not level is String and i == int(level)):
			return int(levels[i].points)
	return -1


## Resumo para a interface: pontos, degrau, próximo degrau, fração até ele e o que vem depois do último.
func courage_info() -> Dictionary:
	var points := courage()
	var level := courage_level(points)
	var levels := courage_levels()
	var info := {"points": points, "level": level, "name": courage_name(level), "next_level": -1, "next_name": "", "next_points": 0, "fraction": 1.0, "beyond_next": ""}
	if level + 1 < levels.size():
		var from := int(levels[level].points)
		var to := int(levels[level + 1].points)
		info.next_level = level + 1
		info.next_name = courage_name(level + 1)
		info.next_points = to
		info.fraction = clampf(float(points - from) / float(maxi(1, to - from)), 0.0, 1.0)
	else:
		for entry: Dictionary in Database.courage.get("beyond", []):
			if points < int(entry.points):
				info.beyond_next = str(entry.text)
				info.next_points = int(entry.points)
				break
	return info


## Única entrada de pontos. `amount` < 0 lê `courage.json → sources[source]`. Devolve o que entrou.
func _gain_courage(source: String, amount: int = -1) -> int:
	var gained := amount if amount >= 0 else int(Database.courage.get("sources", {}).get(source, 0))
	if gained <= 0:
		return 0
	var before := courage_level()
	_count("courage", gained)
	var after := courage_level()
	Events.courage_changed.emit(courage(), gained, source)
	var moment: String = str(Database.courage.get("level_moment", "brave"))
	for n in range(before + 1, after + 1):
		_count("courage_level:%d" % n)
		_gain_moment(moment, "courage_level", false)
		if n > park.level_seen:
			park.level_seen = n
			Events.courage_level_up.emit(n)
	_changed()
	return gained


## Conta um caminho passeado (qualquer jeito). Caminho `leash_only` conta só `route:<id>`.
func _note_route(id: String) -> void:
	_count("route:" + id)
	var first := not park.routes.has(id)
	park.routes[id] = int(park.routes.get(id, 0)) + 1
	if bool(walk_def(id).get("leash_only", false)):
		return
	if first:
		_count("routes")
		_gain_courage("route_first")


# --- Passear junto (plano Praça e mata, etapa 01) ------------------------------------
# A tela (etapa 02) joga a rodada e manda um relatório; aqui o plano é gerado por semente, o relatório
# é conferido contra o plano guardado em `park.leash_open` e só então vira patinhas, coragem e achados.

## Período da coragem cheia: o mesmo recorte dos desejos (manhã/tarde/noite), madrugada = noite anterior.
func _leash_period() -> String:
	return LeashRules.period_key(float(_local_time(week_now() + _dev_moment_offset)), Database.growth.moments.periods)


## Rodada aberta e ainda dentro do prazo (uma mais velha que `stale_seconds` é descartada ao começar outra).
func _leash_open_fresh() -> bool:
	return not park.leash_open.is_empty() and now() - float(park.leash_open.get("started_at", 0.0)) <= float(Database.leash.get("stale_seconds", 600))


## Evento de história da rota cujo passo está ativo agora ({} se nenhum). Eventos cuja missão ainda não existe são ignorados.
func _leash_story(route: String) -> Dictionary:
	var active: Array = progress.active_steps().values()
	active.append(progress.current_main_quest())  # o passo principal "shared_with" não está em active_steps, mas é o da história
	for id: String in Database.leash.get("story_events", {}):
		var event: Dictionary = Database.leash.story_events[id]
		if str(event.get("route", "")) != route or not Database.quests.has(str(event.get("quest", ""))):
			continue
		if str(event.quest) in active:
			var result := event.duplicate(true)
			result["id"] = id
			return result
	return {}


## O passo ativo (da história ou de uma linha) pede Passear junto nesta rota? Então o "Ir" começa o minijogo direto e o
## menu de passeios não oferece o "Deixar" para ela (Praça e mata, revisão da fase 2).
func leash_required(route: String) -> bool:
	var steps: Array = progress.active_steps().values()
	steps.append(progress.current_main_quest())
	for id: Variant in steps:
		for goal: Dictionary in Database.quests.get(str(id), {}).get("goals", []):
			if str(goal.get("type", "")) == "stat" and str(goal.get("key", "")) == "leash_walk:" + route 					and goal_value(goal) < int(goal.get("target", 1)):
				return true
	return false


## Id do período atual (dawn/morning/afternoon/night), para textos.
func leash_period_id() -> String:
	return _leash_period().get_slice(":", 1) if ":" in _leash_period() else ""


## A coragem cheia deste período ainda não foi usada (a 1ª rodada do Passear junto no período a paga).
func leash_courage_ready() -> bool:
	return park.courage_period != _leash_period()


func leash_walk_error(route: String) -> String:
	var def := walk_def(route)
	if def.is_empty() or def.get("leash", {}).is_empty():
		return "Esse caminho não tem passeio junto"
	var closed := walk_lock_error(route)
	if closed != "":
		return closed
	if walking():
		return away_text()
	if dog.sleeping:
		return "Tiro está dormindo"
	if dog.get_need("energy", now()) < float(Database.leash.get("energy", 0)) + 5.0:
		return "Tiro está cansado: deixe ele dormir"
	if _leash_open_fresh():
		return "Já tem um passeio junto aberto"
	return ""


## Amigos que podem ir junto (passeio em dupla, degrau `buddy_level`): têm efeito em `leash.json → buddies`,
## estão liberados e já têm `buddy_hearts` corações. Ordem do `friends.json`.
func leash_buddies() -> Array[String]:
	var result: Array[String] = []
	if courage_level() < int(Database.leash.get("buddy_level", 4)):
		return result
	for id: String in Database.friends.friends:
		if leash_buddy_error(id) == "":
			result.append(id)
	return result


func leash_buddy_error(id: String) -> String:
	if not Database.leash.get("buddies", {}).has(id):
		return "Esse amigo não vai junto"
	if courage_level() < int(Database.leash.get("buddy_level", 4)):
		return "Passeio em dupla no degrau " + courage_name(int(Database.leash.get("buddy_level", 4)))
	if not friend_unlocked(id):
		return "Ainda não conheceu esse amigo"
	if friend_hearts(id) < int(Database.leash.get("buddy_hearts", 1)):
		return "Dê um petisco para ele virar parceiro"
	return ""


## Efeito do parceiro em uma linha, para o painel ("Mel: achados em dobro").
func leash_buddy_text(id: String) -> String:
	var text := str(Database.leash.get("buddy_texts", {}).get(str(Database.leash.get("buddies", {}).get(id, {}).get("effect", "")), ""))
	return "%s: %s" % [str(friend_def(id).get("name", id)), text]


## Começa uma rodada: gasta a energia, sorteia a semente e guarda o plano. `buddy` = amigo-parceiro (passeio em dupla).
## Devolve o plano ({id, route, seed, duration, events, story, tutorial, buddy?}) ou {error}.
func start_leash_walk(route: String, buddy: String = "") -> Dictionary:
	var error := leash_walk_error(route)
	if error == "" and buddy != "":
		error = leash_buddy_error(buddy)
	if error != "":
		return {"error": error}
	var rules: Dictionary = Database.leash
	var block: Dictionary = walk_def(route).leash
	# A primeira vez no caminho da Nina é calma (só obstáculos e petiscos): cheiro, susto e amigo ficam para os próximos.
	if progress.stat("leash_walk:" + route) == 0 and block.has("first"):
		block = block.merged(block.first as Dictionary, true)
	var energy := int(rules.get("energy", 0))
	dog.apply({"energy": -float(energy)}, now())
	_count("leash_started")
	var id := "%s_%d_%d" % [route, int(now()), progress.stat("leash_started")]
	var seed := hash(id)
	var friend := str(block.get("friend", ""))
	var buddy_data := {}
	if buddy != "":
		buddy_data = (rules.buddies[buddy] as Dictionary).duplicate(true)
		buddy_data["id"] = buddy
	var tutorial := false  # (o tutorial dentro do passeio acabou: a ida até a Praça é o treino)
	var story := _leash_story(route)
	# A primeira vez e os passeios obrigatórios da história são sempre de nível 1.
	var level := 1 if tutorial or not story.is_empty() or progress.stat("leash_walk:" + route) == 0 else leash_level(route)
	# O amigo só entra no passeio depois de a Nina apresentá-lo na Praça (nada de Pipoca surpresa no minijogo).
	var friend_ready := friend != "" and friend_unlocked(friend) and progress.stat("friend_met:" + friend) > 0
	var plan: Dictionary
	if LeashCourse.has_route(route):  # percurso de plataforma (passeio v4)
		plan = LeashCourse.plan(route, block, seed, level, story, friend if friend_ready else "", buddy_data, progress.stat("leash_walk"))
	else:
		plan = LeashRules.plan(block, rules, seed, story, friend_ready, buddy_data, tutorial, route, progress.stat("leash_walk"), level)
	plan["id"] = id
	plan["route"] = route
	plan["tutorial"] = tutorial
	var aids := friend_leash_aids()  # ajudas dos amigos de ♥♥ (Mel, Bolota): gravadas no plano, valem na tela, no tally e no validate
	if not aids.is_empty():
		plan["aids"] = aids
	park.leash_open = {"id": id, "route": route, "seed": seed, "started_at": now(), "plan": plan.duplicate(true), "energy": energy, "story": plan.story.duplicate(true)}
	note_play("open", "passeio:" + route, {"nivel": level, "amigo": str(plan.get("buddy", {}).get("id", ""))})
	_changed()
	return plan


## Recorde de pontos do caminho (0 = ainda sem passeio inteiro).
func leash_record(route: String) -> int:
	return int(park.leash_record.get(route, {}).get("score", 0))


## Nível (1 a 10) do caminho no Passear junto. Só sobe: um passeio inteiro com 3 patinhas vale +1.
func leash_level(route: String) -> int:
	return clampi(int(park.leash_level.get(route, 1)), 1, int(Database.leash.get("game", {}).get("level_rewards", {}).get("max", 10)))


## Primeira vez que o nível `n` do caminho começa? (a faixa de início só fala da novidade uma vez)
func see_leash_level(route: String, n: int) -> bool:
	var key := "leash_level_seen:%s:%d" % [route, n]
	if bool(progress.seen.get(key, false)):
		return false
	progress.seen[key] = true
	return true


## O nível já é o máximo ("Mestre" do caminho)?
func leash_master(route: String) -> bool:
	return leash_level(route) >= int(Database.leash.get("game", {}).get("level_rewards", {}).get("max", 10))


## Presente de subir para o nível `n` no caminho: moedas (8 x nível) e, nos níveis 5 e 10, um achado da tabela da rota.
func leash_level_gift(route: String, n: int) -> Dictionary:
	var cfg: Dictionary = Database.leash.get("game", {}).get("level_rewards", {})
	var gift := {"coins": int(cfg.get("coins_per_level", 8)) * n}
	var find_levels: Array[int] = []
	for value: Variant in cfg.get("find_levels", []):
		find_levels.append(int(value))
	if n in find_levels:
		for entry: Array in walk_def(route).get("leash", {}).get("finds", []):
			if str(entry[0]) != "":
				gift["items"] = {str(entry[0]): 1}
				break
	return gift


## Dicas de primeira vez do Passear junto (pulo duplo, abaixar, poderes, osso): uma só vez cada.
func leash_hint_seen(id: String) -> bool:
	return bool(progress.seen.get("leash_hint:" + id, false))


func see_leash_hint(id: String) -> void:
	if not leash_hint_seen(id):
		progress.seen["leash_hint:" + id] = true
		_changed()


## DEV e testes: as dicas de primeira vez já foram vistas.
func dev_skip_leash_hints() -> void:
	if not BuildInfo.is_dev():
		return
	for id: String in (Database.leash.get("texts", {}).get("hints", {}) as Dictionary):
		progress.seen["leash_hint:" + id] = true


## Saves das versões em que a ida à Praça era um passeio (`to_park`) ou em que a Nina/o primeiro passeio já tinham vindo:
## a ida já aconteceu (`leash_training` conta e o passo "Até a Praça" fica recebido, sem prêmio), então a Praça segue aberta
## e o capítulo 12 não reaparece. Rodada aberta de um caminho que não existe mais é desfeita (a energia volta). Idempotente.
## Saves que já passaram do mingau com leite: o passo novo da Corrida (`farm_run`) não reaparece nem volta o capítulo.
func _migrate_yard_objects() -> void:
	# O baú virou passo do capítulo 12: quem já passou da foto do passeio não volta de capítulo.
	if progress.claimed_quests.has("park_photo") and not progress.claimed_quests.has("park_chest"):
		progress.claimed_quests["park_chest"] = true
	if progress.claimed_quests.has("farm_milk_porridge") and not progress.claimed_quests.has("farm_run"):
		progress.claimed_quests["farm_run"] = true
	# O portão do quintal entrou antes do show: quem já fez o show não volta de passo.
	if (progress.claimed_quests.has("week_show") or progress.claimed_quests.has("teeth_3_ring")) and not progress.claimed_quests.has("week_gate"):
		progress.claimed_quests["week_gate"] = true
	# O capítulo da lagoa agora é peixe, prato, pescar bem e Juncos: quem já tinha fechado o capítulo não volta.
	if progress.claimed_quests.has("week_fish_dish") and (prize_done("chapter:6") or progress.claimed_quests.has("week_orchard")):
		progress.claimed_quests["week_reeds"] = true
	# Pescar bem vem antes dos Juncos, e a Toca antes do banho: quem já passou não volta.
	if progress.claimed_quests.has("week_reeds"):
		progress.claimed_quests["week_fish_well"] = true
	if progress.claimed_quests.has("week_bath"):
		progress.claimed_quests["week_den"] = true
	_migrate_box_steps()
	_sync_path_stats()


## A caixa do Feirante, o quintal e o Inventar mudaram de capítulo. Quem já passou do ponto em que um passo entrou
## fica com ele recebido, sem prêmio, e não volta de capítulo. Cada linha: passos de depois → passos de antes. Idempotente.
func _migrate_box_steps() -> void:
	var claimed: Dictionary = progress.claimed_quests
	for rule: Array in [
			[["week_silo", "lais_photo", "week_fridge", "week_soup", "lais_first_wish"], ["bloblo_dig"]],
			[["week_cart_order", "week_coop", "week_hen", "week_eggs", "week_egg_dish"], ["week_invent"]],
			[["week_sit", "week_bridge", "week_fish", "week_fish_dish"], ["week_fetch"]],
			[["week_orchard", "week_fruit_dish"], ["week_fetch"]],
			[["week_book", "week_cart_special", "week_bath"], ["week_box_2"]],
			[["week_cart_special", "week_bath", "week_den", "week_show", "teeth_3_ring"], ["week_rope", "week_paw"]],
			[["week_cart_special", "week_bath", "week_den", "week_show", "teeth_3_ring"], ["week_box_3"]]]:
		if (rule[0] as Array).any(func(id: String) -> bool: return claimed.has(id)):
			for id: String in rule[1]:
				claimed[id] = true


## O Feirante passou do capítulo 4 para o 3: quem já montou o galinheiro (ou já fez a encomenda) não volta de capítulo, e
## quem já entregou alguma coisa a ele não ouve a apresentação. Idempotente.
func _migrate_cart_steps() -> void:
	var claimed: Dictionary = progress.claimed_quests
	if progress.stat("cart_delivery") > 0:
		progress.seen["npc_intro:merchant"] = true
	if not claimed.has("week_cart_order") and not claimed.has("week_coop"):
		return
	if not claimed.has("week_cart_order") and claimed.has("week_egg_dish") and not news.has("chapter:4"):
		news.append("chapter:4")  # a encomenda era o último passo do capítulo: a novidade seguinte não se perde
	claimed["cart_meet"] = true
	claimed["week_cart_order"] = true


## O Feirante ainda não se apresentou? A primeira visita à carroça começa pela conversa com ele.
func merchant_intro_due() -> bool:
	return not progress.seen.has("npc_intro:merchant") and progress.stat("cart_delivery") == 0 and progress.npc_visible("merchant")


func _migrate_leash_training() -> void:
	var claimed: Dictionary = progress.claimed_quests
	if progress.stat("leash_walk:to_park") > 0 or claimed.has("park_first_walk") or claimed.has("nina_meet") or claimed.has("park_meet_nina") or claimed.has("park_loop_walk"):
		if progress.stat("leash_training") < 1:
			progress.stats["leash_training"] = 1
		if not claimed.has("park_training"):
			claimed["park_training"] = true
	if claimed.has("park_first_walk") or claimed.has("nina_meet") or claimed.has("park_meet_nina") or claimed.has("park_loop_walk"):
		# A Praça já foi conhecida: o passo do passeio guiado não reaparece.
		if progress.stat("park_tour") < 1:
			progress.stats["park_tour"] = 1
		if not claimed.has("park_tour"):
			claimed["park_tour"] = true
	var open_route := str(park.leash_open.get("route", ""))
	# Também desfaz a rodada antiga (sem percurso) de um caminho que virou percurso de plataforma.
	if not park.leash_open.is_empty() and (not (Database.walks.get("walks", {}) as Dictionary).has(open_route) \
			or (LeashCourse.has_route(open_route) and not (park.leash_open.get("plan", {}) as Dictionary).has("course"))):
		dog.apply({"energy": float(park.leash_open.get("energy", 0))}, now())
		park.leash_open = {}


## O treino na coleira (pular, agachar, pulo duplo) já foi feito alguma vez?
func leash_training_done() -> bool:
	return progress.stat("leash_training") > 0


## Pode abrir o treino agora? Sem energia, sem passeio e sem custo: só precisa estar acordado e em casa.
func leash_training_error() -> String:
	if walking():
		return away_text()
	if dog.sleeping:
		return "Tiro está dormindo"
	return ""


## Plano do treino (percurso de plataforma com paradas, `LeashCourse.training_plan`): sem energia, sem prêmio.
func start_leash_training() -> Dictionary:
	var error := leash_training_error()
	if error != "":
		return {"error": error}
	note_play("open", "passeio:treino")
	return LeashCourse.training_plan()


## Fim do treino: conta `leash_training` (a missão "Treino na coleira") e as dicas de pulo duplo e abaixar já foram ensinadas.
func finish_leash_training() -> String:
	_count("leash_training")
	note_play("end", "passeio:treino")
	for id: String in ["double", "duck"]:
		progress.seen["leash_hint:" + id] = true
	_changed()
	return ""


## Termina a rodada com o relatório da tela. Relatório inválido: {error} e nada muda (a rodada segue aberta).
func leash_walk_finish(id: String, report: Dictionary) -> Dictionary:
	var open: Dictionary = park.leash_open
	if open.is_empty() or str(open.get("id", "")) != id:
		return {"error": "Esse passeio não está aberto"}
	var plan: Dictionary = open.plan
	var rules: Dictionary = Database.leash
	var tutorial := bool(plan.get("tutorial", false))
	var error := LeashRules.validate(plan, report, rules, tutorial)
	# Terminar no meio: o que vale é o trecho andado (`progress`); o relógio de parede também precisa ter andado esse trecho.
	# Regra (D16): cada ganho do passeio cheio (moedas, XP, cuidados, coragem) vale `progress` do total, então terminar cedo
	# nunca rende mais que andar tudo e, depois de metade do caminho, já supera o Deixar passear (que rende metade do XP).
	var early := LeashRules.is_early(report) and not tutorial
	var walked := LeashRules.early_progress(report) if early else 1.0
	var wall := now() - float(open.get("started_at", 0.0))
	if error == "" and early:
		if wall < float(plan.get("duration", rules.get("duration", 50))) * walked * float(rules.get("early", {}).get("slack", 0.9)) - 2.0:
			error = "Passeio curto demais"
	elif error == "" and not tutorial and wall < float(rules.get("min_seconds", 25)) - 2.0:
		error = "Passeio curto demais"
	if error != "":
		return {"error": error}
	var route := str(open.route)
	var def := walk_def(route)
	var block: Dictionary = def.get("leash", {})
	var events: Array = plan.events
	var early_rules: Dictionary = rules.get("early", {})
	var dug: Array[int] = []
	var held: Array[int] = []
	for index: Variant in report.get("dug", []):
		dug.append(int(index))
	for index: Variant in report.get("held", []):
		held.append(int(index))
	dug.sort()
	var paws := LeashRules.paws(plan, report, rules)
	var limit := LeashRules.early_progress(report) + LeashRules.EARLY_MARGIN if early else 2.0
	var tally := LeashRules.tally(plan, report, rules, limit)
	var fraction := LeashRules.score_fraction(plan, report, rules)
	var best := maxi(paws, int(park.leash_best.get(route, 0)))
	park.leash_best[route] = best
	# Recorde de pontos do caminho: só passeios inteiros (terminar cedo não vale) e nunca no tutorial.
	var record: Dictionary = park.leash_record.get(route, {})
	var prev_record := int(record.get("score", 0))
	var new_record := not early and not tutorial and int(tally.score) > prev_record
	if not early and not tutorial:
		park.leash_record[route] = {"score": maxi(prev_record, int(tally.score)), "combo": maxi(int(record.get("combo", 0)), int(tally.max_combo))}
	var courage_before := courage()
	var level_before := courage_level()
	var first_route := not park.routes.has(route) and not bool(def.get("leash_only", false))
	# Coragem cheia só para a 1ª rodada do período; as outras rendem só achados.
	# Terminar cedo só gasta a coragem cheia do período a partir de `full_courage_from`; antes disso o período fica livre.
	var period := _leash_period()
	var first_of_period := park.courage_period != period
	# Moedas cheias no 1º passeio do período (a mesma conta da coragem) e na 1ª vez em cada caminho; repetir rende `repeat_coins`.
	var coins_full := tutorial or park.courage_period != period or progress.stat("leash_walk:" + route) == 0
	if park.courage_period != period and (not early or walked >= float(early_rules.get("full_courage_from", 0.5))):
		park.courage_period = period
		if early:
			_gain_courage("leash_walk", maxi(1, roundi(float(Database.courage.get("sources", {}).get("leash_walk", 0)) * walked)))
		else:
			_gain_courage("leash_walk")
		var sources: Dictionary = Database.courage.get("sources", {})
		var points := 0
		for index: int in held:
			if str(events[index].kind) == "scare":
				points += int(sources.get("scare_held", 0))
		# Os sustos a mais dos níveis altos não rendem coragem: o teto é o do caminho no nível 1.
		_gain_courage("leash_scare", mini(mini(points, int(sources.get("scare_cap", 2))), int(sources.get("scare_held", 1)) * maxi(1, int(block.get("scare_count", 1)))))
	# Susto da história segurado vale uma vez por evento, em qualquer período.
	var story_calmed := ""
	for index: int in held:
		if str(events[index].kind) != "story":
			continue
		var key := str(events[index].id)
		story_calmed = key
		if not park.calm_story.has(key):
			park.calm_story[key] = true
			_gain_courage("story_calm", int(plan.get("story", {}).get("courage", -1)))
	# Chegar lá em cima (o Mirante): coragem grande, uma vez, só no passeio inteiro (fora da regra do período).
	var summit := int(block.get("first_courage", 0))
	if summit > 0 and not early and progress.stat("leash_walk:" + route) == 0:
		_gain_courage("route_summit", summit)
	# Achados: um sorteio por cheiro cheirado. Cheiro "sem nada" na 1ª rodada do dia vira momento de Coragem.
	var entries: Array = []
	for entry: Array in block.get("finds", []):
		entries.append({"weight": float(entry[1]), "items": {str(entry[0]): 1} if str(entry[0]) != "" else {}})
	var day := routine_period("daily")
	var moment_due := park.leash_day != day
	var items := {}
	for index: int in dug:
		var found: Dictionary = (Loot.pick_weighted(entries, int(open.seed) + index * 7919).get("items", {}) as Dictionary).duplicate()
		# Passeio em dupla com a Mel: cada achado do cheiro vale em dobro.
		if str(plan.get("buddy", {}).get("effect", "")) == "double_scent_finds":
			for item_id: String in found:
				found[item_id] = int(found[item_id]) * int(plan.buddy.get("value", 2))
		if found.is_empty():
			if moment_due:
				moment_due = false
				_moment_source("leash_sniff", route)
			continue
		for item: String in found:
			items[item] = int(items.get(item, 0)) + int(found[item])
	park.leash_day = day
	# Ajuda da Paçoca (♥♥): traz 1 ingrediente da horta no 1º passeio inteiro de cada período (gravada no plano ao começar).
	var carried: Array = plan.get("aids", {}).get("ingredient", []) if plan.get("aids", {}) is Dictionary else []
	if not carried.is_empty() and not early and not tutorial and first_of_period:
		var brought := str(carried[posmod(int(open.seed), carried.size())])
		items[brought] = int(items.get(brought, 0)) + 1
	# Achado garantido da 1ª vez no caminho (ex.: a pedrinha brilhante do Mirante).
	if progress.stat("leash_walk:" + route) == 0 and (not early or walked >= float(early_rules.get("first_finds_from", 0.5))):
		for item_id: String in block.get("first_finds", {}):
			items[item_id] = int(items.get(item_id, 0)) + int(block.first_finds[item_id])
	if not items.is_empty():
		_grant_automatic("leash:" + id, {"items": items})
	var greeted: Array = (report.get("greeted", []) as Array).duplicate()
	for friend_id: String in greeted:
		if has_method("greet_friend"):
			call("greet_friend", friend_id)
	# Contadores: uma vez por passeio (as linhas antigas leem `walk`/`walk:<rota>`).
	_count("leash_walk")
	_count("leash_walk:" + route)
	_count("leash_paws", paws)
	var held_scares := 0
	for index: int in held:
		if str(events[index].kind) == "scare":
			held_scares += 1
	if held_scares > 0:
		_count("leash_scare_held", held_scares)
	if not held.is_empty():
		_count("calm", held.size())
	_count("leash_score", int(tally.score))
	_count("walk")
	_count("walk:" + route)
	_note_route(route)
	# Passear junto rende o passeio cheio: moedas, experiência e cuidados (felicidade/higiene).
	var walk_rewards: Dictionary = def.get("rewards", {}).duplicate(true)
	walk_rewards.erase("items")
	# Bônus pequeno de moedas pela pontuação (quem não aperta nada não ganha o bônus).
	var played_level := int(plan.get("level", 1))
	if not tutorial and played_level > 1:
		walk_rewards["coins"] = roundi(float(walk_rewards.get("coins", 0)) * (1.0 + float(rules.get("game", {}).get("level_rewards", {}).get("coins_bonus_per_level", 0.0)) * float(played_level - 1)))
	var bonus_ratio := float(rules.get("game", {}).get("score_bonus", {}).get("coins_ratio", 0.0))
	if not tutorial and bonus_ratio > 0.0:
		walk_rewards["coins"] = int(walk_rewards.get("coins", 0)) + roundi(float(walk_rewards.get("coins", 0)) * bonus_ratio * fraction)
	if not coins_full:
		walk_rewards["coins"] = roundi(float(walk_rewards.get("coins", 0)) * float(rules.get("repeat_coins", 1.0)))
	var walk_needs: Dictionary = def.get("needs", {}).duplicate(true)
	if early:
		_count("leash_early")
		walk_rewards["coins"] = roundi(float(walk_rewards.get("coins", 0)) * walked)
		var xp: Dictionary = walk_rewards.get("skill_xp", {})
		for skill: String in xp:
			xp[skill] = roundi(float(xp[skill]) * walked)
		for need_id: String in walk_needs:
			walk_needs[need_id] = roundi(float(walk_needs[need_id]) * walked)
	dog.apply(walk_needs, now())
	_apply_rewards(walk_rewards)
	# Subir de nível: passeio inteiro com 3 patinhas no nível atual (nunca desce).
	var level_new := 0
	var level_gift := {}
	if not early and not tutorial and paws >= 3 and played_level == leash_level(route) and played_level < int(rules.get("game", {}).get("level_rewards", {}).get("max", 10)):
		level_new = played_level + 1
		park.leash_level[route] = level_new
		park.leash_best[route] = 0  # as patinhas do menu contam o melhor resultado do nível atual
		level_gift = leash_level_gift(route, level_new)
		_grant_automatic("leash_level:%s:%d" % [route, level_new], level_gift)
		_count("leash_level_up")
	var level_hint := false
	if not early and not tutorial and paws < 3 and not bool(progress.seen.get("leash_level_hint", false)):
		progress.seen["leash_level_hint"] = true
		level_hint = true
	_diary("walk", str(def.get("name", route)))
	_album_event("walk_returned", {"route": route, "rare": false})
	var level_after := courage_level()
	var result := {"route": route, "paws": paws, "best": best, "courage": courage() - courage_before, "courage_before": courage_before,
			"items": items, "greeted": greeted, "buddy": str(plan.get("buddy", {}).get("id", "")), "first_route": first_route, "level_up": level_after if level_after > level_before else 0,
			"end_world": str(block.get("end_world", "")), "story": story_calmed, "coins": int(walk_rewards.get("coins", 0)), "coins_full": coins_full, "needs": walk_needs,
			"early": early, "progress": walked, "skipped": false,
			"score": int(tally.score), "max_score": int(tally.max_score), "max_combo": int(tally.max_combo),
			"record": int(park.leash_record.get(route, {}).get("score", 0)), "new_record": new_record, "prev_record": prev_record,
			"bones": int(report.get("course", {}).get("bones", 0)), "bones_total": events.filter(func(e: Dictionary) -> bool: return str(e.kind) == "bone").size() if plan.has("course") else 0, "treats": int(report.get("course", {}).get("treats", 0)),
			"level": played_level, "level_new": level_new, "level_gift": level_gift, "level_after": leash_level(route), "level_hint": level_hint, "tutorial": tutorial}
	park.leash_open = {}
	note_play("end", "passeio:" + route, {"nivel": played_level, "estrelas": paws, "pontos": int(tally.score), "combo": int(tally.max_combo),
			"cedo": int(early), "andou": snappedf(walked, 0.01), "ossos": int(result.bones), "subiu": int(leash_level(route) > played_level),
			"recorde": int(new_record), "coragem": int(result.courage)})
	Events.leash_walk_finished.emit(result)
	_changed()
	if int(result.coins) > 0:
		Events.items_gained.emit({}, int(result.coins), Vector2(-1.0, -1.0))
	return result


## Desiste da rodada aberta: devolve a energia e não conta nada.
func cancel_leash_walk(id: String) -> String:
	var open: Dictionary = park.leash_open
	if open.is_empty() or str(open.get("id", "")) != id:
		return "Esse passeio não está aberto"
	dog.apply({"energy": float(open.get("energy", 0))}, now())
	park.leash_open = {}
	note_play("quit", "passeio:" + str(open.get("route", "")))
	_changed()
	return ""


## DEV: começa e termina uma rodada com um relatório montado do plano (perfeito ou sem apertar nada; a história sempre se segura).
func dev_leash_walk(route: String, perfect: bool) -> Dictionary:
	if not BuildInfo.is_dev():
		return {"error": "Só na versão de testes"}
	var plan := start_leash_walk(route)
	if plan.has("error"):
		return plan
	var report := LeashRules.report_for(plan, Database.leash, "perfect" if perfect else "story")
	park.leash_open["started_at"] = now() - float(plan.duration) - 2.0  # o relógio de parede também precisa passar
	return leash_walk_finish(str(plan.id), report)


## DEV: cumpre o que o caminho pede (missões, passeios, degrau de coragem) e enche a energia, para abrir o Passear junto.
func dev_leash_ready(route: String) -> void:
	if not BuildInfo.is_dev():
		return
	var requirements: Dictionary = walk_def(route).get("requirements", {})
	for quest_id: String in requirements.get("quests", []):
		progress.claimed_quests[quest_id] = true
	for key: String in requirements.get("stats", {}):
		progress.stats[key] = maxi(progress.stat(key), int(requirements.stats[key]))
	if requirements.has("courage_level"):
		var missing := courage_points_for(int(requirements.courage_level)) - courage()
		if missing > 0:
			_gain_courage("dev", missing)
	dog.needs["energy"] = 100.0
	dog.updated_at = now()
	_changed()


## DEV: deixa a Bolinha pronta no nível pedido, sem mexer na história (a abertura vale até fechar o jogo).
func dev_ball_ready(level: int) -> void:
	if not BuildInfo.is_dev():
		return
	_dev_ball_open = true
	_yard_pick.erase("ball")
	week.play["ball_level"] = clampi(level, 1, (YardBall.data().levels as Array).size())
	dog.sleeping = false
	_changed()


## DEV: deixa a Chuva de petiscos pronta no nível pedido, sem mexer na história (a abertura vale até fechar o jogo).
func dev_rain_ready(level: int) -> void:
	if not BuildInfo.is_dev():
		return
	_dev_rain_open = true
	_yard_pick.erase("catch")
	week.play["rain_level"] = clampi(level, 1, (YardRain.data().levels as Array).size())
	dog.sleeping = false
	_changed()


## DEV: deixa a Corrida pronta no nível pedido, sem mexer na história (a abertura vale até fechar o jogo).
func dev_run_ready(level: int) -> void:
	if not BuildInfo.is_dev():
		return
	_dev_run_open = true
	_yard_pick.erase("run")
	week.play["run_level"] = clampi(level, 1, (YardRun.data().levels as Array).size())
	dog.sleeping = false
	_changed()


## DEV: deixa o Show pronto no nível pedido, sem mexer na história (a abertura vale até fechar o jogo).
func dev_show_ready(level: int) -> void:
	if not BuildInfo.is_dev():
		return
	_dev_show_open = true
	week.play["show_level"] = clampi(level, 1, (TrickPlay.data().levels as Array).size())
	week.play.erase("show_xp")
	dog.sleeping = false
	_changed()


## DEV: deixa a Aula de qualquer truque pronta (com um biscoito na mochila).
func dev_lesson_ready(id: String) -> void:
	if not BuildInfo.is_dev() or not trick_is_lesson(id):
		return
	_dev_lesson_open = true
	_trick_lesson.clear()
	dog.sleeping = false
	if trick_lesson_cookies().is_empty():
		inventory.add("apple_biscuit", 1)
	_changed()


## DEV: nível 10, 8 selos e mestre = todas as fantasias (voltam a contar como novas).
func dev_show_all_hats() -> void:
	if not BuildInfo.is_dev():
		return
	_dev_show_open = true
	week.play["show_level"] = (TrickPlay.data().levels as Array).size()
	week.play["show_seals"] = maxi(_show_seals(), 8)
	week.play["show_master"] = true
	week.play.erase("show_seen")
	_changed()


## DEV: passa o desafio do dia do Show para o próximo tipo liberado.
func dev_show_new_challenge() -> void:
	if not BuildInfo.is_dev():
		return
	var current := str(_show_challenge_entry().kind)
	var pool := _show_challenge_pool()
	week.play["show_challenge"] = {"day": week_day_number(), "kind": pool[(pool.find(current) + 1) % pool.size()], "have": 0, "done": false}
	_changed()


## DEV: nível 10, 8 selos e mestre = todos os cestinhos (voltam a contar como novos).
func dev_rain_all_skins() -> void:
	if not BuildInfo.is_dev():
		return
	_dev_rain_open = true
	_yard_pick.erase("catch")
	week.play["rain_level"] = (YardRain.data().levels as Array).size()
	week.play["rain_seals"] = maxi(_rain_seals(), 8)
	week.play["rain_master"] = true
	week.play.erase("rain_seen")
	_changed()


## DEV: passa o desafio do dia da Chuva para o próximo tipo liberado.
func dev_rain_new_challenge() -> void:
	if not BuildInfo.is_dev():
		return
	var current := str(_rain_challenge_entry().kind)
	var pool: Array = []
	for def: Dictionary in YardRain.data().challenge.list:
		if yard_rain_level() >= int(def.min_level):
			pool.append(str(def.kind))
	week.play["rain_challenge"] = {"day": week_day_number(), "kind": pool[(pool.find(current) + 1) % pool.size()], "have": 0, "done": false}
	_changed()


## DEV: nível 10, 8 selos e mestre = todas as bolinhas (voltam a contar como novas).
func dev_ball_all_skins() -> void:
	if not BuildInfo.is_dev():
		return
	_dev_ball_open = true
	_yard_pick.erase("ball")
	week.play["ball_level"] = (YardBall.data().levels as Array).size()
	week.play["ball_seals"] = maxi(_ball_seals(), 8)
	week.play["ball_master"] = true
	week.play.erase("ball_seen")
	_changed()


## DEV: sorteia outro desafio do dia.
func dev_ball_new_challenge() -> void:
	if not BuildInfo.is_dev():
		return
	week.play["ball_salt"] = int(week.play.get("ball_salt", 0)) + 1
	week.play.erase("ball_challenge")
	ball_challenge()
	_changed()


func dev_add_courage(amount: int) -> void:
	if not BuildInfo.is_dev():
		return
	_gain_courage("dev", amount)


func dev_reset_courage() -> void:
	if not BuildInfo.is_dev():
		return
	progress.stats.erase("courage")
	for key: String in progress.stats.keys():
		if key.begins_with("courage_level:"):
			progress.stats.erase(key)
	park.level_seen = 0
	park.courage_period = ""
	_changed()


func _prune_moment_periods() -> void:
	var at := week_now() + _dev_moment_offset
	var local := _local_time(at)
	var hour := int(Time.get_time_dict_from_unix_time(local).hour)
	var start := 0
	for entry: Dictionary in Database.growth.moments.periods:
		if hour >= int(entry.start): start = int(entry.start)
	var midnight := local - posmod(local, 86400)
	var previous := moment_period(at - (local - midnight - start * 3600) - 1)
	var current := moment_period()
	for key: String in growth.period_moments.keys():
		if not key.begins_with(current + ":") and not key.begins_with(previous + ":"):
			growth.period_moments.erase(key)


## Única entrada de momentos; xampu passa por ela duas vezes, limitado pelo mesmo teto.
## Nas fases de `moments.uncapped_phases` (a primeira) o teto de momentos por período não vale:
## o primeiro carinho tem que render logo, sem esperar o período seguinte.
func _moments_uncapped() -> bool:
	return growth.phase in Database.growth.moments.get("uncapped_phases", [])


func _gain_moment(pillar: String, source: String, capped: bool, strict: bool = false) -> int:
	if pillar not in ["brave", "smart", "coat"]: return 0
	_prune_moment_periods()
	var key := moment_period() + ":" + pillar
	if capped:
		var used := int(growth.period_moments.get(key, 0))
		if used >= int(Database.growth.moments.period_cap) and (strict or not _moments_uncapped()): return 0
		growth.period_moments[key] = used + 1  # também conta na fase livre, para a fase seguinte não burlar o teto
	growth.moments[pillar] = int(growth.moments.get(pillar, 0)) + 1
	growth.phase_moments[pillar] = int(growth.phase_moments.get(pillar, 0)) + 1
	_count("moment:" + pillar)
	Events.moment_gained.emit(pillar, source)
	return 1


func _moment_source(source: String, key: String = "") -> int:
	var rule: Dictionary = Database.growth.moments.sources.get(source, {})
	if rule.is_empty(): return 0
	var guard := source + (":" + key if key != "" else "")
	if rule.get("first", false):
		if growth.firsts.has(guard): return 0
		growth.firsts[guard] = true
	var gained := 0
	for i in int(rule.qty): gained += _gain_moment(str(rule.pillar), guard, bool(rule.capped))
	return gained


## Comida favorita deste save: fixa pela semente, entre o `favorite_pool`.
func favorite_food() -> String:
	var pool: Array = Database.growth.get("tastes", {}).get("favorite_pool", [])
	if pool.is_empty(): return ""
	return str(pool[growth.taste_seed % pool.size()])


func favorite_found() -> bool:
	var fav := favorite_food()
	return fav != "" and growth.tastes.has(fav)


## Reação fixa pela semente: loved (favorita), liked, odd ou grimace.
func taste_reaction_for(item: String) -> String:
	var rules: Dictionary = Database.growth.get("tastes", {})
	if item == favorite_food(): return "loved"
	if item in rules.get("grimace", []): return "grimace"
	var roll := absi(hash("%d:%s" % [growth.taste_seed, item])) % 100
	var odds: Dictionary = rules.get("odds", {"liked": 60, "odd": 30, "grimace": 10})
	if roll < int(odds.liked): return "liked"
	if roll < int(odds.liked) + int(odds.odd): return "odd"
	return "grimace"


## Primeira prova grava a reação; a favorita reage sempre. Devolve a reação a tocar ("" = nenhuma).
func _taste(item: String) -> String:
	if not Database.growth.has("tastes"): return ""
	var first := not growth.tastes.has(item)
	var reaction := taste_reaction_for(item)
	if reaction == "loved" and progress.stat("arrival_box") > 0:
		_routine_set("favorite", item)
	if first:
		growth.tastes[item] = reaction
		_diary("taste", Database.item_name(item), "taste:" + item)
		if Database.items.get(item, {}).has("growth"):
			PersonalityRules.record(growth, "growth_food", 1, routine_period("daily"))
		Events.taste_discovered.emit(item, reaction)
	elif reaction != "loved":
		return ""
	Events.taste_reacted.emit(item, reaction)
	return reaction


## Comidas que ele ainda não provou e que podem ser a favorita ou estar na Mochila.
func untasted_foods() -> Array[String]:
	var result: Array[String] = []
	var have: Array[String] = []
	var pool: Array = Database.growth.get("tastes", {}).get("favorite_pool", [])
	for id: String in Database.items:
		if not Database.items[id].has("feed") or growth.tastes.has(id): continue
		if inventory.count(id) > 0: have.append(id)
		elif id in pool: result.append(id)
	have.append_array(result)
	return have


# --- Escovar (etapa 12) ---

func brush_owned() -> bool:
	return inventory.count("basic_brush") > 0


func soft_brush_given() -> bool:
	for target: String in growth.delivered:
		if int(growth.delivered[target].get("soft_brush", 0)) > 0: return true
	return false


func brush_error() -> String:
	if not brush_owned(): return "Falta a escovinha"
	if walking(): return away_text()
	if dog.sleeping: return "Shh... ele está dormindo."
	return ""


func brush() -> String:
	var error := brush_error()
	if error != "": return error
	var day := Time.get_date_string_from_unix_time(_local_time())
	growth.brush_days[day] = true
	_count("brush")
	_album_event("brushed")
	_moment_source("brush", day)
	_changed()
	Events.dog_action.emit(&"brush")
	return ""


func note_world_visit(world: String) -> void:
	if walking() or not Database.worlds.has(world) or requirement_error(Database.worlds[world].get("requirements", {})) != "": return
	album_world = world
	_album_event("world_entered", {"world": world})
	_changed()
	if walking() or not Database.worlds.has(world) or requirement_error(Database.worlds[world].get("requirements", {})) != "": return
	var guard := "world:" + world
	if growth.firsts.has(guard): return
	PersonalityRules.record(growth, "world", 1, routine_period("daily"))
	_moment_source("world", world)
	_changed()


func dev_add_moment(id: String) -> void:
	if not BuildInfo.is_dev(): return
	_gain_moment(id, "dev", false)
	_changed()


func dev_set_need(id: String, value: float) -> void:
	if not BuildInfo.is_dev() or not Database.needs.has(id): return
	dog.commit(now())
	dog.needs[id] = clampf(value, 0.0, 100.0)
	_changed()


func dev_next_period() -> void:
	if not BuildInfo.is_dev(): return
	var current := moment_period()
	while moment_period() == current: _dev_moment_offset += 3600.0
	_prune_moment_periods()
	_changed()


func dev_complete_growth_reqs() -> void:
	if not BuildInfo.is_dev(): return
	var info := growth_info()
	if info.next.is_empty():
		return
	var target := str(info.next.id)
	if not growth.done.has(target):
		growth.done[target] = {}
	for row: Dictionary in info.requirements:
		if not growth.done[target].get(str(row.id), false):
			growth.done[target][str(row.id)] = true
			Events.growth_requirement_done.emit(target, str(row.id))
	if not info.ready:
		Events.growth_ready.emit(target)
	_changed()


# --- Pesca ------------------------------------------------------------------
# Regras da pesca na lagoa (docs/plans/pesca_v2): varas, iscas, entrega e recordes. A pescaria em si é o motor
# `LakeFishing`; o ciclo é start_lake_cast → lake_hook → lake_finish (ver "Pesca v2" abaixo).

func fishing_level() -> int:
	return fishing.level(Database.fishing.get("levels", [0]))


func has_rod(id: String) -> bool:
	return fishing.has_rod(id)


## Vara em uso: sempre a melhor que a pessoa tem ("" = nenhuma).
func current_rod() -> String:
	var best := ""
	var best_tier := -1
	for id: String in fishing.rods:
		var tier := int(Database.fishing.get("rods", {}).get(id, {}).get("tier", 0))
		if tier > best_tier:
			best_tier = tier
			best = id
	return best


## Sorteio independente e estável por partida: a mesma semente e o mesmo `salt` dão sempre o mesmo número.
func _fishing_rng(salt: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s" % [int(fishing.cast.get("seed", 0)), salt])
	return rng


func _lower_name(id: String) -> String:
	return Database.item_name(id).to_lower()


func fishing_error() -> String:
	if not farm_lake_open():
		return "Continue a História"
	if current_rod() == "":
		return "Você ainda não tem uma vara"
	if dog.sleeping:
		return "Ele está dormindo"
	if walking():
		return away_text()
	return ""


func choose_bait_error(id: String) -> String:
	if not Database.fishing.get("baits", {}).has(id):
		return "Isca desconhecida"
	var rod := current_rod()
	if rod == "":
		return "Você ainda não tem uma vara"
	if not bait_allowed(rod, id):
		return "Essa vara não usa " + _lower_name(id)
	if bait_resting(id):
		return "O peixe dourado só volta amanhã"
	return "Termine a pesca primeiro" if _fishing_busy() else ""


func choose_bait(id: String) -> String:
	var error := choose_bait_error(id)
	if error != "":
		return error
	fishing.bait = id
	_changed()
	return ""


## Há briga de verdade em andamento (uma interrompida pelo fechamento do app não conta).
func _fishing_busy() -> bool:
	return not fishing.cast.is_empty() and str(fishing.cast.get("state", "")) != "interrupted"


## Missões ativas que pedem peixe (`stat` com chave `fish:<id>` ainda não cumprida).
func _quest_fish_wanted() -> Array[String]:
	var wanted: Array[String] = []
	for quest_id: String in progress.active_steps().values():
		for goal: Dictionary in Database.quests.get(quest_id, {}).get("goals", []):
			var key := str(goal.get("key", ""))
			if str(goal.get("type", "")) == "stat" and key.begins_with("fish:") and progress.stat(key) < int(goal.get("target", 1)):
				wanted.append(key.trim_prefix("fish:"))
	return wanted


## Entrega de um peixe pescado (o espaço já foi conferido): inventário,
## recorde, XP, contadores, momento e álbum. Fecha a partida. `size` = {cm, class, index, qty}. Devolve {first, previous_cm, record, xp, level_up, level}.
func _deliver_fish(fish_id: String, size: Dictionary, perfect: bool, bait: String) -> Dictionary:
	var config: Dictionary = Database.fishing
	var def: Dictionary = config.fish[fish_id]
	var level_before := fishing_level()
	inventory.add(fish_id, int(size.qty))
	var record: Dictionary = fishing.records.get(fish_id, {})
	var first := record.is_empty()
	var previous_cm := float(record.get("best_cm", 0.0))
	if first:
		record = {"best_cm": 0.0, "best_class": "", "count": 0, "gigantes": 0, "perfects": 0, "first_at": now()}
	record.count = int(record.count) + 1
	if size.class == "giant":
		record.gigantes = int(record.gigantes) + 1
	if perfect:
		record.perfects = int(record.perfects) + 1
	if float(size.cm) > float(record.best_cm):
		record.best_cm = float(size.cm)
		record.best_class = str(size.class)
	fishing.records[fish_id] = record
	var cls: Dictionary = config.classes[int(size.index)]
	var gain := roundi(float(def.xp) * float(cls.get("xp", 1.0)) * (float(config.perfect_xp_mult) if perfect else 1.0))
	fishing.xp += gain
	if int(size.index) >= 2:
		fishing.since_large = 0
	else:
		fishing.since_large += 1
	_count("fish")
	_count("fish:" + fish_id)
	_recipe_source("fish")
	_count("fish_size:" + str(size.class))
	_count("fish_size:%s:%s" % [size.class, fish_id])
	if bait in ["bait_dough", "bait_lure"]:
		_count("fish_big")  # peixe de vara melhor (carpa, pacu, tambaqui...): o "peixe grande" do ensopado (capítulo 16)
	if size.class == "giant":
		_count("fish_size:large")
		_count("fish_size:large:" + fish_id)
		_count("fish_gigante")
	if perfect:
		_count("fish_perfect")
	if first:
		_moment_source(str(config.moment_first.source), fish_id)
	fishing.cast = {}
	var level_after := fishing_level()
	Events.fish_caught.emit(fish_id, float(size.cm), str(size.class), previous_cm)
	_album_event("fished", {"item": fish_id})
	_changed()
	return {"first": first, "previous_cm": previous_cm, "record": float(size.cm) > previous_cm, "xp": gain, "level_up": level_after > level_before, "level": level_after}


func release_fish_error() -> String:
	var c: Dictionary = fishing.cast
	return "" if str(c.get("state", "")) == "fighting" and c.has("pending_result") else "Não há peixe para soltar"


## Desiste do peixe que não cabia: sem prêmio, a isca já foi.
func release_fish() -> String:
	var error := release_fish_error()
	if error != "":
		return error
	_count("fish_release")
	fishing.cast = {}
	_changed()
	return ""


## Fecha a partida em qualquer estado (app fechado, troca de aba): devolve a isca se já tinha sido gasta.
func cancel_fishing() -> String:
	var c: Dictionary = fishing.cast
	if c.is_empty():
		return ""
	if bool(c.get("spent", false)):
		inventory.add(str(c.bait), 1)
	if bool(c.get("shiny", false)):
		fishing.shiny["visit"] = str(c.fish)  # saiu sem brigar até o fim: o raro continua por ali
	fishing.cast = {}
	_changed()
	return ""


## Ao carregar: briga sem resultado guardado devolve a isca e fica "interrupted" (o peixe continua no save,
## mas já dá para lançar de novo).
func _settle_fishing_on_load() -> void:
	var c: Dictionary = fishing.cast
	if not c.is_empty():
		match str(c.get("state", "")):
			"fighting":
				if not c.has("pending_result"):
					if bool(c.get("spent", false)):
						inventory.add(str(c.bait), 1)
						c["spent"] = false
					if bool(c.get("shiny", false)):
						fishing.shiny["visit"] = str(c.fish)
					c["state"] = "interrupted"
			"interrupted":
				pass
			_:
				fishing.cast = {}


## Dá a vara (recompensa de missão/loja/receita). Conta `rod:<id>`; devolve se era nova.
func give_rod(id: String) -> bool:
	if not Database.fishing.get("rods", {}).has(id) or fishing.has_rod(id):
		return false
	fishing.rods.append(id)
	_count("rod:" + id)
	return true


# --- Tutorial da pesca (a tela é o `LakeTutorial`) ---------------------------------------------

func fishing_tutorial_step() -> int:
	return int(fishing.tutorial.get("step", 0))


func fishing_tutorial_done() -> bool:
	return bool(fishing.tutorial.get("done", false))


## Coisas da lagoa que a pessoa já fez ou já viu ("dropped", "called", "red"...): as ajudas da primeira vez somem.
## Gravar não salva na hora (vai junto na próxima mudança).
func lake_lesson(key: String, fallback: Variant = false) -> Variant:
	return fishing.lessons.get(key, fallback)


func learn_lake(key: String, value: Variant = true) -> void:
	fishing.lessons[key] = value


## Só avança (nunca volta) e só enquanto o tutorial não terminou.
func advance_fishing_tutorial(step: int) -> void:
	if fishing_tutorial_done() or step <= fishing_tutorial_step():
		return
	fishing.tutorial["step"] = clampi(step, 0, 13)
	_changed()


func finish_fishing_tutorial() -> void:
	if fishing_tutorial_done():
		return
	fishing.tutorial["step"] = 13
	fishing.tutorial["done"] = true
	_changed()


func dev_give_rod(id: String) -> void:
	if not BuildInfo.is_dev():
		return
	give_rod(id)
	fishing.tutorial["done"] = true
	_changed()


func dev_give_baits() -> void:
	if not BuildInfo.is_dev():
		return
	for id: String in Database.fishing.get("baits", {}):
		inventory.add(id, 10)
	_changed()


func dev_fish_xp(amount: int) -> void:
	if not BuildInfo.is_dev():
		return
	fishing.xp = maxi(0, fishing.xp + amount)
	_changed()


func dev_reset_fishing() -> void:
	if not BuildInfo.is_dev():
		return
	fishing = FishingState.new()
	_changed()


# --- Pesca v2: a lagoa viva ---------------------------------------------------------------
# Motor em `LakeFishing` (passo fixo); aqui: validações, gasto da isca, entrega,
# conhecimento, peças, almanaque, lendas, desafio do dia e boias (docs/plans/pesca_v2/03_MOTOR.md).

var _lake: Dictionary = {}  ## {plan} da linha na água (não vai para o save)
var _dev_lake_open := false
var _dev_lake_legend := ""


func has_piece(id: String) -> bool:
	return fishing.pieces.has(id)


func give_piece(id: String) -> bool:
	if not Database.fishing.get("pieces", {}).has(id) or fishing.pieces.has(id):
		return false
	fishing.pieces.append(id)
	_count("piece:" + id)
	if fishing.piece == "":
		fishing.piece = id
	return true


func choose_piece_error(id: String) -> String:
	if id != "" and not fishing.pieces.has(id):
		return "Você ainda não tem essa ajuda"
	return "Termine a pesca primeiro" if _fishing_busy() else ""


## "" tira a peça.
func choose_piece(id: String) -> String:
	var error := choose_piece_error(id)
	if error != "":
		return error
	fishing.piece = id
	_changed()
	return ""


func lake_open_error() -> String:
	if not _dev_lake_open:
		return fishing_error()
	if current_rod() == "":
		return "Você ainda não tem uma vara"
	if dog.sleeping:
		return "Ele está dormindo"
	return away_text() if walking() else ""


## A isca pode ir para a água agora? ("" = pode.)
func lake_bait_error(id: String) -> String:
	if id == "" or not bait_allowed(current_rod(), id):
		return "Precisa de uma vara melhor" if id != "" else "Escolha a isca"
	if inventory.count(id) <= 0:
		return "Sem " + _lower_name(id)
	return "O peixe dourado só volta amanhã" if bait_resting(id) else ""


func lake_cast_error(piece: String = "") -> String:
	var error := lake_open_error()
	if error != "":
		return error
	if _fishing_busy():
		return "Já tem uma pesca em andamento"
	error = lake_bait_error(fishing.bait)
	if error != "":
		return error
	if piece != "" and not fishing.pieces.has(piece):
		return "Você ainda não tem essa ajuda"
	return ""


## Hora da lagoa pelo relógio do aparelho.
func lake_hour() -> String:
	var hour := int(posmod(_local_time(week_now()), 86400) / 3600)
	if hour >= 5 and hour < 12:
		return "morning"
	return "afternoon" if hour >= 12 and hour < 18 else "night"


## Peixes que as missões ativas pedem: {ids, large} (a hora não vale para eles).
func _lake_wants() -> Dictionary:
	var ids: Array[String] = _quest_fish_wanted()
	var large := false
	for quest_id: String in progress.active_steps().values():
		for goal: Dictionary in Database.quests.get(quest_id, {}).get("goals", []):
			var key := str(goal.get("key", ""))
			if str(goal.get("type", "")) != "stat" or progress.stat(key) >= int(goal.get("target", 1)):
				continue
			if key.begins_with("fish_size:large") or key.begins_with("fish_size:giant") or key == "fish_big" or key == "fish_gigante":
				large = true
				var id := key.get_slice(":", 2) if key.begins_with("fish_size:") else ""
				if id != "" and id not in ids:
					ids.append(id)
	var guarantees: Dictionary = Database.fishing.get("story_guarantee", {})
	for id: String in guarantees:
		var bait := str(Database.fishing.fish[id].bait)
		if fishing.record(id).is_empty() and int(fishing.bait_casts.get(bait, 0)) >= int(guarantees[id]) - 1 and id not in ids:
			ids.append(id)
	return {"ids": ids, "large": large}


## Peixes que as missões pedem agora (o mapa das estrelas aponta para eles).
func lake_asked() -> Array:
	return _lake_wants().ids


## Isca do peixe que uma missão pede agora ("" = nenhuma): fica marcada na caixa e já vem escolhida.
func lake_wish_bait() -> String:
	var wants := _lake_wants()
	for id: String in wants.ids:
		return str(LakeFishing.species_def(id).bait)
	return "bait_dough" if bool(wants.large) and fishing.has_rod("reel_rod") else ""


func _legend_tried_today() -> bool:
	for id: String in fishing.legends:
		if int(fishing.legends[id].get("day", -1)) == week_day_number():
			return true
	return false


## Lenda que ronda a lagoa nesta pescaria ("" = nenhuma): do nível 5 em diante, no máximo uma por dia, e só no fundo
## de uma isca que a pessoa tem.
func _lake_legend(rng: RandomNumberGenerator) -> String:
	if _dev_lake_legend != "":
		return _dev_lake_legend
	if not fishing.tutorial.done or not LakeFishing.feature("legend", fishing_level()) or _legend_tried_today():
		return ""
	var pool: Array = []
	for id: String in Database.fishing.get("legends", {}):
		if lake_bait_error(str(LakeFishing.species_def(id).bait)) == "":
			pool.append(id)
	if pool.is_empty() or rng.randf() >= float(LakeFishing.data().plan.legend_chance):
		return ""
	return str(pool[rng.randi_range(0, pool.size() - 1)])


## Começa uma pescaria: devolve o plano da lagoa ({} = ver `lake_cast_error`). NÃO gasta a isca. A lagoa tem peixe nos
## três fundos, então trocar a isca no meio é só `LakeFishing.Run.set_bait` (menos a minhoca gorda, que pede outro plano).
## `piece` = ajuda desta pescaria ("" = nenhuma) e fica escolhida. `target` = o peixe tocado no mapa das estrelas: vem com certeza.
func start_lake_cast(piece: String = "", target: String = "") -> Dictionary:
	if lake_cast_error(piece) != "":
		return {}
	fishing.piece = piece
	var best := current_rod()
	# A vara da mão é a da água escolhida; o baú do fundo conta a melhor que a pessoa tem.
	var rod := str(LakeStars.rod_of(str(LakeFishing.data().bait_band[fishing.bait])).id) if LakeStars.active() else best
	var seed_value := hash("lake:%s:%d:%d" % [growth.taste_seed, fishing.seq, int(now() * 1000.0)])
	fishing.seq += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:opts" % seed_value)
	var wants := _lake_wants()
	if target != "" and (lake_fish_open(target) or target in wants.ids or not LakeStars.goals(target).size() > 0):
		(wants.ids as Array).erase(target)
		(wants.ids as Array).push_front(target)
	var chest: Dictionary = Database.fishing.get("chest", {})
	var rods: Dictionary = Database.fishing.rods
	var plan := LakeFishing.plan({
		"level": fishing_level(), "seed": seed_value, "rod": rod, "bait": fishing.bait, "piece": piece,
		"hour": lake_hour(), "streak": fishing.streak, "wanted": wants.ids, "well": _lake_well(), "tutorial": not fishing.tutorial.done,
		"legend": _lake_legend(rng), "help": _lake_help(), "rare_wait": fishing.rare_wait, "closed": _lake_closed(),
		"chest_ok": fishing.tutorial.done and int(rods[best].tier) >= int(rods.get(str(chest.get("from_rod", "")), {}).get("tier", 99)),
	})
	plan["n"] = fishing.seq - 1
	if fishing.tutorial.done and str(plan.bait) != str(secret_config().get("bait", "")):
		fishing.rare_wait = 0 if bool(plan.rare) else fishing.rare_wait + 1  # sorte que acumula
	if fishing.tutorial.done and tiro_animated():
		_add_animated_bubble(plan)
	if target != "" and target == lake_visit():
		for row: Dictionary in plan.fish:
			if str(row.id) == target and bool(row.keep):
				row["shiny"] = true
				break
	_lake = {"plan": plan}
	_changed()
	return plan


## Tiro animado: uma bolha com moedas a mais, no caminho da isca (vai no plano, então o `replay` refaz igual).
func _add_animated_bubble(plan: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:animated" % int(plan.seed))
	var prize: Dictionary = LakeFishing.data().bubbles.prizes[0]
	(plan.bubbles as Array).append({"id": (plan.bubbles as Array).size(), "x": snappedf(rng.randf_range(110.0, 250.0), 1.0),
			"y": snappedf(rng.randf_range(90.0, 200.0), 1.0),
			"coins": rng.randi_range(int(prize.coins[0]), int(prize.coins[1])), "items": {}, "chest": false, "animated": true})


func lake_plan() -> Dictionary:
	return _lake.get("plan", {})


## Isca que o peixe `i` do plano mordeu (a do fundo dele).
func lake_hook_bait(i: int) -> String:
	var row: Dictionary = lake_plan().fish[i]
	return LakeFishing.GOLDEN_BAIT if str(row.id) == LakeFishing.GOLDEN else LakeFishing.bait_of(str(row.band))


func lake_hook_error(i: int) -> String:
	var plan := lake_plan()
	if plan.is_empty():
		return "A linha não está na água"
	if _fishing_busy():
		return "Já tem uma pesca em andamento"
	if i < 0 or i >= (plan.fish as Array).size():
		return "Esse peixe não está na lagoa"
	return lake_bait_error(lake_hook_bait(i))


## Fisgou: gasta a isca que ele mordeu (a artificial só às vezes; no tutorial nunca) e grava o peixe.
func lake_hook(i: int) -> String:
	var error := lake_hook_error(i)
	if error != "":
		return error
	var plan := lake_plan()
	var row: Dictionary = plan.fish[i]
	var id := str(row.id)
	var bait := lake_hook_bait(i)
	var c := {"lake": true, "seed": int(plan.seed), "n": int(plan.n), "bait": bait, "rod": str(plan.rod), "fish": id,
			"state": "fighting", "spent": false, "chest": false, "at": now(), "i": i}
	fishing.cast = c
	note_play("open", "pesca:" + id, {"isca": bait, "vara": str(plan.rod), "estrelas_antes": _star_sum(lake_fish_stars(id))})
	if bool(row.get("shiny", false)):
		c["shiny"] = true
		fishing.shiny["visit"] = ""  # o raro só dá uma chance
	var keep := float(Database.fishing.baits.get(bait, {}).get("keep_chance", 0.0))
	if fishing.tutorial.done and (keep <= 0.0 or _fishing_rng("keep").randf() >= keep):
		inventory.remove(bait, 1)
		c["spent"] = true
	if bait == str(secret_config().get("bait", "")):
		week.golden_day = week_day()
	fishing.bait_casts[bait] = int(fishing.bait_casts.get(bait, 0)) + 1
	if bool(row.legend):
		var entry: Dictionary = fishing.legends.get(id, {"count": 0, "best_at": 0.0, "day": 0})
		entry["day"] = week_day_number()
		fishing.legends[id] = entry
	else:
		_note_fish_seen(id)
	var met := _fish_met(id)
	met["seen"] = true
	met["tried"] = int(met.tried) + 1
	_count("fish_hook")
	_changed()
	return ""


## Fecha a briga pelo relatório (`LakeFishing.Run.report()`). Devolve {} se não há o que fechar. Com a geladeira
## cheia o resultado fica guardado (`full` = motivo): chame de novo depois de abrir espaço ou `release_fish()`.
## {caught, fish, legend, cm, class, qty, perfect, paws, first, record, previous_cm, xp, level, level_up, streak,
## bubbles, items, chest, coins, full, reason, why (chave de `LAKE_WHY`), help (ajuda que resolve), challenge {have, need,
## done_now}, almanac [fundos completados], new_floats}
func lake_finish(report: Dictionary = {}, live: LakeFishing.Run = null) -> Dictionary:
	var c: Dictionary = fishing.cast
	if not bool(c.get("lake", false)) or str(c.get("state", "")) != "fighting":
		return {}
	if c.has("pending_result"):
		return _lake_deliver((c.pending_result as Dictionary).duplicate(true))
	var plan := lake_plan()
	if plan.is_empty() or int(report.get("seed", plan.get("seed", -1))) != int(plan.seed):
		return {}
	var run := live
	if run == null or not run.finished() or int(run.plan.get("seed", -1)) != int(plan.seed):
		run = LakeFishing.replay(plan, report)
	if not run.finished() or run.hooked != int(c.i):
		return {}
	var data := run.result()
	var id := str(c.fish)
	var out := {"caught": bool(data.caught), "fish": id, "legend": bool(data.legend), "cm": float(data.cm), "class": str(data["class"]),
			"class_index": int(data.class_index), "qty": int(data.qty), "perfect": bool(data.perfect), "paws": int(data.paws),
			"knots_lost": int(data.knots_lost), "q": float(data.q), "size": float(data.size), "weak": str(data.weak), "first": false, "record": false, "previous_cm": 0.0, "xp": 0,
			"level": fishing_level(), "level_up": false, "streak": fishing.streak, "bubbles": (data.bubbles as Array).size(),
			"items": {}, "chest": {}, "coins": 0, "full": "", "reason": str(data.reason), "why": str(data.why), "help": lake_help_for(run), "piece": run.piece,
			"challenge": {}, "almanac": [], "new_floats": [],
			"quick": bool(data.perfect_hook), "calm": run.lake.scares == 0 and run.lake.spat == 0, "night": str(plan.hour) == "night",
			"shiny": bool(c.get("shiny", false)), "stars": [], "new_stars": [], "visit": ""}
	_lake_bubbles(c, data, out)
	for miss in run.lake.spat:
		_count("fish_miss")
	if id == str(secret_config().get("fish", "")) and bool(out.caught) and bool(secret_config().get("need_perfect", true)) and not bool(out.perfect):
		out.caught = false
		out.reason = "golden"
		out.why = "golden"
		out.qty = 0
		out.paws = 0
	return _lake_deliver(out)


func _lake_bubbles(c: Dictionary, data: Dictionary, out: Dictionary) -> void:
	var loot := {"coins": 0, "items": {}}
	for prize: Dictionary in data.bubbles:
		loot.coins += int(prize.coins)
		for item: String in prize.items:
			loot.items[item] = int(loot.items.get(item, 0)) + int(prize.items[item])
		_count("fish_bubble")
	if not (data.bubbles as Array).is_empty() and bool(_grant_automatic("lake_bubbles:%d" % int(c.n), loot).paid):
		out.coins += int(loot.coins)
		out.items = loot.items
	if bool(data.chest):
		var chest := Loot.roll(Database.fishing.chest.loot, 1, hash("%d:chest" % int(c.seed)))
		if bool(_grant_automatic("fish_chest:%d" % int(c.n), chest).paid):
			out.chest = chest
			_count("fish_chest")


func _lake_deliver(out: Dictionary) -> Dictionary:
	var c: Dictionary = fishing.cast
	var id := str(out.fish)
	var rewards: Dictionary = LakeFishing.data().rewards
	var floats_before := _lake_float_ids()
	var level_before := fishing_level()
	if not bool(out.caught):
		var lost := _fish_met(id)
		lost["lost"] = int(lost.lost) + 1
		lost["why"] = str(out.get("why", ""))
		if not bool(out.legend):
			_count("fish_escape")
			_count("fish_escape:" + id)
		fishing.xp += int(rewards.escape_xp)
		fishing.streak = 0
		fishing.cast = {}
		out.xp = int(rewards.escape_xp)
	elif bool(out.legend):
		var entry: Dictionary = fishing.legends.get(id, {"count": 0, "best_at": 0.0, "day": 0})
		out.first = int(entry.count) == 0
		entry["count"] = int(entry.count) + 1
		entry["best_at"] = now()
		fishing.legends[id] = entry
		_fish_met(id)["lost"] = 0
		var prize := int(rewards.legend_first_coins) if out.first else int(rewards.legend_coins)
		coins += prize
		out.coins += prize
		out.xp = int(rewards.legend_xp)
		fishing.xp += int(out.xp)
		fishing.streak += 1
		fishing.cast = {}
		_count("legend")
		_count("legend:" + id)
		_lake_challenge(out)
		_album_event("fished", {"item": id})
	else:
		var full := storage_error({id: int(out.qty)})
		if full != "":
			c["pending_result"] = out.duplicate(true)
			out.full = full
			_changed()
			return out
		out.full = ""
		_fish_met(id)["lost"] = 0
		var size := {"cm": float(out.cm), "class": str(out["class"]), "index": int(out.class_index), "qty": int(out.qty)}
		var bait := str(c.bait)
		fishing.known[id] = maxi(fish_known(id), 3 if bool(out.perfect) else 2)
		fishing.streak += 1
		var stars_before := lake_fish_stars(id)
		var info := _deliver_fish(id, size, bool(out.perfect), bait)
		out.first = info.first
		out.previous_cm = info.previous_cm
		out.record = info.record
		out.xp = info.xp
		var piece_used := str(out.get("piece", ""))
		if piece_used != "" and piece_used == str(Database.fishing.fish.get(id, {}).get("piece", "")):
			_count("fish_piece")
		_lake_challenge(out)
		_lake_almanac(out)
		_note_lake_stars(out, stars_before)
		var earned := LakeStars.earned(id, out)
		if earned.size() > 1 and earned[1]:
			_count("fish_well")  # cada peixe bem pescado; `lake_well` conta espécies
		var home := str(LakeStars.place_of(id).get("id", ""))
		if home != "":
			_count("fish_place:" + home)
		if not fishing.tutorial.done:
			finish_fishing_tutorial()
	out["visit"] = _roll_lake_visit()
	out.streak = fishing.streak
	out.level = fishing_level()
	out.level_up = out.level > level_before
	for float_name: String in _lake_float_ids():
		if float_name not in floats_before:
			out.new_floats.append(float_name)
	note_play("end", "pesca:" + id, _lake_note(out))
	_changed()
	return out


func _star_sum(stars: Array) -> int:
	return stars.reduce(func(sum: int, on: Variant) -> int: return sum + int(bool(on)), 0)


func _lake_note(out: Dictionary) -> Dictionary:
	var data := {"pegou": int(bool(out.caught)), "raro": int(bool(out.get("shiny", false)))}
	if bool(out.caught):
		data.merge({"estrelas": _star_sum(LakeStars.earned(str(out.fish), out)) if not bool(out.legend) else 0, "novas": (out.new_stars as Array).size(),
				"cm": snappedf(float(out.cm), 0.1), "tamanho": str(out["class"]), "qtd": int(out.qty), "recorde": int(bool(out.get("record", false)))})
	else:
		data["porque"] = str(out.get("why", ""))
	return data


## Sair da lagoa: recolhe a linha (devolve a isca se já tinha fisgado) e zera a sequência. Um peixe que espera
## espaço na geladeira continua guardado.
func cancel_lake() -> void:
	var c: Dictionary = fishing.cast
	if bool(c.get("lake", false)) and not c.has("pending_result"):
		if str(c.get("state", "")) == "fighting":
			note_play("quit", "pesca:" + str(c.get("fish", "")))
		cancel_fishing()
	_lake = {}
	fishing.streak = 0
	_changed()


# --- Caderno e almanaque ---

## Conta a primeira vez que o almanaque é aberto (missão da vovó).
func note_almanac_open() -> void:
	if progress.stat("almanac_open") > 0:
		return
	_count("almanac_open")
	_changed()


## 0 nunca visto · 1 fisgou uma vez · 2 pegou · 3 pegou com três patinhas (saves antigos pelos recordes).
func fish_known(id: String) -> int:
	var record := fishing.record(id)
	var base := 0
	if int(record.get("count", 0)) > 0:
		base = 3 if int(record.get("perfects", 0)) > 0 else 2
	return maxi(base, int(fishing.known.get(id, 0)))


func _note_fish_seen(id: String) -> void:
	fishing.known[id] = maxi(1, fish_known(id))


## O que já se viveu com a espécie: {seen, tried, lost (escapadas desde a última pega), why}.
func _fish_met(id: String) -> Dictionary:
	if not fishing.met.has(id):
		var old := fish_known(id) >= 1
		fishing.met[id] = {"seen": old, "tried": 1 if old else 0, "lost": 0, "why": ""}
	return fishing.met[id]


## O peixe apareceu na água, na tela: abre "Para chamar" no almanaque.
func note_fish_sighted(id: String) -> void:
	if bool(fishing.met.get(id, {}).get("seen", false)):
		return
	_fish_met(id)["seen"] = true
	_changed()


## O "?" dele encheu pela metade ou ele mordeu: abre "Para vencer".
func note_fish_tried(id: String) -> void:
	if int(fishing.met.get(id, {}).get("tried", 0)) > 0:
		return
	var met := _fish_met(id)
	met["seen"] = true
	met["tried"] = 1
	_changed()


## O que faltou quando ele escapou, sempre dizendo o que o dedo faz.
const LAKE_WHY := {"off": "Siga a patinha com o dedo", "edge": "Leve ele de volta para o verde", "red": "Ficou vermelha? Tire o dedo",
		"free": "Dourada? Segure e siga", "idle": "Grudou? Sacuda sem parar", "golden": "Este só vale sem perder nenhum nó"}


## A ajuda (que a pessoa tem e não está usando) que resolve o que deu errado nesta pescaria; "" = nenhuma.
func lake_help_for(run: LakeFishing.Run) -> String:
	var fails: Array[String] = []
	if run.state == "escaped":
		fails.append(run.duel.last_fail)
	if run.lake.scares >= 2:
		fails.append("scare")
	if run.lake.spat >= 1:
		fails.append("spit")
	if run.lake.lost - run.lake.spat >= 2:
		fails.append("far")
	for why in fails:
		var help := LakeFishing.help_for_fail(why, fishing.pieces, run.piece)
		if help != "":
			return help
	return ""


## Dicas já abertas: {call, fight, last}; "" = ainda não.
func fish_tips(id: String) -> Dictionary:
	var def := LakeFishing.species_def(id)
	var met: Dictionary = fishing.met.get(id, {})
	var known := fish_known(id) if Database.fishing.get("fish", {}).has(id) else int(fishing.legends.get(id, {}).get("count", 0))
	var last := ""
	if int(met.get("lost", 0)) > 0:
		last = str(LAKE_WHY.get(str(met.get("why", "")), ""))
	return {"call": str(def.get("tip_call", "")) if bool(met.get("seen", false)) or known > 0 else "",
			"fight": str(def.get("tip_fight", "")) if int(met.get("tried", 0)) > 0 or known > 0 else "", "last": last}


## Ajuda pela tentativa: quem escapou sem nunca ter sido pego vem com mais nós e aviso mais longo.
func _lake_help() -> Dictionary:
	var help := {}
	for id: String in fishing.met:
		var lost := int(fishing.met[id].get("lost", 0))
		if lost <= 0:
			continue
		if Database.fishing.get("legends", {}).has(id):
			if int(fishing.legends.get(id, {}).get("count", 0)) == 0:
				help[id] = {"knots": 1, "warn": 1.0}
		elif fishing.record(id).is_empty():
			help[id] = {"knots": mini(2, lost), "warn": 1.0 + minf(0.3, 0.15 * lost)}
	return help


## {raso, meio, fundo: {total, seen, caught, gold, fish: [{id, known, best_cm, count}]},
##  lendas: {total, seen, caught, fish: [{id, known, count, best_at}]}, golden, total, caught, gold}
func almanac_info() -> Dictionary:
	var out := {"total": 0, "caught": 0, "gold": 0}
	for band: String in LakeFishing.BANDS:
		var entry := {"total": 0, "seen": 0, "caught": 0, "gold": 0, "fish": []}
		for id: String in Database.fishing.fish:
			var def: Dictionary = Database.fishing.fish[id]
			if str(def.zone) != band or bool(def.get("secret", false)):
				continue
			var level := fish_known(id)
			var record := fishing.record(id)
			entry.total += 1
			entry.seen += int(level >= 1)
			entry.caught += int(level >= 2)
			entry.gold += int(level >= 3)
			entry.fish.append({"id": id, "known": level, "best_cm": float(record.get("best_cm", 0.0)), "count": int(record.get("count", 0))})
		out[band] = entry
		out.total += entry.total
		out.caught += entry.caught
		out.gold += entry.gold
	var legends := {"total": 0, "seen": 0, "caught": 0, "fish": []}
	for id: String in Database.fishing.get("legends", {}):
		var saved: Dictionary = fishing.legends.get(id, {})
		var count := int(saved.get("count", 0))
		var level := 2 if count > 0 else (1 if not saved.is_empty() else 0)
		legends.total += 1
		legends.seen += int(level >= 1)
		legends.caught += int(count > 0)
		legends.fish.append({"id": id, "known": level, "count": count, "best_at": float(saved.get("best_at", 0.0))})
	out["lendas"] = legends
	out["golden"] = fish_known(str(secret_config().get("fish", "fish_golden")))
	return out


## Fundo completo (os seis pegos): moedas uma vez.
func _lake_almanac(out: Dictionary) -> void:
	var info := almanac_info()
	for band: String in LakeFishing.BANDS:
		if int(info[band].caught) < int(info[band].total):
			continue
		var prize := int(LakeFishing.data().rewards.almanac_coins)
		if bool(_grant_automatic("almanac:" + band, {"coins": prize}).paid):
			out.coins += prize
			out.almanac.append(band)


# --- Estrelas da pesca (docs/plans/pesca_estrelas/README.md) ---

## As três estrelas de um peixe: pegou, pescou bem, gigante. O que os recordes já provam vale para saves antigos.
func lake_fish_stars(id: String) -> Array[int]:
	if LakeStars.goals(id).is_empty():
		return []
	var saved: Array = fishing.stars.get(id, [0, 0, 0])
	var record := fishing.record(id)
	var out: Array[int] = [int(int(saved[0]) > 0), int(int(saved[1]) > 0), int(int(saved[2]) > 0)]
	if int(record.get("count", 0)) > 0:
		out[0] = 1
		if int(record.get("perfects", 0)) > 0:
			out[1] = 1
		if float(record.get("best_cm", 0.0)) >= LakeGrowth.giant_cm(id):
			out[2] = 1
	return out


## Já pegou o raro deste peixe? Vale mais estrelas, além das três.
func lake_fish_rare(id: String) -> bool:
	return int(fishing.shiny.get("caught", {}).get(id, 0)) > 0


## Peixes que a pessoa já pescou bem: deles pode vir o gigante.
func _lake_well() -> Array[String]:
	var out: Array[String] = [LakeFishing.GOLDEN]
	for one: Dictionary in LakeStars.places():
		for id: String in one.fish:
			if lake_fish_stars(id)[1] > 0:
				out.append(id)
	return out


## Estrelas de um fundo ("raso", "meio", "fundo") ou de todos ("").
func lake_star_total(band: String = "") -> int:
	var sum := 0
	for one: Dictionary in LakeStars.places():
		if band == "" or str(one.band) == band:
			for id: String in one.fish:
				for star in lake_fish_stars(id):
					sum += star
				if lake_fish_rare(id):
					sum += LakeStars.rare_stars()
	return sum


## Quantos peixes diferentes já foram pescados bem, vieram gigantes ou raros.
func lake_star_kinds() -> Dictionary:
	var out := {"well": 0, "giant": 0, "rare": 0}
	for one: Dictionary in LakeStars.places():
		for id: String in one.fish:
			var on := lake_fish_stars(id)
			if on.is_empty():
				continue
			out.well += on[1]
			out.giant += on[2]
			out.rare += int(lake_fish_rare(id))
	return out


func lake_place_error(id: String) -> String:
	var one := LakeStars.place(id)
	if one.is_empty():
		return "Esse canto não existe"
	# Quem já fez a vara na bancada entra na água dela sem esperar as estrelas.
	if int(one.need) <= 0 or fishing.places.has(id) or (one.has("rod") and fishing.has_rod(str(one.rod))):
		return ""
	var left := int(one.need) - lake_star_total()
	if left > 0:
		return "Falta só 1 estrela" if left == 1 else "Faltam %d estrelas" % left
	return "Abra o baú"


func lake_place_open(id: String) -> bool:
	return lake_place_error(id) == ""


## O peixe pode ser procurado? O canto dele está aberto ou ele já foi pego antes de as estrelas existirem.
func lake_fish_open(id: String) -> bool:
	var one := LakeStars.place_of(id)
	return not one.is_empty() and (not LakeStars.active() or lake_place_open(str(one.id)) or fish_known(id) >= 2)


## Peixes que ficam fora da água até as estrelas abrirem o canto deles. Fundo com tudo fechado não entra: a isca não chega
## lá, e na tela eles seguem como vultos.
func _lake_closed() -> Array[String]:
	var out: Array[String] = []
	if LakeStars.active():
		var reached := {}
		for one: Dictionary in LakeStars.places():
			reached[one.band] = bool(reached.get(one.band, false)) or lake_place_open(str(one.id))
		for one: Dictionary in LakeStars.places():
			if not reached[one.band]:
				continue
			for id: String in one.fish:
				if not lake_fish_open(id):
					out.append(id)
	return out


## Canto que já tem as estrelas e espera o toque no baú ("" = nenhum).
func lake_place_ready() -> String:
	for one: Dictionary in LakeStars.places():
		if int(one.need) > 0 and lake_place_error(str(one.id)) == "Abra o baú":
			return str(one.id)
	return ""


## Abre o canto e paga o baú uma vez. Devolve {} se ainda não dá, ou {coins, items, piece, rod, fish (os peixes novos)}.
## Nas águas novas (Meio e Fundo) quem vem no baú é a vara.
func open_lake_place(id: String) -> Dictionary:
	if lake_place_ready() != id or id == "":
		return {}
	var one := LakeStars.place(id)
	var rewards: Dictionary = (one.get("rewards", {}) as Dictionary).duplicate(true)
	fishing.places.append(id)
	_grant_automatic("lake_place:" + id, rewards)
	var piece := str(one.get("piece", ""))
	if piece != "" and not give_piece(piece):
		piece = ""  # já tinha comprado essa ajuda
	var rod := str(one.get("rod", ""))
	if rod != "":
		give_rod(rod)
	_count("lake_place:" + id)
	_changed()
	return {"coins": int(rewards.get("coins", 0)), "items": rewards.get("items", {}), "piece": piece, "rod": rod, "fish": (one.fish as Array).duplicate()}


## O mapa da lagoa inteira, só para ler: {stars, need (o próximo canto), total, ready, visit,
## places: [{id, name, band, rod, need, open, error, fish: [{id, known, open, best_cm, giant_cm, rare, stars}]}]}
func lake_star_map() -> Dictionary:
	var out := {"stars": lake_star_total(), "need": 0, "total": 0, "ready": lake_place_ready(), "visit": lake_visit(), "places": []}
	for one: Dictionary in LakeStars.places():
		var error := lake_place_error(str(one.id))
		var rows: Array = []
		for id: String in one.fish:
			var on := lake_fish_stars(id)
			rows.append({"id": id, "known": fish_known(id), "open": lake_fish_open(id), "best_cm": float(fishing.record(id).get("best_cm", 0.0)),
					"giant_cm": LakeGrowth.giant_cm(id), "best_q": float(fishing.record(id).get("best_q", 0.0)), "rare": lake_fish_rare(id), "stars": on})
			out.total += LakeStars.PER_FISH + LakeStars.rare_stars()
		if error != "" and out.need == 0:
			out.need = int(one.need)
		out.places.append({"id": str(one.id), "name": str(one.name), "band": str(one.band), "rod": str(one.get("rod", "")), "need": int(one.need), "open": error == "", "error": error, "fish": rows})
	if out.need == 0:
		out.need = out.total
	return out


## Acende as estrelas desta pescaria: `out.stars` (como ficou) e `out.new_stars` (as que acenderam agora).
func _note_lake_stars(out: Dictionary, before: Array[int]) -> void:
	var id := str(out.fish)
	if LakeStars.goals(id).is_empty():
		return
	var after := before.duplicate()
	var fresh: Array[int] = []
	var earned := LakeStars.earned(id, out)
	for i in earned.size():
		if earned[i] and before[i] == 0:
			after[i] = 1
			fresh.append(i)
	fishing.stars[id] = after
	out["stars"] = after
	out["new_stars"] = fresh
	if fishing.records.has(id):
		fishing.records[id]["best_q"] = maxf(float(fishing.records[id].get("best_q", 0.0)), float(out.get("q", 0.0)))
	if bool(out.get("shiny", false)):
		var caught: Dictionary = fishing.shiny.get_or_add("caught", {})
		caught[id] = int(caught.get(id, 0)) + 1
		out["rare_stars"] = LakeStars.rare_stars() if int(caught[id]) == 1 else 0
		_count("fish_shiny")
	var band := str(LakeStars.place_of(id).band)
	var total := 0
	for one: Dictionary in LakeStars.places():
		if str(one.band) == band:
			total += (LakeStars.PER_FISH + LakeStars.rare_stars()) * (one.fish as Array).size()
	if LakeStars.active() and lake_star_total(band) >= total:
		var crown: Dictionary = LakeStars.data().crown
		if bool(_grant_automatic("lake_crown:" + band, crown).paid):
			out.coins += int(crown.get("coins", 0))
			out["crown"] = band


## O peixe raro que está passando agora ("" = nenhum).
func lake_visit() -> String:
	return str(fishing.shiny.get("visit", "")) if LakeStars.active() else ""


## Depois de cada pescaria um raro pode aparecer: sempre de um peixe já conhecido e de canto aberto. A sorte acumula.
func _roll_lake_visit() -> String:
	var rules: Dictionary = LakeStars.data().shiny
	if not LakeStars.active() or lake_visit() != "" or not lake_place_open(str(rules.from_place)):
		return ""
	var caught: Dictionary = fishing.shiny.get("caught", {})
	var pool: Array[String] = []
	for one: Dictionary in LakeStars.places():
		for id: String in one.fish:
			if fish_known(id) >= 2 and lake_fish_open(id) and not caught.has(id) and bait_allowed(current_rod(), str(LakeFishing.species_def(id).bait)):
				pool.append(id)
	if pool.is_empty():
		return ""
	var luck := int(fishing.shiny.get("luck", 0)) + 1
	fishing.shiny["luck"] = luck
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("shiny:%d:%d" % [growth.taste_seed, fishing.seq])
	var comes := luck >= int(rules.first) if caught.is_empty() else rng.randf() < float(rules.chance) or luck >= int(rules.limit)
	if not comes:
		return ""
	fishing.shiny["luck"] = 0
	fishing.shiny["visit"] = pool[rng.randi_range(0, pool.size() - 1)]
	return str(fishing.shiny.visit)


# --- Desafio do dia ---

func _lake_challenge_def(kind: String) -> Dictionary:
	for def: Dictionary in LakeFishing.data().challenge.list:
		if str(def.kind) == kind:
			return def
	return {}


func _lake_challenge_entry() -> Dictionary:
	var saved: Dictionary = fishing.challenge
	var day := week_day_number()
	if not saved.is_empty() and day <= int(saved.get("day", 0)) and not _lake_challenge_def(str(saved.get("kind", ""))).is_empty():
		return saved
	var pool: Array = []
	for def: Dictionary in LakeFishing.data().challenge.list:
		if fishing_level() >= int(def.min_level):
			pool.append(str(def.kind))
	fishing.challenge = {"day": day, "kind": pool[absi(hash("lake:%d:%d" % [growth.taste_seed, day])) % pool.size()],
			"have": 0, "done": false, "seals": int(saved.get("seals", 0)), "species": []}
	return fishing.challenge


## {kind, text, icon, have, need, done, seals}.
func lake_challenge() -> Dictionary:
	var saved := _lake_challenge_entry()
	var def := _lake_challenge_def(str(saved.kind))
	return {"kind": str(def.kind), "text": "%d %s" % [int(def.need), str(def.text)], "icon": str(def.icon),
			"have": int(saved.have), "need": int(def.need), "done": bool(saved.done), "seals": int(saved.seals)}


func _lake_challenge(out: Dictionary) -> void:
	var saved := _lake_challenge_entry()
	var def := _lake_challenge_def(str(saved.kind))
	out.challenge = {"have": int(saved.have), "need": int(def.need), "done_now": false}
	if bool(saved.done):
		return
	var gain := 0
	match str(saved.kind):
		"fish":
			gain = 1
		"large":
			gain = int(int(out.class_index) >= 2)
		"knots":
			gain = int(int(out.knots_lost) == 0)
		"perfect":
			gain = int(bool(out.perfect))
		"species":
			if str(out.fish) not in saved.species:
				saved.species.append(str(out.fish))
				gain = 1
		"bubbles":
			gain = int(out.bubbles)
	saved.have = mini(int(def.need), int(saved.have) + gain)
	out.challenge.have = int(saved.have)
	if int(saved.have) >= int(def.need):
		saved.done = true
		saved.seals = int(saved.seals) + 1
		out.challenge.done_now = true
		var prize := int(LakeFishing.data().challenge.coins)
		coins += prize
		out.coins += prize


# --- Boias (só enfeite) ---

## [have, need] de uma boia; é dele quando have >= need.
func _lake_float_goal(skin: Dictionary) -> Array[int]:
	var unlock: Dictionary = skin.get("unlock", {})
	if unlock.has("level"):
		return [mini(fishing_level(), int(unlock.level)), int(unlock.level)]
	if unlock.has("seals"):
		return [mini(int(fishing.challenge.get("seals", 0)), int(unlock.seals)), int(unlock.seals)]
	if unlock.has("band"):
		var info := almanac_info()
		var band := str(unlock.band)
		if band == "all":
			return [int(info.caught), int(info.total)]
		return [int(info[band].caught), int(info[band].total)]
	if unlock.has("legends"):
		return [mini(int(almanac_info().lendas.caught), int(unlock.legends)), int(unlock.legends)]
	return [1, 1]


func _lake_float_ids() -> Array[String]:
	var ids: Array[String] = []
	for skin: Dictionary in LakeFishing.data().skins:
		var goal := _lake_float_goal(skin)
		if goal[0] >= goal[1]:
			ids.append(str(skin.id))
	return ids


## [{id, name, owned, how_text, have, need, new}] na ordem da grade.
func lake_floats() -> Array:
	var list := []
	var owned_ids := _lake_float_ids()
	for skin: Dictionary in LakeFishing.data().skins:
		var id := str(skin.id)
		var goal := _lake_float_goal(skin)
		list.append({"id": id, "name": str(skin.name), "owned": id in owned_ids, "how_text": str(skin.how),
				"have": goal[0], "need": goal[1], "new": id in owned_ids and id != "cork" and id not in fishing.floats})
	return list


func lake_float() -> String:
	return fishing.float_id if fishing.float_id in _lake_float_ids() else "cork"


func use_lake_float(id: String) -> String:
	for skin: Dictionary in lake_floats():
		if str(skin.id) == id:
			if not bool(skin.owned):
				return str(skin.how_text)
			fishing.float_id = id
			_changed()
			return ""
	return "Essa boia não existe"


func see_lake_floats() -> void:
	fishing.floats = _lake_float_ids()
	_changed()


# --- DEV ---

## Deixa a lagoa pronta: vara, isca (20), peça, nível e lenda forçada, sem mexer na história (vale até fechar o jogo).
func dev_lake_ready(level: int, rod: String = "bamboo_rod", bait: String = "bait_worm", piece: String = "", legend: String = "") -> void:
	if not BuildInfo.is_dev():
		return
	_dev_lake_open = true
	_dev_lake_legend = legend
	dog.sleeping = false
	_lake = {}
	fishing.cast = {}
	give_rod(rod)
	# Só as varas até a escolhida (a lagoa usa sempre a melhor).
	var tier := int(Database.fishing.rods[rod].tier)
	fishing.rods = fishing.rods.filter(func(id: String) -> bool: return int(Database.fishing.rods[id].tier) <= tier)
	fishing.bait = bait
	inventory.add(bait, maxi(0, 20 - inventory.count(bait)))
	if piece != "":
		give_piece(piece)
	fishing.piece = piece
	var levels: Array = Database.fishing.levels
	fishing.xp = int(levels[clampi(level, 1, levels.size()) - 1])
	fishing.tutorial["done"] = true
	week.golden_day = -1
	_changed()


func dev_know_all_fish() -> void:
	if not BuildInfo.is_dev():
		return
	for id: String in Database.fishing.fish:
		fishing.known[id] = 3
		if fishing.record(id).is_empty():
			var cm := float(Database.fishing.fish[id].cm[1])
			fishing.records[id] = {"best_cm": cm, "best_class": "giant", "count": 1, "gigantes": 1, "perfects": 1, "first_at": now()}
	for id: String in Database.fishing.get("legends", {}):
		fishing.legends[id] = {"count": 1, "best_at": now(), "day": 0}
	_changed()


# --- Relógio da semana (primeira semana, E00) -------------------------------------

## Agora, no relógio da semana: o real mais o deslocamento DEV (sempre 0 fora da versão dev).
func week_now() -> float:
	return now() + week.clock_offset


## Hora (0..23) em que o dia do Tiro vira (`config.json → meals.day_starts_at`, 6): 00h–05h59 ainda é a noite do dia anterior.
func _day_start_hour() -> int:
	return int(Database.meals.get("day_starts_at", 6))


## Segundos desde a meia-noite de 1970 no fuso do aparelho, já deslocados pela virada do dia do Tiro:
## `floor(x / 86400)` é o número do dia do Tiro e `x mod 86400` os segundos desde as 6h.
func _game_seconds() -> float:
	return float(_local_time(week_now())) - float(_day_start_hour()) * 3600.0


## Segundos desde o começo do dia do Tiro em que uma hora do relógio (11 = 11h) acontece.
func _window_offset(hour: int) -> float:
	return float(posmod(hour - _day_start_hour(), 24)) * 3600.0


## Instante (mesma escala de `week_now()`) de um ponto do dia do Tiro medido em `_game_seconds()`.
func _week_time_of(game_seconds: float) -> float:
	return game_seconds + float(_day_start_hour()) * 3600.0 - float(_local_time(0.0))


## Número do dia do Tiro (dias desde 1970 no fuso do aparelho, com a virada às 6h) do relógio da semana.
func week_day_number() -> int:
	return int(floor(_game_seconds() / 86400.0))


## Dia da semana do jogo: 1 = dia em que o save começou. Só avança (nunca passa de 99), mesmo
## se o relógio do aparelho voltar: vale o maior dia já visto (`week.high_day`).
func week_day() -> int:
	return clampi(maxi(week_day_number(), week.high_day) - week.started_day + 1, 1, 99)


## "Dia" de CONTEÚDO: o capítulo da história em que o jogador está. A semana tem os capítulos 1 a 11 (um sistema novo
## por capítulo, F04), então o "dia N" que antes abria conteúdo pelo calendário agora é "capítulo N". O calendário
## (`week_day`) só manda no relógio das refeições e no que renova a cada dia (desafio, oferta, limites diários).
func content_day() -> int:
	return clampi(progress.chapter_index(), 1, 99)


## Último capítulo da "primeira semana" (o do almoço de despedida e dos Dentinhos); depois dele a história segue para a Vila.
func week_last_chapter() -> int:
	return int(Database.week_story.get("last_chapter", Database.week_story.days.size()))


## O Livro de receitas abre no capítulo em que a história o apresenta.
func recipe_book_open() -> bool:
	return content_day() >= int(Database.recipe_book.get("open_chapter", 1))


## Inventar abre antes do Livro: a caixa do Feirante pede pratos novos já no capítulo 3, depois de conhecê-lo.
func invent_open() -> bool:
	var rule: Dictionary = Database.recipe_book.get("invent", {})
	var chapter := int(rule.get("chapter", 1))
	return content_day() > chapter or (content_day() == chapter and progress.claimed_quests.has(str(rule.get("after", ""))))


## Grava o maior dia visto. Roda no tick, ao carregar e nas ações de refeição (não emite `state_changed`).
func _week_touch() -> void:
	week.high_day = maxi(week.high_day, week_day_number())


func farm_lake_open() -> bool:
	return content_day() >= int(Database.farm.fishing_chapter)


## Entregas diárias e abertura do pomar valem também em uma volta ao jogo depois do dia de estreia.
func _sync_week_farm() -> bool:
	var changed := false
	if farm_lake_open():
		changed = give_rod("bamboo_rod")
		var day := maxi(week_day_number(), week.high_day)
		if day > week.bait_day and farm_week_active():
			week.bait_day = day
			_grant_automatic("week_bait:%d" % day, {"items": Database.farm.fishing_daily_bait})
			changed = true
	if content_day() >= int(Database.farm.orchard_chapter) and not has_upgrade("orchard"):
		_grant_upgrade("orchard")
		changed = true
	return changed


## Construções com `auto_grant` (áreas da Natureza) abrem sozinhas quando os requisitos dele valem: sem cobrar, sem
## "compra". Roda no tick, ao carregar e a cada mudança. O aviso (`auto_notice`) sai uma vez só por construção.
## Devolve true se algo abriu.
func _sync_auto_grants() -> bool:
	var changed := false
	for id: String in Database.progression.upgrades:
		var data: Dictionary = Database.progression.upgrades[id]
		if not data.has("auto_grant") or has_upgrade(id):
			continue
		if requirement_error(data.auto_grant) != "":
			continue
		_grant_upgrade(id)
		changed = true
		var key := "auto_notice:" + id
		if str(data.get("auto_notice", "")) != "" and not progress.seen.has(key):
			progress.seen[key] = true
			Events.notice_requested.emit("gold", str(data.auto_notice), str(data.get("icon", "")))
	return changed


func orchard_remaining(item: String) -> int:
	return maxi(0, ceili(float(week.orchard_ready.get(item, 0.0)) - now()))


## Quanto ainda há para pegar da fruta: o resto de uma retirada parcial, ou a safra inteira.
func orchard_amount(item: String) -> int:
	return int(week.orchard_left.get(item, Database.farm.orchard_fruit.get(item, 0)))


func orchard_harvest_error(item: String) -> String:
	if not Database.farm.orchard_fruit.has(item):
		return "Fruta desconhecida"
	if content_day() < int(Database.farm.orchard_chapter):
		return "Continue a História"
	var remaining := orchard_remaining(item)
	if remaining > 0:
		return "Fica pronto em " + TimeText.short(remaining)
	var wanted := {item: orchard_amount(item)}
	# Só bloqueia se NADA couber: o resto espera na árvore.
	if not fitting_items(wanted).moved.is_empty():
		return ""
	return storage_error(wanted)


func harvest_orchard(item: String, origin: Vector2 = Vector2(-1, -1)) -> String:
	var error := orchard_harvest_error(item)
	if error != "":
		return error
	var first := not week.orchard_left.has(item)
	var plan := fitting_items({item: orchard_amount(item)})
	var amount := int(plan.moved.get(item, 0))
	inventory.add(item, amount)
	_count("routine_harvest", amount)
	_count("harvest:" + item, amount)
	if first:
		_count("orchard:" + item)
		_recipe_source("orchard")
	if plan.left.is_empty():
		week.orchard_ready[item] = now() + float(Database.farm.orchard_seconds)
		week.orchard_left.erase(item)
	else:
		week.orchard_left[item] = int(plan.left[item])
		_notify_partial(_partial_text(plan.moved, plan.left, str(plan.blocked)))
	_changed()
	Events.items_gained.emit({item: amount}, 0, origin)
	return ""


# --- Relógio de refeições: dia (sol) e noite (lua) -----------------------------------
## Regra única em `docs/plans/alimentacao/README.md`. O dia do Tiro vira às 6h e tem duas metades: `sun` (6h às 16h) e
## `moon` (16h às 6h). Uma refeição ao vivo em cada metade = ✓; ✓ do dia + ✓ da noite no mesmo dia = patinha.

## Horas de relógio (de, até) da metade do dia: sun = (6, 16), moon = (16, 6) (a lua vai até a virada das 6h).
## Período desconhecido = (0, 0).
func meal_window(period: String) -> Vector2i:
	var order: Array = Database.meals.get("periods", {}).keys()
	var day_hour := _day_start_hour()
	var night_hour := int(Database.meals.get("night_starts_at", 16))
	if period == str(order[0]):
		return Vector2i(day_hour, night_hour)
	if order.size() > 1 and period == str(order[1]):
		return Vector2i(night_hour, day_hour)
	return Vector2i.ZERO


## Metade ("sun"/"moon") a que a hora do relógio (0 a 23) pertence. Nunca devolve vazio.
func meal_period_at(hour: int) -> String:
	var order: Array = Database.meals.get("periods", {}).keys()
	return str(order[0]) if _window_offset(hour) < _period_bounds(str(order[0])).y else str(order[1])


## Metade do dia aberta agora no relógio da semana ("sun" ou "moon").
func meal_period_now() -> String:
	return meal_period_at(week_hour())


## Comida que conta como refeição (não como lanche). Prato do motor: pelo tipo (papinha, sopinha e mingau são refeição;
## petisco, biscoito e Gororoba são lanche). Os demais itens seguem a regra antiga (tem `growth` e não é `treat`).
func is_meal_item(item_id: String) -> bool:
	if item_id.begins_with(DishRules.PREFIX):
		var info := DishRules.parse(item_id)
		return not info.is_empty() and DishRules.is_meal(str(info.type))
	var item: Dictionary = Database.items.get(item_id, {})
	return item.has("growth") and not bool(item.get("treat", false))


## Ponto de partida do dia da chegada: o dia do Tiro 1 é o da caixinha (sem extensão: ele vai até a virada das 6h).
func _anchor_arrival() -> void:
	week.arrival_at = week_now()


## O dia do Tiro é "da chegada" (uma refeição basta para a patinha)? Só o dia em que a caixinha abriu.
func is_arrival_day(day: int) -> bool:
	return day == int(Database.meals.get("arrival_day", 1))


## Instante (escala de `week_now()`) em que o dia da chegada termina: a virada das 6h seguinte.
func arrival_day_ends_at() -> float:
	return _week_time_of(float(week.started_day + 1) * 86400.0)


## Início da primeira metade do primeiro dia depois da chegada, para o Boa noite do dia 1:
## {"at" (escala de `week_now()`), "hour", "period", "day" (número do dia do Tiro)}.
func first_deal_at() -> Dictionary:
	var period := str(Database.meals.periods.keys()[0])
	var day := int(Database.meals.get("arrival_day", 1)) + 1
	return {"at": half_start_time(week.started_day + day - 1, period), "hour": meal_window(period).x, "period": period, "day": day}


## Quantas refeições ✓ o dia precisa para dar a patinha (a chegada pede só uma).
func meals_needed(day: int) -> int:
	if is_arrival_day(day):
		return int(Database.meals.get("arrival_on_time_needed", 1))
	return int(Database.meals.get("on_time_needed", 2))


func meals_on_time(day: int) -> int:
	var record := week.day_record(day)
	var total := 0
	for period: String in Database.meals.get("periods", {}):
		if bool(record.get(period, {}).get("on_time", false)):
			total += 1
	return total


func day_well_fed(day: int) -> bool:
	return bool(week.day_record(day).get("paw", false))


## Dias bem alimentados (patinhas) até agora.
func well_fed_days() -> int:
	var total := 0
	for key: String in week.days:
		if bool(week.days[key].get("paw", false)):
			total += 1
	return total + secret_bonus_total() + week.star_paws.size()


## Situação das refeições de hoje, para o HUD e a tela Hoje: dia, metade aberta, o que já foi dado
## (`done[period]` = {at, on_time, item}) e a patinha.
func meal_info() -> Dictionary:
	var day := _routine_day_number()
	var record := week.day_record(day)
	var done := {}
	for period: String in Database.meals.get("periods", {}):
		if record.has(period):
			done[period] = record[period]
	return {
		"day": day,
		"period": meal_period_now(),
		"done": done,
		"on_time": meals_on_time(day),
		"needed": meals_needed(day),
		"paw": bool(record.get("paw", false)),
		"arrival": is_arrival_day(day),
	}


## Esta refeição contaria como ✓ da metade agora? "" = conta. Consulta pura (comer nunca trava: sem ✓ ela vira sobremesa).
func meal_error(item_id: String) -> String:
	if not is_meal_item(item_id):
		return "Isso é um lanche"
	if _forced_meal != "":
		return ""  # o Tiro está comendo a refeição guardada (Deixar pronto)
	if not food_clock_on():
		return "Ainda não"
	var period := meal_period_now()
	if bool(meal_info().done.get(period, {}).get("on_time", false)):
		return "Já comeu %s" % str(Database.meals.periods[period].when)
	return ""


## Registra a refeição como ✓ da metade (chamada pelo `feed`). Devolve a metade contada ("" = não contou: lanche, antes da
## aula da comida, ou sobremesa, quando a metade já tem ✓). Refeição da tigela (`_forced_meal`) conta na metade e no dia
## dela, no instante em que a metade começou.
func _register_meal(item_id: String, trick: String = "", perfect_trick: bool = false) -> String:
	if not is_meal_item(item_id):
		return ""
	var forced := _forced_meal != ""
	if not forced and not food_clock_on():
		return ""
	_week_touch()
	var day := _forced_day if forced else _routine_day_number()
	var period := _forced_meal if forced else meal_period_now()
	var record: Dictionary = week.day_record(day).duplicate(true)
	if bool(record.get(period, {}).get("on_time", false)):
		return ""  # sobremesa: já tem ✓ nesta metade
	record[period] = {"at": half_start_time(week.started_day + day - 1, period) if forced else week_now(), "on_time": true, "item": item_id}
	if forced:
		record[period]["stored"] = true
	else:
		dog.apply(Database.meals.get("on_time_bonus", {}), now())  # quem dá ao vivo ganha mais Felicidade
		if trick != "":
			record[period]["trick"] = trick
			var rules: Dictionary = Database.progression.trick_settings.meal
			dog.apply(rules.bonus_good if perfect_trick else rules.bonus, now())
			_count("trick_meal")
			_count("trick_meal:" + trick)
	week.days[str(day)] = record
	if trick != "":
		_moment_source("trick_meal")
	_count("meal_on_time")
	Events.meal_given.emit(period, true)
	if not bool(record.get("paw", false)) and meals_on_time(day) >= meals_needed(day):
		record["paw"] = true
		week.days[str(day)] = record
		_count("well_fed_day")
		Events.paw_earned.emit(day)
	if not forced:
		_secret_paw(item_id, day)
	return period


## Barriga no relógio (README 2.5): depois da aula da comida a fome é calculada pela metade do dia. Sem ✓ na metade: com fome;
## com ✓: enche na hora da refeição e desce em linha reta até o fim da metade. Antes da aula vale a queda por hora de antes.
func _sync_belly() -> void:
	if _dev_belly_off or not food_clock_on() or not Database.needs.get("hunger", {}).has("clock"):
		dog.belly_clock = false
		return
	var period := meal_period_now()
	var day := _routine_day_number()
	var entry: Dictionary = week.day_record(day).get(period, {})
	var from := 0.0
	var to := 0.0
	if bool(entry.get("on_time", false)):
		from = float(entry.get("at", 0.0)) - week.clock_offset
		to = half_end_time(week.started_day + day - 1, period) - week.clock_offset
	dog.belly_clock = true
	dog.belly_from = from
	dog.belly_to = to


# --- Fechamento do dia e Deixar pronto -----------------------------------------------

## A aula da comida (F02) já foi dada? Antes dela o relógio das refeições não existe para o jogador (sem reloginho,
## folha Hoje, pergunta Dar agora/Deixar pronto, ração sozinho, dia fraco, marmita, Bom dia/Boa noite); a patinha do dia da
## chegada continua contando por baixo. Vale também se o passo da aula (`week_story.json → food_lesson.quest`) já foi
## pego, e para saves que nunca abriram a caixinha (testes e saves de antes do Ato 1).
func food_lesson_done() -> bool:
	if progress.stat("arrival_box") == 0 or week.food_lesson:
		return true
	var quest := str(Database.week_story.get("food_lesson", {}).get("quest", ""))
	return quest != "" and progress.claimed_quests.has(quest)


## Marca a aula da comida como dada (chamado pela aula ao terminar).
func finish_food_lesson() -> void:
	if week.food_lesson:
		return
	week.food_lesson = true
	_count("food_lesson_done")  # a lição curta do potinho (`meal_day`) começa depois da aula
	_changed()


## Algum passo da história ativo pede comida ao Tiro (`feed:*`/`together:*` ainda não cumprido) ou a aula da comida está
## em andamento? Nesse caso nada pode mandar o Tiro dormir sozinho (a Parte B usa isto antes do "boceja e vai dormir").
func food_step_active() -> bool:
	if progress.stat("arrival_box") == 0:
		return false
	var lesson := str(Database.week_story.get("food_lesson", {}).get("quest", ""))
	for id: String in progress.active_steps().values():
		if id == lesson and not food_lesson_done():
			return true
		for goal: Dictionary in Database.quests.get(id, {}).get("goals", []):
			var key := str(goal.get("key", ""))
			if str(goal.type) == "stat" and (key == "feed" or key.begins_with("feed:") or key.begins_with("together:")) \
					and goal_value(goal) < int(goal.get("target", 1)):
				return true
	return false


## O Tiro pode ir dormir sozinho agora? (Hoje nenhuma regra o manda dormir; é o guarda que a cena de "boa noite" consulta.)
func auto_sleep_allowed() -> bool:
	return not food_step_active()


## Tigela de dois lugares: refeições guardadas esperando a janela, em ordem ({"item", "day", "period"}).
func stored_meals() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry: Dictionary in week.stored:
		list.append(entry.duplicate())
	return list


## A refeição guardada que come primeiro (vazio = nenhuma). Compatível com a tigela de um lugar.
func stored_meal() -> Dictionary:
	var list := stored_meals()
	return list[0] if not list.is_empty() else {}


## Recados da tigela que ainda não foram mostrados: o Tiro comeu sozinho ({"period", "hour", "minute", "item", "day"}).
func served_notes() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for note: Dictionary in week.served:
		if not bool(note.get("seen", false)):
			list.append(note.duplicate())
	return list


## Marca os recados como vistos (o Bom dia ou as boas-vindas já mostraram).
func mark_served_notes_seen() -> void:
	var changed := false
	for note: Dictionary in week.served:
		if not bool(note.get("seen", false)):
			note["seen"] = true
			changed = true
	if changed:
		_changed()


func _slot_period(slot: int) -> String:
	return str(Database.meals.periods.keys()[posmod(slot, 2)])


## Limites da metade do dia em segundos desde o começo do dia do Tiro (6h): `sun` de 0 a 10 h, `moon` de 10 h a 24 h
## (`meals.night_starts_at`). Período desconhecido = (0, 0).
func _period_bounds(period: String) -> Vector2:
	var order: Array = Database.meals.periods.keys()
	var night := _window_offset(int(Database.meals.get("night_starts_at", 16)))
	if period == str(order[0]):
		return Vector2(0.0, night)
	if period == str(order[1]):
		return Vector2(night, 86400.0)
	return Vector2.ZERO


## Segundos (`_game_seconds()`) em que a metade do espaço começa e em que ela termina.
func _slot_start(slot: int) -> float:
	return float(floori(float(slot) / 2.0)) * 86400.0 + _period_bounds(_slot_period(slot)).x


func _slot_end(slot: int) -> float:
	return float(floori(float(slot) / 2.0)) * 86400.0 + _period_bounds(_slot_period(slot)).y


## Espaço (dia local × 2 + 0 sol/1 lua) da metade que está aberta agora.
func _current_slot() -> int:
	var local := _game_seconds()
	var day := floori(local / 86400.0)
	var offset := local - float(day) * 86400.0
	return day * 2 + int(offset >= _period_bounds(str(Database.meals.periods.keys()[0])).y)


## Instante (escala de `week_now()`) em que a metade do dia local começa / termina.
func half_start_time(local_day: int, period: String) -> float:
	return _week_time_of(float(local_day) * 86400.0 + _period_bounds(period).x)


func half_end_time(local_day: int, period: String) -> float:
	return _week_time_of(float(local_day) * 86400.0 + _period_bounds(period).y)


## Marca como conferido tudo que já fechou antes de agora (começo do save, sem punir o passado).
func _week_init_settle() -> void:
	var local := _game_seconds()
	var today := int(floor(local / 86400.0))
	var slot := today * 2 + 1
	while slot > today * 2 - 4 and _slot_end(slot) > local:
		slot -= 1
	week.settled = slot


## Confere o relógio (também com o jogo fechado): o Tiro come a comida da tigela no começo da metade dela, as metades que
## fecharam são conferidas (dia sem patinha = `missed`) e, com o jogo aberto, avisa quando uma metade começa sem comida.
## Devolve true se algo mudou.
func update_week() -> bool:
	_week_touch()
	if week.settled < 0:
		_week_init_settle()
	var clock := "%d:%d:%s" % [week_day(), content_day(), meal_period_now()]
	var changed := _sync_week_farm() or clock != _week_story_clock
	changed = _sync_auto_grants() or changed
	_week_story_clock = clock
	var local := _game_seconds()
	var lesson := food_lesson_done()
	# A tigela vem primeiro: a comida guardada conta no dia dela antes de o dia ser fechado.
	if lesson and not week.stored.is_empty():
		for entry: Dictionary in stored_meals():
			var start := float(int(entry.day)) * 86400.0 + _period_bounds(str(entry.period)).x
			if start <= local:
				changed = _eat_stored(entry) or changed
	var guard := 0
	while guard < 400 and _slot_end(week.settled + 1) <= local:
		guard += 1
		week.settled += 1
		if lesson:  # antes da aula nada é conferido: o passado só é marcado como conferido
			_settle_slot(week.settled)
		changed = true
	_hunger_notice(lesson)
	_sync_belly()  # a Barriga segue o relógio: vale a cada tique, mesmo sem outra mudança
	if changed:
		_changed()
	return changed


## Aviso de fome (sempre ligado, só depois da aula): quando uma metade do dia começa com o jogo aberto e ele ainda não comeu
## nela, um aviso por metade. Não dispara ao carregar o save (a primeira olhada só marca a metade).
func _hunger_notice(lesson: bool) -> void:
	var period := meal_period_now()
	var key := "%d:%s" % [floori(_game_seconds() / 86400.0), period]
	if key == _hunger_key:
		return
	var first := _hunger_key == ""
	_hunger_key = key
	if first or not lesson:
		return
	if bool(week.day_record(_routine_day_number()).get(period, {}).get("on_time", false)):
		return
	Events.notice_requested.emit("info_away", "Hora da comidinha!", "")


func _settle_slot(slot: int) -> void:
	var local_day := floori(float(slot) / 2.0)
	var day := local_day - week.started_day + 1
	if day < 1:
		return
	if posmod(slot, 2) == 1 and not is_arrival_day(day):
		_close_day(day)
	_sync_week_dailies(day)


## Fim do dia (fim da metade da noite): sem patinha, o registro do dia ganha `missed` (a cartela mostra o espaço vazio).
## Nada mais acontece: sem ração, sem fraquinho, sem marmita.
func _close_day(day: int) -> void:
	var record: Dictionary = week.day_record(day).duplicate(true)
	if bool(record.get("paw", false)):
		return
	record["missed"] = true
	week.days[str(day)] = record


## Próximas metades do dia onde cabe uma refeição guardada, em ordem: as duas metades depois da atual que ainda não têm ✓
## nem comida guardada. [{"day" (dia do Tiro absoluto, igual a `week.stored`), "period", "week_day"}].
## De dia: a noite de hoje e o dia de amanhã. De noite: o dia de amanhã e a noite de amanhã.
func meal_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	var current := _current_slot()
	for slot in range(current + 1, current + 3):
		var day := floori(float(slot) / 2.0)
		var period := _slot_period(slot)
		var taken := false
		for entry: Dictionary in week.stored:
			if int(entry.day) == day and str(entry.period) == period:
				taken = true
		var week_day_number_of := day - week.started_day + 1
		if taken or bool(week.day_record(week_day_number_of).get(period, {}).get("on_time", false)):
			continue
		targets.append({"day": day, "period": period, "week_day": week_day_number_of})
	return targets


## Próxima metade livre para guardar a refeição: {"day", "period", "week_day"}; vazio = nenhuma.
func meal_next_target() -> Dictionary:
	var targets := meal_targets()
	return targets[0] if not targets.is_empty() else {}


## A metade do dia que está aberta já tem a refeição ✓ (ao vivo, da tigela ou da aula)?
func meal_current_done() -> bool:
	return bool(week.day_record(_routine_day_number()).get(meal_period_now(), {}).get("on_time", false))


## Por que não dá para guardar a refeição ("" = dá). Consulta pura.
func store_meal_error(item_id: String) -> String:
	if not food_lesson_done():
		return "Ainda não"
	if not is_meal_item(item_id):
		return "Isso é um lanche"
	if inventory.count(item_id) < 1:
		return "Você não tem isso"
	if week.stored.size() >= int(Database.meals.get("stored_slots", 2)):
		return "A tigela já está cheia"
	if not meal_current_done():
		return "Ele está com fome: dê agora"
	return "" if not meal_next_target().is_empty() else "A tigela já está pronta"


## A pergunta "Ele já comeu" (guardar ou dar assim mesmo) deve aparecer para esta comida? Só depois da aula, para uma
## refeição, quando a metade atual já tem ✓ e há lugar na tigela.
func meal_ask_allowed(item_id: String) -> bool:
	return food_lesson_done() and is_meal_item(item_id) and meal_current_done() and store_meal_error(item_id) == ""


## Esta refeição, dada agora ao vivo, será "de sobremesa"? (relógio ligado, refeição e a metade atual já tem ✓):
## conta como prato, desejo, crescimento e paladar, mas não como ✓ nem patinha.
func meal_dessert(item_id: String) -> bool:
	return food_clock_on() and _forced_meal == "" and is_meal_item(item_id) and meal_current_done()


## Deixar pronto: guarda a refeição para a próxima metade livre; o Tiro come sozinho no começo dela, mesmo com o jogo fechado.
func store_meal(item_id: String) -> String:
	var error := store_meal_error(item_id)
	if error != "":
		return error
	var target := meal_next_target()
	inventory.remove(item_id)
	week.stored.append({"item": item_id, "day": int(target.day), "period": str(target.period)})
	var order: Array = Database.meals.periods.keys()
	week.stored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.day) < int(b.day) or (int(a.day) == int(b.day) and order.find(str(a.period)) < order.find(str(b.period))))
	_count("meal_stored")
	Events.meal_stored.emit(str(target.period))
	_changed()
	return ""


## Devolve à Mochila uma refeição guardada (a do período dado; vazio = a que come primeiro), se ainda não foi comida.
func cancel_stored_meal(period: String = "") -> String:
	for i in week.stored.size():
		if period == "" or str(week.stored[i].period) == period:
			inventory.add(str(week.stored[i].item), 1)
			week.stored.remove_at(i)
			_changed()
			return ""
	return "Não tem refeição guardada"


## O Tiro come uma refeição guardada (a metade dela começou). Conta ✓ e patinha na metade guardada; ao contrário do que ao
## vivo, `on_time_bonus` e o pedido de truque são só de quem dá na hora (`_register_meal` pula os dois).
func _eat_stored(entry: Dictionary) -> bool:
	var index := -1
	for i in week.stored.size():
		if int(week.stored[i].day) == int(entry.day) and str(week.stored[i].period) == str(entry.period):
			index = i
	if index < 0:
		return false
	var item := str(entry.item)
	var period := str(entry.period)
	var day := int(entry.day) - week.started_day + 1
	week.stored.remove_at(index)
	inventory.add(item, 1)
	_forced_meal = period
	_forced_day = day
	var ok := feed(item)
	_forced_meal = ""
	_forced_day = 0
	if not ok:
		inventory.remove(item)
		return false
	_note_served(entry)
	_sync_week_dailies(day)
	_count("meal_stored_eaten")
	Events.stored_meal_eaten.emit(period)
	return true


## Guarda o recado "Comeu sozinho da tigela às 16h": a hora é a do começo da metade (6h ou 16h).
func _note_served(entry: Dictionary) -> void:
	var at := minf(week_now(), half_start_time(int(entry.day), str(entry.period)))
	var parts := Time.get_time_dict_from_unix_time(_local_time(at))
	week.served.append({"period": str(entry.period), "item": str(entry.item), "day": int(entry.day) - week.started_day + 1,
		"hour": int(parts.hour), "minute": int(parts.minute), "seen": false})
	while week.served.size() > 6:
		week.served.pop_front()


# --- Aula da comida (primeira semana, F02B) -----------------------------------------

## Toque em que a aula da comida está (0 = ainda não começou; 1 a 5 = o toque). Só quem guarda é o estado: a tela é do `LessonGuide`.
func food_lesson_step() -> int:
	return int(week.tutorial.get("food_lesson", {}).get("step", 0))


## Dados salvos da aula: {"step", "branch" (hora em que começou), "feed0" (refeições dadas antes do toque 3)}.
func food_lesson_data() -> Dictionary:
	return week.tutorial.get("food_lesson", {}).duplicate()


func set_food_lesson_step(step: int, extra: Dictionary = {}) -> void:
	var before := food_lesson_data()
	var data := before.duplicate()
	data["step"] = step
	data.merge(extra, true)
	if data == before:
		return
	week.tutorial["food_lesson"] = data
	_changed()


## A aula começou e ainda não terminou: o relógio já aparece (para o toque 1 apontar para ele), mesmo antes de a aula acabar.
func food_lesson_running() -> bool:
	return progress.stat("arrival_box") > 0 and not week.food_lesson and food_lesson_step() > 0


## O relógio das refeições já existe para o jogador? Depois da aula, e durante ela (o toque 1 aponta o reloginho).
func food_clock_on() -> bool:
	return food_lesson_done() or food_lesson_running()


## A refeição que a aula manda arrastar (`week_story.json → food_lesson.item`, a papinha).
func food_lesson_item() -> String:
	return str(Database.week_story.get("food_lesson", {}).get("item", "puppy_mash"))


## Refeições que o Tiro tem na Mochila agora, na ordem do catálogo (a aula e o Deixar pronto escolhem entre elas).
func meal_items_owned() -> Array[String]:
	var list: Array[String] = []
	for id: String in Database.items:
		if inventory.count(id) > 0 and Database.items[id].has("feed") and is_meal_item(id):
			list.append(id)
	return list


## A aula da comida pode começar agora? O passo dela (`week_story.json → food_lesson.quest`) é o da vez, o Tiro ainda não a
## viu e já há uma refeição na Mochila para arrastar.
func food_lesson_startable() -> bool:
	if progress.stat("arrival_box") == 0 or week.food_lesson:
		return false
	var quest := str(Database.week_story.get("food_lesson", {}).get("quest", ""))
	if quest == "" or progress.claimed_quests.has(quest) or not progress.active_steps().values().has(quest):
		return false
	return inventory.count(food_lesson_item()) > 0


## A primeira patinha da aula é garantida a qualquer hora (dia da chegada ou aula dada tarde): se a refeição dada na aula
## ainda não deu a patinha do dia, ela dá. Devolve true se agora concedeu.
func grant_lesson_paw(item_id: String = "") -> bool:
	_week_touch()
	var day := _routine_day_number()
	var record: Dictionary = week.day_record(day).duplicate(true)
	if bool(record.get("paw", false)):
		return false
	if meals_on_time(day) == 0:
		var period := meal_period_now()
		record[period] = {"at": week_now(), "on_time": true, "item": item_id if item_id != "" else "lesson", "lesson": true}
		_count("meal_on_time")
	record["paw"] = true
	week.days[str(day)] = record
	_count("well_fed_day")
	Events.paw_earned.emit(day)
	_changed()
	return true


## Carimbos da cartela de patinhas, em ordem de dia: {"kind": "paw"|"missed"|"bonus", "day", "item" (prato do dia), "arrival"}.
func paw_stamps() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var days: Array[int] = []
	for key: String in week.days:
		days.append(int(key))
	for key: String in week.star_paws:  # dia pago com estrelas sem nenhuma refeição anotada também aparece
		if int(key.get_slice("#", 0)) not in days:
			days.append(int(key.get_slice("#", 0)))
	days.sort()
	for day: int in days:
		var record: Dictionary = week.days.get(str(day), {})
		if bool(record.get("paw", false)):
			var item := "puppy_mash"
			for period: String in Database.meals.periods:
				var entry: Dictionary = record.get(period, {})
				if bool(entry.get("on_time", false)) and str(entry.get("item", "")) not in ["", "lesson"]:
					item = str(entry.item)
			list.append({"kind": "paw", "day": day, "item": item, "arrival": is_arrival_day(day)})
		elif bool(record.get("missed", false)):
			list.append({"kind": "missed", "day": day, "item": "", "arrival": false})
		if week.bonus_paws.has(str(day)):
			list.append({"kind": "bonus", "day": day, "item": str(secret_config().get("stew", "")), "arrival": false})
		for key: String in week.star_paws:
			if int(key.get_slice("#", 0)) != day:
				continue
			list.append({"kind": "star", "day": day, "item": "", "arrival": false})
	return list


## Próxima refeição, para "A da noite é a partir das 16h": {"period", "seconds", "open"}. Metade aberta e ainda sem ✓ =
## {period da metade atual, 0, open}; com ✓ = a outra metade e os segundos até ela começar (o fim da metade atual).
func next_meal_in() -> Dictionary:
	var period := meal_period_now()
	if not meal_current_done():
		return {"period": period, "seconds": 0, "open": true}
	var order: Array = Database.meals.periods.keys()
	var other := str(order[1]) if period == str(order[0]) else str(order[0])
	var offset := fposmod(_game_seconds(), 86400.0)
	return {"period": other, "seconds": int(_period_bounds(period).y - offset), "open": false}


## Quando começa o primeiro combinado, para o Boa noite do dia 1: {"when": "hoje"|"amanhã"|"depois de amanhã", "hour"}.
func first_deal_when() -> Dictionary:
	var deal := first_deal_at()
	var today := floori(float(_local_time(week_now())) / 86400.0)
	var that := floori(float(_local_time(float(deal.at))) / 86400.0)
	var when := "hoje" if that <= today else ("amanhã" if that == today + 1 else "depois de amanhã")
	return {"when": when, "hour": int(deal.hour), "period": str(deal.period)}


## Hora local (0..23) do relógio da semana.
func week_hour() -> int:
	return int(Time.get_time_dict_from_unix_time(_local_time(week_now())).hour)


func week_minute() -> int:
	return int(Time.get_time_dict_from_unix_time(_local_time(week_now())).minute)


## DEV: leva o relógio da semana ao dia N (1..9), mantendo a hora.
## DEV/testes: fixa os pontos de cozinheiro sem comemorar (e zera o contador do Panelão).
func dev_chef_points(points: int) -> void:
	if not BuildInfo.is_dev():
		return
	var data := _chef_data()
	data["points"] = maxi(0, points)
	data["pot_count"] = 0
	_changed()


func dev_week_goto(day: int) -> void:
	if not BuildInfo.is_dev(): return
	week.clock_offset += float(day - week_day()) * 86400.0
	week.high_day = week_day_number()  # DEV pode voltar no tempo
	_changed()


## DEV: põe a história no capítulo N, para cima ou para baixo, só marcando os passos
## principais como pegos: sem prêmios, sem comemoração, sem mexer no relógio da semana.
func dev_content_day(chapter: int) -> void:
	if not BuildInfo.is_dev(): return
	for index in range(1, Database.progression.chapters.size() + 1):
		for id: String in progress.main_quests(index):
			if index < chapter:
				progress.claimed_quests[id] = true
			else:
				progress.claimed_quests.erase(id)
	if progress.claimed_quests.has("cart_meet"):
		progress.seen["npc_intro:merchant"] = true
	_changed()


## DEV/testes: liga ou desliga a Barriga no relógio (desligada = a fome cai por hora, como antes da aula da comida).
func dev_belly_clock(enabled: bool) -> void:
	if not BuildInfo.is_dev(): return
	_dev_belly_off = not enabled
	_sync_belly()


## DEV: leva o relógio da semana à hora H (0..23) do mesmo dia do Tiro (a virada é às 6h: de 0h a 5h59 é o fim do dia).
func dev_week_hour(hour: int) -> void:
	if not BuildInfo.is_dev(): return
	week.clock_offset += _window_offset(hour) - fposmod(_game_seconds(), 86400.0)
	week.high_day = week_day_number()
	_changed()


## DEV: soma (ou tira) horas ao relógio da semana.
func dev_week_shift_hours(hours: int) -> void:
	if not BuildInfo.is_dev(): return
	week.clock_offset += float(hours) * 3600.0
	week.high_day = maxi(week.high_day, week_day_number()) if hours > 0 else week_day_number()
	_changed()


## DEV: volta o relógio da semana ao real.
func dev_week_reset_clock() -> void:
	if not BuildInfo.is_dev(): return
	week.clock_offset = 0.0
	week.high_day = week_day_number()
	_changed()


## DEV: marca a refeição da metade ("sun" ou "moon") de hoje como dada na hora, sem gastar comida.
## Devolve o aviso; "" fora da versão dev.
func dev_week_meal(period: String) -> String:
	if not BuildInfo.is_dev(): return ""
	if not Database.meals.get("periods", {}).has(period):
		return "Período desconhecido: %s" % period
	_week_touch()
	var day := week_day()
	var record: Dictionary = week.day_record(day).duplicate(true)
	record[period] = {"at": week_now(), "on_time": true, "item": "dev"}
	week.days[str(day)] = record
	if not bool(record.get("paw", false)) and meals_on_time(day) >= meals_needed(day):
		record["paw"] = true
		week.days[str(day)] = record
		_count("well_fed_day")
		Events.paw_earned.emit(day)
	_changed()
	return "Refeição (%s) do dia %d marcada" % [str(Database.meals.periods[period].name).to_lower(), day]


## DEV: entrega o mesmo kit da banca, sem cobrar nem exigir o dia.
func dev_week_kit(kit: String) -> String:
	if not BuildInfo.is_dev():
		return ""
	if kit == "mordedor":  # hoje é o presente do Feirante no nível 4 da caixa
		if inventory.count("chew_ring") > 0 or growth.delivered.has("chew_ring"):
			return "Você já tem"
		inventory.add("chew_ring")
		_changed()
		return ""
	var id: String = {"galinheiro": "week_coop", "caminha": "week_bed"}.get(kit, "")
	if id == "":
		return "Kit desconhecido"
	var data := shop_pack(id)
	if _shop_pack_owned(id, data):
		return "Você já tem"
	var error := storage_error(_pack_items(data, 1))
	if error != "":
		return error
	_apply_shop_pack(id, data, 1)
	return ""


# --- Save ------------------------------------------------------------------

func to_dict() -> Dictionary:
	var station_data := {}
	for id: String in stations:
		station_data[id] = stations[id].to_dict()
	return {
		"game_id": game_id,
		"played_s": int(played_s),
		"dog": dog.to_dict(),
		"inventory": inventory.to_dict(),
		"stations": station_data,
		"animals": animals.duplicate(),
		"plots": plots,
		"unlocked_plots": unlocked_plots,
		"coins": coins,
		"xp": xp,
		"level": level,
		"progression": progress.to_dict(),
		"wishes": wishes.to_dict(),
		"finds": finds.to_dict(),
		"walks": walk_state.to_dict(),
		"friends": friend_state.to_dict(),
		"projects": projects.to_dict(),
		"growth": growth.to_dict(),
		"fishing": fishing.to_dict(),
		"week": week.to_dict(),
		"park": park.to_dict(),
		"album": album.to_dict(),
		"economy": economy.to_dict(),
		"notebook": notebook.to_dict(),
		"prizes": prizes.to_array(),
		"news": news.duplicate(),
	}


func from_dict(data: Dictionary) -> void:
	_hunger_key = ""
	_yard_round.clear()
	_yard_pick.clear()
	_trick_lesson.clear()
	_trick_show.clear()
	if data.is_empty():
		reset()
		return
	# Migração de economia (pura e idempotente): piso de capacidade, snapshots de trabalhos, prêmios já pagos.
	data = EconomyMigration.migrate(data)
	dog = DogState.new()
	dog.from_dict(data.get("dog", {}), now())
	inventory = Inventory.new()
	inventory.from_dict(data.get("inventory", {}))
	stations = {}
	var station_data: Dictionary = data.get("stations", {})
	for id: String in station_data:
		var loaded := StationState.new()
		loaded.from_dict(station_data[id])
		stations[id] = loaded
	_ensure_stations()
	_register_dishes()
	plots = []
	for entry: Dictionary in data.get("plots", []):
		var loaded_plot := { "crop": str(entry.get("crop", "")), "ready_at": float(entry.get("ready_at", 0.0)) }
		if entry.has("planted_at"):
			loaded_plot["planted_at"] = float(entry["planted_at"])
		if entry.has("watered"):
			loaded_plot["watered"] = bool(entry["watered"])
		if entry.has("job") and loaded_plot.crop != "":
			loaded_plot["job"] = (entry.job as Dictionary).duplicate(true)
		plots.append(loaded_plot)
	# Saves anteriores à expansão mantêm todos os canteiros que já possuíam (ver SaveManager._migrate).
	unlocked_plots = clampi(int(data.get("unlocked_plots", maxi(plots.size(), int(Database.farm.get("initial_plots", 3))))), 0, int(Database.farm.corn_plot))
	_ensure_plots()
	played_s = float(data.get("played_s", 0.0))
	game_id = str(data.get("game_id", ""))
	if game_id.length() != 32:
		game_id = _new_game_id()  # save de antes da nuvem ganha o número dele agora
	coins = int(data.get("coins", 0))
	xp = int(data.get("xp", 0))
	level = int(data.get("level", 1))
	progress = ProgressionState.new()
	progress.from_dict(data.get("progression", {}))
	wishes = WishState.new()
	wishes.from_dict(data.get("wishes", {}))
	finds = FindState.new()
	finds.from_dict(data.get("finds", {}))
	walk_state = WalkState.new()
	walk_state.from_dict(data.get("walks", {}))
	friend_state = FriendState.new()
	friend_state.from_dict(data.get("friends", {}))
	park = ParkState.new()
	park.from_dict(data.get("park", {}))
	projects = ProjectState.new()
	projects.from_dict(data.get("projects", {}))
	growth = GrowthState.new()
	growth.from_dict(data.get("growth", {}))
	fishing = FishingState.new()
	fishing.from_dict(data.get("fishing", {}))
	week = WeekState.new()
	week.from_dict(data.get("week", {}))
	_prune_moment_periods()
	if week.started_day < 0:
		week.started_day = week_day_number()
		_anchor_arrival()
	_week_touch()
	if week.settled < 0:
		_week_init_settle()
	album = AlbumState.new()
	album.from_dict(data.get("album", {}))
	album.featured = featured_photos()  # saves do varal antigo (três fotos): fica só a mais nova na capa
	dog.sleep_bonus = house_sleep_bonus()  # sem commit: o tempo salvo já vale com a caminha atual
	if growth.taste_seed == 0:
		growth.taste_seed = maxi(1, absi(hash("taste:" + str(int(progress.started_at)))))
	economy = EconomyState.new()
	economy.from_dict(data.get("economy", {}))
	prizes = PrizeQueue.new()
	prizes.from_array(data.get("prizes", []))
	news.assign(data.get("news", []))
	_news_signature = ""
	_news_muted = false
	notebook = NotebookState.new()
	notebook.from_dict(data.get("notebook", {}))
	inventory.met = notebook.met
	for item: String in inventory.counts:
		if not item.begins_with(DishRules.PREFIX): notebook.met[item] = true
	_seed_mastery()
	_migrate_leash_training()
	_migrate_yard_objects()
	_migrate_cart_steps()
	_recover_projects()
	_sync_friend_level()
	# Fechamento abrupto: sem início de ausência salvo, o último instante ativo gravado é o início estimado.
	# Só estima; quem encerra a ausência é o SaveManager (carregar não cura nem repete).
	if dog.away_since <= 0.0 and friend_state.last_active_at > 0.0 and friend_state.last_active_at < now():
		dog.away_since = maxf(friend_state.last_active_at, dog.updated_at)
	animals = {}
	if data.has("animals"):
		for id: String in Database.animals:
			if has_upgrade(Database.animals[id].station):
				var remaining := animal_capacity(Database.animals[id].station) - animal_count(Database.animals[id].station)
				animals[id] = clampi(int(data.animals.get(id, 0)), 0, remaining)
	else:
		# Na versão anterior cada abrigo comprado já mostrava dois animais.
		for id: String in Database.animals:
			if has_upgrade(Database.animals[id].station) and Database.animals[id].get("legacy", false):
				animals[id] = 2
	# Save de antes das novidades: o que já estava aberto não vira "Novo!".
	if not data.get("progression", {}).has("seen"):
		_mark_all_seen()
	# Viagem vencida com o jogo fechado volta agora (sem segundo sorteio); o cartão sai da marca persistida.
	return_due_walk(false)
	_auto_store_baggage()
	_settle_fishing_on_load()
	if not data.has("notebook"):
		_seed_notebook()
	_changed()


## O Caderno do Tiro mostrou estas coisas (entraram com cor na folha). `opening` = foi a tela que abriu.
func see_in_notebook(ids: Array, opening: bool = false) -> void:
	for id: String in ids:
		notebook.shown[id] = true
	if opening:
		notebook.opened += 1
		notebook.quiet = false
	if opening or not ids.is_empty():
		_changed()


## Save de antes do Caderno do Tiro: conhece o que os contadores provam que já passou pela mão, e nada disso vira novidade.
func _seed_notebook() -> void:
	for id: String in Database.items:
		if id.begins_with(DishRules.PREFIX):
			continue
		for kind: String in ["produce", "harvest", "find_item", "walk_item", "fish", "bought", "feed", "cart_item", "orchard"]:
			if progress.stat("%s:%s" % [kind, id]) > 0:
				notebook.met[id] = true
				break
		if progress.seen.has("ui:bag:" + id) or growth.delivered.values().any(func(given: Dictionary) -> bool: return given.has(id)):
			notebook.met[id] = true
	notebook.quiet = true


func _ensure_stations() -> void:
	for id: String in Database.stations:
		if not stations.has(id):
			stations[id] = StationState.new()


func _changed() -> void:
	var perf := PerfRecorder.begin()
	if _changed_depth == 0:
		_just_completed.clear()
	_changed_depth += 1
	_changed_inner()
	_changed_depth -= 1
	PerfRecorder.end("game_state.changed", perf)


func _changed_inner() -> void:
	_sync_path_stats()
	_complete_quests()
	_sync_week_farm()
	_sync_auto_grants()
	sync_friend_window()
	# Contratos antigos já entregues contam na evolução da banca, sem repetir prêmios.
	var contracts := 0
	for order_id: String in Database.progression.orders:
		if str(Database.progression.orders[order_id].get("channel", "neighbors")) == "contracts":
			contracts += progress.stat("order:" + order_id)
	progress.stats["contracts"] = contracts
	progress.stats["storage_upgrades"] = storage_upgrades_owned()
	_sync_shared_quests()
	_sync_step()
	_sync_belly()
	update_wishes()
	update_finds()
	_sync_growth()
	_sync_week_story()
	_sync_week_routine()
	_sync_today()
	_sync_weeklies()
	_sync_recipe_prize()
	_sync_house()
	# O que as sincronizações acima mudaram (compra automática, contadores) completa já nesta chamada.
	if _complete_quests():
		_sync_step()
	_sync_news()
	Events.state_changed.emit()


## IDs antigos continuam válidos para requisitos/saves; só a missão do personagem paga prêmio.
func _sync_shared_quests(instant: bool = false) -> void:
	# Um marco antigo recebido equivale à sua nova missão canônica; não paga outra vez.
	for alias: String in Database.quests:
		var target := str(Database.quests[alias].get("shared_with", ""))
		if target != "" and progress.claimed_quests.has(alias):
			progress.claimed_quests[target] = true
	for _i in Database.quests.size():
		var id := progress.current_main_quest()
		var shared := str(Database.quests.get(id, {}).get("shared_with", ""))
		if shared == "" or not progress.claimed_quests.has(shared):
			break
		_finish_quest(id, false, instant)


## Ao mudar o passo de uma linha, guarda os contadores dos objetivos "fresh" (base = agora).
func _sync_step() -> void:
	var active := progress.active_steps()
	for line: String in progress.steps.keys():
		if not active.has(line):
			progress.steps.erase(line)
	for line: String in active:
		var current: String = active[line]
		var base := {}
		for goal: Dictionary in Database.quests[current].goals:
			if goal.get("fresh", false):
				base[goal.key] = progress.stat(goal.key)
		if progress.steps.get(line, {}).get("quest", "") == current:
			# Mesmo passo (save antigo): a base só mantém os contadores que ainda são "fresh".
			var kept: Dictionary = progress.steps[line].get("base", {})
			for key: String in kept.keys():
				if not base.has(key):
					kept.erase(key)
			continue
		progress.steps[line] = {"quest": current, "base": base, "at": int(now()), "t": int(played_s)}


## Conclui só o passo principal atual, com as mesmas recompensas e sinais.
func dev_complete_main_step() -> void:
	if not BuildInfo.is_dev():
		return
	var id := progress.current_main_quest()
	if id != "":
		_dev_complete_quest(id)
		_changed()

# --- Amigos do Tiro --------------------------------------------------------

func friend_def(id: String) -> Dictionary:
	return Database.friends.get("friends", {}).get(id, {})


func friend_unlocked(id: String) -> bool:
	var def := friend_def(id)
	return not def.is_empty() and requirement_error(def.get("requirements", {})) == ""


## O maior bloco local já observado impede voltar uma janela ao atrasar relógio/fuso.
func friend_window_index() -> int:
	var seconds := int(Database.friends.settings.window_hours) * 3600
	return maxi(friend_state.window_index, floori(float(_local_time()) / seconds))


func friend_window() -> String:
	var local := friend_window_index() * int(Database.friends.settings.window_hours) * 3600
	return Time.get_date_string_from_unix_time(local) + "-%d" % (int(Time.get_datetime_dict_from_unix_time(local).hour) / int(Database.friends.settings.window_hours))


## Amigo que um passo ativo da história pede para encontrar/presentear ("" se nenhum). Só vale para visitantes
## (os `always` já estão na Praça) e some quando o objetivo é cumprido, para o "Ir" sempre achá-lo.
func _forced_friend() -> String:
	var steps: Array = progress.active_steps().values()
	steps.append(progress.current_main_quest())
	for quest_id: Variant in steps:
		for goal: Dictionary in Database.quests.get(str(quest_id), {}).get("goals", []):
			if str(goal.get("type", "")) != "stat":
				continue
			var key := str(goal.get("key", ""))
			if not (key.begins_with("friend_met:") or key.begins_with("friend_gift:")):
				continue
			var id := key.get_slice(":", 1)
			if bool(friend_def(id).get("always", false)) or not friend_unlocked(id):
				continue
			if progress.stat(key) < int(goal.get("target", 1)):
				return id
	return ""


## Visitante da janela. A história manda primeiro; depois, quem já conheceu e tem o prato que o amigo quer (e ainda não
## ganhou presente nesta janela) o chama para a Praça. Sem prato à mão, o rodízio de sempre. Quem já está e continua
## servindo fica (nada de trocar à toa); quem já ganhou cede o lugar a outro que tem o que ele quer.
func _friend_visitor() -> String:
	var forced := _forced_friend()
	if forced != "":
		return forced
	# Amigo recém-apresentado por outro (Paçoca, Nuvem): é o visitante garantido da Praça até ser conhecido.
	for id: String in Database.friends.friends:
		var intro: Dictionary = friend_def(id)
		if intro.get("requirements", {}).has("introduced_by") and not bool(intro.get("always", false)) and friend_unlocked(id) and not friend_met(id):
			return id
	var window := friend_window()
	var current: String = friend_state.visitor if friend_state.visitor_window == window else ""
	var ids: Array[String] = []
	for id: String in Database.friends.friends:
		if not bool(friend_def(id).get("always", false)) and friend_unlocked(id):
			ids.append(id)
	ids.sort()
	var ready: Array[String] = []
	for id: String in ids:
		if friend_gift_ready(id):
			ready.append(id)
	if current != "":
		return current if current in ready or ready.is_empty() else ready[0]
	if not ready.is_empty():
		return ready[0]
	return ids[posmod(friend_window_index(), ids.size())] if not ids.is_empty() else ""


## Fixa o visitante inclusive se novos requisitos forem cumpridos durante a janela (ou se um prato novo o trocou).
func sync_friend_window() -> bool:
	var window := friend_window()
	var visitor := _friend_visitor()
	if friend_state.visitor_window == window and visitor == friend_state.visitor:
		return false
	friend_state.visitor = visitor
	friend_state.window_index = friend_window_index()
	friend_state.visitor_window = window
	return true


func friends_present() -> Array[String]:
	var ids: Array[String] = []
	for id: String in Database.friends.friends:
		if bool(friend_def(id).get("always", false)) and friend_unlocked(id):
			ids.append(id)
	var visitor := _friend_visitor()
	if visitor != "" and friend_unlocked(visitor):
		ids.append(visitor)
	return ids


func friend_hearts(id: String) -> int:
	return friend_state.hearts(id, Database.friends.settings.hearts)


## Quantos amigos já têm pelo menos `hearts` corações (requisito `friends` do Para crescer).
func friends_with_hearts(hearts: int) -> int:
	var total := 0
	for id: String in Database.friends.friends:
		if friend_hearts(id) >= hearts:
			total += 1
	return total


func friend_walk_bonus() -> int:
	var total := 0
	for id: String in Database.friends.friends:
		var bonus: Dictionary = friend_def(id).get("walk_bonus", {})
		if not bonus.is_empty() and friend_hearts(id) >= int(bonus.hearts):
			total += int(bonus.rolls)
	return total


func _sync_friend_level() -> void:
	var total := 0
	for id: String in Database.friends.friends:
		total += friend_hearts(id)
		progress.stats["friend_hearts:" + id] = friend_hearts(id)
	progress.stats["friend_level"] = total


func _friend_heart_reward(id: String, gifts: int) -> Dictionary:
	var reward: Dictionary = {"coins": 0, "items": {}, "collections": []}
	var claimed := int(friend_state.entry(id).claimed_hearts)
	var thresholds: Array = Database.friends.settings.hearts
	for i in thresholds.size():
		if gifts < int(thresholds[i]) or i < claimed:
			continue
		var next: Dictionary = friend_def(id).heart_rewards[i]
		reward.coins += int(next.get("coins", 0))
		_add_amounts(reward.items, next.get("items", {}))
		reward.collections.append_array(next.get("collections", []))
	return reward


## Já conheceu esse amigo (cumprimentou no passeio ou ao tocar nele na Praça)?
func friend_met(id: String) -> bool:
	return progress.stat("friend_met:" + id) > 0


func greet_friend_error(id: String) -> String:
	var def := friend_def(id)
	if def.is_empty():
		return "Amigo desconhecido"
	if not friend_unlocked(id):
		return requirement_error(def.get("requirements", {}))
	return ""


## Encontro com um amigo (passeio ou bandeja da Praça). Não dá coração. Na 1ª vez conta `friend_met:<id>`,
## dá coragem e avisa; depois só soma `friend_greet:<id>` em silêncio.
func greet_friend(id: String) -> String:
	var reason := greet_friend_error(id)
	if reason != "":
		return reason
	_count("friend_greet:" + id)
	if not friend_met(id):
		_count("friend_met:" + id)
		_gain_courage("friend_first", int(friend_def(id).get("courage", -1)))
		Events.friend_met.emit(id)
		if not bool(friend_def(id).get("always", false)):
			# O visitante recém-conhecido fica na Praça até o fim da janela (senão o rodízio o tira assim que o passo se cumpre).
			friend_state.visitor = id
			friend_state.window_index = friend_window_index()
			friend_state.visitor_window = friend_window()
		Events.notice_requested.emit("info", "Conheceu %s %s!" % [str(friend_def(id).get("article", "a")), friend_def(id).name], "friend:" + id)
		_changed()
	return ""


# --- Bolinha a dois (Praça e mata, etapa 04) ---

## Quanto falta para a próxima janela de 3 h, em segundos.
func _duo_wait_seconds() -> int:
	var hours := int(Database.friends.settings.window_hours)
	var next := (friend_window_index() + 1) * hours * 3600
	return maxi(0, next - int(_local_time()))


func play_duo_error(id: String) -> String:
	var def := friend_def(id)
	if def.is_empty():
		return "Amigo desconhecido"
	if not friend_unlocked(id):
		return requirement_error(def.get("requirements", {}))
	if id not in friends_present():
		return str(def.name) + " não está na praça agora"
	if str(friend_state.entry(id).get("duo_window", "")) == friend_window():
		return "Brinca de novo daqui a " + TimeText.short(_duo_wait_seconds())
	var error := yard_error("ball")
	if error != "":
		return error
	if not _yard_round.is_empty():
		return "Termine a brincadeira aberta."
	return ""


## Começa a Bolinha do quintal com o amigo junto. Devolve a rodada ({..., duo, friend_score}) ou {error}.
func start_duo(id: String) -> Dictionary:
	var error := play_duo_error(id)
	if error != "":
		return {"error": error}
	var round := start_yard_round("ball")
	if round.has("error"):
		return round
	_yard_round["duo"] = id
	_yard_round["friend_score"] = 0
	_plan_yard_ball(id)
	_yard_round.tutorial = false
	return _yard_round.duplicate(true)


## Fecha a parte do amigo quando a rodada termina (chamada por `_finish_yard_round`): janela, contadores e placar.
func duo_finish(id: String, friend_score: int, result: Dictionary) -> void:
	var entry := friend_state.entry(id).duplicate(true)
	entry["duo_window"] = friend_window()
	friend_state.friends[id] = entry
	var first_duo := progress.stat("play_duo:" + id) == 0
	_count("play_duo")
	_count("play_duo:" + id)
	if first_duo:
		_gain_courage("duo_first")
	result["duo"] = id
	result["friend_score"] = friend_score


## Vontades do amigo (as 6 de `friends.json → wishes`). A da vez sai de quantos presentes ele já ganhou (sem campo
## novo no save): a 1ª, 2ª... 6ª; depois do 6º giram a 2ª até a última.
func friend_wishes(id: String) -> Array:
	return friend_def(id).get("wishes", [])


func friend_wish_index(id: String) -> int:
	var list := friend_wishes(id)
	if list.is_empty():
		return -1
	var gifts := int(friend_state.entry(id).gifts)
	if gifts < list.size() or list.size() < 2:
		return mini(gifts, list.size() - 1)
	return 1 + (gifts - list.size()) % (list.size() - 1)


## A vontade da vez: {likes, stars?}. Vazia se o amigo não tem vontades.
func friend_wish(id: String) -> Dictionary:
	var index := friend_wish_index(id)
	return friend_wishes(id)[index] if index >= 0 else {}


## Estrelas mínimas da vontade da vez (1 = qualquer; 2 = só prato feito junto no Cozinhar junto).
func friend_wish_stars(id: String) -> int:
	return maxi(1, int(friend_wish(id).get("stars", 1)))


## Favorito do amigo agora: um item comum ("carrot_snack") ou a chave de um prato do motor ("dish:petisco:banana+leite").
## Devolve a chave do prato (sem o "dish:") ou "" quando o favorito é um item.
func friend_like_key(id: String) -> String:
	var likes := str(friend_wish(id).get("likes", ""))
	return likes.trim_prefix("dish:") if likes.begins_with("dish:") else ""


## Estrelas do item (só o prato do motor guarda estrelas; o resto vale 1).
func _item_stars(item_id: String) -> int:
	return int(DishRules.parse(item_id).get("stars", 1)) if DishRules.is_dish_id(item_id) else 1


## Itens da mochila que servem de favorito, os de mais estrelas primeiro. `any_stars` ignora o mínimo de estrelas da vontade.
func _friend_like_items(id: String, any_stars: bool = false) -> Array[String]:
	var found: Array[String] = []
	var key := friend_like_key(id)
	var likes := str(friend_wish(id).get("likes", ""))
	var need := 1 if any_stars else friend_wish_stars(id)
	if key == "":
		if likes != "" and inventory.count(likes) > 0:
			found.append(likes)
		return found
	for item_id: String in inventory.counts:
		if inventory.count(item_id) < 1 or _item_stars(item_id) < need:
			continue
		var dish := dish_of_item(item_id)
		if not dish.is_empty() and str(dish.key) == key:
			found.append(item_id)
	found.sort_custom(func(a: String, b: String) -> bool:
		return _item_stars(a) > _item_stars(b))
	return found


## O item que será dado (o de mais estrelas) ou, sem nenhum, o item de referência para ícone, nome e "Como fazer".
func friend_like_item(id: String) -> String:
	var owned := _friend_like_items(id)
	if not owned.is_empty():
		return owned[0]
	var key := friend_like_key(id)
	if key == "":
		return str(friend_wish(id).get("likes", ""))
	var info := DishRules.parse_key(key)
	var made := DishRules.make_id(str(info.get("type", "")), info.get("ingredients", []), friend_wish_stars(id))
	Database.ensure_dish(made)
	return made


func friend_like_count(id: String) -> int:
	var total := 0
	for item_id: String in _friend_like_items(id):
		total += inventory.count(item_id)
	return total


func friend_like_name(id: String) -> String:
	return Database.item_name(friend_like_item(id))


## O amigo (já conhecido) tem agora o que quer e ainda não ganhou presente nesta janela?
func friend_gift_ready(id: String) -> bool:
	if friend_def(id).is_empty() or not friend_unlocked(id) or not friend_met(id):
		return false
	if str(friend_state.entry(id).last_window) == friend_window():
		return false
	return not _friend_like_items(id).is_empty()


## Amigos na Praça que podem ganhar o presente agora (selo do botão Amigos).
func friends_gift_ready() -> Array[String]:
	var ids: Array[String] = []
	for id: String in friends_present():
		if give_friend_error(id) == "":
			ids.append(id)
	return ids


## Achado pequeno que o amigo devolve quando o prato tem 3 estrelas (da tabela de visita dele, sem moedas). Determinístico.
func _friend_star_gift(id: String, item_id: String, gifts: int) -> Dictionary:
	if _item_stars(item_id) < 3:
		return {}
	var loot: Array = friend_def(id).get("visit_gift", {}).get("loot", [])
	return (Loot.roll(loot, 1, hash("%s:star:%d" % [id, gifts])).get("items", {}) as Dictionary).duplicate()


## Segundos até a próxima janela de presentes do amigo (de 3 em 3 horas).
func friend_next_window_seconds() -> int:
	return _duo_wait_seconds()


## Como conhecer um amigo que ainda não apareceu: a dica dele ou, se outro amigo o apresenta, quem.
func friend_hint(id: String) -> String:
	if friend_def(id).get("requirements", {}).has("introduced_by") and str(friend_def(id).get("hint", "")) != "":
		return str(friend_def(id).hint)
	for other: String in Database.friends.friends:
		if str(friend_def(other).get("introduces", "")) == id:
			return "%s apresenta" % str(friend_def(other).name)
	return str(friend_def(id).get("hint", "Na Praça"))


## Para onde o "Cozinhar" leva no fogão: "recipe:<id>" (receita fixa que dá o item), "dish:<tipo>:<ingredientes>" (prato já
## conhecido) ou "invent:<tipo>:<ingredientes>" (ainda desconhecido: abre o Inventar com o que você tem já nos espaços).
## Vontade de 2 estrelas sempre vai pelo motor (a receita fixa não guarda estrelas).
func friend_cook_focus(id: String) -> String:
	var likes := str(friend_wish(id).get("likes", ""))
	if likes == "":
		return ""
	if not likes.begins_with("dish:"):
		for recipe_id: String in Database.recipes:
			if Database.recipe_output(Database.recipes[recipe_id]) == likes and not bool(Database.recipes[recipe_id].get("hidden", false)):
				return "recipe:" + recipe_id
		return ""
	var info := DishRules.parse_key(likes.trim_prefix("dish:"))
	var type_id := str(info.get("type", ""))
	var ingredients: Array = info.get("ingredients", [])
	if friend_wish_stars(id) < 2:
		for recipe_id: String in Database.recipes:
			var recipe: Dictionary = Database.recipes[recipe_id]
			if bool(recipe.get("hidden", false)) or str(recipe.get("dish_type", "")) != type_id:
				continue
			if str(dish_of_item(Database.recipe_output(recipe)).get("key", "")) == likes.trim_prefix("dish:") and content_error("recipe", recipe_id, recipe) == "":
				return "recipe:" + recipe_id
	if dish_known(type_id, ingredients):
		return "dish:%s:%s" % [type_id, "+".join(PackedStringArray(ingredients))]
	return "invent:%s:%s" % [type_id, "+".join(PackedStringArray(ingredients))]


## Texto do prêmio do próximo coração ("Passeia junto", "Visita a Casa com presente"...) ou "" se já tem todos.
func friend_next_heart_text(id: String) -> String:
	var hearts := friend_hearts(id)
	var texts: Array = friend_def(id).get("heart_texts", [])
	return str(texts[hearts]) if hearts < texts.size() else ""


## Quantos presentes faltam para o próximo coração (0 se já tem todos).
func friend_gifts_to_heart(id: String) -> int:
	var hearts := friend_hearts(id)
	var thresholds: Array = Database.friends.settings.hearts
	return int(thresholds[hearts]) - int(friend_state.entry(id).gifts) if hearts < thresholds.size() else 0


func give_friend_error(id: String) -> String:
	if not friend_unlocked(id):
		return requirement_error(friend_def(id).get("requirements", {})) if not friend_def(id).is_empty() else "Amigo desconhecido"
	if id not in friends_present():
		return str(friend_def(id).name) + " não está na praça agora"
	var entry := friend_state.entry(id)
	if str(entry.last_window) == friend_window():
		return "Já ganhou presente nesta janela"
	var owned := _friend_like_items(id)
	if owned.is_empty():
		if friend_wish_stars(id) > 1 and not _friend_like_items(id, true).is_empty():
			return "Ele quer um feito junto: %d estrelas" % friend_wish_stars(id)
		return "Falta " + friend_like_name(id)
	var coming: Dictionary = (_friend_heart_reward(id, int(entry.gifts) + 1).items as Dictionary).duplicate()
	_add_amounts(coming, _friend_star_gift(id, owned[0], int(entry.gifts) + 1))
	return storage_error(coming, {owned[0]: 1})


func give_friend(id: String) -> String:
	var reason := give_friend_error(id)
	if reason != "":
		return reason
	var entry := friend_state.entry(id).duplicate(true)
	var reward := _friend_heart_reward(id, int(entry.gifts) + 1)
	var given := _friend_like_items(id)[0]
	var bonus := _friend_star_gift(id, given, int(entry.gifts) + 1)
	_add_amounts(reward.items, bonus)
	var hearts_before := friend_hearts(id)
	inventory.remove(given)
	entry.gifts = int(entry.gifts) + 1
	entry.last_window = friend_window()
	friend_state.friends[id] = entry
	entry.claimed_hearts = friend_hearts(id)
	if friend_hearts(id) == Database.friends.settings.hearts.size() and float(entry.best_at) == 0.0:
		entry.best_at = now()
	_apply_rewards(reward)
	_count("friend_gift")
	_count("friend_gift:" + id)
	if friend_hearts(id) >= 1: _moment_source("friend", id)
	_album_event("friend_heart", {"friend": id})
	_sync_friend_level()
	_changed()
	Events.items_gained.emit(reward.items, int(reward.coins), Vector2(-1, -1))
	var new_heart := friend_hearts(id) > hearts_before
	Events.friend_gifted.emit(id, {"new_heart": new_heart, "hearts": friend_hearts(id), "bonus": bonus, "item": given})
	if new_heart:
		var texts: Array = friend_def(id).get("heart_texts", [])
		var line := str(texts[friend_hearts(id) - 1]) if friend_hearts(id) - 1 < texts.size() else ""
		Events.notice_requested.emit("gold", "%s: %dº coração! %s" % [str(friend_def(id).name), friend_hearts(id), line], "")
		if friend_hearts(id) >= Database.friends.settings.hearts.size():
			var introduced := str(friend_def(id).get("introduces", ""))
			if introduced != "" and not friend_met(introduced):
				var text := str(friend_def(introduced).get("introduced_notice", ""))
				if text != "":
					Events.notice_requested.emit("gold", text, "friend:" + introduced)
	return ""


## Ajudas do Passear junto dos amigos com coração suficiente: {treat_mult, forgive}. Gravadas no plano ao começar o passeio.
func friend_leash_aids() -> Dictionary:
	var aids := {}
	for id: String in Database.friends.friends:
		var aid: Dictionary = friend_def(id).get("leash_aid", {})
		if aid.is_empty() or friend_hearts(id) < int(aid.get("hearts", 99)):
			continue
		if aid.has("treat_mult"):
			aids["treat_mult"] = maxf(float(aids.get("treat_mult", 1.0)), float(aid.treat_mult))
		if aid.has("forgive"):
			aids["forgive"] = int(aids.get("forgive", 0)) + int(aid.forgive)
		if aid.has("forgive_scare"):
			aids["forgive_scare"] = int(aids.get("forgive_scare", 0)) + int(aid.forgive_scare)
		if aid.has("ingredient"):
			aids["ingredient"] = (aid.ingredient as Array).duplicate()
	return aids


## Chance extra de achado raro no Deixar passear (Fred com coração suficiente). A garantia de sempre continua valendo.
func friend_rare_bonus() -> float:
	var total := 0.0
	for id: String in Database.friends.friends:
		var bonus: Dictionary = friend_def(id).get("rare_bonus", {})
		if not bonus.is_empty() and friend_hearts(id) >= int(bonus.get("hearts", 99)):
			total += float(bonus.get("chance", 0.0))
	return total


## O app saiu de cena (segundo plano/fechar): fixa o Tiro e abre a ausência protegida. Idempotente.
func begin_absence(at: float) -> void:
	dog.begin_absence(minf(at, now()))


## O app voltou (ou o save foi carregado): projeta a ausência uma única vez e volta às taxas online.
## Devolve true se havia ausência. Não cria visitas nem presentes: isso é do `update_friend_visits`.
func end_absence() -> bool:
	if not dog.end_absence(now()):
		return false
	_changed()
	return true


## Só o ciclo de presença do SaveManager chama esta ação. Não é atualização por timer,
## nem parte de from_dict/troca de slot. Uma ausência contínua de oito horas é necessária.
func update_friend_visits(away_since: float = -1.0) -> void:
	var since := friend_state.last_active_at if away_since < 0.0 else away_since
	var interval := float(Database.friends.settings.visit_hours) * 3600.0
	if since <= 0.0 or now() - since < interval:
		return
	var changed := false
	for id: String in Database.friends.friends:
		var entry := friend_state.entry(id).duplicate(true)
		if friend_hearts(id) < Database.friends.settings.hearts.size() or bool(entry.visit_pending):
			continue
		if now() - maxf(since, maxf(float(entry.best_at), float(entry.last_visit))) < interval:
			continue
		var gift: Dictionary = friend_def(id).visit_gift
		var seed := hash(id + ":" + str(entry.last_visit) + ":" + str(since))
		var reward := Loot.roll(gift.get("loot", []), 1, seed)
		reward.coins += Loot.amount(gift.get("coins", 0), seed + 1)
		entry.visit_pending = true
		_album_event("friend_visit", {"item": id, "world": "house"})
		entry.visit_gift = reward
		entry.last_visit = now()
		friend_state.friends[id] = entry
		changed = true
	if changed:
		_changed()


func collect_friend_visit_error(id: String) -> String:
	var entry := friend_state.entry(id)
	if not bool(entry.visit_pending):
		return "Nenhuma visita"
	return storage_error(entry.visit_gift.get("items", {}))


func collect_friend_visit(id: String) -> String:
	var reason := collect_friend_visit_error(id)
	if reason != "":
		return reason
	var entry := friend_state.entry(id)
	var reward: Dictionary = entry.visit_gift.duplicate(true)
	entry.visit_pending = false
	entry.visit_gift = {}
	_album_event("friend_visit", {"item": id, "world": "house"})
	_apply_rewards(reward)
	_changed()
	Events.items_gained.emit(reward.get("items", {}), int(reward.get("coins", 0)), Vector2(-1, -1))
	return ""


# Jeito e diário são lembranças: nunca concedem prêmios nem alteram necessidades.
func _diary(kind: String, title: String, receipt: String = "") -> void:
	if receipt != "" and growth.diary_receipts.has(receipt): return
	var rule: Dictionary = Database.growth.get("diary", {})
	var template := str(rule.get("templates", {}).get(kind, ""))
	if template == "": return
	if receipt != "": growth.diary_receipts[receipt] = true
	growth.diary.append({"at": now(), "day": routine_period("daily"), "kind": kind, "text": template.format({"name": title})})
	while growth.diary.size() > int(rule.get("limit", 20)): growth.diary.pop_front()


# --- Livro de receitas (Primeira semana, E11) --------------------------------------------------------------

func _recipe_tier(rows: Array, points: int) -> Dictionary:
	var result: Dictionary = {}
	for row: Dictionary in rows:
		if points < int(row.points):
			break
		result = row
	return result


func recipe_mastery(key: String) -> Dictionary:
	var rows: Array = Database.recipe_book.mastery
	var record := dish_record(key)
	var points := int(record.get("points", 0))
	var tier := _recipe_tier(rows, points)
	var every := int(tier.get("gift_every", 0)) if _recipe_gift_allowed(key) else 0
	var next := 0
	for row: Dictionary in rows:
		if int(row.points) > points:
			next = int(row.points)
			break
	return tier.merged({"score": points, "next": next,
		"until_gift": every - int(record.get("gift_progress", 0)) if every > 0 else 0})


func _recipe_gift_allowed(key: String) -> bool:
	if key.begins_with("recipe:"):
		var def: Dictionary = Database.recipes.get(key.trim_prefix("recipe:"), {})
		return DishRules.is_meal(str(def.get("dish_type", ""))) or str(def.get("dish_type", "")) in ["petisco", "biscoito"]
	var type_id := key.get_slice(":", 1)
	return DishRules.is_meal(type_id) or type_id in ["petisco", "biscoito"]


## Dados do cozinheiro salvos no Livro: pontos, pratos recolhidos pelo Panelão e nível já comemorado.
func _chef_data() -> Dictionary:
	return _recipe_book_section("chef")


## Os 9 níveis do cozinheiro (nome, pontos, habilidade), para o Caminho do cozinheiro.
func chef_levels() -> Array:
	return Database.recipe_book.chef


## Índice (0 a 8) do nível para uma quantidade de pontos.
func _chef_level_at(points: int) -> int:
	var result := 0
	var rows: Array = Database.recipe_book.chef
	for i in rows.size():
		if points >= int(rows[i].points):
			result = i
	return result


## Multiplicador do Cozinhar junto (Mão leve): zonas e tolerâncias maiores.
func chef_gesture_scale() -> float:
	return float(Database.cooking.get("light_hand", 1.15)) if chef_skill("light_hand") else 1.0


func chef_points() -> int:
	return int(_chef_data().get("points", 0))


## Habilidades cumulativas: a de cada nível alcançado.
func chef_skill(id: String) -> bool:
	var rows: Array = Database.recipe_book.chef
	for i in range(_chef_level_at(chef_points()) + 1):
		if str(rows[i].skill.id) == id:
			return true
	return false


func chef_info() -> Dictionary:
	var points := chef_points()
	var rows: Array = Database.recipe_book.chef
	var level := _chef_level_at(points)
	var skills: Array[String] = []
	for i in range(level + 1):
		skills.append(str(rows[i].skill.id))
	var next := int(rows[level + 1].points) if level + 1 < rows.size() else 0
	var slots := 4 if "chef_hat" in skills else (3 if "queue3" in skills else 0)
	var result: Dictionary = (rows[level] as Dictionary).duplicate()
	result.merge({"score": points, "level": level, "next": next, "skills": skills, "slots": slots,
		"exact_preview": "preview" in skills, "save_ingredient": "thrifty" in skills}, true)
	return result


## Soma pontos de cozinheiro. Cada nível alcançado emite `chef_level_up` e o chapéu de chef entrega a coleção uma vez.
func chef_add(points: int) -> void:
	if points <= 0:
		return
	var data := _chef_data()
	var before := _chef_level_at(int(data.get("points", 0)))
	data["points"] = int(data.get("points", 0)) + points
	var after := _chef_level_at(int(data.points))
	for level in range(before + 1, after + 1):
		if str(Database.recipe_book.chef[level].skill.id) == "chef_hat":
			_grant_automatic("chef:chef_hat", {"collections": ["week_chef_hat"]})
		Events.chef_level_up.emit(level)


## Ao cozinhar um prato: 1 ponto, mais as estrelas do Cozinhar junto.
func _chef_dish_points(stars: int, together: bool) -> void:
	chef_add(int(Database.recipe_book.chef_points.dish) + (clampi(stars, 1, 3) if together else 0))


func _recipe_preparation(key: String, stars: int, together: bool) -> Dictionary:
	var mastery := recipe_mastery(key)
	var quality := clampi(stars, 1, 3) if together else int(mastery.stars)
	var time := CookRules.time_factor(quality) if together else float(mastery.time)
	return {"stars": quality, "time": time, "points": quality if together else 1,
		"tier": int(mastery.points), "specialty": int(mastery.points) == 30, "gift": int(int(mastery.until_gift) == 1),
		"gift_progress": 0 if int(mastery.until_gift) <= 1 else int(dish_record(key).get("gift_progress", 0)) + 1}


func _record_recipe_preparation(key: String, preparation: Dictionary) -> void:
	var record := dish_record(key)
	var rows: Array = Database.recipe_book.mastery
	record["points"] = mini(int(rows.back().points), int(record.get("points", 0)) + int(preparation.points))
	var next_tier := _recipe_tier(rows, int(record.points))
	record["gift_progress"] = int(preparation.gift_progress) if int(next_tier.points) == int(preparation.tier) else 0


func _discover_book_dish(type_id: String, ingredients: Array, source: String) -> bool:
	var key := dish_key(type_id, ingredients)
	if key == "" or week.dishes.has(key):
		return false
	week.dishes[key] = {"stars": 0, "made": 0, "day": week_day(), "source": source}
	_count("dishes_known")
	chef_add(int(Database.recipe_book.chef_points.new_dish))
	Events.dish_discovered.emit(key, DishRules.name_of(type_id, ingredients))
	return true


## Pratos diferentes já feitos de um tipo: {"cenoura+batata": {key, recipe, item, ingredients, stars, made, order}}. Repetir um
## ingrediente não faz outro prato no Livro; receita fixa e invenção com os mesmos ingredientes contam uma vez só.
func recipe_made(type_id: String) -> Dictionary:
	var result := {}
	var order := week.dishes.keys()
	for entry: Dictionary in recipe_book_entries():
		var record := dish_record(str(entry.key))
		var made := int(record.get("made", 0))
		if str(entry.type) != type_id or made <= 0:
			continue
		var ingredients := DishRules.distinct(entry.ingredients)
		var id := "+".join(PackedStringArray(ingredients))
		var old: Dictionary = result.get(id, {})
		result[id] = {"key": entry.key if int(old.get("made", 0)) < made else old.key, "recipe": str(entry.get("recipe", "")) if int(old.get("made", 0)) < made else old.recipe,
			"ingredients": ingredients, "stars": maxi(int(record.get("stars", 1)), int(old.get("stars", 0))), "made": made + int(old.get("made", 0)),
			"order": maxi(order.find(str(entry.key)), int(old.get("order", -1)))}
	return result


## Título novo de um tipo de prato: guarda, entrega a receita secreta dele (se houver) e avisa. Só com o Livro aberto.
## `announce` falso = o Livro está abrindo: a festa é lá dentro.
func _sync_recipe_titles(type_id: String, announce: bool = true) -> void:
	if not recipe_book_open() or RecipeTitles.goals(type_id).is_empty():
		return
	var titles := _recipe_book_section("titles")
	var before := int(titles.get(type_id, 0))
	var level := RecipeTitles.level(type_id, recipe_made(type_id).size())
	if level <= before:
		return
	titles[type_id] = level
	for title in range(before + 1, level + 1):
		var gift := _named_book_recipe(RecipeTitles.gift(type_id, title))
		if not gift.is_empty():
			_discover_book_dish(type_id, gift.ingredients, "title")
	if announce:
		Events.recipe_title_up.emit(type_id, level)


func sync_recipe_titles() -> void:
	for type_id: String in DishRules.types():
		_sync_recipe_titles(type_id, false)


## Quantos pratos de um tipo o Livro já mostrou (-1 = nunca aberto nesse tipo). O que passou disso entra com festa.
func recipe_shown(type_id: String) -> int:
	return int(week.recipe_book.get("shown", {}).get(type_id, -1))


func mark_recipe_shown(type_id: String, count: int) -> void:
	if recipe_shown(type_id) != count:
		_recipe_book_section("shown")[type_id] = count
		_changed()


func _recipe_book_section(id: String) -> Dictionary:
	if not week.recipe_book.has(id):
		week.recipe_book[id] = {}
	return week.recipe_book[id]


func _named_book_recipe(id: String) -> Dictionary:
	for entry: Dictionary in Database.dishes.named:
		if str(entry.id) == id:
			return entry
	return {}


## Páginas do Livro já abertas no capítulo (`recipe_book.json → pages`): cada uma com os pratos com nome dela e quais já foram feitos.
## [{id, name, hint, done, total, dishes: [{id, key, type, ingredients, known}]}]
func recipe_book_pages() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for page: Dictionary in Database.recipe_book.get("pages", []):
		if content_day() < int(page.get("open_chapter", 1)):
			continue
		var dishes: Array[Dictionary] = []
		var done := 0
		for dish_id: Variant in page.get("dishes", []):
			var entry := _named_book_recipe(str(dish_id))
			if entry.is_empty():
				continue
			var key := dish_key(str(entry.type), entry.ingredients)
			var known := recipe_book_state(key) in ["descoberta", "provada", "dominada"]
			done += int(known)
			dishes.append({"id": str(dish_id), "key": key, "type": str(entry.type), "ingredients": entry.ingredients, "known": known})
		result.append({"id": str(page.id), "name": str(page.name), "hint": str(page.get("hint", "")), "done": done, "total": dishes.size(), "dishes": dishes})
	return result


func recipe_secret(id: String) -> Dictionary:
	var config: Dictionary = Database.recipe_book.secrets.get(id, {})
	var entry := _named_book_recipe(id)
	if config.is_empty() or entry.is_empty():
		return {}
	var key := dish_key(str(entry.type), entry.ingredients)
	var owns: Dictionary = week.recipe_book.get("pieces", {})
	var pieces: Array = owns.get(id, [])
	var hinted: bool = week.recipe_book.get("hints", {}).has(id)
	var state := recipe_book_state(key)
	var hint: Dictionary = config.hint
	var revealed: Array[String] = []
	if hinted:
		revealed.append(str(hint.ingredient))
	var ingredients := DishRules.canon(entry.ingredients)
	ingredients.erase(str(hint.ingredient))
	for i: int in pieces:
		if i < ingredients.size() and ingredients[i] not in revealed:
			revealed.append(ingredients[i])
	var next := {}
	for i in config.pieces.size():
		if i in pieces:
			continue
		var origin: Array = config.pieces[i]
		var source: Dictionary = Database.recipe_book.sources[origin[0]]
		var so_far := int(week.recipe_book.get("sources", {}).get(origin[0], 0))
		next = source.merged({"left": maxi(0, int(origin[1]) - so_far)})
		break
	return {"id": id, "key": key, "state": state, "name": str(entry.name) if state not in ["pista", "desconhecida"] else "Receita secreta",
		"pieces": pieces.duplicate(), "hinted": hinted, "hint": hint, "revealed": revealed, "next": next}


func recipe_book_state(key: String) -> String:
	var record := dish_record(key)
	var tasted: bool = week.recipe_book.get("tasted", {}).has(_book_taste_key(key))
	if not record.is_empty() or tasted:
		var tiers: Array = Database.recipe_book.mastery
		if int(record.get("points", 0)) >= int(tiers[2].points):
			return "dominada"
		return "provada" if tasted else "descoberta"
	var parsed := DishRules.parse_key(key.trim_prefix("dish:"))
	if not parsed.is_empty():
		var id := str(DishRules.named(str(parsed.type), parsed.ingredients).get("id", ""))
		if week.recipe_book.get("hints", {}).has(id) or week.recipe_book.get("pieces", {}).has(id):
			return "pista"
	return "desconhecida"


func note_recipe_hint(source: String) -> void:
	if source == "lais":
		var made_mingau := recipe_book_entries().any(func(entry: Dictionary) -> bool: return entry.type == "mingau" and int(dish_record(str(entry.key)).get("made", 0)) > 0)
		if not made_mingau:
			return
	for id: String in Database.recipe_book.secrets:
		var hint: Dictionary = Database.recipe_book.secrets[id].hint
		if str(hint.source) != source or week.recipe_book.get("hints", {}).has(id):
			continue
		_recipe_book_section("hints")[id] = true
		if Database.npcs.has(source):
			_talk_hints[source] = str(hint.text)  # a conversa com o personagem mostra a pista (sem aviso por cima)
		else:
			Events.toast_requested.emit("Pista de receita: %s" % str(hint.text))
		_changed()


## Pista de receita que o personagem acabou de contar nesta conversa (vazio se nenhuma).
func talk_hint(npc_id: String) -> String:
	return str(_talk_hints.get(npc_id, ""))


func _recipe_source(source: String) -> void:
	var counts := _recipe_book_section("sources")
	counts[source] = int(counts.get(source, 0)) + 1
	for id: String in Database.recipe_book.secrets:
		var origins: Array = Database.recipe_book.secrets[id].pieces
		for i in origins.size():
			var origin: Array = origins[i]
			if str(origin[0]) != source or int(counts[source]) < int(origin[1]):
				continue
			var found := _recipe_book_section("pieces")
			var pieces: Array = found.get(id, [])
			if i in pieces:
				continue
			pieces.append(i)
			found[id] = pieces
			if pieces.size() == origins.size():
				var recipe := _named_book_recipe(id)
				_discover_book_dish(str(recipe.type), recipe.ingredients, "pieces")
			Events.recipe_piece_found.emit(id, pieces.size())


func _book_taste_key(key: String) -> String:
	if not key.begins_with("recipe:"):
		return key
	var recipe: Dictionary = Database.recipes.get(key.trim_prefix("recipe:"), {})
	var dish := dish_of_item(Database.recipe_output(recipe))
	return "dish:" + str(dish.key) if not dish.is_empty() else key


## O que o Tiro achou deste prato, em qualquer quantidade de estrelas: "loved", "liked", "odd", "grimace" ou "" (ainda não comeu).
func dish_taste(output: String) -> String:
	var item := output
	var dish := dish_of_item(output)
	if not dish.is_empty():
		var key := "dish:" + str(dish.key)
		item = str(week.recipe_book.get("tasted", {}).get(key, output))
	if growth.tastes.has(item):
		return str(growth.tastes[item])
	return taste_reaction_for(item) if progress.stat("feed:" + item) > 0 else ""


func _note_book_taste(dish: Dictionary, item: String) -> void:
	_note_routine_taste(dish, item)
	var key := "dish:" + str(dish.key)
	var tasted := _recipe_book_section("tasted")
	if tasted.has(key):
		return
	tasted[key] = item


func recipe_ingredient_stock(ingredient: String) -> int:
	var stock := 0
	for item: String in DishRules.ingredient(ingredient).get("items", []):
		stock += inventory.count(item)
	return stock


func recipe_book_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var seen := {}
	for recipe_id: String in Database.recipes_for("stove"):
		var output := Database.recipe_output(Database.recipes[recipe_id])
		var dish := dish_of_item(output)
		if dish.is_empty() or dish.ingredients.is_empty():
			continue
		var key := "recipe:" + recipe_id
		if dish_record(key).is_empty() and recipe_book_state(key) != "provada":
			continue
		entries.append({"key": key, "type": dish.type, "ingredients": dish.ingredients, "recipe": recipe_id, "item": output})
		seen["dish:" + str(dish.key)] = true
	for entry: Dictionary in known_dishes():
		if not seen.has(str(entry.key)):
			entries.append(entry)
	for key: String in week.recipe_book.get("tasted", {}):
		if week.dishes.has(key) or seen.has(key):
			continue
		var parsed := DishRules.parse_key(key.trim_prefix("dish:"))
		if not parsed.is_empty():
			entries.append(parsed.merged({"key": key}))
	return entries


func recipe_book_rows(selected: Array = [], include_secrets: bool = true) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry: Dictionary in recipe_book_entries():
		if not selected.all(func(id: String) -> bool: return id in entry.ingredients):
			continue
		var type_id := str(entry.type)
		var named := DishRules.named(type_id, entry.ingredients)
		if not include_secrets and bool(named.get("secret", false)):
			continue
		var row := entry.duplicate()
		var recipe := str(row.get("recipe", ""))
		row["inputs"] = dish_inputs(row.ingredients) if recipe == "" else recipe_inputs(recipe)
		row["missing"] = 0
		for item: String in row.inputs:
			row.missing += maxi(0, int(row.inputs[item]) - inventory.count(item))
		row["name"] = DishRules.name_of(type_id, row.ingredients) if recipe == "" else Database.item_name(str(row.item))
		row["item"] = row.get("item", DishRules.icon_item(type_id, row.ingredients))
		row["stars"] = int(dish_record(str(row.key)).get("stars", 0))
		row["state"] = recipe_book_state(str(row.key))
		rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.name).naturalnocasecmp_to(str(b.name)) < 0 if a.missing == b.missing else int(a.missing) < int(b.missing))
	return rows


## Último capítulo que abre ingrediente novo para o Livro (o peixe grande abre no 15, o leite no 16).
const DAY_LIMIT_BOOK := 16
var _book_combinations: Dictionary = {}


func _recipe_combinations() -> Array:
	var day := mini(DAY_LIMIT_BOOK, content_day())
	if not _book_combinations.has(day):
		_book_combinations[day] = DishRules.combinations(day)
	return _book_combinations[day]


func recipe_undiscovered_count(ingredient: String) -> int:
	var known := {}
	for entry: Dictionary in recipe_book_entries():
		known[dish_key(str(entry.type), entry.ingredients)] = true
	var total := 0
	for entry: Dictionary in _recipe_combinations():
		if ingredient in entry.ingredients and not known.has(dish_key(str(entry.type), entry.ingredients)):
			total += 1
	return total


func recipe_novelty(selected: Array = [], taste: String = "", limit: int = 1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not has_upgrade("stove"):
		return result
	var tasted: Dictionary = week.recipe_book.get("tasted", {})
	var stocks := {}
	for id: String in DishRules.order():
		stocks[id] = recipe_ingredient_stock(id)
	for entry: Dictionary in _recipe_combinations():
		var type_id := str(entry.type)
		if not selected.all(func(id: String) -> bool: return id in entry.ingredients):
			continue
		if not entry.ingredients.all(func(id: String) -> bool: return int(stocks[id]) >= entry.ingredients.count(id)):
			continue
		if tasted.has(dish_key(type_id, entry.ingredients)):
			continue
		if taste != "" and (not DishRules.is_meal(type_id) or DishRules.taste(entry.ingredients) != taste):
			continue
		result.append(entry)
		if result.size() >= limit:
			break
	return result


var _recipe_sniff_signature := ""
var _recipe_sniff_possible := false


func recipe_can_sniff() -> bool:
	var signature := "%d:%d:%s:%s" % [content_day(), int(has_upgrade("stove")),
		week.recipe_book.get("tasted", {}).size(), inventory.counts.hash()]
	if signature != _recipe_sniff_signature:
		_recipe_sniff_signature = signature
		_recipe_sniff_possible = not recipe_novelty().is_empty()
	return _recipe_sniff_possible


func recipe_ingredient_day() -> Dictionary:
	var config: Dictionary = Database.recipe_book.daily
	var day := week_day()  # o ingrediente renova a cada dois dias de calendário; só abre pelo capítulo
	if not has_upgrade("stove") or content_day() < int(config.from_chapter) or posmod(day - int(config.from_chapter), 2) != 0:
		return {}
	var cycle: Array = config.cycle
	var start := posmod(day - int(config.from_chapter), cycle.size() * 2) / 2
	var available := DishRules.available(content_day())
	for offset in cycle.size():
		var id := str(cycle[(start + offset) % cycle.size()])
		if id in available:
			return {"id": id, "name": DishRules.ingredient(id).name, "day": day, "coins": int(config.base_coins) * 2}
	return {}


func _note_daily_ingredient(ingredients: Array, fresh: bool) -> void:
	var daily := recipe_ingredient_day()
	if not fresh or daily.is_empty() or str(daily.id) not in ingredients:
		return
	var completed := _recipe_book_section("daily")
	if int(completed.get("day", 0)) == int(daily.day):
		return
	completed["day"] = int(daily.day)
	_count("ingredient_of_day")
	# sem aviso: o selo da aba Missões mostra o prêmio nas Diárias


func _novel_food_matches(item: String, taste: String) -> bool:
	var dish := dish_of_item(item)
	return not dish.is_empty() and DishRules.is_meal(str(dish.type)) and not dish.ingredients.is_empty() \
		and not week.recipe_book.get("tasted", {}).has("dish:" + str(dish.key)) and DishRules.taste(dish.ingredients) == taste


func _novel_food(taste: String) -> String:
	for item: String in inventory.counts:
		if inventory.count(item) > 0 and _novel_food_matches(item, taste):
			return item
	return ""

# --- História da primeira semana --------------------------------------------------

func finish_week_arrival() -> void:
	if progress.seen.has("intro"):
		return
	_count("arrival_box")
	# Antes da caixinha as portas do Ato 1 (`story_gate`) valem abertas e o `reset` as marcou como vistas:
	# agora que fecham, o Sítio volta a ser novidade e é anunciado quando o passo 8 for pego.
	for world_id: String in Database.worlds:
		if Database.worlds[world_id].get("requirements", {}).has("story_gate"):
			progress.seen.erase("world:" + world_id)
	mark_seen(["intro"])


## Fim do passeio guiado pela casa (primeira missão): conta o objetivo e libera o Pegar.
func finish_home_tour() -> void:
	if progress.stat("home_tour") > 0:
		return
	_count("home_tour")
	_changed()


## Fim do passeio guiado pela Praça (capítulo 12): conta o objetivo do passo "Conhecer a Praça".
func finish_park_tour() -> void:
	if progress.stat("park_tour") > 0:
		return
	_count("park_tour")
	_changed()


## Fim da lição do Para crescer (capítulo 13): conta o objetivo "Rumo ao Aventureiro".
func finish_growth_tour() -> void:
	if progress.stat("growth_tour") > 0:
		return
	_count("growth_tour")
	_changed()


## Fim da lição "Tudo pronto?" no Para crescer (capítulo 17): conta o objetivo de conferir o que falta.
func finish_growth_check() -> void:
	if progress.stat("growth_check") > 0:
		return
	_count("growth_check")
	_changed()


## Fim da lição do Bosque (capítulo 14): conta o objetivo "Conhecer o Bosque".
func finish_forest_tour() -> void:
	if progress.stat("forest_tour") > 0:
		return
	_count("forest_tour")
	_changed()


## Fim da lição da régua de coragem no painel de passeios (capítulo 12): conta o objetivo "A coragem do Tiro".
func finish_courage_tour() -> void:
	if progress.stat("courage_tour") > 0:
		return
	_count("courage_tour")
	_changed()


## O passeio da casa começa no botão Cuidar (depois da abertura): ele aparece (vazio, com a roleta fechada) antes de ser liberado pela história.
func home_tour_shows_care() -> bool:
	return progress.stat("arrival_box") > 0


func week_quest_day(id: String) -> int:
	var quest: Dictionary = Database.quests.get(id, {})
	var day := int(quest.get("chapter", 0))
	return day if quest.get("kind") == "main" and day >= 1 and day <= week_last_chapter() else 0


func note_week_pier() -> void:
	if farm_lake_open() and progress.stat("week_pier") == 0:
		_count("week_pier")
		_changed()


func week_growth_error(target: String) -> String:
	# O save real passa pela caixinha; as outras fases usam só o painel de crescimento.
	if progress.stat("arrival_box") == 0:
		return ""
	var step := str(Database.week_story.growth_steps.get(target, ""))
	if step == "":
		return ""
	if progress.current_main_quest() != step:
		return "Continue a História"
	if target == "teething" and not week_farewell_complete():
		return "Sirva o almoço de despedida"
	return ""


## "Fazer um prato com ovo": basta ter feito. Save antigo não tem o contador: vale o prato na mochila ou já comido.
func week_dish_made(group: String) -> bool:
	if progress.stat("dish_made:" + group) > 0:
		return true
	if growth.phase == "puppy" and _growth_have({"type": "dish_key", "group": group}, "teething") > 0:
		return true
	return inventory.counts.keys().any(func(item: String) -> bool: return inventory.count(item) > 0 and week_meal_in_group(item, group))


func week_meal_in_group(item: String, group: String) -> bool:
	var dish := dish_of_item(item)
	return not dish.is_empty() and DishRules.is_meal(str(dish.type)) and _dish_in_group(dish.ingredients, Database.growth.key_groups[group])


func week_farewell_complete() -> bool:
	return week.farewell.size() == Database.week_story.farewell.roles.size()


func week_farewell_error(role: String, item: String) -> String:
	if progress.current_main_quest() != str(Database.week_story.farewell.step) or content_day() < week_last_chapter():
		return "O almoço é no último capítulo da semana"
	if not Database.week_story.farewell.roles.has(role):
		return "Lugar desconhecido"
	if week.farewell.has(role):
		return "Prato já servido"
	if not is_meal_item(item) or inventory.count(item) == 0:
		return "Escolha uma refeição da Mochila"
	if role == "tiro" and (walking() or dog.sleeping):
		return "Sirva quando o Tiro estiver por perto e acordado"
	return ""


func serve_week_farewell(role: String, item: String) -> String:
	var error := week_farewell_error(role, item)
	if error != "":
		return error
	week.farewell[role] = item
	if role == "tiro":
		if not feed(item):
			week.farewell.erase(role)
			return "O Tiro não pôde comer"
	else:
		inventory.remove(item)
	if week_farewell_complete():
		_count("week_farewell")
		_album_event("week_farewell", {"world": "farm"})
	_changed()
	return ""


# --- Rotina e linhas da primeira semana --------------------------------------------

func _routine_day_number() -> int:
	return maxi(week.high_day, week_day_number()) - week.started_day + 1


func _week_routine_day(day: int, create: bool = false) -> Dictionary:
	if create and not week.routine.has("days"):
		week.routine["days"] = {}
	var days: Dictionary = week.routine.get("days", {})
	var key := str(week.started_day + day - 1)
	if create and not days.has(key):
		days[key] = {}
	return days.get(key, {})


func _week_routine_pick(day: int) -> void:
	if not farm_week_active() or day != _routine_day_number():
		return
	var record := _week_routine_day(day, true)
	if record.has("activity"):
		return
	var available: Array[String] = []
	for id: String in Database.week_routine.daily_counters:
		var def: Dictionary = Database.week_routine.daily[id]
		var upgrade := str(def.get("upgrade", ""))
		if content_day() < int(def.day) or (upgrade != "" and not has_upgrade(upgrade)):
			continue
		if id == "play" and not yard_open("ball"):
			continue
		if id == "fish" and not farm_lake_open():
			continue
		if id == "eggs" and animal_count("chicken_coop") == 0:
			continue
		if id == "harvest" and accessible_plots() == 0:
			continue
		available.append(id)
	if not available.is_empty():
		record["activity"] = available[posmod(hash([growth.taste_seed, week.started_day + day - 1]), available.size())]


func week_daily_rows(day: int = -1) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if day < 0:
		day = _routine_day_number()
	var record := _week_routine_day(day)
	if not record.has("activity"):
		return rows
	var meals := week.day_record(day)
	var counters: Dictionary = record.get("counts", {})
	for id: String in ["sun", "moon", str(record.activity)]:
		var def: Dictionary = Database.week_routine.daily[id]
		var counter := str(Database.week_routine.daily_counters.get(id, ""))
		var value := int(meals.get(id, {}).get("on_time", false)) if counter == "" else int(counters.get(counter, 0))
		rows.append(def.merged({"id": id, "value": mini(int(def.target), value), "done": value >= int(def.target)}))
	return rows


## Só o selo do dia: o prêmio das três coisas do dia sai pela fila (`_sync_today`).
func _sync_week_dailies(day: int) -> void:
	var rows := week_daily_rows(day)
	if not rows.is_empty() and rows.all(func(row: Dictionary) -> bool: return row.done):
		_grant_automatic("week_daily_seal:%d" % (week.started_day + day - 1), {})


func _routine_period_index() -> int:
	var hour := week_hour()
	var boundaries: Array = Database.week_routine.periods
	for index: int in range(boundaries.size() - 1, -1, -1):
		if hour >= int(boundaries[index]):
			return index
	return boundaries.size() - 1


func _routine_set(key: String, value: String) -> void:
	if not week.routine.has("sets"):
		week.routine["sets"] = {}
	var sets: Dictionary = week.routine.sets
	if not sets.has(key):
		sets[key] = {}
	sets[key][value] = true


func _count_week_routine(counter: String, amount: int) -> void:
	if progress.stat("arrival_box") == 0:
		return
	var is_period_action := counter in ["pet", "play", "trick_lesson"]
	if not is_period_action and counter not in Database.week_routine.daily_counters.values():
		return
	var day := _forced_day if _forced_day > 0 else _routine_day_number()
	if not is_period_action and not farm_week_active() and not _week_routine_day(day).has("activity"):
		return
	var record := _week_routine_day(day, true)
	if not record.has("counts"):
		record["counts"] = {}
	record.counts[counter] = int(record.counts.get(counter, 0)) + amount
	if counter in ["pet", "play"]:
		var period := _routine_period_index()
		var field := counter + "_periods"
		record[field] = int(record.get(field, 0)) | (1 << period)
		if counter == "pet":
			_routine_set("pet", "%d:%d" % [day, period])


## Conta um prato cozinhado (`cook`) ou comido (`feed`): `<verbo>_with:<ingrediente>` para cada ingrediente diferente e
## `<verbo>_named:<id>` quando a combinação é um prato com nome. Peixe grande NÃO soma em `_with:peixe` (é outro ingrediente).
func _count_dish_use(verb: String, type: String, ingredients: Array) -> void:
	var seen: Array[String] = []
	for ingredient_id: Variant in ingredients:
		if str(ingredient_id) not in seen:
			seen.append(str(ingredient_id))
			_count("%s_with:%s" % [verb, ingredient_id])
	var named := DishRules.named(type, ingredients)
	if not named.is_empty():
		_count("%s_named:%s" % [verb, named.id])


func _note_routine_cooked(type: String, ingredients: Array, stars: int) -> void:
	if progress.stat("arrival_box") == 0:
		return
	for pair: Dictionary in DishRules.duples_of(ingredients):
		_routine_set("pairs", "%s:%s" % [pair.a, pair.b])
	var nutrients := DishRules.nutrients(type, ingredients, stars, growth.phase)
	if DishRules.nutrient_ids().all(func(id: String) -> bool: return int(nutrients.get(id, 0)) > 0):
		_routine_set("complete_dish", "yes")
	var recipe := DishRules.named(type, ingredients)
	var id := str(recipe.get("id", ""))
	if Database.recipe_book.secrets.has(id):
		_routine_set("secret", id)


func _note_routine_taste(dish: Dictionary, item: String) -> void:
	if progress.stat("arrival_box") == 0:
		return
	var flavor := DishRules.taste(dish.ingredients)
	if flavor in Database.week_routine.flavors:
		_routine_set("flavors", flavor)
	if dish.type in Database.week_routine.meal_types:
		_routine_set("types", str(dish.type))
	if week.recipe_book.get("tasted", {}).has("dish:" + str(dish.key)):
		return
	var day := _forced_day if _forced_day > 0 else _routine_day_number()
	if farm_week_active() or _week_routine_day(day).has("activity"):
		var record := _week_routine_day(day, true)
		record["dish"] = item
		_count("routine_new_dish")


func _week_line_definition(id: String) -> Dictionary:
	for line: Dictionary in Database.week_routine.lines.values():
		for step: Dictionary in line.steps:
			if step.id == id:
				return step
	return {}


func _week_line_value(id: String) -> int:
	var sets: Dictionary = week.routine.get("sets", {})
	match id:
		"invention": return progress.stat("routine_invent")
		"flavors", "types", "complete_dish", "favorite", "pet", "secret":
			return sets.get(id, {}).size()
		"pair", "pairs": return sets.get("pairs", {}).size()
		"five", "chef": return int(week.routine.get("book_count", 0))
		"sit_meal": return progress.stat("trick_meal:sit")
		"shows": return progress.stat("trick_show")
		"paw", "full_week": return well_fed_days()
		"skilled", "tricks":
			var level := int(Database.week_routine.skilled_level if id == "skilled" else Database.week_routine.learned_level)
			var result := 0
			for trick: String in Database.week_routine.tricks:
				result += int(trick_level(trick) >= level)
			return result
		"lunches", "nights", "streak":
			var total := 0
			for key: String in week.days:
				var meals: Dictionary = week.days[key]
				if id == "lunches":
					total += int(meals.get("sun", {}).get("on_time", false))
				elif id == "nights":  # comidinha da noite (o cartão Boa noite só existe no dia 1)
					total += int(meals.get("moon", {}).get("on_time", false))
				elif bool(meals.get("paw", false)) and bool(week.day_record(int(key) - 1).get("paw", false)):
					return 2
			return total
		"train", "play", "perfect":
			var result := 0
			var play_mask: int = (1 << Database.week_routine.periods.size()) - 1
			var days: Dictionary = week.routine.get("days", {})
			for civil: String in days:
				var record: Dictionary = days[civil]
				var counts: Dictionary = record.get("counts", {})
				match id:
					"train": result += int(int(counts.get("trick_lesson", 0)) > 0)
					"play":
						var bits := int(record.get("play_periods", 0))
						var periods := 0
						for index: int in Database.week_routine.periods.size():
							periods += int((bits & (1 << index)) != 0)
						result = maxi(result, periods)
						if bits == play_mask:
							return result
					"perfect":
						var day := int(civil) - week.started_day + 1
						if meals_on_time(day) >= Database.meals.periods.size() and int(counts.get("play", 0)) > 0 \
								and int(counts.get("pet", 0)) > 0 and int(counts.get("trick_lesson", 0)) > 0:
							return 1
			return result
	return 0


func week_line_rows(line: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var def: Dictionary = Database.week_routine.lines.get(line, {})
	var copy: Dictionary = Database.week_routine.text
	for step: Dictionary in def.get("steps", []):
		var done := prize_done("week_line:" + str(step.id))
		var value := int(step.target) if done else mini(int(step.target), _week_line_value(str(step.id)))
		var lock_text := ""
		if content_day() < int(step.day):
			lock_text = str(copy.locked)
		elif step.go.has("kitchen") and not has_upgrade("stove"):
			lock_text = str(copy.stove_locked)
		rows.append(step.merged({"value": value, "done": done, "locked": lock_text != "",
			"lock_text": lock_text, "line": str(def.title)}))
	return rows


func week_routine_next_step() -> Dictionary:
	var available: Array[Dictionary] = []
	for line: String in Database.week_routine.lines:
		for row: Dictionary in week_line_rows(line):
			if not row.done and not row.locked:
				available.append(row)
				break
	if available.is_empty():
		return {}
	return available[posmod(hash([growth.taste_seed, week.started_day, week_day()]), available.size())]


func _sync_week_routine() -> void:
	if progress.stat("arrival_box") == 0:
		return
	var day := _routine_day_number()
	_week_routine_pick(day)
	_sync_week_dailies(day)
	if int(week.routine.get("book_size", -1)) != week.dishes.size():
		# Todas as chaves de prato são canônicas, incluindo as receitas fixas.
		var keys := {}
		for key: String in week.dishes:
			keys[_book_taste_key(key)] = true
		week.routine["book_size"] = week.dishes.size()
		week.routine["book_count"] = keys.size()
	for line: String in Database.week_routine.lines:
		for row: Dictionary in week_line_rows(line):
			if row.done or content_day() < int(row.day) or int(row.value) < int(row.target):
				continue
			var receipt := "week_line:" + str(row.id)
			_queue_prize({"id": receipt, "kind": "badge", "npc": str(Database.week_routine.lines[line].get("npc", "tiro")),
				"title": str(row.name) + "!", "rewards": row.get("rewards", {}) if ato2_done() else {}})
			if row.has("photo"):
				_album_event("week_line_done", {"quest": str(row.id)})
			if row.has("hint"):
				_recipe_book_section("hints")[str(row.hint)] = true


## O Ato 1 (passos 1 a 8, só em casa) já acabou? Até lá a rotina do dia (moedas, Bom dia, Boa noite, reloginho)
## fica quieta: o jogador cuida do Tiro sem moeda e sem relógio. Saves que nunca abriram a caixinha não esperam.
func ato1_done() -> bool:
	return progress.stat("arrival_box") == 0 or progress.claimed_quests.has("lais_bed")


## O Ato 2 (passos 9 a 14: Sítio, vovó, fogão e primeira papinha) já acabou? Até lá não há moeda, banca nem compra de canteiro:
## tudo isso é do capítulo 2. Saves que nunca abriram a caixinha não esperam.
func ato2_done() -> bool:
	return progress.stat("arrival_box") == 0 or progress.claimed_quests.has("first_meal")


## O Boa noite já pode aparecer? Só na metade da noite, a partir de `meals.night_card_at` (20h) até a virada das 6h.
func _night_ready() -> bool:
	if meal_period_now() != str(Database.meals.periods.keys()[1]):
		return false
	var hour := week_hour()
	return hour >= int(Database.meals.get("night_card_at", 20)) or hour < _day_start_hour()


func week_card_candidates() -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	if progress.stat("arrival_box") == 0 or not ato1_done() or not food_lesson_done():
		return cards  # Antes da aula da comida o relógio (Bom dia/Boa noite incluídos) não existe para o jogador.
	var day := _routine_day_number()
	var civil := week.started_day + day - 1
	if week_day_number() != civil or week.settled < civil * 2 - 1:
		return cards  # A volta após faltar precisa fechar as refeições de ontem antes do Bom dia.
	var record := _week_routine_day(day)
	if not farm_week_active() and not record.has("activity"):
		return cards
	var arrival := is_arrival_day(day)
	# No dia da chegada o "Bom dia" não faz sentido (ele acabou de chegar): o primeiro é o do dia 2 (F02 refaz os cartões).
	if not record.get("morning", false) and not arrival:
		cards.append({"kind": "morning", "day": day, "civil": civil})
	if not record.get("night", false) and _night_ready() \
			and (not arrival or week.day_record(day).get("paw", false)):
		cards.append({"kind": "night", "day": day, "civil": civil})
	return cards


func take_week_card(candidate: Dictionary) -> Dictionary:
	if candidate not in week_card_candidates():
		return {}
	var day := int(candidate.day)
	var kind := str(candidate.kind)
	var record := _week_routine_day(day, true)
	record[kind] = true
	var news: Array = Database.week_routine.news
	var chapter := clampi(progress.chapter_index(), 1, news.size())  # as novidades acompanham o capítulo, não o calendário
	var report := candidate.merged({"news": news[chapter - 1], "next": news[mini(chapter + 1, news.size()) - 1]})
	if kind == "morning":
		var yesterday := week.day_record(day - 1)
		report["missed"] = bool(yesterday.get("missed", false))  # ontem sem patinha: o Bom dia comenta com carinho
		report["yesterday"] = yesterday
		var morning: Dictionary = Database.week_story.morning
		var reward_day := int(morning.day)
		var receipt := "week_morning:%d" % reward_day
		report["gift"] = day >= reward_day and economy.granted.has(receipt) and not progress.seen.has(receipt)
		if report.gift:
			progress.seen[receipt] = true
		# Primeiro dia de verdade: o combinado começa hoje (F02B). Antes do almoço, a dica da tampinha.
		report["first_day"] = is_arrival_day(day - 1) and not is_arrival_day(day)
		report["before_lunch"] = report.first_day and meal_period_now() == str(Database.meals.periods.keys()[0]) \
			and week_hour() < int(Database.meals.get("bowl_tip_until", 10)) \
			and week.stored.size() < int(Database.meals.get("stored_slots", 2)) and not meal_items_owned().is_empty()
		report["served"] = served_notes()
		mark_served_notes_seen()
	else:
		report["arrival"] = is_arrival_day(day)
		# Boa noite do dia da chegada: o combinado de amanhã, o horário e o aviso (F8). Só uma vez cada.
		report["first_night"] = is_arrival_day(day) and not is_arrival_day(day + 1)
		report["deal"] = first_deal_when()
		# A tigela é ensinada no Bom dia do dia 2; o lembrete fica para os Boa noite seguintes (o do dia 1 já é cheio).
		report["store_offer"] = not report.first_night and food_lesson_done() and not week.routine.get("store_offered", false) \
			and week.stored.size() < int(Database.meals.get("stored_slots", 2)) and not meal_items_owned().is_empty()
		if report.store_offer:
			week.routine["store_offered"] = true
		report["paw_total"] = well_fed_days()
		var meals := week.day_record(day)
		var rows := week_daily_rows(day)
		report["meals"] = meals
		report["dish"] = str(record.get("dish", ""))
		report["done"] = rows.filter(func(row: Dictionary) -> bool: return row.done).size()
		report["seal"] = economy.granted.has("week_daily_seal:%d" % int(candidate.civil))
	_changed()
	return report


func week_routine_badge(id: String) -> String:
	return str(_week_line_definition(id).get("badge", "")) if prize_done("week_line:" + id) else ""


func week_routine_pairs() -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []
	var found: Dictionary = week.routine.get("sets", {}).get("pairs", {})
	for pair: Dictionary in Database.dishes.duples:
		if found.has("%s:%s" % [pair.a, pair.b]):
			pairs.append(pair)
	return pairs


func week_story_surprise() -> String:
	var day := mini(progress.chapter_index(), Database.week_story.days.size())
	while day > 0:
		var entry: Dictionary = Database.week_story.days[day - 1]
		if progress.seen.has("week_surprise:%d" % day):
			return str(entry.surprise)
		day -= 1
	return ""


func _week_story_milestone(id: String) -> void:
	if progress.stat("arrival_box") == 0:
		return
	for i in Database.week_story.days.size():
		var entry: Dictionary = Database.week_story.days[i]
		if entry.trigger != id:
			continue
		var key := "week_surprise:%d" % (i + 1)
		if not progress.seen.has(key):
			progress.seen[key] = true
			Events.tiro_said.emit(str(entry.get("say", entry.surprise)))


## O desafio do dia da vovó segue o dia do calendário (o 8º dia recomeça a lista).
func _challenge_entry(day: int) -> Dictionary:
	var days: Array = Database.week_story.days
	return days[(maxi(day, 1) - 1) % days.size()]


## Só faltam as patinhas para a próxima fase (todo o resto da lista já está feito): é quando o desafio do dia aparece
## na pílula do próximo passo e a missão secreta da F04b pode surgir.
func only_paws_left() -> bool:
	var info := growth_info()
	if info.next.is_empty():
		return false
	var paws := false
	for row: Dictionary in info.requirements:
		if row.done:
			continue
		if str(row.get("counter", "")) != "well_fed_day":
			return false
		paws = true
	return paws


func week_challenge() -> Dictionary:
	var day := week_day()
	if progress.chapter_index() > week_last_chapter():
		return {}
	var entry := _challenge_entry(day)
	var count := int(week.story_challenge.get("count", 0)) if day == int(week.story_challenge.get("day", 0)) else 0
	return entry.merged({"count": count, "paid": prize_done("week_challenge:%d" % day)})


## O desafio já faz sentido mostrar? (o sistema dele abriu; o dos ovos pede galinha). Pagar não depende disso.
func week_challenge_open() -> bool:
	var challenge := week_challenge()
	if challenge.is_empty() or content_day() < int(challenge.get("chapter", 1)):
		return false
	return str(challenge.counter) != "produce:egg" or animal_count("chicken_coop") > 0


func _count_week_challenge(key: String, amount: int) -> void:
	var day := week_day()
	if progress.stat("arrival_box") == 0:
		return
	var entry := _challenge_entry(day)
	if key != entry.counter:
		return
	if int(week.story_challenge.get("day", 0)) != day:
		week.story_challenge = {"day": day, "count": 0}
	week.story_challenge.count += amount


func _sync_week_story() -> void:
	if progress.stat("arrival_box") == 0:
		return
	# A surpresa de cada passo-gatilho aparece quando o objetivo dele fica pronto (a lista não depende mais do capítulo).
	var current := progress.current_main_quest()
	for entry: Dictionary in Database.week_story.days:
		var trigger := str(entry.trigger)
		if current == trigger and quest_objectives_error(trigger) == "":
			_week_story_milestone(trigger)
	var morning: Dictionary = Database.week_story.morning
	if week_day() >= int(morning.day):
		_grant_automatic("week_morning:%d" % int(morning.day), morning.rewards)
	var challenge := week_challenge()
	if challenge.is_empty() or challenge.paid:
		return
	if challenge.counter == "week_dishes_ready" and growth.phase == "puppy" and meal_period_now() == str(Database.meals.periods.keys()[0]):
		for row: Dictionary in growth_info().requirements:
			if row.id == "dishes" and row.done:
				_count("week_dishes_ready")
				challenge = week_challenge()
				break
	if int(challenge.count) >= int(challenge.target):
		var shared := str(challenge.get("shared_receipt", ""))
		var reward: Dictionary = {} if economy.granted.has(shared) else challenge.rewards
		_queue_prize({"id": "week_challenge:%d" % week_day(), "kind": "challenge", "npc": "bloblo", "rewards": reward})
