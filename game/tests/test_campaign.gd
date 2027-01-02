extends TestCase
## I progressi della campagna, e la notte e la partita libera in corso insieme. L'app può chiudersi in ogni
## momento: DyingStore prova ogni punto tra una scrittura e l'altra.

const TEAM: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
## Partite scritte dalla 0.5.1, con seme 17: becchino, cerusico e guardiano, senza sincronie. Al round 8, con due
## artefatti da scegliere, e a metà del round 9, dopo un acquisto, un artefatto usato e un ordine.
const SAVES_0_5_1 := "res://tests/salvataggi/versione_2_0.5.1_%s.dat"
const FREE_ONLY: Array[StringName] = [&"alba", &"cambio_della_guardia", &"mai_troppa_luce", &"mani_pulite", &"tre_firme",
		&"niente_mura", &"mai_colpito"]
const EMPTY := {vinte = {normale = {}, esperto = {}}, sconfitte = {}, lette = {}, finita = -1, ossa = false, dette = []}

## Il seme della prossima notte finita: ognuna è un'altra partita.
var _next_seed := 100


## Un telefono che si spegne dopo `left` scritture. Con -1 non si spegne.
class DyingStore extends SaveStore:
	var left := -1
	var writes := 0

	func _write(file: String, data: Variant) -> bool:
		# Da spento non importa cosa si risponde: nessuno scrive più.
		return super(file, data) if _is_alive() else true

	func clear_run(campaign: int = 0) -> void:
		if _is_alive():
			super(campaign)

	func _is_alive() -> bool:
		writes += 1
		return left < 0 or writes <= left


# --- I progressi ---

func test_opening_nights() -> void:
	var profile := SaveStore.new(temp_dir()).profile()
	eq([Campaign.is_open(profile, 1), Campaign.is_open(profile, 2)], [true, false])
	eq([Campaign.current(profile), Campaign.unread_fragment(profile)], [1, 0])
	_win(profile, 1)
	eq([Campaign.is_won(profile, 1), Campaign.is_won(profile, 2)], [true, false])
	eq([Campaign.is_open(profile, 2), Campaign.current(profile)], [true, 2])
	eq(Campaign.unread_fragment(profile), 1)
	eq(Campaign.is_open(profile, 1), true, "quelle vinte si rigiocano")
	for night in range(2, Nights.count() + 1):
		_win(profile, night)
	eq(Campaign.current(profile), Nights.count() + 1, "tutte vinte")
	for night: int in [-1, 0, Nights.count() + 1]:
		eq([Campaign.is_open(profile, night), Campaign.is_won(profile, night)], [false, false], str(night))


func test_aid_after_three_defeats() -> void:
	var profile := SaveStore.new(temp_dir()).profile()
	for i in 3:
		eq(Campaign.may_have_aid(profile, 1), false)
		_lose(profile, 1)
	eq(Campaign.may_have_aid(profile, 1), true)
	eq(Campaign.may_have_aid(profile, 2), false, "ogni notte ha le sue")
	_win(profile, 1)
	eq(Campaign.may_have_aid(profile, 1), false)


func test_threshold_comes_from_data() -> void:
	Db.override("regole.campagna.scorta.dopo_sconfitte", 1)
	var profile := SaveStore.new(temp_dir()).profile()
	_lose(profile, 1)
	eq(Campaign.may_have_aid(profile, 1), true)
	Db.reset()


## Il segno della scorta resta finché non si vince senza, e poi non torna.
func test_aid_is_noted() -> void:
	var profile := SaveStore.new(temp_dir()).profile()
	for case: Array in [[true, true], [true, true], [false, false], [true, false]]:
		_win(profile, 1, case[0])
		eq(profile.campagna.vinte.normale, {1: case[1]}, str(case))


## La stessa notte finita, annotata due volte, conta una volta. Una vittoria poi non torna indietro.
func test_the_same_end_counts_once() -> void:
	var profile := SaveStore.new(temp_dir()).profile()
	var s := _ended(1, &"lost")
	Campaign.record_end(profile, s)
	Campaign.record_end(profile, s)
	eq(profile.campagna.sconfitte, {1: 1})
	s.phase = &"won"
	Campaign.record_end(profile, s)
	eq([profile.campagna.vinte.normale, profile.campagna.sconfitte], [{1: false}, {}], "rifatta e vinta")
	s.phase = &"lost"
	Campaign.record_end(profile, s)
	eq([profile.campagna.vinte.normale, profile.campagna.sconfitte], [{1: false}, {}], "rifatta e persa")


