class_name MissionDance
extends Node
## A coreografia das Missões, igual nos dois palcos (a faixa do alto e a tela): quem pede troca de lugar voando, o
## carimbo, os prêmios que saltam e voam, o Tirinho que anda na trilha e a caixinha do capítulo. Os números são os do
## protótipo aprovado (`build/missoes_prototipo/app.js`; a função de lá vai no comentário).
##
## Só mostra: quem paga é o `GameState`, ANTES. Enquanto a dança corre o palco guarda as mudanças do jogo (`dancing`) e
## só se redesenha no fim. Uma por vez: começar outra, trocar de aba ou abrir uma folha corta a que corre (`cut`), com
## tudo já no estado certo. Com "Menos animação" não há dança: paga e redesenha.

signal _woke

const MANY := "Valeu!"
const FALL := 165.0  # o carimbo cai
const OPEN := [0.2, 0.8, 0.3, 1.0]
const BUMP_AT := [0.0, 0.35, 0.7, 1.0]
const BUMP := [1.0, 1.22, 0.95, 1.0]
const PATIENCE := 6000
const READ := 2.7  # o que saiu da caixinha fica à vista (s), ou até um toque

var _anim := HomeAnim.new()
var _turn := 0
var _stage: Stage:
	set(value):
		_stage = value
		_since = Time.get_ticks_msec()
		if value != null and _fx != null:
			(_main().get("_notice") as Notice).finish_current()  # o que estava na faixa sai: o próximo espera
var _since := 0
var _fx: MissionFx
var _scene: MissionBox
var _hand: GuideHand
var _tray: Tray
var _roomy := false  # os vizinhos da faixa saíram para os prêmios


static func of(host: Node) -> MissionDance:
	var fx := MissionFx.of(host)
	var found := fx.get_node_or_null("MissionDance") as MissionDance
	if found == null:
		found = MissionDance.new()
		found._fx = fx
		fx.add_child(found)
	return found


func _init() -> void:
	name = "MissionDance"
	add_child(_anim)


## Uma dança em andamento? (`owner` = só se for a dele.)
func playing(owner: Node = null) -> bool:
	return _stage != null and (owner == null or _stage.owner == owner)


## Avisos e lições esperam a dança acabar, no máximo `PATIENCE`; a caixinha na tela segura sempre.
static func holds_notices(shell: Node) -> bool:
	var dance := shell.get_node_or_null("MissionFx/MissionDance") as MissionDance
	return dance != null and dance.playing() and ((dance._scene != null and dance._scene.visible)
		or Time.get_ticks_msec() - dance._since < PATIENCE)


# --- O tempo --------------------------------------------------------------------------

## Espera no relógio das animações; falso = a dança foi cortada e quem esperava deve sair.
func _nap(ms: float) -> bool:
	if Motion.reduced:
		return true
	var mine := _turn
	_anim.run(&"nap", ms, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, _woke.emit)
	await _woke
	return mine == _turn


## Corta a dança deste palco (a tela mudou no meio). Sem `owner`, corta qualquer uma.
func cut(owner: Node = null) -> void:
	if owner != null and not playing(owner):
		return
	# O palco sai primeiro: quem estava esperando acorda aqui dentro e vê que acabou.
	var stage := _stage
	_stage = null
	_turn += 1
	_anim.stop(&"nap")
	_woke.emit()
	if _scene != null and _scene.visible:
		_scene.tapped.emit()
		_scene.drop()
		_tabs(false)
	if _hand != null:
		_hand.rest()
	if _tray != null:
		_tray.clear()
	_make_room(false)
	if stage == null:
		return
	_fx.clear()
	_hud().release_all()
	stage.cut()


func _finish(stage: Stage) -> void:
	_stage = null
	_make_room(false)
	_hud().release_all()
	stage.hold(false)


# --- Pegar ----------------------------------------------------------------------------

## O toque em Pegar. `coins` = o que está para cair na pílula; `pay` paga e devolve o do `GameState.take_prizes`.
func collect(stage: Stage, coins: int, pay: Callable) -> void:
	var before := GameState.story_road()
	var paid := _pay(stage, coins, pay)
	if not paid.is_empty():
		_take(stage, paid, before)


## Dar: o que ele quer voa para ele, e o prêmio sai na mesma hora (Dar já é o toque). `pay` entrega e devolve o prêmio
## no mesmo formato. Protótipo: `give`.
func give(stage: Stage, art: Texture2D, count: int, coins: int, pay: Callable) -> void:
	var before := GameState.story_road()
	var from: Array[Vector2] = stage.give_from(clampi(count, 1, 4))
	var to := stage.chest()
	var paid := _pay(stage, coins, pay)
	if paid.is_empty():
		return
	stage.giving()
	for i in from.size():
		_fx.fly(art, from[i], to, 46.0, 560.0, 46.0, Callable(), i * 130.0)
	if await _nap(520.0 + 130.0 * (from.size() - 1)):
		_take(stage, paid, before)


