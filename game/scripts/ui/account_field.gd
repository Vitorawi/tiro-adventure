class_name AccountField
extends Control
## Campo de escrever das telas da conta: e-mail, senha (com o olhinho) ou código. No app é o `LineEdit` do motor; na Web é um
## campo de verdade do navegador posto por cima do desenho, porque só assim o celular abre o teclado certo e oferece a senha salva.
## Use `text`, `focus()` e os sinais; `AccountField.keyboard()` diz quanto o teclado cobre, em unidades da tela do jogo.

signal submitted
signal focused

enum Kind { EMAIL, PASSWORD, NEW_PASSWORD, CODE }

const HEIGHT := 48.0
const EYE := 46.0
const PAD := 14.0
const PX := 17
const LONGEST := {Kind.EMAIL: 120, Kind.PASSWORD: 200, Kind.NEW_PASSWORD: 200, Kind.CODE: 6}
const KEYS := {
	Kind.EMAIL: LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS, Kind.PASSWORD: LineEdit.KEYBOARD_TYPE_PASSWORD,
	Kind.NEW_PASSWORD: LineEdit.KEYBOARD_TYPE_PASSWORD, Kind.CODE: LineEdit.KEYBOARD_TYPE_NUMBER}
# tipo, teclado e o que o navegador pode completar sozinho
const WEB := {Kind.EMAIL: ["email", "email", "username"], Kind.PASSWORD: ["password", "text", "current-password"],
	Kind.NEW_PASSWORD: ["password", "text", "new-password"], Kind.CODE: ["text", "numeric", "one-time-code"]}
const SCRIPT := """
window.tiroFields = window.tiroFields || (function () {
  var all = {};
  return {
    put: function (id, type, mode, auto, hint, longest, call) {
      var el = document.createElement('input');
      el.type = type; el.inputMode = mode; el.autocomplete = auto; el.name = auto; el.placeholder = hint;
      el.setAttribute('aria-label', hint); el.maxLength = longest; el.autocapitalize = 'none'; el.spellcheck = false;
      el.style.cssText = 'position:fixed;z-index:20;margin:0;padding:0;border:0;outline:0;background:transparent;color:#5a3418;' +
        'font-family:system-ui,sans-serif;font-weight:600;border-radius:0;box-sizing:border-box;';
      el.addEventListener('keydown', function (e) { e.stopPropagation(); if (e.key === 'Enter') { e.preventDefault(); call('enter'); } });
      el.addEventListener('keyup', function (e) { e.stopPropagation(); });
      el.addEventListener('focus', function () { call('focus'); });
      el.addEventListener('blur', function () { call('blur'); window.scrollTo(0, 0); });
      document.body.appendChild(el); all[id] = el;
    },
    place: function (id, x, y, w, h, px, seen) {
      var s = all[id].style, kx = innerWidth, ky = innerHeight;
      s.left = x * kx + 'px'; s.top = y * ky + 'px'; s.width = w * kx + 'px'; s.height = h * ky + 'px';
      s.fontSize = Math.max(16, px * ky) + 'px'; s.visibility = seen ? 'visible' : 'hidden';
    },
    get: function (id) { return all[id] ? all[id].value : ''; },
    set: function (id, value) { all[id].value = value; },
    type: function (id, type) { all[id].type = type; },
    focus: function (id) { all[id].focus(); },
    blur: function (id) { all[id].blur(); },
    drop: function (id) { if (all[id]) { all[id].remove(); delete all[id]; } },
    keyboard: function () { var v = window.visualViewport; return v ? Math.max(0, 1 - (v.height + v.offsetTop) / innerHeight) : 0; }
  };
})();
"""

static var fake_keyboard := -1.0  # fotos e testes: altura do teclado, em unidades da tela do jogo

var kind: Kind
var hint := ""
var text: String:
	get:
		return str(_web.get(_id)) if _web != null else _edit.text
	set(value):
		if _web != null:
			_web.set(_id, value)
		else:
			_edit.text = value

var _edit: LineEdit
var _eye: Button
var _web: JavaScriptObject
var _web_call: JavaScriptObject
var _id := ""
var _shown := false
var _on := false
var _last := Rect2()
var _seen := false


static func make(node_name: String, field_kind: Kind, field_hint: String) -> AccountField:
	var field := AccountField.new()
	field.name = node_name
	field.kind = field_kind
	field.hint = field_hint
	field._build()
	return field


