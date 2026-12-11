shader_type canvas_item;

// bite_map: canal R = profundidade comida (0 = intacto, 1 = buraco).
uniform sampler2D bite_map : filter_linear;
uniform vec2 texel = vec2(0.0009765625);
// 4 camadas de queijo por profundidade
uniform vec4 layer0 : source_color = vec4(0.98, 0.95, 0.86, 1.0); // casquinha
uniform vec4 layer1 : source_color = vec4(0.99, 0.90, 0.66, 1.0); // cremoso
uniform vec4 layer2 : source_color = vec4(0.97, 0.80, 0.42, 1.0); // dourado
uniform vec4 layer3 : source_color = vec4(0.92, 0.62, 0.25, 1.0); // núcleo

float depth_at(vec2 uv) { return texture(bite_map, uv).r; }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;

	float d = depth_at(UV);
	if (d >= 0.98) discard; // buraco: aparece o espaço

	vec4 col = layer0;
	col = mix(col, layer1, smoothstep(0.20, 0.26, d));
	col = mix(col, layer2, smoothstep(0.45, 0.51, d));
	col = mix(col, layer3, smoothstep(0.70, 0.76, d));

	// relevo da mordida: gradiente da profundidade vira luz/sombra
	float dx = depth_at(UV + vec2(texel.x, 0.0)) - depth_at(UV - vec2(texel.x, 0.0));
	float dy = depth_at(UV + vec2(0.0, texel.y)) - depth_at(UV - vec2(0.0, texel.y));
	float light = clamp(1.0 - (dx * 3.0 - dy * 3.0), 0.55, 1.35);
	col.rgb *= light;

	// mais fundo = um pouco mais escuro e úmido
	col.rgb *= 1.0 - d * 0.25;

	// borda da lua suave + leve sombreamento esférico
	col.rgb *= mix(1.0, 0.82, smoothstep(0.6, 1.0, r));
	col.a = 1.0 - smoothstep(0.985, 1.0, r);
	COLOR = col;
}
