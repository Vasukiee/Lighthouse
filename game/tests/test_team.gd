extends TestCase
## La squadra: tre eroi su quattro. Le partite cominciate quando erano solo tre vanno avanti con i loro.

const OLD: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const LATER_UPGRADES: Array[StringName] = [&"bisturi_affilato", &"filo_doppio", &"sangue_freddo"]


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
	eq(teams.size(), 24)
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
		eq(id in seen, &"becchino" not in Db.card(id).di and id not in Maps.prizes(), id)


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
		ok(&"cerusico" not in order, name)
		eq(c.state.growth[&"cerusico"], 0.0, name)
		for id in LATER_UPGRADES:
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