func test_reading_marks() -> void:
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	eq(Campaign.is_read(profile, 1, &"prima"), false)
	eq(Campaign.mark_read(profile, 1, &"prima"), true)
	eq(Campaign.mark_read(profile, 1, &"prima"), false, "già letta")
	eq([Campaign.is_read(profile, 1, &"prima"), Campaign.is_read(profile, 1, &"dopo")], [true, false])
	for night: int in [1, 2]:
		_win(profile, night)
	eq(Campaign.unread_fragment(profile), 1, "dalla prima")
	Campaign.mark_read(profile, 1, &"dopo")
	eq(Campaign.unread_fragment(profile), 2)
	Campaign.mark_read(profile, 2, &"dopo")
	eq(Campaign.unread_fragment(profile), 0)
	store.save_profile(profile)
	eq(SaveStore.new(temp_dir()).profile(), profile, "si rilegge uguale")


## Ciò che non torna vale come mai successo, e il resto del profilo rimane.
func test_damaged_progress() -> void:
	var store := SaveStore.new(temp_dir())
	var rest := {settings = {volume = 0.5}, tutorial_seen = true, bestiary = {&"larva": {seen = 1, kills = 1, read = 0}}}
	for value: Variant in [null, 3, [], {}, {vinte = 3, sconfitte = [], lette = "tutte", finita = "ieri"},
			{vinte = {normale = [1]}}, {vinte = {normale = {1: 1, 0: true, 31: true, "2": true}}, finita = 2.0},
			{vinte = {esperto = {1: 1, 0: false, 31: false, 201: false}}}, {sconfitte = {1: -1, 2: "3", 31: 3, 3: 1.0, 4: 0}},
			{lette = {1: &"prima", 2: {prima = true}, 31: [&"prima"], 3: [null, 3, "prima", &"durante"]}}]:
		store.save_profile(rest.merged({campagna = value}))
		var profile := store.profile()
		eq(profile.campagna, EMPTY, str(value))
		eq([profile.settings, profile.tutorial_seen, profile.bestiary], [rest.settings, true, rest.bestiary], str(value))
	# Una voce guasta non porta via le altre.
	store.save_profile({campagna = {vinte = {normale = {1: true, 2: 4}}, sconfitte = {2: 2, 3: null},
			lette = {1: [&"dopo", 5, &"prima", &"prima"], 2: 8}, finita = 12}})
	eq(store.profile().campagna, {vinte = {normale = {1: true}, esperto = {}}, sconfitte = {2: 2},
			lette = {1: [&"prima", &"dopo"]}, finita = 12, ossa = false, dette = []})


# --- Due partite in corso ---

func test_two_runs_at_once() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(1)
	var free := store.load_run()
	c.start(2, 1)
	eq(store.load_run(), free, "la partita libera non cambia")
	eq(store.load_run(true).night, 1)
	eq(store.profile().bestiary, {}, "niente è stato contato come abbandonato")
	ok(c.resume())
	eq(c.state.night, 0)
	ok(c.resume(true))
	eq(c.state.night, 1)
	store.clear_run()
	eq([store.load_run(), store.load_run(true).night], [{}, 1])


## Due combattimenti a metà, ripresi a turno: ognuno finisce come giocato di seguito e si conta una volta sola.
func test_alternated_fights() -> void:
	var straight: Array[RunController] = [_fighting(null, 0), _fighting(null, 2)]
	for c in straight:
		_play(c)
	var store := SaveStore.new(temp_dir())
	for night: int in [0, 2]:
		_fighting(store, night)
	var c := RunController.new(store)
	for tick: int in [100, 250, 400]:
		for campaign: bool in [false, true]:
			var other := _bytes(not campaign)
			eq(c.resume(campaign), true, store.last_error)
			while c.combat.tick < tick:
				c.combat.step()
			c.save_fight()
			eq(_bytes(not campaign), other, "l'altra partita resta com'era")
	for reopened: bool in [false, true]:
		for campaign: bool in [false, true]:
			if reopened:
				store = SaveStore.new(temp_dir())
			# Il menu le legge tutte e due.
			store.load_run()
			store.load_run(true)
			c = RunController.new(store)
			eq(c.resume(campaign), true)
			eq([c.state.night, c.combat.tick], [2 if campaign else 0, 400])
	for campaign: bool in [true, false]:
		c.resume(campaign)
		_play(c)
		var expected := straight[int(campaign)]
		eq(c.combat.tally, expected.combat.tally)
		c.finish_combat()
		expected.finish_combat()
		# Senza salvataggi non arrivano Nemesi.
		c.state.nemeses.rolls = []
		eq(c.state.to_dict(), expected.state.to_dict())
	var counts := {}
	for one: RunController in [_fighting(null, 0), _fighting(null, 2)]:
		_play(one)
		_add(counts, one.combat.tally)
	eq(_counts(store), counts)


