const std = @import("std");
const rl = @import("raylib_h");
const effects = @import("engine").effects;

const es2 = @import("builtin").cpu.arch.isWasm();

extern fn rlGetTextureIdDefault() c_uint;

const sky_vs_gl33 =
    \\#version 330
    \\in vec3 vertexPosition;
    \\in vec2 vertexTexCoord;
    \\in vec4 vertexColor;
    \\uniform mat4 mvp;
    \\out vec2 fragTexCoord;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const sky_fs_gl33 =
    \\#version 330
    \\in vec2 fragTexCoord;
    \\out vec4 finalColor;
    \\uniform sampler2D texture0;
    \\uniform vec3 camForward;
    \\uniform vec3 camRight;
    \\uniform vec3 camUp;
    \\uniform float tanHalfFov;
    \\uniform float aspect;
    \\uniform float useTexture;
    \\uniform vec3 skyTop;
    \\uniform vec3 skyHorizon;
    \\uniform vec3 skyBottom;
    \\void main() {
    \\    vec2 ndc = vec2(fragTexCoord.x * 2.0 - 1.0, 1.0 - fragTexCoord.y * 2.0);
    \\    vec3 dir = normalize(camForward + camRight * ndc.x * tanHalfFov * aspect + camUp * ndc.y * tanHalfFov);
    \\    vec3 color;
    \\    if (useTexture > 0.5) {
    \\        float lon = atan(dir.x, -dir.z);
    \\        float lat = asin(clamp(dir.y, -1.0, 1.0));
    \\        vec2 uv = vec2(lon / 6.28318530718 + 0.5, 0.5 - lat / 3.14159265359);
    \\        color = texture(texture0, uv).rgb;
    \\    } else {
    \\        float y = clamp(dir.y, -1.0, 1.0);
    \\        if (y >= 0.0) color = mix(skyHorizon, skyTop, pow(y, 0.6));
    \\        else color = mix(skyHorizon, skyBottom, pow(-y, 0.6));
    \\    }
    \\    finalColor = vec4(color, 1.0);
    \\}
;

const sky_vs_es2 =
    \\#version 100
    \\precision highp float;
    \\attribute vec3 vertexPosition;
    \\attribute vec2 vertexTexCoord;
    \\attribute vec4 vertexColor;
    \\uniform mat4 mvp;
    \\varying vec2 fragTexCoord;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const sky_fs_es2 =
    \\#version 100
    \\precision highp float;
    \\varying vec2 fragTexCoord;
    \\uniform sampler2D texture0;
    \\uniform vec3 camForward;
    \\uniform vec3 camRight;
    \\uniform vec3 camUp;
    \\uniform float tanHalfFov;
    \\uniform float aspect;
    \\uniform float useTexture;
    \\uniform vec3 skyTop;
    \\uniform vec3 skyHorizon;
    \\uniform vec3 skyBottom;
    \\void main() {
    \\    vec2 ndc = vec2(fragTexCoord.x * 2.0 - 1.0, 1.0 - fragTexCoord.y * 2.0);
    \\    vec3 dir = normalize(camForward + camRight * ndc.x * tanHalfFov * aspect + camUp * ndc.y * tanHalfFov);
    \\    vec3 color;
    \\    if (useTexture > 0.5) {
    \\        float lon = atan(dir.x, -dir.z);
    \\        float lat = asin(clamp(dir.y, -1.0, 1.0));
    \\        vec2 uv = vec2(lon / 6.28318530718 + 0.5, 0.5 - lat / 3.14159265359);
    \\        color = texture2D(texture0, uv).rgb;
    \\    } else {
    \\        float y = clamp(dir.y, -1.0, 1.0);
    \\        if (y >= 0.0) color = mix(skyHorizon, skyTop, pow(y, 0.6));
    \\        else color = mix(skyHorizon, skyBottom, pow(-y, 0.6));
    \\    }
    \\    gl_FragColor = vec4(color, 1.0);
    \\}
;

