class_name Enemy
extends RefCounted
## Un nemico in campo. Lo muove Combat. Distanze in metri dal centro del faro, tempi in secondi.

var uid: int
var kind: StringName
var is_boss: bool
## La voce di nemici.json o boss.json, in sola lettura.
var data: Dictionary
## Lato da cui arriva, in radianti.
var angle: float
var r: float
## Distanza al passo precedente: serve alla grafica per interpolare, e dice se si è mosso.
var prev_r: float
## Il lato al passo precedente, per la grafica: i nemici comuni non lo cambiano, i pezzi e le Nemesi sì.
var prev_angle: float
var hp: float
var max_hp: float
## Vero se adesso è illuminato.
var lit: bool
## Vero da quando è entrato nella luce la prima volta.
var entered: bool
## Le fasce in cui si è già trovato: gli effetti d'ingresso valgono una volta sola, vedi Bands.
var bands_entered: Array[StringName] = []
## Vero da quando è entrato nel Centro. Se il Marchio è attivo lo dice Combat.is_marked().
var marked: bool
## Vero da quando la Risacca l'ha spinto, da solo o con chi gli era vicino: vale una volta sola. La Campana non conta.
var was_pushed: bool
## Tempo di blocco rimasto.
var stun_t: float
## Quanto lo tengono ancora l'amo e la rete del Pescatore: intanto è anche bloccato, vedi `stun_t`.
var hook_t: float
var net_t: float
## Quanto manca perché l'amo finisca di tirarlo fuori dal buio, vedi Attacks.pull().
var haul_t: float
## Quanto dura ancora lo scatto che l'amo può cogliere, vedi Attacks.snaps().
var snap_t: float
## Vero mentre pende dalla corda invece di sparire nel buio, vedi BossMoves.
var is_hung: bool
## Quanto la Risacca o la Campana deve ancora spingerlo verso il buio.
var push_left_m: float
## Rallentamento totale nell'ultimo passo: 0.3 = 30%.
var slow: float
## Tempo che manca al prossimo colpo al faro.
var attack_t: float
## Colpi di seguito ricevuti dalla Veggente.
var hits_in_row: int

# --- Solo dei boss, vedi BossMoves ---

## Quante volte è già tornato, o si è già diviso.
var act: int
## L'uid di quello da cui vengono tutti i pezzi di un boss che si divide, lui compreso: insieme contano come uno.
var family: int
## Di quanto si moltiplicano il suo passo e i suoi colpi.
var pace := 1.0
var strength := 1.0
## Da quanto dura questo giro del respiro.
var breath_t: float
## Mentre trattiene il fiato: quanto bisogna colpirlo in tutto per spezzarlo, e quanto manca.
var breath_need: float
var breath_left: float
var is_inhaling: bool
## Vero mentre soffia, e la luce è più corta.
var is_blowing: bool
## Vero se in questo giro gli hanno già spezzato il fiato.
var breath_broken: bool
## Vero da quando gli spezzano il fiato al prossimo soffio: intanto subisce più danni.
var is_breathless: bool
## Vero da quando si è sentito che sta tornando dal buio.
var is_heard: bool

# --- Solo del Relitto e dei suoi, vedi Wreck ---

## Vero mentre è al largo: niente lo può toccare.
var is_sunk: bool
## Quanti oblò ha accesi: tutti, tranne mentre è al largo.
var portholes: int
## Vero se se n'è andato con il boss che l'aveva chiamato, il Relitto o la Nenia: alla fine del passo non c'è più.
var is_drowned: bool
## Vero finché resta al riparo dietro di lui. Quanto gli sta dietro e quanto di lato, in metri: il segno dice da che parte.
var is_hiding: bool
var behind_m: float
var side_m: float
## Vero finché gli gira attorno: da quando esce a quando ne supera la prua.
var is_rounding: bool

# --- Solo della Nenia e di chi rialza, vedi Veil ---

## Vero mentre canta, e quante volte ha già finito di cantare.
var is_singing: bool
var songs: int
## Vero se l'ha rialzato lei, e quanto manca perché sia in piedi: intanto sta fermo, ma non è bloccato.
var has_risen: bool
var rise_t: float
