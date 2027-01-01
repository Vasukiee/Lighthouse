class_name SeaShips
extends Node2D
## Le due navi del cimitero viste dal faro, in preparazione: al largo, in alto ai lati dell'isola. Quella aperta ha la luce o
## gli occhi dentro, l'altra è andata a fondo.

const SHEET: Texture2D = preload("res://art/navi_mare.png")
const CELL := Vector2(64, 42)
const ASIDE_PX := 145.0
const ABOVE_PX := 105.0
enum {SHUT, LOOT, AMBUSH, SUNK}

var _ships: Array[Dictionary] = []
var _opened := -1


func _init() -> void:
	# Sotto gli occhi di chi arriva.
	z_index = -1


func show_state(s: RunState) -> void:
	_ships = Ships.offered(s)
	_opened = s.map.opened.get(s.round, -1)
	queue_redraw()


## Dove il campo è basso le navi scendono: non devono finire sotto la barra in alto.
func fit(room_px: float) -> void:
	position.y = maxf(-ABOVE_PX, CELL.y / 2.0 - room_px)


func _draw() -> void:
	for i in _ships.size():
		var look := SHUT
		if _opened >= 0:
			look = SUNK if i != _opened else AMBUSH if _ships[i].ambush > 0.0 else LOOT
		var side := -1.0 if i == 0 else 1.0
		draw_set_transform(Vector2(side * ASIDE_PX, 0.0), 0.0, Vector2(side, 1.0))
		draw_texture_rect_region(SHEET, Rect2(-CELL / 2.0, CELL), Rect2(Vector2(look, _ships[i].moons - 1) * CELL, CELL))
