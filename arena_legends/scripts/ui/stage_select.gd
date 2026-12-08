extends Control
## Selección de escenario.

@onready var grid: GridContainer = $Grid
@onready var name_label: Label = $StageName
@onready var preview: TextureRect = $Preview


func _ready() -> void:
	var first: Button = null
	for s in Game.stages:
		var b := Button.new()
		b.custom_minimum_size = Vector2(300, 190)
		b.focus_mode = Control.FOCUS_ALL
		var tr := TextureRect.new()
		tr.texture = s.thumbnail
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = 6
		tr.offset_top = 6
		tr.offset_right = -6
		tr.offset_bottom = -40
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tr)
		var l := Label.new()
		l.text = s.display_name
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -38
		l.offset_bottom = -4
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		b.pressed.connect(_choose.bind(s))
		b.focus_entered.connect(_show.bind(s))
		b.mouse_entered.connect(b.grab_focus)
		grid.add_child(b)
		if first == null:
			first = b
	var rnd := $Buttons/Random as Button
	rnd.pressed.connect(func(): _choose(Game.stages[randi() % Game.stages.size()]))
	($Buttons/Back as Button).pressed.connect(_back)
	first.grab_focus()
	_show(Game.stages[0])


func _show(s: StageData) -> void:
	Audio.play(&"ui_move", -8.0)
	name_label.text = s.display_name.to_upper()
	preview.texture = s.background


func _choose(s: StageData) -> void:
	Audio.play(&"ui_confirm")
	Game.stage = s
	Game.change_scene(Game.MATCH)


func _back() -> void:
	Audio.play(&"ui_back")
	Game.change_scene(Game.CHARACTER_SELECT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
