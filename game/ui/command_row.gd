class_name CommandRow
extends HBoxContainer
## La riga degli ordini, in combattimento: cosa fa un tocco con l'eroe attivo, e "Auto" per restituirgli il
## comando. Per il Becchino è il pulsante della Fossa, che si riempie mentre si ricarica.

signal fossa_requested
signal auto_requested

## Per quanto si legge perché la Fossa non si è aperta.
const REFUSAL_S := 1.5
const REASONS := {&"recharge": "ordini.fossa.presto", &"nobody": "ordini.fossa.nessuno", &"empty": "ordini.fossa.vuota"}

## Per quanto si legge un avviso.
const NOTICE_S := 1.8

var _refusal := &""
var _refusal_left := 0.0
## Di cosa parla l'avviso, e cosa dice. Vuoto se non ce n'è.
var _notice_title := ""
var _notice := ""
var _notice_left := 0.0


func _ready() -> void:
	%Auto.text = Db.text("ordini.auto")
	%Fossa.pressed.connect(fossa_requested.emit)
	%Auto.pressed.connect(auto_requested.emit)


## Si può chiamare a ogni fotogramma. Con `on` falso si legge soltanto.
func show_state(c: Combat, on: bool) -> void:
	var kind := Orders.kind_for(c.state.active())
	var ordered := c.attacks.has_order()
	%Fossa.visible = kind == &"fossa"
	%Hint.visible = kind != &"fossa"
	%Auto.visible = ordered
	if kind == &"fossa":
		_show_fossa(c.attacks, ordered)
	else:
		%Hint.text = Db.text("ordini.%s.%s" % [Db.character(c.state.active()).abilita.id, "attivo" if ordered else "guida"]
				+ (".duello" if c is Duel and (c as Duel).is_open() else ""))
	if not _notice.is_empty():
		_show_notice(kind == &"fossa")
	_enable(on)


## Niente ordini fino al prossimo show_state().
func lock() -> void:
	_enable(false)


## Dice per un attimo perché la Fossa non si è aperta, recharge o nobody, o che non ha preso nessuno, empty. Con &"" smette.
func refuse(why: StringName) -> void:
	_refusal = why
	_refusal_left = REFUSAL_S


## Scrive per un attimo un avviso su `title` al posto di ciò che c'è di solito. Con "" smette.
func notify(title: String, text: String) -> void:
	_notice_title = title
	_notice = text
	_notice_left = NOTICE_S


func advance(delta: float) -> void:
	_notice_left -= delta
	if _notice_left <= 0.0:
		_notice = ""
	_refusal_left -= delta
	if _refusal_left <= 0.0:
		_refusal = &""


## Nel riquadro della Fossa prende anche il posto del titolo, o sembrerebbe parlare di lei.
func _show_notice(in_fossa: bool) -> void:
	if in_fossa:
		%FossaTitle.text = _notice_title
		%FossaTitle.theme_type_variation = &"Warm"
		%FossaNote.text = _notice
	else:
		%Hint.text = Db.text("ordini.avviso") % [_notice_title, _notice[0].to_lower() + _notice.substr(1)]


func _show_fossa(attacks: Attacks, by_hand: bool) -> void:
	var ready := attacks.fossa_ready()
	var waiting := by_hand and ready
	# Il motivo si legge solo finché è vero.
	if not by_hand or (ready and _refusal == &"recharge"):
		_refusal = &""
	%Charge.value = 1.0 if ready else attacks.fossa_charge()
	%Charge.theme_type_variation = &"ChargeReady" if waiting else &"Charge"
	%Fossa.theme_type_variation = &"ActiveCell" if waiting else &""
	%FossaTitle.theme_type_variation = &"Warm" if waiting else &""
	var state := "automatica" if not by_hand else ("pronta" if ready else "ricarica")
	%FossaTitle.text = Db.text("ordini.fossa." + state)
	%FossaNote.text = Db.text(REASONS[_refusal] if _refusal != &"" else "ordini.fossa.%s.nota" % state)


func _enable(on: bool) -> void:
	%Fossa.disabled = not on
	%Auto.disabled = not on
