extends SceneTree
## Gravador de desempenho: inerte parado, grava quadros lentos, trechos, eventos e entrada, respeita limites e salva JSON.
## --headless --path game -s res://tests/perf_recorder_test.gd

var failures := 0
var rec: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Perf: " + message)


func _frames(count: int, delay_ms: int = 16) -> void:
	for i in count:
		OS.delay_msec(delay_ms)
		rec.call("_process", 0.016)


func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _run() -> void:
	# Pasta de dados própria: nada de tocar no save nem nas gravações reais.
	OS.set_environment("TIRO_TEST_TAG", "perf_recorder_test")
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	rec = root.get_node("PerfRecorder")
	var events: Node = root.get_node("Events")
	_clean()
	_inert()
	await _recording(events)
	_limits()
	await _auto_stop()
	_keep_five()
	_clean()
	print("PERF RECORDER TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _clean() -> void:
	for file: Dictionary in rec.call("list_files"):
		rec.call("delete_file", file.path)


func _inert() -> void:
	check(not rec.call("is_recording"), "começa parado")
	check(int(rec.call("begin")) == 0, "begin parado devolve 0")
	rec.call("end", "x", 0)
	rec.call("mark", "x")
	rec.call("user_mark")
	rec.call("note_save", 5.0, 10)
	check((rec.get("_events") as Array).is_empty() and (rec.get("_sec_stats") as Dictionary).is_empty(), "parado não guarda nada")
	check(not rec.is_processing(), "parado não roda _process")
	check(String(rec.call("stop_recording")) == "", "parar sem gravar não faz nada")
	var ctx: Dictionary = rec.call("_gather_context")
	check(ctx.has("tab") and ctx.has("world") and ctx.has("sheet"), "contexto sempre devolve as chaves")
	var live: Dictionary = rec.call("live")
	check(live.has("fps") and live.has("nodes"), "leitura ao vivo")


func _recording(events: Node) -> void:
	check(String(rec.call("start_recording")) == "", "começa a gravar em dev")
	check(rec.call("is_recording") and rec.is_processing(), "gravando liga o _process")
	var t: int = rec.call("begin")
	check(t != 0, "begin gravando devolve tempo")
	rec.call("end", "rapido", t)
	# Quadros normais, um quadro lento com um trecho dentro, mais quadros (passa de 1 s: fecha um segundo).
	_frames(5)
	var slow: int = rec.call("begin")
	OS.delay_msec(70)
	rec.call("end", "trecho_lento", slow)
	_frames(1)  # fecha o quadro lento
	_frames(70)
	# Entrada
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.pressed = true
	press.position = Vector2(100, 200)
	rec.call("_input", press)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(160, 260)
	rec.call("_input", drag)
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = Vector2(160, 260)
	rec.call("_input", release)
	events.emit_signal("dog_action", &"feed")
	events.emit_signal("state_changed")
	events.emit_signal("state_changed")
	rec.call("note_save", 4.0, 1000)
	rec.call("mark", "meu_marco", {"a": 1})
	rec.call("user_mark")
	_frames(3)
	var path: String = rec.call("stop_recording")
	check(path != "" and path.begins_with("user://test_perf_recorder_test/perf/") and FileAccess.file_exists(path), "arquivo salvo na pasta de teste: " + path)
	check(not rec.call("is_recording") and not rec.is_processing(), "parar desliga")
	var data := _read(path)
	check(int(data.get("schema", 0)) == 1, "schema 1")
	var header: Dictionary = data.get("header", {})
	check(header.has("os") and header.has("godot") and header.has("window") and header.has("state"), "cabeçalho completo")
	check(float(header.get("duration", 0.0)) > 1.0, "duração registrada")
	var buckets: Array = data.get("buckets", [])
	check(buckets.size() >= 2, "ao menos dois segundos (%d)" % buckets.size())
	var o50 := 0
	var frames := 0
	var saves := 0
	var changed := 0
	var section_total := 0.0
	for b: Dictionary in buckets:
		o50 += int(b.o50)
		frames += int(b.frames)
		saves += int(b.saves)
		changed += int(b.state_changed)
		for key: String in ["avg", "max", "o33", "o100", "o250", "nodes", "orphans", "draw_calls", "texture_mem", "video_mem", "proc_max"]:
			check(b.has(key), "balde tem " + key)
		var sections: Dictionary = b.get("sections", {})
		if sections.has("trecho_lento"):
			section_total += float(sections.trecho_lento[1])
	check(frames > 60, "quadros contados (%d)" % frames)
	check(o50 >= 1, "quadro > 50 ms contado")
	check(saves == 1 and changed == 2, "saves=%d state_changed=%d" % [saves, changed])
	check(section_total >= 60.0, "trecho somado no segundo (%.1f)" % section_total)
	var slow_frames: Array = data.get("slow", [])
	check(slow_frames.size() >= 1, "quadro lento registrado")
	var found := false
	for entry: Dictionary in slow_frames:
		for sec: Array in entry.secs:
			if sec[0] == "trecho_lento" and float(sec[1]) >= 60.0:
				found = true
		check(entry.has("tab") and entry.has("world") and float(entry.ms) > 50.0, "quadro lento com contexto")
	check(found, "o trecho aparece no quadro lento")
	var kinds := {}
	for e: Dictionary in data.get("events", []):
		kinds[e.k] = true
		if e.k == "signal":
			check(e.n != "state_changed", "state_changed não vira evento")
	for kind: String in ["press", "release", "drag_start", "drag_end", "signal", "mark", "user_mark", "app"]:
		check(kinds.has(kind), "evento " + kind)
	check(data.has("web") and data.has("summary"), "web e resumo presentes")
	# Depois de parar, nada é mais gravado e os sinais foram desligados.
	var count := (rec.get("_events") as Array).size()
	events.emit_signal("dog_action", &"feed")
	rec.call("mark", "x")
	check((rec.get("_events") as Array).size() == count, "parado de novo, inerte")
	await process_frame


func _limits() -> void:
	rec.call("start_recording")
	for i in 6100:
		rec.call("mark", "m%d" % i)
	var path: String = rec.call("stop_recording")
	var data := _read(path)
	var count := (data.get("events", []) as Array).size()
	check(count <= 6001, "eventos limitados (%d)" % count)
	check(int(data.header.dropped.events) >= 90, "descartados contados")
	rec.call("delete_file", path)
	rec.call("start_recording")
	for i in 20:
		rec.call("_frame_done", 60000, Time.get_ticks_usec())
	check((rec.get("_slow") as Array).size() == 20, "quadros lentos guardados")
	rec.call("stop_recording")


func _auto_stop() -> void:
	rec.set("max_seconds", 0.3)
	rec.call("start_recording")
	var guard := 0
	while rec.call("is_recording") and guard < 100:
		_frames(1, 20)
		guard += 1
	rec.set("max_seconds", 600.0)
	check(not rec.call("is_recording"), "parou sozinho pelo limite")
	var path := String(rec.get("last_path"))
	check(path != "" and FileAccess.file_exists(path), "arquivo do limite salvo")
	check(str(_read(path).get("header", {}).get("stopped_by", "")) == "limite_de_tempo", "motivo do fim")
	await process_frame


func _keep_five() -> void:
	for i in 7:
		rec.call("start_recording")
		rec.call("stop_recording")
	var count: int = (rec.call("list_files") as Array).size()
	check(count <= 5, "guarda só as 5 mais novas (%d)" % count)
