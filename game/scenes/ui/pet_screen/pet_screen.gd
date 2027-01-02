extends Control
## Cantinho do Tiro: o quarto (um nó de mundo só, que sobe inteiro) com o comedouro,
## o Tiro, o balão do pedido, os botões da direita (Caderninho e Álbum), a fala, os cuidados com o dedo e a noite.

const MOOD_LOW := 25.0
const MOOD_TEXTS := {"hunger": "Estou com fome!", "happiness": "Quero brincar...", "energy": "Que soninho...", "hygiene": "Preciso de um banho!"}
const STROKE_STEP := 28.0
## Zonas do carinho, em frações do quadro do Tiro (como `back_rect`).
const SPOTS := {
	"head": Rect2(0.22, 0.16, 0.56, 0.20),
	"chin": Rect2(0.30, 0.36, 0.40, 0.14),
	"belly": Rect2(0.18, 0.50, 0.64, 0.26),
}
## Patas do Tiro contadas do pé da tela, a nuvem acima do topo da cabeça (`head_rect`).
const PAWS_ABOVE_BOTTOM := 182.0
const ASK_ABOVE_HEAD := 50.0
const ASK_X := 8.0
## Coluna de botões da direita: distância da borda, topo e passo de um para o outro.
const SIDE_RIGHT := 88.0
const SIDE_TOP := 156.0
const SIDE_STEP := 84.0
const SHADOW_SIZE := Vector2(196, 30)
const NIGHT := Color("4562c4")
## Ciscos de luz parados no quarto: [posição, atraso em segundos].
const MOTES := [[60.0, 250.0, 0.0], [96.0, 330.0, 3.0], [36.0, 380.0, 6.0]]
const MOOD_SECONDS := 3.5
## Descanso entre ele terminar de curtir e o desejo contar.
const WISH_REST := 0.6

var _world: Control
var _skirt: ColorRect
var _glow: Control
var _shadow: TextureRect
var _animator: PetAnimator
var _ask: AskBubble
var _row_clear := false
var _ask_tile := ""
var _away_view: VBoxContainer
var _away_postcard: TextureRect
var _away_name: Label
var _away_time: Label
var _away_walker: AnimatedSprite2D
var _away_body := ""
var _stroke_distance := 0.0
var _holding := false
var _hold_time := 0.0
var _hold_done := false
var _hold_rub := 0.0
var _hold_local := Vector2.ZERO
var _hold_ring: RingProgress
var _last_pet_feedback := -10.0
var _care: PetCareTray
var _mood_bubble: PanelContainer
var _mood_label: Label
var _manual: SideButton
var _album: AlbumButton
var _side: Control
var _side_tween: Tween
var _things: Control
## O compasso do começo (a próxima coisa espera ele terminar de curtir a anterior).
var pace: HomePace
## O Caderninho chega sozinho, depois que a barra de abas já se acomodou.
const SIDE_LATE := 1.6
var _side_late := false
## Comedouro do quarto (nó `MealDay`); a roda de comidas fala com ele.
var feeder: Feeder
var _new_badge: Control
var _night_rect: ColorRect
var _zz: Label
var _motes: Array[Panel] = []
var _corner: PetBackdrop
var _mood_age := 20.0
var _mood_tween: Tween
var _mood_closing := false
var _meal_age := 0.0
var _clock := 0.0
var _wish_done := false
var _wish_rest := 0.0
var _minute := -1
var _knots: Array[Control] = []
var _anim: HomeAnim
## A chegada em andamento (`ArrivalScene`): sem balão do pedido nem fala do Tiro enquanto ela durar.
var arrival: ArrivalScene
## Quanto a noite já caiu (0 = dia, 1 = dormindo).
var night := 0.0:
	set(value):
		night = clampf(value, 0.0, 1.0)
		if _night_rect == null: return
		_night_rect.visible = night > 0.001
		_night_rect.color = Color.WHITE.lerp(NIGHT, 0.8 * night)
## Para onde a noite está indo (0 ou 1).
var _night_goal := -1.0  # -1 = ainda não olhou: o jogo que abre com ele dormindo já começa escuro
## Sobe o quarto e o Tiro (px) enquanto a faixa de comidas está aberta, para a cabeça ficar acima dela.
var lift := 0.0:
	set(value):
		lift = maxf(0.0, value)
		if _world != null: _world.position.y = -lift
var _lift_tween: Tween
## Apenas apresentação: testes/capturas podem forçar a hora, sem tocar no relógio do jogo.
var preview_hour := -1

@onready var _dog_sprite: TextureRect = %DogSprite


func _ready() -> void:
	_world = %World
	_corner = %Corner
	_anim = HomeAnim.new()
	add_child(_anim)
	var decor := CornerDecor.new()
	decor.name = "CornerDecor"
	decor.backdrop = _corner
	decor.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Os enfeites desenhados sobre o cenário antigo não combinam com o quarto ilustrado: ficam escondidos.
	decor.visible = false
	_corner.add_child(decor)
	_build_room_pieces()
	_dog_sprite.gui_input.connect(_on_dog_input)
	_animator = PetAnimator.new()
	_animator.allow_illustrated_puppy = true
	PetAnimator.home = _animator
	add_child(_animator)
	_animator.setup(_dog_sprite)
	pace = HomePace.new()
	pace.screen = self
	pace.animator = _animator
	add_child(pace)
	Events.home_cheered.connect(love_hearts)
	Events.home_eased.connect(_on_eased)
	Events.home_settled.connect(_sync_ask)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree(): _animator.drop_hidden_clips())
	_build_side()
	_care = PetCareTray.new()
	_care.pet_screen = self
	add_child(_care)
	_build_away_view()
	Events.state_changed.connect(_refresh)
	Events.taste_reacted.connect(_on_taste)
	Events.tiro_said.connect(_on_tiro_said)
	Events.photo_taken.connect(_pulse_album_badge)
	Events.photo_sealed.connect(_pulse_album_badge)
	Events.favorite_spot_loved.connect(_on_spot_loved)
	%RefreshTimer.timeout.connect(_refresh)
	resized.connect(_layout_corner)
	_corner.resized.connect(_layout_corner)
	%DogArea.resized.connect(_layout_corner)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			hold_end()
			_care.cancel()
		elif _refresh_stale:
			_refresh()  # o que mudou enquanto a aba estava escondida aparece agora
		sync_hud())
	sync_hud.call_deferred()
	_layout_corner.call_deferred()
	_refresh()


