class_name TouchState
extends RefCounted
## Estado compartido de los controles táctiles (lo escribe TouchControls y lo lee HumanController).

var stick := Vector2.ZERO
var held := {}       # nombre -> bool
var _pressed := {}   # nombre -> bool (flanco de pulsación pendiente de consumir)


func press(button: StringName) -> void:
	_pressed[button] = true
	held[button] = true


func release(button: StringName) -> void:
	held[button] = false


func consume(button: StringName) -> bool:
	if _pressed.get(button, false):
		_pressed[button] = false
		return true
	return false


func is_held(button: StringName) -> bool:
	return held.get(button, false)


func reset() -> void:
	stick = Vector2.ZERO
	held.clear()
	_pressed.clear()
