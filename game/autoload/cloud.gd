extends Node
## Nuvem (autoload "Cloud"): manda ao servidor o histórico do que a pessoa faz e uma cópia do jogo salvo, e guarda a conta.
##
## O jogo NUNCA espera por aqui. O save do aparelho continua mandando; a nuvem vai atrás, em segundo plano:
##   - cada ação vira uma linha curta na memória (StepRecorder);
##   - a cada 30 s e ao sair do app, o que falta mandar vai para o disco (CloudOutbox);
##   - 8 s depois de abrir, a cada 2 min, em marcos (capítulo, crescer) e ao sair, um pacote compactado é enviado;
##   - sem internet, tudo espera no aparelho e vai depois. Repetir um envio não conta duas vezes.
## Desligado em data/cloud.json (`enabled`), não liga sinal, não lê disco e não faz pedido nenhum.
## Servidor, tabelas e regras: servidor/README.md. Plano: docs/plans/nuvem/README.md.

signal account_changed
## Outro aparelho andou com este jogo: {rev, salvo_em, resumo} da cópia que está na nuvem.
signal save_conflict(info: Dictionary)
signal sent(answer: Dictionary)

const SCHEMA := 1
const RETRY := [15.0, 30.0, 60.0, 120.0, 300.0, 600.0]

var on := false
var recorder: StepRecorder
## Ficha do aparelho: {device, token, kind, account, games: {uid: {rev}}}.
var card: Dictionary = {}
var conflict: Dictionary = {}

var _config: Dictionary = {}
var _url := ""
var _outbox: CloudOutbox
var _session: Dictionary = {}
var _started_unix := 0.0
var _active := 0.0
var _last_touch := 0
var _away_at := 0
var _next_send := 0.0
var _next_keep := 0.0
var _save_due := 0.0
var _save_dirty := false
var _kept_n := -1
var _fails := 0
var _busy := false
var _screen := ""
var _screen_since := 0
var _fps_min := 999
var _fps_sum := 0
var _fps_n := 0
var _fps_low := 0
var _main: Node
var _worlds: Node
var _main_base: Dictionary = {}
var _task := -1
var _packed := PackedByteArray()
var _stopped_games: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(false)
	var file: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/cloud.json"))
	_config = file if file is Dictionary else {}
	# O app de iPhone tem a própria chave: ligar nele não liga o site.
	var channel := "ios" if OS.has_feature("ios") else BuildInfo.channel()
	# Testes, capturas e simulações rodam pelo editor: nunca falam com o servidor sozinhos.
	if bool(_config.get("enabled", {}).get(channel, false)) and not OS.has_feature("editor"):
		start(str(_config.get("url", {}).get(channel, "")))


## Liga a nuvem. `changes` troca números da configuração (testes).
func start(url: String, changes: Dictionary = {}) -> void:
	if on or url == "":
		return
	on = true
	_url = url
	_config.merge(changes, true)
	_outbox = CloudOutbox.new(BuildInfo.data_dir(), int(_config.max_sessions))
	card = _outbox.read_card()
	if str(card.get("device", "")) == "":
		card = {"device": new_id(), "token": "", "kind": "", "account": "", "games": {}}
		_outbox.write_card(card)
	recorder = StepRecorder.new(GameState, _config)
	GameState.count_tap = recorder.tap
	GameState.play_tap = _on_play
	Events.state_changed.connect(_on_state_changed)
	Events.game_loaded.connect(_on_game_loaded)
	Events.save_deleting.connect(_on_save_deleting)
	Events.grew.connect(func(phase: String) -> void: milestone("fase:" + phase, true))
	var timer := Timer.new()
	timer.name = "Beat"
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_beat)
	add_child(timer)
	set_process_input(true)
	_open_session()


## Desliga sem apagar o que falta mandar.
func stop() -> void:
	if not on:
		return
	recorder.close()
	_close_session()
	on = false
	GameState.count_tap = Callable()
	GameState.play_tap = Callable()
	Events.state_changed.disconnect(_on_state_changed)
	Events.game_loaded.disconnect(_on_game_loaded)
	Events.save_deleting.disconnect(_on_save_deleting)
	for link: Dictionary in Events.get_signal_connection_list("grew"):
		if (link.callable as Callable).get_object() == self:
			Events.disconnect("grew", link.callable)
	get_node("Beat").queue_free()
	set_process_input(false)


