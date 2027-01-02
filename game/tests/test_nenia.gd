extends TestCase
## La Nenia e il suo velo. I numeri stanno in boss.json e cambiano con il bilanciamento: qui si leggono da lì, e si provano le
## regole.

const TICK := Combat.TICK
const STEP := 1.0 / 60.0
const HER := Veil.SINGER

var _arena: Arena
var _sfx: Sfx


# --- Quando arriva ---

func test_only_in_the_free_game() -> void:
	eq(Db.first_bosses(), [&"palombaro", &"soffio", &"banco"])
	for number: int in range(1, Nights.count() + 1) + [Maps.FIRST, Maps.FIRST + 1, Maps.FIRST + 2]:
		ok(HER not in Nights.bosses(number) + Nights.together(number), "notte %d" % number)
	var blocks := {}
	for order: Array in RunState.boss_orders():
		blocks[order.find(HER)] = true
	eq(blocks.size(), 4, "a ogni blocco, o mai")


func test_saved_orders() -> void:
	var data := RunState.new_run(3).to_dict()
	for case: Array in [[[HER, &"soffio", &"palombaro"], true], [[&"banco", HER, Wreck.SHIP], true], [[HER, HER, &"banco"], false]]:
		data.boss_order = Array(case[0], TYPE_STRING_NAME, &"", null)
		eq(SaveStore._value_problem(data) == "", case[1], str(case[0]))


## Con lei arrivano le creature comuni, come con gli altri boss.
func test_she_comes_with_the_crowd() -> void:
	var s := _state()
	var result := RoundGen.generate(s)
	eq(result.bosses, [HER])
	ok(result.groups.all(func(group: Dictionary) -> bool: return not group.enemies.is_empty()))
	s.hp = 1e6
	var c := Combat.new(s, result)
	c.step()
	eq(c.veil.singer.kind, HER)
	eq(c.wreck, null)


func test_data_problems() -> void:
	for case: Array in [["boss.nenia.canta", {ogni_s = 14.0}, "boss.nenia.canta: manca dura_s"],
			["boss.nenia.canta.dietro_m", [1.0], "dietro_m: servono due distanze"]]:
		Db.override(case[0], case[1])
		ok(case[2] in "\n".join(Db.validate()), "%s: %s" % [case[2], Db.validate()])
		Db.reset()


# --- Chi finisce nel velo ---

func test_who_falls_into_the_veil() -> void:
	var c := _combat()
	_kill(c, _add(c, &"naufrago"))
	_kill(c, _add(c, &"polena"))
	eq(c.veil.fallen, [&"naufrago", &"polena"], "nell'ordine in cui cadono")
	_kill(c, _add(c, &"larva"))
	var held := _add(c, &"naufrago")
	held.stun_t = 1.0
	_kill(c, held)
	eq(c.veil.fallen.size(), 2, "né chi nasce solo da altri, né chi è bloccato")
	_kill(c, _add(c, &"grappolo"))
	eq(c.veil.fallen[-1], &"grappolo")
	eq(_of(c, &"larva").size(), Db.enemy(&"grappolo").figli, "intanto si divide come sempre")


func test_without_her_nobody_comes_back() -> void:
	var c := _plain()
	_kill(c, _add(c, &"naufrago"))
	eq([c.veil, c.enemies.size()], [null, 0])


# --- Il canto ---

func test_the_song() -> void:
	var c := _combat()
	var her := c.veil.singer
	var song: Dictionary = her.data.canta
	_kill(c, _add(c, &"naufrago"))
	_kill(c, _add(c, &"levriero"))
	c.events.clear()
	_advance(c, song.ogni_s - TICK)
	eq([her.is_singing, her.songs], [false, 0])
	c.step()
	eq([her.is_singing, _count(c, &"song")], [true, 1])
	var at := her.r
	_advance(c, song.dura_s - TICK)
	eq([her.r, her.is_singing, c.enemies.size()], [at, true, 1], "canta ferma, e ancora nessuno")
	_advance(c, 2 * TICK)
	eq([her.is_singing, her.songs, c.veil.fallen.size()], [false, 1, 0])
	eq(c.enemies.map(func(e: Enemy) -> StringName: return e.kind), [HER, &"naufrago", &"levriero"])
	for e: Enemy in c.enemies.slice(1):
		ok(e.has_risen)
		near(e.hp, e.max_hp * song.quota_salute)
		near(e.max_hp, _add(c, e.kind).max_hp, 0.001, "la salute di sempre, in parte")
		ok(e.r > her.r and e.r <= her.r + song.dietro_m[1] + 0.1, "dietro di lei: %s, lei %s" % [e.r, her.r])
		ok(absf(angle_difference(e.angle, her.angle)) * e.r <= song.largo_m + 0.05, "in fila")


