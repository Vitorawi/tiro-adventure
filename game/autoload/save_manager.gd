extends Node
## Persistência local (autoload "SaveManager").
##
## Único ponto do jogo que lê/escreve o save. No navegador, "user://" é
## guardado no IndexedDB do aparelho; no editor/desktop vira um arquivo em
## %APPDATA%/Godot/app_userdata/<projeto>/.
##
## Formato: JSON { "save_version": int, "saved_at": float, "state": {...} }.
## Ao mudar o formato do estado: incremente SAVE_VERSION e recomece os saves anteriores.
## Regra atual do Vitor (23/10/2026): saves sempre zerados, sem migração nova ou teste de save antigo.
## O código legado de EconomyMigration fica preservado por ora (docs/plans/cuidado/DECISOES.md).
##
## Vários saves (slots 1..MAX_SLOTS): o slot 1 é o arquivo de sempre (user://save.json na versão
## publicada, user://save_dev.json na dev, ver BuildInfo.save_path()); os outros ganham o número
## no nome (save_2.json, save_dev_3.json...). Na Web as duas versões ficam no mesmo IndexedDB do
## site, por isso a dev usa nomes próprios e não apaga o progresso real.
## O slot em que o jogo ENTRA fica em user://settings.json (settings_dev.json na dev).

const SAVE_VERSION := 47
const MAX_SLOTS := 5

## Slot em uso agora e slot em que o jogo entra ao abrir.
var active_slot: int = 1
var default_slot: int = 1
## Quando o save carregado foi gravado pela última vez (Unix; 0 = não havia save). Usado no "bem-vindo de volta".
var last_saved_at: float = 0.0

## O texto do último save gravado e quando: a nuvem manda este, sem montar outro.
var last_text := ""
var last_text_at := 0.0

var reset_notice_pending := false

var _save_pending := false
var _save_path := BuildInfo.save_path()
var _first_load := true
var _away_since: float = 0.0
## Atividade do aplicativo, compartilhada entre slots. Um slot parado não é jogador ausente.
var _last_session_active: float = 0.0
## Preferências do aparelho (valem para todos os saves; ficam em settings.json, não no save).
var vibrate_enabled := true
var reduced_motion := false
var large_text := false
## Teste visual reversível: só a respiração do bebê na aba Tiro.
var puppy_illustrated := true
var _opening_said := {} # último recado de cada nome em write_opening


func _ready() -> void:
	_request_persistent_storage()
	_load_settings()
	active_slot = default_slot
	_save_path = slot_path(active_slot)
	load_game()
	_sync_loading_preview()
	# Qualquer mudança de estado agenda um save (agrupado no fim do frame).
	Events.state_changed.connect(_schedule_save)
	Events.week_tutorial_changed.connect(_schedule_save)
	# Heartbeat limita a ausência após encerramento inesperado; não cria visitas online.
	var heartbeat := Timer.new()
	heartbeat.wait_time = 60.0
	heartbeat.autostart = true
	heartbeat.timeout.connect(func() -> void:
		if _away_since == 0.0:
			save_game())
	add_child(heartbeat)


func _notification(what: int) -> void:
	# Autosave quando o app perde foco/vai para segundo plano/fecha.
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, \
		NOTIFICATION_APPLICATION_PAUSED, \
		NOTIFICATION_WM_CLOSE_REQUEST:
			if _away_since == 0.0:
				_away_since = GameState.now()
			# Foco, pausa e fechar chegam juntos: a ausência abre uma vez só (o teto de horas não reinicia).
			GameState.begin_absence(_away_since)
			save_game()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			if _away_since > 0.0:
				GameState.update_friend_visits(_away_since)
				_away_since = 0.0
				GameState.end_absence()
				save_game()


func _schedule_save() -> void:
	if _save_pending:
		return
	_save_pending = true
	flush.call_deferred()


## Grava agora o que estava marcado para o fim do quadro (nada a fazer se já foi).
func flush() -> void:
	if _save_pending:
		save_game()


