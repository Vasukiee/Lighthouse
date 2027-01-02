extends TestCase
## Disegni, occhi e arena: spec sezioni 4, 8 e 10. I pixel dello schermo li controlla tools/shot.gd.

const MakeSprites := preload("res://tools/make_sprites.gd")
## I pezzi del logo di avvio.
const LOGO: Array[String] = ["mascella", "teschio", "nome", "occhi", "cappello", "calvo", "occhi_su", "occhi_avanti", "occhi_fessura"]
## Ciò che le passive mettono in campo.
const PASSIVES: Array[String] = ["mani", "segno"]
## Le icone di Olio e Occhi.
const CURRENCIES: Array[StringName] = [&"olio", &"occhi"]
## L'icona degli obiettivi nascosti finché non riescono.
const HIDDEN: Array[StringName] = [&"nascosto"]
## Icona dell'app → lato in pixel richiesto da Android.
const APP_ICONS := {"app_normale": 192, "app_primo_piano": 432, "app_sfondo": 432}
## La maschera più stretta: un cerchio di 66 dp sui 108 dell'icona adattiva.
const SAFE_ZONE := 66.0 / 108.0
const PX_PER_M := 12.0
const FRAME_S := 1.0 / 60.0
const PREVIEW := {side = 0.5, kinds = [&"naufrago", &"levriero"] as Array[StringName], bosses = [], boss_sides = []}


## Prende nota dell'opacità di ogni colore che i segni disegnano.
class WatchedEffects extends Effects:
	var used: Array[float] = []

	func _tint(color: Color, alpha: float) -> Color:
		var result := super(color, alpha)
		used.append(result.a)
		return result


func test_every_creature_has_files() -> void:
	for kind in _creatures():
		for part: String in ["corpo", "occhi"]:
			ok(ResourceLoader.exists("res://art/%s_%s.png" % [kind, part]), "%s_%s" % [kind, part])
	for id: String in [&"faro"] + Db.ids(&"personaggi"):
		ok(ResourceLoader.exists("res://art/%s.png" % id), id)
	for id: String in Db.ids(&"carte") + Db.ids(&"potenziamenti") + Db.ids(&"potenziamenti_eroe") \
			+ Db.ids(&"artefatti") + Db.ids(&"obiettivi") + CURRENCIES + HIDDEN:
		ok(ResourceLoader.exists("res://art/icona_%s.png" % id), "icona_" + id)


## Le griglie dello script sono regolari e coprono tutti i file: un errore qui fa fallire il test.
func test_drawings_are_well_formed() -> void:
	var images := MakeSprites.build()
	# Oltre al loro, il Palombaro e il Relitto hanno un aspetto in più e il Banco due, ognuno con corpo, occhi e occhi
	# spalancati. Poi il "?!", il nero del Calafato, e il canto e i graffi della Nenia.
	eq(images.size(), APP_ICONS.size() + 3 * _creatures().size() + 3 * 4 + 1 + 1 + 2 + 1 + Db.ids(&"personaggi").size()
			+ Db.ids(&"carte").size() + Db.ids(&"potenziamenti").size()
			+ Db.ids(&"potenziamenti_eroe").size() + Db.ids(&"artefatti").size() + Db.ids(&"obiettivi").size()
			+ HIDDEN.size() + CURRENCIES.size() + LOGO.size() + PASSIVES.size())
	for name: String in images:
		ok(FileAccess.file_exists("res://art/%s.png" % name), name)
	# Il conto torna anche se manca un'icona e ce n'è una di troppo: si cercano una per una.
	for id: String in Db.ids(&"carte") + Db.ids(&"potenziamenti") + Db.ids(&"potenziamenti_eroe") \
			+ Db.ids(&"artefatti") + Db.ids(&"obiettivi") + CURRENCIES + HIDDEN:
		ok("icona_" + id in images, "manca l'icona di " + id)
	for layer in LOGO:
		ok("logo_" + layer in images, "manca il pezzo del logo " + layer)
	for name in PASSIVES:
		ok(name in images, "manca " + name)


## Il berretto sopra la testa calva ridà il teschio del logo, quadretto per quadretto: quando salta via non si vede il cambio.
func test_the_hat_fits_the_skull() -> void:
	var under := _image("logo_calvo")
	var hat := _image("logo_cappello")
	var whole := _image("logo_teschio")
	for image: Image in [under, hat, whole]:
		image.convert(Image.FORMAT_RGBA8)
	under.blend_rect(hat, Rect2i(Vector2i.ZERO, hat.get_size()), Vector2i.ZERO)
	ok(under.get_data() == whole.get_data())