## Con il velo vuoto aspetta: comincia appena cade il primo.
func test_she_waits_for_the_first() -> void:
	var c := _combat()
	var her := c.veil.singer
	_advance(c, her.data.canta.ogni_s * 1.5)
	eq(her.is_singing, false)
	_kill(c, _add(c, &"naufrago"))
	c.step()
	eq(her.is_singing, true)


## Chi cade mentre canta si rialza con gli altri.
func test_the_last_moment_counts() -> void:
	var c := _singing()
	_kill(c, _add(c, &"polena"))
	_advance(c, c.veil.singer.data.canta.dura_s + TICK)
	eq(c.enemies.filter(func(e: Enemy) -> bool: return e.has_risen).size(), 2)


## Mentre canta si ferma tutto il resto: creature, eroi, ricariche e il tempo del round. Gli ordini si possono dare.
func test_the_world_stands_still() -> void:
	var s := _state()
	s.char_order.assign([&"guardiano", &"veggente", &"becchino"])
	s.hp = 1e5
	var c := Combat.new(s, {groups = [], bosses = []})
	c.spawn(HER, 0.7, 4.0)
	var near := c.spawn(&"naufrago", 2.0, 1.0)
	var far := c.spawn(&"levriero", 2.5, 5.0)
	near.max_hp = 1e6
	near.hp = 1e6
	far.max_hp = 1e6
	far.hp = 1e6
	c.veil.fallen.append(&"naufrago")
	_advance(c, 3.0)
	c.veil.sing_in(0.0)
	c.step()
	eq(c.veil.is_hushed(), true)
	var before := [c.t, s.hp, near.hp, far.hp, far.r, near.attack_t, c.veil.singer.hp, c.veil.singer.r]
	c.events.clear()
	c.attacks.obey({kind = &"target", uid = far.uid})
	_advance(c, c.veil.singer.data.canta.dura_s - TICK)
	eq([c.t, s.hp, near.hp, far.hp, far.r, near.attack_t, c.veil.singer.hp, c.veil.singer.r], before)
	eq(c.events.size(), 0, "non succede niente")
	eq([far.prev_r, near.prev_r], [far.r, near.r], "e sullo schermo nessuno trema")
	eq(c.attacks.ordered_target(), far, "l'ordine dato adesso vale dopo")
	_advance(c, 2.0)
	ok(c.t > before[0] and s.hp < before[1] and near.hp + far.hp < before[2] + before[3] and far.r < before[4], "poi riparte")


## Bloccata o spinta via non canta, e intanto il mondo va avanti.
func test_a_stuck_singer_frees_the_world() -> void:
	var c := _singing()
	var other := _add(c, &"naufrago")
	var at := other.r
	c.step()
	eq(other.r, at)
	c.veil.singer.stun_t = 1.0
	_advance(c, 1.0)
	ok(other.r < at - 0.5)
	at = other.r
	_advance(c, 0.2)
	eq(other.r, at, "poi riprende a cantare")
	c.push(c.veil.singer, 1.0)
	c.step()
	eq(c.veil.is_hushed(), c.veil.singer.push_left_m <= 0.0)


func test_a_stuck_singer_waits() -> void:
	var c := _singing()
	var her := c.veil.singer
	her.stun_t = 5.0
	_advance(c, 4.5)
	eq([her.is_singing, her.songs], [true, 0], "bloccata, il canto non va avanti")
	_advance(c, 0.6 + her.data.canta.dura_s)
	eq(her.songs, 1)


