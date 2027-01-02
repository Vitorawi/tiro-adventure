extends "res://tests/leash_shots.gd"
## Filme curto dos dois passeios do motor antigo (pôr do sol e mirante) com o Dentinhos: andar, pular, abaixar e susto.
## Não é teste. xvfb-run godot --path game --resolution 480x1040 --fixed-fps 60 -s res://tests/leash_old_film.gd -- --routes --out=passeio_antigo

func route_shots() -> void:
	for route_id: String in ["sunset_walk", "park_lookout"]:
		fresh()
		state.call("dev_leash_ready", route_id)
		var walk := await open(route_id)
		walk.set_process(false)
		var dir := folder.path_join(route_id)
		DirAccess.make_dir_recursive_absolute(dir)
		for i in 270:   # 9 s a 30 quadros
			match i:
				75, 90, 210: walk.call("jump_press")   # o segundo toque é o pulo duplo
				25: walk.call("duck_press")
				55: walk.call("duck_release")
			if i == 235:
				walk.set("_scared_until", float(walk.get("_time")) + 0.7)
			walk.call("tick", 1.0 / 30.0)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(dir.path_join("f_%04d.jpg" % i), 0.92)
		await finish_game()
