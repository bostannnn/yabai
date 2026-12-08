/// Runtime Metal translation of PageCurlAgsl. Stored-value (non-sRGB) textures. The uniforms are in the surface's
/// canvas units (points on screen, as the turn's geometry); `canvasPerTarget` maps a drawable pixel to them and
/// `texturePerCanvas` maps them to a frame's pixels, so frames may be rendered at the screen's scale.
public let PageCurlMetalSource = """
  #include <metal_stdlib>
  using namespace metal;
  struct CurlUniforms {
      float4 paper;
      float4 book;
      float2 origin;
      float2 dir;
      float radius;
      float maxRadius;
      float hingeX;
      float backMirrored;
      float4 backTint;
      float2 canvasPerTarget;
      float2 texturePerCanvas;
  };
  constexpr sampler pixelSampler(coord::pixel, address::clamp_to_edge, filter::linear);
  vertex float4 pageCurlVertex(uint id [[vertex_id]]) {
      float2 positions[3] = { float2(-1, -1), float2(3, -1), float2(-1, 3) };
      return float4(positions[id], 0, 1);
  }
  constant float PI = 3.141592653589793;
  constant half BleedThrough = 0.18;
  constant float OverhangShadow = 0.2;
  constant float RollShadow = 0.36;

  bool inRect(float2 p, float4 r) {
      return p.x >= r.x && p.y >= r.y && p.x <= r.z && p.y <= r.w;
  }

  float rectDistance(float2 p, float4 r) {
      float2 d = max(max(r.xy - p, p - r.zw), float2(0.0));
      return length(d);
  }

  half4 shaded(half4 c, float k) {
      return half4(c.rgb * half(k), c.a);
  }

  half4 backFace(float2 pp, float light, constant CurlUniforms& u, texture2d<half> sheetFront, texture2d<half> sheetBack) {
      half3 c;
      if (u.backMirrored > 0.5) {
          c = sheetBack.sample(pixelSampler, (float2(2.0 * u.hingeX - pp.x, pp.y)) * u.texturePerCanvas).rgb;
      } else {
          c = mix(half3(u.backTint.rgb), sheetFront.sample(pixelSampler, (pp) * u.texturePerCanvas).rgb, BleedThrough);
      }
      return half4(c * half(light), 1.0);
  }

  // Shade from the turned-over part of the leaf hanging above the page next to the fold. [overhang] is
  // how far p is from that part's free edge as if it lay flat on top; the inside of the roll uses the
  // same measure, so the page darkens continuously as it curls up under the edge.
  float overhangShade(float overhang, float r, constant CurlUniforms& u) {
      float k = 1.0 - clamp(overhang / (0.15 * u.maxRadius + 0.35 * r), 0.0, 1.0);
      return 1.0 - OverhangShadow * k * k;
  }

  // Distance along dir from q to where that line leaves the paper.
  float paperExit(float2 q, constant CurlUniforms& u) {
      float2 d = float2(
          abs(u.dir.x) < 0.0001 ? 0.0001 : u.dir.x,
          abs(u.dir.y) < 0.0001 ? 0.0001 : u.dir.y
      );
      float2 exits = max((u.paper.xy - q) / d, (u.paper.zw - q) / d);
      return min(exits.x, exits.y);
  }

  fragment half4 pageCurlFragment(float4 position [[position]],
      texture2d<half> sheetFront [[texture(0)]], texture2d<half> sheetBack [[texture(1)]],
      texture2d<half> revealed [[texture(2)]], texture2d<half> outside [[texture(3)]],
      constant CurlUniforms& u [[buffer(0)]]) {
      float2 p = position.xy * u.canvasPerTarget;
      if (!inRect(p, u.book)) {
          return outside.sample(pixelSampler, (p) * u.texturePerCanvas);
      }
      float r = max(u.radius, 0.5);
      float x = dot(p - u.origin, u.dir);
      float2 flap = p + u.dir * (PI * r - 2.0 * x);
      float overhang = overhangShade(rectDistance(flap, u.paper), r, u);

      if (x <= 0.0) {
          // Flat region: the folded-over flap lies on top where it reaches.
          if (inRect(flap, u.paper)) {
              return backFace(flap, 1.0, u, sheetFront, sheetBack);
          }
          half4 base = inRect(p, u.paper) ? sheetFront.sample(pixelSampler, (p) * u.texturePerCanvas) : outside.sample(pixelSampler, (p) * u.texturePerCanvas);
          return shaded(base, overhang);
      }

      if (x < r) {
          float t = x / r;
          float theta = asin(t);
          // Upper half of the roll: back face, darkening toward the silhouette, soft highlight.
          float2 upper = p + u.dir * ((PI - theta) * r - x);
          if (inRect(upper, u.paper)) {
              float light = 1.0 - 0.42 * pow(t, 2.4) + 0.07 * exp(-pow((t - 0.35) / 0.13, 2.0));
              return backFace(upper, light, u, sheetFront, sheetBack);
          }
          // Lower half: the front face curving up, turned from the light and under the free edge.
          float2 lower = p + u.dir * (theta * r - x);
          if (inRect(lower, u.paper)) {
              return shaded(sheetFront.sample(pixelSampler, (lower) * u.texturePerCanvas), (1.0 - 0.45 * pow(t, 1.6)) * overhang);
          }
      }

      // Uncovered: the roll on this line casts a shadow beyond its silhouette that grows as it rises.
      half4 base = inRect(p, u.paper) ? revealed.sample(pixelSampler, (p) * u.texturePerCanvas) : outside.sample(pixelSampler, (p) * u.texturePerCanvas);
      float2 fold = p - u.dir * x;
      float lifted = clamp(paperExit(fold, u), 0.0, PI * r);
      float height = r * (1.0 - cos(lifted / r));
      float silhouette = r * sin(min(lifted, 0.5 * PI * r) / r);
      float width = 0.25 * u.maxRadius + 0.6 * height;
      float presence = 1.0 - smoothstep(0.0, 0.5 * width, rectDistance(fold + u.dir * (0.5 * lifted), u.paper));
      float fade = 1.0 - clamp((x - silhouette) / width, 0.0, 1.0);
      float shadow = RollShadow * presence * smoothstep(0.0, r, height) * fade * fade;
      return shaded(base, 1.0 - shadow);
  }
  """
