extends CampaignCase
## Le schermate con le regole delle notti dalla 7 in poi, lette da dati/notti_intere.json: quelle che nel gioco non ci
## sono ancora si provano già. La storia può mancare: qui non la si legge.

## Notte → le righe delle sue regole. Le notti che mancano non ne hanno.
const RULES := {
	5: ["Branco: oltre ai boss e a chi portano con sé, arrivano solo naufraghi e levrieri di sale."],
	6: ["Nebbia fitta: in preparazione non vedi gli occhi."],
	9: ["Un solo lato: in ogni round arrivano tutti dallo stesso lato, ogni volta diverso."],
	11: ["Dispensa: cominci con 100 di olio in più, ma a fine round non ne arriva."],
	12: ["Luce fissa: si può accendere solo la luce Media."],
	13: ["Nebbia fitta: in preparazione non vedi gli occhi."],
	14: ["Due boss insieme: all'ultimo round, con meno salute. Olio e Occhi li dà l'ultimo che cade."],
	16: ["Faro ferito: il faro comincia con il 50% della salute."],
	17: ["Niente Mura: le Mura non si comprano, ma il faro ha 80 di salute in più."],
	18: ["Faro ferito: il faro comincia con il 50% della salute."],
	19: ["Tutti insieme: i gruppi arrivano più ravvicinati."],
	20: ["Luce fissa: si può accendere solo la luce Stretta."],
	21: ["Senza patti: tra le carte non ci sono patti."],
	22: ["Due boss insieme: all'ultimo round, con meno salute. Olio e Occhi li dà l'ultimo che cade."],
	23: ["Branco: oltre ai boss e a chi portano con sé, arrivano solo polene, granchi campanari e naufraghi."],
	24: ["Dispensa: cominci con 100 di olio in più, ma a fine round non ne arriva.",
			"Nebbia fitta: in preparazione non vedi gli occhi."],
	25: ["Un solo lato: in ogni round arrivano tutti dallo stesso lato, ogni volta diverso.",
			"Tutti insieme: i gruppi arrivano più ravvicinati."],
	26: ["Turni decisi: combattono Veggente, Guardiano e Cerusico, in quest'ordine."],
	27: ["Luce fissa: si può accendere solo la luce Stretta o Media."],
	29: ["Faro ferito: il faro comincia con il 50% della salute.", "Nebbia fitta: in preparazione non vedi gli occhi."],
	30: ["Tre boss insieme: all'ultimo round, con meno salute. Olio e Occhi li dà l'ultimo che cade."],
}
## Notte → chi combatte, nella pagina della campagna. Le altre dicono "Chi combatte".
const TEAMS := {
	7: "Il Guardiano, e uno a scelta", 9: "Chi combatte: due a scelta", 12: "Chi combatte: due a scelta",
	15: "Il Cerusico, e uno a scelta", 16: "Chi combatte: tre a scelta", 17: "Chi combatte: tre a scelta",
	19: "Chi combatte: tre a scelta", 21: "Chi combatte: tre a scelta", 22: "Chi combatte: tre a scelta",
	23: "Chi combatte: tre a scelta", 24: "Chi combatte: tre a scelta", 25: "Chi combatte: tre a scelta",
	27: "Chi combatte: tre a scelta",
}

## La cornice di una casella, con un po' d'aria: il bordo è di 2.
const FRAME_PX := 4.0
## Di quanto gli occhi in anteprima possono finire sotto un comando: a certi angoli succede, ma si vedono lo stesso.
const COVERED_PX := 8.0


func test_every_rule_has_its_line() -> void:
	_all_nights()
	for night in range(1, Nights.count() + 1):
		eq(Array(Play.rule_lines(night)), RULES.get(night, []), "notte %d" % night)
	Db.override("notti.11.regole.dispensa", 70)
	Db.override("notti.16.regole.faro_ferito", 0.35)
	ok("70 di olio" in Play.rule_lines(11)[0] and "35%" in Play.rule_lines(16)[0], "le quantità vengono dai dati")
	Db.reset()


