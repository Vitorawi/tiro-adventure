extends SceneTree
## Joga um pouco falando com um servidor de verdade (`-- --cloud=http://...`). Quem confere é servidor/test/jogo.test.mjs.
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	OS.set_environment("TIRO_TEST_TAG", "cloud_live")
	var url := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--cloud="):
			url = arg.trim_prefix("--cloud=")
	var state := root.get_node("GameState")
	var saver := root.get_node("SaveManager")
	var cloud := root.get_node("Cloud")
	for name: String in DirAccess.get_files_at("user://test_cloud_live/cloud/"):
		DirAccess.remove_absolute("user://test_cloud_live/cloud/" + name)
	for slot: int in saver.call("list_slots").map(func(s: Dictionary) -> int: return int(s.slot)):
		if slot != 1:
			saver.call("delete_slot", slot) # sobras de rodadas antigas encheriam os lugares
	saver.call("delete_save")
	cloud.start(url, {"first_send": 9999, "save_every": 0})
	state.inventory.add("carrot", 9)
	state.call("_changed")
	state.call("sell", "carrot", 4)
	root.get_node("Events").grew.emit("puppy")
	saver.call("save_game")
	await cloud.send()
	var out := {"jogo": state.game_id, "fails": cloud._fails, "left": cloud.recorder.steps.size(), "rev": cloud.card.games.get(state.game_id, {}).get("rev", 0)}
	state.call("sell", "carrot", 1)
	await cloud.send()
	out["rev2"] = cloud.card.games[state.game_id].rev
	# Conta nova, e o mesmo jogo num aparelho "novo".
	out["create"] = await cloud.create_account("toque@exemplo.test", "cachorro1")
	out["coins"] = state.coins
	var game: String = state.game_id
	cloud.stop()
	saver.call("delete_save")
	saver.call("save_game")
	cloud.card = {}
	DirAccess.remove_absolute("user://test_cloud_live/cloud/cloud.json")
	cloud.start(url, {})
	out["wrong"] = await cloud.sign_in("toque@exemplo.test", "errada-123")
	out["sign_in"] = await cloud.sign_in("toque@exemplo.test", "cachorro1")
	out["games"] = (await cloud.games()).map(func(g: Dictionary) -> String: return g.uid)
	out["bring"] = await cloud.bring_game(game)
	out["back"] = state.game_id == game and state.coins == out.coins
	out["session_game"] = cloud._session.jogo.uid == game
	state.call("sell", "carrot", 1)
	saver.call("save_game")
	await cloud.send()
	out["rev3"] = cloud.card.games[game].rev
	out["carrot"] = state.inventory.count("carrot")
	out["coins_end"] = state.coins
	cloud.stop()
	print("RESULT " + JSON.stringify(out))
	quit()
