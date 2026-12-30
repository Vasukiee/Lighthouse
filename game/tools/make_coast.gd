extends SceneTree
## Trasforma la griglia di coast_art.gd nelle immagini della costa: res://view/coast.png, i materiali, e
## res://view/coast_lit.png, la terra e la roccia alla luce. Sono spiegate in view/coast.gd.
## Uso: godot --headless --path game -s tools/make_coast.gd, poi un import del progetto.

const Art := preload("res://tools/coast_art.gd")
const MAP_PATH := "res://view/coast.png"
const LIT_PATH := "res://view/coast_lit.png"
const CELLS: int = Coast.CELLS
## I colori alla luce, nell'ordine di Coast.Kind. La luce la mette lo shader, qui sopra: mare e terra nuda
## non hanno niente, granelli e ciuffi la schiariscono o la scuriscono appena.
const LIT: Array[Color] = [
	Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.62, 0.46, 0.28, 0.16), Color(0.05, 0.035, 0.02, 0.42),
	Color("4a4338"), Color("383128"), Color("27221d"), Color("191512"), Color("0f0d0b"), Color(0, 0, 0, 0),
]
## Passo con cui si cerca la riva, in pixel.
const STEP_PX := 0.5
## Fino a quanti quadretti dalla roccia la linea di una fascia è rinforzata del tutto, e da quanti non lo è più.
const NEAR_ROCK := Vector2(2.5, 5.5)
## Quanta luce in più ha la linea dove sotto è tutto scuro. Dove la roccia è chiara gliene serve meno, fino a niente.
## Sommata ad Arena.LINE resta ben sotto Arena.HOME_LINE: la fascia di chi combatte si riconosce sempre.
const LINE_ON_DARK := 0.08
## Sull'erba la linea è già continua: con metà del rinforzo è forte quasi uguale su tutto il giro.
const ON_GRASS := 0.5


func _initialize() -> void:
	var map := build_map()
	var images := {MAP_PATH: map, LIT_PATH: build_lit(map)}
	var failed := false
	for path: String in images:
		var error: Error = images[path].save_png(path)
		if error != OK:
			printerr("%s non scritto: %s" % [path, error_string(error)])
			failed = true
	quit(1 if failed else 0)


static func build_map() -> Image:
	var materials := PackedByteArray()
	for row in Art.ROWS:
		for i in row.length():
			materials.append(Art.CELLS.find(row[i]))
	var image := Image.create_empty(CELLS, CELLS, false, Image.FORMAT_RGB8)
	for y in CELLS:
		for x in CELLS:
			var shore := roundi(_shore_px(materials, Vector2i(x, y)) * Coast.SHORE_STEPS)
			var more := roundi(_line_more(materials, Vector2i(x, y)) / Coast.LINE_MORE * 255.0)
			image.set_pixel(x, y, Color8(materials[y * CELLS + x], mini(shore, 255), more))
	return image


static func build_lit(map: Image) -> Image:
	var image := Image.create_empty(CELLS, CELLS, false, Image.FORMAT_RGBA8)
	for y in CELLS:
		for x in CELLS:
			image.set_pixel(x, y, LIT[map.get_pixel(x, y).r8])
	return image


## Quanto manca alla riva: dalla terra andando verso il largo, dal mare tornando verso il faro.
static func _shore_px(materials: PackedByteArray, cell: Vector2i) -> float:
	var from := Coast.place(cell)
	var at_sea := Coast.is_sea(materials[cell.y * CELLS + cell.x])
	var step := from.normalized() * (-STEP_PX if at_sea else STEP_PX)
	var steps := 0
	while steps * STEP_PX * Coast.SHORE_STEPS < 255.0:
		var near := Vector2i(((from + step * steps) / Coast.CELL_PX).floor()) + Vector2i.ONE * (CELLS / 2)
		if Coast.is_sea(materials[near.y * CELLS + near.x]) != at_sea:
			break
		steps += 1
	# La riva sta tra questo passo e quello prima.
	return (steps - 0.5) * STEP_PX


## Quanto rinforzare la linea di una fascia: la roccia è mossa, e senza si spezzerebbe da un quadretto all'altro.
static func _line_more(materials: PackedByteArray, cell: Vector2i) -> float:
	var kind := materials[cell.y * CELLS + cell.x]
	if Coast.is_sea(kind):
		return 0.0
	var nearest := NEAR_ROCK.y
	var reach := ceili(NEAR_ROCK.y)
	for y in range(maxi(cell.y - reach, 0), mini(cell.y + reach + 1, CELLS)):
		for x in range(maxi(cell.x - reach, 0), mini(cell.x + reach + 1, CELLS)):
			var near := materials[y * CELLS + x]
			if near >= Coast.Kind.RIM and near <= Coast.Kind.CRACK:
				nearest = minf(nearest, Vector2(cell).distance_to(Vector2(x, y)))
	var under := LIT[kind].get_luminance() * LIT[kind].a / LIT[Coast.Kind.RIM].get_luminance()
	var share := ON_GRASS if kind < Coast.Kind.RIM else 1.0
	return LINE_ON_DARK * share * (1.0 - under) * smoothstep(NEAR_ROCK.y, NEAR_ROCK.x, nearest)
