#version 450

// Shader de ejemplo para el borde de Neon. Solo lee uniforms: no abre archivos
// ni toca la red. Luma lo valida; el renderer lo usará si el compositor puede.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  float uTime;
  vec4 uAccent;
} ubuf;

void main() {
  float band = 0.5 + 0.5 * sin(ubuf.uTime + qt_TexCoord0.x * 12.0);
  fragColor = vec4(ubuf.uAccent.rgb, band * 0.28 * ubuf.qt_Opacity);
}
