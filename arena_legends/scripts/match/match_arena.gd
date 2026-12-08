class_name MatchArena
extends Node2D
## Partida: construye el escenario desde StageData, crea los luchadores,
## gestiona cuenta atrás, golpes, KOs, reapariciones, pausa y final.

const FIGHTER_SCENE_PATH := "res://scenes/fighter/fighter.tscn"
const FX_EXPLOSION := preload("res://assets/fx/explosion.png")
const FX_SPARK := preload("res://assets/fx/spark.png")
const FX_RING := preload("res://assets/fx/ring_purple.png")
const FX_STREAK := preload("res://assets/fx/streak_blue.png")
const RESPAWN_DELAY := 1.6

## Para probar la escena directamente (F6) sin pasar por los menús.
@export var test_stage: StageData
@export var test_p1: CharacterData
@export var test_p2: CharacterData

var stage: StageData
var fighters: Array[Fighter] = []
var stage_rect: Rect2
var blast_rect: Rect2
var main_rect: Rect2
var running := false
var finished := false

@onready var background: Sprite2D = $Background
@onready var platforms: Node2D = $Platforms
@onready var fighters_root: Node2D = $Fighters
@onready var projectiles_root: Node2D = $Projectiles
@onready var fx_root: Node2D = $FX
@onready var particles: CPUParticles2D = $Ambient
@onready var camera: MatchCamera = $Camera
@onready var hud: HUD = $HUD
@onready var touch: TouchControls = $TouchControls
@onready var countdown: Label = $Overlay/Countdown
@onready var banner: Label = $Overlay/Banner
@onready var pause_menu: Control = $Overlay/PauseMenu


func _ready() -> void:
	stage = test_stage if test_stage else Game.stage
	_build_stage()
	_spawn_fighters()
	hud.setup(self, fighters)
	camera.setup(stage_rect, fighters)
	touch.visible = Game.show_touch
	Game.touch.reset()
	pause_menu.visible = false
	banner.visible = false
	$Overlay/PauseMenu/Panel/VBox/Resume.pressed.connect(_toggle_pause)
	$Overlay/PauseMenu/Panel/VBox/Restart.pressed.connect(func(): Game.change_scene(Game.MATCH))
	$Overlay/PauseMenu/Panel/VBox/Quit.pressed.connect(func(): Game.change_scene(Game.MAIN_MENU))
	hud.pause_pressed.connect(_toggle_pause)
	Audio.play_music(stage.music if stage.music else Audio.BATTLE_MUSIC)
	_countdown()


func _build_stage() -> void:
	var ws := stage.world_size()
	stage_rect = Rect2(Vector2.ZERO, ws)
	background.texture = stage.background
	background.centered = false
	background.scale = Vector2.ONE * (ws.x / stage.background.get_width())
	blast_rect = stage_rect.grow_individual(stage.blast_margin.x, stage.blast_margin.y + 220.0,
		stage.blast_margin.x, stage.blast_margin.y)
	var m := stage.main_platform
	main_rect = Rect2(m.x * ws.x, m.z * ws.y, (m.y - m.x) * ws.x, (m.w - m.z) * ws.y)
	_add_platform(main_rect, false)
	for p in stage.soft_platforms:
		_add_platform(Rect2(p.x * ws.x, p.z * ws.y, (p.y - p.x) * ws.x, 18.0), true)
	particles.position = Vector2(ws.x * 0.5, -40)
	particles.emission_rect_extents = Vector2(ws.x * 0.5, 20)
	particles.color = stage.particles_color


func _add_platform(r: Rect2, soft: bool) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 2 if soft else 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.get_center()
	cs.one_way_collision = soft
	body.add_child(cs)
	if soft:
		body.add_to_group(&"soft_platform")
	platforms.add_child(body)


