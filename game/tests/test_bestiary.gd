extends TestCase
## Cosa si impara delle creature e come si conta.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const LONG_S := 200.0


## Un telefono che si spegne subito dopo aver scritto il profilo: la partita su disco resta quella di prima.
class DyingStore extends SaveStore:
	var dying := false
	var _dead := false

	func save_profile(d: Dictionary) -> void:
		if not _dead:
			super(d)
			_dead = dying

	func save_run(d: Dictionary) -> void:
		if not _dead:
			super(d)

	func clear_run() -> void:
		if not _dead:
			super()

	func append_history(entry: Dictionary) -> void:
		if not _dead:
			super(entry)


func test_levels() -> void:
	# [visti, uccisi, livello di una creatura, livello di un boss]
	for case: Array in [
		[0, 0, Bestiary.UNKNOWN, Bestiary.UNKNOWN],
		[0, 20, Bestiary.UNKNOWN, Bestiary.UNKNOWN],
		[1, 0, Bestiary.SEEN, Bestiary.SEEN],
		[1, 1, Bestiary.FACED, Bestiary.FACED],
		[2, 2, Bestiary.FACED, Bestiary.STUDIED],
		[14, 14, Bestiary.FACED, Bestiary.STUDIED],
		[15, 15, Bestiary.STUDIED, Bestiary.STUDIED],
	]:
		var bestiary := {&"larva": _entry(case[0], case[1]), &"soffio": _entry(case[0], case[1])}
		eq(Bestiary.level(bestiary, &"larva"), case[2], str(case))
		eq(Bestiary.level(bestiary, &"soffio"), case[3], str(case))
	eq(Bestiary.level({}, &"larva"), Bestiary.UNKNOWN)
	eq(Bestiary.missing_kills({&"larva": _entry(1, 0)}, &"larva"), 1)
	eq(Bestiary.missing_kills({&"larva": _entry(9, 4)}, &"larva"), 11)
	eq(Bestiary.missing_kills({&"soffio": _entry(1, 1)}, &"soffio"), 1)
	eq(Bestiary.missing_kills({&"soffio": _entry(2, 2)}, &"soffio"), 0)


func test_thresholds_come_from_data() -> void:
	Db.override("regole.bestiario.uccisioni", 3)
	Db.override("regole.bestiario.uccisioni_boss", 1)
	eq(Bestiary.level({&"larva": _entry(3, 3)}, &"larva"), Bestiary.STUDIED)
	eq(Bestiary.level({&"banco": _entry(1, 1)}, &"banco"), Bestiary.STUDIED)
	Db.reset()


## Solo occhi nel buio: non si scopre nulla. Chi entra, esce e rientra conta una volta.
func test_combat_counts_each_creature_once() -> void:
	var c := _combat()
	c.attackers_enabled = false
	c.state.hp = 1e6
	c.spawn(&"naufrago", 0.0, 14.0)
	c.spawn(&"granchio", 0.0, 14.0)
	_advance(c, 9.0)
	eq(c.tally, {&"naufrago": _tally(1, 0)}, "il granchio è ancora al buio")
	c.state.light_mode = &"stretta"
	c.enemies[0].r = 5.0
	c.step()
	eq(c.enemies[0].lit, false, "la luce si è ritirata")
	c.state.light_mode = &"media"
	c.step()
	eq(c.enemies[0].lit, true)
	eq(c.tally[&"naufrago"], _tally(1, 0), "è sempre lui")
	c.damage(c.enemies[0], 1e6, &"becchino")
	eq(c.tally[&"naufrago"], _tally(1, 1))


## Chi muore al buio è ucciso, ma nessuno l'ha visto.
func test_killed_in_the_dark_is_not_seen() -> void:
	var c := _combat()
	c.damage(c.spawn(&"falena", 0.0, 7.0), 1e6, &"becchino")
	eq(c.tally, {&"falena": _tally(0, 1)})
	var profile := _profile()
	Bestiary.record(profile, c.tally, 1, 1)
	eq(Bestiary.level(profile.bestiary, &"falena"), Bestiary.UNKNOWN)
	Bestiary.record(profile, {&"falena": _tally(1, 0)}, 1, 2)
	eq(Bestiary.level(profile.bestiary, &"falena"), Bestiary.FACED, "quella uccisione vale")


