#version 330
in vec2 fragTexCoord;
out vec4 finalColor;
uniform sampler2D texture0;
uniform float strength;
uniform float aspect;
void main() {
    vec2 uv = fragTexCoord * 2.0 - 1.0;
    uv.x *= aspect;
    float maxR = sqrt(aspect * aspect + 1.0);
    float r2 = dot(uv, uv);
    float scale = (1.0 + strength * r2 / (maxR * maxR)) / (1.0 + strength);
    uv *= scale;
    uv.x /= aspect;
    vec2 srcUv = uv * 0.5 + 0.5;
    finalColor = vec4(texture(texture0, srcUv).rgb, 1.0);
}
