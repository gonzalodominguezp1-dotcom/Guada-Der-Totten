// Relieve sin textura de normales: perturba la normal con las derivadas en pantalla
// de una altura procedural (en metros). Funciona en el renderizador Compatibilidad.
vec3 bump_normal(vec3 n, vec3 pos, float hgt, float strength) {
	vec3 dpdx = dFdx(pos);
	vec3 dpdy = dFdy(pos);
	float hx = dFdx(hgt);
	float hy = dFdy(hgt);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (hx * r1 + hy * r2);
	return normalize(abs(det) * n - strength * grad);
}
