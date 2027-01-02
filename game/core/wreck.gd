class_name Wreck
extends RefCounted
## Il Relitto e i suoi, che arrivano solo con lui. Cammina piano e manda le ondate scritte in relitto.json. La sua distanza dal
## faro è quella della prua: lo scafo sta dietro. Dietro c'è anche la sua ombra, una striscia larga quanto lui: chi è lì è al buio
## e niente lo tocca, nemmeno un'esplosione. A metà salute affonda: finché è al largo non si può
## colpire, e i suoi oblò si accendono uno alla volta. Accesi tutti torna, e non affonda più.
## Se si sono svuotate delle navi, mentre è al largo il mare si riprende la luce: la lampada si spegne e poi si riaccende da sola.
## Appartiene a un Combat, che lo fa avanzare. Lo stesso fa `veloce/lampo.cpp`: una regola cambiata qui va cambiata anche lì.

const SHIP := &"relitto"
const ROWER := &"rematore"
const CAULKER := &"calafato"
## Le fasi: mentre si avvicina, mentre è al largo, dopo che è tornato.
const COMING := 1
const AWAY := 2
const BACK := 3

## Lui, null se è morto.
var ship: Enemy
var part := COMING
## Quanta salute gli hanno ridato i Calafati.
var mended := 0.0

## Solo un riferimento debole: Combat possiede già questo oggetto, e un ciclo non si libera mai.
var _combat: WeakRef
## Da quanto è al largo.
var _away_t := 0.0
## Quando si spegne la lampada, contando da che è al largo, e per quanto: 0 se resta accesa.
var _dark_from_s := 0.0
var _dark_s := 0.0
var _is_dark := false
## Quali ondate ha già mandato, e quanti Rematori ci sono in ognuna.
var _sent: Array[bool] = []
var _rowers: Array[int] = []


func _init(c: Combat) -> void:
	_combat = weakref(c)
	_rowers = rowers(c.state)
	_sent.resize(_rowers.size())
	_dark_s = Ships.dark_s(c.state)
	if _dark_s > 0.0:
		_dark_from_s = Nights.rule(c.state.night, &"navi").buio.oblo * Db.boss(SHIP).affonda.oblo_s


## Vero se con lui arrivano i suoi. Se nei dati non ha ondate arrivano le creature comuni, come con ogni altro boss.
static func has_waves() -> bool:
	return not Db.boss(SHIP).ondate.is_empty()


## Il lato da cui arrivano lui e chi manda avanti.
static func side() -> float:
	return deg_to_rad(Db.boss(SHIP).lato_gradi)


## Quanti Rematori ci sono in ogni ondata. Il Falò ne aggiunge in proporzione, almeno uno in tutto. Chi viene dalle navi
## spogliate, o da un agguato in questo round, parte dopo che lui è affondato: lì escono tutti, comunque vada.
static func rowers(s: RunState) -> Array[int]:
	var result: Array[int] = []
	var more: float = Db.card(&"falo").piu_nemici if s.has_card(&"falo") else 0.0
	var usual := 0
	var total := 0
	for wave: Dictionary in Db.boss(SHIP).ondate:
		var count: int = wave.rematori[_late(s)]
		result.append(roundi(count * (1.0 + more)))
		usual += count
		total += result[-1]
	if more > 0.0 and total == usual and usual > 0:
		result[0] += 1
	var later := range(result.size() - 1, -1, -1).filter(func(i: int) -> bool: return Db.boss(SHIP).ondate[i].fase != COMING)
	var extra := roundi(usual * Ships.ambush(s)) + (Ships.crew(s) if s.is_last_round() else 0)
	for i in extra if not later.is_empty() else 0:
		result[later[i % later.size()]] += 1
	return result


## Comincia con lui già in campo, e senza i suoi: serve alla scena del bestiario.
func begin_alone(e: Enemy) -> void:
	ship = e
	ship.portholes = ship.data.affonda.oblo
	_sent.fill(true)


## Da chiamare all'inizio di ogni passo: manda chi tocca, scopre i Rematori se è arrivato, e al largo conta gli oblò accesi.
func step() -> void:
	var c := _c()
	if c.tick == 1 and ship == null:
		ship = c.spawn(SHIP, side(), Db.rules().luce.comparsa_m)
		ship.portholes = ship.data.affonda.oblo
	if ship == null:
		return
	var data := ship.data
	if ship.is_sunk:
		_away_t += Combat.TICK
		var lit := floori(_away_t / data.affonda.oblo_s + Combat.EPSILON)
		if lit > ship.portholes:
			c.emit_event({type = &"porthole", uid = ship.uid, count = lit})
		ship.portholes = lit
		if lit >= data.affonda.oblo:
			_rise()
	_look_at_lamp()
	for i: int in data.ondate.size():
		if not _sent[i] and _is_due(data.ondate[i]):
			_send(i)
	if ship.r <= data.escono_a_m + Combat.EPSILON:
		_uncover()


