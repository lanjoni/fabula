#version 330
in vec2 fragTexCoord;
in vec4 fragColor;
in vec3 fragPos;
out vec4 finalColor;
uniform sampler2D texture0;
uniform vec4 colDiffuse;
uniform float pulse;
void main() {
    vec4 texel = texture(texture0, fragTexCoord);
    float wave = 0.55 + 0.45 * sin(pulse + fragPos.y * 3.0 + fragPos.x * 2.0);
    vec3 color = texel.rgb * colDiffuse.rgb * mix(vec3(0.2, 0.9, 1.0), vec3(1.0, 0.35, 0.8), wave) * wave;
    finalColor = vec4(color, texel.a * colDiffuse.a * fragColor.a);
}
