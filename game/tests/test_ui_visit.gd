extends FlowCase
## Easter egg: chi non è a casa sua, nel bestiario.


func _all() -> Dictionary:
	var result := {}
	for id in Bestiary.ids():
		result[id] = {seen = 9, kills = 90, read = Bestiary.STUDIED}
	return result


func _screen(bestiary: Dictionary, rolls: Array) -> BestiaryScreen:
	var left := rolls.duplicate()
	var screen: BestiaryScreen = load("res://ui/bestiary.tscn").instantiate()
	screen.bestiary = bestiary
	screen.luck = func() -> float: return left.pop_front()
	await _open_alone(screen)
	return screen


func _look(screen: BestiaryScreen, id: StringName) -> Array:
	var picture: CreaturePicture = screen.tiles[id].get_node("%Picture")
	return [picture.kind, picture.guest]


func test_who_can_go() -> void:
	eq(Visit.roll(_all(), Callable()), null)
	eq(Visit.roll(_all(), func() -> float: return Visit.CHANCE), null)
	eq(Visit.roll({}, func() -> float: return 0.0), null, "chi non è studiato non si muove")
	var seen := {}
	for i in 100:
		for j in 100:
			var rolls := [0.0, i / 99.0, j / 99.0]
			var visit := Visit.roll(_all(), func() -> float: return rolls.pop_front())
			ok(visit.away != visit.host)
			seen[visit.away] = true
			seen[visit.host] = true
	eq(seen.size(), Db.ids(&"nemici").size() - 1)
	ok(BellCrab.KIND not in seen)
	var fresh := _all()
	for id: StringName in Db.ids(&"nemici"):
		fresh[id].read = Bestiary.SEEN
	eq(Visit.roll(fresh, func() -> float: return 0.0), null, "una pagina nuova si legge intera")


func test_found_it_goes_home() -> void:
	var screen := await _screen(_all(), [0.0, 0.0, 0.5])
	var visit := screen._visit
	eq([_look(screen, visit.away), _look(screen, visit.host)], [[&"", &""], [visit.host, visit.away]])
	var lit: CreaturePicture = screen.get_node("%Lit")
	for i in 2:
		screen.tiles[visit.away].tapped.emit()
		eq([lit.kind, lit.guest, lit.is_empty_lit, screen._sign.is_visible_in_tree()], [&"", &"", true, true])
		ok(screen.get_node("%Story").visible, "la pagina si legge lo stesso")
		screen.close_sheet()
	for id: StringName in Bestiary.ids():
		if id not in [visit.away, visit.host]:
			screen.tiles[id].tapped.emit()
			eq([lit.kind, lit.guest, lit.is_empty_lit, screen._sign.visible], [id, &"", false, false])
			screen.close_sheet()
	screen.tiles[visit.host].tapped.emit()
	eq([lit.kind, lit.guest, screen._sign.visible], [visit.host, visit.away, false])
	await (Engine.get_main_loop() as SceneTree).process_frame
	screen.close_sheet()
	eq([_look(screen, visit.away), _look(screen, visit.host)], [[visit.away, &""], [visit.host, &""]])
	screen.tiles[visit.away].tapped.emit()
	eq([lit.kind, lit.guest, lit.is_empty_lit, screen._sign.visible], [visit.away, &"", false, false])


func test_nothing_is_saved() -> void:
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	profile.bestiary = _all()
	store.save_profile(profile)
	luck = 0.0
	await _open()
	var before := JSON.stringify(_main.store.profile())
	_main._show_bestiary()
	await _ready_to_tap()
	var screen: BestiaryScreen = _main.screen
	ok(screen._visit != null)
	screen.tiles[screen._visit.host].tapped.emit()
	screen.close_sheet()
	eq(JSON.stringify(_main.store.profile()), before)
