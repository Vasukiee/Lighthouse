class_name PlayCase
extends UiCase
## Base dei test che guidano la sola schermata di gioco, a mano, senza salvataggi se non richiesti.


func _circle(play: Play) -> float:
	return play.arena.fog.material.get_shader_parameter("light_px")


## Vero se si vedono i comandi della preparazione.
func _is_preparing(play: Play) -> bool:
	return play.get_node("%Panel").get_node("%Ignite").is_visible_in_tree()


## La pagina Faro: in preparazione si comincia da quella della luce.
func _open_tower(play: Play) -> void:
	play.get_node("%Panel").get_node("%TowerTab").button_pressed = true
	await _settle()


func _ignite(play: Play) -> void:
	play.get_node("%Panel").get_node("%Ignite").pressed.emit()


## Dopo i round 2, 7 e 12 il mare porta due artefatti: li lascia.
func _decline_artifacts(play: Play) -> void:
	play.get_node("%Offer").chosen.emit(&"")


func _buy(play: Play, id: StringName) -> void:
	play.get_node("%Panel").buttons[id].pressed.emit()


## Chiude il combattimento con una vittoria, senza giocarlo.
func _win(play: Play) -> void:
	play.controller.combat.finished = true
	play.controller.combat.won = true
	_run(play, FRAME_S)


func _run(play: Play, seconds: float) -> void:
	for i in ceili(seconds / FRAME_S):
		play.advance(FRAME_S)


func _play(round_number: int, canvas := CANVASES[1]) -> Play:
	return await _play_with(Play.debug_controller(round_number), canvas)


func _play_with(controller: RunController, canvas := CANVASES[1]) -> Play:
	_open_viewport(canvas)
	var play: Play = load("res://ui/play.tscn").instantiate()
	play.controller = controller
	_viewport.add_child(play)
	await _settle()
	play.set_process(false)
	return play


func _free() -> void:
	_viewport.free()
