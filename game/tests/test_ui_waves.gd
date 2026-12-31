extends FlowCase
## Su una mappa: la scelta tra due ondate, la pausa con le sfide, la barra in alto e il resoconto.

const NIGHT := 101
const TEAM: Array[StringName] = [&"becchino", &"guardiano"]
## Le creature con i nomi e gli occhi più larghi.
const WIDEST: Array[StringName] = [&"grappolo", &"naufrago", &"granchio"]

var _play: Play


func test_choosing_a_wave() -> void:
	await _open_play(1)
	var s := _play.controller.state
	var row := _row()
	eq([row.is_visible_in_tree(), row.get_node("%Light").button_pressed, row.get_node("%Heavy").button_pressed], [true, true, false])
	_check_shown(s)
	await _touch_wave("%Heavy")
	eq([s.map.heavy, row.get_node("%Heavy").button_pressed, row.get_node("%Heavy/Mark/Fill").visible,
			row.get_node("%Light/Mark/Fill").visible], [true, true, true, false])
	eq(_previewed(), RoundGen.preview(s).kinds, "gli occhi sul campo sono quelli dell'ondata scelta")
	await _touch_wave("%Heavy")
	eq([s.map.heavy, row.get_node("%Heavy").button_pressed], [true, true], "toccarla ancora non la toglie")
	await _touch_wave("%Light")
	eq(s.map.heavy, false)
	eq(_previewed(), RoundGen.preview(s).kinds)
	_free()


## Si vede con ogni pagina aperta, e il faro non si sposta passando dall'una all'altra.
func test_visible_on_every_page() -> void:
	for canvas in CANVASES:
		await _open_play(1, canvas)
		var at := _play.arena.global_position
		for tab: String in ["%TowerTab", "%HeroTab"]:
			_play.get_node("%Panel").get_node(tab).button_pressed = true
			await _settle()
			eq([_row().is_visible_in_tree(), _play.arena.global_position], [true, at], "%s %s" % [canvas, tab])
		_free()


## In combattimento non c'è, e nemmeno mentre si sceglie un artefatto. Il faro scivola al suo posto a quadretti interi.
func test_hidden_when_there_is_nothing_to_choose() -> void:
	await _open_play(3)
	var s := _play.controller.state
	var high := _play.arena.global_position
	_play.get_node("%Panel").get_node("%Ignite").pressed.emit()
	await _settle()
	eq(_row().is_visible_in_tree(), false)
	eq(_play.arena.global_position, high, "parte da dov'era")
	var last := high.y
	for i in ceili(Play.SLIDE_S / FRAME_S) + 1:
		_play.advance(FRAME_S)
		ok(_play.arena.global_position.y >= last, "scende e basta")
		last = _play.arena.global_position.y
	eq(_play.arena.global_position, _center(), "al suo posto")
	_free()
	var controller := _controller(3)
	controller.state.offered_artifacts.assign(Db.ids(&"artefatti").slice(0, 2))
	await _open_with(controller)
	eq([_row().is_visible_in_tree(), _play.get_node("%Offer").visible], [false, true])
	_play.get_node("%Offer").chosen.emit(&"")
	await _settle()
	eq(_row().is_visible_in_tree(), true)
	_play.advance(Play.SLIDE_S)
	eq(_play.arena.global_position, _center())
	_free()
	eq(s.map.heavy, false)


## Un secondo dito ancora sul pulsante a combattimento cominciato non cambia niente.
func test_too_late() -> void:
	await _open_play(1)
	_play.get_node("%Panel").get_node("%Ignite").pressed.emit()
	_row().chosen.emit(true)
	eq(_play.controller.state.map.heavy, false)
	_free()


func test_only_where_there_are_two_waves() -> void:
	for night: int in [0, 6]:
		await _open_with(_night_controller(night, 1))
		eq([_row().visible, _play.get_node("%Bottom").custom_minimum_size.y], [false, 346.0])
		_play.pause()
		eq(_play.get_node("%PauseChallenges").visible, false)
		_free()


func test_names_only_who_is_known() -> void:
	await _open_play(4)
	var s := _play.controller.state
	for known: Array[StringName] in [[] as Array[StringName], [&"granchio"] as Array[StringName], FalseEyes.kinds()]:
		s.map.known = known
		_row().show_state(s)
		_check_shown(s)
	eq(WaveRow.short_name(&"granchio"), "Granchio")
	eq(WaveRow.short_name(&""), "?")
	_free()


