extends CampaignCase
## I titoli di coda: come scorrono, e quando si vedono.

const STEP_S := 0.05

var _credits: CreditsScreen
var _ends := [0]


func test_every_line_goes_by() -> void:
	for canvas in CANVASES:
		await _open_credits(canvas)
		var lines: Control = _credits.get_node("%Lines")
		var last: Label = _credits.get_node("%Last")
		eq(lines.get_child_count(), Db.text("titoli.ruoli").split("\n").size() + 1, "%s" % canvas)
		var seen := {}
		while not _credits.is_last():
			_credits.advance(STEP_S)
			eq(last.modulate.a, 0.0, "l'ultima aspetta")
			for row: Control in lines.get_children():
				var y := lines.position.y + row.position.y
				if row.modulate.a == 1.0 and y + row.size.y <= _credits.horizon():
					seen[row] = true
		eq(seen.size(), lines.get_child_count(), "%s: ognuna si legge intera" % canvas)
		for label: Label in _credits.find_children("*", "Label", true, false):
			ok(label.get_combined_minimum_size().x <= canvas.x - 16.0, "%s: ci sta %s" % [canvas, label.text])
		_viewport.free()


func test_the_last_line_is_alone() -> void:
	await _open_credits()
	_to_the_last()
	var last: Label = _credits.get_node("%Last")
	eq(last.text, "Musa: mia moglie")
	var lines: Control = _credits.get_node("%Lines")
	ok(lines.position.y + lines.size.y <= 0.0, "le altre sono passate")
	_run(CreditsScreen.PAUSE_S)
	eq([last.modulate.a < 0.01, _credits.get_node("%Hint").visible], [true, false])
	_run(CreditsScreen.APPEAR_S + 0.1)
	eq([last.modulate.a, _ends[0]], [1.0, 0])
	ok(last.position.y > 0.0 and last.position.y + last.size.y < _credits.horizon())
	_run(CreditsScreen.STAY_S + CreditsScreen.LEAVE_S + 0.1)
	eq(_ends[0], 1, "finiscono da soli, una volta")
	_viewport.free()


func test_a_tap_hurries_another_skips() -> void:
	for gentle: bool in [false, true]:
		await _open_credits(PHONE, gentle)
		var slow := _climb()
		_tap_sky()
		eq([_climb() > slow * 2.0, _credits.get_node("%Hint").visible, _ends[0]], [true, true, 0])
		_run(CreditsScreen.GUARD_S)
		_tap_sky()
		eq(_ends[0], 1)
		_tap_sky()
		_credits.go_back()
		eq(_ends[0], 1, "una volta sola")
		_viewport.free()


func test_a_double_tap_does_not_skip() -> void:
	await _open_credits()
	_tap_sky()
	_tap_sky()
	_credits.go_back()
	eq(_ends[0], 0)
	_viewport.free()


## Chi ha accelerato vede comunque l'ultima riga con i suoi tempi.
func test_hurrying_keeps_the_last_pause() -> void:
	await _open_credits()
	_tap_sky()
	_to_the_last()
	_run(CreditsScreen.PAUSE_S + CreditsScreen.APPEAR_S + CreditsScreen.STAY_S - 0.2)
	eq([_ends[0], _credits.modulate.a], [0, 1.0])
	_viewport.free()


func test_gentle_sea_is_slower() -> void:
	var drifts: Array[float] = []
	for gentle: bool in [false, true]:
		await _open_credits(PHONE, gentle)
		var before := _drift()
		_run(3.0)
		drifts.append(_drift() - before)
		_viewport.free()
	near(drifts[0], drifts[1] * Sea.GENTLE_SLOWDOWN, 0.001)


