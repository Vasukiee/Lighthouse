extends TestCase
## Il mare attorno all'isola: i suoi due colori e come si muove. Dove comincia lo dice la griglia della costa, che ha
## preso il posto del poligono e dei cinque scogli di prima: vedi test_view_coast. Che si veda davvero lo controlla
## tools/shot.gd, caso "mare": senza schermo gli shader non disegnano.

const MakeSea := preload("res://tools/make_sea.gd")
const FRAME_S := 1.0 / 60.0


func test_shader_gets_the_sea() -> void:
	var arena := await _arena()
	var fog: ShaderMaterial = arena.fog.material
	eq(fog.get_shader_parameter("sea_deep"), Sea.DEEP)
	eq(fog.get_shader_parameter("sea_wave"), Sea.WAVE)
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