## Chi non può mancare sta per primo, e si legge quanti altri se ne scelgono. Con l'ordine già deciso si vede quello.
func test_campaign_tells_who_fights() -> void:
	_all_nights()
	for night in range(1, Nights.count() + 1):
		var page := await _campaign_page(night)
		eq(page.get_node("%HeroesTitle").text, TEAMS.get(night, "Chi combatte"), "notte %d" % night)
		var shown := _portraits(page)
		eq(shown.size(), Nights.heroes(night).size())
		var first := Nights.required(night) if Nights.teams(night).size() > 1 else Nights.teams(night)[0]
		if night > 6:
			eq(shown.slice(0, first.size()), first.map(func(id: StringName) -> String: return String(id)), "notte %d" % night)
		_viewport.free()
	# Nella notte 26 l'ordine deciso è anche quello dei dati: con un altro si vede quale dei due segue la pagina.
	Db.override("notti.26.regole.turni_decisi", ["cerusico", "veggente", "guardiano"])
	eq(_portraits(await _campaign_page(26)), ["cerusico", "veggente", "guardiano"])
	_viewport.free()
	Db.reset()


## Dove eroi e boss stanno affiancati, gli occhi sono all'altezza del centro dei ritratti.
func test_boss_eyes_are_level_with_the_portraits() -> void:
	_all_nights()
	var side_by_side := 0
	for canvas: Vector2i in [PHONE, CANVASES[-1]]:
		for night: int in [1, 2, 3, 4, 5, 6, 14, 20]:
			var page := await _campaign_page(night, false, canvas)
			var portraits: Control = page.get_node("%Heroes")
			var bosses: Control = page.get_node("%Bosses")
			if bosses.global_position.y < portraits.get_global_rect().end.y:
				side_by_side += 1
				# Con i boss insieme c'è anche la linea, sotto gli occhi.
				var line := BossRow.LINE_PX / 2.0 if not Nights.together(night).is_empty() else 0.0
				for group in bosses.get_children():
					near(group.get_node("Eyes").get_global_rect().get_center().y + line,
							portraits.get_global_rect().get_center().y, 1.0, "%s notte %d" % [canvas, night])
			_viewport.free()
	ok(side_by_side > 0, "in qualche notte stanno affiancati")
	Db.reset()


## La linea tra chi arriva insieme prende posto solo nelle notti in cui serve: le altre schermate restano com'erano.
func test_line_takes_room_only_when_needed() -> void:
	_all_nights()
	for night: int in [0, 1, 6, 8, 14, 30]:
		var screen := _order_screen(night)
		await _open_alone(screen)
		var expected := 0.0 if Nights.together(night).is_empty() else BossRow.LINE_PX
		for group in screen.get_node("%Bosses").get_children():
			near(group.get_node("Round").global_position.y - group.get_node("Eyes").get_global_rect().end.y, expected, 0.01,
					"notte %d" % night)
		_viewport.free()
	Db.reset()


## I round scritti sui posti stanno dentro la cornice, anche in quattro.
func test_rounds_stay_inside_the_frame() -> void:
	_all_nights()
	for canvas in CANVASES:
		for night: int in [0, 7, 16, 28, 29, 30]:
			var screen := _order_screen(night)
			await _open_inside(screen, canvas)
			for id: StringName in screen.tiles:
				if &"" in screen.places:
					_tap_control(screen.tiles[id])
			await _settle()
			ok(&"" not in screen.places)
			for slot in screen.slots:
				var caption: Label = slot.get_node("%Caption")
				var width := caption.get_theme_font("font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
						caption.get_theme_font_size("font_size")).x
				ok(width <= slot.size.x - 2.0 * FRAME_PX, "%s notte %d: '%s' è largo %.0f su %.0f" % [
						canvas, night, caption.text, width, slot.size.x])
			_viewport.free()
	Db.reset()


## Un gruppo di occhi per blocco di round. Chi arriva insieme sta nello stesso gruppo, e ognuno si vede intero.
func test_bosses_together_are_close() -> void:
	_all_nights()
	for night: int in [8, 14, 22, 28, 30]:
		var expected := Nights.bosses(night).map(func(kind: StringName) -> Array: return [kind])
		expected[-1].append_array(Nights.together(night))
		var page := await _campaign_page(night)
		_check_bosses(page.get_node("%Bosses"), expected, "campagna, notte %d" % night)
		eq(page.get_node("%BossesTitle").text, _bosses_title(night))
		_viewport.free()
		var order := _order_screen(night)
		await _open_alone(order)
		_check_bosses(order.get_node("%Bosses"), expected, "squadra, notte %d" % night)
		eq(order.get_node("%BossTitle").text, _bosses_title(night))
		_viewport.free()
	Db.reset()


