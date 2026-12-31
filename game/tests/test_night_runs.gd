extends NightsCase
## Le notti 7-30 dall'inizio alla fine, e i loro salvataggi.

const Simulate := preload("res://sim/simulate.gd")


func test_random_runs_from_7_to_18() -> void:
	_play_nights(FIRST, 18)


func test_random_runs_from_19_to_27() -> void:
	_play_nights(19, 27)


func test_random_runs_from_28_to_30() -> void:
	_play_nights(28, LAST)


## Una partita a caso per notte. Il faro non cade: si arriva sempre all'ultimo round, con tutti i suoi boss.
func _play_nights(from: int, to: int) -> void:
	Db.override("regole.faro.salute", 100000)
	for night in range(from, to + 1):
		var teams := Nights.teams(night)
		var team: Array[StringName] = teams[night * 5 % teams.size()]
		var c := RunController.new(SaveStore.new(temp_dir()))
		var record: Dictionary = Simulate.play(c, night, team, Nights.bosses(night), BotRandom.new(night), night)
		var label := "notte %d, %s" % [night, team]
		eq([c.state.phase, c.state.round, c.state.char_order], [&"won", Nights.rounds(night), team], label)
		eq(record.offers.size(), Nights.places(night), label)
		for mode in c.state.lights_used:
			ok(mode in Nights.light_modes(night), label)
		for id: StringName in c.state.stats.upgrades_bought:
			ok(id in c.state.hero_upgrades or id in Nights.upgrades(night), "%s: %s" % [label, id])
		var profile := SaveStore.new(temp_dir()).profile()
		eq(Campaign.is_won(profile, night), true, label)


## Chiusa e ripresa con un boss già morto e gli altri in campo: va avanti uguale.
func test_resume_with_a_boss_already_dead() -> void:
	for night: int in [14, 22, 30]:
		var store := SaveStore.new(temp_dir())
		var c := _last_fight(night, [], store)
		c.combat.step()
		var count := _bosses(c).size()
		# Dividendosi i boss in campo aumentano: si aspetta che per la prima volta calino.
		while _bosses(c).size() >= count and c.combat.t < 400.0:
			count = _bosses(c).size()
			c.combat.step()
		var left := _bosses(c).size()
		ok(left > 0 and left < count, "notte %d: da %d a %d" % [night, count, left])
		c.save_fight()
		var again := RunController.new(SaveStore.new(temp_dir()))
		eq(again.resume(true), true)
		eq([again.combat.tick, _bosses(again).size()], [c.combat.tick, left])
		for one: RunController in [c, again]:
			while not one.combat.finished:
				one.combat.step()
		eq(again.combat.tick, c.combat.tick)
		eq(again.state.to_dict(), c.state.to_dict(), "notte %d" % night)
		eq(again.combat.tally, c.combat.tally)


## Con una regola che vieta ciò che il file contiene la partita si rifiuta e si sa perché. I progressi, la partita
## libera in corso e la notte da capo restano.
func test_forbidden_by_the_rule() -> void:
	# [notte, campo, valore]: tutti possibili nelle altre notti.
	var level := func(id: StringName) -> Dictionary: return RunState.new_run(1).upgrades.merged({id: 1}, true)
	var bought := func(id: StringName) -> Dictionary: return RunState.new_run(1).stats.merged({upgrades_bought = [id]}, true)
	var taken := func(id: StringName) -> Dictionary: return RunState.new_run(1).stats.merged({cards_taken = [id]}, true)
	var cases := [
		[12, &"light_mode", &"stretta"], [20, &"light_mode", &"media"],
		[27, &"light_mode", &"larga"], [27, &"lights_used", _names([&"larga"])],
		[11, &"upgrades", level.call(&"riserva")], [20, &"upgrades", level.call(&"lente")],
		[17, &"upgrades", level.call(&"mura")], [17, &"stats", bought.call(&"mura")],
		[7, &"char_order", _names([&"becchino", &"veggente"])], [15, &"char_order", _names([&"becchino", &"guardiano"])],
		[26, &"char_order", _names([&"guardiano", &"veggente", &"cerusico"])],
		[21, &"cards", _names([&"debito"])], [21, &"seen_cards", _names([&"debito"])], [21, &"stats", taken.call(&"debito")],
	]
	for case: Array in cases:
		var store := SaveStore.new(temp_dir())
		var free := RunController.new(store)
		free.start(9)
		var profile := store.profile()
		profile.campagna.vinte[Campaign.NORMAL] = {1: false, 2: true}
		store.save_profile(profile)
		var c := _in_prep(case[0], 2, [], store)
		store.save_run(c.state.to_dict())
		eq(store.load_run(true).is_empty(), false, "%s: %s" % [case, store.last_error])
		var data := c.state.to_dict()
		data[case[1]] = case[2]
		store.save_run(data)
		var label := str(case)
		eq(store.load_run(true), {}, label)
		ok(store.last_error.ends_with(": valore impossibile"), "%s: %s" % [label, store.last_error])
		eq(store.run_outdated, false, label)
		eq(RunController.new(store).resume(true), false, label)
		eq(store.profile().campagna.vinte, profile.campagna.vinte, label)
		eq(store.load_run(), free.state.to_dict(), label)
		c.start(1, case[0])
		eq(store.load_run(true), c.state.to_dict(), label + ": se ne comincia un'altra")


## Un acquisto vietato fatto dopo "Accendi": nessuno può averlo fatto, quindi non si riparte da lì.
func test_forbidden_purchase_in_a_fight() -> void:
	for case: Array in [[17, &"mura", false], [17, &"riserva", true], [11, &"riserva", false], [12, &"lente", true], [20, &"lente", false], [8, &"mura", true]]:
		var store := SaveStore.new(temp_dir())
		var c := _in_prep(case[0], 1, [], store)
		c.state.oil = 100
		c.ignite()
		for i in 40:
			c.combat.step()
		c.save_fight()
		var data := store.load_run(true)
		data.fight.purchases = [{tick = 10, id = case[1]}]
		store.save_run(data)
		eq(store.load_run(true).is_empty(), not case[2], str(case))
		eq(store.last_error, "" if case[2] else "fight: valore impossibile", str(case))
