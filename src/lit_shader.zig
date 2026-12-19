// The engine's default lit shader: one directional light + ambient, with
// alpha-discard for glTF MASK materials (transparent texels must not
// write depth, or canopy quads occlude their own tier). Standard raylib
// uniform names so matrix/sampler locations auto-fill. Web links as
// ES2 (WebGL2), desktop GL 3.3. Shared by the render examples; the
// engine render system builds on it.
const std = @import("std");
const rl = @import("raylib_h");

const es2 = @import("builtin").cpu.arch.isWasm();
pub const max_spots = 8;
const spot_limit = std.fmt.comptimePrint("#define MAX_SPOTS {d}\n", .{max_spots});

pub const Config = struct {
    dir: [3]f32,
    light_color: [4]f32,
    ambient: [4]f32,
};

pub const Point = struct {
    pos: [3]f32,
    color: [4]f32, // rgb color, a intensity
};

// Values tuned against the three.js reference on the waterfall glTF fixture.
pub const default_config: Config = .{
    .dir = .{ 0.28, 0.55, 0.9 },
    .light_color = .{ 0.9, 0.88, 0.84, 1.0 },
    .ambient = .{ 0.58, 0.59, 0.61, 1.0 },
};

// Lighting off, discards kept: pure texture colors for A/B comparison.
pub const unlit_config: Config = .{
    .dir = .{ 0, 0, 0 },
    .light_color = .{ 0, 0, 0, 0 },
    .ambient = .{ 1, 1, 1, 1 },
};