## O que mora no quarto e sobe junto com ele: sombra e brilho sob o Tiro, ciscos, quadro, estante, noite, "z",
## nuvem do pedido e fala.
func _build_room_pieces() -> void:
	_shadow = HomeUi.pic(_world, "nova_sh_dog", Rect2(Vector2.ZERO, SHADOW_SIZE), "DogShadow")
	_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_world.move_child(_shadow, _dog_sprite.get_index())
	_glow = Control.new()
	_glow.name = "DogGlow"
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.draw.connect(_draw_glow)
	_world.add_child(_glow)
	_world.move_child(_glow, _dog_sprite.get_index())
	for mote: Array in MOTES:
		var dot := HomeUi.patch(_world, Rect2(mote[0], mote[1], 5, 5), Color("fff6d8"), 3)
		dot.modulate.a = 0.0
		dot.set_meta("home", Vector2(mote[0], mote[1]))
		dot.set_meta("delay", mote[2])
		_motes.append(dot)
		_world.move_child(dot, _dog_sprite.get_index())
	# Chão que aparece por baixo quando o quarto sobe (a faixa de comidas aberta).
	_skirt = ColorRect.new()
	_skirt.name = "FloorSkirt"
	_skirt.color = Color("c68452")
	_skirt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(_skirt)
	# As coisas que moram no quarto: antes da sombra e do Tiro (ele sempre passa na frente).
	_things = Control.new()
	_things.name = "RoomThings"
	_things.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(_things)
	_world.move_child(_things, _shadow.get_index())
	feeder = Feeder.new()
	_things.add_child(feeder)
	_dog_sprite.set("blockers", [feeder] as Array[Control])
	_night_rect = ColorRect.new()
	_night_rect.name = "Night"
	_night_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_night_rect.material = blend
	_night_rect.hide()
	_world.add_child(_night_rect)
	_zz = HomeUi.text(_world, "z", Rect2(0, 0, 24, 32), 26, Color.WHITE, Color("35407e"), 5, "Zz")
	_zz.pivot_offset = Vector2(12, 16)
	_zz.modulate.a = 0.0
	_ask = AskBubble.new()
	_world.add_child(_ask)
	_ask.button("grow").pressed.connect(func() -> void: GrowthUi.open())
	_ask.button("gift").pressed.connect(func() -> void:
		var item := str(_ask.button("gift").get_meta("item", ""))
		if item != "": GrowthUi.give(item))
	_ask.button("meal").pressed.connect(func() -> void: _care.open_food_menu())
	_ask.button("need").pressed.connect(_answer_need)
	_ask.button("wish").pressed.connect(_answer_wish)
	_ask.button("visit").pressed.connect(_greet_guest)
	_ask.button("walk").pressed.connect(_store_finds)
	_build_mood()


func _build_mood() -> void:
	_mood_bubble = PanelContainer.new()
	_mood_bubble.name = "MoodBubble"
	_mood_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.surface(Color("fff6e4"), 17)
	style.border_color = Color("6a3214")
	style.set_border_width_all(3)
	style.shadow_color = Color(Color("461c04"), 0.3)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 9
	_mood_bubble.add_theme_stylebox_override("panel", style)
	_mood_label = Label.new()
	_mood_label.name = "MoodLabel"
	_mood_label.theme = HomeUi.theme(15, Palette.WOOD_INK)
	_mood_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mood_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mood_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mood_bubble.add_child(_mood_label)
	# O rabinho: duas bolinhas apontando para a cabeça dele.
	var tail := Control.new()
	tail.name = "MoodTail"
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tail.draw.connect(func() -> void:
		var corner := Vector2(tail.size.x - 14.0, tail.size.y)
		for dot: Array in [[Vector2(2, 8), 6.0], [Vector2(12, 19), 4.0]]:
			tail.draw_circle(corner + dot[0], dot[1] + 2.0, Color("6a3214"), true, -1.0, true)
			tail.draw_circle(corner + dot[0], dot[1], Color("fff6e4"), true, -1.0, true))
	_mood_bubble.add_child(tail)
	_mood_bubble.hide()
	_world.add_child(_mood_bubble)


## Botões de tela, fora do mundo (não sobem com o quarto nem escurecem) e acima dele na árvore.
func _build_side() -> void:
	_side = Control.new()
	_side.name = "SideColumn"
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_side)
	_manual = SideButton.new("ManualButton", "Caderninho", "NotebookNewBadge")
	HomeUi.pic(_manual.art, "lado_livro", Rect2(-17.3, -SideButton.ART_H / 2.0, 34.6, SideButton.ART_H), "NotebookArt")
	_manual.pressed.connect(PetNotebook.open)
	_side.add_child(_manual)
	_new_badge = _manual.badge
	_album = AlbumButton.new()
	_side.add_child(_album)


## A ordem é a de quem está à vista: o Caderninho primeiro (o Álbum nunca o empurra).
func _place_side() -> void:
	if _manual == null: return
	var slot := 0
	for button: SideButton in [_manual, _album]:
		button.position = Vector2(size.x - SIDE_RIGHT, SIDE_TOP + SIDE_STEP * slot)
		if button.visible: slot += 1


## Um botão da direita que acabou de ser apresentado chega saltando (na abertura do jogo ele já está lá).
func _show_side_button(button: SideButton, on: bool) -> void:
	if button.visible == on: return
	button.visible = on
	if on and button.has_meta("hidden_once"): button.arrive()
	if not on: button.set_meta("hidden_once", true)


## Os prêmios de uma missão estão no ar embaixo da faixa: a coluna da direita dá licença (`MissionDance`).
func clear_row(on: bool) -> void:
	_row_clear = on
	_show_side(not _food_open())


## A coluna some (sem pegar o dedo) enquanto a roda de comidas está aberta.
func _show_side(on: bool) -> void:
	on = on and not _row_clear
	for button: SideButton in [_manual, _album]:
		button.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	if _side_tween != null:
		_side_tween.kill()
	var alpha := 1.0 if on else 0.0
	if Motion.reduced or not is_inside_tree() or is_equal_approx(_side.modulate.a, alpha):
		_side.modulate.a = alpha
		_side.visible = on
		return
	_side.visible = true
	_side_tween = create_tween()
	_side_tween.tween_property(_side, "modulate:a", alpha, 0.15)
	if not on:
		_side_tween.tween_callback(_side.hide)


