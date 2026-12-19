#version 100
precision highp float;
varying vec2 fragTexCoord;
varying vec4 fragColor;
varying vec3 fragPos;
uniform sampler2D texture0;
uniform vec4 colDiffuse;
uniform float pulse;
void main() {
    vec4 texel = texture2D(texture0, fragTexCoord);
    float wave = 0.55 + 0.45 * sin(pulse + fragPos.y * 3.0 + fragPos.x * 2.0);
    vec3 color = texel.rgb * colDiffuse.rgb * mix(vec3(0.2, 0.9, 1.0), vec3(1.0, 0.35, 0.8), wave) * wave;
    gl_FragColor = vec4(color, texel.a * colDiffuse.a * fragColor.a);
}
