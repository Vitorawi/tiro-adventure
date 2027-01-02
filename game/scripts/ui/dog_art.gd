class_name DogArt
extends RefCounted
## Onde mora cada desenho do cachorro. Só este script lê `data/dogs.json`; as telas perguntam aqui, nunca escrevem o caminho.
## Três estilos, por corpo (`puppy`, `young`, `adult`): "home" (principal, detalhado: tela do Tiro, avatar, fotos, crescer),
## "map" (pequeno, das salas e do mapa) e "game" (joguinhos). Cachorro novo = uma entrada em `dogs` com as mesmas chaves.
## Qual corpo ele usa em cada fase, em cada estilo: tabela `phases`. Cresceu, `phase` muda e tudo passa a usar o corpo novo.
## Não depende de autoload.

const PATH := "res://data/dogs.json"

const UNIT_PX := 447.0   # altura dele sentado de frente, nos desenhos dos joguinhos com u = 1
const SCENES := "res://data/dog_scenes.json"

static var phase := "newborn"   # a fase de agora; quem escreve é o GrowthState
static var _data: Dictionary = {}
static var _scenes: Dictionary = {}
static var _home_clips: Dictionary = {}
static var _walks: Dictionary = {}   # corpo -> passeio de coleira
static var _sets: Dictionary = {}   # corpo -> conjunto de poses dos joguinhos


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


## Ficha do cachorro que está no jogo.
static func dog() -> Dictionary:
	return data().dogs[str(data().active)]


## O que ele usa numa fase (sem dizer qual, a de agora): `home`, `game`, `map` e `height`.
static func stage(id: String = "") -> Dictionary:
	var table: Dictionary = dog().phases
	return table.get(id if id != "" else phase, table.adult)


## Animações ilustradas da home na fase de agora, geradas por `tools/tiro_home_art.py` (vazio = a fase não tem as suas).
static func home_clips() -> Dictionary:
	var path := str(stage().get("clips", ""))
	if path != "" and not _home_clips.has(path):
		_home_clips[path] = JSON.parse_string(FileAccess.get_file_as_string(path))
	return _home_clips.get(path, {})


## Roupas ilustradas da home na fase de agora, geradas por `tools/tiro_roupas_art.py` (vazio = a fase não tem as suas).
static func home_wear() -> Dictionary:
	var path := str(stage().get("wear", ""))
	if path != "" and not _home_clips.has(path):
		_home_clips[path] = JSON.parse_string(FileAccess.get_file_as_string(path))
	return _home_clips.get(path, {})


## Ele inteiro, sentado de frente, e só o rosto, como é na home naquela fase (sem dizer qual, a de agora).
static func front(id: String = "") -> String:
	var at := stage(id)
	return home(str(at.game), "growth") if at.has("clips") else home(str(at.home), "front")


static func head(id: String = "") -> String:
	var at := stage(id)
	if not at.has("clips"): return home(str(at.home), "portrait")
	return str((JSON.parse_string(FileAccess.get_file_as_string(str(at.clips))) as Dictionary).portrait) if id != "" and id != phase else str(home_clips().portrait)


static func body(id: String) -> Dictionary:
	return dog().bodies[id]


static func has_body(id: String) -> bool:
	return dog().bodies.has(id)


## Um campo do estilo principal: "sheets", "reference", "clips", "portrait", "front", "growth", "growth_pencil".
static func home(id: String, key: String) -> String:
	return str(body(id).home.get(key, ""))


## O cachorro lendo (Caderno do Tiro): fita de 8 poses. Corpo que ainda não tem a sua usa a do filhote.
static func reader() -> Texture2D:
	var path := home(str(stage().home), "reader")
	return load(path if path != "" else home(str(stage().game), "reader"))


## Desenho solto dele na interface ("face" no Caderno, "taste_liked"...); "" se não for do cachorro. Corpo sem o seu usa o do filhote.
static func picture(name: String) -> String:
	for id: String in [stage().home, stage().game]:
		var path := str((body(id).home.get("pictures", {}) as Dictionary).get(name, ""))
		if path != "":
			return path
	return ""


## A carinha dele para uma comida ("liked", "odd", "grimace"); "favorite" é o coração, igual para todo cachorro.
static func taste(reaction: String) -> String:
	var path := picture("taste_" + reaction)
	return path if path != "" else "res://assets/sprites/ui/home/taste_%s.png" % reaction


