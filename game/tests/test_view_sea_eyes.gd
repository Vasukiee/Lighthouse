extends TestCase
## Gli occhi del mare: quanti se ne aprono, come si aprono e si chiudono, dove stanno, e i posti che li lasciano vedere. Che
## si vedano davvero lo mostra tools/shot.gd: senza schermo gli shader non disegnano.

const FRAME_S := 1.0 / 60.0
const TILE: PackedScene = preload("res://ui/hero_tile.tscn")


## Uno a sinistra, e il secondo dopo un attimo. Chiusi del tutto non si disegnano.
func test_how_many() -> void:
	var eyes := _eyes()
	_play(eyes, 2.0)
	eq([eyes.opened, eyes.visible], [[0.0, 0.0], false])
	eyes.level = 1
	_play(eyes, 1.0)
	eq([eyes.opened, eyes.visible], [[1.0, 0.0], true])
	eyes.level = 0
	_play(eyes, 1.0)
	eq([eyes.opened, eyes.visible], [[0.0, 0.0], false])
	eyes.level = 2
	_play(eyes, SeaEyes.SECOND_S / 2.0)
	ok(eyes.opened[0] > 0.0 and eyes.opened[1] == 0.0, str(eyes.opened))
	_play(eyes, 1.0)
	eq(eyes.opened, [1.0, 1.0])
	eyes.free()


## Togliendo un eroe e rimettendolo subito ripartono da dove sono, senza salti.
func test_change_of_mind() -> void:
	for gentle: bool in [false, true]:
		var eyes := _eyes()
		eyes.gentle = gentle
		eyes.level = 2
		_play(eyes, 3.0)
		var last := eyes.opened.duplicate()
		for level: int in [0, 2, 0, 1, 2]:
			eyes.level = level
			for i in 8:
				eyes.advance(FRAME_S)
				for j in 2:
					ok(absf(eyes.opened[j] - last[j]) <= FRAME_S / SeaEyes.SHUT_S + 0.001, "%s %s" % [eyes.opened, last])
				last = eyes.opened.duplicate()
		ok(eyes.opened[0] > 0.0 and eyes.opened[1] > 0.0, "non sono ripartiti da chiusi: %s" % [eyes.opened])
		eyes.free()


## Ogni tanto sbattono. Con meno lampi le palpebre non si muovono mai: si vedono solo di più o di meno, piano.
func test_blink() -> void:
	for gentle: bool in [false, true]:
		var eyes := _eyes()
		eyes.gentle = gentle
		eyes.level = 2
		var blinks := 0
		var was_shut := false
		var last := 0.0
		_play(eyes, 0.05)
		for i in roundi(40.0 / FRAME_S):
			eyes.advance(FRAME_S)
			var now := eyes.lids()[0]
			var is_shut := i * FRAME_S > 1.0 and now.y < 0.5
			blinks += int(is_shut and not was_shut)
			was_shut = is_shut
			if gentle:
				eq(now.y, 1.0)
				ok(now.x >= last and now.x - last < 0.03, "%f dopo %f" % [now.x, last])
				eq(eyes.material.get_shader_parameter(&"look"), 0.0)
			last = now.x
		ok(blinks == 0 if gentle else blinks >= 4 and blinks <= 8, "%s: %d" % [gentle, blinks])
		eyes.free()


## Serve a chi li mostra già aperti.
func test_settle() -> void:
	for gentle: bool in [false, true]:
		var eyes := _eyes()
		eyes.gentle = gentle
		eyes.level = 2
		eyes.settle()
		eq([eyes.lids(), eyes.visible], [[Vector2.ONE, Vector2.ONE], true])
		eyes.level = 0
		eyes.settle()
		ok(not eyes.visible)
		eyes.free()


## Dietro la squadra i centri stanno tra un posto e l'altro. Sull'acqua restano dentro, e sotto c'è posto per una riga.
func test_places() -> void:
	var eyes := _eyes()
	eyes.stand_behind(Rect2(10, 100, 340, 86))
	var at: Vector4 = eyes.material.get_shader_parameter(&"at")
	eq([eyes.position, eyes.size], [Vector2(10, 100), Vector2(340, 86)])
	ok(absf(at.x - 340.0 / 3.0) < 1.0 and absf(at.z - 680.0 / 3.0) < 1.0, str(at))
	var half: Vector2 = eyes.material.get_shader_parameter(&"half_px")
	ok(at.y - half.y > 0.0 and at.y + half.y < 86.0, str(at))
	eyes.free()
	eyes = SeaEyes.new(true)
	eyes.float_on(Rect2(0, 54, 360, 408))
	at = eyes.material.get_shader_parameter(&"at")
	half = eyes.material.get_shader_parameter(&"half_px")
	ok(at.x - half.x > 0.0 and at.z + half.x < 360.0, str(at))
	ok(at.y + half.y < 408.0 - 24.0, str(at))
	eq(eyes.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	eyes.free()


## Il posto tiene il bordo e perde il fondo, anche quando si riempie e si svuota. Gli altri non cambiano.
func test_see_through_tile() -> void:
	for through: bool in [true, false]:
		var tile: HeroTile = TILE.instantiate()
		tile.theme = preload("res://ui/tema.tres")
		tile.see_through = through
		var tree := Engine.get_main_loop() as SceneTree
		tree.root.add_child(tile)
		# Nel primo fotogramma del processo il tema non c'è ancora.
		await tree.process_frame
		for id: StringName in [&"", &"becchino", &"", &"veggente"]:
			tile.show_hero(id, "1", "", id != &"")
			for state in HeroTile.STATES:
				var box := tile.get_theme_stylebox(state) as StyleBoxFlat
				var plain := tile.theme.get_stylebox(state, tile.theme_type_variation) as StyleBoxFlat \
						if tile.theme.has_stylebox(state, tile.theme_type_variation) else tile.theme.get_stylebox(state, &"Button") as StyleBoxFlat
				eq(box.border_color, plain.border_color, "%s %s" % [id, state])
				var alpha := plain.bg_color.a if not through else HeroTile.THIN_ALPHA if id != &"" else 0.0
				ok(is_equal_approx(box.bg_color.a, alpha), "%s %s: %f" % [id, state, box.bg_color.a])
		tile.free()


func _eyes() -> SeaEyes:
	var eyes := SeaEyes.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(eyes)
	eyes.set_process(false)
	return eyes


func _play(eyes: SeaEyes, seconds: float) -> void:
	for i in roundi(seconds / FRAME_S):
		eyes.advance(FRAME_S)