## Le immagini su disco sono quelle che lo script disegna adesso, pixel per pixel.
func test_files_match_the_drawings() -> void:
	var images := MakeSprites.build()
	for name: String in images:
		var saved := _image(name)
		saved.convert(Image.FORMAT_RGBA8)
		eq(saved.get_size(), images[name].get_size(), name)
		ok(saved.get_data() == images[name].get_data(), name + ": da rifare con make_sprites.gd")


func test_app_icon() -> void:
	for name: String in APP_ICONS:
		if not FileAccess.file_exists("res://art/%s.png" % name):
			ok(false, "manca " + name)
			return
		eq(_image(name).get_size(), Vector2i.ONE * APP_ICONS[name], name)
	for name: String in ["app_normale", "app_sfondo"]:
		eq(_image(name).detect_alpha(), Image.ALPHA_NONE, name + ": senza buchi")
	var front := _image("app_primo_piano")
	var center := front.get_size() / 2.0
	var farthest := 0.0
	for y in front.get_height():
		for x in front.get_width():
			if front.get_pixel(x, y).a > 0.0:
				# L'angolo del pixel più lontano dal centro.
				farthest = maxf(farthest, (Vector2(x + 0.5, y + 0.5) - center).length() + 0.71)
	ok(farthest <= SAFE_ZONE * center.x, "soggetto fino a %.0f px, zona sicura %.0f" % [farthest, SAFE_ZONE * center.x])
	ok(farthest > 0.8 * SAFE_ZONE * center.x, "soggetto troppo piccolo: %.0f px" % farthest)


## Il progetto e l'esportazione usano proprio quelle immagini.
func test_app_icon_is_used() -> void:
	eq(ProjectSettings.get_setting("application/config/icon"), "res://art/app_normale.png")
	var preset := ConfigFile.new()
	eq(preset.load("res://export_presets.cfg"), OK)
	var expected := {
		"main_192x192": "app_normale",
		"adaptive_foreground_432x432": "app_primo_piano",
		"adaptive_background_432x432": "app_sfondo",
	}
	for option: String in expected:
		eq(preset.get_value("preset.0.options", "launcher_icons/" + option, ""), "res://art/%s.png" % expected[option], option)


func test_bodies_size_and_colour() -> void:
	for kind in _creatures():
		var sheet := _image("%s_corpo" % kind)
		@warning_ignore("integer_division")
		var width := sheet.get_width() / 2
		var limits := Vector2i(48, 64) if kind in Db.ids(&"boss") else Vector2i(16, 28)
		if kind == Wreck.SHIP:
			# È una nave: con i remi è larga quanto due boss.
			limits.y = 108
		var frames: Array[Image] = []
		for i in 2:
			var frame := sheet.get_region(Rect2i(i * width, 0, width, sheet.get_height()))
			var used := frame.get_used_rect().size
			var side := maxi(used.x, used.y)
			ok(side >= limits.x and side <= limits.y, "%s: lato %d" % [kind, side])
			frames.append(frame)
		ok(frames[0].get_data() != frames[1].get_data(), "%s: due fotogrammi diversi" % kind)
		ok(_is_cold_grey(sheet), "%s: solo grigi freddi" % kind)


func test_eyes_match_data() -> void:
	for kind in _creatures():
		var eyes: Dictionary = _data(kind).occhi
		var sheet := _image("%s_occhi" % kind)
		@warning_ignore("integer_division")
		var size := Vector2i(_image("%s_corpo" % kind).get_width() / 2, sheet.get_height())
		eq(sheet.get_width() % size.x, 0, "%s: fotogrammi interi" % kind)
		var colour := Color(eyes.colore as String)
		for y in sheet.get_height():
			for x in sheet.get_width():
				var pixel := sheet.get_pixel(x, y)
				if pixel.a > 0.0 and not Color(pixel, 1.0).is_equal_approx(colour):
					ok(false, "%s: colore %s in (%d, %d)" % [kind, pixel.to_html(), x, y])
					return
		var shapes := _shapes(sheet.get_region(Rect2i(Vector2i.ZERO, size)))
		eq(shapes.size(), eyes.numero, "%s: numero" % kind)
		_check_shape(kind, eyes, shapes)
		_check_layout(kind, eyes.disposizione, shapes, size)


func test_view_layers() -> void:
	var arena := await _arena()
	for kind in _creatures():
		var view := _spawn_view(arena, kind)
		eq(view.body.material.shader.resource_path, "res://view/body.gdshader", kind)
		ok(_layer(view.eyes) > _layer(arena.fog), "%s: occhi sopra la nebbia" % kind)
		ok(_layer(view.body) < _layer(arena.fog), "%s: corpo sotto la nebbia" % kind)
		eq(view.body.get_rect(), view.eyes.get_rect(), "%s: corpo e occhi allineati" % kind)
	arena.free()


