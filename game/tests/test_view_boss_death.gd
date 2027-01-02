extends TestCase
## Le morti dei boss: i disegni, quanto durano, e come l'arena le fa partire. Come si vedono alla luce e al buio lo
## dicono i materiali: senza schermo gli shader non disegnano.

const MakeDeaths := preload("res://tools/make_deaths.gd")
const STEP := 1.0 / 60.0

var _nodes: Array[Node] = []


func test_every_boss_has_its_own_death() -> void:
	for kind in _looks():
		# Un pezzo più piccolo ci mette meno. Il Palombaro la prima volta non muore: ne ha una sola, a casco rotto.
		var shortest := 1.0 if kind in Db.ids(&"boss") or kind == &"palombaro_rotto" else 0.8
		ok(BossDeath.DURATIONS[kind] >= shortest and BossDeath.DURATIONS[kind] <= 1.5, kind)
	eq(BossDeath.DURATIONS.size(), _looks().size())
	eq(BossDeath.has(&"palombaro"), false)
	eq(BossDeath.has(Veil.SINGER), false, "la sua la fa WaxView")
	for kind in Db.ids(&"nemici"):
		ok(not BossDeath.has(kind), kind)


## Le immagini su disco sono quelle che lo script fa adesso.
func test_pictures_match_the_drawings() -> void:
	for kind in BossDeath.DURATIONS:
		for i in BossDeath.names(kind).size():
			var id := BossDeath.names(kind)[i]
			var made := MakeDeaths.build(kind, i)
			var saved: DeathFrames = load(BossDeath.PATH % id + ".tres")
			eq(saved.count, BossDeath.frame_count(kind), id)
			eq(saved.regions, made[1].regions, id)
			eq(saved.places, made[1].places, id)
			var picture := (load(BossDeath.PATH % id + ".png") as Texture2D).get_image()
			picture.convert(Image.FORMAT_RGBA8)
			eq(picture.get_size(), made[0].get_size(), id)
			# Dove non si vede nulla, il colore lo cambia l'import.
			ok(_visible_pixels(picture) == _visible_pixels(made[0]), id + ": da rifare con make_deaths.gd")


## Il primo fotogramma è il boss ancora intero: passando dall'uno all'altra non c'è un salto.
func test_death_starts_from_the_living_boss() -> void:
	for kind in BossDeath.DURATIONS:
		for i in BossDeath.names(kind).size():
			var made := MakeDeaths.build(kind, i)
			var frames: DeathFrames = made[1]
			for part: Array in [[DeathFrames.Layer.BODY, "corpo"], [DeathFrames.Layer.EYES, "occhi"]]:
				var alive := (load(EnemyView.ART_PATH % [kind, part[1]]) as Texture2D).get_image()
				var body: Texture2D = load(EnemyView.ART_PATH % [kind, "corpo"])
				@warning_ignore("integer_division")
				var used := alive.get_region(Rect2i(0, 0, body.get_width() / EnemyView.BODY_FRAMES, body.get_height())).get_used_rect()
				eq(frames.region(part[0], 0).size, used.size, "%s, %s" % [kind, part[1]])


func test_boss_dies_in_real_time_and_others_fade_as_before() -> void:
	for kind in _looks():
		var view := await _view(kind, Vector2(-60, 20))
		near(_seconds_to_fade(view), BossDeath.DURATIONS[kind], STEP + 0.001, kind)
		ok(not view.body.visible and not view.eyes.visible and not view.mark.visible, kind)
		eq(view.modulate.a, 1.0, kind)
	for kind: StringName in [&"naufrago", &"calafato"]:
		near(_seconds_to_fade(await _view(kind, Vector2(-60, 20))), EnemyView.DEATH_S, STEP + 0.001, kind)
	_clear()


## La Nenia ci mette di più, anche lei in tempo vero: la stoffa cade, la maschera resta a guardare, e chiude gli occhi.
func test_the_singer_takes_her_time() -> void:
	var view := await _view(Veil.SINGER, Vector2(-60, 20))
	view.marked = true
	near(view.death_left_s(), VeilView.FALLEN_S)
	var seen: Array[String] = []
	var seconds := 0.0
	while not view.fade(STEP) and seconds < 10.0:
		seconds += STEP
		if seen.is_empty() or seen[-1] != view._wax._shown:
			seen.append(view._wax._shown)
	near(seconds, VeilView.PART_S, 2.0 * STEP + 0.001)
	eq(seen[0], "fine_000")
	eq(seen.slice(-2), ["fine_%03d" % WaxView.FALL_FIGURES, "fine_%03d" % (WaxView.FALL_FIGURES + 1)], "chiude gli occhi per ultima cosa")
	eq([view.mark.visible, view._wax.modulate.a], [false, 0.0])
	_clear()


