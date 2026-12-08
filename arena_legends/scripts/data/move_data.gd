class_name MoveData
extends Resource
## Un ataque. Los tiempos van en fotogramas a 60 FPS:
## Startup (preparación) -> Active (puede causar daño) -> Recovery (recuperación).

@export var anim: StringName = &"basic"

@export_group("Tiempos (frames a 60 FPS)")
@export var startup: int = 5
@export var active: int = 3
@export var recovery: int = 10
## Fotograma de la animación en el que empieza la fase activa.
@export var active_anim_frame: int = 2

@export_group("Daño y knockback")
@export var damage: float = 6.0
@export var base_knockback: float = 260.0
## Knockback extra por cada punto de daño acumulado del rival.
@export var knockback_growth: float = 3.0
## Ángulo de lanzamiento en grados (0 = horizontal, 90 = vertical hacia arriba).
@export var angle_deg: float = 40.0
@export var hitlag_frames: int = 4

@export_group("Hitbox (local, mirando a la derecha; origen = pies)")
@export var hitbox_offset: Vector2 = Vector2(60, -55)
@export var hitbox_size: Vector2 = Vector2(90, 70)
## Impulso aplicado al empezar la fase activa.
@export var lunge: Vector2 = Vector2.ZERO

@export_group("Proyectil")
@export var projectile: bool = false
@export var projectile_texture: Texture2D
@export var projectile_speed: float = 900.0
@export var projectile_lifetime: float = 0.6
@export var projectile_scale: float = 1.0

@export_group("Efectos")
@export var swing_sfx: StringName = &"swing_light"
@export var hit_sfx: StringName = &"hit_light"
@export var hit_fx: Texture2D
@export var hit_fx_scale: float = 1.0
@export var shake: float = 4.0


func total_frames() -> int:
	return startup + active + recovery
