// Compile on the selected device so a Command Line Tools install can build the app.
let shaderSource = """
#include <metal_stdlib>
using namespace metal;
struct Camera { float4 screen, view; float2 pitch; float4 paint, core; };
struct Vertex { float4 p, n, color; };
struct Instance { float4 transform, pose; };
struct Out { float4 position [[position]]; float3 normal, local, localNormal, sunDirection; float4 color, illumination; float pulse; };
float2 turn(float2 p, float a) {
    float s=sin(a), c=cos(a);
    return float2(c*p.x-s*p.y,s*p.x+c*p.y);
}
float3 oriented(float3 v, Instance i) {
    v.xy=turn(v.xy,i.transform.w);
    v.yz=turn(v.yz,i.pose.x);
    v.xy=turn(v.xy,i.pose.y);
    return v;
}
float2 pitchView(float2 yz, float2 cs) {
    return float2(dot(yz,cs*float2(1,-1)), dot(yz,cs.yx));
}
float4 project(float3 world, constant Camera& c, float depthBias) {
    world.yz = pitchView(world.yz,c.pitch);
    float2 clip = (world.xy*c.view.z+c.view.xy)*float2(2,-2)/c.screen.xy;
    // Layer order never moves the simulation anchor on screen.
    return float4(clip,0.5-(world.z+depthBias)*0.0004,1);
}
constant float3 sunlight = float3(-0.52,-0.83,0.45);
constant float3 ambientLight = float3(.19,.25,.39);
vertex Out geometry(uint v [[vertex_id]], uint j [[instance_id]], constant Camera& c [[buffer(0)]],
                    device const Vertex* mesh [[buffer(1)]],device const Instance* instances [[buffer(2)]]) {
    Vertex a=mesh[v]; Instance i=instances[j];
    float3 p=oriented(a.p.xyz,i)*i.transform.z;
    Out o;
    p.xy += i.transform.xy;
    o.position = project(p,c,i.pose.w);
    o.illumination = float4(1.,1.,1.,a.p.w);
    if (c.pitch.y > 0.) {
        // Cool bounce from the hub and the outer light strip. Interpolate
        // per vertex so the deck doesn't need another full-screen pass.
        float radius = length(p.xy);
        float hub = saturate(1. - radius / 160.);
        float rim = saturate(1. - abs(radius - 386.) / 65.);
        float falloff = saturate(.5 - dot(p.xy,float2(.0009,.0013)));
        o.illumination.rgb = mix(float3(.39,.35,.57),float3(.92,.86,1.02),falloff)
                      + float3(.31,.14,.48)*(hub*hub + rim*rim);
    }
    if (c.view.w > 0.) {
        // Title close-up: violet light spills out of the reactor well,
        // with a warm bounce along the planet-facing edge of the hull.
        float radius = length(p.xy);
        float coreLight = saturate(1. - radius/32.);
        float sunrise = saturate(.24 + dot(p.xy,float2(-.009,.016)));
        float recess = saturate(.55 - .075*p.z);
        o.illumination.rgb = float3(.96,.99,1.08) - float3(.31,.29,.22)*recess
            + float3(.62,.27,1.05)*coreLight*coreLight
            + float3(.54,.22,.06)*sunrise*sunrise;
    }
    o.normal = oriented(a.n.xyz,i);
    o.normal.yz = pitchView(o.normal.yz,c.pitch);
    o.color = a.color*i.pose.z;
    // Vertex normal.w holds the Material.Tint role.
    if (a.n.w == 1.) o.color.rgb *= c.paint.rgb;
    if (a.n.w == 2.) o.color.rgb = c.core.rgb;
    // The fourth position component carries metalness without expanding
    // the vertex buffer. Broad sky reflections follow the machined rings.
    if (a.p.w > 0.) {
        float2 radial = p.xy * rsqrt(max(dot(p.xy,p.xy),1.));
        float brush = dot(radial,float2(.84,.543));
        float streak = pow(abs(brush),12.);
        float3 reflection = reflect(float3(0,0,-1),o.normal);
        float horizon = saturate(1. - abs(reflection.y + .28)*1.7);
        float edge = pow(1.-abs(o.normal.z),2.);
        float3 sky = float3(.18,.146,.25)*(streak+.6*horizon*horizon)
                   + float3(.13,.11,.19)*edge;
        // Warm grazing light from the planet, cold reflection on the shadow side.
        float dawn=saturate(dot(o.normal,float3(-.46,.84,.17)));
        float ice=saturate(dot(o.normal,float3(.91,-.38,.08)));
        sky+=float3(.92,.36,.095)*dawn*dawn*(.28+.72*edge)
            +float3(.06,.36,.58)*ice*ice*edge;
        o.color.rgb += sky*a.p.w;
    }
    float phase = c.core.w*2.4;
    if (a.n.w==2.) o.color.rgb = mix(o.color.rgb,float3(.77,.44,1.),.38);
    // Keep pulses confined to power tracks and the reactor.
    float wave = cos(phase-length(p.xy)*.051);
    o.pulse = a.color.a>.75 && i.transform.z==1. ? .94+.13*wave : 1.;
    o.local=a.p.xyz; o.localNormal=a.n.xyz;
    // Transform sunlight to the object's local acceleration structure.
    float3 key=normalize(sunlight);
    key.yz = pitchView(key.yz,c.pitch*float2(1,-1));
    key.xy=turn(key.xy,-i.pose.y);
    key.yz=turn(key.yz,-i.pose.x);
    key.xy=turn(key.xy,-i.transform.w);
    o.sunDirection=key;
    return o;
}
float4 shade(Out o, float shadow, float ao) {
    float3 n=normalize(o.normal), L=normalize(sunlight);
    float3 v=float3(0,0,1), h=normalize(L+v);
    float nv=max(.001,abs(n.z)), nl=saturate(dot(n,L)), nh=saturate(dot(n,h));
    float metalness=o.illumination.w;
    float3 base=saturate(o.color.rgb);
    // GGX distribution, Schlick Fresnel and Smith masking.
    float rough=mix(.57,.31,metalness);
    float alpha=rough*rough, a2=alpha*alpha;
    float d=nh*nh*(a2-1.)+1.;
    float distribution=a2/(3.141593*d*d);
    float k=(rough+1.)*(rough+1.)*.125;
    float visibility=.25/((nv*(1.-k)+k)*(nl*(1.-k)+k));
    float3 f0=mix(float3(.04),base,metalness);
    float3 fresnel=mix(f0,float3(1),pow(1.-saturate(dot(v,h)),5.));
    float3 diffuse=base*(1.-metalness)*(1.-fresnel);
    float3 key=float3(1.13,1.04,1.21)*nl*shadow;
    float3 fill=ambientLight+float3(.17,.12,.32)*saturate(n.x);
    float3 col=diffuse*(fill+key)+key*fresnel*distribution*visibility;
    float rim=pow(1.-nv,3.);
    float sky=pow(saturate(.98-abs(n.y+.72)*1.6),6.);
    col+=mix(f0,float3(1),rim)*(float3(.25,.22,.39)+float3(.65,.53,.94)*sky);
    float3 emission=o.color.rgb*o.color.a*o.pulse;
    if (metalness > 0.) {
        // Fine circular tooling marks fade out below pixel scale.
        float radius = length(o.local.xy);
        float detail = 1.-smoothstep(.26,1.1,fwidth(radius));
        float grain = sin(radius*4.5)*.035 + sin(radius*1.7)*.025;
        col *= 1.+metalness*detail*grain;
    }
    // Ground bounce and cavity darkening on recessed plate edges.
    float cavity = smoothstep(-10.,-4.,o.local.z);
    float deck = step(50.,length(o.local.xy));
    ao *= 1.-deck*(1.-cavity)*.42;
    col+=float3(.31,.11,.62)*exp(-length(o.local.xy)*.083)*step(2.,length(o.local));
    float3 lit = col * o.illumination.rgb * ao + emission;
    float peak=max(lit.r,max(lit.g,lit.b));
    if(peak>.82) lit*=(.82+.18*(1.-exp(-5.56*(peak-.82))))/peak;
    return float4(lit,1);
}
fragment float4 metalSurface(Out o [[stage_in]]) { return shade(o,1,1); }
#ifdef USE_RT
#include <metal_raytracing>
using namespace metal::raytracing;
fragment float4 tracedSurface(Out o [[stage_in]],
                              primitive_acceleration_structure scene [[buffer(1)]]) {
    intersector<triangle_data> tracer;
    tracer.assume_geometry_type(geometry_type::triangle);
    tracer.accept_any_intersection(true);
    float bias=length(o.local)>2. ? .018 : .004;
    float3 origin=o.local+normalize(o.localNormal)*bias;
    float shadow=0.1;
    if(dot(o.localNormal,o.sunDirection)>0.) {
        ray sun(origin,normalize(o.sunDirection),.01,148.);
        shadow=tracer.intersect(sun,scene).type==intersection_type::none ? 1.0 : 0.1;
    }
    ray ambient(origin,normalize(o.localNormal+float3(.24,.32,.15)),.01,6.);
    float ao=tracer.intersect(ambient,scene).type==intersection_type::none ? 1.0 : 0.64;
    return shade(o,shadow,ao);
}
#endif

struct Quad { float4 position [[position]]; float2 uv; };
vertex Quad full(uint i [[vertex_id]]) {
    float2 uv=float2((i<<1)&2,i&2);
    return {float4(uv*float2(2,-2)+float2(-1,1),.99,1),uv};
}
float hash(float2 p) {
    float3 p3=fract(p.xyx*float3(.1031,.1030,.0973));
    p3+=dot(p3,p3.yzx+33.33);
    return fract((p3.x+p3.y)*p3.z);
}
float noise(float2 p) {
    float2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+float2(1,0)),f.x),mix(hash(i+float2(0,1)),hash(i+1.),f.x),f.y);
}
float fbm(float2 p,int count) {
    float v=0.,a=.52;
    for(int i=0;i<count;i++){ v+=noise(p)*a; p=turn(p,.57)*2.07+13.48; a*=.51; }
    return v;
}
// The title's eclipse is baked into the sky. Work in units of screen
// height so the limb stays circular across window aspect ratios.
float3 eclipse(float3 sky,float2 p,float dust,float cloud,int steps) {
    float2 d=p+float2(.045,.055);
    float radius=length(d);
    float edge=radius-.323;
    if(edge>.34) return sky;
    float2 radial=d/max(radius,.0001);
    float facing=saturate(dot(radial,float2(-.72,-.694)));
    float3 fire=mix(float3(.53,.24,1.),float3(1.,.44,.105),smoothstep(.02,.94,facing));
    float3 night=float3(.008,.008,.031)+float3(.055,.039,.12)*dust*cloud;
    night+=float3(.09,.045,.21)*exp(-abs(edge)*19.);
    sky=mix(night,sky,smoothstep(-.001,.001,edge));

    // Stretch turbulence along the field lines. The offset stellar disc
    // exposes a thin arc of photosphere under the hot side of the corona.
    if(edge>-.09) {
        float plume=fbm(radial*12.+float2(edge*17.,dust),steps);
        float fine=noise(radial*186.+plume*6.);
        float gas=exp(-abs(edge)*mix(42.,9.,plume))*(.18+plume*plume*1.7);
        float outer=smoothstep(-.002,.006,edge);
        float disc=length(d+float2(.024,.023))-.305;
        float crescent=outer*(1.-smoothstep(-.002,.003,disc));
        sky+=fire*(.13+facing)*gas*(.46+.68*fine)*outer;
        sky+=mix(float3(1.,.48,.12),float3(1.,.96,.8),fine)*crescent*1.45;
        sky+=mix(fire,float3(1.,.91,.76),facing*.84)
            *(exp(-abs(edge)*275.)*1.76+exp(-abs(edge)*60.)*.57);
        // Curled prominences rise in pairs and return to the limb.
        float archHeight=.012+.067*plume*plume;
        float arc=edge-archHeight*(.5+.5*sin(radial.x*47.+plume*4.));
        sky+=fire*exp(-abs(arc)*420.)*outer*facing*plume*.78;
    }
    return sky;
}

fragment float4 cosmos(Quad in [[stage_in]],constant Camera& c [[buffer(0)]]) {
    float2 uv=in.uv;
    float aspect=c.screen.x/c.screen.y;
    float2 p=(uv-float2(.72,.5))*float2(aspect,1);

    int steps=c.screen.w>1.?8:(c.screen.w>0.?5:3);
    float2 q=p*3.2+21.3;
    float dust=fbm(q,steps);
    float cloud=fbm(q*1.4+dust*3.,steps);
    float density=exp(-abs(p.y+.52*p.x-.15+(dust-.5)*.74)*4.2);
    float3 sky=float3(.016,.012,.048)+float3(.032,.047,.095)*dust;
    float3 tint=mix(float3(.20,.16,.61),float3(.51,.18,.78),smoothstep(-.45,.55,p.x+p.y));
    sky+=tint*pow(cloud,2.)*density*2.25;
    sky+=float3(.52,.31,.85)*pow(max(0.,dust+cloud-.64),3.)*density;
    // Backlit dust lanes and a cool ion front along the galactic plane.
    float ridge=p.y+.52*p.x-.15+(dust-.5)*.74;
    float filament=abs(ridge+.095+(cloud-.5)*.21);
    sky+=float3(.045,.46,.58)*exp(-filament*14.)*smoothstep(.31,.75,cloud);
    sky*=1.-.55*exp(-abs(ridge-.045)*39.)*smoothstep(.32,.68,dust);
    sky+=float3(.52,.26,.14)*exp(-abs(ridge-.08)*65.)*cloud*cloud;
    for(int l=0;l<3;l++){
        float2 cell=p*(l==0 ? 52. : l==1 ? 123. : 235.);
        float2 id=floor(cell);
        float h=hash(id);
        float2 d=fract(cell)-float2(.19+.62*hash(id+7.),.19+.62*hash(id-9.));
        float r=length(d);
        float br=pow(h,16.)*(l==0 ? 1.4 : .68);
        float s=exp(-r*r*(l==0 ? 480. : 190.));
        if(l==0 && h>.991) s+=.34*exp(-r*6.)+.55*exp(-min(abs(d.x),abs(d.y))*80.-r*5.);
        sky+=mix(float3(.44,.71,1.),float3(1.,.85,.72),hash(id+15.))*br*s;
    }
    // A crescent moon with a cool rim and a warm terminator.
    float2 moon=p-float2(-.62,-.31);
    float mr=length(moon);
    sky+=float3(.13,.31,.67)*exp(-abs(mr-.081)*57.)*.38;
    if(mr<.081) {
        float2 xy=moon/.081;
        float3 normal=float3(xy,sqrt(max(0.,1.-dot(xy,xy))));
        float lit=saturate(dot(normal,normalize(float3(.82,.62,-.38))));
        float stone=fbm(xy*4.+19.,steps);
        sky=float3(.026,.029,.078)+float3(.85,.65,.62)*lit*(.38+.78*stone);
        sky+=float3(.24,.63,1.)*pow(1.-normal.z,4.)*(.16+lit);
    }
    if(c.view.w>0.) sky=eclipse(sky,p,dust,cloud,steps);
    float2 delta=p-float2(.52,1.55);
    float radius=1.32;
    float edge=length(delta)-radius;
    float light=exp(-abs(delta.x+.62)*2.3);
    if(edge<0.) {
        float z=sqrt(max(0.,radius*radius-dot(delta,delta)));
        float terrain=fbm(float2(delta.x,z)*7.+dust,steps);
        float3 ocean=mix(float3(.012,.03,.085),float3(.32,.27,.54),smoothstep(.38,.76,terrain));
        sky=ocean*(.09+light*exp(-z*3.)*2.);
        sky+=float3(1.,.6,.23)*smoothstep(.77,.94,noise(delta*490.))*smoothstep(.63,.84,terrain)*.78;
    }
    // Thin layers of air catch the sunrise above the night side.
    float sunrise=exp(-abs(delta.x+.62)*7.);
    sky+=float3(.03,.39,.65)*exp(-abs(edge-.009)*78.)*(.25+light);
    sky+=float3(1.,.37,.105)*sunrise*exp(-abs(edge)*46.);
    sky+=float3(.45,.34,1.)*(.22+light)*(exp(-abs(edge)*25.)*.65+exp(-abs(edge)*280.)*1.6);
    // Fine auroral folds above the inhabited limb, cached with the sky.
    float altitude=edge-.019-.006*sin(delta.x*29.+cloud*3.);
    float curtain=exp(-abs(altitude)*68.)*smoothstep(.24,.74,cloud);
    float rays=.52+.48*noise(float2(delta.x*380.,dust*3.));
    sky+=mix(float3(.04,.66,.53),float3(.21,.16,.72),smoothstep(0.,.038,altitude))*curtain*rays;
    float2 sun=p-float2(-.10,.38);
    sky+=float3(.76,.62,1.)*light*(.014/(.009+length(sun))+.54*exp(-abs(sun.y)*270.-abs(sun.x)*10.));

    return float4(sky,1);
}
fragment float4 backdrop(Quad in [[stage_in]],constant Camera& c [[buffer(0)]],texture2d<float> sky [[texture(0)]]) {
    constexpr sampler sampleSky(filter::linear);
    float dim=c.view.w>0. ? .22+.78*smoothstep(.18,.61,in.uv.x) : .43;
    return float4(sky.sample(sampleSky,in.uv).rgb*dim*c.screen.z,1);
}

struct Energy { float4 anchor, shape, color; };
struct Radiant { float4 position [[position]]; float4 color; float3 uv; };
vertex Radiant energy(uint i [[vertex_id]], uint j [[instance_id]], constant Camera& c [[buffer(0)]],
                      device const Energy* data [[buffer(1)]]) {
    float u=float(i/2)/16.;
    float side=float(i&1);
    Energy e=data[j];
    float3 p;
    if(e.shape.w>0.) {
        // Taper the rim inwards so it is visible from overhead as well.
        float angle=e.shape.x+(2.*u-1.)*e.shape.y;
        float r=e.anchor.z-side*e.shape.w*.29;
        p=float3(e.anchor.xy+r*float2(cos(angle),sin(angle)),side*e.shape.w);
        return {project(p,c,e.anchor.w),e.color,float3(u,side,e.shape.z)};
    }
    // A tube with both centreline endpoints on the simulation plane.
    float2 delta=e.shape.xy;
    float2 normal=float2(-delta.y,delta.x)*rsqrt(max(dot(delta,delta),.0001));
    // The rear of each beam has zero opacity. Start at the silhouette
    // tangent and sweep only the camera-facing half of the tube.
    float a=atan2(-normal.y*c.pitch.y,c.pitch.x)+u*3.14159265;
    float3 radial=float3(normal*cos(a),sin(a));
    p=float3(e.anchor.xy+side*delta,0.)+radial*e.anchor.z;
    float facing=dot(radial.yz,c.pitch.yx);
    return {project(p,c,e.anchor.w),e.color,float3(facing,side,-1.)};
}
fragment float4 radiance(Radiant in [[stage_in]]) {
    float3 q=in.uv;
    if(q.z<0.) {
        float hot=pow(saturate(q.x),4.);
        return float4(mix(in.color.rgb,float3(1),.86*hot),in.color.a*saturate(q.x*3.));
    }
    float edge=abs(q.y-.5)*2.;
    float seam=smoothstep(.93,1.,abs(2.*q.x-1.));
    float lip=smoothstep(.6,1.,edge);
    // Staggered energy cells light up on impact. Fade below pixel scale.
    float2 grid=q.xy*float2(16.,3.);
    float footprint=max(fwidth(grid.x),fwidth(grid.y));
    grid.x+=.5*fmod(floor(grid.y),2.);
    float2 cell=abs(fract(grid)-.5);
    float joint=1.-smoothstep(.025,.055+footprint,.5-max(cell.x,cell.y));
    float lattice=joint*(1.-smoothstep(.14,.55,footprint));
    float alpha=.15+.65*lip+.22*seam+.52*q.z+(.09+.32*q.z)*lattice;
    return float4(mix(in.color.rgb,float3(1),.23*lip+.47*q.z),in.color.a*saturate(alpha));
}

struct Sprite { float4 rect, color, style; };
struct Pixel { float4 position [[position]]; float2 uv; float4 color [[flat]]; float4 style [[flat]]; };
vertex Pixel sprites(uint i [[vertex_id]],uint j [[instance_id]],constant Camera& c [[buffer(0)]],
                     device const Sprite* data [[buffer(1)]]) {
    // Share the original diagonal across both triangles of each sprite.
    constexpr float2 corners[]={float2(1,-1),float2(1,1),float2(-1,-1),float2(-1,1)};
    Sprite s=data[j]; float2 uv=corners[i%4];
    if(s.style.y==5.) {
        // Inner/outer pairs on a 32-segment strip. Pad for chord error
        // (1-cos(pi/32)) and the analytic antialiasing fringe.
        float pad=min(.96,s.style.z+.006+1.5/(s.rect.z*c.view.z*c.pitch.x));
        float a=float(i/2)*(6.28318530718/32.);
        float edge=(i&1) ? pad : -pad;
        uv=float2(cos(a),sin(a))*(.96+edge);
    }
    if(s.style.y==14.) {
        float age=s.style.z;
        float seed=dot(s.rect.xy,float2(.017,.031));
        float angle=s.style.x*2.4+seed;
        float travel=s.rect.z*age*(1.+s.style.w*(1.1-age));
        float scatter=.66+.53*fract(sin(angle*13.1)*437.3);
        s.rect.xy+=turn(float2(travel*scatter,0),angle);
        s.rect.zw=float2(max(.8,travel*.13),s.rect.w);
        s.style.x=angle;
        s.style.y=4.;
        s.color.a*=1.-smoothstep(.38,1.,age);
    }
    float2 p=s.rect.xy+turn(uv*s.rect.zw,s.style.x);
    float z = s.style.y < 0. ? -3.6 : 0.;
    return {project(float3(p,z),c,0),uv,s.color,s.style};
}
fragment float4 ink(Pixel in [[stage_in]]) {
    float2 p=in.uv; float r=length(p);
    // Bloom is the largest translucent footprint in a fleet battle.
    // Outside the unit disc its smooth falloff is identically zero.
    if(in.style.y==1.) {
        if(r>=1.) return 0.;
        float a=(exp(-r*r*4.6)*.29+exp(-r*r*19.)*.47+exp(-r*r*88.)*.69)*(1.-smoothstep(.78,1.,r));
        float3 light=mix(in.color.rgb,float3(1),.38*exp(-r*r*54.));
        return float4(light,saturate(in.color.a*a));
    }
    float a=1., w=max(.0001,fwidth(r));
    if(in.style.y<0.) a=.52*(1.-smoothstep(.28,1.,r))+.48*(1.-smoothstep(.55,.77,r));
    else if(in.style.y==2. || in.style.y==5.) {
        a=1.-smoothstep(in.style.z,in.style.z+w,abs(r-.96));
        if(a==0.) return 0.;
        if(in.style.w>0. && abs(atan2(p.y,p.x))>in.style.w) a=0.;
        if(in.style.w<0. && fract(atan2(p.y,p.x)*(-in.style.w))>.55) a=0.;
    }
    else if(in.style.y==3.) a=1.-smoothstep(.97-w,.97,r);
    else if(in.style.y==4.) a=exp(-p.y*p.y*5.);
    else if(in.style.y==15.) {
        // Capital reactor: a luminous aperture, retaining collar and turbine.
        // The aperture opens with the ship's actual firing timer.
        float charge=saturate(in.style.z);
        float aperture=.19+.23*charge;
        float blade=cos(atan2(p.y,p.x)*in.style.w+r*5.);
        float vane=smoothstep(.08,.64,blade)*smoothstep(.45,.56,r)*(1.-smoothstep(.75,.83,r));
        float collar=1.-smoothstep(.019,.019+w,abs(r-.86));
        float iris=1.-smoothstep(.03,.03+w,abs(r-aperture-.065));
        float heart=1.-smoothstep(aperture-w,aperture+w,r);
        float3 chassis=mix(float3(.018,.031,.079),in.color.rgb,.21+.12*blade);
        float3 light=mix(in.color.rgb,float3(1.,.96,.84),.45+.55*charge);
        float3 surface=mix(chassis,in.color.rgb,vane*(.58+.36*charge)+collar*.85);
        surface+=light*(heart+iris*.7)+in.color.rgb*.26*exp(-r*r*4.);
        return float4(surface,in.color.a*(1.-smoothstep(.88,1.,r)));
    }
    else if(in.style.y==6. || in.style.y==16.) {
        // Advect two layers of flame from the impact centre into a cooling shell.
        if(r>=1.) return 0.;
        float age=in.style.z, seed=in.style.w;
        float2 q=p*(4.6-2.8*age)+seed;
        float f=noise(q+age*1.4)*.68+noise(q*3.2-age*2.5)*.32;
        float lobes=abs(p.x*p.y)*1.8;
        float radial=r+.43*(f-.5)-.09*lobes;
        float fireball=1.-smoothstep(.18,.62,radial-.17*age);
        float smokeFalloff=1.-smoothstep(.62,1.,r);
        float front=.18+.65*sqrt(age);
        float shell=exp(-abs(radial-front)*11.);
        float heat=saturate(1.6-1.7*radial-1.4*age+.6*f);
        float3 smoke=mix(float3(.067,.052,.081),in.color.rgb*.23,f);
        float pockets=smoothstep(.26,.67,f)*fireball;
        float3 flame=mix(in.color.rgb*float3(1,.42,.27),float3(1.,.9,.52),heat);
        float3 col=mix(smoke,flame,saturate(heat*2.+shell*.7));
        col+=float3(1.,.83,.69)*pow(heat,5.)*(.7+pockets);
        col+=in.color.rgb*(1.-age)*shell*.38;
        a=(1.-smoothstep(front-.14,front+.12,radial))*(.36+.64*heat)+shell*.56;
        // Thin luminous fragments separate from the pressure front as the
        // hot centre fades. Reuse the flame noise for the broken edges.
        float shock=1.-smoothstep(.012,.012+w*1.5,abs(radial-front));
        float fragments=shock*smoothstep(.42,.67,f)*(1.-age);
        col+=float3(1.,.73,.34)*fragments;
        a+=fragments*.48;
        if(in.style.y==16.) {
            float sector=atan2(p.y,p.x);
            float split=.5+.5*cos(sector*12.+seed+age*3.);
            float ray=split*split;
            ray*=ray;
            float flash=1.-smoothstep(.04,.32,age);
            float jets=ray*ray*exp(-r*2.6)*flash;
            float wave=exp(-abs(r-.76*sqrt(age))*67.)*(1.-age);
            float3 plasma=mix(float3(.21,.68,1.),float3(1.,.42,.72),f);
            col+=plasma*(wave+jets*2.)+float3(.73,.88,1.)*flash*fireball;
            a+=.63*wave+jets;
        }
        return float4(col,in.color.a*saturate(a+pockets*.34+age*f*.24)*smokeFalloff);
    }
    else if(in.style.y>=7.) {
        float x=.5+.5*p.x, y=p.y, age=in.style.z;
        float type=in.style.y, pulse=1.;
        // Keep the contact and hot centreline on saturated battlefields.
        bool detail=in.style.w>.5;
        float accent=0.;
        if(type==9. || type==10.) {
            float head=min(1.,age*1.65);
            float along=x-head;
            float hot=exp(-abs(along)*(along>0. ? 100. : 8.));
            pulse=.1+.9*hot;
            if(detail && type==9.) {
                // A spinning cutting edge on the disc's wake.
                accent=hot*exp(-abs(abs(y)-.58)*16.);
            } else {
                float tip=along*19.;
                accent=exp(-tip*tip-y*y*7.);
                y*=1.65-.7*hot;
            }
        } else if(detail && type==11.) {
            // Paired magnetic rails converge at the contact.
            float spread=.12+.38*sin(x*3.141593);
            float rail=abs(y)-spread;
            accent=exp(-rail*rail*96.)*(.36+.64*exp(-abs(x-age)*12.));
        } else if(detail && type==12.) {
            float crystal=abs(fract(x*9.-age*2.)-.5);
            accent=1.-smoothstep(.035,.14,abs(crystal+abs(y)*.7-.46));
            pulse=.52+.48*accent;
        } else if(type==13.) {
            // Supersonic exhaust with a narrow chain of shock diamonds.
            pulse=smoothstep(0.,.93,x);
            y*=1.8-.8*x;
            accent=pulse*saturate(.5+.5*cos(x*32.))*saturate(1.-y*y*12.);
        } else if(detail && type==7.) {
            float strand=y-.34*sin(x*32.-age*13.);
            accent=.58*exp(-strand*strand*55.);
        }
        float core=exp(-y*y*68.);
        float flare=exp(-y*y*5.)*.54;
        float3 hue=mix(in.color.rgb,float3(1),saturate(core*.87+accent*.38));
        return float4(hue,in.color.a*saturate(pulse*(core+flare)+accent*.64));
    }
    return float4(in.color.rgb,in.color.a*a);
}
"""
