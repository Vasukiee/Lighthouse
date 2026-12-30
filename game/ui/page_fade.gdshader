shader_type canvas_item;
// La pagina scura che sale a coprire il disegno del resoconto: a quadretti e a gradini retinati, come il mare.
render_mode unshaded;

uniform vec3 page = vec3(0.02, 0.027, 0.04); // lo sfondo dell'app
// Da che altezza a che altezza dello schermo il disegno si perde nella pagina, in unità della tela.
uniform float from_px;
uniform float to_px;

const float GRAIN_PX = 2.0; // lato dei quadretti, come in fog.gdshader
const float STEPS = 8.0;

varying vec2 canvas_pos;

void vertex() {
	canvas_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

float bayer4(vec2 a) {
	return bayer2(a * 0.5) * 0.25 + bayer2(a);
}

void fragment() {
	vec2 cell = floor(canvas_pos / GRAIN_PX);
	float amount = smoothstep(from_px, to_px, cell.y * GRAIN_PX);
	COLOR = vec4(page, amount < 1.0 ? floor(amount * STEPS + bayer4(cell)) / STEPS : 1.0);
}
