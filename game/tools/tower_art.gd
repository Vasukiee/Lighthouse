extends RefCounted
## I disegni dei potenziamenti sul faro, da correggere a mano: li trasforma in immagini tools/make_tower.gd.
## Griglie di caratteri come in make_sprites.gd. Ogni potenziamento cambia aspetto ai livelli 1, 3 e 5.

## Vetro senza luce: di sera appena spento, e nel buio pieno, dove del faro resta solo la sagoma.
const MORE := {
	"k": Color("2a333b"), "K": Color("3a464f"), "g": Color("2b333c"), "G": Color("4a5661"), "z": Color("232a31"),
	# Roccia di giorno.
	"R": Color("46525b"), "Q": Color("65737d"), "P": Color("84939d"),
}
## Legno scuro: sul chiarore deve staccare come il faro.
const WOOD := {
	"1": Color("0d0f12"), "2": Color("14110f"), "3": Color("2a2119"), "4": Color("3b2e21"), "5": Color("4c3b29"),
	"6": Color("634d34"), "7": Color("7d6343"),
}

## Le lanterne della Lente, dalla punta alla riga del ballatoio, al posto delle prime sette righe del faro.
const LANTERNS: Array[Array] = [
	[],
	[
		".....r.....",
		"....rrr....",
		"...rrrrr...",
		"..rrrrrrr..",
		"..ywwwwwy..",
		"..ywwwwwy..",
		"..ywwwwwy..",
		"..rrrrrrr..",
	],
	[
		".....r.....",
		"....rrr....",
		"...rrrrr...",
		"..rrrrrrr..",
		"..ywwwwwy..",
		"..ywwwwwy..",
		"..ywwwwwy..",
		"..ywwwwwy..",
		"..ywwwwwy..",
		".rrrrrrrrr.",
	],
	[
		".....r.....",
		".....r.....",
		"....rrr....",
		"...rrrrr...",
		".rrrrrrrrr.",
		".ywwwwwwwy.",
		".ywwwwwwwy.",
		".ywwwwwwwy.",
		".ywwwwwwwy.",
		".ywwwwwwwy.",
		"rrrrrrrrrrr",
	],
]

## La porta, sulle righe 14-19 del faro: chiusa non si vede. Telaio scuro largo cinque, dentro il chiaro della scala.
const DOORS := {
	&"socchiuso": ["11111", "1rry1", "1rry1", "1rry1", "1rry1", "1rry1"],
	&"aperto": ["11111", "1yyy1", "1ywy1", "1ywy1", "1ywy1", "1ywy1"],
}
const DOOR_AT := Vector2i(5, 14)
## Lo scoglio del faro di giorno, sulle righe 19-22.
const DAY_ROCK: Array[String] = ["...RQtrrrsRR...", "..QQPPRRQQRRR..", ".QQPPRRRRQQRR2.", "QQRRR22RRR22222"]
const DAY_ROCK_AT := Vector2i(0, 19)

## Il faro delle ossa, di chi ha vinto tutto l'Esperto: osso in ombra, a metà e chiaro.
const BONE := {"e": Color("4c483d"), "n": Color("8f8773"), "b": Color("c4bca5")}
## Quanto l'osso si scurisce mentre la lampada si spegne: nel buio di chiaro ci sono solo gli occhi.
const BONE_DARK := {&"fioco": 0.15, &"brace": 0.35, &"spento": 0.5, &"buio": 0.5}
## Il teschio sopra la porta, sulle righe 9-13 del faro.
const SKULL: Array[String] = [".rrrrr.", "rbbbbbr", "rbrbrbr", "rnbbbnr", ".rbrbr."]
const SKULL_AT := Vector2i(4, 9)
## Le costole a sinistra della torre, a destra lo specchio: la prima riga, poi la colonna a ogni riga, dall'angolo in
## alto a sinistra di TOWER_CELL. La prima è la più larga, e passa davanti al ponteggio.
const RIBS: Array[Array] = [
	[4, [7, 5, 4, 3, 2, 2, 1, 1, 1, 1, 1, 1, 2, 2, 2, 3, 3, 4, 4, 5]],
	[11, [6, 5, 4, 4, 4, 4, 4, 4, 5, 5, 6, 6]],
]

## Il bastione delle Mura: quanto è largo per parte, e quanto è alto. Al massimo ha i merli.
const WALL_HALF: Array[int] = [0, 8, 9, 11]
const WALL_TALL: Array[int] = [0, 4, 6, 8]

## Il ponteggio della Riparazione: una scala, poi un piano, poi tutto attorno. Ogni pezzo: x, y, larghezza,
## altezza, colore; x e y dall'angolo in alto a sinistra di TOWER_CELL in make_tower.gd.
const SCAFFOLD: Array[Array] = [
	[],
	[
		[4, 20, 1, 7, "6"], [5, 13, 1, 7, "6"], [6, 20, 1, 7, "4"], [7, 13, 1, 7, "4"],
		[6, 15, 1, 1, "5"], [6, 18, 1, 1, "5"], [5, 21, 1, 1, "5"], [5, 24, 1, 1, "5"],
	],
	[
		[2, 17, 1, 10, "6"], [4, 17, 1, 10, "4"], [2, 19, 3, 1, "5"], [2, 22, 3, 1, "5"], [2, 25, 3, 1, "5"],
		[19, 14, 1, 13, "4"], [1, 16, 7, 1, "7"], [1, 17, 7, 1, "2"], [15, 16, 6, 1, "7"], [15, 17, 6, 1, "2"],
		[1, 12, 1, 5, "5"],
	],
	[
		[2, 10, 1, 17, "6"], [4, 10, 1, 17, "4"], [2, 13, 3, 1, "5"], [2, 19, 3, 1, "5"], [2, 22, 3, 1, "5"],
		[2, 25, 3, 1, "5"], [18, 10, 1, 17, "4"], [20, 10, 1, 17, "3"], [1, 16, 7, 1, "7"], [1, 17, 7, 1, "2"],
		[15, 16, 7, 1, "7"], [15, 17, 7, 1, "2"], [1, 10, 7, 1, "7"], [1, 11, 7, 1, "2"], [15, 10, 7, 1, "7"],
		[15, 11, 7, 1, "2"], [18, 21, 3, 1, "5"], [19, 20, 1, 1, "5"], [18, 13, 3, 1, "5"],
	],
]

const BARREL: Array[String] = [
	".77777.",
	".53335.",
	"6665543",
	"2222221",
	"6665543",
	"6665543",
	"2222221",
	"6665543",
	".55443.",
]
## I barili della Riserva: dove sta l'angolo di ognuno, dal centro del faro.
const BARRELS: Array[Array] = [
	[],
	[Vector2i(13, 5)],
	[Vector2i(13, 5), Vector2i(21, 6)],
	[Vector2i(17, -2), Vector2i(13, 6), Vector2i(21, 6)],
]

## Quanti granelli di Sale ci sono in tutto su un cerchio grande come la luce più larga.
const GRAINS: Array[int] = [0, 260, 520, 900]
const GRAINS_REACH_PX := 126.0
const GRAIN_ALPHA := [0.30, 0.18]
