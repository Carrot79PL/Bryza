#include <metal_stdlib>
using namespace metal;
// Bryza – kolory liczone wprost w przestrzeni ekranu (styl malowanego anime)
struct Vtx{packed_float3 p; packed_float3 n; packed_float4 c; packed_float2 uv;};
struct SVtx{packed_float3 p; packed_float3 n; packed_float4 c; packed_float4 b; packed_float4 w;};
struct Inst{float4 ps; float4 rt;};            // pozycja+skala ; obrót, odcień, faza, skala listków
struct Puff{float4 a; float4 n; float4 c;};    // az, el, promień, głębia ; normalna rodzica ; baza, wysokość, los
struct Part{float4 ps; float4 c; float4 v;};
struct Blade{packed_float3 p; uint k;};
struct Theme{float4 sky0,sky1,sky2,sky3,cl0,cl1,cl2,g0,g1,g2,g3,f0,f1,f2,f3,f4,sea0,sea1,sea2,sea3,sunC,amb,fogC,mtn,misc;};
struct Frame{float4x4 vp; float4x4 svp; float4 cam; float4 R; float4 U; float4 F; float4 sun; float4 plane; float4 misc; float4 grid; float4x4 pvp; float4 rider; Theme th; float4x4 csvp[2]; float4 tA,tF,tB,tG; float4 fx,fx2; float4 q; float4 q2; float4 bd[2];};   // q = miękkie cienie, mgła świetlna, próbki rozmycia, próbki smug   // tA = wlot tunelu (w: droga), tF = kierunek (w: długość), tB = wylot (w: czy jest), tG = kierunek (w: droga)
struct VO{float4 pos [[position]]; float3 w; float3 n; float4 c; float2 uv; float3 b; float3 t;};
constexpr sampler rep(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(8));
constexpr sampler cla(filter::linear, address::clamp_to_edge);
constexpr sampler skyS(filter::linear, s_address::repeat, t_address::clamp_to_edge);
constexpr sampler skyM(filter::linear, mip_filter::linear, s_address::repeat, t_address::clamp_to_edge);
constexpr sampler nea(filter::nearest, address::clamp_to_edge);
constexpr sampler cmpS(filter::linear, address::clamp_to_edge, compare_func::less_equal);
#define TEX texture2d<float> noise [[texture(0)]], depth2d<float> shadow [[texture(1)]], texture2d<float> skyA [[texture(2)]], texture2d<float> skyB [[texture(9)]], texture2d_array<float> mat [[texture(6)]]

// dwa nieba: zwykłe i to z nadchodzącą pogodą
struct Sky{ texture2d<float> a,b; float w; float4 sample(sampler q,float2 u,level l) const { float4 c=a.sample(q,u,l); if(w>.002) c=mix(c,b.sample(q,u,l),w); return c; } };
static float ign(float2 p){ return fract(52.9829189*fract(dot(p,float2(.06711056,.00583715)))); }
static float2 vogel(int i,int n,float r){ float a=i*2.39996+r*6.2832; return sqrt((i+.5)/n)*float2(cos(a),sin(a)); }
// dokładny cień postaci: osobne pola mapy (ok. 2,5 mm na punkt), po jednym na każdą osobę
constant float2 SPX=float2(1.0/2048,1.0/3072), BIG=float2(1,2.0/3);
static bool charUV(float3 w,int j,constant Frame& f,thread float2& uv,thread float& z){ float4 q=f.csvp[j]*float4(w,1); if(any(abs(q.xy)>.96)||q.z<0||q.z>1) return false; float2 u=q.xy*float2(.5,-.5)+.5; uv=float2((j+u.x)*.5,(2+u.y)/3); z=q.z; return true; }
static float charAt(float3 w, constant Frame& f, depth2d<float> sm){ float o=1; for(int j=0;j<2;j++){ float2 uv; float z; if(!charUV(w,j,f,uv,z)) continue; float s=0; for(int k=0;k<4;k++) s+=sm.sample_compare(cmpS,uv+SPX*(float2(k&1,k>>1)*2-1)*2,z-.0008); o=min(o,s*.25); } return o; }
static float charSoft(float3 w, float2 pix, constant Frame& f, depth2d<float> sm){ if(f.q.x<.5) return charAt(w,f,sm); float o=1, r=ign(pix); for(int j=0;j<2;j++){ float2 uv; float z; if(!charUV(w,j,f,uv,z)) continue; float zb=0,nb=0; for(int k=0;k<8;k++){ float d=sm.sample(nea,uv+vogel(k,8,r)*SPX*12); if(d<z-.0005){ zb+=d; nb+=1; } } if(nb<.5) continue;
    float pen=clamp((z-zb/nb)*20*.022/.0025,1.3,12.0), s=0; for(int k=0;k<12;k++) s+=sm.sample_compare(cmpS,uv+vogel(k,12,r)*SPX*pen,z-.0005-pen*.00005); o=min(o,s/12); } return o; }
// szybki cień (liście, trawa)
static float shadowBig(float3 w, constant Frame& f, depth2d<float> sm){
  float4 q=f.svp*float4(w,1); float2 uv=q.xy*float2(.5,-.5)+.5; if(any(uv<.01)||any(uv>.99)) return 1;
  float s=0; for(int k=0;k<4;k++) s+=sm.sample_compare(cmpS,uv*BIG+SPX*(float2(k&1,k>>1)*2-1)*1.1,q.z-.0012);
  s*=.25; float2 e=smoothstep(.5,.40,abs(uv-.5)); return mix(1.0,s,e.x*e.y); }
static float shadowAt(float3 w, constant Frame& f, depth2d<float> sm){ return shadowBig(w,f,sm)*charAt(w,f,sm); }
// miękki cień: półcień rośnie z odległością od tego, co zasłania
static float softBig(float3 w, float2 pix, constant Frame& f, depth2d<float> sm){ if(f.q.x<.5) return shadowBig(w,f,sm);
  float4 q=f.svp*float4(w,1); float2 uv=q.xy*float2(.5,-.5)+.5; if(any(uv<.012)||any(uv>.988)) return 1;
  float r=ign(pix), z=q.z-.0009, zb=0, nb=0;
  for(int k=0;k<6;k++){ float d=sm.sample(nea,uv*BIG+vogel(k,6,r)*SPX*11); if(d<z){ zb+=d; nb+=1; } }
  if(nb<.5) return 1; float pen=clamp((z-zb/nb)*200*.055/.043,1.1,13.0), s=0;
  for(int k=0;k<10;k++) s+=sm.sample_compare(cmpS,uv*BIG+vogel(k,10,r)*SPX*pen,z-pen*.00007);
  s/=10; float2 e=smoothstep(.5,.40,abs(uv-.5)); return mix(1.0,s,e.x*e.y); }
static float softShadow(float3 w, float2 pix, constant Frame& f, depth2d<float> sm){ return softBig(w,pix,f,sm)*charSoft(w,pix,f,sm); }
// mapa normalnych bez zapisanych stycznych
static float3 nmap(float3 n, float3 w, float2 uv, float2 t, float str){
  float3 p1=dfdx(w),p2=dfdy(w),a=cross(p2,n),b=cross(n,p1); float2 u1=dfdx(uv),u2=dfdy(uv);
  float3 T=a*u1.x+b*u2.x,B=a*u1.y+b*u2.y; float k=rsqrt(max(max(dot(T,T),dot(B,B)),1e-20)); float2 m=(t*2-1)*str; return normalize(n+(T*m.x+B*m.y)*k); }
static float cloudShadow(float3 w, float t, texture2d<float> noise){
  float n=noise.sample(rep,w.xz/900+float2(t*.0075,t*.002)).r*.7+noise.sample(rep,w.xz/257.142857+float2(t*.026,.3+t*.007)).g*.3;
  return mix(.54,1.0,smoothstep(.38,.46,n));
}
static float mistAmount(constant Frame& f){ float low=saturate(1-f.sun.y*3.2); return saturate(max(max(f.th.amb.w*.85,f.th.misc.w*.8),max(low*.95,f.th.fogC.w*1.1))); }
static float3 mist(float3 c, float3 w, constant Frame& f){
  float m=mistAmount(f); if(m<.05||f.misc.y>.5) return c;
  float3 ray=w-f.cam.xyz; float L=length(ray); ray/=max(L,.001); float D=min(L,130.0), base=f.cam.y-2.4, sum=0, tm=f.cam.w;
  for(int i=0;i<6;i++){ float u=(float(i)+.5)/6.0, s=D*u*u; float3 p=f.cam.xyz+ray*s; float2 q=p.xz+float2(tm*1.1,tm*.45);
    float zone=smoothstep(-.35,.75,sin(p.x/83.0+1.7)*sin(p.z/117.0)+.35*sin((p.x+p.z)/41.0));
    float puff=.55+.45*sin(q.x*.21+1.9*sin(q.y*.13))*sin(q.y*.17+1.3*sin(q.x*.09));
    float h=exp(-max(0.0,p.y-base-.3*puff)/1.35)*smoothstep(-9.0,-3.0,p.y-base);
    sum+=h*zone*(.35+1.3*puff)*(D*(2.0*u)/6.0)*smoothstep(3.0,16.0,s); }
  float a=(1-exp(-sum*.030*m))*.82;
  float3 col=mix(f.th.fogC.rgb,float3(1),.18*(1-f.th.amb.w))+f.th.sunC.rgb*pow(saturate(dot(ray,f.sun.xyz)),5.0)*.45*(1-f.th.amb.w);
  return mix(c,col,a); }
static float3 fog(float3 c, float3 w, constant Frame& f){
  float d=length(w-f.cam.xyz);
  float fw=f.th.fogC.w; float k=1-exp(-max(0.0,d-40)/1700-fw*max(0.0,d-35)/220); k=min(k,mix(.82,.95,saturate(fw))); if(f.th.cl2.w>.5) k=max(k,smoothstep(950.0,1550.0,d)); return mist(mix(c,f.th.fogC.rgb,k),w,f);
}
constant float3 SH=float3(.46,.56,.78);
// tunel: czy punkt jest pod dachem, światło lamp co 12 m i blask dnia od obu wylotów
static float cover(float3 w, constant Frame& f){ if(f.tB.w<.5) return 0; float a=dot(w-f.tA.xyz,f.tF.xyz),b=dot(f.tB.xyz-w,f.tG.xyz); return smoothstep(0.0,9.0,a)*smoothstep(0.0,9.0,b)*step(length(w-f.tA.xyz),f.tF.w+30); }
static float3 tunL(float sa, float len, constant Frame& f){ float p=.5+.5*cos((sa-6)*M_PI_F/6), e=exp(-max(sa,0.0)/12)+exp(-max(len-sa,0.0)/12); return float3(.25,.27,.40)+float3(1.0,.70,.36)*(.20+.55*p*p)+mix(f.th.sky0.rgb,f.th.sunC.rgb,.4)*e*.50*(1-.6*f.th.amb.w); }
static float3 tunC(float3 c, float3 w, constant Frame& f){ float k=cover(w,f); return k<=0?c:mix(c,c*tunL(dot(w-f.tA.xyz,f.tF.xyz),f.tF.w,f)*1.25,k); }
static float3 light(float3 base,float lit){ return base*mix(SH,float3(1.10,1.07,1.0),lit); }
static float3 skyCol(float el, constant Frame& f){ float3 c=mix(f.th.sky0.rgb,f.th.sky1.rgb,smoothstep(-.02,.17,el)); c=mix(c,f.th.sky2.rgb,smoothstep(.10,.46,el)); return mix(c,f.th.sky3.rgb,smoothstep(.38,1.15,el)); }
static float2 skyUV(float3 d){ return float2(atan2(d.x,-d.z)/(2*M_PI_F),1-(asin(clamp(d.y,-1.0,1.0))+.05)/1.62); }

static float3 envAt(float3 d, float lod, float t, Sky sky){ float2 u=skyUV(normalize(float3(d.x,max(d.y,.015),d.z))); u.x+=t*.00035; return sky.sample(skyM,u,level(lod)).rgb; }
static float3 ambient(float3 n, constant Frame& f, Sky sky){ float t=f.cam.w; float3 up=envAt(normalize(n+float3(0,.55,0)),7.0,t,sky); up=mix(float3(dot(up,float3(.3,.55,.15))),up,.62)*.66+.12; up=mix(up,float3(.62,.70,.86),.45); return mix(float3(.42,.46,.48),up,smoothstep(-.8,.45,n.y))*f.th.amb.rgb*(1-.42*f.th.amb.w); }
static float ggx(float3 n,float3 V,float3 L,float r){ float a=r*r,a2=a*a; float3 h=normalize(V+L); float nh=saturate(dot(n,h)),d=nh*nh*(a2-1)+1; float nl=saturate(dot(n,L)); return a2/(3.1416*d*d)*nl/(4*mix(1.0,saturate(dot(n,V))+.15,.8)*max(nl,.25)); }
static float3 pbr(float3 alb,float3 n,float3 V,float sh,float l,float rough,float f0,float ao,constant Frame& f,Sky sky){
  float3 c=alb*mix(ambient(n,f,sky)*ao,f.th.sunC.rgb,l*sh); float fr=f0+(1-f0)*pow(1-saturate(dot(n,V)),5.0)*(1-rough*.75);
  c+=envAt(reflect(-V,n),rough*8,f.cam.w,sky)*fr*ao*(1-rough*.45); c+=min(ggx(n,V,f.sun.xyz,max(rough,.12))*fr*3.0,4.0)*sh*f.th.sunC.rgb*f.th.sunC.w; return c; }

