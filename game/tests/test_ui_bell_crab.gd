extends FlowCase
## Easter egg: il Granchio campanaro che si suona, nella sua scheda.


class SpySfx extends Sfx:
	var started: Array[StringName] = []
	var stopped: Array[StringName] = []

	func play(id: StringName, _pan := 0.0, _db := 0.0, _pitch := 1.0) -> void:
		started.append(id)

	func stop(id: StringName) -> void:
		stopped.append(id)

	func take() -> Array[StringName]:
		var result := started
		started = []
		return result


const CHIME := BellCrab.CHIME

var _spy: SpySfx


func _make_sfx() -> Sfx:
	_spy = SpySfx.new()
	return _spy


func _crab() -> BellCrab:
	return _main.screen.get_node("%BellCrab")


func _lit() -> CreaturePicture:
	return _main.screen.get_node("%Lit")


func _open_sheet(id := BellCrab.KIND, seen := 3) -> void:
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	if seen > 0:
		profile.bestiary[id] = {seen = seen, kills = 0, read = 1}
	store.save_profile(profile)
	await _open()
	await _tap_on(_main.screen.get_node("%Bestiary"))
	_crab().set_process(false)
	await _tap_on(_main.screen.tiles[id].get_node("%Tap"))
	_spy.take()


func _run(seconds: float) -> void:
	for i in roundi(seconds / FRAME_S):
		_crab().advance(FRAME_S)


func _ring(times := 1, gap_s := 0.0) -> void:
	for i in times:
		_tap(_lit().get_global_rect().get_center())
		_run(gap_s)


## Un tocco, e lui batte i suoi cinque colpi.
func _until_he_listens() -> void:
	_ring()
	_run(BellCrab.QUIET_S + BellCrab.KNOCKS[-1] + 0.1)
	eq(_crab().state(), BellCrab.State.LISTENING)
	_spy.take()


func test_a_tap_rings_the_bell() -> void:
	await _open_sheet()
	_ring()
	eq(_spy.take(), [CHIME], "un dito, un rintocco")
	eq(_lit().shift, Vector2i(0, -BellCrab.HOP))
	_run(BellCrab.HOP_S + 0.05)
	eq(_lit().shift, Vector2i.ZERO, "torna giù")
	_run(1.0)
	eq(_spy.take(), [])
	await _close()


func test_he_knocks_and_waits() -> void:
	for taps in [1, BellCrab.FEW, BellCrab.FEW + 1]:
		await _open_sheet()
		_ring(taps, 0.3)
		_spy.take()
		_run(BellCrab.QUIET_S + BellCrab.KNOCKS[-1])
		eq(_spy.take().size(), BellCrab.KNOCKS.size() if taps <= BellCrab.FEW else 0, "%d tocchi" % taps)
		_run(60.0)
		eq(_spy.take(), [], "senza risposta non insiste")
		await _close()


func test_the_answer_starts_the_tune() -> void:
	await _open_sheet()
	_until_he_listens()
	_ring(2, 0.4)
	_run(1.0)
	eq(_spy.take(), [CHIME, CHIME, BellCrab.TUNE])
	ok(_lit().shift.x != 0, "dondola")
	_ring(3, 0.1)
	eq(_spy.take(), [], "mentre suona non lo si disturba")
	_run(BellCrab.SWAY_S - 0.5)
	eq([_crab().state(), _lit().shift], [BellCrab.State.TUNE, Vector2i.ZERO], "sulla coda sta fermo")
	_run(3.0)
	eq([_crab().state(), _lit().shift, _spy.stopped], [BellCrab.State.IDLE, Vector2i.ZERO, []])
	await _close()


func test_a_wrong_answer_does_nothing() -> void:
	# [quanto si aspetta prima, quanto tra i due colpi]
	for case: Array in [[0.3, BellCrab.LEAST_GAP_S - 0.1], [0.3, BellCrab.MOST_GAP_S + 0.1], [BellCrab.ANSWER_S - 0.2, 0.4]]:
		await _open_sheet()
		_until_he_listens()
		_run(case[0])
		_ring(2, case[1])
		_run(1.0)
		ok(BellCrab.TUNE not in _spy.take(), str(case))
		await _close()


## Il colpo che interrompe i suoi non vale come risposta.
func test_a_hurried_answer_does_not_count() -> void:
	await _open_sheet()
	_ring()
	_run(BellCrab.QUIET_S + BellCrab.KNOCKS[-1] - 0.2)
	_ring(1, 0.4)
	_ring(1, 1.0)
	ok(BellCrab.TUNE not in _spy.take())
	await _close()


func test_too_many_taps_offend_him() -> void:
	await _open_sheet()
	_ring(BellCrab.TOO_MANY - 1, 0.3)
	_run(BellCrab.TOO_MANY_S)
	_ring(BellCrab.TOO_MANY - 1, 0.3)
	ok(_crab().state() != BellCrab.State.LEAVING, "con calma si può")
	_run(BellCrab.TOO_MANY_S)
	_ring(BellCrab.TOO_MANY, 0.3)
	_run(BellCrab.LEAVE_S)
	_spy.take()
	ok(_lit().picture_rect().position.x >= _lit().size.x, "è uscito")
	var dark: CreaturePicture = _main.screen.get_node("%Dark")
	eq([dark.kind, dark.shift], [BellCrab.KIND, Vector2i.ZERO], "al buio i suoi occhi restano")
	_ring(3, 0.3)
	_run(10.0)
	eq(_spy.take(), [], "non c'è più nessuno da suonare")
	await _back()
	await _tap_on(_main.screen.tiles[BellCrab.KIND].get_node("%Tap"))
	eq(_lit().shift, Vector2i.ZERO, "riaprendo è tornato")
	_ring()
	eq(_spy.take(), [CHIME])
	await _close()


func test_closing_the_sheet_stops_the_tune() -> void:
	await _open_sheet()
	_until_he_listens()
	_ring(2, 0.4)
	_run(1.0)
	_spy.take()
	await _back()
	eq(_spy.stopped, [BellCrab.TUNE])
	_run(10.0)
	eq([_spy.take(), _lit().shift], [[], Vector2i.ZERO])
	await _close()


func test_nobody_else_rings() -> void:
	for case: Array in [[&"polena", 3], [BellCrab.KIND, 0]]:
		await _open_sheet(case[0], case[1])
		_ring(3, 0.3)
		_run(5.0)
		eq(_spy.take(), [], str(case))
		await _close()


## Quello vero sa fermare un suono a metà.
func test_the_tune_can_be_stopped() -> void:
	_open_viewport(PHONE)
	var sfx := Sfx.new()
	_viewport.add_child(sfx)
	sfx.play(BellCrab.TUNE)
	eq(sfx.voices_of(BellCrab.TUNE).size(), 1)
	sfx.stop(BellCrab.TUNE)
	eq(sfx.voices_of(BellCrab.TUNE).size(), 0)
	await _free_app()
