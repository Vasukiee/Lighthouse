extends FlowCase
## Easter egg: la larva che passa nella pausa dimenticata.


func _play() -> Play:
	return _main.screen


func _visitor() -> PauseVisitor:
	return _play().get_node("%PauseVisitor")


func _open_fight(knows_larva := true) -> void:
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	if knows_larva:
		profile.bestiary[&"larva"] = {seen = 3, kills = 0, read = 1}
	store.save_profile(profile)
	await _open()
	await _to_first_preparation()
	_visitor().set_process(false)
	_ignite()
	_run_play(Play.START_S + 1.0)


func _pause() -> void:
	await _tap_on(_play().get_node("%PauseButton"))


func _wait(seconds: float) -> void:
	for i in roundi(seconds / 0.05):
		_visitor().advance(0.05)


func test_she_passes_once() -> void:
	await _open_fight()
	_wait(PauseVisitor.WAIT_S + 1.0)
	eq(_visitor().is_passing(), false, "non mentre si gioca")
	await _pause()
	var before := JSON.stringify(_play().controller.state.to_dict())
	_wait(PauseVisitor.WAIT_S - 1.0)
	eq(_visitor().is_passing(), false)
	_wait(1.5)
	ok(_visitor().is_passing())
	ok(_visitor().place().position.x < 0.0, "entra da fuori")
	_wait(PauseVisitor.WALK_S)
	ok(_visitor().is_looking())
	var title: Control = _play().get_node("%PauseTitle")
	ok(_visitor().place().end.y <= title.global_position.y, "sta sopra il titolo")
	near(_visitor().place().get_center().x, _play().size.x / 2.0, 3.0)
	_wait(PauseVisitor.LOOK_S)
	ok(_visitor().is_passing() and not _visitor().is_looking(), "riparte")
	_wait(PauseVisitor.WALK_S)
	eq(_visitor().is_passing(), false)
	_wait(PauseVisitor.WAIT_S * 2.0)
	eq(_visitor().is_passing(), false, "una volta per pausa")
	eq(JSON.stringify(_play().controller.state.to_dict()), before, "la partita non si muove")
	await _tap_on(_play().get_node("%Resume"))
	await _pause()
	_wait(PauseVisitor.WAIT_S + 1.0)
	ok(_visitor().is_passing(), "alla pausa dopo sì")
	await _tap_on(_play().get_node("%Resume"))
	eq(_visitor().is_passing(), false, "riprendendo sparisce")
	await _close()


func test_any_touch_starts_the_wait_again() -> void:
	await _open_fight()
	await _pause()
	_wait(PauseVisitor.WAIT_S - 1.0)
	_tap(Vector2(20.0, 400.0))
	_wait(PauseVisitor.WAIT_S - 1.0)
	eq(_visitor().is_passing(), false)
	# Chi mette in pausa da fuori, a pausa già aperta, non la fa ricominciare.
	_play().pause()
	_wait(2.0)
	ok(_visitor().is_passing())
	await _close()


func test_buttons_work_while_she_passes() -> void:
	await _open_fight()
	await _pause()
	_wait(PauseVisitor.WAIT_S + PauseVisitor.WALK_S + 1.0)
	ok(_visitor().is_looking())
	var play := _play()
	await _tap_on(play.get_node("%Settings"))
	ok(_main.screen is SettingsScreen)
	var at: Rect2 = play.get_node("%PauseVisitor").place()
	for i in 200:
		play.get_node("%PauseVisitor").advance(0.05)
	eq(play.get_node("%PauseVisitor").place(), at, "con le impostazioni davanti aspetta")
	await _close()


func test_she_stays_away() -> void:
	await _open_fight(false)
	await _pause()
	_wait(PauseVisitor.WAIT_S + 1.0)
	eq(_visitor().is_passing(), false, "chi non la conosce non la vede")
	await _close()


func test_she_needs_room() -> void:
	await _open_fight()
	await _pause()
	_visitor().top = _play().get_node("%PauseTitle").global_position.y - PauseVisitor.ROOM_PX + 1.0
	_wait(PauseVisitor.WAIT_S + 1.0)
	eq(_visitor().is_passing(), false, "senza posto non passa")
	await _close()