## Paga já, com as moedas presas até voarem e o palco guardando as mudanças. {} = nada a mostrar.
func _pay(stage: Stage, coins: int, pay: Callable) -> Dictionary:
	cut()
	if Motion.reduced:
		pay.call()
		stage.hold(false)
		return {}
	_stage = stage
	stage.fx = _fx
	stage.hold(true)
	_hud().hold_coins(coins)
	var paid: Dictionary = pay.call()
	if paid.is_empty():
		cut()
	return paid


## Um carimbo por pedido, cada pessoa na sua vez; depois cada prêmio voa para o lugar dele. Protótipo: `takeStrip` e `takePage`.
func _take(stage: Stage, paid: Dictionary, before: Dictionary) -> void:
	var order := _by_person(paid.entries, stage.who())
	var count := order.size()
	var many := count > 1
	var spots: Array[Dictionary] = []
	for i in count:
		spots.append(stage.stamp_at(i, count))
	stage.start(paid)
	if many:
		stage.thank(MANY, true)
	for i in count:
		var entry: Dictionary = order[i]
		var npc := _owner(entry)
		if npc != stage.who() and not await _nap(stage.turn(npc)):
			return
		_fx.stamp(spots[i].at, spots[i].px, i, not many, stage.push)
		if not await _nap(FALL):
			return
		if not many:
			stage.thank(thanks(entry), false)
		stage.joy()
		stage.hearts(many)
		stage.show(entry, spots[i].at)
		if not await _nap(stage.pause(i, count)):
			return
	var bone: Dictionary = await _fly_home(stage, paid)
	if _stage != stage:
		return
	await _after(stage, int(paid.bones), bone, before)


static func _owner(entry: Dictionary) -> String:
	var npc := str(entry.get("npc", ""))
	return npc if npc != "" else "tiro"


## Quem já está na frente começa; os pedidos da mesma pessoa vêm juntos. Protótipo: `line1`.
static func _by_person(entries: Array, first: String) -> Array[Dictionary]:
	var people: Array[String] = [first]
	for entry: Dictionary in entries:
		if not _owner(entry) in people:
			people.append(_owner(entry))
	var result: Array[Dictionary] = []
	for npc: String in people:
		for entry: Dictionary in entries:
			if _owner(entry) == npc:
				result.append(entry)
	return result


## O obrigado do pedido (`bye`), ou o de costume da pessoa.
static func thanks(entry: Dictionary) -> String:
	var own := str((Database.quests.get(str(entry.get("quest", "")), {}) as Dictionary).get("bye", ""))
	return own if own != "" else str(QuestArt.look(_owner(entry)).get("bye", "Obrigada!"))


## Do último para o primeiro, cada prêmio sai do lugar dele. Devolve o ossinho, que espera a trilha.
func _fly_home(stage: Stage, paid: Dictionary) -> Dictionary:
	var bone: Dictionary = {}
	var list: Array[Dictionary] = stage.sources()
	list.reverse()
	for source: Dictionary in list:
		if str(source.kind) == "bone":
			bone = source
			continue
		_send(source, paid, stage.spread())
		if not await _nap(stage.gap()):
			return {}
	if bone.is_empty():
		await _nap(stage.gap())
	return bone


func _send(source: Dictionary, paid: Dictionary, spread: float) -> void:
	var rect: Rect2 = source.rect
	(source.off as Callable).call()
	match str(source.kind):
		"coin":
			if _hud().coins_pill.is_visible_in_tree():
				_fx.coins(int(paid.coins), rect.get_center(), _hud().coins_target(), spread, _hud().release_coins)
		"bag":
			var order := 0
			for id: String in paid.items:
				_to_bag(QuestArt.item(id), Rect2(rect.get_center() - Vector2.ONE * 25.0, Vector2.ONE * 50.0), order * 110.0)
				order += 1
		"collection":
			_fx.launch(source.art, rect, _hud().avatar_button.get_global_rect().get_center(), 660.0, 26.0)
		_:
			_to_bag(source.art, rect, 0.0)


## Nada em cima de nada: enquanto os prêmios estão no ar embaixo da faixa, quem mora ali (a pílula do mundo e os rostos,
## o Caderninho, o pedido do Tiro) dá licença.
func _make_room(on: bool) -> void:
	if on == _roomy:
		return
	_roomy = on
	for id: String in ["WorldBar", "AskBubble"]:
		var node := _main().find_child(id, true, false) as Control
		if node != null:
			_anim.to(node, ^"modulate:a", 0.0 if on else 1.0, 160.0, HomeAnim.EASE, 0.0 if on else 240.0)
	var home := _main().find_child("PetScreen", true, false)
	if home != null:
		home.call("clear_row", on)