const vs_gl33 =
    \\#version 330
    \\in vec3 vertexPosition;
    \\in vec2 vertexTexCoord;
    \\in vec3 vertexNormal;
    \\in vec4 vertexColor;
    \\uniform mat4 mvp;
    \\uniform mat4 matModel;
    \\uniform mat4 matNormal;
    \\out vec2 fragTexCoord;
    \\out vec4 fragColor;
    \\out vec3 fragNormal;
    \\out vec3 fragPos;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    fragColor = vertexColor;
    \\    fragNormal = vec3(matNormal * vec4(vertexNormal, 1.0));
    \\    fragPos = vec3(matModel * vec4(vertexPosition, 1.0));
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const fs_gl33 = "#version 330\n" ++ spot_limit ++
    \\in vec2 fragTexCoord;
    \\in vec4 fragColor;
    \\in vec3 fragNormal;
    \\in vec3 fragPos;
    \\out vec4 finalColor;
    \\uniform sampler2D texture0;
    \\uniform sampler2D texture2;
    \\uniform sampler2D texture3;
    \\uniform sampler2D texture5;
    \\uniform vec4 colDiffuse;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\uniform vec3 pointPos[4];
    \\uniform vec4 pointColor[4];
    \\uniform float pointRange;
    \\uniform int pointCaster;
    \\uniform sampler2D shadowMap;
    \\uniform mat4 lightVP;
    \\uniform float shadowEnabled;
    \\uniform float shadowBias;
    \\uniform float gammaEnabled;
    \\uniform float shadowStrength;
    \\uniform int spotCount;
    \\uniform int spotCaster;
    \\uniform vec3 spotCasterPos;
    \\uniform vec3 spotPos[MAX_SPOTS];
    \\uniform vec3 spotDir[MAX_SPOTS];
    \\uniform vec4 spotColor[MAX_SPOTS];
    \\uniform vec3 spotParams[MAX_SPOTS];
    \\uniform float specEnabled;
    \\uniform vec3 viewPos;
    \\uniform float hasNormalMap;
    \\uniform float hasRoughnessMap;
    \\uniform float hasEmissiveMap;
    \\uniform vec3 emissiveColor;
    \\uniform float roughnessUse;
    \\uniform float roughnessFactor;
    \\uniform float fogEnabled;
    \\uniform vec3 fogColor;
    \\uniform float fogDensity;
    \\uniform float fogStart;
    \\vec3 mappedNormal(vec3 n, vec2 uv) {
    \\    vec3 up = abs(n.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
    \\    vec3 tangent = normalize(cross(up, n));
    \\    vec3 bitangent = cross(n, tangent);
    \\    vec3 m = texture(texture2, uv).xyz * 2.0 - 1.0;
    \\    return normalize(tangent * m.x + bitangent * m.y + n * m.z);
    \\}
    \\void main() {
    \\    vec4 texelColor = texture(texture0, fragTexCoord);
    \\    if (texelColor.a < 0.01) discard;
    \\    vec3 nl = normalize(fragNormal);
    \\    if (hasNormalMap > 0.5) nl = mappedNormal(nl, fragTexCoord);
    \\    float ndl = max(dot(nl, normalize(lightDir)), 0.0);
    \\    float spec = 0.0;
    \\    if (specEnabled > 0.5) {
    \\        float power = 16.0;
    \\        if (roughnessUse > 0.5) {
    \\            float r = clamp(roughnessFactor, 0.0, 1.0);
    \\            if (hasRoughnessMap > 0.5) r *= texture(texture3, fragTexCoord).r;
    \\            power = mix(128.0, 2.0, clamp(r, 0.0, 1.0));
    \\        }
    \\        spec = pow(max(0.0, dot(normalize(viewPos - fragPos), reflect(-normalize(lightDir), nl))), power);
    \\    }
    \\    float shadow = 1.0;
    \\    if (shadowEnabled > 0.5) {
    \\        vec4 lw = lightVP * vec4(fragPos, 1.0);
    \\        vec3 sc = lw.xyz / lw.w * 0.5 + 0.5;
    \\        if (sc.x >= 0.0 && sc.x <= 1.0 && sc.y >= 0.0 && sc.y <= 1.0 && sc.z <= 1.0) {
    \\            float depth = texture(shadowMap, sc.xy).r;
    \\            float casterNdl = ndl;
    \\            if (spotCaster > 0) {
    \\                vec3 toCaster = spotCasterPos - fragPos;
    \\                casterNdl = max(dot(nl, toCaster / max(length(toCaster), 0.0001)), 0.0);
    \\            }
    \\            float biasTerm = shadowBias * (1.0 + (1.0 - casterNdl) * 3.0);
    \\            shadow = (sc.z - biasTerm <= depth) ? 1.0 : shadowStrength;
    \\        }
    \\    }
    \\    float dirShadow = spotCaster == 0 ? shadow : 1.0;
    \\    vec3 lit = ambient.rgb + lightColor.rgb * (ndl * dirShadow + spec);
    \\    for (int i = 0; i < MAX_SPOTS; i++) {
    \\        if (i >= spotCount) break;
    \\        vec3 toLight = spotPos[i] - fragPos;
    \\        float dist = max(length(toLight), 0.0001);
    \\        vec3 dir = toLight / dist;
    \\        float atten = max(0.0, 1.0 - dist / spotParams[i].x);
    \\        float cone = dot(-dir, spotDir[i]);
    \\        float falloff = smoothstep(spotParams[i].z, max(spotParams[i].z + 0.00001, spotParams[i].y), cone);
    \\        float visibility = i + 1 == spotCaster ? shadow : 1.0;
    \\        lit += spotColor[i].rgb * spotColor[i].a * falloff * atten * atten * max(dot(nl, dir), 0.0) * visibility;
    \\    }
    \\    for (int i = 0; i < 4; i++) {
    \\        vec3 L = pointPos[i] - fragPos;
    \\        float d = length(L);
    \\        float atten = max(0.0, 1.0 - d / pointRange);
    \\        atten *= atten;
    \\        float pointNdl = max(dot(nl, normalize(L)), 0.0);
    \\        float visibility = i + 1 == pointCaster ? shadow : 1.0;
    \\        lit += pointColor[i].rgb * pointColor[i].a * pointNdl * atten * visibility;
    \\    }
    \\    vec3 emissive = emissiveColor;
    \\    if (hasEmissiveMap > 0.5) emissive *= texture(texture5, fragTexCoord).rgb;
    \\    vec3 color = texelColor.rgb * colDiffuse.rgb * fragColor.rgb * lit + emissive;
    \\    if (fogEnabled > 0.5) {
    \\        float fogDist = max(0.0, length(viewPos - fragPos) - fogStart);
    \\        float fog = 1.0 - exp(-pow(fogDensity * fogDist, 2.0));
    \\        color = mix(color, fogColor, clamp(fog, 0.0, 1.0));
    \\    }
    \\    float alpha = texelColor.a * colDiffuse.a * fragColor.a;
    \\    finalColor = vec4(color, alpha);
    \\    if (gammaEnabled > 0.5) finalColor.rgb = pow(finalColor.rgb, vec3(1.0 / 2.2));
    \\}
;

const vs_es2 =
    \\#version 100
    \\precision highp float;
    \\attribute vec3 vertexPosition;
    \\attribute vec2 vertexTexCoord;
    \\attribute vec3 vertexNormal;
    \\attribute vec4 vertexColor;
    \\uniform mat4 mvp;
    \\uniform mat4 matModel;
    \\uniform mat4 matNormal;
    \\varying vec2 fragTexCoord;
    \\varying vec4 fragColor;
    \\varying vec3 fragNormal;
    \\varying vec3 fragPos;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    fragColor = vertexColor;
    \\    fragNormal = vec3(matNormal * vec4(vertexNormal, 1.0));
    \\    fragPos = vec3(matModel * vec4(vertexPosition, 1.0));
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const fs_es2 = "#version 100\n" ++ spot_limit ++
    \\precision highp float;
    \\varying vec2 fragTexCoord;
    \\varying vec4 fragColor;
    \\varying vec3 fragNormal;
    \\varying vec3 fragPos;
    \\uniform sampler2D texture0;
    \\uniform sampler2D texture2;
    \\uniform sampler2D texture3;
    \\uniform sampler2D texture5;
    \\uniform vec4 colDiffuse;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\uniform vec3 pointPos[4];
    \\uniform vec4 pointColor[4];
    \\uniform float pointRange;
    \\uniform int pointCaster;
    \\uniform sampler2D shadowMap;
    \\uniform mat4 lightVP;
    \\uniform float shadowEnabled;
    \\uniform float shadowBias;
    \\uniform float gammaEnabled;
    \\uniform float shadowStrength;
    \\uniform int spotCount;
    \\uniform int spotCaster;
    \\uniform vec3 spotCasterPos;
    \\uniform vec3 spotPos[MAX_SPOTS];
    \\uniform vec3 spotDir[MAX_SPOTS];
    \\uniform vec4 spotColor[MAX_SPOTS];
    \\uniform vec3 spotParams[MAX_SPOTS];
    \\uniform float specEnabled;
    \\uniform vec3 viewPos;
    \\uniform float hasNormalMap;
    \\uniform float hasRoughnessMap;
    \\uniform float hasEmissiveMap;
    \\uniform vec3 emissiveColor;
    \\uniform float roughnessUse;
    \\uniform float roughnessFactor;
    \\uniform float fogEnabled;
    \\uniform vec3 fogColor;
    \\uniform float fogDensity;
    \\uniform float fogStart;
    \\vec3 mappedNormal(vec3 n, vec2 uv) {
    \\    vec3 up = abs(n.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
    \\    vec3 tangent = normalize(cross(up, n));
    \\    vec3 bitangent = cross(n, tangent);
    \\    vec3 m = texture2D(texture2, uv).xyz * 2.0 - 1.0;
    \\    return normalize(tangent * m.x + bitangent * m.y + n * m.z);
    \\}
    \\void main() {
    \\    vec4 texelColor = texture2D(texture0, fragTexCoord);
    \\    if (texelColor.a < 0.01) discard;
    \\    vec3 nl = normalize(fragNormal);
    \\    if (hasNormalMap > 0.5) nl = mappedNormal(nl, fragTexCoord);
    \\    float ndl = max(dot(nl, normalize(lightDir)), 0.0);
    \\    float spec = 0.0;
    \\    if (specEnabled > 0.5) {
    \\        float power = 16.0;
    \\        if (roughnessUse > 0.5) {
    \\            float r = clamp(roughnessFactor, 0.0, 1.0);
    \\            if (hasRoughnessMap > 0.5) r *= texture2D(texture3, fragTexCoord).r;
    \\            power = mix(128.0, 2.0, clamp(r, 0.0, 1.0));
    \\        }
    \\        spec = pow(max(0.0, dot(normalize(viewPos - fragPos), reflect(-normalize(lightDir), nl))), power);
    \\    }
    \\    float shadow = 1.0;
    \\    if (shadowEnabled > 0.5) {
    \\        vec4 lw = lightVP * vec4(fragPos, 1.0);
    \\        vec3 sc = lw.xyz / lw.w * 0.5 + 0.5;
    \\        if (sc.x >= 0.0 && sc.x <= 1.0 && sc.y >= 0.0 && sc.y <= 1.0 && sc.z <= 1.0) {
    \\            float depth = texture2D(shadowMap, sc.xy).r;
    \\            float casterNdl = ndl;
    \\            if (spotCaster > 0) {
    \\                vec3 toCaster = spotCasterPos - fragPos;
    \\                casterNdl = max(dot(nl, toCaster / max(length(toCaster), 0.0001)), 0.0);
    \\            }
    \\            float biasTerm = shadowBias * (1.0 + (1.0 - casterNdl) * 3.0);
    \\            shadow = (sc.z - biasTerm <= depth) ? 1.0 : shadowStrength;
    \\        }
    \\    }
    \\    float dirShadow = spotCaster == 0 ? shadow : 1.0;
    \\    vec3 lit = ambient.rgb + lightColor.rgb * (ndl * dirShadow + spec);
    \\    for (int i = 0; i < MAX_SPOTS; i++) {
    \\        if (i >= spotCount) break;
    \\        vec3 toLight = spotPos[i] - fragPos;
    \\        float dist = max(length(toLight), 0.0001);
    \\        vec3 dir = toLight / dist;
    \\        float atten = max(0.0, 1.0 - dist / spotParams[i].x);
    \\        float cone = dot(-dir, spotDir[i]);
    \\        float falloff = smoothstep(spotParams[i].z, max(spotParams[i].z + 0.00001, spotParams[i].y), cone);
    \\        float visibility = i + 1 == spotCaster ? shadow : 1.0;
    \\        lit += spotColor[i].rgb * spotColor[i].a * falloff * atten * atten * max(dot(nl, dir), 0.0) * visibility;
    \\    }
    \\    for (int i = 0; i < 4; i++) {
    \\        vec3 L = pointPos[i] - fragPos;
    \\        float d = length(L);
    \\        float atten = max(0.0, 1.0 - d / pointRange);
    \\        atten *= atten;
    \\        float pointNdl = max(dot(nl, normalize(L)), 0.0);
    \\        float visibility = i + 1 == pointCaster ? shadow : 1.0;
    \\        lit += pointColor[i].rgb * pointColor[i].a * pointNdl * atten * visibility;
    \\    }
    \\    vec3 emissive = emissiveColor;
    \\    if (hasEmissiveMap > 0.5) emissive *= texture2D(texture5, fragTexCoord).rgb;
    \\    vec3 color = texelColor.rgb * colDiffuse.rgb * fragColor.rgb * lit + emissive;
    \\    if (fogEnabled > 0.5) {
    \\        float fogDist = max(0.0, length(viewPos - fragPos) - fogStart);
    \\        float fog = 1.0 - exp(-pow(fogDensity * fogDist, 2.0));
    \\        color = mix(color, fogColor, clamp(fog, 0.0, 1.0));
    \\    }
    \\    float alpha = texelColor.a * colDiffuse.a * fragColor.a;
    \\    gl_FragColor = vec4(color, alpha);
    \\    if (gammaEnabled > 0.5) gl_FragColor.rgb = pow(gl_FragColor.rgb, vec3(1.0 / 2.2));
    \\}
;

fn withMapLocs(shader: rl.Shader) rl.Shader {
    if (shader.id == 0 or shader.locs == null) return shader;
    const normal = rl.GetShaderLocation(shader, "texture2");
    if (normal != -1) shader.locs[rl.SHADER_LOC_MAP_NORMAL] = normal;
    const rough = rl.GetShaderLocation(shader, "texture3");
    if (rough != -1) shader.locs[rl.SHADER_LOC_MAP_ROUGHNESS] = rough;
    const emit = rl.GetShaderLocation(shader, "texture5");
    if (emit != -1) shader.locs[rl.SHADER_LOC_MAP_EMISSION] = emit;
    return shader;
}

pub fn load() rl.Shader {
    if (es2) return withMapLocs(rl.LoadShaderFromMemory(vs_es2.ptr, fs_es2.ptr));
    return withMapLocs(rl.LoadShaderFromMemory(vs_gl33.ptr, fs_gl33.ptr));
}

pub fn setConfig(shader: rl.Shader, cfg: Config) void {
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "lightDir"), &cfg.dir, rl.SHADER_UNIFORM_VEC3);
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "lightColor"), &cfg.light_color, rl.SHADER_UNIFORM_VEC4);
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "ambient"), &cfg.ambient, rl.SHADER_UNIFORM_VEC4);
    // Fixed-size uniform arrays: slot count never changes, so programs
    // never recompile for lighting; unused slots keep intensity 0.
    // pointRange must be non-zero too: with colors zeroed the term adds
    // nothing, but fragments exactly at pointPos would evaluate d/0 (NaN).
    const pos_loc = rl.GetShaderLocation(shader, "pointPos");
    const color_loc = rl.GetShaderLocation(shader, "pointColor");
    const range_loc = rl.GetShaderLocation(shader, "pointRange");
    if (pos_loc != -1) rl.SetShaderValueV(shader, pos_loc, &zero_points_pos, rl.SHADER_UNIFORM_VEC3, 4);
    if (color_loc != -1) rl.SetShaderValueV(shader, color_loc, &zero_points_color, rl.SHADER_UNIFORM_VEC4, 4);
    if (range_loc != -1) rl.SetShaderValue(shader, range_loc, &zero_point_range, rl.SHADER_UNIFORM_FLOAT);
}

