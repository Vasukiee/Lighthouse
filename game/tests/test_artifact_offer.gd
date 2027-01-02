extends TestCase
## Quando il mare porta gli artefatti, cosa si può fare finché non si sceglie, e i salvataggi. Gli effetti
## stanno in test_artifacts.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const ROUNDS: Array[int] = [3, 8, 13]
## Partite scritte dalla 0.4, con seme 21: nella preparazione del round 3, e a metà del round 7 con un ordine
## e due acquisti dopo "Accendi".
const SAVES_0_4 := "res://tests/salvataggi/versione_2_0.4_%s.dat"
const SAVES_0_3 := "res://tests/salvataggi/versione_2_%s.dat"


func test_offered_three_times() -> void:
	for number_seed in 20:
		var c := _start(number_seed)
		var seen: Array[StringName] = []
		for number in range(1, 16):
			if c.state.phase == &"card":
				c.choose_card(c.state.offered[0])
			var offered := c.state.offered_artifacts.duplicate()
			eq(offered.size(), 2 if number in ROUNDS else 0, "round %d" % number)
			for id in offered:
				ok(id in Db.ids(&"artefatti") and id != c.state.artifact, id)
				eq(id in seen, false, "%s: mai due volte" % id)
				seen.append(id)
			if not offered.is_empty():
				eq(c.choose_artifact(offered[number % 2]), true)
				eq(c.state.artifact, offered[number % 2], "sostituisce quello di prima")
				eq(c.state.offered_artifacts, [] as Array[StringName])
			_win_round(c)
		eq(c.state.phase, &"won")
		eq(seen.size(), 6)


## La Conchiglia ripete solo Mani e Risacca: se chi aiuta adesso non le ha non arriva, nemmeno tra quelli già
## visti. Con i primi tre eroi uno dei due c'è sempre, e le loro offerte restano quelle.
func test_conchiglia_only_if_it_can_repeat() -> void:
	for team: Array[StringName] in Nights.teams(0):
		var active: StringName = team[0]
		var helpers := team.slice(1)
		if helpers[0] < helpers[1]:
			var offered := 0
			for number_seed in 40:
				var s := RunState.new_run(number_seed)
				s.char_order.assign([active] + helpers)
				s.round = 3
				if number_seed >= 20:
					s.seen_artifacts.assign(Db.ids(&"artefatti"))
				Artifacts.offer(s)
				eq(s.offered_artifacts.size(), 2)
				offered += s.offered_artifacts.count(&"conchiglia")
			eq(offered > 0, [&"becchino", &"guardiano", &"pescatore"].any(func(id: StringName) -> bool: return id in helpers), str([active, helpers]))


## Se i nuovi non bastano tornano quelli già visti, mai quello che si ha.
func test_offer_when_all_were_seen() -> void:
	var s := RunState.new_run(1)
	s.char_order = ORDER
	s.round = 13
	s.artifact = &"campana"
	s.seen_artifacts.assign(Db.ids(&"artefatti").filter(func(id: StringName) -> bool: return id != &"razzo"))
	Artifacts.offer(s)
	eq(s.offered_artifacts.size(), 2)
	eq(s.offered_artifacts[0], &"razzo")
	ok(s.offered_artifacts[1] != &"campana")
	ok(s.offered_artifacts[1] != &"razzo")


func test_offers_depend_on_the_seed() -> void:
	var different := {}
	for number_seed in 30:
		var c := _to_offer(number_seed)
		eq(_to_offer(number_seed).state.offered_artifacts, c.state.offered_artifacts)
		different[c.state.offered_artifacts] = true
	ok(different.size() > 10, "%d coppie diverse" % different.size())


## Nemici, boss e carte di un seme sono gli stessi con e senza artefatti, e lo stesso chi li prende.
func test_the_rest_of_the_seed_does_not_change() -> void:
	for number_seed in 10:
		var runs := []
		for mode: String in ["senza", "prende", "rifiuta"]:
			if mode == "senza":
				Db.override("regole.artefatti.proposte", 0)
			var c := _start(number_seed)
			var log := [c.state.boss_order]
			while c.state.phase != &"won":
				if c.state.phase == &"card":
					log.append(c.state.offered.duplicate())
					c.choose_card(c.state.offered[1])
				if not c.state.offered_artifacts.is_empty():
					c.choose_artifact(c.state.offered_artifacts[0] if mode == "prende" else &"")
				c.ignite()
				log.append(RoundGen.generate(c.state))
				log.append(c.combat._queue.duplicate(true))
				_win(c)
			runs.append(log)
			Db.reset()
		eq(runs[1], runs[0], "seme %d" % number_seed)
		eq(runs[2], runs[0], "seme %d" % number_seed)


