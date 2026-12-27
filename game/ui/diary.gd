class_name DiaryScreen
extends Control
## Il diario delle creature. Chi lo usa imposta `known` prima di aggiungerlo.

signal closed

const ENTRY: PackedScene = preload("res://ui/entry.tscn")

## Le voci sbloccate: id di nemici e boss.
var known: Array = []


func _ready() -> void:
	%Title.text = Db.text("diario.titolo")
	%Guide.text = Db.text("diario.guida")
	%Close.text = Db.text("diario.chiudi")
	%Close.pressed.connect(closed.emit)
	for kind: StringName in Db.ids(&"nemici") + Db.ids(&"boss"):
		var entry: Entry = ENTRY.instantiate()
		%List.add_child(entry)
		if kind not in known:
			entry.setup(null, Db.text("diario.ignoto"))
			continue
		var path := Db.creature_path(kind)
		entry.setup(EnemyView.eyes_texture(kind), Db.text(path + ".nome"),
				Db.text(path + ".aspetto") + "\n" + Db.text(path + ".comportamento"))
