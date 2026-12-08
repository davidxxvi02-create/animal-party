class_name CharacterData
extends Resource
## Definición completa de un luchador: arte, físicas y ataques.

@export var id: StringName
@export var display_name: String
@export var title: String
@export var color: Color = Color.WHITE
@export_multiline var description: String

@export_group("Arte")
@export var frames: SpriteFrames
## Píxel del lienzo de cada fotograma que coincide con los pies del personaje.
@export var sprite_anchor: Vector2
@export var sprite_scale: float = 1.4
@export var portrait_full: Texture2D
@export var portrait_bust: Texture2D
@export var head: Texture2D

@export_group("Movimiento")
@export var run_speed: float = 420.0
@export var air_speed: float = 380.0
@export var jump_velocity: float = 1000.0
@export var double_jump_velocity: float = 920.0
@export var weight: float = 1.0
@export var hurtbox_size: Vector2 = Vector2(54, 104)

@export_group("Ataques")
@export var basic: MoveData
@export var strong: MoveData

@export_group("Estadísticas para la UI (1-5)")
@export var stat_power: int = 3
@export var stat_speed: int = 3
@export var stat_range: int = 3
