shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float foreground_fade = 0.;
uniform vec4 haze : source_color = vec4(.498,.670,.722,1.);
varying vec3 world_position;
void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
void fragment() {
    // Only scenery outside the navigation chart can disappear. Hide the close
    // foreground coast in low views so foliage never masks fleets or ports.
    float distance_from_viewer = length(world_position.xz - CAMERA_POSITION_WORLD.xz);
    float close_foreground = 1. - smoothstep(3.8, 7.5, distance_from_viewer);
    float south_of_chart = smoothstep(13.05, 13.8, world_position.z);
    float occluded = foreground_fade * max(close_foreground, south_of_chart);
    float noise = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056, .00583715))));
    if (noise < occluded) discard;
    float far_veil = smoothstep(19., 46., distance_from_viewer);
    ALBEDO = mix(COLOR.rgb, haze.rgb, far_veil*.64);
}
