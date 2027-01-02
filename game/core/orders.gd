class_name Orders
extends RefCounted
## Gli ordini che il giocatore può dare all'eroe attivo, e quali sono scritti bene. A eseguirli è Attacks.
##   {kind = &"fossa", x, y}      apre la Fossa vicino a un punto, in metri dal faro: 0, 0 è il faro. Se adesso non
##                                si può, la prossima resta in mano al giocatore
##   {kind = &"target", uid}      fissa un nemico
##   {kind = &"amo", uid}         lancia l'amo a un nemico, se adesso si può. Con 0 non lo lancia: da lì in poi lo fa solo il
##                                giocatore, vedi RunState.hook_by_hand
##   {kind = &"direction", angle} tiene il raggio puntato fino a fine round, in radianti
##   {kind = &"spegni"}           spegne la lampada, se è pronta
##   {kind = &"auto"}             restituisce il comando all'eroe
## Quelli che restano in corso stanno in RunState.standing_order: {kind = &"fossa"}, la Fossa in mano al giocatore, oppure la
## direzione. {kind = &"amo"} c'è solo nelle partite salvate prima della 0.11. {} se l'eroe fa da solo, come all'inizio di ogni round.

## Ordine → i suoi valori, con il loro tipo.
const FIELDS := {
	&"fossa": {x = TYPE_FLOAT, y = TYPE_FLOAT}, &"target": {uid = TYPE_INT},
	&"direction": {angle = TYPE_FLOAT}, &"amo": {uid = TYPE_INT}, &"spegni": {}, &"auto": {},
}
## Lo stesso per quelli che restano.
const STANDING_FIELDS := {&"fossa": {}, &"amo": {}, &"direction": {angle = TYPE_FLOAT}}
## Abilità → l'ordine che accetta.
const BY_ABILITY := {&"fossa": &"fossa", &"fissare": &"target", &"sutura": &"target", &"lama_di_luce": &"direction",
	&"amo": &"amo", &"spegni": &"spegni"}


## L'ordine che accetta un personaggio.
static func kind_for(character: StringName) -> StringName:
	return BY_ABILITY[Db.character(character).abilita.id] if character != &"" else &""


## Vero se `character` può ricevere quest'ordine. Che il nemico indicato ci sia lo dice Combat.
static func is_possible(order: Dictionary, character: StringName) -> bool:
	return _matches(order, FIELDS) and order.kind in [&"auto", kind_for(character)]


static func is_standing_possible(order: Dictionary, character: StringName) -> bool:
	return order.is_empty() or (_matches(order, STANDING_FIELDS) and order.kind == kind_for(character))


## Vero se `order` ha un tipo tra quelli dati e, oltre a quello, solo i suoi valori, tutti finiti.
static func _matches(order: Dictionary, fields: Dictionary) -> bool:
	if not order.get("kind") is StringName or order.kind not in fields:
		return false
	var expected: Dictionary = fields[order.kind]
	return order.size() == expected.size() + 1 and expected.keys().all(func(key: String) -> bool:
		return typeof(order.get(key)) == expected[key] and (not order[key] is float or is_finite(order[key])))
