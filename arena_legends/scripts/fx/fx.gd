class_name FX
extends RefCounted
## Utilidades para efectos visuales: sprites aditivos que crecen y se desvanecen.

static var _add_mat: CanvasItemMaterial


static func additive() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


static func burst(parent: Node, tex: Texture2D, pos: Vector2, sc: float, color: Color, life: float,
		rot := 0.0, stretch := Vector2.ONE, add := true) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.global_position = pos
	s.rotation = rot
	s.modulate = color
	if add:
		s.material = additive()
	parent.add_child(s)
	s.scale = stretch * sc * 0.6
	var tw := s.create_tween().set_parallel(true)
	tw.tween_property(s, "scale", stretch * sc, life * 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, life * 0.55).set_delay(life * 0.45)
	tw.chain().tween_callback(s.queue_free)
	return s
