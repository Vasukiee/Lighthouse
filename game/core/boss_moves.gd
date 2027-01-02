class_name BossMoves
extends RefCounted
## Ciò che fa solo un boss, uno diverso per ognuno: il Palombaro sparisce e torna, il Soffio trattiene il fiato,
## il Banco si divide, il Relitto affonda, la Nenia canta. Quale sia lo dice la voce che ha nei dati: `torna`, `fiato`,
## `divide`, `affonda` o `canta`. Lo chiama Combat. Del Relitto qui c'è solo quando affonda: il resto lo fa Wreck. La Nenia è
## tutta in Veil.


## Dopo quanti metri di strada si sente che chi è sparito nel buio sta tornando.
const HEARD_AFTER_M := 1.0


## Quanto di un colpo arriva davvero: quello che porta alla soglia chi poi torna non gli toglie altro.
static func limit(e: Enemy, amount: float) -> float:
	var at := _leaves_at(e)
	if at < 0.0:
		return amount
	# Appeso alla corda prende ancora qualche colpo.
	var more: float = Db.character(&"pescatore").abilita.appeso if e.is_hung else 0.0
	return minf(amount, maxf(0.0, e.hp - (at - more) * e.max_hp))


## A che parte della salute sparirà la prossima volta: una per ogni soglia, poi -1.
static func _leaves_at(e: Enemy) -> float:
	if not e.is_boss:
		return -1.0
	var away: Dictionary = e.data.torna if "torna" in e.data else e.data.affonda if "affonda" in e.data else {}
	var at: Array = away.get("sotto_salute", [])
	return at[e.act] if e.act < at.size() else -1.0


## Vero se deve ancora sparire nel buio, e l'amo può tenerlo appeso. Il Relitto no: l'amo non lo muove.
static func will_dive(e: Enemy) -> bool:
	return "torna" in e.data and e.act < e.data.torna.sotto_salute.size()


## Da chiamare dopo ogni colpo che non l'ha ucciso.
static func after_hit(c: Combat, e: Enemy, dealt: float) -> void:
	if e.is_hung:
		return
	if e.is_inhaling:
		e.breath_left -= dealt
		if e.breath_left <= Combat.EPSILON:
			break_breath(c, e)
	var at := _leaves_at(e)
	if at >= 0.0 and e.hp <= at * e.max_hp + Combat.EPSILON:
		# Se l'amo lo coglie resta appeso: sparisce quando si libera, vedi Combat.
		e.is_hung = c.attacks.snaps(e)
		if not e.is_hung:
			leave(c, e)
	elif "divide" in e.data and e.act < e.data.divide.volte and e.hp <= e.max_hp / 2.0 + Combat.EPSILON:
		_divide(c, e)
		c.attacks.snaps(e)


## Fa passare un passo a un boss, anche se è bloccato. Il Soffio respira da quando è entrato nella luce la prima volta.
static func step(c: Combat, e: Enemy) -> void:
	if "torna" in e.data and e.act > 0 and not e.is_heard and e.r <= e.data.torna.da_m - HEARD_AFTER_M:
		e.is_heard = true
		c.emit_event({type = &"back", uid = e.uid})
	if "fiato" not in e.data or not e.entered:
		return
	e.breath_t += Combat.TICK
	var cycle: float = e.data.accorcia_ogni_s
	if e.breath_t >= cycle - Combat.EPSILON:
		e.breath_t -= cycle
		# Il soffio parte solo se nessuno gli ha spezzato il fiato.
		e.is_blowing = e.is_inhaling
		e.is_inhaling = false
		if e.is_blowing:
			e.is_breathless = false
			c.emit_event({type = &"blow", uid = e.uid})
		e.breath_broken = false
	elif e.is_blowing and e.breath_t >= e.data.accorcia_durata_s - Combat.EPSILON:
		e.is_blowing = false
	elif not e.is_inhaling and not e.breath_broken and e.breath_t >= cycle - e.data.fiato.dura_s - Combat.EPSILON:
		e.is_inhaling = true
		e.breath_need = e.data.fiato.quota * c.attacks.plain_damage(e.data.fiato.dura_s)
		e.breath_left = e.breath_need
		c.emit_event({type = &"inhale", uid = e.uid})
		c.attacks.snaps(e, e.data.fiato.dura_s)


## Il fiato si spezza: niente soffio, e fino al prossimo subisce più danni. Niente se non lo sta trattenendo.
static func break_breath(c: Combat, e: Enemy) -> void:
	if not e.is_inhaling:
		return
	e.is_inhaling = false
	e.breath_broken = true
	e.is_breathless = true
	e.snap_t = 0.0
	c.emit_event({type = &"breath_broken", uid = e.uid})


## Sparisce. Per la luce sarà un nemico nuovo: chi aiuta agisce su di lui un'altra volta.
static func leave(c: Combat, e: Enemy) -> void:
	e.act += 1
	_clean(e)
	if "torna" in e.data:
		_come_back(c, e)
	elif c.wreck != null:
		c.wreck.sink()


## Torna subito dal buio, da un altro lato.
static func _come_back(c: Combat, e: Enemy) -> void:
	var data: Dictionary = e.data.torna
	c.emit_event({type = &"dive", uid = e.uid})
	e.is_heard = false
	if Nights.rule(c.state.night, &"un_solo_lato") == null:
		e.angle += deg_to_rad(c.roll(data.lato_gradi[0], data.lato_gradi[1]))
	e.prev_angle = e.angle
	e.r = data.da_m
	e.prev_r = e.r
	e.pace = data.velocita


## Ciò che aveva addosso svanisce.
static func _clean(e: Enemy) -> void:
	e.lit = false
	e.stun_t = 0.0
	e.hook_t = 0.0
	e.net_t = 0.0
	e.haul_t = 0.0
	e.snap_t = 0.0
	e.is_hung = false
	e.push_left_m = 0.0
	e.attack_t = 0.0
	e.hits_in_row = 0
	e.bands_entered.clear()
	e.was_pushed = false
	e.marked = false


## Diventa due, ognuno con metà della salute rimasta, e da ognuno si stacca qualche larva. Ciò che aveva addosso, come il
## Marchio o la presa delle mani, resta a tutti e due.
static func _divide(c: Combat, e: Enemy) -> void:
	var data: Dictionary = e.data.divide
	var half := e.hp / 2.0
	var away := deg_to_rad(data.apertura_gradi[e.act])
	var from := e.angle
	var other := c.spawn(e.kind, from - away, e.r)
	other.family = e.family
	other.entered = e.entered
	other.lit = e.lit
	other.bands_entered = e.bands_entered.duplicate()
	other.marked = e.marked
	other.was_pushed = e.was_pushed
	other.push_left_m = e.push_left_m
	other.stun_t = e.stun_t
	other.attack_t = e.attack_t
	e.angle = from + away
	e.prev_angle = e.angle
	e.act += 1
	e.strength *= data.forza
	e.max_hp = half
	e.hp = half
	other.act = e.act
	other.strength = e.strength
	other.max_hp = half
	other.hp = half
	c.emit_event({type = &"divide", uid = e.uid, other = other.uid})
	for part: Enemy in [e, other]:
		c.split(part)