func play_growth_feedback(before: Dictionary, after: Dictionary) -> void:
	# O momento ganho é o ícone que voa até o rostinho no alto: o Tiro não fala texto de sistema.
	if int(after.have) <= int(before.have):
		say(str(after.hint), 4.0)


## A chegada do Tiro acontece no próprio quarto, por cima de tudo o que mora nele.
func host_arrival(scene: ArrivalScene) -> void:
	arrival = scene
	scene.pet = self
	_mood_bubble.hide()
	_world.add_child(scene)
	_sync_ask()


func _arriving() -> bool:
	return is_instance_valid(arrival)


## Nesta tela o HUD não recebe mais nada da linha 2 (o que ele precisa está nos botões).
func sync_hud() -> void:
	var shell := get_tree().get_first_node_in_group("main")
	if shell == null: shell = get_parent().get_parent().get_parent()
	if not shell.has_method("set_tab_joined"): return
	shell.call("set_tab_joined", is_visible_in_tree())
	var hud := shell.find_child("TopBar", true, false)
	if is_visible_in_tree() and hud != null and hud.has_method("set_row2_right"):
		hud.call("set_row2_right", null)


## A faixa de comidas abriu ou fechou: o pedido e a fala saem de cima dela.
func food_changed() -> void:
	_show_side(not _food_open())
	if _food_open() and _mood_bubble.visible:
		_mood_bubble.hide()
	_sync_ask()


## ---------- o pedido (um por vez) ----------

## Crescer → presente → comida ou a necessidade mais baixa → desejo → achados do passeio.
func _wanted() -> Dictionary:
	var nothing := {"kind": ""}
	if _arriving() or HomePace.settling() or GameState.dog.sleeping or GameState.walking():
		return nothing
	if GameState.grow_error() == "":  # só quando o botão Crescer! funciona de verdade
		return {"kind": "grow", "icon": load("res://assets/sprites/ui/home/codex_icon_growth.png"), "pill": "Crescer"}
	var gifts := GameState.deliverable_gifts()
	if not gifts.is_empty():
		return {"kind": "gift", "icon": Database.item_icon(gifts[0]), "pill": "Dar", "item": gifts[0]}
	if GameState.walk_result_unseen():  # voltou do passeio: foi para isso que ela o mandou
		return {"kind": "walk", "icon": HomeUi.tex("tab_bag"), "pill": "Ver"}
	var asked := GameState.balloon_wish()
	# A história pede para atender o Tiro: o desejo vem antes da fome, senão ele come e o pedido não anda.
	if asked != "" and GameState.progress.current_main_quest() == "lais_first_wish":
		return _wish_want(asked)
	var meal := (MealUi.asking_period() != "" or (GameState.need_asking("hunger") and not HomePace.given("hunger"))) and _care_open("care_food")
	var low := _lowest_asking()
	if meal:
		return {"kind": "meal", "icon": HomeUi.tex("nova_ic_food"), "tile": "FoodButton"}
	if low != "":
		var art: String = {"hygiene": "nova_ic_bath", "happiness": "nova_ic_play", "energy": "nova_ic_sleep"}[low]
		var tile: String = {"hygiene": "Care_sponge", "happiness": "Care_ball", "energy": "SleepButton"}[low]
		return {"kind": "need", "icon": HomeUi.tex(art), "tile": tile, "need": low}
	if asked != "":
		return _wish_want(asked)
	var guest := _guest()
	if guest != "":
		return {"kind": "visit", "icon": FriendsUi.face(guest), "pill": "Oi!"}
	if GameState.walk_ready():
		return {"kind": "walk", "icon": HomeUi.tex("tab_bag"), "pill": "Guardar" if GameState.walk_baggage_error() == "" else "Ver"}
	return nothing


func _wish_want(wish: String) -> Dictionary:
	return {"kind": "wish", "icon": WishUi.icon(wish), "pill": "Ir" if WishUi.needs_trip(GameState.wish_now()) else ""}


## O botão do cuidado que ele está pedindo agora ("" = nenhum).
func asking_tile() -> String:
	return str(_wanted().get("tile", ""))


func _care_open(feature: String) -> bool:
	return GameState.progress.feature_unlocked(feature)


## A necessidade pedindo mais baixa, só entre os cuidados já liberados.
func _lowest_asking() -> String:
	var now := GameState.now()
	var result := ""
	var lowest := 1000.0
	for entry: Array in [["hunger", "care_food"], ["hygiene", "care_bath"], ["happiness", "care_play"], ["energy", "care_sleep"]]:
		var need := str(entry[0])
		if not GameState.need_asking(need) or HomePace.given(need) or not _care_open(str(entry[1])): continue
		var value := GameState.dog.get_need(need, now)
		if value < lowest:
			lowest = value
			result = need
	return result


func _sync_ask() -> void:
	if _ask == null or _care == null: return
	var want := _wanted()
	var busy := _food_open() or bool(_care.get("_flying")) or lift > 0.5 or _mood_bubble.visible  # (o prato ainda está voando até ele)
	# A lição já aponta o botão com a mãozinha (e a faixa diz o quê): o balão não repete o mesmo pedido.
	var pointed: bool = HomePace.first_days() and str(want.get("tile", "")) != "" and str(_care.get("_guided")) == str(want.tile)
	var kind := "" if busy or pointed else str(want.kind)
	if kind == "gift": _ask.button("gift").set_meta("item", want.item)
	if kind == "need": _ask.button("need").set_meta("need", want.need)
	_ask.ask(kind, want.get("icon"), str(want.get("pill", "")))
	_ask_tile = str(want.get("tile", ""))
	_care.set_asking(_ask_tile)
	if str(want.kind) != "wish" and _care.get("_pointed_item") == "wish": _care.clear_pointer()


func _answer_need() -> void:
	match str(_ask.button("need").get_meta("need", "")):
		"hygiene": _care.choose_care("sponge")
		"happiness": _care.choose_care("ball")
		"energy": _care.toggle_sleep()


func _store_finds() -> void:
	if GameState.walk_result_unseen():
		Events.walk_result_requested.emit()
	elif GameState.walk_baggage_error() == "":
		GameState.claim_walk_baggage()
	else:
		var at := Database.place_with_panel("walks")
		Events.world_requested.emit(str(at[0]), str(at[1]))


## O amigo que veio visitar e ainda não foi recebido ("" = ninguém). Na Casa do Mapa é a mesma visita.
func _guest() -> String:
	for id: String in Database.friends.friends:
		if bool(GameState.friend_state.entry(id).visit_pending):
			return id
	return ""


