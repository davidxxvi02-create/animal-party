class_name TouchControls
extends CanvasLayer
## Controles táctiles multitáctiles: joystick flotante a la izquierda y 4 botones a la derecha.

const BUTTONS := {
	&"attack": {"tex": "btn_attack", "pos": Vector2(-290, -250), "r": 64.0},
	&"jump": {"tex": "btn_jump", "pos": Vector2(-140, -275), "r": 60.0},
	&"dodge": {"tex": "btn_dodge", "pos": Vector2(-320, -108), "r": 58.0},
	&"strong": {"tex": "btn_strong", "pos": Vector2(-160, -118), "r": 64.0},
}
const JOY_RADIUS := 110.0
const JOY_HOME := Vector2(200, -190)

var _joy_index := -1
var _joy_center := Vector2.ZERO
var _btn_by_touch := {}
var _btn_nodes := {}

@onready var root: Control = $Root
@onready var joy_base: TextureRect = $Root/JoyBase
@onready var joy_knob: TextureRect = $Root/JoyBase/Knob


func _ready() -> void:
	for b in BUTTONS:
		var t := TextureRect.new()
		t.texture = load("res://assets/ui/%s.png" % BUTTONS[b]["tex"])
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		var d: float = BUTTONS[b]["r"] * 2.0
		t.size = Vector2(d, d)
		t.pivot_offset = t.size * 0.5
		t.modulate = Color(1, 1, 1, 0.62)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(t)
		_btn_nodes[b] = t
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	for b in _btn_nodes:
		var t: TextureRect = _btn_nodes[b]
		t.position = vs + (BUTTONS[b]["pos"] as Vector2) - t.size * 0.5
	_place_joy(Vector2(JOY_HOME.x, vs.y + JOY_HOME.y))


func _place_joy(center: Vector2) -> void:
	_joy_center = center
	joy_base.size = Vector2(JOY_RADIUS * 2, JOY_RADIUS * 2)
	joy_base.position = center - joy_base.size * 0.5
	joy_knob.size = Vector2(92, 92)
	joy_knob.position = joy_base.size * 0.5 - joy_knob.size * 0.5


func _button_at(p: Vector2) -> StringName:
	var best := &""
	var bd := INF
	for b in _btn_nodes:
		var t: TextureRect = _btn_nodes[b]
		var c := t.position + t.size * 0.5
		var d := c.distance_to(p)
		if d < float(BUTTONS[b]["r"]) * 1.25 and d < bd:
			bd = d
			best = b
	return best


func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return
	var vs := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			var b := _button_at(e.position)
			if b != &"":
				_btn_by_touch[e.index] = b
				Game.touch.press(b)
				_set_pressed(b, true)
				get_viewport().set_input_as_handled()
			elif e.position.x < vs.x * 0.45 and e.position.y > vs.y * 0.25 and _joy_index == -1:
				_joy_index = e.index
				_place_joy(e.position)
				_update_stick(e.position)
				get_viewport().set_input_as_handled()
		else:
			if e.index == _joy_index:
				_joy_index = -1
				Game.touch.stick = Vector2.ZERO
				_place_joy(Vector2(JOY_HOME.x, vs.y + JOY_HOME.y))
				joy_base.modulate.a = 0.6
			elif _btn_by_touch.has(e.index):
				var b2: StringName = _btn_by_touch[e.index]
				_btn_by_touch.erase(e.index)
				Game.touch.release(b2)
				_set_pressed(b2, false)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _joy_index:
			_update_stick(d.position)
			get_viewport().set_input_as_handled()


func _update_stick(p: Vector2) -> void:
	var v := (p - _joy_center) / JOY_RADIUS
	if v.length() > 1.0:
		v = v.normalized()
	Game.touch.stick = v
	joy_knob.position = joy_base.size * 0.5 - joy_knob.size * 0.5 + v * JOY_RADIUS * 0.7
	joy_base.modulate.a = 0.9


func _set_pressed(b: StringName, on: bool) -> void:
	var t: TextureRect = _btn_nodes[b]
	t.scale = Vector2(0.88, 0.88) if on else Vector2.ONE
	t.modulate = Color(1.3, 1.3, 1.5, 1.0) if on else Color(1, 1, 1, 0.62)
