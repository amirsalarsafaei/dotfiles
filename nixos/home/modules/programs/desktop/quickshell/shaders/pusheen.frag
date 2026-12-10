#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 coatTop;
    vec4 coatBottom;
    vec4 shade;
    vec4 blush;
    float blushAmount;
};

layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 pixel = texture(source, qt_TexCoord0);
    float alpha = pixel.a;
    float luma = dot(pixel.rgb, vec3(0.2126, 0.7152, 0.0722));
    vec3 coat = mix(coatBottom.rgb, coatTop.rgb, clamp(1.0 - qt_TexCoord0.y, 0.0, 1.0));
    vec3 color = mix(shade.rgb, coat, smoothstep(0.14, 0.58, luma));
    float cheek = smoothstep(0.618, 0.638, luma) * (1.0 - smoothstep(0.30, 0.38, qt_TexCoord0.y));
    color = mix(color, blush.rgb, cheek * blushAmount);
    fragColor = vec4(color * alpha, alpha) * qt_Opacity;
}
