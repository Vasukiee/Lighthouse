extends TestCase
## La costa: la griglia, le immagini che ne derivano, i colori al buio e come l'arena le usa. Che si vedano
## davvero così lo controlla tools/shot.gd, caso "mare": senza schermo gli shader non disegnano.

const Art := preload("res://tools/coast_art.gd")
const MakeCoast := preload("res://tools/make_coast.gd")
const LAND_M := 10.0
const FARTHEST_COAST_M := 10.8
const TURNS := 128


func test_grid_is_whole() -> void:
	eq(Art.CELLS.length(), Coast.Kind.size())
	eq(Art.ROWS.size(), Coast.CELLS)
	for y in Art.ROWS.size():
		eq(Art.ROWS[y].length(), Coast.CELLS, "riga %d" % y)
		eq(Art.ROWS[y].lstrip(Art.CELLS), "", "caratteri sconosciuti nella riga %d" % y)


## Le immagini su disco sono quelle che lo script fa adesso.
func test_pictures_match_the_grid() -> void:
	var map := MakeCoast.build_map()
	var saved := _picture("coast")
	saved.convert(map.get_format())
	ok(saved.get_data() == map.get_data(), "da rifare con make_coast.gd")
	var lit := MakeCoast.build_lit(map)
	saved = _picture("coast_lit")
	eq(saved.get_size(), lit.get_size())
	for y in Coast.CELLS:
		for x in Coast.CELLS:
			var colour := lit.get_pixel(x, y)
			# Dove non si vede nulla, il colore lo cambia l'import.
			if colour.a > 0.0 or saved.get_pixel(x, y).a > 0.0:
				ok(saved.get_pixel(x, y).is_equal_approx(colour), "da rifare con make_coast.gd: %d, %d" % [x, y])


## Nemmeno un angolo della terra, scogli compresi, va oltre 10,8 metri.
func test_land_ends_within_the_limit() -> void:
	var farthest := 0.0
	for cell in _cells(false):
		farthest = maxf(farthest, _corner_px(cell, 1.0))
	ok(farthest <= FARTHEST_COAST_M * Arena.PX_PER_M, "il punto più lontano è a %.2f px" % farthest)
	ok(farthest >= (FARTHEST_COAST_M - 0.1) * Arena.PX_PER_M, "usa tutto lo spazio che c'è: %.2f px" % farthest)


## Con ogni luce scelta e ogni livello della lente il mare comincia dopo la luce, e alla luce non ha un disegno.
func test_sea_is_never_lit() -> void:
	var state := RunState.new_run(1)
	var widest := 0.0
	for level in Db.upgrade(&"lente").costi.size() + 1:
		state.upgrades[&"lente"] = level
		for mode: StringName in Db.rules().luce.modi:
			widest = maxf(widest, state.light_radius(mode))
	near(widest, LAND_M)
	var lit := _picture("coast_lit")
	var nearest := INF
	for cell in _cells(true):
		nearest = minf(nearest, _corner_px(cell, -1.0))
		eq(lit.get_pixelv(cell).a, 0.0, "mare illuminato a %s" % cell)
	ok(nearest >= widest * Arena.PX_PER_M, "il mare più vicino è a %.2f px" % nearest)


## Non è un cerchio: tante insenature, con le sponde ripide.
func test_coast_is_jagged() -> void:
	var map := _picture("coast")
	var shore := PackedFloat32Array()
	for i in TURNS:
		var way := Vector2.from_angle(TAU * i / TURNS)
		var px := LAND_M * Arena.PX_PER_M - 2.0 * Coast.CELL_PX
		while not Coast.is_sea(map.get_pixelv(Vector2i((way * px / Coast.CELL_PX).floor()) + Vector2i.ONE * (Coast.CELLS / 2)).r8):
			px += 0.5
		shore.append(px)
	var middle := (LAND_M + FARTHEST_COAST_M) / 2.0 * Arena.PX_PER_M
	var shores := 0
	var steepest := 0.0
	for i in TURNS:
		shores += int((shore[i] < middle) != (shore[i - 1] < middle))
		steepest = maxf(steepest, absf(shore[i] - shore[i - 1]))
	ok(shores >= 16, "insenature: %d" % (shores / 2.0))
	ok(steepest >= 3.0, "sponda più ripida: %.2f px" % steepest)


## Al buio gli occhi restano la cosa più chiara, di molto: nessun colore della costa arriva a un terzo dei più
## scuri. E sono tutti freddi: il caldo è della luce.
func test_eyes_are_the_brightest_in_the_dark() -> void:
	var dimmest := INF
	for kind: StringName in Db.ids(&"nemici"):
		dimmest = minf(dimmest, Color(Db.enemy(kind).occhi.colore as String).get_luminance())
	for kind: StringName in Db.ids(&"boss"):
		dimmest = minf(dimmest, Color(Db.boss(kind).occhi.colore as String).get_luminance())
	eq(Coast.NIGHT.size(), Coast.Kind.size())
	for i in Coast.NIGHT.size():
		var colour := Coast.NIGHT[i]
		ok(colour.get_luminance() * 3.0 <= dimmest, "%s: %.3f contro %.3f" % [Coast.Kind.keys()[i], colour.get_luminance(), dimmest])
		ok(colour.b > colour.r, "freddo")