func test_nothing_else_before_choosing() -> void:
	var c := _to_offer(4)
	c.state.oil = 500
	c.state.eyes = 500
	var before := c.state.to_dict()
	eq([c.ignite(), c.set_light(&"stretta"), c.buy(&"mura", 0), c.buy(&"pala_affilata", 0), c.use_artifact(),
			c.choose_card(&"debito"), c.finish_combat()], [false, false, false, false, false, false, false])
	eq(c.choose_artifact(&"asso"), false)
	var other: StringName = Db.ids(&"artefatti").filter(func(id: StringName) -> bool: return id not in c.state.offered_artifacts)[0]
	eq(c.choose_artifact(other), false, "non è tra quelli proposti")
	eq(c.state.to_dict(), before)
	eq(c.choose_artifact(c.state.offered_artifacts[0]), true)
	eq([c.set_light(&"stretta"), c.buy(&"mura", 0), c.ignite()], [true, true, true])


func test_double_tap_and_refusal() -> void:
	var c := _to_offer(4)
	var pair := c.state.offered_artifacts.duplicate()
	eq(c.choose_artifact(pair[0]), true)
	eq([c.choose_artifact(pair[0]), c.choose_artifact(pair[1]), c.choose_artifact(&"")], [false, false, false])
	eq(c.state.artifact, pair[0])
	c = _to_offer(4)
	eq(c.choose_artifact(&""), true)
	eq([c.state.artifact, c.state.seen_artifacts], [&"", pair], "rifiutati, tornano solo se mancano i nuovi")
	eq(c.choose_artifact(&""), false)


## Tenere il proprio lo lascia dov'è.
func test_keeping_the_old_one() -> void:
	var c := _to_offer(4)
	var first := c.state.offered_artifacts[0]
	c.choose_artifact(first)
	while c.state.offered_artifacts.is_empty():
		if c.state.phase == &"card":
			c.choose_card(c.state.offered[0])
		_win_round(c)
	eq(c.state.round, 8)
	eq(c.choose_artifact(&""), true)
	eq(c.state.artifact, first)


## Chi non ne ha nessuno e li lascia tutti riceve salute, mai oltre la massima, o olio se sulla barra il faro è pieno.
func test_leaving_them_all() -> void:
	var amounts: Dictionary = Db.rules().artefatti.lascia
	for i in ROUNDS.size():
		for missing: float in [60.0, 12.0, 1.0, 0.4, 0.0]:
			var s := _at_offer(ROUNDS[i])
			# Il suo prezzo è la salute di fine round, non questa.
			s.cards.append(&"olio_nero")
			s.hp = s.max_hp() - missing
			var label := "round %d, mancano %s" % [ROUNDS[i], missing]
			var heals := missing >= 1.0
			eq(Artifacts.left_gift(s), {loot = &"salute" if heals else &"olio", amount = amounts.salute[i] if heals else amounts.olio[i]}, label)
			eq(Artifacts.take(s, &""), true)
			near(s.hp, s.max_hp() - (maxf(0.0, missing - amounts.salute[i]) if heals else missing), 0.001, label)
			eq([s.oil, s.artifact], [20 if heals else 20 + amounts.olio[i], &""], label)
			eq(Artifacts.left_gift(s), {}, "una volta sola")


## Chi ne ha già uno e lo tiene, o ne prende uno, non riceve niente.
func test_no_gift_with_an_artifact() -> void:
	for owned: StringName in [&"", &"catrame"]:
		for missing: float in [0.0, 50.0]:
			for takes: bool in [false, true]:
				if owned == &"" and not takes:
					continue
				var s := _at_offer(8, owned)
				s.hp = s.max_hp() - missing
				eq(Artifacts.left_gift(s).is_empty(), owned != &"")
				eq(Artifacts.take(s, s.offered_artifacts[0] if takes else &""), true)
				eq([s.hp, s.oil], [s.max_hp() - missing, 20])