func save_game() -> bool:
	_save_pending = false
	var perf_all := PerfRecorder.begin()
	GameState.friend_state.last_active_at = GameState.now() if _away_since == 0.0 else _away_since
	var perf := PerfRecorder.begin()
	var data := {
		"save_version": SAVE_VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"state": GameState.to_dict(),
	}
	PerfRecorder.end("save.to_dict", perf)
	perf = PerfRecorder.begin()
	var text := JSON.stringify(data)
	PerfRecorder.end("save.stringify", perf)
	perf = PerfRecorder.begin()
	var file := FileAccess.open(_save_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: falha ao abrir save para escrita (%s)" % FileAccess.get_open_error())
		return false
	file.store_string(text)
	file.close()
	PerfRecorder.end("save.write", perf)
	PerfRecorder.end("save", perf_all)
	if perf_all != 0:
		PerfRecorder.note_save(float(Time.get_ticks_usec() - perf_all) / 1000.0, text.length())
	last_text = text
	last_text_at = float(data.saved_at)
	_last_session_active = GameState.friend_state.last_active_at
	_save_settings()
	Events.game_saved.emit()
	return true


func load_game() -> void:
	reset_notice_pending = false
	var allow_visits := _first_load
	_first_load = false
	if not FileAccess.file_exists(_save_path):
		GameState.reset()
		Events.game_loaded.emit()
		return

	var text := FileAccess.get_file_as_string(_save_path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SaveManager: save corrompido, iniciando do zero.")
		GameState.reset()
		Events.game_loaded.emit()
		return

	reset_notice_pending = int(parsed.get("save_version", 1)) < SAVE_VERSION
	var data := _migrate(parsed)
	last_saved_at = float(data.get("saved_at", 0.0))
	GameState.from_dict(data.get("state", {}))
	# O tempo com o app fechado (ou este slot parado) é ausência protegida, projetada uma única vez.
	GameState.end_absence()
	if allow_visits:
		GameState.update_friend_visits(maxf(_last_session_active, GameState.friend_state.last_active_at))
	# Consome a ausência antes de apresentar o cartão; reabrir não repete o sorteio.
	save_game()
	Events.game_loaded.emit()


## Apaga o save do slot em uso e recomeça nele (ferramenta DEV).
func delete_save() -> void:
	_farewell(active_slot)
	if FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(_save_path)
	GameState.reset()


# --- Vários saves --------------------------------------------------------------------

func slot_path(slot: int) -> String:
	var base := BuildInfo.save_path()
	return base if slot == 1 else base.replace(".json", "_%d.json" % slot)


## Saves existentes (mais o slot em uso, mesmo que ainda sem arquivo), com um resumo de cada:
## { slot, level, coins, chapter, chapters, finished, saved_at, active, default }.
func list_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for slot in range(1, MAX_SLOTS + 1):
		if slot == active_slot or FileAccess.file_exists(slot_path(slot)):
			result.append(_slot_summary(slot))
	return result


func can_add_slot() -> bool:
	return _free_slot() != 0


## Troca de save: grava o atual e carrega o escolhido. Quem chama recarrega a tela.
func switch_slot(slot: int) -> void:
	if slot == active_slot or slot < 1 or slot > MAX_SLOTS:
		return
	save_game()
	active_slot = slot
	_save_path = slot_path(slot)
	load_game()


## Começa um save novo (primeiro número livre) e passa a jogar nele. Devolve o slot, 0 se cheio.
func new_slot() -> int:
	var slot := _free_slot()
	if slot == 0:
		return 0
	save_game()
	active_slot = slot
	_save_path = slot_path(slot)
	GameState.reset()
	save_game()
	Events.game_loaded.emit()
	return slot


## Exclui um save. Se era o que estava em uso, passa para outro existente (ou recomeça do zero
## no mesmo número, quando era o único). O "padrão" nunca fica apontando para um save apagado.
func delete_slot(slot: int) -> void:
	_farewell(slot)
	if FileAccess.file_exists(slot_path(slot)):
		DirAccess.remove_absolute(slot_path(slot))
	var remaining: Array[int] = []
	for other in range(1, MAX_SLOTS + 1):
		if other != slot and FileAccess.file_exists(slot_path(other)):
			remaining.append(other)
	if slot == active_slot:
		if remaining.is_empty():
			GameState.reset()
			save_game()
			Events.game_loaded.emit()
		else:
			active_slot = remaining[0]
			_save_path = slot_path(active_slot)
			load_game()
	if slot == default_slot:
		default_slot = active_slot
	_save_settings()


func _farewell(slot: int) -> void:
	if not FileAccess.file_exists(slot_path(slot)):
		return
	if slot == active_slot and not save_game():
		return
	Events.save_deleting.emit(slot, last_text if slot == active_slot else FileAccess.get_file_as_string(slot_path(slot)))


## Dá número novo a todos os jogos do aparelho: a conta foi apagada, e o que ficou aqui não pode trazer o histórico de volta.
func renew_game_ids() -> void:
	for slot in range(1, MAX_SLOTS + 1):
		if slot == active_slot or not FileAccess.file_exists(slot_path(slot)):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot)))
		if data is Dictionary and data.get("state") is Dictionary:
			data.state["game_id"] = GameState._new_game_id()
			var file := FileAccess.open(slot_path(slot), FileAccess.WRITE)
			if file != null:
				file.store_string(JSON.stringify(data))
				file.close()
	GameState.game_id = GameState._new_game_id()
	save_game()


