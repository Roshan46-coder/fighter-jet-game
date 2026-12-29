import * as THREE from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/examples/jsm/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';

export interface PostPipeline {
  composer: EffectComposer;
  setSize: (w: number, h: number) => void;
  update: (
    time: number,
    camera: THREE.PerspectiveCamera,
    sunDir: THREE.Vector3,
    sunColor: THREE.Color,
    speedNorm: number,
    angRate: number,
    gLoad: number,
    mach: number,
  ) => void;
}

const CinematicShader = {
  uniforms: {
    tDiffuse: { value: null },
    uTime: { value: 0 },
    uSunScreenPos: { value: new THREE.Vector2(0.3, 0.6) },
    uSunVisibility: { value: 0.0 },
    uSunColor: { value: new THREE.Color(0xffcfa0) },
    uMotionBlur: { value: 0.0 },
    uChromatic: { value: 0.0 },
    uExposure: { value: 1.05 },
  },
  vertexShader: /* glsl */ `
    varying vec2 vUv;
    void main() {
      vUv = uv;
      gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
    }
  `,
  fragmentShader: /* glsl */ `
    uniform sampler2D tDiffuse;
    uniform float uTime;
    uniform vec2 uSunScreenPos;
    uniform float uSunVisibility;
    uniform vec3 uSunColor;
    uniform float uMotionBlur;
    uniform float uChromatic;
    uniform float uExposure;

    varying vec2 vUv;

    float hash(vec2 p) {
      return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
    }

    void main() {
      vec2 center = vec2(0.5);
      vec2 toCenter = vUv - center;
      float edgeDist = length(toCenter);

      // 1. Velocity / Radial Motion Blur (stronger toward screen edges at high speed / high roll)
      vec3 col = vec3(0.0);
      if (uMotionBlur > 0.002) {
        const int BLUR_SAMPLES = 7;
        float wSum = 0.0;
        for (int i = 0; i < BLUR_SAMPLES; i++) {
          float t = (float(i) / float(BLUR_SAMPLES - 1)) - 0.5;
          vec2 offset = toCenter * t * uMotionBlur * (0.35 + edgeDist * 1.45);
          vec2 uv = clamp(vUv + offset, 0.001, 0.999);
          float w = 1.0 - abs(t) * 0.65;
          col += texture2D(tDiffuse, uv).rgb * w;
          wSum += w;
        }
        col /= wSum;
      } else {
        col = texture2D(tDiffuse, vUv).rgb;
      }

      // 2. Subtle high-G / transonic chromatic aberration at screen edges
      if (uChromatic > 0.0005) {
        vec2 ca = toCenter * uChromatic * edgeDist * edgeDist;
        col.r = mix(col.r, texture2D(tDiffuse, clamp(vUv + ca, 0.001, 0.999)).r, 0.72);
        col.b = mix(col.b, texture2D(tDiffuse, clamp(vUv - ca, 0.001, 0.999)).b, 0.72);
      }

      // 3. Screen-Space Volumetric God-Rays (crepuscular sunlight scattering toward sun)
      if (uSunVisibility > 0.01) {
        const int RAY_SAMPLES = 22;
        vec2 delta = (vUv - uSunScreenPos) * (0.92 / float(RAY_SAMPLES));
        vec2 suv = vUv;
        float illum = 1.0;
        vec3 rays = vec3(0.0);
        for (int i = 0; i < RAY_SAMPLES; i++) {
          suv -= delta;
          vec2 cs = clamp(suv, 0.001, 0.999);
          vec3 s = texture2D(tDiffuse, cs).rgb;
          float lum = dot(s, vec3(0.2126, 0.7152, 0.0722));
          float bright = smoothstep(0.65, 2.2, lum);
          rays += s * bright * illum * 0.042;
          illum *= 0.94;
        }
        col += rays * uSunColor * uSunVisibility * 0.78;
      }

      // 4. Cinematic Color Grading: teal shadow split, warm golden highlights, S-curve contrast
      col *= uExposure;
      float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
      vec3 shadowTint = vec3(0.91, 0.98, 1.08);
      vec3 highlightTint = vec3(1.06, 1.01, 0.93);
      vec3 graded = col * mix(shadowTint, highlightTint, smoothstep(0.15, 0.85, luma));

      // Gentle contrast & restrained vibrance; pure highlights retain a photographic edge.
      graded = mix(vec3(luma), graded, 1.08);
      graded = max(vec3(0.0), graded);
      graded = pow(graded, vec3(0.98));
      graded = smoothstep(vec3(-0.025), vec3(1.025), graded);

      // Soft cinematic lens vignette
      float vig = smoothstep(1.05, 0.32, edgeDist * 1.12);
      graded *= mix(0.76, 1.0, vig);

      // Fine film grain to avoid banding in sunset gradients
      float grain = (hash(vUv * 1200.0 + fract(uTime) * 37.0) - 0.5) * 0.016;
      graded += grain;

      gl_FragColor = vec4(max(vec3(0.0), graded), 1.0);
    }
  `,
};

