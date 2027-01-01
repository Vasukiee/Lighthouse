extends TestCase
## Easter egg: il gatto sul barile. Quando c'è, che cosa fa se lo si tocca, e che non si mette mai in mezzo.

const STEP := 0.05

var _play: Play
var _viewport: SubViewport
var _purrs := 0
var _hushes := 0


func test_it_comes_now_and_then() -> void:
	var s := RunState.new_run(1)
	s.upgrades[&"riserva"] = 1
	var came := 0
	for i in 4000:
		s.seed = i * 7919
		var on := TowerCat.comes(s)
		came += int(on)
		eq(TowerCat.comes(s), on, "riaperta la partita c'è ancora")
	ok(came > 850 and came < 1150, "circa uno su quattro: %d su 4000" % came)
	TowerCat.always = true
	s.upgrades[&"riserva"] = 0
	eq(TowerCat.comes(s), false, "senza barile non ha dove stare")
	TowerCat.always = false


func test_it_purrs_then_sulks_until_the_round_is_over() -> void:
	await _open()
	var cat := _play._cat
	_run(1.0)
	eq([cat.is_here, cat.modulate.a, cat.frame < TowerCat.LOOK], [true, 1.0, true], "dorme")
	_touch()
	_run(0.1)
	eq([_purrs, cat.frame / 2 * 2], [1, TowerCat.PURR])
	_touch()
	eq(_purrs, 1, "le fusa non si accavallano")
	_run(TowerCat.PURR_S + TowerCat.PATIENCE_S)
	ok(cat.frame < TowerCat.LOOK, "si riaddormenta")
	for i in TowerCat.TOO_MANY - 1:
		_touch()
	_run(TowerCat.PATIENCE_S + 0.1)
	_touch()
	eq(cat.is_sulking, false, "con calma non si offende")
	_run(TowerCat.PATIENCE_S + 0.1)
	for i in TowerCat.TOO_MANY:
		_touch()
	eq(_hushes, 1, "le fusa smettono")
	_run(0.1)
	eq([cat.is_sulking, cat.frame / 2 * 2], [true, TowerCat.SULK])
	var purrs := _purrs
	_run(10.0)
	_touch()
	eq([cat.is_sulking, _purrs], [true, purrs], "non passa da solo")
	_play.get_node("%Panel").ignite_requested.emit()
	_run(3.0)
	eq(cat.is_sulking, true, "nemmeno in combattimento")
	_play.controller.state.round += 1
	_run(0.1)
	eq(cat.is_sulking, false, "round nuovo, si ricomincia")
	_shut()


## In combattimento un tocco lì è un ordine come gli altri, e lui non si sveglia.
func test_it_never_takes_an_order() -> void:
	var all := 0
	for hero: StringName in [&"becchino", &"guardiano", &"veggente", &"pescatore"]:
		var told := []
		for here: bool in [true, false]:
			await _open()
			TowerCat.always = here
			var s := _play.controller.state
			if hero not in s.char_order:
				s.char_order[2] = hero
			s.char_order.erase(hero)
			s.char_order.push_front(hero)
			_play.get_node("%Panel").ignite_requested.emit()
			_run(Play.START_S + 3.0)
			eq(_play._cat.is_here, here)
			for i in TowerCat.TOO_MANY + 1:
				_play._tap_field(TowerCat.SEATS[0] + Vector2(0.0, -4.0))
			told.append(JSON.stringify(_play.controller._actions))
			all += _play.controller._actions.size()
			eq([_play._cat.is_sulking, _purrs], [false, 0], hero)
			_shut()
		eq(told[0], told[1], hero)
	ok(all > 0, "qualcuno un ordine lo prende")


func test_it_looks_at_a_boss() -> void:
	await _open()
	_play.get_node("%Panel").ignite_requested.emit()
	_run(Play.START_S + 1.0)
	var fight := _play.controller.combat
	fight.enemies.clear()
	fight.attackers_enabled = false
	for side: float in [0.0, PI]:
		fight.spawn(&"palombaro", side, 9.0)
		_run(0.1)
		eq(_play._cat.frame, TowerCat.LOOK + int(side == 0.0))
		_run(TowerCat.LOOK_S)
		ok(_play._cat.frame < TowerCat.LOOK, "una volta sola")
	_shut()


func test_it_does_not_touch_the_game() -> void:
	await _open()
	var before := JSON.stringify(_play.controller.state.to_dict())
	for i in 20:
		_touch()
		_run(0.3)
	eq(JSON.stringify(_play.controller.state.to_dict()), before)
	_play.pause()
	_play._cat.is_sulking = false
	_purrs = 0
	_touch()
	eq([_purrs, _play._cat.is_sulking], [0, false], "in pausa si tocca la pausa")
	_shut()


## Nelle Veglie, nei duelli e nella scena finale non c'è.
func test_when_it_stays_away() -> void:
	await _open()
	var s := _play.controller.state
	_run(1.0)
	eq([TowerCat.comes(s), _play._cat.modulate.a], [true, 1.0])
	_play.get_node("%Panel").ignite_requested.emit()
	_run(Play.START_S + 1.0)
	s.hp = 0.0
	_play._combat.finished = true
	_run(0.1)
	ok(_play._ending != null)
	_run(TowerCat.FADE_S + 0.1)
	eq(_play._cat.modulate.a, 0.0, "se ne va prima della scena finale")
	_shut()
	await _open()
	ok(_play.controller.skip_to_duel())
	_play.show_phase()
	_run(1.0)
	eq([_play._combat is Duel, _play._cat.modulate.a], [true, 0.0])
	_shut()


func _touch() -> void:
	_play._tap_field(_play._cat.position + Vector2(0.0, -4.0))


func _run(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		_play.advance(STEP)


func _open() -> void:
	TowerCat.always = true
	var tree := Engine.get_main_loop() as SceneTree
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(360, 808)
	tree.root.add_child(_viewport)
	_play = load("res://ui/play.tscn").instantiate()
	_play.controller = Play.debug_controller(7)
	_play.set_process(false)
	_viewport.add_child(_play)
	await tree.process_frame
	_play.set_process(false)
	_purrs = 0
	_hushes = 0
	_play._cat.hushed.connect(func() -> void: _hushes += 1)
	_play._cat.purred.connect(func() -> void: _purrs += 1)


func _shut() -> void:
	TowerCat.always = false
	_viewport.free()
