extends FlowCase
## Le mosse dei boss nel bestiario: cosa succede in ogni scena, chi la vede e cosa resta nascosto.

## Il posto che ha nella scheda sullo schermo più stretto.
const BOX := Vector2(340, 126)

var _scene: BossScene


## Una scena che ricorda cos'è successo: gli eventi li svuota appena disegnati.
class Watched extends BossScene:
	var events: Array[StringName] = []

	func _show(delta: float) -> void:
		for event in combat.events:
			events.append(event.type)
		super(delta)


## Un boss nuovo senza scena qui si nota; le Nemesi non ne hanno, e nemmeno le creature.
func test_every_boss_has_one() -> void:
	for id in Db.ids(&"boss"):
		ok(BossScene.has(id), id)
	for id: StringName in Db.nemesis_ids() + Db.ids(&"nemici"):
		ok(not BossScene.has(id), id)


## Chi l'ha solo incontrato vede il soffio, chi l'ha ucciso vede come si ferma: e la luce resta intera.
func test_soffio_blows_or_loses_its_breath() -> void:
	for countered: bool in [false, true]:
		var told := await _play(&"soffio", countered)
		eq(told.events.count(&"inhale"), 1)
		eq(told.events.count(&"blow"), 0 if countered else 1)
		eq(told.events.count(&"breath_broken"), 1 if countered else 0)
		var full: float = Db.rules().luce.modi.media.raggio_m
		eq(told.least_light, full if countered else full - Db.boss(&"soffio").accorcia_m)
		_end()


## Va via da un lato e dall'altro rientra nella luce, a casco rotto.
func test_palombaro_comes_back() -> void:
	for countered: bool in [false, true]:
		var told := await _play(&"palombaro", countered)
		eq(told.events.count(&"dive"), 1)
		eq(told.events.count(&"enter"), 2, "esce dal buio due volte")
		var boss: Enemy = told.bosses[0]
		ok(boss.lit)
		ok(boss.r < _scene.combat.light - 1.5, "si vede bene: %s" % boss.r)
		eq(_scene.arena.views[boss.uid].look, &"palombaro_rotto")
		ok(_scene.arena.views[boss.uid].position.x < 0.0, "dall'altro lato")
		_end()


func test_banco_ends_in_four() -> void:
	var told := await _play(&"banco", false)
	eq(told.events.count(&"divide"), 3)
	eq(told.bosses.size(), 4)
	for boss: Enemy in told.bosses:
		eq(_scene.arena.views[boss.uid].look, &"banco_quarto")
	_end()


## Affonda, al largo accende gli oblò, e torna.
func test_relitto_sinks_and_comes_back() -> void:
	var told := await _play(&"relitto", false)
	eq([told.events.count(&"sink"), told.events.count(&"rise")], [1, 1])
	eq(told.events.count(&"porthole"), Db.boss(&"relitto").affonda.oblo)
	eq([told.bosses.size(), _scene.combat.enemies.size()], [1, 1], "da solo")
	var at: Vector2 = _scene.arena.position + _scene.arena.views[told.bosses[0].uid].position
	ok(Rect2(Vector2.ZERO, _scene.size).has_point(at), "è nel riquadro: %s" % at)
	ok(at.y < _scene.arena.position.y, "viene dall'alto")
	_end()


## Tre cadono, lei canta e si rialzano. A chi sa già come si contrasta si vede anche la fine: caduta lei, non resta nessuno.
func test_nenia_raises_the_fallen() -> void:
	for countered: bool in [false, true]:
		var told := await _play(Veil.SINGER, countered)
		eq([told.events.count(&"veiled"), told.events.count(&"song"), told.events.count(&"raised")], [3, 1, 1])
		eq(told.events.count(&"farewell"), int(countered))
		eq(_scene.combat.enemies.size(), 0 if countered else 4)
		_end()


## Nessuno muore, tranne con la Nenia, dove serve a capire. Nessun boss arriva al faro, e da quando sono alla luce stanno nel riquadro.
func test_bosses_stay_in_the_picture() -> void:
	for id in Db.ids(&"boss"):
		for countered: bool in [false, true]:
			var told := await _play(id, countered)
			ok(&"die" not in told.events or id == Veil.SINGER, id)
			ok(told.closest > Db.rules().nemici.contatto_m + 0.5, "%s: fino a %s m" % [id, told.closest])
			# Del Relitto, appena arriva, restano fuori le punte degli alberi.
			ok(told.out_px <= (12.0 if id == Wreck.SHIP else 8.0), "%s: esce di %s px" % [id, told.out_px])
			_end()