static func new_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


# --- A sessão -----------------------------------------------------------------------------------------------------------

func _open_session() -> void:
	_started_unix = Time.get_unix_time_from_system()
	_active = 0.0
	_last_touch = Time.get_ticks_msec()
	_screen = ""
	_screen_since = _last_touch
	_fps_min = 999
	_fps_sum = 0
	_fps_n = 0
	_fps_low = 0
	_save_dirty = true
	_save_due = 0.0
	_kept_n = -1
	conflict = {}
	recorder.begin(_last_touch)
	_session = {
		"jogo": {"uid": GameState.game_id, "lugar": SaveManager.active_slot, "canal": BuildInfo.channel(),
			"criado_em": int(GameState.progress.started_at * 1000.0)},
		"sessao": {"uid": new_id(), "comecou_em": int(_started_unix * 1000.0), "ativo_s": 0, "fim": false,
			"versao": str(Database.version.get("version", "")), "plataforma": OS.get_name().to_lower(),
			"inicio": recorder.opening, "dados": {}},
	}
	recorder.note("abriu", "")
	_next_send = _now() + float(_config.first_send)
	_next_keep = _now() + float(_config.keep_every)


func _close_session() -> void:
	_leave_screen("")
	if recorder.n <= 1:
		_outbox.forget(str(_session.sessao.uid))  # abriu e trocou no mesmo instante: não foi sessão
		return
	_session.sessao.fim = true
	_keep()


## Trocou de save, começou de novo ou trouxe o jogo da nuvem: outra sessão. O estado já é o novo, então a antiga fecha
## com o que tinha, sem comparar um jogo com o outro.
func _on_game_loaded() -> void:
	recorder.drop_play()
	_close_session()
	_open_session()


## Excluiu um save: o jogo sai da lista da conta, mas a última cópia e o histórico ficam guardados na nuvem.
func _on_save_deleting(slot: int, text: String) -> void:
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary or not data.get("state") is Dictionary:
		return
	var state: Dictionary = data.state
	if str(state.get("game_id", "")).length() != 32:
		state["game_id"] = new_id()  # save de antes da nuvem, nunca aberto depois dela
		text = JSON.stringify(data)
	var uid := str(state.game_id)
	var progress := ProgressionState.new()
	progress.from_dict(state.get("progression", {}))
	_outbox.keep_gone({"uid": uid, "lugar": slot, "criado_em": int(progress.started_at * 1000.0), "sessao": new_id(),
		"em": int(Time.get_unix_time_from_system() * 1000.0), "save": text, "rev": int(card.games.get(uid, {}).get("rev", 0)),
		"versao_save": int(data.get("save_version", 0)), "salvo_em": int(float(data.get("saved_at", 0.0)) * 1000.0),
		"resumo": {"capitulo": progress.chapter_index(), "fase": str(state.get("growth", {}).get("phase", "")), "moedas": int(state.get("coins", 0)),
			"missao": progress.current_main_quest()}})
	card.games.erase(uid)
	_outbox.write_card(card)
	_send_soon()


## Excluído neste aparelho: some da lista na hora, mesmo antes de o servidor saber.
func is_gone(uid: String) -> bool:
	return on and _outbox.has_gone(uid)


## As despedidas: depois de todo o histórico do jogo, a última cópia; só então ele sai da lista.
func _send_gone() -> bool:
	for game: Dictionary in _outbox.gone():
		var uid := str(game.uid)
		if uid == str(_session.jogo.uid) or _outbox.waiting("").any(func(s: Dictionary) -> bool: return str(s.jogo.uid) == uid):
			continue
		if not bool(game.get("guardado", false)):
			var letter := {"jogo": {"uid": uid, "lugar": game.lugar, "canal": BuildInfo.channel(), "criado_em": game.criado_em},
				"sessao": {"uid": game.sessao, "comecou_em": game.em, "ativo_s": 0, "fim": true, "plataforma": OS.get_name().to_lower(),
					"versao": str(Database.version.get("version", "")), "dados": {}},
				"passos": [[1, 0, "excluiu", "", "", int(game.resumo.moedas), 0, 0, 0]], "resumo": game.resumo,
				"save": {"rev_base": int(game.rev), "versao_save": game.versao_save, "salvo_em": game.salvo_em}}
			var answer := await _post_letter(letter, str(game.save))
			if int(answer.get("status", 0)) in [400, 403, 410, 413]:
				_outbox.forget_gone(uid)
				continue
			if int(answer.get("status", 0)) != 200:
				return false
			card.games.erase(uid)
			_outbox.write_card(card)
			game["guardado"] = true
			game.erase("save")
			_outbox.keep_gone(game)
		var left := await call_server(HTTPClient.METHOD_DELETE, "/v1/jogos/" + uid)
		if not int(left.status) in [200, 404]:
			return false
		_outbox.forget_gone(uid)
	return true