## Mentre viene su non cammina e non colpisce, ma non è bloccato: se cade adesso torna nel velo.
func test_rising() -> void:
	var c := _risen()
	var e := c.enemies[1]
	var at := e.r
	_advance(c, e.data.get("attesa_s", 0.0) + 0.5)
	eq([e.r, c.is_stuck(e)], [at, false])
	_advance(c, c.veil.singer.data.canta.si_alza_s)
	ok(e.r < at, "poi cammina")
	c = _risen()
	_kill(c, c.enemies[1])
	eq(c.veil.fallen.size(), 1)


## Ha già pagato la prima volta. E si può rialzare ancora.
func test_the_risen_pay_nothing() -> void:
	var c := _combat()
	var before := [c.state.oil, c.state.eyes]
	_kill(c, _add(c, &"naufrago"))
	var paid := [c.state.oil, c.state.eyes]
	ok(paid[0] > before[0] and paid[1] > before[1])
	for time in 3:
		_advance(c, c.veil.singer.data.canta.ogni_s + c.veil.singer.data.canta.dura_s + 2 * TICK)
		eq(_of(c, &"naufrago").size(), 1, "volta %d" % time)
		_kill(c, _of(c, &"naufrago")[0])
	eq([c.state.oil, c.state.eyes], paid)


# --- Il Cerusico ---

## Da solo colpisce lei invece di inseguire i più deboli, e si volta solo verso chi sta per toccare il faro. Agli ordini
## obbedisce come sempre, e senza di lei non cambia niente.
func test_the_healer_goes_for_her() -> void:
	var s := _state()
	s.char_order.assign([&"veggente", &"cerusico", &"becchino"])
	s.hp = 1e6
	var c := Combat.new(s, {groups = [], bosses = []})
	eq(s.active(), &"cerusico")
	var her := c.spawn(HER, 0.7, 2.5)
	var weak := c.spawn(&"naufrago", 2.0, 2.5)
	c.step()
	eq(c.attacks.targets()[0], her)
	weak.r = Attacks.AT_THE_DOOR_M
	eq(c.attacks.targets()[0], weak, "sta per toccare il faro")
	weak.r = 2.5
	c.attacks.obey({kind = &"target", uid = weak.uid})
	eq(c.attacks.targets()[0], weak, "l'ordine")
	c.attacks.obey({kind = &"auto"})
	eq(c.attacks.targets()[0], her)
	her.r = 12.0
	eq(c.attacks.targets()[0], weak, "lei è al buio")
	her.r = 2.5
	_kill(c, her)
	var strong := c.spawn(&"granchio", 2.2, 2.0)
	strong.lit = true
	eq(c.attacks.targets()[0], weak, "caduta lei, il più debole")


# --- Il congedo ---

func test_farewell() -> void:
	var c := _risen()
	var stays := _add(c, &"polena")
	_kill(c, _add(c, &"naufrago"))
	var oil := c.state.oil
	var kills: int = c.tally.get(&"naufrago").kills
	c.events.clear()
	_kill(c, c.veil.singer)
	eq(c.events.filter(func(event: Dictionary) -> bool: return event.type == &"farewell")[0].uids.size(), 1)
	c.step()
	eq(c.enemies, [stays] as Array[Enemy], "chi non era mai caduto resta")
	eq([c.veil.singer, c.veil.fallen], [null, [] as Array[StringName]])
	eq(c.state.oil, oil + Db.boss(HER).olio, "solo il suo")
	eq(c.tally[&"naufrago"].kills, kills, "non li ha uccisi nessuno")
	_kill(c, stays)
	c.step()
	eq([c.won, c.enemies.size()], [true, 0], "e nessuno torna più")


## Se restavano solo quelli che aveva rialzato, il round finisce con lei.
func test_the_round_ends_with_her() -> void:
	var c := _risen()
	_kill(c, c.veil.singer)
	c.step()
	eq([c.finished, c.won], [true, true])


## Il simulatore ha un combattimento suo, più veloce: con lei dà lo stesso risultato.
func test_fast_combat_is_the_same() -> void:
	var results: Array[Dictionary] = []
	for kind: GDScript in [Combat, FastController.FastCombat]:
		var s := _state()
		s.hp = 1e5
		var c: Combat = kind.new(s, RoundGen.generate(s))
		_advance(c, 60.0)
		results.append({hp = s.hp, songs = c.tally, t = c.t, uids = c._last_uid,
				places = c.enemies.map(func(e: Enemy) -> Array: return [e.kind, e.r, e.angle, e.hp])})
	eq(results[0], results[1])