## Finita, ricomincia uguale.
func test_it_loops() -> void:
	var first := await _play(&"banco", false)
	_scene.events.clear()
	_scene.advance(FRAME_S)
	eq(_scene.combat.enemies.size(), 1)
	eq(_collect().events, first.events)
	_end()


## Chi si stacca dal Banco, se non lo si è mai visto alla luce, resta solo occhi.
func test_unknown_creatures_are_only_eyes() -> void:
	for unknown: Array[StringName] in [[&"larva"] as Array[StringName], [] as Array[StringName]]:
		await _play(&"banco", false, unknown)
		var larvae: Array = _scene.arena.views.values().filter(func(view: EnemyView) -> bool: return view.kind == &"larva")
		ok(not larvae.is_empty())
		for view: EnemyView in larvae:
			eq(view.body.visible, unknown.is_empty())
			ok(view.eyes.visible)
		_end()


## Nella scheda: niente per chi non si conosce, per le creature e per le Nemesi, nemmeno aperte subito dopo un boss.
func test_who_gets_one_in_the_sheet() -> void:
	var screen: BestiaryScreen = load("res://ui/bestiary.tscn").instantiate()
	screen.gentle = true
	var nemesis: StringName = Db.nemesis_ids()[0]
	screen.nemeses = {nemesis: {level = Nemeses.BEATEN, is_new = false}}
	screen.bestiary = {&"soffio": _entry(0), &"banco": _entry(1), &"naufrago": _entry(20)}
	await _open_alone(screen)
	_scene = screen.get_node("%Move")
	for case: Array in [[&"soffio", true], [&"palombaro", false], [&"banco", true], [&"naufrago", false],
			[&"soffio", true], [nemesis, false]]:
		screen.tiles[case[0]].tapped.emit()
		await _settle()
		eq(_scene.visible, case[1], case[0])
		eq(_scene.arena != null, case[1], case[0])
		if case[1]:
			ok(_scene.arena.gentle, "meno lampi")
	screen.tiles[&"banco"].tapped.emit()
	screen.close_sheet()
	eq(_scene.arena, null, "nella griglia non gira nulla")
	_viewport.free()


## Come si contrasta lo vede solo chi può già leggerlo.
func test_level_picks_the_scene() -> void:
	for kills: int in [0, 1, 2]:
		var screen: BestiaryScreen = load("res://ui/bestiary.tscn").instantiate()
		screen.bestiary = {&"soffio": _entry(kills)}
		await _open_alone(screen)
		screen.tiles[&"soffio"].tapped.emit()
		eq(screen.get_node("%Move").is_countered, kills > 0, "%d uccisioni" % kills)
		eq(screen.get_node("%Behaviour").visible, kills > 0, "%d uccisioni" % kills)
		_viewport.free()


func _entry(kills: int) -> Dictionary:
	return {seen = maxi(1, kills), kills = kills, read = Bestiary.STUDIED}


func _play(id: StringName, countered: bool, unknown: Array[StringName] = []) -> Dictionary:
	_scene = Watched.new()
	_scene.size = BOX
	(Engine.get_main_loop() as SceneTree).root.add_child(_scene)
	_scene.set_process(false)
	# Nel primo fotogramma del processo la scena non è ancora pronta.
	await _settle()
	_scene.open(id, countered, unknown)
	# Nella scheda è alta quanto chiede.
	_scene.size.y = _scene.custom_minimum_size.y
	await _settle()
	ok(not _scene.arena.is_processing(), "il tempo glielo dà solo la scena")
	return _collect()


## Guarda la scena fino in fondo. `out_px`: di quanto un boss alla luce esce dal riquadro.
func _collect() -> Dictionary:
	var combat := _scene.combat
	var told := {least_light = INF, closest = INF, out_px = 0.0}
	while _scene._t < _scene._move.length:
		_scene.advance(FRAME_S)
		told.least_light = minf(told.least_light, combat.light)
		for e in combat.enemies:
			if not e.is_boss:
				continue
			told.closest = minf(told.closest, e.r)
			if e.lit:
				var view: EnemyView = _scene.arena.views[e.uid]
				var middle := _scene.size / 2.0
				var out := (_scene.arena.position + view.position - middle).abs() + view.body.get_rect().size / 2.0 - middle
				told.out_px = maxf(told.out_px, maxf(out.x, out.y))
	told.events = _scene.events.duplicate()
	told.bosses = combat.enemies.filter(func(e: Enemy) -> bool: return e.is_boss)
	return told


func _end() -> void:
	_scene.free()
