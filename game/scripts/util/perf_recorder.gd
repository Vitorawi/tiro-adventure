extends Node
## Gravador de desempenho (autoload `PerfRecorder`), só na versão dev.
##
## O jogador toca em "Gravar" (DEV → Desempenho), joga normalmente, toca em "Parar" e manda o arquivo JSON.
## `tools/perf_report.py` transforma o JSON em relatório. Parado, o custo é um `if` por chamada de
## `begin()`/`end()` e nenhum `_process`. Gravando: contadores simples por quadro e um resumo por segundo.
## O arquivo vai para `user://perf/` (nunca para o save do jogo). Na Web há extras (rAF do navegador,
## dados do aparelho, compartilhar), todos atrás de `OS.has_feature("web")`.
##
## Medir um trecho:  var t := PerfRecorder.begin()  ...  PerfRecorder.end("nome", t)
## Marcar um fato:   PerfRecorder.mark("nome", {"chave": valor})
##
## Esquema do JSON (schema 1): header, buckets (1 por segundo), slow (quadros > 50 ms), events, web, summary.

const SCHEMA := 1
const SLOW_MS := 50.0
const MAX_SLOW := 3000
const MAX_EVENTS := 6000
const MAX_FRAME_SECTIONS := 64
const KEEP_FILES := 5
const DRAG_PX := 10.0
const IGNORED_SIGNALS: Array[String] = ["state_changed"]
const POLL_SIGNALS_MAX_ARGS := 4

## Duração máxima de uma gravação (segundos). Os testes encurtam.
var max_seconds := 600.0
## Última gravação salva (caminho `user://...`).
var last_path := ""
## Duração, em ms, do último save visto durante a gravação (painel DEV).
var last_save_ms := 0.0

var _on := false
var _t0_us := 0
var _last_us := 0
var _bucket := 0
var _web_start_js := 0.0

# --- acumuladores do segundo atual ---
var _b_frames := 0
var _b_sum_us := 0
var _b_max_us := 0
var _b_o33 := 0
var _b_o50 := 0
var _b_o100 := 0
var _b_o250 := 0
var _b_proc_sum := 0.0
var _b_proc_max := 0.0
var _b_state_changed := 0
var _b_saves := 0
var _b_save_bytes := 0
var _b_save_ms := 0.0
var _b_motion := 0
var _sec_stats: Dictionary = {}  # nome -> [contagem, total_us, max_us]

# --- trechos do quadro atual ---
var _fs_names := PackedStringArray()
var _fs_us := PackedInt64Array()
var _fs_n := 0

# --- resultado ---
var _buckets: Array = []
var _slow: Array = []
var _events: Array = []
var _events_dropped := 0
var _slow_dropped := 0
var _header: Dictionary = {}
var _web_info: Dictionary = {}

# --- entrada ---
var _touches: Dictionary = {}
var _press_pos: Dictionary = {}
var _dragging: Dictionary = {}
var _pinching := false
var _saw_touch := false
var _signal_calls: Dictionary = {}

# --- contexto (nós achados uma vez) ---
var _main: Node
var _worlds: Node
var _tray_scripts: Array = []

# --- indicador na tela ---
var _layer: CanvasLayer
var _pill: Button
var _flash_until := 0.0
var _web_callbacks: Array = []


func _ready() -> void:
	set_process(false)
	set_process_input(false)
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000  # roda primeiro: fecha o quadro anterior com os trechos que ele acumulou
	_fs_names.resize(MAX_FRAME_SECTIONS)
	_fs_us.resize(MAX_FRAME_SECTIONS)
	if OS.has_feature("web") and BuildInfo.is_dev():
		_install_web_hooks()


# --- API --------------------------------------------------------------------------------

func is_recording() -> bool:
	return _on


func elapsed() -> float:
	return float(Time.get_ticks_usec() - _t0_us) / 1000000.0 if _on else 0.0


## Começa a medir um trecho. Devolve 0 quando não grava (e `end` ignora).
func begin() -> int:
	return Time.get_ticks_usec() if _on else 0


