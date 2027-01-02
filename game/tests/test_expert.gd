extends NightsCase
## L'Esperto: le sue tre regole, i salvataggi e i progressi. Il resto è della notte vera.

const TEAM: Array[StringName] = [&"guardiano", &"becchino"]


func test_numbers() -> void:
	eq([Expert.number(1), Expert.number(30), Expert.base(209), Expert.base(9), Expert.base(0)], [201, 230, 9, 9, 0])
	for night: int in [0, 1, 30, 101, 102, 200, 231]:
		eq(Expert.is_on(night), false, str(night))
	for night in range(1, Nights.count() + 1):
		var number := Expert.number(night)
		eq([Expert.is_on(number), Maps.is_map(number), RunState.new_run(1, number).kind()], [true, false, RunState.Kind.NIGHT])
		eq([Nights.teams(number), Nights.bosses(number), Nights.together(number), Nights.rule_ids(number), Nights.upgrades(number)],
				[Nights.teams(night), Nights.bosses(night), Nights.together(night), Nights.rule_ids(night), Nights.upgrades(night)],
				"notte %d" % night)


func test_levels_are_its_own() -> void:
	Db.override("notti.9.esperto.da", 6)
	Db.override("notti.9.esperto.a", 15)
	eq([Nights.enemy_level(209, 1), Nights.enemy_level(209, 10)], [6.0, 15.0])
	eq(Nights.enemy_level(9, 1), float(Db.night(9).da))
	Db.reset()
	eq(Nights.enemy_level(209, 1), float(Db.night(9).esperto.da), "i dati di prima non restano in memoria")


func test_blows_count_double() -> void:
	for kind: StringName in [&"naufrago", &"palombaro"]:
		var lost := []
		for night: int in [9, 209]:
			var c := _empty(night)
			c.spawn(kind, 1.0, 0.5)
			while c.state.hp == c.state.max_hp():
				c.step()
			lost.append(c.state.max_hp() - c.state.hp)
		near(lost[1], 2.0 * lost[0], 0.001, kind)


# --- Le squadre e le partite ---

func test_health_follows_the_team() -> void:
	Db.override("esperto.9.squadre.guardiano becchino", 1.5)
	Db.override("esperto.9.partite", {})
	var usual := {}
	for case: Array in [[9, TEAM, 1.0], [209, TEAM, 1.5], [209, [&"becchino", &"guardiano"], Db.expert_night(9).squadre["becchino guardiano"]]]:
		var c := _empty(case[0])
		c.state.char_order.assign(case[1])
		c = Combat.new(c.state, {bosses = [], groups = []})
		for kind: StringName in [&"larva", &"soffio"]:
			var health: float = c.spawn(kind, 1.0, 5.0).max_hp / c._health_multiplier(kind == &"soffio")
			near(health, usual.get_or_add(kind, health) * case[2], 0.001, "%s %s" % [case, kind])
	eq(Expert.health(RunState.new_run(1, 209)), 1.0, "prima di scegliere la squadra")
	Db.override("esperto.9.partite", {"70": 1.2, "80": 0.9})
	var s := RunState.new_run(2, 209)
	s.char_order.assign(TEAM)
	near(Expert.health(s), 1.5 * 1.2, 0.001, "si sommano squadra e partita")
	s.seed = 3
	near(Expert.health(s), 1.5 * 0.9, 0.001)


## Due partite con lo stesso posto nell'elenco sono uguali, ma il loro seme resta diverso: scoperte e obiettivi lo usano.
func test_draws_come_from_the_list() -> void:
	Db.override("esperto.9.partite", {"70": 1.0, "80": 1.0, "90": 1.0})
	eq([Expert.draw(209, 3), Expert.draw(209, 4), Expert.draw(209, -1), Expert.draw(9, 3), Expert.draw(0, 3)], [70, 80, 90, 3, 3])
	var waves := [3, 6, 4].map(func(number: int) -> Dictionary:
		var c := RunController.new()
		c.start(number, 209)
		eq(c.state.seed, number)
		return RoundGen.generate(c.state))
	eq(waves[0], waves[1])
	ok(waves[0] != waves[2])
	for i in 50:
		eq(Expert.draw(209, Expert.new_seed(209, [3, 4])), 90, "né l'ultima finita né quella lasciata")
	Db.override("esperto.9.partite", {})
	eq(Expert.draw(209, 3), 3)
	Expert.new_seed(209, [3, 4])


