class_name Deck
extends RefCounted
## Le carte proposte all'ingresso di ogni personaggio, e ciò che succede scegliendone una.


## Estrae le proposte per chi entra e le mette in `s.offered`: una carta sua, una sincronia che
## lo comprende e un patto. Le carte di chi non è in squadra non si propongono. Finché non si sceglie, il risultato resta lo stesso.
static func offer(s: RunState) -> Array[StringName]:
	var rng := s.rng("cards")
	var current := s.active()
	var result: Array[StringName] = []
	for type: StringName in [&"personaggio", &"sincronia", &"patto"]:
		var pool := Db.ids(&"carte").filter(func(id: StringName) -> bool:
			var card := Db.card(id)
			return card.tipo == type and id not in s.seen_cards \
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