## Recebe a visita: o presente voa e ele conta quem veio. Sem espaço, o amigo espera.
func _greet_guest() -> void:
	var id := _guest()
	if id == "": return
	var reason := GameState.collect_friend_visit(id)
	if reason != "":
		Events.toast_requested.emit(reason)
		return
	var def := GameState.friend_def(id)
	say("%s %s veio brincar!" % [str(def.get("article", "o")).to_upper(), str(def.name)])
	love_hearts()


## Toque no desejo: resolve aqui mesmo ou leva aonde se resolve. Quem atende é `_watch_wish`, sem cartão.
func _answer_wish() -> void:
	_care.clear_pointer()
	var id := GameState.balloon_wish()
	if id == "": return
	WeekTutorial.note_wish()
	var def := GameState.wish_now()
	if str(def.type) != "action":
		var item := str(def.item)
		var target := {} if item != "" and GameState.wish_wants_item(item) else WishUi.go_target(def)
		if target.is_empty():
			if not _food_open(): _care.open_food_menu()
			if item != "": _care.item_node(item)  # a roda para no prato que ele quer
		else:
			Places.go(target)
		return
	if GameState.wish_error() == "": return  # já fez: conta sozinho assim que ele terminar de curtir
	match id:
		"pet":
			say(str(def.name) + "!")
			_care.show_pat()
		"play": _care.choose_care("ball")
		"bath", "shampoo": _care.choose_care("sponge")
		"brush": _care.auto_brush()
		"meal": _care.open_food_menu()
		_: Places.go(WishUi.go_target(def))


## Fez o que ele queria: assim que ele termina de curtir, o desejo conta e ele solta corações. Feito fora daqui
## (passeio, aula, montinho), conta ao voltar para esta tela.
func _watch_wish(delta: float) -> void:
	if not _wish_done: return
	if GameState.dog.sleeping or GameState.walking() or _holding or _arriving() or _food_open() or _covered() or PetAnimator.home_caring():
		_wish_rest = 0.0
		return
	_wish_rest += delta
	if _wish_rest < WISH_REST: return
	_wish_rest = 0.0
	_wish_done = false
	if _wish_ready() and GameState.fulfill_wish() == "":
		love_hearts()


func _wish_ready() -> bool:
	return GameState.fulfillable_wish_count() > 0 and str(GameState.wish_now().type) == "action"


## Um cartão, uma folha ou um minijogo está por cima do quarto?
func _covered() -> bool:
	if FramePanel.current() != null or NotebookScreen.current() != null or MarketStall.current() != null or PurchaseCard.current() != null or BuyBalloon.current() != null or PlayBox.current() != null or WalkBox.current() != null or BagPage.overlay() != null: return true
	var shell := get_tree().root.get_node_or_null("Main")
	return shell != null and shell.has_method("card_waiting") and (bool(shell.call("card_waiting")) or bool(shell.call("minigame_running")) \
		or bool(shell.get_node("Sheet").call("is_open")))


## ---------- onde cada coisa fica ----------