## Vale ovunque il mare porti qualcosa: partita libera, campagna, mappe ed Esperto.
func test_the_gift_is_everywhere() -> void:
	for night: int in [0, 4, 101, 102, 103, 204]:
		var s := RunState.new_run(4, night)
		s.char_order.assign(Nights.teams(night)[0])
		s.artifact = &""
		s.round = 3
		Artifacts.offer(s)
		eq(s.offered_artifacts.is_empty(), false, "notte %d" % night)
		var oil := s.oil
		s.hp = s.max_hp()
		Artifacts.take(s, &"")
		eq(s.oil - oil, Db.rules().artefatti.lascia.olio[0], "notte %d" % night)


## Si salva con la scelta, e riprendendo non arriva di nuovo.
func test_the_gift_arrives_once() -> void:
	for missing: float in [0.0, 40.0]:
		var c := _to_offer(4, SaveStore.new(temp_dir()))
		c.state.hp = c.state.max_hp() - missing
		var before := [c.state.hp, c.state.oil]
		eq(c.choose_artifact(&""), true)
		ok([c.state.hp, c.state.oil] != before)
		for i in 2:
			var again := RunController.new(SaveStore.new(temp_dir()))
			eq(again.resume(), true)
			eq(again.state.to_dict(), c.state.to_dict())
			eq(again.choose_artifact(&""), false)


func test_resume_on_the_offer() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _to_offer(4, store)
	for i in 2:
		var again := RunController.new(SaveStore.new(temp_dir()))
		eq(again.resume(), true)
		eq(again.state.to_dict(), c.state.to_dict())
		eq(again.state.offered_artifacts.size(), 2)
	c.choose_artifact(c.state.offered_artifacts[1])
	var after := RunController.new(SaveStore.new(temp_dir()))
	eq(after.resume(), true)
	eq(after.state.to_dict(), c.state.to_dict())


## Usato a mano, si salva subito e riprendendo il combattimento è identico, da qualunque punto.
func test_resume_after_using_it() -> void:
	for id in Db.ids(&"artefatti"):
		var store := SaveStore.new(temp_dir())
		var c := _fighting(id, store)
		while not c.combat.finished and not c.use_artifact():
			c.combat.step()
		eq(c.combat.artifact_used, true, id)
		eq(store.load_run().fight.purchases, [{tick = c.combat.tick, kind = &"artifact"}], "%s: già salvato" % id)
		for wait: int in [0, 1, 37, 90]:
			for i in wait:
				c.combat.step()
			eq(c.combat.finished, false)
			c.save_fight()
			var again := RunController.new(SaveStore.new(temp_dir()))
			eq(again.resume(), true, "%s: %s" % [id, store.last_error])
			eq(_picture(again), _picture(c), "%s dopo %d passi" % [id, wait])
			_play(again)
			var whole := RunController.new()
			eq(whole.restore(store.load_run()), true)
			_play(whole)
			eq(_picture(again), _picture(whole), id)


## Quello automatico non si salva: si rifà da solo, nello stesso passo.
func test_resume_after_the_automatic_use() -> void:
	# Serve un round in cui il faro arriva in pericolo ma resta in piedi.
	Db.override("regole.mare.per_punto", 0.0)
	var store := SaveStore.new(temp_dir())
	var c := _fighting(&"catrame", store)
	while not c.combat.finished and not c.combat.artifact_used:
		c.combat.step()
	eq(c.combat.artifact_used, true, "il faro è arrivato in pericolo")
	eq(c.combat.finished, false)
	c.save_fight()
	eq(store.load_run().fight.purchases, [])
	var again := RunController.new(SaveStore.new(temp_dir()))
	eq(again.resume(), true)
	eq(_picture(again), _picture(c))
	eq(c.use_artifact(), false)
	_play(again)
	_play(c)
	eq(_picture(again), _picture(c))
	Db.reset()


## Lo stesso esito a ogni velocità e con fotogrammi di ogni durata.
func test_same_fight_at_every_speed() -> void:
	for id in Db.ids(&"artefatti"):
		var results := []
		for speed in Ticker.SPEEDS:
			for frame: float in [1.0 / 60.0, 0.05, 0.25]:
				var c := _fighting(id)
				var ticker := Ticker.new()
				ticker.speed = speed
				while not c.combat.finished:
					ticker.advance(c.combat, frame)
				results.append(_picture(c))
		for result: Array in results:
			eq(result, results[0], id)


