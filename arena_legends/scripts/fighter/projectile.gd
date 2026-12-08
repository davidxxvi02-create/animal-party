class_name Projectile
extends Area2D
## Proyectil (bala de Drake, orbe de Lyra). Golpea hurtboxes de otros luchadores.

var shooter: Fighter
var move: MoveData
var vel := Vector2.ZERO
var life := 0.6
var _done := false

@onready var sprite: Sprite2D = $Sprite


func setup(p_shooter: Fighter, p_move: MoveData, pos: Vector2, p_vel: Vector2) -> void:
	shooter = p_shooter
	move = p_move
	global_position = pos
	vel = p_vel
	life = p_move.projectile_lifetime


func _ready() -> void:
	sprite.texture = move.projectile_texture
	sprite.scale = Vector2(signf(vel.x) if vel.x != 0.0 else 1.0, 1.0) * move.projectile_scale
	if move.anim == &"basic" and shooter and shooter.data.id == &"drake":
		sprite.flip_h = true   # el destello de la hoja apunta a la izquierda
	scale = Vector2(0.3, 0.3)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.06)


func _physics_process(delta: float) -> void:
	if _done:
		return
	global_position += vel * delta
	life -= delta
	for a in get_overlapping_areas():
		var f := a.get_parent() as Fighter
		if f and f != shooter and f.can_be_hit():
			f.take_hit(shooter, move, global_position, 1 if vel.x > 0.0 else -1)
			_finish(true)
			return
	if life <= 0.0:
		_finish(false)


func _finish(hit: bool) -> void:
	_done = true
	set_deferred("monitoring", false)
	var tw := create_tween()
	if hit:
		tw.tween_property(self, "scale", Vector2(1.8, 1.8), 0.08)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.1)
	tw.tween_callback(queue_free)
