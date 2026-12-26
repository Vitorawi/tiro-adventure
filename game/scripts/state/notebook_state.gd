class_name NotebookState
extends RefCounted
## O que o Caderno do Tiro já viu. `met` = coisas que já passaram pela mão do jogador (a Mochila enche sozinha: o
## `Inventory` aponta para este mesmo dicionário); `shown` = coisas cuja novidade o caderno já mostrou (item ou
## "#roupa", "&animal", "!amigo", "@pessoa"); `opened` = quantas vezes o caderno abriu.

var met: Dictionary = {}
var shown: Dictionary = {}
var opened := 0
var quiet := false  # save de antes do caderno: na primeira vez, o que já era conhecido entra colorido sem festa


func to_dict() -> Dictionary:
	return {"met": met.keys(), "shown": shown.keys(), "opened": opened, "quiet": quiet}


## `met` continua sendo o MESMO dicionário: a Mochila guarda a referência.
func from_dict(data: Dictionary) -> void:
	met.clear()
	shown.clear()
	for id: Variant in data.get("met", []):
		met[str(id)] = true
	for id: Variant in data.get("shown", []):
		shown[str(id)] = true
	opened = int(data.get("opened", 0))
	quiet = bool(data.get("quiet", false))
