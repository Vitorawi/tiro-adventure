class_name AlbumTutorial
extends TutorialGuide
## Tutorial da foto da chegada (Fotos do Tiro, etapa 09). A Laís ensina com a carta `h_arrival` em duas partes:
## 1 (passo `lais_photo`, depois dos canteiros): Abrir (Comum), Tentar a sorte grátis (Brilhante), inclinar, versão e varal;
## 2 (quando o jogador já tem os materiais de Melhorar, `GameState.album_more_ready`): Melhorar de presente (Rara).
## Os resultados forçados são do motor (`GameState._tutorial_level`); aqui só véu, balão e passos salvos.
##
## O véu são quatro retângulos em volta do alvo (só o buraco recebe o toque; o resto é consumido). Nós: `TutorialVeil`
## (`Veil_T/B/L/R`), `TutorialHighlight`, `TutorialBalloon` (retrato + fala da Laís), `TutorialArrow`, `TutorialHand`,
## `TutorialStamp` ("Grátis"/"Presente"), `TutorialStrike` (custo riscado).
##
## Passos salvos (`AlbumState.tutorial.step`): 1 abrir, 2 revelando, 3 tentar a sorte, 5 inclinar + versão, 6 pôr no varal;
## parte 2 em `more_step` (4 melhorar). Fechar o app no meio retoma no mesmo passo na próxima visita ao Álbum.

const PHOTO := "h_arrival"
const SAY := {
	"open": "Olha! A primeira foto do Tiro chegou fechadinha. Toque em Abrir!",
	"reroll": "Toda foto tem quatro versões. Tente a sorte, essa primeira é por minha conta.",
	"upgrade": "Você já junta materiais! Melhorar sempre sobe um nível da foto. Esse primeiro é presente meu.",
	"tilt": "Arraste a foto para ver o brilho!",
	"version": "Agora toque numa versão para mostrar. Escolha a que você mais gosta!",
	"feature": "Põe ela no varal da home pra gente ver sempre.",
}
const DRAG_NEEDED := 0.5  ## ~60 px de arrasto sobre a carta (tilt normalizado)
## Segundos para curtir a foto depois de cada revelação (e depois de inclinar/escolher) antes da próxima fala.
const ENJOY := 2.5
const AFTER_TILT := 1.8
## Opacidade dos controles que não são a vez (só o botão do passo fica aceso).
const DIMMED := 0.22

static var current: AlbumTutorial

var phase := ""  ## open, reveal, reroll, upgrade, tilt, version, feature ou "" (esperando começar)
## Parte 1 (depois dos canteiros): abrir, Tentar a sorte, inclinar, versão e varal. Parte 2 (quando surgem os materiais): Melhorar.
var part := 1
var viewer: CardViewer
var _wait := 0.0
var _best := 0
var _arrow: Control
var _stamp: PanelContainer
var _strike: ColorRect
var _finishing := false


## Chamado quando a tela do Álbum é montada (`AlbumScreen`). Começa (ou retoma) se a foto da chegada ainda ensina.
static func maybe_start() -> void:
	if is_active() or not GameState.album.has_photo(PHOTO):
		return
	var more := GameState.album_tutorial_done()
	if more and not GameState.album_more_ready():
		return
	if not more and GameState.photo_sealed(PHOTO) <= 0 and GameState.album_tutorial_step() <= 0:
		return  # a foto já foi aberta fora do tutorial: nada a ensinar
	var main := _main()
	if main == null:
		return
	var node := AlbumTutorial.new()
	node.name = "AlbumTutorial"
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.z_index = 13
	node.part = 2 if more else 1
	main.add_child(node)
	current = node


static func is_active() -> bool:
	return current != null and is_instance_valid(current) and not current.is_queued_for_deletion()


func _exit_tree() -> void:
	if current == self:
		current = null
	if Events.photo_rolled.is_connected(_on_rolled):
		Events.photo_rolled.disconnect(_on_rolled)