// ---------- wypiek nieba ----------
struct FSO{float4 pos [[position]]; float2 uv;};
vertex FSO fsV(uint i [[vertex_id]]){ float2 p=float2((i<<1)&2,i&2); FSO o; o.pos=float4(p*float2(2,-2)+float2(-1,1),0,1); o.uv=p; return o; }
fragment float4 skyBakeF(FSO i [[stage_in]], constant Frame& f [[buffer(1)]], texture2d<float> noise [[texture(0)]]){
  float el=(1-i.uv.y)*1.62-.05, az=i.uv.x*2*M_PI_F;
  float3 c=skyCol(el,f);
  // pierzaste pociągnięcia pędzla
  float3 d=float3(sin(az)*cos(el),sin(el),-cos(az)*cos(el));
  float2 q=d.xz/max(d.y+.12,.05);
  float ca=cos(.5),sa=sin(.5); q=float2(q.x*ca-q.y*sa,q.x*sa+q.y*ca);
  float warp=noise.sample(rep,q*.09).r-.5;
  float a=noise.sample(rep,float2(q.x*.10,q.y*.42)+warp*.22).r, b=noise.sample(rep,float2(q.x*.35,q.y*1.5)+warp*.5).g;
  float m=noise.sample(rep,q*.045+.37).b;
  float w=smoothstep(.50,.70,a*.6+b*.4)*smoothstep(.34,.60,m)*smoothstep(.10,.32,el);
  c=mix(c,mix(f.th.cl1.rgb,f.th.cl2.rgb,.5),w*.62);
  return float4(c,1);
}
struct PO{float4 pos [[position]]; float2 q; float2 ae; float4 a [[flat]]; float4 n [[flat]]; float4 c [[flat]];};
static PO puffP(uint v, uint i, const device Puff* P){
  float2 q=(float2(v&1,v>>1)*2-1)*1.35; Puff p=P[i]; PO o; o.q=q; o.a=p.a;o.n=p.n;o.c=p.c;
  o.ae=float2(p.a.x+q.x*p.a.z/max(cos(p.a.y),.3),p.a.y+q.y*p.a.z);
  float2 uv=float2(o.ae.x/(2*M_PI_F),1-(o.ae.y+.05)/1.62);
  o.pos=float4(uv*float2(2,-2)+float2(-1,1),.5,1); return o;
}
fragment float4 sewF(FSO i [[stage_in]], constant float4& k [[buffer(3)]], texture2d<float> t [[texture(0)]]){ return t.sample(cla,(k.xy+clamp(i.uv,.001,.999))*k.z); }   // pole tekstury własnej postaci
vertex PO puffV(uint v [[vertex_id]], uint i [[instance_id]], const device Puff* P [[buffer(0)]]){ return puffP(v,i,P); }
// to samo niebo rysowane wąskim paskiem: k = (początek, szerokość) w ułamku całości
vertex FSO stripV(uint i [[vertex_id]], constant float2& k [[buffer(3)]]){ float2 p=float2(i&1,i>>1); FSO o; o.uv=float2(k.x+p.x*k.y,p.y); o.pos=float4(p*float2(2,-2)+float2(-1,1),0,1); return o; }
vertex PO puffSV(uint v [[vertex_id]], uint i [[instance_id]], const device Puff* P [[buffer(0)]], constant float2& k [[buffer(3)]]){ PO o=puffP(v,i,P); o.pos.x=((o.pos.x*.5+.5)-k.x)/k.y*2-1; return o; }
struct PF{float4 c [[color(0)]]; float d [[depth(any)]];};
fragment PF puffF(PO i [[stage_in]], constant Frame& f [[buffer(1)]], texture2d<float> noise [[texture(0)]]){
  float2 s=i.ae; float n1=noise.sample(rep,s*2.3+i.c.w).r-.5, n2=noise.sample(rep,s*2.3+i.c.w+.41).g-.5;
  float n3=noise.sample(rep,s*8.0).r-.5, n4=noise.sample(rep,s*8.0+.3).g-.5;
  float2 q=i.q+float2(n1,n2)*.75+float2(n3,n4)*.80; float r2=dot(q,q); if(r2>1) discard_fragment();
  float3 n=normalize(mix(float3(q,sqrt(1-r2)),i.n.xyz,.95));
  float h=clamp((i.ae.y-i.c.x)/i.c.y,0.0,1.0);
  float l=dot(n,normalize(float3(.42,.72,.42)));
  float t=l*.78+h*.30+n3*.30+n1*.55-.10;
  float3 c=mix(f.th.cl0.rgb,f.th.cl1.rgb,smoothstep(-.10,.26,t));
  c=mix(c,f.th.cl2.rgb,smoothstep(.27,.47,t));
  c=mix(skyCol(i.ae.y,f),c,smoothstep(-.02,.30,h+n1*.25)*.55+.45);
  c*=1+.30*smoothstep(.44,.75,t)*f.th.sunC.w; PF o; o.c=float4(c,1); o.d=clamp(.5-(i.a.w+sqrt(1-r2)*i.a.z)*.4,0.0,1.0); return o;
}

// ---------- niebo i góry na żywo ----------
struct SO{float4 pos [[position]]; float3 d;};
vertex SO skyV(uint i [[vertex_id]], constant Frame& f [[buffer(1)]]){
  float2 p=float2((i<<1)&2,i&2)*2-1; SO o; o.pos=float4(p,0,1); o.d=f.F.xyz+p.x*f.R.xyz+p.y*f.U.xyz; return o; }
static float3 mountains(float3 c, float3 d, constant Frame& f, texture2d<float> noise){
  float az=atan2(d.x,-d.z), el=d.y/length(d.xz);
  for(int k=0;k<3;k++){
    float fk=k, u=az*(.32+.14*fk)+fk*1.7;
    float h=noise.sample(rep,float2(u*.35,.11+fk*.27),level(0)).r*.7+noise.sample(rep,float2(u*1.3,.53+fk*.2),level(0)).g*.22+noise.sample(rep,float2(u*5,.7),level(0)).r*.08;
    float top=max(0.0,h-.33)*(.56-.15*fk);
    float br=noise.sample(rep,float2(az*3.2+el*6,el*16+fk),level(0)).r;
    float3 a=k==0?float3(.42,.66,.90):k==1?float3(.25,.50,.74):float3(.13,.40,.50);
    float3 b=k==0?float3(.53,.76,.95):k==1?float3(.35,.62,.78):float3(.27,.56,.50);
    float3 m=mix(a,b,smoothstep(.44,.60,br+(el/max(top,.001))*.12));
    m*=f.th.mtn.rgb; m=mix(m,mix(f.th.cl1.rgb,f.th.cl2.rgb,step(.5,br)),f.th.mtn.w*smoothstep(.25,.6,el/max(top,.001)+(br-.5))*.9); m=mix(f.th.fogC.rgb,m,smoothstep(-.012,.05,el)*.65+.35); m=mix(m,f.th.fogC.rgb*.86,.70*f.th.sky0.w); m=mix(m,f.th.fogC.rgb,.80*saturate(f.th.fogC.w));
    c=mix(c,m,smoothstep(0.0,.0012,top-el));
  }
  return c;
}
fragment float4 skyF(SO i [[stage_in]], constant Frame& f [[buffer(1)]], TEX){ Sky sky{skyA,skyB,f.th.sky2.w};
  float3 d=normalize(i.d); float2 uv=skyUV(d); uv.x+=f.cam.w*.00035;
  float3 c=sky.sample(skyS,uv,level(0)).rgb; float sd=dot(d,f.sun.xyz), N=smoothstep(.5,.92,f.th.amb.w)*(1-.92*f.th.sky0.w); if(N>.001){ float2 g=float2(uv.x*900,uv.y*230); float2 q=floor(g); float h=fract(sin(dot(q,float2(12.9898,78.233)))*43758.5453); float2 o=fract(g)-.5-(float2(fract(h*37),fract(h*91))-.5)*.7; c+=N*smoothstep(.16,.02,length(o*float2(1,1)))*step(.955,h)*smoothstep(.02,.25,d.y)*(.6+.5*sin(f.cam.w*2+h*90))*(1-smoothstep(.16,.24,dot(c,float3(.33)))); c=mix(c,float3(1.5,1.5,1.35),N*smoothstep(.99925,.99945,sd)); }
  c+=f.th.sunC.rgb*f.th.sunC.w*mix(1.0,.25,smoothstep(.5,.92,f.th.amb.w))*(pow(saturate(sd),900.0)*14+pow(saturate(sd),60.0)*.35+pow(saturate(sd),8.0)*.10);
  if(f.th.sky0.w>.01){ float2 q=d.xz/(max(d.y,0.0)+.16); float a=noise.sample(rep,q*.050+f.cam.w*.0011,level(0)).r*.65+noise.sample(rep,q*.17-f.cam.w*.0016,level(0)).g*.35; float3 st=mix(f.th.cl0.rgb,f.th.sky0.rgb*1.06,smoothstep(.36,.60,a)); c=mix(c,st,f.th.sky0.w*.80*smoothstep(-.02,.22,d.y)); }   // niska pokrywa chmur
  if(f.fx.y>.01){ float2 a=normalize(-normalize(f.sun.xz)*.72+float2(0,-1)*.70); float3 ax=normalize(float3(a.x,-.10,a.y)); float q=(acos(clamp(dot(d,ax),-1.0,1.0))-.700)/.060; float q2=(.870-acos(clamp(dot(d,ax),-1.0,1.0)))/.075;
    #define BOW(q) (saturate(float3(1.6-abs((q)-.86)*4.2,1.5-abs((q)-.52)*4.0,1.6-abs((q)-.18)*4.2))*smoothstep(-.12,.10,q)*smoothstep(1.14,.92,q))
    float el=smoothstep(-.02,.10,d.y); c+=(BOW(q)*.42+BOW(q2)*.13+.045*smoothstep(0.0,-1.0,q)*step(q,0.0)*smoothstep(-6.0,-1.0,q))*f.fx.y*el; }
  if(f.fx.x>.01){ c+=float3(.55,.62,.95)*f.fx.x*(.30+.35*smoothstep(.5,.0,d.y)); float az=atan2(d.x,-d.z)-f.fx2.w; az-=6.28318*round(az/6.28318); float y=d.y; if(y>.0&&y<.62){ float j=0,am=.050,fr=5; for(int k=0;k<4;k++){ float p=y*fr+f.fx2.w*9+k*3.7, i0=floor(p); j+=am*(mix(fract(sin(i0*12.9898)*43758.5453),fract(sin((i0+1)*12.9898)*43758.5453),fract(p))-.5)*2; am*=.5; fr*=2.3; }
      float e=abs(az-j*smoothstep(.62,.45,y)), e2=abs(az-j-(.32-y)*.55); float br=smoothstep(.0035,.0012,e)+.55*step(y,.32)*step(.12,y)*smoothstep(.0026,.0008,e2); c+=float3(1.5,1.6,2.0)*br*smoothstep(.25,.7,f.fx.x)*2+float3(.45,.5,.9)*exp(-e*28)*f.fx.x*.8; } }
  if(f.misc.y<.5){ float az=atan2(d.x,-d.z), el=asin(clamp(d.y,-1.0,1.0)), tm=f.cam.w;
    if(f.th.amb.w<.35&&f.th.misc.w<.1){ float bird=0; for(int k=0;k<9;k++){ float h=fract(sin(float(k)*91.7)*4375.5); float2 o=float2(tm*(.021+.004*h)+float(k/3)*2.1+.035*float(k%3)+.02*h, .17+.04*float(k/3)+.018*sin(tm*.6+k)+.012*float(k%3));
          float2 q=float2(atan2(sin(az-o.x),cos(az-o.x)),el-o.y); float wing=abs(q.x), flap=sin(tm*(5.0+2.0*h)+k*2.0); float y=q.y-wing*(.55*flap)+wing*wing*28.0;
          bird=max(bird,(1-smoothstep(.0011,.0021,abs(y)))*(1-smoothstep(.0095,.0125,wing))); }
      c=mix(c,float3(.20,.24,.36),bird*.85); }
    if(f.th.amb.w>.6){ float n=floor(tm/5.0), u=fract(tm/5.0)*5.0; float h1=fract(sin(n*12.9898)*43758.5), h2=fract(sin(n*78.233)*43758.5); float2 a0=float2(f.F.x,f.F.z); float2 q=float2(atan2(sin(az-atan2(a0.x,-a0.y)-(h1-.5)*1.2),cos(az-atan2(a0.x,-a0.y)-(h1-.5)*1.2)), el-(.22+.2*h2));
      float2 dir=normalize(float2(h1<.5?1.0:-1.0,-.45)); float s=dot(q,dir)-u*.45, p=abs(q.x*dir.y-q.y*dir.x); if(u<.8) c+=float3(1.0,.97,.9)*exp(-p*p*600000.0)*smoothstep(-.11,0.0,s)*step(s,0.0)*(1-u/.8)*1.6; } }
  return float4(mountains(c,d,f,noise),1);
}

