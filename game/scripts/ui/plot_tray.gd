class_name PlotTray
extends RefCounted
## O que as telas de sementes têm em comum: o desenho da semente e o motivo curto de uma planta trancada.


## Ícone da semente nos menus: o legume ilustrado da horta nova; sem ele, o ícone do item.
static func seed_icon(crop_id: String) -> Texture2D:
	var produce := Database.produce_texture(crop_id)
	return produce if produce != null else Database.item_icon(crop_id)


## Motivo curtinho para o espaço bloqueado (cabe numa linha de 12 px).
static func lock_caption(crop: Dictionary) -> String:
	var req: Dictionary = crop.get("requirements", {})
	if req.has("chapter"):
		return "Cap. %d" % int(req.chapter)
	if req.has("level"):
		return "Nível %d" % int(req.level)
	if req.has("quests"):
		return "Missão"
	if req.has("owned"):
		return "Compre"
	if req.has("stats"):
		return "Descubra"
	return "Em breve"