## Ricominciando, si conta il combattimento lasciato a metà di quel tipo, mai l'altro: sia con l'app riaperta sia
## con una delle due partite in memoria.
func test_starting_over_counts_only_its_own_kind() -> void:
	for campaign: bool in [false, true]:
		for in_memory: String in ["nessuna", "la stessa", "l'altra"]:
			_empty_dir()
			var store := SaveStore.new(temp_dir())
			var expected := {}
			for night: int in [0, 2]:
				var fight := _fighting(store, night)
				_steps(fight, 300 if night == 0 else 400)
				fight.save_fight()
				if (night > 0) == campaign:
					expected = fight.combat.tally.duplicate(true)
			ok(not expected.is_empty())
			var c := RunController.new(store)
			if in_memory != "nessuna":
				eq(c.resume(campaign == (in_memory == "la stessa")), true)
			var other := _bytes(not campaign)
			c.start(50, 1 if campaign else 0)
			var label := "campagna: %s, in memoria: %s" % [campaign, in_memory]
			eq(_counts(store), expected, label)
			eq(_bytes(not campaign), other, label)
			eq(store.load_run(campaign).seed, 50, label)
			c.start(51, 1 if campaign else 0)
			eq(_counts(store), expected, label + ": una volta sola")


## Il segno di un tipo di partita non cancella quello dell'altro: chi muore a metà delle scritture non conta due volte.
func test_marks_are_apart() -> void:
	var store := DyingStore.new(temp_dir())
	var night := _fighting(store, 2)
	_play(night)
	store.left = store.writes + 1
	night.finish_combat()
	var counts := _counts(store)
	ok(not counts.is_empty(), "contato, ma la partita su disco è ancora a metà")
	store = DyingStore.new(temp_dir())
	var free := _fighting(store, 0)
	_play(free)
	_add(counts, free.combat.tally)
	free.finish_combat()
	eq(_counts(store), counts)
	var again := RunController.new(store)
	eq(again.resume(true), true)
	eq(again.state.phase, &"combat")
	_play(again)
	again.finish_combat()
	eq(_counts(store), counts, "già contato")
	var profile := store.profile()
	eq([profile.counted.seed, profile.counted_night.seed], [free.state.seed, night.state.seed])
	ok(not Bestiary.discoveries(profile, night.state.seed, RunState.Kind.NIGHT).is_empty())
	eq(Bestiary.discoveries(profile, night.state.seed), [], "non è una partita libera")


# --- L'app chiusa tra una scrittura e l'altra ---

## Una notte vinta: finché non è annotata si riprende dall'ultimo round, e una volta annotata non si perde più.
func test_killed_while_winning() -> void:
	var left := 0
	var finished := false
	while not finished:
		_empty_dir()
		var store := DyingStore.new(temp_dir())
		var c := _at_last_round(store, 1)
		_fake_end(c, true, store, left)
		finished = store.writes <= store.left
		var label := "%d scritture" % left
		store = DyingStore.new(temp_dir())
		var won := Campaign.is_won(store.profile(), 1)
		eq(won, left >= 1, label)
		eq(Campaign.unread_fragment(store.profile()), 1 if won else 0, label)
		eq(store.load_run(true).is_empty(), left >= 2, label)
		ok(won or not store.load_run(true).is_empty(), label + ": o vinta, o da finire")
		if left < 2:
			var again := RunController.new(store)
			eq(again.resume(true), true, label)
			eq([again.state.round, again.state.phase], [5, &"combat"], label)
			_fake_end(again, true)
		eq(store.profile().campagna.vinte.normale, {1: false}, label)
		eq(store.load_run(true), {}, label)
		eq(store.history(), [], label)
		left += 1
	eq(left, 3, "due scritture: prima il profilo, poi la partita")


