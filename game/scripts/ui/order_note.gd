class_name OrderNote
extends PageCard
## Bilhete de um pedido da carroça, preso por um alfinete: os pratos que ele quer (com o ingrediente no canto), quanto você
## tem de cada um, o prêmio, e a patinha carimbada quando já foi entregue. Vai no `CardPager` no lugar do `PageCard`.
##
## Conteúdo: {id, name, lines: [{icon: Texture2D, small: Texture2D, have, count}], price, special, ready, gone, selected}

const TALL := Vector2(94.0, 207.0)
const HAVE := Color("cdeaa2")
const MISS := Color("f7cdb9")

var _paper: NinePatchRect
var _body := Control.new()
var _stamp: TextureRect


func _init() -> void:
	super._init(TALL)


func dress(content: Dictionary) -> void:
	if content == data:
		return
	var was_gone := bool(data.get("gone", false)) or data.is_empty()
	data = content
	id = str(content.id)
	var chosen := bool(content.get("selected", false))
	var gone := bool(content.get("gone", false))
	set_meta("selected", chosen)
	set_meta("locked", false)
	if _paper == null:
		_paper = MarketStall.paper(inner, "Paper")
		MarketStall.fit_paper(_paper, Rect2(Vector2.ZERO, TALL))
		_body.name = "Body"
		_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(_body)
		_selected_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(_selected_mark)
	_paper.texture = MarketStall.art("paper_gold.png" if chosen else "paper.png")
	_selected_mark.name = "Selected" if chosen else "NotSelected"
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_body.modulate.a = 0.42 if gone else 1.0
	_pin(bool(content.get("ready", false)), bool(content.get("special", false)))
	if bool(content.get("special", false)):
		var seal := HomeUi.patch(_body, Rect2(14, 12, 66, 18), Color("ffc02e"), 9)
		seal.name = "SpecialSeal"
		HomeUi.text(seal, "Especial", Rect2(0, 0, 66, 18), 13, INK, INK, 0, "SpecialText")
	_dishes(content.lines)
	var caption := HomeUi.text(_body, "", Rect2(4, 90, TALL.x - 8.0, 32), 14, INK, INK, 0, "OrderName")
	HomeText.fit(caption, str(content.name), TALL.x - 10.0, [14, 13] as Array[int], 2)
	var price := str(int(content.price))
	var left := (TALL.x - 26.0 - HomeText.width_of(price, 21)) / 2.0
	SeedBox.pic(_body, QuestArt.icon("coin"), Rect2(left, 163, 23, 23), "Coin")
	HomeUi.text(_body, price, Rect2(left + 25.0, 161, HomeText.width_of(price, 21) + 4.0, 26), 21, INK, INK, 0, "RewardValue")
	if gone and _stamp == null:
		_stamp = SeedBox.pic(inner, load(MissionBalloon.DIR + "stamp.png") as Texture2D, Rect2(11, 66, 72, 72), "Stamp")
		_stamp.pivot_offset = Vector2(36, 36)
		_stamp.rotation_degrees = -12.0
		if not was_gone and not Motion.reduced and is_inside_tree():
			_stamp.scale = Vector2.ONE * 2.4
			_stamp.modulate.a = 0.0
			var tween := _stamp.create_tween()
			tween.tween_interval(0.35)
			tween.tween_property(_stamp, "modulate:a", 1.0, 0.05)
			tween.parallel().tween_property(_stamp, "scale", Vector2.ONE * 0.9, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_property(_stamp, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif not gone and _stamp != null:
		inner.remove_child(_stamp)
		_stamp.queue_free()
		_stamp = null


## Alfinete: verde quando já dá para entregar, dourado no pedido especial, vermelho nos outros.
func _pin(ready: bool, special: bool) -> void:
	pin(_body, Vector2(TALL.x / 2.0 - 8.0, -7), Color8(74, 178, 62) if ready else (Color8(242, 172, 44) if special else Color8(220, 70, 56)))


## Cabeça do alfinete, de qualquer papel preso (o bilhete daqui e a notinha da venda).
static func pin(host: Control, at: Vector2, color: Color) -> void:
	var head := Panel.new()
	head.name = "Pin"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = at
	head.size = Vector2(16, 16)
	var style := SeedBox._pill(color, 8, Color(0.25, 0.08, 0.02, 0.55), 1)
	style.shadow_color = Color(0.2, 0.08, 0.02, 0.35)
	style.shadow_size = 2
	style.shadow_offset = Vector2(1, 3)
	head.add_theme_stylebox_override("panel", style)
	host.add_child(head)
	HomeUi.patch(head, Rect2(3.5, 3, 5, 4), Color(1, 1, 1, 0.75), 2)


func _dishes(lines: Array) -> void:
	var n := maxi(1, mini(3, lines.size()))
	var px: float = [64.0, 42.0, 30.0][n - 1]
	var gap := (TALL.x - 8.0) / n
	for i in n:
		var line: Dictionary = lines[i]
		var middle := 4.0 + gap * (i + 0.5)
		var holder := Control.new()
		holder.name = "CartLine_%d" % i
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(holder)
		SeedBox.pic(holder, line.icon as Texture2D, Rect2(middle - px / 2.0, 58.0 - px / 2.0, px, px), "Picture")
		if line.get("small") != null:
			var tiny := maxf(20.0, px * 0.44)
			SeedBox.pic(holder, line.small as Texture2D, Rect2(middle + px / 2.0 - tiny * 0.8, 60.0 + px / 2.0 - tiny, tiny, tiny), "WithIcon")
		var ok := int(line.have) >= int(line.count)
		var wide := minf(gap - 3.0, 46.0)
		var pill := HomeUi.patch(_body, Rect2(middle - wide / 2.0, 130, wide, 21), HAVE if ok else MISS, 10)
		pill.name = "Need_%d" % i
		HomeUi.text(pill, "%d/%d" % [int(line.have), int(line.count)], Rect2(0, 0, wide, 21), 14 if n < 3 else 12, Color("2f6a08") if ok else POOR, INK, 0, "CountLabel")