func _ready() -> void:
	Events.photo_rolled.connect(_on_rolled)


## Fecha o tutorial sem concluir: o passo fica salvo e a próxima visita ao Álbum retoma.
func stop() -> void:
	_restore_controls()
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()


# --- Passos ---------------------------------------------------------------------------------

func _start() -> void:
	var main := _main()
	if part == 1:
		if GameState.photo_sealed(PHOTO) > 0:
			GameState.advance_album_tutorial(1)
		elif GameState.album_tutorial_step() < 3:
			GameState.advance_album_tutorial(3)  # fechou o app durante a revelação: a carta já está aberta
	viewer = CardReveal.open(PHOTO, {"host": main})
	if viewer == null:
		stop()
		return
	_build_layer()
	_best = GameState.photo_rarity(PHOTO)
	if part == 1:
		match GameState.album_tutorial_step():
			1: _go("open")
			2, 3: _go("reroll")
			4, 5: _go("tilt")
			_: _go("feature")
	else:
		_go("upgrade")
	_layout()


func _go(next: String) -> void:
	phase = next
	_wait = 0.0
	if part == 1:
		var step := {"open": 1, "reveal": 2, "reroll": 3, "tilt": 5, "version": 5, "feature": 6}.get(next, 0) as int
		if step > 0:
			GameState.advance_album_tutorial(step)
	else:
		var more := {"upgrade": 4}.get(next, 0) as int
		if more > 0:
			GameState.advance_album_more(more)
	_balloon.visible = SAY.has(next)
	if SAY.has(next):
		_balloon_label.text = SAY[next]
	if next == "version":
		_best = viewer.level
	_hand.visible = next == "tilt"
	_stamp.visible = next == "reroll" or next == "upgrade"
	_strike.visible = false
	if _stamp.visible:
		((_stamp.get_child(0)) as Label).text = "Grátis" if next == "reroll" else "Presente"
	_arrow.visible = next in ["open", "feature"]
	if next == "tilt":
		_reset_hand()


func _on_rolled(id: String, result: Dictionary) -> void:
	if _veil == null:
		return
	if id != PHOTO or str(result.get("kind", "")) != "tutorial":
		return
	match str(result.get("action", "")):
		"open":
			_go("reveal")
			_wait = ENJOY
		"reroll":
			phase = "reveal"
			_wait = ENJOY
			_next_after = "tilt"
		"upgrade":
			phase = "reveal"
			_wait = ENJOY
			_next_after = "done"
			_best = GameState.photo_rarity(PHOTO)
	if str(result.get("action", "")) == "open":
		_next_after = "reroll"


var _next_after := ""


func _process(delta: float) -> void:
	if _veil == null:
		_try_start()
		return
	if not is_instance_valid(viewer) or not viewer.is_inside_tree():
		if not _finishing:
			stop()  # o jogador saiu: o passo continua salvo
		return
	match phase:
		"reveal":
			# Só conta o tempo de curtir depois que a revelação termina; até lá a carta fica sozinha na tela.
			if not viewer.revealing:
				_wait -= delta
				if _wait <= 0.0:
					if _next_after == "done":
						if not _finishing:
							_finish()
					else:
						_go(_next_after)
		"tilt":
			if _wait > 0.0:
				_wait -= delta  # já inclinou: deixa brincar mais um pouco antes da próxima fala
				if _wait <= 0.0:
					_go("version")
			elif viewer.tilt.length() >= DRAG_NEEDED:
				_wait = AFTER_TILT
				_hand.visible = false
		"version":
			if _wait > 0.0:
				_wait -= delta
				if _wait <= 0.0:
					_go("feature")
			elif viewer.level != _best and not viewer.revealing:
				_wait = AFTER_TILT
				_balloon.visible = false
		"feature":
			if PHOTO in GameState.album.featured and not _finishing:
				_finish()
	_layout()
	if phase == "tilt":
		var center := target_rect().get_center()
		_guide_hand(delta, center - Vector2(40, 0), center + Vector2(40, 0))


