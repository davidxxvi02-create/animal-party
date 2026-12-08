extends Control
## Menú principal.

@onready var heroes: HBoxContainer = $Heroes
@onready var play_cpu: Button = $Menu/PlayCPU
@onready var play_2p: Button = $Menu/Play2P
@onready var controls_btn: Button = $Menu/Controls
@onready var quit_btn: Button = $Menu/Quit
@onready var controls_panel: Control = $ControlsPanel
@onready var title: Label = $Title

var _t := 0.0


func _ready() -> void:
	Audio.play_music(Audio.MENU_MUSIC)
	for c in Game.characters:
		var tr := TextureRect.new()
		tr.texture = c.portrait_full
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(170, 230)
		heroes.add_child(tr)
	play_cpu.pressed.connect(_play.bind(true))
	play_2p.pressed.connect(_play.bind(false))
	controls_btn.pressed.connect(func():
		Audio.play(&"ui_confirm")
		controls_panel.visible = true
		$ControlsPanel/VBox/Close.grab_focus())
	$ControlsPanel/VBox/Close.pressed.connect(func():
		Audio.play(&"ui_back")
		controls_panel.visible = false
		controls_btn.grab_focus())
	quit_btn.pressed.connect(func(): get_tree().quit())
	play_2p.visible = not Game.is_mobile()
	quit_btn.visible = not Game.is_mobile()
	controls_panel.visible = false
	for b in [play_cpu, play_2p, controls_btn, quit_btn]:
		(b as Button).focus_entered.connect(func(): Audio.play(&"ui_move", -8.0))
	play_cpu.grab_focus()
	title.pivot_offset = title.size * 0.5


func _process(delta: float) -> void:
	_t += delta
	for i in heroes.get_child_count():
		var c := heroes.get_child(i) as Control
		c.position.y = sin(_t * 2.0 + i * 1.3) * 6.0
	title.rotation = sin(_t * 1.2) * 0.012


func _play(vs_cpu: bool) -> void:
	Audio.play(&"ui_confirm")
	Game.p2_is_cpu = vs_cpu
	Game.change_scene(Game.CHARACTER_SELECT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if controls_panel.visible:
			controls_panel.visible = false
		else:
			get_tree().quit()
