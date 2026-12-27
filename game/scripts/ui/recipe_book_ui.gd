class_name RecipeBookUi
extends RefCounted
## Atalhos do Livro de receitas. A tela é o `RecipeBookPanel`, os dados são do `BookModel` e as regras do `GameState`.


## Abre o Livro. `focus`: "" (abertura), "secrets", "list", um tipo de prato ou o id de um prato.
static func open(focus: String = "") -> RecipeBookPanel:
	return RecipeBookPanel.open(focus)


static func close_current(immediate: bool = false) -> void:
	RecipeBookPanel.close_current(immediate)


## A cozinha da Casa no assunto pedido ("invent", "together:<chave>", "skills", "" = os pratos).
static func open_kitchen(focus: String) -> void:
	RecipeBookPanel.close_current(true)
	Places.go({"world": "house", "place": "cookbook:" + focus})
