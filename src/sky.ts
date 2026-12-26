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

  // Soft 3D volumetric cloud puffs drifting around the mountains at flight altitude (~1200-2100m)
  const cloudLayer = new THREE.Group();
  const puffCanvas = document.createElement('canvas');
  puffCanvas.width = puffCanvas.height = 128;
  const ctx = puffCanvas.getContext('2d')!;
  const grad = ctx.createRadialGradient(64, 64, 0, 64, 64, 64);
  grad.addColorStop(0.0, 'rgba(255,248,238,0.38)');
  grad.addColorStop(0.45, 'rgba(245,236,228,0.16)');
  grad.addColorStop(1.0, 'rgba(245,236,228,0.0)');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 128, 128);
  const puffTex = new THREE.CanvasTexture(puffCanvas);
  puffTex.colorSpace = THREE.SRGBColorSpace;

  const cloudMat = new THREE.SpriteMaterial({
    map: puffTex,
    transparent: true,
    depthWrite: false,
    opacity: 0.42,
    color: 0xffe4cc,
  });

  const cloudRng = (s: number) => {
    const x = Math.sin(s * 91.3 + 17.7) * 43758.5453;
    return x - Math.floor(x);
  };
  for (let i = 0; i < 48; i++) {
    const ang = cloudRng(i * 3.1) * Math.PI * 2;
    const rad = 1800 + cloudRng(i * 7.3) * 9500;
    const alt = 1150 + cloudRng(i * 11.7) * 1100;
    const clusterSize = 3 + Math.floor(cloudRng(i * 13.3) * 3);
    for (let j = 0; j < clusterSize; j++) {
      const s = new THREE.Sprite(cloudMat);
      s.position.set(
        Math.cos(ang) * rad + (cloudRng(i * 23 + j * 5) - 0.5) * 900,
        alt + (cloudRng(i * 29 + j * 3) - 0.5) * 140,
        Math.sin(ang) * rad + (cloudRng(i * 31 + j * 9) - 0.5) * 900 - 1600,
      );
      const sx = 950 + cloudRng(i * 19 + j * 7) * 1100;
      const sy = 260 + cloudRng(i * 17 + j * 11) * 260;
      s.scale.set(sx, sy, 1);
      cloudLayer.add(s);
    }
  }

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
    skyMat.uniforms.uSunColor.value.setRGB(1.0, 0.72 + warm * 0.25, 0.45 + warm * 0.5);
    cloudMat.color.copy(fogColor).lerp(new THREE.Color(0xffffff), 0.45);
    cloudLayer.position.x = Math.sin(time * 0.008) * 180;
  };

  return { dome, cloudLayer, update };
}
