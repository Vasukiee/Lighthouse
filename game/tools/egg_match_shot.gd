extends "res://tools/egg_shot.gd"
## Gli Easter egg fuori dal menu, su uno schermo finto: il granchio suonato e la larva in pausa.
## Uso: godot --path game res://tools/egg_match_shot.tscn -- --out=CARTELLA [--dim=360x800,LxA] [--casi=granchio,larva]
## Con --film=FOTOGRAMMI_AL_SECONDO ogni caso diventa una serie di immagini, e accanto un elenco di suoni con il loro istante.

const PHONE_BESTIARY: PackedScene = preload("res://ui/bestiary.tscn")
const PLAY: PackedScene = preload("res://ui/play.tscn")
## Quando si tocca il granchio: un tocco, la risposta al suo ritmo, poi troppi.
const TAPS_S: Array[float] = [0.5, 3.8, 4.2, 11.8, 12.0, 12.2, 12.4, 12.6, 12.8, 13.0, 13.2, 13.4, 13.6, 13.8, 14.0]
## Caso → quanto dura il film, e gli istanti delle immagini ferme.
const MATCH_CASES := {
	"granchio": {film = 17.0, stills = [0.55, 5.5, 14.8, 16.5]},
	"larva": {film = 13.0, stills = [2.5, 5.0, 5.5, 9.5]},
}

var _sounds: Array = []
var _time := 0.0


func _ready() -> void:
	var options := {out = "user://", dim = "360x640,360x800,1280x720", casi = ",".join(MATCH_CASES.keys())}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1]
	for size_text: String in options.dim.split(","):
		for case_name: String in options.casi.split(","):
			var what: Dictionary = MATCH_CASES[case_name]
			var path: String = "%s/%s-%s" % [options.out, case_name, size_text]
			var times: Array = what.stills
			if "film" in options:
				times = range(roundi(what.film * float(options.film))).map(func(i: int) -> float: return i / float(options.film))
			await _shoot(case_name, size_text, path, times)
	get_tree().quit()


func _shoot(case_name: String, size_text: String, path: String, times: Array) -> void:
	_sounds.clear()
	_time = 0.0
	var viewport := _stage(size_text)
	var actor: Control = (await _crab(viewport)) if case_name == "granchio" else (await _larva(viewport))
	for i in times.size():
		while times[i] - _time > 0.0001:
			var step: float = minf(1.0 / 60.0, times[i] - _time)
			if case_name == "granchio":
				for at in TAPS_S:
					if at >= _time and at < _time + step:
						actor.tap()
			actor.advance(step)
			_time += step
		(await _capture(viewport)).save_png("%s-%03d.png" % [path, i])
	FileAccess.open(path + ".json", FileAccess.WRITE).store_string(JSON.stringify(_sounds))
	viewport.queue_free()


func _crab(viewport: SubViewport) -> Control:
	var page := MarginContainer.new()
	page.size = viewport.size_2d_override
	viewport.add_child(page)
	var screen: BestiaryScreen = PHONE_BESTIARY.instantiate()
	for id: StringName in [&"naufrago", &"levriero", &"larva", BellCrab.KIND]:
		screen.bestiary[id] = {seen = 9, kills = 60, read = Bestiary.STUDIED}
	screen.sounded.connect(func(id: StringName) -> void: _sounds.append([_time, id]))
	page.add_child(screen)
	screen.get_node("%BellCrab").set_process(false)
	await get_tree().process_frame
	screen.tiles[BellCrab.KIND].tapped.emit()
	for i in 4:
		await get_tree().process_frame
	return screen.get_node("%BellCrab")


func _larva(viewport: SubViewport) -> Control:
	var play: Play = PLAY.instantiate()
	play.controller = Play.debug_controller(7)
	play.knows_larva = true
	play.set_process(false)
	viewport.add_child(play)
	play.set_process(false)
	for i in 4:
		await get_tree().process_frame
	play.get_node("%Panel").ignite_requested.emit()
	for i in 200:
		play.advance(0.05)
	play.pause()
	var visitor: PauseVisitor = play.get_node("%PauseVisitor")
	visitor.set_process(false)
	for i in 4:
		await get_tree().process_frame
	visitor.advance(PauseVisitor.WAIT_S)
	return visitor