## Annotata la vittoria, l'ultimo round rifatto e perso non la toglie e non conta come sconfitta.
func test_won_then_replayed_and_lost() -> void:
	var store := DyingStore.new(temp_dir())
	_fake_end(_at_last_round(store, 1), true, store, 1)
	store = DyingStore.new(temp_dir())
	var again := RunController.new(store)
	eq(again.resume(true), true)
	_fake_end(again, false)
	eq([Campaign.is_won(store.profile(), 1), store.profile().campagna.sconfitte], [true, {}])


## Una sconfitta si conta una volta, anche se l'app muore e il round si rifà: perso di nuovo, o vinto per poi perdere
## più avanti.
func test_killed_while_losing() -> void:
	for left: int in [0, 1, 2]:
		for win_first: bool in [false, true]:
			_empty_dir()
			var store := DyingStore.new(temp_dir())
			var c := RunController.new(store)
			c.start(4, 1)
			c.choose_card(c.state.offered[0])
			c.ignite()
			_fake_end(c, false, store, left)
			var label := "%d scritture, vinto prima: %s" % [left, win_first]
			store = DyingStore.new(temp_dir())
			eq(store.profile().campagna.sconfitte, {} if left == 0 else {1: 1}, label)
			eq(store.load_run(true).is_empty(), left == 2, label)
			if left < 2:
				c = RunController.new(store)
				eq(c.resume(true), true, label)
				if win_first:
					_fake_end(c, true)
					eq(c.state.round, 2, label)
					c.ignite()
				_fake_end(c, false)
			eq(store.profile().campagna.sconfitte, {1: 1}, label)
			eq(store.load_run(true), {}, label)
			eq(store.history(), [], label)


## Il profilo non si riesce a scrivere, come con il disco pieno: la partita finita resta su disco, e quando si può di
## nuovo se ne rifà l'ultimo round. Così una vittoria non si perde.
func test_unwritten_end_keeps_the_run() -> void:
	expect_error(SaveStore.PROFILE_FILE + SaveStore.TEMP_SUFFIX)
	var obstacle := temp_dir().path_join(SaveStore.PROFILE_FILE + SaveStore.TEMP_SUFFIX)
	for night: int in [0, 1]:
		for won: bool in [true, false]:
			_empty_dir()
			var store := SaveStore.new(temp_dir())
			var c := _at_last_round(store, night)
			var before := _bytes(night > 0)
			# Al posto del file temporaneo c'è una cartella: la scrittura fallisce davvero.
			DirAccess.make_dir_absolute(obstacle)
			_fake_end(c, won)
			DirAccess.remove_absolute(obstacle)
			var label := "notte %d, vinta: %s" % [night, won]
			eq(c.state.phase, &"won" if won else &"lost", label)
			eq(_bytes(night > 0), before, label)
			eq(store.history(), [], label + ": non è ancora finita")
			eq(Campaign.is_won(store.profile(), 1), false, label)
			c = RunController.new(SaveStore.new(temp_dir()))
			eq(c.resume(night > 0), true, label)
			eq([c.state.is_last_round(), c.state.phase], [true, &"combat"], label)
			_fake_end(c, won)
			var profile := store.profile()
			eq(store.load_run(night > 0), {}, label)
			eq(store.history().size(), 1 if night == 0 else 0, label)
			eq(Achievements.is_done(profile, &"alba"), won and night == 0, label)
			eq(Campaign.is_won(profile, 1), won and night == 1, label)
			eq(profile.campagna.sconfitte, {1: 1} if night == 1 and not won else {}, label)


## Rifacendo un round di notte già annotato, il controllo a metà combattimento non lo conta di nuovo: un obiettivo del
## bestiario non arriva in anticipo.
func test_replayed_round_gives_nothing_early() -> void:
	var trial := _fighting(null, 2)
	_play(trial)
	var kills: int = trial.combat.tally[&"naufrago"].kills
	ok(kills > 0)
	Db.override("regole.bestiario.uccisioni", 2 * kills)
	var store := DyingStore.new(temp_dir())
	var profile := store.profile()
	for id in Bestiary.ids():
		profile.bestiary[id] = {seen = 1, kills = 10 * kills, read = Bestiary.STUDIED}
	# Annotato il round ne manca una; contandolo due volte basterebbero.
	profile.bestiary[&"naufrago"].kills = kills - 1
	store.save_profile(profile)
	var c := _fighting(store, 2)
	_play(c)
	store.left = store.writes + 1
	c.finish_combat()
	store = DyingStore.new(temp_dir())
	eq(store.profile().bestiary[&"naufrago"].kills, 2 * kills - 1)
	c = RunController.new(store)
	eq(c.resume(true), true)
	eq([c.state.round, c.combat.tick], [1, 0], "il round si rifà")
	while not c.combat.finished:
		c.combat.step()
		c.check_achievements()
	eq(Achievements.is_done(store.profile(), &"non_avere_paura"), false)
	Db.reset()


