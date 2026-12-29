class_name Deck
extends RefCounted
## Le carte proposte all'ingresso di ogni personaggio, e ciò che succede scegliendone una.


## Estrae le proposte per chi entra e le mette in `s.offered`: una carta sua, una sincronia che
## lo comprende e un patto. Da solo non ha sincronie: due carte sue diverse e un patto. Le carte di chi non è in
## squadra non si propongono. Finché non si sceglie, il risultato resta lo stesso.
static func offer(s: RunState) -> Array[StringName]:
	var rng := s.rng("cards")
	var current := s.active()
	var alone := s.char_order.size() == 1
	var result: Array[StringName] = []
	for type: StringName in [&"personaggio", &"personaggio" if alone else &"sincronia", &"patto"]:
		var pool := Db.ids(&"carte").filter(func(id: StringName) -> bool:
			var card := Db.card(id)
			return card.tipo == type and id not in s.seen_cards and id not in result and not _is_out_of_place(s, id) \
					and (card.di.is_empty() or current in card.di) \
					and card.di.all(func(hero: StringName) -> bool: return hero in s.char_order))
		result.append(pool[rng.randi_range(0, pool.size() - 1)])
	s.offered = result.duplicate()
	return result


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


## Vero se in questa partita di una carta resterebbe solo metà: il prezzo senza l'effetto, o l'effetto gratis.
static func _is_out_of_place(s: RunState, id: StringName) -> bool:
	match id:
		&"occhi_chiusi":
			return Nights.rule(s.night, &"nebbia_fitta") != null
		&"voci_nella_nebbia":
			return s.char_order.size() == 1
	return false
