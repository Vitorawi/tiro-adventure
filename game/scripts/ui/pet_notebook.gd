class_name PetNotebook
extends RefCounted
## A porta do Caderninho: o botão da home, os "Ir" que levam a uma folha dele e o aviso de novidade. A tela é a
## `NotebookScreen` (docs/plans/codex/README.md). O Álbum e o Livro de receitas têm telas próprias, e o crescimento
## também; os nomes antigos continuam valendo para quem os guarda nos dados.

const PAGES := {
	"manual": "", "resources": "", "stations": "place:bancada", "tutorials": "help",
	"collection": "tiro:roupas", "collection:clothes": "tiro:roupas", "collection:finds": "place:tesouros",
	"collection:friends": "place:amigos", "collection:fish": "place:lagoa",
	"tricks": "tiro:truques", "missions": "tiro:medalhas", "growth:diary": "tiro:diario",
}


## A folha do caderno que um destino pede ("tricks" → "tiro:truques"); "" quando é o caderno todo ou outra tela.
static func where(section: String) -> String:
	if section.get_slice(":", 0) in ["place", "item", "tiro", "help"]:
		return section
	return str(PAGES.get(section, PAGES.get(section.get_slice(":", 0), "")))


static func open(section: String = "") -> void:
	var rest := section.get_slice(":", 1) if ":" in section else ""
	match section.get_slice(":", 0):
		"album":
			AlbumScreen.open(rest)
			return
		"recipes":
			RecipeBookUi.open(rest)
			return
		"growth":
			if rest != "diary":
				GrowthUi.open()
				return
	NotebookScreen.open(where(section))


## A flor no botão: coisa que ele conheceu e o caderno ainda não pintou, ou prêmio de coleção completa.
static func has_new() -> bool:
	if NotebookModel.prize() != "":
		return true
	return not GameState.notebook.quiet and NotebookModel.has_fresh()


## O caderno aberto confirma as novidades que antes tinham aba própria (roupas, achados, truques, crescimento).
static func confirm_unlocks() -> void:
	var keys: Array[String] = []
	for key: String in GameState.new_unlocks():
		if key in ["feature:growth_tab", "feature:dress", "feature:finds", "feature:tricks", "feature:fish_book"] or key.begins_with("collection:") or key.begins_with("trick:"):
			keys.append(key)
	if not keys.is_empty():
		GameState.mark_seen(keys)