func _on_state_changed() -> void:
	if GameState.game_id != str(_session.jogo.uid):
		_on_game_loaded()
		return
	var perf := PerfRecorder.begin()
	recorder.close()
	_save_dirty = true
	PerfRecorder.end("cloud.step", perf)


## Primeira vez de algo importante (o servidor guarda só a primeira).
func milestone(id: String, send_soon: bool = false) -> void:
	recorder.note("marco", id, {"a": int(_active), "t": int(GameState.played_s)})
	if send_soon:
		_send_soon()


func _send_soon() -> void:
	_save_due = 0.0
	_next_send = minf(_next_send, _now() + 5.0)


func _on_play(phase: String, what: String, data: Dictionary) -> void:
	if phase == "mission" or phase == "chapter":
		data["a"] = int(_active)
	recorder.play(phase, what, data)
	if phase == "chapter":
		_send_soon()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		_last_touch = Time.get_ticks_msec()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _beat() -> void:
	if _away_at > 0:
		return
	var perf := PerfRecorder.begin()
	if Time.get_ticks_msec() - _last_touch < int(float(_config.idle_after) * 1000.0):
		_active += 1.0
		GameState.played_s += 1.0
		var fps := int(Engine.get_frames_per_second())
		if fps > 0:
			_fps_min = mini(_fps_min, fps)
			_fps_sum += fps
			_fps_n += 1
			_fps_low += int(fps < 40)
	_watch_screen()
	var t := _now()
	if t >= _next_keep:
		_next_keep = t + float(_config.keep_every)
		if recorder.n != _kept_n:
			_keep()
	if not _busy and (t >= _next_send or (recorder.steps.size() >= int(_config.send_steps) and _fails == 0)) and not _in_minigame():
		send()
	PerfRecorder.end("cloud.beat", perf)


## Nunca compactar nem enviar no meio de um minijogo de tela cheia.
func _in_minigame() -> bool:
	return is_instance_valid(_main) and _main.has_method("minigame_running") and bool(_main.call("minigame_running"))


func _watch_screen() -> void:
	var name := _screen_name()
	if name != _screen:
		_leave_screen(name)


func _leave_screen(next: String) -> void:
	var t := Time.get_ticks_msec()
	if _screen != "":
		recorder.note("tela", _screen, {"s": snappedf((t - _screen_since) / 1000.0, 0.1), "para": next})
	_screen = next
	_screen_since = t
	recorder.where = next


## A tela de agora: a aba, o mundo e o painel que estiver por cima. Painel novo aparece sozinho, pelo nome do nó ou do script.
func _screen_name() -> String:
	if not is_instance_valid(_main):
		_main = get_tree().root.get_node_or_null("Main")
		if _main == null:
			return ""
		_main_base = {}
		for child: Node in _main.get_children():
			_main_base[child.get_instance_id()] = true
		_worlds = _main.find_child("WorldsScreen", true, false)
	var name := str(_main.get("_current_screen"))
	if name == "map" and is_instance_valid(_worlds):
		name = str(_worlds.get("current_world"))
	for i in range(_main.get_child_count() - 1, -1, -1):
		var child := _main.get_child(i)
		if _main_base.has(child.get_instance_id()) or not (child is Control) or not (child as Control).visible:
			continue
		var label := str(child.name)
		if label.begins_with("@"):
			var script: Script = child.get_script()
			if script == null:
				continue
			label = script.resource_path.get_file().get_basename()
		return name + "/" + label
	var sheet := _main.get_node_or_null("Sheet")
	if sheet != null and bool(sheet.call("is_open")):
		name += "/Sheet"
	return name


