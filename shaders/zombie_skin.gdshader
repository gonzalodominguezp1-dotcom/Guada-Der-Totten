// Piel de zombie: pálida verdosa, venas, moratones y sangre
shader_type spatial;
#include "res://shaders/bump.gdshaderinc"

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.50, 0.52, 0.42);
uniform float blood = 0.4;
uniform float seed = 0.0;

varying vec3 opos;

void vertex() {
	opos = VERTEX;
}

void fragment() {
	vec3 p = opos * 3.0 + seed;
	float n1 = texture(noise_tex, p.xy * 0.7 + p.z * 0.3).r;
	float n2 = texture(noise_tex, p.yz * 1.9 + 3.1).r;
	float veins = smoothstep(0.03, 0.0, abs(texture(noise_tex, p.xz * 1.3 + p.y * 0.2).r - 0.5)) * 0.6;
	vec3 col = tint * (0.75 + 0.45 * n1);
	col = mix(col, vec3(0.30, 0.22, 0.30), smoothstep(0.62, 0.78, n2) * 0.6);     // moratones
	col = mix(col, vec3(0.18, 0.20, 0.25), veins);
	float b = smoothstep(1.0 - blood * 0.6, 1.0 - blood * 0.6 + 0.08, texture(noise_tex, p.xy * 0.5 + 7.0).r);
	col = mix(col, vec3(0.22, 0.02, 0.02), b);
	// heridas abiertas: rojo oscuro casi negro en el centro
	float w = texture(noise_tex, p.yz * 0.9 + p.x * 0.4 + 11.0).r;
	float wound = smoothstep(0.80, 0.86, w) * step(0.15, blood);
	col = mix(col, mix(vec3(0.35, 0.03, 0.03), vec3(0.06, 0.0, 0.0), smoothstep(0.86, 0.92, w)), wound);
	// mugre en la parte de abajo y sudor/humedad: brillos sueltos
	col *= mix(0.72, 1.0, smoothstep(-0.6, 0.4, opos.y));
	float wet = smoothstep(0.55, 0.75, n2);
	ALBEDO = col;
	ROUGHNESS = min(mix(0.8, 0.3, wet * 0.6), mix(0.75, 0.2, max(b, wound)));
	SPECULAR = 0.35 + 0.3 * wet;
	RIM = 0.25;
	RIM_TINT = 0.6;
	NORMAL = bump_normal(NORMAL, VERTEX, n2 * 0.0012 - wound * 0.003 + veins * 0.0008, 1.0);
}