## Tutto dentro e niente di sovrapposto, con i nomi più larghi in tutti e due i pulsanti.
func test_fits() -> void:
	for canvas in CANVASES:
		for round_number: int in [1, 5, 10]:
			var controller := _controller(round_number)
			controller.state.map.known = FalseEyes.kinds()
			await _open_with(controller, canvas)
			_play.apply_safe_margins(PHONE_MARGINS)
			for button: Button in [_row().get_node("%Light"), _row().get_node("%Heavy")]:
				_row()._show_wave(button, WIDEST.map(func(kind: StringName) -> Dictionary: return {eyes = kind, kind = kind, count = 18}))
			await _settle()
			var whole := Rect2(Vector2.ZERO, canvas)
			var label := "%s round %d" % [canvas, round_number]
			_check_controls(_play.get_node("%Safe"), whole, label)
			_check_width(_play, label)
			for button: Button in [_row().get_node("%Light"), _row().get_node("%Heavy")]:
				for item: Control in button.find_children("*", "Control", true, false):
					ok(button.get_global_rect().encloses(item.get_global_rect()), "%s: %s esce" % [label, item.name])
			for tab: String in ["%TowerTab", "%HeroTab"]:
				_play.get_node("%Panel").get_node(tab).button_pressed = true
				await _settle()
				_check_controls(_play.get_node("%Safe"), whole, label + tab)
			_play.pause()
			await _settle()
			_check_controls(_play.get_node("%Pause"), whole, label + " pausa")
			_free()


## Al round dopo si ricomincia dalla leggera, con il pulsante giusto premuto.
func test_next_round_starts_light() -> void:
	await _open_play(1)
	_row().chosen.emit(true)
	_play.get_node("%Panel").get_node("%Ignite").pressed.emit()
	_play.controller.combat.finished = true
	_play.controller.combat.won = true
	for i in 60 * 6:
		_play.advance(FRAME_S)
	var s := _play.controller.state
	eq([s.round, s.phase, s.map.heavies], [2, &"prep", [1] as Array[int]])
	eq([_row().visible, _row().get_node("%Light").button_pressed], [true, true])
	_check_shown(s)
	_free()


# --- Pausa e barra in alto ---

func test_pause_tells_rules_and_challenges() -> void:
	await _open_play(5)
	var s := _play.controller.state
	s.map.heavies.assign([1, 2])
	_play.pause()
	eq(_play.get_node("%PauseNight").text, Db.text("mappe.luce_falsa.nome"))
	eq(_play.get_node("%PauseRules").text, "%s\n%s" % [Db.text("mappe.luce_falsa.regola.1"), Db.text("mappe.luce_falsa.regola.2")])
	var text: String = _play.get_node("%PauseChallenges").text
	eq(text.split("\n"), PackedStringArray(["Vinci", "Ondate pesanti: 2 di 6", "Ondate pesanti con il boss: 0 di 2"]))
	eq(_play.get_node("%Hud").get_node("%Round").text, "Round 5/10")
	_play.get_node("%Resume").pressed.emit()
	s.round = 8
	_play.pause()
	text = _play.get_node("%PauseChallenges").text
	eq(text.split("\n"), PackedStringArray(["Vinci", "Ondate pesanti: non più possibile", "Ondate pesanti con il boss: non più possibile"]),
			"si rilegge a ogni pausa")
	_free()


# --- Resoconto ---

func test_first_victory() -> void:
	var screen := _result(true, [1, 5, 10], [&"vinci"])
	await _open_alone(screen)
	eq(screen.get_node("%Round").text, Db.text("fine.vinta") % 10)
	eq([_line(screen, 0), _line(screen, 1), screen.get_node("%Challenges").get_child_count()],
			[Db.text("mappe.fine.nuova") % "Vinci", Db.text("mappe.sfida.boss_pesanti"), 2])
	eq(screen.get_node("%Prize").visible, true)
	eq(screen.get_node("%Prize").get_node("%Title").text, "Falò sugli scogli")
	ok(Db.text("mappe.fine.premio") % "Falò sugli scogli" in _texts(screen))
	_check_buttons(screen)
	_viewport.free()


func test_other_endings() -> void:
	for won: bool in [true, false]:
		var screen := _result(won, [1], [])
		await _open_alone(screen)
		eq(screen.get_node("%Prize").visible, false)
		eq([screen.get_node("%ChallengesTitle").visible, screen.get_node("%Challenges").get_child_count()], [won, int(won)])
		_check_buttons(screen)
		_viewport.free()