func end(section: String, start_us: int) -> void:
	if start_us == 0:
		return
	var us := Time.get_ticks_usec() - start_us
	var stat: Array = _sec_stats.get(section, [])
	if stat.is_empty():
		stat = [0, 0, 0]
		_sec_stats[section] = stat
	stat[0] += 1
	stat[1] += us
	if us > stat[2]:
		stat[2] = us
	if _fs_n < MAX_FRAME_SECTIONS:
		_fs_names[_fs_n] = section
		_fs_us[_fs_n] = us
		_fs_n += 1


## Fato pontual (aparece na linha do tempo de eventos).
func mark(event_name: String, data: Variant = null) -> void:
	if _on:
		_add_event("mark", event_name, data)


## "Travou aqui": o jogador marca o instante (toque no indicador).
func user_mark() -> void:
	if not _on:
		return
	_add_event("user_mark", "travou", _gather_context())
	_flash_until = elapsed() + 1.2
	_update_pill()


## O SaveManager avisa cada save (duração e tamanho).
func note_save(ms: float, bytes: int) -> void:
	if not _on:
		return
	_b_saves += 1
	_b_save_bytes += bytes
	_b_save_ms += ms
	last_save_ms = ms


## Valores ao vivo para o painel DEV (valem mesmo sem gravar).
func live() -> Dictionary:
	return {
		"fps": Engine.get_frames_per_second(),
		"frame_ms": float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0,
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"texture_mb": float(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)) / 1048576.0,
		"save_ms": last_save_ms,
	}


func start_recording() -> String:
	if _on:
		return ""
	if not BuildInfo.is_dev():
		return "Só na versão de testes."
	_reset_data()
	_t0_us = Time.get_ticks_usec()
	_last_us = 0
	_bucket = 0
	_header = _build_header()
	_on = true
	set_process(true)
	set_process_input(true)
	_connect_signals()
	if OS.has_feature("web"):
		_web_start()
	_add_event("app", "start", null)
	_build_pill()
	return ""


## Para, grava `user://perf/perf_<data>.json` e devolve o caminho (vazio se não gravava ou falhou).
func stop_recording(reason: String = "") -> String:
	if not _on:
		return ""
	_flush_bucket(Time.get_ticks_usec())
	_on = false
	set_process(false)
	set_process_input(false)
	_disconnect_signals()
	_add_event_force("app", "stop", reason)
	var data := {
		"schema": SCHEMA,
		"header": _header,
		"buckets": _buckets,
		"slow": _slow,
		"events": _events,
		"web": _web_stop() if OS.has_feature("web") else {},
	}
	data["header"]["duration"] = snappedf(float(Time.get_ticks_usec() - _t0_us) / 1000000.0, 0.001)
	data["header"]["stopped_by"] = reason if reason != "" else "user"
	data["header"]["dropped"] = {"events": _events_dropped, "slow": _slow_dropped}
	data["summary"] = _summary()
	_free_pill()
	var path := _write(data)
	last_path = path
	_reset_data()
	return path


## Gravações salvas (mais novas primeiro): [{path, name, size}].
func list_files() -> Array:
	var out: Array = []
	var dir := DirAccess.open(_dir())
	if dir == null:
		return out
	for file_name in dir.get_files():
		if file_name.begins_with("perf_") and file_name.ends_with(".json"):
			var path := _dir() + file_name
			var f := FileAccess.open(path, FileAccess.READ)
			var size := f.get_length() if f != null else 0
			out.append({"path": path, "name": file_name, "size": size})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.name) > str(b.name))
	return out


func delete_file(path: String) -> void:
	if path.begins_with(_dir()) and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## Compartilha o arquivo (Web: folha de compartilhar do aparelho; senão baixa). Devolve a mensagem para o aviso.
