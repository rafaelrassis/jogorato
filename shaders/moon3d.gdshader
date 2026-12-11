shader_type spatial;
render_mode cull_back;

// bite_map equiretangular (u = longitude, v = latitude). R = profundidade (0..1).
uniform sampler2D bite_map : filter_linear, repeat_enable;
uniform float radius = 6.0;
uniform float max_depth = 1.6; // profundidade 1 afunda isso
uniform vec4 layer0 : source_color = vec4(0.98, 0.95, 0.86, 1.0);
uniform vec4 layer1 : source_color = vec4(0.99, 0.90, 0.66, 1.0);
uniform vec4 layer2 : source_color = vec4(0.97, 0.80, 0.42, 1.0);
uniform vec4 layer3 : source_color = vec4(0.92, 0.62, 0.25, 1.0);

varying vec3 obj_dir;

vec2 dir_to_uv(vec3 d) {
	return vec2(atan(d.x, d.z) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI);
}

void vertex() {
	obj_dir = normalize(VERTEX);
	// média de 5 amostras: paredes da mordida sem serrilhado na malha
	vec3 T = normalize(cross(abs(obj_dir.y) < 0.999 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), obj_dir));
	vec3 B = cross(obj_dir, T);
	float e = 0.012;
	float d = textureLod(bite_map, dir_to_uv(obj_dir), 0.0).r * 2.0;
	d += textureLod(bite_map, dir_to_uv(normalize(obj_dir + T * e)), 0.0).r;
	d += textureLod(bite_map, dir_to_uv(normalize(obj_dir - T * e)), 0.0).r;
	d += textureLod(bite_map, dir_to_uv(normalize(obj_dir + B * e)), 0.0).r;
	d += textureLod(bite_map, dir_to_uv(normalize(obj_dir - B * e)), 0.0).r;
	d /= 6.0;
	VERTEX = obj_dir * (radius - d * max_depth);
}

void fragment() {
	vec3 dir = normalize(obj_dir);
	float d = texture(bite_map, dir_to_uv(dir)).r;
	// normal por pixel pelo gradiente do bite_map (bordas da mordida nítidas e lisas)
	vec3 T = normalize(cross(abs(dir.y) < 0.999 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), dir));
	vec3 B = cross(dir, T);
	float e = 0.004;
	float dt = texture(bite_map, dir_to_uv(normalize(dir + T * e))).r;
	float db = texture(bite_map, dir_to_uv(normalize(dir + B * e))).r;
	float k = max_depth / (e * radius);
	vec3 n = normalize(dir + T * (dt - d) * k + B * (db - d) * k);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);

	vec4 col = layer0;
	col = mix(col, layer1, smoothstep(0.20, 0.26, d));
	col = mix(col, layer2, smoothstep(0.45, 0.51, d));
	col = mix(col, layer3, smoothstep(0.70, 0.76, d));
	ALBEDO = col.rgb * 0.68 * (1.0 - d * 0.2);
	ROUGHNESS = mix(0.55, 0.3, d); // mais fundo = mais cremoso/brilhante
	SPECULAR = 0.4;
}