const post_vs_gl33 =
    \\#version 330
    \\in vec3 vertexPosition;
    \\in vec2 vertexTexCoord;
    \\in vec4 vertexColor;
    \\uniform mat4 mvp;
    \\out vec2 fragTexCoord;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const post_fs_gl33 =
    \\#version 330
    \\in vec2 fragTexCoord;
    \\out vec4 finalColor;
    \\uniform sampler2D texture0;
    \\uniform vec2 texelSize;
    \\uniform float tonemapMode;
    \\uniform float bloomStrength;
    \\uniform float fxaaEnabled;
    \\float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
    \\void main() {
    \\    vec2 uv = fragTexCoord;
    \\    vec3 color = texture(texture0, uv).rgb;
    \\    if (fxaaEnabled > 0.5) {
    \\        vec3 n = texture(texture0, uv + vec2(0.0, texelSize.y)).rgb;
    \\        vec3 s = texture(texture0, uv - vec2(0.0, texelSize.y)).rgb;
    \\        vec3 e = texture(texture0, uv + vec2(texelSize.x, 0.0)).rgb;
    \\        vec3 w = texture(texture0, uv - vec2(texelSize.x, 0.0)).rgb;
    \\        float lc = luma(color);
    \\        float range = max(max(luma(n), luma(s)), max(max(luma(e), luma(w)), lc)) -
    \\                      min(min(luma(n), luma(s)), min(min(luma(e), luma(w)), lc));
    \\        if (range > 0.06) {
    \\            vec3 avg = (color + n + s + e + w) * 0.2;
    \\            color = mix(color, avg, clamp(range * 3.0, 0.0, 0.5));
    \\        }
    \\    }
    \\    if (bloomStrength > 0.0) {
    \\        vec2 r = texelSize * 3.0;
    \\        vec3 bloom = max(color - 0.55, 0.0);
    \\        bloom += max(texture(texture0, uv + vec2(r.x, 0.0)).rgb - 0.55, 0.0);
    \\        bloom += max(texture(texture0, uv - vec2(r.x, 0.0)).rgb - 0.55, 0.0);
    \\        bloom += max(texture(texture0, uv + vec2(0.0, r.y)).rgb - 0.55, 0.0);
    \\        bloom += max(texture(texture0, uv - vec2(0.0, r.y)).rgb - 0.55, 0.0);
    \\        bloom += max(texture(texture0, uv + r).rgb - 0.55, 0.0);
    \\        bloom += max(texture(texture0, uv - r).rgb - 0.55, 0.0);
    \\        bloom += max(texture(texture0, uv + vec2(r.x, -r.y)).rgb - 0.55, 0.0);
    \\        bloom += max(texture(texture0, uv + vec2(-r.x, r.y)).rgb - 0.55, 0.0);
    \\        vec2 r2 = texelSize * 6.0;
    \\        bloom += max(texture(texture0, uv + vec2(r2.x, 0.0)).rgb - 0.55, 0.0);
    \\        bloom += max(texture(texture0, uv - vec2(r2.x, 0.0)).rgb - 0.55, 0.0);
    \\        bloom += max(texture(texture0, uv + vec2(0.0, r2.y)).rgb - 0.55, 0.0);
    \\        bloom += max(texture(texture0, uv - vec2(0.0, r2.y)).rgb - 0.55, 0.0);
    \\        color += (bloom / 13.0) * bloomStrength * 3.0;
    \\    }
    \\    if (tonemapMode > 1.5) {
    \\        color = (color * (2.51 * color + 0.03)) / (color * (2.43 * color + 0.59) + 0.14);
    \\    } else if (tonemapMode > 0.5) {
    \\        color = color / (color + 1.0);
    \\    }
    \\    finalColor = vec4(clamp(color, 0.0, 1.0), 1.0);
    \\}
;

