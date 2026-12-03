class_name PetNotebook
extends RefCounted
## Consultas do Tiro reunidas no Caderninho (`NotebookPanel`, no molde do Livro de receitas v2): fileira de seções Recursos, Estações, Crescer, Coleção, Truques
## e Missões (o Álbum tem tela própria, `AlbumScreen`), cada uma com filtros numa linha só. `open("<seção>")`, `open("<seção>:<filtro>")` e `open("album:<seção do álbum>")` abrem direto;
## "manual" continua aceito (= Recursos).


static func tabs() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"id": "resources", "text": "Recursos"}, {"id": "stations", "text": "Estações"}]
	if GameState.progress.feature_unlocked("growth_tab"): result.append({"id": "growth", "text": "Crescer"})
	if not GameState.progress.collection.is_empty() or GameState.progress.feature_unlocked("finds"):
		result.append({"id": "collection", "text": "Coleção"})
	if GameState.content_day() >= int(Database.progression.tricks.sit.requirements.story_day) or GameState.progress.feature_unlocked("tricks"):
		result.append({"id": "tricks", "text": "Truques"})
	if GameState.progress.stat("arrival_box") > 0:
		result.append({"id": "missions", "text": "Missões"})
	# Uma única consulta de novidades para todas as abas (new_unlocks varre mundos, lugares e personagens).
	var keys := GameState.new_unlocks()
	for entry: Dictionary in result:
		entry["alert"] = not _unlocks_of(keys, str(entry.id)).is_empty()
	return result


## "manual" → "resources"; "<seção>:<filtro>" → (seção, filtro).
static func _parse(section: String) -> Array[String]:
	var filter := ""
	if ":" in section:
		filter = section.get_slice(":", 1)
		section = section.get_slice(":", 0)
	if section == "manual" or section == "":
		section = "resources"
	return [section, filter]


static func open(section: String = "resources") -> void:
	# O Álbum saiu do caderninho: tem tela e botão próprios (compatibilidade com "album" e "album:<seção>").
	if section == "album" or section.begins_with("album:"):
		AlbumScreen.open(section.get_slice(":", 1) if ":" in section else "")
		return
	# O Livro de receitas também tem tela própria (02/12/2026): "recipes" e "recipes:<filtro>" vão para lá.
	if section == "recipes" or section.begins_with("recipes:"):
		RecipeBookUi.open(section.get_slice(":", 1) if ":" in section else "")
		return
	if section == "tutorials":
		NotebookPanel.open("tutorials")
		return
	var parsed := _parse(section)
	visit(parsed[0])
	NotebookPanel.open(section)


## Abrir uma seção confirma só as novidades dela.
static func visit(section: String) -> void:
	var keys := section_unlocks(section)
	if not keys.is_empty(): GameState.mark_seen(keys)


## Painel solto do caderninho (testes e capturas: entra na árvore e se monta sozinho). `open` é o caminho do jogo.
static func panel(section: String = "resources") -> Control:
	return NotebookPanel.make(section)


static func has_new() -> bool:
	return tabs().any(func(entry: Dictionary) -> bool: return entry.alert)


static func section_has_new(section: String) -> bool:
	return not section_unlocks(section).is_empty()


## Cada aba confirma só suas próprias novidades; fotos são vistas uma a uma.
static func section_unlocks(section: String) -> Array[String]:
	return _unlocks_of(GameState.new_unlocks(), section)


static func _unlocks_of(keys: Array[String], section: String) -> Array[String]:
	var result: Array[String] = []
	for key in keys:
		if (section == "growth" and key == "feature:growth_tab"
			or section == "collection" and (key in ["feature:dress", "feature:finds"] or key.begins_with("collection:"))
			or section == "tricks" and (key == "feature:tricks" or key.begins_with("trick:"))):
			result.append(key)
	return result