## Passear junto: `name` é "tiro_run_0", "tiro_proud"... ("" se não existe). `run` = passeio de plataforma, `other` = o resto.
## A fase tem o passeio dela (`walk.data`, gerado por tools/tiro_passeio_fases.py)? Vazio = usa o do filhote.
static func walk_data() -> Dictionary:
	var id := str(stage().game)
	if not _walks.has(id):
		var file := str((body(id).walk as Dictionary).get("data", ""))
		_walks[id] = JSON.parse_string(FileAccess.get_file_as_string(file)) if file != "" else {}
	return _walks[id]


## Tamanho, pé e argola da coleira de um desenho do passeio; vazio no filhote (pontos em leash_course_art.json).
static func walk_info(name: String) -> Dictionary:
	return walk_data().get("images", {}).get(name, {})


## Quantos desenhos tem a passada: "run" (corrida) ou "walk" (andar).
static func walk_frames(clip: String) -> int:
	return int(walk_data().get(clip + "_frames", 8 if clip == "run" else 6))


## O desenho da passada depois de `strides` passadas inteiras.
static func walk_step(clip: String, strides: float) -> String:
	var count := walk_frames(clip)
	return "tiro_%s_%d" % [clip, posmod(floori(strides * count), count)]


static func walk_path(name: String) -> String:
	var walk: Dictionary = body(str(stage().game)).walk
	for folder: String in [walk.run, walk.other]:
		if ResourceLoader.exists(folder + name + ".png"):
			return folder + name + ".png"
	return ""


## O desenho principal parado, de corpo inteiro.
static func still(id: String) -> Texture2D:
	var reference := home(id, "reference")
	return load(reference if reference != "" else home(id, "clips") + "idle_breathe/frame_00.png")


## Esta imagem é do cachorro ilustrado (sem o material de pelagem do pixel)?
static func is_illustrated(path: String) -> bool:
	return path.begins_with("res://assets/sprites/dogs/")


## Dados dos desenhos das salas: "pet_data" (quadro a quadro) e "figure_data" (por peças).
static func map_path(key: String) -> String:
	return str(dog().map[key])


## Cachorrinho do mapa e do caminho do quintal: 0 a 2 parado, 3 em diante correndo.
static func mini(frame: int) -> String:
	return str(dog().map.mini) % posmod(frame, mini_frames())


static func mini_frames() -> int:
	return int(dog().map.mini_frames)


# --- Joguinhos ------------------------------------------------------------------------------------------------------
# Um conjunto só de poses (`game` do corpo) para todos os joguinhos. Cada pose diz os seus pontos: `foot` (chão, meio do
# corpo), `mouth`, `head` ou `hat`, e `u`, o tamanho do cachorro naquele desenho. Quem desenha usa k da cena / u, e ele sai
# do mesmo tamanho em toda pose. Quem usa o quê: `data/dog_scenes.json`.

## O corpo que os joguinhos usam agora. Quem guarda desenhos na memória compara com este nome para saber que ele cresceu.
static func game_body() -> String:
	return str(stage().game)


## Esta fase tem os clipes dela (abanar, pulinho, sentar...)? As outras ainda pegam emprestado o conjunto do filhote.
static func has_own_game(phase_id: String) -> bool:
	var row := stage(phase_id)
	return str(row.game) == str(row.home) or str(row.get("clips", "")) != ""


## `of_phase` nas funções de pose: outra fase que não a de agora (a cerimônia mostra a velha e a nova).
static func _poses_data(of_phase: String = "") -> Dictionary:
	var id := str(stage(of_phase).game)
	if not _sets.has(id):
		_sets[id] = JSON.parse_string(FileAccess.get_file_as_string(str(body(id).game)))
	return _sets[id]


static func scenes() -> Dictionary:
	if _scenes.is_empty():
		_scenes = JSON.parse_string(FileAccess.get_file_as_string(SCENES))
	return _scenes


static func pose_info(pose_id: String, of_phase: String = "") -> Dictionary:
	return _poses_data(of_phase).images.get(pose_id, {})


static func pose_path(pose_id: String, of_phase: String = "") -> String:
	return str(_poses_data(of_phase).dir) + str(pose_info(pose_id, of_phase).get("file", pose_id)) + ".png"   # `file`: usa o desenho de outra pose


