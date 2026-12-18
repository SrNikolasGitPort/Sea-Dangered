shader_type canvas_item;
// Vinheta de medo: escurece as bordas e pulsa quando a sanidade está baixa
// ou um monstro está perto. Fica avermelhada ao levar dano.

uniform float medo = 0.0;
uniform float dano = 0.0;
uniform float tempo = 0.0;

void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.25, 1.0));
	float borda = smoothstep(0.32, 0.85, d);
	float pulso = 0.5 + 0.5 * sin(tempo * (2.0 + medo * 5.0));
	float alfa = borda * (0.22 + 0.6 * medo * (0.7 + 0.3 * pulso));
	alfa += dano * borda * 0.8;
	vec3 cor = mix(vec3(0.0, 0.015, 0.03), vec3(0.55, 0.0, 0.0), clamp(dano, 0.0, 1.0));
	COLOR = vec4(cor, clamp(alfa, 0.0, 0.95));
}
