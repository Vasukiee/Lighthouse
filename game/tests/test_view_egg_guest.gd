extends TestCase
## La larva che si affaccia nella pausa: prende il posto di larva_corpo senza che si veda un salto.

const GuestArt := preload("res://tools/egg_guest_art.gd")


func test_the_drawing_comes_from_its_grid() -> void:
	var drawn := GuestArt.build()
	drawn.convert(Image.FORMAT_RGBA8)
	var saved := (load("res://art/uovo_larva.png") as Texture2D).get_image()
	saved.convert(Image.FORMAT_RGBA8)
	eq(saved.get_size(), drawn.get_size())
	for y in drawn.get_height():
		for x in drawn.get_width():
			var wanted := drawn.get_pixel(x, y)
			if wanted.a > 0.0:
				eq(saved.get_pixel(x, y).to_html(), wanted.to_html(), "%d, %d" % [x, y])
			else:
				eq(saved.get_pixel(x, y).a, 0.0, "%d, %d" % [x, y])


func test_it_stands_where_the_larva_stands() -> void:
	var guest := GuestArt.build()
	var body := (load("res://art/larva_corpo.png") as Texture2D).get_image()
	eq(guest.get_size(), body.get_size(), "stessi due fotogrammi")
	for frame in 2:
		var area := guest.get_region(Rect2i(frame * 16, 0, 16, 14)).get_used_rect()
		eq(area.end.y, 14, "i piedi sull'ultima riga")


func test_only_the_eyes_change_when_it_blinks() -> void:
	var guest := GuestArt.build()
	for y in 14:
		for x in 16:
			if y < 5 or y > 8:
				eq(guest.get_pixel(x, y), guest.get_pixel(x + 16, y), "%d, %d" % [x, y])
