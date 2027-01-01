extends SceneTree
## Disegna le immagini degli Easter egg del menu e le scrive in res://art, con il nome "uovo_NOME".
## Uso: godot --headless --path game -s tools/egg_art.gd, poi un import del progetto.
## Ogni disegno è una griglia di caratteri: "." è trasparente, gli altri stanno in PALETTE. I fotogrammi stanno uno accanto
## all'altro.

const PATH := "res://art/uovo_%s.png"
const PALETTE := {
	"1": Color("0d1115"),
	"2": Color("2a333b"),
	"4": Color("65737d"),
	"8": Color("e8eef1"),
	"C": Color("35526f"),
	"G": Color("27463f"),
	"K": Color("7a5530"),
	"X": Color("6a2b28"),
	"Y": Color("7d5a2f"),
	"Z": Color("2f5a46"),
	"b": Color("4a3a22"),
	"c": Color("7db4e6"),
	"e": Color("d9c899"),
	"f": Color("cbb783"),
	"g": Color("3f6b60"),
	"h": Color("7fae9d"),
	"k": Color("b98a54"),
	"l": Color("2a333b"),
	"m": Color("a8915f"),
	"n": Color("7b6640"),
	"p": Color("e6d7ae"),
	"q": Color("a8946a"),
	"w": Color("fff0c8"),
	"x": Color("cf4a3c"),
	"y": Color("f2b45c"),
	"z": Color("6fc08c"),
}

## La bottiglia con il foglietto: due fotogrammi di dondolio, 18x12. Il mare le copre già la pancia.
const BOTTLE: Array[Array] = [
	[
		"..................",
		"..................",
		"....111111111.....",
		"....hh8hhhgg111111",
		"..11ppppppghhgGkK1",
		".1hpqqpqqpgggGGkK.",
		".18pppppppgG11111.",
		".1gpqpqqppG1......",
		".4444444444.......",
		"..222222222.......",
		"...2..............",
		"..................",
	],
	[
		"..................",
		"..................",
		"..111111111.......",
		".1hphh8hhhg.......",
		".18pppppppg11.....",
		".1gpqqpqqpgg11111.",
		".1gpppppppghhgGkK1",
		"..1GqpqqppGggGGkK1",
		"...44444444444444.",
		"....22222222......",
		"..................",
		"..................",
	],
]

## Il biglietto aperto, 48x40, da allargare a nove pezzi: 8 px ai lati, 12 sopra e sotto. Il testo sta dentro quei bordi.
const NOTE: Array[Array] = [
	[
		"................................................",
		"..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..",
		".bnnnnppppppppppppppppppppppppppppppppppppnnnnb.",
		".bnbbneeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeenbbnb.",
		".bnbnneeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeennbnb.",
		".bnbbbffffffffffffffffffffffffffffffffffffbbbnb.",
		".bnnnnmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmnnnnb.",
		".bnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnb.",
		"..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..",
		"....bmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmb....",
		"....bffffffffffffffffffffffffffffffffffffffb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bpeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeefmb....",
		"....bffffffffffffffffffffffffffffffffffffffb....",
		"..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..",
		".bnnnnppppppppppppppppppppppppppppppppppppnnnnb.",
		".bnbbneeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeenbbnb.",
		".bnbnneeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeennbnb.",
		".bnbbbffffffffffffffffffffffffffffffffffffbbbnb.",
		".bnnnnmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmnnnnb.",
		".bnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnb.",
		"..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..",
		"................................................",
	],
]

## Il filo di lanterne, 35x26, due fotogrammi accesi a turno. Il faro, 15x23, comincia 10 px più a destra e 2 più in basso.
const LANTERNS: Array[Array] = [
	[
		"...................................",
		"...................................",
		"...................................",
		"...................................",
		"...................................",
		"...................................",
		"...................................",
		"...................................",
		"............l.........l............",
		"...................................",
		"...........l...........l...........",
		"..........wx..l.....l..YY..........",
		".........lxx...lllll...YYl.........",
		"........l......wz.CC......l........",
		".......YY......zz.CC......wz.......",
		".......YY.................zz.......",
		".....ll.....................ll.....",
		"....wz.......................CC....",
		"..llzz.......................CCll..",
		"lCC.............................wxl",
		"lCC.............................xxl",
		"l.................................l",
		"l.................................l",
		"...................................",
		"...................................",
		"...................................",
	],
	[
		"...................................",
		"...................................",
		"...................................",
		"...................................",
		"...................................",
		"...................................",
		"...................................",
		"...................................",
		"............l.........l............",
		"...................................",
		"...........l...........l...........",
		"..........XX..l.....l..wy..........",
		".........lXX...lllll...yyl.........",
		"........l......ZZ.wc......l........",
		".......wy......ZZ.cc......ZZ.......",
		".......yy.................ZZ.......",
		".....ll.....................ll.....",
		"....ZZ.......................wc....",
		"..llZZ.......................ccll..",
		"lwc.............................XXl",
		"lcc.............................XXl",
		"l.................................l",
		"l.................................l",
		"...................................",
		"...................................",
		"...................................",
	],
]


func _initialize() -> void:
	var failed := 0
	var images := build()
	for name: String in images:
		if images[name].save_png(PATH % name) != OK:
			push_error("immagine non scritta: " + name)
			failed += 1
	quit(1 if failed > 0 else 0)


## Nome → Image, con i fotogrammi uno accanto all'altro.
static func build() -> Dictionary[String, Image]:
	return {"bottiglia": _draw(BOTTLE), "biglietto": _draw(NOTE), "lanterne": _draw(LANTERNS)}


static func _draw(frames: Array[Array]) -> Image:
	var wide: int = frames[0][0].length()
	var image := Image.create_empty(wide * frames.size(), frames[0].size(), false, Image.FORMAT_RGBA8)
	for i in frames.size():
		for y in frames[i].size():
			var row: String = frames[i][y]
			for x in row.length():
				if row[x] in PALETTE:
					image.set_pixel(i * wide + x, y, PALETTE[row[x]])
	return image