func _spawn_fighters() -> void:
	var chars: Array[CharacterData] = [
		test_p1 if test_p1 else Game.p1_character,
		test_p2 if test_p2 else Game.p2_character,
	]
	var scene := load(FIGHTER_SCENE_PATH) as PackedScene
	for i in 2:
		var f := scene.instantiate() as Fighter
		var ctrl: FighterController
		if i == 0 and Game.demo:
			ctrl = AIController.new(3)
		elif i == 0:
			ctrl = HumanController.new(1, Game.show_touch)
		elif Game.p2_is_cpu:
			ctrl = AIController.new(Game.cpu_level)
		else:
			ctrl = HumanController.new(2, false)
		f.setup(chars[i], i, ctrl, self, Game.stocks)
		f.global_position = spawn_point(i)
		f.facing = 1 if i == 0 else -1
		fighters_root.add_child(f)
		f.knocked_out.connect(_on_ko)
		fighters.append(f)


func spawn_point(i: int) -> Vector2:
	var ws := stage_rect.size
	if i < stage.spawn_points.size():
		return stage.spawn_points[i] * ws
	return Vector2(main_rect.get_center().x, main_rect.position.y - 200.0)


func closest_opponent(f: Fighter) -> Fighter:
	var best: Fighter = null
	var bd := INF
	for o in fighters:
		if o == f or o.is_dead():
			continue
		var d := o.global_position.distance_squared_to(f.global_position)
		if d < bd:
			bd = d
			best = o
	return best


# Empuje suave para que dos luchadores en el suelo no queden uno encima del otro.
func _physics_process(delta: float) -> void:
	for i in fighters.size():
		for j in range(i + 1, fighters.size()):
			var a := fighters[i]
			var b := fighters[j]
			if a.is_dead() or b.is_dead():
				continue
			var d := b.global_position - a.global_position
			if absf(d.x) < 40.0 and absf(d.y) < 50.0:
				var dir := signf(d.x) if d.x != 0.0 else (1.0 if i % 2 == 0 else -1.0)
				var push := (40.0 - absf(d.x)) * 6.0 * delta
				a.position.x -= dir * push
				b.position.x += dir * push


# ------------------------------------------------------------- flujo
func _countdown() -> void:
	running = false
	for f in fighters:
		f.input_enabled = false
	for t in ["3", "2", "1"]:
		_show_count(t, Color(1, 1, 1))
		Audio.play(&"countdown", -4.0, 0.0)
		await get_tree().create_timer(0.7, false).timeout
	_show_count("¡YA!", Color(1, 0.85, 0.3))
	Audio.play(&"go", -2.0, 0.0)
	running = true
	for f in fighters:
		f.input_enabled = true
	await get_tree().create_timer(0.6, false).timeout
	var tw := create_tween()
	tw.tween_property(countdown, "modulate:a", 0.0, 0.25)


