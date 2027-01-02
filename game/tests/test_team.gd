extends TestCase
## La squadra: tre eroi su cinque. Le partite cominciate quando erano solo tre vanno avanti con i loro.

const OLD: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const LATER_UPGRADES: Array[StringName] = [&"bisturi_affilato", &"filo_doppio", &"sangue_freddo"]
const LAST_UPGRADES: Array[StringName] = [&"punta_dentata", &"lenza_corta", &"mani_callose"]


func test_any_three_in_any_order() -> void:
	eq(Nights.places(0), 3)
	var teams := {}
	for first in Db.ids(&"personaggi"):
		for second in Db.ids(&"personaggi"):
			for third in Db.ids(&"personaggi"):
				var ids: Array[StringName] = [first, second, third]
				var c := RunController.new()
				c.start(4)
				var allowed := first != second and second != third and first != third
				eq(c.choose_order(ids), allowed, str(ids))
				if allowed:
					teams[ids] = true
					eq(c.state.char_order, ids)
	eq(teams.size(), 120)
	for wrong: Array in [[], [&"cerusico"], [&"cerusico", &"becchino"], Db.ids(&"personaggi"), [&"cerusico", &"becchino", &"mura"]]:
		var c := RunController.new()
		c.start(4)
		eq(c.choose_order(Array(wrong, TYPE_STRING_NAME, &"", null)), false, str(wrong))


## Le carte di un eroe rimasto a casa non si propongono; con i tre di prima le proposte non cambiano.
func test_only_cards_of_the_team() -> void:
	# Ricavate prima che ci fosse il Cerusico: seme → le proposte dei tre blocchi.
	for number in 60:
		var s := RunState.new_run(number)
		s.char_order = OLD
		var first := Deck.offer(s).duplicate()
		for id: StringName in first:
			ok(&"cerusico" not in Db.card(id).di, id)
	var seen := {}
	for number in 200:
		var s := RunState.new_run(number)
		s.char_order.assign([&"guardiano", &"cerusico", &"veggente"])
		for block in 3:
			s.round = 1 + 5 * block
			for id in Deck.offer(s):
				ok(&"becchino" not in Db.card(id).di, id)
				seen[id] = true
			Deck.take(s, s.offered[0])
	for id in Db.ids(&"carte"):
		# I premi delle mappe escono solo a chi li ha vinti.
		eq(id in seen, &"becchino" not in Db.card(id).di and &"pescatore" not in Db.card(id).di and &"cieco" not in Db.card(id).di and id not in Maps.prizes(), id)


## Tutte le partite salvate prima di lui: si caricano, tengono i loro tre e si finiscono.
func test_old_runs_keep_their_three() -> void:
	for name: String in ["2_carta", "2_combattimento", "2_0.4_preparazione", "2_0.4_combattimento", "2_combattimento_0_4"]:
		DirAccess.make_dir_recursive_absolute(temp_dir())
		FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE) \
				.store_buffer(FileAccess.get_file_as_bytes("res://tests/salvataggi/versione_%s.dat" % name))
		var store := SaveStore.new(temp_dir())
		var c := RunController.new(store)
		eq(c.resume(), true, name)
		var order := c.state.char_order.duplicate()
		eq(order.size(), 3, name)
		ok(&"cerusico" not in order and &"pescatore" not in order, name)
		for hero in RunState.LATER_HEROES:
			eq(c.state.growth[hero], 0.0, name)
		for id: StringName in LATER_UPGRADES + LAST_UPGRADES:
			eq(c.state.hero_upgrades[id], 0, name)
			eq(c.state.can_buy(id), false, "%s: di chi non c'è" % name)
		var steps := 0
		c.state.hp = 1.0 if c.combat == null else c.state.hp
		while c.state.phase not in [&"won", &"lost"] and steps < 100:
			steps += 1
			match c.state.phase:
				&"card":
					c.choose_card(c.state.offered[0])
				&"prep":
					if not c.state.offered_artifacts.is_empty():
						c.choose_artifact(&"")
					c.ignite()
				&"combat":
					while not c.combat.finished:
						c.combat.step()
					c.finish_combat()
			eq(c.state.char_order, order, name)
		ok(c.state.phase in [&"won", &"lost"], "%s: arriva in fondo" % name)


## Il file resta della versione 2, anche con lui, e si rilegge identico.
func test_runs_with_him_are_saved_the_same_way() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(4)
	c.choose_order([&"cerusico", &"guardiano", &"becchino"] as Array[StringName])
	c.choose_card(c.state.offered[0])
	c.state.eyes = 200
	for id in LATER_UPGRADES:
		eq(c.buy(id, 0), true, id)
	c.ignite()
	for i in 200:
		c.combat.step()
	c.save_fight()
	eq(FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.READ).get_var().version, 2)
	var again := RunController.new(SaveStore.new(temp_dir()))
	eq(again.resume(), true)
	eq(again.state.to_dict(), c.state.to_dict())


## Squadre e carte che nessuna partita può avere: il salvataggio si scarta.
func test_impossible_teams() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(4)
	c.choose_order([&"cerusico", &"guardiano", &"becchino"] as Array[StringName])
	var good := c.state.to_dict()
	var cases := [
		{&"char_order": [&"cerusico", &"guardiano"]}, {&"char_order": [&"cerusico", &"guardiano", &"guardiano"]},
		{&"char_order": Db.ids(&"personaggi").duplicate()}, {&"cards": [&"epitaffio"]}, {&"char_card": &"presagio"},
	]
	for case: Dictionary in cases:
		var data := good.duplicate(true)
		for key: StringName in case:
			data[key] = Array(case[key], TYPE_STRING_NAME, &"", null) if case[key] is Array else case[key]
		store.save_run(data)
		eq(SaveStore.new(temp_dir()).load_run(), {}, str(case))
	store.save_run(good)
	eq(SaveStore.new(temp_dir()).load_run(), good)


