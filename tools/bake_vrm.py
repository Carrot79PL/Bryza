# Przerabia modele VRoid (VRM 0.x) na format gry: postac + kurtka i buty z drugiego modelu, jeden atlas tekstur
# python3 -I bake_vrm.py baza.vrm ubranie.vrm wynik(bez rozszerzenia) [czerwona]
import struct,json,sys,io
import numpy as np
from PIL import Image
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}; NC={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
class V:
    def __init__(s,p):
        d=open(p,"rb").read(); n=struct.unpack("<I",d[12:16])[0]; s.j=json.loads(d[20:20+n]); s.b=d[28+n:]; j=s.j; s.names=[x.get("name","") for x in j["nodes"]]; s.par=[-1]*len(j["nodes"])
        for i,x in enumerate(j["nodes"]):
            for c in x.get("children",[]): s.par[c]=i
        s.rot=max([abs(q) for x in j["nodes"] for q in x.get("rotation",[0,0,0,1])[:3]])
        s.pos=np.zeros((len(j["nodes"]),3))
        def w(i): t=np.array(j["nodes"][i].get("translation",[0,0,0]),float); return t if s.par[i]<0 else t+w(s.par[i])
        for i in range(len(s.pos)): s.pos[i]=w(i)
        s.hum={h["bone"]:h["node"] for h in j["extensions"]["VRM"]["humanoid"]["humanBones"] if h["node"]>=0}
    def acc(s,i):
        a=s.j["accessors"][i]; v=s.j["bufferViews"][a["bufferView"]]; t=np.dtype(CT[a["componentType"]]); c=NC[a["type"]]; o=v.get("byteOffset",0)+a.get("byteOffset",0); st=v.get("byteStride",0) or t.itemsize*c
        if st==t.itemsize*c: return np.frombuffer(s.b,t,a["count"]*c,o).reshape(-1,c)
        return np.stack([np.frombuffer(s.b,t,c,o+k*st) for k in range(a["count"])])
    def img(s,t): v=s.j["bufferViews"][s.j["images"][s.j["textures"][t]["source"]]["bufferView"]]; o=v.get("byteOffset",0); return Image.open(io.BytesIO(s.b[o:o+v["byteLength"]])).convert("RGBA")
A,B=V(sys.argv[1]),V(sys.argv[2]); red=len(sys.argv)>4
print("obroty kości",A.rot,B.rot,"wzrost głowy",A.pos[A.hum["head"]][1],B.pos[B.hum["head"]][1])
SKIP=("Tops","AccessoryNeck","Bottoms","Shoes"); TAKE=("Tops","Shoes")
prims=[]
for M,flt in ((A,lambda n:not any(k in n for k in SKIP)),(B,lambda n:any(k in n for k in TAKE))):
    for ni,nd in enumerate(M.j["nodes"]):
        if "mesh" not in nd: continue
        J=M.j["skins"][nd["skin"]]["joints"]
        for p in M.j["meshes"][nd["mesh"]]["primitives"]:
            m=M.j["materials"][p["material"]]; n=m["name"]
            if flt(n) and "EyeExtra" not in n: prims.append((M,p,m,J))
AN={n:i for i,n in enumerate(A.names)}; amap={}
def mapj(M,i):
    if M is A: return i
    while M.names[i] not in AN: i=M.par[i]
    return AN[M.names[i]]
texs={}; out=[]
for M,p,m,J in prims:
    at=p["attributes"]; P=M.acc(at["POSITION"]).astype(float).copy(); N=M.acc(at["NORMAL"]).astype(float); U=M.acc(at["TEXCOORD_0"]).astype(float); I=M.acc(p["indices"]).reshape(-1)
    jt=np.array(J)[M.acc(at["JOINTS_0"]).astype(int)]; W=M.acc(at["WEIGHTS_0"]).astype(float); W/=np.maximum(W.sum(1,keepdims=True),1e-6)
    jm=np.vectorize(lambda i:mapj(M,i))(jt)
    if M is B:
        D=np.zeros_like(P)
        for k in range(4): D+=W[:,k:k+1]*(A.pos[jm[:,k]]-np.array([M.pos[AI] for AI in [next(iter([x for x in [M.names.index(A.names[q])]])) for q in jm[:,k]]]))
        P+=D
    used=np.unique(I); rm=-np.ones(len(P),int); rm[used]=np.arange(len(used)); n=m["name"]
    bt=m.get("pbrMetallicRoughness",{}).get("baseColorTexture"); vm=next(x for x in M.j["extensions"]["VRM"]["materialProperties"] if x["name"]==n)["vectorProperties"]; col=vm.get("_Color",[1,1,1,1]); sh=vm.get("_ShadeColor",[.8,.8,.8,1])
    key=(id(M),M.j["textures"][bt["index"]]["source"]) if bt else None
    if key and key not in texs: texs[key]=(M.img(bt["index"]),n)
    cat=4 if any(k in n for k in ("Mouth","EyeWhite","Eyeline","Eyelash","Brow","Iris","Highlight")) else 0 if "SKIN" in n else 1 if "HAIR" in n else 3 if "Shoes" in n else 2
    out.append(dict(P=P[used],N=N[used],U=U[used],J=jm[used],W=W[used],I=rm[I],key=key,cat=cat,col=col,sh=sh,n=n)); 0 and print(n[:34],"v",len(used),"kat",cat,"uv",U[used].min(0).round(2),U[used].max(0).round(2),"kolor",np.round(col[:3],2),"cień",np.round(sh[:3],2),texs[key][0].size if key else None)
# atlas: twarz, ciało, kurtka 1024, reszta 512/1024
S=4096; at=Image.new("RGBA",(S,S),(0,0,0,0)); cells={}; big=[k for k,(im,n) in texs.items()]; assert len(big)<=16,len(big)
for q,k in enumerate(big):
    im,n=texs[k]; x,y=(q%4)*1024,(q//4)*1024
    im=im.resize((1024,1024),Image.LANCZOS)
    if "Tops" in n and red:
        a=np.asarray(im).astype(float); l=a[...,:3].mean(-1,keepdims=True); d=np.clip((135-l)/70,0,1); r=a.copy(); r[...,:3]=(lambda q,d,o:q*d+o*(1-d))(np.clip(l*np.array([2.6,.55,.5])+np.array([95,14,18]),0,255),d,a[...,:3]); im=Image.fromarray(r.astype(np.uint8),"RGBA")
    elif "Tops" in n:
        a=np.asarray(im).astype(float); l=a[...,:3].mean(-1,keepdims=True); d=np.clip((135-l)/70,0,1); r=a.copy(); r[...,:3]=(lambda q,d,o:q*d+o*(1-d))(np.clip(l*np.array([1.0,1.35,1.9])+np.array([14,34,92]),0,255),d,a[...,:3]); im=Image.fromarray(r.astype(np.uint8),"RGBA")
    at.paste(im,(x,y)); cells[k]=(x/S,y/S)
ys=np.concatenate([o["P"] for o in out]); top=ys[:,1].max(); bot=ys[:,1].min(); sc=1.66/(top-bot)
nodes=sorted(set(int(q) for o in out for q in np.unique(o["J"]))|set(A.hum.values())); 
for i in list(nodes):
    while A.par[i]>=0: i=A.par[i]; nodes.append(i)
nodes=sorted(set(nodes),key=lambda i:(sum(1 for _ in iter(lambda s=[i]: s.__setitem__(0,A.par[s[0]]) or s[0],-1)),i)); idx={n:k for k,n in enumerate(nodes)}; inv={v:k for k,v in A.hum.items()}
f=lambda p:[round(float(p[0]*sc),5),round(float((p[1]-bot)*sc),5),round(float(p[2]*sc),5)]
kids={i:[c for c in nodes if A.par[c]==i] for i in nodes}
hdr=dict(nodes=[dict(p=idx.get(A.par[i],-1),pos=f(A.pos[i]),h=inv.get(i,""),n=A.names[i],tail=f(A.pos[kids[i][0]]) if kids[i] else None) for i in nodes],mats=[],nv=0,ni=0)
vb=[];ib=[];base=0
for o in out:
    c=cells.get(o["key"],(0,0)); u=o["U"].copy(); u-=np.floor(np.clip(u.min(0),None,0)); u=np.clip(u,0,1)*(1020/4096)+2/4096+np.array(c); k=len(hdr["mats"]); hdr["mats"].append(dict(cat=o["cat"],col=o["col"],sh=o["sh"],n=o["n"]))
    P=(o["P"]-np.array([0,bot,0]))*sc; J=np.vectorize(idx.get)(o["J"]); vb.append(np.hstack([P,o["N"],u,np.full((len(P),1),o["cat"]),np.full((len(P),1),k),J,o["W"]]).astype(np.float32)); ib.append((o["I"]+base).astype(np.uint32)); base+=len(P)
v=np.vstack(vb); i=np.concatenate(ib); hdr["nv"],hdr["ni"]=len(v),len(i); h=json.dumps(hdr).encode(); h+=b" "*((-len(h))%4)
open(sys.argv[3]+".bin","wb").write(struct.pack("<I",len(h))+h+v.tobytes()+i.tobytes()); at.resize((3072,3072),Image.LANCZOS).save(sys.argv[3]+".png",optimize=False)
print("wierzchołki",len(v),"trójkąty",len(i)//3,"kości",len(nodes)); 0 and print({k:f(A.pos[n]) for k,n in A.hum.items() if not any(q in k for q in("Thumb","Index","Middle","Ring","Little"))}); 0 and print("włosy",[A.names[n] for n in nodes if "air" in A.names[n]][:40]); hp=[o for o in out if "Body" in o["n"]][0]["P"]; yy=(hp[:,1]-bot)*sc; 0 and print("ciało: rozkład wys.",np.histogram(yy,bins=12))
