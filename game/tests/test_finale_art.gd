extends TestCase
## I disegni della fine della partita: eroi piccoli, fosse, ombra.

const Art := preload("res://tools/finale_art.gd")
const MakeFinale := preload("res://tools/make_finale.gd")
const HEROES: Array[StringName] = [&"becchino", &"veggente", &"guardiano", &"cerusico"]


func test_pictures_match_the_drawings() -> void:
	var drawn := MakeFinale.build()
	eq(drawn.size(), HEROES.size() + 2)
	for id in drawn:
		var saved := _saved(id)
		eq(saved.get_size(), drawn[id].get_size(), id)
		ok(saved.get_data() == drawn[id].get_data(), "%s: da rifare con make_finale.gd" % id)


func test_every_hero_has_every_pose() -> void:
	for hero in HEROES:
		eq(Art.HEROES[String(hero)].keys(), Art.POSES, hero)
		var strip := _saved("scena_" + hero)
		eq(strip.get_size(), Vector2i(Art.CELL.x * Art.POSES.size(), Art.CELL.y), hero)
		for i in Art.POSES.size():
			var used := _frame(strip, Art.CELL, i).get_used_rect()
			var where := "%s %s" % [hero, Art.POSES[i]]
			eq(used.end.y, Art.CELL.y, where + ": i piedi stanno sull'ultima riga")
			ok(used.position.x <= Art.MIDDLE and used.end.x > Art.MIDDLE, where + ": sta davanti alla porta")


## Dalla porta, larga tre, prima si vede solo la testa. Poi si cresce, e mai più del faro.
func test_who_comes_out_grows() -> void:
	for hero in HEROES:
		var strip := _saved("scena_" + hero)
		for poses: Array in [["soglia_a", "soglia_b", "fermo"], ["soglia_a_schiena", "soglia_b_schiena", "schiena"]]:
			var sizes := poses.map(func(pose: String) -> Vector2i:
				return _frame(strip, Art.CELL, Art.POSES.find(pose)).get_used_rect().size)
			eq(sizes[0], Vector2i(3, 3), hero)
			ok(sizes[0].y < sizes[1].y and sizes[1].y < sizes[2].y, "%s: %s" % [hero, sizes])


func test_warm_light_is_only_of_the_lighthouse() -> void:
	for hero in HEROES:
		var strip := _saved("scena_" + hero)
		for y in strip.get_height():
			for x in strip.get_width():
				var colour := strip.get_pixel(x, y)
				if colour.a > 0.0 and colour.r > colour.b:
					ok(false, "%s: colore caldo in %d, %d" % [hero, x, y])
					return
	eq(HEROES.size(), 4)


func test_pits_and_shade() -> void:
	eq(_saved("scena_fosse").get_size(), Vector2i(Art.PIT_CELL.x * 3, Art.PIT_CELL.y))
	eq(_saved("scena_ombra").get_size(), Art.SHADE_SIZE)


func _saved(id: String) -> Image:
	var image := (load("res://art/%s.png" % id) as Texture2D).get_image()
	image.convert(Image.FORMAT_RGBA8)
	# L'import dà un colore anche ai pixel trasparenti: qui contano solo quelli che si vedono.
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a == 0.0:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
	return image


func _frame(strip: Image, size: Vector2i, i: int) -> Image:
	return strip.get_region(Rect2i(Vector2i(i * size.x, 0), size))