## Para a aba Mochila; antes de ela existir, o prêmio só encolhe no lugar.
func _to_bag(art: Texture2D, from: Rect2, delay: float) -> void:
	var tab := get_tree().root.find_child("BagTab", true, false) as Button
	var face := _main().get("_faces").get(&"bag") as NavTab if tab != null and tab.is_visible_in_tree() else null
	if face == null:
		_fx.launch(art, from, from.get_center() + Vector2(0.0, -24.0), 320.0, 10.0, Callable(), delay)
		return
	_fx.launch(art, from, tab.global_position + face.icon_center(), 660.0, 26.0, face.reward_arrived, delay)


## O Tirinho anda um ossinho por passo; fechou o capítulo, vem a caixinha. Protótipo: `after`.
func _after(stage: Stage, bones: int, bone: Dictionary, before: Dictionary) -> void:
	if bones <= 0:
		_make_room(false)
		if await _nap(320.0):
			_fx.clear_stamps()
			_finish(stage)
		return
	var road: MissionRoad = await stage.road(before, self)
	if road == null or _stage != stage:
		return
	var from: Rect2 = bone.rect if not bone.is_empty() else Rect2(road.get_global_rect().get_center() + Vector2(-20.0, 150.0), Vector2.ONE * 40.0)
	if not bone.is_empty():
		(bone.label_off as Callable).call()
	var slow := 0.66 if bones > 1 else 1.0
	for i in bones:
		var own := i == bones - 1 and not bone.is_empty()
		if own:
			(bone.off as Callable).call()
		road.step(_fx, from, own, slow)
		if i == bones - 1:
			_make_room(false)
		if not await _nap(1320.0 * slow):
			return
	if not await _nap(360.0):
		return
	_fx.clear_stamps()
	var box := GameState.chapter_box()
	if not box.is_empty() and int(box.chapter) == int(before.chapter):
		await _open(stage, road, true)
		return
	if not await stage.close_road(self):
		return
	_finish(stage)


# --- A caixinha do capítulo -----------------------------------------------------------

## O toque em Abrir (a caixinha já esperava na faixa ou na tela).
func open_box(stage: Stage) -> void:
	cut()
	_stage = stage
	stage.fx = _fx
	stage.hold(true)
	_open(stage, null, false)


## Protótipo: `openGift`. `ask` = vem direto do último ossinho: fechada, espera o toque em qualquer lugar.
func _open(stage: Stage, road: MissionRoad, ask: bool) -> void:
	var box := GameState.chapter_box()
	if box.is_empty():
		cut()
		return
	var npc := str(box.npc) if Database.npcs.has(str(box.npc)) else "bloblo"
	var from := stage.box_rect()
	if road != null:
		road.proud()
		for i in 2:
			road.hop_gift()
			if not await _nap(400.0):
				return
		from = road.gift_rect()
		road.hide_gift()
	stage.clear_middle()
	_tabs(true)
	_make_room(true)  # some no escuro; quando ele sai, os prêmios ainda estão ali
	var scene := _box()
	scene.come(from)
	stage.speak(npc, "Fim do capítulo!")
	if not await _nap(720.0):
		return
	if ask:
		stage.speak(npc, "Abra a caixinha!")
		scene.wait()
		_point(scene)
		await scene.tapped
		if _stage != stage:
			return
		_hand.rest()
	_hud().hold_coins(int((box.rewards as Dictionary).get("coins", 0)))
	var paid := GameState.open_chapter_box()
	var opens: Dictionary = paid.opens
	var art: Texture2D = load(str(opens.icon)) if str(opens.text) != "" and ResourceLoader.exists(str(opens.icon)) else null
	scene.open()
	_fx.sparks(scene.centre() + Vector2(0.0, -50.0), 14, 150.0)
	var tray := _chips()
	tray.rise(QuestArt.prizes(box.rewards, 0, 9), art, scene.centre())
	if art != null:
		stage.speak(npc, str(opens.text))
	await _read(scene)
	if _stage != stage:
		return
	scene.leave()
	_tabs(false)
	if not await _nap(160.0):
		return
	for source: Dictionary in tray.sources():
		if str(source.kind) != "news":
			_send(source, {"coins": paid.coins, "items": paid.items}, 1.0)
			continue
		# O desenho da novidade vira a faixa (ou o meio da tela): é ela que fica, com o Ir.
		(source.off as Callable).call()
		stage.news_coming()
		_fx.hop(source.art, source.rect, stage.news_home(source.art), true, stage.news_landed.bind(source.art))
	if not await _nap(700.0):
		return
	stage.speak("", "")
	_finish(stage)