## Vero se adesso la lampada è spenta.
func is_dark() -> bool:
	return _is_dark


func _look_at_lamp() -> void:
	var is_out := part == AWAY and _away_t + Combat.EPSILON >= _dark_from_s and _away_t + Combat.EPSILON < _dark_from_s + _dark_s
	if is_out == _is_dark:
		return
	_is_dark = is_out
	_c().emit_event({type = &"dark", uid = 0, duration_s = _dark_s} if is_out else {type = &"relit", uid = 0})


## Vero se `e` è nella sua ombra, al buio anche dove la luce arriva.
func covers(e: Enemy) -> bool:
	if e.is_hiding:
		return true
	if ship == null or e == ship or ship.is_sunk:
		return false
	var offset := e.angle - ship.angle
	return e.r * cos(offset) > ship.r + ship.data.ombra_da_m and absf(e.r * sin(offset)) <= ship.data.ombra_mezza_m


## Vero se niente può toccare `e`: è nell'ombra, o è lui ed è al largo.
func protects(e: Enemy) -> bool:
	return e.is_sunk or covers(e)


## Vero se `e` in questo passo non fa altro: lui al largo, chi è andato giù con lui, e chi rema al riparo, che tiene il suo
## ritmo ma non lo supera.
func holds(e: Enemy) -> bool:
	if not (e.is_sunk or e.is_drowned or e.is_hiding):
		return false
	e.prev_r = e.r
	e.prev_angle = e.angle
	if e.is_hiding and not e.is_drowned:
		var depth := e.r * cos(e.angle - ship.angle) - pace(e) * _c().walking_speed() * Combat.TICK
		_place(e, maxf(ship.r + e.behind_m, depth), e.side_m)
	return true


## Chi esce da dietro non attraversa lo scafo: si sposta di lato, lo costeggia fino alla prua, e da lì va dritto al faro.
## Vero se in questo passo sta ancora girando.
func rounds(e: Enemy) -> bool:
	if not e.is_rounding:
		return false
	var offset := 0.0 if ship == null else e.angle - ship.angle
	var depth := e.r * cos(offset)
	if ship == null or ship.is_sunk or depth <= ship.r + Combat.EPSILON:
		e.is_rounding = false
		return false
	var side := e.r * sin(offset)
	var step_m := pace(e) * _c().walking_speed() * (1.0 - e.slow) * Combat.TICK
	var aside := minf(step_m, maxf(0.0, _flank(e) - absf(side)))
	side += aside if e.side_m >= 0.0 else -aside
	_place(e, maxf(ship.r, depth - (step_m - aside)), side)
	return true


## A quanti metri dal centro dello scafo gli passa accanto: chi era più in fuori resta più in fuori, e le strade non si incrociano.
func _flank(e: Enemy) -> float:
	return lerpf(ship.data.fianco_m[0], ship.data.fianco_m[1], absf(e.side_m) / ship.data.sparsi_m)


## Mette `e` a `depth` metri dal faro lungo la rotta del Relitto, e a `side` metri di lato.
func _place(e: Enemy, depth: float, side: float) -> void:
	e.r = sqrt(depth * depth + side * side)
	e.angle = ship.angle + atan2(side, depth)


## Il passo di `e` adesso. Il Rematore avanza a strappi, tutti insieme: fermo, e poi di colpo la strada di tutto il giro.
func pace(e: Enemy) -> float:
	if "strappo" not in e.data:
		return e.data.velocita
	var cycle := _ticks(e.data.strappo.ciclo_s)
	var stroke := _ticks(e.data.strappo.scatto_s)
	return e.data.velocita * cycle / stroke if _c().tick % cycle >= cycle - stroke else 0.0


## Nel passo in cui un Rematore parte, l'amo può coglierlo.
func look_at_stroke(e: Enemy) -> void:
	if "strappo" not in e.data:
		return
	var c := _c()
	var cycle := _ticks(e.data.strappo.ciclo_s)
	var stroke := _ticks(e.data.strappo.scatto_s)
	if c.tick % cycle == cycle - stroke and not c.is_stuck(e) and e.r > Db.rules().nemici.contatto_m and c.attacks.can_trap(e):
		c.attacks.snaps(e, stroke * Combat.TICK)


