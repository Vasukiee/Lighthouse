extends TestCase
## I valori attesi sono quelli della spec, sezioni 3-7.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const BIG_SEED := 0x7123456789ABCDEF


func test_blocks() -> void:
	var s := _state(1)
	var expected := {1: 0, 5: 0, 6: 1, 10: 1, 11: 2, 15: 2}
	for number: int in expected:
		s.round = number
		eq(s.active(), ORDER[expected[number]], "round %d" % number)
	eq(s.supports(), [&"becchino", &"veggente"])
	s.round = 6
	eq(s.supports(), [&"becchino", &"guardiano"])


func test_no_active_before_order() -> void:
	var s := RunState.new_run(7)
	eq(s.active(), &"")
	eq(s.supports().size(), 0)


func test_start() -> void:
	var s := RunState.new_run(7)
	eq(s.seed, 7)
	eq(s.round, 1)
	eq(s.phase, &"order")
	near(s.hp, 70.0)
	eq(s.oil, 20)
	eq(s.light_mode, &"larga")
	near(s.light, 8.0)
	eq(s.upgrades, {&"mura": 0, &"riparazione": 0, &"lente": 0, &"sale": 0, &"riserva": 0})
	eq(s.growth, {&"becchino": 0.0, &"veggente": 0.0, &"guardiano": 0.0, &"cerusico": 0.0, &"pescatore": 0.0, &"cieco": 0.0})
	eq(s.boss_order.size(), 3)
	ok(s.boss_order in RunState.boss_orders(), str(s.boss_order))


func test_max_hp() -> void:
	var s := _state(1)
	s.upgrades[&"mura"] = 2
	near(s.max_hp(), 140.0)
	s.cards.append(&"vetro_incrinato")
	near(s.max_hp(), 98.0)


func test_light() -> void:
	# modo: raggio senza Lente, raggio con Lente 5, forza
	var expected := {&"stretta": [4.0, 4.0, 2.0], &"media": [6.0, 6.0, 1.5], &"larga": [8.0, 10.0, 1.0]}
	eq(Db.LIGHT_MODES, expected.keys())
	var s := _state(11)
	for mode: StringName in expected:
		s.light_mode = mode
		for level: int in [0, 5]:
			s.upgrades[&"lente"] = level
			var label := "%s, Lente %d" % [mode, level]
			near(s.light_radius(mode), expected[mode][1 if level == 5 else 0], 0.001, label)
			near(s.light, s.light_radius(mode), 0.0, label)
			near(s.light_strength(), expected[mode][2], 0.001, label)


func test_upgrade_cost() -> void:
	var s := _state(1)
	var costs: Array[int] = []
	for level in 6:
		s.upgrades[&"riserva"] = level
		costs.append(s.upgrade_cost(&"riserva"))
	eq(costs, [15, 25, 35, 45, 55, -1])
	eq(s.upgrade_cost(&"mura"), 20)


## Ciò che torna quando l'eroe esce: i prezzi di tutti i livelli che ha.
func test_eyes_spent_on_the_hero() -> void:
	var s := _state(1)
	eq(s.hero_upgrades_value(), 0)
	s.hero_upgrades[&"pala_affilata"] = 1
	eq(s.hero_upgrades_value(), 20)
	s.hero_upgrades[&"pala_affilata"] = 3
	eq(s.hero_upgrades_value(), 160)
	s.hero_upgrades[&"fossa_profonda"] = 2
	s.hero_upgrades[&"anime_inquiete"] = 1
	eq(s.hero_upgrades_value(), 250)


func test_level_bonus() -> void:
	near(_state(1).level_bonus(), 0.0)
	near(_state(15).level_bonus(), 0.28)


func test_passive_power() -> void:
	var s := _state(1)
	near(s.passive_power(&"veggente"), 1.0)
	s.growth[&"veggente"] = 1.0
	near(s.passive_power(&"veggente"), 1.5)
	near(s.passive_power(&"guardiano"), 1.0)
	s.cards.append(&"voci_nella_nebbia")
	near(s.passive_power(&"veggente"), 3.0)


func test_has_card() -> void:
	var s := _state(1)
	eq(s.has_card(&"debito"), false)
	s.cards.append(&"debito")
	s.char_card = &"doppia_pala"
	eq(s.has_card(&"debito"), true)
	eq(s.has_card(&"doppia_pala"), true)


func test_synergy_needs_active_member() -> void:
	var s := _state(1)
	eq(s.synergy_on(&"epitaffio"), false, "non posseduta")
	s.cards.append(&"epitaffio")
	eq(s.synergy_on(&"epitaffio"), true, "becchino attivo")
	s.round = 6
	eq(s.synergy_on(&"epitaffio"), true, "veggente attiva")
	s.round = 11
	eq(s.synergy_on(&"epitaffio"), true, "guardiano attivo, e i due aiutano")
	s.light_mode = &"media"
	eq(s.synergy_on(&"epitaffio"), false, "guardiano attivo, e il Marchio è spento")


## Con il terzo che combatte serve che aiutino tutti e due. Tre carte potenziano i colpi di chi dei due combatte: lì
## restano spente.
func test_synergy_with_the_third_fighting() -> void:
	const FIGHTERS_ONLY: Array[StringName] = [&"faro_puntato", &"occhio_nel_buio", &"marea_calma", &"prima_del_raggio"]
	for card in _synergies():
		var members: Array = Db.card(card).di
		for third in Db.ids(&"personaggi"):
			if third in members:
				continue
			for place in 3:
				var s := RunState.new_run(7)
				s.char_order.assign(members)
				s.char_order.insert(place, third)
				s.round = 1 + 5 * place
				for mode in Db.LIGHT_MODES:
					s.light_mode = mode
					s.cards.clear()
					eq(s.synergy_on(card), false, "%s non posseduta" % card)
					s.cards.append(card)
					var both := members.all(func(id: StringName) -> bool: return Db.character(id).fascia in Bands.lit_in(mode) + [Bands.DARK])
					eq(s.synergy_on(card), both and card not in FIGHTERS_ONLY, "%s, %s, %s" % [card, third, mode])


