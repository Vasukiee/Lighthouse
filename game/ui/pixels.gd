class_name Pixels
extends RefCounted
## Disegni scritti nel codice, un segno per quadretto, fatti diventare una texture: si preparano una volta e costano
## un disegno solo.


## I segni senza colore restano trasparenti.
static func texture(rows: Array, colours: Dictionary) -> ImageTexture:
	var image := Image.create_empty((rows[0] as String).length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] in colours:
				image.set_pixel(x, y, colours[row[x]])
	return ImageTexture.create_from_image(image)
