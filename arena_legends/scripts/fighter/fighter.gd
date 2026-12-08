class_name Fighter
extends CharacterBody2D
## Luchador de plataformas: movimiento, salto/doble salto, dodge, ataques con
## hitbox/hurtbox, knockback por daño porcentual, hitlag y eliminación por caída.

signal damaged(fighter: Fighter)
signal knocked_out(fighter: Fighter)
signal respawned(fighter: Fighter)

enum State { IDLE, RUN, AIR, ATTACK, DODGE, HITSTUN, DEAD }

const GRAVITY := 2400.0
const HITSTUN_GRAVITY := 1150.0
const MAX_FALL := 1000.0
const FAST_FALL := 1550.0
const GROUND_ACCEL := 4200.0
const GROUND_FRICTION := 3200.0
const AIR_ACCEL := 2000.0
const DODGE_TIME := 0.24
const DODGE_SPEED := 760.0
const AIR_DODGE_SPEED := 660.0
const DODGE_COOLDOWN := 0.7
const COYOTE_TIME := 0.08
const BUFFER_TIME := 0.12
const RESPAWN_INVULN := 2.0
const MAX_DAMAGE := 999.0
const PLAYER_COLORS: Array[Color] = [Color(0.3, 0.75, 1.0), Color(1.0, 0.35, 0.35)]

const PROJECTILE_SCENE := "res://scenes/fighter/projectile.tscn"
const LAYER_SOFT := 2
const HURTBOX_MASK := 1 << 4   # capa 5: hurtboxes

@export var data: CharacterData

var player_index := 0
var controller: FighterController
var match_ref: MatchArena
var input_enabled := false
var stocks := 3
var damage := 0.0
var facing := 1
var state: State = State.AIR
var air_jumps := 1
var stats := {"damage_dealt": 0.0, "kos": 0, "falls": 0}
var last_hit_by: Fighter

var _air_dodge := true
var _dodge_cd := 0.0
var _invuln := 0.0
var _hitstun := 0.0
var _hitlag := 0
var _coyote := 0.0
var _buf_jump := 0.0
var _buf_attack := 0.0
var _buf_strong := 0.0
var _buf_dodge := 0.0
var _drop := 0.0
var _state_time := 0.0
var _move: MoveData
var _move_frame := 0
var _move_hits: Array[Fighter] = []
var _ghost_t := 0.0
var _squash := 0.0
var _flash := 0.0
var _last_hit_timer := 0.0
var _time := 0.0
var _no_input := FighterInput.new()

@onready var visual: Node2D = $Visual
@onready var sprite: AnimatedSprite2D = $Visual/Sprite
@onready var body_shape: CollisionShape2D = $Body
@onready var hurtbox: Area2D = $Hurtbox
@onready var hurt_shape: CollisionShape2D = $Hurtbox/Shape
@onready var hitbox: Area2D = $Hitbox
@onready var hit_shape: CollisionShape2D = $Hitbox/Shape
@onready var tag: Label = $Tag


func _ready() -> void:
	# Las formas se duplican para que cada instancia tenga las suyas.
	body_shape.shape = body_shape.shape.duplicate()
	hurt_shape.shape = hurt_shape.shape.duplicate()
	hit_shape.shape = hit_shape.shape.duplicate()
	sprite.material = sprite.material.duplicate()
	if data:
		_apply_data()


func setup(p_data: CharacterData, index: int, p_controller: FighterController, arena: MatchArena, p_stocks: int) -> void:
	data = p_data
	player_index = index
	controller = p_controller
	match_ref = arena
	stocks = p_stocks
	if is_node_ready():
		_apply_data()


func _apply_data() -> void:
	sprite.sprite_frames = data.frames
	sprite.centered = false
	sprite.offset = -data.sprite_anchor
	(hurt_shape.shape as RectangleShape2D).size = data.hurtbox_size
	hurt_shape.position = Vector2(0, -data.hurtbox_size.y * 0.5)
	tag.text = ("P%d" % (player_index + 1)) if not (controller is AIController) else "CPU"
	var pc := PLAYER_COLORS[player_index % PLAYER_COLORS.size()]
	tag.add_theme_color_override("font_color", pc.lightened(0.2))
	(sprite.material as ShaderMaterial).set_shader_parameter(&"outline_color", Color(pc, 0.9))
	_play(&"idle")