## Tocar na faixa com a caixinha esperando também abre.
func poke() -> void:
	if _scene != null and _scene.visible:
		_scene.tapped.emit()


## O que saiu fica à vista por um tempo, ou até um toque.
func _read(scene: MissionBox) -> void:
	var timer := get_tree().create_timer(READ)
	timer.timeout.connect(scene.tapped.emit)
	await scene.tapped
	if timer.timeout.is_connected(scene.tapped.emit):
		timer.timeout.disconnect(scene.tapped.emit)


func _box() -> MissionBox:
	if _scene == null:
		_scene = MissionBox.new()
		_main().add_child(_scene)
	return _scene


func _point(scene: MissionBox) -> void:
	if _hand == null:
		_hand = GuideHand.new()
		_hand.name = "BoxHand"
		scene.add_child(_hand)
	_hand.tap(scene.centre() - scene.global_position + Vector2(0.0, -20.0), 1.1)


## As abas descem (e voltam): a caixinha tem a tela só para ela.
func _tabs(down: bool) -> void:
	var main := _main()
	if main.has_method("slide_tabs"):
		main.call("slide_tabs", down)


# --- O caminho do Ir -------------------------------------------------------------------

## Ir, na tela: o balão desce, quem pediu voa para a faixa e o lugar se abre por trás (`leave` troca de tela). Protótipo: `view`.
func go(page: MissionPage, leave: Callable) -> void:
	cut()
	if Motion.reduced:
		leave.call()
		return
	var stage := PageStage.new(page)
	_stage = stage
	stage.fx = _fx
	stage.hold(true)
	var npc := page.who()
	var strip := _step().strip
	var line := QuestBoard.line(true)
	var art := NextStep.speaker(npc).get("bust") as Texture2D if Database.npcs.has(npc) else null
	var free := not _step().has_notice() and not _step().has_voice()
	var flies := free and art != null and str(line.npc) == npc and str(line.state) in ["request", "prize"]
	page.fold(flies)
	if flies:
		strip.expect_landing()
		_fx.hop(art, page.person_rect(), strip.person_home(art), true, strip.landed, Vector2(MissionLayout.SEAT, SpeakerStrip.FEET))
	if not await _nap(190.0):
		return
	_stage = null
	leave.call()
	if page.is_visible_in_tree():
		stage.cut()  # não saiu do lugar: tudo volta


## Abriu Missões com alguém na faixa: ele pula para o meio. Falso = ninguém vem de lá (a pessoa sobe de baixo).
func arrive(npc: String, to: Rect2, landed: Callable) -> bool:
	if Motion.reduced:
		return false
	var from: Dictionary = _step().take_off(npc)
	if from.is_empty():
		return false
	_fx.hop(from.art, from.rect, to, false, landed, Vector2(SpeakerStrip.FEET, MissionLayout.SEAT))
	return true


## O lugar se abre por trás da sala, de 122% ao tamanho certo. `zoomed` = o que cresce (null = só aparece). Quem se
## desfaz é a sala, por cima: o mundo é feito de muitas peças, e meio transparente cada uma mostraria a de trás.
## Protótipo: `view('farm')`.
func reveal(screen: Control, zoomed: Control) -> void:
	if Motion.reduced:
		return
	var room := _room(screen)
	room.visible = true
	_anim.run(&"reveal", 480.0 if zoomed != null else 220.0, func(p: float) -> void:
		room.modulate.a = 1.0 - p
		if zoomed != null:
			zoomed.pivot_offset = zoomed.size / 2.0
			zoomed.scale = Vector2.ONE * lerpf(1.22, 1.0, p), OPEN, 0.0, func() -> void: room.visible = false)


## A tela saiu antes de terminar de abrir.
func settle_reveal(screen: Control, zoomed: Control) -> void:
	_anim.stop(&"reveal")
	if zoomed != null:
		zoomed.scale = Vector2.ONE
	_room(screen).visible = false


## A sala do Tiro por cima das telas (e abaixo das abas), só enquanto um lugar aparece por trás dela.
func _room(screen: Control) -> Control:
	var host := screen.get_parent() as Control
	var room := host.get_node_or_null("RoomVeil") as Control
	if room != null:
		return room
	room = PetBackdrop.new()
	room.name = "RoomVeil"
	room.visible = false
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.z_as_relative = false
	room.z_index = Motion.WORLD_FX_Z
	host.add_child(room)
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return room


# --- Quem está em volta ----------------------------------------------------------------

func _main() -> Control:
	return _fx.get_parent() as Control


func _hud() -> Hud:
	return _main().get_node("TopBar") as Hud