const zero_point_range: f32 = 1000;

const zero_points_pos = [4][3]f32{ .{ 0, 0, 0 }, .{ 0, 0, 0 }, .{ 0, 0, 0 }, .{ 0, 0, 0 } };
const zero_points_color = [4][4]f32{ .{ 0, 0, 0, 0 }, .{ 0, 0, 0, 0 }, .{ 0, 0, 0, 0 }, .{ 0, 0, 0, 0 } };

// Per-frame light hookup (light_api.Hookup): the directional slots with
// the scene ambient, leaving the point/spot/shadow slots untouched.
pub fn setDirLight(shader: rl.Shader, dir: [3]f32, color: [4]f32, ambient: [4]f32) void {
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "lightDir"), &dir, rl.SHADER_UNIFORM_VEC3);
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "lightColor"), &color, rl.SHADER_UNIFORM_VEC4);
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "ambient"), &ambient, rl.SHADER_UNIFORM_VEC4);
}

// Per-frame light updates (e.g. moving lights) reuse the same locations.
// range: world-space falloff distance, squared smooth falloff.
// Fixed-slot shadow term: the uniforms above always exist (no shader
// recompiles), the pass only writes shadowEnabled/lightVP/bias, and
// shadowEnabled=0 evaluates to lit — identical output and frame cost to
// the pre-shadow shader. The depth map itself is bound by render_shadow.
pub const ShadowLocs = struct {
    enabled: c_int,
    vp: c_int,
    bias: c_int,
    sampler: c_int,
    gamma: c_int,
    strength: c_int,
    view: c_int,
};

