extends Control
## Selección de personajes: P1 elige y luego el rival (CPU o jugador 2).

const CARD := preload("res://scenes/ui/character_card.tscn")
const DIFF_NAMES := ["", "FÁCIL", "NORMAL", "DIFÍCIL"]

var _slot := 0
var _picks: Array[CharacterData] = [null, null]
var _cards: Array[CharacterCard] = []

@onready var grid: HBoxContainer = $Cards
@onready var prompt: Label = $Prompt
@onready var preview: Array = [$P1Preview, $P2Preview]
@onready var rival_btn: Button = $Options/Rival
@onready var diff_btn: Button = $Options/Difficulty
@onready var stocks_btn: Button = $Options/Stocks
@onready var random_btn: Button = $Options/Random
@onready var back_btn: Button = $Back


func _ready() -> void:
	Audio.play_music(Audio.MENU_MUSIC)
	for c in Game.characters:
		var card := CARD.instantiate() as CharacterCard
		card.setup(c)
		grid.add_child(card)
		card.pressed.connect(_pick.bind(c))
		_cards.append(card)
	rival_btn.pressed.connect(func():
		if Game.is_mobile():
			return
		Game.p2_is_cpu = not Game.p2_is_cpu
		Audio.play(&"ui_move")
		_refresh())
	diff_btn.pressed.connect(func():
		Game.cpu_level = Game.cpu_level % 3 + 1
		Audio.play(&"ui_move")
		_refresh())
	stocks_btn.pressed.connect(func():
		Game.stocks = Game.stocks % 5 + 1
		Audio.play(&"ui_move")
		_refresh())
	random_btn.pressed.connect(func(): _pick(Game.random_character()))
	back_btn.pressed.connect(_back)
	_cards[0].grab_focus()
	_refresh()


func _pick(c: CharacterData) -> void:
	Audio.play(&"ui_confirm")
	_picks[_slot] = c
	var pv: Control = preview[_slot]
	pv.scale = Vector2(1.06, 1.06)
	pv.create_tween().tween_property(pv, "scale", Vector2.ONE, 0.15)
	if _slot == 0:
		_slot = 1
		_refresh()
	else:
		Game.p1_character = _picks[0]
		Game.p2_character = _picks[1]
		_refresh()
		Game.change_scene(Game.STAGE_SELECT)


func _back() -> void:
	Audio.play(&"ui_back")
	if _slot == 1:
		_slot = 0
		_picks = [null, null]
		_refresh()
	else:
		Game.change_scene(Game.MAIN_MENU)


func _refresh() -> void:
	var rival := "CPU" if Game.p2_is_cpu else "JUGADOR 2"
	prompt.text = "JUGADOR 1: ELIGE TU LUCHADOR" if _slot == 0 else "%s: ELIGE LUCHADOR" % rival
	rival_btn.text = "Rival: " + rival
	rival_btn.disabled = Game.is_mobile()
	diff_btn.text = "CPU: " + DIFF_NAMES[Game.cpu_level]
	diff_btn.visible = Game.p2_is_cpu
	stocks_btn.text = "Vidas: %d" % Game.stocks
	for i in 2:
		_fill_preview(preview[i], _picks[i], i)
	for card in _cards:
		var tags := []
		if _picks[0] == card.data: tags.append("P1")
		if _picks[1] == card.data: tags.append("CPU" if Game.p2_is_cpu else "P2")
		card.set_tags(" · ".join(tags))


func _fill_preview(pv: Control, c: CharacterData, i: int) -> void:
	var portrait: TextureRect = pv.get_node("Portrait")
	var name_l: Label = pv.get_node("Name")
	var desc: Label = pv.get_node("Desc")
	var stats: VBoxContainer = pv.get_node("Stats")
	for ch in stats.get_children():
		ch.queue_free()
	var who := "P1" if i == 0 else ("CPU" if Game.p2_is_cpu else "P2")
	if c == null:
		portrait.texture = null
		name_l.text = who + "  ?"
		name_l.add_theme_color_override("font_color", Color(0.7, 0.75, 0.9))
		desc.text = "Eligiendo..." if _slot == i else ""
		return
	portrait.texture = c.portrait_bust
	name_l.text = "%s  %s" % [who, c.display_name.to_upper()]
	name_l.add_theme_color_override("font_color", c.color.lightened(0.3))
	desc.text = c.description
	for st in [["Poder", c.stat_power], ["Velocidad", c.stat_speed], ["Alcance", c.stat_range]]:
		stats.add_child(_stat_row(st[0], st[1], c.color))


func _stat_row(label: String, value: int, color: Color) -> Control:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(70, 0)
	l.add_theme_font_size_override("font_size", 13)
	var bar := ProgressBar.new()
	bar.max_value = 5
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(66, 10)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.15, 0.17, 0.3)
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
	row.add_child(l)
	row.add_child(bar)
	return row


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