## Senza chi non può mancare non si comincia, e si legge perché; toccando chi è di troppo si rimedia.
func test_team_needs_the_required_hero() -> void:
	_all_nights()
	for case: Array in [[7, &"guardiano", "il Guardiano", [&"becchino", &"veggente"]],
			[15, &"cerusico", "il Cerusico", [&"veggente", &"guardiano"]]]:
		var screen := _order_screen(case[0])
		var sent: Array = []
		screen.chosen.connect(func(ids: Array[StringName]) -> void: sent.append(ids.duplicate()))
		await _open_alone(screen)
		var guide: Label = screen.get_node("%Guide")
		var usual := "Scegline 2 su %d, nell'ordine in cui combatteranno. Senza %s non si comincia." % [
				Nights.heroes(case[0]).size(), case[2]]
		eq(guide.text, usual)
		for id in screen.tiles:
			var label: Label = screen.tiles[id].get_node("%Name")
			eq("ci vuole" in label.text, id == case[1], id)
			ok(screen.tiles[id].get_global_rect().encloses(label.get_global_rect()), "%s: il nome esce dalla casella" % id)
		for id: StringName in case[3]:
			_tap_control(screen.tiles[id])
		await _settle()
		const MISSING := "Senza %s stanotte non si comincia: tocca chi vuoi togliere."
		eq([screen.get_node("%Confirm").disabled, guide.text, guide.theme_type_variation], [true, MISSING % case[2], &"Warm"])
		_tap_control(screen.get_node("%Confirm"))
		# Chi manca non entra da solo al posto di un altro: decide chi gioca.
		_tap_control(screen.tiles[case[1]])
		await _settle()
		eq([screen.get_node("%Confirm").disabled, guide.text, sent], [true, MISSING % case[2], []])
		_tap_control(screen.tiles[case[3][0]])
		_tap_control(screen.tiles[case[1]])
		await _settle()
		eq([screen.get_node("%Confirm").disabled, guide.text], [false, usual])
		_tap_control(screen.get_node("%Confirm"))
		eq(sent, [[case[1], case[3][1]]])
		_viewport.free()
	Db.reset()


## Una luce vietata resta al suo posto, spenta, e dice perché. Non la sceglie niente: né il dito, né la tastiera.
func test_forbidden_light_does_not_answer() -> void:
	_all_nights()
	for night: int in [12, 20, 27, 8]:
		var play := await _play(night, 1)
		var panel: ControlPanel = play.get_node("%Panel")
		var allowed := Nights.light_modes(night)
		var asked: Array = []
		panel.light_chosen.connect(func(mode: StringName) -> void: asked.append(mode))
		ok(play.controller.state.light_mode in allowed)
		eq(panel.light_mode(), play.controller.state.light_mode)
		for mode in panel.light_buttons:
			var button := panel.light_buttons[mode]
			var where := "notte %d, %s" % [night, mode]
			var before := play.controller.state.light_mode
			eq([button.is_visible_in_tree(), button.disabled], [true, mode not in allowed], where)
			eq("\nnon stanotte" in button.text, mode not in allowed, where)
			ok(button.text.begins_with(Db.text("luce." + mode)), where)
			asked.clear()
			_tap_control(button)
			_tap_control(button)
			_press_key_on(button)
			if mode in allowed:
				ok(not asked.is_empty() and play.controller.state.light_mode == mode, where)
			else:
				eq([asked, play.controller.state.light_mode, panel.light_mode()], [[], before, before], where)
		_viewport.free()
	Db.reset()


## Con una luce sola non c'è niente da scegliere: si accende subito.
func test_ignite_at_once_with_a_fixed_light() -> void:
	_all_nights()
	for night: int in [12, 20, 27]:
		var controller := RunController.new()
		controller.start(3, night)
		if controller.state.phase == &"order":
			controller.choose_order(Nights.teams(night)[0])
		controller.choose_card(controller.state.offered[0])
		var play := await _open_play(controller)
		play.set_process(false)
		_wait(play)
		_tap_control(play.get_node("%Panel").get_node("%Ignite"))
		eq(controller.state.phase, &"combat", "notte %d" % night)
		ok(controller.state.light_mode in Nights.light_modes(night))
		_viewport.free()
	Db.reset()