## Chi non ne prende mai gioca le stesse partite di prima: i combattimenti sono quelli senza artefatti.
func test_without_one_the_fight_is_the_same() -> void:
	var pictures := []
	for share: float in [0.0, 1.0]:
		Db.override("regole.artefatti.sotto_salute", share)
		var c := _fighting(&"")
		_play(c)
		pictures.append(_picture(c))
	Db.reset()
	eq(pictures[0], pictures[1])


func test_use_is_an_action_of_the_fight() -> void:
	var c := _to_offer(4)
	c.choose_artifact(c.state.offered_artifacts[0])
	eq(c.use_artifact(), false, "in preparazione no")
	c.state.artifact = &"catrame"
	c.state.hp = 40.0
	c.ignite()
	eq(c.use_artifact(), true)
	eq(c.use_artifact(), false, "un doppio tocco vale una volta")
	near(c.state.hp, 60.0)
	c = _to_offer(4)
	c.choose_artifact(&"")
	c.state.artifact = &"catrame"
	c.state.hp = 40.0
	c.ignite()
	c.combat.finished = true
	eq(c.use_artifact(), false, "a round finito no")


## Una partita della 0.4 al round 3 in preparazione l'ha già passato: ne riceve al prossimo dei tre round.
func test_runs_of_the_0_4_go_on() -> void:
	# Le ondate con cui la partita è stata salvata: con quelle di adesso ripartirebbe da "Accendi".
	Db.override("regole.nemici.crescita_salute.libera", 0.105)
	Db.override("regole.mare.per_punto", 0.0)
	Db.override("regole.composizione.per_round.libera", 1.4)
	Db.override("personaggi.veggente.danno", 19)
	var c := _resume_file(SAVES_0_4 % "preparazione")
	eq([c.state.round, c.state.phase, c.state.artifact, c.state.offered_artifacts], [3, &"prep", &"", [] as Array[StringName]])
	eq([c.state.hp, c.state.max_hp()], [80.0, 70.0], "il massimo di allora: lo tiene fino a fine round")
	eq(c.ignite(), true)
	c = _resume_file(SAVES_0_4 % "combattimento")
	eq([c.state.round, c.combat.tick, c.state.hp, c.state.eyes, c.state.oil], [7, 390, 32.0, 35, 14])
	_play(c)
	eq([c.combat.won, c.combat.tick, c.state.hp], [true, 729, 32.0], "qui finisce come nella 0.4")
	c.finish_combat()
	eq([c.state.round, c.state.offered_artifacts.size()], [8, 2])
	var again := RunController.new(SaveStore.new(temp_dir()))
	eq(again.resume(), true)
	eq(again.state.to_dict(), c.state.to_dict())
	Db.reset()


func test_runs_of_the_0_3_go_on() -> void:
	var c := _resume_file(SAVES_0_3 % "carta")
	c.choose_card(c.state.offered[0])
	eq([c.state.round, c.state.offered_artifacts.size()], [11, 0])
	c.state.hp = 100.0
	_win_round(c)
	_win_round(c)
	eq([c.state.round, c.state.offered_artifacts.size()], [13, 2])
	c = _resume_file(SAVES_0_3 % "combattimento")
	eq([c.state.phase, c.combat.artifact_used, c.use_artifact()], [&"combat", false, false])


func test_impossible_values() -> void:
	var c := _to_offer(4)
	var good := c.state.to_dict()
	var pair := c.state.offered_artifacts.duplicate()
	var allowed := {
		artifact = [&"", _other(pair)], offered_artifacts = [_names([]), _names([pair[1], pair[0]])],
		seen_artifacts = [_names([]), _names([pair[0]]), Db.ids(&"artefatti").duplicate()],
	}
	var rejected := {
		artifact = [&"asso", "campana", 3, pair[0]],
		offered_artifacts = [_names([pair[0]]), _names(pair + [_other(pair)]), _names([&"asso", pair[0]]), _names([pair[0], pair[0]]), [pair[0], pair[1]], 5],
		seen_artifacts = [_names([&"asso"]), _names([pair[0], pair[0]]), [], &"campana"],
	}
	for cases: Dictionary in [allowed, rejected]:
		for field: String in cases:
			for value: Variant in cases[field]:
				var data := good.duplicate(true)
				data[StringName(field)] = value
				_check_load(data, cases == allowed, "%s = %s" % [field, value])
	for phase: StringName in [&"card", &"combat"]:
		var data := good.duplicate(true)
		data.phase = phase
		data.offered = _names([&"debito"])
		_check_load(data, false, "un'offerta in fase %s" % phase)
	var wrong_round := good.duplicate(true)
	wrong_round.round = 4
	_check_load(wrong_round, false, "un'offerta al round 4")


