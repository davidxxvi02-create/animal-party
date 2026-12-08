class_name FighterInput
extends RefCounted
## Entrada abstracta de un luchador para un fotograma de física.

var move := Vector2.ZERO
var jump_pressed := false
var jump_held := false
var attack_pressed := false
var strong_pressed := false
var dodge_pressed := false
var down_pressed := false


func clear() -> void:
	move = Vector2.ZERO
	jump_pressed = false
	jump_held = false
	attack_pressed = false
	strong_pressed = false
	dodge_pressed = false
	down_pressed = false
