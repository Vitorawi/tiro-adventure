extends "res://tests/leash_run_shots.gd"
## Prancha do pulo duplo: 24 quadros seguidos a 60 por segundo. Não é teste. Rodar SEM --headless:
##   godot --path game --resolution 360x780 -s res://tests/leash_run_duplo_shots.gd -- --out=leash_run


func _moments() -> void:
	var walk := await _open(["aquecimento", "respiro", "arrancada"], "")
	walk.set_process(false)
	for i in 120:
		_tick(walk)
		if i % 4 == 0:
			await process_frame
	walk.call("jump_press")
	for i in 14:
		_tick(walk)
		await process_frame
	walk.call("jump_release")
	_tick(walk)
	for i in 24:
		if i == 2:
			walk.call("jump_press")
		_tick(walk)
		await save("d_%02d" % i, "duplo")
	walk.call("jump_release")


func _rescue() -> void:
	pass
