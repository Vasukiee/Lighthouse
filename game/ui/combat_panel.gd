class_name CombatPanel
extends VBoxContainer
## Il pannello durante il combattimento: le carte che contano adesso. In Slot vanno i comandi.

const IDLE_ALPHA := 0.45


func show_state(s: RunState) -> void:
	var cards: Array[StringName] = s.cards.duplicate()
	if s.char_card != &"":
		cards.push_front(s.char_card)
	for i in %Cards.get_child_count():
		var row: Control = %Cards.get_child(i)
		row.visible = i < cards.size()
		if not row.visible:
			continue
		var id := cards[i]
		row.get_node("Icon").texture = load("res://art/icona_%s.png" % id)
		row.get_node("Texts/Name").text = Db.text("carte.%s.nome" % id)
		row.get_node("Texts/Effect").text = Db.card_effect(id)
		# Una sincronia dorme quando nessuno dei suoi due è attivo.
		var works: bool = Db.card(id).tipo != &"sincronia" or s.synergy_on(id)
		row.modulate.a = 1.0 if works else IDLE_ALPHA