## Al buio si vedono solo gli occhi: il resto ha il materiale che lo copre.
func test_only_the_eyes_show_in_the_dark() -> void:
	for kind in _looks():
		var view := await _view(kind, Vector2(-60, 20))
		view.fade(STEP)
		var sprites := _death(view).get_children()
		eq(sprites.size(), DeathFrames.Layer.size())
		for layer in sprites.size():
			# Il Relitto lo copre la nebbia, che oltre la luce lo lascia intravedere.
			var covered: bool = sprites[layer].material == EnemyView.BODY_MATERIAL \
					or sprites[layer].material == EnemyView.SHIP_MATERIAL and view.kind == Wreck.SHIP
			eq(covered, layer != DeathFrames.Layer.EYES, "%s, strato %d" % [kind, layer])
		eq(sprites[DeathFrames.Layer.BODY].z_index, view.body.z_index)
		eq(sprites[DeathFrames.Layer.EYES].z_index, view.eyes.z_index)
	_clear()


## Chi arriva da destra guarda a sinistra, e muore specchiato.
func test_death_faces_the_tower() -> void:
	for kind in _looks():
		var boxes: Array[Rect2] = []
		for x: float in [-60.0, 60.0]:
			var view := await _view(kind, Vector2(x, 0))
			view.fade(BossDeath.DURATIONS[kind] / 2.0)
			var sprite: Sprite2D = _death(view).get_child(DeathFrames.Layer.BODY)
			eq(sprite.flip_h, x > 0.0, kind)
			boxes.append(Rect2(sprite.position, sprite.region_rect.size))
		eq(boxes[1].position, Vector2(-boxes[0].end.x, boxes[0].position.y), kind)
	_clear()


## I pesci del Banco hanno il disegno della parte in cui si trova il faro.
func test_shoal_keeps_away_from_the_tower() -> void:
	for place: Array in [[Vector2(-10, 90), 0], [Vector2(10, 90), 0], [Vector2(-90, 5), 1], [Vector2(90, 5), 1], [Vector2(5, -90), 2]]:
		var view := await _view(&"banco", place[0])
		view.fade(STEP)
		eq(_death(view)._frames, load(BossDeath.PATH % BossDeath.names(&"banco")[place[1]] + ".tres"), str(place[0]))
	_clear()


## Tre boss che muoiono nello stesso istante, uno al buio: finiscono tutti, e nessuno alza polvere.
func test_three_bosses_die_together() -> void:
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	await _add(arena)
	arena.set_process(false)
	var c := Combat.new(RunState.new_run(1), {groups = [], bosses = []})
	c.light = 6.0
	c.spawn(&"palombaro", 0.0, 3.0).act = 1
	c.spawn(&"soffio", 2.0, 4.0)
	c.spawn(&"banco", 4.0, 9.0)
	arena.bind(c)
	arena.sync(1.0)
	c.enemies.clear()
	arena.sync(1.0)
	eq(arena._dying.size(), 3)
	ok(not &"dust" in arena.effects.kinds(), "polvere")
	arena.advance(1.0)
	eq(arena._dying.size(), 3)
	arena.advance(0.5)
	eq(arena._dying.size(), 0)
	_clear()


func _add(node: Node) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(node)
	_nodes.append(node)
	# Nel primo fotogramma del processo la scena non è ancora pronta.
	if not node.is_node_ready():
		await tree.process_frame


func _clear() -> void:
	for node in _nodes:
		node.free()
	_nodes.clear()


func _view(kind: StringName, at: Vector2) -> EnemyView:
	var view: EnemyView = load("res://view/enemy_view.tscn").instantiate()
	await _add(view)
	view.setup(kind if kind in Db.ids(&"boss") or kind in Db.ids(&"nemici") else StringName(kind.get_slice("_", 0)))
	if view.look != kind:
		var e := Enemy.new()
		e.kind = view.kind
		e.data = Db.boss(e.kind)
		e.act = EnemyView.LOOKS[e.kind].find(kind)
		view.follow(e)
	eq(view.look, kind)
	view.position = at
	view.face_tower()
	return view


## Tutti gli aspetti con cui un boss può morire. La morte del Relitto non è ancora disegnata: per ora svanisce.
func _looks() -> Array[StringName]:
	var result: Array[StringName] = []
	for kind in Db.ids(&"boss"):
		result.append_array(EnemyView.LOOKS.get(kind, [kind]))
	result.erase(&"palombaro")
	result.erase(Veil.SINGER)
	return result


func _death(view: EnemyView) -> BossDeath:
	return view.get_children().filter(func(child: Node) -> bool: return child is BossDeath)[0]


func _seconds_to_fade(view: EnemyView) -> float:
	for i in 200:
		if view.fade(STEP):
			return (i + 1) * STEP
	return INF


func _visible_pixels(image: Image) -> PackedByteArray:
	var data := image.get_data()
	for i in range(0, data.size(), 4):
		if data[i + 3] == 0:
			data[i] = 0
			data[i + 1] = 0
			data[i + 2] = 0
	return data