## Vicino alla roccia la linea di una fascia è più forte dove sotto è scuro: così non si spezza da un quadretto
## all'altro. Lontano, fino alla Larga senza Lente, resta com'è. Quanto si vede lo misura tools/shot.gd.
func test_band_lines_are_even_over_the_rock() -> void:
	ok(Arena.LINE + MakeCoast.LINE_ON_DARK < Arena.HOME_LINE * 0.8, "la fascia di chi combatte si riconosce")
	var map := _picture("coast")
	for cell in _cells(false):
		var kind := map.get_pixelv(cell).r8
		var more := map.get_pixelv(cell).b8
		if kind == Coast.Kind.CRACK:
			ok(more > 0, "crepa a %s" % cell)
		elif kind == Coast.Kind.RIM:
			eq(more, 0, "ciglio a %s" % cell)
		elif Coast.place(cell).length() < 7.5 * Arena.PX_PER_M:
			eq(more, 0, "terra a %s" % cell)
	# Con la Lente la linea più larga passa vicino alla roccia solo a sud: non dev'essere molto più forte che a nord.
	for light: float in [8.8, 9.2, 9.6, 10.0]:
		var line_px: float = (light - Db.rules().luce.bordo_m) * Arena.PX_PER_M
		# A nord e a sud.
		var power := PackedFloat32Array([0.0, 0.0])
		var count := PackedInt32Array([0, 0])
		for cell in _cells(false):
			var way := Coast.place(cell)
			if absf(way.length() + 0.5 - line_px) <= Coast.CELL_PX / 2.0:
				power[int(way.y > 0.0)] += Arena.LINE + map.get_pixelv(cell).b * Coast.LINE_MORE
				count[int(way.y > 0.0)] += 1
		var uneven := (power[1] / count[1]) / (power[0] / count[0])
		ok(uneven > 0.67 and uneven < 1.5, "luce %.1f: a sud %.2f volte" % [light, uneven])


func test_arena_draws_the_coast() -> void:
	var arena := await _arena()
	var fog: ShaderMaterial = arena.fog.material
	eq(fog.get_shader_parameter("coast_map").resource_path, "res://view/coast.png")
	eq(fog.get_shader_parameter("night"), Coast.colours(Coast.NIGHT))
	var ground: Sprite2D = arena.get_node("Ground")
	eq(ground.texture.resource_path, "res://view/coast_lit.png")
	ok(ground.material == EnemyView.BODY_MATERIAL, "si vede solo alla luce, come i corpi")
	var enemy: EnemyView = Arena.ENEMY_SCENE.instantiate()
	ok(ground.z_index < (enemy.get_node("Body") as Sprite2D).z_index, "sotto i corpi")
	enemy.free()
	eq(ground.texture.get_size() * ground.scale, Vector2.ONE * Coast.CELLS * Coast.CELL_PX)
	arena.free()


## Con meno lampi la nebbia va piano come il mare, e i granelli sulla terra al buio con lei. Cambiando
## l'impostazione non salta.
func test_gentle_slows_the_fog() -> void:
	var arena := await _arena()
	var fog: ShaderMaterial = arena.fog.material
	arena.advance(30.0)
	var before: float = fog.get_shader_parameter("time_s")
	arena.gentle = true
	arena.advance(0.0)
	near(fog.get_shader_parameter("time_s"), before)
	arena.advance(30.0)
	near(fog.get_shader_parameter("time_s"), before + 30.0 / Sea.GENTLE_SLOWDOWN)
	arena.free()


## La roccia alla luce e quella al buio sono una sopra l'altra dovunque sia il faro, anche su un pixel dispari.
func test_lit_and_dark_coast_are_aligned() -> void:
	var arena := await _arena()
	for at: Vector2 in [Vector2(180, 320), Vector2(181, 207)]:
		arena.position = at
		await arena.get_tree().process_frame
		var center: Vector2 = arena.fog.material.get_shader_parameter("center_px")
		var ground: Vector2 = (arena.get_node("Ground") as Sprite2D).global_position
		near(ground.x + Coast.NUDGE_PX, center.x)
		near(ground.y + Coast.NUDGE_PX, center.y)
	arena.free()


## Lo shader ha una copia di questi numeri.
func test_shader_has_the_same_numbers() -> void:
	var code := (load("res://view/fog.gdshader") as Shader).code
	for kind: String in ["SEA", "LAND", "SPECK", "FOAM"]:
		ok("const int %s = %d;" % [kind, Coast.Kind[kind]] in code, kind)
	ok("const float COAST_CELLS = %.1f;" % Coast.CELLS in code)
	ok("const float SHORE_STEPS = %.1f;" % Coast.SHORE_STEPS in code)
	ok("const float LINE_MORE = %.2f;" % Coast.LINE_MORE in code)
	ok("const float NUDGE_PX = %.2f;" % Coast.NUDGE_PX in code)
	ok("const float GRAIN_PX = %.1f;" % Coast.CELL_PX in code)
	ok("uniform vec3 night[%d];" % Coast.NIGHT.size() in code)


## I quadretti di mare, o quelli di terra.
func _cells(at_sea: bool) -> Array[Vector2i]:
	var map := _picture("coast")
	var cells: Array[Vector2i] = []
	for y in Coast.CELLS:
		for x in Coast.CELLS:
			if Coast.is_sea(map.get_pixel(x, y).r8) == at_sea:
				cells.append(Vector2i(x, y))
	return cells


## Quanto è lontano dal faro l'angolo di un quadretto: il più lontano con `side` 1, il più vicino con -1.
func _corner_px(cell: Vector2i, side: float) -> float:
	return (Coast.place(cell).abs() + Vector2.ONE * side * Coast.CELL_PX / 2.0).length()


func _picture(name: String) -> Image:
	return (load("res://view/%s.png" % name) as Texture2D).get_image()


func _arena() -> Arena:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	# Nel primo fotogramma del processo la scena non è ancora pronta.
	await tree.process_frame
	arena.set_process(false)
	return arena