## Fuori dall'arena si vedono tutti gli occhi, e nient'altro del disegno.
func test_eyes_texture() -> void:
	for kind in _creatures():
		var texture := EnemyView.eyes_texture(kind)
		var picture := texture.atlas.get_image().get_region(texture.region)
		eq(_shapes(picture).size(), _data(kind).occhi.numero, kind)
		eq(picture.get_used_rect(), Rect2i(Vector2i.ZERO, picture.get_size()), kind)


func test_eye_movements() -> void:
	var arena := await _arena()
	for kind in _creatures():
		# In combattimento gli occhi del Soffio seguono il respiro, vedi test_view_bosses.gd, e quelli del Relitto sono i suoi
		# oblò, vedi test_relitto.gd. Quelli della Nenia si aprono quando canta, vedi test_nenia.gd.
		if kind in [&"soffio", &"relitto", &"nenia"]:
			continue
		var view := _spawn_view(arena, kind)
		var frames := {}
		var places := {}
		for i in 600:
			view.animate(i * FRAME_S)
			frames[view.eyes.frame] = true
			places[view.eyes.position] = true
			eq(view.eyes.position, view.body.position, "%s: gli occhi restano sul corpo" % kind)
		var still: bool = _data(kind).occhi.movimento == &"fisso"
		eq(frames.size() == 1 and places.size() == 1, still, "%s: fermo solo se fisso" % kind)
		eq(frames.size(), view.eyes.hframes, "%s: usa tutti i fotogrammi" % kind)
	arena.free()


func test_light_reaches_shaders() -> void:
	var arena := await _arena()
	arena.position = Vector2(150, 260)
	arena.set_light(4.5)
	# Lo spostamento arriva ai nodi a fine fotogramma, prima del disegno.
	await arena.get_tree().process_frame
	for shader_material: ShaderMaterial in [arena.fog.material, EnemyView.BODY_MATERIAL]:
		near(shader_material.get_shader_parameter("light_px"), 54.0)
		near(shader_material.get_shader_parameter("edge_px"), Db.rules().luce.bordo_m * PX_PER_M)
		eq(shader_material.get_shader_parameter("center_px"), Vector2(150, 260))
	eq(arena.fog.get_global_rect(), arena.get_viewport_rect(), "la nebbia copre tutto lo schermo")
	arena.free()


func test_sync_interpolates() -> void:
	var arena := await _arena()
	var c := _combat()
	var e := c.spawn(&"naufrago", PI / 2.0, 10.0)
	e.prev_r = 10.0
	e.r = 9.0
	arena.bind(c)
	for alpha: float in [0.0, 0.25, 1.0]:
		arena.sync(alpha)
		var view: EnemyView = arena.views[e.uid]
		near(view.position.x, 0.0)
		near(view.position.y, (10.0 - alpha) * PX_PER_M)
		ok(view.body.visible, "in combattimento il corpo lo nasconde lo shader")
	arena.free()


func test_sync_follows_combat() -> void:
	var arena := await _arena()
	var c := _combat()
	arena.show_preview(PREVIEW)
	arena.bind(c)
	eq(arena.preview_views.size(), 0, "il combattimento toglie l'anteprima")
	var a := c.spawn(&"naufrago", 0.0, 10.0)
	var b := c.spawn(&"levriero", PI, 10.0)
	c.light = 5.0
	var events := c.events.duplicate()
	arena.sync(0.0)
	eq(arena.views.keys(), [a.uid, b.uid])
	near(EnemyView.BODY_MATERIAL.get_shader_parameter("light_px"), 60.0)
	ok(arena.views[a.uid].body.flip_h, "da destra guarda a sinistra")
	ok(not arena.views[b.uid].body.flip_h, "da sinistra guarda a destra")
	eq(arena.views[a.uid].eyes.flip_h, true, "gli occhi si girano con il corpo")
	c.enemies.erase(a)
	arena.sync(0.0)
	eq(arena.views.keys(), [b.uid])
	eq(c.events, events, "gli eventi restano a chi li deve leggere")
	arena.bind(_combat())
	arena.sync(0.0)
	eq(arena.views.size(), 0, "un combattimento nuovo parte vuoto")
	arena.free()


## Cammina solo chi avanza davvero: né chi è bloccato, né chi si è fermato.
func test_walk_follows_movement() -> void:
	var arena := await _arena()
	var c := _combat()
	c.attackers_enabled = false
	var hound := c.spawn(&"levriero", 0.0, 13.0)
	var polena := c.spawn(&"polena", PI, 5.0)
	arena.bind(c)
	eq(_walk_frames(arena, c, hound, 20), 2, "in corsa")
	hound.stun_t = 2.0
	eq(_walk_frames(arena, c, hound, 35), 1, "bloccato")
	eq(_walk_frames(arena, c, hound, 20), 2, "finito il blocco riparte")
	eq(_walk_frames(arena, c, polena, 40), 1, "la Polena ferma nella luce")
	arena.free()


