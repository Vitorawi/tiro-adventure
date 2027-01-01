class_name LakeGrowDemo
extends Control
## Por que não enrolar, em desenho animado: de um lado a argola fica na patinha, o anel enche e o peixe cresce; do outro o
## dedo fica à toa, o relógio anda e o peixe encolhe. Um toque começa a pescaria. Aberto pelo `LakeTutorial` uma vez (e pelo
## "?" do mapa) no lugar da caixa de ajudas, então a lagoa espera. Nó: `GrowDemoGo`.

const LONG := 3.6
const WIDE := 344.0
const TALL := 322.0
const BOX := Vector2(154.0, 176.0)
const FISH := "fish_tilapia"

var game: LakeGame
var _pen := LakePen.new()
var _paper: Control
var _clock := 0.0


func setup(p_game: LakeGame) -> void:
	game = p_game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_paper = Control.new()
	_paper.size = Vector2(WIDE, TALL)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_paper.draw.connect(_draw_paper)
	add_child(_paper)
	var go := FrameCard.button("Pescar!", "green", 220.0, "GrowDemoGo", game.close_helps)
	go.position = Vector2((WIDE - 220.0) * 0.5, TALL - 60.0)
	go.size = Vector2(220, 46)
	_paper.add_child(go)
	LakeArt.want([FISH, "window_raso", "hold", "duel_ring_ok", "duel_ring", "hand", "wood_ok", "mark_x"])
	_place()
	resized.connect(_place)


func _place() -> void:
	var k := game.scale_u()
	_paper.scale = Vector2.ONE * k
	_paper.position = game.to_screen(Vector2(8.0, game.scene.height - game.scene.safe_bottom - TALL - 14.0)) - game.global_position
	if not Motion.reduced and _clock == 0.0:
		var to := _paper.position.y
		_paper.position.y = game.size.y
		create_tween().tween_property(_paper, "position:y", to, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_clock += delta
	_paper.queue_redraw()


func _draw_paper() -> void:
	_pen.begin(_paper)
	_pen.box(0, 5, WIDE, TALL, 28.0, LakeMap.WOOD_DARK)
	_pen.box(0, 0, WIDE, TALL, 28.0, LakeMap.PAPER, 4.0, LakeMap.WOOD)
	_pen.text("Não enrole!", WIDE * 0.5, 29.0, 24.0, LakePen.INK)
	var t := 2.2 if Motion.reduced else fmod(_clock, LONG)
	for i in 2:
		_side(t, i == 0, Vector2(14.0 + i * (BOX.x + 8.0), 52.0))


func _side(t: float, good: bool, at: Vector2) -> void:
	_pen.window("window_raso", at.x, at.y, BOX.x, BOX.y, 18.0)
	_pen.box(at.x, at.y, BOX.x, BOX.y, 18.0, Color(0.02, 0.16, 0.3, 0.3), 3.0, Color("7fbf3a") if good else Color("e0705a"))
	var mid := at + Vector2(BOX.x * 0.5, 0.0)
	# O peixe no alto: cresce ou encolhe.
	var k := smoothstep(0.3, 2.1, t) if good else smoothstep(1.3, 2.7, t)
	var wide := lerpf(48.0, 104.0, k) if good else lerpf(84.0, 38.0, k)
	_pen.piece(FISH, mid.x + 2.0 * sin(_clock * 3.0), at.y + 46.0, wide, 1.0, 1.0, 1.0, 0.05 * sin(_clock * 6.0))
	# Embaixo a patinha, a argola do dedo e o anel que enche.
	var paw := Vector2(mid.x + sin(t * 2.4) * 24.0, at.y + 122.0)
	var fill := clampf(t / 2.1, 0.0, 1.0) if good else 0.3
	var ring := paw if good else Vector2(mid.x + 40.0, at.y + 132.0) + Vector2(sin(t * 1.3) * 4.0, 0.0)
	_pen.ring(paw.x, paw.y, 31.0, 8.0, LakePen.INK)
	_pen.ring(paw.x, paw.y, 31.0, 5.0, Color("174a6b"))
	_pen.ring(paw.x, paw.y, 31.0, 5.0, LakePen.SUN, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.02, fill))
	_pen.piece("hold", paw.x, paw.y, 34.0)
	_pen.piece("duel_ring_ok" if good else "duel_ring", ring.x, ring.y, 50.0)
	_pen.piece("hand", ring.x + 8.0, ring.y + 16.0, 26.0)
	if not good:
		_watch(at + Vector2(24.0, 148.0), t)
	var done := (t - 2.1) / 0.2 if good else (t - 2.3) / 0.2
	if done > 0.0:
		_pen.piece("wood_ok" if good else "mark_x", at.x + BOX.x - 20.0, at.y + 20.0, 32.0 * LakeFx.back_out(clampf(done, 0.0, 1.0)))
	_pen.text("Encheu? Cresce!" if good else "Demorou? Encolhe!", mid.x, at.y + BOX.y + 17.0, 16.0, Color("3c7a10") if good else Color("b8392a"), "center", 0.0, LakePen.INK, BOX.x)


func _watch(at: Vector2, t: float) -> void:
	_pen.disc(at.x, at.y, 15.0, LakePen.INK)
	_pen.disc(at.x, at.y, 12.0, LakePen.CREAM)
	var a := -PI * 0.5 + t * 3.4
	_pen.segment(at.x, at.y, at.x + cos(a) * 8.5, at.y + sin(a) * 8.5, 2.6, Color("d8402a"))
	_pen.segment(at.x, at.y, at.x, at.y - 6.0, 2.6, LakePen.INK)
