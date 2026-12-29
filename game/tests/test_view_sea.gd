extends TestCase
## Il mare attorno all'isola: dove comincia, i suoi due colori e come si muove. Che si veda
## davvero lo controlla tools/shot.gd, caso "mare": senza schermo gli shader non disegnano.

const MakeSea := preload("res://tools/make_sea.gd")
const PX_PER_M := 12.0
const LAND_M := 10.0
const FARTHEST_COAST_M := 10.8
const FRAME_S := 1.0 / 60.0
## Mezza diagonale di un quadretto di fog.gdshader: il suo centro è nel mare, un angolo può stare più vicino.
const HALF_CELL_PX := 1.4143


func test_coast_is_never_inside_the_land() -> void:
	var coast := Sea.coast_px()
	eq(coast.size(), Sea.COAST_POINTS)
	var nearest := INF
	var farthest := 0.0
	for px in coast:
		nearest = minf(nearest, px)
		farthest = maxf(farthest, px)
	ok(nearest - HALF_CELL_PX >= LAND_M * PX_PER_M, "il punto più vicino è a %.2f px" % nearest)
	ok(farthest <= FARTHEST_COAST_M * PX_PER_M, "il punto più lontano è a %.2f px" % farthest)
	ok(farthest - nearest >= 7.0, "usa tutto lo spazio che c'è: %.2f px" % (farthest - nearest))


## Non è un cerchio: tante insenature, con le sponde ripide. E dove il giro ricomincia non c'è uno scalino.
func test_coast_is_jagged() -> void:
	var coast := Sea.coast_px()
	var middle := (Sea.COAST_PX.x + Sea.COAST_PX.y) / 2.0
	var shores := 0
	var steepest := 0.0
	for i in coast.size():
		if (coast[i] < middle) != (coast[i - 1] < middle):
			shores += 1
		if i > 0:
			steepest = maxf(steepest, absf(coast[i] - coast[i - 1]))
	ok(shores >= 16, "insenature: %d" % (shores / 2.0))
	ok(steepest >= 3.0, "sponda più ripida: %.2f px" % steepest)
	ok(absf(coast[0] - coast[-1]) <= steepest)


## Gli scogli stanno nell'acqua delle insenature, tra 10 e 10,8 metri.
func test_rocks_are_near_the_coast() -> void:
	var coast := Sea.coast_px()
	var rocks := Sea.rocks_px()
	eq(rocks.size(), Sea.ROCKS.size())
	for rock in rocks:
		var way := Vector2(rock.x, rock.y)
		# Per tutta la sua lunghezza.
		for side: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var turn := fposmod(way.angle() + side * rock.z / way.length(), TAU) / TAU
			var shore := coast[roundi(turn * coast.size()) % coast.size()]
			ok(way.length() - Sea.ROCK_HALF_PX * (1.0 - absf(side)) > shore, "lo scoglio a %s tocca la riva: %.1f" % [way, shore])
		ok(way.length() + Sea.ROCK_HALF_PX <= FARTHEST_COAST_M * PX_PER_M, "lo scoglio a %s è vicino" % way)


## Con ogni luce scelta e ogni livello della lente, il mare comincia dopo la luce.
func test_sea_is_never_lit() -> void:
	var state := RunState.new_run(1)
	var widest := 0.0
	for level in Db.upgrade(&"lente").costi.size() + 1:
		state.upgrades[&"lente"] = level
		for mode: StringName in Db.rules().luce.modi:
			widest = maxf(widest, state.light_radius(mode))
	near(widest, LAND_M)
	for px in Sea.coast_px():
		ok(px - HALF_CELL_PX >= widest * PX_PER_M)


func test_shader_gets_the_sea() -> void:
	var arena := await _arena()
	var fog: ShaderMaterial = arena.fog.material
	eq(fog.get_shader_parameter("coast_px"), Sea.coast_px())
	eq(fog.get_shader_parameter("sea_deep"), Sea.DEEP)
	eq(fog.get_shader_parameter("sea_wave"), Sea.WAVE)
	eq(fog.get_shader_parameter("rocks_px"), Sea.rocks_px())
	eq(fog.get_shader_parameter("rock_half_px"), Sea.ROCK_HALF_PX)
	eq(fog.get_shader_parameter("sea_pattern").resource_path, "res://view/sea.png")
	arena.free()


## Le onde sono scure come la foschia che c'era prima: gli occhi non perdono contrasto. E il fondo è più scuro
## delle onde, ma non nero.
func test_colours_are_dark() -> void:
	const MIST := Color(0.105, 0.130, 0.160)
	ok(Sea.WAVE.get_luminance() <= MIST.get_luminance())
	ok(Sea.DEEP.get_luminance() < Sea.WAVE.get_luminance() / 2.0)
	ok(Sea.DEEP.get_luminance() > 0.0)
	for colour: Color in [Sea.DEEP, Sea.WAVE]:
		ok(colour.b > colour.r, "freddo")


## Le onde vanno piano, sempre nello stesso verso, e più piano con meno lampi: quadretti in un minuto.
func test_waves_drift_slowly() -> void:
	var moved := {}
	for gentle: bool in [false, true]:
		var arena := await _arena()
		arena.gentle = gentle
		arena.advance(0.0)
		var last := _drift(arena)
		var total := 0.0
		for i in roundi(60.0 / FRAME_S):
			arena.advance(FRAME_S)
			var now := _drift(arena)
			var step := fposmod(now - last, Sea.PATTERN_CELLS)
			ok(step > 0.0 and step < 0.02, "in un fotogramma: %.3f" % step)
			total += step
			last = now
		moved[gentle] = total
		arena.free()
	# Un quadretto cambia solo quando la sua riga avanza: mai due volte in meno di due secondi.
	ok(moved[false] >= 10.0 and moved[false] <= 30.0, "in un minuto: %.1f" % moved[false])
	ok(moved[true] > 0.0 and moved[true] * 2.0 <= moved[false], "con meno lampi: %.1f" % moved[true])


## Finito il disegno si ricomincia: anche le creste devono essere allo stesso punto.
func test_waves_start_again_without_a_jump() -> void:
	eq(Sea.PATTERN_CELLS % Sea.SWELL_STEPS, 0)


## Cambiare l'impostazione a metà partita rallenta le onde, non le fa saltare.
func test_gentle_does_not_make_waves_jump() -> void:
	var arena := await _arena()
	arena.advance(500.0)
	var drift := _drift(arena)
	arena.gentle = true
	arena.advance(0.0)
	near(_drift(arena), drift)
	arena.free()


## Il disegno su disco è quello che lo script fa adesso.
func test_pattern_matches_the_script() -> void:
	var saved := (load("res://view/sea.png") as Texture2D).get_image()
	eq(saved.get_size(), Vector2i.ONE * Sea.PATTERN_CELLS)
	var drawn := MakeSea.build()
	saved.convert(drawn.get_format())
	ok(saved.get_data() == drawn.get_data(), "da rifare con make_sea.gd")


func _drift(arena: Arena) -> float:
	return arena.fog.material.get_shader_parameter("sea_drift")


func _arena() -> Arena:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	# Nel primo fotogramma del processo la scena non è ancora pronta.
	await tree.process_frame
	arena.set_process(false)
	return arena