func _notification(what: int) -> void:
	if not on:
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if _away_at > 0:
				return
			_away_at = Time.get_ticks_msec()
			recorder.close()
			recorder.note("saiu", "")
			_keep()
			if not _busy:
				_save_due = 0.0
				send()  # se o aparelho cortar no meio, está no disco e vai na próxima vez
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			if _away_at == 0:
				return
			# O relógio de dentro pode parar com o app dormindo: vale o maior dos dois.
			var gone := Time.get_unix_time_from_system() - _started_unix - (_away_at - recorder._started) / 1000.0
			recorder.shift_play(Time.get_ticks_msec() - _away_at)
			_away_at = 0
			_last_touch = Time.get_ticks_msec()
			if gone > float(_config.session_gap):
				recorder.close()
				_close_session()
				_open_session()
			else:
				recorder.note("voltou", "", {"s": int(gone)})
				_screen_since = Time.get_ticks_msec()


func _keep() -> void:
	_kept_n = recorder.n
	_outbox.keep(_letter())


## O pacote em forma de texto: a sessão, os passos que faltam e o resumo de onde a pessoa está.
func _letter() -> Dictionary:
	_session.sessao.ativo_s = int(_active)
	_session.sessao.dados = {"fps": [_fps_min if _fps_n > 0 else 0, int(float(_fps_sum) / maxi(1, _fps_n)), _fps_low],
		"aparelho": OS.get_model_name()}
	var letter := _session.duplicate()
	letter["sessao"] = (_session.sessao as Dictionary).duplicate()
	letter["passos"] = recorder.steps
	if GameState.game_id == str(_session.jogo.uid):
		_session["resumo"] = {"capitulo": GameState.progress.chapter_index(), "fase": GameState.growth.phase, "moedas": GameState.coins,
		"missao": GameState.progress.current_main_quest(), "patinhas": GameState.well_fed_days()}
	letter["resumo"] = _session.get("resumo", {})
	return letter


# --- O envio ------------------------------------------------------------------------------------------------------------

## Manda o que falta. Um pedido por vez; as sessões antigas vão antes da atual.
func send() -> void:
	if not on or _busy:
		return
	_busy = true
	var fine := await _send_all()
	_busy = false
	_fails = 0 if fine else _fails + 1
	_next_send = maxf(_next_send, _now() + (float(_config.send_every) if fine else float(RETRY[mini(_fails - 1, RETRY.size() - 1)])))


func _send_all() -> bool:
	if str(card.get("token", "")) == "" and not await _be_guest():
		return false
	for old: Dictionary in _outbox.waiting(str(_session.sessao.uid)):
		var answer := await _post_letter(old, "")
		if _accepted(answer):
			_outbox.forget(str(old.sessao.uid))
		elif int(answer.get("status", 0)) != 200 or answer.has("pausa_s"):
			return false
	if not await _send_gone():
		return false
	if _stopped_games.has(_session.jogo.uid):
		return true
	recorder.close()
	var uid := str(_session.sessao.uid)
	var with_save := _save_dirty and _now() >= _save_due and conflict.is_empty()
	var letter := _letter()
	if letter.passos.is_empty() and not with_save:
		return true
	letter.passos = (letter.passos as Array).duplicate()
	if with_save:
		SaveManager.flush()
		_save_dirty = false
	var answer := await _post_letter(letter, SaveManager.last_text if with_save else "")
	if with_save and int(answer.get("status", 0)) != 200:
		_save_dirty = true
	if uid == str(_session.sessao.uid):
		if answer.has("ate_n"):
			recorder.drop(int(answer.ate_n))
			_session.sessao.erase("inicio")
		if with_save and int(answer.get("status", 0)) == 200:
			_save_due = _now() + float(_config.save_every)
		if recorder.steps.size() > int(_config.max_steps):
			recorder.steps = recorder.steps.slice(-int(_config.max_steps))
		_keep()
	if answer.has("pausa_s"):
		_next_send = _now() + float(answer.pausa_s)
	return _accepted(answer) or answer.has("pausa_s")


func _accepted(answer: Dictionary) -> bool:
	# Pacote que o servidor nunca vai aceitar não pode travar a fila para sempre.
	return (int(answer.get("status", 0)) == 200 and not answer.has("pausa_s")) or int(answer.get("status", 0)) in [400, 403, 410, 413]