func _step() -> NextStep:
	return _hud().next_step


func _chips() -> Tray:
	if _tray == null:
		_tray = Tray.new()
		_fx.add_child(_tray)
	return _tray


# --- Os dois palcos --------------------------------------------------------------------

## O que a dança pede igual à faixa e à tela. Pontos e retângulos em coordenadas da tela.
class Stage:
	var owner: Control
	var fx: MissionFx

	func hold(_on: bool) -> void: pass                       # guarda as mudanças do jogo; falso = redesenha
	func cut() -> void: hold(false)                          # tudo no lugar, já
	func who() -> String: return ""                          # quem está na frente
	func start(_paid: Dictionary) -> void: pass              # o botão some
	func stamp_at(_i: int, _n: int) -> Dictionary: return {}  # {at, px}
	func push() -> void: pass                                # o carimbo bateu
	func turn(_npc: String) -> float: return 0.0             # troca a pessoa; em quantos ms ela saiu
	func thank(_text: String, _many: bool) -> void: pass
	func joy() -> void: pass
	func hearts(_many: bool) -> void: pass
	func show(_entry: Dictionary, _at: Vector2) -> void: pass  # os prêmios deste pedido saltam
	func pause(_i: int, _n: int) -> float: return 0.0
	func sources() -> Array[Dictionary]: return []           # [{kind, amount, art, rect, off, label_off}]
	func spread() -> float: return 1.0
	func gap() -> float: return 230.0
	func road(_before: Dictionary, _dance: MissionDance) -> MissionRoad: return null
	func close_road(_dance: MissionDance) -> bool: return true
	func box_rect() -> Rect2: return Rect2()                 # a caixinha pequena
	func clear_middle() -> void: pass
	func speak(_npc: String, _text: String) -> void: pass
	func news_home(_art: Texture2D) -> Rect2: return Rect2()
	func news_coming() -> void: pass                         # o desenho dela já vem voando
	func news_landed(_art: Texture2D) -> void: pass
	func give_from(_n: int) -> Array[Vector2]: return []
	func giving() -> void: pass
	func chest() -> Vector2: return Vector2.ZERO


## A faixa do alto. Os prêmios saltam grandes embaixo dela.
class StripStage extends Stage:
	var step: NextStep
	var _button := Vector2.ZERO

	func _init(target: NextStep) -> void:
		owner = target
		step = target
		_button = step.strip.button_rect().get_center()

	func _dance() -> MissionDance:
		return MissionDance.of(step)

	func hold(on: bool) -> void:
		step.dancing = on

	func cut() -> void:
		step.strip.landed()
		step.clear_voice()
		hold(false)

	func who() -> String:
		return step.strip.speaker()

	func start(_paid: Dictionary) -> void:
		step.strip.take_button_away()
		_dance()._make_room(true)
		_dance()._chips().begin(step.global_position.x + step.size.x / 2.0, step.global_position.y + 130.0)

	func stamp_at(i: int, n: int) -> Dictionary:
		if n < 2:
			return {"at": _button, "px": 64.0}
		var room := minf(54.0, 168.0 / n)
		return {"at": Vector2(step.global_position.x + step.size.x - 10.0 - room * (n - i - 0.5), _button.y), "px": minf(46.0, room - 4.0)}

	func push() -> void:
		step.strip.push()

	func turn(npc: String) -> float:
		step.strip.turn_to(NextStep.speaker(npc), true)
		return 90.0

	func thank(text: String, many: bool) -> void:
		step.strip.say(text, 178.0 if many else 104.0)

	func joy() -> void:
		step.strip.joy()

	func hearts(_many: bool) -> void:
		fx.hearts(2, step.global_position + Vector2(96.0, -20.0), 30.0)

	func show(entry: Dictionary, at: Vector2) -> void:
		_dance()._chips().add(QuestArt.prizes(entry.rewards, 1 if bool(entry.bone) else 0, 9), at)

	func pause(i: int, n: int) -> float:
		return 700.0 if n < 2 else (maxf(240.0, 400.0 - n * 22.0) if i < n - 1 else 620.0)

	func sources() -> Array[Dictionary]:
		return _dance()._chips().sources()

	## A faixa vira a trilha no mesmo balão: as peças somem e os ossinhos saltam.
	func road(before: Dictionary, dance: MissionDance) -> MissionRoad:
		fx.clear_stamps()
		step.strip.fold()
		if not await dance._nap(150.0):
			return null
		var result := step.show_road(before)
		return result if await dance._nap(230.0) else null

	func close_road(dance: MissionDance) -> bool:
		step.fold_road()
		return await dance._nap(150.0)

	func box_rect() -> Rect2:
		var rect := step.strip.prize_rect(0)
		return rect if rect.has_area() else Rect2(_button - Vector2.ONE * 20.0, Vector2.ONE * 40.0)

	func speak(npc: String, text: String) -> void:
		if text == "":
			step.clear_voice()
		else:
			step.show_voice(npc, text)

	func news_home(_art: Texture2D) -> Rect2:
		return step.strip.picture_home()

	## As peças saem e a novidade entra no mesmo balão, à espera do desenho que vem voando.
	func news_coming() -> void:
		step.clear_voice()
		step.strip.fold()
		step.strip.expect_landing()
		hold(false)

	func news_landed(_art: Texture2D) -> void:
		step.strip.landed()

	## O que você leva sai da Mochila.
	func give_from(n: int) -> Array[Vector2]:
		var result: Array[Vector2] = []
		var tab := step.get_tree().root.find_child("BagTab", true, false) as Control
		var at := tab.get_global_rect().get_center() if tab != null and tab.is_visible_in_tree() else _button
		for i in n:
			result.append(at)
		return result

	func chest() -> Vector2:
		return step.global_position + Vector2(54.0, -2.0)


