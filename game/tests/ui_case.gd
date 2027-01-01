class_name UiCase
extends TestCase
## Base dei test delle schermate: tela, tocchi e controllo della disposizione.

const FRAME_S := 1.0 / 60.0
## Tele della finestra "expand" con base 360×800: il telefono e uno schermo più corto (360×640).
const CANVASES: Array[Vector2i] = [Vector2i(360, 800), Vector2i(360, 808), Vector2i(450, 800)]
## Fotocamera del Pixel 9 e barra in basso, in unità della tela.
const PHONE_MARGINS := Vector4(0, 47, 0, 21)
const MIN_TOUCH_PX := 48.0
## La notte che _four_heroes() cambia.
const FOUR := 3

var _viewport: SubViewport
## Vero se i messaggi devono dire il nome dei nodi e mai ciò che c'è scritto.
var _hide_texts := false
## Dove il dito ha toccato per ultimo.
var _finger_at := Vector2.ZERO


func _check_controls(root: Control, canvas: Rect2, label: String) -> void:
	var shown: Array[Control] = []
	for control: Control in root.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree():
			continue
		if control is Button or control is Slider:
			ok(control.size.y >= MIN_TOUCH_PX and control.size.x >= MIN_TOUCH_PX, "%s: %s piccolo %s" % [label, control.name, control.size])
		if control is Button or control is Slider or (control is Label and not control.text.is_empty()):
			var rect := control.get_global_rect()
			var scroll := _scroll_of(control)
			if scroll != null:
				# Di ciò che scorre conta solo la parte che si vede adesso.
				rect = rect.intersection(scroll.get_global_rect())
				if not rect.has_area():
					continue
			ok(canvas.encloses(rect), "%s: %s fuori %s" % [label, _describe(control), rect])
			var box := control.get_parent_control().get_global_rect()
			ok(box.grow(0.5).encloses(rect), "%s: %s esce dal suo riquadro" % [label, _describe(control)])
			for other in shown:
				# Un Entry si tocca tutto: il suo pulsante sta sotto i testi.
				if other.is_ancestor_of(control) or other.name == "Tap" and other.get_parent().is_ancestor_of(control):
					continue
				var other_rect := other.get_global_rect()
				if _scroll_of(other) != null:
					other_rect = other_rect.intersection(_scroll_of(other).get_global_rect())
				if other_rect.grow(-0.5).intersects(rect):
					ok(false, "%s: %s sopra %s" % [label, _describe(control), _describe(other)])
			shown.append(control)
		if control is Label or control is Button:
			_check_font(control, label)
		if control is Label:
			var needed: float = control.get_combined_minimum_size().y
			if control.autowrap_mode == TextServer.AUTOWRAP_OFF:
				needed = 0.0
				for line in control.text.split("\n"):
					needed = maxf(needed, control.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1,
							control.get_theme_font_size("font_size")).x)
				ok(control.size.x >= needed - 0.5, "%s: %s tagliato, %.0f su %.0f" % [label, _describe(control), control.size.x, needed])
			else:
				ok(control.size.y >= needed - 0.5, "%s: %s tagliato" % [label, _describe(control)])
	# Un riquadro più largo dello schermo si mangia i bordi, e ciò che contiene finisce contro il vetro.
	var screen := root.get_viewport_rect()
	for box: Container in root.find_children("*", "Container", true, false):
		if box.is_visible_in_tree() and _scroll_of(box) == null:
			var wide := box.get_global_rect()
			ok(wide.position.x >= screen.position.x - 0.5 and wide.end.x <= screen.end.x + 0.5, "%s: %s più largo dello schermo %s" % [label, box.name, wide])
	ok(not shown.is_empty(), label)


## I caratteri sono a quadretti: hanno una misura sola, o il doppio per i titoli, e solo le lettere disegnate.
## Se una manca, Godot la prende da un altro carattere senza dirlo.
func _check_font(control: Control, label: String) -> void:
	var font := control.get_theme_font("font") as FontFile
	var px := control.get_theme_font_size("font_size")
	if control.text.is_empty():
		return
	if font == null or font.fixed_size == 0:
		ok(false, "%s: %s non usa i caratteri del gioco" % [label, control.name])
		return
	ok(px % font.fixed_size == 0, "%s: %s alto %d, il carattere è da %d" % [label, control.name, px, font.fixed_size])
	for i in control.text.length():
		var code: int = control.text.unicode_at(i)
		if code != 10 and not font.has_char(code):
			ok(false, "%s: a %s manca la lettera %x" % [label, control.name, code])


## Una notte con quattro eroi e quattro boss tra le prime, che ci sono di sicuro: la terza lo diventa, fino a Db.reset().
func _four_heroes() -> void:
	Db.override("notti.%d" % FOUR, Db.night(FOUR).merged({eroi = ["cerusico", "becchino", "veggente", "guardiano"],
			boss = ["palombaro", "soffio", "banco", "palombaro"]}, true))


## Una partita in preparazione, nella partita libera o in una notte, con la prima squadra possibile.
func _night_controller(night: int, round_number: int) -> RunController:
	return Play.debug_controller(round_number, Nights.teams(night)[0], night)


func _shown_children(root: Node) -> Array[Node]:
	return root.get_children().filter(func(child: Control) -> bool: return child.visible)


## I comandi non chiedono più larghezza dello schermo, che altrimenti si allarga e mangia i margini.
func _check_width(play: Play, label: String) -> void:
	var needed: float = play.get_node("%Safe").get_combined_minimum_size().x
	ok(needed <= play.size.x, "%s: servono %.0f unità su %.0f" % [label, needed, play.size.x])


func _describe(control: Control) -> String:
	return "'%s'" % control.text if control is Label and not _hide_texts else String(control.name)


func _scroll_of(control: Control) -> ScrollContainer:
	var node := control.get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	return node as ScrollContainer


func _texts(root: Node) -> Array:
	return root.find_children("*", "Label", true, false) \
			.filter(func(l: Label) -> bool: return l.is_visible_in_tree()) \
			.map(func(l: Label) -> String: return l.text)


func _open_viewport(canvas: Vector2i) -> void:
	_viewport = SubViewport.new()
	_viewport.size = canvas
	(Engine.get_main_loop() as SceneTree).root.add_child(_viewport)


func _tap(at: Vector2) -> void:
	_touch(at, true)
	_touch(at, false)


## Come sul telefono: prima il mouse che Android simula, poi il dito vero.
func _touch(at: Vector2, pressed: bool) -> void:
	_finger_at = at
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	event.device = InputEvent.DEVICE_ID_EMULATION
	_viewport.push_input(event)
	var finger := InputEventScreenTouch.new()
	finger.position = at
	finger.pressed = pressed
	_viewport.push_input(finger)


func _move(at: Vector2) -> void:
	var relative := at - _finger_at
	_finger_at = at
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = at
	event.global_position = at
	event.device = InputEvent.DEVICE_ID_EMULATION
	_viewport.push_input(event)
	var finger := InputEventScreenDrag.new()
	finger.position = at
	finger.relative = relative
	_viewport.push_input(finger)


## La disposizione si sistema a fine fotogramma, un livello per volta.
func _settle() -> void:
	for i in 4:
		await (Engine.get_main_loop() as SceneTree).process_frame
