class_name NotebookReader
extends Control
## O Tiro que lê em cima do livro: oito poses numa fita só, respira, pisca, dá pulinho e mostra a roupa que está usando.

const POSES: Array[String] = ["look", "blink", "read", "happy", "wow", "think", "laugh", "point"]
const RATIO := 273.0 / 330.0
## Onde cada roupa fica, na largura dele: [meio x, meio y, tamanho, giro].
const WEAR := {"head": [0.50, 0.135, 0.40, -6.0], "neck": [0.44, 0.665, 0.27, 0.0], "body": [0.45, 0.68, 0.29, 0.0]}
const WEAR_OF := {"star_glasses": [0.505, 0.385, 0.40, 0.0], "flower_clip": [0.505, 0.385, 0.38, 0.0], "yellow_bow": [0.30, 0.235, 0.27, -20.0],
	"plaid_bow": [0.30, 0.235, 0.27, -20.0], "topknot_bow": [0.5, 0.12, 0.26, 0.0]}

var resting := "look"  # a pose em que ele fica quando não está reagindo
var anim: HomeAnim
var _body: Control
var _face: TextureRect
var _frames: Array[AtlasTexture] = []
var _pose := "look"
var _clock := 0.0
var _blink := 3.0
var _worn: Dictionary = {}


func _init() -> void:
	name = "Reader"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sheet := NotebookKit.art("reader.png")
	var w := sheet.get_width() / 8.0
	for i in 8:
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(i * w, 0, w, sheet.get_height())
		_frames.append(frame)
	_body = NotebookKit.group(self, "Body")
	_face = NotebookKit.fill(_body, _frames[0], Rect2(), "Face")
	anim = HomeAnim.new()
	add_child(anim)


func place(box: Rect2) -> void:
	position = box.position
	size = box.size
	_body.size = size
	_body.pivot_offset = Vector2(size.x / 2.0, size.y)
	_face.size = size
	for slot: String in _worn:
		_seat(_worn[slot], slot)


func pose(which: String) -> void:
	_pose = which
	_face.texture = _frames[POSES.find(which)]


## Reage e volta sozinho ao que estava fazendo.
func react(which: String, ms: float = 1500.0, hop: bool = true) -> void:
	if Motion.reduced:
		return
	pose(which)
	if hop:
		anim.run("hop", 460, _hop, HomeAnim.LINEAR)
	anim.stop("back")
	anim.run("back", ms, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0, func() -> void: pose(resting))


func rest(which: String) -> void:
	resting = which
	if not anim.busy("back"):
		pose(which)


func _hop(p: float) -> void:
	var at: Array = [0.0, 0.18, 0.48, 0.78, 1.0]
	_body.scale = Vector2(HomeAnim.keys(at, [1.0, 1.07, 0.97, 1.04, 1.0], p, HomeAnim.EASE_OUT), HomeAnim.keys(at, [1.0, 0.9, 1.05, 0.95, 1.0], p, HomeAnim.EASE_OUT))
	_body.position.y = HomeAnim.keys(at, [0.0, 0.0, -9.0, 0.0, 0.0], p, HomeAnim.EASE_OUT)


func _process(delta: float) -> void:
	if Motion.reduced or not is_visible_in_tree():
		return
	_clock += delta
	if not anim.busy("hop"):
		var breath := (1.0 - cos(_clock * TAU / 2.6)) / 2.0
		_body.scale = Vector2(1.0 + 0.007 * breath, 1.0 + 0.017 * breath)
	_blink -= delta
	if _blink <= 0.0:
		if _pose == "look":
			pose("blink")
			_blink = 0.15
		elif _pose == "blink" and not anim.busy("back"):
			pose(resting)
			_blink = randf_range(2.6, 5.2)
		else:
			_blink = randf_range(2.6, 5.2)


# --- Roupas -------------------------------------------------------------------------------------

## Veste o que ele está usando no jogo. `hide_id` fica escondida até chegar voando. No peito cabe
## uma coisa só: a que acabou de vestir ou, sem ela, a do pescoço (juntas, viravam um montinho).
func dress(hide_id: String = "") -> void:
	for slot: String in _worn:
		(_worn[slot] as Control).queue_free()
	_worn.clear()
	var worn: Dictionary = GameState.progress.equipped
	var chest := "body" if str(worn.get("neck", "")) == "" or (hide_id != "" and hide_id == str(worn.get("body", ""))) else "neck"
	for slot: String in [chest, "head"]:
		var id := str(worn.get(slot, ""))
		var texture := NotebookModel.picture("#" + id) if id != "" and Database.collections.has(id) else null
		if texture == null:
			continue
		var piece := NotebookKit.pic(_body, texture, Rect2(), "Wear_" + slot)
		piece.set_meta("id", id)
		piece.visible = id != hide_id
		_worn[slot] = piece
		_seat(piece, slot)


func piece_of(id: String) -> Control:
	for slot: String in _worn:
		if str((_worn[slot] as Control).get_meta("id")) == id:
			return _worn[slot]
	return null


func _seat(piece: Control, slot: String) -> void:
	var spot: Array = WEAR_OF.get(str(piece.get_meta("id")), WEAR[slot])
	var side: float = size.x * float(spot[2])
	piece.size = Vector2.ONE * side
	piece.pivot_offset = piece.size / 2.0
	piece.position = Vector2(size.x * float(spot[0]), size.x * float(spot[1])) - piece.size / 2.0
	piece.rotation_degrees = float(spot[3])