func _post_letter(letter: Dictionary, save_text: String) -> Dictionary:
	letter["esq"] = SCHEMA
	letter["agora"] = int(Time.get_unix_time_from_system() * 1000.0)
	var game := str(letter.jogo.uid)
	var games: Dictionary = card.games
	if save_text != "" and not letter.has("save"):
		letter["save"] = {"rev_base": int(games.get(game, {}).get("rev", 0)), "versao_save": SaveManager.SAVE_VERSION,
			"salvo_em": int(SaveManager.last_text_at * 1000.0)}
	var body: PackedByteArray
	if OS.has_feature("threads"):
		_task = WorkerThreadPool.add_task(func() -> void: _packed = pack(letter, save_text))
		while not WorkerThreadPool.is_task_completed(_task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		body = _packed
		_packed = PackedByteArray()
	else:
		await get_tree().process_frame  # Web: num quadro só dele
		var perf := PerfRecorder.begin()
		body = pack(letter, save_text)
		PerfRecorder.end("cloud.pack", perf)
	var answer := await call_server(HTTPClient.METHOD_POST, "/v1/sincronizar", body)
	match int(answer.status):
		401:
			_lost_access()
		410:
			_stopped_games[game] = true
	if answer.has("conflito") and game == str(_session.jogo.uid):
		var asked := not conflict.is_empty()  # pergunta uma vez; quem fechou sem escolher acha a pergunta nas configurações
		conflict = answer.conflito
		if not asked:
			save_conflict.emit(conflict)
	elif int(answer.status) == 200 and save_text != "":
		games[game] = {"rev": int(answer.get("rev", 0))}
		_outbox.write_card(card)
	sent.emit(answer)
	return answer


## [tamanho da carta][carta em gzip][jogo salvo em gzip]. Só mexe no que recebeu: pode rodar em outra linha do processador.
static func pack(letter: Dictionary, save_text: String) -> PackedByteArray:
	if save_text != "":
		letter.save["marca"] = save_text.sha256_text()
	var head := JSON.stringify(letter).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	var body := PackedByteArray()
	body.resize(4)
	body.encode_u32(0, head.size())
	body.append_array(head)
	if save_text != "":
		body.append_array(save_text.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))
	return body


## Um pedido ao servidor. Devolve sempre um dicionário com `status` (0 = sem internet); com erro, `fala` é a frase para mostrar.
func call_server(method: HTTPClient.Method, path: String, body: Variant = null) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 20.0
	http.use_threads = OS.has_feature("threads")
	http.accept_gzip = not OS.has_feature("web")  # no navegador quem descompacta é ele
	add_child(http)
	var headers := PackedStringArray(["Content-Type: " + ("application/octet-stream" if body is PackedByteArray else "application/json")])
	if str(card.get("token", "")) != "":
		headers.append("Authorization: Bearer " + str(card.token))
	var bytes := PackedByteArray()
	if body is PackedByteArray:
		bytes = body
	elif body is Dictionary:
		bytes = JSON.stringify(body).to_utf8_buffer()
	if http.request_raw(_url + path, headers, method, bytes) != OK:
		http.queue_free()
		return {"status": 0, "erro": "sem_internet", "fala": "Sem internet agora."}
	var result: Array = await http.request_completed
	http.queue_free()
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"status": 0, "erro": "sem_internet", "fala": "Sem internet agora."}
	var answer := {}
	if "octet-stream" in str(result[2]):
		answer["bytes"] = result[3]
		for line: String in result[2]:
			if line.to_lower().begins_with("x-rev:"):
				answer["rev"] = int(line.get_slice(":", 1))
	else:
		var data: Variant = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
		if data is Dictionary:
			answer = data
	answer["status"] = int(result[1])
	return answer


# --- A conta ------------------------------------------------------------------------------------------------------------

func _device() -> Dictionary:
	return {"uid": card.device, "plataforma": OS.get_name().to_lower(), "modelo": OS.get_model_name(), "sistema": OS.get_version(),
		"idioma": OS.get_locale()}


func _be_guest() -> bool:
	if str(card.get("kind", "")) == "jogador":
		return false  # tinha conta e a entrada venceu: espera a pessoa entrar, sem criar outra
	var answer := await call_server(HTTPClient.METHOD_POST, "/v1/visitante", {"aparelho": _device()})
	return _take_access(answer, "visitante")


