class_name CloudOutbox
extends RefCounted
## O que ainda não chegou ao servidor, guardado no aparelho: um arquivo por sessão, em `cloud/`, e a ficha `cloud.json`
## (aparelho, acesso, revisão de cada jogo). Não é o save do jogo: se sumir, só se perde histórico ainda não enviado.

var folder := ""
var _max_sessions := 20


func _init(base: String, max_sessions: int) -> void:
	folder = base + "cloud/"
	_max_sessions = max_sessions
	DirAccess.make_dir_recursive_absolute(folder)


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


static func _write(path: String, data: Dictionary) -> void:
	# Escreve ao lado e troca no fim: o app fechado no meio nunca deixa um arquivo pela metade.
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)


func read_card() -> Dictionary:
	return _read(folder + "cloud.json")


func write_card(card: Dictionary) -> void:
	_write(folder + "cloud.json", card)


func keep(session: Dictionary) -> void:
	_write(folder + "s_%s.json" % session.sessao.uid, session)


func forget(session_uid: String) -> void:
	var path := folder + "s_%s.json" % session_uid
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## Jogos excluídos aqui que ainda precisam mandar a última cópia e sair da lista: {uid, lugar, criado_em, sessao, em, resumo, save, rev, guardado}.
func keep_gone(game: Dictionary) -> void:
	_write(folder + "g_%s.json" % game.uid, game)


func forget_gone(uid: String) -> void:
	DirAccess.remove_absolute(folder + "g_%s.json" % uid)


func has_gone(uid: String) -> bool:
	return FileAccess.file_exists(folder + "g_%s.json" % uid)


func gone() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for name: String in DirAccess.get_files_at(folder):
		if name.begins_with("g_") and name.ends_with(".json"):
			var game := _read(folder + name)
			if str(game.get("uid", "")) != "":
				found.append(game)
			else:
				DirAccess.remove_absolute(folder + name)
	return found


## A conta foi apagada: nada do que esperava pode ir mais.
func wipe() -> void:
	for name: String in DirAccess.get_files_at(folder):
		if name.begins_with("s_") or name.begins_with("g_"):
			DirAccess.remove_absolute(folder + name)


## Sessões anteriores por enviar, da mais antiga para a mais nova. Passou do limite, a mais antiga cai.
func waiting(except_uid: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for name: String in DirAccess.get_files_at(folder):
		if not name.begins_with("s_") or not name.ends_with(".json") or name == "s_%s.json" % except_uid:
			continue
		var session := _read(folder + name)
		if session.get("sessao") is Dictionary and session.get("jogo") is Dictionary:
			found.append(session)
		else:
			DirAccess.remove_absolute(folder + name)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.sessao.comecou_em) < float(b.sessao.comecou_em))
	while found.size() > _max_sessions:
		forget(found.pop_front().sessao.uid)
	return found
