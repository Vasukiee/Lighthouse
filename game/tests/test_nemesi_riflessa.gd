extends TestCase
## La Riflessa: tre figure uguali, una sola vera, che si tradisce battendo le palpebre in ritardo.

const TEAM: Array[StringName] = [&"veggente", &"becchino", &"guardiano"]
const POSES: Array[StringName] = [&"ferma", &"palpebre", &"chiude", &"apre", &"colpisce", &"colpita", &"falsa"]
const Player := preload("res://sim/duelli/player_riflessa.gd")


func _state(seed_ := 7) -> RunState:
	var s := RunState.new_run(seed_)
	s.char_order.assign(TEAM)
	s.round = 5
	s.phase = &"combat"
	s.duel = &"riflessa"
	return s


func _start(seed_ := 7) -> Riflessa:
	var d: Riflessa = Duel.create(_state(seed_))
	while not d.is_open():
		d.step()
	return d


func _until(d: Duel, done: Callable, most_s := 30.0) -> bool:
	for i in roundi(most_s / Combat.TICK):
		if done.call():
			return true
		if d.finished:
			return false
		d.step()
	return done.call()


func _poses(d: Duel) -> Array:
	return d.enemies.map(func(e: Enemy) -> StringName: return d.pose_of(e).pose)


func _can_tap(d: Duel) -> bool:
	return d.attacks.can_obey({kind = &"target", uid = d.main.uid})


func _tap(d: Duel, e: Enemy) -> void:
	d.attacks.obey({kind = &"target", uid = e.uid})


func _false_one(d: Duel) -> Enemy:
	return d.enemies.filter(func(e: Enemy) -> bool: return e != d.main)[0]


## Quando ha cominciato a battere le palpebre ognuna, uid → istante, nella prima volta che succede.
func _first_blinks(d: Duel) -> Dictionary:
	var began := {}
	_until(d, func() -> bool:
		for e in d.enemies:
			if d.pose_of(e).pose == &"palpebre" and e.uid not in began:
				began[e.uid] = d.t
		return began.size() == 3)
	return began


func test_three_equal_figures() -> void:
	var d := _start()
	eq(d.enemies.size(), 3)
	ok(d.main in d.enemies)
	for e in d.enemies:
		eq([e.max_hp, e.r, e.marked], [d.main.max_hp, d.main.r, d.main.marked])
	for i in 3:
		var apart := absf(angle_difference(d.enemies[i].angle, d.enemies[(i + 1) % 3].angle))
		ok(apart > deg_to_rad(80.0), "mai due sotto lo stesso dito")


## Quella vera può essere una qualunque, dall'inizio e a ogni scambio.
func test_truth_can_be_anyone() -> void:
	var first := {}
	var stayed := 0
	var changed := 0
	for n in 24:
		var d := _start(n)
		first[d.enemies.find(d.main)] = true
		var before := d.main
		_until(d, func() -> bool: return d.swaps == 1)
		_until(d, func() -> bool: return _can_tap(d))
		if d.main == before:
			stayed += 1
		else:
			changed += 1
	eq(first.size(), 3)
	ok(stayed > 0 and changed > 0, "può restare la stessa o cambiare")


func test_she_blinks_late() -> void:
	for n in 6:
		var d := _start(n)
		var began := _first_blinks(d)
		eq(began.size(), 3)
		for e in d.enemies:
			near(began[e.uid] - began.values().min(), d.data.ritardo_s if e == d.main else 0.0, 0.051)


## Tra due palpebre di seguito passano circa tre secondi.
func test_blinks_repeat() -> void:
	var d := _start()
	_first_blinks(d)
	var first := d.t
	_until(d, func() -> bool: return &"palpebre" not in _poses(d))
	_first_blinks(d)
	near(d.t - first, d.data.palpebre_s, 0.051)