pub fn shadowLocs(shader: rl.Shader) ShadowLocs {
    return .{
        .enabled = rl.GetShaderLocation(shader, "shadowEnabled"),
        .vp = rl.GetShaderLocation(shader, "lightVP"),
        .bias = rl.GetShaderLocation(shader, "shadowBias"),
        .sampler = rl.GetShaderLocation(shader, "shadowMap"),
        .gamma = rl.GetShaderLocation(shader, "gammaEnabled"),
        .strength = rl.GetShaderLocation(shader, "shadowStrength"),
        .view = rl.GetShaderLocation(shader, "viewPos"),
    };
}

/// The raylib-example look: gamma-correct output (lifts and warms the
/// midtones). Default off, so engine consumers keep byte-identical
/// output; opt in per scene, like the shadow term.
pub fn setGamma(shader: rl.Shader, locs: ShadowLocs, enabled: bool) void {
    var on: f32 = if (enabled) 1.0 else 0.0;
    rl.SetShaderValue(shader, locs.gamma, &on, rl.SHADER_UNIFORM_FLOAT);
}

pub fn setShadow(shader: rl.Shader, locs: ShadowLocs, light_vp: rl.Matrix, bias: f32, enabled: bool) void {
    var on: f32 = if (enabled) 1.0 else 0.0;
    rl.SetShaderValue(shader, locs.enabled, &on, rl.SHADER_UNIFORM_FLOAT);
    rl.SetShaderValueMatrix(shader, locs.vp, light_vp);
    rl.SetShaderValue(shader, locs.bias, &bias, rl.SHADER_UNIFORM_FLOAT);
    const default_strength: f32 = 0.4;
    rl.SetShaderValue(shader, locs.strength, &default_strength, rl.SHADER_UNIFORM_FLOAT);
}