## Chame direto do toque do botão: o iPhone exige gesto do jogador.
func share_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "Arquivo não encontrado."
	if not OS.has_feature("web"):
		return "Arquivo em " + ProjectSettings.globalize_path(path)
	var text := FileAccess.get_file_as_string(path)
	var code := """(function (name, text) {
  var done = function (m) { window.__tiroShareStatus = m; };
  var download = function () {
    var blob = new Blob([text], {type: 'application/json'});
    var url = URL.createObjectURL(blob);
    var a = document.createElement('a');
    a.href = url; a.download = name; document.body.appendChild(a); a.click();
    setTimeout(function () { a.remove(); URL.revokeObjectURL(url); }, 4000);
    done('download');
  };
  try {
    var file = new File([text], name, {type: 'application/json'});
    if (navigator.canShare && navigator.canShare({files: [file]})) {
      navigator.share({files: [file], title: name})
        .then(function () { done('shared'); })
        .catch(function (e) { if (e && e.name === 'AbortError') { done('cancelled'); } else { download(); } });
      return 'share';
    }
  } catch (e) {}
  download();
  return 'download';
})(%s, %s)""" % [JSON.stringify(path.get_file()), JSON.stringify(text)]
	var mode: Variant = JavaScriptBridge.eval(code, true)
	return "Abrindo o compartilhar..." if str(mode) == "share" else "Baixando o arquivo..."


# --- Quadro a quadro ---------------------------------------------------------------------

func _process(_delta: float) -> void:
	if not _on:
		return
	var now := Time.get_ticks_usec()
	if _last_us > 0:
		_frame_done(now - _last_us, now)
	_last_us = now
	_fs_n = 0
	_check_limits(now)


## Fecha o quadro anterior: `dt` é o intervalo dele e `_fs_*` os trechos que rodaram nele.
func _frame_done(dt: int, now: int) -> void:
	_b_frames += 1
	_b_sum_us += dt
	if dt > _b_max_us:
		_b_max_us = dt
	var ms := float(dt) / 1000.0
	if ms > 33.3:
		_b_o33 += 1
		if ms > 50.0:
			_b_o50 += 1
			if ms > 100.0:
				_b_o100 += 1
				if ms > 250.0:
					_b_o250 += 1
	var proc := float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
	_b_proc_sum += proc
	if proc > _b_proc_max:
		_b_proc_max = proc
	if ms > SLOW_MS:
		_record_slow(ms, proc, now)
	if int((now - _t0_us) / 1000000) > _bucket:
		_flush_bucket(now)


func _record_slow(ms: float, proc: float, now: int) -> void:
	if _slow.size() >= MAX_SLOW:
		_slow_dropped += 1
		return
	var secs: Array = []
	for i in _fs_n:
		secs.append([_fs_names[i], snappedf(float(_fs_us[i]) / 1000.0, 0.01)])
	var entry := _gather_context()
	entry["t"] = snappedf(float(now - _t0_us) / 1000000.0, 0.001)
	entry["ms"] = snappedf(ms, 0.1)
	entry["proc"] = snappedf(proc, 0.1)
	entry["secs"] = secs
	_slow.append(entry)