## Quando due battono le palpebre insieme la terza è già riconoscibile: chi la tocca subito ha ragione, anche se lei
## non le ha ancora battute.
func test_quick_eyes_are_right() -> void:
	for n in 9:
		for wait: int in [0, 4, 6, 8]:
			var d := _start(n)
			ok(_until(d, func() -> bool: return _poses(d).count(&"palpebre") == 2))
			var third := d.enemies[_poses(d).find(&"ferma")]
			for i in wait:
				d.step()
			_tap(d, third)
			_until(d, func() -> bool: return d.streak + d.wrong_taps > 0, 2.0)
			eq([d.main.uid, d.wrong_taps], [third.uid, 0], "dopo %d passi" % wait)
			ok(d.streak > 0)


## Ciò che si vede non dice altro: a parte le palpebre e i colpi ricevuti le tre fanno le stesse cose, negli stessi
## tempi, con la stessa forza e dagli stessi posti.
func test_nothing_else_gives_her_away() -> void:
	var strikers := {true: 0, false: 0}
	var blows := {true: 0, false: 0}
	var lasts := {}
	for n in 12:
		var d := _start(n)
		var spread := 2.0 * deg_to_rad(d.data.scarto_gradi) + 0.001
		var last := {}
		var strength := 0.0
		while not d.finished:
			d.attacks.forget_target()
			d.events.clear()
			d.step()
			for blow in d.events.filter(func(e: Dictionary) -> bool: return e.type == &"tower_hit"):
				if d.state.hp > 0.0:
					near(blow.amount, strength * d.data.colpo_max * d.health_at_open, 0.001, "la forza che si vede è quella vera")
					blows[blow.uid == d.main.uid] += 1
			var off: Array[float] = []
			for i in 3:
				off.append(angle_difference(d.enemies[0].angle + TAU * i / 3, d.enemies[i].angle))
				near(d.enemies[i].r, d.enemies[0].r, 0.0001, "alla stessa distanza")
			ok(off.max() - off.min() <= spread, "ognuna nel suo terzo di giro")
			for e in d.enemies:
				var seen := d.pose_of(e)
				for key: String in seen:
					ok(key in ["pose", "time_s", "lasts_s", "strength"], key)
				eq(seen.lasts_s, lasts.get_or_add(seen.pose, seen.lasts_s), seen.pose)
				if seen.pose != last.get(e.uid, seen.pose):
					ok(seen.time_s < 0.051, "ogni posa comincia da zero")
				if seen.pose == &"colpisce":
					strength = seen.strength
					if last.get(e.uid) != &"colpisce":
						strikers[e == d.main] += 1
				if seen.pose in [&"chiude", &"apre"]:
					ok(_poses(d).all(func(pose: StringName) -> bool: return pose == seen.pose), "insieme")
				last[e.uid] = seen.pose
	ok(strikers[true] > 0 and strikers[false] > 0, "colpisce anche quella vera, finché nessuno la guarda")
	ok(blows[true] > 0 and blows[false] > 0)


## Fissandola ogni colpo toglie più del precedente e nessuna colpisce il faro.
func test_staring_at_her() -> void:
	var d := _start()
	_first_blinks(d)
	_tap(d, d.main)
	_until(d, func() -> bool: return d.streak > 0, 1.0)
	ok(d.streak > 0)
	var health := d.state.hp
	d.events.clear()
	var swaps := d.swaps
	_until(d, func() -> bool: return d.swaps > swaps or d.pose_of(d.main).pose == &"chiude")
	var dealt := d.events.filter(func(e: Dictionary) -> bool: return e.type == &"hit").map(
			func(e: Dictionary) -> float: return e.amount)
	ok(dealt.size() >= 4)
	for i in dealt.size() - 1:
		ok(dealt[i + 1] > dealt[i] or i >= 9, "cresce fino al tetto, che arriva dopo dieci colpi")
	eq(d.state.hp, health)
	eq(d.successes, 1)
	ok(d.events.any(func(e: Dictionary) -> bool: return e.type == &"right_moment"))


## Le false non subiscono danno.
func test_false_ones_do_not_bleed() -> void:
	var d := _start()
	var other := _false_one(d)
	_until(d, func() -> bool: return _can_tap(d))
	_tap(d, other)
	_until(d, func() -> bool: return d.wrong_taps == 1, 1.0)
	eq(d.wrong_taps, 1)
	eq([other.hp, d.streak], [other.max_hp, 0])


