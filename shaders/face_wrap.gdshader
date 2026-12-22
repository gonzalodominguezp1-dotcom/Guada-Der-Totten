// Cara de foto envuelta sobre la cabeza: se proyecta de frente sobre una media
// esfera, así sigue la curva del cráneo (de lado ya no se ve un cartón plano).
// Bordes fundidos con la piel y tinte de zombi opcional.
shader_type spatial;
render_mode cull_back;

uniform sampler2D face_tex : source_color, filter_linear_mipmap;
uniform vec2 size = vec2(0.24, 0.28);
uniform float zombi = 1.0;
uniform vec3 tint : source_color = vec3(0.72, 0.86, 0.62);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 uv = vec2(0.5 - lp.x / size.x, 0.5 - lp.y / size.y);
	if (lp.z > 0.0 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		discard;
	}
	vec4 c = texture(face_tex, uv);
	if (c.a < 0.45) {
		discard;
	}
	vec3 col = c.rgb;
	if (zombi > 0.5) {
		float g = dot(col, vec3(0.3, 0.59, 0.11));
		col = mix(col, vec3(g), 0.35) * tint;
		// ojeras y venas oscuras
		col *= 0.85 + 0.15 * smoothstep(0.2, 0.6, abs(uv.y - 0.42) * 3.0);
	}
	ALBEDO = col;
	ROUGHNESS = 0.6;
	SPECULAR = 0.35;
	RIM = zombi * 0.3;
	RIM_TINT = 0.5;
}