func _take_access(answer: Dictionary, kind: String) -> bool:
	if int(answer.status) != 200 or str(answer.get("acesso", "")) == "":
		return false
	card.token = str(answer.acesso)
	card.kind = kind
	card.account = str(answer.get("conta", card.account))
	_outbox.write_card(card)
	account_changed.emit()
	return true


func _lost_access() -> void:
	card.token = ""
	_outbox.write_card(card)
	account_changed.emit()


func has_account() -> bool:
	return str(card.get("kind", "")) == "jogador" and str(card.get("token", "")) != ""


## Devolvem "" se deu certo, ou a frase pronta para mostrar.
func create_account(email: String, password: String, player_name: String = "") -> String:
	if str(card.token) == "" and not await _be_guest():
		return "Este jogo já tem conta. Toque em Entrar." if str(card.get("kind", "")) == "jogador" else "Sem internet agora."
	var answer := await call_server(HTTPClient.METHOD_POST, "/v1/conta/criar", {"email": email, "senha": password, "nome": player_name})
	if int(answer.status) != 200:
		return _speech(answer)
	card.kind = "jogador"
	_outbox.write_card(card)
	account_changed.emit()
	return ""


func sign_in(email: String, password: String) -> String:
	var answer := await call_server(HTTPClient.METHOD_POST, "/v1/conta/entrar", {"email": email, "senha": password, "aparelho": _device()})
	return "" if _take_access(answer, "jogador") else _speech(answer)


func ask_password_code(email: String) -> String:
	var answer := await call_server(HTTPClient.METHOD_POST, "/v1/senha/pedir", {"email": email})
	return "" if int(answer.status) == 200 else _speech(answer)


func change_password(email: String, code: String, password: String) -> String:
	var answer := await call_server(HTTPClient.METHOD_POST, "/v1/senha/trocar", {"email": email, "codigo": code, "senha": password, "aparelho": _device()})
	return "" if _take_access(answer, "jogador") else _speech(answer)


## Sai da conta neste aparelho. O jogo continua aqui; a nuvem só volta a andar com a próxima entrada.
func sign_out() -> void:
	await call_server(HTTPClient.METHOD_POST, "/v1/conta/sair", {})
	_lost_access()


func delete_account(password: String = "") -> String:
	var answer := await call_server(HTTPClient.METHOD_DELETE, "/v1/conta", {"senha": password})
	if int(answer.status) != 200:
		return _speech(answer)
	card.merge({"token": "", "kind": "", "account": "", "games": {}}, true)
	_outbox.write_card(card)
	_outbox.wipe()
	SaveManager.renew_game_ids()
	recorder.drop_play()
	_open_session()
	account_changed.emit()
	return ""


## Quem é a conta e os jogos dela: {status, conta: {uid, tipo, nome, email, criada_em}, jogos: [...]}.
func account() -> Dictionary:
	return await call_server(HTTPClient.METHOD_GET, "/v1/conta")


## Os jogos da conta, do mais recente ao mais antigo: [{uid, criado_em, visto_em, rev, resumo}].
func games() -> Array:
	var answer := await account()
	return answer.get("jogos", []) if int(answer.status) == 200 else []


## Traz um jogo da nuvem para este aparelho e passa a jogar nele. O jogo que estava aberto fica guardado em outro espaço.
func bring_game(uid: String) -> String:
	var answer := await call_server(HTTPClient.METHOD_GET, "/v1/jogos/%s/copia" % uid)
	if int(answer.status) != 200 or not answer.has("bytes"):
		return _speech(answer)
	var bytes: PackedByteArray = (answer.bytes as PackedByteArray).decompress_dynamic(20_000_000, FileAccess.COMPRESSION_GZIP)
	var problem := SaveManager.adopt(bytes.get_string_from_utf8(), uid)
	if problem != "":
		return problem
	card.games[uid] = {"rev": int(answer.get("rev", 0))}
	conflict = {}
	_outbox.write_card(card)
	return ""


## Conflito: fica o jogo deste aparelho (a cópia da nuvem é substituída no próximo envio).
func keep_this_game() -> void:
	card.games[GameState.game_id] = {"rev": int(conflict.get("rev", 0))}
	_outbox.write_card(card)
	conflict = {}
	_save_dirty = true
	_save_due = 0.0
	_next_send = _now()


static func _speech(answer: Dictionary) -> String:
	var text := str(answer.get("fala", ""))
	return text if text != "" else "Algo deu errado. Tente de novo."