## Ogni notte ha abbastanza partite da non impararle, e una di quelle scelte si vince davvero con ogni squadra.
func test_every_night_has_its_draws() -> void:
	for night in range(1, Nights.count() + 1):
		ok(Db.expert_night(night).partite.size() >= 40, "notte %d" % night)
	for night: int in [1, 5]:
		eq(preload("res://sim/winnable.gd").losing_team(Expert.number(night), 0, 80), -1, "notte %d" % night)


## Una partita che nessuno può vincere, o che vince chi non tocca niente, non va bene.
func test_a_bad_draw_is_found() -> void:
	var winnable := preload("res://sim/winnable.gd")
	Db.override("esperto.5.partite", {"1": 5.0})
	eq(winnable.losing_team(205, 0, 2), 0, "troppo dura")
	Db.override("esperto.5.partite", {"1": 0.05})
	eq(winnable.losing_team(205, 0, 2, {0: 1}), 0, "la vince chi non tocca niente")


# --- La luce ---

func test_never_the_same_light_twice() -> void:
	var c := _in_prep(209, 1, TEAM)
	eq(c.state.light_mode, &"larga")
	eq(c.state.lights_now(), Db.LIGHT_MODES, "la prima volta sono libere")
	_win(c)
	eq([c.state.light_mode, c.state.lights_now()], [&"media", [&"stretta", &"media"]], "passa alla più larga che può")
	eq([c.set_light(&"larga"), c.state.light_mode], [false, &"media"])
	ok(c.set_light(&"stretta"))
	_win(c)
	eq([c.state.light_mode, c.state.lights_now()], [&"larga", [&"media", &"larga"]])
	_win(c)
	_win(c)
	_win(c)
	eq([c.state.round, c.state.phase, c.state.lights_used], [6, &"card", [&"larga", &"stretta", &"larga", &"media", &"larga"]])
	eq([c.state.light_mode, c.state.lights_now()], [&"media", [&"stretta", &"media"]], "vale anche per l'eroe dopo")


func test_light_where_the_night_limits_it() -> void:
	for case: Array in [[212, [&"larga", &"media", &"larga"]], [220, [&"stretta", &"stretta", &"stretta"]]]:
		var c := _in_prep(case[0], 1)
		for i in 3:
			_win(c)
		eq(c.state.lights_used.slice(0, 3), case[1] if Nights.light_modes(case[0]).size() > 1 else [c.state.light_mode, c.state.light_mode, c.state.light_mode], str(case[0]))
	var usual := _in_prep(9, 1, TEAM)
	_win(usual)
	eq(usual.state.light_mode, &"larga", "in Normale non cambia niente")


func test_saves() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(209, 1, TEAM, store)
	_win(c)
	_win(c)
	eq(store.load_run(RunState.Kind.NIGHT), c.state.to_dict(), store.last_error)
	c.choose_artifact(&"")
	c.ignite()
	eq(store.load_run(RunState.Kind.NIGHT).get("phase"), &"combat", store.last_error)
	for change: Dictionary in [{phase = &"prep", light_mode = c.state.lights_used[-1]}, {aid = true}, {night = 231},
			{lights_used = _names([&"larga", &"larga"])}]:
		store.save_run(c.state.to_dict().merged(change, true))
		eq(store.load_run(RunState.Kind.NIGHT), {}, str(change))
		ok(store.last_error.ends_with(": valore impossibile"), store.last_error)
	# A notte vinta ciò che resta sul disco, se il profilo non si era potuto scrivere, è buono.
	var won := c.state.to_dict().merged({phase = &"won", round = 10, light_mode = &"larga",
			lights_used = _names([&"larga", &"media", &"larga", &"media", &"larga", &"media", &"larga", &"media", &"larga"])}, true)
	store.save_run(won)
	eq(store.load_run(RunState.Kind.NIGHT), won, store.last_error)


## In corso c'è una notte sola: cominciarne una in Esperto prende il posto dell'altra.
func test_one_night_at_a_time() -> void:
	var store := SaveStore.new(temp_dir())
	RunController.new(store).start(1, 9)
	RunController.new(store).start(2, 209)
	eq(store.load_run(RunState.Kind.NIGHT).night, 209)


# --- I boss ---

