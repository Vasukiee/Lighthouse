extends TestCase
## I valori di adesso di abilità, crescita e passive: gli stessi per il combattimento e per le schede.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]


func test_becchino() -> void:
	var s := _state(1)
	eq(_pit(s), [12.0, 3, 3.0, 2.0])
	near(Abilities.anime_radius_m(s), 5.0)
	near(Abilities.growth_damage(s, &"becchino"), 0.0)
	s.growth[&"becchino"] = 0.5
	s.char_card = &"fossa_comune"
	eq(_pit(s), [9.0, 6, 4.0, 2.0])
	near(Abilities.growth_damage(s, &"becchino"), 0.25)
	s.char_card = &"fame_di_terra"
	near(Abilities.anime_radius_m(s), 7.0)


func test_veggente() -> void:
	var s := _state(6)
	near(Abilities.focus_per_hit(s), 0.1)
	near(Abilities.focus_kept(s), 0.0)
	s.growth[&"veggente"] = 0.5
	near(Abilities.growth_speed(s, &"veggente"), 0.05)
	near(Abilities.growth_damage(s, &"veggente"), 0.0)
	s.char_card = &"sguardo_lungo"
	near(Abilities.focus_per_hit(s), 0.2)
	s.char_card = &"terzo_occhio"
	near(Abilities.focus_kept(s), 0.5)


func test_guardiano() -> void:
	var s := _state(11)
	for light: Array in [[10.0, 0.0], [7.0, 0.3], [4.0, 0.6]]:
		s.light = light[0]
		near(Abilities.narrow_light_damage(s), light[1], 0.001, "%s m" % light[0])
	s.char_card = &"stoppino_corto"
	s.light = 6.5
	near(Abilities.narrow_light_damage(s), 0.4)
	s.char_card = &""
	for growth: Array in [[0.0, 3], [0.49, 3], [0.5, 4], [1.0, 5]]:
		s.growth[&"guardiano"] = growth[0]
		eq(Abilities.beam_targets(s), growth[1], "barra %s" % growth[0])
	s.char_card = &"cristallo"
	eq(Abilities.beam_targets(s), 8)
	near(Abilities.disciplina_per_round(s), 0.15)
	s.char_card = &"turno_di_notte"
	near(Abilities.disciplina_per_round(s), 1.0)


## La barra rafforza la passiva di ciascuno, e i limiti del gioco valgono anche per ciò che si legge.
func test_passives_within_limits() -> void:
	var s := _state(1)
	near(Abilities.passive_slow(s, &"becchino"), 0.2)
	near(Abilities.passive_slow(s, &"guardiano"), 0.3)
	near(Abilities.passive_vulnerability(s, &"veggente"), 0.2)
	s.growth[&"guardiano"] = 1.0
	near(Abilities.passive_slow(s, &"becchino"), 0.2, 0.001, "conta la barra di chi aiuta")
	near(Abilities.passive_slow(s, &"guardiano"), 0.45)
	s.growth[&"veggente"] = 1.0
	s.cards.append(&"voci_nella_nebbia")
	near(Abilities.passive_slow(s, &"becchino"), 0.4)
	near(Abilities.passive_slow(s, &"guardiano"), 0.6, 0.001, "non 0,9")
	near(Abilities.passive_vulnerability(s, &"veggente"), 0.5, 0.001, "non 0,6")


func test_rounds_of_each_character() -> void:
	var s := _state(1)
	eq(ORDER.map(s.rounds_of), [Vector2i(1, 5), Vector2i(6, 10), Vector2i(11, 15)])


func _pit(s: RunState) -> Array:
	return [Abilities.fossa_wait_s(s), Abilities.fossa_targets(s), Abilities.fossa_duration_s(s, false),
			Abilities.fossa_duration_s(s, true)]


func _state(number: int) -> RunState:
	var s := RunState.new_run(1)
	s.char_order = ORDER.duplicate()
	s.round = number
	return s
