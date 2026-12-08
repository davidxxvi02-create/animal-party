class_name HumanController
extends FighterController
## Teclado / mando (acciones pX_*) y, para el jugador 1, controles táctiles.

var prefix := "p1_"
var use_touch := false
var _was_down := false


func _init(player_number: int = 1, touch_enabled: bool = false) -> void:
	prefix = "p%d_" % player_number
	use_touch = touch_enabled


func update(_fighter: Fighter, _delta: float) -> void:
	var mv := Vector2(
		Input.get_axis(prefix + "left", prefix + "right"),
		Input.get_axis(prefix + "up", prefix + "down"))
	input.jump_pressed = Input.is_action_just_pressed(prefix + "jump")
	input.jump_held = Input.is_action_pressed(prefix + "jump")
	input.attack_pressed = Input.is_action_just_pressed(prefix + "attack")
	input.strong_pressed = Input.is_action_just_pressed(prefix + "strong")
	input.dodge_pressed = Input.is_action_just_pressed(prefix + "dodge")
	if use_touch:
		var t: TouchState = Game.touch
		if t.stick.length() > 0.18:
			mv = t.stick
		input.jump_pressed = input.jump_pressed or t.consume(&"jump")
		input.jump_held = input.jump_held or t.is_held(&"jump")
		input.attack_pressed = input.attack_pressed or t.consume(&"attack")
		input.strong_pressed = input.strong_pressed or t.consume(&"strong")
		input.dodge_pressed = input.dodge_pressed or t.consume(&"dodge")
	input.move = mv
	var down := mv.y > 0.6 and absf(mv.x) < 0.7
	input.down_pressed = down and not _was_down
	_was_down = down
