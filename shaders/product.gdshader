// Envases de bazar: color de la caja + etiqueta clara con rayas de "texto"
// y la tapa más oscura. Usa el color de instancia del MultiMesh.
shader_type spatial;
varying vec3 lp;
varying vec3 ln;
varying vec4 ic;
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	ic = COLOR;
}
void fragment() {
	vec3 base = ic.rgb;
	float k = fract(ic.a * 37.0);
	float band = smoothstep(0.0, 0.02, lp.y + 0.15 - k * 0.2) * smoothstep(0.0, 0.02, 0.12 + k * 0.15 - lp.y);
	vec3 label = mix(vec3(0.93, 0.92, 0.88), base, 0.25 + 0.5 * k);
	float lines = step(0.55, fract((lp.y + lp.x * 0.3) * 18.0 + k * 3.0)) * step(abs(lp.x + lp.z), 0.35);
	vec3 col = mix(base, label, band);
	col = mix(col, col * 0.35, band * lines * 0.6);
	col *= mix(1.0, 0.7, step(0.9, ln.y));
	ALBEDO = col;
	ROUGHNESS = mix(0.35, 0.7, k);
	SPECULAR = 0.45;
}