pub fn setShadowStrength(shader: rl.Shader, locs: ShadowLocs, strength: f32) void {
    rl.SetShaderValue(shader, locs.strength, &strength, rl.SHADER_UNIFORM_FLOAT);
}

pub const Spot = struct {
    pos: [3]f32,
    dir: [3]f32, // travel direction (bulb -> target), normalized
    color: [4]f32, // rgb color, a = intensity
    range: f32, // squared falloff distance
    inner_cos: f32,
    outer_cos: f32,
};

pub fn setSpots(shader: rl.Shader, spots: []const Spot, caster: ?usize) void {
    const count: c_int = @intCast(spots.len);
    const slot: c_int = if (caster) |i| @intCast(i + 1) else 0;
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "spotCount"), &count, rl.SHADER_UNIFORM_INT);
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "spotCaster"), &slot, rl.SHADER_UNIFORM_INT);
    if (spots.len == 0) return;

    var positions: [max_spots][3]f32 = undefined;
    var directions: [max_spots][3]f32 = undefined;
    var colors: [max_spots][4]f32 = undefined;
    var params: [max_spots][3]f32 = undefined;
    for (spots, 0..) |spot, i| {
        positions[i] = spot.pos;
        directions[i] = spot.dir;
        colors[i] = spot.color;
        params[i] = .{ spot.range, spot.inner_cos, spot.outer_cos };
    }
    rl.SetShaderValueV(shader, rl.GetShaderLocation(shader, "spotPos"), &positions, rl.SHADER_UNIFORM_VEC3, count);
    rl.SetShaderValueV(shader, rl.GetShaderLocation(shader, "spotDir"), &directions, rl.SHADER_UNIFORM_VEC3, count);
    rl.SetShaderValueV(shader, rl.GetShaderLocation(shader, "spotColor"), &colors, rl.SHADER_UNIFORM_VEC4, count);
    rl.SetShaderValueV(shader, rl.GetShaderLocation(shader, "spotParams"), &params, rl.SHADER_UNIFORM_VEC3, count);
    if (caster) |i| rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "spotCasterPos"), &positions[i], rl.SHADER_UNIFORM_VEC3);
}

