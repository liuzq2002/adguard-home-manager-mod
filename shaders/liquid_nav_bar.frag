#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec4 uBarBounds;
uniform vec4 uDrop;
uniform float uPressure;
uniform float uPixelRatio;
uniform vec2 uCropOffset;
uniform sampler2D uBackdrop;

out vec4 fragColor;

vec4 sampleBackdrop(vec2 point) {
  vec2 uv = clamp(point, vec2(0.5), uSize - vec2(0.5)) / uSize;
  return texture(uBackdrop, uv);
}

// Returns signed distance and the outward normal of a horizontal capsule.
vec3 capsule(vec2 local, vec2 halfSize) {
  float radius = min(halfSize.x, halfSize.y);
  float segment = halfSize.x - radius;
  vec2 normal = local - vec2(clamp(local.x, -segment, segment), 0.0);
  float distanceToSpine = length(normal);
  return vec3(distanceToSpine - radius, normal / max(distanceToSpine, 0.01));
}

float lensBend(float signedDistance, float bevel) {
  float rim = clamp(1.0 + signedDistance / max(bevel, 0.01), 0.0, 1.0);
  return 1.0 - sqrt(max(1.0 - rim * rim, 0.0));
}

vec2 baseRefraction(vec2 point, vec2 center, vec2 halfSize) {
  vec3 profile = capsule(point - center, halfSize);
  float amount = 24.0 * uPixelRatio;
  float bend = lensBend(profile.x, amount);
  return point - profile.yz * amount * bend;
}

void main() {
  vec2 point = FlutterFragCoord().xy;
  // Shader input may be the viewport or a cropped blur snapshot.
  vec2 barSize = min(uBarBounds.zw, uSize);
  vec2 fullAxes = step(uBarBounds.xy + barSize - vec2(1.0), uSize);
  vec2 croppedOrigin = min(uCropOffset, max(uSize - barSize, vec2(0.0)));
  vec2 barOrigin = mix(croppedOrigin, uBarBounds.xy, fullAxes);
  vec2 halfBar = barSize * 0.5;
  vec2 barCenter = barOrigin + halfBar;

  vec2 dropletSample = point;
  vec2 dispersion = vec2(0.0);
  if (uPressure > 0.001 && uDrop.z > 0.0) {
    vec2 halfDrop = uDrop.zw * 0.5;
    vec2 dropPoint = point - (barOrigin + uDrop.xy);
    vec3 profile = capsule(dropPoint, halfDrop);
    if (profile.x <= 0.0) {
      float bevel = 10.0 * uPixelRatio * uPressure;
      float bend = lensBend(profile.x, bevel);
      vec2 normal = normalize(profile.yz + dropPoint / max(length(dropPoint), 0.01) + vec2(0.0001));
      vec2 offset = normal * (14.0 * uPixelRatio * uPressure * bend);
      dropletSample -= offset;
      float corner = clamp(dropPoint.x * dropPoint.y / (halfDrop.x * halfDrop.y), -1.0, 1.0);
      dispersion = offset * (0.5 * corner);
    }
  }

  vec2 focused = baseRefraction(dropletSample, barCenter, halfBar);
  vec4 glass = sampleBackdrop(focused);
  if (dot(dispersion, dispersion) > 0.04) {
    vec4 warm = sampleBackdrop(focused - dispersion);
    vec4 cool = sampleBackdrop(focused + dispersion);
    glass.rgb = vec3(mix(glass.r, warm.r, 0.85),
                    (warm.g + 2.0 * glass.g + cool.g) * 0.25,
                    mix(glass.b, cool.b, 0.85));
  }
  float luminance = dot(glass.rgb, vec3(0.2126, 0.7152, 0.0722));
  glass.rgb = mix(vec3(luminance), glass.rgb, 1.12);
  fragColor = glass;
}