## Il Calafato va alla prua, dal lato del faro, e da lì ripara. Senza di lui resta dov'è.
func mend(e: Enemy) -> void:
	if ship == null:
		return
	var to := _prow_for(e)
	var moved: float = e.data.velocita * _c().walking_speed() * (1.0 - e.slow) * Combat.TICK
	e.r = maxf(to, e.r - moved) if e.r > to else minf(to, e.r + moved)
	if not is_at_prow(e) or ship.is_hung:
		return
	var amount := clampf(minf(e.data.ripara.al_secondo * ship.max_hp * Combat.TICK, e.data.ripara.tetto * ship.max_hp - mended),
			0.0, ship.max_hp - ship.hp)
	ship.hp += amount
	mended += amount


## Dove si ferma un Calafato: subito davanti alla prua.
func _prow_for(e: Enemy) -> float:
	return maxf(Db.rules().nemici.contatto_m, ship.r - e.data.ripara.prua_m)


func is_at_prow(e: Enemy) -> bool:
	return ship != null and absf(e.r - _prow_for(e)) <= Combat.EPSILON


## Affonda: i Calafati vanno giù con lui, e chi non era ancora uscito non esce più.
func sink() -> void:
	var c := _c()
	c.emit_event({type = &"sink", uid = ship.uid})
	_uncover()
	ship.is_sunk = true
	ship.r = ship.data.affonda.largo_m
	ship.prev_r = ship.r
	part = AWAY
	ship.portholes = 0
	_away_t = 0.0
	for e in c.enemies:
		if e.kind == CAULKER:
			e.hp = 0.0
			e.is_drowned = true


## Toglie dal campo chi è andato giù con lui: non l'ha ucciso nessuno. Affonda mentre si scorrono i nemici, quindi lo si fa dopo.
func bury() -> void:
	var enemies := _c().enemies
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].is_drowned:
			enemies.remove_at(i)


## Da chiamare quando muore qualcuno: senza di lui non c'è più ombra.
func on_death(e: Enemy) -> void:
	if e == ship:
		ship = null
		_uncover()


## Da quanto è al largo, in secondi di gioco.
func away_s() -> float:
	return _away_t


## Riparte da dove aspettava.
func _rise() -> void:
	ship.is_sunk = false
	part = BACK
	_c().emit_event({type = &"rise", uid = ship.uid})


func _uncover() -> void:
	for e in _c().enemies:
		e.is_hiding = false


func _is_due(wave: Dictionary) -> bool:
	if wave.fase != part:
		return false
	match part:
		COMING:
			return ship.r <= wave.a_m + Combat.EPSILON
		AWAY:
			return ship.portholes >= wave.oblo
	return true


## Un'ondata: da dietro di lui, o dai lati quando è al largo. Dietro, i Rematori restano al riparo finché non è abbastanza vicino.
func _send(index: int) -> void:
	_sent[index] = true
	var c := _c()
	var data := ship.data
	var wave: Dictionary = data.ondate[index]
	var sides: int = wave.get("lati", 0)
	var spread := deg_to_rad(Db.rules().composizione.ventaglio_gradi)
	var first := c.roll(0.0, TAU) if sides > 0 else 0.0
	for i: int in _rowers[index] + wave.calafati[_late(c.state)]:
		var kind := ROWER if i < _rowers[index] else CAULKER
		if sides > 0:
			c.spawn(kind, first + TAU * (i % sides) / sides + c.roll(-spread, spread), Db.rules().luce.comparsa_m)
			continue
		# Un Calafato esce dal ponte, vicino alla prua. I Rematori stanno dietro lo scafo, metà per parte.
		var e := c.spawn(kind, ship.angle, ship.r)
		var place: Array = data.dietro_m if kind == ROWER else data.a_bordo_m
		e.behind_m = c.roll(place[0], place[1])
		e.side_m = c.roll(0.0, data.sparsi_m) * (1.0 if i % 2 == 0 else -1.0)
		_place(e, ship.r + e.behind_m, e.side_m)
		e.prev_r = e.r
		e.prev_angle = e.angle
		e.is_hiding = kind == ROWER
		e.is_rounding = e.is_hiding


## Quale dei due numeri di un'ondata vale: il primo, o il secondo se è l'ultimo round, anche dove i round sono dieci.
static func _late(s: RunState) -> int:
	return int(s.is_last_round())


static func _ticks(seconds: float) -> int:
	return roundi(seconds / Combat.TICK)


func _c() -> Combat:
	return _combat.get_ref()
