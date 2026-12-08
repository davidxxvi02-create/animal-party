shader_type canvas_item;
// Contorno del color del jugador (legibilidad en móvil) + destello blanco al recibir golpe.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 outline_color : source_color = vec4(0.3, 0.75, 1.0, 0.9);
uniform float outline_width = 1.6;
uniform float brightness = 1.15;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5 && outline_color.a > 0.0) {
		vec2 px = outline_width / vec2(textureSize(TEXTURE, 0));
		float a = 0.0;
		a = max(a, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
		a = max(a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
		a = max(a, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
		a = max(a, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
		a = max(a, texture(TEXTURE, UV + px * 0.7).a);
		a = max(a, texture(TEXTURE, UV - px * 0.7).a);
		a = max(a, texture(TEXTURE, UV + vec2(px.x, -px.y) * 0.7).a);
		a = max(a, texture(TEXTURE, UV + vec2(-px.x, px.y) * 0.7).a);
		float o = smoothstep(0.35, 0.8, a) * outline_color.a;
		c = mix(c, vec4(outline_color.rgb, 1.0), o * (1.0 - c.a));
		c.a = max(c.a, o);
	}
	c.rgb *= brightness;
	c *= COLOR;
	c.rgb = mix(c.rgb, flash_color.rgb, flash * 0.85);
	COLOR = c;
}