## Ogni volta che si vince l'ultima notte, anche se la storia si è già letta.
func test_after_every_last_win() -> void:
	for again: bool in [false, true]:
		await _win_night(Nights.total(), Nights.total() - (0 if again else 1))
		if not again:
			await _read_story()
		ok(_main.screen is CreditsScreen, "già vinta: %s" % again)
		eq(_main.music.mode, Music.Mode.MUSIC)
		var profile := _main.store.profile()
		eq([Campaign.is_won(profile, Nights.total()), _main.store.load_run(true)], [true, {}], "già salvata")
		await _pass_credits()
		if not again:
			await _pass_unlocks()
		ok(_main.screen is ResultScreen)
		eq(_main.music.mode, Music.Mode.SEA)
		await _tap_on(_main.screen.get_node("%Campaign"))
		ok(_main.screen is CampaignScreen)
		await _close()


func test_no_other_night_has_them() -> void:
	await _win_night(Nights.total() - 1, Nights.total() - 2)
	await _read_story()
	ok(_main.screen is ResultScreen, "la penultima")
	await _close()
	await _win_night(Expert.number(Nights.total()), Nights.total())
	ok(_main.screen is ResultScreen, "l'ultima in Esperto")
	await _close()


func test_no_other_run_has_them() -> void:
	for night: int in [0, Maps.number(Maps.ids()[0])]:
		await _win_night(night, Nights.total())
		ok(_main.screen is ResultScreen, "partita %d" % night)
		await _close()


func test_back_gesture_goes_to_the_result() -> void:
	await _win_night(Nights.total(), Nights.total())
	await _back()
	ok(_main.screen is ResultScreen)
	await _close()


## Chiusa l'app durante i titoli la vittoria resta, e la storia non si ripete.
func test_closing_the_app_during_them() -> void:
	await _win_night(Nights.total(), Nights.total() - 1)
	await _read_story()
	ok(_main.screen is CreditsScreen)
	await _reopen()
	await _pass_unlocks()
	await _tap_on(_main.screen.get_node("%Campaign"))
	ok(_main.screen is CampaignScreen)
	eq(Campaign.is_won(_main.store.profile(), Nights.total()), true)
	await _close()


## Chiusa prima, mentre si legge com'è finita: letta quella, i titoli arrivano lo stesso, una volta.
func test_closing_the_app_before_them() -> void:
	await _win_night(Nights.total(), Nights.total() - 1)
	await _reopen()
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _read_story()
	await _pass_credits()
	await _pass_unlocks()
	ok(_main.screen is CampaignScreen)
	await _back()
	await _tap_on(_main.screen.get_node("%Campaign"))
	ok(_main.screen is CampaignScreen)
	await _close()


func _open_credits(canvas := PHONE, gentle := false) -> void:
	_credits = load("res://ui/credits.tscn").instantiate()
	_credits.fewer_flashes = gentle
	_ends = [0]
	var ends := _ends
	_credits.finished.connect(func() -> void: ends[0] += 1)
	await _open_alone(_credits, canvas)
	# Da qui il tempo lo dà la prova.
	_credits.set_process(false)


func _tap_sky() -> void:
	_tap(_credits.size / 2.0)


func _run(seconds: float) -> void:
	for i in roundi(seconds / STEP_S):
		_credits.advance(STEP_S)


func _to_the_last() -> void:
	while not _credits.is_last():
		_credits.advance(STEP_S)


func _drift() -> float:
	return (_credits.get_node("%Backdrop").material as ShaderMaterial).get_shader_parameter("sea_drift")


## Di quanto salgono le righe in un secondo.
func _climb() -> float:
	var before: float = _credits.get_node("%Lines").position.y
	_run(1.0)
	return before - _credits.get_node("%Lines").position.y


## Una partita qualunque, vinta fino alla schermata che viene dopo. `night` come in RunController.start().
func _win_night(night: int, won: int) -> void:
	_start_clean()
	_easy()
	await _open_with(won)
	_main._start(night)
	await _ready_to_tap()
	if _main.screen is OrderScreen:
		var team: Array = Nights.teams(night)[0] if _main.controller.state.is_night() else ORDER
		for id: StringName in team:
			await _tap_on(_main.screen.tiles[id])
		await _tap_on(_main.screen.get_node("%Confirm"))
	await _play_until_end()
	eq(_main.controller.state.phase, &"won", "partita %d" % night)