# --- Come si vede e si sente ---

func test_her_face() -> void:
	var c := await _show_with(3)
	var her := c.veil.singer
	var view: EnemyView = _arena.views[her.uid]
	eq([view.body.self_modulate.a, view.eyes.self_modulate.a, view._scratches], [0.0, 0.0, null], "a quadretti non si vede niente")
	eq(_cracks(view), 0.0)
	for song in range(1, 8):
		c.veil.sing_in(0.0)
		if c.veil.fallen.is_empty():
			c.veil.fallen.append(&"naufrago")
		c.step()
		_show(c)
		ok(_number(view) in range(WaxView.SONG.x, WaxView.SONG.x + WaxView.SONG.y), "canta: " + view._wax._shown)
		_advance(c, her.data.canta.dura_s * 0.6)
		_show(c)
		near(_cracks(view), minf(song, EnemyView.SCRATCHES), 0.001, "una crepa in più, canto %d" % song)
		_advance(c, her.data.canta.dura_s * 0.4 + TICK)
		_show(c)
		ok(_number(view) not in range(WaxView.SONG.x, WaxView.SONG.x + WaxView.SONG.y), "ha finito: " + view._wax._shown)
		near(_cracks(view), minf(song, EnemyView.SCRATCHES), 0.001, "e resta")
	_end()


## Avanza a strattoni: la figura cambia con la strada, e chi è fermo non si muove. Bloccata mentre canta, si spezza.
func test_she_drags_herself() -> void:
	var c := await _show_with(1)
	var her := c.veil.singer
	var view: EnemyView = _arena.views[her.uid]
	var seen := {}
	for i in 120:
		her.r = 6.0 - i * 0.02
		her.prev_r = her.r
		_show(c)
		seen[view._wax._shown] = true
		ok(absf(WaxView.ahead(view._walked_px)) < WaxView.WALK_PX / 2.0, "mai lontana da dov'è davvero")
	ok(seen.size() >= 10, "tante figure: %d" % seen.size())
	var still := view._wax._shown
	for i in 5:
		_show(c)
	eq(view._wax._shown, still)
	c.veil.sing_in(0.0)
	_advance(c, 0.5)
	_show(c)
	her.stun_t = 2.0
	_advance(c, 2 * TICK)
	_show(c)
	ok(_number(view) in range(WaxView.BROKEN.x, WaxView.BROKEN.x + WaxView.BROKEN.y), "interrotta: " + view._wax._shown)
	_end()


## Chi si rialza è una sagoma sotto il velo con gli occhi di prima, e nessuno copre un altro.
func test_the_risen_wear_the_veil() -> void:
	var c := await _show_with(0)
	for kind: StringName in WaxView.SHAPES:
		c.veil.fallen.append(kind)
	c.veil.sing_in(0.0)
	_advance(c, c.veil.singer.data.canta.dura_s + 3 * TICK)
	_show(c)
	var standing := c.enemies.filter(func(e: Enemy) -> bool: return e.has_risen)
	eq(standing.size(), WaxView.SHAPES.size())
	for e: Enemy in standing:
		ok(_arena.views[e.uid].is_veiled(), e.kind)
		eq(_arena.views[e.uid].eyes.self_modulate.a, 0.0, "gli occhi aspettano che sia in piedi")
	_advance(c, c.veil.singer.data.canta.si_alza_s + TICK)
	_show(c)
	for e: Enemy in standing:
		var view := _arena.views[e.uid]
		eq([view.eyes.self_modulate.a, view.eyes.texture], [1.0, EnemyView.art(e.kind, "occhi")], e.kind)
		ok("cammina" in view._wax._shown, view._wax._shown)
		for other: Enemy in standing:
			if other.uid < e.uid:
				var apart := view.position.distance_to(_arena.views[other.uid].position)
				ok(apart > 9.0, "%s e %s: %.0f pixel" % [e.kind, other.kind, apart])
	# Al faro sono dove dicono le regole.
	for e: Enemy in standing:
		near(_arena.views[e.uid].fanned(0.0), 0.0)
	_end()


