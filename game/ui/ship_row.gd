class_name ShipRow
extends HBoxContainer
## Le navi al largo, in preparazione, quando si è già scelto: la nave che si è aperta da sé con il patto, l'agguato che
## arriverà in questo round, i Rematori che aspettano la fine e il buio che farà.


## Vero se in questo round c'è qualcosa da far vedere.
static func is_needed(s: RunState) -> bool:
	return Ships.are_on(s) or not Ships.gift(s).is_empty()


func show_state(s: RunState) -> void:
	var gift := Ships.gift(s)
	%Gift.visible = not gift.is_empty()
	if %Gift.visible:
		%Gift.text = gift_text(gift)
	%Ambush.visible = Ships.opened(s).get("ambush", 0.0) > 0.0
	%Ambush.text = Db.text("mappe.navi.agguato.riga")
	%Wait.visible = Ships.are_on(s)
	show_wait(s, %Crew, %Dark)


## Che cosa aspetta nell'ultimo round: i Rematori in più, e per quanto si resterà al buio.
static func show_wait(s: RunState, crew: Label, dark: Label) -> void:
	crew.text = Db.text("mappe.navi.attesa") % Ships.crew(s)
	dark.text = Db.text("mappe.navi.buio") % Db.number(Ships.dark_s(s))
	dark.visible = Ships.dark_s(s) > 0.0


## Che cosa c'era in una nave, in due parole.
static func content(ship: Dictionary) -> String:
	return Db.text("mappe.navi.agguato") if ship.ambush > 0.0 else Db.text("mappe.navi.%s" % ship.loot) % ship.amount


static func gift_text(gift: Dictionary) -> String:
	var card := Db.text("carte.%s.nome" % Ships.PACT)
	if gift.ambush > 0.0:
		return Db.text("mappe.navi.patto.agguato") % card
	return Db.text("mappe.navi.patto") % [card, content(gift)]