static func pose(pose_id: String, of_phase: String = "") -> Texture2D:
	return load(pose_path(pose_id, of_phase)) as Texture2D


static func pose_point(pose_id: String, key: String, of_phase: String = "") -> Vector2:
	var at: Array = pose_info(pose_id, of_phase).get(key, [0, 0])
	return Vector2(float(at[0]), float(at[1]))


## Quanto ampliar a pose para o cachorro sair com `size` px de altura sentado (o tamanho 1 tem `UNIT_PX`).
static func pose_scale(pose_id: String, size: float, of_phase: String = "") -> float:
	return size / UNIT_PX / float(pose_info(pose_id, of_phase).get("u", 1.0))


## Os nomes que a cena usa -> pose do conjunto.
static func cast(scene: String) -> Dictionary:
	var out := {}
	var wanted: Dictionary = scenes()[scene].poses
	for name: String in wanted:
		if wanted[name] is Array:
			# [pose, quantos] ou [pose, quantos, pose de reserva, quantos, voltas]: corpo sem o clipe novo usa o ciclo antigo.
			var row: Array = wanted[name]
			var spare := row.size() > 2 and pose_info(str(row[0]) % 0).is_empty()
			for i in int(row[1]):
				out[name % i] = str(row[2]) % (i * int(row[3]) * int(row[4]) / int(row[1]) % int(row[3])) if spare else str(row[0]) % i
		else:
			out[name] = str(wanted[name])
	return out


## Figura de um truque ("sit", "paw"...) para pedidos, prêmios, Caderno e crescer: a pose da cena "icon".
static func trick_icon(id: String) -> Texture2D:
	var cast_list := cast("icon")
	return pose(str(cast_list[id])) if cast_list.has(id) else null


## Põe as poses dele na tabela de desenhos de um joguinho: caminho inteiro em `file`, pontos e `k` (escala da pose).
static func dress(scene: String, images: Dictionary) -> void:
	var rule: Dictionary = scenes()[scene]
	var names := cast(scene)
	var who := str(rule.get("only", ""))   # cena que só uma fase tem desenhada: todas usam o conjunto dela, sem misturar
	for name: String in names:
		var entry := pose_info(names[name], who).duplicate(true)
		entry["file"] = pose_path(names[name], who)
		entry["k"] = float(rule.k) / float(entry.u)
		if str(rule.get("pivot", "")) == "head" and entry.has("head"):
			entry["body"] = entry.foot
			entry["foot"] = [entry.head[0], entry.foot[1]]
		images[name] = entry


## Arquivos que a ficha cita e não existem (para o teste de conteúdo).
static func problems() -> Array[String]:
	var out: Array[String] = []
	for name: String in data().dogs:
		_check(data().dogs[name], name, out)
	var now := phase
	for id: String in dog().phases:   # toda fase precisa do conjunto inteiro: nada de misturar idades no mesmo jogo
		var row: Dictionary = dog().phases[id]
		if not has_body(str(row.home)) or not has_body(str(row.game)) or not body(str(row.game)).has("game"):
			out.append("fase %s: corpo que não existe ou sem joguinhos" % id)
			continue
		phase = id
		for scene: String in scenes():
			if scene.begins_with("_"):
				continue
			var who := str(scenes()[scene].get("only", ""))
			for pose_id: String in cast(scene).values():
				if pose_info(pose_id, who).is_empty():
					out.append("%s, %s: falta a pose %s" % [id, scene, pose_id])
				elif not ResourceLoader.exists(pose_path(pose_id, who)):
					out.append("%s, %s: falta o desenho %s" % [id, scene, pose_path(pose_id, who)])
	phase = now
	return out


static func _check(value: Variant, where: String, out: Array[String]) -> void:
	if value is Dictionary:
		for key: Variant in value:
			_check(value[key], where + "." + str(key), out)
	elif value is String and (value as String).begins_with("res://"):
		var path := value as String
		if path.contains("%d"):
			path = path % 0
		var there := DirAccess.dir_exists_absolute(path) if path.ends_with("/") else (FileAccess.file_exists(path) or ResourceLoader.exists(path))
		if not there:
			out.append(where + ": falta " + path)