func test_other_modes_keep_their_buttons() -> void:
	for night: int in [0, 6]:
		var screen := _result(true, [], [])
		screen.state = _night_controller(night, Nights.rounds(night)).state
		screen.state.phase = &"won"
		await _open_alone(screen)
		for part: String in ["%Maps", "%Prize", "%Challenges", "%ChallengesTitle"]:
			eq(screen.get_node(part).visible, false, part)
		eq(screen.get_node("%Retry").text, Db.text("fine.nuova" if night == 0 else "fine.riprova"))
		_viewport.free()


func test_result_fits() -> void:
	for canvas in CANVASES:
		for won: bool in [true, false]:
			var screen := _result(won, [1, 2, 3, 4, 5, 10], [&"vinci", &"pesanti", &"boss_pesanti"] if won else [])
			screen.state.stats.cards_taken.assign([&"falo", &"cristallo"])
			screen.discoveries = Bestiary.ids()
			_open_viewport(canvas)
			var box := MarginContainer.new()
			box.size = canvas
			Play.set_margins(box, PHONE_MARGINS)
			_viewport.add_child(box)
			box.add_child(screen)
			await _settle()
			_reveal(screen)
			_check_controls(screen, Rect2(Vector2.ZERO, canvas), "%s %s" % [canvas, won])
			_viewport.free()


# --- Attrezzi ---

func _controller(round_number: int) -> RunController:
	return Play.debug_controller(round_number, TEAM, NIGHT)


func _open_play(round_number: int, canvas := PHONE) -> void:
	await _open_with(_controller(round_number), canvas)


func _open_with(controller: RunController, canvas := PHONE) -> void:
	_play = load("res://ui/play.tscn").instantiate()
	_play.controller = controller
	await _open_alone(_play, canvas)
	_play.set_process(false)
	_play.advance(Play.GUARD_S)


func _free() -> void:
	_viewport.free()


func _row() -> WaveRow:
	return _play.get_node("%Waves")


func _center() -> Vector2:
	return _play.get_node("%Space").get_global_rect().get_center().floor()


func _touch_wave(path: String) -> void:
	_tap(_row().get_node(path).get_global_rect().get_center())
	await _settle()


## Le creature in anteprima, una volta sola e nell'ordine in cui stanno.
func _previewed() -> Array[StringName]:
	var kinds: Array[StringName] = []
	for view in _play.arena.preview_views:
		if view.kind not in kinds and view.kind in FalseEyes.kinds():
			kinds.append(view.kind)
	return kinds


## Ciò che si legge nella riga è ciò che dicono le regole.
func _check_shown(s: RunState) -> void:
	var waves := RoundGen.waves(s)
	for i in 2:
		var cells := _shown_children(_row().get_node(["%Light", "%Heavy"][i]).get_node("Creatures"))
		eq(cells.size(), waves[i].size())
		for j in cells.size():
			var entry: Dictionary = waves[i][j]
			eq([cells[j].get_node("Top/Count").text, cells[j].get_node("Name").text], ["×%d" % entry.count, WaveRow.short_name(entry.kind)])
			eq(cells[j].get_node("Top/Eyes").texture.region, EnemyView.eyes_texture(entry.eyes).region)
			eq(cells[j].get_node("Top/Eyes").texture.atlas, EnemyView.eyes_texture(entry.eyes).atlas)


func _result(won: bool, heavies: Array, fresh: Array) -> ResultScreen:
	var screen := _result_screen({&"levriero": 100.0})
	screen.state = _controller(10).state
	screen.state.phase = &"won" if won else &"lost"
	screen.state.map.heavies.assign(heavies)
	screen.fresh_challenges.assign(fresh)
	return screen


func _line(screen: ResultScreen, i: int) -> String:
	return screen.get_node("%Challenges").get_child(i).text


## Riprova e Mappe, e nient'altro.
func _check_buttons(screen: ResultScreen) -> void:
	var said: Array[String] = []
	screen.retry_requested.connect(said.append.bind("riprova"))
	screen.maps_requested.connect(said.append.bind("mappe"))
	for name: String in ["%Menu", "%Campaign", "%Next"]:
		eq(screen.get_node(name).visible, false, name)
	eq([screen.get_node("%Retry").text, screen.get_node("%Maps").text], ["Riprova", "Mappe"])
	for name: String in ["%Retry", "%Maps"]:
		_tap(screen.get_node(name).get_global_rect().get_center())
	eq(said, ["riprova", "mappe"])
