class_name MatchCamera
extends Camera2D
## Cámara dinámica: encuadra a todos los luchadores vivos, con zoom suave,
## límites del escenario y temblor de pantalla.

const MARGIN := Vector2(420, 300)
## Zoom máximo relativo al encuadre de todo el escenario (1.0 = siempre todo el escenario).
const MAX_ZOOM_REL := 1.2

var bounds: Rect2
var targets: Array[Fighter] = []
var _shake := 0.0


func setup(p_bounds: Rect2, p_targets: Array[Fighter]) -> void:
	bounds = p_bounds
	targets = p_targets
	var z := _min_zoom()
	zoom = Vector2(z, z)
	global_position = bounds.get_center()
	make_current()


func add_shake(amount: float) -> void:
	_shake = minf(_shake + amount, 40.0)


func visible_rect() -> Rect2:
	var size := get_viewport_rect().size / zoom
	return Rect2(get_screen_center_position() - size * 0.5, size)


func _min_zoom() -> float:
	var vs := get_viewport_rect().size
	return maxf(vs.x / bounds.size.x, vs.y / bounds.size.y)


func _process(delta: float) -> void:
	if bounds.size == Vector2.ZERO:
		return
	var pts: Array[Vector2] = []
	for f in targets:
		if is_instance_valid(f) and not f.is_dead() and bounds.grow(300).has_point(f.global_position):
			pts.append(f.global_position + Vector2(0, -60))
	var r := Rect2(bounds.get_center(), Vector2.ZERO)
	if pts.size() > 0:
		r = Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			r = r.expand(p)
	r = r.grow_individual(MARGIN.x, MARGIN.y, MARGIN.x, MARGIN.y * 0.7)
	var vs := get_viewport_rect().size
	var zmin := _min_zoom()
	var z := clampf(minf(vs.x / r.size.x, vs.y / r.size.y), zmin, zmin * MAX_ZOOM_REL)
	zoom = zoom.lerp(Vector2(z, z), 1.0 - exp(-3.5 * delta))
	var half := vs / zoom.x * 0.5
	var c := r.get_center()
	c.x = clampf(c.x, bounds.position.x + half.x, bounds.end.x - half.x)
	c.y = clampf(c.y, bounds.position.y + half.y, bounds.end.y - half.y)
	global_position = global_position.lerp(c, 1.0 - exp(-5.0 * delta))
	_shake = move_toward(_shake, 0.0, 60.0 * delta)
	offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
