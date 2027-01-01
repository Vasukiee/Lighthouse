extends SceneTree
## Disegna la larva che si affaccia nella pausa e la scrive in res://art/uovo_larva.png.
## Uso: godot --headless --path game -s tools/egg_guest_art.gd, poi un import del progetto.
## È larva_corpo vista di fronte: stessa misura, stessi colori, piedi sulla stessa riga. Gli occhi sono già nel disegno.

const PATH := "res://art/uovo_larva.png"
const Sprites := preload("res://tools/make_sprites.gd")
const EYE := "e"

## Occhi aperti. Chiusi, cambiano solo le righe di BLINK.
const FRONT: Array[String] = [
	"..151......151..",
	"..151......151..",
	"...151....151...",
	"...1158888511...",
	"..118888888711..",
	"..181118811171..",
	"..181ee88ee171..",
	"..171ee77ee161..",
	"..176666666651..",
	".11117711771111.",
	"1377117117117731",
	"1373631221363731",
	"1336463223646331",
	".11141.11.14111.",
]
const BLINK: Dictionary[int, String] = {
	5: "..188888888771..",
	6: "..187778877761..",
	7: "..171117711161..",
}


func _initialize() -> void:
	var failed := build().save_png(PATH) != OK
	if failed:
		push_error("immagine non scritta: " + PATH)
	quit(1 if failed else 0)


## Due fotogrammi affiancati: occhi aperti, occhi chiusi.
static func build() -> Image:
	var shut := FRONT.duplicate()
	for y: int in BLINK:
		shut[y] = BLINK[y]
	var colour := Color(Db.enemy(&"larva").occhi.colore as String)
	var palette := Sprites.PALETTE.merged({EYE: colour})
	var open := Sprites._draw(FRONT, palette)
	var glow := Image.create_empty(open.get_width(), open.get_height(), false, Image.FORMAT_RGBA8)
	for y in open.get_height():
		for x in open.get_width():
			if FRONT[y][x] == EYE:
				glow.set_pixel(x, y, colour)
	Sprites._add_glow(glow, colour)
	open.blend_rect(glow, Rect2i(Vector2i.ZERO, glow.get_size()), Vector2i.ZERO)
	return Sprites._strip([open, Sprites._draw(shut, palette)] as Array[Image])
