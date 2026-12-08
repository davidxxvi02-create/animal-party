extends Node
## Estado global: personajes, escenarios, selección actual, controles y cambios de escena.

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const CHARACTER_SELECT := "res://scenes/ui/character_select.tscn"
const STAGE_SELECT := "res://scenes/ui/stage_select.tscn"
const MATCH := "res://scenes/match/match.tscn"
const VICTORY := "res://scenes/ui/victory.tscn"

var characters: Array[CharacterData] = [
	preload("res://data/characters/kael.tres"),
	preload("res://data/characters/rayo.tres"),
	preload("res://data/characters/drake.tres"),
	preload("res://data/characters/lyra.tres"),
]
var stages: Array[StageData] = [
	preload("res://data/stages/templo_celestial.tres"),
	preload("res://data/stages/santuario_nocturno.tres"),
	preload("res://data/stages/ciudad_neon.tres"),
	preload("res://data/stages/bosque_encantado.tres"),
]

var p1_character: CharacterData
var p2_character: CharacterData
var p2_is_cpu := true
var cpu_level := 2          # 1 fácil, 2 normal, 3 difícil
var stocks := 3
var stage: StageData
var last_result := {}
var show_touch := false      # se activa en móviles o con el argumento --touch
var show_hitboxes := false   # F3 en partida

var touch := TouchState.new()

var _fade_layer: CanvasLayer
var _fade: ColorRect
var _changing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	p1_character = characters[0]
	p2_character = characters[1]
	stage = stages[0]
	show_touch = OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
	_setup_input()
	_setup_fade()
	get_tree().quit_on_go_back = false
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_keep_on(true)


func is_mobile() -> bool:
	return OS.has_feature("mobile")


func change_scene(path: String) -> void:
	if _changing:
		return
	_changing = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.22)
	await tw.finished
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.28)
	_changing = false


func random_character() -> CharacterData:
	return characters[randi() % characters.size()]


func _setup_fade() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.02, 0.06, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade)


# -------------------------------------------------------------- controles
const KEYMAP := {
	"p1_left": [KEY_A], "p1_right": [KEY_D], "p1_up": [KEY_W], "p1_down": [KEY_S],
	"p1_jump": [KEY_W, KEY_SPACE], "p1_attack": [KEY_J], "p1_strong": [KEY_K], "p1_dodge": [KEY_L, KEY_SHIFT],
	"p2_left": [KEY_LEFT], "p2_right": [KEY_RIGHT], "p2_up": [KEY_UP], "p2_down": [KEY_DOWN],
	"p2_jump": [KEY_UP], "p2_attack": [KEY_KP_1, KEY_COMMA], "p2_strong": [KEY_KP_2, KEY_PERIOD],
	"p2_dodge": [KEY_KP_3, KEY_SLASH],
	"pause": [KEY_ESCAPE, KEY_P],
}
const PADMAP := {
	"jump": [JOY_BUTTON_A], "attack": [JOY_BUTTON_X], "strong": [JOY_BUTTON_Y, JOY_BUTTON_B],
	"dodge": [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER],
}


func _setup_input() -> void:
	for action in KEYMAP:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.35)
		for key in KEYMAP[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	# Mandos: dispositivo 0 -> P1, dispositivo 1 -> P2
	for p in 2:
		var pre := "p%d_" % (p + 1)
		for action in PADMAP:
			for b in PADMAP[action]:
				var jb := InputEventJoypadButton.new()
				jb.button_index = b
				jb.device = p
				InputMap.action_add_event(pre + action, jb)
		var axes := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
			"up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0]}
		for dir in axes:
			var jm := InputEventJoypadMotion.new()
			jm.axis = axes[dir][0]
			jm.axis_value = axes[dir][1]
			jm.device = p
			InputMap.action_add_event(pre + dir, jm)
		var dpad := {"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT,
			"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN}
		for dir in dpad:
			var jd := InputEventJoypadButton.new()
			jd.button_index = dpad[dir]
			jd.device = p
			InputMap.action_add_event(pre + dir, jd)
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.device = -1
	InputMap.action_add_event("pause", start)