func test_preview_count_is_fixed() -> void:
	var arena := await _arena()
	var all: Array[StringName] = [&"naufrago", &"granchio", &"falena"]
	for count in range(1, all.size() + 1):
		for boss: StringName in [&"", &"soffio"]:
			var kinds := all.slice(0, count)
			arena.show_preview({side = 2.0, kinds = kinds, bosses = [] if boss == &"" else [boss], boss_sides = [2.0]})
			var shown: Array[StringName] = []
			for view: EnemyView in arena.preview_views:
				shown.append(view.kind)
				ok(not view.body.visible, "nel buio solo occhi")
				near(angle_difference(view.position.angle(), 2.0), 0.0, 0.5, "dal lato giusto")
				ok(view.position.length() > 10.0 * PX_PER_M, "fuori dalla luce più larga")
			eq(shown.count(boss), 0 if boss == &"" else 1)
			shown.erase(boss)
			eq(shown.size(), 4, "%d tipi, boss '%s'" % [count, boss])
			for kind in kinds:
				ok(kind in shown, "manca %s" % kind)
	arena.show_preview({})
	eq(arena.preview_views.size(), 0, "con Occhi chiusi non si vede nulla")
	arena.free()


## Più boss insieme: ognuno con i suoi occhi, dal suo lato.
func test_preview_shows_every_boss() -> void:
	var arena := await _arena()
	var bosses: Array[StringName] = [&"soffio", &"banco", &"palombaro"]
	arena.show_preview({side = 1.0, kinds = PREVIEW.kinds, bosses = bosses, boss_sides = [1.0, 3.0, 5.0]})
	eq(arena.preview_views.map(func(view: EnemyView) -> StringName: return view.kind).slice(4), bosses)
	for i in bosses.size():
		near(angle_difference(arena.preview_views[4 + i].position.angle(), 1.0 + 2.0 * i), 0.0, 0.5, bosses[i])
	arena.free()


## Due creature sovrapposte sembrerebbero una terza creatura.
func test_preview_eyes_never_touch() -> void:
	var arena := await _arena()
	var enemies := Db.ids(&"nemici")
	for boss in Db.ids(&"boss"):
		for i in enemies.size():
			var kinds: Array[StringName] = [enemies[i], enemies[(i + 1) % enemies.size()], enemies[(i + 3) % enemies.size()]]
			for turn in 12:
				var side := TAU * turn / 12.0
				arena.show_preview({side = side, kinds = kinds, bosses = [boss], boss_sides = [side]})
				var rects: Array[Rect2] = []
				for view: EnemyView in arena.preview_views:
					var rect := _eyes_rect(view)
					for other in rects:
						if rect.intersects(other):
							ok(false, "%s con %s, lato %d: occhi sovrapposti" % [boss, kinds, turn * 30])
					rects.append(rect)
				eq(rects.size(), 5)
	arena.free()


## Quando un paio è acceso si vedono tutti i suoi occhi, per tutto il tempo.
func test_preview_eyes_stay_open() -> void:
	var arena := await _arena()
	arena.show_preview({side = 0.0, kinds = [&"naufrago", &"polena"] as Array[StringName], bosses = [&"soffio"], boss_sides = [0.0]})
	for i in 600:
		arena.advance(FRAME_S)
		for view: EnemyView in arena.preview_views:
			eq(view.eyes.frame, 0, view.kind)
	arena.free()


func test_preview_blinks_out_of_phase() -> void:
	var arena := await _arena()
	arena.show_preview({side = 0.0, kinds = PREVIEW.kinds, bosses = [&"palombaro"], boss_sides = [0.0]})
	var changes: Array[PackedFloat32Array] = []
	var lit: Array[bool] = []
	for view: EnemyView in arena.preview_views:
		changes.append(PackedFloat32Array([0.0]))
		lit.append(view.eyes.visible)
	for step in range(1, 3601):
		arena.advance(FRAME_S)
		for i in lit.size():
			var now: bool = arena.preview_views[i].eyes.visible
			if now == lit[i]:
				continue
			var time := step * FRAME_S
			var duration := time - changes[i][-1]
			var limits := Vector2(0.3, 0.8) if lit[i] else Vector2(0.6, 1.6)
			ok(duration >= limits.x - 2.0 * FRAME_S and duration <= limits.y + 2.0 * FRAME_S,
					"occhi %d %s per %.2f s" % [i, "accesi" if lit[i] else "spenti", duration])
			changes[i].append(time)
			lit[i] = now
	for i in changes.size():
		ok(changes[i].size() > 40, "occhi %d: lampeggiano" % i)
		for j in i:
			var together := 0
			for time in changes[i]:
				together += int(time in changes[j])
			ok(together < changes[i].size() / 4.0, "occhi %d e %d sfasati" % [i, j])
	arena.free()


