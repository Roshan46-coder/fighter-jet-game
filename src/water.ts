import * as THREE from 'three';
import { TERRAIN_SIZE } from './terrain';
import type { MissionDef } from './missions';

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
  dispose: () => void;
}

export function createWater(heightTexture: THREE.DataTexture, mission: MissionDef): WaterSystem {
  const geo = new THREE.PlaneGeometry(34000, 34000, 150, 150);
  geo.rotateX(-Math.PI / 2);

  const mat = new THREE.ShaderMaterial({
    uniforms: {
      uTime: { value: 0 },
      uSunDir: { value: mission.theme.sunDir.clone() },
      uSunColor: { value: new THREE.Color(mission.theme.sunColor) },
      uSkyColor: { value: new THREE.Color(mission.theme.skyColor) },
      uFogColor: { value: new THREE.Color(mission.theme.fogColor) },
      uFogDensity: { value: mission.theme.fogDensity },
      uSeaLevel: { value: mission.seaLevel },
      uShallowCol: { value: new THREE.Color(mission.waterShallow) },
      uDeepCol: { value: new THREE.Color(mission.waterDeep) },
      uTerrainSize: { value: TERRAIN_SIZE },
      uHeightMap: { value: heightTexture },
      uJetPos: { value: new THREE.Vector3(0, 1000, 0) },
      uJetWash: { value: 0 },
      uIsNight: { value: mission.id === 'skyline' ? 1 : 0 },
    },
    vertexShader: /* glsl */ `
      uniform float uTime;
      uniform vec3 uJetPos;
      uniform float uJetWash;
      varying vec3 vWorldPos;
      varying vec3 vWaveNormal;

      vec3 gerstner(vec2 pos, vec2 dir, float steep, float wl, float speed, inout vec3 t, inout vec3 b) {
        float k = 6.2831853 / wl;
        float c = sqrt(9.8 / k) * speed;
        vec2 d = normalize(dir);
        float f = k * (dot(d, pos) - c * uTime);
        float a = steep / k;
        t += vec3(-d.x * d.x * (steep * sin(f)), d.x * (steep * cos(f)), -d.x * d.y * (steep * sin(f)));
        b += vec3(-d.x * d.y * (steep * sin(f)), d.y * (steep * cos(f)), -d.y * d.y * (steep * sin(f)));
        return vec3(d.x * (a * cos(f)), a * sin(f), d.y * (a * cos(f)));
      }

      void main() {
        vec4 wp = modelMatrix * vec4(position, 1.0);
        vec2 p = wp.xz;
        float dist = length(cameraPosition.xz - p);
        float atten = 1.0 - smoothstep(2200.0, 11000.0, dist);
        vec3 t = vec3(1.0, 0.0, 0.0);
        vec3 b = vec3(0.0, 0.0, 1.0);
        vec3 disp = vec3(0.0);
        disp += gerstner(p, vec2(0.8, 0.6), 0.14 * atten, 110.0, 1.0, t, b);
        disp += gerstner(p, vec2(-0.55, 0.83), 0.10 * atten, 64.0, 1.15, t, b);
        disp += gerstner(p, vec2(0.32, -0.94), 0.07 * atten, 36.0, 1.3, t, b);

        if (uJetWash > 0.01) {
          float jd = length(p - uJetPos.xz);
          disp.y += exp(-jd * 0.015) * sin(jd * 0.35 - uTime * 16.0) * uJetWash * 1.4;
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
      uniform vec3 uShallowCol;
      uniform vec3 uDeepCol;
      uniform float uTerrainSize;
      uniform sampler2D uHeightMap;
      uniform vec3 uJetPos;
      uniform float uJetWash;
      uniform float uIsNight;
      varying vec3 vWorldPos;
      varying vec3 vWaveNormal;

      float hash21(vec2 p) {
        p = fract(p * vec2(123.34, 456.21));
        p += dot(p, p + 45.32);
        return fract(p.x * p.y);
      }
      float noise(vec2 p) {
        vec2 i = floor(p), f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
      }
      float ripple(vec2 p) {
        return noise(p * 0.14 + vec2(uTime * 0.45, -uTime * 0.25)) * 0.55
             + noise(p * 0.34 - vec2(uTime * 0.65, uTime * 0.35)) * 0.30
             + noise(p * 0.78 + vec2(uTime * 0.9, uTime * 0.5)) * 0.15;
      }

      void main() {
        vec2 p = vWorldPos.xz;
        vec3 V = normalize(cameraPosition - vWorldPos);
        float dist = length(cameraPosition - vWorldPos);
        float eps = 0.75;
        float h0 = ripple(p);
        vec3 ripN = normalize(vec3((h0 - ripple(p + vec2(eps, 0.0))) * 1.45, 1.0, (h0 - ripple(p + vec2(0.0, eps))) * 1.45));
        float fade = 1.0 - smoothstep(1200.0, 10000.0, dist);
        vec3 N = normalize(mix(vWaveNormal, normalize(vWaveNormal + ripN * 0.65), fade * 0.78 + 0.18));

        vec2 hUV = p / uTerrainSize + 0.5;
        float terrainH = -80.0;
        if (hUV.x >= 0.0 && hUV.x <= 1.0 && hUV.y >= 0.0 && hUV.y <= 1.0) {
          terrainH = texture2D(uHeightMap, hUV).r;
        }
        float depth = max(0.0, uSeaLevel - terrainH);
        vec3 waterCol = mix(uShallowCol, uDeepCol, smoothstep(0.0, 26.0, depth));

        // Night neon harbor shimmer reflections along shoreline in Midnight Skyline
        if (uIsNight > 0.5) {
          float nearCity = exp(-depth * 0.032) * smoothstep(-400.0, 1600.0, p.x);
          vec3 neon = mix(vec3(0.0, 0.9, 1.0), vec3(0.75, 0.25, 1.0), sin(p.z * 0.008 + uTime * 0.6) * 0.5 + 0.5);
          waterCol += neon * nearCity * (0.28 + h0 * 0.45);
        }

        float fresnel = 0.025 + 0.975 * pow(1.0 - max(dot(N, V), 0.0), 4.5);
        vec3 R = reflect(-V, N);
        vec3 reflCol = mix(uFogColor * 0.95, uSkyColor * 0.95, pow(clamp(R.y * 1.8, 0.0, 1.0), 0.55));
        vec3 H = normalize(uSunDir + V);
        float NdotH = max(dot(N, H), 0.0);
        float spec = pow(NdotH, 300.0) * 3.4 + pow(NdotH, 24.0) * 0.22;

        vec3 color = mix(waterCol, reflCol, clamp(fresnel, 0.0, 0.92)) + uSunColor * spec;

        float foamWave = sin(depth * 1.2 - uTime * 3.2 + h0 * 5.0) * 0.5 + 0.5;
        float shoreFoam = (1.0 - smoothstep(0.0, 7.0, depth)) * smoothstep(0.25, 0.85, foamWave + (1.0 - depth / 8.0) * 0.5);
        float wakeFoam = 0.0;
        if (uJetWash > 0.01) {
          wakeFoam = exp(-length(p - uJetPos.xz) * 0.026) * uJetWash * smoothstep(0.2, 0.7, h0) * 1.35;
        }
        vec3 foamCol = uIsNight > 0.5 ? vec3(0.25, 0.62, 0.85) : mix(vec3(0.75, 0.85, 0.92), uSunColor, 0.35);
        color = mix(color, foamCol, clamp(shoreFoam * 0.8 + wakeFoam, 0.0, 1.0));

        float fogAmt = 1.0 - exp(-pow(dist * uFogDensity, 1.5));
        color = mix(color, uFogColor, clamp(fogAmt, 0.0, 1.0));
        gl_FragColor = vec4(color, 1.0);
      }
    `,
  });

  const mesh = new THREE.Mesh(geo, mat);
  mesh.position.y = mission.seaLevel;
  mesh.visible = mission.hasWater;
  mesh.frustumCulled = false;

  const update = (
    time: number,
    sunDir: THREE.Vector3,
    fogColor: THREE.Color,
    skyColor: THREE.Color,
    jetPos: THREE.Vector3,
    jetSpeed: number,
  ) => {
    if (!mission.hasWater) return;
    mat.uniforms.uTime.value = time;
    mat.uniforms.uSunDir.value.copy(sunDir);
    mat.uniforms.uFogColor.value.copy(fogColor);
    mat.uniforms.uSkyColor.value.copy(skyColor);
    const alt = jetPos.y - mission.seaLevel;
    const wash = alt > 0 && alt < 95 ? (1 - alt / 95) * Math.min(1, jetSpeed / 120) : 0;
    mat.uniforms.uJetPos.value.copy(jetPos);
    mat.uniforms.uJetWash.value = wash;
  };

  const dispose = () => {
    geo.dispose();
    mat.dispose();
  };

  return { mesh, update, dispose };
}
