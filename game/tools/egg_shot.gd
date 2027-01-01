extends Node
## Le immagini degli Easter egg del menu, su uno schermo finto.
## Uso: godot --path game res://tools/egg_shot.tscn -- --out=CARTELLA [--dim=360x800,LxA] [--casi=buio,occhi]
## Con --film=SECONDI ogni caso diventa una serie di immagini, FILM_FPS al secondo, da quando comincia in FILM_FROM_S.

const MENU: PackedScene = preload("res://ui/menu.tscn")
const BASE := Vector2i(360, 800)
const FEAST := {month = 12, day = 25, hour = 21}
const STEP_S := 1.0 / 30.0
const FILM_FPS := 15
const FILM_FROM_S := {"lampada": -1.0, "scoperta": 12.0}
## Quando, nel film della bottiglia, la si tocca.
const TOUCHED_S := 15.0
## Caso → {now, e quando fermarsi}: `lamp` dal settimo tocco, `bottle` dall'apertura, `note` con il biglietto aperto.
const CASES := {
	"tardi": {now = {month = 6, day = 15, hour = 3}},
	"festa": {now = FEAST}, "festa_due": {now = FEAST, lights = 1.0},
	"buio": {now = {}, lamp = 1.0}, "occhi": {now = {}, lamp = 2.5}, "torna": {now = {}, lamp = 3.65},
	"lampada": {now = {}, lamp = 0.0}, "scoperta": {now = {}, bottle = 0.0},
	"bottiglia": {now = {}, bottle = 18.0}, "biglietto": {now = {}, bottle = 18.0, note = true},
}


func _ready() -> void:
	var options := {out = "user://", dim = "360x640,360x800,1280x720", casi = ",".join(CASES.keys())}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1]
	for size_text: String in options.dim.split(","):
		for case_name: String in options.casi.split(","):
			var path: String = "%s/%s-%s" % [options.out, case_name, size_text]
			if "film" in options:
				await _film(CASES[case_name], size_text, path, FILM_FROM_S.get(case_name, 0.0), float(options.film))
				continue
			var viewport := await _open(CASES[case_name], size_text)
			(await _capture(viewport)).save_png(path + ".png")
			viewport.queue_free()
	get_tree().quit()


## Un caso che si muove, un'immagine per volta.
func _film(what: Dictionary, size_text: String, path: String, from_s: float, length_s: float) -> void:
	var viewport := await _open(what.merged({lamp = null}, true) if "lamp" in what else what, size_text)
	var menu: MenuScreen = viewport.find_child("Menu", true, false)
	var time := 0.0
	if from_s > 0.0:
		_run(menu, from_s)
		time = from_s
	for i in roundi(length_s * FILM_FPS):
		if "lamp" in what and i == roundi(-from_s * FILM_FPS):
			_insist(menu)
		if "bottle" in what and menu.get_node("%Bottle").visible and time >= TOUCHED_S:
			menu.get_node("%Bottle")._leave()
			_open_note(menu)
		_run(menu, 1.0 / FILM_FPS)
		time += 1.0 / FILM_FPS
		(await _capture(viewport)).save_png("%s-%03d.png" % [path, i])
	viewport.queue_free()


## Nelle immagini un biglietto vero non si legge mai: è una sorpresa.
func _open_note(menu: MenuScreen) -> void:
	menu.get_node("%Bottle").opened.emit(1)
	menu.get_node("%NoteText").text = "Biglietto di prova, un po' più lungo: serve a vedere se il foglio basta."


func _insist(menu: MenuScreen) -> void:
	for i in LampPrank.TAPS:
		menu.get_node("%Lamp").tap()


func _run(menu: MenuScreen, seconds: float) -> void:
	for i in roundi(seconds / STEP_S):
		menu.advance(STEP_S)
		menu.get_node("Arena").advance(STEP_S)
		menu.get_node("%Lamp").advance(STEP_S)
		menu.get_node("%Bottle").advance(STEP_S)
		if menu.get_node("Arena").tower.get_child_count() > 0:
			menu.get_node("Arena").tower.get_child(0).advance(STEP_S)


func _capture(viewport: SubViewport) -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func _open(what: Dictionary, size_text: String) -> SubViewport:
	var viewport := _stage(size_text)
	var page := MarginContainer.new()
	page.size = viewport.size_2d_override
	viewport.add_child(page)
	var menu: MenuScreen = MENU.instantiate()
	menu.run = {round = 9}
	menu.night = 4
	menu.discovered = 5
	menu.tutorial_seen = true
	menu.now = what.now
	menu.luck = func() -> float: return 0.0 if "bottle" in what else 1.0
	menu.known.assign([&"naufrago", &"levriero", &"grappolo", &"larva", &"polena"])
	menu.get_node("%Lamp").rng.seed = 5
	page.add_child(menu)
	for node: Node in [menu, menu.get_node("Arena"), menu.get_node("%Lamp"), menu.get_node("%Bottle")] \
			+ menu.get_node("Arena").tower.get_children():
		node.set_process(false)
	for i in 3:
		await get_tree().process_frame
	if what.get("lamp") != null:
		_insist(menu)
	_run(menu, what.get("lamp", what.get("bottle", 0.0)) if what.get("lamp", 0.0) != null else 0.0)
	if "note" in what:
		_open_note(menu)
	if "lights" in what:
		_run(menu, what.lights)
	return viewport


## Una finestra finta. Come quella vera: la tela si allarga, mai sotto la base.
func _stage(size_text: String) -> SubViewport:
	var parts := size_text.split("x")
	var size := Vector2i(int(parts[0]), int(parts[1]))
	var times := minf(float(size.x) / BASE.x, float(size.y) / BASE.y)
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.size_2d_override = Vector2i((Vector2(size) / times).round())
	viewport.size_2d_override_stretch = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	return viewport