// ---------- geometria ----------
vertex VO meshV(uint v [[vertex_id]], const device Vtx* V [[buffer(0)]], constant Frame& f [[buffer(1)]], constant float4x4& M [[buffer(2)]]){
  Vtx a=V[v]; VO o; float3 ap=float3(a.p); float ca=a.c[3], T=f.cam.w; if(ca>5.5&&ca<6.5){ float ph=a.uv[0]; ap.y+=sin(T*.9+ph*3)*.22+sin(T*.55+ph+ap.x*.05)*.16; }
  if(ca>6.5&&ca<7.5){ float3 l=float3(a.n); float ph=a.uv[0],R=a.uv[1],an=T*(5.5/R)+ph; float gl=smoothstep(-.2,.5,sin(T*.7+ph*5)); l.y+=abs(l.x)*(sin(T*8+ph*9)*.55*gl+.22); float3 fw=float3(-sin(an),0,cos(an)),rt=float3(cos(an),0,sin(an)); ap+=rt*R+fw*(-l.z)+rt*l.x*.94+float3(0,l.y+l.x*.30+sin(T*.5+ph)*1.2,0); }
  float4 w=M*float4(ap,1); o.w=w.xyz; o.n=(M*float4(float3(a.n),0)).xyz; o.c=float4(a.c); o.uv=float2(a.uv); o.b=float3(a.p); o.t=0; o.pos=f.vp*w; return o; }
// wiatr: całe drzewo ugina się z wysokością, a podmuchy wędrują po zboczu
static float2 windB(float y, float3 b, float ph, float sp, float T){ float g=.5+.5*sin(T*.55-dot(b.xz,float2(.035,.022))); g*=g; return float2(.9,.45)*(y*y/90)*(sp>3.5?.62:.24)*(.35+g)*(.55+sin(T*1.25+ph)*.75+sin(T*2.9+ph*2)*.18); }
vertex VO instV(uint v [[vertex_id]], uint i [[instance_id]], const device Vtx* V [[buffer(0)]], constant Frame& f [[buffer(1)]], const device Inst* I [[buffer(2)]]){
  Vtx a=V[v]; Inst t=I[i]; float s=sin(t.rt.x),c=cos(t.rt.x); float3 p=float3(a.p),n=float3(a.n);
  p=float3(p.x*c+p.z*s,p.y,-p.x*s+p.z*c)*t.ps.w; n=float3(n.x*c+n.z*s,n.y,-n.x*s+n.z*c);
  VO o; o.w=p+t.ps.xyz; o.w.xz+=windB(max(p.y,0.0),t.ps.xyz,t.rt.z,t.rt.y,f.cam.w); float sw=sin(f.cam.w*2.1+t.rt.z+o.w.x*.3)*a.uv.x; o.w.xz+=sw*float2(.10,.05);
  o.n=n; o.c=float4(a.c); float sp=floor(t.rt.y*.5); o.c.rgb*=.85+.3*(t.rt.y-sp*2); if(sp>1.5) o.c.rgb=mix(o.c.rgb,float3(dot(o.c.rgb,float3(.3,.59,.11)))*float3(.86,.92,1.04)+.10,.85*f.th.mtn.w); o.uv=float2(a.uv); o.b=float3(a.p); o.t=0; o.pos=f.vp*float4(o.w,1); return o; }
// listki: kafle zwrócone do kamery, normalne z kęp
vertex VO leafV(uint v [[vertex_id]], uint i [[instance_id]], const device Vtx* V [[buffer(0)]], constant Frame& f [[buffer(1)]], const device Inst* I [[buffer(2)]]){
  Vtx a=V[v]; Inst t=I[i]; float s=sin(t.rt.x),c=cos(t.rt.x); float3 p=float3(a.p),n=float3(a.n);
  p=float3(p.x*c+p.z*s,p.y,-p.x*s+p.z*c)*t.ps.w; n=float3(n.x*c+n.z*s,n.y,-n.x*s+n.z*c);
  VO o; float3 w=p+t.ps.xyz; float ph=f.cam.w*1.7+t.rt.z+a.c.z*6; w+=float3(sin(ph),sin(ph*1.3)*.5,cos(ph*.8))*.075; w.xz+=windB(max(p.y,0.0),t.ps.xyz,t.rt.z,t.rt.y,f.cam.w);
  float2 q=float2(a.uv)*2-1; float r=a.c.w*6.283+sin(ph)*.06; q=float2(q.x*cos(r)-q.y*sin(r),q.x*sin(r)+q.y*cos(r))*a.c.x*t.ps.w*t.rt.w;
  w+=normalize(f.R.xyz)*q.x+normalize(f.U.xyz)*q.y;
  o.w=w; o.n=n; o.c=float4(a.c.x,a.c.y,a.c.z,t.rt.y); o.uv=float2(a.uv); o.b=0; o.t=0; o.pos=f.vp*float4(w,1); return o; }
static float4 skinP(SVtx a, constant float4x4* B, thread float3& n){ float4 p=0; float3 m=0; for(int k=0;k<4;k++){ float4x4 q=B[int(a.b[k])]; p+=a.w[k]*(q*float4(float3(a.p),1)); m+=a.w[k]*(q*float4(float3(a.n),0)).xyz; } n=m; return p; }
// mimika i kurtka łopocząca na wietrze (fale biegną po dole kurtki i po rękawach)
static SVtx live(SVtx a, uint v, const device packed_float3* D, constant float4* q, float T){ float4 w=q[0]; float3 p=float3(a.p)+float3(D[v*4])*w.x+float3(D[v*4+1])*w.y+float3(D[v*4+2])*w.z+float3(D[v*4+3])*w.w;
  if(a.c.z>1.5&&a.c.z<2.5){ float3 n=float3(a.n); bool arm=abs(p.x)>.20; float hem=arm?.42*smoothstep(.20,.30,abs(p.x)):smoothstep(1.20,.93,p.y); float k=arm?52.0:36.0, ph=arm?abs(p.x)*k-T*21+p.y*30:p.y*k+T*18+sin(atan2(p.x,p.z)*3+T*2)*1.5; float am=.0135*q[1].x*hem*(.75+.25*sin(T*5.3)); p+=n*am*(.75+sin(ph)*.75); float3 ax=arm?float3(sign(p.x),0,0):float3(0,1,0); a.n=packed_float3(normalize(n-ax*am*.75*k*cos(ph)*1.3)); }
  a.p=packed_float3(p); return a; }
vertex VO skinV(uint v [[vertex_id]], const device SVtx* V [[buffer(0)]], constant Frame& f [[buffer(1)]], constant float4x4* B [[buffer(2)]], constant float4* mq [[buffer(5)]], const device packed_float3* mD [[buffer(6)]]){
  float3 raw=float3(V[v].p); SVtx a=live(V[v],v,mD,mq,f.cam.w); float3 n; float4 p=skinP(a,B,n); if(a.c.z>4.5) p.xyz+=normalize(p.xyz-f.cam.xyz)*.045*smoothstep(.80,.90,a.p[1]); VO o; o.w=p.xyz;o.n=n;o.c=float4(a.c);o.uv=float2(a.c.x,a.c.y);o.b=raw;o.t=0;o.pos=f.vp*p; return o; }
// kontur: powłoka odsunięta w głąb, widać tylko jej brzeg
vertex VO skinOV(uint v [[vertex_id]], const device SVtx* V [[buffer(0)]], constant Frame& f [[buffer(1)]], constant float4x4* B [[buffer(2)]], constant float4* mq [[buffer(5)]], const device packed_float3* mD [[buffer(6)]]){
  float3 raw=float3(V[v].p); SVtx a=live(V[v],v,mD,mq,f.cam.w); float3 n; float4 p=skinP(a,B,n); float3 d=p.xyz-f.cam.xyz; float L=length(d); p.xyz+=normalize(n)*(.0009+L*.00095*min(1.0,length(f.U.xyz)/.72))+d/L*.030; VO o; o.w=p.xyz;o.n=n;o.c=float4(a.c);o.uv=float2(a.c.x,a.c.y);o.b=raw;o.t=0;o.pos=a.c.z>3.5&&a.c.z<4.5?float4(0,0,-1,1):f.vp*p; return o; }
vertex VO carV(uint v [[vertex_id]], const device Vtx* V [[buffer(0)]], constant Frame& f [[buffer(1)]], constant float4x4& M [[buffer(2)]], constant float4& tint [[buffer(4)]]){
  Vtx a=V[v]; VO o; float3 lp=float3(a.p),ln=float3(a.n); bool wh=tint.z>6&&abs(a.c.w-57)<.5; if(wh){ float zc=lp.z<0?-.29:.29,s=sin(tint.x),c=cos(tint.x); float2 q=float2(lp.y-.045,lp.z-zc); lp.y=.045+q.x*c-q.y*s; lp.z=zc+q.x*s+q.y*c; ln=float3(ln.x,ln.y*c-ln.z*s,ln.y*s+ln.z*c); }
  float4 w=M*float4(lp,1); o.w=w.xyz;o.n=(M*float4(ln,0)).xyz;o.c=float4(a.c); if(wh) o.c.w=58+tint.y; if(abs(a.c.w-61)<.5) o.c.rgb=tint.rgb; if(abs(a.c.w-65)<.5) o.c=float4(mix(tint.rgb,float3(.97),.60),64); o.uv=0;o.b=float3(a.p);o.t=0;o.pos=f.vp*w; return o; }
vertex VO carOV(uint v [[vertex_id]], const device Vtx* V [[buffer(0)]], constant Frame& f [[buffer(1)]], constant float4x4& M [[buffer(2)]], constant float4& tint [[buffer(4)]]){
  Vtx a=V[v]; VO o; float3 ap=float3(a.p); float ca=a.c[3], T=f.cam.w; if(ca>5.5&&ca<6.5){ float ph=a.uv[0]; ap.y+=sin(T*.9+ph*3)*.22+sin(T*.55+ph+ap.x*.05)*.16; }
  if(ca>6.5&&ca<7.5){ float3 l=float3(a.n); float ph=a.uv[0],R=a.uv[1],an=T*(5.5/R)+ph; float gl=smoothstep(-.2,.5,sin(T*.7+ph*5)); l.y+=abs(l.x)*(sin(T*8+ph*9)*.55*gl+.22); float3 fw=float3(-sin(an),0,cos(an)),rt=float3(cos(an),0,sin(an)); ap+=rt*R+fw*(-l.z)+rt*l.x*.94+float3(0,l.y+l.x*.30+sin(T*.5+ph)*1.2,0); }
  float4 w=M*float4(ap,1); float3 n=(M*float4(float3(a.n),0)).xyz,d=w.xyz-f.cam.xyz; float L=length(d); float o1=.002+L*.0011*min(1.0,length(f.U.xyz)/.72), nd=dot(n,d/L); w.xyz+=n*o1+d/L*(tint.w*.10+(nd<0?o1/max(-nd,.02):0.0)); o.w=w.xyz;o.n=n;o.c=0;o.uv=0;o.b=float3(9);o.t=0;o.pos=f.vp*w; return o; }
vertex VO wireV(uint v [[vertex_id]], const device Vtx* V [[buffer(0)]], constant Frame& f [[buffer(1)]]){
  Vtx a=V[v]; float3 w=float3(a.p), d=w-f.cam.xyz; float L=length(d); float3 s=normalize(cross(float3(a.n),d)); w+=s*a.uv.x*max(.014,L*.00045*min(1.0,length(f.U.xyz)/.72));
  VO o; o.w=w;o.n=float3(0,1,0);o.c=float4(a.c);o.uv=0;o.b=0;o.t=0;o.pos=f.vp*float4(w,1); return o; }

fragment void leafShadowF(VO i [[stage_in]], texture2d<float> leaf [[texture(4)]]){ if(leaf.sample(cla,i.uv).r<.45) discard_fragment(); }
#define CLIP if(f.misc.y>.5 && dot(f.plane.xyz,i.w)+f.plane.w<0) discard_fragment();

static float3 groundAlb(constant Frame& f, float3 w, float ny, thread float& v, texture2d<float> noise){
  float a=noise.sample(rep,w.xz/94.7368421).r, b=noise.sample(rep,w.xz/26.9662921+.4).g, br=noise.sample(rep,float2(w.x+w.z*.4,w.z-w.x*.4)/float2(7.5,3.2)).r, fi=noise.sample(rep,w.xz/float2(2.6,1.3001083)).g;
  v=a*.40+b*.30+br*.20+fi*.16;
  float3 c=mix(f.th.g0.rgb,f.th.g1.rgb,smoothstep(.41,.455,v)); c=mix(c,f.th.g2.rgb,smoothstep(.49,.525,v)); c=mix(c,f.th.g3.rgb,smoothstep(.575,.605,v));
  float rock=smoothstep(.70,.56,ny+(fi-.5)*.25); c=mix(c,mix(float3(.33,.33,.36),float3(.60,.56,.50),smoothstep(.42,.58,br*.6+fi*.4)),rock);
  c=mix(c,float3(.86,.80,.62),smoothstep(2.4,1.0,w.y+(b-.5)*2.5)); return c; }