## Usi che nessuno può aver fatto: senza artefatto, due volte, o scritti male.
func test_impossible_uses() -> void:
	var use := {tick = 5, kind = &"artifact"}
	for case: Array in [
		[&"catrame", [use], true], [&"", [use], false], [&"catrame", [use, use], false],
		[&"catrame", [use, {tick = 90, kind = &"artifact"}], false], [&"catrame", [use.merged({x = 1.0})], false],
		[&"catrame", [{tick = 5, kind = "artifact"}], false], [&"catrame", [{tick = 5, kind = 7}], false],
		[&"campana", [use], true],
	]:
		var data := _at_ignite(case[0])
		data.fight = {tick = 100, purchases = case[1]}
		_check_load(data, case[2], str(case))


func _check_load(data: Dictionary, possible: bool, label: String) -> void:
	var store := SaveStore.new(temp_dir())
	store.save_run(data)
	eq(store.load_run().is_empty(), not possible, label)
	eq(store.last_error.is_empty(), possible, label)


func _resume_file(path: String) -> RunController:
	var file := FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE)
	file.store_buffer(FileAccess.get_file_as_bytes(path))
	file.close()
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	eq(c.resume(), true, store.last_error)
	return c


## Round 10 con un faro che arriva in pericolo: ogni artefatto prima o poi serve, e il combattimento finisce.
func _fighting(id: StringName, store: SaveStore = null) -> RunController:
	var c := RunController.new(store)
	eq(c.restore(_at_ignite(id)), true)
	return c


func _at_ignite(id: StringName) -> Dictionary:
	var s := RunState.new_run(4)
	s.char_order = ORDER.duplicate()
	s.round = 10
	s.phase = &"combat"
	# Con la Larga l'Ampolla non servirebbe.
	s.light_mode = &"larga" if id != &"ampolla" else &"media"
	s.upgrades[&"mura"] = 3
	s.hp = 90.0
	s.artifact = id
	s.unlocked = Maps.prizes().filter(func(prize: StringName) -> bool: return prize == id)
	return s.to_dict()


## Ciò che si confronta tra due partite.
func _picture(c: RunController) -> Array:
	var enemies := c.combat.enemies.map(func(e: Enemy) -> Array:
		return [e.uid, e.r, e.angle, e.hp, e.stun_t, e.push_left_m, e.slow, e.marked, e.bands_entered])
	return [c.combat.tick, c.combat.won, c.combat.artifact_used, c.combat.artifact_ticks, enemies, c.state.to_dict()]


func _start(number_seed: int, store: SaveStore = null) -> RunController:
	var c := RunController.new(store)
	c.start(number_seed)
	c.choose_order(ORDER)
	return c


## Lo stato di una partita libera a un'offerta, con un po' di Mura.
func _at_offer(number: int, owned := &"") -> RunState:
	var s := RunState.new_run(4)
	s.char_order = ORDER.duplicate()
	s.round = number
	s.phase = &"prep"
	s.upgrades[&"mura"] = 3
	s.artifact = owned
	Artifacts.offer(s)
	return s


## Una partita alla prima offerta.
func _to_offer(number_seed: int, store: SaveStore = null) -> RunController:
	var c := _start(number_seed, store)
	c.choose_card(c.state.offered[0])
	_win_round(c)
	_win_round(c)
	eq([c.state.round, c.state.phase], [3, &"prep"])
	return c


func _win_round(c: RunController) -> void:
	eq(c.ignite(), true)
	_win(c)


func _win(c: RunController) -> void:
	c.combat.finished = true
	c.combat.won = true
	eq(c.finish_combat(), true)


func _play(c: RunController) -> void:
	while not c.combat.finished:
		c.combat.step()


func _other(ids: Array[StringName]) -> StringName:
	return Db.ids(&"artefatti").filter(func(id: StringName) -> bool: return id not in ids)[0]


func _names(ids: Array) -> Array[StringName]:
	return Array(ids, TYPE_STRING_NAME, &"", null)
