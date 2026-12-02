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
    \\uniform mat4 matNormal;
    \\out vec2 fragTexCoord;
    \\out vec4 fragColor;
    \\out vec3 fragNormal;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    fragColor = vertexColor;
    \\    fragNormal = vec3(matNormal * vec4(vertexNormal, 1.0));
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const fs_gl33 =
    \\#version 330
    \\in vec2 fragTexCoord;
    \\in vec4 fragColor;
    \\in vec3 fragNormal;
    \\out vec4 finalColor;
    \\uniform sampler2D texture0;
    \\uniform vec4 colDiffuse;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\void main() {
    \\    vec4 texelColor = texture(texture0, fragTexCoord);
    \\    if (texelColor.a < 0.01) discard;
    \\    float ndl = max(dot(normalize(fragNormal), normalize(lightDir)), 0.0);
    \\    finalColor = texelColor * colDiffuse * fragColor * (ambient + lightColor * ndl);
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
    \\uniform mat4 matNormal;
    \\varying vec2 fragTexCoord;
    \\varying vec4 fragColor;
    \\varying vec3 fragNormal;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    fragColor = vertexColor;
    \\    fragNormal = vec3(matNormal * vec4(vertexNormal, 1.0));
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const fs_es2 =
    \\#version 100
    \\precision highp float;
    \\varying vec2 fragTexCoord;
    \\varying vec4 fragColor;
    \\varying vec3 fragNormal;
    \\uniform sampler2D texture0;
    \\uniform vec4 colDiffuse;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\void main() {
    \\    vec4 texelColor = texture2D(texture0, fragTexCoord);
    \\    if (texelColor.a < 0.01) discard;
    \\    float ndl = max(dot(normalize(fragNormal), normalize(lightDir)), 0.0);
    \\    gl_FragColor = texelColor * colDiffuse * fragColor * (ambient + lightColor * ndl);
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
}