func _place_mood() -> void:
	if _mood_bubble == null or _mood_label.text == "": return
	var font := _mood_label.get_theme_font("font")
	var px := _mood_label.get_theme_font_size("font_size")
	var wide := clampf(font.get_string_size(_mood_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 4.0, 40.0, 150.0)
	# A altura é contada aqui: um texto com quebra automática pediria uma altura enorme antes de saber a largura.
	_mood_label.clip_text = true
	var text_height := font.get_multiline_string_size(_mood_label.text, HORIZONTAL_ALIGNMENT_CENTER, wide, px).y
	# O Label soma o espaço entre linhas; sem ele (e 2 px de folga) a última linha fica escondida.
	var lines := maxi(1, roundi(text_height / font.get_height(px)))
	_mood_label.custom_minimum_size = Vector2(wide, text_height + _mood_label.get_theme_constant("line_spacing") * (lines - 1) + 2.0)
	_mood_bubble.size = _mood_bubble.get_combined_minimum_size()
	_mood_bubble.pivot_offset = Vector2(_mood_bubble.size.x - 14.0, _mood_bubble.size.y)
	# A fala termina logo acima da cabeça (as bolinhas do rabinho descem até ela).
	_mood_bubble.position = Vector2(ASK_X, maxf(head_top() - _world.global_position.y - lift - 4.0 - _mood_bubble.size.y, 4.0))
	(_mood_bubble.get_node("MoodTail") as Control).queue_redraw()


## Topo da nuvem no mundo (sem a subida do quarto).
func _cloud_top() -> float:
	var above := ASK_ABOVE_HEAD
	if GameState.growth.phase not in ["newborn", "puppy"] and DogArt.home_clips().is_empty():
		above += 62.0  # o Tiro em pixel tem as orelhas mais altas que o filhote ilustrado
	return head_rect().position.y - _world.global_position.y - above


func _layout_corner() -> void:
	if not is_instance_valid(_manual): return
	_world.position = Vector2(0.0, -lift)
	_dog_sprite.custom_minimum_size = Vector2(336, 284) * PetBackdrop.ZOOM
	_dog_sprite.size = _dog_sprite.custom_minimum_size
	var feet := _corner.pet_feet()
	_dog_sprite.position = feet - _dog_sprite.size * Vector2(0.5, 0.81)
	var paws := size.y - PAWS_ABOVE_BOTTOM - PetBackdrop.tab_extra(size.x)
	_shadow.position = Vector2(size.x * 0.5 - SHADOW_SIZE.x * 0.5, paws - 19.0)
	_shadow.size = SHADOW_SIZE
	_glow.position = Vector2.ZERO
	_glow.size = size
	feeder.place(_corner.scene_rect())
	_place_side()
	_skirt.position = Vector2(0.0, size.y)
	_skirt.size = Vector2(size.x, 320.0)
	_night_rect.position = Vector2(0.0, -4.0)
	_night_rect.size = size + Vector2(0.0, 328.0)
	_zz.position = Vector2(size.x * 0.5 + 56.0, paws - 190.0)
	_zz.set_meta("home", _zz.position)
	_ask.position = Vector2(ASK_X, _cloud_top())
	%Stars.position = _corner.scene_rect().position + Vector2(34, 58)
	%Stars.size = Vector2(64, 64)
	_place_mood()


## Onde ficam as patinhas e o topo da cabeça, em coordenadas da tela e sem a subida do quarto.
func paws_y() -> float:
	return global_position.y + size.y - PAWS_ABOVE_BOTTOM - PetBackdrop.tab_extra(size.x)


func head_top() -> float:
	return head_rect().position.y + lift


## A roda (de comidas ou do banho) está aberta? (quem sabe é a bandeja)
func _food_open() -> bool:
	return _care != null and _care.has_method("wheel_open") and bool(_care.call("wheel_open"))


## Mudou algo enquanto a aba estava escondida: a tela se atualiza ao reaparecer (não reconstrói nada às escondidas).
var _refresh_stale := false


func _refresh() -> void:
	var perf := PerfRecorder.begin()
	if not is_visible_in_tree():
		_refresh_stale = true
		PerfRecorder.end("pet.refresh", perf)
		return
	_refresh_stale = false
	_refresh_inner()
	PerfRecorder.end("pet.refresh", perf)


func _refresh_inner() -> void:
	_refresh_away_look()
	if not is_instance_valid(_care): return
	var dog := GameState.dog
	var now := GameState.now()
	var away := GameState.walking()
	_dog_sprite.visible = not away
	_shadow.visible = not away
	_glow.queue_redraw()
	_away_view.visible = away
	_care.refresh()
	if away:
		var walk_id := str(GameState.walk_state.current.id)
		_away_postcard.texture = WalkResult.postcard_texture(GameState.walk_postcard(walk_id))
		_away_name.text = str(GameState.walk_def(walk_id).get("name", ""))
		# Placa com a largura do nome (+ margens, minimo 180), centrada sob o postal.
		var plaque := _away_view.get_node_or_null("AwayPlaque") as Control
		if plaque != null:
			plaque.custom_minimum_size.x = clampf(ItemUi._text_w(_away_name.text, 18) + 56.0, 180.0, 256.0)
		_away_time.text = TimeText.short(GameState.walk_remaining())
	if dog.sleeping and _mood_bubble.visible: _mood_bubble.hide()
	_wish_done = _wish_ready()
	_sync_ask()
	_new_badge.visible = PetNotebook.has_new()
	var later := HomePace.holding() or _side_late  # só segura o que ainda não chegou
	_show_side_button(_manual, GameState.progress.feature_unlocked("tab_map") and (_manual.visible or not later))  # no começo a direita fica limpa
	_show_side_button(_album, AlbumScreen.available() and (_album.visible or not later))
	if _album.visible: _album.sync()
	_place_side()
	feeder.sync()
	_animator.set_sleeping(dog.sleeping, _night_goal < 0.0)
	_animator.set_sad(dog.get_need(dog.lowest_need(now), now) < MOOD_LOW)
	_sync_night(dog.sleeping)
	_update_light()


## Ele terminou de curtir: agora sim o próximo botão chega. O que mora na direita vem por último.
func _on_eased() -> void:
	if not is_visible_in_tree():
		_refresh_stale = true
		return
	_side_late = not _manual.visible and GameState.progress.feature_unlocked("tab_map")
	if _side_late:
		get_tree().create_timer(SIDE_LATE).timeout.connect(func() -> void:
			_side_late = false
			_refresh())
	_refresh()


func _sync_night(sleeping: bool) -> void:
	var goal := 1.0 if sleeping else 0.0
	if _night_goal < 0.0 or not is_inside_tree() or not is_visible_in_tree():
		_anim.stop([get_instance_id(), ^"night"])
		night = goal
	elif goal != _night_goal or (absf(night - goal) > 0.001 and not _anim.busy([get_instance_id(), ^"night"])):
		_anim.to(self, ^"night", goal, 1400)  # substitui a que estiver no meio do caminho, sem salto
	_night_goal = goal
	if not sleeping: _zz.modulate.a = 0.0


## O que ele diz agora (só quando tocado).
func _mood_text() -> String:
	var dog := GameState.dog
	var now := GameState.now()
	if GameState.walking(): return GameState.away_text()
	if dog.sleeping: return "Zzz... %s está dormindo" % dog.name
	var need := dog.lowest_need(now)
	if dog.get_need(need, now) < MOOD_LOW:
		return str(MOOD_TEXTS.get(need, ""))
	return "%s está feliz da vida!" % dog.name


## Fala curta no lugar da nuvem, por alguns segundos.
func say(text: String, seconds: float = MOOD_SECONDS) -> void:
	_mood_label.text = text
	_show_mood(seconds)


## Toque nele com a janela de comida aberta e o período já ✓: "Já almocei!" / "Já jantei!" ("" = não é o caso).
func _fed_line() -> String:
	return MealUi.fed_text()


## Balão do Tiro: o que ele fez ou sentiu. Fora da tela (outra aba, dormindo, passeio) não mostra; o diário guarda.
func _on_tiro_said(text: String) -> void:
	if text == "" or not is_visible_in_tree() or GameState.dog.sleeping and not text.begins_with("Hora da soneca"): return
	if GameState.walking(): return
	say(text)


## Foto nova: o selo do Álbum dá um pulinho (sem aviso de texto).
func _pulse_album_badge(_id: String) -> void:
	_refresh.call_deferred()
	(func() -> void:
		var badge: Control = _album.badge if _album != null else null
		if badge != null and badge.is_visible_in_tree() and not Motion.reduced:
			badge.pivot_offset = badge.size / 2.0
			var tween := badge.create_tween().set_loops(2)
			tween.tween_property(badge, "scale", Vector2(1.4, 1.4), 0.12)
			tween.tween_property(badge, "scale", Vector2.ONE, 0.14)).call_deferred()


func _show_mood(seconds: float = MOOD_SECONDS) -> void:
	if _food_open() or _arriving(): return
	if lift > 0.5: return  # com a faixa de comidas aberta a fala espera
	_mood_age = MOOD_SECONDS - seconds
	if _mood_tween and _mood_tween.is_valid(): _mood_tween.kill()
	_mood_closing = false
	_mood_bubble.show()
	_place_mood()
	_sync_ask()
	_mood_tween = Motion.pop_in(_mood_bubble)


func _hide_mood() -> void:
	_mood_closing = true
	if _mood_tween and _mood_tween.is_valid(): _mood_tween.kill()
	_mood_tween = Motion.pop_out(_mood_bubble, false)
	var gone := func() -> void:
		_mood_bubble.hide()
		_mood_closing = false
		_sync_ask()
	if Motion.reduced:
		gone.call()
	else:
		_mood_tween.chain().tween_callback(gone)


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	hold_tick(delta)
	_watch_wish(delta)
	_clock += delta
	if GameState.tiro_animated() and not Motion.reduced: _glow.queue_redraw()
	_mood_age += delta
	if _ask.kind == "meal":
		_meal_age += delta
		if _meal_age >= 4.0:
			_meal_age = 0.0
			_animator.scrub()  # abana o rabo (só se estiver parado)
	if _mood_age >= MOOD_SECONDS and _mood_bubble.visible and not _mood_closing: _hide_mood()
	_breathe_room()


## Ciscos de luz e o "z" do sono.
func _breathe_room() -> void:
	var sleeping := GameState.dog.sleeping
	for mote: Panel in _motes:
		if Motion.reduced or sleeping:
			mote.modulate.a = 0.0
			continue
		var p := fmod(_clock + float(mote.get_meta("delay")), 9.0) / 9.0
		mote.position = (mote.get_meta("home") as Vector2) + Vector2(26.0 * p, lerpf(30.0, -60.0, p))
		mote.modulate.a = float(HomeAnim.keys([0.0, 0.3, 0.7, 1.0], [0.0, 0.75, 0.6, 0.0], p))
	if not sleeping or night < 0.99 or GameState.walking():
		_zz.modulate.a = 0.0
		return
	if Motion.reduced:
		_zz.modulate.a = 1.0
		return
	var p := fmod(_clock, 2.6) / 2.6
	_zz.position = (_zz.get_meta("home") as Vector2) + Vector2(26.0 * p, lerpf(10.0, -46.0, p))
	_zz.scale = Vector2.ONE * lerpf(0.6, 1.15, p)
	_zz.modulate.a = float(HomeAnim.keys([0.0, 0.4, 1.0], [0.0, 1.0, 0.0], p, HomeAnim.EASE_IN_OUT))


func _update_light() -> void:
	var local := Time.get_datetime_dict_from_system()
	var minute := int(local.hour) * 60 + int(local.minute)
	var hour := preview_hour if preview_hour >= 0 else int(local.hour)
	if minute != _minute or %Corner.get_meta("hour", -1) != hour:
		_minute = minute
		%Corner.set_meta("hour", hour)
		%Corner.modulate = Palette.PET_SUNSET if hour >= 17 and hour < 19 else (Palette.PET_NIGHT if hour >= 19 or hour < 6 else Palette.PET_DAY)
		_things.modulate = %Corner.modulate
		%Stars.visible = hour >= 19 or hour < 6


## A cabeça ocupa cerca de 40% do canvas, descontando a margem transparente acima das orelhas.
func dog_rect() -> Rect2:
	return _dog_sprite.get_global_rect()


func head_rect() -> Rect2:
	var rect := dog_rect()
	return Rect2(rect.position + rect.size * Vector2(0.22, 0.16), rect.size * Vector2(0.56, 0.44))


## As costas: faixa do corpo logo abaixo da cabeça.
func back_rect() -> Rect2:
	var rect := dog_rect()
	return Rect2(rect.position + rect.size * Vector2(0.18, 0.42), rect.size * Vector2(0.64, 0.34))


## Nós no pelo (um por ~200 px de escovada); só aparecem quando a escovada vai render.
func brush_stroke() -> void:
	_animator.scrub()
	if not _knots.is_empty() or GameState.brush_error() != "": return
	var back := back_rect()
	for i in 3:
		var knot := Panel.new()
		knot.name = "BrushKnot"
		knot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Palette.INK_SOFT
		style.border_color = Palette.PAPER
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		knot.add_theme_stylebox_override("panel", style)
		knot.size = Vector2(16, 16)
		add_child(knot)
		knot.global_position = back.position + back.size * Vector2(0.2 + 0.3 * i, 0.3 + 0.2 * (i % 2))
		_knots.append(knot)


func brush_knot_off(at: Vector2) -> void:
	if _knots.is_empty(): return
	var knot: Control = _knots.pop_front()
	var tween := create_tween().set_parallel()
	var seconds := 0.0 if Motion.reduced else Motion.FLOAT
	tween.tween_property(knot, "global_position:y", at.y - 40, seconds)
	tween.tween_property(knot, "modulate:a", 0.0, seconds)
	tween.chain().tween_callback(knot.queue_free)


func brush_cleanup() -> void:
	for knot: Control in _knots:
		knot.queue_free()
	_knots.clear()


func _on_taste(_item: String, reaction: String) -> void:
	if not is_visible_in_tree(): return
	var texts := {"loved": "Amou!", "liked": "Gostou!", "odd": "Hmm...", "grimace": "Eca!"}
	Motion.float_text(self, head_rect().get_center() - global_position - Vector2(24, 40), str(texts.get(reaction, "")), Palette.HONEY)
	if reaction == "loved":
		love_hearts()


## Três coraçõezinhos sobem da cabeça (comida amada, presente entregue).
func love_hearts() -> void:
	for i in 3:
		var heart := UiKit.icon(UiKit.ui_icon("heart"), 16)
		heart.name = "LoveHeart"
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heart.z_as_relative = false
		heart.z_index = Motion.WORLD_FX_Z
		add_child(heart)
		heart.global_position = head_rect().get_center() + Vector2((i - 1) * 24, -30)
		var tween := heart.create_tween().set_parallel()
		var seconds := 0.0 if Motion.reduced else Motion.FLOAT
		tween.tween_property(heart, "position:y", heart.position.y - 48, seconds)
		tween.tween_property(heart, "modulate:a", 0.0, seconds)
		tween.chain().tween_callback(heart.queue_free)


## Presente entregue: abana o rabo e solta corações.
func gift_reaction() -> void:
	if not is_visible_in_tree(): return
	_animator.scrub()
	love_hearts()


func food_effects(id: String) -> void:
	var row := UiKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for chip in UiKit.effect_chip_list(Database.items[id].feed): row.add_child(chip)
	add_child(row)
	row.global_position = head_rect().get_center() - Vector2(36, 0)
	var tween := create_tween().set_parallel()
	var seconds := 0.0 if Motion.reduced else Motion.FLOAT
	tween.tween_property(row, "position:y", row.position.y - 60, seconds)
	tween.tween_property(row, "modulate:a", 0.0, seconds)
	tween.chain().tween_callback(row.queue_free)


func care_bubbles(at: Vector2) -> void:
	for i in 4:
		var bubble := Panel.new()
		bubble.name = "SoapBubble"
		bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Palette.PAPER
		style.border_color = Palette.SKY
		style.set_border_width_all(1)
		style.set_corner_radius_all(12)
		bubble.add_theme_stylebox_override("panel", style)
		bubble.size = Vector2.ONE * (10 + i * 3)
		add_child(bubble)
		bubble.global_position = at + Vector2((i - 2) * 18, i * 4)
		var tween := create_tween().set_parallel()
		var seconds := 0.0 if Motion.reduced else Motion.FLOAT
		tween.tween_property(bubble, "position:y", bubble.position.y - 80, seconds)
		tween.tween_property(bubble, "modulate:a", 0.0, seconds)
		tween.chain().tween_callback(bubble.queue_free)


func throw_ball() -> void:
	var ball := UiKit.icon(UiKit.ui_icon("action_play"), 48)
	ball.name = "ThrownBall"
	add_child(ball)
	var origin := _care.item_center("ball") - global_position
	var target := dog_rect().get_center() - global_position
	ball.position = origin
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		ball.position = origin.lerp(target, t) + Vector2(0, -140.0 * sin(PI * t)), 0.0, 1.0, 0.0 if Motion.reduced else Motion.SLIDE)
	tween.tween_callback(ball.queue_free)


