extends TestCase
## I valori di adesso di abilità, crescita e passive: gli stessi per il combattimento e per le schede.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
## I casi sono fatti a mano su questi valori: un bilanciamento dei dati non li cambia.
const VALUES := {
	"personaggi.becchino.abilita": {id = "fossa", attesa_s = 12, durata_s = 3, durata_boss_s = 2, nemici = 3},
	"personaggi.becchino.crescita": {id = "anime", per_morte = 0.02, bonus_danno = 0.5, attesa_s = 6},
	"personaggi.becchino.passiva": {id = "mani", durata_s = 1, durata_boss_s = 0.5},
	"personaggi.veggente.abilita": {id = "fissare", per_colpo = 0.1, bonus_max = 1},
	"personaggi.veggente.crescita": {id = "visioni", per_colpo = 0.015, dal_colpo = 2, per_morte = 0.03, bonus_danno = 0.5},
	"personaggi.veggente.passiva": {id = "marchio", danno_subito = 0.2},
	"personaggi.guardiano.nemici": 3, "personaggi.guardiano.mezza_larghezza_m": 0.5,
	"personaggi.guardiano.abilita": {id = "lama_di_luce", per_nemico = 0.15},
	"personaggi.guardiano.crescita": {id = "veglia", per_morte = 0.03, bonus_danno = 0.5, nemici_extra = 2},
	"personaggi.guardiano.passiva": {id = "risacca", spinta_m = 1.5, spinta_boss_m = 0.75, vicino_m = 3},
	"regole.luce.modi": {stretta = {raggio_m = 4, forza = 2}, media = {raggio_m = 6, forza = 1.5},
			larga = {raggio_m = 8, forza = 1}},
	"regole.crescita.passiva_piena": 1.5,
	"regole.limiti.mani_s": 3, "regole.limiti.risacca_m": 3, "regole.limiti.danno_subito": 0.5,
	"potenziamenti_eroe.anime_inquiete.per_morte": 0.01,
	"carte.fossa_comune.nemici": 6, "carte.fossa_comune.durata_extra_s": 1, "carte.sguardo_lungo.per_colpo": 0.2,
	"carte.terzo_occhio.quota_mantenuta": 0.5, "carte.cristallo.nemici_extra": 3,
	"carte.cristallo.moltiplicatore_larghezza": 2, "carte.turno_di_notte.moltiplicatore": 2,
	"carte.voci_nella_nebbia.moltiplicatore_passive": 2, "carte.ultimo_metro.rallentamento": 0.15,
}


func test_becchino() -> void:
	_fix_values()
	var s := _state(1)
	eq(_pit(s), [12.0, 3, 3.0, 2.0])
	near(Abilities.anime_per_death(s), 0.02)
	near(Abilities.growth_damage(s, &"becchino"), 0.0)
	s.growth[&"becchino"] = 0.5
	s.char_card = &"fossa_comune"
	eq(_pit(s), [9.0, 6, 4.0, 2.0])
	near(Abilities.growth_damage(s, &"becchino"), 0.25)
	s.light_mode = &"stretta"
	s.hero_upgrades[&"anime_inquiete"] = 1
	near(Abilities.anime_per_death(s), 0.06, 0.001, "la forza moltiplica anche il potenziamento")
	Db.reset()


func test_veggente() -> void:
	_fix_values()
	var s := _state(6)
	near(Abilities.focus_per_hit(s), 0.1)
	near(Abilities.focus_kept(s), 0.0)
	near(Abilities.visioni_per_hit(s), 0.015)
	near(Abilities.visioni_per_death(s), 0.03)
	s.light_mode = &"media"
	near(Abilities.visioni_per_hit(s), 0.0225)
	near(Abilities.visioni_per_death(s), 0.045)
	near(Abilities.focus_per_hit(s), 0.1, 0.001, "la forza non tocca le abilità")
	s.growth[&"veggente"] = 0.5
	near(Abilities.growth_damage(s, &"veggente"), 0.25)
	s.char_card = &"sguardo_lungo"
	near(Abilities.focus_per_hit(s), 0.2)
	s.char_card = &"terzo_occhio"
	near(Abilities.focus_kept(s), 0.5)
	Db.reset()


