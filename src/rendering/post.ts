import { Filter, GlProgram, Sprite, Texture, UniformGroup, defaultFilterVert } from 'pixi.js';
import type { Container, FilterOptions, Graphics } from 'pixi.js';
import type { Point } from '../core/geometry';
import type { Settings } from '../persistence/storage';

const FRAGMENT_HEADER = `#version 300 es
precision highp float;
in vec2 vTextureCoord;
out vec4 outColor;
uniform vec4 uInputSize;
uniform vec4 uOutputFrame;
`;

const NEBULA = `${FRAGMENT_HEADER}
uniform float uTime;
uniform float uStage;
float hash(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * .1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}
float fog(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f*f*(3. - 2.*f);
  return mix(mix(hash(i), hash(i + vec2(1.,0.)),f.x),
             mix(hash(i + vec2(0.,1.)), hash(i + vec2(1.)),f.x),f.y);
}
void main() {
  vec2 uv = vTextureCoord * uInputSize.xy / max(vec2(1.),uOutputFrame.zw);
  vec2 p = uv * vec2(4.8, 3.2) + vec2(uTime*.016,-uTime*.011);
  float cloud = fog(p)*.58 + fog(p*2.07)*.27 + fog(p*4.09)*.15;
  float belt = exp(-3.6*abs(uv.y - (.82 - uv.x*.55 + fog(p*.44)*.18)));
  float density = smoothstep(.37,.85,cloud) * belt * .22;
  vec3 cool = mix(vec3(.37,.13,.68), vec3(.1,.49,.59), sin(uStage*1.8)*.5+.5);
  outColor = vec4(cool*density, density);
}`;

const BLOOM = `${FRAGMENT_HEADER}
uniform sampler2D uTexture;
void main() {
  vec2 d = uInputSize.zw * 9.;
  vec4 c = texture(uTexture,vTextureCoord)*.18;
  c += texture(uTexture,vTextureCoord+d*vec2(1.,0.))*.14;
  c += texture(uTexture,vTextureCoord+d*vec2(-1.,0.))*.14;
  c += texture(uTexture,vTextureCoord+d*vec2(0.,1.))*.14;
  c += texture(uTexture,vTextureCoord+d*vec2(0.,-1.))*.14;
  c += texture(uTexture,vTextureCoord+d*vec2(1.,1.))*.065;
  c += texture(uTexture,vTextureCoord+d*vec2(1.,-1.))*.065;
  c += texture(uTexture,vTextureCoord+d*vec2(-1.,1.))*.065;
  c += texture(uTexture,vTextureCoord+d*vec2(-1.,-1.))*.065;
  outColor = c;
}`;

const DISTORTION = `${FRAGMENT_HEADER}
uniform sampler2D uBackTexture;
uniform float uAge;
uniform float uStrength;
uniform float uMode;
void main() {
  vec2 extent = uOutputFrame.zw * uInputSize.zw;
  vec2 p = vTextureCoord / max(extent, vec2(.001)) * 2. - 1.;
  float radius = length(p);
  vec2 dir = p / max(.005,radius);
  float edge = 1. - smoothstep(.55,.99,radius);
  float ring = exp(-19.*abs(radius - (.15 + fract(uAge * .76)*.75)));
  float lens = exp(-7.*radius) - .42*exp(-21.*abs(radius-.23));
  float bend = mix(ring * sin(radius*35.-uAge*13.), lens, uMode) * edge * uStrength;
  vec2 shift = dir * bend * extent * .17;
  vec2 uv = clamp(vTextureCoord + shift, vec2(.001), max(vec2(.001),extent - .001));
  vec2 fringe = dir * extent * .014 * edge * uStrength;
  vec3 rgb = texture(uBackTexture,uv).rgb;
  rgb.r = texture(uBackTexture,clamp(uv+fringe,vec2(0.),extent)).r;
  rgb.b = texture(uBackTexture,clamp(uv-fringe,vec2(0.),extent)).b;
  float emission = mix(ring,exp(-56.*abs(radius-.25)),uMode) * edge * uStrength * .18;
  rgb += mix(vec3(.23,.83,1.),vec3(.8,.39,1.),uMode)*emission;
  outColor = vec4(rgb,1.);
}`;

