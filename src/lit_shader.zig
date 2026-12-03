// The engine's default lit shader: one directional light + ambient, with
// alpha-discard for glTF MASK materials (transparent texels must not
// write depth — see docs/journal.md tree-canopy saga). Standard raylib
// uniform names so matrix/sampler locations auto-fill. Web links as
// ES2 (WebGL2), desktop GL 3.3. Shared by the render examples; the
// engine render system builds on it in later phases.
const rl = @import("raylib_h");

const es2 = @import("builtin").cpu.arch.isWasm();

pub const Config = struct {
    dir: [3]f32,
    light_color: [4]f32,
    ambient: [4]f32,
};

pub const Point = struct {
    pos: [3]f32,
    color: [4]f32, // rgb color, a intensity
};

// Values tuned against the three.js reference on the Crocotile fixture
// (docs/journal.md, gltf-view session).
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

const fs_gl33 =
    \\#version 330
    \\in vec2 fragTexCoord;
    \\in vec4 fragColor;
    \\in vec3 fragNormal;
    \\in vec3 fragPos;
    \\out vec4 finalColor;
    \\uniform sampler2D texture0;
    \\uniform vec4 colDiffuse;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\uniform vec3 pointPos[4];
    \\uniform vec4 pointColor[4];
    \\uniform float pointRange;
    \\uniform sampler2D shadowMap;
    \\uniform mat4 lightVP;
    \\uniform float shadowEnabled;
    \\uniform float shadowBias;
    \\uniform float gammaEnabled;
    \\uniform float shadowStrength;
    \\uniform float specEnabled;
    \\uniform vec3 viewPos;
    \\void main() {
    \\    vec4 texelColor = texture(texture0, fragTexCoord);
    \\    if (texelColor.a < 0.01) discard;
    \\    vec3 nl = normalize(fragNormal);
    \\    float ndl = max(dot(nl, normalize(lightDir)), 0.0);
    \\    float spec = 0.0;
    \\    if (specEnabled > 0.5) {
    \\        spec = pow(max(0.0, dot(normalize(viewPos - fragPos), reflect(-normalize(lightDir), nl))), 16.0);
    \\    }
    \\    float shadow = 1.0;
    \\    if (shadowEnabled > 0.5) {
    \\        vec4 lw = lightVP * vec4(fragPos, 1.0);
    \\        vec3 sc = lw.xyz / lw.w * 0.5 + 0.5;
    \\        if (sc.x >= 0.0 && sc.x <= 1.0 && sc.y >= 0.0 && sc.y <= 1.0 && sc.z <= 1.0) {
    \\            float depth = texture(shadowMap, sc.xy).r;
    \\            float biasTerm = shadowBias * (1.0 + (1.0 - ndl) * 3.0);
    \\            shadow = (sc.z - biasTerm <= depth) ? 1.0 : shadowStrength;
    \\        }
    \\    }
    \\    vec3 lit = ambient.rgb + lightColor.rgb * (ndl * shadow + spec);
    \\    for (int i = 0; i < 4; i++) {
    \\        vec3 L = pointPos[i] - fragPos;
    \\        float d = length(L);
    \\        float atten = max(0.0, 1.0 - d / pointRange);
    \\        atten *= atten;
    \\        float nl = max(dot(normalize(fragNormal), normalize(L)), 0.0);
    \\        lit += pointColor[i].rgb * pointColor[i].a * nl * atten;
    \\    }
    \\    finalColor = texelColor * colDiffuse * fragColor * vec4(lit, 1.0);
    \\    if (gammaEnabled > 0.5) finalColor = pow(finalColor, vec4(1.0 / 2.2));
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

const fs_es2 =
    \\#version 100
    \\precision highp float;
    \\varying vec2 fragTexCoord;
    \\varying vec4 fragColor;
    \\varying vec3 fragNormal;
    \\varying vec3 fragPos;
    \\uniform sampler2D texture0;
    \\uniform vec4 colDiffuse;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\uniform vec3 pointPos[4];
    \\uniform vec4 pointColor[4];
    \\uniform float pointRange;
    \\uniform sampler2D shadowMap;
    \\uniform mat4 lightVP;
    \\uniform float shadowEnabled;
    \\uniform float shadowBias;
    \\uniform float gammaEnabled;
    \\uniform float shadowStrength;
    \\uniform float specEnabled;
    \\uniform vec3 viewPos;
    \\void main() {
    \\    vec4 texelColor = texture2D(texture0, fragTexCoord);
    \\    if (texelColor.a < 0.01) discard;
    \\    vec3 nl = normalize(fragNormal);
    \\    float ndl = max(dot(nl, normalize(lightDir)), 0.0);
    \\    float spec = 0.0;
    \\    if (specEnabled > 0.5) {
    \\        spec = pow(max(0.0, dot(normalize(viewPos - fragPos), reflect(-normalize(lightDir), nl))), 16.0);
    \\    }
    \\    float shadow = 1.0;
    \\    if (shadowEnabled > 0.5) {
    \\        vec4 lw = lightVP * vec4(fragPos, 1.0);
    \\        vec3 sc = lw.xyz / lw.w * 0.5 + 0.5;
    \\        if (sc.x >= 0.0 && sc.x <= 1.0 && sc.y >= 0.0 && sc.y <= 1.0 && sc.z <= 1.0) {
    \\            float depth = texture2D(shadowMap, sc.xy).r;
    \\            float biasTerm = shadowBias * (1.0 + (1.0 - ndl) * 3.0);
    \\            shadow = (sc.z - biasTerm <= depth) ? 1.0 : shadowStrength;
    \\        }
    \\    }
    \\    vec3 lit = ambient.rgb + lightColor.rgb * (ndl * shadow + spec);
    \\    for (int i = 0; i < 4; i++) {
    \\        vec3 L = pointPos[i] - fragPos;
    \\        float d = length(L);
    \\        float atten = max(0.0, 1.0 - d / pointRange);
    \\        atten *= atten;
    \\        float nl = max(dot(normalize(fragNormal), normalize(L)), 0.0);
    \\        lit += pointColor[i].rgb * pointColor[i].a * nl * atten;
    \\    }
    \\    gl_FragColor = texelColor * colDiffuse * fragColor * vec4(lit, 1.0);
    \\    if (gammaEnabled > 0.5) gl_FragColor = pow(gl_FragColor, vec4(1.0 / 2.2));
    \\}
;

pub fn load() rl.Shader {
    if (es2) return rl.LoadShaderFromMemory(vs_es2.ptr, fs_es2.ptr);
    return rl.LoadShaderFromMemory(vs_gl33.ptr, fs_gl33.ptr);
}

pub fn setConfig(shader: rl.Shader, cfg: Config) void {
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "lightDir"), &cfg.dir, rl.SHADER_UNIFORM_VEC3);
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "lightColor"), &cfg.light_color, rl.SHADER_UNIFORM_VEC4);
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "ambient"), &cfg.ambient, rl.SHADER_UNIFORM_VEC4);
    // Fixed-size uniform arrays: slot count never changes, so programs
    // never recompile for lighting; unused slots keep intensity 0.
    const pos_loc = rl.GetShaderLocation(shader, "pointPos");
    const color_loc = rl.GetShaderLocation(shader, "pointColor");
    if (pos_loc != -1) rl.SetShaderValueV(shader, pos_loc, &zero_points_pos, rl.SHADER_UNIFORM_VEC3, 4);
    if (color_loc != -1) rl.SetShaderValueV(shader, color_loc, &zero_points_color, rl.SHADER_UNIFORM_VEC4, 4);
}

