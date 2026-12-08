extends Control
## Pantalla de victoria con estadísticas.

@onready var bg: TextureRect = $Background
@onready var portrait: TextureRect = $Winner
@onready var title: Label = $Title
@onready var subtitle: Label = $Subtitle
@onready var stats_box: HBoxContainer = $Stats
@onready var crown: TextureRect = $Crown
@onready var glow: TextureRect = $Glow


func _ready() -> void:
	var r: Dictionary = Game.last_result
	if r.is_empty():
		r = {"winner": 0, "stage": Game.stage, "players": [
			{"character": Game.p1_character, "stocks": 2, "cpu": false, "damage_dealt": 0.0, "kos": 3, "falls": 1},
			{"character": Game.p2_character, "stocks": 0, "cpu": true, "damage_dealt": 0.0, "kos": 1, "falls": 3}]}
	var stage: StageData = r["stage"]
	bg.texture = stage.background
	var w: int = r["winner"]
	if w >= 0:
		var pw: Dictionary = r["players"][w]
		var c: CharacterData = pw["character"]
		portrait.texture = c.portrait_full
		var who := "CPU" if pw["cpu"] else "JUGADOR %d" % (w + 1)
		title.text = "¡%s GANA!" % c.display_name.to_upper()
		title.add_theme_color_override("font_color", c.color.lightened(0.35))
		subtitle.text = "%s · %s" % [who, c.title]
		glow.modulate = Color(c.color, 0.85)
	else:
		title.text = "¡EMPATE!"
		subtitle.text = ""
		crown.visible = false
	for i in r["players"].size():
		stats_box.add_child(_stat_panel(r["players"][i], i, i == w))
	($Buttons/Rematch as Button).pressed.connect(func():
		Audio.play(&"ui_confirm")
		Game.change_scene(Game.MATCH))
	($Buttons/Characters as Button).pressed.connect(func():
		Audio.play(&"ui_confirm")
		Game.change_scene(Game.CHARACTER_SELECT))
	($Buttons/Menu as Button).pressed.connect(func():
		Audio.play(&"ui_back")
		Game.change_scene(Game.MAIN_MENU))
	($Buttons/Rematch as Button).grab_focus()
	Audio.play(&"victory")
	Audio.play_music(Audio.MENU_MUSIC)
	# Entrada animada
	portrait.pivot_offset = portrait.size * Vector2(0.5, 1.0)
	portrait.scale = Vector2(0.6, 0.6)
	portrait.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(portrait, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(portrait, "modulate:a", 1.0, 0.3)
	title.pivot_offset = title.size * 0.5
	title.scale = Vector2(2.5, 2.5)
	tw.tween_property(title, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.2)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	glow.rotation = t * 0.4
	crown.position.y = 60 + sin(t * 2.5) * 6.0


func _stat_panel(p: Dictionary, i: int, is_winner: bool) -> Control:
	var c: CharacterData = p["character"]
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.16, 0.85)
	sb.border_color = c.color if is_winner else Color(0.3, 0.33, 0.5)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(300, 0)
	var hb := HBoxContainer.new()
	var head := TextureRect.new()
	head.texture = c.head
	head.custom_minimum_size = Vector2(70, 70)
	head.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	head.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var l := Label.new()
	var who := "CPU" if p["cpu"] else "P%d" % (i + 1)
	l.text = "%s · %s\nDaño causado: %d%%\nK.O.s: %d   Caídas: %d" % [who, c.display_name, int(p["damage_dealt"]), p["kos"], p["falls"]]
	l.add_theme_font_size_override("font_size", 20)
	hb.add_child(head)
	hb.add_child(l)
	panel.add_child(hb)
	return panel


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Game.change_scene(Game.MAIN_MENU)