## Con meno lampi gli occhi in anteprima si accendono e si spengono piano, ma si accendono davvero.
func test_gentle_preview_fades() -> void:
	var arena := await _arena()
	arena.gentle = true
	arena.show_preview({side = 0.0, kinds = PREVIEW.kinds, bosses = [&"palombaro"], boss_sides = [0.0]})
	var lowest := PackedFloat32Array()
	var highest := PackedFloat32Array()
	var last := PackedFloat32Array()
	for view: EnemyView in arena.preview_views:
		last.append(_eyes_light(view))
		lowest.append(1.0)
		highest.append(0.0)
	var jump := 0.0
	for step in 1800:
		arena.advance(FRAME_S)
		for i in last.size():
			var now := _eyes_light(arena.preview_views[i])
			jump = maxf(jump, absf(now - last[i]))
			last[i] = now
			lowest[i] = minf(lowest[i], now)
			highest[i] = maxf(highest[i], now)
	ok(jump <= 0.05, "mai di colpo: %.2f in un fotogramma" % jump)
	for i in last.size():
		eq([lowest[i], highest[i]], [0.0, 1.0], "occhi %d" % i)
	arena.gentle = false
	arena.advance(FRAME_S)
	for view: EnemyView in arena.preview_views:
		ok(_eyes_light(view) in [0.0, 1.0], "tolta l'opzione lampeggiano come prima")
	arena.free()


func test_gentle_combat_has_no_flash() -> void:
	for gentle: bool in [false, true]:
		var arena := await _arena()
		var c := _combat()
		var e := c.spawn(&"naufrago", 0.0, 3.0)
		arena.bind(c)
		arena.sync(1.0)
		arena.gentle = gentle
		arena.react([_hit(e), {type = &"tower_hit", uid = e.uid, amount = 6}] as Array[Dictionary])
		arena.advance(FRAME_S)
		eq(arena.views[e.uid].body.modulate == Color.WHITE, gentle, "corpo del nemico")
		eq(arena.tower.modulate == Color.WHITE, gentle, "faro")
		ok(arena.views[e.uid].body.position != Vector2.ZERO, "il colpo si vede comunque")
		eq(arena.effects.gentle, gentle)
		arena.free()


## Con meno lampi ogni bagliore si accende piano e resta debole. Si guardano i colori disegnati davvero.
func test_gentle_marks_are_dim() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for kind: StringName in [&"shovel", &"gaze", &"beam", &"burst", &"splinter", &"impact"]:
		for gentle: bool in [false, true]:
			var effects := WatchedEffects.new()
			effects.gentle = gentle
			tree.root.add_child(effects)
			effects.add(kind, Vector2(40, 0))
			await tree.process_frame
			var label := "%s, meno lampi %s" % [kind, gentle]
			ok(not effects.used.is_empty(), label + ": non disegna nulla")
			var start: float = effects.used.max()
			eq(start < 0.05, gentle, "%s: comincia a %.2f" % [label, start])
			var most := start
			while not effects.kinds().is_empty():
				effects.used.clear()
				effects.advance(FRAME_S)
				await tree.process_frame
				for alpha in effects.used:
					most = maxf(most, alpha)
			if gentle:
				ok(most > 0.1 and most <= 0.5, "%s: arriva a %.2f" % [label, most])
			else:
				ok(most > 0.85, "%s: arriva a %.2f" % [label, most])
			effects.free()


## La risposta a un ordine si vede dal primo fotogramma anche con meno lampi: è più debole e sfuma soltanto.
func test_order_marks_show_at_once() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for kind: StringName in [&"order", &"refused"]:
		for gentle: bool in [false, true]:
			var effects := WatchedEffects.new()
			effects.gentle = gentle
			tree.root.add_child(effects)
			effects.add(kind, Vector2(40, 0))
			await tree.process_frame
			var label := "%s, meno lampi %s" % [kind, gentle]
			ok(not effects.used.is_empty(), label + ": non disegna nulla")
			var last: float = effects.used.max()
			ok(last > 0.35 and (last <= 0.5 or not gentle), "%s: comincia a %.2f" % [label, last])
			while not effects.kinds().is_empty():
				effects.used.clear()
				effects.advance(FRAME_S)
				await tree.process_frame
				for alpha in effects.used:
					ok(alpha <= last, label + ": non si riaccende")
				last = effects.used.max() if not effects.used.is_empty() else last
			effects.free()


