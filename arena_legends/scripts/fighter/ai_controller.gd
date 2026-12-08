class_name AIController
extends FighterController
## CPU: se acerca, ataca dentro de su alcance, esquiva y vuelve al escenario.

var level := 2
var target: Fighter
var _think := 0.0
var _plan_move := 0.0
var _wants_attack := false
var _wants_strong := false
var _wants_jump := false
var _wants_dodge := false
var _hold_down := false


func _init(difficulty: int = 2) -> void:
	level = clampi(difficulty, 1, 3)


func update(f: Fighter, delta: float) -> void:
	input.clear()
	var m := f.match_ref
	if m == null:
		return
	if target == null or not is_instance_valid(target) or target.is_dead():
		target = m.closest_opponent(f)
	var main: Rect2 = m.main_rect
	var pos := f.global_position
	var offstage := pos.x < main.position.x - 10 or pos.x > main.end.x + 10 or pos.y > main.position.y + 30
	# --- Recuperación: prioridad absoluta
	if offstage and not f.is_on_floor():
		var dir := signf(main.get_center().x - pos.x)
		input.move.x = dir
		var below := pos.y > main.position.y - 40
		if f.velocity.y > 80 and below:
			if f.air_jumps > 0:
				input.jump_pressed = true
			elif f.can_air_dodge():
				input.move = Vector2(dir, -0.6).normalized()
				input.dodge_pressed = true
		return
	_think -= delta
	if _think <= 0.0:
		_decide(f)
		_think = [0.0, 0.32, 0.18, 0.09][level] + randf() * 0.08
	input.move.x = _plan_move
	if _hold_down:
		input.move.y = 1.0
	if _wants_jump:
		input.jump_pressed = true
		_wants_jump = false
	if _wants_attack:
		input.attack_pressed = true
		_wants_attack = false
	if _wants_strong:
		input.strong_pressed = true
		_wants_strong = false
	if _wants_dodge:
		input.dodge_pressed = true
		_wants_dodge = false
	# No caerse por el borde persiguiendo
	var edge_margin := 40.0
	if f.is_on_floor():
		if pos.x < main.position.x + edge_margin and input.move.x < 0:
			input.move.x = 0
		if pos.x > main.end.x - edge_margin and input.move.x > 0:
			input.move.x = 0


func _decide(f: Fighter) -> void:
	_plan_move = 0.0
	_hold_down = false
	if target == null or target.is_dead():
		var c: float = f.match_ref.main_rect.get_center().x
		_plan_move = signf(c - f.global_position.x) if absf(c - f.global_position.x) > 80 else 0.0
		return
	var d := target.global_position - f.global_position
	var dist := absf(d.x)
	var ranged := f.data.basic.projectile
	var reach := f.data.basic.hitbox_offset.x + f.data.basic.hitbox_size.x * 0.5
	var strong_reach := f.data.strong.hitbox_offset.x + f.data.strong.hitbox_size.x * 0.5
	var facing_ok := signf(d.x) == f.facing or absf(d.x) < 10
	var aggression: float = [0.0, 0.35, 0.6, 0.85][level]
	# Esquivar ataques del rival cercanos
	if target.is_attacking() and dist < 200 and randf() < [0.0, 0.12, 0.3, 0.55][level] and f.dodge_ready():
		_plan_move = -signf(d.x) if randf() < 0.5 else signf(d.x)
		_wants_dodge = true
		return
	# Seguir al rival en vertical
	if d.y < -110 and randf() < 0.7:
		_wants_jump = true
	elif d.y > 110 and f.is_on_soft_platform():
		_hold_down = true
	var in_line := absf(d.y) < 70
	if ranged and in_line and dist > 140 and dist < 560 and randf() < aggression:
		_plan_move = 0.0
		f.face(signf(d.x))
		_wants_attack = true
		return
	if in_line and dist < strong_reach and target.damage > 70 and randf() < aggression * 0.8:
		f.face(signf(d.x))
		_wants_strong = true
		return
	if in_line and dist < reach + 10 and randf() < aggression + 0.15:
		f.face(signf(d.x))
		if randf() < 0.25:
			_wants_strong = true
		else:
			_wants_attack = true
		return
	if not facing_ok or dist > reach * 0.8:
		_plan_move = signf(d.x)
	if level == 1 and randf() < 0.35:
		_plan_move = 0.0