## Brilho do "Tiro animado" em volta dele.
func _draw_glow() -> void:
	if GameState.walking() or not GameState.tiro_animated(): return
	var feet := _dog_sprite.position + Vector2(_dog_sprite.size.x / 2.0, _dog_sprite.size.y * 0.81)
	var glow := Palette.HONEY
	glow.a = 0.12 if Motion.reduced else 0.12 + 0.035 * sin(_clock * 2.0)
	for offset in [Vector2(-0.15, -0.65), Vector2(0.85, -0.8), Vector2(1.1, -0.35)]:
		var point: Vector2 = feet + Vector2(offset.x - 0.5, offset.y) * _dog_sprite.size
		_glow.draw_circle(point, 7.0, glow, true, -1.0, true)
		_glow.draw_line(point - Vector2(0, 4), point + Vector2(0, 4), Palette.HONEY, 1.0, true)
		_glow.draw_line(point - Vector2(4, 0), point + Vector2(4, 0), Palette.HONEY, 1.0, true)


const AWAY_FRAME_SCALE := 0.22        # escala do NinePatch `map_frame` em volta do postal
const AWAY_PAD := Vector4i(28, 32, 28, 22)  # madeira + folga até o postal (esq, topo, dir, base)


## Durante o passeio: no lugar do Tiro grande, o postal com o Tiro do mapa andando (2x), nome e tempo.
func _build_away_view() -> void:
	_away_view = UiKit.vbox(6)
	_away_view.name = "AwayView"
	_away_view.visible = false
	_away_view.alignment = BoxContainer.ALIGNMENT_CENTER
	var stage := Control.new()
	stage.name = "AwayStage"
	# O postal tem 128x80: no dobro exato (256x160) o pixel fica nítido e sem distorção.
	stage.custom_minimum_size = Vector2(256, 160)
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_away_postcard = TextureRect.new()
	_away_postcard.name = "AwayPostcard"
	_away_postcard.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_away_postcard.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_away_postcard.stretch_mode = TextureRect.STRETCH_SCALE
	_away_postcard.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_away_postcard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_away_postcard)
	var walker := AnimatedSprite2D.new()
	_away_walker = walker
	walker.name = "AwayTiro"
	walker.scale = Vector2(2, 2)
	walker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	walker.position = Vector2(-40, 92)
	stage.add_child(walker)
	_refresh_away_look()
	var stroll := walker.create_tween().set_loops()
	stroll.tween_property(walker, "position:x", 296.0, 5.0).from(-40.0)
	# Moldura de madeira ilustrada (a do seletor de mundos) em volta do postal, como um quadro/cartão-postal.
	var frame := Control.new()
	frame.name = "AwayFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var art := NinePatchRect.new()
	art.name = "Frame"
	art.texture = load(HomeUi.DIR + "map_frame.png") as Texture2D
	art.patch_margin_left = 190
	art.patch_margin_top = 210
	art.patch_margin_right = 190
	art.patch_margin_bottom = 200
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.scale = Vector2.ONE * AWAY_FRAME_SCALE
	frame.add_child(art)
	var inner := MarginContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("margin_left", AWAY_PAD.x)
	inner.add_theme_constant_override("margin_top", AWAY_PAD.y)
	inner.add_theme_constant_override("margin_right", AWAY_PAD.x)
	inner.add_theme_constant_override("margin_bottom", AWAY_PAD.w)
	inner.add_child(stage)
	frame.add_child(inner)
	frame.custom_minimum_size = Vector2(256 + AWAY_PAD.x * 2, 160 + AWAY_PAD.y + AWAY_PAD.w)
	art.size = frame.custom_minimum_size / AWAY_FRAME_SCALE
	# O postal inteiro é o botão dos Passeios (lá mora o "Chamar de volta").
	var open := Button.new()
	open.name = "AwayOpen"
	open.focus_mode = Control.FOCUS_NONE
	for style: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		open.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	open.set_anchors_preset(Control.PRESET_FULL_RECT)
	open.pressed.connect(func() -> void:
		var at := Database.place_with_panel("walks")
		Places.open(str(at[0]), str(at[1])))
	frame.add_child(open)
	_away_view.add_child(frame)
	# Placa de madeira com o nome do caminho e, por cima dela, a pílula creme com o relógio e o tempo.
	var plaque := Control.new()
	plaque.name = "AwayPlaque"
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var plaque_art := StationWood.backing("board", 70, 60)
	plaque.add_child(plaque_art)
	StepCardUi.stretch(plaque_art)
	var plaque_box := UiKit.vbox(2)
	plaque_box.alignment = BoxContainer.ALIGNMENT_CENTER
	plaque_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_child(plaque_box)
	StepCardUi.stretch(plaque_box)
	plaque_box.offset_top = 4.0
	plaque_box.offset_bottom = -6.0
	_away_name = StationWood.text("", 18, Palette.WOOD_CREAM, 3)
	_away_name.name = "AwayName"
	_away_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_away_name.clip_text = true
	plaque_box.add_child(_away_name)
	plaque.custom_minimum_size = Vector2(256, 46)
	var pill := StationWood.time_pill("", "AwayTimePill")
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_away_time = (pill.get_child(0) as Control).get_child(1) as Label
	_away_time.name = "AwayTime"
	_away_view.add_child(plaque)
	_away_view.add_child(pill)
	# Folga em cima: o postal fica todo abaixo dos botões da direita.
	var away_lift := Control.new()
	away_lift.name = "AwayLift"
	away_lift.custom_minimum_size.y = 172.0
	away_lift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_away_view.add_child(away_lift)
	_away_view.move_child(away_lift, 0)
	%DogArea.add_child(_away_view)


