extends SceneTree
## Disegna i potenziamenti comprati, da tower_art.gd e dal faro di make_sprites.gd:
## res://art/faro_torri.png   la torre: una colonna per ogni lanterna, una riga per ogni aspetto di KINDS
## res://art/faro_parti.png   ponteggio, mura e barili: tre righe a testa, dal primo aspetto all'ultimo; ogni colonna è
##                            un momento del crollo, la prima sono interi
## res://art/faro_ossa.png    la stessa torre con l'aspetto di chi ha vinto tutto l'Esperto
## res://art/faro_costole.png  le sue costole più larghe, da mettere davanti al ponteggio, a ogni momento del crollo
## res://art/faro_sale.png    dove cade il sale: rosso, da quale aspetto c'è il granello; verde, quanto si vede
## Uso: godot --headless --path game -s tools/make_tower.gd, poi un import del progetto.

const Art := preload("res://tools/tower_art.gd")
const Sprites := preload("res://tools/make_sprites.gd")
## Quattro quadretti in più per lato rispetto a faro.png: il centro è lo stesso.
const TOWER_CELL := Vector2i(23, 31)
const MARGIN := Vector2i(4, 4)
## L'ultima riga delle mura e del ponteggio, dentro TOWER_CELL.
const FOOT := 27
const ROOF_ROWS := 7
## Quanto resta alto, alla fine del crollo, ciò che è caduto.
const HEAP := 3


func _initialize() -> void:
	var images := build()
	var failed := false
	for path: String in images:
		var error: Error = images[path].save_png(path)
		if error != OK:
			printerr("%s non scritto: %s" % [path, error_string(error)])
			failed = true
	quit(1 if failed else 0)


static func build() -> Dictionary[String, Image]:
	return {"res://art/faro_torri.png": _towers(), "res://art/faro_ossa.png": _towers(true),
		"res://art/faro_parti.png": _parts(), "res://art/faro_costole.png": _front_ribs(), "res://art/faro_sale.png": _salt()}


static func _towers(bones := false) -> Image:
	var sheet := _empty(TOWER_CELL * Vector2i(Art.LANTERNS.size(), TowerUpgrades.KINDS.size()))
	for row in TowerUpgrades.KINDS.size():
		for lens in Art.LANTERNS.size():
			_draw_tower(sheet, Vector2i(lens, row) * TOWER_CELL, lens, TowerUpgrades.KINDS[row], bones)
	return sheet


static func _draw_tower(sheet: Image, corner: Vector2i, lens: int, kind: StringName, bones: bool) -> void:
	var at := corner + MARGIN
	var palette := Sprites.PALETTE.merged(Art.MORE)
	var dark: float = Art.BONE_DARK.get(kind, 0.0)
	for shade: String in Art.BONE:
		palette[shade] = Art.BONE[shade].darkened(dark)
	if bones:
		for rib: Array in Art.RIBS:
			_draw_rib(sheet, corner, rib, palette)
	var body: Array = Sprites.TOWER.slice(ROOF_ROWS)
	_blit(sheet, body, at + Vector2i(0, ROOF_ROWS), palette)
	var top: Array = Sprites.TOWER.slice(0, ROOF_ROWS) if lens == 0 else Art.LANTERNS[lens]
	var top_at := at + Vector2i(0 if lens == 0 else 2, ROOF_ROWS - top.size())
	_blit(sheet, top.map(func(line: String) -> String: return _glass(line, kind)), top_at, palette)
	if bones:
		_blit(sheet, Art.SKULL, at + Art.SKULL_AT, palette)
	if kind in Art.DOORS:
		_blit(sheet, Art.DOORS[kind], at + Art.DOOR_AT, palette)
	if kind == &"giorno":
		_blit(sheet, Art.DAY_ROCK, at + Art.DAY_ROCK_AT, palette)


## Una costola e la sua gemella. La luce viene da sinistra: dentro stanno in ombra.
static func _draw_rib(image: Image, corner: Vector2i, rib: Array, palette: Dictionary) -> void:
	for i: int in rib[1].size():
		var x: int = rib[1][i]
		var y: int = rib[0] + i
		var twin := TOWER_CELL.x - 1 - x
		# La punta è un quadretto solo.
		if i > 0:
			image.set_pixelv(corner + Vector2i(x + 1, y), palette["e"])
			image.set_pixelv(corner + Vector2i(twin - 1, y), palette["e"])
		image.set_pixelv(corner + Vector2i(x, y), palette["b"])
		image.set_pixelv(corner + Vector2i(twin, y), palette["n"])


static func _front_ribs() -> Image:
	var cell := TowerUpgrades.PART_CELL
	var drawing := _empty(cell)
	_draw_rib(drawing, (cell - TOWER_CELL) / 2, Art.RIBS[0], Art.BONE)
	var sheet := _empty(cell * Vector2i(TowerUpgrades.FALL_FRAMES, 1))
	_add_fall(sheet, drawing, 0)
	return sheet


## Una riga della lanterna con la luce che c'è in quell'aspetto. Cambia solo il vetro.
static func _glass(line: String, kind: StringName) -> String:
	var from := line.find("y")
	if from < 0:
		return line
	var width := line.rfind("y") - from + 1
	var glass := line.substr(from, width)
	match kind:
		&"fioco":
			glass = glass.replace("y", "o").replace("w", "y")
		&"brace":
			glass = glass.replace("y", "k").replace("w", "o")
		&"spento":
			glass = "k" + "K".repeat(floori(width / 2.0)) + "k".repeat(ceili(width / 2.0) - 1)
		&"buio":
			glass = "g" + "G" + "z".repeat(width - 3) + "g"
		&"giorno":
			# Il chiaro arriva da sinistra.
			glass = ""
			for i in width:
				glass += "65443"[floori(i * 5.0 / width)]
	return line.substr(0, from) + glass + line.substr(from + width)