func _show_count(text: String, color: Color) -> void:
	countdown.text = text
	countdown.modulate = color
	countdown.pivot_offset = countdown.size * 0.5
	countdown.scale = Vector2(2.2, 2.2)
	var tw := create_tween()
	tw.tween_property(countdown, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func on_hit(target: Fighter, attacker: Fighter, m: MoveData, point: Vector2, kb: float) -> void:
	var col := attacker.data.color if attacker else Color.WHITE
	var rot := 0.0
	if attacker:
		rot = 0.0 if attacker.facing > 0 else PI
	if m.hit_fx:
		spawn_fx(m.hit_fx, point, 0.55 * m.hit_fx_scale, Color(1, 1, 1, 1), 0.32, rot)
	spawn_fx(FX_SPARK, point, 0.5 + kb / 2400.0, Color(col.lightened(0.4), 0.9), 0.22, randf() * TAU)
	if kb > 900.0:
		spawn_fx(FX_EXPLOSION, point, 0.5, Color(1, 1, 1, 0.9), 0.3)
	camera.add_shake(m.shake + kb / 250.0)
	hud.refresh()


func _on_ko(f: Fighter) -> void:
	# Explosión en el borde visible por donde salió
	var view := camera.visible_rect().grow(-40)
	var p := Vector2(clampf(f.global_position.x, view.position.x, view.end.x),
		clampf(f.global_position.y, view.position.y, view.end.y))
	var dir := (main_rect.get_center() - p).normalized()
	spawn_fx(FX_EXPLOSION, p, 1.6, Color(f.data.color.lightened(0.3), 1.0), 0.6, dir.angle())
	spawn_fx(FX_RING, p, 1.4, Color(1, 1, 1, 0.9), 0.6)
	spawn_fx(FX_STREAK, p + dir * 120.0, 1.6, Color(f.data.color, 0.9), 0.5, dir.angle() + PI)
	camera.add_shake(26.0)
	hud.refresh()
	_slowmo(0.35, 0.45)
	var alive := fighters.filter(func(x: Fighter) -> bool: return x.stocks > 0)
	if f.stocks <= 0 and alive.size() <= 1:
		_end_match(alive[0] if alive.size() == 1 else null)
		return
	if f.stocks > 0:
		await get_tree().create_timer(RESPAWN_DELAY, false).timeout
		if not finished:
			var sp := Vector2(main_rect.get_center().x + (randf() - 0.5) * 200.0, main_rect.position.y - 330.0)
			f.respawn(sp)
			spawn_fx(FX_RING, sp + Vector2(0, -50), 0.9, Color(f.data.color, 1.0), 0.5)
			hud.refresh()


func _slowmo(scale_: float, duration: float) -> void:
	Engine.time_scale = scale_
	await get_tree().create_timer(duration, false, false, true).timeout
	if not finished:
		Engine.time_scale = 1.0


func _end_match(winner: Fighter) -> void:
	finished = true
	running = false
	for f in fighters:
		f.input_enabled = false
	banner.text = "¡K.O.!"
	banner.visible = true
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2(3, 3)
	var tw := create_tween()
	tw.tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Engine.time_scale = 0.3
	Audio.stop_music(1.0)
	await get_tree().create_timer(0.75, true, false, true).timeout
	Engine.time_scale = 1.0
	await get_tree().create_timer(1.0, false).timeout
	var res := {"winner": -1, "stage": stage, "players": []}
	for f in fighters:
		res["players"].append({
			"character": f.data, "stocks": f.stocks, "cpu": f.controller is AIController,
			"damage_dealt": f.stats["damage_dealt"], "kos": f.stats["kos"], "falls": f.stats["falls"],
		})
	if winner:
		res["winner"] = winner.player_index
	Game.last_result = res
	Game.change_scene(Game.VICTORY)


# ------------------------------------------------------------- pausa / entrada
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not finished:
		_toggle_pause()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_F3:
		Game.show_hitboxes = not Game.show_hitboxes
		get_tree().debug_collisions_hint = Game.show_hitboxes


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not finished:
		_toggle_pause()
	elif what == NOTIFICATION_APPLICATION_PAUSED and not finished and not get_tree().paused:
		_toggle_pause()


func _toggle_pause() -> void:
	var p := not get_tree().paused
	get_tree().paused = p
	pause_menu.visible = p
	Game.touch.reset()
	Audio.play(&"ui_confirm" if p else &"ui_back", -4.0)
	if p:
		$Overlay/PauseMenu/Panel/VBox/Resume.grab_focus()


# ------------------------------------------------------------- efectos
func spawn_fx(tex: Texture2D, pos: Vector2, sc: float, color: Color, life: float, rot := 0.0,
		stretch := Vector2.ONE, additive := true) -> void:
	FX.burst(fx_root, tex, pos, sc, color, life, rot, stretch, additive)


func add_fx(node: Node2D) -> void:
	var gt := node.global_transform
	fx_root.add_child(node)
	node.global_transform = gt


func add_projectile(p: Projectile) -> void:
	projectiles_root.add_child(p)