// skała: ukośne warstwy, pionowe pęknięcia, mech na półkach, a przy tunelach siatka zabezpieczająca
static float3 rockAlb(float3 w, float3 n, float dist, constant Frame& f, texture2d<float> noise, thread float& ledge){ float kx=smoothstep(.30,.70,abs(n.x)/(abs(n.x)+abs(n.z)+1e-4)); float3 o=0; ledge=0; for(int k=0;k<2;k++){ float wt=k==0?kx:1-kx; if(wt<.01) continue; float u=k==0?w.z:w.x;
    float wp=noise.sample(rep,float2(u/36,w.y/24)).r-.5, y=w.y+wp*4.5+u*.13; float bd=y/1.7, id=floor(bd), fr=bd-id; float h=fract(sin(id*12.9898)*43758.5453); float lay=noise.sample(rep,float2(u/40+h,id*.137)).g, gr=noise.sample(rep,float2(u/4.5,w.y/3)).r;
    float3 c=mix(float3(.40,.38,.40),float3(.66,.60,.53),smoothstep(.38,.62,lay*.7+h*.3)); c=mix(c,float3(.80,.74,.66),smoothstep(.58,.66,gr)*.55); float ed=smoothstep(.0,.16,fr)*smoothstep(1.0,.90,fr); c*=.58+.42*ed;
    float ck=noise.sample(rep,float2(u/7.5+id*.31,w.y/36)).b, cl=smoothstep(.030,.0,abs(ck-.5))*step(.35,h); c*=1-.50*cl; float moss=smoothstep(.62,.72,noise.sample(rep,float2(u/11,w.y/7)).a+.20*smoothstep(.55,.95,fr)+.25*(n.y-.4)); c=mix(c,mix(f.th.g0.rgb,f.th.g1.rgb,gr)*.9,moss*.75);
    if(f.tB.w>.5&&dist<70){ float a=dot(w-f.tA.xyz,f.tF.xyz), b=dot(w-f.tB.xyz,f.tG.xyz); float nz=max(smoothstep(-60.0,-46.0,a)*step(a,0.0),smoothstep(60.0,46.0,b)*step(0.0,b))*step(length(w-f.tA.xyz),f.tF.w+90); if(nz>0){ float2 q=float2(u+w.y,u-w.y)/.62, aq=fwidth(q), e=abs(fract(q)-.5); float ln=max(smoothstep(.5-.035-aq.x,.5-.02,e.x),smoothstep(.5-.035-aq.y,.5-.02,e.y))*smoothstep(.55,.20,max(aq.x,aq.y)); float2 q2=float2(u,w.y)/4.0,a2=fwidth(q2),e2=abs(fract(q2)-.5); ln=max(ln*.55,max(smoothstep(.488-a2.x,.492,e2.x),smoothstep(.488-a2.y,.492,e2.y))*.8); c=mix(c,float3(.30,.33,.40),ln*nz); } }
    o+=c*wt; ledge+=mix(.5,fr,.8)*wt; } return o; }
static float3 ground(float3 w, float3 n, float2 pix, constant Frame& f, float sh, texture2d<float> noise, Sky sky, texture2d_array<float> mat){
  float v; float3 c=groundAlb(f,w,n.y,v,noise); float dist=length(w-f.cam.xyz); float4 m=mat.sample(rep,w.xz/2.4,1), m2=mat.sample(rep,w.xz/10.9923664,1);
  float3 nn=nmap(nmap(n,w,w.xz/2.4,m.xy,.35*smoothstep(90.0,10.0,dist)),w,w.xz/10.9923664,m2.xy,.45);
  float rk=smoothstep(.74,.60,n.y+(noise.sample(rep,w.xz/9).r-.5)*.18); float3 rn=nn; if(rk>.01){ float cr; float3 ra=rockAlb(w,n,dist,f,noise,cr); c=mix(c,ra,rk); nn=normalize(mix(nn,normalize(n+float3(0,(cr-.5)*.9,0)),rk*.85)); m.a=mix(m.a,1.0,rk); m2.a=mix(m2.a,.5,rk); }
  c*=mix(.70,1.0,smoothstep(30.0,120.0,dist)); c*=.72+.28*m.a+.10*(m2.a-.5);
  float l=smoothstep(.12,.55,dot(nn,f.sun.xyz)); return pbr(c,nn,normalize(f.cam.xyz-w),sh*cloudShadow(w,f.cam.w,noise),l,.55+.45*m.z,.03,m.a,f,sky); }
fragment float4 terrainF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], TEX){ Sky sky{skyA,skyB,f.th.sky2.w};
  CLIP float3 n=normalize(i.n); float ch=f.misc.y>.5?1:charSoft(i.w,i.pos.xy,f,shadow); return float4(fog(ground(i.w,n,i.pos.xy,f,f.misc.y>.5?shadowBig(i.w,f,shadow):softBig(i.w,i.pos.xy,f,shadow)*ch,noise,sky,mat),i.w,f),ch); }

// ---------- trawa na zboczach ----------
vertex VO grassV(uint v [[vertex_id]], uint i [[instance_id]], const device Vtx* V [[buffer(0)]], constant Frame& f [[buffer(1)]], const device Blade* G [[buffer(2)]], constant float4& cn [[buffer(3)]], TEX){ Sky sky{skyA,skyB,f.th.sky2.w};
  Blade g=G[i]; Vtx a=V[v]; float3 root=float3(g.p); float yaw=float(g.k&255u)*.02464, rnd=float((g.k>>8)&255u)/255; float2 nxz=(float2((g.k>>16)&255u,g.k>>24)/255*2-1); float3 tn=float3(nxz.x,sqrt(max(.05,1-dot(nxz,nxz))),nxz.y);
  float dist=length(root-f.cam.xyz), rank=float(i)/cn.x, den=clamp(pow(13.0/max(dist,13.0),1.65),.016,1.0);
  float keep=smoothstep(den,den*.72,rank)*smoothstep(cn.y,cn.y*.72,dist), wide=pow(den,-.46), tall=mix(1.0,1.45,saturate(dist/120));
  float s=sin(yaw),c=cos(yaw); float3 p=float3(a.p); p=float3(p.x*c+p.z*s,p.y,-p.x*s+p.z*c); float h=a.uv.y; float sz=(.62+.75*rnd)*keep;
  float gust=noise.sample(rep,root.xz/38-float2(f.cam.w*.055,f.cam.w*.02),level(0)).r; float bend=(gust-.35)*1.05+.10*sin(f.cam.w*3.1+rnd*30+root.x);
  p.xz*=wide; p*=float3(sz,sz*tall,sz); p.xz+=float2(.8,.35)*bend*h*h*.34*sz; p.y-=abs(bend)*h*h*.07*sz;
  VO o; o.w=root+p+tn*float3(1,0,1)*h*.05; float vv; float3 alb=groundAlb(f,root,tn.y,vv,noise);
  float flower=step(.962,rnd)*step(.50,vv)*step(.8,h)*f.th.misc.z; alb*=.82+.36*fract(rnd*7.3); alb=mix(alb*float3(.56,.64,.62),alb*float3(1.30,1.26,1.04)+.035,smoothstep(0.0,.95,h)); alb+=smoothstep(.52,.72,gust)*h*float3(.09,.11,.05);
  alb=mix(alb,fract(rnd*91)>.5?float3(1,.98,.94):float3(1,.82,.22),flower);
  o.c=float4(alb,cloudShadow(root,f.cam.w,noise)); o.n=normalize(tn+float3(s,0,c)*(rnd-.5)*.55); o.uv=float2(h,shadowAt(root+float3(0,.18,0),f,shadow)); o.b=0;o.t=0; o.pos=f.vp*float4(o.w,1); return o; }
fragment float4 grassF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], TEX){ Sky sky{skyA,skyB,f.th.sky2.w};
  float3 n=normalize(i.n),V=normalize(f.cam.xyz-i.w); float sh=i.uv.y*i.c.a, l=smoothstep(.10,.55,dot(n,f.sun.xyz));
  float3 c=i.c.rgb*mix(ambient(n,f,sky),f.th.sunC.rgb,l*sh);
  float tr=pow(saturate(dot(-V,f.sun.xyz)*.5+.5),3.0)*i.uv.x; c+=i.c.rgb*float3(1.0,1.05,.30)*tr*sh*.75;      // światło przez źdźbła
  c+=pow(1-saturate(dot(n,V)),4.0)*i.uv.x*.07*sh; return float4(fog(c,i.w,f),.88); }

// styk deski z asfaltem: ciemna plama pod każdym kołem i miękkie zacienienie pod blatem, niezależne od słońca; bd = (droga, bok, obrót, wysokość lub <0 = brak)
static float boardAO(float d, float s, constant Frame& f, thread float& near){ float o=1; near=0; for(int j=0;j<2;j++){ float4 b=f.bd[j]; if(b.w<-.5) continue; float2 v=float2(d-b.y,s-b.x); if(dot(v,v)>1.2) continue; float c=cos(b.z), n=sin(b.z); float2 l=float2(v.x*c-v.y*n,v.x*n+v.y*c), a=abs(l); float up=1/(1+b.w*b.w*60), wd=1+b.w*3;
  float2 q=max(a-float2(.055,.36),0.0); float dk=exp(-dot(q,q)/(.0085*wd*wd)), wl=0; float2 w=max(abs(a-float2(.100,.29))-float2(.022,.012),0.0); wl=exp(-dot(w,w)/(.00075*wd*wd));
  o*=1-up*(.42*dk+.66*wl*(1-.5*dk)); near=max(near,up*exp(-dot(q,q)/.05)); } return o; }