## Espera a fila modal esvaziar e a tela do Álbum estar de pé; sem o Álbum aberto, desiste.
func _try_start() -> void:
	var main := _main()
	var sheet := main.get_node_or_null("Sheet") if main != null else null
	var sheet_open := sheet != null and bool(sheet.call("is_open"))
	if not sheet_open and AlbumPanel.current() == null:
		stop()
		return
	if bool(main.call("notice_blocked")):
		return
	if CardViewer.is_open():
		return
	_start()


func _finish() -> void:
	_finishing = true
	if part == 1:
		GameState.finish_album_tutorial()
	else:
		GameState.finish_album_more()
	_balloon.hide()
	_arrow.hide()
	var timer := get_tree().create_timer(0.7)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(viewer):
			viewer.close()
		Events.sheet_close_requested.emit()
		var count := GameState.sealed_photos().size()
		if count > 0:
			Events.toast_requested.emit("Você tem %d %s para abrir!" % [count, "foto" if count == 1 else "fotos"])
		stop())


# --- Camada visual -------------------------------------------------------------------------

func _build_layer() -> void:
	_build_focus()
	for rect: ColorRect in _rects:
		rect.color.a = 0.0  # a foto nunca fica escurecida: o véu só segura os toques fora do alvo
	_build_balloon(_veil, "lais", 64.0)
	_arrow = UiKit.ctl("down", 34, Palette.HONEY)
	_arrow.name = "TutorialArrow"
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.add_child(_arrow)
	_build_hand()
	_stamp = PanelContainer.new()
	_stamp.name = "TutorialStamp"
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag := StyleBoxFlat.new()
	tag.bg_color = Palette.HONEY
	tag.set_corner_radius_all(10)
	tag.content_margin_left = 10.0
	tag.content_margin_right = 10.0
	tag.content_margin_top = 2.0
	tag.content_margin_bottom = 2.0
	_stamp.add_theme_stylebox_override("panel", tag)
	var tag_label := StepCardUi.wood("", 15)
	tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.add_child(tag_label)
	_veil.add_child(_stamp)
	_strike = ColorRect.new()
	_strike.name = "TutorialStrike"
	_strike.color = Palette.ALERT_INK
	_strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.add_child(_strike)


## Retângulo do alvo do passo, em coordenadas da tela.
func target_rect() -> Rect2:
	if not is_instance_valid(viewer):
		return Rect2()
	var node: Control = null
	match phase:
		"open": node = viewer.find_child("OpenCard", true, false) as Control
		"reroll": node = viewer.find_child("RerollButton", true, false) as Control
		"upgrade": node = viewer.find_child("UpgradeButton", true, false) as Control
		"feature": node = viewer.find_child("FeatureButton", true, false) as Control
		"version": node = viewer._versions
		"tilt":
			var rect := viewer.card_rect()
			return Rect2(viewer.global_position + rect.position, rect.size)
	if node == null or not node.is_inside_tree():
		return Rect2()
	return node.get_global_rect()