func test_larvae_from_grappolo_and_banco() -> void:
	for kind: StringName in [&"grappolo", &"banco"]:
		var c := _combat()
		c.attackers_enabled = false
		c.state.hp = 1e6
		var e := c.spawn(kind, 0.0, 4.0)
		c.step()
		c.damage(e, e.max_hp * 0.25 if kind == &"banco" else 1e6, &"becchino")
		var born := c.enemies.size() - int(kind == &"banco")
		eq(born, 3)
		eq(&"larva" in c.tally, false, "appena nate")
		c.step()
		eq(c.tally[&"larva"], _tally(born, 0), kind)
		c.damage(c.enemies[-1], 1e6, &"becchino")
		eq(c.tally[&"larva"], _tally(born, 1), kind)


## La simulazione e il rifacimento non registrano eventi: il conteggio non ne dipende.
func test_counting_does_not_need_events() -> void:
	var totals: Array = []
	for recording: bool in [true, false]:
		var c := _in_prep()
		c.ignite()
		c.combat.record_events = recording
		_play(c)
		totals.append(c.combat.tally)
	eq(totals[0], totals[1])
	eq(totals[0][&"naufrago"].kills > 0, true)


func test_won_round_is_recorded() -> void:
	var store := SaveStore.new(temp_dir())
	store.save_profile(_profile({&"naufrago": _entry(3, 2, 2)}, {volume = 0.5}))
	var c := _in_prep(store)
	c.ignite()
	_play(c)
	eq(c.combat.won, true)
	var tally: Dictionary = c.combat.tally.duplicate(true)
	ok(tally[&"naufrago"].kills > 5, str(tally))
	eq(store.profile().bestiary, {&"naufrago": _entry(3, 2, 2)}, "solo a round finito")
	c.finish_combat()
	eq(c.finish_combat(), false)
	eq(store.profile().bestiary, {&"naufrago": _entry(3 + tally[&"naufrago"].seen, 2 + tally[&"naufrago"].kills, 2)})
	eq(store.profile().settings, {volume = 0.5})


## Un round intero fino al profilo: ognuno di quelli usciti, il boss e le larve nate da lui o da un Grappolo.
func test_everyone_in_the_round_is_recorded() -> void:
	# [round, chi deve esserci]
	for case: Array in [[4, &"grappolo"], [5, &"banco"]]:
		var store := SaveStore.new(temp_dir())
		store.save_profile(_profile())
		var c := _in_prep(store)
		c.state.round = case[0]
		c.state.boss_order = [&"banco", &"soffio", &"palombaro"]
		c.state.hp = 1e6
		c.ignite()
		var round_def := RoundGen.generate(c.state)
		var expected := {&"larva": true}
		for group: Dictionary in round_def.groups:
			for id: StringName in group.enemies:
				expected[id] = true
		if round_def.boss != &"":
			expected[round_def.boss] = true
		ok(case[1] in expected, str(expected))
		_play(c)
		c.finish_combat()
		var bestiary: Dictionary = store.profile().bestiary
		eq(bestiary.size(), expected.size(), str(bestiary))
		for id: StringName in expected:
			eq(Bestiary.level(bestiary, id) >= Bestiary.FACED, true, "round %d, %s" % [case[0], id])


func test_lost_round_is_recorded() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(store)
	c.state.hp = 1.0
	c.ignite()
	c.combat.attackers_enabled = false
	_play(c)
	c.finish_combat()
	eq(c.state.phase, &"lost")
	eq(Bestiary.level(store.profile().bestiary, &"naufrago"), Bestiary.SEEN)
	eq(store.profile().bestiary[&"naufrago"].kills, 0)


## Interrotto e ripreso due volte, il round si conta come se fosse stato giocato di seguito.
func test_resumed_fight_counts_once() -> void:
	var straight := _in_prep()
	straight.ignite()
	_play(straight)
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(store)
	c.ignite()
	for tick: int in [330, 500]:
		_advance(c.combat, (tick - c.combat.tick) * Combat.TICK)
		ok(not c.combat.finished, "a metà")
		c.save_fight()
		eq(store.profile().bestiary, {}, "a metà non si scrive")
		c = RunController.new(store)
		eq(c.resume(), true)
		eq(c.combat.tick, tick)
	ok(not c.combat.tally.is_empty(), "rifatto fin lì")
	_play(c)
	eq(c.combat.tally, straight.combat.tally)
	c.finish_combat()
	eq(_counts(store), straight.combat.tally)


