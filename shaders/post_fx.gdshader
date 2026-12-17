shader_type canvas_item;
// Pasada final estilo World at War / Black Ops 3: gradación de color (sombras frías,
// luces cálidas), contraste, viñeta, aberración cromática en los bordes y grano.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.55;
uniform float grain = 0.045;
uniform float aberration = 0.0016;
uniform vec3 shadow_tint = vec3(0.86, 0.97, 1.08);
uniform vec3 high_tint = vec3(1.08, 1.0, 0.88);
uniform float contrast = 1.12;
uniform float saturation = 0.82;
uniform float sharpen = 0.35;
uniform float halation = 0.12;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	float r2 = dot(d, d);
	vec3 c;
	c.r = texture(screen_tex, uv + d * aberration * r2 * 8.0).r;
	c.g = texture(screen_tex, uv).g;
	c.b = texture(screen_tex, uv - d * aberration * r2 * 8.0).b;
	// nitidez (máscara de enfoque) y halo rojizo alrededor de las luces fuertes
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 blur = (texture(screen_tex, uv + vec2(px.x, 0.0)).rgb + texture(screen_tex, uv - vec2(px.x, 0.0)).rgb
		+ texture(screen_tex, uv + vec2(0.0, px.y)).rgb + texture(screen_tex, uv - vec2(0.0, px.y)).rgb) * 0.25;
	c += (c - blur) * sharpen;
	vec3 wide = textureLod(screen_tex, uv, 4.0).rgb;
	c += max(wide - 0.55, vec3(0.0)) * vec3(1.0, 0.45, 0.25) * halation;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	c = mix(c * shadow_tint, c * high_tint, smoothstep(0.15, 0.7, l));
	c = (c - 0.5) * contrast + 0.5;
	c *= 1.0 - vignette * smoothstep(0.12, 0.62, r2 * 1.6);
	c += (hash(uv * 913.0 + fract(TIME * 7.13)) - 0.5) * grain;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