func _refresh_away_look() -> void:
	if _away_walker == null: return
	var look := GameState.dog_look()
	if _away_body != DogArt.front():
		_away_body = DogArt.front()
		var frames := SpriteFrames.new()
		frames.add_animation("walk")
		frames.set_animation_speed("walk", 8.0)
		if look.body == "puppy" or not DogArt.home_clips().is_empty():
			var picture: Texture2D = load(DogArt.front())
			frames.add_frame("walk", picture)
			_away_walker.scale = Vector2.ONE * (108.0 / picture.get_height())
		else:
			_away_walker.scale = Vector2(2, 2)
			var index := 0
			while ResourceLoader.exists("%swalk/east/frame_%02d.png" % [look.dir_world, index]):
				frames.add_frame("walk", load("%swalk/east/frame_%02d.png" % [look.dir_world, index]))
				index += 1
		_away_walker.sprite_frames = frames
		_away_walker.play("walk")
	DogLook.tint(_away_walker)


## Segurar o dedo no Tiro (1,2 s, com anel) ou esfregar sem parar = UM carinho por gesto. Um toque curto só
## faz festa. Onde o dedo está (cabeça, queixo, barriga) decide se é o lugar favorito dele.
func _on_dog_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if not button.pressed:
			hold_end()
			return
		if GameState.walking() or _care.get("_pressed") != "":
			return
		if GameState.dog.sleeping:
			GameState.set_sleeping(false)  # tocar nele acorda, como o botão
			return
		var fed := _fed_line()
		say(fed if fed != "" else _mood_text(), 3.0 if fed != "" else MOOD_SECONDS)
		hold_begin(button.position)
	elif motion != null and _holding and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		hold_move(motion.position, motion.relative.length())