## Con due eroi soli combatte sempre uno dei due: la luce non conta.
func test_synergy_in_a_pair_ignores_the_light() -> void:
	for card in _synergies():
		var s := RunState.new_run(7)
		s.char_order.assign(Db.card(card).di)
		s.cards.append(card)
		for number: int in [1, 6]:
			s.round = number
			for mode in Db.LIGHT_MODES:
				s.light_mode = mode
				var works: bool = Db.card(card).get("solo_con", s.active()) == s.active()
				eq(s.synergy_on(card), works, "%s, round %d, %s" % [card, number, mode])


func _synergies() -> Array[StringName]:
	return Db.ids(&"carte").filter(func(id: StringName) -> bool: return Db.card(id).tipo == &"sincronia")


func test_rng() -> void:
	var s := _state(3)
	eq(s.rng("carte").seed, hash([5, 3, "carte"]))
	eq(s.rng("carte").randi(), s.rng("carte").randi(), "stesso scopo")
	ok(s.rng("carte").randi() != s.rng("nemici").randi(), "scopo diverso")
	var first := s.rng("carte").randi()
	s.round = 4
	ok(s.rng("carte").randi() != first, "round diverso")


func test_roundtrip() -> void:
	var s := _full_state()
	# Il passaggio in byte è quello dei salvataggi (store_var).
	var saved: Dictionary = bytes_to_var(var_to_bytes(s.to_dict()))
	var copy := RunState.from_dict(saved)
	var fields := _fields(s)
	eq(fields.size(), 35)
	for field in fields:
		eq(copy.get(field), s.get(field), field)
		ok(s.get(field) != RunState.new().get(field), "%s ha ancora il valore iniziale" % field)
	eq(copy.seed, BIG_SEED)


func test_dict_is_independent() -> void:
	var s := _full_state()
	var saved := s.to_dict()
	var copy := RunState.from_dict(saved)
	for state: RunState in [s, copy]:
		state.cards.clear()
		state.upgrades[&"mura"] = 5
		state.stats.kill_times[1].append(9.0)
	eq(saved.cards, [&"epitaffio", &"debito"])
	eq(saved.upgrades[&"mura"], 2)
	eq(saved.stats.kill_times[1], [1.5, 2.0])


func test_boss_order_varies() -> void:
	var seen := {}
	for number in 800:
		seen[RunState.new_run(number).boss_order] = true
	eq(seen.size(), 48)
	eq(RunState.new_run(9).boss_order, RunState.new_run(9).boss_order)


func _state(number: int) -> RunState:
	var s := RunState.new_run(5)
	s.char_order = ORDER.duplicate()
	s.round = number
	return s


## Una partita in cui ogni campo è diverso dal valore iniziale.
func _full_state() -> RunState:
	var s := RunState.new_run(BIG_SEED)
	s.night = 6
	s.sea = {seen = 2, counts = false}
	s.vigil = {nemesis = &"lungo", theme = 2, order = [&"scucito", &"lungo"] as Array[StringName], place = 1}
	s.aid = true
	s.phase = &"combat"
	s.char_order = ORDER.duplicate()
	s.lights_used = [&"larga", &"stretta"]
	s.round = 7
	s.hp = 63.5
	s.oil = 41
	s.nemeses = {rolls = [0.5, 0.2, 0.9], bosses = 3, rematch = [&"lungo"], beaten = [&"scucito"], round = 5, artifact_used = true}
	s.upgrades[&"mura"] = 2
	s.growth[&"becchino"] = 0.35
	s.eyes = 23
	s.eyes_back = 20
	s.hero_upgrades[&"memoria"] = 2
	s.standing_order = {kind = &"direction", angle = 1.5}
	s.hook_by_hand = true
	s.cards.assign([&"epitaffio", &"debito"])
	s.char_card = &"presagio"
	s.seen_cards.assign([&"epitaffio", &"debito", &"presagio"])
	s.offered.assign([&"presagio", &"faro_puntato", &"olio_nero"])
	s.artifact = &"campana"
	s.offered_artifacts.assign([&"razzo", &"catrame"])
	s.seen_artifacts.assign([&"campana", &"conchiglia"])
	s.map = {heavy = true, heavies = [1, 4] as Array[int], known = [&"falena"] as Array[StringName], opened = {3: 1}}
	s.unlocked.assign([&"falo"])
	s.redrawn = true
	s.duel = &"risepolto"
	s.debt_rounds = 3
	s.closed_eyes_kills = 2
	s.light_mode = &"media"
	s.stats.damage_by_char[&"becchino"] = 120.0
	s.stats.damage_to_tower_by_enemy[&"naufrago"] = 12.0
	s.stats.kill_times[1] = [1.5, 2.0]
	s.stats.upgrades_bought.append(&"mura")
	s.stats.cards_taken.append(&"epitaffio")
	return s


func _fields(s: RunState) -> Array[String]:
	var names: Array[String] = []
	for property in s.get_property_list():
		# "light" si ricava dal modo e dalla Lente: non si salva.
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.name != "light":
			names.append(property.name)
	return names
