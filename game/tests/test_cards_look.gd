extends FlowCase
## Le immagini delle carte e le carte larghe della scelta. La forma dice il tipo, e le cornici sono già pronte: toccare non
## ne disegna. Quelle piccole, in partita, le prova test_small_cards.gd.

const CardArt := preload("res://tools/card_art.gd")
const PICTURE := "res://art/%s.png"
## Una per tipo.
const TRIO: Array[StringName] = [&"sguardo_lungo", &"fossa_luminosa", &"notte_corta"]
const PC := Vector2i(1422, 800)


## Le immagini su disco sono quelle che lo script fa adesso.
func test_pictures_match_the_drawings() -> void:
	var made: Dictionary[String, Image] = CardArt.new().build()
	eq(made.size(), 17)
	for id in made:
		var saved := (load(PICTURE % id) as Texture2D).get_image()
		saved.convert(Image.FORMAT_RGBA8)
		eq(saved.get_size(), made[id].get_size(), id)
		var same := true
		for y in made[id].get_height():
			for x in made[id].get_width():
				var a := made[id].get_pixel(x, y)
				var b := saved.get_pixel(x, y)
				# Dove non si vede nulla, il colore lo cambia l'import.
				same = same and a.a == b.a and (a.a == 0.0 or a.is_equal_approx(b))
		ok(same, id + ": da rifare con make_cards.gd")


## Anche senza colori i tre tipi si distinguono, da grandi e da piccoli; scelta o no, la sagoma è la stessa.
func test_the_shape_tells_the_type() -> void:
	for start: String in ["carta_", "carta_piccola_"]:
		var shapes := []
		for type: StringName in Card.MARGINS:
			shapes.append(_shape(start + type))
			eq(_shape(start + type + "_scelta") == shapes[-1], true, start + type)
		for i in 3:
			ok(shapes[i] != shapes[(i + 1) % 3], start)
	for end: String in ["", "_scelta"]:
		eq(_shape("carta_piccola_sincronia_dorme" + end) == _shape("carta_piccola_sincronia"), true)


## In mezzo ai bordi c'è solo il fondo: allargata o ripetuta, la cornice non lascia righe sulla carta.
func test_the_middle_is_plain() -> void:
	for type: StringName in Card.MARGINS:
		for end: String in ["", "_scelta"]:
			var picture := (load(PICTURE % ("carta_%s%s" % [type, end])) as Texture2D).get_image()
			var margins := Card.MARGINS[type]
			var plain := true
			# Nei patti si guarda da sotto il bordo: lassù c'è anche il chiodo, che non deve ripetersi.
			for y in range(6 if type == &"patto" else margins.y, picture.get_height() - margins.w):
				for x in range(margins.x, picture.get_width() - margins.z):
					plain = plain and picture.get_pixel(x, y) == picture.get_pixel(margins.x, margins.y)
			ok(plain, type + end)
			ok(picture.get_pixel(margins.x, margins.y).is_equal_approx(CardArt.C["on" if end else "fill"]), type + end)


## Il caldo è solo della carta toccata.
func test_only_the_chosen_one_is_warm() -> void:
	for id: String in CardArt.new().build():
		if id == "carta_chiodo":
			continue
		var picture := (load(PICTURE % id) as Texture2D).get_image()
		var warm := false
		for y in picture.get_height():
			for x in picture.get_width():
				warm = warm or picture.get_pixel(x, y).is_equal_approx(CardArt.HOT)
		eq(warm, id.ends_with("_scelta"), id)


