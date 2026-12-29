# Skany z Poly Haven (CC0) -> Resources/skany.bin + skany.png. python3 -I skany.py folder_ze_skanami folder_wynikowy
import json,sys,os,struct,glob
import numpy as np
from PIL import Image
R,OUT=sys.argv[1],sys.argv[2]
# nazwa: rodzaj (0 głaz, 1 kamienie, 2 paproć, 3 krzew, 4 niska roślina, 5 pień), trójkąty z bliska i z daleka
SET=[("boulder_01",0,1800,350),("namaqualand_boulder_02",0,1800,350),("rock_moss_set_01",1,700,160),("rock_moss_set_02",1,700,160),("fern_02",2,3000,700),("shrub_01",3,4200,1100),("shrub_sorrel_01",4,1800,450),("tree_stump_01",5,1800,350)]
CT={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; NC={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
rng=np.random.default_rng(4)
def mat(x):
    if "matrix" in x: return np.array(x["matrix"],float).reshape(4,4).T
    X,Y,Z,W=x.get("rotation",[0,0,0,1]); Q=np.array([[1-2*(Y*Y+Z*Z),2*(X*Y-Z*W),2*(X*Z+Y*W)],[2*(X*Y+Z*W),1-2*(X*X+Z*Z),2*(Y*Z-X*W)],[2*(X*Z-Y*W),2*(Y*Z+X*W),1-2*(X*X+Y*Y)]]); M=np.eye(4); M[:3,:3]=Q*np.array(x.get("scale",[1,1,1])); M[:3,3]=x.get("translation",[0,0,0]); return M
def islands(n,T):
    l=np.arange(n)
    while True:
        o=l.copy(); m=l[T].min(1); [np.minimum.at(l,T[:,k],m) for k in range(3)]; l=l[l]
        if np.array_equal(o,l): return l
def normals(P,T):
    f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); N=np.zeros_like(P); [np.add.at(N,T[:,k],f) for k in range(3)]; return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-12)
def cluster(P,U,T,isl,target):          # upraszczanie: wierzchołki z jednej kratki łączą się, szwy tekstury zostają osobno
    if len(T)<=target*1.15: return P,normals(P,T),U,T
    lo,hi,size=4.0,600.0,np.ptp(P,axis=0).max()
    for _ in range(18):
        g=(lo+hi)/2; c=np.floor((P-P.min(0))/size*g).astype(np.int64); _,c=np.unique(c[:,0]*1000003+c[:,1]*1009+c[:,2],return_inverse=True); c=c.reshape(-1); t=c[T]; good=(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])
        if good.sum()>target: hi=g
        else: lo=g; best=(c,good)
    c,good=best; nc=c.max()+1; CP=np.zeros((nc,3)); np.add.at(CP,c,P); CP/=np.bincount(c,minlength=nc)[:,None]; CN=normals(CP,c[T][good]); key,v=np.unique(c.astype(np.int64)*(isl.max()+1)+isl,return_inverse=True); v=v.reshape(-1); k=np.bincount(v); VU=np.zeros((len(key),2)); np.add.at(VU,v,U); VU/=k[:,None]; vc=np.zeros(len(key),int); vc[v]=c
    t=v[T][good]; used=np.unique(t); rm=-np.ones(len(key),int); rm[used]=np.arange(len(used)); return CP[vc[used]],CN[vc[used]],VU[used],rm[t]
def thin(P,U,T,isl,target):             # rośliny: zostaje część listków, za to nieco większych
    if len(T)<=target*1.15: return P,normals(P,T),U,T
    ti=isl[T[:,0]]; ids,inv,cnt=np.unique(ti,return_inverse=True,return_counts=True); inv=inv.reshape(-1)
    if cnt.max()>target*.7 and len(ids)<8: return cluster(P,U,T,isl,target)
    order=rng.permutation(len(ids)); big=cnt>max(24,np.median(cnt)*4); order=np.concatenate([order[big[order]][np.argsort(-cnt[order[big[order]]])],order[~big[order]]])
    take=np.zeros(len(ids),bool); tot=0; bigtot=0
    for i in order:
        if big[i] and bigtot+cnt[i]>target*.35: continue
        if tot+cnt[i]>target: continue
        take[i]=True; tot+=cnt[i]; bigtot+=cnt[i]*big[i]
    if tot<target*.4: return cluster(P,U,T,isl,target)
    grow=min(2.6,max(1.0,np.sqrt(cnt[~big].sum()/max(1,cnt[take&~big].sum())))); P=P.copy()
    n=len(P); vi=np.full(n,-1); vi[T.reshape(-1)]=np.repeat(inv,3); m=vi>=0; C=np.zeros((len(ids),3)); np.add.at(C,vi[m],P[m]); C/=np.maximum(np.bincount(vi[m],minlength=len(ids)),1)[:,None]; s=m&~big[np.maximum(vi,0)]; P[s]=C[vi[s]]+(P[s]-C[vi[s]])*grow
    t=T[take[inv]]; used=np.unique(t); rm=-np.ones(n,int); rm[used]=np.arange(len(used)); P,U=P[used],U[used]; t=rm[t]; return P,normals(P,t),U,t
