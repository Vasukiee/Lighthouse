class_name Entry
extends PanelContainer
## Un riquadro con immagine, titolo e testi. Con `tappable` si tocca tutto intero.

signal tapped

const NEW_COLOUR := Color(1.0, 0.941, 0.784)

var tappable := false:
	set(value):
		tappable = value
		%Tap.visible = value


func _ready() -> void:
	%Tap.pressed.connect(tapped.emit)
	%Lines.visible = false


func setup(texture: Texture2D, title: String, tag := "") -> void:
	%Icon.texture = texture
	%Icon.visible = texture != null
	# Gli occhi restano della misura che hanno in gioco: fa parte di come si riconoscono.
	%Icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED if texture is AtlasTexture \
			else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	%Title.text = title
	%Tag.text = tag
	%Tag.visible = not tag.is_empty()


## Il segno di ciò che non si è ancora visto, come nel bestiario.
func mark_new(badge: String) -> void:
	%Badge.text = badge
	%Badge.theme_type_variation = &"Small"
	%Badge.add_theme_color_override("font_color", NEW_COLOUR)


## Attenua un riquadro di ciò che non si ha ancora: il titolo perde il colore, l'icona prende `tint`.
func dim(tint: Color) -> void:
	%Icon.modulate = tint
	%Title.theme_type_variation = &""


## Una riga di testo sotto il titolo, che va a capo da sola.
func add_line(text: String, variation := &"Small") -> void:
	var line := Label.new()
	line.text = text
	line.theme_type_variation = variation
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_constant_override("line_spacing", -2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%Lines.add_child(line)
	%Lines.visible = true


## Mette in evidenza chi è scelto, con una scritta accanto al titolo.
func mark(selected: bool, badge := "") -> void:
	theme_type_variation = &"Active" if selected else &"Cell"
	%Badge.text = badge
