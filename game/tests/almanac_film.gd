extends SceneTree
## Fotos do almanaque: folhas dos quadrinhos "Para chamar" e "Para vencer" e páginas inteiras. NÃO é teste.
## Rodar SEM --headless, dentro da worktree:
##   godot --path game --resolution 390x844 -s res://tests/almanac_film.gd -- --so=chamar
## --so=chamar|vencer|paginas (sem isso, faz tudo) · --calma (Menos animação). Sai em build/film/.

const OUT := "res://../build/film/"
const CALL_TIMES: Array[float] = [0.1, 0.35, 0.65, 0.93]                 ## fração do laço
const FIGHT_TIMES: Array[float] = [0.6, 3.0, 6.0, 10.0, 14.0, 20.0]      ## segundos
const ZOOM := 1.6

var opts := {}
var state: Node
var book: GDScript


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var parts := arg.substr(2).split("=")
			opts[parts[0]] = parts[1] if parts.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	await process_frame
	state = root.get_node("GameState")
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", opts.has("calma"))
	book = load("res://scripts/ui/fish_almanac.gd")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var only := str(opts.get("so", ""))
	var ids: Array[String] = []
	for entry: Dictionary in book.call("entries"):
		ids.append(str(entry.id))
	if only in ["", "chamar"]:
		await _sheet("almanaque_chamar", ids, "call", CALL_TIMES)
	if only in ["", "vencer"]:
		await _sheet("almanaque_vencer", ids, "fight", FIGHT_TIMES)
	if only in ["", "paginas"]:
		await _pages()
	quit()


## Uma linha por peixe, uma coluna por instante; o nome na frente.
func _sheet(name: String, ids: Array[String], what: String, times: Array[float]) -> void:
	var cell := Vector2i(roundi(160 * ZOOM), roundi(76 * ZOOM))
	var half := ceili(ids.size() / 2.0) if what == "call" else 8
	var pages := ceili(float(ids.size()) / (half * 2 if what == "call" else half))
	var blocks := 2 if what == "call" else 1
	var block_wide := 92 + times.size() * (cell.x + 4)
	var window_size := Vector2i(block_wide * blocks, half * (cell.y + 4))
	var old_size := root.size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = window_size
	var trick: GDScript = load("res://scripts/ui/fish_almanac_trick.gd")
	for page in pages:
		var holder := Control.new()
		root.add_child(holder)
		var back := ColorRect.new()
		back.color = Color("f6e6c4")
		back.size = window_size
		holder.add_child(back)
		var part := ids.slice(page * half * blocks, (page + 1) * half * blocks)
		for i in part.size():
			var at := Vector2((i / half) * block_wide, (i % half) * (cell.y + 4))
			var label := Label.new()
			label.text = part[i].trim_prefix("fish_").trim_prefix("legend_")
			label.position = at + Vector2(4, cell.y * 0.5 - 12)
			label.add_theme_color_override("font_color", Color.BLACK)
			holder.add_child(label)
			for j in times.size():
				var node: Control = trick.new()
				node.position = at + Vector2(92 + j * (cell.x + 4), 0)
				node.size = Vector2(cell)
				holder.add_child(node)
				node.call("setup", part[i], what, opts.has("calma"))
				var seconds := times[j] * float(node.get("_loop")) if what == "call" else times[j]
				for k in roundi(seconds * 60.0):
					node.call("tick", 1.0 / 60.0)
		await _frames(4)
		var path := OUT + name + ("" if pages == 1 else "_%d" % (page + 1)) + ".png"
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
		print("FOTO ", ProjectSettings.globalize_path(path))
		holder.free()
	root.size = old_size


func _pages() -> void:
	var setup: GDScript = load("res://tests/helpers/almanac_setup.gd")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	for id: String in ["fish_pacu", "fish_lambari", "fish_pintado", "fish_cascudo", "fish_golden", "legend_vovo"]:
		var legend := id.begins_with("legend_")
		for level: int in [0, 1, 3]:
			var fishing: RefCounted = state.get("fishing")
			fishing.met.erase(id)
			if legend:
				setup.call("legend", state, id, mini(2, level))
			else:
				setup.call("know", state, id, level, float(root.get_node("Database").get("fishing").fish[id].cm[1]) * 0.8, 3, 1 if level >= 3 else 0)
			book.call("open", root, id)
			await _frames(70)
			var problems: Array = setup.call("problems", book.call("current"), Vector2(root.get_visible_rect().size))
			for problem: String in problems:
				print("PROBLEMA ", id, " ", level, ": ", problem)
			for label: Node in (book.call("current") as Node).find_children("Tip", "Label", true, false):
				if (label as Label).get_line_count() > 3:
					print("PROBLEMA ", id, ": truque em mais de 3 linhas: ", (label as Label).text)
			var path := OUT + "almanaque_%s_%d_%d.png" % [id.trim_prefix("fish_"), level, root.size.x]
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
			print("FOTO ", ProjectSettings.globalize_path(path))
			book.call("close")
			await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await process_frame
	await RenderingServer.frame_post_draw