## Dopo una sconfitta annotata a metà, una partita nuova con lo stesso seme è un'altra partita.
func test_same_seed_twice() -> void:
	var store := SaveStore.new(temp_dir())
	for i in 2:
		_fake_end(_at_last_round(store, 1), false)
	eq(store.profile().campagna.sconfitte, {1: 2})


## Ricominciare da capo una notte non conta come sconfitta, nemmeno a metà combattimento.
func test_starting_over_is_not_a_defeat() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _fighting(store, 1)
	c.start(5, 1)
	c.start(6, 2)
	eq(store.profile().campagna, EMPTY)


## Passare da un tipo di partita all'altro, con l'app che muore dopo ogni scrittura: l'altra resta com'era, e di
## quella che si ricomincia c'è la vecchia o la nuova, contata al massimo una volta.
func test_killed_while_switching() -> void:
	for campaign: bool in [false, true]:
		var counted := -1
		for left in 5:
			_empty_dir()
			var store := DyingStore.new(temp_dir())
			for night: int in [0, 2]:
				var fight := _fighting(store, night)
				_steps(fight, 300 if night == 0 else 400)
				fight.save_fight()
			var other := _bytes(not campaign)
			var c := RunController.new(store)
			eq(c.resume(not campaign), true)
			var own: Dictionary = RunController.new(store)._store.load_run(campaign)
			store.left = store.writes + left
			c.start(50, 2 if campaign else 0)
			var label := "campagna: %s, %d scritture" % [campaign, left]
			store = DyingStore.new(temp_dir())
			eq(_bytes(not campaign), other, label)
			var now := store.load_run(campaign)
			ok(now == own or now.seed == 50, label)
			eq(now.seed == 50, left >= 2, label)
			# Riaperta e ricominciata: il combattimento lasciato conta una volta sola.
			c = RunController.new(store)
			c.start(51, 2 if campaign else 0)
			var kills: int = _counts(store).values().reduce(func(sum: int, e: Dictionary) -> int: return sum + e.seen, 0)
			ok(kills > 0, label)
			if counted < 0:
				counted = kills
			eq(kills, counted, label)


# --- La 0.5.1 ---

## Il profilo di prima, con il segno dell'ultimo combattimento contato, vale per la partita libera.
func test_profile_of_the_0_5_1() -> void:
	var store := SaveStore.new(temp_dir())
	var counted := {seed = 17, round = 8, discovered = [&"larva"]}
	store.save_profile({bestiary = {&"larva": {seen = 1, kills = 1, read = 0}}, counted = counted, tutorial_seen = true})
	var profile := store.profile()
	eq([profile.counted, profile.counted_night, profile.campagna], [counted, {}, EMPTY])
	Bestiary.record(profile, {&"larva": {seen = 1, kills = 1}}, 17, 8)
	eq(profile.bestiary[&"larva"].kills, 1, "già contato")