## Recebe um jogo da nuvem e passa a jogar nele: no espaço onde ele já mora ou num livre. Nunca cobre outro jogo.
## Devolve "" ou o motivo. Quem chama recarrega a tela, como em switch_slot.
func adopt(text: String, game_id: String) -> String:
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary or not data.get("state") is Dictionary or str(data.state.get("game_id", "")) != game_id:
		return "Este jogo salvo não abriu"
	if int(data.get("save_version", 0)) > SAVE_VERSION:
		return "Atualize o jogo para abrir este progresso"
	if int(data.get("save_version", 0)) < SAVE_VERSION:
		return "Este jogo salvo é de uma versão antiga"
	var slot := active_slot if GameState.game_id == game_id else 0
	for other in range(1, MAX_SLOTS + 1):
		if slot == 0 and other != active_slot and FileAccess.file_exists(slot_path(other)):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(slot_path(other)))
			if parsed is Dictionary and str(parsed.get("state", {}).get("game_id", "")) == game_id:
				slot = other
	if slot == 0:
		slot = _free_slot()
	if slot == 0:
		return "Os espaços de jogo estão cheios"
	if slot != active_slot:
		save_game()
	var file := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if file == null:
		return "Sem espaço no aparelho"
	file.store_string(text)
	file.close()
	active_slot = slot
	_save_path = slot_path(slot)
	load_game()
	return ""


func set_default_slot(slot: int) -> void:
	default_slot = slot
	_save_settings()


## "Vibrar" e "Menos animação" das configurações: valem na hora e ficam no settings.json.
func set_vibrate(enabled: bool) -> void:
	vibrate_enabled = enabled
	_apply_preferences()
	_save_settings()


func set_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	_apply_preferences()
	_save_settings()


func set_large_text(enabled: bool) -> void:
	large_text = enabled
	_apply_preferences()
	_save_settings()


func set_puppy_illustrated(enabled: bool) -> void:
	puppy_illustrated = enabled
	_save_settings()


func large_text_enabled() -> bool:
	return large_text


func _apply_preferences() -> void:
	Haptics.enabled = vibrate_enabled
	Motion.reduced = reduced_motion
	LargeText.apply(large_text)


func _free_slot() -> int:
	for slot in range(1, MAX_SLOTS + 1):
		if slot != active_slot and not FileAccess.file_exists(slot_path(slot)):
			return slot
	return 0


func _slot_summary(slot: int) -> Dictionary:
	var summary := {
		"slot": slot, "level": 1, "coins": 0, "chapter": 1, "saved_at": 0.0,
		"chapters": Database.progression.chapters.size(),
		"active": slot == active_slot, "default": slot == default_slot,
	}
	var file: Dictionary = {}
	if FileAccess.file_exists(slot_path(slot)):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot)))
		if typeof(parsed) == TYPE_DICTIONARY:
			file = parsed
	summary["saved_at"] = float(file.get("saved_at", 0.0))
	if slot == active_slot:
		summary["level"] = GameState.level
		summary["coins"] = GameState.coins
		summary["chapter"] = GameState.progress.chapter_index()
	elif not file.is_empty():
		var state: Dictionary = _migrate(file).get("state", {})
		summary["level"] = int(state.get("level", 1))
		summary["coins"] = int(state.get("coins", 0))
		var progress := ProgressionState.new()
		progress.from_dict(state.get("progression", {}))
		summary["chapter"] = progress.chapter_index()
	summary["finished"] = int(summary["chapter"]) > int(summary["chapters"])
	return summary


func _settings_path() -> String:
	return BuildInfo.settings_path()


func _load_settings() -> void:
	default_slot = 1
	_apply_preferences()
	if not FileAccess.file_exists(_settings_path()):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_settings_path()))
	if typeof(parsed) == TYPE_DICTIONARY:
		default_slot = clampi(int(parsed.get("default_slot", 1)), 1, MAX_SLOTS)
		_last_session_active = float(parsed.get("last_session_active", 0.0))
		vibrate_enabled = bool(parsed.get("vibrate", true))
		reduced_motion = bool(parsed.get("reduced_motion", false))
		large_text = bool(parsed.get("large_text", false))
		puppy_illustrated = bool(parsed.get("puppy_illustrated", true))
		_apply_preferences()


