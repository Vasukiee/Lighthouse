class_name Looks
extends RefCounted
## Quali disegni usano le schermate per gli eroi, per le Nemesi e per il faro. L'aspetto nuovo di un eroe o del faro è
## solo un disegno: in partita non cambia niente.

## Gli eroi che portano l'aspetto nuovo, vedi Nemeses. Lo imposta Main quando legge o cambia il profilo.
static var worn: Array[StringName] = []
## Gli eroi che possono portarlo.
static var owned: Array[StringName] = []
## Vero se il faro porta l'aspetto delle ossa, vedi Campaign.has_bones().
static var bones := false


## Legge gli aspetti da un profilo, vedi SaveStore.profile().
static func follow(profile: Dictionary) -> void:
	worn.assign(profile.nemesi.looks)
	bones = profile.campagna.ossa
	owned = Db.ids(&"personaggi").filter(func(hero: StringName) -> bool: return Nemeses.has_look(profile, hero))


## Il ritratto di un eroe, con l'aspetto scelto.
static func portrait(hero: StringName) -> Texture2D:
	return load("res://art/%s%s.png" % [hero, "_nuovo" if hero in worn else ""])


## La striscia di pose di un eroe quando esce dal faro, con l'aspetto scelto.
static func figure(hero: StringName) -> Texture2D:
	return load("res://art/scena_%s%s.png" % [hero, "_nuovo" if hero in worn else ""])


## Il nome con cui si cercano i disegni di una creatura ferma, da mostrare fuori dal campo. Quelli del duello hanno
## molte pose: ogni Nemesi ha anche un ritratto suo, fatto come le altre creature.
static func creature(kind: StringName) -> StringName:
	return StringName("ritratto_" + kind) if kind in Db.nemesis_ids() else kind