## Toccare una falsa: quella risponde con un colpo annunciato, poi si scambiano subito.
func test_wrong_tap_is_answered() -> void:
	var d := _start()
	_first_blinks(d)
	_tap(d, d.main)
	_until(d, func() -> bool: return d.streak >= 3)
	var other := _false_one(d)
	var health := d.state.hp
	_tap(d, other)
	ok(_until(d, func() -> bool: return d.pose_of(other).pose == &"colpisce", 1.0))
	eq([d.streak, d.state.hp], [0, health], "la serie è persa, il colpo deve ancora arrivare")
	ok(not _can_tap(d), "correggersi in fretta non basta")
	ok(_until(d, func() -> bool: return d.state.hp < health, 1.5))
	ok(_until(d, func() -> bool: return _poses(d).all(func(p: StringName) -> bool: return p == &"chiude"), 1.0))


## Prima che si tradisca non è ancora nessuna: chi tocca senza aspettare le palpebre sbaglia sempre.
func test_guessing_before_the_blink() -> void:
	for n in 9:
		var d := _start(n)
		_until(d, func() -> bool: return _can_tap(d))
		_tap(d, d.enemies[n % 3])
		d.step()
		eq([d.wrong_taps, d.streak], [1, 0])


## L'eroe che sbaglia da solo non provoca niente: si perde già così.
func test_hero_alone_provokes_nothing() -> void:
	var d := _start()
	var other: Enemy
	# La prima volta può avere fortuna: si guarda dopo uno scambio.
	_until(d, func() -> bool: return d.swaps == 1)
	var waves := [0]
	ok(_until(d, func() -> bool:
		waves[0] += int(d.pose_of(d.main).pose == &"palpebre" and d.pose_of(d.main).time_s < 0.06)
		return _poses(d).has(&"falsa")))
	eq(waves[0], 2, "da sola esita finché non si è potuto guardare due volte")
	other = d.enemies[_poses(d).find(&"falsa")]
	ok(other != d.main)
	d.step()
	ok(d.pose_of(other).pose != &"colpisce")


## A ogni scambio l'ordine cade e nessuna si lascia toccare a occhi chiusi.
func test_swap_drops_the_order() -> void:
	var d := _start()
	_first_blinks(d)
	_tap(d, d.main)
	ok(d.attacks.has_order())
	ok(_until(d, func() -> bool: return d.pose_of(d.main).pose == &"chiude"))
	ok(not d.attacks.has_order())
	var angles := d.enemies.map(func(e: Enemy) -> float: return e.angle)
	var health := d.main.hp
	while not _can_tap(d):
		eq(d.main.hp, health)
		ok(_poses(d).all(func(p: StringName) -> bool: return p in [&"chiude", &"apre"]))
		d.step()
	for i in 3:
		ok(absf(angle_difference(angles[i], d.enemies[i].angle)) > 0.5, "si sono spostate")
	eq(d.main.hp, health, "la salute è una sola")
	for e in d.enemies:
		ok(e == d.main or e.hp == e.max_hp)


## Ogni colpo al faro è preceduto dal suo gesto, e mai insieme alle palpebre.
func test_blows_are_announced() -> void:
	for n in 5:
		var d := _start(n)
		var strike_began := -1.0
		var health := d.state.hp
		var blows: Array[float] = []
		while not d.finished and d.t < 80.0:
			d.step()
			var poses := _poses(d)
			ok(not (&"colpisce" in poses and &"palpebre" in poses), "due segnali insieme")
			ok(poses.count(&"colpisce") <= 1)
			if &"colpisce" not in poses:
				strike_began = -1.0
			elif strike_began < 0.0:
				strike_began = d.t
			if d.state.hp < health and not d.finished:
				near(d.t - strike_began, d.data.attesa_s, 0.051)
				blows.append(health - d.state.hp)
			health = d.state.hp
		ok(d.lost, "da solo perde")
		ok(d.t > 25.0, "ma c'è il tempo di capire")
		ok(blows[-1] > blows[0], "col tempo colpisce più forte")