func test_palombaro_leaves_twice() -> void:
	var c := _empty(209)
	var boss := c.spawn(&"palombaro", 1.0, 5.0)
	for i in 2:
		c.events.clear()
		c.damage(boss, 1e6, &"becchino")
		near(boss.hp, boss.max_hp * [0.6667, 0.3333][i], 0.001)
		eq([boss.act, boss.r, boss.lit, boss.bands_entered.is_empty()], [i + 1, 11.0, false, true])
		for tick in 60:
			c.step()
		eq(_types_of(c).filter(func(type: StringName) -> bool: return type in [&"dive", &"back"]), [&"dive", &"back"], "volta %d" % i)
	c.damage(boss, 1e6, &"becchino")
	eq(c.enemies.size(), 0)


func test_banco_divides_three_times() -> void:
	var c := _empty(209)
	c.spawn(&"banco", 1.0, 6.0)
	for pieces: int in [2, 4, 8]:
		for e in c.enemies.duplicate():
			if e.is_boss:
				c.damage(e, e.hp / 2.0 + 0.001, &"becchino")
		eq(c.enemies.filter(func(e: Enemy) -> bool: return e.is_boss).size(), pieces)


func test_soffio_breathes_faster() -> void:
	var c := _empty(209)
	var boss := c.spawn(&"soffio", 1.0, 5.0)
	boss.stun_t = 1000.0
	for i in roundi(24.5 / Combat.TICK):
		c.step()
	eq(_types_of(c).count(&"blow"), 4, "uno ogni 6 secondi")
	eq(Db.boss(&"soffio").accorcia_ogni_s, 9.0, "in Normale resta com'era")


# --- I progressi ---

func test_progress() -> void:
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	for night in range(1, Nights.count() + 1):
		eq([Campaign.is_expert_open(profile), Campaign.is_open(profile, 201)], [false, false], "dopo %d" % (night - 1))
		_end(profile, night, &"won")
	# Poi una alla volta, dalla prima.
	for night in range(1, Nights.count() + 1):
		eq(_open_experts(profile), range(1, night + 1), "vinte %d" % (night - 1))
		_end(profile, Expert.number(night), &"lost")
		eq(_open_experts(profile), range(1, night + 1), "persa la %d" % night)
		_end(profile, Expert.number(night), &"won")
	eq([_open_experts(profile), Campaign.is_open(profile, 231)], [range(1, Nights.count() + 1), false])


## Chi ne ha vinte saltando, quando erano tutte aperte, le tiene, e ha aperta anche quella dopo.
func test_wins_out_of_order_stay() -> void:
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	for night in range(1, Nights.count() + 1):
		_end(profile, night, &"won")
	for i in 5:
		_end(profile, 209, &"lost")
	eq([Campaign.may_have_aid(profile, 209), Campaign.may_have_aid(profile, 9), profile.campagna.sconfitte], [false, false, {}])
	_end(profile, 209, &"won")
	eq([Campaign.is_won(profile, 209), Campaign.is_won(profile, 208)], [true, false])
	eq(profile.campagna.vinte.esperto, {9: false})
	eq(profile.campagna.vinte.normale.size(), Nights.count())
	_end(profile, 209, &"lost")
	eq(Campaign.is_won(profile, 209), true)
	eq(_open_experts(profile), [1, 9, 10])
	store.save_profile(profile)
	eq(store.profile().campagna, profile.campagna)


## Le notti della campagna che si possono giocare in Esperto.
func _open_experts(profile: Dictionary) -> Array:
	return range(1, Nights.count() + 1).filter(func(night: int) -> bool:
		return Campaign.is_open(profile, Expert.number(night)))


## Chi gioca nelle simulazioni non sceglie mai una luce spenta: le partite finiscono, e senza avvisi.
func test_bots_follow_the_rule() -> void:
	for night: int in [202, 212, 220]:
		for bot: RefCounted in [BotReasoned.new(), BotAttentive.new(), BotRandom.new(3), BotIdle.new()]:
			var c := RunController.new()
			var record: Dictionary = preload("res://sim/simulate.gd").play(c, 5, Nights.teams(night)[0], Nights.bosses(night), bot, night)
			eq(Expert.has_repeats(night, c.state.lights_used), false, "%d %s" % [night, record.lamps])


func _end(profile: Dictionary, night: int, phase: StringName) -> void:
	var s := RunState.new_run(randi(), night)
	s.phase = phase
	Campaign.record_end(profile, s)


func _empty(night: int) -> Combat:
	var s := RunState.new_run(5, night)
	s.char_order.assign(TEAM)
	var c := Combat.new(s, {bosses = [], groups = []})
	c.attackers_enabled = false
	return c


func _types_of(c: Combat) -> Array:
	return c.events.map(func(event: Dictionary) -> StringName: return event.type)