// The camera position feeds the fog distance term (and the optional
// specular term) every frame.
pub fn setViewPos(shader: rl.Shader, locs: ShadowLocs, view_pos: rl.Vector3) void {
    if (locs.view != -1) rl.SetShaderValue(shader, locs.view, &view_pos, rl.SHADER_UNIFORM_VEC3);
}

// Metal glints (the raylib example's specular term). The camera
// position feeds it every frame while enabled.
pub fn setSpecular(shader: rl.Shader, locs: ShadowLocs, view_pos: rl.Vector3) void {
    var on: f32 = 1.0;
    setViewPos(shader, locs, view_pos);
    const spec_loc = rl.GetShaderLocation(shader, "specEnabled");
    rl.SetShaderValue(shader, spec_loc, &on, rl.SHADER_UNIFORM_FLOAT);
}

pub fn setPoints(shader: rl.Shader, points: []const Point, range: f32, caster: ?usize) void {
    var pos: [4][3]f32 = zero_points_pos;
    var color: [4][4]f32 = zero_points_color;
    for (points[0..@min(points.len, 4)], 0..) |p, i| {
        pos[i] = p.pos;
        color[i] = p.color;
    }
    rl.SetShaderValueV(shader, rl.GetShaderLocation(shader, "pointPos"), &pos, rl.SHADER_UNIFORM_VEC3, 4);
    rl.SetShaderValueV(shader, rl.GetShaderLocation(shader, "pointColor"), &color, rl.SHADER_UNIFORM_VEC4, 4);
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "pointRange"), &range, rl.SHADER_UNIFORM_FLOAT);
    const slot: c_int = if (caster) |i| @intCast(i + 1) else 0;
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "pointCaster"), &slot, rl.SHADER_UNIFORM_INT);
}