## A tela de Missões. Os prêmios grandes já estão na linha deles, dentro do balão.
class PageStage extends Stage:
	var page: MissionPage

	func _init(target: MissionPage) -> void:
		owner = target
		page = target

	func hold(on: bool) -> void:
		page.dancing = on

	func cut() -> void:
		page.settle()
		hold(false)

	func who() -> String:
		return page.who()

	func start(_paid: Dictionary) -> void:
		page.balloon.take_buttons_away()

	func stamp_at(i: int, n: int) -> Dictionary:
		var room := minf(80.0, 324.0 / n)
		return {"at": page.balloon.global_position + Vector2(170.0 + (i - (n - 1) / 2.0) * room, 142.0),
			"px": 74.0 if n < 2 else minf(68.0, room - 6.0)}

	func push() -> void:
		page.balloon.push()

	func turn(npc: String) -> float:
		page.turn_to(npc)
		return 170.0

	func thank(text: String, _many: bool) -> void:
		page.balloon.thank(text)

	func joy() -> void:
		page.joy()

	func hearts(many: bool) -> void:
		var middle := chest() + Vector2(0.0, -0.06 * page.person_rect().size.y)
		for side: float in [-122.0, 122.0]:
			fx.hearts(1 if many else 3, middle + Vector2(side, 0.0), 44.0)

	func show(entry: Dictionary, _at: Vector2) -> void:
		var kinds: Array[String] = []
		for prize: Dictionary in QuestArt.prizes(entry.rewards, 1 if bool(entry.bone) else 0, 9):
			kinds.append(str(prize.kind))
		page.balloon.hop_prizes(kinds)

	func pause(i: int, n: int) -> float:
		return 640.0 if n < 2 else (maxf(240.0, 400.0 - n * 20.0) if i < n - 1 else 560.0)

	func sources() -> Array[Dictionary]:
		return page.balloon.prize_sources()

	func spread() -> float:
		return 0.5

	func gap() -> float:
		return 210.0

	func road(_before: Dictionary, _dance: MissionDance) -> MissionRoad:
		return page.road

	func box_rect() -> Rect2:
		return page.road.gift_rect()

	func clear_middle() -> void:
		page.clear_middle()

	func speak(npc: String, text: String) -> void:
		var step := MissionDance.of(page)._step()
		if text == "":
			step.clear_voice()
		else:
			step.show_voice(npc, text)

	func news_home(art: Texture2D) -> Rect2:
		return page.news_rect(art)

	func news_landed(art: Texture2D) -> void:
		page.put_news(art)

	## O que você leva sai dos próprios desenhos do balão.
	func give_from(n: int) -> Array[Vector2]:
		return page.balloon.give_points(n)

	func giving() -> void:
		page.balloon.hide_pictures()

	func chest() -> Vector2:
		var rect := page.person_rect()
		return Vector2(rect.get_center().x, rect.end.y - 30.0 - rect.size.y * 0.36)


# --- Os prêmios grandes -----------------------------------------------------------------