## L'app muore tra la scrittura del profilo e quella della partita: il round si rifà, ma è già contato.
func test_death_between_the_two_files() -> void:
	for ending: String in ["vinto", "perso", "abbandonato", "partita nuova"]:
		var store := DyingStore.new(temp_dir())
		store.clear_run()
		store.save_profile(_profile())
		var c := _in_prep(store)
		if ending == "perso":
			c.state.hp = 1.0
		c.ignite()
		if ending in ["vinto", "perso"]:
			c.combat.attackers_enabled = ending == "vinto"
			_play(c)
		else:
			_advance(c.combat, 20.0)
			c.save_fight()
		store.dying = true
		if ending == "abbandonato":
			c.abandon()
		elif ending == "partita nuova":
			c.start(5)
		else:
			c.finish_combat()
			eq(c.state.phase == &"lost", ending == "perso", ending)
		var counted := _counts(store)
		ok(not counted.is_empty(), ending)
		var again := RunController.new(SaveStore.new(temp_dir()))
		eq(again.resume(), true, ending)
		eq(again.state.phase, &"combat", ending)
		_play(again)
		again.finish_combat()
		eq(_counts(store), counted, ending + ": non due volte")


func test_abandon_is_recorded() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(store)
	c.ignite()
	_advance(c.combat, 20.0)
	var tally: Dictionary = c.combat.tally.duplicate(true)
	ok(not tally.is_empty())
	c.abandon()
	eq(_counts(store), tally)
	c.abandon()
	eq(_counts(store), tally, "una volta sola")


## "Nuova partita" dal menu, con l'app appena riaperta: il combattimento lasciato a metà si conta.
func test_new_run_over_an_interrupted_one() -> void:
	for reopened: bool in [false, true]:
		var store := SaveStore.new(temp_dir())
		store.save_profile(_profile())
		var c := _in_prep(store)
		c.ignite()
		_advance(c.combat, 20.0)
		c.save_fight()
		var tally: Dictionary = c.combat.tally.duplicate(true)
		if reopened:
			store = SaveStore.new(temp_dir())
			store.load_run()
			c = RunController.new(store)
		c.start(9)
		eq(_counts(store), tally, "riaperta: %s" % reopened)
		eq(store.load_run().phase, &"order")
		c.start(10)
		eq(_counts(store), tally, "una volta sola")


## Lo stesso seme, in due partite diverse, conta due volte.
func test_same_seed_twice() -> void:
	var store := SaveStore.new(temp_dir())
	var single := {}
	for i in 2:
		var c := _in_prep(store)
		c.ignite()
		_play(c)
		c.finish_combat()
		if i == 0:
			single = _counts(store)
	eq(_counts(store)[&"naufrago"].kills, 2 * single[&"naufrago"].kills)


## Per la riga di fine partita: chi è salito di livello in questa partita, anche in round diversi.
func test_discoveries_of_a_run() -> void:
	var profile := _profile({&"naufrago": _entry(5, 5), &"levriero": _entry(13, 13)})
	Bestiary.record(profile, {&"naufrago": _tally(3, 3), &"larva": _tally(1, 0)}, 7, 1)
	eq(Bestiary.discoveries(profile, 7), [&"larva"], "il naufrago non ha niente di nuovo")
	Bestiary.record(profile, {&"larva": _tally(2, 2), &"levriero": _tally(2, 2)}, 7, 2)
	eq(Bestiary.discoveries(profile, 7), [&"levriero", &"larva"], "una volta sola, nell'ordine del bestiario")
	eq(Bestiary.discoveries(profile, 8), [], "in un'altra partita")
	Bestiary.record(profile, {&"soffio": _tally(1, 0)}, 8, 1)
	eq(Bestiary.discoveries(profile, 8), [&"soffio"])