## Quanto o teclado cobre embaixo, em unidades da tela do jogo.
static func keyboard() -> float:
	if fake_keyboard >= 0.0:
		return fake_keyboard
	var high := FrameCard.screen().y
	if OS.has_feature("web"):
		var fields := JavaScriptBridge.get_interface("tiroFields")
		return float(fields.keyboard()) * high if fields != null else 0.0
	return float(DisplayServer.virtual_keyboard_get_height()) * high / maxf(1.0, float(DisplayServer.window_get_size().y))


func is_secret() -> bool:
	return kind in [Kind.PASSWORD, Kind.NEW_PASSWORD]


func is_on() -> bool:
	return _on


func focus() -> void:
	if _web != null:
		_web.focus(_id)
	else:
		_edit.grab_focus()


func blur() -> void:
	if _web != null:
		_web.blur(_id)
	elif _edit.has_focus():
		_edit.release_focus()


func _build() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	_edit = LineEdit.new()
	_edit.name = "Edit"
	_edit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for state: String in ["normal", "read_only"]:
		_edit.add_theme_stylebox_override(state, _look(Palette.LINE))
	_edit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_edit.add_theme_font_override("font", preload("res://assets/fonts/font_body.tres"))
	_edit.add_theme_font_size_override("font_size", PX)
	_edit.add_theme_color_override("font_color", Palette.WOOD_INK)
	_edit.add_theme_color_override("caret_color", Palette.WOOD_INK)
	_edit.add_theme_color_override("font_placeholder_color", Color(Palette.INK_SOFT, 0.7))
	_edit.add_theme_color_override("selection_color", Color(Palette.HONEY, 0.45))
	_edit.max_length = LONGEST[kind]
	_edit.virtual_keyboard_type = KEYS[kind]
	_edit.context_menu_enabled = false
	_edit.caret_blink = true
	_edit.secret = is_secret()
	_edit.text_submitted.connect(func(_value: String) -> void: submitted.emit())
	_edit.focus_entered.connect(_set_on.bind(true))
	_edit.focus_exited.connect(_set_on.bind(false))
	add_child(_edit)
	if is_secret():
		_eye = Button.new()
		_eye.name = "Eye"
		_eye.focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			_eye.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_eye.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		_eye.offset_left = -EYE
		_eye.expand_icon = true
		_eye.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_eye.add_theme_constant_override("icon_max_width", 24)
		for tint: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
			_eye.add_theme_color_override(tint, Palette.INK_SOFT)
		_eye.pressed.connect(func() -> void: _show_secret(not _shown))
		add_child(_eye)
		_show_secret(false)
	if OS.has_feature("web"):
		_build_web()
	else:
		_edit.placeholder_text = hint


func _look(line: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.border_color = line
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.content_margin_left = PAD
	style.content_margin_right = EYE if is_secret() else PAD
	return style


func _set_on(on: bool) -> void:
	_on = on
	_edit.add_theme_stylebox_override("normal", _look(Palette.HONEY if on else Palette.LINE))
	if on:
		focused.emit()


func _show_secret(shown: bool) -> void:
	_shown = shown
	_eye.icon = UiKit.ctl_icon("eye" if shown else "eye_off")
	_edit.secret = not shown
	if _web != null:
		_web.type(_id, "text" if shown else "password")


## O desenho do campo continua sendo o do jogo; por cima dele fica o campo do navegador, sem fundo.
func _build_web() -> void:
	JavaScriptBridge.eval(SCRIPT, true)
	_web = JavaScriptBridge.get_interface("tiroFields")
	if _web == null:
		_edit.placeholder_text = hint
		return
	_id = "f%d" % get_instance_id()
	_edit.editable = false
	_edit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_web_call = JavaScriptBridge.create_callback(_on_web)
	_web.put(_id, WEB[kind][0], WEB[kind][1], WEB[kind][2], hint, LONGEST[kind], _web_call)


func _on_web(args: Array) -> void:
	match str(args[0]):
		"enter":
			submitted.emit()
		"focus":
			_set_on(true)
		"blur":
			_set_on(false)


func _process(_delta: float) -> void:
	if _web == null:
		return
	var box := get_global_rect()
	box.position.x += PAD
	box.size.x -= PAD + (EYE if is_secret() else PAD)
	var seen := is_visible_in_tree()
	if box == _last and seen == _seen:
		return
	_last = box
	_seen = seen
	var screen := FrameCard.screen()
	_web.place(_id, box.position.x / screen.x, box.position.y / screen.y, box.size.x / screen.x, box.size.y / screen.y, PX / screen.y, seen)


func _exit_tree() -> void:
	if _web != null:
		_web.drop(_id)