fragment float4 roadF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], TEX, texture2d<float> refl [[texture(3)]], texture2d<float> paint [[texture(8)]]){ Sky sky{skyA,skyB,f.th.sky2.w};
  float d=i.uv.x, s=i.uv.y; float3 n=normalize(i.n); float ch=charSoft(i.w,i.pos.xy,f,shadow), sh=softBig(i.w,i.pos.xy,f,shadow)*ch, cs=cloudShadow(i.w,f.cam.w,noise); float3 V=normalize(f.cam.xyz-i.w); float dist=length(f.cam.xyz-i.w);
  float fi=noise.sample(rep,float2(d,s)/1.7).r, la=noise.sample(rep,float2(d/14,s/60)).r, st=noise.sample(rep,float2(d/2.6,s/75)).g, sp=noise.sample(rep,float2(d,s)/.55).a;
  float edge=4.75+(fi-.5)*.5;
  float3 g=ground(i.w,n,i.pos.xy,f,sh,noise,sky,mat);
  float dirt=smoothstep(6.6,5.2,abs(d)+(fi-.5)*2.4); g=mix(g,light(float3(.50,.47,.42)*(.8+.4*fi),sh*cs),dirt*.75);
  // asfalt malowany jak na filmie: długie pociągnięcia pędzla, bez ziarna
  float3 a=paint.sample(rep,float2(d/9.6+.5,s/48)).rgb, a2=paint.sample(rep,float2(.5-d/9.6,s/48*.83+.41)).rgb; a=mix(a,a2,smoothstep(.485,.515,noise.sample(rep,float2(d/11+.2,s/70)).r));
  float aa=fwidth(d)+.008, ad=abs(d); a=mix(a,float3(.205,.212,.290),smoothstep(4.30-aa,4.30+aa,ad+(fi-.5)*.05));
  a=mix(a,float3(.97,.66,.09),1-smoothstep(.085,.085+aa,ad));
  float dash=d>0?1:step(fract(s/17),.80); a=mix(a,float3(.93,.95,.98),(1-smoothstep(.10,.10+aa,abs(ad-4.15)))*dash);
  float2 mu=float2(d,s)/1.35; float4 m=mat.sample(rep,mu,0); float3 rn=n; float rough=.8;
  // kałuże i mokre odcinki
  float zone=noise.sample(rep,float2(s/520,.21),level(0)).r, pat=noise.sample(rep,float2(d/26,s/85)+.13).g, pe=noise.sample(rep,float2(d/6,s/9)).r;
  float wv=zone*.95+pat*.62+pe*.16+(abs(d)>2?.02:0.0)+f.th.misc.x;
  float wet=smoothstep(.930,.955,wv), damp=max(smoothstep(.865,.945,wv),f.th.sky1.w*(.60+.28*smoothstep(.35,.65,pe)));
  float cvs=f.tB.w*smoothstep(0.0,9.0,s-f.tA.w)*smoothstep(0.0,9.0,f.tG.w-s); wet*=1-cvs; damp*=1-cvs; float3 tl=tunL(s-f.tA.w,f.tF.w,f), dry=a;
  a*=1-.40*damp*(1-.75*f.th.amb.w*f.th.sky1.w); rough=mix(rough,.24,damp*.85); { float3 am=f.th.amb.rgb*float3(.50,.54,.74)*(1-.38*f.th.amb.w); float l=sh*(.55+.45*cs); a=a*float3(.88,.93,.905)*(am+(f.th.sunC.rgb*1.10-float3(.50,.54,.74)*.92)*f.th.sunC.w*l*1.0); } a=mix(a,dry*tl*1.05,cvs);
  float nr, ao=boardAO(d,s,f,nr), t=f.cam.w; float2 rp=float2(noise.sample(rep,i.w.xz/1.9002375+t*.03).r-.5,noise.sample(rep,i.w.xz/1.3001083-t*.04).g-.5);
  float rs0=f.rider.x-s, rd0=d-f.rider.y, wk=smoothstep(.10,.55,rs0)*exp(-max(rs0,0.0)*.16)*smoothstep(3.0,9.0,f.rider.z)*f.rider.w; float vee=abs(rd0)-.10-max(rs0,0.0)*.17; rp+=float2(sin(vee*24),cos(vee*19+rs0*3))*wk*smoothstep(1.1,.0,abs(vee))*.9; float wfoam=wk*smoothstep(.16,.0,abs(vee)+(fi-.5)*.22)*wet;
  float drop=0; if(f.th.sky0.w>.01&&f.th.cl1.w<.5){ float2 rc=float2(d,s)/.40,ci=floor(rc),cf=fract(rc)-.5; float3 h=fract(sin(float3(dot(ci,float2(127.1,311.7)),dot(ci,float2(269.5,183.3)),dot(ci,float2(419.2,371.9))))*43758.5453); float ph=fract(t*1.7+h.x); float2 dl=cf-(h.yz-.5)*.45; float L=length(dl);
    drop=smoothstep(.055,.0,abs(L-ph*.30))*(1-ph)*step(h.y,f.th.sky0.w*.85)*smoothstep(26.0,9.0,dist); rp+=dl/max(L,.02)*drop*1.3; }   // kręgi od kropel
  drop*=1-cvs; rp*=1-.80*nr; float2 suv=i.pos.xy/f.misc.zw; float amp=.030/(1+dist*.10);
  rp+=(m.xy-.5)*.5*(1-wet); constexpr sampler rs(filter::linear,mip_filter::linear,address::clamp_to_edge); float3 pr=refl.sample(rs,suv+rp*float2(amp,amp*1.5),level(mix(3.2,.0,wet)+wet*(1-smoothstep(.955,1.02,wv))*1.2)).rgb;
  float3 rd=reflect(-V,normalize(n+float3(rp.x,0,rp.y)*.02)); rd.y=max(rd.y,.01);
  float3 sr=envAt(rd,mix(4.0,.5,wet),t,sky);
  float err=abs(dot(f.plane.xyz,i.w)+f.plane.w); float3 r=mix(pr,sr,smoothstep(.35,1.3,err))*mix(.74,1.0,ch);
  float fr=.42+.58*pow(1-saturate(dot(n,V)),2.0);
  float3 wc=mix(a*.62,r*float3(.90,.95,1.0),fr*.94);
  float yl=1-smoothstep(.085,.085+aa,abs(d)); wc=mix(wc,float3(.93,.70,.22),yl*.55); wc+=ggx(normalize(n+float3(rp.x,0,rp.y)*.10),V,f.sun.xyz,.10)*sh*cs*float3(.10,.09,.075); a=mix(a,wc,wet); a=mix(a,mix(a,r,fr*.30),damp*(1-wet));
  a+=wet*(1-smoothstep(.955,.966,wv))*.10; a=mix(a,float3(.95,.99,1)*(1-.4*f.th.amb.w),wfoam*.75); if(f.th.amb.w>.5){ float ls=(s-12)/43; float ld=(fract(ls+.5)-.5)*43, sd=fmod(floor((floor(ls+.5)*43+12)/620),2.0)<.5?1.0:-1.0; float q=exp(-(ld*ld+(d-5.6*sd)*(d-5.6*sd))/38); a+=float3(1.0,.74,.38)*q*(.42*(1-wet)+.10)*(1-cvs); }
  a+=drop*(.07+.13*wet)*f.th.sky0.rgb;
  if(f.th.misc.w>.02){ float sn=f.th.misc.w*smoothstep(.50,.62,noise.sample(rep,float2(d/5,s/16)).r+smoothstep(2.6,4.9,abs(d))*.30-.10)*(1-wet)*(1-cvs); a=mix(a,pbr(float3(.90,.94,1),rn,V,sh*cs,.8,.8,.03,1,f,sky),sn*.85); }
  float k=smoothstep(edge-.06,edge+.06,abs(d));
  g=mix(g,float3(.47,.48,.54)*(.9+.2*fi)*tl*(1-.45*smoothstep(.12,.04,abs(ad-5.0))),cvs); return float4(fog(mix(a,g,k)*mix(float3(1),float3(.96,.98,1.10),1-ao)*ao,i.w,f),min(ch,ao));   // cień jedzie z postacią, więc nie rozmywa się jak droga
}
fragment float4 seaF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], TEX, texture2d<float> hgt [[texture(5)]]){ Sky sky{skyA,skyB,f.th.sky2.w};
  float t=f.cam.w; float3 w=i.w; float dist=length(w-f.cam.xyz); float3 V=normalize(f.cam.xyz-w);
  float2 g=(w.xz-f.grid.xy)*f.grid.zw; float2 ge=smoothstep(0.0,.03,g)*smoothstep(1.0,.97,g); float dep=-mix(-14.0,hgt.sample(cla,g).r,ge.x*ge.y);
  // fale w czterech skalach, każda obrócona inaczej, żeby wzór się nie powtarzał (skale dzielą 7200 m)
  float2 p=w.xz, q=float2(.6*p.x+.8*p.y,-.8*p.x+.6*p.y), r=float2(.8*p.x-.6*p.y,.6*p.x+.8*p.y);
  float4 n0=noise.sample(rep,q/float2(1440,720)+t*float2(.0006,.0011)), n1=noise.sample(rep,r/float2(360,120)+t*float2(.0010,-.0052)), n2=noise.sample(rep,q/float2(96,40)+t*float2(-.004,.013)), n3=noise.sample(rep,p/float2(30,14.4)+t*float2(.011,-.024)), n4=noise.sample(rep,r/float2(9,5)+t*float2(-.03,.05));
  float fa=smoothstep(900.0,120.0,dist), fb=smoothstep(260.0,30.0,dist), hh=n0.r*.30+n1.r*.34+n2.g*.22+n3.r*.14;
  float2 sl=(n1.gb-.5)*.55+(n2.rb-.5)*.75*(.35+.65*fa)+(n3.gb-.5)*.85*fa+(n4.rg-.5)*.60*fb; float3 wn=normalize(float3(sl.x*.42,1,sl.y*.42));
  // barwa wody: głębia, przejrzyste grzbiety, płycizny
  float3 c=mix(f.th.sea0.rgb*.92,f.th.sea1.rgb,smoothstep(.44,.60,hh)); c=mix(c,f.th.sea2.rgb,smoothstep(.55,.66,hh+.10*(n3.r-.5))*.50*(.4+.6*fa));
  float sh=smoothstep(10.0,1.2,dep+(n2.r-.5)*2.5); c=mix(c,f.th.sea3.rgb,sh*.85); c*=.80+.20*cloudShadow(w,t,noise);
  // odbicie nieba i chmur
  float3 R=reflect(-V,wn); R.y=abs(R.y)+.02; float fr=.03+.97*pow(1-saturate(dot(wn,V)),4.0); float3 rc=envAt(normalize(R),mix(2.5,4.5,smoothstep(80.0,900.0,dist)),t,sky); c=mix(c,rc,min(fr,.40)*(1-.5*sh)); c*=.86+.30*smoothstep(.30,.70,n1.r*.55+n2.g*.45);
  // jasne kreski grzbietów, grzywy i piana przy brzegu
  float3 W=float3(.97,1,1)*(1-.55*f.th.amb.w); float cr=1-abs(n2.r*.5+n3.g*.5-.5)*2; c=mix(c,W,smoothstep(.86,.97,cr)*smoothstep(.44,.58,n1.g)*smoothstep(1100.0,150.0,dist)*.50);
  c=mix(c,W,smoothstep(.565,.62,n1.r*.35+n2.b*.30+n3.b*.35)*smoothstep(.42,.54,n4.g*.5+n3.r*.5)*smoothstep(1200.0,200.0,dist)*.85);
  float d2=dep+(n3.r-.5)*1.1+(n2.r-.5)*1.4, ph=fract(d2*.34+t*.13), roll=smoothstep(.70,.95,ph)*smoothstep(1.0,.975,ph)*smoothstep(.38,.56,n4.g*.45+n2.b*.55)*smoothstep(6.5,1.5,dep); c=mix(c,W,saturate(roll)*.85*smoothstep(700.0,200.0,dist));
  c=mix(c,W,smoothstep(1.1,.30,dep+sin(t*.7+n2.r*14)*.28+(n3.g-.5)*1.3)*.95);
  // ścieżka słońca z iskier
  float3 gn=normalize(float3(sl.x*.75,1,sl.y*.75)); float sp=pow(saturate(dot(reflect(-V,gn),f.sun.xyz)),70.0); c+=(smoothstep(.22,.60,sp)*.95+sp*.45)*f.th.sunC.rgb*f.th.sunC.w;
  float fw=f.th.fogC.w, k=max(smoothstep(500.0,8000.0,dist)*.75,1-exp(-fw*max(0.0,dist-35)/220)); return float4(mix(c,mix(f.th.fogC.rgb,f.th.sky0.rgb,.45),k),1);
}
fragment float4 propF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], TEX){ Sky sky{skyA,skyB,f.th.sky2.w};
  CLIP if(i.c.a>2.5&&i.c.a<3.5){ float y=i.c.r,len=i.c.g,sa=i.uv.y,u=i.uv.x; float2 q=float2(u/.62,sa/1.24+.5*step(1.0,fmod(floor(u/.62),2.0))),aq=fwidth(q),e=abs(fract(q-.5)-.5); float gr=noise.sample(rep,float2(sa/37,u/9)).r, joint=1-smoothstep(.0,.05,min(e.x,e.y)-max(aq.x,aq.y)*.2)*1.0; joint*=smoothstep(.5,.15,max(aq.x,aq.y));
    float3 tile=mix(float3(.84,.83,.76),float3(.58,.58,.56),joint*.7), up=float3(.42,.44,.52)*(1-.35*smoothstep(.10,.03,abs(fract(sa/6)-.5))); tile=mix(tile,float3(.13,.38,.62),smoothstep(.02,.0,abs(y-1.25)-.10)); float3 b=mix(tile,up,smoothstep(2.28,2.34,y)); b*=.78+.42*smoothstep(.35,.65,gr);
    float lx=abs(y-5.78); return float4(fog(b*(tunL(sa,len,f)*(y>2.3?.72:1.0)+float3(1.0,.72,.36)*exp(-lx*lx*2.2)*(.25+.45*pow(.5+.5*cos((sa-6)*M_PI_F/6),3.0))),i.w,f),1); }
  if(i.c.a>6.5) return float4(fog(i.c.rgb*mix(f.th.sunC.rgb,f.th.sky0.rgb,.45)*(1-.55*f.th.amb.w),i.w,f),1);
  if(i.c.a>4.5&&i.c.a<5.5){ float3 V=normalize(f.cam.xyz-i.w),n=normalize(i.n); float3 r=envAt(reflect(-V,n),2.0,f.cam.w,sky); float3 day=mix(float3(.12,.17,.24),r,.35+.5*pow(1-saturate(dot(n,V)),3.0)); float fl=noise.sample(rep,i.w.xz*.21).r; float on=smoothstep(.30,.75,f.th.amb.w)*step(.36,fl); return float4(fog(mix(day,i.c.rgb*1.75,on),i.w,f),1); }
  if(i.c.a>1.5&&i.c.a<5.5) return float4(i.c.rgb*mix(f.th.amb.w>.5?2.2:.9,2.1,cover(i.w,f)),1); float3 n=normalize(i.n),V=normalize(f.cam.xyz-i.w); float sh=f.misc.y>.5?shadowAt(i.w,f,shadow):softShadow(i.w+n*.03,i.pos.xy,f,shadow); bool bark=i.c.r<.36&&i.c.g<.27; float2 u=bark?float2(atan2(i.n.x,i.n.z)*.35,i.b.y*.42):float2(i.w.x+i.w.z,i.w.y)*.8;
  float4 m=mat.sample(rep,u,bark?3:1); n=nmap(n,i.w,u,m.xy,bark?1.1:.16); float met=smoothstep(.15,.4,i.c.b-i.c.r);
  return float4(fog(tunC(pbr(i.c.rgb*(bark?.55+.65*m.a:.88+.16*m.a),n,V,sh,smoothstep(-.02,.45,dot(n,f.sun.xyz)),bark?.95:mix(.62,.34,met),bark?.03:mix(.05,.22,met),m.a,f,sky),i.w,f),i.w,f),1); }
fragment float4 tuftF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], TEX){ Sky sky{skyA,skyB,f.th.sky2.w};
  float sh=shadowAt(i.w,f,shadow)*cloudShadow(i.w,f.cam.w,noise); float v; float3 c=groundAlb(f,i.w,1,v,noise)*(.8+.4*i.c.g); c=mix(c*float3(.44,.52,.55),c*1.18,i.uv.y); float3 V=normalize(f.cam.xyz-i.w);
  c=c*mix(ambient(float3(0,1,0),f,sky),f.th.sunC.rgb,sh*.85)+c*float3(1,1.05,.3)*pow(saturate(dot(-V,f.sun.xyz)*.5+.5),3.0)*i.uv.y*sh*.6; return float4(fog(c,i.w,f),.88); }
