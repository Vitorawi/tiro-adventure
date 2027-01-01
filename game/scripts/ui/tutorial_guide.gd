class_name TutorialGuide
extends Control
## Peças das lições usadas pelo Álbum, pela primeira semana e pelas duas aulas (`LessonGuide`): contorno no alvo,
## mãozinha, a fala na faixa do topo (`NextStep.show_voice`) e, quando ela não cabe, o balãozinho perto do alvo.
## Só o Álbum põe véu (`_build_focus(true)`); as outras lições nunca escurecem nem seguram o toque.

## Quem pôs a fala que está na faixa: só ele a tira (as duas aulas dividem a faixa, e a chegada também fala nela).
static var _voice_owner: TutorialGuide

var _veil: Control
var _rects: Array[ColorRect] = []
var _highlight: Panel
var _balloon: VBoxContainer
var _balloon_label: Label
var _hand: GuideHand
var _pulse: Tween
var _hint: PanelContainer
var _label: Label
var _said: Array = []


static func _main() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	var node := tree.root.get_node_or_null("Main")
	return node if node != null else tree.current_scene


## `dim` (só o Álbum): quatro retângulos em volta do alvo que seguram o toque fora dele.
func _build_focus(dim: bool = true) -> void:
	_veil = Control.new()
	_veil.name = "TutorialVeil"
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in (["T", "B", "L", "R"] if dim else []):
		var rect := ColorRect.new()
		rect.name = "Veil_" + side
		rect.color = Color(0.0, 0.0, 0.0, 0.5)
		_veil.add_child(rect)
		_rects.append(rect)
	_highlight = Panel.new()
	_highlight.name = "TutorialHighlight"
	_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = Palette.HONEY
	style.set_border_width_all(3 if dim else 2)
	style.set_corner_radius_all(14)
	_highlight.add_theme_stylebox_override("panel", style)
	_veil.add_child(_highlight)
	if not Motion.reduced:
		_pulse = create_tween().set_loops()
		_pulse.tween_property(_highlight, "modulate:a", 0.45, 0.6)
		_pulse.tween_property(_highlight, "modulate:a", 1.0, 0.6)


func _build_balloon(host: Node, npc: String, portrait_size := 96.0) -> void:
	_balloon = VBoxContainer.new()
	_balloon.name = "TutorialBalloon"
	_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(_balloon)
	_balloon_label = ProgressionUi.npc_header(_balloon, npc, "", true, true, portrait_size)


## Balãozinho de uma fala, para quando a faixa do topo está recolhida. Nenhuma lição tem botão: a fala de leitura
## segue sozinha.
func _build_hint(node_name: String) -> void:
	_hint = PanelContainer.new()
	_hint.name = node_name
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.WOOD_CREAM
	style.border_color = Palette.HONEY
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	_hint.add_theme_stylebox_override("panel", style)
	add_child(_hint)
	var row := UiKit.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_child(row)
	_label = StepCardUi.wood("", 16)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = 150
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_label)
	_hint.hide()


func _build_hand(host: Control) -> void:
	_hand = GuideHand.new()
	host.add_child(_hand)


## Põe o contorno (e o véu do Álbum) em volta do alvo. Devolve o buraco.
func _layout_focus(target: Rect2, screen: Vector2) -> Rect2:
	var none := not target.has_area()
	var hole := Rect2(screen * 0.5, Vector2.ZERO) if none else target.grow(6.0)
	if not _rects.is_empty():
		_rects[0].position = Vector2.ZERO
		_rects[0].size = Vector2(screen.x, maxf(hole.position.y, 0.0))
		_rects[1].position = Vector2(0, hole.end.y)
		_rects[1].size = Vector2(screen.x, maxf(screen.y - hole.end.y, 0.0))
		_rects[2].position = Vector2(0, hole.position.y)
		_rects[2].size = Vector2(maxf(hole.position.x, 0.0), hole.size.y)
		_rects[3].position = Vector2(hole.end.x, hole.position.y)
		_rects[3].size = Vector2(maxf(screen.x - hole.end.x, 0.0), hole.size.y)
	_highlight.visible = not none
	_highlight.position = hole.position
	_highlight.size = hole.size
	return hole


func _place_above_siblings() -> void:
	var parent := get_parent()
	if parent != null and get_index() != parent.get_child_count() - 1:
		parent.move_child(self, -1)


func _reset_hand() -> void:
	_hand.restart()


## Toque (pontos juntos) ou arrasto de `start` até `finish`.
func _guide_hand(start: Vector2, finish: Vector2) -> void:
	if start.distance_to(finish) < 8.0:
		_hand.tap(finish)
	else:
		_hand.drag(start, finish)


# --- A fala na faixa -------------------------------------------------------------------------

static func _strip_of(shell: Control) -> NextStep:
	var hud: Variant = shell.get("_hud") if is_instance_valid(shell) else null
	return (hud as Hud).next_step if hud is Hud else null


## A faixa está à vista para a lição? Folha, painel, compra, mini-cartão ou seletor aberto: não. Um aviso passando
## não conta (a fala espera atrás dele, sem pular para o balãozinho).
func _strip_free(shell: Control) -> bool:
	var strip := _strip_of(shell)
	if strip == null or not (shell.get("_hud") as Hud).visible or not (strip.voice_fits() or strip.has_notice()):
		return false
	var map := shell.find_child("MapView", true, false) as Control
	return not bool(shell.get_node("Sheet").call("is_open")) and BoxGuide.board(get_tree()) == null and FramePanel.current() == null and NotebookScreen.current() == null and MarketStall.current() == null and BagPage.overlay() == null and PurchaseCard.current() == null and (PlayBox.current() == null or PlayBox.current().kind == "orchard") and WalkBox.current() == null \
		and shell.get_node_or_null("PopoverCatcher") == null and not (is_instance_valid(map) and map.is_visible_in_tree())


func _speak(strip: NextStep, npc: String, text: String) -> void:
	var said := [npc, text]
	if _voice_owner == self and said == _said and strip.has_voice():
		return
	_voice_owner = self
	_said = said
	strip.show_voice(npc, text)


## Quanto tempo uma fala de leitura fica à vista antes de seguir sozinha.
static func reading_seconds(text: String) -> float:
	return clampf(1.4 + 0.06 * text.length(), 2.5, 5.0)


func _hush(shell: Control) -> void:
	if _voice_owner != self:
		return
	_voice_owner = null
	_said = []
	var strip := _strip_of(shell)
	if strip != null:
		strip.clear_voice()
