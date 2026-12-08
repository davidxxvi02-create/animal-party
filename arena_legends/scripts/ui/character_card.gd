class_name CharacterCard
extends Button
## Tarjeta de personaje en la pantalla de selección.

var data: CharacterData

@onready var bg: Panel = $Bg
@onready var portrait: TextureRect = $Portrait
@onready var name_label: Label = $Name
@onready var title_label: Label = $Title
@onready var p_tags: Label = $Tags


func setup(c: CharacterData) -> void:
	data = c


func _ready() -> void:
	portrait.texture = data.portrait_full
	name_label.text = data.display_name.to_upper()
	name_label.add_theme_color_override("font_color", data.color.lightened(0.3))
	title_label.text = data.title
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.2, 0.92)
	sb.border_color = data.color.darkened(0.2)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.skew = Vector2(0.08, 0)
	bg.add_theme_stylebox_override("panel", sb)
	focus_entered.connect(func(): _hover(true))
	focus_exited.connect(func(): _hover(false))
	mouse_entered.connect(func(): grab_focus())
	set_tags("")


func set_tags(t: String) -> void:
	p_tags.text = t
	p_tags.visible = t != ""


func _hover(on: bool) -> void:
	var sb := bg.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_color = data.color.lightened(0.4) if on else data.color.darkened(0.2)
	sb.bg_color = Color(data.color.darkened(0.6), 0.95) if on else Color(0.07, 0.09, 0.2, 0.92)
	portrait.pivot_offset = portrait.size * Vector2(0.5, 1.0)
	var tw := create_tween()
	tw.tween_property(portrait, "scale", Vector2(1.08, 1.08) if on else Vector2.ONE, 0.12)
	if on:
		Audio.play(&"ui_move", -8.0)