## La Polena spegne un occhio una volta sola, senza sfarfallio.
func test_gentle_eyes_do_not_flicker() -> void:
	var arena := await _arena()
	for gentle: bool in [false, true]:
		arena.gentle = gentle
		var view := _spawn_view(arena, &"polena")
		view.gentle = gentle
		var changes := 0
		view.animate(1.5)
		var last := view.eyes.frame
		for i in 186:
			view.animate(1.5 + i * FRAME_S)
			changes += int(view.eyes.frame != last)
			last = view.eyes.frame
		eq(changes, 2 if gentle else 6)
	arena.free()


## L'opzione arriva quando l'anteprima c'è già: chi era spento non deve accendersi di colpo.
func test_gentle_starts_without_a_flash() -> void:
	var arena := await _arena()
	arena.show_preview({side = 0.0, kinds = PREVIEW.kinds, bosses = [], boss_sides = []})
	var before := arena.preview_views.map(_eyes_light)
	arena.gentle = true
	arena.advance(FRAME_S)
	for i in before.size():
		near(_eyes_light(arena.preview_views[i]), before[i], 0.05, "occhi %d" % i)
	arena.free()


## Quanto si vedono gli occhi, da 0 a 1.
func _eyes_light(view: EnemyView) -> float:
	return view.eyes.modulate.a if view.eyes.visible else 0.0


## Chi muore non sparisce di colpo: gli occhi si spengono. Un combattimento nuovo toglie anche loro.
func test_death_fades() -> void:
	var arena := await _arena()
	var c := _combat()
	var e := c.spawn(&"naufrago", 0.0, 4.0)
	arena.bind(c)
	arena.sync(0.0)
	var view := arena.views[e.uid]
	c.enemies.erase(e)
	arena.sync(0.0)
	ok(is_instance_valid(view) and not view.is_queued_for_deletion(), "si vede ancora")
	arena.advance(0.1)
	ok(view.modulate.a < 1.0, "si sta spegnendo")
	arena.advance(1.0)
	ok(view.is_queued_for_deletion())
	arena.free()


## Un colpo si vede sul nemico. Nel buio il corpo resta nascosto: lo stesso materiale lo copre ancora.
func test_hit_flashes() -> void:
	var arena := await _arena()
	var c := _combat()
	var near_one := c.spawn(&"naufrago", 0.0, 4.0)
	var far_one := c.spawn(&"naufrago", PI, 9.0)
	arena.bind(c)
	arena.sync(0.0)
	arena.react([_hit(near_one), _hit(far_one)] as Array[Dictionary])
	arena.advance(0.0)
	for e: Enemy in [near_one, far_one]:
		ok(arena.views[e.uid].body.modulate.r > 1.5, "lampo")
		eq(arena.views[e.uid].eyes.modulate, Color.WHITE, "il colore degli occhi dice chi è: non cambia mai")
		eq(arena.views[e.uid].body.material, EnemyView.BODY_MATERIAL)
	arena.advance(1.0)
	eq(arena.views[near_one.uid].body.modulate, Color.WHITE, "dura poco")
	arena.free()


func test_each_character_has_its_attack() -> void:
	var arena := await _arena()
	var c := _combat()
	var e := c.spawn(&"naufrago", 0.0, 4.0)
	var behind := c.spawn(&"naufrago", 0.0, 5.0)
	arena.bind(c)
	arena.sync(0.0)
	var shown := {}
	for id in Db.ids(&"personaggi"):
		c.state.char_order.assign([id])
		arena.effects.clear()
		arena.react([_hit(e, id), _hit(behind, id)] as Array[Dictionary])
		shown[arena.effects.kinds()[0]] = true
		if id == &"guardiano":
			eq(arena.effects.kinds().size(), 1, "un raggio solo, che li attraversa")
	eq(shown.size(), 6, "sei segni diversi: %s" % [shown.keys()])
	arena.free()


