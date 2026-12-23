// Árboles y matorral de la sierra: corteza (COLOR.a = 0) y hojas (COLOR.a = 1).
// Hojas con manchas de luz/sombra, relieve de racimos y un leve vaivén de viento.
shader_type spatial;
#include "res://shaders/bump.gdshaderinc"

varying vec3 wp;
varying vec4 vcol;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	vcol = COLOR;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (COLOR.a > 0.5) {
		float sway = sin(TIME * 1.3 + w.x * 0.3 + w.z * 0.2) * 0.04 * max(VERTEX.y - 1.0, 0.0) * 0.3;
		VERTEX.x += sway;
		VERTEX.z += sway * 0.6;
	}
	wp = w;
}

void fragment() {
	vec3 col;
	float hgt;
	if (vcol.a > 0.5) {
		float n1 = vnoise(wp * 2.2);
		float n2 = vnoise(wp * 7.0);
		float clumps = smoothstep(0.35, 0.75, n1);
		col = vcol.rgb * (0.65 + 0.55 * clumps) * (0.9 + 0.2 * n2);
		// tono por árbol (color de instancia) y algo de hoja seca en la sierra
		col = mix(col, col * vec3(1.15, 1.05, 0.75), step(0.82, vnoise(wp * 0.7)) * 0.5);
		hgt = clumps * 0.12 + n2 * 0.04;
		ROUGHNESS = 0.85;
		SPECULAR = 0.25;
		BACKLIGHT = vec3(0.12, 0.16, 0.06);
	} else {
		float n = vnoise(vec3(wp.x * 9.0, wp.y * 2.0, wp.z * 9.0));
		col = mix(vec3(0.16, 0.13, 0.11), vec3(0.32, 0.29, 0.26), n);
		hgt = n * 0.02;
		ROUGHNESS = 0.95;
	}
	ALBEDO = col;
	NORMAL = bump_normal(NORMAL, VERTEX, hgt, 1.0);
}
