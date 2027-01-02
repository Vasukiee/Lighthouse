extends CampaignCase
## Cosa si dice quando finisce la campagna: cosa si è aperto, e dove sta. Una volta sola.


func test_what_is_told() -> void:
	var profile := SaveStore.new(temp_dir()).profile()
	_progress(profile, Nights.total() - 1)
	eq(Campaign.untold(profile), [] as Array[StringName], "prima niente ne parla")
	_progress(profile, Nights.total())
	eq(Campaign.unlocks(profile), [&"esperto", &"pescatore"] as Array[StringName], "al Cieco servono anche le mappe")
	eq(Campaign.untold(profile), [] as Array[StringName])
	profile.campagna.dette = [&"esperto"] as Array[StringName]
	eq(Campaign.untold(profile), Campaign.late_heroes(profile), "solo ciò che manca")


## Il Cieco arriva con la terza mappa vinta, e si annuncia da solo tornando al menu.
func test_the_third_map_brings_the_blind_man() -> void:
	var profile := _progress(SaveStore.new(temp_dir()).profile(), Nights.total())
	for i in 3:
		eq(&"cieco" in Campaign.unlocks(profile), false, "%d mappe" % i)
		profile.mappe.done[Maps.ids()[i]] = [&"vinci"] as Array[StringName]
	eq(Campaign.unlocks(profile), [&"esperto"] + Db.ids(&"personaggi").filter(Db.is_late))
	eq(Campaign.untold(profile), [&"cieco"] as Array[StringName])


func test_damaged_saves() -> void:
	for case: Array in [[null, []], ["esperto", []], [[3, &"esperto", &"esperto", "x"], [&"esperto"]]]:
		eq(Campaign.read({campagna = {dette = case[0]}}).dette, case[1], str(case))


func test_the_page() -> void:
	for canvas in CANVASES:
		var page := _page()
		await _open_alone(page, canvas)
		eq(page.get_node("%List").get_child_count(), 2)
		_check_controls(page, Rect2(Vector2.ZERO, canvas), "%s" % canvas)
		ok(page.get_node("Page").get_combined_minimum_size().y <= canvas.y, "%s: ci sta tutto" % canvas)
		_viewport.free()


## Chi aveva già finito la campagna lo legge aprendo l'app, e poi mai più.
func test_who_had_already_finished() -> void:
	for by_gesture: bool in [false, true]:
		_start_clean()
		var store := SaveStore.new(temp_dir())
		var profile := _progress(store.profile(), Nights.total())
		profile.campagna.dette.clear()
		store.save_profile(profile)
		await _open()
		ok(_main.screen is UnlocksScreen)
		if by_gesture:
			await _ready_to_tap()
			await _back()
		else:
			await _ready_to_tap()
			await _pass_unlocks()
		ok(_main.screen is MenuScreen)
		eq(Campaign.untold(_main.store.profile()), [] as Array[StringName])
		await _reopen()
		ok(_main.screen is MenuScreen, "una volta sola")
		await _close()


## Se non si può scrivere, almeno non si ripete a ogni ritorno nel menu.
func test_unwritten_is_not_repeated() -> void:
	await _open_with(Nights.total())
	_main._told = [] as Array[StringName]
	var profile := _main.store.profile()
	profile.campagna.dette.clear()
	_main.store.save_profile(profile)
	_main.show_menu()
	await _ready_to_tap()
	await _pass_unlocks()
	_main.store.save_profile(profile)
	_main.show_menu()
	await _ready_to_tap()
	ok(_main.screen is MenuScreen)
	await _close()


func _page() -> UnlocksScreen:
	var page: UnlocksScreen = load("res://ui/unlocks.tscn").instantiate()
	page.unlocks.assign([&"esperto", &"pescatore"])
	return page