func _layout() -> void:
	_place_above_siblings()
	var screen := get_viewport_rect().size
	var target := Rect2() if phase == "reveal" else target_rect()
	var none := not target.has_area()
	var hole := _layout_focus(target, screen)
	# O balão fica na metade da tela que o alvo não ocupa.
	var on_top := hole.get_center().y > screen.y * 0.5
	_balloon.size = Vector2(screen.x - 24.0, 0.0)
	var height := _balloon.get_combined_minimum_size().y
	var top_y := Hud.HEIGHT + 6.0
	var info := viewer.find_child("CardInfo", true, false) as Control if is_instance_valid(viewer) else null
	if info != null and info.is_inside_tree():
		top_y = maxf(top_y, info.get_global_rect().end.y + 6.0)  # abaixo do cabeçalho da carta: não tampa a placa do Álbum nem o X
	# A foto nunca fica atrás do balão: procura um vão que não cubra a carta nem o alvo.
	var card := Rect2()
	if is_instance_valid(viewer):
		var local := viewer.card_rect()
		card = Rect2(viewer.global_position + local.position, local.size)
	var bottom := screen.y - height - 12.0  # pode cobrir as abas: durante a aula elas ficam travadas
	var options: Array[float] = [top_y, hole.position.y - height - 8.0, hole.end.y + 8.0, bottom]
	if not on_top:
		options = [bottom, hole.end.y + 8.0, hole.position.y - height - 8.0, top_y]
	var chosen := top_y if on_top else bottom
	var least := INF
	for y: float in options:
		y = clampf(y, top_y, maxf(top_y, bottom))
		var box := Rect2(12.0, y, screen.x - 24.0, height)
		var overlap := box.intersection(card).get_area() + (0.0 if none else box.intersection(hole).get_area() * 4.0)
		if overlap < least - 0.5:
			least = overlap
			chosen = y
	_balloon.position = Vector2(12.0, chosen)
	_arrow.visible = _arrow.visible and not none
	if _arrow.visible:
		_arrow.position = Vector2(hole.get_center().x - 17.0, hole.position.y - 40.0)
	_stamp.position = Vector2(hole.end.x - _stamp.size.x - 4.0, hole.position.y - _stamp.size.y - 2.0)
	if phase == "upgrade" or phase == "reroll":
		_place_strike()
	_focus_controls()


## Só o botão da vez fica aceso: as outras linhas de ação (Melhorar, Pôr no varal...) e as versões ficam apagadas,
## para nunca haver dois botões disputando o olhar. A carta continua sempre nítida.
func _focus_controls() -> void:
	if not is_instance_valid(viewer):
		return
	var focus: Control = null
	match phase:
		"open": focus = viewer.find_child("OpenCard", true, false) as Control
		"reroll": focus = viewer.find_child("RerollButton", true, false) as Control
		"upgrade": focus = viewer.find_child("UpgradeButton", true, false) as Control
		"feature": focus = viewer.find_child("FeatureButton", true, false) as Control
	if viewer._actions != null:
		for row: Node in viewer._actions.get_children():
			if row is CanvasItem:
				var lit := focus != null and (row == focus or row.is_ancestor_of(focus))
				if phase == "upgrade" and (row.name == "UpgradeCost" or row.find_child("UpgradeCost", true, false) != null):
					lit = true  # o custo riscado ("presente") acompanha o Melhorar
				(row as CanvasItem).modulate.a = 1.0 if lit else DIMMED
	if viewer._versions != null:
		viewer._versions.modulate.a = 1.0 if phase == "version" else DIMMED
	if viewer._info != null:  # a linha do nível e o varal só acendem no passo do varal
		viewer._info.modulate.a = 1.0 if phase == "feature" else DIMMED


func _restore_controls() -> void:
	if not is_instance_valid(viewer):
		return
	if viewer._actions != null:
		for row: Node in viewer._actions.get_children():
			if row is CanvasItem:
				(row as CanvasItem).modulate.a = 1.0
	if viewer._versions != null:
		viewer._versions.modulate.a = 1.0
	if viewer._info != null:
		viewer._info.modulate.a = 1.0


func _place_strike() -> void:
	var chips: Control = null
	if phase == "upgrade":
		chips = viewer.find_child("UpgradeCost", true, false) as Control
	else:
		chips = viewer.find_child("RerollCost", true, false) as Control  # a aula é grátis: o botão já diz "grátis", não há preço a riscar
	_strike.visible = chips != null and chips.is_inside_tree()
	if _strike.visible:
		var box := chips.get_global_rect()
		_strike.position = Vector2(box.position.x, box.get_center().y - 1.0)
		_strike.size = Vector2(box.size.x, 2.0)
