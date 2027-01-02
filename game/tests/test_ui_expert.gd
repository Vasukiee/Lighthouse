extends CampaignCase
## L'Esperto nelle pagine: dove si trova, cosa dice, e cosa si vede mentre si gioca.

var _screen: CampaignScreen
var _sent := []


func test_hidden_until_the_end() -> void:
	for won: int in [0, 6, Nights.total() - 1]:
		await _page(won)
		eq(_node("%Modes").visible, false, "%d vinte" % won)
		_viewport.free()


func test_the_page() -> void:
	for canvas in CANVASES:
		await _page(Nights.total(), range(1, Nights.total() + 1), {}, canvas)
		eq([_node("%Modes").is_visible_in_tree(), _screen.night], [true, Nights.total()])
		await _press("%Expert")
		eq([_screen.night, _node("%Stair").is_over], [Expert.number(Nights.total()), false])
		for night in [3, 12, 20, 22, 30]:
			await _choose(night)
			eq(_screen.night, Expert.number(night))
			eq(_node("%Night").text, "Notte %d · %d round" % [night, Nights.rounds(night)])
			var rules: PackedStringArray = _node("%Rules").text.split("\n")
			eq(rules[0], "Ogni colpo vale doppio.")
			eq("Mai la stessa luce due round di fila." in rules, Nights.light_modes(night).size() > 1, "notte %d" % night)
			ok("I boss si ripetono." in rules)
			eq("La nebbia si regola su chi porti." in rules, Nights.teams(night).size() > 1, "notte %d" % night)
			eq([_node("%AidRow").visible, _node("%Moons").visible, _node("%Difficulty").visible], [false, false, false])
			_check_controls(_screen, Rect2(Vector2.ZERO, canvas), "%s notte %d" % [canvas, night])
			var step: StairStep = _node("%Stair").steps[night]
			ok(_node("%Scroll").get_global_rect().encloses(step.get_global_rect()), "%s: la notte %d si vede" % [canvas, night])
		await _choose(3)
		await _press("%Normal")
		eq([_screen.night, _node("%Stair").is_over], [3, true])
		_viewport.free()


## La prima volta si comincia dalla notte 1, e le altre sono chiuse. Dopo si va alla prima che manca.
func test_one_at_a_time() -> void:
	for won: int in [0, 1, 6]:
		await _page(Nights.total(), range(1, won + 1), {night = 30, round = 2})
		await _press("%Expert")
		eq(_screen.night, Expert.number(won + 1), "%d vinte" % won)
		var step: StairStep = _node("%Stair").steps[won + 1]
		ok(_node("%Scroll").get_global_rect().encloses(step.get_global_rect()), "%d vinte: si vede" % won)
		for night in range(1, Nights.total() + 1):
			eq(_node("%Stair").steps[night].disabled, night > won + 1, "%d vinte, notte %d" % [won, night])
		await _choose(won + 2)
		eq(_screen.night, Expert.number(won + 1), "quella dopo non si tocca")
		_viewport.free()


func test_red_moons() -> void:
	await _page(Nights.total(), [1, 3])
	eq([_screen.night, _moon(1), _moon(2), _moon(3)], [202, true, false, true])
	await _press("%Normal")
	eq([_moon(1), _moon(3)], [false, false], "in Normale no")
	_viewport.free()


## Riparte da dove si era: la notte in corso, o la prima che manca.
func test_where_it_opens() -> void:
	for case: Array in [[[], {}, 30], [[1, 2, 5], {}, 203], [[1], {night = 9, round = 2}, 9], [[], {night = 209, round = 2}, 209]]:
		await _page(Nights.total(), case[0], case[1])
		eq(_screen.night, case[2], str(case))
		eq([_node("%Normal").button_pressed, _node("%Expert").button_pressed], [case[2] < 200, case[2] > 200])
		_viewport.free()


## In corso ce n'è una sola: l'altra si lascia solo dicendolo.
func test_asks_before_leaving_the_other() -> void:
	await _page(Nights.total(), range(1, 9), {night = 9, round = 4})
	await _press("%Expert")
	eq([_screen.night, _node("%Continue").visible], [209, false])
	await _press("%Start")
	eq([_node("%ConfirmNote").text, _node("%Yes").text],
			["La notte 9 è al round 4: dovrai ricominciarla.", "Comincia la notte 9 in Esperto"])
	eq(_sent, [])
	await _press("%Yes")
	eq(_sent, [[209, false]])
	_viewport.free()
	await _page(Nights.total(), [], {night = 209, round = 4})
	eq(_node("%Continue").is_visible_in_tree(), true)
	await _press("%Normal")
	eq([_screen.night, _node("%Continue").visible], [9, false])
	await _press("%Start")
	eq([_node("%ConfirmNote").text, _node("%Yes").text],
			["La notte 9 in Esperto è al round 4: dovrai ricominciarla.", "Comincia la notte 9"])
	_viewport.free()


