class_name SheetPart
extends PanelContainer
## Una parte della scheda di un personaggio: abilità, crescita o passiva. Spenta è attenuata, ma
## si legge bene quando vale.

const IDLE_ALPHA := 0.68


## `explanation` dice cosa fa, `now` con che valori.
func show_texts(title: String, explanation: String, now: String) -> void:
	%Title.text = title
	%Text.text = explanation
	%Now.text = now
	%Live.visible = false
	%Bar.visible = false


## `status` dice da quando o fino a quando vale. Con `readable` non si attenua anche se non è accesa.
func mark(on: bool, status: String, readable := false) -> void:
	theme_type_variation = &"Active" if on else &"Cell"
	%Status.text = status
	%Status.theme_type_variation = &"Warm" if on else &"Small"
	%Body.modulate.a = 1.0 if on or readable else IDLE_ALPHA


func show_bar(value: float, amount: String) -> void:
	%Bar.visible = true
	%Bar.value = value
	%Amount.text = amount


## Una riga che vale solo in questo istante del combattimento.
func show_live(text: String) -> void:
	%Live.visible = true
	%Live.text = text


## Le carte che cambiano questa parte, con il loro effetto.
func show_cards(ids: Array[StringName]) -> void:
	%Cards.visible = not ids.is_empty()
	%Cards.text = "\n".join(ids.map(func(id: StringName) -> String:
		return Db.text("scheda.carta") % [Db.text("carte.%s.nome" % id), Db.text("carte.%s.effetto" % id)]))