## Ciò che la notte non vende resta al suo posto, spento, con scritto che non è serata. Gli altri si comprano.
func test_upgrades_not_for_sale() -> void:
	_all_nights()
	for case: Array in [[11, [&"riserva"]], [12, [&"lente"]], [17, [&"mura"]], [20, [&"lente"]], [24, [&"riserva"]], [8, []]]:
		var play := await _play(case[0], 1)
		var s := play.controller.state
		s.oil = 999
		var panel: ControlPanel = play.get_node("%Panel")
		panel.get_node("%TowerTab").button_pressed = true
		panel.show_state(s)
		await _settle()
		for id in panel.buttons:
			var button := panel.buttons[id]
			var where := "notte %d, %s" % [case[0], id]
			var is_banned: bool = id in case[1]
			var level := s.upgrade_level(id)
			eq([button.is_visible_in_tree(), button.disabled], [true, is_banned], where)
			eq("Non stanotte" in _texts(button), is_banned, where)
			for label: String in ["%Effect", "%Cost"]:
				eq(button.get_node(label).text.is_empty(), is_banned, where + label)
			_tap_control(button)
			_tap_control(button)
			_press_key_on(button)
			eq(s.upgrade_level(id) > level, not is_banned, where)
		_viewport.free()
	Db.reset()


## Quanta salute dà la scorta lo si legge com'è davvero, anche se il faro comincia ferito.
func test_aid_note_tells_the_real_health() -> void:
	_all_nights()
	for night: int in [8, 16, 18, 29]:
		var page := await _campaign_page(night, true)
		var extra := RunState.new_run(1, night, true).hp - RunState.new_run(1, night).hp
		ok("con %d di salute" % roundi(extra) in page.get_node("%AidNote").text, "notte %d: %s" % [night, page.get_node("%AidNote").text])
		_viewport.free()
	Db.reset()


## Con le Mura vietate, anche se è l'unica cosa che ci si potrebbe permettere, nessun segno invita a comprarle.
func test_nothing_invites_to_buy_what_is_not_sold() -> void:
	_all_nights()
	var play := await _play(17, 1)
	var s := play.controller.state
	s.oil = 999
	for id: StringName in s.upgrades:
		if id != &"mura":
			s.upgrades[id] = Db.COST_COUNT
	play.get_node("%Panel").show_state(s)
	eq(play.get_node("%Panel").get_node("%TowerMark").visible, false)
	_viewport.free()
	Db.reset()


## Gli occhi in preparazione stanno dove poi arrivano davvero i boss.
func test_preview_shows_every_boss_on_its_side() -> void:
	_all_nights()
	for night: int in [8, 14, 22, 30]:
		var play := await _play(night, Nights.rounds(night))
		var shown := play.arena.preview_views.filter(func(view: EnemyView) -> bool: return view.kind in Db.ids(&"boss"))
		eq(shown.map(func(view: EnemyView) -> StringName: return view.kind),
				[Nights.bosses(night)[-1]] + Nights.together(night), "notte %d" % night)
		var space: Rect2 = play.get_node("%Space").get_global_rect().grow(COVERED_PX)
		for view: EnemyView in shown:
			var eyes := view.eyes.get_global_transform() * view.eyes.get_rect()
			ok(space.encloses(eyes), "notte %d, %s: occhi in %s, fuori da %s" % [night, view.kind, eyes, space])
		var angles := shown.map(func(view: EnemyView) -> float: return view.position.angle())
		play.controller.ignite()
		var c := play.controller.combat
		c.step()
		var arrived := c.enemies.filter(func(e: Enemy) -> bool: return e.is_boss)
		eq(arrived.size(), angles.size(), "notte %d" % night)
		for i in mini(arrived.size(), angles.size()):
			near(angle_difference(arrived[i].angle, angles[i]), 0.0, 0.01, "notte %d, boss %d" % [night, i])
		_viewport.free()
	Db.reset()