pub const MaterialLocs = struct {
    emissive: c_int,
    roughness_use: c_int,
    roughness_factor: c_int,
    has_normal: c_int,
    has_roughness: c_int,
    has_emissive: c_int,
    fog_enabled: c_int,
    fog_color: c_int,
    fog_density: c_int,
    fog_start: c_int,
};

pub const MaterialParams = struct {
    emissive: [3]f32 = .{ 0, 0, 0 },
    roughness: f32 = 1,
    roughness_use: bool = false,
    has_normal: bool = false,
    has_roughness: bool = false,
    has_emissive: bool = false,
};

pub fn materialLocs(shader: rl.Shader) MaterialLocs {
    return .{
        .emissive = rl.GetShaderLocation(shader, "emissiveColor"),
        .roughness_use = rl.GetShaderLocation(shader, "roughnessUse"),
        .roughness_factor = rl.GetShaderLocation(shader, "roughnessFactor"),
        .has_normal = rl.GetShaderLocation(shader, "hasNormalMap"),
        .has_roughness = rl.GetShaderLocation(shader, "hasRoughnessMap"),
        .has_emissive = rl.GetShaderLocation(shader, "hasEmissiveMap"),
        .fog_enabled = rl.GetShaderLocation(shader, "fogEnabled"),
        .fog_color = rl.GetShaderLocation(shader, "fogColor"),
        .fog_density = rl.GetShaderLocation(shader, "fogDensity"),
        .fog_start = rl.GetShaderLocation(shader, "fogStart"),
    };
}

pub fn setMaterial(shader: rl.Shader, locs: MaterialLocs, p: MaterialParams) void {
    var use_r: f32 = if (p.roughness_use) 1 else 0;
    var has_n: f32 = if (p.has_normal) 1 else 0;
    var has_r: f32 = if (p.has_roughness) 1 else 0;
    var has_e: f32 = if (p.has_emissive) 1 else 0;
    rl.SetShaderValue(shader, locs.emissive, &p.emissive, rl.SHADER_UNIFORM_VEC3);
    rl.SetShaderValue(shader, locs.roughness_factor, &p.roughness, rl.SHADER_UNIFORM_FLOAT);
    rl.SetShaderValue(shader, locs.roughness_use, &use_r, rl.SHADER_UNIFORM_FLOAT);
    rl.SetShaderValue(shader, locs.has_normal, &has_n, rl.SHADER_UNIFORM_FLOAT);
    rl.SetShaderValue(shader, locs.has_roughness, &has_r, rl.SHADER_UNIFORM_FLOAT);
    rl.SetShaderValue(shader, locs.has_emissive, &has_e, rl.SHADER_UNIFORM_FLOAT);
}

pub fn setFog(shader: rl.Shader, locs: MaterialLocs, enabled: bool, color: [3]f32, density: f32, start: f32) void {
    var on: f32 = if (enabled) 1 else 0;
    rl.SetShaderValue(shader, locs.fog_enabled, &on, rl.SHADER_UNIFORM_FLOAT);
    rl.SetShaderValue(shader, locs.fog_color, &color, rl.SHADER_UNIFORM_VEC3);
    rl.SetShaderValue(shader, locs.fog_density, &density, rl.SHADER_UNIFORM_FLOAT);
    rl.SetShaderValue(shader, locs.fog_start, &start, rl.SHADER_UNIFORM_FLOAT);
}
