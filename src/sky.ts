import * as THREE from 'three';

export interface SkySystem {
  dome: THREE.Mesh;
  cloudLayer: THREE.Group;
  update: (time: number, sunDir: THREE.Vector3, fogColor: THREE.Color, skyColor: THREE.Color, cameraPos: THREE.Vector3) => void;
}

export function createSky(): SkySystem {
  const skyGeo = new THREE.SphereGeometry(28000, 48, 32);
  const skyMat = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    uniforms: {
      uTime: { value: 0 },
      uSunDir: { value: new THREE.Vector3(-0.9, 0.16, -0.4).normalize() },
      uHorizonColor: { value: new THREE.Color(0xe6a16e) },
      uZenithColor: { value: new THREE.Color(0x1f477d) },
      uSunColor: { value: new THREE.Color(0xffdca0) },
    },
    vertexShader: /* glsl */ `
      varying vec3 vDir;
      void main() {
        vDir = normalize(position);
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      uniform float uTime;
      uniform vec3 uSunDir;
      uniform vec3 uHorizonColor;
      uniform vec3 uZenithColor;
      uniform vec3 uSunColor;
      varying vec3 vDir;

      float hash21(vec2 p) {
        p = fract(p * vec2(127.1, 311.7));
        p += dot(p, p + 34.5);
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

      float fbm(vec2 p) {
        float s = 0.0;
        float a = 0.52;
        mat2 rot = mat2(0.8, 0.6, -0.6, 0.8);
        for (int i = 0; i < 5; i++) {
          s += a * noise(p);
          p = rot * p * 2.04;
          a *= 0.5;
        }
        return s;
      }

      void main() {
        vec3 d = normalize(vDir);
        float elev = clamp(d.y, 0.0, 1.0);

        // Rayleigh-like zenith-to-horizon gradient
        vec3 col = mix(uHorizonColor, uZenithColor, pow(elev, 0.48));

        // Warm low-horizon Mie atmospheric scattering band
        float mu = max(dot(d, uSunDir), 0.0);
        float horizonBand = exp(-abs(d.y) * 5.2);
        col = mix(col, mix(uHorizonColor, uSunColor, 0.55), horizonBand * 0.48);

        // Forward Mie sun glow & crisp glowing solar disc (HDR for bloom & god-rays)
        float mie = pow(mu, 10.0) * 0.55 + pow(mu, 140.0) * 1.4;
        float sunDisc = smoothstep(0.9990, 0.99965, mu) * 14.0;
        col += uSunColor * (mie + sunDisc);

        // Subtle volumetric high-altitude cloud deck with silver-lining scattering
        if (d.y > 0.02) {
          vec2 uv = d.xz / (d.y + 0.16) * 1.45;
          uv += vec2(uTime * 0.0085, uTime * 0.0032);
          float c1 = fbm(uv);
          float c2 = fbm(uv * 2.1 - vec2(uTime * 0.005, 0.0));
          float density = smoothstep(0.45, 0.82, c1 * 0.78 + c2 * 0.28);

          // Sample sunward offset for directional self-shadowing (volumetric look)
          vec2 sunStep = uSunDir.xz * 0.09;
          float cLit = fbm(uv + sunStep);
          float light = clamp(1.0 - (cLit - c1) * 2.6, 0.22, 1.0);

          vec3 cloudShadow = mix(uZenithColor * 0.55, uHorizonColor * 0.72, 0.5);
          vec3 cloudLit = mix(vec3(0.98, 0.96, 0.94), uSunColor * 1.25, 0.55);
          float silverLining = pow(mu, 6.0) * (1.0 - density * 0.65) * 0.9;
          vec3 cloudCol = mix(cloudShadow, cloudLit, light) + uSunColor * silverLining;

          float horizonFade = smoothstep(0.02, 0.18, d.y);
          col = mix(col, cloudCol, density * horizonFade * 0.82);
        }

        // Subtle below-horizon bounce so reflections never clip black
        if (d.y < 0.0) {
          col = mix(uHorizonColor * 0.72, vec3(0.08, 0.12, 0.18), clamp(-d.y * 3.0, 0.0, 1.0));
        }

        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });

  const dome = new THREE.Mesh(skyGeo, skyMat);
  dome.frustumCulled = false;

  // Ray-marched cloud volumes add depth, soft edges, and self-shadowing.
  const cloudLayer = new THREE.Group();
  const noiseSize = 128;
  const noiseData = new Uint8Array(noiseSize * noiseSize * 4);
  for (let y = 0; y < noiseSize; y++) {
    for (let x = 0; x < noiseSize; x++) {
      const u = (x / noiseSize) * Math.PI * 2;
      const v = (y / noiseSize) * Math.PI * 2;
      const value =
        0.5 +
        Math.sin(2 * u + v) * 0.16 +
        Math.sin(5 * u - 3 * v) * 0.11 +
        Math.sin(11 * u + 7 * v) * 0.055 +
        Math.sin(19 * u - 13 * v) * 0.025;
      const i = (y * noiseSize + x) * 4;
      const channel = Math.round(THREE.MathUtils.clamp(value, 0, 1) * 255);
      noiseData[i] = noiseData[i + 1] = noiseData[i + 2] = channel;
      noiseData[i + 3] = 255;
    }
  }
  const noiseTexture = new THREE.DataTexture(noiseData, noiseSize, noiseSize, THREE.RGBAFormat);
  noiseTexture.wrapS = noiseTexture.wrapT = THREE.RepeatWrapping;
  noiseTexture.minFilter = noiseTexture.magFilter = THREE.LinearFilter;
  noiseTexture.needsUpdate = true;

  const cloudMat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.BackSide,
    uniforms: {
      uTime: { value: 0 },
      uNoise: { value: noiseTexture },
      uSunDir: { value: new THREE.Vector3(-0.9, 0.2, -0.3).normalize() },
      uCloudBase: { value: new THREE.Color(0xe4e9ef) },
      uSunColor: { value: new THREE.Color(0xffdca0) },
    },
    vertexShader: /* glsl */ `
      varying vec3 vLocalPos;
      varying vec3 vLocalCamera;
      void main() {
        vLocalPos = position;
        vLocalCamera = (inverse(modelMatrix) * vec4(cameraPosition, 1.0)).xyz;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      uniform float uTime;
      uniform sampler2D uNoise;
      uniform vec3 uSunDir;
      uniform vec3 uCloudBase;
      uniform vec3 uSunColor;
      varying vec3 vLocalPos;
      varying vec3 vLocalCamera;

      float sampleNoise(vec2 uv) {
        return texture2D(uNoise, uv).r;
      }

      void main() {
        vec3 rayDir = normalize(vLocalPos - vLocalCamera);
        vec3 invRay = 1.0 / rayDir;
        vec3 t0 = (-0.5 - vLocalCamera) * invRay;
        vec3 t1 = (0.5 - vLocalCamera) * invRay;
        vec3 tNear = min(t0, t1);
        vec3 tFar = max(t0, t1);
        float rayStart = max(max(tNear.x, tNear.y), max(tNear.z, 0.0));
        float rayEnd = min(min(tFar.x, tFar.y), tFar.z);
        if (rayEnd <= rayStart) discard;

        float stepSize = (rayEnd - rayStart) / 18.0;
        vec2 wind = vec2(uTime * 0.0025, uTime * 0.0011);
        vec3 accumulatedColor = vec3(0.0);
        float accumulatedAlpha = 0.0;

        for (int i = 0; i < 18; i++) {
          float distanceAlongRay = rayStart + (float(i) + 0.5) * stepSize;
          if (distanceAlongRay > rayEnd || accumulatedAlpha > 0.96) break;

          vec3 p = vLocalCamera + rayDir * distanceAlongRay;
          float radial = length(p * vec3(1.0, 1.28, 1.0));
          float envelope = 1.0 - smoothstep(0.34, 0.52, radial);
          vec2 uvA = p.xz * vec2(4.5, 3.8) + wind;
          vec2 uvB = p.xy * 3.7 + p.z * 1.4 - wind.yx * 0.8;
          vec2 uvC = p.yz * 6.1 - wind * 1.3;
          float n = sampleNoise(uvA) * 0.52 + sampleNoise(uvB) * 0.31 + sampleNoise(uvC) * 0.17;
          float density = smoothstep(0.43, 0.69, n + envelope * 0.48) * envelope;

          if (density > 0.01) {
            float shadowNoise = sampleNoise((p.xz + uSunDir.xz * 0.12) * 3.4 + wind);
            float lighting = clamp(0.67 + (n - shadowNoise) * 0.9 + max(dot(normalize(p * vec3(1.0, 1.28, 1.0) + 0.001), uSunDir), 0.0) * 0.35, 0.24, 1.1);
            vec3 cloudColor = uCloudBase * mix(0.55, 1.3, lighting);
            cloudColor += uSunColor * pow(max(dot(rayDir, uSunDir), 0.0), 5.0) * 0.14;
            float sampleAlpha = 1.0 - exp(-density * stepSize * 9.0);
            accumulatedColor += (1.0 - accumulatedAlpha) * cloudColor * sampleAlpha;
            accumulatedAlpha += (1.0 - accumulatedAlpha) * sampleAlpha;
          }
        }

        if (accumulatedAlpha < 0.015) discard;
        gl_FragColor = vec4(accumulatedColor / accumulatedAlpha, accumulatedAlpha);
      }
    `,
  });

  const cloudRng = (s: number) => {
    const x = Math.sin(s * 91.3 + 17.7) * 43758.5453;
    return x - Math.floor(x);
  };
  const cloudGeometry = new THREE.BoxGeometry(1, 1, 1);
  for (let i = 0; i < 24; i++) {
    const ang = cloudRng(i * 3.1) * Math.PI * 2;
    const rad = 900 + cloudRng(i * 7.3) * 9700;
    const cloud = new THREE.Mesh(cloudGeometry, cloudMat);
    cloud.position.set(
      Math.cos(ang) * rad + (cloudRng(i * 23) - 0.5) * 800,
      900 + cloudRng(i * 11.7) * 1400,
      Math.sin(ang) * rad - 1600 + (cloudRng(i * 31) - 0.5) * 800,
    );
    cloud.scale.set(
      1500 + cloudRng(i * 19) * 1700,
      520 + cloudRng(i * 17) * 520,
      1400 + cloudRng(i * 13.3) * 1800,
    );
    cloudLayer.add(cloud);
  }

  const sunColor = new THREE.Color();
  const cloudWhite = new THREE.Color(0xffffff);
  const update = (
    time: number,
    sunDir: THREE.Vector3,
    fogColor: THREE.Color,
    skyColor: THREE.Color,
    cameraPos: THREE.Vector3,
  ) => {
    dome.position.copy(cameraPos);
    skyMat.uniforms.uTime.value = time;
    skyMat.uniforms.uSunDir.value.copy(sunDir);
    skyMat.uniforms.uHorizonColor.value.copy(fogColor);
    skyMat.uniforms.uZenithColor.value.copy(skyColor);
    const warm = Math.max(0.15, Math.min(1.0, sunDir.y * 3.0 + 0.35));
    sunColor.setRGB(1.0, 0.72 + warm * 0.25, 0.45 + warm * 0.5);
    skyMat.uniforms.uSunColor.value.copy(sunColor);
    cloudMat.uniforms.uTime.value = time;
    cloudMat.uniforms.uSunDir.value.copy(sunDir);
    cloudMat.uniforms.uSunColor.value.copy(sunColor);
    cloudMat.uniforms.uCloudBase.value.copy(fogColor).lerp(cloudWhite, 0.72);
    cloudLayer.position.x = Math.sin(time * 0.008) * 180;
  };

  return { dome, cloudLayer, update };
}