static func _parts() -> Image:
	var cell := TowerUpgrades.PART_CELL
	var stages := TowerUpgrades.STAGES
	var sheet := _empty(cell * Vector2i(TowerUpgrades.FALL_FRAMES, TowerUpgrades.PARTS.size() * stages))
	# Dal riquadro della torre a quello delle parti: hanno lo stesso centro.
	var tower := (cell - TOWER_CELL) / 2
	for stage in range(1, stages + 1):
		var scaffold := _empty(cell)
		for piece: Array in Art.SCAFFOLD[stage]:
			scaffold.fill_rect(Rect2i(tower + Vector2i(piece[0], piece[1]), Vector2i(piece[2], piece[3])), Art.WOOD[piece[4]])
		var walls := _empty(cell)
		_draw_walls(walls, tower, stage)
		var barrels := _empty(cell)
		for at: Vector2i in Art.BARRELS[stage]:
			_blit(barrels, Art.BARREL, cell / 2 + at, Art.WOOD)
		var drawings: Array[Image] = [scaffold, walls, barrels]
		for part in drawings.size():
			_add_fall(sheet, drawings[part], part * stages + stage - 1)
	return sheet


## Mette in una riga della striscia tutti i momenti del crollo di un disegno.
static func _add_fall(sheet: Image, drawing: Image, row: int) -> void:
	var cell := drawing.get_size()
	for frame in TowerUpgrades.FALL_FRAMES:
		var amount := float(frame) / (TowerUpgrades.FALL_FRAMES - 1)
		sheet.blit_rect(_fallen(drawing, amount), Rect2i(Vector2i.ZERO, cell), cell * Vector2i(frame, row))


## Un bastione di pietra al piede della torre, aperto davanti alla porta.
static func _draw_walls(image: Image, corner: Vector2i, stage: int) -> void:
	var half: int = Art.WALL_HALF[stage]
	for x in range(-half, half + 1):
		if absi(x) <= 1:
			continue
		var tall: int = Art.WALL_TALL[stage]
		if stage == 3 and posmod(absi(x) - 2, 4) >= 2:
			tall -= 2
		var left := x < 0
		for up in tall:
			var colour := "5" if left else "4"
			if absi(x) == half:
				colour = "1"
			elif up == tall - 1:
				colour = "7" if left else "6"
			elif up == 0 or absi(x) == 2:
				colour = "1"
			elif up % 2 == 0 or posmod(x + up, 4) == 0:
				colour = "3" if left else "2"
			@warning_ignore("integer_division")
			image.set_pixelv(corner + Vector2i(TOWER_CELL.x / 2 + x, FOOT - up), Sprites.PALETTE[colour])


## Il disegno mentre crolla: da 0, intero, a 1, un mucchietto. Ogni quadretto scende e si scosta un poco.
static func _fallen(drawing: Image, amount: float) -> Image:
	if amount == 0.0:
		return drawing
	var result := _empty(drawing.get_size())
	var used := drawing.get_used_rect()
	var foot := used.end.y - 1
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			var colour := drawing.get_pixel(x, y)
			if colour.a == 0.0:
				continue
			var chance := fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)
			var up := roundi(lerpf(foot - y, floorf(chance * chance * HEAP), amount))
			var aside := roundi((chance - 0.5) * 6.0 * amount)
			result.set_pixel(clampi(x + aside, 0, drawing.get_width() - 1), foot - up, colour)
	return result


## Chiazze in posti fissi dell'isola: la luce, spostandosi, ne scopre altre. Solo dove si cammina, mai sulla roccia.
static func _salt() -> Image:
	var land := (load("res://view/coast.png") as Texture2D).get_image()
	var image := Image.create_empty(Coast.CELLS, Coast.CELLS, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var grains := 0
	while grains < Art.GRAINS[-1]:
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * Art.GRAINS_REACH_PX
		var cell := Vector2i((at / Coast.CELL_PX).floor()) + Vector2i.ONE * (Coast.CELLS / 2)
		var width := rng.randi_range(1, 2)
		if not range(width).all(func(i: int) -> bool: return is_ground(land, cell + Vector2i(i, 0))):
			continue
		var stage := Art.GRAINS.bsearch(grains + 1)
		for i in width:
			if image.get_pixelv(cell + Vector2i(i, 0)).r8 == 0:
				image.set_pixelv(cell + Vector2i(i, 0), Color8(stage, roundi(Art.GRAIN_ALPHA[grains % 2] * 255.0), 0))
		grains += 1
	return image


static func is_ground(land: Image, cell: Vector2i) -> bool:
	return land.get_pixelv(cell).r8 in [Coast.Kind.LAND, Coast.Kind.SPECK, Coast.Kind.TUFT]


static func _empty(size: Vector2i) -> Image:
	return Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)


static func _blit(image: Image, rows: Array, at: Vector2i, palette: Dictionary) -> void:
	for y in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] != ".":
				image.set_pixelv(at + Vector2i(x, y), palette[rows[y][x]])