## Lo sguardo è forte quanto il bonus vero di Fissare, con le carte che lo cambiano.
func test_gaze_shows_the_real_bonus() -> void:
	# Per ogni carta: la forza a ogni colpo sul primo bersaglio, poi al primo colpo sul secondo.
	var expected := {&"": [0.1, 0.2, 0.3, 0.1], &"sguardo_lungo": [0.2, 0.4, 0.6, 0.2], &"terzo_occhio": [0.1, 0.2, 0.3, 0.25]}
	for card: StringName in expected:
		var arena := await _arena()
		var c := _combat()
		c.state.char_order.assign([&"veggente", &"becchino", &"guardiano"])
		c.state.char_card = card
		var first := c.spawn(&"palombaro", 0.0, 4.0)
		var second := c.spawn(&"naufrago", PI, 4.0)
		for e: Enemy in [first, second]:
			e.max_hp = 1e6
			e.hp = 1e6
			e.stun_t = 1e6
		arena.bind(c)
		arena.sync(1.0)
		var powers: Array[float] = []
		while powers.size() < 4:
			c.step()
			arena.effects.clear()
			arena.react(c.events)
			c.events.clear()
			for mark in arena.effects._marks:
				# Intorno ci sono anche le passive di chi aiuta.
				if mark.kind == &"gaze":
					powers.append(mark.power)
			if powers.size() == 3:
				first.hp = 0.0
		for i in 4:
			near(powers[i], expected[card][i], 0.001, "carta '%s', colpo %d" % [card, i])
		arena.free()


## I danni di un'esplosione portano il nome di chi è attivo, ma non sono un suo attacco.
func test_explosion_is_not_an_attack() -> void:
	var arena := await _arena()
	var c := _combat()
	var a := c.spawn(&"naufrago", 0.0, 4.0)
	var b := c.spawn(&"naufrago", 0.0, 5.0)
	var other := c.spawn(&"naufrago", PI, 5.0)
	arena.bind(c)
	arena.sync(0.0)
	arena.react([_hit(a, &"veggente"), {type = &"explosion", uid = a.uid}, _hit(b, &"veggente"),
			{type = &"die", uid = a.uid}, _hit(other, &"veggente")] as Array[Dictionary])
	eq(arena.effects.kinds().count(&"gaze"), 2, "gli attacchi veri")
	eq(arena.effects.kinds().count(&"burst"), 1)
	arena.advance(0.0)
	ok(arena.views[b.uid].body.modulate.r > 1.5, "ma il colpo si vede")
	arena.free()


func test_tower_reacts_to_hits() -> void:
	var arena := await _arena()
	var c := _combat()
	var close := c.spawn(&"naufrago", 0.0, 0.5)
	var polena := c.spawn(&"polena", PI, 5.0)
	arena.bind(c)
	arena.sync(0.0)
	arena.react([{type = &"tower_hit", uid = close.uid, amount = 6}] as Array[Dictionary])
	arena.advance(0.01)
	ok(arena.tower.position != Vector2.ZERO, "il faro trema")
	eq(arena.position, Vector2.ZERO, "la luce no")
	ok(&"splinter" not in arena.effects.kinds())
	arena.react([{type = &"tower_hit", uid = polena.uid, amount = 5}] as Array[Dictionary])
	ok(&"splinter" in arena.effects.kinds(), "la Polena colpisce da lontano")
	arena.advance(2.0)
	eq(arena.tower.position, Vector2.ZERO)
	eq(arena.effects.kinds(), [], "i segni durano poco")
	arena.free()


## Le fosse si vedono solo alla luce: nel buio direbbero dov'è un nemico.
func test_trapped_enemies_are_marked() -> void:
	var arena := await _arena()
	var c := _combat()
	for r: float in [4.0, 9.0]:
		var e := c.spawn(&"naufrago", 0.0, r)
		e.stun_t = 1.0
	arena.bind(c)
	arena.sync(0.0)
	eq(arena.effects.pits.size(), 1)
	c.enemies[0].stun_t = 0.0
	arena.sync(0.0)
	eq(arena.effects.pits.size(), 0)
	arena.free()


## Eventi di chi è nato e morto tra un fotogramma e l'altro: non c'è niente da mostrare.
func test_unknown_uid_is_ignored() -> void:
	var arena := await _arena()
	arena.bind(_combat())
	arena.react([{type = &"hit", uid = 99, amount = 1.0, source = &"becchino"}, {type = &"explosion", uid = 99},
			{type = &"die", uid = 99}, {type = &"tower_hit", uid = 98, amount = 1}] as Array[Dictionary])
	arena.sync(1.0)
	eq(arena.effects.kinds(), [])
	arena.free()


func _hit(e: Enemy, source := &"becchino") -> Dictionary:
	return {type = &"hit", uid = e.uid, amount = 5.0, source = source}


## Quanti fotogrammi di camminata diversi si vedono in `steps` passi di combattimento.
func _walk_frames(arena: Arena, c: Combat, e: Enemy, steps: int) -> int:
	# Il primo passo può ancora riguardare ciò che c'era prima.
	c.step()
	var frames := {}
	for i in steps:
		c.step()
		arena.sync(1.0)
		frames[arena.views[e.uid].body.frame] = true
	return frames.size()


