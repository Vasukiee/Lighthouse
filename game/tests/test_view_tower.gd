extends TestCase
## I potenziamenti disegnati sul faro: quando cambiano, dove stanno, e come si accordano con luce e colpi. Il sale lo
## taglia uno shader: senza schermo qui se ne controlla solo la mappa.

const MakeTower := preload("res://tools/make_tower.gd")
const LEVELS := 5
const DARKEST_EYES := 0.41


## Le immagini su disco sono quelle che lo script fa adesso.
func test_pictures_match_the_drawings() -> void:
	var made := MakeTower.build()
	for path in made:
		var saved := (load(path) as Texture2D).get_image()
		saved.convert(made[path].get_format())
		eq(saved.get_size(), made[path].get_size(), path)
		ok(_visible_pixels(saved) == _visible_pixels(made[path]), path + ": da rifare con make_tower.gd")


## Senza potenziamenti il faro è quello di sempre, e ai livelli 1, 3 e 5 ognuno cambia aspetto.
func test_every_upgrade_shows_its_level() -> void:
	var arena := await _arena()
	var upgrades := arena.upgrades
	eq(_look(arena), [TowerUpgrades.PLAIN, Vector2.ZERO, false, false, false, false])
	for id in Db.ids(&"potenziamenti"):
		var seen := []
		for level in LEVELS + 1:
			upgrades.show_levels({id: level})
			var look := [arena.tower.texture.region if arena.tower.texture is AtlasTexture else null, upgrades.salt.visible,
					upgrades.salt.material.get_shader_parameter("stage")]
			for part: Sprite2D in upgrades._parts.values():
				look.append([part.visible, part.frame])
			seen.append(look)
		for level in range(1, LEVELS + 1):
			eq(seen[level] != seen[level - 1], level % 2 == 1, "%s, livello %d" % [id, level])
	upgrades.show_levels({})
	eq(_look(arena), [TowerUpgrades.PLAIN, Vector2.ZERO, false, false, false, false])
	arena.free()


## Il ritaglio più largo sta nello stesso punto: sotto la lanterna la torre non cambia di un quadretto.
func test_tower_stays_in_place() -> void:
	var plain := TowerUpgrades.PLAIN.get_image()
	plain.convert(Image.FORMAT_RGBA8)
	var arena := await _arena()
	for level in LEVELS + 1:
		arena.upgrades.show_levels({&"lente": level})
		var tower := arena.upgrades.tower_image(&"acceso").get_image()
		tower.convert(Image.FORMAT_RGBA8)
		eq(tower.get_size(), MakeTower.TOWER_CELL)
		eq((tower.get_size() - plain.get_size()) / 2, MakeTower.MARGIN)
		var from := 0 if level == 0 else MakeTower.ROOF_ROWS
		for y in range(from, plain.get_height()):
			for x in plain.get_width():
				eq(tower.get_pixelv(MakeTower.MARGIN + Vector2i(x, y)).a, plain.get_pixel(x, y).a, "%d, %d" % [x, y])
				if plain.get_pixel(x, y).a > 0.0:
					eq(tower.get_pixelv(MakeTower.MARGIN + Vector2i(x, y)), plain.get_pixel(x, y), "%d, %d" % [x, y])
	arena.free()


## Mura e ponteggio non coprono la porta: chi esce si vede.
func test_door_stays_free() -> void:
	var sheet: Image = MakeTower.build()["res://art/faro_parti.png"]
	var cell := TowerUpgrades.PART_CELL
	for row in TowerUpgrades.PARTS.size() * TowerUpgrades.STAGES:
		# Le colonne 6-8 e le righe 15-19 di faro.png.
		for y in range(15, 20):
			for x in range(6, 9):
				var at := cell / 2 - Vector2i(7, 11) + Vector2i(x, y)
				eq(sheet.get_pixelv(Vector2i(0, row * cell.y) + at).a, 0.0, "riga %d: %d, %d" % [row, x, y])


## Il sale sta solo dove si cammina: né in mare né sulla roccia, e a ogni aspetto ce n'è di più.
func test_salt_is_on_the_ground() -> void:
	var salt: Image = MakeTower.build()["res://art/faro_sale.png"]
	var land := (load("res://view/coast.png") as Texture2D).get_image()
	var counts := [0, 0, 0, 0]
	for y in Coast.CELLS:
		for x in Coast.CELLS:
			var stage := salt.get_pixel(x, y).r8
			counts[stage] += 1
			if stage > 0:
				ok(MakeTower.is_ground(land, Vector2i(x, y)), "%d, %d" % [x, y])
	for stage: int in [1, 2, 3]:
		ok(counts[stage] > 200, "aspetto %d: %d" % [stage, counts[stage]])


func test_salt_follows_the_light() -> void:
	var arena := await _arena()
	arena.set_light(8.0)
	var material: ShaderMaterial = arena.upgrades.salt.material
	eq(material.get_shader_parameter("light_px"), 96.0)
	eq(material.get_shader_parameter("band_px"), Db.upgrade(&"sale").fascia_m * Arena.PX_PER_M)
	ok(arena.upgrades.salt.z_index + arena.upgrades.z_index < arena.fog.z_index, "sotto la nebbia, come i corpi")
	arena.free()


