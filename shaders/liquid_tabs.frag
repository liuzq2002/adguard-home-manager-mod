#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec2 uBar;
uniform vec4 uDrop;
uniform float uPress;
uniform float uSlot;
uniform float uInset;
uniform float uRatio;
uniform vec3 uAccent;
uniform sampler2D uTabs;
out vec4 fragColor;

vec4 readTab(vec2 p) {
  vec2 uv = p / uBar;
  return texture(uTabs, uv);
}

// Interpolate glyph coverage even on nearest-filtered Android snapshots.
float coverageAt(vec2 src) {
  vec2 pixel = src * uSize / uBar - 0.5;
  vec2 f = fract(pixel);
  vec2 a = (floor(pixel) + 0.5) / uSize;
  vec2 b = a + 1.0 / uSize;
  return mix(mix(texture(uTabs, a).a, texture(uTabs, vec2(b.x,a.y)).a, f.x),
             mix(texture(uTabs, vec2(a.x,b.y)).a, texture(uTabs, b).a, f.x), f.y);
}

void main() {
  vec2 p = FlutterFragCoord().xy * uBar / uSize;
  vec4 base = readTab(p);
  vec2 local = p - uDrop.xy;
  vec2 halfSize = uDrop.zw * 0.5;
  float radius = min(halfSize.x, halfSize.y);
  float span = halfSize.x - radius;
  vec2 n = local - vec2(clamp(local.x, -span, span), 0.0);
  float d = length(n) - radius;
  if (d > 0.5) {
    fragColor = base;
    return;
  }

  // Magnify each tab about its own center so two adjacent items can share the lens.
  float tab = floor((p.x - uInset) / uSlot);
  vec2 center = vec2(uInset + (tab + 0.5) * uSlot, uBar.y * 0.5);
  float rim = clamp(1.0 + d / max(10.0 * uPress, 0.01), 0.0, 1.0);
  float bend = 1.0 - sqrt(max(1.0 - rim * rim, 0.0));
  vec2 dir = normalize(n / max(length(n), 0.01) +
                       local / max(length(local), 0.01) + vec2(0.0001));
  vec2 shift = dir * (14.0 * uPress * bend);
  vec2 src = center + (p - center - shift) / (1.0 + 0.20 * uPress);
  float a = coverageAt(src);
  vec4 glass = vec4(uAccent * a, a);
  if (rim > 0.0) {
    vec2 split = shift * (0.26 * local.x * local.y / (halfSize.x * halfSize.y));
    float r = coverageAt(src - split);
    float b = coverageAt(src + split);
    vec3 coverage = vec3(r,a,b);
    float alpha = max(r,max(a,b));
    // Preserve premultiplied alpha; only glyph edges can produce color fringes.
    glass = vec4(vec3(alpha) - (vec3(1.0) - uAccent) * coverage, alpha);
  }
  float mask = 1.0 - smoothstep(-0.75/uRatio, 0.75/uRatio, d);
  fragColor = mix(base, glass, mask * uPress);
}
