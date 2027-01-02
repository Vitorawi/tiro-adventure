extends Node
## O `Cloud` de mentira para testes e fotos das telas da conta: as mesmas ações, com respostas prontas. Nada sai do aparelho.
var signed := false
var email := ""
var password := "cenoura123"
var online := true
var conflict := {}
var rows: Array = []
var calls: Array[String] = []

func has_account() -> bool: return signed
func is_gone(_uid: String) -> bool: return false

func _say(act: String, good: bool, phrase: String) -> String:
	calls.append(act)
	await get_tree().process_frame
	return "Sem internet agora." if not online else ("" if good else phrase)

func sign_in(mail: String, word: String) -> String:
	var problem := await _say("sign_in", word == password, "E-mail ou senha não conferem.")
	_enter(problem, mail)
	return problem

func create_account(mail: String, word: String, _name := "") -> String:
	var problem := await _say("create", mail != "tem@conta.com", "Este e-mail já tem conta. Toque em Entrar.")
	if problem == "": password = word
	_enter(problem, mail)
	return problem

func ask_password_code(_mail: String) -> String: return await _say("code", true, "")

func change_password(mail: String, code: String, word: String) -> String:
	var problem := await _say("change", code == "123456", "Código errado ou vencido.")
	if problem == "": password = word
	_enter(problem, mail)
	return problem

func _enter(problem: String, mail: String) -> void:
	if problem == "":
		signed = true
		email = mail

func sign_out() -> void:
	await _say("out", true, "")
	signed = false

func delete_account(word := "") -> String:
	var problem := await _say("delete", word == password, "A senha não confere.")
	if problem == "": signed = false
	return problem

func account() -> Dictionary:
	await _say("account", true, "")
	return {"status": 200, "conta": {"email": email, "tipo": "jogador"}, "jogos": rows} if online else {"status": 0}

func bring_game(_uid: String) -> String: return await _say("bring", false, "Atualize o jogo para abrir este progresso")

func keep_this_game() -> void:
	calls.append("keep")
	conflict = {}