## Al buio le parti restano una sagoma: niente che si possa scambiare per occhi.
func test_parts_are_dark_without_light() -> void:
	var arena := await _arena()
	var upgrades := arena.upgrades
	upgrades.show_levels(_all(LEVELS))
	arena.set_light(6.0)
	for part: Sprite2D in upgrades._parts.values():
		eq(part.modulate, Color.WHITE)
	for dark: Callable in [arena.set_light.bind(0.0), func() -> void:
			arena.set_light(6.0)
			upgrades.lamp = 0.0]:
		dark.call()
		for part: Sprite2D in upgrades._parts.values():
			ok((Color("c6d0d5") * part.modulate).get_luminance() < DARKEST_EYES / 2.0)
	upgrades.day = 1.0
	for part: Sprite2D in upgrades._parts.values():
		eq(part.modulate, Color.WHITE, "di giorno")
	upgrades.tint = Color(0.5, 0.6, 0.7)
	eq(upgrades._parts[&"mura"].modulate, Color(0.5, 0.6, 0.7))
	arena.free()


## Colpito il faro, mura e ponteggio tremano con lui. Con meno lampi niente bagliore.
func test_parts_shake_with_the_tower() -> void:
	for gentle: bool in [false, true]:
		var arena := await _arena()
		arena.gentle = gentle
		arena.upgrades.show_levels(_all(LEVELS))
		arena._shake = 1.0
		arena.advance(0.01)
		ok(arena.tower.position.x != 0.0)
		for id: StringName in [&"mura", &"riparazione"]:
			var part: Sprite2D = arena.upgrades._parts[id]
			eq(part.position.x, arena.tower.position.x)
			eq(part.modulate, arena.tower.modulate)
		eq(arena.upgrades._parts[&"riserva"].position.x, 0.0, "i barili sono a terra")
		arena.advance(1.0)
		eq(arena.upgrades._parts[&"mura"].position.x, 0.0)
		arena.free()


## Il crollo comincia dalle parti intere e finisce in un mucchietto.
func test_collapse_ends_in_a_heap() -> void:
	var arena := await _arena()
	arena.upgrades.show_levels(_all(LEVELS))
	for part: Array in [[0.0, 0], [0.5, 3], [1.0, TowerUpgrades.FALL_FRAMES - 1], [2.0, TowerUpgrades.FALL_FRAMES - 1]]:
		arena.upgrades.collapse(part[0])
		for sprite: Sprite2D in arena.upgrades._parts.values():
			eq(sprite.frame_coords.x, part[1])
	arena.free()
	var sheet: Image = MakeTower.build()["res://art/faro_parti.png"]
	var cell := TowerUpgrades.PART_CELL
	for row in TowerUpgrades.PARTS.size() * TowerUpgrades.STAGES:
		var last := sheet.get_region(Rect2i(Vector2i(TowerUpgrades.FALL_FRAMES - 1, row) * cell, cell)).get_used_rect()
		var first := sheet.get_region(Rect2i(Vector2i(0, row) * cell, cell)).get_used_rect()
		ok(last.size.y <= MakeTower.HEAP and last.size.y > 0, "riga %d: %s" % [row, last])
		eq(last.end.y, first.end.y, "riga %d: resta a terra" % row)


## Comprato un potenziamento si vede subito, in preparazione e in combattimento.
func test_bought_upgrades_show_at_once() -> void:
	var play: Play = load("res://ui/play.tscn").instantiate()
	play.controller = Play.debug_controller(1)
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(play)
	await tree.process_frame
	play.set_process(false)
	var walls: Sprite2D = play.arena.upgrades._parts[&"mura"]
	var barrels: Sprite2D = play.arena.upgrades._parts[&"riserva"]
	eq([walls.visible, barrels.visible], [false, false])
	play.controller.state.oil = 500
	play._buy(&"mura", 0)
	eq([walls.visible, barrels.visible], [true, false], "in preparazione")
	play._ignite()
	play._buy(&"riserva", 0)
	eq([walls.visible, barrels.visible], [true, true], "in combattimento")
	play.free()


func _all(level: int) -> Dictionary:
	var levels := {}
	for id in Db.ids(&"potenziamenti"):
		levels[id] = level
	return levels


func _look(arena: Arena) -> Array:
	var parts := arena.upgrades._parts
	return [arena.tower.texture, arena.tower.offset, arena.upgrades.salt.visible, parts[&"mura"].visible,
			parts[&"riparazione"].visible, parts[&"riserva"].visible]


func _visible_pixels(image: Image) -> PackedColorArray:
	var result := PackedColorArray()
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			result.append(pixel if pixel.a > 0.0 else Color.TRANSPARENT)
	return result


func _arena() -> Arena:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	await tree.process_frame
	arena.set_process(false)
	return arena