const post_vs_es2 =
    \\#version 100
    \\precision highp float;
    \\attribute vec3 vertexPosition;
    \\attribute vec2 vertexTexCoord;
    \\attribute vec4 vertexColor;
    \\uniform mat4 mvp;
    \\varying vec2 fragTexCoord;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const post_fs_es2 =
    \\#version 100
    \\precision highp float;
    \\varying vec2 fragTexCoord;
    \\uniform sampler2D texture0;
    \\uniform vec2 texelSize;
    \\uniform float tonemapMode;
    \\uniform float bloomStrength;
    \\uniform float fxaaEnabled;
    \\float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
    \\void main() {
    \\    vec2 uv = fragTexCoord;
    \\    vec3 color = texture2D(texture0, uv).rgb;
    \\    if (fxaaEnabled > 0.5) {
    \\        vec3 n = texture2D(texture0, uv + vec2(0.0, texelSize.y)).rgb;
    \\        vec3 s = texture2D(texture0, uv - vec2(0.0, texelSize.y)).rgb;
    \\        vec3 e = texture2D(texture0, uv + vec2(texelSize.x, 0.0)).rgb;
    \\        vec3 w = texture2D(texture0, uv - vec2(texelSize.x, 0.0)).rgb;
    \\        float lc = luma(color);
    \\        float range = max(max(luma(n), luma(s)), max(max(luma(e), luma(w)), lc)) -
    \\                      min(min(luma(n), luma(s)), min(min(luma(e), luma(w)), lc));
    \\        if (range > 0.06) {
    \\            vec3 avg = (color + n + s + e + w) * 0.2;
    \\            color = mix(color, avg, clamp(range * 3.0, 0.0, 0.5));
    \\        }
    \\    }
    \\    if (bloomStrength > 0.0) {
    \\        vec2 r = texelSize * 3.0;
    \\        vec3 bloom = max(color - 0.55, 0.0);
    \\        bloom += max(texture2D(texture0, uv + vec2(r.x, 0.0)).rgb - 0.55, 0.0);
    \\        bloom += max(texture2D(texture0, uv - vec2(r.x, 0.0)).rgb - 0.55, 0.0);
    \\        bloom += max(texture2D(texture0, uv + vec2(0.0, r.y)).rgb - 0.55, 0.0);
    \\        bloom += max(texture2D(texture0, uv - vec2(0.0, r.y)).rgb - 0.55, 0.0);
    \\        bloom += max(texture2D(texture0, uv + r).rgb - 0.55, 0.0);
    \\        bloom += max(texture2D(texture0, uv - r).rgb - 0.55, 0.0);
    \\        bloom += max(texture2D(texture0, uv + vec2(r.x, -r.y)).rgb - 0.55, 0.0);
    \\        bloom += max(texture2D(texture0, uv + vec2(-r.x, r.y)).rgb - 0.55, 0.0);
    \\        vec2 r2 = texelSize * 6.0;
    \\        bloom += max(texture2D(texture0, uv + vec2(r2.x, 0.0)).rgb - 0.55, 0.0);
    \\        bloom += max(texture2D(texture0, uv - vec2(r2.x, 0.0)).rgb - 0.55, 0.0);
    \\        bloom += max(texture2D(texture0, uv + vec2(0.0, r2.y)).rgb - 0.55, 0.0);
    \\        bloom += max(texture2D(texture0, uv - vec2(0.0, r2.y)).rgb - 0.55, 0.0);
    \\        color += (bloom / 13.0) * bloomStrength * 3.0;
    \\    }
    \\    if (tonemapMode > 1.5) {
    \\        color = (color * (2.51 * color + 0.03)) / (color * (2.43 * color + 0.59) + 0.14);
    \\    } else if (tonemapMode > 0.5) {
    \\        color = color / (color + 1.0);
    \\    }
    \\    gl_FragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
    \\}
;