## Con Turni decisi, o con un eroe solo, dopo la storia si va dritti alla carta.
func test_decided_turns_skip_the_team() -> void:
	_all_nights()
	await _open_with(25)
	_main._start(26, false)
	await _ready_to_tap()
	ok(_main.screen is CardsScreen)
	eq(_main.controller.state.char_order, [&"veggente", &"guardiano", &"cerusico"] as Array[StringName])
	await _close()


## Ogni notte entra in pagina Campagna, anche nel caso più alto: con la scorta e in corso.
func test_campaign_page_fits() -> void:
	_all_nights()
	for canvas in CANVASES:
		for night in range(7, Nights.count() + 1):
			for running: bool in [false, true]:
				var page := await _campaign_page(night, running, canvas)
				var label := "%s notte %d%s" % [canvas, night, " in corso" if running else ""]
				_check_controls(page, page.get_global_rect(), label)
				ok(page.get_node("%Scroll").size.y >= 3.0 * Stair.FLOOR_PX, "%s: della scala si vede %.0f" % [
						label, page.get_node("%Scroll").size.y])
				_viewport.free()
	Db.reset()


## Ogni notte entra nelle altre schermate: squadra, carte, preparazione, pausa e fine.
func test_other_screens_fit() -> void:
	_all_nights()
	for canvas in CANVASES:
		var whole := Rect2(Vector2.ZERO, canvas)
		for night in range(7, Nights.count() + 1):
			var label := "%s notte %d" % [canvas, night]
			if Nights.teams(night).size() > 1:
				var order := _order_screen(night)
				await _open_inside(order, canvas)
				_check_controls(order, _safe_area(canvas), label + " squadra")
				# Il caso con il testo più lungo: posti pieni, e forse manca chi ci vuole.
				for id: StringName in order.tiles:
					if id not in Nights.required(night) and &"" in order.places:
						_tap_control(order.tiles[id])
				await _settle()
				_check_controls(order, _safe_area(canvas), label + " squadra piena")
				_viewport.free()
			var play := await _play(night, Nights.rounds(night), canvas)
			play.controller.state.artifact = &"campana"
			play.controller.changed.emit()
			play.apply_safe_margins(PHONE_MARGINS)
			await _settle()
			_check_controls(play.get_node("%Safe"), whole, label + " preparazione")
			_check_width(play, label)
			play.get_node("%Panel").get_node("%TowerTab").button_pressed = true
			await _settle()
			_check_controls(play.get_node("%Safe"), whole, label + " Faro")
			play.pause()
			await _settle()
			_check_controls(play.get_node("%Pause"), whole, label + " pausa")
			_viewport.free()
	Db.reset()


## Alla fine della notte più lunga le carte sono quattro, più l'artefatto. Senza patti chi entra ne ha due sue.
func test_cards_and_result_fit() -> void:
	_all_nights()
	var by_length := Db.ids(&"carte").duplicate()
	by_length.sort_custom(func(a: StringName, b: StringName) -> bool: return Db.card_effect(a).length() > Db.card_effect(b).length())
	for canvas in CANVASES:
		var result: ResultScreen = load("res://ui/result.tscn").instantiate()
		result.state = _night_controller(30, 20).state
		result.state.phase = &"lost"
		result.state.artifact = &"campana"
		result.state.stats.cards_taken = by_length.slice(0, 4)
		result.state.stats.damage_to_tower_by_enemy = {&"levriero": 100.0}
		result.discoveries = Bestiary.ids()
		result.aid_available = true
		await _open_inside(result, canvas)
		_check_controls(result, _safe_area(canvas), "%s fine" % canvas)
		_viewport.free()
		for team: Array in Nights.teams(21):
			var own := by_length.filter(func(id: StringName) -> bool:
				return Db.card(id).tipo == &"personaggio" and team[0] in Db.card(id).di)
			var pairs := by_length.filter(func(id: StringName) -> bool:
				return Db.card(id).tipo == &"sincronia" and team[0] in Db.card(id).di \
						and Db.card(id).di.all(func(hero: StringName) -> bool: return hero in team))
			var cards: CardsScreen = load("res://ui/cards.tscn").instantiate()
			cards.state = RunState.new_run(1, 21)
			cards.state.char_order.assign(team)
			cards.state.offered.assign([own[0], pairs[0], own[1]])
			await _open_inside(cards, canvas)
			_check_controls(cards, _safe_area(canvas), "%s carte di %s" % [canvas, team])
			for scroll: ScrollContainer in cards.find_children("*", "ScrollContainer", true, false):
				ok(scroll.get_child(0).size.y <= scroll.size.y + 0.5, "%s carte di %s: troppo alte" % [canvas, team])
			_viewport.free()
	Db.reset()