## Riprendono come partite libere allo stesso passo, e finiscono come nella 0.5.1: la Veggente colpisce forte come allora,
## con quella di adesso ripartono allo stesso modo ma finiscono qualche passo dopo.
func test_runs_of_the_0_5_1_go_on() -> void:
	Db.override("personaggi.veggente.danno", 22)
	Db.override("regole.nemici.crescita_salute.libera", 0.09)
	Db.override("regole.mare.per_punto", 0.0)
	Db.override("regole.composizione.per_round.libera", 1.4)
	Db.override("personaggi.cerusico.danno", 20)
	var c := _resume_0_5_1("preparazione")
	eq([c.state.night, c.state.aid, c.state.phase, c.state.round], [0, false, &"prep", 8])
	eq([c.state.hp, c.state.oil, c.state.eyes, c.state.artifact], [175.0, 36, 46, &"lanterna_rossa"])
	eq(c.state.offered_artifacts, [&"catrame", &"cassa_di_sale"])
	c.choose_artifact(&"catrame")
	c.ignite()
	_play(c)
	eq([c.combat.won, c.combat.tick, c.state.hp, c.state.oil, c.state.eyes], [true, 847, 175.0, 54, 72])
	c = _resume_0_5_1("combattimento")
	eq([c.state.night, c.state.aid, c.state.phase, c.state.round, c.combat.tick], [0, false, &"combat", 9, 400])
	eq([c.state.hp, c.state.oil, c.state.eyes, c.state.artifact], [175.0, 39, 35, &"cassa_di_sale"])
	_play(c)
	eq([c.combat.won, c.combat.tick, c.state.hp, c.state.oil, c.state.eyes], [true, 803, 175.0, 48, 52])
	c.finish_combat()
	eq([c.state.phase, c.state.round, c.state.oil], [&"prep", 10, 75])
	near(c.state.stats.damage_by_char[&"becchino"], 2167.0, 0.01)
	near(c.state.stats.damage_by_char[&"cerusico"], 3592.45, 0.01)
	near(c.state.growth[&"becchino"], 0.33, 0.0001)
	var again := RunController.new(SaveStore.new(temp_dir()))
	eq(again.resume(), true)
	eq(again.state.to_dict(), c.state.to_dict())
	eq(again.resume(true), false, "nessuna notte in corso")
	Db.reset()


# --- Obiettivi e storico ---

## Vinta la notte 1 senza Mura e senza patti: gli obiettivi di chi vince una partita libera restano da prendere,
## anche riaprendo l'app. Quelli di combattimento no.
func test_nights_do_not_give_win_achievements() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(3, 1)
	c.choose_card(c.state.offered[0])
	eq(c.state.cards, [], "nessun patto")
	while c.state.phase != &"won":
		c.set_light(&"media")
		c.ignite()
		_fake_end(c, true)
	var profile := store.profile()
	eq(store.history(), [])
	Achievements.record_past(profile, store.history())
	ok(Achievements.is_done(profile, &"prima_campana"))
	for id in FREE_ONLY:
		eq(Achievements.is_done(profile, id), false, id)
	eq(profile.achievements.last_heroes, [])
	for id in Achievements.ids():
		var says_so := RegEx.create_from_string("partit[ae] liber[ae]").search(Db.text("obiettivi.%s.come" % id)) != null
		eq(says_so, id in FREE_ONLY, id)


func test_a_free_run_changes_nothing_in_the_campaign() -> void:
	var store := SaveStore.new(temp_dir())
	_fake_end(_fighting(store, 0), false)
	eq(store.history().size(), 1)
	eq(store.profile().campagna, EMPTY)


# --- Salvataggi impossibili ---

func test_impossible_nights() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(4, 2)
	c.choose_order(TEAM.slice(0, 2))
	c.choose_card(c.state.offered[0])
	var good := store.load_run(true)
	ok(not good.is_empty())
	var wrong := {
		night = [-1, 0, 1, 3, Nights.count() + 1, 2.0], round = [0, 11],
		char_order = [_names([&"becchino"]), _names([&"becchino", &"guardiano"]), TEAM],
		boss_order = [_names([&"banco", &"palombaro"]), _names([&"palombaro"]), Db.ids(&"boss").duplicate()],
		artifact = [&"campana"], seen_artifacts = [_names([&"campana"])],
	}
	for field: String in wrong:
		for value: Variant in wrong[field]:
			var data := good.duplicate(true)
			data[StringName(field)] = value
			_write_run(SaveStore.NIGHT_FILE, data)
			eq(store.load_run(true), {}, "%s = %s" % [field, value])
			ok(not store.last_error.is_empty(), "%s = %s" % [field, value])
	var offering := good.duplicate(true)
	offering.round = 3
	_write_run(SaveStore.NIGHT_FILE, offering)
	eq(store.load_run(true), offering)
	offering.offered_artifacts = _names([&"campana", &"razzo"])
	_write_run(SaveStore.NIGHT_FILE, offering)
	eq(store.load_run(true), {}, "in questa notte il mare non porta niente")
	eq(store.last_error, "offered_artifacts: valore impossibile")
	# Dove gli artefatti ci sono, gli stessi valori vanno bene.
	c.start(4, 3)
	c.choose_order(TEAM.slice(0, 2))
	c.choose_card(c.state.offered[0])
	offering = store.load_run(true)
	offering.merge({round = 3, offered_artifacts = _names([&"campana", &"razzo"]), artifact = &"catrame",
			seen_artifacts = _names([&"catrame"])}, true)
	store.save_run(offering)
	eq(store.load_run(true), offering, store.last_error)


