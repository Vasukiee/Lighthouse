class_name DeathFrames
extends Resource
## I fotogrammi di una morte, ritagliati e messi vicini in un'immagine sola. La fa tools/make_deaths.gd.

enum Layer { BODY, BLACK, EYES }

## Quanti fotogrammi ha ogni strato.
@export var count := 0
## Per ogni strato, uno dopo l'altro: il ritaglio, e dove va rispetto al centro del boss.
@export var regions: Array[Rect2i] = []
@export var places: Array[Vector2i] = []


func region(layer: Layer, frame: int) -> Rect2i:
	return regions[layer * count + frame]


func place(layer: Layer, frame: int) -> Vector2i:
	return places[layer * count + frame]