fragment float4 wireF(VO i [[stage_in]], constant Frame& f [[buffer(1)]]){ CLIP return float4(fog(i.c.rgb,i.w,f),-3); }
static float4 leafCol(VO i, constant Frame& f, texture2d<float> noise, depth2d<float> shadow, texture2d<float> leaf){
  float lod=leaf.calculate_clamped_lod(cla,i.uv), calm=1-.70*smoothstep(1.4,3.4,lod);   // z daleka spokojniejsze cieniowanie, bez migotania pojedynczych liści
  float a=leaf.sample(cla,i.uv).r*(1+lod*.22); float sp=floor(i.c.w*.5); i.c.w-=sp*2;
  if(lod>2.2){ float2 q=i.uv*2-1; float e=.70+.09*sin(5*atan2(q.y,q.x)+i.c.z*12)+.05*sin(9*atan2(q.y,q.x)+i.c.z*31); a=mix(a,.45+(e-length(q))*1.3,smoothstep(2.2,3.6,lod)); }   // z daleka zaokrąglone kępki zamiast rozmytej plamy
  if(sp>.5&&sp<1.5){ float2 q=i.uv*2-1; float an=atan2(q.y,q.x); a=mix(max(.0,.45+(.62+.30*sin(an*11+i.c.z*20)-length(q))*1.4),a,smoothstep(1.2,3.0,lod)); }
  float3 n=normalize(i.n); float sh=shadowAt(i.w+f.sun.xyz*.9,f,shadow);
  float l=dot(n,f.sun.xyz)*.55+i.c.y*.42+((i.c.z-.5)*.34+(i.uv.y<.5?.05:-.05))*calm; l-=(1-sh)*.30; l-=(1-cloudShadow(i.w,f.cam.w,noise))*.22;
  float3 c=mix(f.th.f0.rgb,f.th.f1.rgb,smoothstep(.0,.08,l));
  c=mix(c,f.th.f2.rgb,smoothstep(.24,.30,l)); c=mix(c,f.th.f3.rgb,smoothstep(.50,.56,l)); c=mix(c,f.th.f4.rgb,smoothstep(.73,.78,l)); c*=mix(float3(1),f.th.sunC.rgb,.6)*(1-.25*f.th.amb.w);
  float3 V=normalize(f.cam.xyz-i.w); c+=f.th.f3.rgb*pow(saturate(dot(-V,f.sun.xyz)*.5+.5),2.5)*(1-abs(l-.45))*(.35+.65*sh)*(.4+.6*i.c.z)*.55; c*=.80+.20*smoothstep(.0,.45,i.c.y);
  if(sp>.5){ float g=dot(c,float3(.3,.59,.11)); float3 ev=sp<1.5?float3(.50,1.08,.74)*g*.86:float3(.88,1.16,.42)*g*1.04; c=mix(c,ev,.80*(1-.75*smoothstep(.70,.80,l)*step(.6,f.th.f4.b))*(1-.94*f.th.mtn.w)); }
  c*=mix(float3(.86,.95,1.08),float3(1.12,1.04,.86),i.c.w);
  return float4(fog(c,i.w,f),a);
}
fragment float4 leafF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], TEX, texture2d<float> leaf [[texture(4)]]){ Sky sky{skyA,skyB,f.th.sky2.w};
  float4 c=leafCol(i,f,noise,shadow,leaf); float a=saturate((c.a-.45)/max(fwidth(c.a),.02)+.5); if(a<.05) discard_fragment(); return float4(c.rgb,a); }
fragment float4 leafMirrorF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], TEX, texture2d<float> leaf [[texture(4)]]){ Sky sky{skyA,skyB,f.th.sky2.w};
  CLIP float4 c=leafCol(i,f,noise,shadow,leaf); if(c.a<.45) discard_fragment(); return float4(c.rgb,1); }
struct CO{ float4 c [[color(0)]]; uint m [[sample_mask]]; };
static bool hid(float3 b,float cat){ return cat<.1&&b.y>.735&&b.y<1.01&&abs(b.x)<.25; }
static float lum(float3 c){ return dot(c,float3(.3,.59,.11)); }
fragment CO charF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], constant float4* pal [[buffer(3)]], TEX, texture2d<float> atlas [[texture(7)]]){ Sky sky{skyA,skyB,f.th.sky2.w};
  if(f.misc.y>.5 && dot(f.plane.xyz,i.w)+f.plane.w<0) discard_fragment(); float cat=i.c.z; if(hid(i.b,cat)) discard_fragment(); int mi=int(i.c.w+.5)*2; float4 tx=cat>4.5?float4(1):atlas.sample(rep,i.uv); float a=cat<.5||cat>4.5?1:tx.a; if(a<.12) discard_fragment();
  float3 n=normalize(i.n),V=normalize(f.cam.xyz-i.w),L=f.sun.xyz; if(dot(n,V)<0) n=normalize(n-V*dot(n,V)*1.02); float3 b=tx.rgb*pal[mi].rgb; if(cat>.5&&cat<1.5) { b=mix(float3(lum(b)),b,.42)*1.7+float3(.020,.018,.034); }
  if(pal[mi+1].w>120&&pal[mi+1].w<150) b=pal[mi+1].rgb*(cat>3.5?.25+1.6*lum(tx.rgb):.20+.95*lum(tx.rgb));   // przefarbowane ubranie
  else if(pal[mi+1].w>150) b=tx.rgb*pal[mi].rgb;   // włosy we własnych kolorach z tekstury
  else if(pal[mi+1].w>50){ float3 o=pal[mi+1].rgb; if(cat<1.5) b=o*(.50+.62*smoothstep(.05,.75,lum(tx.rgb))); else { float hi=max(tx.r,max(tx.g,tx.b)), lo=min(tx.r,min(tx.g,tx.b)); b=mix(b,o*(.45+1.5*lum(tx.rgb)),smoothstep(.22,.45,(hi-lo)/max(hi,.02))*step(.08,hi)); } }
  if(cat>4.5){ float2 u=abs(n.x)>.7?i.b.zy:i.b.xy; float4 wr=mat.sample(rep,u*2.1,4); n=nmap(n,i.w,u*2.1,wr.xy,.8); b*=.75+.35*wr.a; }
  float sh=f.misc.y>.5?shadowAt(i.w+n*.03,f,shadow):softShadow(i.w+n*.025,i.pos.xy,f,shadow); bool skin=cat<.5||(cat>3.5&&cat<4.5); float d=dot(n,L); if(cat>3.5&&cat<4.5){ d=.35; sh=mix(sh,1.0,.5); }
  float l=smoothstep(.0,skin?.16:.09,d)*sh; float3 sm=skin?float3(.90,.74,.80):cat<1.5?float3(.60,.60,.86):float3(.56,.60,.86); float3 am=ambient(n,f,sky); am=mix(float3(1),am/max(lum(am),.05)*clamp(lum(am)*1.75,.35,1.15),.62);
  float3 c=b*mix(sm*am,f.th.sunC.rgb,l); if(skin) c+=b*float3(.16,.015,.0)*l*(1-l)*4*.6+b*float3(1,.30,.18)*pow(saturate(dot(-V,L)*.5+.5),3.0)*pow(1-saturate(dot(n,V)),2.0)*.4*sh;   // SSS
  if(cat>.5&&cat<1.5){ float3 H=normalize(L+V); float r=1-abs(dot(normalize(cross(n,float3(1,0,.15))),H)); c+=smoothstep(.80,.93,r+(noise.sample(rep,i.b.xz*14).r-.5)*.22)*l*float3(.30,.34,.50)*.55; }
  if(cat>1.5&&cat<2.5){ float g=smoothstep(.93,.97,dot(n,normalize(L+V))); c+=g*.16*sh; }
  float rim=smoothstep(.60,.74,1-saturate(dot(n,V)))*saturate(n.y*.5+.6)*(.35+.65*sh); c+=rim*mix(f.th.sky0.rgb,f.th.sunC.rgb,.4)*(skin?.12:.17);
  c=tunC(c,i.w,f); CO o; o.c=float4(c,0); o.m=a>.94?0xFu:(1u<<uint(clamp(a*4.0+.5,1.0,4.0)))-1; return o; }
fragment float4 inkF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], texture2d<float> atlas [[texture(7)]]){ if(i.b.x<5){ if(hid(i.b,i.c.z)) discard_fragment(); if(i.c.z>.5&&i.c.z<3.5&&atlas.sample(rep,i.uv).a<.6) discard_fragment(); return float4(.045,.05,.15,0); } return float4(.05,.06,.16,1); }
fragment void skinShF(VO i [[stage_in]], texture2d<float> atlas [[texture(7)]]){ if(hid(i.b,i.c.z)||(i.c.z>.5&&i.c.z<4.5&&atlas.sample(rep,i.uv).a<.5)) discard_fragment(); }
// auta, pachołki, deska
fragment float4 carF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], TEX){ Sky sky{skyA,skyB,f.th.sky2.w};
  CLIP float3 n=normalize(i.n),V=normalize(f.cam.xyz-i.w),b=i.c.rgb; float id=i.c.a; if(id>62.5&&id<63.5) return float4(b*(f.th.amb.w>.5?2.6:1.05),1); float sh=f.misc.y>.5?shadowAt(i.w+n*.03,f,shadow):softShadow(i.w+n*.03,i.pos.xy,f,shadow), l=smoothstep(.0,.12,dot(n,f.sun.xyz)); float3 c;
  if(id<59.5){ float2 q=float2(i.b.y-.045,i.b.z-(i.b.z<0?-.29:.29)); float an=fract(atan2(q.x,q.y)/6.2832*3), r=length(q), fast=saturate(id-58), e=mix(.03,.16,fast); float st=smoothstep(.5+e,.5-e,abs(an-.5)*2+.12); b=mix(b,float3(1,.93,.96),st*mix(.80,.42,fast)*step(.026,r)); b=mix(b,b*.45,(1-st)*step(r,.026)*.8); c=pbr(b,n,V,sh,l,.38,.05,1,f,sky); return float4(tunC(c,i.w,f),0); }
  if(id<60.5){ if(n.y>.5&&i.b.y>.11) b*=.86+.22*mat.sample(rep,float2(i.b.x*2.2,i.b.z*.5),3).a; c=pbr(b,n,V,sh,l,.38,.05,1,f,sky); return float4(tunC(c,i.w,f),0); }
  if(id<61.5){ c=pbr(b,n,V,sh,l,.20,.055,mix(.75,1.0,smoothstep(.2,.7,i.b.y)),f,sky); c+=smoothstep(.965,.985,dot(n,normalize(f.sun.xyz+V)))*.55*sh; }
  else if(id<62.5){ float3 r=envAt(reflect(-V,n),1.2,f.cam.w,sky); c=mix(b,r,.30+.55*pow(1-saturate(dot(n,V)),2.0)); c+=smoothstep(.02,.0,abs(fract((i.b.z+i.b.y*.9)*1.1)-.5)-.10)*.07; }
  else c=pbr(b,n,V,sh,l,.75,.04,1,f,sky);
  return float4(fog(tunC(c,i.w,f),i.w,f),1); }

struct QO{float4 pos [[position]]; float2 q; float4 c;};
vertex QO partV(uint v [[vertex_id]], uint i [[instance_id]], const device Part* P [[buffer(0)]], constant Frame& f [[buffer(1)]]){
  float2 q=float2(v&1,v>>1)*2-1; float3 R=normalize(f.R.xyz),U=normalize(f.U.xyz),vel=P[i].v.xyz; float2 d=float2(dot(vel,R),dot(vel,U)); float L=length(d); d=L>.01?d/L:float2(0,1); float st=1+min(L*P[i].v.w,5.0);
  float nr=length(P[i].ps.xyz-f.cam.xyz); float2 e=d*q.y*st+float2(d.y,-d.x)*q.x; float3 w=P[i].ps.xyz+(R*e.x+U*e.y)*P[i].ps.w; QO o; o.pos=f.vp*float4(w,1); o.q=q;o.c=P[i].c; o.c.rgb*=mix(float3(1),f.th.sky0.rgb,.30)*(1-.55*f.th.amb.w); o.c.a*=smoothstep(.45,1.5,nr); return o; }
fragment float4 partF(QO i [[stage_in]]){ float r=length(i.q);
  if(i.c.a<1.5) return float4(i.c.rgb,i.c.a*smoothstep(1.0,.35,r));
  // płatek albo listek: ostry brzeg, ciemniejsza obwódka jak w mandze, jasna żyłka i wcięcie na czubku
  float2 q=i.q; float d=length(float2(q.x,q.y*(1.0+.35*q.x*q.x))), notch=smoothstep(.0,.30,length(q-float2(1.08,0))-.12), e=max(fwidth(d),.04);
  float3 c=i.c.rgb*(1.06-.22*smoothstep(.2,-1.0,q.x)); c=mix(c,c*float3(.62,.45,.55),smoothstep(.62,.92,d)); c+=.22*smoothstep(.09,.0,abs(q.y))*step(q.x,.55);
  return float4(c,(i.c.a-2)*(1-smoothstep(.94-e,.94+e,d))*notch); }
