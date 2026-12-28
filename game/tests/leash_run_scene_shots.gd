extends "res://tests/leash_run_shots.gd"
## Cenas por trecho (praça e rua, níveis escolhidos), jogadas pelo robô. Não é teste. Rodar SEM --headless:
##   godot --path game --resolution 360x780 -s res://tests/leash_run_scene_shots.gd -- --out=cenas --set=rua1
## `--set`: mata1, mata2, mata3 (todos os trechos da trilha), rua1, rua2, rua3, rua8 (rua por nível), praca, praca6 (abelhão e tábua). Fotos `<largura>x<altura>_<set>_<trecho>_<n>.png`.

const SETS := {
	"mata1": ["forest_trail", 3, ["mata_saida", "mata_respiro_morro", "mata_ninho", "mata_abelhao", "mata_cortina", "mata_morrinhos", "mata_troncos", "mata_dois_caminhos", "mata_ninhos", "mata_osso_cogumelo", "mata_osso_troncos", "mata_osso_vento", "mata_osso_abelhao", "mata_cheiro_morro", "mata_cheiro_ravina", "mata_cheiro_copas", "mata_cheiro_vento", "mata_fred", "mata_coruja", "mata_coruja_morro", "mata_chegada_ponte"]],
	"mata2": ["forest_trail", 6, ["mata_saida_riacho", "mata_cogumelo", "mata_copas", "mata_tronco_cai", "mata_mata_inteira", "mata_degraus", "mata_redes", "mata_ladeira", "mata_vale_vento", "mata_osso_ponte", "mata_osso_morro", "mata_osso_ninhos", "mata_osso_rede", "mata_cheiro_pocas", "mata_cheiro_rede", "mata_cheiro_ninho", "mata_cheiro_tronco_cai", "mata_fred_riacho", "mata_coruja_riacho", "mata_chegada", "mata_chegada_alta"]],
	"mata3": ["forest_trail", 10, ["mata_respiro", "mata_tatus", "mata_toco", "mata_tres_cogumelos", "mata_toras", "mata_pontes", "mata_ravina", "mata_toca", "mata_copas_altas", "mata_osso_ravina", "mata_osso_copa", "mata_osso_cogumelos", "mata_cheiro_toras", "mata_cheiro_cogumelo", "mata_cheiro_troncos", "mata_cheiro_pontes", "mata_cheiro_dois", "mata_fred_alta", "mata_coruja_copa", "mata_chegada_morro"]],
	"rua1": ["flower_street", 1, ["rua_saida", "rua_basico", "rua_telhados", "rua_barcos", "rua_sacadas", "rua_toldos", "rua_caixotes", "rua_regador"]],
	"rua2": ["flower_street", 5, ["rua_vento", "rua_cesta", "rua_cestas", "rua_girassois", "rua_varal", "rua_abelhas", "rua_rachada", "rua_caracol", "rua_ponte_vento", "rua_duas_ruas", "rua_tudo", "rua_chegada"]],
	"praca": ["park_loop", 7, ["novo_abelha", "novo_rachada", "abelhas", "travessia", "gangorra_lago", "cheiro_alturas", "passarela"]],
	"praca6": ["park_loop", 6, ["banco", "toldo", "lago", "copas", "pombos", "gangorra", "balsa"]],
	"rua3": ["flower_street", 3, ["rua_saida", "rua_telhados", "rua_vento", "rua_cesta", "rua_girassois", "rua_varal"]],
	"rua8": ["flower_street", 8, ["rua_girassois", "rua_cestas", "rua_rachada", "rua_abelhas", "rua_barcos", "rua_tudo", "rua_duas_ruas"]],
}


func _moments() -> void:
	var which := "rua1"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--set="):
			which = arg.trim_prefix("--set=")
	var config: Array = SETS[which]
	var route: String = config[0]
	var known: Array = []
	for chunk: Dictionary in (root.get_node("Database").get("leash_course") as Dictionary).chunks:
		known.append(str(chunk.id))
	var ids: Array = []
	for id: String in config[2]:
		if id in known:
			ids.append(id)
		else:
			print("trecho inexistente: ", id)
	var plan: Dictionary = course.call("plan_from_ids", route, ids, int(config[1]), {"seed": 3})
	plan["id"] = "shots"
	plan["route"] = route
	var walk: Control = (load("res://scripts/ui/leash_run.gd") as GDScript).new()
	walk.set("route", route)
	walk.set("plan", plan)
	walk.set("manual", true)
	walk.name = "LeashWalk"
	main.add_child(walk)
	for i in 3:
		await process_frame
	walk.set_process(false)
	var inputs := _solve(walk)
	var cursor := [0]
	var run: RefCounted = walk.get("run")
	var taken: Dictionary = {}
	var guard := 0
	while guard < 9000 and str(walk.get("state")) != "ending":
		guard += 1
		_apply(walk, inputs, cursor)
		_tick(walk)
		var here := _chunk_id(walk)
		var id: String = here[0]
		var f: float = here[1]
		for k in 2:
			var key := "%s_%d" % [id, k]
			if f >= [0.3, 0.62][k] and not taken.has(key) and ids.has(id):
				taken[key] = true
				await save("%s_%02d_%s_%d" % [which, ids.find(id), id, k])
		if guard % 6 == 0:
			await process_frame
	print("fim: %d tropeços, %d quedas" % [run.hurts, run.splashes])
	await _close(walk)


func _rescue() -> void:
	pass
