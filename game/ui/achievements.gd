class_name AchievementsScreen
extends Control
## La pagina degli obiettivi: prima quelli riusciti, poi gli altri. Di quelli nascosti non si dice nulla.
## Chi la usa imposta `profile` prima di aggiungerla.

signal closed

const ENTRY: PackedScene = preload("res://ui/entry.tscn")
const HIDDEN_ICON: Texture2D = preload("res://art/icona_nascosto.png")
## Quanto si vedono le icone di quelli che mancano.
const MISSING_TINT := Color(1.0, 1.0, 1.0, 0.35)

## Il risultato di SaveStore.profile().
var profile := {}
var entries: Dictionary[StringName, Entry] = {}


func _ready() -> void:
	var ids := Achievements.ids()
	%Title.text = Db.text("obiettivi.titolo")
	%Count.text = Db.text("obiettivi.conto") % [Achievements.done_count(profile), ids.size()]
	%Close.text = Db.text("obiettivi.chiudi")
	%Close.pressed.connect(closed.emit)
	for done: bool in [true, false]:
		for id in ids:
			if Achievements.is_done(profile, id) == done:
				_add_entry(id, done)


func _add_entry(id: StringName, done: bool) -> void:
	var entry: Entry = ENTRY.instantiate()
	%List.add_child(entry)
	entries[id] = entry
	if not done:
		entry.dim(MISSING_TINT)
	if not done and Db.achievement(id).nascosto:
		entry.setup(HIDDEN_ICON, Db.text("obiettivi.ignoto"), Db.text("obiettivi.ignoto.come"))
		return
	entry.setup(load("res://art/icona_%s.png" % id), Db.text("obiettivi.%s.nome" % id), Db.text("obiettivi.%s.come" % id))
	var parts := Achievements.progress(profile, id)
	if Achievements.is_new(profile, id):
		entry.mark_new(Db.text("obiettivi.nuovo"))
	elif not done and parts.y > 0:
		entry.mark(false, Db.text("obiettivi.conto") % [parts.x, parts.y])