// tafla wody z kółek: cienka zasłona, która rwie się w koronkę i opada
struct WS{ float4x4 M; float4 par,par2; float4 h[6]; };
struct WO{ float4 pos [[position]]; float3 w; float2 au; float s; float k; float ax; };
vertex WO sprayV(uint v [[vertex_id]], uint i [[instance_id]], const device WS* W [[buffer(0)]], constant Frame& f [[buffer(1)]]){
  WS w=W[i]; uint c=v/6, n=v%6; uint x=c%23+(n==1||n==2||n==4?1:0), y=c/23+(n==2||n==4||n==5?1:0); float a=w.par2.z*float(x)/23, u=float(y)/7, q=w.par2.x, V=w.par.w, sl=w.par2.w;
  float se=w.par2.y-V*a, wob=sin(se*7.1+w.par.y*9)*.5+sin(se*17.3+w.par.y*5)*.35; float lat=(.70+3.3*pow(u,.8))*(.08+1.42*q)*(1+.55*sl)*(1+.16*wob), up=(1.9*u*(1.25-.35*u)+.12)*(.08+1.42*q)*(1+.35*sl)*(1+.22*wob);
  float3 p=float3(w.par.x+w.par.z*(.02+lat*a),max(.004,up*a-4.9*a*a*(.35+.65*u)),w.par.y+.05+V*a*(.52+.22*(1-u))); float4 P=w.M*float4(p,1); WO o; o.w=P.xyz;o.pos=f.vp*P;o.au=float2(a/w.par2.z,u);o.s=se;o.k=w.h[x/4][x%4]*smoothstep(0.0,.50,q)*(1+.4*sl)*smoothstep(2.3,1.2,V*a*.6);o.ax=w.par.y*3.7+w.par.z; return o; }
fragment float4 sprayF(WO i [[stage_in]], constant Frame& f [[buffer(1)]], texture2d<float> noise [[texture(0)]], depth2d<float> shadow [[texture(1)]], texture2d<float> skyA [[texture(2)]], texture2d<float> skyB [[texture(9)]]){ Sky sky{skyA,skyB,f.th.sky2.w};
  float a=i.au.x,u=i.au.y; float n=noise.sample(rep,float2(i.s*.55+i.ax,u*.22+a*.10)).r*.55+noise.sample(rep,float2(i.s*2.1,u*.75-a*.25+i.ax)).r*.45; float t=.30+.24*a+.09*u; float body=smoothstep(t-.015,t+.05,n), rim=body*(1-smoothstep(t+.03,t+.11,n));
  float al=body*(.42+.30*u+.45*rim)*i.k*smoothstep(.0,.05,a+u*.04)*(1-smoothstep(.55,1.0,a))*(1-smoothstep(.90,1.0,u)*.6); float d=length(i.w-f.cam.xyz); al*=smoothstep(.45,1.5,d); if(al<.01) discard_fragment();
  float3 V=normalize(f.cam.xyz-i.w); float3 c=mix(skyCol(.10,f),f.th.cl2.rgb*1.08,saturate(.22+.75*rim+.22*u)); float sh=shadowAt(i.w,f,shadow); c*=(.72+.34*sh)*(1-.35*f.th.amb.w); c+=f.th.sunC.rgb*pow(saturate(dot(-V,f.sun.xyz)),6.0)*.35*sh; return float4(c,saturate(al)); }
// liście i pyłki niesione wiatrem wokół kamery
vertex QO ambV(uint v [[vertex_id]], uint i [[instance_id]], constant Frame& f [[buffer(1)]], depth2d<float> shadow [[texture(1)]]){
  float2 q=float2(v&1,v>>1)*2-1; float4 h=fract(sin(float4(i*12.9898,i*78.233,i*37.719,i*93.989))*43758.5453); int kd=int(f.th.misc.y+.5); bool leaf=kd==1?i<460:i<90; float gus=.3+.7*smoothstep(.1,.8,sin(f.cam.w*.55+float(i%3)*.4)); if(kd>=2) leaf=false; float t=f.cam.w; float3 B=float3(34,9,34);
  float3 p=h.xyz*B+(kd==2?float3(1.6,-1.9,.8):float3(2.6,kd==1?-.8:-.35,1.1))*t*(.6+.7*h.w)+float3(sin(t*1.3+h.w*40),sin(t*1.7+h.x*40)*.6,cos(t*1.1+h.y*40))*.35; float3 o0=f.cam.xyz-float3(B.x*.5,2.2,B.z*.5); p=o0+fract((p-o0)/B)*B;
  float a=t*(1.5+3*h.x)+h.y*20; float3 X=float3(cos(a),sin(a*.7)*.6,sin(a)),Y=normalize(cross(X,float3(.3,1,.2))); if(!leaf){ X=normalize(f.R.xyz);Y=normalize(f.U.xyz); }
  float s=leaf?(kd==1?.034+.026*h.z:.026+.02*h.z):kd==2?.010+.020*h.z:kd==3?.012+.012*h.z:.0035+.005*h.z; float3 w=p+(X*q.x*1.7+Y*q.y)*s; float dd=length(w-f.cam.xyz), sh=shadowAt(p,f,shadow); QO o; o.pos=f.vp*float4(w,1); o.q=q;
  o.c=kd==2?float4(float3(.98,.99,1),.9*smoothstep(.6,1.6,dd)*smoothstep(17.0,12.0,dd)):kd==3?float4(1.5,1.6,.6,smoothstep(.5,.9,f.th.amb.w)*(i<60?1.0:.0)*smoothstep(.3,1.0,sin(t*1.4+h.x*30))*smoothstep(1.0,3.0,dd)*smoothstep(17.0,12.0,dd)):leaf?float4((kd==1?mix(float3(.98,.66,.78),float3(1.1,.88,.94),h.w):mix(float3(.42,.62,.16),float3(.93,.78,.26),h.w))*(.55+.5*sh),smoothstep(.8,1.8,dd)*smoothstep(17.0,13.0,dd)):float4(1,.98,.86,.75*sh*smoothstep(.8,2.0,dd)*smoothstep(15.0,8.0,dd)); if(leaf&&kd==1) o.c.a*=gus; o.c.a*=(1-f.th.cl0.w)*(1-cover(w,f)); if(leaf) o.c.a+=2; return o; }

// deszcz albo śnieżyca: smugi ustawione zgodnie z ruchem kropli względem kamery
struct RO{float4 pos [[position]]; float2 q; float4 c;};
vertex RO rainV(uint v [[vertex_id]], uint i [[instance_id]], constant Frame& f [[buffer(1)]], constant float4& cv [[buffer(3)]]){
  float2 q=float2(v&1,v>>1)*2-1; float4 h=fract(sin(float4(i*12.9898,i*78.233,i*37.719,i*93.989))*43758.5453); bool sn=f.th.cl1.w>.5; float t=f.cam.w; float3 B=sn?float3(26,11,26):float3(22,12,22), vel=(sn?float3(4.2,-3.0,1.6):float3(1.8,-11.0,1.0))*(.85+.3*h.w);
  float3 p=h.xyz*B+vel*t; if(sn) p+=float3(sin(t*1.9+h.w*40),sin(t*2.3+h.x*40)*.5,cos(t*1.6+h.y*40))*.4; float3 o0=f.cam.xyz+f.F.xyz*B.x*.32-B*float3(.5,.42,.5); p=o0+fract((p-o0)/B)*B;
  float3 rel=vel-cv.xyz; float3 e=rel*(sn?.006:.018); float3 to=p-f.cam.xyz; float dd=length(to); float3 sd=normalize(cross(rel,to)); float w=sn?.010+.016*h.z:.0045+.0009*dd; float3 P=p+e*q.y+sd*w*q.x;
  RO o; o.pos=f.vp*float4(P,1); o.q=q; o.c=float4(sn?float3(.97,.98,1)*(1-.35*f.th.amb.w):mix(f.th.sky0.rgb,float3(1),.60)*(1-.35*f.th.amb.w),(sn?.85:.62)*smoothstep(.7,2.4,dd)*smoothstep(15.0,8.0,dd)); o.c.a*=1-cover(P,f); return o; }
fragment float4 rainF(RO i [[stage_in]]){ float a=(1-i.q.x*i.q.x)*(1-pow(abs(i.q.y),3.0)); return float4(i.c.rgb,i.c.a*a); }

// ---------- obraz końcowy ----------
fragment float4 brightF(FSO i [[stage_in]], texture2d<float> s [[texture(0)]]){ float3 c=min(s.sample(cla,i.uv).rgb,1.2); float l=dot(c,float3(.3,.55,.15)); return float4(c*smoothstep(.78,1.0,l),1); }
static float sm_cmp(depth2d<float> sm,float2 uv,float z){ return sm.sample_compare(cmpS,uv*BIG,z-.001); }
static float linZ(float z){ return z>0?.12/z:4000.0; }
static float3 posAt(float2 uv, constant Frame& f, depth2d<float> dt){ float2 n=(uv*2-1)*float2(1,-1); return (f.F.xyz+n.x*f.R.xyz+n.y*f.U.xyz)*linZ(dt.sample(nea,uv)); }
fragment float4 gtF(FSO i [[stage_in]], constant Frame& f [[buffer(1)]], depth2d<float> dt [[texture(0)]], depth2d<float> shadow [[texture(1)]], texture2d<float> noise [[texture(2)]]){
  float2 uv=i.uv,px=1/f.misc.zw*2; float3 P=posAt(uv,f,dt); float lin=dot(P,f.F.xyz), g=ign(i.pos.xy), ao=1;
  if(lin<130){ float3 a=posAt(uv+float2(px.x,0),f,dt)-P,b=P-posAt(uv-float2(px.x,0),f,dt),c=posAt(uv+float2(0,px.y),f,dt)-P,d=P-posAt(uv-float2(0,px.y),f,dt); float3 n=normalize(cross(length(c)<length(d)?c:d,length(a)<length(b)?a:b)); if(dot(n,P)>0) n=-n;
    float R=mix(.55,1.6,smoothstep(6.0,50.0,lin)), ur=min(R/(lin*2*length(f.U.xyz)),.16), asp=f.misc.w/f.misc.z, occ=0;
    for(int k=0;k<11;k++){ float2 o=vogel(k,11,g)*ur; o.x*=asp; float3 v=posAt(uv+o,f,dt)-P; float L=length(v); occ+=saturate(dot(v,n)/max(L,1e-4)-.12-.002*lin/max(L,.05)*.4)*smoothstep(R*1.5,R*.4,L); }
    ao=mix(saturate(1-1.75*occ/11),1.0,smoothstep(60.0,130.0,lin)); }
  float far=min(length(P),62.0); float3 D=normalize(P),st=D*far/14; float acc=0; for(int k=0;k<14;k++){ float3 w=f.cam.xyz+st*(k+g); float4 q=f.svp*float4(w,1); float2 su=q.xy*float2(.5,-.5)+.5; float l=(any(su<.01)||any(su>.99))?1:sm_cmp(shadow,su,q.z); acc+=l*exp(-max(0.0,w.y-f.cam.y)*.10); }
  float ph=.35+1.5*pow(saturate(dot(D,f.sun.xyz)*.5+.5),3.0); return float4(ao,acc/14*(1-exp(-far/75))*ph,lin,1); }
fragment float4 gtBlurF(FSO i [[stage_in]], texture2d<float> s [[texture(0)]]){ float2 px=1/float2(s.get_width(),s.get_height()); float z=s.sample(nea,i.uv).z; float3 a=0; for(int y=0;y<4;y++)for(int x=0;x<4;x++){ float3 q=s.sample(nea,i.uv+(float2(x,y)-1.5)*px*1.15).xyz; float w=exp(-abs(q.z-z)/(z*.04+.05)); a+=float3(q.xy,1)*w; } return float4(a.xy/max(a.z,.001),z,1); }
fragment float4 kuwF(FSO i [[stage_in]], constant int& kn [[buffer(0)]], texture2d<float> s [[texture(0)]]){ float kh=s.get_height(); float2 px=1.35*(kh<700?max(kh/700,.35):kh>1300?min(kh/1300,1.7):1.0)/float2(s.get_width(),kh); float4 m0=s.sample(cla,i.uv); if(m0.a<.75) return m0; float4 acc=0; float kst=kn<3?1.6:1;
  for(int q=0;q<4;q++){ float2 sg=float2(q&1,q>>1)*2-1; float3 a=0,b=0; for(int y=0;y<kn;y++)for(int x=0;x<kn;x++){ float3 c=min(s.sample(cla,i.uv+float2(x,y)*sg*px*kst).rgb,2.0); a+=c; b+=c*c; } a/=kn*kn; b=abs(b/(kn*kn)-a*a); float w=1/(1+pow(dot(b,float3(1))*900,3.0)); acc+=float4(a,1)*(w+1e-5); } return float4(acc.rgb/acc.w,m0.a); }