# ------------------------------------------------------------------ consultas
func is_dead() -> bool:
	return state == State.DEAD


func is_attacking() -> bool:
	return state == State.ATTACK


func can_air_dodge() -> bool:
	return _air_dodge and _dodge_cd <= 0.0


func dodge_ready() -> bool:
	return _dodge_cd <= 0.0


func can_be_hit() -> bool:
	return state != State.DEAD and state != State.DODGE and _invuln <= 0.0


func is_on_soft_platform() -> bool:
	if not is_on_floor():
		return false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider()
		if col is Node and (col as Node).is_in_group(&"soft_platform") and c.get_normal().y < -0.5:
			return true
	return false


func face(dir: float) -> void:
	if dir != 0.0:
		facing = 1 if dir > 0.0 else -1


# ------------------------------------------------------------------ bucle
func _physics_process(delta: float) -> void:
	if data == null or state == State.DEAD:
		return
	_time += delta
	var inp := _no_input
	if controller and input_enabled:
		controller.update(self, delta)
		inp = controller.input
	if _hitlag > 0:
		_hitlag -= 1
		sprite.speed_scale = 0.0
		visual.position.x = randf_range(-3, 3) if state == State.HITSTUN else 0.0
		return
	sprite.speed_scale = 1.0
	_tick_timers(delta)
	_buffer(inp)
	match state:
		State.IDLE, State.RUN:
			_ground(delta, inp)
		State.AIR:
			_air(delta, inp)
		State.ATTACK:
			_attack(delta, inp)
		State.DODGE:
			_dodge(delta)
		State.HITSTUN:
			_hurt(delta, inp)
	var was_floor := is_on_floor()
	move_and_slide()
	if not was_floor and is_on_floor() and state == State.ATTACK:
		_spawn_dust(0.6)
	_update_visual(delta)
	if match_ref and not match_ref.blast_rect.has_point(global_position):
		_die()


func _tick_timers(delta: float) -> void:
	_state_time += delta
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_invuln = maxf(0.0, _invuln - delta)
	_coyote = maxf(0.0, _coyote - delta)
	_buf_jump = maxf(0.0, _buf_jump - delta)
	_buf_attack = maxf(0.0, _buf_attack - delta)
	_buf_strong = maxf(0.0, _buf_strong - delta)
	_buf_dodge = maxf(0.0, _buf_dodge - delta)
	_flash = maxf(0.0, _flash - delta * 5.0)
	if _last_hit_timer > 0.0:
		_last_hit_timer -= delta
		if _last_hit_timer <= 0.0:
			last_hit_by = null
	if _drop > 0.0:
		_drop -= delta
		if _drop <= 0.0:
			set_collision_mask_value(LAYER_SOFT, true)


func _buffer(inp: FighterInput) -> void:
	if inp.jump_pressed: _buf_jump = BUFFER_TIME
	if inp.attack_pressed: _buf_attack = BUFFER_TIME
	if inp.strong_pressed: _buf_strong = BUFFER_TIME
	if inp.dodge_pressed: _buf_dodge = BUFFER_TIME


# ------------------------------------------------------------------ estados
func _ground(delta: float, inp: FighterInput) -> void:
	if not is_on_floor():
		_coyote = COYOTE_TIME
		_set_state(State.AIR)
		_play(&"fall")
		return
	air_jumps = 1
	_air_dodge = true
	if absf(inp.move.x) > 0.2:
		velocity.x = move_toward(velocity.x, inp.move.x * data.run_speed, GROUND_ACCEL * delta)
		face(inp.move.x)
		if state != State.RUN:
			_set_state(State.RUN)
		_play(&"run")
	else:
		velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
		if state != State.IDLE:
			_set_state(State.IDLE)
		_play(&"idle")
	velocity.y = 10.0
	if _try_actions(inp):
		return
	if inp.down_pressed and is_on_soft_platform():
		set_collision_mask_value(LAYER_SOFT, false)
		_drop = 0.25
		position.y += 3.0
		_set_state(State.AIR)


