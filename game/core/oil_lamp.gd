class_name OilLamp
extends RefCounted
## La luce che si paga, dove la regola `luce_a_pagamento` c'è: a ogni "Accendi", una volta sola. Costa di più quanto più
## arriva oltre la Stretta, che è sempre gratis, e quanto più la notte è avanti.


static func is_on(s: RunState) -> bool:
	return Nights.rule(s.night, &"luce_a_pagamento") != null


## L'olio che vuole una luce in quel round, con la Lente che si ha adesso. 0 dove la luce non si paga.
static func price(s: RunState, mode: StringName, round: int) -> int:
	var per_metre: float = Nights.rule(s.night, &"luce_a_pagamento", 0.0)
	var narrowest: float = Db.rules().luce.modi[Db.LIGHT_MODES[0]].raggio_m
	return roundi(per_metre * round * round * maxf(0.0, s.light_radius(mode) - narrowest))


## La luce che si accenderà davvero: quella scelta, o la più larga sotto di lei che l'olio paga.
static func affordable(s: RunState) -> StringName:
	var modes := Nights.light_modes(s.night)
	var place := modes.find(s.light_mode)
	while place > 0 and price(s, modes[place], s.round) > s.oil:
		place -= 1
	return modes[place]


## Paga e accende. Quella che si voleva resta scritta: al round dopo torna lei.
static func light_up(s: RunState) -> void:
	if not is_on(s):
		return
	s.map.wanted = s.light_mode
	s.light_mode = affordable(s)
	s.oil -= price(s, s.light_mode, s.round)


## Al round dopo si riparte dalla luce che si voleva.
static func restore_choice(s: RunState) -> void:
	if s.map.wanted != &"":
		s.light_mode = s.map.wanted
		s.map.wanted = &""
