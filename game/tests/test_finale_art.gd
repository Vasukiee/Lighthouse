extends TestCase
## I disegni della fine della partita: eroi piccoli, fosse, ombra.

const Art := preload("res://tools/finale_art.gd")
const MakeFinale := preload("res://tools/make_finale.gd")
const LooksArt := preload("res://tools/finale_looks_art.gd")
const HEROES: Array[StringName] = [&"becchino", &"veggente", &"guardiano", &"cerusico", &"pescatore", &"cieco"]
## Chi non ha una Nemesi, e quindi nemmeno un aspetto nuovo.
const PLAIN_ONLY: Array[StringName] = [&"cieco"]


func test_pictures_match_the_drawings() -> void:
	var drawn := MakeFinale.build()
	eq(drawn.size(), 2 * HEROES.size() - PLAIN_ONLY.size() + 2)
	for id in drawn:
		var saved := _saved(id)
		eq(saved.get_size(), drawn[id].get_size(), id)
		ok(saved.get_data() == drawn[id].get_data(), "%s: da rifare con make_finale.gd" % id)


func test_every_hero_has_every_pose() -> void:
	for hero in HEROES:
		eq(Art.HEROES[String(hero)].keys(), Art.POSES, hero)
		if hero not in PLAIN_ONLY:
			eq(LooksArt.HEROES[String(hero)].keys(), Art.POSES, hero)
		for look in _looks(hero):
			var strip := _saved("scena_" + hero + look)
			eq(strip.get_size(), Vector2i(Art.CELL.x * Art.POSES.size(), Art.CELL.y), hero)
			for i in Art.POSES.size():
				var used := _frame(strip, Art.CELL, i).get_used_rect()
				var where := "%s%s %s" % [hero, look, Art.POSES[i]]
				eq(used.end.y, Art.CELL.y, where + ": i piedi stanno sull'ultima riga")
				ok(used.position.x <= Art.MIDDLE and used.end.x > Art.MIDDLE, where + ": sta davanti alla porta")


## L'aspetto nuovo cambia il vestito, non la misura: ogni posa occupa lo stesso posto, o un quadretto in più.
func test_the_new_look_has_the_same_size() -> void:
	for hero in HEROES:
		if hero in PLAIN_ONLY:
			continue
		var plain := _saved("scena_" + hero)
		var fresh := _saved("scena_" + hero + "_nuovo")
		for i in Art.POSES.size():
			var was := _frame(plain, Art.CELL, i)
			var now := _frame(fresh, Art.CELL, i)
			ok(was.get_used_rect().grow(1).encloses(now.get_used_rect()), "%s %s" % [hero, Art.POSES[i]])
			# In fondo alla porta si vede solo la testa, e il cappuccio della Veggente è sempre quello.
			if not Art.POSES[i].begins_with("soglia_a"):
				ok(was.get_data() != now.get_data(), "%s %s: uguale a prima" % [hero, Art.POSES[i]])


## Dalla porta, larga tre, prima si vede solo la testa. Poi si cresce, e mai più del faro.
func test_who_comes_out_grows() -> void:
	for hero in HEROES:
		for look in _looks(hero):
			var strip := _saved("scena_" + hero + look)
			for poses: Array in [["soglia_a", "soglia_b", "fermo"], ["soglia_a_schiena", "soglia_b_schiena", "schiena"]]:
				var sizes := poses.map(func(pose: String) -> Vector2i:
					return _frame(strip, Art.CELL, Art.POSES.find(pose)).get_used_rect().size)
				eq(sizes[0], Vector2i(3, 3), hero)
				ok(sizes[0].y < sizes[1].y and sizes[1].y < sizes[2].y, "%s: %s" % [hero, sizes])


## Con l'aspetto nuovo c'è anche il colore degli occhi della sua Nemesi, e nessun altro.
func test_warm_light_is_only_of_the_lighthouse() -> void:
	for hero in HEROES:
		for look in _looks(hero):
			var allowed := ""
			if look != "":
				for id in Db.nemesis_ids():
					if Db.nemesis(id).eroe == hero:
						allowed = Color(Db.nemesis(id).occhi.colore).to_html(false)
			var strip := _saved("scena_" + hero + look)
			var used := 0
			for y in strip.get_height():
				for x in strip.get_width():
					var colour := strip.get_pixel(x, y)
					if colour.a > 0.0 and colour.to_html(false) == allowed:
						used += 1
					elif colour.a > 0.0 and colour.r > colour.b:
						ok(false, "%s%s: colore caldo in %d, %d" % [hero, look, x, y])
						return
			eq(used > 0, look != "", hero + look)
	eq(HEROES.size(), 6)


func test_pits_and_shade() -> void:
	eq(_saved("scena_fosse").get_size(), Vector2i(Art.PIT_CELL.x * 3, Art.PIT_CELL.y))
	eq(_saved("scena_ombra").get_size(), Art.SHADE_SIZE)


## Come di sempre, e con l'aspetto nuovo.
func _looks(hero: StringName) -> Array[String]:
	return [""] if hero in PLAIN_ONLY else ["", "_nuovo"]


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