## Il rettangolo degli occhi aperti attorno al faro, con lo spazio per i sobbalzi.
func _eyes_rect(view: EnemyView) -> Rect2:
	var size := view.eyes.get_rect().size
	var used := Rect2(_image("%s_occhi" % view.kind).get_region(Rect2i(Vector2i.ZERO, size)).get_used_rect())
	if view.eyes.flip_h:
		used.position.x = size.x - used.end.x
	return Rect2(view.position - size / 2.0 + used.position, used.size).grow(1.5)


func _creatures() -> Array[StringName]:
	return Db.ids(&"nemici") + Db.ids(&"boss")


func _data(kind: StringName) -> Dictionary:
	return Db.boss(kind) if kind in Db.ids(&"boss") else Db.enemy(kind)


func _image(name: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path("res://art/%s.png" % name))


func _is_cold_grey(image: Image) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			var p := image.get_pixel(x, y)
			if p.a > 0.0 and (p.r > p.g or p.g > p.b or p.b - p.r > 0.1):
				return false
	return true


## I gruppi di pixel pieni che si toccano: uno per occhio. L'alone è trasparente e non conta.
func _shapes(image: Image) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var seen := {}
	for y in image.get_height():
		for x in image.get_width():
			var todo: Array[Vector2i] = [Vector2i(x, y)]
			var rect := Rect2i(x, y, 1, 1)
			var area := 0
			while not todo.is_empty():
				var p: Vector2i = todo.pop_back()
				if p in seen or not Rect2i(Vector2i.ZERO, image.get_size()).has_point(p) \
						or image.get_pixelv(p).a < 1.0:
					continue
				seen[p] = true
				area += 1
				rect = rect.merge(Rect2i(p, Vector2i.ONE))
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						todo.append(p + Vector2i(dx, dy))
			if area > 0:
				found.append({rect = rect, area = area, center = Vector2(rect.position) + rect.size / 2.0})
	return found


func _check_shape(kind: StringName, eyes: Dictionary, shapes: Array[Dictionary]) -> void:
	const AREAS := {&"piccola": Vector2i(1, 4), &"media": Vector2i(5, 12), &"enorme": Vector2i(60, 200)}
	var areas := {}
	for shape in shapes:
		areas[shape.area] = true
		var size: Vector2i = shape.rect.size
		if eyes.forma in [&"tondo", &"puntino"]:
			eq(size.x, size.y, "%s: tondo" % kind)
		elif eyes.forma != &"disuguali":
			ok(size.x > size.y, "%s: allungato" % kind)
		if eyes.dimensione in AREAS:
			var limits: Vector2i = AREAS[eyes.dimensione]
			ok(shape.area >= limits.x and shape.area <= limits.y, "%s: area %d" % [kind, shape.area])
	eq(areas.size() >= 3, eyes.dimensione == &"varia", "%s: misure diverse" % kind)


func _check_layout(kind: StringName, layout: StringName, shapes: Array[Dictionary], size: Vector2i) -> void:
	var xs := {}
	var ys := {}
	var middle := Vector2.ZERO
	for shape in shapes:
		xs[shape.center.x] = true
		ys[shape.center.y] = true
		middle += shape.center / shapes.size()
	match layout:
		&"coppia":
			eq(ys.size(), 1, "%s: alla stessa altezza" % kind)
		&"fila_bassa":
			eq(ys.size(), 1, "%s: in fila" % kind)
			ok(middle.y > size.y / 2.0, "%s: bassi" % kind)
		&"fila_lunga":
			eq(ys.size(), 1, "%s: in fila" % kind)
			ok(xs.keys().max() - xs.keys().min() > size.x / 2.0, "%s: larga più di metà di lui" % kind)
		&"due_colonne":
			eq([xs.size(), ys.size()], [2, 3], "%s: due colonne" % kind)
		&"cerchio":
			var radius: float = shapes[0].center.distance_to(middle)
			for shape in shapes:
				near(shape.center.distance_to(middle), radius, 1.5, "%s: in cerchio" % kind)
		&"sparsi":
			eq([xs.size(), ys.size()], [shapes.size(), shapes.size()], "%s: sparsi" % kind)
		_:
			eq(layout, &"singolo", kind)


func _layer(item: CanvasItem) -> int:
	var z := 0
	while item != null:
		z += item.z_index
		item = item.get_parent() as CanvasItem
	return z


func _spawn_view(arena: Arena, kind: StringName) -> EnemyView:
	var c := _combat()
	var e := c.spawn(kind, 0.0, 10.0)
	arena.bind(c)
	arena.sync(0.0)
	return arena.views[e.uid]


func _arena() -> Arena:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	# Nel primo fotogramma del processo la scena non è ancora pronta.
	await tree.process_frame
	arena.set_process(false)
	return arena


func _combat() -> Combat:
	return Combat.new(RunState.new_run(1), {groups = [], bosses = []})
