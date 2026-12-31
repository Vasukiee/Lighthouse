extends CampaignCase
## La scala dell'Esperto: il faro mezzo crollato, le porte con il teschio e le ombre che girano.

var _screen: CampaignScreen


func test_only_expert_is_ruined() -> void:
	await _page([1, 2] as Array[int])
	await _show("%Normal")
	_check_ruined(false, "Normale")
	await _show("%Expert")
	_check_ruined(true, "Esperto")
	await _show("%Normal")
	_check_ruined(false, "di nuovo Normale")
	_viewport.free()


## Prima di finire la campagna la scala è quella di sempre.
func test_normal_stays_as_it_was() -> void:
	await _open_page(4, [] as Array[int])
	_check_ruined(false, "4 vinte")
	_viewport.free()


## Il numero sta sulla porta, il titolo non le finisce sopra.
func test_doors_leave_room() -> void:
	for canvas in CANVASES:
		await _page([1, 4] as Array[int], canvas)
		for night in _stair().steps:
			var step: StairStep = _stair().steps[night]
			var door := Rect2(StairStep.DOOR_AT.x, step.size.y - StairStep.DOOR_AT.y - SkullDoor.DOOR.size() * SkullDoor.PIXEL,
					SkullDoor.DOOR[0].length() * SkullDoor.PIXEL, SkullDoor.DOOR.size() * SkullDoor.PIXEL)
			var label := "%s notte %d" % [canvas, night]
			var number: Label = step.get_node("%Number")
			ok(door.has_point(number.get_rect().get_center()), "%s: numero in %s, porta in %s" % [label, number.get_rect(), door])
			ok(step.get_node("%Texts").position.x >= door.end.x, "%s: titolo" % label)
			ok(door.position.y - (SkullDoor.SKULL.size() - 1) * SkullDoor.PIXEL >= 0.0, "%s: il teschio ci sta" % label)
		_viewport.free()


func test_drawings() -> void:
	for rows: Array in [SkullDoor.DOOR, SkullDoor.SKULL] + Shades.SHAPES:
		for row: String in rows:
			eq(row.length(), rows[0].length(), row)
	eq([Shades.EYES.size(), SkullDoor.COLD.keys(), SkullDoor.BONE.keys()],
			[Shades.SHAPES.size(), SkullDoor.WARM.keys(), SkullDoor.BONE_WARM.keys()])
	for i in Shades.SHAPES.size():
		for eye: Vector2 in Shades.EYES[i]:
			eq(Shades.SHAPES[i][int(eye.y)][int(eye.x)], "#", "gli occhi stanno sulla sagoma %d" % i)


## Camminano sempre sulla scala: mai fuori dai muri, mai un salto.
func test_shades_walk_on_the_stair() -> void:
	await _page([1] as Array[int])
	var shades := _shades()
	var stair := _stair()
	for i in Shades.COUNT:
		shades.time = Shades.START_S
		var before := shades.spot(shades.along(i))
		var start := shades.along(i)
		for frame in 600:
			shades.time += Shades.FRAME_S
			var at := shades.along(i)
			var foot := shades.spot(at)
			ok(foot.x >= stair.wall_x(foot.y) - 1.0 and foot.x <= stair.size.x - stair.wall_x(foot.y) + 1.0, "ombra %d in %s" % [i, foot])
			# Arrivata in fondo ricomincia dall'altra parte.
			if absf(at - start) < 1.0:
				ok(foot.distance_to(before) < 14.0, "ombra %d da %s a %s" % [i, before, foot])
			before = foot
			start = at
	_viewport.free()


func test_shades_move_by_themselves() -> void:
	await _page([] as Array[int])
	var before := _shades().time
	await _settle()
	ok(_shades().time > before)
	_viewport.free()


func _stair() -> Stair:
	return _screen.get_node("%Stair")


func _shades() -> Shades:
	return _stair().get_node("%Shades")


func _check_ruined(expected: bool, label: String) -> void:
	eq(_stair().is_ruined, expected, label)
	eq((_stair().get_node("%Tower").material as ShaderMaterial).get_shader_parameter("ruined"), expected, label)
	eq([_shades().visible, _shades().is_processing()], [expected, expected], label)
	for night in _stair().steps:
		eq(_stair().steps[night]._has_door, expected, "%s: notte %d" % [label, night])
		eq(_stair().steps[night].get_node("%Number").offset_top, StairStep.DOOR_NUMBER_PX if expected else 0.0)


func _show(mode: String) -> void:
	_screen.get_node(mode).button_pressed = true
	_screen.get_node(mode).pressed.emit()
	await _settle()


## La pagina aperta sull'Esperto, con queste notti vinte.
func _page(expert: Array[int], canvas := PHONE) -> void:
	await _open_page(Nights.total(), expert, canvas)


func _open_page(won: int, expert: Array[int], canvas := PHONE) -> void:
	_screen = load("res://ui/campaign.tscn").instantiate()
	_screen.profile = _progress(SaveStore.new(temp_dir()).profile(), won)
	for night in expert:
		_screen.profile.campagna.vinte[Campaign.EXPERT][night] = false
	if won == Nights.total():
		_screen.first_night = Expert.number(1)
	await _open_alone(_screen, canvas)