func _air(delta: float, inp: FighterInput) -> void:
	if is_on_floor() and velocity.y >= 0.0:
		_land()
		return
	_air_drift(delta, inp, 1.0)
	_apply_gravity(delta, inp)
	if _try_actions(inp):
		return
	if velocity.y > 60.0 and sprite.animation != &"double_jump":
		_play(&"fall")
	elif sprite.animation == &"double_jump" and not sprite.is_playing() and velocity.y > 0.0:
		_play(&"fall")


func _air_drift(delta: float, inp: FighterInput, factor: float) -> void:
	if absf(inp.move.x) > 0.1:
		velocity.x = move_toward(velocity.x, inp.move.x * data.air_speed * factor, AIR_ACCEL * delta)
		if state == State.AIR:
			face(inp.move.x)
	else:
		velocity.x = move_toward(velocity.x, 0.0, AIR_ACCEL * 0.35 * delta)


func _apply_gravity(delta: float, inp: FighterInput) -> void:
	var g := GRAVITY
	var max_fall := MAX_FALL
	if inp.move.y > 0.6 and velocity.y > -120.0:
		g *= 1.6
		max_fall = FAST_FALL
	elif not inp.jump_held and velocity.y < 0.0:
		g *= 1.25   # salto más corto si se suelta el botón
	velocity.y = minf(velocity.y + g * delta, max_fall)


func _try_actions(inp: FighterInput) -> bool:
	if _buf_strong > 0.0:
		_buf_strong = 0.0
		_start_move(data.strong, inp)
		return true
	if _buf_attack > 0.0:
		_buf_attack = 0.0
		_start_move(data.basic, inp)
		return true
	if _buf_dodge > 0.0 and _dodge_cd <= 0.0 and (is_on_floor() or _air_dodge):
		_buf_dodge = 0.0
		_start_dodge(inp)
		return true
	if _buf_jump > 0.0:
		if is_on_floor() or _coyote > 0.0:
			_buf_jump = 0.0
			_jump(false)
			return true
		elif air_jumps > 0:
			_buf_jump = 0.0
			_jump(true)
			return true
	return false


func _jump(double: bool) -> void:
	_coyote = 0.0
	if double:
		air_jumps -= 1
		velocity.y = -data.double_jump_velocity
		_play(&"double_jump", true)
		Audio.play(&"double_jump", -4.0)
		_spawn_fx(preload("res://assets/fx/ring_purple2.png"), global_position + Vector2(0, -10), 0.45, Color(data.color, 0.7), 0.3, Vector2(1.0, 0.35))
	else:
		velocity.y = -data.jump_velocity
		_play(&"jump", true)
		Audio.play(&"jump", -6.0)
		_spawn_dust(0.7)
	_set_state(State.AIR)


func _land() -> void:
	_squash = 1.0
	Audio.play(&"land", -10.0)
	_spawn_dust(0.55)
	_set_state(State.IDLE)
	_play(&"idle")


# ------------------------------------------------------------------ ataques
func _start_move(m: MoveData, inp: FighterInput) -> void:
	if m == null:
		return
	if absf(inp.move.x) > 0.3:
		face(inp.move.x)
	_move = m
	_move_frame = 0
	_move_hits.clear()
	_set_state(State.ATTACK)
	sprite.play(m.anim)
	sprite.pause()
	sprite.frame = 0


func _attack(delta: float, inp: FighterInput) -> void:
	var m := _move
	_move_frame += 1
	var n := sprite.sprite_frames.get_frame_count(m.anim)
	var f := 0
	if _move_frame < m.startup:
		f = int(float(_move_frame) / m.startup * m.active_anim_frame)
	else:
		var span := float(m.active + int(m.recovery * 0.6))
		f = m.active_anim_frame + int(float(_move_frame - m.startup) / span * (n - m.active_anim_frame))
	sprite.frame = clampi(f, 0, n - 1)

	if _move_frame == m.startup:
		_on_active_start(m)
	var active := _move_frame >= m.startup and _move_frame < m.startup + m.active
	hit_shape.disabled = not (active and not m.projectile)
	if active and not m.projectile:
		_check_hitbox(m)

	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * 0.7 * delta)
		velocity.y = 10.0
	else:
		_air_drift(delta, inp, 0.6)
		_apply_gravity(delta, inp)
	if _move_frame >= m.total_frames():
		hit_shape.disabled = true
		_move = null
		_set_state(State.IDLE if is_on_floor() else State.AIR)
		_play(&"idle" if is_on_floor() else &"fall")