func test_always_in_the_light() -> void:
	var seen := {}
	for n in 6:
		var d := _start(n)
		var player: DuelPlayer = DuelPlayer.create(&"riflessa", &"slow" if n % 2 == 0 else &"hint", n)
		while not d.finished and d.t < 120.0:
			var order := player.order(d)
			if not order.is_empty():
				d.attacks.obey(order)
			d.step()
			for e in d.enemies:
				ok(e.r <= d.light and e.r > 2.0)
				var pose: StringName = d.pose_of(e).pose
				seen[pose] = true
				ok(d.pose_of(e).time_s >= 0.0)
	for pose in POSES:
		ok(pose in seen, pose)
	eq(seen.size(), POSES.size())


## Le pose arrivano anche come eventi, una volta per ogni cambio.
func test_pose_events() -> void:
	var d := _start()
	var last := {}
	for i in 400:
		d.events.clear()
		d.step()
		for e in d.events:
			if e.type == &"pose":
				ok(last.get(e.uid) != e.pose)
				last[e.uid] = e.pose
	eq(last.size(), 3)


func _play(seed_: int, orders: Array) -> Array:
	var d: Riflessa = Duel.create(_state(seed_))
	var player := DuelPlayer.create(&"riflessa", &"hint", seed_)
	var replay := not orders.is_empty()
	var log: Array = []
	while not d.finished and d.t < 150.0:
		var order := {}
		if replay:
			if not orders.is_empty() and orders[0][0] == d.tick:
				order = orders.pop_front()[1]
		else:
			order = player.order(d)
		if not order.is_empty():
			log.append([d.tick, order])
			d.attacks.obey(order)
		d.step()
	return [log, d.events, d.state.hp, d.main.hp, d.t]


## Lo stesso duello rifatto dagli stessi ordini è identico.
func test_same_orders_same_duel() -> void:
	var first := _play(3, [])
	var again := _play(3, (first[0] as Array).duplicate())
	ok(first[0].size() > 3)
	eq(again[4], first[4])
	eq([again[2], again[3]], [first[2], first[3]])
	eq(again[1].size(), first[1].size())
	var strip := func(e: Dictionary) -> Array: return [e.type, e.uid, e.get("pose"), e.get("amount")]
	eq(again[1].map(strip), first[1].map(strip))


## Con un eroe che non fa quasi danno non si divide per zero.
func test_weakest_hero() -> void:
	Db.override("personaggi.veggente.danno", 0)
	var d := _start()
	ok(is_finite(d.main.max_hp) and d.main.max_hp >= 1.0)
	_until(d, func() -> bool: return d.finished, 20.0)
	Db.reset()
	ok(is_finite(d.main.hp))


## Toccare a caso appena si può non è un modo di vincere, né lo è toccarne sempre una sola.
func test_silly_ways_lose() -> void:
	for way in 3:
		var won := 0
		for n in 20:
			var d := _start(n)
			d.record_events = false
			var rng := RandomNumberGenerator.new()
			rng.seed = n
			while not d.finished and d.t < 150.0:
				if way == 0 and d.streak == 0 and d.tick % 6 == 0:
					var e: Enemy = d.enemies[rng.randi_range(0, 2)]
					if d.attacks.can_obey({kind = &"target", uid = e.uid}):
						_tap(d, e)
				elif way == 1 and d.attacks.can_obey({kind = &"target", uid = d.enemies[0].uid}):
					_tap(d, d.enemies[0])
				elif way == 2 and d.streak == 0 and _poses(d).has(&"falsa"):
					# Dopo aver visto l'eroe sbagliare da solo restano due.
					var at := _poses(d).find(&"falsa")
					_tap(d, d.enemies[(at + rng.randi_range(1, 2)) % 3])
				d.step()
			won += int(d.won)
		ok(won <= 2, "modo %d: %d su 20" % [way, won])


## Chi legge le palpebre vince.
func test_reading_her_wins() -> void:
	var won := 0
	for n in 10:
		var d := _start(n)
		d.record_events = false
		var player := DuelPlayer.create(&"riflessa", &"good", n)
		while not d.finished and d.t < 150.0:
			var order := player.order(d)
			if not order.is_empty():
				d.attacks.obey(order)
			d.step()
		won += int(d.won)
	ok(won >= 9, str(won))
