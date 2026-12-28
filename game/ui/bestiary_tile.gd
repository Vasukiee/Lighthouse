class_name BestiaryTile
extends PanelContainer
## Un riquadro del bestiario: disegno alla luce, nome e segno "nuovo". Si tocca tutto intero.

signal tapped


func _ready() -> void:
	%Tap.pressed.connect(tapped.emit)
	%New.text = Db.text("bestiario.nuovo")


## `kind` vuoto per chi non si conosce ancora.
func setup(kind: StringName, title: String, is_new: bool) -> void:
	# I boss restano tutti alla stessa misura, anche dove uno di loro starebbe due volte.
	%Picture.max_times = 1 if kind in Db.ids(&"boss") else 2
	%Picture.kind = kind
	%Name.text = title
	%New.visible = is_new
