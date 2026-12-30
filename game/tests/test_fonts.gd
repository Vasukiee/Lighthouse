extends TestCase
## I caratteri a quadretti: ci sono tutte le lettere che servono, hanno il contorno e vengono dai disegni di oggi.

const PATH := "res://ui/caratteri/%s.res"
## Nei dati ci sono anche nomi interni, colori e segnaposto: questi segni non si vedono mai.
const HIDDEN := "_#{}\n"
const MakeFonts := preload("res://tools/make_fonts.gd")


## Se una lettera manca Godot la prende da un altro carattere, senza dirlo. Nei messaggi c'è solo il suo numero.
func test_every_letter_is_drawn() -> void:
	var used := {}
	for file in DirAccess.get_files_at("res://data"):
		if file.ends_with(".json"):
			_collect(JSON.parse_string(FileAccess.get_file_as_string("res://data/" + file)), used)
	ok(used.size() > 50, "lettere trovate: %d" % used.size())
	for font_name in MakeFonts.NAMES:
		var font: FontFile = load(PATH % font_name)
		for code: int in used:
			ok(String.chr(code) in HIDDEN or font.has_char(code), "%s: manca la lettera %x" % [font_name, code])


func test_fonts_match_their_drawings() -> void:
	for font_name in MakeFonts.NAMES:
		var saved: FontFile = load(PATH % font_name)
		var drawn := MakeFonts.build(font_name)
		eq(saved.fixed_size, drawn.fixed_size, font_name)
		for edge: int in [0, 1]:
			var key := Vector2i(saved.fixed_size, edge)
			ok(key in saved.get_size_cache_list(0), "%s: manca il disegno %s" % [font_name, key])
			eq(saved.get_glyph_list(0, key).size(), drawn.get_glyph_list(0, key).size(), font_name)
			ok(saved.get_texture_image(0, key, 0).get_data() == drawn.get_texture_image(0, key, 0).get_data(),
					"%s: da rifare con tools/make_fonts.gd" % font_name)


## Il contorno sporge di un quadretto per parte, quindi le lettere restano al loro posto.
func test_outline_goes_around_the_letter() -> void:
	for font_name in MakeFonts.NAMES:
		var font: FontFile = load(PATH % font_name)
		var plain := Vector2i(font.fixed_size, 0)
		var edge := Vector2i(font.fixed_size, 1)
		var code := "A".unicode_at(0)
		eq(font.get_glyph_offset(0, edge, code), font.get_glyph_offset(0, plain, code) - Vector2.ONE, font_name)
		eq(font.get_glyph_size(0, edge, code), font.get_glyph_size(0, plain, code) + Vector2.ONE * 2, font_name)


func _collect(value: Variant, used: Dictionary) -> void:
	if value is String:
		for i in value.length():
			used[value.unicode_at(i)] = true
	elif value is Array:
		for part: Variant in value:
			_collect(part, used)
	elif value is Dictionary:
		for part: Variant in value.values():
			_collect(part, used)