func test_guardiano() -> void:
	_fix_values()
	var s := _state(11)
	for mode in Db.LIGHT_MODES:
		s.light_mode = mode
		for line: Array in [[0, 0.0], [1, 0.0], [2, 0.15], [3, 0.3], [5, 0.6]]:
			near(Abilities.blade_damage(s, line[0]), line[1], 0.001, "%s, %d in fila" % [mode, line[0]])
	near(Abilities.beam_half_width_m(s), 0.5)
	s.light_mode = &"larga"
	for growth: Array in [[0.0, 3], [0.49, 3], [0.5, 4], [1.0, 5]]:
		s.growth[&"guardiano"] = growth[0]
		eq(Abilities.beam_targets(s), growth[1], "barra %s" % growth[0])
	s.char_card = &"cristallo"
	eq(Abilities.beam_targets(s), 8)
	near(Abilities.beam_half_width_m(s), 1.0)
	near(Abilities.veglia_per_death(s), 0.03)
	s.light_mode = &"media"
	near(Abilities.veglia_per_death(s), 0.045)
	s.char_card = &"turno_di_notte"
	near(Abilities.veglia_per_death(s), 0.09)
	Db.reset()


## La barra rafforza la passiva di ciascuno, e i limiti del gioco valgono anche per ciò che si legge.
func test_passives_within_limits() -> void:
	_fix_values()
	var s := _state(1)
	near(Abilities.hands_s(s, false), 1.0)
	near(Abilities.push_m(s, false), 1.5)
	near(Abilities.passive_vulnerability(s, &"veggente"), 0.2)
	s.growth[&"guardiano"] = 1.0
	near(Abilities.hands_s(s, false), 1.0, 0.001, "conta la barra di chi aiuta")
	near(Abilities.push_m(s, false), 2.25)
	s.growth[&"veggente"] = 1.0
	s.cards.append(&"voci_nella_nebbia")
	near(Abilities.hands_s(s, false), 2.0)
	near(Abilities.push_m(s, false), 3.0, 0.001, "non 4,5")
	near(Abilities.push_m(s, true), 2.25, 0.001, "i boss restano sotto")
	near(Abilities.passive_vulnerability(s, &"veggente"), 0.5, 0.001, "non 0,6")
	s.light_mode = &"stretta"
	near(Abilities.hands_s(s, false), 3.0, 0.001, "non 4")
	near(Abilities.last_metre_slow(s), 0.3)
	Db.reset()


## Barra, carte e luce insieme, e dove non servono più perché si è già al limite.
func test_passive_multiplier_and_limit() -> void:
	_fix_values()
	var s := _state(1)
	s.light_mode = &"media"
	s.growth[&"guardiano"] = 1.0
	near(Abilities.passive_multiplier(s, &"guardiano"), 2.25)
	near(Abilities.passive_multiplier(s, &"becchino"), 1.5)
	var capped := func() -> Array:
		return [Abilities.is_passive_capped(s, &"becchino", false), Abilities.is_passive_capped(s, &"becchino", true),
				Abilities.is_passive_capped(s, &"guardiano", false), Abilities.is_passive_capped(s, &"guardiano", true),
				Abilities.is_passive_capped(s, &"veggente", false)]
	eq(capped.call(), [false, false, true, false, false])
	s.cards.append(&"voci_nella_nebbia")
	eq(capped.call(), [true, false, true, true, true], "3 s giusti sono già il limite")
	Db.reset()


func test_rounds_of_each_character() -> void:
	var s := _state(1)
	eq(ORDER.map(s.rounds_of), [Vector2i(1, 5), Vector2i(6, 10), Vector2i(11, 15)])


func _fix_values() -> void:
	for path: String in VALUES:
		Db.override(path, VALUES[path])


func _pit(s: RunState) -> Array:
	return [Abilities.fossa_wait_s(s), Abilities.fossa_targets(s), Abilities.fossa_duration_s(s, false),
			Abilities.fossa_duration_s(s, true)]


func _state(number: int) -> RunState:
	var s := RunState.new_run(1)
	s.char_order = ORDER.duplicate()
	s.round = number
	return s