pub const Sky = struct {
    shader: rl.Shader = std.mem.zeroes(rl.Shader),
    forward: c_int = -1,
    right: c_int = -1,
    up: c_int = -1,
    tan_half_fov: c_int = -1,
    aspect: c_int = -1,
    use_texture: c_int = -1,
    top: c_int = -1,
    horizon: c_int = -1,
    bottom: c_int = -1,

    pub fn init(self: *Sky) bool {
        self.shader = if (es2)
            rl.LoadShaderFromMemory(sky_vs_es2.ptr, sky_fs_es2.ptr)
        else
            rl.LoadShaderFromMemory(sky_vs_gl33.ptr, sky_fs_gl33.ptr);
        if (self.shader.id == 0 or self.shader.id == @as(c_uint, rlGetTextureIdDefault())) return false;
        self.forward = rl.GetShaderLocation(self.shader, "camForward");
        self.right = rl.GetShaderLocation(self.shader, "camRight");
        self.up = rl.GetShaderLocation(self.shader, "camUp");
        self.tan_half_fov = rl.GetShaderLocation(self.shader, "tanHalfFov");
        self.aspect = rl.GetShaderLocation(self.shader, "aspect");
        self.use_texture = rl.GetShaderLocation(self.shader, "useTexture");
        self.top = rl.GetShaderLocation(self.shader, "skyTop");
        self.horizon = rl.GetShaderLocation(self.shader, "skyHorizon");
        self.bottom = rl.GetShaderLocation(self.shader, "skyBottom");
        return true;
    }

    pub fn deinit(self: *Sky) void {
        if (self.shader.id != 0) rl.UnloadShader(self.shader);
        self.shader = std.mem.zeroes(rl.Shader);
    }

    pub fn draw(
        self: *Sky,
        box: effects.Skybox,
        texture: ?rl.Texture2D,
        cam_pos: [3]f32,
        cam_target: [3]f32,
        cam_up: [3]f32,
        fovy_degrees: f32,
        width: f32,
        height: f32,
    ) void {
        if (!box.enabled or width <= 0 or height <= 0) return;
        const forward = norm3(.{ cam_target[0] - cam_pos[0], cam_target[1] - cam_pos[1], cam_target[2] - cam_pos[2] });
        const right = norm3(.{ forward[1] * cam_up[2] - forward[2] * cam_up[1], forward[2] * cam_up[0] - forward[0] * cam_up[2], forward[0] * cam_up[1] - forward[1] * cam_up[0] });
        const up = norm3(.{ right[1] * forward[2] - right[2] * forward[1], right[2] * forward[0] - right[0] * forward[2], right[0] * forward[1] - right[1] * forward[0] });
        const tan_half: f32 = @tan(fovy_degrees * 0.5 * std.math.pi / 180.0);
        const aspect = width / height;
        const use_tex: f32 = if (texture != null) 1 else 0;
        const tex = texture orelse rl.Texture2D{
            .id = rlGetTextureIdDefault(),
            .width = 1,
            .height = 1,
            .mipmaps = 1,
            .format = 0,
        };
        if (tex.id == 0) return;

        rl.BeginShaderMode(self.shader);
        rl.SetShaderValue(self.shader, self.forward, &forward, rl.SHADER_UNIFORM_VEC3);
        rl.SetShaderValue(self.shader, self.right, &right, rl.SHADER_UNIFORM_VEC3);
        rl.SetShaderValue(self.shader, self.up, &up, rl.SHADER_UNIFORM_VEC3);
        rl.SetShaderValue(self.shader, self.tan_half_fov, &tan_half, rl.SHADER_UNIFORM_FLOAT);
        rl.SetShaderValue(self.shader, self.aspect, &aspect, rl.SHADER_UNIFORM_FLOAT);
        rl.SetShaderValue(self.shader, self.use_texture, &use_tex, rl.SHADER_UNIFORM_FLOAT);
        rl.SetShaderValue(self.shader, self.top, &box.top, rl.SHADER_UNIFORM_VEC3);
        rl.SetShaderValue(self.shader, self.horizon, &box.horizon, rl.SHADER_UNIFORM_VEC3);
        rl.SetShaderValue(self.shader, self.bottom, &box.bottom, rl.SHADER_UNIFORM_VEC3);
        const tw: f32 = @floatFromInt(tex.width);
        const th: f32 = @floatFromInt(tex.height);
        rl.DrawTexturePro(
            tex,
            .{ .x = 0, .y = 0, .width = tw, .height = th },
            .{ .x = 0, .y = 0, .width = width, .height = height },
            .{ .x = 0, .y = 0 },
            0,
            rl.WHITE,
        );
        rl.EndShaderMode();
    }
};

