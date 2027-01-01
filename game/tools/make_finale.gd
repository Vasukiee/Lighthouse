extends SceneTree
## Disegna le immagini della fine della partita con finale_art.gd e finale_looks_art.gd e le scrive in res://art:
## scena_EROE.png, scena_EROE_nuovo.png, scena_fosse.png e scena_ombra.png. Le strisce hanno i fotogrammi nell'ordine di finale_art.gd.
## Uso: godot --headless --path game -s tools/make_finale.gd, poi un import del progetto.

const Art := preload("res://tools/finale_art.gd")
const LooksArt := preload("res://tools/finale_looks_art.gd")
const MakeSprites := preload("res://tools/make_sprites.gd")


func _initialize() -> void:
	var images := build()
	var failed := 0
	for id in images:
		if images[id].save_png("res://art/%s.png" % id) != OK:
			push_error("immagine non scritta: " + id)
			failed += 1
	print("%d immagini scritte in res://art" % (images.size() - failed))
	quit(1 if failed > 0 else 0)


## Nome del file senza estensione → Image.
static func build() -> Dictionary[String, Image]:
	var images: Dictionary[String, Image] = {}
	for hero: String in Art.HEROES:
		images["scena_" + hero] = _draw_hero(hero, Art.HEROES[hero], MakeSprites.PALETTE)
		# Chi non ha una Nemesi non ha un aspetto nuovo.
		if hero in LooksArt.HEROES:
			images["scena_%s_nuovo" % hero] = _draw_hero(hero, LooksArt.HEROES[hero],
					MakeSprites.PALETTE.merged(LooksArt.MORE))
	var palette := MakeSprites.PALETTE.merged(Art.MORE)
	var pits: Array[Image] = []
	for rows: Array in Art.PITS:
		var pit := MakeSprites._draw(rows, palette)
		pits.append(_in_cell(pit, Art.PIT_CELL, (Art.PIT_CELL - pit.get_size()) / 2))
	images["scena_fosse"] = MakeSprites._strip(pits)
	images["scena_ombra"] = _draw_shade()
	return images


## I piedi stanno sull'ultima riga, e il corpo sempre sulla stessa colonna: da un fotogramma all'altro non salta.
static func _draw_hero(hero: String, poses: Dictionary, palette: Dictionary) -> Image:
	var frames: Array[Image] = []
	for pose in Art.POSES:
		var drawing := MakeSprites._draw(poses[pose], palette)
		var middle: int = Art.HERO_MIDDLES.get(hero, {}).get(pose, Art.MIDDLES.get(pose, Art.FRONT))
		frames.append(_in_cell(drawing, Art.CELL, Vector2i(Art.MIDDLE - middle, Art.CELL.y - drawing.get_height())))
	return MakeSprites._strip(frames)


static func _in_cell(drawing: Image, cell: Vector2i, at: Vector2i) -> Image:
	if not Rect2i(Vector2i.ZERO, cell).encloses(Rect2i(at, drawing.get_size())):
		push_error("disegno più grande del suo posto: %s in %s" % [drawing.get_size(), cell])
	var image := Image.create_empty(cell.x, cell.y, false, Image.FORMAT_RGBA8)
	image.blit_rect(drawing, Rect2i(Vector2i.ZERO, drawing.get_size()), at)
	return image


static func _draw_shade() -> Image:
	var image := Image.create_empty(Art.SHADE_SIZE.x, Art.SHADE_SIZE.y, false, Image.FORMAT_RGBA8)
	for y in Art.SHADE_SIZE.y:
		for x in Art.SHADE_SIZE.x:
			if y >= x * 0.12 and y < Art.SHADE_SIZE.y - x * 0.08 and (x < Art.SHADE_WHOLE or (x + y) % 2 == 0):
				image.set_pixel(x, y, Art.SHADE)
	return image
