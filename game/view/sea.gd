class_name Sea
## Il mare attorno all'isola del faro: i suoi colori e il moto delle onde. Lo disegna fog.gdshader, che è già a
## tutto schermo, dove la costa finisce: vedi coast.gd. In gioco la luce del faro non lo tocca mai; a notte vinta,
## in campagna, si riflette sull'acqua vicino alla riva: vedi Ending.
## Solo due colori, a quadretti: le onde sono linee spezzate che si disfano in puntini.

## Lato di sea.png, il disegno delle onde fatto da tools/make_sea.gd, in quadretti. Si ripete. Rosso: quanto
## si è vicini a una cresta; verde: quando quella cresta si spezza; blu: dove il mare è più mosso.
const PATTERN_CELLS := 256
const DEEP := Color(0.020, 0.028, 0.043)
const WAVE := Color(0.082, 0.118, 0.150)
## Gli stessi due di giorno: si vedono solo quando la partita è vinta e il faro è spento.
const DAY_DEEP := Color("35464f")
const DAY_WAVE := Color("5b727c")

## Quadretti al secondo della corrente. Va sempre dallo stesso verso: niente si accende e si spegne.
const DRIFT := 0.35
## Ogni quanti quadretti di corrente le creste si spezzano e si riformano. Divide PATTERN_CELLS.
const SWELL_STEPS := 16
## Con meno lampi il mare, e con lui la nebbia, va più piano di tante volte.
const GENTLE_SLOWDOWN := 3.0


## Di quanti quadretti la corrente ha spostato il disegno. Agli spostamenti interi pensa lo shader.
static func drift(time_s: float) -> float:
	return fposmod(DRIFT * time_s, PATTERN_CELLS)