## Ci sono le stesse cose di prima: nome, tipo con i suoi, effetto, durata, e il prezzo solo nei patti.
func test_every_card_says_everything() -> void:
	for id in Db.ids(&"carte"):
		var data := Db.card(id)
		var screen := _cards_screen([id])
		await _open_alone(screen)
		var card := screen.entries[id]
		eq(card.type, data.tipo, id)
		eq(card.get_node("%Icon").texture.resource_path, "res://art/icona_%s.png" % id)
		var texts := _texts(card)
		eq(texts.size(), 5 if data.tipo == &"patto" else 4, id)
		ok(Db.text("carte.%s.nome" % id) in texts and Db.text("carte.%s.effetto" % id) in texts, id)
		eq(card.has_node("%Band"), data.tipo == &"patto", id)
		for hero: StringName in data.di:
			ok(Db.text("personaggi.%s.nome" % hero) in card.get_node("%Tag").text, id)
		var busts := card.get_node("%Art").get_children().filter(func(node: TextureRect) -> bool: return node.texture is AtlasTexture)
		eq(busts.map(func(node: TextureRect) -> String: return node.texture.atlas.resource_path),
				data.di.map(func(hero: StringName) -> String: return PICTURE % hero), id)
		_viewport.free()


## Ogni carta, su ogni schermo, anche la finestra larga del computer: il disegno sta nella sua colonna, i testi accanto, e la
## cornice non è mai più piccola dei bordi che non si stirano.
func test_texts_stay_off_the_drawing() -> void:
	for canvas: Vector2i in CANVASES + ([PC] as Array[Vector2i]):
		for id in Db.ids(&"carte"):
			var screen := _cards_screen([id])
			await _open_alone(screen, canvas)
			var card := screen.entries[id]
			_check_controls(screen, Rect2(Vector2.ZERO, canvas), "%s %s" % [canvas, id])
			var margins := Card.MARGINS[card.type]
			ok(card.size.x >= margins.x + margins.z and card.size.y >= margins.y + margins.w, "%s %s: %s" % [canvas, id, card.size])
			var drawn := Rect2(card.global_position, Vector2.ZERO)
			for part: TextureRect in card.get_node("%Art").get_children():
				drawn = drawn.merge(part.get_global_rect())
			ok(card.get_global_rect().encloses(drawn), "%s %s: il disegno esce" % [canvas, id])
			for label: Label in card.find_children("*", "Label", true, false):
				if label.is_visible_in_tree():
					ok(not label.get_global_rect().intersects(drawn), "%s %s: '%s' sul disegno" % [canvas, id, label.text])
			_viewport.free()


## Un tocco cambia solo quale immagine si vede, in un attimo, e niente si sposta.
func test_a_tap_only_swaps_the_picture() -> void:
	var screen := _cards_screen(TRIO)
	await _open_alone(screen)
	var places := screen.entries.values().map(func(card: Card) -> Rect2: return card.get_global_rect())
	for id in TRIO:
		screen.entries[id].get_node("%Tap").pressed.emit()
		await _settle()
		for other in TRIO:
			var end := "_scelta" if other == id else ""
			var card := screen.entries[other]
			eq(card.selected, other == id)
			eq(_picture(card.get_node("%Frame")), PICTURE % ("carta_%s%s" % [card.type, end]))
			if card.type == &"patto":
				eq(_picture(card.get_node("%Band")), PICTURE % ("carta_prezzo" + end))
		eq(screen.entries.values().map(func(card: Card) -> Rect2: return card.get_global_rect()), places, id)
	var start := Time.get_ticks_usec()
	for i in 30:
		screen.entries[TRIO[i % 3]].get_node("%Tap").pressed.emit()
	var each := (Time.get_ticks_usec() - start) / 30000.0
	ok(each < 5.0, "un tocco costa %.2f ms" % each)
	_viewport.free()


## La sagoma di un'immagine: dove c'è qualcosa.
func _shape(id: String) -> PackedByteArray:
	var picture := (load(PICTURE % id) as Texture2D).get_image()
	var shape := PackedByteArray()
	for y in picture.get_height():
		for x in picture.get_width():
			shape.append(int(picture.get_pixel(x, y).a > 0.0))
	return shape


func _picture(panel: Control) -> String:
	return (panel.get_theme_stylebox("panel") as StyleBoxTexture).texture.resource_path
