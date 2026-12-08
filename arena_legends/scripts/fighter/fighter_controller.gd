class_name FighterController
extends RefCounted
## Base de los controladores (humano o CPU). Rellena `input` cada fotograma de física.

var input := FighterInput.new()


func update(_fighter: Fighter, _delta: float) -> void:
	pass
