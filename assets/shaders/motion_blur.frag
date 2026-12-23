#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uBlurAmount;
uniform sampler2D uTexture;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec2 dir = vec2(uBlurAmount * 0.025, 0.0);
  vec4 acc = vec4(0.0);
  float total = 0.0;

  for (int i = -4; i <= 4; i++) {
    float weight = 1.0 - abs(float(i)) * 0.15;
    vec2 sampleUv = clamp(uv + dir * float(i), 0.0, 1.0);
    acc += texture(uTexture, sampleUv) * weight;
    total += weight;
  }

  fragColor = acc / total;
}