pub const Post = struct {
    shader: rl.Shader = std.mem.zeroes(rl.Shader),
    texel_size: c_int = -1,
    tonemap: c_int = -1,
    bloom: c_int = -1,
    fxaa: c_int = -1,

    pub fn init(self: *Post) bool {
        self.shader = if (es2)
            rl.LoadShaderFromMemory(post_vs_es2.ptr, post_fs_es2.ptr)
        else
            rl.LoadShaderFromMemory(post_vs_gl33.ptr, post_fs_gl33.ptr);
        if (self.shader.id == 0 or self.shader.id == @as(c_uint, rlGetTextureIdDefault())) return false;
        self.texel_size = rl.GetShaderLocation(self.shader, "texelSize");
        self.tonemap = rl.GetShaderLocation(self.shader, "tonemapMode");
        self.bloom = rl.GetShaderLocation(self.shader, "bloomStrength");
        self.fxaa = rl.GetShaderLocation(self.shader, "fxaaEnabled");
        return true;
    }

    pub fn deinit(self: *Post) void {
        if (self.shader.id != 0) rl.UnloadShader(self.shader);
        self.shader = std.mem.zeroes(rl.Shader);
    }

    pub fn draw(
        self: *Post,
        rt: rl.RenderTexture,
        settings: effects.Post,
        width: f32,
        height: f32,
        custom_shader: ?rl.Shader,
    ) void {
        const tw: f32 = @floatFromInt(rt.texture.width);
        const th: f32 = @floatFromInt(rt.texture.height);
        const scale = @min(width / tw, height / th);
        var texel: [2]f32 = .{ 1.0 / tw, 1.0 / th };
        var aspect: f32 = width / @max(1, height);
        var active = self.shader;
        if (custom_shader) |sh| {
            if (sh.id != 0) active = sh;
        }
        if (active.id == 0) return;

        rl.BeginShaderMode(active);
        if (custom_shader != null and active.id != self.shader.id) {
            const texel_loc = rl.GetShaderLocation(active, "texelSize");
            if (texel_loc != -1) rl.SetShaderValue(active, texel_loc, &texel, rl.SHADER_UNIFORM_VEC2);
            const aspect_loc = rl.GetShaderLocation(active, "aspect");
            if (aspect_loc != -1) rl.SetShaderValue(active, aspect_loc, &aspect, rl.SHADER_UNIFORM_FLOAT);
        } else {
            var tonemap: f32 = switch (settings.tonemap) {
                .none => 0,
                .reinhard => 1,
                .aces => 2,
            };
            var bloom = settings.bloom;
            var fxaa: f32 = if (settings.fxaa) 1 else 0;
            rl.SetShaderValue(active, self.texel_size, &texel, rl.SHADER_UNIFORM_VEC2);
            rl.SetShaderValue(active, self.tonemap, &tonemap, rl.SHADER_UNIFORM_FLOAT);
            rl.SetShaderValue(active, self.bloom, &bloom, rl.SHADER_UNIFORM_FLOAT);
            rl.SetShaderValue(active, self.fxaa, &fxaa, rl.SHADER_UNIFORM_FLOAT);
        }
        rl.DrawTexturePro(
            rt.texture,
            .{ .x = 0, .y = 0, .width = tw, .height = -th },
            .{
                .x = (width - tw * scale) / 2,
                .y = (height - th * scale) / 2,
                .width = tw * scale,
                .height = th * scale,
            },
            .{ .x = 0, .y = 0 },
            0,
            rl.WHITE,
        );
        rl.EndShaderMode();
    }
};

fn norm3(v: [3]f32) [3]f32 {
    const l = @sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
    return if (l > 0) .{ v[0] / l, v[1] / l, v[2] / l } else .{ 0, 0, 1 };
}