func _flush_bucket(now: int) -> void:
	var sections: Dictionary = {}
	for key: String in _sec_stats:
		var s: Array = _sec_stats[key]
		sections[key] = [s[0], snappedf(float(s[1]) / 1000.0, 0.01), snappedf(float(s[2]) / 1000.0, 0.01)]
	var bucket := _gather_context()
	bucket["t"] = _bucket
	bucket["frames"] = _b_frames
	bucket["avg"] = snappedf(float(_b_sum_us) / 1000.0 / maxf(1.0, float(_b_frames)), 0.01)
	bucket["max"] = snappedf(float(_b_max_us) / 1000.0, 0.1)
	bucket["o33"] = _b_o33
	bucket["o50"] = _b_o50
	bucket["o100"] = _b_o100
	bucket["o250"] = _b_o250
	bucket["proc_avg"] = snappedf(_b_proc_sum / maxf(1.0, float(_b_frames)), 0.01)
	bucket["proc_max"] = snappedf(_b_proc_max, 0.1)
	bucket["fps"] = Engine.get_frames_per_second()
	bucket["objects"] = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	bucket["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	bucket["orphans"] = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	bucket["draw_calls"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	bucket["render_objects"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	bucket["primitives"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	bucket["video_mem"] = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	bucket["texture_mem"] = int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	bucket["buffer_mem"] = int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED))
	bucket["mem_static"] = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	bucket["state_changed"] = _b_state_changed
	bucket["saves"] = _b_saves
	bucket["save_bytes"] = _b_save_bytes
	bucket["save_ms"] = snappedf(_b_save_ms, 0.01)
	bucket["motion"] = _b_motion
	bucket["sections"] = sections
	if _buckets.size() < int(max_seconds) + 5:
		_buckets.append(bucket)
	_bucket = int((now - _t0_us) / 1000000)
	_b_frames = 0
	_b_sum_us = 0
	_b_max_us = 0
	_b_o33 = 0
	_b_o50 = 0
	_b_o100 = 0
	_b_o250 = 0
	_b_proc_sum = 0.0
	_b_proc_max = 0.0
	_b_state_changed = 0
	_b_saves = 0
	_b_save_bytes = 0
	_b_save_ms = 0.0
	_b_motion = 0
	_sec_stats = {}
	_update_pill()


## Limite de tempo (10 min). Público para o teste chamar com um relógio próprio.
func _check_limits(now_us: int) -> void:
	if float(now_us - _t0_us) / 1000000.0 >= max_seconds:
		stop_recording("limite_de_tempo")
		Events.toast_requested.emit("Gravação encerrada (limite de tempo). Arquivo salvo.")


# --- Eventos -----------------------------------------------------------------------------

func _add_event(kind: String, event_name: String, data: Variant) -> void:
	if _events.size() >= MAX_EVENTS:
		_events_dropped += 1
		return
	_add_event_force(kind, event_name, data)


func _add_event_force(kind: String, event_name: String, data: Variant) -> void:
	var entry := {"t": snappedf(float(Time.get_ticks_usec() - _t0_us) / 1000000.0, 0.001), "k": kind, "n": event_name}
	if data != null:
		entry["d"] = data
	_events.append(entry)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_saw_touch = true
		_touch(int(event.index), event.position, event.pressed)
	elif event is InputEventScreenDrag:
		_saw_touch = true
		_b_motion += 1
		_drag(int(event.index), event.position)
	elif event is InputEventMouseButton and not _saw_touch:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_touch(0, event.position, event.pressed)
	elif event is InputEventMouseMotion and not _saw_touch:
		_b_motion += 1
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_drag(0, event.position)


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var where := [int(pos.x), int(pos.y)]
	if pressed:
		_touches[index] = pos
		_press_pos[index] = pos
		_dragging[index] = false
		_add_event("press", "", where)
		if _touches.size() >= 2 and not _pinching:
			_pinching = true
			_add_event("pinch_start", "", null)
	else:
		_touches.erase(index)
		_add_event("release", "", where)
		if _dragging.get(index, false):
			_add_event("drag_end", "", where)
		_press_pos.erase(index)
		_dragging.erase(index)
		if _pinching and _touches.size() < 2:
			_pinching = false
			_add_event("pinch_end", "", null)


func _drag(index: int, pos: Vector2) -> void:
	if _dragging.get(index, true) == false and _press_pos.has(index):
		var origin: Vector2 = _press_pos[index]
		if (pos - origin).length() > DRAG_PX:
			_dragging[index] = true
			_add_event("drag_start", "", [int(pos.x), int(pos.y)])
	if _touches.has(index):
		_touches[index] = pos


func _notification(what: int) -> void:
	if not _on:
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_add_event("app", "focus_out", null)
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_add_event("app", "focus_in", null)
		NOTIFICATION_APPLICATION_PAUSED:
			_add_event("app", "paused", null)
		NOTIFICATION_APPLICATION_RESUMED:
			_add_event("app", "resumed", null)


func _connect_signals() -> void:
	Events.state_changed.connect(_on_state_changed)
	for info in Events.get_signal_list():
		var sig_name := str(info.name)
		if sig_name in IGNORED_SIGNALS:
			continue
		var count: int = mini((info.args as Array).size(), POLL_SIGNALS_MAX_ARGS)
		var callable := _signal_callable(sig_name, count)
		_signal_calls[sig_name] = callable
		Events.connect(sig_name, callable)


func _disconnect_signals() -> void:
	if Events.state_changed.is_connected(_on_state_changed):
		Events.state_changed.disconnect(_on_state_changed)
	for sig_name: String in _signal_calls:
		var callable: Callable = _signal_calls[sig_name]
		if Events.is_connected(sig_name, callable):
			Events.disconnect(sig_name, callable)
	_signal_calls.clear()


## Um Callable por sinal, com tantos parâmetros quanto ele tem (o Godot exige a aridade exata).
func _signal_callable(sig_name: String, count: int) -> Callable:
	match count:
		0:
			return func() -> void: _on_signal(sig_name, null)
		1:
			return func(a: Variant) -> void: _on_signal(sig_name, a)
		2:
			return func(a: Variant, _b: Variant) -> void: _on_signal(sig_name, a)
		3:
			return func(a: Variant, _b: Variant, _c: Variant) -> void: _on_signal(sig_name, a)
		_:
			return func(a: Variant, _b: Variant, _c: Variant, _d: Variant) -> void: _on_signal(sig_name, a)


func _on_state_changed() -> void:
	_b_state_changed += 1


func _on_signal(sig_name: String, first: Variant) -> void:
	var data: Variant = null
	if first is String or first is StringName or first is int or first is float or first is bool:
		data = str(first).left(40)
	_add_event("signal", sig_name, data)


# --- Contexto e cabeçalho ------------------------------------------------------------------

func _find_nodes() -> void:
	if not is_instance_valid(_main):
		_main = get_tree().current_scene
		_worlds = null
	if is_instance_valid(_main) and not is_instance_valid(_worlds):
		_worlds = _main.find_child("WorldsScreen", true, false)
	if _tray_scripts.is_empty():
		for path: String in ["res://scripts/ui/action_tray.gd", "res://scripts/ui/farm_dock.gd", "res://scripts/ui/cook_panel.gd"]:
			_tray_scripts.append([load(path), "current" if path.ends_with("action_tray.gd") else "_current"])


## Onde o jogador está agora (aba, mundo, folha, bandeja, cartão). Só nomes e números simples.
func _gather_context() -> Dictionary:
	_find_nodes()
	var ctx := {"tab": "", "world": "", "sheet": false, "tray": "", "modal": false}
	if not is_instance_valid(_main):
		return ctx
	ctx["tab"] = str(_main.get("_current_screen"))
	if is_instance_valid(_worlds):
		ctx["world"] = str(_worlds.get("current_world"))
	var sheet := _main.get_node_or_null("Sheet")
	ctx["sheet"] = sheet != null and bool(sheet.call("is_open"))
	for pair: Array in _tray_scripts:
		var value: Variant = (pair[0] as Script).get(pair[1])
		if value is Object and is_instance_valid(value):
			ctx["tray"] = str((pair[0] as Script).resource_path.get_file().get_basename())
			break
	if _main.has_method("_card_open"):
		ctx["modal"] = bool(_main.call("_card_open"))
	return ctx


func _build_header() -> Dictionary:
	var version: Dictionary = Database.version
	var window := get_window()
	var upgrades := 0
	for key: String in GameState.progress.owned:
		if GameState.progress.owned[key]:
			upgrades += 1
	var save_bytes := 0
	var save_path := BuildInfo.save_path()
	if FileAccess.file_exists(save_path):
		var f := FileAccess.open(save_path, FileAccess.READ)
		if f != null:
			save_bytes = f.get_length()
	var header := {
		"version": str(version.get("version", "")),
		"channel": BuildInfo.channel(),
		"date": str(version.get("date", "")),
		"os": OS.get_name(),
		"model": OS.get_model_name(),
		"godot": Engine.get_version_info().get("string", ""),
		"adapter": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"renderer": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")),
		"window": [window.size.x, window.size.y],
		"viewport": [int(get_viewport().get_visible_rect().size.x), int(get_viewport().get_visible_rect().size.y)],
		"content_scale": window.content_scale_factor,
		"cpu_count": OS.get_processor_count(),
		"started_at": Time.get_datetime_string_from_system(false, true),
		"started_unix": Time.get_unix_time_from_system(),
		"slot": int(get_node("/root/SaveManager").get("active_slot")) if has_node("/root/SaveManager") else 0,
		"state": {
			"upgrades": upgrades,
			"plots": GameState.unlocked_plots,
			"animals": GameState.animals.size(),
			"save_bytes": save_bytes,
		},
		"max_seconds": max_seconds,
	}
	return header


func _summary() -> Dictionary:
	var frames := 0
	var over50 := 0
	var worst := 0.0
	for b: Dictionary in _buckets:
		frames += int(b.frames)
		over50 += int(b.o50)
		worst = maxf(worst, float(b.max))
	return {"frames": frames, "slow_frames": over50, "worst_ms": worst, "seconds": _buckets.size(), "events": _events.size()}


# --- Arquivo ------------------------------------------------------------------------------

func _dir() -> String:
	return BuildInfo.data_dir() + "perf/"


func _write(data: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(_dir())
	var stamp := Time.get_datetime_string_from_system(false, false).replace("-", "").replace(":", "").replace("T", "_")
	var path := _dir() + "perf_%s.json" % stamp
	var n := 1
	while FileAccess.file_exists(path):
		n += 1
		path = _dir() + "perf_%s_%02d.json" % [stamp, n]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("PerfRecorder: não deu para gravar %s (%s)" % [path, FileAccess.get_open_error()])
		return ""
	file.store_string(JSON.stringify(data))
	file.close()
	var files := list_files()
	for i in range(KEEP_FILES, files.size()):
		delete_file(str(files[i].path))
	return path


func _reset_data() -> void:
	_buckets = []
	_slow = []
	_events = []
	_events_dropped = 0
	_slow_dropped = 0
	_header = {}
	_web_info = {}
	_sec_stats = {}
	_touches.clear()
	_press_pos.clear()
	_dragging.clear()
	_pinching = false
	_saw_touch = false
	_fs_n = 0
	_b_frames = 0
	_b_sum_us = 0
	_b_max_us = 0
	_b_o33 = 0
	_b_o50 = 0
	_b_o100 = 0
	_b_o250 = 0
	_b_proc_sum = 0.0
	_b_proc_max = 0.0
	_b_state_changed = 0
	_b_saves = 0
	_b_save_bytes = 0
	_b_save_ms = 0.0
	_b_motion = 0


# --- Indicador "● REC" -----------------------------------------------------------------------

func _build_pill() -> void:
	_free_pill()
	_layer = CanvasLayer.new()
	_layer.layer = 120
	_layer.name = "PerfRecLayer"
	var root := Control.new()
	root.name = "PerfRecRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(root)
	_pill = Button.new()
	_pill.name = "PerfRecPill"
	_pill.focus_mode = Control.FOCUS_NONE
	_pill.custom_minimum_size = Vector2(132, 44)
	_pill.size = Vector2(132, 44)
	_pill.anchor_left = 0.5
	_pill.anchor_right = 0.5
	_pill.offset_left = -66.0
	_pill.offset_right = 66.0
	_pill.offset_top = 0.0
	_pill.offset_bottom = 44.0
	_pill.add_theme_font_size_override("font_size", 14)
	_pill.add_theme_color_override("font_color", Color.WHITE)
	_pill.add_theme_color_override("font_hover_color", Color.WHITE)
	_pill.add_theme_color_override("font_pressed_color", Color.WHITE)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.78, 0.12, 0.12, 0.88)
	style.set_corner_radius_all(22)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	for style_name: String in ["normal", "hover", "pressed", "focus"]:
		_pill.add_theme_stylebox_override(style_name, style)
	_pill.pressed.connect(user_mark)
	root.add_child(_pill)
	add_child(_layer)
	_update_pill()


func _free_pill() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	_pill = null


func _update_pill() -> void:
	if not is_instance_valid(_pill):
		return
	var secs := int(elapsed())
	if elapsed() < _flash_until:
		_pill.text = "Marcado!"
	else:
		_pill.text = "● REC %02d:%02d" % [secs / 60, secs % 60]


# --- Web -----------------------------------------------------------------------------------

func _web_start() -> void:
	var code := """(function () {
  var P = window.__tiroPerf = {on: true, t0: performance.now(), last: performance.now(), buckets: {}, long: [], events: [], hidden: false};
  P.vis = function () { P.hidden = document.hidden; P.events.push([Math.round(performance.now() - P.t0), document.hidden ? 'hidden' : 'visible']); };
  document.addEventListener('visibilitychange', P.vis);
  var tick = function (t) {
    if (!P.on) { return; }
    var d = t - P.last; P.last = t;
    if (P.hidden || document.hidden) { requestAnimationFrame(tick); return; }
    var s = Math.floor((t - P.t0) / 1000);
    if (s < 0) { s = 0; }
    var b = P.buckets[s] || (P.buckets[s] = {n: 0, sum: 0, max: 0, o33: 0, o50: 0, o100: 0, o250: 0});
    b.n++; b.sum += d; if (d > b.max) { b.max = d; }
    if (d > 33.3) { b.o33++; }
    if (d > 50) { b.o50++; if (P.long.length < 3000) { P.long.push([Math.round(t - P.t0), Math.round(d)]); } }
    if (d > 100) { b.o100++; }
    if (d > 250) { b.o250++; }
    requestAnimationFrame(tick);
  };
  requestAnimationFrame(tick);
  return performance.now();
})()"""
	var before := Time.get_ticks_usec()
	var js_now: Variant = JavaScriptBridge.eval(code, true)
	var after := Time.get_ticks_usec()
	# As duas linhas do tempo: a do Godot começa em `_t0_us`; a do navegador, em `js_start` (mesmo instante, ±1 quadro).
	_web_start_js = float(js_now) if js_now != null else 0.0
	_web_info = {
		"godot_start_us": _t0_us,
		"eval_us": after - before,
		"js_start_ms": _web_start_js,
	}
	_web_info["device"] = _web_device()


func _web_device() -> Dictionary:
	var code := """(function () {
  var n = navigator, m = (performance && performance.memory) ? performance.memory : null;
  var standalone = !!n.standalone || (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches);
  return JSON.stringify({
    user_agent: n.userAgent, dpr: window.devicePixelRatio, screen: [screen.width, screen.height],
    inner: [window.innerWidth, window.innerHeight], standalone: standalone, cores: n.hardwareConcurrency || 0,
    device_memory: n.deviceMemory || 0,
    js_heap: m ? [m.usedJSHeapSize, m.totalJSHeapSize, m.jsHeapSizeLimit] : []
  });
})()"""
	var text: Variant = JavaScriptBridge.eval(code, true)
	var parsed: Variant = JSON.parse_string(str(text)) if text != null else null
	return parsed if parsed is Dictionary else {}


## Lê de volta o que o rAF do navegador viu e para o laço.
func _web_stop() -> Dictionary:
	var code := """(function () {
  var P = window.__tiroPerf;
  if (!P) { return ''; }
  P.on = false;
  document.removeEventListener('visibilitychange', P.vis);
  var m = (performance && performance.memory) ? [performance.memory.usedJSHeapSize, performance.memory.totalJSHeapSize] : [];
  return JSON.stringify({buckets: P.buckets, long: P.long, events: P.events, duration: performance.now() - P.t0, js_heap_end: m});
})()"""
	var text: Variant = JavaScriptBridge.eval(code, true)
	var parsed: Variant = JSON.parse_string(str(text)) if text != null and str(text) != "" else null
	var out := _web_info.duplicate()
	if parsed is Dictionary:
		out["raf"] = parsed
	return out


## Atalhos no console do navegador (testes e depuração): window.tiroPerf.start()/stop()/list()/read(i).
func _install_web_hooks() -> void:
	var window := JavaScriptBridge.get_interface("window")
	if window == null:
		return
	var api: JavaScriptObject = JavaScriptBridge.create_object("Object")
	var start_cb := JavaScriptBridge.create_callback(func(_args: Array) -> void: start_recording())
	var stop_cb := JavaScriptBridge.create_callback(func(_args: Array) -> void: stop_recording())
	var read_cb := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		window.__tiroPerfText = FileAccess.get_file_as_string(last_path) if last_path != "" else "")
	var share_cb := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		window.__tiroPerfShare = share_file(last_path))
	_web_callbacks = [start_cb, stop_cb, read_cb, share_cb]
	api.start = start_cb
	api.stop = stop_cb
	api.read = read_cb
	api.share = share_cb
	window.tiroPerf = api
