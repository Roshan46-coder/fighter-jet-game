import * as THREE from 'three';
import { SEA_LEVEL, TERRAIN_SIZE } from './terrain';

export interface WaterSystem {
  mesh: THREE.Mesh;
  update: (
    time: number,
    sunDir: THREE.Vector3,
    fogColor: THREE.Color,
    skyColor: THREE.Color,
    jetPos: THREE.Vector3,
    jetSpeed: number,
  ) => void;
}

export function createWater(heightTexture: THREE.DataTexture): WaterSystem {
  const geo = new THREE.PlaneGeometry(42000, 42000, 180, 180);
  geo.rotateX(-Math.PI / 2);

  const mat = new THREE.ShaderMaterial({
    transparent: false,
    uniforms: {
      uTime: { value: 0 },
      uSunDir: { value: new THREE.Vector3(-0.9, 0.16, -0.4).normalize() },
      uSunColor: { value: new THREE.Color(0xffbe72) },
      uSkyColor: { value: new THREE.Color(0x6d93c8) },
      uFogColor: { value: new THREE.Color(0xdca072) },
      uFogDensity: { value: 0.000095 },
      uSeaLevel: { value: SEA_LEVEL },
      uTerrainSize: { value: TERRAIN_SIZE },
      uHeightMap: { value: heightTexture },
      uJetPos: { value: new THREE.Vector3(0, 1000, 0) },
      uJetWash: { value: 0 },
    },
    vertexShader: /* glsl */ `
      uniform float uTime;
      uniform vec3 uJetPos;
      uniform float uJetWash;
      varying vec3 vWorldPos;
      varying vec3 vWaveNormal;

      // Gerstner swell contribution returning displacement and partial normal slope
      vec3 gerstner(vec2 pos, vec2 dir, float steep, float wl, float speed, inout vec3 tangent, inout vec3 binormal) {
        float k = 6.2831853 / wl;
        float c = sqrt(9.8 / k) * speed;
        vec2 d = normalize(dir);
        float f = k * (dot(d, pos) - c * uTime);
        float a = steep / k;
        tangent += vec3(-d.x * d.x * (steep * sin(f)), d.x * (steep * cos(f)), -d.x * d.y * (steep * sin(f)));
        binormal += vec3(-d.x * d.y * (steep * sin(f)), d.y * (steep * cos(f)), -d.y * d.y * (steep * sin(f)));
        return vec3(d.x * (a * cos(f)), a * sin(f), d.y * (a * cos(f)));
      }

      void main() {
        vec4 wp = modelMatrix * vec4(position, 1.0);
        vec2 p = wp.xz;
        float dist = length(cameraPosition.xz - p);
        float atten = 1.0 - smoothstep(2500.0, 14000.0, dist);

        vec3 t = vec3(1.0, 0.0, 0.0);
        vec3 b = vec3(0.0, 0.0, 1.0);
        vec3 disp = vec3(0.0);

        disp += gerstner(p, vec2(0.8, 0.6), 0.14 * atten, 110.0, 1.0, t, b);
        disp += gerstner(p, vec2(-0.55, 0.83), 0.11 * atten, 68.0, 1.15, t, b);
        disp += gerstner(p, vec2(0.32, -0.94), 0.08 * atten, 41.0, 1.25, t, b);
        disp += gerstner(p, vec2(0.95, -0.31), 0.06 * atten, 24.0, 1.4, t, b);

        // Jet downwash ripple ring when flying low over water
        if (uJetWash > 0.01) {
          float jd = length(p - uJetPos.xz);
          float ring = exp(-jd * 0.014) * sin(jd * 0.35 - uTime * 16.0);
          disp.y += ring * uJetWash * 1.4;
        }

        wp.xyz += disp;
        vWorldPos = wp.xyz;
        vWaveNormal = normalize(cross(b, t));
        gl_Position = projectionMatrix * viewMatrix * wp;
      }
    `,
    fragmentShader: /* glsl */ `
      uniform float uTime;
      uniform vec3 uSunDir;
      uniform vec3 uSunColor;
      uniform vec3 uSkyColor;
      uniform vec3 uFogColor;
      uniform float uFogDensity;
      uniform float uSeaLevel;
      uniform float uTerrainSize;
      uniform sampler2D uHeightMap;
      uniform vec3 uJetPos;
      uniform float uJetWash;

      varying vec3 vWorldPos;
      varying vec3 vWaveNormal;

      float hash21(vec2 p) {
        p = fract(p * vec2(123.34, 456.21));
        p += dot(p, p + 45.32);
        return fract(p.x * p.y);
      }

      float noise(vec2 p) {
        vec2 i = floor(p);
        vec2 f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        float a = hash21(i);
        float b = hash21(i + vec2(1.0, 0.0));
        float c = hash21(i + vec2(0.0, 1.0));
        float d = hash21(i + vec2(1.0, 1.0));
        return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
      }

      float rippleHeight(vec2 p) {
        float h = noise(p * 0.14 + vec2(uTime * 0.45, -uTime * 0.25)) * 0.55;
        h += noise(p * 0.31 - vec2(uTime * 0.65, uTime * 0.38)) * 0.30;
        h += noise(p * 0.72 + vec2(uTime * 0.9, uTime * 0.52)) * 0.15;
        return h;
      }

      void main() {
        vec2 p = vWorldPos.xz;
        vec3 V = normalize(cameraPosition - vWorldPos);
        float dist = length(cameraPosition - vWorldPos);

        // Multi-scale animated capillary ripple normal
        float eps = 0.75;
        float h0 = rippleHeight(p);
        float hx = rippleHeight(p + vec2(eps, 0.0));
        float hz = rippleHeight(p + vec2(0.0, eps));
        float detailFade = 1.0 - smoothstep(1400.0, 12000.0, dist);
        vec3 ripN = normalize(vec3((h0 - hx) * 1.45, 1.0, (h0 - hz) * 1.45));
        vec3 N = normalize(mix(vWaveNormal, normalize(vWaveNormal + ripN * 0.65), detailFade * 0.75 + 0.2));

        // Sample terrain heightmap for depth absorption & breaking shoreline foam
        vec2 hUV = p / uTerrainSize + 0.5;
        float terrainH = -90.0;
        if (hUV.x >= 0.0 && hUV.x <= 1.0 && hUV.y >= 0.0 && hUV.y <= 1.0) {
          terrainH = texture2D(uHeightMap, hUV).r;
        }
        float depth = max(0.0, uSeaLevel - terrainH);

        // Color absorption: turquoise coastal shallows -> deep oceanic navy
        vec3 shallowColor = vec3(0.04, 0.34, 0.37);
        vec3 deepColor = vec3(0.015, 0.075, 0.145);
        vec3 waterCol = mix(shallowColor, deepColor, smoothstep(0.0, 28.0, depth));

        // Schlick Fresnel sky/horizon reflection
        float cosTheta = max(dot(N, V), 0.0);
        float fresnel = 0.025 + 0.975 * pow(1.0 - cosTheta, 4.6);

        vec3 R = reflect(-V, N);
        float skyGrad = clamp(R.y * 1.8, 0.0, 1.0);
        vec3 reflColor = mix(uFogColor * 0.95, uSkyColor * 0.95, pow(skyGrad, 0.55));
        float sunRefl = pow(max(dot(R, uSunDir), 0.0), 18.0);
        reflColor += uSunColor * sunRefl * 0.55;

        // Crisp sun glitter path (GGX-like tight + broad lobe)
        vec3 H = normalize(uSunDir + V);
        float NdotH = max(dot(N, H), 0.0);
        float specTight = pow(NdotH, 320.0) * 3.8;
        float specBroad = pow(NdotH, 28.0) * 0.25;

        // Subsurface wave-crest teal translucency toward the sun
        float backLight = pow(max(dot(V, -uSunDir + N * 0.65), 0.0), 3.0);
        vec3 sss = vec3(0.04, 0.32, 0.28) * backLight * 0.45;

        vec3 color = mix(waterCol + sss, reflColor, clamp(fresnel, 0.0, 0.94));
        color += uSunColor * (specTight + specBroad);

        // Shoreline breaking foam & jet downwash whitecaps
        float foamWave = sin(depth * 1.15 - uTime * 3.2 + h0 * 5.0) * 0.5 + 0.5;
        float shoreFoam = (1.0 - smoothstep(0.0, 7.5, depth)) * smoothstep(0.2, 0.85, foamWave + (1.0 - depth / 8.0) * 0.55);
        float whiteCap = smoothstep(0.76, 0.95, h0 + (vWorldPos.y - uSeaLevel) * 0.18) * 0.35;

        // Rooster-tail wake foam behind low-flying fighter jet
        float wakeFoam = 0.0;
        if (uJetWash > 0.01) {
          float jd = length(p - uJetPos.xz);
          wakeFoam = exp(-jd * 0.025) * uJetWash * smoothstep(0.2, 0.7, h0) * 1.35;
        }

        float foam = clamp(shoreFoam * 0.85 + whiteCap + wakeFoam, 0.0, 1.0);
        vec3 foamColor = mix(vec3(0.72, 0.82, 0.88), uSunColor * 1.15, 0.42);
        color = mix(color, foamColor, foam);

        // Aerial perspective fog matching terrain & sky
        float fogAmt = 1.0 - exp(-pow(dist * uFogDensity, 1.55));
        float sunGlow = pow(max(dot(-V, uSunDir), 0.0), 6.0);
        vec3 fogCol = mix(uFogColor, uSunColor * 1.1, sunGlow * 0.42);
        color = mix(color, fogCol, clamp(fogAmt, 0.0, 1.0));

        gl_FragColor = vec4(color, 1.0);
      }
    `,
  });

  const mesh = new THREE.Mesh(geo, mat);
  mesh.position.y = SEA_LEVEL;
  mesh.frustumCulled = false;

  const update = (
    time: number,
    sunDir: THREE.Vector3,
    fogColor: THREE.Color,
    skyColor: THREE.Color,
    jetPos: THREE.Vector3,
    jetSpeed: number,
  ) => {
    mat.uniforms.uTime.value = time;
    mat.uniforms.uSunDir.value.copy(sunDir);
    mat.uniforms.uFogColor.value.copy(fogColor);
    mat.uniforms.uSkyColor.value.copy(skyColor);
    const warm = Math.max(0.15, Math.min(1.0, sunDir.y * 3.0 + 0.35));
    mat.uniforms.uSunColor.value.setRGB(1.0, 0.62 + warm * 0.33, 0.38 + warm * 0.55);

    const altAboveWater = jetPos.y - SEA_LEVEL;
    const wash = altAboveWater > 0 && altAboveWater < 95 ? (1 - altAboveWater / 95) * Math.min(1, jetSpeed / 120) : 0;
    mat.uniforms.uJetPos.value.copy(jetPos);
    mat.uniforms.uJetWash.value = wash;
  };

  return { mesh, update };
}