function validate(gl: WebGL2RenderingContext, source: GlProgram): void {
  const shaders: WebGLShader[] = [];
  const program = gl.createProgram();
  if (!program) throw new Error('WebGL could not allocate a shader program');
  try {
    for (const [type, text] of [[gl.VERTEX_SHADER, source.vertex], [gl.FRAGMENT_SHADER, source.fragment]] as const) {
      if (!text) throw new Error('Incomplete WebGL shader source');
      const shader = gl.createShader(type);
      if (!shader) throw new Error('WebGL could not allocate a shader');
      shaders.push(shader);
      gl.shaderSource(shader, text);
      gl.compileShader(shader);
      if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(shader) ?? 'Shader compile failed');
      gl.attachShader(program, shader);
    }
    gl.linkProgram(program);
    if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program) ?? 'Shader link failed');
  } finally {
    gl.deleteProgram(program);
    for (const shader of shaders) gl.deleteShader(shader);
  }
}

export interface Distortion extends Point { radius: number; age: number; strength: number; mode: number }

export class PostEffects {
  readonly nebula = new Sprite(Texture.WHITE);
  readonly distortion = new Sprite(Texture.WHITE);
  private readonly uniforms = new UniformGroup({ uTime: { value: 0, type: 'f32' }, uStage: { value: 0, type: 'f32' } });
  private readonly lens = new UniformGroup({ uAge: { value: 0, type: 'f32' }, uStrength: { value: 0, type: 'f32' }, uMode: { value: 0, type: 'f32' } });
  private filters: Filter[] = [];
  private programs: GlProgram[] = [];
  private available = false;
  private warned = false;

  constructor(gl: WebGL2RenderingContext | null, stage: Container, world: Container, private readonly glow: Graphics) {
    this.nebula.visible = false;
    this.distortion.visible = false;
    this.distortion.anchor.set(0.5);
    stage.addChildAt(this.nebula, Math.max(0, stage.getChildIndex(world) - 1));
    stage.addChild(this.distortion);
    if (!gl) return;
    try {
      const create = (name: string, fragment: string, options: FilterOptions, group?: UniformGroup): Filter => {
        const program = new GlProgram({ vertex: defaultFilterVert, fragment, name });
        this.programs.push(program);
        validate(gl, program);
        const filter = new Filter({ ...options, glProgram: program, resources: group ? { effectUniforms: group } : {} });
        this.filters.push(filter);
        return filter;
      };
      this.nebula.filters = [create('voidward-nebula', NEBULA, { resolution: 0.5, blendMode: 'add' }, this.uniforms)];
      this.glow.filters = [create('voidward-bloom', BLOOM, { resolution: 0.5, padding: 20, blendMode: 'add' })];
      this.distortion.filters = [create('voidward-distortion', DISTORTION, { resolution: 1, blendRequired: true }, this.lens)];
      this.available = true;
    } catch (error) { this.fallback(error); }
  }

  get needsBackBuffer(): boolean { return this.distortion.visible; }
  get enabled(): boolean { return this.available; }

  update(width: number, height: number, time: number, stage: number, settings: Settings, effect: Distortion | null): void {
    this.nebula.visible = this.available && settings.preset !== 'Low' && settings.nebula;
    this.glow.visible = this.available && settings.bloom && (settings.preset === 'High' || settings.preset === 'Ultra') && this.glow.context.instructions.length > 0;
    this.distortion.visible = this.available && settings.distortion && !settings.reducedMotion && effect !== null
      && (settings.preset === 'High' || settings.preset === 'Ultra');
    if (this.nebula.visible) {
      this.nebula.width = width;
      this.nebula.height = height;
      this.uniforms.uniforms.uTime = time;
      this.uniforms.uniforms.uStage = stage;
    }
    if (this.distortion.visible && effect) {
      this.distortion.position.set(effect.x, effect.y);
      this.distortion.width = this.distortion.height = effect.radius * 2;
      this.lens.uniforms.uAge = effect.age;
      this.lens.uniforms.uStrength = effect.strength;
      this.lens.uniforms.uMode = effect.mode;
    }
  }

  fallback(error: unknown): void {
    if (!this.warned) { console.warn('VOIDWARD shader effects are unavailable. Using standard rendering.', error); this.warned = true; }
    this.available = false;
    this.nebula.filters = null;
    this.distortion.filters = null;
    this.glow.filters = null;
    this.nebula.visible = this.distortion.visible = this.glow.visible = false;
  }

  destroy(): void {
    this.nebula.filters = null; this.distortion.filters = null; this.glow.filters = null;
    this.nebula.destroy(); this.distortion.destroy();
    this.filters.forEach((filter) => filter.destroy());
    this.programs.forEach((program) => program.destroy());
    this.filters = []; this.programs = [];
  }
}
