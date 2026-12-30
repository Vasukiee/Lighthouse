extends SceneTree
## Disegna le cornici delle carte con card_art.gd e le scrive in res://art. Larghe, per la scelta: carta_TIPO.png, che si
## allarga dove dice Card.MARGINS, carta_prezzo.png e carta_chiodo.png. Piccole, per la partita: carta_piccola_TIPO.png.
## Uso: godot --headless --path game -s tools/make_cards.gd, poi un import del progetto.

const Art := preload("res://tools/card_art.gd")
const PATH := "res://art/%s.png"


func _initialize() -> void:
	var failed := 0
	var images := Art.new().build()
	for id in images:
		if images[id].save_png(PATH % id) != OK:
			push_error("cornice non scritta: " + id)
			failed += 1
		print("%s: %s" % [id, images[id].get_size()])
	quit(1 if failed > 0 else 0)