## Il Cieco vuole la campagna finita e tre mappe diverse vinte, quali lo sceglie chi gioca. Rivincere la stessa non conta,
## e non conta una mappa giocata senza vincerla.
func test_three_maps_of_your_choice() -> void:
	_add_fourth_map()
	var all := Maps.ids()
	eq(all.size() >= 4, true)
	var cases: Array[Array] = [[all.slice(0, 2), false], [all.slice(0, 3), true], [all.slice(1, 4), true], [[all[0], all[2], all[3]], true],
			[all, true], [[all[0], all[0], all[0]], false], [[], false]]
	for finished: bool in [false, true]:
		for case: Array in cases:
			var store := SaveStore.new(temp_dir())
			var profile := store.profile()
			# La cartella è la stessa per tutti i casi: si ricomincia da capo.
			profile.campagna.vinte[Campaign.NORMAL].clear()
			profile.mappe.done.clear()
			for night in range(1, Nights.total() + (1 if finished else 0)):
				profile.campagna.vinte[Campaign.NORMAL][night] = false
			for i in case[0].size():
				_win_map(profile, case[0][i], i)
			store.save_profile(profile)
			# Riletto dal disco: le mappe vinte prima che lui ci fosse contano lo stesso.
			var again := SaveStore.new(temp_dir())
			var here: bool = finished and case[1]
			eq(&"cieco" in Campaign.late_heroes(again.profile()), here, "%s %s" % [finished, case[0]])
			eq(&"cieco" in Campaign.waiting_heroes(again.profile()), finished and not case[1])
			eq(&"pescatore" in Campaign.late_heroes(again.profile()), finished, "a lui le mappe non servono")
			var c := RunController.new(again)
			c.start(4)
			eq(c.choose_order([&"cieco", &"guardiano", &"becchino"]), here)
	Db.reset()


func test_a_lost_map_does_not_count() -> void:
	var profile := SaveStore.new(temp_dir()).profile()
	var s := RunState.new_run(3, Maps.FIRST)
	s.phase = &"lost"
	Maps.record_end(profile, s)
	eq(Maps.won_count(profile), 0)


## Scelto lui, la partita si salva e si riprende come le altre, anche a lampada spenta.
func test_the_blind_man_is_saved() -> void:
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	for night in range(1, Nights.total() + 1):
		profile.campagna.vinte[Campaign.NORMAL][night] = false
	for i in 3:
		_win_map(profile, Maps.ids()[i], i)
	store.save_profile(profile)
	var c := RunController.new(store)
	c.start(4)
	eq(c.choose_order([&"cieco", &"guardiano", &"becchino"]), true)
	c.choose_card(c.state.offered[0])
	c.state.eyes = 200
	for id in Db.hero_upgrades_of(&"cieco"):
		eq(c.buy(id, 0), true, id)
	c.ignite()
	for i in 150:
		c.combat.step()
	eq(c.give_order({kind = &"spegni"}), true)
	for i in 20:
		c.combat.step()
	eq(c.combat.attacks.is_lamp_off(), true)
	c.save_fight()
	var again := RunController.new(SaveStore.new(temp_dir()))
	eq(again.resume(), true)
	eq(again.state.to_dict(), c.state.to_dict())
	eq(again.combat.attacks.is_lamp_off(), true)
	for night in range(1, Nights.count() + 1):
		eq(&"cieco" in Nights.heroes(night), false, "notte %d" % night)
	for id in Maps.ids():
		eq(&"cieco" in Nights.heroes(Maps.number(id)), false, id)


## Il Pescatore c'è solo a campagna finita, e solo nella partita libera. Scelto lui, la partita si salva come le altre.
func test_last_hero_waits_for_the_end() -> void:
	var team: Array[StringName] = [&"pescatore", &"guardiano", &"becchino"]
	for finished: bool in [false, true]:
		var store := SaveStore.new(temp_dir())
		var profile := store.profile()
		for night in range(1, Nights.total() + (1 if finished else 0)):
			profile.campagna.vinte[Campaign.NORMAL][night] = false
		store.save_profile(profile)
		eq(Campaign.late_heroes(profile), [&"pescatore"] as Array[StringName] if finished else [] as Array[StringName])
		var c := RunController.new(store)
		c.start(4)
		eq(c.choose_order(team), finished)
		if not finished:
			eq(c.choose_order(OLD), true)
			continue
		c.choose_card(c.state.offered[0])
		c.state.eyes = 200
		for id in LAST_UPGRADES:
			eq(c.buy(id, 0), true, id)
		c.ignite()
		eq(c.give_order({kind = &"amo", uid = 0}), true)
		for i in 200:
			c.combat.step()
		c.save_fight()
		var again := RunController.new(SaveStore.new(temp_dir()))
		eq(again.resume(), true)
		eq(again.state.to_dict(), c.state.to_dict())
		eq(again.combat.attacks.has_order(), true)
	for night in range(1, Nights.count() + 1):
		eq(&"pescatore" in Nights.heroes(night), false, "notte %d" % night)


## Una mappa che ancora non c'è, uguale alla prima: chi apre il Cieco deve contarla senza sapere il suo nome.
func _add_fourth_map() -> void:
	var changed := Db._data.duplicate(true)
	changed[&"mappe"]["mappa_di_prova"] = changed[&"mappe"].values()[0]
	Db._data = changed


@warning_ignore("shadowed_global_identifier")
func _win_map(profile: Dictionary, id: StringName, seed: int) -> void:
	var s := RunState.new_run(seed, Maps.number(id))
	s.phase = &"won"
	Maps.record_end(profile, s)