const zero_points_pos = [4][3]f32{ .{ 0, 0, 0 }, .{ 0, 0, 0 }, .{ 0, 0, 0 }, .{ 0, 0, 0 } };
const zero_points_color = [4][4]f32{ .{ 0, 0, 0, 0 }, .{ 0, 0, 0, 0 }, .{ 0, 0, 0, 0 }, .{ 0, 0, 0, 0 } };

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

// Metal glints (the raylib example's specular term). The camera
// position feeds it every frame while enabled.
pub fn setSpecular(shader: rl.Shader, locs: ShadowLocs, view_pos: rl.Vector3) void {
    var on: f32 = 1.0;
    if (locs.view != -1) rl.SetShaderValue(shader, locs.view, &view_pos, rl.SHADER_UNIFORM_VEC3);
    const spec_loc = rl.GetShaderLocation(shader, "specEnabled");
    rl.SetShaderValue(shader, spec_loc, &on, rl.SHADER_UNIFORM_FLOAT);
}

pub fn setPoints(shader: rl.Shader, points: []const Point, range: f32) void {
    var pos: [4][3]f32 = zero_points_pos;
    var color: [4][4]f32 = zero_points_color;
    for (points[0..@min(points.len, 4)], 0..) |p, i| {
        pos[i] = p.pos;
        color[i] = p.color;
    }
    rl.SetShaderValueV(shader, rl.GetShaderLocation(shader, "pointPos"), &pos, rl.SHADER_UNIFORM_VEC3, 4);
    rl.SetShaderValueV(shader, rl.GetShaderLocation(shader, "pointColor"), &color, rl.SHADER_UNIFORM_VEC4, 4);
    rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "pointRange"), &range, rl.SHADER_UNIFORM_FLOAT);
}