atlas=Image.new("RGB",(2048,1024)); out=[]
for a,(name,kind,near,far) in enumerate(SET):
    d=os.path.join(R,name); j=json.load(open(f"{d}/{name}.gltf")); bufs=[]
    for b in j["buffers"]:
        u=b["uri"]; assert ".." not in u and not u.startswith("/"); bufs.append(open(os.path.join(d,u),"rb").read())
    def acc(i):
        x=j["accessors"][i]; v=j["bufferViews"][x["bufferView"]]; t=np.dtype(CT[x["componentType"]]); c=NC[x["type"]]; o=v.get("byteOffset",0)+x.get("byteOffset",0); st=v.get("byteStride",0) or t.itemsize*c
        return np.ndarray((x["count"],c),t,bufs[v["buffer"]],o,(st,t.itemsize)).astype(float)
    diff=glob.glob(f"{d}/textures/*diff*")[0]; atlas.paste(Image.open(diff).convert("RGB").resize((512,512),Image.LANCZOS),(a%4*512,a//4*512))
    W={}
    def walk(i,M):
        n=j["nodes"][i]; M=M@mat(n)
        if "mesh" in n: W[i]=(M,n["mesh"])
        for c in n.get("children",[]): walk(c,M)
    for i in j["scenes"][j.get("scene",0)]["nodes"]: walk(i,np.eye(4))
    var=[]
    for M,mi in W.values():
        Ps,Us,Ts,n=[],[],[],0
        for p in j["meshes"][mi]["primitives"]:
            P=acc(p["attributes"]["POSITION"]); P=P@M[:3,:3].T+M[:3,3]; U=acc(p["attributes"]["TEXCOORD_0"]); T=acc(p["indices"]).astype(int).reshape(-1,3); Ps.append(P); Us.append(U); Ts.append(T+n); n+=len(P)
        var.append((np.vstack(Ps),np.vstack(Us),np.vstack(Ts)))
    var.sort(key=lambda v:-len(v[2])); var=var[:4]
    for P,U,T in var:
        P=P-[(P[:,0].max()+P[:,0].min())/2,P[:,1].min(),(P[:,2].max()+P[:,2].min())/2]; P=P/np.ptp(P,axis=0).max(); isl=islands(len(P),T); _,isl=np.unique(isl,return_inverse=True); isl=isl.reshape(-1)
        lods=[]
        for target in (near,far):
            p,N,u,t=(thin if kind in(2,3,4) else cluster)(P,U,T,isl,target); u=np.clip(u-np.floor(u.min(0)+1e-3),0,1)*(510/512)+1/512; u=(u+[a%4,a//4])/[4,2]
            v=np.zeros((len(p),12),np.float32); v[:,:3]=p; v[:,3:6]=N; v[:,6:9]=1; v[:,9]=1 if kind in(2,3,4) else 0; v[:,10:]=u; lods.append((v,t.astype(np.uint32).reshape(-1)))
        out.append((kind,lods)); print(name,"trójkątów",len(T),"->",len(lods[0][1])//3,len(lods[1][1])//3)
b=struct.pack("<I",len(out))
for kind,lods in out:
    b+=struct.pack("<I",kind)
    for v,i in lods: b+=struct.pack("<II",len(v),len(i))+v.tobytes()+i.tobytes()
open(f"{OUT}/skany.bin","wb").write(b); atlas.save(f"{OUT}/skany.png"); print(len(out),"odmian,",len(b)//1024,"kB")