func _on_active_start(m: MoveData) -> void:
	Audio.play(m.swing_sfx, -2.0)
	if m.lunge != Vector2.ZERO:
		velocity.x += m.lunge.x * facing
		velocity.y += m.lunge.y
	if m.projectile and match_ref:
		var p := (load(PROJECTILE_SCENE) as PackedScene).instantiate() as Projectile
		var off := Vector2(m.hitbox_offset.x * facing, m.hitbox_offset.y)
		p.setup(self, m, global_position + off, Vector2(m.projectile_speed * facing, 0))
		match_ref.add_projectile(p)


func _check_hitbox(m: MoveData) -> void:
	var off := Vector2(m.hitbox_offset.x * facing, m.hitbox_offset.y)
	var rect := hit_shape.shape as RectangleShape2D
	rect.size = m.hitbox_size
	hitbox.position = off
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = rect
	params.transform = Transform2D(0.0, global_position + off)
	params.collide_with_areas = true
	params.collide_with_bodies = false
	params.collision_mask = HURTBOX_MASK
	for r in get_world_2d().direct_space_state.intersect_shape(params, 8):
		var other := (r["collider"] as Node).get_parent() as Fighter
		if other == null or other == self or other in _move_hits or not other.can_be_hit():
			continue
		_move_hits.append(other)
		var point := (global_position + off + other.global_position + Vector2(0, -55)) * 0.5
		other.take_hit(self, m, point, facing)


func take_hit(attacker: Fighter, m: MoveData, point: Vector2, dir: int) -> void:
	damage = minf(damage + m.damage, MAX_DAMAGE)
	if attacker:
		attacker.stats["damage_dealt"] += m.damage
		last_hit_by = attacker
		_last_hit_timer = 6.0
	var kb := (m.base_knockback + damage * m.knockback_growth) / data.weight
	var ang := deg_to_rad(m.angle_deg)
	velocity = Vector2(cos(ang) * dir, -sin(ang)) * kb
	_hitstun = 0.12 + kb / 2700.0
	_move = null
	hit_shape.disabled = true
	if _drop <= 0.0:
		set_collision_mask_value(LAYER_SOFT, true)
	face(-dir)
	_set_state(State.HITSTUN)
	_play(&"hurt")
	var lag := m.hitlag_frames + int(m.damage * 0.3)
	_hitlag = lag
	if attacker:
		attacker._hitlag = lag
	_flash = 1.0
	Audio.play(m.hit_sfx)
	if match_ref:
		match_ref.on_hit(self, attacker, m, point, kb)
	damaged.emit(self)


func _hurt(delta: float, inp: FighterInput) -> void:
	_hitstun -= delta
	velocity.y = minf(velocity.y + HITSTUN_GRAVITY * delta, MAX_FALL)
	velocity.x *= pow(0.33, delta)
	# Influencia direccional leve
	velocity.x += inp.move.x * 260.0 * delta
	_ghost_t -= delta
	if velocity.length() > 900.0 and _ghost_t <= 0.0:
		_ghost_t = 0.05
		_spawn_ghost(Color(1, 1, 1, 0.35))
	if is_on_floor() and velocity.y >= 0.0 and _state_time > 0.05:
		if _hitstun > 0.15 and velocity.length() > 500.0:
			velocity.y = -absf(velocity.y) * 0.35   # rebote
			_spawn_dust(0.8)
		else:
			_hitstun = 0.0
	if _hitstun <= 0.0:
		air_jumps = maxi(air_jumps, 1)
		_air_dodge = true
		if is_on_floor():
			_set_state(State.IDLE)
			_play(&"idle")
		else:
			_set_state(State.AIR)
			_play(&"fall")


