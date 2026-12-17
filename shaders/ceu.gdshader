shader_type sky;
// Céu procedural: gradiente por hora do dia, sol, lua, estrelas (para navegar
// por elas) e nuvens que escurecem e fecham com a tempestade.
// Direções do sol/lua e o tempo vêm do script (ceu_ambiente.gd).

uniform vec3 dir_sol = vec3(0.0, 1.0, 0.0);
uniform vec3 dir_lua = vec3(0.0, -1.0, 0.0);
uniform float tempo = 0.0;
uniform float cobertura = 0.35;     // 0 = limpo, 1 = fechado
uniform float tempestade = 0.0;
uniform vec2 vento = vec2(1.0, 0.0);

uniform vec3 zenite_dia : source_color = vec3(0.12, 0.34, 0.78);
uniform vec3 horizonte_dia : source_color = vec3(0.58, 0.74, 0.9);
uniform vec3 zenite_noite : source_color = vec3(0.004, 0.008, 0.03);
uniform vec3 horizonte_noite : source_color = vec3(0.02, 0.035, 0.07);
uniform vec3 crepusculo : source_color = vec3(1.0, 0.45, 0.18);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * ruido(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

vec3 estrelas(vec3 d) {
	// Grade de células sobre a esfera; cada célula pode ter uma estrela.
	vec3 p = d * 220.0;
	vec3 id = floor(p);
	vec3 f = fract(p) - 0.5;
	float h = fract(sin(dot(id, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float brilho = step(0.9965, h) * smoothstep(0.35, 0.0, length(f));
	float cintila = 0.7 + 0.3 * sin(tempo * 3.0 + h * 50.0);
	vec3 cor = mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.7), fract(h * 91.7));
	return cor * brilho * cintila * 1.8;
}

void sky() {
	vec3 d = EYEDIR;
	float altura = d.y;
	float e_sol = dir_sol.y;

	float dia = smoothstep(-0.1, 0.25, e_sol);
	vec3 zen = mix(zenite_noite, zenite_dia, dia);
	vec3 hor = mix(horizonte_noite, horizonte_dia, dia);

	// Crepúsculo: faixa alaranjada no lado do sol quando ele está perto do horizonte.
	float perto_horizonte = exp(-abs(e_sol) * 7.0);
	vec3 d_sol_h = normalize(vec3(dir_sol.x, 0.0, dir_sol.z) + vec3(0.0001));
	float lado_sol = pow(max(dot(normalize(vec3(d.x, 0.0, d.z) + vec3(0.0001)), d_sol_h), 0.0), 2.0);
	hor = mix(hor, crepusculo, perto_horizonte * lado_sol * (1.0 - tempestade * 0.8));

	vec3 cor = mix(hor, zen, pow(clamp(altura, 0.0, 1.0), 0.45));
	cor = mix(cor, hor * 0.35, smoothstep(0.0, -0.25, altura)); // abaixo do horizonte

	// Tempestade deixa tudo cinza-chumbo.
	vec3 cinza = vec3(0.16, 0.18, 0.2) * (0.25 + 0.75 * dia);
	cor = mix(cor, cinza, tempestade * 0.85);

	// Sol e lua
	float ds = dot(d, normalize(dir_sol));
	float disco_sol = smoothstep(0.9993, 0.99975, ds) * 25.0;
	float halo_sol = pow(max(ds, 0.0), 64.0) * 0.6 + pow(max(ds, 0.0), 8.0) * 0.12;
	float vis_sol = smoothstep(-0.08, 0.02, e_sol) * (1.0 - tempestade * 0.9);
	cor += vec3(1.0, 0.92, 0.75) * (disco_sol + halo_sol) * vis_sol;

	float dl = dot(d, normalize(dir_lua));
	float disco_lua = smoothstep(0.9996, 0.99985, dl) * 3.0;
	float halo_lua = pow(max(dl, 0.0), 120.0) * 0.25;
	float vis_lua = smoothstep(-0.05, 0.1, dir_lua.y) * (1.0 - tempestade);
	cor += vec3(0.75, 0.82, 1.0) * (disco_lua + halo_lua) * vis_lua;

	// Estrelas só de noite, acima do horizonte e sem nuvens por cima.
	float noite = 1.0 - smoothstep(-0.18, 0.02, e_sol);
	vec3 est = estrelas(d) * noite * smoothstep(0.0, 0.1, altura) * (1.0 - cobertura * 0.9) * (1.0 - tempestade);

	// Nuvens: camada plana projetada no céu.
	vec3 nuvem_cor = vec3(0.0);
	float nuvem_alfa = 0.0;
	if (altura > 0.01) {
		vec2 uv = d.xz / (altura + 0.18) * 1.6 + vento * tempo * 0.004;
		float n = fbm(uv);
		float limiar = 1.0 - cobertura;
		float dens = smoothstep(limiar - 0.05, limiar + 0.25, n);
		nuvem_alfa = dens * smoothstep(0.01, 0.15, altura);
		vec3 clara = mix(vec3(0.95, 0.96, 1.0), crepusculo, perto_horizonte * 0.6) * (0.08 + 0.92 * dia);
		vec3 escura = vec3(0.07, 0.08, 0.1) * (0.3 + 0.7 * dia);
		nuvem_cor = mix(clara, escura, clamp(tempestade + (1.0 - n) * 0.3, 0.0, 1.0));
		// luz da lua nas nuvens à noite
		nuvem_cor += vec3(0.04, 0.05, 0.08) * (1.0 - dia) * vis_lua;
	}

	COLOR = mix(cor + est, nuvem_cor, nuvem_alfa);
}
