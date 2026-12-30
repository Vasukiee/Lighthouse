extends PlayCase
## Le carte possedute durante la partita: piccole, in piedi, con la sagoma del loro tipo. Le immagini le prova
## test_cards_look.gd.

const PICTURE := "res://art/%s.png"


## Durante la partita ogni carta è in piedi, con la sua sagoma: quella che dorme è spenta, quella aperta ha il bordo caldo.
func test_small_cards_in_play() -> void:
	var play := await _play(11)
	var s := play.controller.state
	s.char_card = &"cristallo"
	s.cards.assign([&"epitaffio", &"faro_puntato", &"debito"])
	play.controller.changed.emit()
	_run(play, Play.GUARD_S + 0.1)
	await _open_tower(play)
	var buttons: Array[Button] = play.get_node("%Panel").get_node("%Cards").shown_buttons()
	eq(buttons.size(), 4)
	var frames := []
	for i in 4:
		var id: StringName = [&"cristallo", &"epitaffio", &"faro_puntato", &"debito"][i]
		var awake: bool = Db.card(id).tipo != &"sincronia" or s.synergy_on(id)
		var frame := "carta_piccola_%s%s" % [Db.card(id).tipo, "" if awake else "_dorme"]
		frames.append(frame)
		eq(_shown_frame(buttons[i]), PICTURE % frame, id)
		eq(buttons[i].get_node("Shade").visible, not awake, id)
		ok(buttons[i].size.x >= MIN_TOUCH_PX and buttons[i].size.y > buttons[i].size.x, "%s in piedi: %s" % [id, buttons[i].size])
		for part: Control in buttons[i].get_children():
			ok(buttons[i].get_global_rect().encloses(part.get_global_rect()), "%s: %s esce" % [id, part.name])
		buttons[i].button_pressed = true
		eq(_shown_frame(buttons[i]), PICTURE % (frame + "_scelta"), id)
		if i > 0:
			eq(_shown_frame(buttons[i - 1]), PICTURE % frames[i - 1], "quella di prima si spegne")
	ok("carta_piccola_sincronia_dorme" in frames, str(frames))
	buttons[3].button_pressed = false
	eq(_shown_frame(buttons[3]), PICTURE % frames[3])
	_free()


## La cornice che si vede: una sola alla volta.
func _shown_frame(button: Button) -> String:
	eq(button.get_node("Frame").visible, not button.get_node("Open").visible)
	return button.get_node("Open" if button.get_node("Open").visible else "Frame").texture.resource_path
