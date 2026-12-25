class_name KitchenPager
extends CardPager
## As páginas de cartões da cozinha, com um gesto a mais: puxar um ingrediente para CIMA tira ele da caixa (`lifted`), e a
## pessoa solta na panela. Para os lados continua virando a página.

signal lifted(id: String, point: Vector2)
signal lift_moved(id: String, point: Vector2)
signal lift_ended(id: String, point: Vector2)

const RISE := 0.6  # subiu pelo menos isto para cada pixel de lado: está levando, não virando a página

var can_lift := Callable()  # (id) -> bool


func _move(point: Vector2) -> void:
	var id := str(_finger.get("id", ""))
	if str(_finger.mode) == "lift":
		lift_moved.emit(id, point)
		return
	if str(_finger.mode) == "" and id != "" and can_lift.is_valid():
		# Decide no mesmo passo em que a base decidiria virar a página: devagar ou depressa, o gesto é o mesmo.
		var delta: Vector2 = (point - (_finger.start as Vector2)) / _zoom()
		if delta.length() >= SLOP and -delta.y >= absf(delta.x) * RISE and delta.y < 0.0 and bool(can_lift.call(id)):
			_finger.mode = "lift"
			card(id).press(false)
			lifted.emit(id, point)
			return
	super(point)


func _release(point: Vector2) -> void:
	if str(_finger.get("mode", "")) != "lift":
		super(point)
		return
	var id := str(_finger.id)
	_finger = {}
	set_process(false)
	lift_ended.emit(id, point)
