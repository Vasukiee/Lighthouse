extends SceneTree
## Compone i caratteri del gioco e li scrive in res://ui/caratteri/. Le lettere sono disegnate a quadretti nei file di
## res://tools/caratteri/: prima le misure, poi per ogni lettera "= LETTERA RIGHE_SOTTO_LA_LINEA" e le sue righe.
## Uso: godot --headless --path game -s tools/make_fonts.gd

const FROM := "res://tools/caratteri/%s.txt"
const TO := "res://ui/caratteri/%s.res"
const NAMES: Array[String] = ["piccolo", "normale", "titoli", "invito"]
const COLUMNS := 16
## Lo spazio comune e quello che non va a capo.
const SPACES: Array[int] = [0x20, 0xa0]


func _initialize() -> void:
	var failed := false
	DirAccess.make_dir_recursive_absolute(TO.get_base_dir())
	for font_name in NAMES:
		var error := ResourceSaver.save(build(font_name), TO % font_name, ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			printerr("%s non scritto: %s" % [font_name, error_string(error)])
			failed = true
	quit(1 if failed else 0)


static func build(font_name: String) -> FontFile:
	var sizes := {}
	var pairs := {}
	var letters := {}
	var below := {}
	var letter := ""
	for line in FileAccess.get_file_as_string(FROM % font_name).split("\n", false):
		if line.begins_with("= "):
			letter = line[2]
			letters[letter] = PackedStringArray()
			below[letter] = line.substr(4).to_int()
		elif letter != "":
			letters[letter].append(line)
		elif line.begins_with("coppia "):
			pairs[Vector2i(line.unicode_at(7), line.unicode_at(8))] = line.substr(10).to_int()
		elif not line.begins_with("#"):
			var words := line.split(" ")
			sizes[words[0]] = words[1].to_int()

	var font := FontFile.new()
	font.fixed_size = sizes.corpo
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font.set_cache_ascent(0, sizes.corpo, sizes.sopra)
	font.set_cache_descent(0, sizes.corpo, sizes.sotto)
	# Il contorno è un secondo disegno, più largo di un quadretto per parte: un carattere così non se lo fa da solo.
	for edge: int in [0, 1]:
		var key := Vector2i(sizes.corpo, edge)
		_draw(font, key, letters, below, sizes.sopra)
		for letter_code: int in SPACES:
			font.set_glyph_size(0, key, letter_code, Vector2.ONE)
			font.set_glyph_uv_rect(0, key, letter_code, Rect2(0, 0, 1, 1))
			font.set_glyph_texture_idx(0, key, letter_code, 0)
	for glyph: String in letters:
		font.set_glyph_advance(0, sizes.corpo, glyph.unicode_at(0), Vector2(letters[glyph][0].length() + sizes.distacco, 0))
	for space in SPACES:
		font.set_glyph_advance(0, sizes.corpo, space, Vector2(sizes.spazio, 0))
	for pair: Vector2i in pairs:
		font.set_kerning(0, sizes.corpo, pair, Vector2(pairs[pair], 0))
	return font


static func _draw(font: FontFile, key: Vector2i, letters: Dictionary, below: Dictionary, ascent: int) -> void:
	var cell := Vector2i.ZERO
	for rows: PackedStringArray in letters.values():
		cell = cell.max(Vector2i(rows[0].length(), rows.size()) + Vector2i.ONE * (2 + 2 * key.y))
	# L'angolo in alto a sinistra resta vuoto: è il disegno dello spazio.
	var sheet := Image.create_empty(cell.x * COLUMNS + 1, cell.y * ceili(letters.size() / float(COLUMNS)) + 1, false, Image.FORMAT_LA8)
	sheet.fill(Color(1, 1, 1, 0))
	var places := {}
	for letter: String in letters:
		var rows: PackedStringArray = letters[letter]
		var i := places.size()
		var place := Rect2i(Vector2i(i % COLUMNS, i / COLUMNS) * cell + Vector2i.ONE * 2,
				Vector2i(rows[0].length(), rows.size()) + Vector2i.ONE * 2 * key.y)
		places[letter] = place
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] == "#":
					sheet.fill_rect(Rect2i(place.position + Vector2i(x, y), Vector2i.ONE * (1 + 2 * key.y)), Color.WHITE)
	font.set_texture_image(0, key, 0, sheet)
	for letter: String in letters:
		var code := letter.unicode_at(0)
		var place: Rect2i = places[letter]
		font.set_glyph_offset(0, key, code, Vector2(-key.y, below[letter] - letters[letter].size() - key.y))
		font.set_glyph_size(0, key, code, place.size)
		font.set_glyph_uv_rect(0, key, code, place)
		font.set_glyph_texture_idx(0, key, code, 0)
