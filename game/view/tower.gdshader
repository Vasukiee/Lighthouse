shader_type canvas_item;
// Il faro: i suoi due colori d'ambra, quello pieno e quello in ombra, sono la lampada accesa e ne seguono il colore.

uniform vec3 lamp_colour = vec3(0.949, 0.706, 0.361);

const vec3 AMBER = vec3(0.949, 0.706, 0.361);
const vec3 AMBER_DIM = vec3(0.647, 0.408, 0.173);
const float DIM = 0.62;
const float SAME = 0.02;

void fragment() {
	if (distance(lamp_colour, AMBER) > SAME) {
		if (distance(COLOR.rgb, AMBER) < SAME) {
			COLOR.rgb = lamp_colour;
		} else if (distance(COLOR.rgb, AMBER_DIM) < SAME) {
			COLOR.rgb = lamp_colour * DIM;
		}
	}
}