## Di ogni movimento c'è almeno una figura, e tutte stanno nei loro fogli. Si caricano prima del suo round e poi si lasciano.
func test_the_sheets() -> void:
	WaxView.drop_sheets()
	WaxView.ask()
	eq(WaxView.is_loaded(), false, "chiederle non ferma il gioco")
	WaxView.load_sheets()
	ok(WaxView.is_loaded())
	for from: Vector2i in [WaxView.WALK, WaxView.IDLE, WaxView.SONG, WaxView.AFTER, WaxView.BROKEN]:
		eq(WaxView.figure("lei", from.x), "lei_%03d" % from.x, "il movimento comincia dalla sua prima figura")
	for id: String in WaxView._figures:
		for sheet: String in WaxView._figures[id]:
			var at: Array = WaxView._figures[id][sheet]
			var page: Texture2D = WaxView._sheets[WaxView.DIR + "%s_%d.webp" % [sheet, at[0]]]
			ok(Rect2(Vector2.ZERO, page.get_size()).encloses(Rect2(at[1], at[2], at[3], at[4])), id)
	var bytes := 0
	for page: Texture2D in WaxView._sheets.values():
		bytes += page.get_width() * page.get_height() * 4
	ok(bytes < 40 << 20, "memoria: %d MB" % (bytes >> 20))
	WaxView.drop_sheets()
	eq(WaxView.is_loaded(), false)


## Gli occhi nel velo si aprono uno dopo l'altro: alla fine del canto sono aperti tutti.
func test_the_veil_counts_them() -> void:
	var c := await _show_with(5)
	eq([_arena._veil._fallen.size(), _arena._veil.open_count()], [5, 0])
	c.veil.sing_in(0.0)
	var open: Array[int] = []
	while c.veil.singer.songs == 0:
		c.step()
		_show(c)
		if c.veil.singer.is_singing and (open.is_empty() or _arena._veil.open_count() != open[-1]):
			open.append(_arena._veil.open_count())
	eq(open, [0, 1, 2, 3, 4, 5])
	for i in VeilView.SPOTS.size():
		for j in i:
			var apart := (_arena._veil.place(i) - _arena._veil.place(j)).abs()
			ok(apart.length() >= 8.0, "%d e %d non si coprono: %s" % [i, j, apart])
	_end()


## Il mare e gli occhi delle creature si fermano con il resto, e poi ripartono.
func test_the_sea_holds_its_breath() -> void:
	var c := await _show_with(1)
	var e := _add(c, &"falena")
	e.r = 6.0
	for i in 30:
		c.step()
		_show(c)
	c.veil.sing_in(0.0)
	c.step()
	for i in 12:
		_show(c)
	eq(_arena._sea, 0.0)
	var life := _arena._life
	var weather := _arena._weather_time
	for i in 10:
		c.step()
		_show(c)
	eq([_arena._life, _arena._weather_time], [life, weather])
	_advance(c, c.veil.singer.data.canta.dura_s)
	for i in 30:
		_show(c)
	eq(_arena._sea, 1.0)
	ok(_arena._life > life)
	_end()


## Perde colore il campo, non l'interfaccia: mentre lei canta gli ordini si danno lo stesso. E una pagina aperta resta sopra a
## tutti, anche a lei.
func test_only_the_field_turns_grey() -> void:
	for gentle: bool in [false, true]:
		var c := await _show_with(1)
		_arena.gentle = gentle
		var other := _add(c, &"naufrago")
		other.r = 4.0
		_show(c)
		c.veil.sing_in(0.0)
		c.step()
		_show(c)
		ok(_arena._grey != null, "canta")
		var grey := _plane(_arena._grey)
		for item: CanvasItem in _arena.find_children("*", "CanvasItem", true, false):
			ok(_plane(item) < 0, "%s sta sotto l'interfaccia" % item.name)
		var her: EnemyView = _arena.views[c.veil.singer.uid]
		ok(_plane(her._wax._body) > grey and _plane(_arena._veil) > grey, "lei e il velo restano a colori")
		ok(_plane(_arena.views[other.uid].body) < grey and _plane(_arena.tower) < grey, "gli altri no")
		_advance(c, c.veil.singer.data.canta.dura_s + TICK)
		for i in 60:
			_show(c)
		eq([_arena._grey == null, _arena.z_index, her.z_index], [true, 0, 0], "poi tutto come prima")
		_end()


