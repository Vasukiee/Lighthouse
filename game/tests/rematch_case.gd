class_name RematchCase
extends FlowCase
## Ciò che serve a provare rivincite e Veglia: profili con le Nemesi già battute, e i passaggi sulle schermate.

const ALL: Array[StringName] = [&"risepolto", &"riflessa", &"lungo", &"scucito"]


func _store(beaten := ALL) -> SaveStore:
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	profile.nemesi.met.assign(beaten)
	profile.nemesi.beaten.assign(beaten)
	profile.nemesi.bosses = 7
	profile.nemesi.theme = {seed = 3, number = 2}
	store.save_profile(profile)
	return store


func _open_eyes(c: RunController) -> void:
	while not (c.combat as Duel).is_open():
		c.combat.step()


func _finish(c: RunController, victory: bool) -> void:
	_open_eyes(c)
	if victory:
		c.combat.main.hp = 0.0
	else:
		(c.combat as Duel).hit_tower(c.combat.main, 2.0)
	c.combat.step()
	eq([c.combat.finished, c.combat.won], [true, victory])


func _bytes(file: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(temp_dir().path_join(file))


func _open_bestiary(beaten := ALL, met := ALL) -> BestiaryScreen:
	var store := _store(beaten)
	var profile := store.profile()
	profile.nemesi.met.assign(met)
	store.save_profile(profile)
	await _open()
	await _tap_on(_main.screen.get_node("%Bestiary"))
	return _main.screen


func _open_nemesis(id: StringName) -> void:
	_main.screen.tiles[id].tapped.emit()
	await _settle()
	_main._process(Main.GUARD_S)


func _end(play: Play, victory: bool) -> void:
	for i in 600:
		play.advance(1.0 / 30.0)
		if (play.controller.combat as Duel).is_open():
			break
	if victory:
		play.controller.combat.main.hp = 0.0
	else:
		play.controller.state.hp = 0.0
	for i in 300:
		play.advance(1.0 / 30.0)
		if play.get_node("%After").visible:
			break
	ok(play.get_node("%After").visible, "il riquadro della fine")
	await _settle()
	_main._process(Main.GUARD_S)
	play.advance(Play.GUARD_S)
