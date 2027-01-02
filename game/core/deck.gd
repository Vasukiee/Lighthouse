class_name Deck
extends RefCounted
## Le carte proposte all'ingresso di ogni personaggio, e ciò che succede scegliendone una.


## Estrae le proposte per chi entra e le mette in `s.offered`: una carta sua, una sincronia che
## lo comprende e un patto. Da solo non ha sincronie: due carte sue diverse e un patto. Nelle notti senza patti al
## loro posto c'è un'altra carta sua. Le carte di chi non è in squadra non si propongono, e nemmeno quelle che in
## questa notte non servirebbero. Finché non si sceglie, il risultato resta lo stesso.
static func offer(s: RunState) -> Array[StringName]:
	var rng := s.rng("cards")
	var second := &"personaggio" if s.char_order.size() == 1 else &"sincronia"
	var third := &"personaggio" if Nights.rule(s.night, &"senza_patti") else &"patto"
	var result: Array[StringName] = []
	var lent := _lent_now(s)
	for type: StringName in [&"personaggio", second, third]:
		var pool := _pool(s, type, result)
		if lent != &"" and Db.card(lent).tipo == type:
			pool = [lent]
		# Se a nessuna sincronia resta qualcosa da fare è come essere da soli.
		if pool.is_empty():
			pool = _pool(s, &"personaggio", result)
		result.append(pool[rng.randi_range(0, pool.size() - 1)])
	s.offered = result.duplicate()
	return result


## Cambia le proposte, una volta per partita. Quelle tolte non risultano già viste: possono tornare a una scelta dopo,
## che altrimenti potrebbe restare senza. Restituisce false, senza effetti, se non si può.
static func redraw(s: RunState) -> bool:
	if not can_redraw(s):
		return false
	s.offered = _others(s)
	s.redrawn = true
	return true


## Vero se il cambio c'è ancora e almeno una carta sarebbe un'altra.
static func can_redraw(s: RunState) -> bool:
	return not s.redrawn and _others(s) != s.offered


## Sceglie una carta: le proposte non torneranno più, e quella di chi è uscito decade.
## Restituisce false, senza effetti, se non è tra quelle proposte.
static func take(s: RunState, id: StringName) -> bool:
	if id not in s.offered:
		return false
	s.seen_cards.append_array(s.offered)
	s.offered.clear()
	s.char_card = &""
	if Db.card(id).tipo == &"personaggio":
		s.char_card = id
	else:
		s.cards.append(id)
	s.stats.cards_taken.append(id)
	match id:
		&"debito":
			s.oil += Db.card(id).olio
			s.debt_rounds = Db.card(id).round_senza_olio
		&"vetro_incrinato":
			s.hp = minf(s.hp, s.max_hp())
	return true


## Al posto di ogni proposta un'altra dello stesso tipo, sempre la stessa a parità di seme e round. Dove non ce ne sono
## resta quella che c'è: un eroe solo ha tre carte, e due sono già proposte.
static func _others(s: RunState) -> Array[StringName]:
	var rng := s.rng("redraw")
	var result: Array[StringName] = []
	for id in s.offered:
		# La carta prestata da una mappa resta.
		if id == _lent_now(s):
			result.append(id)
			continue
		var pool := _pool(s, Db.card(id).tipo, s.offered + result)
		result.append(id if pool.is_empty() else pool[rng.randi_range(0, pool.size() - 1)])
	return result


## Le carte di un tipo che si possono proporre a chi entra, tranne `excluded`.
static func _pool(s: RunState, type: StringName, excluded: Array[StringName]) -> Array[StringName]:
	var current := s.active()
	return Db.ids(&"carte").filter(func(id: StringName) -> bool:
		var card := Db.card(id)
		return card.tipo == type and id not in s.seen_cards and id not in excluded and not _is_out_of_place(s, id) \
				and Maps.may_offer(s.unlocked, s.night, id) \
				and (card.di.is_empty() or current in card.di) \
				and card.di.all(func(hero: StringName) -> bool: return hero in s.char_order))


## La carta che la mappa presta, &"" se non ce n'è: sta sempre nella prima scelta.
static func _lent_now(s: RunState) -> StringName:
	var lent := Maps.lent(s.night)
	return lent if s.round == 1 and lent in Db.ids(&"carte") else &""


## Vero se da qui in poi una carta non farebbe nulla, o ne resterebbe solo metà: il prezzo senza l'effetto, o l'effetto
## gratis. Una notte può non accendere mai una fascia.
static func _is_out_of_place(s: RunState, id: StringName) -> bool:
	if "anche" in Db.card(id) and not Nights.can_light(s.night, Db.card(id).anche):
		return true
	match id:
		&"falo":
			# L'olio di pochi round non ripaga i nemici in più, che alla fine sono anche i più duri.
			return s.heroes_left().size() < 2
		&"occhi_chiusi":
			# Dove si sceglie tra due ondate bisogna vederle.
			return Nights.rule(s.night, &"nebbia_fitta") != null or Maps.has_two_waves(s)
		&"voci_nella_nebbia":
			# Serve che qualcuno, adesso o dopo, possa aiutare chi combatte.
			return not s.heroes_left().any(func(hero: StringName) -> bool:
				return s.char_order.any(func(helper: StringName) -> bool:
					return helper != hero and Nights.can_light(s.night, Db.character(helper).fascia)))
		&"turno_di_notte", &"luce_pulita":
			return not Nights.can_light(s.night, &"bordo")
		&"epitaffio", &"nome_sulla_lapide", &"diagnosi":
			# Vogliono il Marchio, che si prende nel Centro, o i colpi della Veggente che combatte.
			return &"veggente" not in s.heroes_left() and not Nights.can_light(s.night, &"centro")
		&"prima_del_raggio":
			return Db.card(id).solo_con not in s.heroes_left()
	return false
