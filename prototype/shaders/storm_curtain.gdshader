shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 veil_tint : source_color = vec4(0.32, 0.43, 0.48, 1.0);
uniform float clock = 0.0;
uniform float opacity = 0.14;
uniform float sector = 0.0;
uniform float front = 0.0;
uniform sampler2D weather_field : filter_linear_mipmap, repeat_enable;

void fragment() {
    float sweep = sin(clock * 0.07 + sector * 0.51) * 0.035;
    vec2 slant = vec2(UV.x + UV.y * (0.06 + front * 0.15) + sweep, UV.y);
    float broad = texture(weather_field, slant * vec2(0.89, 0.44) + sector * 0.125).r;
    float narrow = texture(weather_field, slant * vec2(3.54, 0.85) + vec2(0.22, 0.79)).g;
    float drift = 0.86 + 0.14 * sin(UV.y * 12.0 + clock * 0.07 + sector);
    float sides = smoothstep(0.0, 0.15, UV.x) * (1.0 - smoothstep(0.85, 1.0, UV.x));
    float ends = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.72, 1.0, UV.y));
    ALBEDO = veil_tint.rgb;
    float bank = smoothstep(0.26, 0.68, broad * 0.76 + narrow * 0.24);
    ALPHA = opacity * sides * ends * bank * drift * mix(0.55, 2.7, front);
}