func test_news_until_the_next_opening() -> void:
	var profile := _profile()
	eq(Bestiary.mark_read(profile), false, "niente da segnare")
	Bestiary.record(profile, {&"larva": _tally(1, 0)}, 7, 1)
	eq(Bestiary.is_new(profile.bestiary, &"larva"), true)
	eq(Bestiary.is_new(profile.bestiary, &"naufrago"), false)
	eq(Bestiary.mark_read(profile), true)
	eq(Bestiary.is_new(profile.bestiary, &"larva"), false)
	Bestiary.record(profile, {&"larva": _tally(4, 0)}, 7, 2)
	eq(Bestiary.is_new(profile.bestiary, &"larva"), false, "stesso livello")
	Bestiary.record(profile, {&"larva": _tally(1, 1)}, 7, 3)
	eq(Bestiary.is_new(profile.bestiary, &"larva"), true)


func test_old_diary_is_converted() -> void:
	var store := SaveStore.new(temp_dir())
	store.append_history({number = 1})
	store.save_profile({diary = [&"naufrago", &"banco", &"mostro", 3, &"naufrago"], settings = {volume = 0.5}})
	var profile := store.profile()
	eq(profile.bestiary, {&"naufrago": _entry(1, 1, 2), &"banco": _entry(1, 1, 2)})
	eq(Bestiary.level(profile.bestiary, &"banco"), Bestiary.FACED)
	eq(Bestiary.is_new(profile.bestiary, &"banco"), false, "si leggeva già")
	eq(profile.settings, {volume = 0.5})
	eq(store.history(), [{number = 1}])
	store.save_profile(profile)
	eq(store.profile(), profile, "si converte una volta sola")


func test_damaged_bestiary() -> void:
	var store := SaveStore.new(temp_dir())
	for value: Variant in [3, [], null, {&"mostro": _entry(1, 1)}, {&"larva": 4}, {&"larva": {seen = 1}},
			{&"larva": {seen = "1", kills = 1, read = 0}}, {&"larva": _entry(-1, 0)}, {&"larva": _entry(1, -5)},
			{4: _entry(1, 1)}]:
		store.save_profile({bestiary = value, counted = 7, settings = {volume = 0.5}})
		eq(store.profile(), _profile({}, {volume = 0.5}), str(value))
	for counted: Variant in [{seed = 1}, {seed = 1, round = 1, discovered = 3}, {seed = 1, round = 1, discovered = [&"mostro"]}]:
		store.save_profile({bestiary = {&"larva": _entry(1, 1)}, counted = counted, settings = {}})
		eq(store.profile(), _profile({&"larva": _entry(1, 1)}), str(counted))
	FileAccess.open(temp_dir().path_join(SaveStore.PROFILE_FILE), FileAccess.WRITE).store_string("rovinato")
	eq(store.profile(), _profile())


## Senza salvataggi, come nel simulatore, si gioca lo stesso.
func test_without_store() -> void:
	var c := _in_prep()
	c.ignite()
	_play(c)
	eq(c.finish_combat(), true)
	c.abandon()
	c.start(1)
	eq(c.state.phase, &"order")


func _profile(bestiary := {}, settings := {}) -> Dictionary:
	return {
		bestiary = bestiary, counted = {}, achievements = Achievements.read({}), settings = settings, tutorial_seen = false,
	}


func _entry(seen: int, kills: int, read := 0) -> Dictionary:
	return {seen = seen, kills = kills, read = read}


func _tally(seen: int, kills: int) -> Dictionary:
	return {seen = seen, kills = kills}


## Ciò che c'è nel profilo, senza i livelli già letti.
func _counts(store: SaveStore) -> Dictionary:
	var result: Dictionary = store.profile().bestiary
	for entry: Dictionary in result.values():
		entry.erase("read")
	return result


func _combat() -> Combat:
	var s := RunState.new_run(1)
	s.char_order = ORDER.duplicate()
	return Combat.new(s, {groups = [], boss = &""})


func _in_prep(store: SaveStore = null) -> RunController:
	var c := RunController.new(store)
	c.start(4)
	c.choose_order(ORDER)
	c.choose_card(c.state.offered[0])
	c.state.char_card = &""
	return c


func _advance(c: Combat, seconds: float) -> void:
	for i in roundi(seconds / Combat.TICK):
		c.step()


func _play(c: RunController) -> void:
	_advance(c.combat, LONG_S)
	ok(c.combat.finished, "il round finisce")
