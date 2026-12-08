class_name HUD
extends CanvasLayer
## Marcadores de daño porcentual, barras de daño, vidas, indicadores fuera de pantalla y pausa.

signal pause_pressed

const TITLE_FONT := preload("res://assets/fonts/bangers.woff2")

var arena: MatchArena
var fighters: Array[Fighter] = []
var _panels: Array[Dictionary] = []
var _indicators: Array[Control] = []

@onready var panels_box: HBoxContainer = $Root/Panels
@onready var indicators_root: Control = $Root/Indicators
@onready var pause_button: TextureButton = $Root/PauseButton


func setup(p_arena: MatchArena, p_fighters: Array[Fighter]) -> void:
	arena = p_arena
	fighters = p_fighters
	pause_button.pressed.connect(func(): pause_pressed.emit())
	for i in fighters.size():
		var f := fighters[i]
		_panels.append(_make_panel(f, i))
		_indicators.append(_make_indicator(f))
		if i == 0:
			var spacer := Control.new()
			spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			panels_box.add_child(spacer)
	refresh()


func _make_panel(f: Fighter, i: int) -> Dictionary:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.16, 0.78)
	sb.border_color = f.data.color
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 10
	sb.content_margin_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(330, 0)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	panel.add_child(hb)
	var head := TextureRect.new()
	head.texture = f.data.head
	head.custom_minimum_size = Vector2(78, 78)
	head.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	head.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if i == 1:
		head.flip_h = true
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	var name_l := Label.new()
	name_l.text = f.data.display_name.to_upper() + ("  CPU" if f.controller is AIController else "  P%d" % (i + 1))
	name_l.add_theme_font_size_override("font_size", 20)
	name_l.add_theme_color_override("font_color", f.data.color.lightened(0.35))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dmg := Label.new()
	dmg.add_theme_font_override("font", TITLE_FONT)
	dmg.add_theme_font_size_override("font_size", 44)
	dmg.add_theme_constant_override("outline_size", 10)
	dmg.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	dmg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dmg.custom_minimum_size = Vector2(110, 0)
	top.add_child(name_l)
	top.add_child(dmg)
	var bar := ProgressBar.new()
	bar.max_value = 200
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.15, 0.17, 0.3)
	bg.set_corner_radius_all(7)
	var fill := StyleBoxFlat.new()
	fill.bg_color = f.data.color
	fill.set_corner_radius_all(7)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	var stocks := HBoxContainer.new()
	stocks.add_theme_constant_override("separation", 4)
	for s in f.stocks:
		var icon := TextureRect.new()
		icon.texture = f.data.head
		icon.custom_minimum_size = Vector2(24, 24)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		stocks.add_child(icon)
	vb.add_child(top)
	vb.add_child(bar)
	vb.add_child(stocks)
	if i == 0:
		hb.add_child(head)
		hb.add_child(vb)
	else:
		hb.add_child(vb)
		hb.add_child(head)
		stocks.alignment = BoxContainer.ALIGNMENT_END
	panels_box.add_child(panel)
	return {"damage": dmg, "bar": bar, "fill": fill, "stocks": stocks, "last": -1.0, "panel": panel}


func _make_indicator(f: Fighter) -> Control:
	var c := Control.new()
	c.size = Vector2(64, 64)
	c.pivot_offset = Vector2(32, 32)
	var ring := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.16, 0.85)
	sb.border_color = f.data.color
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(32)
	ring.add_theme_stylebox_override("panel", sb)
	ring.size = Vector2(64, 64)
	c.add_child(ring)
	var head := TextureRect.new()
	head.texture = f.data.head
	head.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	head.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.position = Vector2(6, 6)
	head.size = Vector2(52, 52)
	c.add_child(head)
	c.visible = false
	indicators_root.add_child(c)
	return c


static func damage_color(d: float) -> Color:
	var stops := [[0.0, Color(1, 1, 1)], [50.0, Color(1, 0.93, 0.4)], [100.0, Color(1, 0.6, 0.15)],
		[150.0, Color(1, 0.2, 0.15)], [220.0, Color(0.6, 0.05, 0.08)]]
	for k in range(1, stops.size()):
		if d <= stops[k][0]:
			var t: float = (d - stops[k - 1][0]) / (stops[k][0] - stops[k - 1][0])
			return (stops[k - 1][1] as Color).lerp(stops[k][1], t)
	return stops[-1][1]


func refresh() -> void:
	for i in fighters.size():
		var f := fighters[i]
		var p := _panels[i]
		var lbl: Label = p["damage"]
		var d := roundf(f.damage)
		lbl.text = "%d%%" % int(d)
		lbl.add_theme_color_override("font_color", damage_color(d))
		(p["bar"] as ProgressBar).value = d
		(p["fill"] as StyleBoxFlat).bg_color = f.data.color.lerp(damage_color(d), clampf(d / 150.0, 0, 1) * 0.6)
		var stocks: HBoxContainer = p["stocks"]
		for s in stocks.get_child_count():
			var icon := stocks.get_child(s) as TextureRect
			icon.modulate = Color(1, 1, 1, 1) if s < f.stocks else Color(0.2, 0.2, 0.25, 0.5)
		if d > p["last"] and p["last"] >= 0.0:
			lbl.pivot_offset = lbl.size * 0.5
			lbl.scale = Vector2(1.35, 1.35)
			var tw := lbl.create_tween()
			tw.tween_property(lbl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
			var sh := (p["panel"] as Control).create_tween()
			var x0 := (p["panel"] as Control).position.x
			sh.tween_property(p["panel"], "position:x", x0 + 6, 0.03)
			sh.tween_property(p["panel"], "position:x", x0 - 6, 0.05)
			sh.tween_property(p["panel"], "position:x", x0, 0.03)
		p["last"] = d


func _process(_delta: float) -> void:
	if arena == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var xf := get_viewport().get_canvas_transform()
	for i in fighters.size():
		var f := fighters[i]
		var ind := _indicators[i]
		if f.is_dead():
			ind.visible = false
			continue
		var sp := xf * (f.global_position + Vector2(0, -60))
		var inside := Rect2(Vector2.ZERO, vs).grow(-10).has_point(sp)
		ind.visible = not inside
		if not inside:
			var cp := Vector2(clampf(sp.x, 40, vs.x - 40), clampf(sp.y, 130, vs.y - 40))
			ind.position = cp - ind.size * 0.5
			var dist := sp.distance_to(cp)
			var s := clampf(1.0 - dist / 1600.0, 0.55, 1.0)
			ind.scale = Vector2(s, s)