func test_the_menu_says_it() -> void:
	var menu: MenuScreen = load("res://ui/menu.tscn").instantiate()
	menu.night = Nights.total() + 1
	menu.night_run = {night = 209, round = 10}
	await _open_alone(menu)
	eq(menu.get_node("%Campaign").text, "Esperto · Notte 9, round 10")
	_viewport.free()


## Una notte intera: niente storia, la luce usata è spenta, e alla fine si va alla prossima o si torna alla scala.
func test_a_night_from_start_to_end() -> void:
	_set_enemy_health(1)
	await _open_with(Nights.total())
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Expert"))
	await _ready_to_tap()
	await _tap_on(_main.screen.get_node("%Start"))
	eq([_main.controller.state.night, _main.screen is StoryScreen], [201, false])
	await _choose_card()
	_main.controller.state.lights_used.append(&"larga")
	_main.controller.state.round = 2
	_main.controller.set_light(&"media")
	var panel: ControlPanel = _main.screen.get_node("%Panel")
	eq([panel.light_buttons[&"larga"].disabled, panel.light_buttons[&"larga"].text], [true, "Larga\nappena usata"])
	eq([panel.light_buttons[&"media"].disabled, panel.light_buttons[&"stretta"].disabled], [false, false])
	eq(_main.screen.get_node("%PauseNight").text, "Notte 1, in Esperto")
	await _close()


## Chi rigioca in Normale resta in Normale, anche se ha già vinto qualcosa in Esperto.
func test_back_to_the_same_ladder() -> void:
	for night: int in [12, 212]:
		var store := SaveStore.new(temp_dir())
		var profile := _progress(store.profile(), Nights.total())
		for won in range(1, 13):
			profile.campagna.vinte[Campaign.EXPERT][won] = false
		store.save_profile(profile)
		await _open()
		_main.controller.start(1, night)
		_main.controller.state.phase = &"won"
		_main._leave_night()
		await _settle()
		eq(_main.screen.night, night)
		await _close()


func test_after_the_end() -> void:
	for case: Array in [[&"won", 209, true], [&"won", 230, false], [&"lost", 209, false]]:
		var result: ResultScreen = load("res://ui/result.tscn").instantiate()
		result.state = RunState.new_run(1, case[1])
		result.state.phase = case[0]
		result.state.char_order.assign(Nights.teams(case[1])[0])
		await _open_alone(result)
		eq(result.get_node("%Next").visible, case[2], str(case))
		eq(result.get_node("%Aid").visible, false)
		eq(Ending.kind_of(result.state), Ending.kind_of(_like(result.state)), "finisce come la notte vera")
		_viewport.free()


func _like(s: RunState) -> RunState:
	var other := RunState.new_run(1, Expert.base(s.night))
	other.phase = s.phase
	return other


func _page(won: int, expert: Array = [], run := {}, canvas := PHONE) -> void:
	_screen = load("res://ui/campaign.tscn").instantiate()
	_screen.profile = _progress(SaveStore.new(temp_dir()).profile(), won)
	for night: int in expert:
		_screen.profile.campagna.vinte[Campaign.EXPERT][night] = false
	_screen.run = run
	_sent = []
	_screen.night_requested.connect(func(night: int, aid: bool) -> void: _sent.append([night, aid]))
	await _open_alone(_screen, canvas)


func _node(path: String) -> Node:
	return _screen.get_node(path)


func _moon(night: int) -> bool:
	return _node("%Stair").steps[night]._has_moon


func _press(path: String) -> void:
	var button: Button = _node(path)
	ok(button.is_visible_in_tree(), "%s si vede" % path)
	_tap(button.get_global_rect().get_center())
	await _settle()


func _choose(night: int) -> void:
	var step: Control = _node("%Stair").steps[night]
	_node("%Scroll").ensure_control_visible(step)
	await _settle()
	_tap(step.get_global_rect().get_center())
	await _settle()
