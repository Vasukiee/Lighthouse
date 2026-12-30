class_name DuelPlayer
extends RefCounted
## Chi gioca un duello al posto di una persona. Vede solo ciò che si vede sullo schermo, con il suo ritardo, e a volte
## sbaglia un'occasione. Che cosa fare con ogni Nemesi lo dicono le classi di questa cartella.

## Tipo → [ritardo in secondi, quanto varia, probabilità di mancare un'occasione, quanti ordini al massimo].
##   auto      non tocca niente
##   once      segue il suggerimento con un tocco solo, poi lascia fare
##   hint      segue il suggerimento con i riflessi di una persona
##   slow      lo segue, ma è distratto
##   good      non sbaglia un colpo
const KINDS := {
	&"auto": [0.0, 0.0, 0.0, 0], &"once": [0.5, 0.12, 0.0, 1], &"hint": [0.5, 0.12, 0.15, 1000000],
	&"slow": [0.8, 0.2, 0.3, 1000000], &"good": [0.15, 0.0, 0.0, 1000000],
}
const FOLDER := "res://sim/duelli/player_%s.gd"

var kind: StringName
var _rng := RandomNumberGenerator.new()
var _views: Array[Dictionary] = []
var _orders := 0
## L'occasione che si sta guardando, e se la si è mancata.
var _occasion: Variant = null
var _missed := false
var _delay := 0.0


@warning_ignore("shadowed_global_identifier")
static func create(nemesis: StringName, player: StringName, seed: int) -> DuelPlayer:
	var result: DuelPlayer = load(FOLDER % nemesis).new()
	result.kind = player
	result._rng.seed = hash([seed, player])
	return result


## Va chiamata a ogni passo. L'ordine da dare adesso, {} se nessuno.
func order(d: Duel) -> Dictionary:
	var habits: Array = KINDS[kind]
	if not d.is_open() or _orders >= habits[3]:
		return {}
	_views.append(look(d))
	var wait := roundi((habits[0] + _delay) / Combat.TICK)
	if _views.size() <= wait:
		return {}
	# Si agisce su ciò che si è visto un attimo fa.
	while _views.size() > wait + 1:
		_views.pop_front()
	var view := _views[0]
	var now: Variant = occasion(view)
	if now != _occasion:
		_occasion = now
		_missed = _rng.randf() < habits[2]
		_delay = maxf(-0.3, _rng.randfn(0.0, habits[1])) if habits[1] > 0.0 else 0.0
	if _missed or now == null:
		return {}
	var result := decide(view)
	if not result.is_empty() and d.attacks.can_obey(result):
		_orders += 1
		return result
	return {}


## Ciò che una persona vede sullo schermo.
func look(d: Duel) -> Dictionary:
	return {
		t = d.t, light = d.light, order = d.state.standing_order.duplicate(),
		target = d.attacks.ordered_target().uid if d.attacks.ordered_target() != null else 0,
		fossa_ready = d.attacks.fossa_ready(), health = d.state.hp / d.state.max_hp(),
		foes = d.enemies.map(func(e: Enemy) -> Dictionary:
			return {uid = e.uid, kind = e.kind, r = e.r, angle = e.angle}.merged(d.pose_of(e))),
	}


## Un nome per l'occasione che si sta guardando, diverso ogni volta che ne comincia una nuova. null se non ce n'è.
func occasion(_view: Dictionary) -> Variant:
	return null


## Che cosa fare in quell'occasione. Va bene ripeterlo: un ordine già dato si scrive uguale, quindi si torna {}.
func decide(_view: Dictionary) -> Dictionary:
	return {}