// mangowa kreska: tusz na krawędziach głębi (obrysy i załamania) i na wyraźnych granicach koloru; grubość lekko faluje jak spod pędzelka
static float inkLine(float2 uv, constant Frame& f, texture2d<float> s, depth2d<float> dt, texture2d<float> bl){ float w=f.q2.x; float2 px=1/f.misc.zw; float h=f.misc.w; float2 g=uv*float2(f.misc.z/h,1); float wob=.5+.5*sin(g.x*23+sin(g.y*31)*1.7)*sin(g.y*19+sin(g.x*27)*1.3); float t=max(.75,h/1080*(.62+.55*wob)*w);
  float2 a=float2(px.x,0)*t,b=float2(0,px.y)*t,c=px*t*.72,d=float2(c.x,-c.y); float z0=dt.sample(nea,uv); float4 z1=float4(dt.sample(nea,uv-a),dt.sample(nea,uv+a),dt.sample(nea,uv-b),dt.sample(nea,uv+b)), z2=float4(dt.sample(nea,uv-c),dt.sample(nea,uv+c),dt.sample(nea,uv-d),dt.sample(nea,uv+d));
  float zm=max(z0,max(max(max(z1.x,z1.y),max(z1.z,z1.w)),max(max(z2.x,z2.y),max(z2.z,z2.w)))); float e=0; float lin=1e4; if(zm>1e-7){ float4 l=abs(float4(z1.x+z1.y,z1.z+z1.w,z2.x+z2.y,z2.z+z2.w)-2*z0)/zm; lin=length(posAt(uv,f,dt)); float th=mix(.045,.16,smoothstep(12.0,90.0,lin)); e=smoothstep(th,th*2.4,max(max(l.x,l.y),max(l.z,l.w))); }
  #define LM(o) dot(min(s.sample(cla,uv+(o)).rgb,1.3),float3(.3,.59,.11))
  float x=LM(a)-LM(-a), y=LM(b)-LM(-b), u=LM(c)-LM(-c), v=LM(d)-LM(-d); float ce=sqrt(x*x+y*y+.5*(u*u+v*v)); float sky=step(z0,1e-7); ce=smoothstep(mix(.20,.13,sky),mix(.42,.34,sky),ce)*mix(.62,.40,sky); float fade=mix(1.0,.50,smoothstep(60.0,420.0,min(lin,419.0))*(1-sky)); float ga=min(s.sample(cla,uv).a,min(s.sample(cla,uv+b*1.5).a,s.sample(cla,uv-b*1.5).a)), gr=smoothstep(.985,.93,ga)*step(.8,ga); return saturate(max(e*fade,ce)*(1-.74*gr)); }
fragment float4 postF(FSO i [[stage_in]], constant Frame& f [[buffer(1)]], texture2d<float> s [[texture(0)]], texture2d<float> bl [[texture(1)]], texture2d<float> gt [[texture(2)]], depth2d<float> dt [[texture(3)]]){
  float2 uv=i.uv; float dropL=0; float asp=f.misc.z/f.misc.w;
  if(f.fx.z>.02){ for(int k=0;k<2;k++){ float2 gs=k==0?float2(7*asp,7):float2(15*asp,15); float2 q=uv*gs+k*3.3, id=floor(q); float h=fract(sin(dot(id,float2(12.9898,78.233))+k*7.0)*43758.5453), h2=fract(h*91.7), h3=fract(h*37.3); float T=f.cam.w*(.16+.20*h2)+h*9, ag=fract(T); float on=step(fract(sin(floor(T)*9.1+h*51)*4375.5),.17*f.fx.z*smoothstep(.10,.55,length((id+.5-k*3.3)/gs-.5)));
      float2 o=fract(q)-.5-(float2(h2,h3)-.5)*.45; o.y-=ag*ag*.12; o.y*=o.y<0?.72:1.0; float R=(.09+.13*h3)*smoothstep(.0,.05,ag)*smoothstep(1.0,.65,ag); float r=length(o); if(on>.5&&r<R){ float b=r/R; uv-=o/gs*(2.2*b*b+.35); dropL+=(smoothstep(.45,1.0,b)*(o.y<0?-.10:.16)); } } uv=clamp(uv,.002,.998); }
  float4 m=s.sample(cla,uv); float3 P=posAt(uv,f,dt);
  // rozmycie ruchu z prawdziwego przesunięcia każdego piksela między klatkami
  float4 pp=f.pvp*float4(f.cam.xyz+P,1); float2 pu=pp.xy/pp.w*float2(.5,-.5)+.5, vel=(uv-pu)*.42*saturate(m.a); float vl=length(vel); vel*=min(1.0,.020/max(vl,1e-5)); float3 col=m.rgb; float ws=1;
  int bn=int(f.q.z); if(vl>.0006&&bn>0){ float g=ign(i.pos.xy)-.5; for(int k=0;k<bn;k++){ float4 q=s.sample(cla,uv+vel*((k+.5+g*.9)/bn-.5)); float w=saturate(q.a)+.001; col+=q.rgb*w; ws+=w; } } col/=ws;
  float2 px=1/f.misc.zw; float3 bx=(s.sample(cla,uv+float2(px.x,0)).rgb+s.sample(cla,uv-float2(px.x,0)).rgb+s.sample(cla,uv+float2(0,px.y)).rgb+s.sample(cla,uv-float2(0,px.y)).rgb)*.25; col+=clamp(m.rgb-bx,-.12,.12)*.35*smoothstep(.006,.0,vl);
  float2 gv=f.q.y>.5?gt.sample(cla,uv).xy:float2(1,0); gv.x=mix(gv.x,1.0,smoothstep(140.0,320.0,length(P))); col*=mix(float3(.30,.36,.52),float3(1),mix(1.0,gv.x,.85)); col=mix(col,float3(1.0,.95,.80),saturate(gv.y*.32*saturate(f.th.sunC.w*1.43)));
  col+=bl.sample(cla,uv).rgb*.20; col+=dropL;
  int rn=int(f.q.w); if(f.fx2.z>.01&&rn>0){ float2 dv=(f.fx2.xy-uv)*.62; float g=ign(i.pos.xy+5); float3 r=0; float w=1,ws2=0; for(int k=0;k<rn;k++){ float2 q=uv+dv*((k+g)/rn); r+=max(bl.sample(cla,q).rgb-.12,0.0)*w; ws2+=w; w*=1-.9/rn; } r/=ws2; float fall=smoothstep(1.15,.0,length((uv-f.fx2.xy)*float2(asp,1))); col+=r*f.th.sunC.rgb*f.fx2.z*fall*.62*saturate(f.th.sunC.w*1.3); }   // smugi słońca zza drzew i chmur
  col*=1+f.fx.x*float3(.26,.31,.46); { float gl=max(f.fx.w,0.0), dk=max(-f.fx.w,0.0); col=col*(1+gl*1.15)+gl*gl*float3(.30,.29,.26); col*=1-dk*.38; }   // błysk oraz oślepienie po wyjeździe z tunelu
  { float2 c=(uv-float2(.5,.46))*float2(f.misc.z/f.misc.w,1); float an=atan2(c.y,c.x)/6.2832, r=length(c), tk=floor(f.cam.w*14); float n=fract(sin(floor(an*150)*12.9898+tk*4.1)*43758.5453), n2=fract(sin(floor(an*150)*78.233+tk)*9631.3); float ed=abs(fract(an*150)-.5)*2; col+=smoothstep(.90,1.0,n)*smoothstep(.9,.2,ed)*smoothstep(.55+.25*n2,1.05,r)*f.misc.x*f.misc.x*.30; }   // mangowe linie pędu
  if(f.q2.x>.01){ float k=inkLine(uv,f,s,dt,bl); col=mix(col,col*float3(.10,.11,.20)+float3(.012,.014,.040),k*.93); }
  // korekcja: ekspozycja, miękkie ramię świateł, chłodne cienie i ciepłe światła, kontrast, nasycenie
  col*=1.03; col=mix(col,.72+.28*(1-exp(-(col-.72)/.28)),step(.72,col));
  float g=dot(col,float3(.3,.59,.11)); col+=mix(float3(-.010,.004,.026),float3(.006,.003,-.004),smoothstep(.15,.75,g)); g=dot(col,float3(.3,.59,.11));
  col=mix(float3(g),col,1.14); col=saturate(col); col=mix(col,col*col*(3-2*col),.30); float2 v=uv-.5; col*=1-dot(v,v)*.22; col+=(ign(i.pos.xy+17)-.5)/255; return float4(col,1); }

// skany skał i roślin: własna tekstura, śnieg zimą, liście w barwach pory roku
vertex VO scanV(uint v [[vertex_id]], uint i [[instance_id]], const device Vtx* V [[buffer(0)]], constant Frame& f [[buffer(1)]], const device Inst* I [[buffer(2)]]){
  Vtx a=V[v]; Inst t=I[i]; float s=sin(t.rt.x),c=cos(t.rt.x); float3 p=float3(a.p),n=float3(a.n);
  p=float3(p.x*c+p.z*s,p.y,-p.x*s+p.z*c)*t.ps.w; n=float3(n.x*c+n.z*s,n.y,-n.x*s+n.z*c);
  VO o; o.w=p+t.ps.xyz; float leaf=a.c.w; o.w.xz+=leaf*saturate(p.y)*sin(f.cam.w*1.7+t.rt.z+p.x*3.0)*float2(.035,.02);
  o.n=n; o.c=float4(float3(t.rt.y),leaf); o.uv=float2(a.uv); o.b=float3(a.p); o.t=0; o.pos=f.vp*float4(o.w,1); return o; }
fragment float4 scanF(VO i [[stage_in]], constant Frame& f [[buffer(1)]], TEX, texture2d<float> scan [[texture(14)]]){ Sky sky{skyA,skyB,f.th.sky2.w};
  CLIP constexpr sampler sm(filter::linear, mip_filter::linear, address::clamp_to_edge, max_anisotropy(4)); float3 V=normalize(f.cam.xyz-i.w), n=normalize(i.n); bool leaf=i.c.a>.5; if(dot(n,V)<0) n=-n;
  float3 b=scan.sample(sm,i.uv).rgb*i.c.r; float2 u=float2(i.w.x+i.w.z,i.w.y)*1.3; float4 m=mat.sample(rep,u,1); if(!leaf){ n=nmap(n,i.w,u,m.xy,.55); b*=.9+.2*m.a; b=(b-.36)*1.12+.40; }
  if(leaf){ float g=dot(b,float3(.3,.59,.11)); b=mix(b*1.35,f.th.f2.rgb*(g*2.6+.12),.45); }
  float sn=f.th.misc.w*smoothstep(.30,.75,n.y+(m.a-.5)*.5); b=mix(b,float3(.90,.94,1),sn*(leaf?.65:.92));
  float sh=f.misc.y>.5?shadowAt(i.w,f,shadow):softShadow(i.w+n*.04,i.pos.xy,f,shadow);
  float3 c=pbr(b,n,V,sh,smoothstep(-.10,.55,dot(n,f.sun.xyz)),leaf?.62:.82,.03,1,f,sky); if(leaf) c+=b*f.th.sunC.rgb*pow(saturate(dot(-V,f.sun.xyz)*.5+.5),3.0)*.35*sh;
  return float4(fog(tunC(c,i.w,f),i.w,f),1); }

// płatki i liście sypiące się z drzew w podmuchach
vertex QO petalV(uint v [[vertex_id]], uint i [[instance_id]], constant Frame& f [[buffer(1)]], const device Inst* T [[buffer(2)]], constant uint& K [[buffer(3)]], depth2d<float> shadow [[texture(1)]]){
  float2 q=float2(v&1,v>>1)*2-1; uint ti=i/K, j=i%K; Inst t=T[ti]; float n=float(j)+t.rt.z*37.0; float4 h=fract(sin(float4(n*12.9898,n*78.233,n*37.719,n*93.989))*43758.5453), g=fract(h*17.37);
  int kd=int(f.th.misc.y+.5); float tm=f.cam.w, dur=4.0+3.5*h.w, ph=fract(tm/dur+h.y), sc=t.ps.w;
  float gust=.18+.82*smoothstep(.20,.85,sin(tm*.55+t.rt.z*2.0));   // co kilka sekund porządny podmuch
  float H=(3.6+4.2*g.x)*sc; float3 p=t.ps.xyz+float3((h.x-.5)*6.5*sc,H,(h.z-.5)*6.5*sc);
  float2 to=f.cam.xz+f.F.xz*(3.0+22.0*g.z)-p.xz; float D=length(to); p.xz+=to/max(D,.01)*min(D,11.0+20.0*g.y)*ph*(.4+.6*gust);   // wiatr niesie je nad drogę
  p+=float3(sin(tm*1.7+h.x*30)*.6, -ph*(H-.2-1.6*g.w), cos(tm*1.3+h.z*30)*.6);
  float a=tm*(2.0+3.0*g.w)+h.y*20; float3 X=float3(cos(a),sin(a*.7)*.6,sin(a)), Y=normalize(cross(X,float3(.3,1,.2)));
  float s=kd==2?.032+.022*g.x:.068+.042*g.x; float3 w=p+(X*q.x*1.6+Y*q.y)*s; float dd=length(w-f.cam.xyz), sh=shadowAt(p,f,shadow);
  float3 c=kd==1?mix(float3(1.02,.70,.82),float3(1.18,.96,.98),h.w):kd==2?float3(.98,.99,1.02):mix(f.th.f3.rgb,f.th.f4.rgb,h.w)*1.12;
  float al=gust*smoothstep(.0,.08,ph)*(1-smoothstep(.86,1.0,ph))*smoothstep(.7,1.8,dd);
  if(kd!=1&&j>K/3) al=0;
  QO o; o.pos=f.vp*float4(w,1); o.q=q; o.c=float4(c*(.62+.5*sh)*(1-.55*f.th.amb.w), al*(1-f.th.cl0.w)*(1-cover(w,f))+(kd==2?0.0:2.0)); return o; }

// powiększenie obrazu retro na ekran: każdy piksel to ostry kwadrat, bez wygładzania
fragment float4 retroF(FSO i [[stage_in]], texture2d<float> s [[texture(0)]]){ constexpr sampler p(filter::nearest, address::clamp_to_edge); return s.sample(p,i.uv); }
