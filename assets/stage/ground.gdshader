shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_roughness : filter_linear_mipmap, repeat_enable;
uniform sampler2D meadow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_floor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_floor_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool road_corridor = false;
uniform float road_half_width = 5.1;
uniform bool highland = false;
uniform vec3 stage_turf_tint = vec3(1.0);
uniform vec3 stage_rock_tint = vec3(1.0);
uniform float stage_rockiness = 0.0;
uniform int access_count = 0;
uniform vec4 access_road_0 = vec4(0.0);
uniform vec4 access_road_1 = vec4(0.0);
uniform vec4 access_road_2 = vec4(0.0);
uniform vec4 car_contact_pose = vec4(0.0, 0.0, 1.0, 0.0);
uniform float car_contact_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_position;
varying vec3 world_normal;

float random2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(random2(i), random2(i + vec2(1.0, 0.0)), w.x),
		mix(random2(i + vec2(0.0, 1.0)), random2(i + vec2(1.0, 1.0)), w.x), w.y);
}

float car_contact_occlusion(vec2 offset, vec2 right) {
	vec2 forward = vec2(right.y, -right.x);
	vec2 footprint = abs(vec2(dot(offset, right), dot(offset, forward)));
	vec2 body = footprint * vec2(0.84, 0.40);
	vec2 body_squared = body * body;
	float underbody = 1.0 - smoothstep(0.18, 1.0, dot(body_squared, body_squared));
	vec2 tire = (footprint - vec2(0.815, 1.26)) * vec2(3.35, 2.85);
	float tires = 1.0 - smoothstep(0.08, 1.0, dot(tire, tire));
	return max(underbody * 0.48, tires * 0.71);
}

float access_track(vec2 point, vec4 segment) {
	vec2 direction = segment.zw - segment.xy;
	float along = clamp(dot(point - segment.xy, direction) / max(dot(direction, direction), 0.001), 0.0, 1.0);
	float lateral = length(point - (segment.xy + direction * along));
	return (1.0 - smoothstep(1.85, 2.95, lateral)) * (1.0 - smoothstep(0.86, 1.0, along));
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = vec2(world_position.x, -world_position.z);
	vec3 up = normalize(world_normal);
	float patch = field(p * 0.048) * 0.65 + field(p * 0.14) * 0.35;
	float stone = smoothstep(0.09, 0.54, 1.0 - up.y + (patch - 0.48) * 0.39 + stage_rockiness);
	vec3 grass = vec3(0.19, 0.23, 0.12);
	vec3 grit = vec3(0.28, 0.26, 0.22);
	float detail = 1.0 - smoothstep(34.0, 106.0, length(VERTEX));
	float roughness = 0.94;
	float road = 0.0;

	if (!highland) {
		vec2 turf_uv = p * 0.38;
		vec2 gravel_uv = p * 0.36;
		vec2 litter_uv = p * 0.53;
		float cover = smoothstep(0.29, 0.69, field(p * 0.017) * 0.60 + field(p * 0.078) * 0.40);
		vec3 moss = vec3(0.55, 0.73, 0.61);
		vec3 dry_turf = vec3(0.87, 0.86, 0.73);
		grass = texture(meadow, turf_uv).rgb * mix(moss, dry_turf, cover);
		float litter = smoothstep(0.37, 0.68, patch) * 0.76;
		grass = mix(grass, texture(forest_floor, litter_uv).rgb * vec3(0.72, 0.78, 0.73), litter);
		grit = texture(gravel, gravel_uv).rgb * vec3(0.88, 0.88, 0.85);
		if (road_corridor) {
			float shoulder = road_half_width - 0.04 + 0.38 * (field(p * 0.23) - 0.5);
			float lateral = abs(UV.x);
			road = 1.0 - smoothstep(shoulder - 0.62, shoulder + 1.25, lateral);
			float tracks = 1.0 - smoothstep(0.21, 0.58, abs(lateral - (1.27 + 0.36 * sin(UV.y * 0.041))));
			grit *= (1.0 - tracks * (0.05 + patch * 0.075)) * (0.89 + patch * 0.22);
			stone = mix(stone, 1.0, road);
			roughness = mix(roughness, texture(gravel_roughness, gravel_uv).r, road * detail);
		}
		if (access_count > 0) {
			float access = access_track(world_position.xz, access_road_0);
			if (access_count > 1) {
				access = max(access, access_track(world_position.xz, access_road_1));
			}
			if (access_count > 2) {
				access = max(access, access_track(world_position.xz, access_road_2));
			}
			road = max(road, access);
			stone = mix(stone, 1.0, access);
			roughness = mix(roughness, texture(gravel_roughness, gravel_uv).r, access * detail);
		}
		if (detail > 0.0) {
			vec2 grass_slope = texture(meadow_normal, turf_uv).xy * 2.0 - 1.0;
			grass_slope = mix(grass_slope, texture(forest_floor_normal, litter_uv).xy * 2.0 - 1.0, litter);
			vec2 gravel_slope = texture(gravel_normal, gravel_uv).xy * 2.0 - 1.0;
			vec2 relief = mix(grass_slope, gravel_slope, stone);
			vec3 tangent = normalize(vec3(1.0, 0.0, 0.0) - up * up.x);
			vec3 bitangent = cross(up, tangent);
			NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * (tangent * relief.x + bitangent * relief.y) * detail * 0.47);
		}
	}

	vec3 rock_tint = mix(stage_rock_tint, vec3(1.0), road);
	vec3 color = mix(grass * stage_turf_tint, grit * rock_tint, stone);
	if (road_corridor) {
		color *= COLOR.rgb;
	}
	AO = 1.0;
	if (highland) {
		float stratum = 0.87 + 0.27 * field(p * 0.018 + vec2(world_position.y * 0.012));
		vec3 slate = mix(vec3(0.12, 0.15, 0.17), vec3(0.31, 0.29, 0.26), patch);
		float bare_rock = max(smoothstep(141.0, 304.0, world_position.y), 1.0 - smoothstep(0.48, 0.82, up.y));
		color = mix(vec3(0.15, 0.22, 0.16), slate * stratum, bare_rock);
		float snow_height = world_position.y + 96.0 * (field(p * 0.023) - 0.5);
		float snow = smoothstep(460.0, 554.0, snow_height) * smoothstep(0.38, 0.85, up.y + patch * 0.16);
		color = mix(color, vec3(0.78, 0.83, 0.89), snow);
	} else if (car_contact_strength > 0.0) {
		vec2 offset = world_position.xz - car_contact_pose.xy;
		if (dot(offset, offset) < 7.29) {
			AO = 1.0 - car_contact_occlusion(offset, car_contact_pose.zw) * car_contact_strength;
		}
	}
	ALBEDO = color * (0.79 + 0.38 * patch);
	AO_LIGHT_AFFECT = 0.24;
	ROUGHNESS = roughness;
	SPECULAR = 0.19;
}