func _campaign_page(night: int, running := false, canvas := PHONE) -> CampaignScreen:
	var page: CampaignScreen = load("res://ui/campaign.tscn").instantiate()
	page.profile = _progress(SaveStore.new(temp_dir()).profile(), night - 1)
	page.first_night = night
	if running:
		_lose(page.profile, night, _aid_after())
		page.run = {night = night, round = Nights.rounds(night), aid = false}
	await _open_inside(page, canvas)
	eq(page.night, night)
	return page


## Gli id dei ritratti nella pagina Campagna, da sinistra.
func _portraits(page: CampaignScreen) -> Array:
	return page.get_node("%Heroes").get_children().filter(func(cell: Control) -> bool: return cell is TextureRect) \
			.map(func(cell: TextureRect) -> String: return cell.texture.resource_path.get_file().get_basename())


func _order_screen(night: int) -> OrderScreen:
	var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
	screen.state = RunState.new_run(1, night)
	return screen


func _play(night: int, round_number: int, canvas := PHONE) -> Play:
	return await _open_play(_night_controller(night, round_number), canvas)


func _open_play(controller: RunController, canvas := PHONE) -> Play:
	var play: Play = load("res://ui/play.tscn").instantiate()
	play.controller = controller
	await _open_alone(play, canvas)
	play.set_process(false)
	_wait(play)
	return play


## Passa il momento in cui, cambiato pannello, non si tocca niente.
func _wait(play: Play) -> void:
	for i in ceili(2.0 * Play.GUARD_S / FRAME_S):
		play.advance(FRAME_S)


## Tra la fotocamera e la barra, come sul telefono.
func _open_inside(screen: Control, canvas: Vector2i) -> void:
	_open_viewport(canvas)
	var box := MarginContainer.new()
	box.size = canvas
	Play.set_margins(box, PHONE_MARGINS)
	_viewport.add_child(box)
	box.add_child(screen)
	await _settle()


func _safe_area(canvas: Vector2i) -> Rect2:
	return Rect2(Vector2.ZERO, canvas).grow_individual(
			-PHONE_MARGINS.x, -PHONE_MARGINS.y, -PHONE_MARGINS.z, -PHONE_MARGINS.w)


func _tap_control(control: Control) -> void:
	_tap(control.get_global_rect().get_center())


## Invio e spazio su un pulsante che ha il fuoco, se può averlo.
func _press_key_on(button: Button) -> void:
	if button.focus_mode != Control.FOCUS_NONE:
		button.grab_focus()
	for key: Key in [KEY_ENTER, KEY_SPACE]:
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.pressed = pressed
			_viewport.push_input(event)


## `expected`: per ogni blocco di round chi arriva, nell'ordine.
func _check_bosses(row: Control, expected: Array, label: String) -> void:
	var blocks := row.get_children()
	eq(blocks.size(), expected.size(), label)
	var places: Array[Array] = []
	for block in blocks:
		var eyes := block.find_children("*", "TextureRect", true, false)
		eq(eyes.map(func(eye: TextureRect) -> String: return eye.texture.atlas.resource_path.get_file()),
				expected[places.size()].map(func(kind: StringName) -> String: return "%s_occhi.png" % kind), label)
		for eye: TextureRect in eyes:
			ok(eye.is_visible_in_tree() and eye.size.x >= eye.texture.get_size().x and eye.size.y >= eye.texture.get_size().y,
					label + ": occhi interi")
		places.append(eyes.map(func(eye: TextureRect) -> float: return eye.get_global_rect().get_center().x))
	if places[-1].size() > 1:
		var between: float = places[-1][0] - places[-2][-1]
		for i in range(1, places[-1].size()):
			ok(places[-1][i] - places[-1][i - 1] < between, label + ": chi arriva insieme è più vicino degli altri")


func _bosses_title(night: int) -> String:
	return {0: "I boss, nell'ordine in cui arriveranno", 1: "I boss in ordine, gli ultimi due insieme",
			2: "I boss in ordine, gli ultimi tre insieme"}[Nights.together(night).size()]