func hold_begin(local: Vector2) -> void:
	_holding = true
	_hold_time = 0.0
	_hold_done = false
	_hold_rub = 0.0
	_stroke_distance = 0.0
	_hold_local = local
	_animator.stroke(&"head" if local.y / maxf(_dog_sprite.size.y, 1.0) < 0.5 else &"belly", 0.5)
	if _hold_ring == null:
		_hold_ring = RingProgress.new()
		_hold_ring.name = "HoldRing"
		_hold_ring.custom_minimum_size = Vector2(40, 40)
		_hold_ring.size = Vector2(40, 40)
		_hold_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hold_ring.z_as_relative = false
		_hold_ring.z_index = Motion.WORLD_FX_Z
		add_child(_hold_ring)
	_hold_ring.progress = 0.0
	_hold_ring.show()
	_place_hold_ring()


func hold_move(local: Vector2, length: float) -> void:
	if not _holding: return
	_hold_local = local
	_hold_rub += length
	_stroke_distance += length
	if _stroke_distance >= STROKE_STEP:
		_stroke_distance = 0.0
		var y := local.y / maxf(_dog_sprite.size.y, 1.0)
		_animator.stroke(&"head" if y < 0.5 else (&"belly" if y < 0.76 else &"paw"), 0.2)
	_place_hold_ring()
	if not _hold_done and _hold_rub >= float(Database.growth.gestures.rub_distance):
		_hold_reward()


func hold_tick(delta: float) -> void:
	if not _holding: return
	if GameState.dog.sleeping or GameState.walking():
		hold_end()
		return
	var y := _hold_local.y / maxf(_dog_sprite.size.y, 1.0)
	if y >= 0.5 and y < 0.76:
		_animator.stroke(&"belly", 0.0)
	if _hold_done: return
	_hold_time += delta
	var seconds := float(Database.growth.gestures.hold_seconds)
	_hold_ring.progress = minf(_hold_time / seconds, 1.0)
	if _hold_time >= seconds:
		_hold_reward()


func hold_end() -> void:
	if _holding: _animator.end_stroke()
	_holding = false
	_hold_done = false
	if _hold_ring != null: _hold_ring.hide()


func _hold_reward() -> void:
	_hold_done = true
	_hold_ring.progress = 1.0
	var spot := spot_at(_hold_local)
	var before := GameState.pet_growth_info()
	var gained := GameState.pet(spot)
	var after := GameState.pet_growth_info()
	var earned := int(after.have) - int(before.have)
	var now := Time.get_ticks_msec() / 1000.0
	if earned > 0 or now - _last_pet_feedback >= 5.0:
		_last_pet_feedback = now
		if earned <= 0:
			say(str(after.hint), 4.0)
	if gained > 0:
		_float_text("+carinho", _dog_sprite.global_position + _hold_local)


func _place_hold_ring() -> void:
	if _hold_ring != null:
		_hold_ring.position = _dog_sprite.global_position - global_position + _hold_local - Vector2(20, 76)


func spot_rect(spot: String) -> Rect2:
	var rect := dog_rect()
	var part: Rect2 = SPOTS[spot]
	return Rect2(rect.position + rect.size * part.position, rect.size * part.size)


## Zona sob o ponto (local ao sprite do Tiro); "" fora das três (patas, orelhas).
func spot_at(local: Vector2) -> String:
	var global_point := dog_rect().position + local
	for spot: String in SPOTS:
		if spot_rect(spot).has_point(global_point): return spot
	return ""


## O Tiro rola de barriga para cima e solta corações no lugar favorito.
func _on_spot_loved(_zone: String, _first: bool) -> void:
	if not is_visible_in_tree(): return
	_animator.love()
	_on_taste("", "loved")


func _float_text(text: String, at: Vector2) -> void:
	Motion.float_text(self, at - global_position - Vector2(30, 30), text, Palette.HONEY)


## Sobe (ou desce) o quarto e o Tiro juntos até `amount` px; com Menos animação é na hora.
func set_lift(amount: float) -> void:
	if amount > 0.5 and _mood_bubble != null:
		_mood_bubble.hide()
	_sync_ask.call_deferred()
	if _lift_tween != null:
		_lift_tween.kill()
	if Motion.reduced or not is_inside_tree() or absf(amount - lift) < 0.5:
		lift = amount
		return
	_lift_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lift_tween.tween_property(self, "lift", amount, Motion.CAMERA)
