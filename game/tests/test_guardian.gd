extends BandsCase
## Il Guardiano: chi sceglie, Lama di luce e la larghezza del raggio. Spec delle fasce, sezioni 3-5.


## Prima chi minaccia il faro, poi il Bordo, dove colpisce meglio.
func test_the_heart_comes_first() -> void:
	for mode: StringName in [&"media", &"larga"]:
		var c := _combat(&"guardiano", mode)
		var edge := _dummy(c, c.light - 0.5, 0.0)
		c.step()
		eq(c.attacks.targets()[0], edge, "nessuno nel Cuore")
		var close := _dummy(c, 3.5, 2.0)
		var closest := _dummy(c, 0.5, 4.0)
		c.step()
		eq(c.attacks.targets()[0], closest, mode)
		_kill(c, closest)
		eq(c.attacks.targets()[0], close, mode)
		_kill(c, close)
		eq(c.attacks.targets()[0], edge, "il Cuore è di nuovo vuoto")


func test_prefers_the_edge_to_the_middle() -> void:
	var c := _combat(&"guardiano")
	var near_one := _dummy(c, PLACES.centro, 0.0)
	var far_on_edge := _dummy(c, 7.5, 2.0)
	c.step()
	eq(c.attacks.targets()[0], far_on_edge, "anche se c'è uno più vicino")
	var about_to_pass := _dummy(c, 6.5, 4.0)
	c.step()
	eq(c.attacks.targets()[0], about_to_pass, "sul Bordo, chi sta per passare")
	for e: Enemy in [far_on_edge, about_to_pass]:
		_kill(c, e)
	eq(c.attacks.targets()[0], near_one, "nessuno sul Bordo")


## Il raggio puntato sul Bordo attraversa anche chi sta davanti. Chi ha scelto viene per primo.
func test_beam_crosses_those_in_front() -> void:
	var c := _combat(&"guardiano")
	var front := _dummy(c, 4.5)
	var edge := _dummy(c, PLACES.bordo)
	_dummy(c, 4.2, PI)
	c.step()
	eq(c.attacks.targets(), [edge, front])


## Davanti ce ne sono più di quanti ne attraversa: chi ha scelto è colpito comunque, gli altri dal più vicino.
func test_the_chosen_one_is_always_hit() -> void:
	var c := _combat(&"guardiano")
	var most := Abilities.beam_targets(c.state)
	var front: Array[Enemy] = []
	for i in most:
		front.append(_dummy(c, 4.2 + 0.2 * i))
	var edge := _dummy(c, PLACES.bordo)
	var expected := [edge.uid] + front.slice(0, most - 1).map(func(e: Enemy) -> int: return e.uid)
	eq(_hits(c).map(func(hit: Dictionary) -> int: return hit.uid), expected)
	# Con una direzione data a mano nessuno è stato scelto: contano solo i più vicini.
	c.attacks.obey({kind = &"direction", angle = 0.0})
	eq(c.attacks.targets(), front)
	# Verso una direzione vuota il Guardiano torna a scegliere da solo.
	c.attacks.obey({kind = &"direction", angle = PI})
	eq(c.attacks.targets()[0], edge)


func test_order_comes_first() -> void:
	var c := _combat(&"guardiano")
	_dummy(c, PLACES.bordo, 2.0)
	var pointed := _dummy(c, PLACES.cuore, 0.0)
	c.step()
	c.attacks.obey({kind = &"direction", angle = 0.0})
	eq(c.attacks.targets(), [pointed])


## A tutta la fila, quanti sono in fila; la quota non cambia se qualcuno muore a metà del colpo.
func test_blade_of_light() -> void:
	var ability: Dictionary = Db.character(&"guardiano").abilita
	eq(ability.id, &"lama_di_luce")
	var s := _combat(&"guardiano").state
	# Quanti in fila, e per quanti vale: il primo non conta.
	for expected: Array in [[1, 0], [3, 2], [5, 4]]:
		near(Abilities.blade_damage(s, expected[0]), expected[1] * ability.per_nemico)
	s.hero_upgrades[&"fuoco_vivo"] = 2
	near(Abilities.blade_damage(s, 3), (ability.per_nemico + 2 * Db.hero_upgrade(&"fuoco_vivo").per_nemico) * 2)
	for count: int in [1, 3, 5]:
		var c := _combat(&"guardiano")
		c.state.hero_upgrades[&"raggio_lungo"] = 2
		# Tutti nel Cuore: niente bonus di fascia.
		for i in count:
			_dummy(c, 1.0 + 0.5 * i)
		var first := c.enemies[0]
		first.hp = 1.0
		var hits := _hits(c)
		eq(hits.size(), count)
		eq(first in c.enemies, false)
		for hit in hits:
			near(hit.amount, Db.character(&"guardiano").danno * (1.0 + ability.per_nemico * (count - 1)),
					0.001, "%d in fila" % count)


func test_long_beam() -> void:
	var data := Db.character(&"guardiano")
	var upgrade := Db.hero_upgrade(&"raggio_lungo")
	for level in Db.HERO_COST_COUNT + 1:
		var s := _combat(&"guardiano").state
		s.hero_upgrades[&"raggio_lungo"] = level
		eq(Abilities.beam_targets(s), data.nemici + upgrade.nemici_extra * level)
		near(Abilities.beam_half_width_m(s), data.mezza_larghezza_m + upgrade.mezza_larghezza_m * level)
		s.char_card = &"cristallo"
		near(Abilities.beam_half_width_m(s), (data.mezza_larghezza_m + upgrade.mezza_larghezza_m * level)
				* Db.card(&"cristallo").moltiplicatore_larghezza, 0.001, "raddoppia quella finale")


## La larghezza vale in campo: chi sta di lato si colpisce solo con il raggio abbastanza largo.
func test_beam_width_in_the_fight() -> void:
	for width: float in [0.55, 0.75, 0.95, 1.05, 1.55, 1.65]:
		for level: int in [0, 3]:
			for with_card: bool in [false, true]:
				var c := _combat(&"guardiano", &"larga", [&"cristallo"] if with_card else [])
				c.state.hero_upgrades[&"raggio_lungo"] = level
				_dummy(c, PLACES.bordo)
				_dummy(c, 5.0, asin(width / 5.0))
				eq(_hits(c).size(), 2 if width <= Abilities.beam_half_width_m(c.state) else 1,
						"a %s m di lato, livello %d, Cristallo %s" % [width, level, with_card])


func test_full_bar_adds_two_in_line() -> void:
	var s := _combat(&"guardiano").state
	var growth: Dictionary = Db.character(&"guardiano").crescita
	eq(growth.id, &"veglia")
	s.growth[&"guardiano"] = 1.0
	eq(Abilities.beam_targets(s), Db.character(&"guardiano").nemici + growth.nemici_extra)
	near(Abilities.growth_damage(s, &"guardiano"), growth.bonus_danno)


## Le barre non crescono più da sole a fine round.
func test_nothing_grows_at_the_end_of_the_round() -> void:
	var c := RunController.new()
	c.start(4)
	c.choose_order([&"guardiano", &"becchino", &"veggente"])
	c.choose_card(c.state.offered[0])
	c.set_light(&"stretta")
	c.ignite()
	c.combat.enemies.clear()
	c.combat._queue.clear()
	c.combat.step()
	eq(c.finish_combat(), true)
	eq(c.state.growth[&"guardiano"], 0.0)
