class_name StageData
extends Resource
## Escenario: imagen de fondo con las plataformas pintadas y su colisión en
## coordenadas normalizadas (0..1 sobre la imagen), así el arte puede
## sustituirse por una versión HD sin tocar la geometría.

@export var id: StringName
@export var display_name: String
@export var background: Texture2D
@export var thumbnail: Texture2D
## Ancho del escenario en píxeles de mundo (la altura sale de la proporción de la imagen).
@export var world_width: float = 1800.0
## Plataforma principal sólida: x0, x1, y de la superficie, y del fondo.
@export var main_platform: Vector4 = Vector4(0.1, 0.9, 0.64, 0.8)
## Plataformas atravesables: (x0, x1, y).
@export var soft_platforms: PackedVector3Array
## Puntos de aparición (normalizados).
@export var spawn_points: PackedVector2Array
## Distancia de las zonas de eliminación fuera del borde del fondo (x, y).
@export var blast_margin: Vector2 = Vector2(240, 260)
@export var music: AudioStream
@export var particles_color: Color = Color(1, 1, 1, 0.7)


func world_size() -> Vector2:
	if background == null:
		return Vector2(world_width, world_width * 0.6)
	return Vector2(world_width, world_width * background.get_height() / float(background.get_width()))