# ------------------------------------------------------------------ dodge
func _start_dodge(inp: FighterInput) -> void:
	var dir := inp.move
	var grounded := is_on_floor()
	if grounded:
		dir = Vector2(signf(dir.x) if absf(dir.x) > 0.2 else float(facing), 0.0)
		velocity = dir * DODGE_SPEED
	else:
		dir = dir.normalized() if dir.length() > 0.3 else Vector2(facing, 0)
		_air_dodge = false
		velocity = dir * AIR_DODGE_SPEED
	face(dir.x)
	_dodge_cd = DODGE_COOLDOWN
	_set_state(State.DODGE)
	_play(&"dodge", true)
	Audio.play(&"dodge", -3.0)
	_spawn_dust(0.7)


func _dodge(delta: float) -> void:
	_ghost_t -= delta
	if _ghost_t <= 0.0:
		_ghost_t = 0.035
		_spawn_ghost(Color(data.color, 0.55))
	if _state_time >= DODGE_TIME:
		velocity *= 0.35
		if is_on_floor():
			_set_state(State.IDLE)
			_play(&"idle")
		else:
			_set_state(State.AIR)
			_play(&"fall")


# ------------------------------------------------------------------ KO
func _die() -> void:
	if state == State.DEAD:
		return
	stocks -= 1
	stats["falls"] += 1
	if last_hit_by and last_hit_by != self:
		last_hit_by.stats["kos"] += 1
	_set_state(State.DEAD)
	velocity = Vector2.ZERO
	hit_shape.disabled = true
	visible = false
	hurt_shape.set_deferred("disabled", true)
	Audio.play(&"ko")
	knocked_out.emit(self)


func respawn(at: Vector2) -> void:
	global_position = at
	velocity = Vector2.ZERO
	damage = 0.0
	air_jumps = 1
	_air_dodge = true
	last_hit_by = null
	_invuln = RESPAWN_INVULN
	visible = true
	hurt_shape.set_deferred("disabled", false)
	set_collision_mask_value(LAYER_SOFT, true)
	_set_state(State.AIR)
	_play(&"fall")
	respawned.emit(self)


# ------------------------------------------------------------------ visual
func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0


func _play(anim: StringName, restart := false) -> void:
	if restart or sprite.animation != anim:
		sprite.play(anim)
	elif not sprite.is_playing() and sprite.sprite_frames.get_animation_loop(anim):
		sprite.play(anim)


func _update_visual(delta: float) -> void:
	var s := data.sprite_scale
	_squash = move_toward(_squash, 0.0, delta * 6.0)
	var sx := s * (1.0 + _squash * 0.12)
	var sy := s * (1.0 - _squash * 0.15)
	if state == State.IDLE:
		sy *= 1.0 + sin(_time * 3.2) * 0.012
	visual.scale = Vector2(sx * facing, sy)
	visual.position = Vector2.ZERO
	if state == State.RUN:
		visual.position.y = -absf(sin(_time * 13.0)) * 4.0
	var target_rot := 0.0
	if state == State.HITSTUN:
		target_rot = clampf(velocity.x / 2500.0, -0.5, 0.5)
	visual.rotation = lerp_angle(visual.rotation, target_rot, 1.0 - exp(-12.0 * delta))
	var a := 1.0
	if _invuln > 0.0:
		a = 0.45 if int(_invuln * 16.0) % 2 == 0 else 0.9
	elif state == State.DODGE:
		a = 0.65
	sprite.modulate.a = a
	var mat := sprite.material as ShaderMaterial
	mat.set_shader_parameter(&"flash", _flash)
	tag.position = Vector2(-tag.size.x * 0.5, -data.hurtbox_size.y - 34.0)


func _spawn_ghost(color: Color) -> void:
	if match_ref == null:
		return
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var g := Sprite2D.new()
	g.texture = tex
	g.centered = false
	g.offset = sprite.offset
	g.global_transform = visual.global_transform
	g.modulate = color
	match_ref.add_fx(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)


func _spawn_dust(scale_mul: float) -> void:
	_spawn_fx(preload("res://assets/fx/dust.png"), global_position + Vector2(-facing * 20, -14), 0.32 * scale_mul, Color(1, 1, 1, 0.8), 0.35, Vector2(-facing, 1), false)


func _spawn_fx(tex: Texture2D, pos: Vector2, sc: float, color: Color, life: float, stretch := Vector2.ONE, additive := true) -> void:
	if match_ref:
		match_ref.spawn_fx(tex, pos, sc, color, life, 0.0, stretch, additive)
