extends "res://tools/egg_shot.gd"
## Gli Easter egg fuori dal menu, su uno schermo finto: il granchio suonato, la larva in pausa e i boss che ballano.
## Uso: godot --path game res://tools/egg_match_shot.tscn -- --out=CARTELLA [--dim=360x800,LxA] [--casi=granchio,larva,palombaro,soffio,banco,relitto]
## Con --film=FOTOGRAMMI_AL_SECONDO ogni caso diventa una serie di immagini, e accanto un elenco di suoni con il loro istante.
## Di un boss che balla: --battito=SECONDI per provare un brano con un altro passo, --folla=1 per tenere in campo anche gli altri.

const PHONE_BESTIARY: PackedScene = preload("res://ui/bestiary.tscn")
const PLAY: PackedScene = preload("res://ui/play.tscn")
## Quando si tocca il granchio: un tocco, la risposta al suo ritmo, poi troppi.
const TAPS_S: Array[float] = [0.5, 3.8, 4.2, 11.8, 12.0, 12.2, 12.4, 12.6, 12.8, 13.0, 13.2, 13.4, 13.6, 13.8, 14.0]
## Caso → quanto dura il film, e gli istanti delle immagini ferme.
const MATCH_CASES := {
	"granchio": {film = 17.0, stills = [0.55, 5.5, 14.8, 16.5]},
	"larva": {film = 13.0, stills = [2.5, 5.0, 5.5, 9.5]},
	"palombaro": {film = 67.0, stills = [2.0, 9.0, 12.1, 12.6, 13.1, 45.0]},
	"soffio": {film = 61.0, stills = [2.0, 9.0, 12.1, 12.6, 13.1, 17.0]},
	"banco": {film = 64.0, stills = [2.0, 9.0, 9.3, 12.5, 15.0, 25.0]},
	"relitto": {film = 60.0, stills = [2.0, 12.0, 13.0, 17.0, 30.0, 50.0]},
}

## Boss che balla → da che angolo arriva, da quanti metri, e quando lo si colpisce fino a cambiargli aspetto.
const DANCERS := {
	"palombaro": {angle = 1.9, from_m = 11.0, hits = [30.0]},
	"soffio": {angle = -1.9, from_m = 11.0, hits = []},
	"banco": {angle = -1.9, from_m = 11.0, hits = [11.0, 21.0]},
	"relitto": {angle = -PI / 2.0, from_m = 8.5, hits = [18.0]},
}
## Con --folla: ogni quanti secondi arriva qualcuno, e a quanti metri dal faro sparisce.
const CROWD_S := 1.5
const CROWD_M := 2.5
## Il Relitto, quando torna, riparte da qui: il resto della strada è al buio.
const BACK_M := 8.0

## Quanto corre il ballo rispetto al brano che ha adesso.
var _pace := 1.0
var _beat_s := 0.0
var _crowd := false
var _song := &""
var _lit := 0
var _arrived := 0
var _sounds: Array = []
var _time := 0.0


func _ready() -> void:
	var options := {out = "user://", dim = "360x640,360x800,1280x720", casi = ",".join(MATCH_CASES.keys())}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1]
	_beat_s = float(options.get("battito", 0.0))
	_crowd = "folla" in options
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
	var actor: Control
	match case_name:
		"granchio":
			actor = await _crab(viewport)
		"larva":
			actor = await _larva(viewport)
		_:
			actor = await _dancer(viewport, case_name)
	for i in times.size():
		while times[i] - _time > 0.0001:
			var step: float = minf(1.0 / 60.0, times[i] - _time)
			if case_name == "granchio":
				for at in TAPS_S:
					if at >= _time and at < _time + step:
						actor.tap()
			if case_name in DANCERS:
				_lead(actor, DANCERS[case_name].hits, step)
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


func _dancer(viewport: SubViewport, kind: StringName) -> Control:
	BossDance.always = true
	var play: Play = PLAY.instantiate()
	play.controller = Play.debug_controller(7)
	play.controller.state.light_mode = &"larga"
	viewport.add_child(play)
	play.set_process(false)
	play.arena.set_process(false)
	for i in 4:
		await get_tree().process_frame
	play.get_node("%Panel").ignite_requested.emit()
	for i in 30:
		play.advance(0.05)
	var fight := play.controller.combat
	fight.enemies.clear()
	fight.attackers_enabled = false
	fight.state.hp = 1e6
	fight.spawn(kind, DANCERS[kind].angle, DANCERS[kind].from_m)
	if kind == Wreck.SHIP:
		fight.wreck = Wreck.new(fight)
		fight.wreck.begin_alone(fight.enemies[0])
	_pace = BossDance.BEATS_S[BossDance.SONGS[kind]] / _beat_s if _beat_s > 0.0 else 1.0
	_song = &""
	_lit = fight.enemies[0].portholes
	return play


## Un istante di chi balla, prima che passi: solo lui in campo, e i colpi quando è ora.
func _lead(play: Play, hits: Array, step: float) -> void:
	var fight := play.controller.combat
	# Gli altri del round coprirebbero il ballo: se restano, mai fino al faro.
	fight.enemies.assign(fight.enemies.filter(func(e: Enemy) -> bool: return e.is_boss or _crowd and e.r > CROWD_M))
	if _crowd and floori(_time / CROWD_S) != floori((_time - step) / CROWD_S):
		_arrived += 1
		fight.spawn(&"naufrago", _arrived * 2.4, 9.5)
	play._dance_s += step * (_pace - 1.0)
	var first := fight.enemies[0]
	var song := BossDance.AT_SEA if first.is_sunk else BossDance.SONGS[first.kind]
	if song != _song:
		_song = song
		play._dance_s = 0.0
		_sounds.append([_time, song])
	if first.kind == Wreck.SHIP and first.portholes != _lit:
		_lit = first.portholes
		if _lit > 0:
			_sounds.append([_time, &"oblo", 1.0 + Sfx.PORTHOLE_RISE * (_lit - 1)])
	for at: float in hits:
		if at >= _time and at < _time + step:
			for e: Enemy in fight.enemies.duplicate():
				fight.damage(e, 1e6 if "divide" not in e.data else e.hp - e.max_hp * 0.3, &"becchino")
	for e in fight.enemies:
		if e.kind == Wreck.SHIP and not e.is_sunk and e.act > 0 and e.r > BACK_M:
			e.r = BACK_M
			e.prev_r = BACK_M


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