export function createPostPipeline(renderer: THREE.WebGLRenderer, scene: THREE.Scene, camera: THREE.PerspectiveCamera): PostPipeline {
  const width = innerWidth;
  const height = innerHeight;

  const rt = new THREE.WebGLRenderTarget(width, height, {
    type: THREE.HalfFloatType,
    samples: 4,
  });
  const composer = new EffectComposer(renderer, rt);
  composer.addPass(new RenderPass(scene, camera));

  const bloom = new UnrealBloomPass(new THREE.Vector2(width, height), 0.16, 0.42, 0.78);
  composer.addPass(bloom);

  const cinematic = new ShaderPass(CinematicShader);
  composer.addPass(cinematic);

  const output = new OutputPass();
  composer.addPass(output);

  const sunWorld = new THREE.Vector3();
  const sunNdc = new THREE.Vector3();

  const setSize = (w: number, h: number) => {
    composer.setSize(w, h);
    bloom.setSize(w, h);
  };

  const update = (
    time: number,
    cam: THREE.PerspectiveCamera,
    sunDir: THREE.Vector3,
    sunColor: THREE.Color,
    speedNorm: number,
    angRate: number,
    gLoad: number,
    mach: number,
  ) => {
    cinematic.uniforms.uTime.value = time;

    // Project sun direction far in front of camera into screen UV space
    sunWorld.copy(cam.position).addScaledVector(sunDir, 20000);
    sunNdc.copy(sunWorld).project(cam);
    const inFront = sunNdc.z < 1.0;
    const sx = sunNdc.x * 0.5 + 0.5;
    const sy = sunNdc.y * 0.5 + 0.5;
    cinematic.uniforms.uSunScreenPos.value.set(sx, sy);

    const edgeFade = inFront
      ? THREE.MathUtils.clamp(1.25 - Math.hypot(sx - 0.5, sy - 0.5) * 0.9, 0, 1)
      : 0;
    const elevFade = THREE.MathUtils.clamp((sunDir.y + 0.05) * 4.5, 0, 1);
    cinematic.uniforms.uSunVisibility.value = edgeFade * elevFade * 0.85;
    cinematic.uniforms.uSunColor.value.copy(sunColor);

    // Motion blur reacts to airspeed & angular turn rate
    const blurAmt = THREE.MathUtils.clamp(speedNorm * 0.022 + angRate * 0.028, 0, 0.065);
    cinematic.uniforms.uMotionBlur.value = blurAmt;

    // Subtle chromatic aberration near Mach 1 or under hard G pulls
    const transonic = Math.max(0, 1 - Math.abs(mach - 0.98) * 6.0);
    const gCA = Math.max(0, (Math.abs(gLoad) - 4.5) * 0.0022);
    cinematic.uniforms.uChromatic.value = Math.min(0.012, transonic * 0.006 + gCA);
  };

  return { composer, setSize, update };
}