## Chi cade chiude gli occhi e scivola al suo posto nel velo. A ×4 ci mette la metà.
func test_the_fallen_slide_in() -> void:
	for speed: int in [1, 4]:
		var c := await _show_with(1)
		_arena.pace.speed = speed
		var e := _add(c, &"naufrago")
		e.r = 4.0
		e.prev_r = 4.0
		_show(c)
		var from: Vector2 = _arena.views[e.uid].position
		_kill(c, e)
		c.step()
		_show(c)
		var veil := _arena._veil
		ok(veil.eyes_at(1).distance_to(from) < 1.0 and veil.is_open(1), "parte da dov'era, a occhi aperti")
		ok(veil.eyes_at(0) == veil._at + veil.place(0) and not veil.is_open(0), "chi c'era già non si muove")
		var seconds := 0.0
		while not veil._arriving.is_empty() and seconds < 3.0:
			seconds += STEP
			_arena.advance(STEP)
		near(seconds, VeilView.SLIDE_S / (1.0 if speed == 1 else 2.0), 0.05)
		ok(veil.eyes_at(1) == veil._at + veil.place(1) and not veil.is_open(1))
		_end()


## Il velo fa parte di lei: i posti restano fermi rispetto a lei, da qualunque lato arrivi, e si specchiano con lei.
func test_a_veil_of_her_own() -> void:
	for angle: float in [0.0, PI]:
		var c := await _show_with(3, angle)
		var spot := VeilView.SPOTS[2]
		eq(_arena._veil.place(2), Vector2(-spot.x if angle == 0.0 else spot.x, spot.y))
		_end()


## Chi aveva rialzato si ricorica, uno dopo l'altro e senza polvere. Tutto finisce con lei, in tempo vero anche a ×4.
func test_they_lie_down() -> void:
	for speed: int in [1, 4]:
		var c := await _show_with(4)
		_arena.pace.speed = speed
		c.veil.sing_in(0.0)
		_advance(c, c.veil.singer.data.canta.dura_s + 3 * TICK)
		_show(c)
		var standing := c.enemies.filter(func(e: Enemy) -> bool: return e.has_risen)
		eq(standing.size(), 4)
		var views := standing.map(func(e: Enemy) -> EnemyView: return _arena.views[e.uid])
		_kill(c, c.veil.singer)
		c.step()
		_show(c)
		ok(views.all(func(view: EnemyView) -> bool: return view.is_lying() and view in _arena._dying))
		ok(&"dust" not in _arena.effects.kinds())
		var seconds := 0.0
		var left: Array[int] = []
		while not _arena._dying.is_empty() and seconds < 6.0:
			seconds += STEP
			_arena.advance(STEP)
			if left.is_empty() or left[-1] != _arena._dying.size():
				left.append(_arena._dying.size())
		eq(left, [5, 4, 3, 2, 1, 0], "uno alla volta, lei per ultima")
		near(seconds, VeilView.PART_S, 0.1)
		_arena.advance(0.1)
		eq(_arena._veil, null)
		_end()


func test_sounds() -> void:
	var c := await _show_with(2)
	_sfx = Sfx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(_sfx)
	c.events.clear()
	c.veil.sing_in(0.0)
	c.step()
	_sfx.react(c.events, c)
	eq(_sfx.voices_of(&"canto_1").size(), 1)
	c.events.clear()
	_advance(c, c.veil.singer.data.canta.dura_s + TICK)
	_sfx.pace.speed = 4
	_sfx.react(c.events, c)
	eq([_sfx.voices_of(&"canto_1").size(), _sfx.voices_of(&"verso_naufrago").size()], [0, 0], "chi si rialza non si annuncia")
	c.events.clear()
	_kill(c, c.veil.singer)
	_sfx.react(c.events, c)
	eq(_sfx.voices_of(&"morte").size(), 0, "di lei resta il carillon")
	_sfx.stop_effects()
	_sfx.free()
	_end()


