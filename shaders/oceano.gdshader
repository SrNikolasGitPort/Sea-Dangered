shader_type spatial;
// Superfície do oceano: ondas de Gerstner, absorção de luz por profundidade,
// refração barata, espuma de crista/contato e brilho de bioluminescência.
// A mesma matemática das ondas vive em scripts/ocean/mar.gd (lado da física).

render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

const int NUM_ONDAS = 6;

uniform vec4 ondas_a[NUM_ONDAS];   // dir.x, dir.y, amplitude, k
uniform vec4 ondas_b[NUM_ONDAS];   // q, fase, -, -

uniform sampler2D tex_profundidade : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D tex_tela : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D normal_detalhe : repeat_enable, filter_linear_mipmap;

uniform vec3 cor_rasa : source_color = vec3(0.04, 0.32, 0.38);
uniform vec3 cor_profunda : source_color = vec3(0.005, 0.045, 0.08);
uniform vec3 cor_espuma : source_color = vec3(0.92, 0.95, 0.96);
uniform vec3 cor_sss : source_color = vec3(0.05, 0.45, 0.38);
uniform vec3 cor_biolum : source_color = vec3(0.1, 0.9, 0.8);

uniform float absorcao = 0.22;
uniform float altura_ref = 1.0;       // amplitude total das ondas (m)
uniform float luz_ambiente = 1.0;     // 0 = noite fechada, 1 = dia
uniform float escurecimento = 0.0;    // tempestade escurece a água
uniform float biolum = 0.0;           // 0..1
uniform float tempo = 0.0;
uniform vec2 vento_dir = vec2(1.0, 0.0);

varying vec3 v_normal;
varying float v_altura;
varying vec3 v_pos;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 desloc = vec3(0.0);
	vec3 n = vec3(0.0);

	for (int i = 0; i < NUM_ONDAS; i++) {
		vec2 d = ondas_a[i].xy;
		float A = ondas_a[i].z;
		float k = ondas_a[i].w;
		float q = ondas_b[i].x;
		float teta = k * dot(d, p.xz) + ondas_b[i].y;
		float s = sin(teta);
		float c = cos(teta);

		desloc.x += q * A * d.x * c;
		desloc.z += q * A * d.y * c;
		desloc.y += A * s;

		n.x -= d.x * k * A * c;
		n.z -= d.y * k * A * c;
		n.y += q * k * A * s;
	}

	// MODEL_MATRIX só translada (o nó do mar acompanha o jogador).
	VERTEX += desloc;
	v_altura = desloc.y;
	v_normal = normalize(vec3(n.x, 1.0 - n.y, n.z));
	v_pos = p + desloc;
}

float profundidade_linear(vec2 uv, mat4 inv_proj) {
	float d = texture(tex_profundidade, uv).r;
	if (d <= 0.00001) {
		return 1000.0; // céu / nada atrás da água
	}
	vec4 vw = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	vw.xyz /= vw.w;
	return -vw.z;
}

void fragment() {
	float dist = length(VERTEX);

	// --- Normal: ondas grandes (vertex) + microondas (textura) ---
	vec3 nw = normalize(v_normal);
	float fade_detalhe = 1.0 - smoothstep(40.0, 450.0, dist);
	vec2 uv1 = v_pos.xz * 0.08 + vento_dir * tempo * 0.05;
	vec2 uv2 = v_pos.xz * 0.21 - vento_dir.yx * tempo * 0.035;
	vec3 d1 = texture(normal_detalhe, uv1).rgb * 2.0 - 1.0;
	vec3 d2 = texture(normal_detalhe, uv2).rgb * 2.0 - 1.0;
	nw = normalize(nw + vec3(d1.x + d2.x, 0.0, d1.y + d2.y) * 0.22 * fade_detalhe);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	// --- Profundidade da água atrás da superfície ---
	float prof_cena = profundidade_linear(SCREEN_UV, INV_PROJECTION_MATRIX);
	float prof = max(prof_cena + VERTEX.z, 0.0); // VERTEX.z é negativo no espaço da câmera

	// --- Refração: só desloca o UV se o que está sendo amostrado está MESMO sob a água ---
	vec2 uv_refr = SCREEN_UV + NORMAL.xy * 0.03 * clamp(prof * 0.2, 0.0, 1.0);
	float prof_refr = profundidade_linear(uv_refr, INV_PROJECTION_MATRIX) + VERTEX.z;
	if (prof_refr < 0.0) {
		uv_refr = SCREEN_UV;
	}
	vec3 fundo = texture(tex_tela, uv_refr).rgb;
	// A água absorve o vermelho primeiro, depois o verde, e por último o azul.
	fundo *= exp(-max(prof, 0.0) * vec3(0.55, 0.16, 0.09) * absorcao * 4.0);

	// Coeficiente baixo: formas escuras (monstros) continuam visíveis a vários metros.
	float opaco = 1.0 - exp(-prof * absorcao * 0.55);
	opaco = clamp(opaco, 0.0, 1.0);

	// --- Cor da água ---
	float mistura = clamp(1.0 - exp(-prof * absorcao * 0.45), 0.0, 1.0);
	vec3 cor = mix(cor_rasa, cor_profunda, mistura);
	cor *= mix(0.25, 1.0, luz_ambiente);
	cor *= 1.0 - escurecimento * 0.6;

	// --- Espuma: cristas, contato com objetos (casco, rochas) e ondas agudas ---
	float crista = smoothstep(0.55, 0.95, v_altura / max(altura_ref, 0.05));
	float contato = 1.0 - smoothstep(0.0, 0.8, prof);
	float ruido_espuma = texture(normal_detalhe, v_pos.xz * 0.35 + vec2(tempo * 0.02)).b;
	float espuma = clamp(crista * (0.5 + ruido_espuma) + contato * ruido_espuma * 1.4, 0.0, 1.0);

	// --- Subsurface barato: a luz atravessa as cristas ---
	float sss = smoothstep(0.15, 0.9, v_altura / max(altura_ref, 0.05));
	vec3 emissao_sss = cor_sss * sss * 0.55 * luz_ambiente;

	// --- Bioluminescência: pontos que acendem com o movimento (só à noite) ---
	float pontos = smoothstep(0.62, 0.9, texture(normal_detalhe, v_pos.xz * 0.5 + vec2(tempo * 0.04, 0.0)).b);
	vec3 emissao_bio = cor_biolum * pontos * biolum * (1.0 - luz_ambiente) * 1.6;

	vec3 base = mix(cor, cor_espuma * mix(0.35, 1.0, luz_ambiente), espuma);
	ALBEDO = base * opaco;
	EMISSION = fundo * (1.0 - opaco) + emissao_sss + emissao_bio;
	ROUGHNESS = mix(0.06, 0.65, espuma);
	SPECULAR = 0.55;
	METALLIC = 0.0;
	ALPHA = 1.0;
}