func _save_settings() -> void:
	var file := FileAccess.open(_settings_path(), FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: falha ao gravar as configurações (%s)" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify({"default_slot": default_slot, "last_session_active": _last_session_active, "vibrate": vibrate_enabled, "reduced_motion": reduced_motion, "large_text": large_text, "puppy_illustrated": puppy_illustrated}))
	file.close()
	_sync_loading_preview()


## Dica visual para o HTML, sempre do slot padrão. O progresso continua só no save.
## "arrived" = ainda recém-chegado, mas já saiu da caixinha: a abertura não mostra mais a caixa fechada.
func loading_preview_phase() -> String:
	var phase := "newborn"
	var out_of_box := false
	if default_slot == active_slot:
		phase = GameState.growth.phase
		out_of_box = GameState.progress.seen.has("intro")
	elif FileAccess.file_exists(slot_path(default_slot)):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(slot_path(default_slot)))
		if data is Dictionary and int(data.get("save_version", 0)) == SAVE_VERSION:
			phase = str(data.get("state", {}).get("growth", {}).get("phase", "newborn"))
			out_of_box = data.get("state", {}).get("progression", {}).get("seen", {}).has("intro")
	if phase in ["puppy", "teething", "explorer", "young", "adult"]:
		return phase
	return "arrived" if out_of_box else "newborn"


func _sync_loading_preview() -> void:
	if OS.get_name() == "iOS":
		write_opening("fase", loading_preview_phase() + (" calmo" if reduced_motion else ""))
		return
	if not OS.has_feature("web"): return
	JavaScriptBridge.eval("if (window.TiroLoading) window.TiroLoading.remember(%s);" % JSON.stringify(loading_preview_phase()), true)


## Recado para a tela de carregamento do app de iPhone (tools/ios/Abertura.swift), que lê esta pasta.
func write_opening(name: String, text: String) -> void:
	const BOX := "user://abertura/"
	if text == _opening_said.get(name, ""): return
	DirAccess.make_dir_recursive_absolute(BOX)
	var file := FileAccess.open(BOX + name, FileAccess.WRITE)
	if file == null: return
	file.store_string(text)
	file.close()
	_opening_said[name] = text


## Só na versão dev: carrega uma CÓPIA do save da versão publicada (mesmo aparelho/navegador)
## para testar em cima do progresso real. O save real não é alterado.
func load_production_copy() -> String:
	const PROD_PATH := "user://save.json"
	if not BuildInfo.is_dev() or _save_path == PROD_PATH:
		return "Disponível só na versão dev"
	if not FileAccess.file_exists(PROD_PATH):
		return "Nenhum save da versão publicada neste aparelho"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROD_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return "Save da versão publicada ilegível"
	reset_notice_pending = int(parsed.get("save_version", 1)) < SAVE_VERSION
	GameState.from_dict(_migrate(parsed).get("state", {}))
	return ""


## Formatos anteriores recomeçam; preferências são preservadas.
func _migrate(data: Dictionary) -> Dictionary:
	var version := int(data.get("save_version", 1))
	if version < SAVE_VERSION:
		# v14: momentos; saves sempre zerados a pedido do Vitor (23/10/2026).
		# o progresso anterior é descartado e o jogo recomeça do zero.
		return {"save_version": SAVE_VERSION, "state": {}}
	# Revisão de ECONOMIA (conteúdo), separada do formato: migração pura, sem pagar nada e sem reset.
	# Slots, "copiar da versão publicada" e o carregamento normal passam por aqui; os campos novos
	# têm padrão em from_dict. Idempotente.
	if data.get("state") is Dictionary and EconomyMigration.needs(data.state):
		data = data.duplicate()
		data["state"] = EconomyMigration.migrate(data.state)
	return data


## Pede ao navegador para não apagar o armazenamento do site sob pressão
## de espaço. Sem efeito fora da Web.
func _request_persistent_storage() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval(
		"if (navigator.storage && navigator.storage.persist) { navigator.storage.persist(); }",
		true
	)


## A interface consome uma vez; o save já foi regravado na versão atual.
func take_reset_notice() -> String:
	if not reset_notice_pending:
		return ""
	reset_notice_pending = false
	return "O Tiro chegou de novo, filhotinho!"