## Os prêmios que saltam para o ar, somam e depois voam. Também o que sai da caixinha. Protótipo: `tray` e `.loot`.
class Tray extends Control:
	const CHIP := Vector2(96.0, 112.0)
	const PICTURE := 80.0
	const NEWS := 150.0

	var _anim := HomeAnim.new()
	var _pool: Array[Control] = []
	var _list: Array[Dictionary] = []  # {kind, name, amount, art, chip, x, y, off: Vector2, zoom, fit, alpha}
	var _middle := 180.0
	var _y := 216.0

	func _init() -> void:
		name = "PrizeTray"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_anim)

	func begin(middle: float, y: float) -> void:
		clear()
		_middle = middle
		_y = y

	func clear() -> void:
		for entry: Dictionary in _list:
			_drop(entry)
		_list.clear()

	## Soma com o que já está no ar, ou salta do carimbo para a fila. O ossinho fica na ponta esquerda.
	func add(prizes: Array, from: Vector2) -> void:
		for prize: Dictionary in prizes:
			var old := _find(prize)
			if not old.is_empty():
				old.amount = int(old.amount) + int(prize.amount)
				_label(old)
				_anim.run([old.chip, &"zoom"], 280.0, func(p: float) -> void:
					old.zoom = float(HomeAnim.keys(BUMP_AT, BUMP, p))
					_put(old))
				continue
			var entry := _take(prize)
			if str(prize.kind) == "bone":
				_list.push_front(entry)
			else:
				_list.append(entry)
			_arrange(entry)
			var way := from - Vector2(entry.x, entry.y)
			_anim.run([entry.chip, &"zoom"], 380.0, func(p: float) -> void:
				var at := [0.0, 0.62, 1.0]
				entry.off = HomeAnim.keys(at, [way, Vector2(0.0, -9.0), Vector2.ZERO], p)
				entry.zoom = float(HomeAnim.keys(at, [0.15, 1.16, 1.0], p))
				entry.alpha = float(HomeAnim.keys(at, [0.3, 1.0, 1.0], p))
				_put(entry))

	## Sobem de dentro da caixinha, com o desenho da novidade grande ao lado (ou entre dois prêmios).
	func rise(prizes: Array, news: Texture2D, from: Vector2) -> void:
		clear()
		var shown: Array[Dictionary] = []
		for prize: Dictionary in prizes:
			shown.append(_take(prize))
		if news != null:
			shown.insert(shown.size() / 2, _take({"kind": "news", "name": "", "amount": 0, "icon": news}))
		var widths: Array[float] = []
		var total := 12.0 * maxi(0, shown.size() - 1)
		for entry: Dictionary in shown:
			widths.append(NEWS if str(entry.kind) == "news" else CHIP.x)
			total += widths[-1]
		var x := from.x - total / 2.0
		for i in shown.size():
			var entry := shown[i]
			entry.x = x + widths[i] / 2.0
			entry.y = from.y - (235.0 if str(entry.kind) == "news" else 206.0)
			entry.fit = 1.0
			x += widths[i] + 12.0
			_list.append(entry)
			_label(entry)
			var way := from.x - float(entry.x)
			_anim.run([entry.chip, &"zoom"], 640.0, func(p: float) -> void:
				var at := [0.0, 0.6, 1.0]
				entry.off = HomeAnim.keys(at, [Vector2(way, 190.0), Vector2(way * 0.4, -34.0), Vector2.ZERO], p)
				entry.zoom = float(HomeAnim.keys(at, [0.2, 1.1, 1.0], p))
				entry.alpha = float(HomeAnim.keys(at, [0.0, 1.0, 1.0], p))
				_put(entry), HomeAnim.EASE_OUT, 180.0 + i * 170.0)

	## De onde cada um sai voando: o desenho grande some na hora em que a camada dos voos o leva.
	func sources() -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		for entry: Dictionary in _list:
			var picture := (entry.chip as Control).get_node("Picture") as TextureRect
			var label_off := _hide_pill.bind(entry)
			result.append({"kind": entry.kind, "amount": entry.amount, "art": entry.art, "rect": picture.get_global_rect(),
				"off": _leave.bind(entry), "label_off": label_off})
		return result

	func _find(prize: Dictionary) -> Dictionary:
		for entry: Dictionary in _list:
			if entry.kind == prize.kind and entry.art == prize.icon:
				return entry
		return {}

	func _take(prize: Dictionary) -> Dictionary:
		var chip: Control = null
		for candidate: Control in _pool:
			if not candidate.visible:
				chip = candidate
				break
		if chip == null:
			chip = _build()
			_pool.append(chip)
		var big := str(prize.kind) == "news"
		var px := NEWS if big else PICTURE
		var corner := Vector2((CHIP.x - px) / 2.0, (CHIP.y - px) / 2.0 if big else 0.0)
		for node_name: String in ["Shadow", "Picture"]:
			var node := chip.get_node(node_name) as TextureRect
			node.texture = prize.icon
			node.texture_filter = UiKit.filter_for(prize.icon)
			node.size = Vector2.ONE * px
			node.position = corner + (Vector2(0.0, 5.0) if node_name == "Shadow" else Vector2.ZERO)
			node.visible = true
		chip.visible = true
		var entry := {"kind": str(prize.kind), "amount": int(prize.amount), "art": prize.icon, "chip": chip, "x": 0.0, "y": _y,
			"off": Vector2.ZERO, "zoom": 1.0, "fit": 1.0, "alpha": 1.0}
		_label(entry)
		return entry

	func _build() -> Control:
		var chip := Control.new()
		chip.name = "Prize_%d" % _pool.size()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.size = CHIP
		chip.pivot_offset = CHIP / 2.0
		add_child(chip)
		for node_name: String in ["Shadow", "Picture"]:
			var node := TextureRect.new()
			node.name = node_name
			node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chip.add_child(node)
			if node_name == "Shadow":
				node.self_modulate = Color(0.157, 0.055, 0.008, 0.35)
		var pill := Panel.new()
		pill.name = "Pill"
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color("ffd05a")
		style.border_color = Color("6a3214")
		style.set_border_width_all(2)
		style.set_corner_radius_all(13)
		style.corner_detail = 10
		pill.add_theme_stylebox_override("panel", style)
		chip.add_child(pill)
		HomeUi.text(pill, "", Rect2(0.0, 0.0, 40.0, 26.0), 16, Palette.WOOD_INK, Palette.WOOD_INK, 0, "Count")
		return chip

	## Moeda: o número. Ossinho: "+1 passo". Coisa: "+2" (uma só não leva número).
	func _label(entry: Dictionary) -> void:
		var pill := (entry.chip as Control).get_node("Pill") as Panel
		var amount := int(entry.amount)
		var text := ""
		match str(entry.kind):
			"coin": text = str(amount)
			"bone": text = "+%d" % amount if _list.size() > 3 else "+%d passo%s" % [amount, "s" if amount > 1 else ""]
			"news": text = ""
			_: text = "+%d" % amount if amount > 1 else ""
		pill.visible = text != ""
		var wide := maxf(34.0, ceilf(HomeText.width_of(text, 16)) + 24.0)
		pill.size = Vector2(wide, 26.0)
		pill.position = Vector2((CHIP.x - wide) / 2.0, CHIP.y - 26.0)
		pill.modulate.a = 1.0
		pill.pivot_offset = pill.size / 2.0
		pill.scale = Vector2.ONE
		var label := pill.get_node("Count") as Label
		label.text = text
		label.size = Vector2(wide, 24.0)

	func _arrange(fresh: Dictionary) -> void:
		var room := minf(94.0, 344.0 / _list.size())
		for i in _list.size():
			var entry := _list[i]
			var to := _middle + (i - (_list.size() - 1) / 2.0) * room
			entry.fit = minf(1.0, room / 84.0)
			if entry == fresh:
				entry.x = to
				continue
			_label(entry)
			var from := float(entry.x)
			_anim.run([entry.chip, &"x"], 220.0, func(p: float) -> void:
				entry.x = lerpf(from, to, p)
				_put(entry), HomeAnim.EASE)

	func _put(entry: Dictionary) -> void:
		var chip := entry.chip as Control
		chip.position = Vector2(entry.x, entry.y) + (entry.off as Vector2) - CHIP / 2.0
		chip.scale = Vector2.ONE * float(entry.zoom) * float(entry.fit)
		chip.modulate.a = float(entry.alpha)

	func _hide_pill(entry: Dictionary) -> void:
		var pill := (entry.chip as Control).get_node("Pill") as Panel
		_anim.run(pill, 170.0, func(p: float) -> void:
			pill.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.45, 1.0], [1.0, 0.84, 0.3], p))
			pill.modulate.a = float(HomeAnim.keys([0.0, 0.45, 1.0], [1.0, 1.0, 0.0], p)))

	## A moeda encolhe no lugar (as moedinhas saem dela); os outros somem porque o próprio desenho voa.
	func _leave(entry: Dictionary) -> void:
		var chip := entry.chip as Control
		if str(entry.kind) == "coin":
			_anim.run([chip, &"zoom"], 240.0, func(p: float) -> void:
				entry.zoom = float(HomeAnim.keys([0.0, 0.35, 1.0], [1.0, 1.15, 0.0], p))
				_put(entry), HomeAnim.EASE_OUT, 0.0, _drop.bind(entry))
			return
		(chip.get_node("Picture") as Control).visible = false
		(chip.get_node("Shadow") as Control).visible = false
		_hide_pill(entry)
		_anim.run([chip, &"zoom"], 180.0, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, _drop.bind(entry))

	func _drop(entry: Dictionary) -> void:
		var chip := entry.chip as Control
		for key: Variant in [[chip, &"zoom"], [chip, &"x"], chip.get_node("Pill")]:
			_anim.stop(key)
		chip.visible = false
		for node_name: String in ["Shadow", "Picture"]:
			(chip.get_node(node_name) as TextureRect).texture = null
