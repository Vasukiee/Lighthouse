class_name BandsCase
extends TestCase
## Base dei test sulle fasce: combattimenti vuoti con una luce scelta, e nemici messi a mano.

const TICK := Combat.TICK
const HUGE_HP := 1e6
const HEROES: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
## Con luce Larga e senza Lente: un punto in ogni fascia, e uno al buio.
const PLACES := {&"cuore": 3.0, &"centro": 5.0, &"bordo": 7.0, &"": 9.0}


## Un combattimento vuoto al primo round, con `id` attivo e altri due di HEROES. Il faro non può cadere.
func _combat(id: StringName, mode := &"larga", cards: Array = []) -> Combat:
	var others := HEROES.filter(func(other: StringName) -> bool: return other != id)
	return _with_team([id] + others.slice(0, 2), mode, cards)


## Lo stesso con una squadra precisa: combatte il primo.
func _with_team(team: Array, mode := &"larga", cards: Array = []) -> Combat:
	var s := RunState.new_run(5)
	s.char_order.assign(team)
	s.light_mode = mode
	s.hp = HUGE_HP
	for card: StringName in cards:
		if Db.card(card).tipo == &"personaggio":
			s.char_card = card
		else:
			s.cards.append(card)
	return Combat.new(s, {groups = [], bosses = []})


## Fermo e quasi immortale. Con `known` ha già attraversato ogni fascia ed è già stato spinto: le passive lo ignorano.
func _dummy(c: Combat, r: float, angle := 0.0, known := true) -> Enemy:
	var e := c.spawn(&"naufrago", angle, r)
	e.data = e.data.merged({velocita = 0.0, danno = 0}, true)
	e.max_hp = HUGE_HP
	e.hp = HUGE_HP
	if known:
		e.bands_entered.assign(Bands.ALL)
		e.was_pushed = true
	return e


## Un nemico che cammina e non muore, come se arrivasse adesso.
func _walker(c: Combat, r: float, kind := &"naufrago") -> Enemy:
	var e := c.spawn(kind, 0.0, r)
	e.max_hp = HUGE_HP
	e.hp = HUGE_HP
	return e


func _kill(c: Combat, e: Enemy) -> void:
	c.damage(e, 2.0 * HUGE_HP, c.state.active())


func _advance(c: Combat, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		c.step()


func _events(c: Combat, type: StringName) -> Array[Dictionary]:
	return c.events.filter(func(event: Dictionary) -> bool: return event.type == type)


## I colpi del prossimo passo.
func _hits(c: Combat) -> Array[Dictionary]:
	c.events.clear()
	c.step()
	return _events(c, &"hit")