## Ogni file ha il suo tipo di partita: ripresa da quello sbagliato, poi si salverebbe nell'altro.
func test_a_run_in_the_wrong_file() -> void:
	var store := SaveStore.new(temp_dir())
	_write_run(SaveStore.RUN_FILE, RunState.new_run(1, 1).to_dict())
	_write_run(SaveStore.NIGHT_FILE, RunState.new_run(1).to_dict())
	for campaign: bool in [false, true]:
		eq(store.load_run(campaign), {})
		eq(store.last_error, "è di un altro tipo")
	store.clear_run()
	eq(store.load_run(), {})
	eq(store.last_error, "", "parla dell'ultima lettura")


# --- Attrezzi ---

func _win(profile: Dictionary, night: int, aid := false) -> void:
	Campaign.record_end(profile, _ended(night, &"won", aid))


func _lose(profile: Dictionary, night: int) -> void:
	Campaign.record_end(profile, _ended(night, &"lost"))


func _ended(night: int, phase: StringName, aid := false) -> RunState:
	_next_seed += 1
	var s := RunState.new_run(_next_seed, night, aid)
	s.phase = phase
	return s


## Un combattimento appena acceso, al round 1. Notti diverse hanno semi diversi.
func _fighting(store: SaveStore, night: int) -> RunController:
	var c := RunController.new(store)
	c.start(4 + night, night)
	c.choose_order(TEAM.slice(0, Nights.places(night)))
	c.choose_card(c.state.offered[0])
	eq(c.ignite(), true)
	return c


## L'ultimo round, acceso e salvato: quelli prima sono vinti senza giocarli.
func _at_last_round(store: SaveStore, night: int) -> RunController:
	var c := _fighting(store, night)
	while not c.state.is_last_round():
		_fake_end(c, true)
		if c.state.phase == &"card":
			c.choose_card(c.state.offered[0])
		c.choose_artifact(&"")
		eq(c.ignite(), true)
	return c


## Chiude il combattimento senza giocarlo. Con `store`, da qui restano `left` scritture prima che l'app muoia.
func _fake_end(c: RunController, won: bool, store: DyingStore = null, left := 0) -> void:
	c.combat.finished = true
	c.combat.won = won
	if not won:
		c.state.hp = 0.0
	if store != null:
		store.left = store.writes + left
	eq(c.finish_combat(), true)


func _steps(c: RunController, count: int) -> void:
	for i in count:
		c.combat.step()
	ok(not c.combat.finished, "a metà")


func _play(c: RunController) -> void:
	while not c.combat.finished:
		c.combat.step()


func _resume_0_5_1(name: String) -> RunController:
	FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE) \
			.store_buffer(FileAccess.get_file_as_bytes(SAVES_0_5_1 % name))
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	eq(c.resume(), true, "%s: %s" % [name, store.last_error])
	return c


## Quante di ogni creatura ci sono nel profilo, senza i livelli già letti.
func _counts(store: SaveStore) -> Dictionary:
	var result: Dictionary = store.profile().bestiary
	for entry: Dictionary in result.values():
		entry.erase("read")
	return result


func _add(counts: Dictionary, tally: Dictionary) -> void:
	for id: StringName in tally:
		var entry: Dictionary = counts.get_or_add(id, {seen = 0, kills = 0})
		entry.seen += tally[id].seen
		entry.kills += tally[id].kills


func _bytes(campaign: bool) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(temp_dir().path_join(SaveStore.NIGHT_FILE if campaign else SaveStore.RUN_FILE))


func _write_run(file: String, data: Dictionary) -> void:
	FileAccess.open(temp_dir().path_join(file), FileAccess.WRITE).store_var({version = SaveStore.VERSIONS[file], data = data})


func _empty_dir() -> void:
	for file in DirAccess.get_files_at(temp_dir()):
		DirAccess.remove_absolute(temp_dir().path_join(file))


func _names(ids: Array) -> Array[StringName]:
	return Array(ids, TYPE_STRING_NAME, &"", null)