## La giostra: calma, poi a ogni canto piena e mezzo tono più su. Caduta lei si scarica, e poi torna la musica di prima.
func test_the_carousel() -> void:
	var c := _combat()
	var carousel := Carousel.new()
	eq(carousel.follow(0.1, null), &"")
	eq([carousel.follow(0.1, c), carousel.parts(), carousel.pitch()], [Carousel.SONG, Carousel.CALM, 1.0])
	for song in range(1, 9):
		c.veil.singer.songs = song
		eq([carousel.follow(0.1, c), carousel.parts()], [Carousel.SONG, Carousel.FULL])
		near(carousel.pitch(), pow(2.0, mini(song, Carousel.HIGHEST) / 12.0), 0.0001)
	_kill(c, c.veil.singer)
	eq(carousel.follow(0.1, c), Carousel.END)
	var seconds := 0.1
	while carousel.follow(0.1, c) == Carousel.END and seconds < 20.0:
		seconds += 0.1
	near(seconds, Carousel.END_S / carousel.pitch(), 0.2)
	eq(carousel.follow(0.1, c), &"")
	eq(Carousel.new().follow(0.1, _plain()), &"", "senza di lei non c'entra")


# --- Attrezzi ---

## Il numero della figura che si vede.
## Su che piano si disegna, contando chi lo contiene. L'interfaccia è a 0, e dopo il campo.
func _plane(item: CanvasItem) -> int:
	var result := 0
	while item != null:
		result += item.z_index
		item = item.get_parent() as CanvasItem if item.z_as_relative else null
	return result


func _number(view: EnemyView) -> int:
	return view._wax._shown.right(3).to_int()


func _cracks(view: EnemyView) -> float:
	var count: Variant = (view._wax._light.material as ShaderMaterial).get_shader_parameter("cracks")
	return count if count != null else 0.0


func _state() -> RunState:
	var s := RunState.new_run(5)
	s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	s.boss_order.assign([&"banco", HER, &"soffio"])
	s.round = 10
	s.light_mode = &"media"
	return s


func _plain() -> Combat:
	var s := _state()
	s.hp = 1e6
	var c := Combat.new(s, {groups = [], bosses = []})
	c.attackers_enabled = false
	return c


## Solo lei, lontana.
func _combat() -> Combat:
	var c := _plain()
	c.spawn(HER, 0.7, 13.0)
	return c


## Canta, con uno nel velo.
func _singing() -> Combat:
	var c := _combat()
	_kill(c, _add(c, &"naufrago"))
	c.veil.sing_in(0.0)
	c.step()
	return c


## Ha appena finito di cantare, e uno si sta rialzando.
func _risen() -> Combat:
	var c := _singing()
	_advance(c, c.veil.singer.data.canta.dura_s + TICK)
	eq(c.enemies.size(), 2)
	return c


func _add(c: Combat, kind: StringName) -> Enemy:
	return c.spawn(kind, 2.0, 12.0)


func _kill(c: Combat, e: Enemy) -> void:
	c.damage(e, e.hp + e.data.get("corazza", 0.0), &"becchino")


func _of(c: Combat, kind: StringName) -> Array[Enemy]:
	return c.enemies.filter(func(e: Enemy) -> bool: return e.kind == kind)


func _count(c: Combat, type: StringName) -> int:
	return c.events.filter(func(event: Dictionary) -> bool: return event.type == type).size()


func _advance(c: Combat, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		c.step()


## Il campo con lei a cinque metri e tanti nel velo.
func _show_with(count: int, angle := 0.7) -> Combat:
	var tree := Engine.get_main_loop() as SceneTree
	_arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(_arena)
	# Nel primo fotogramma del processo la scena non è ancora pronta.
	await tree.process_frame
	_arena.set_process(false)
	var c := _plain()
	c.spawn(HER, angle, 5.0)
	for i in count:
		c.veil.fallen.append(&"naufrago")
	_arena.bind(c)
	_show(c)
	return c


func _show(c: Combat) -> void:
	_arena.react(c.events)
	c.events.clear()
	_arena.sync(1.0)
	_arena.advance(STEP)


func _end() -> void:
	_arena.free()
