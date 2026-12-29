class_name Moons
extends Control
## La difficoltà di una notte: cinque lune in fila, accese quante servono. Il numero lo legge anche chi non le vede.

const MOST := 5
const LIT := Color(1.0, 0.941, 0.784)
const DARK := Color(0.165, 0.216, 0.259)
const PIXEL := 2.0
const GAP_PX := 4.0
## Una falce, un segno per quadretto.
const SHAPE: Array[String] = [
	"..####..",
	".###....",
	"###.....",
	"###.....",
	"###.....",
	"####....",
	".####.##",
	"..#####.",
]

var count := 0:
	set(value):
		count = value
		accessibility_name = Db.text("campagna.lune") % [count, MOST]
		queue_redraw()


func _get_minimum_size() -> Vector2:
	var side := SHAPE.size() * PIXEL
	return Vector2(MOST * side + (MOST - 1) * GAP_PX, side)


func _draw() -> void:
	var side := SHAPE.size() * PIXEL
	for i in MOST:
		for y in SHAPE.size():
			for x in SHAPE[y].length():
				if SHAPE[y][x] == "#":
					var place := Vector2(i * (side + GAP_PX) + x * PIXEL, y * PIXEL)
					draw_rect(Rect2(place, Vector2(PIXEL, PIXEL)), LIT if i < count else DARK)
