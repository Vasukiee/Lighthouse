class_name Moons
extends Control
## La difficoltà di una notte, o il livello di una nave: cinque lune in fila, o quante dice `most`, accese quante servono. Il numero lo legge anche chi non le vede.

const MOST := 5
const LIT := Color(1.0, 0.941, 0.784)
const DARK := Color(0.165, 0.216, 0.259)
## Quella delle notti vinte in Esperto.
const RED := Color(0.86, 0.23, 0.19)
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

## Quante sono in tutto, e il testo che le dice: da decidere prima di `count`.
var most := MOST:
	set(value):
		most = value
		update_minimum_size()
var label := "campagna.lune"
## Quelle spente, da schiarire dove lo sfondo è chiaro.
var dark := DARK

var count := 0:
	set(value):
		count = value
		accessibility_name = Db.text(label) % [count, most]
		queue_redraw()


func _get_minimum_size() -> Vector2:
	var side := SHAPE.size() * PIXEL
	return Vector2(most * side + (most - 1) * GAP_PX, side)


func _draw() -> void:
	var side := SHAPE.size() * PIXEL
	for i in most:
		draw_one(self, Vector2(i * (side + GAP_PX), 0.0), LIT if i < count else dark)


static func draw_one(item: CanvasItem, at: Vector2, colour: Color) -> void:
	for y in SHAPE.size():
		for x in SHAPE[y].length():
			if SHAPE[y][x] == "#":
				item.draw_rect(Rect2(at + Vector2(x, y) * PIXEL, Vector2(PIXEL, PIXEL)), colour)
