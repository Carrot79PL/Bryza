# Dopisuje mimikę do gotowej postaci: python3 -I bake_face.py model.vrm postac(bez rozszerzenia) -> postac.face
# plik: liczba wierzchołków, potem numer i 4 przesunięcia (mrugnięcie, uśmiech, śmiech, zaskoczenie)
import struct,json,sys
import numpy as np
CT={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; NC={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
d=open(sys.argv[1],"rb").read(); n=struct.unpack("<I",d[12:16])[0]; j=json.loads(d[20:20+n]); b=d[28+n:]
def acc(i):
    a=j["accessors"][i]; v=j["bufferViews"][a["bufferView"]]; t=np.dtype(CT[a["componentType"]]); c=NC[a["type"]]; o=v.get("byteOffset",0)+a.get("byteOffset",0); st=v.get("byteStride",0) or t.itemsize*c
    return np.frombuffer(b,t,a["count"]*c,o).reshape(-1,c) if st==t.itemsize*c else np.stack([np.frombuffer(b,t,c,o+k*st) for k in range(a["count"])])
q=open(sys.argv[2]+".bin","rb").read(); hn=struct.unpack("<I",q[:4])[0]; h=json.loads(q[4:4+hn]); nv=h["nv"]; V=np.frombuffer(q,np.float32,nv*18,4+hn).reshape(nv,18)
SKIP=("Tops","AccessoryNeck","Bottoms","Shoes"); WANT=("Fcl_EYE_Close","Fcl_ALL_Fun","Fcl_ALL_Joy","Fcl_ALL_Surprised"); k=0; out=[]; err=0
for nd in j["nodes"]:
    if "mesh" not in nd: continue
    M=j["meshes"][nd["mesh"]]
    for p in M["primitives"]:
        name=j["materials"][p["material"]]["name"]
        if any(x in name for x in SKIP) or "EyeExtra" in name: continue
        P=acc(p["attributes"]["POSITION"]).astype(float); used=np.unique(acc(p["indices"])); rows=np.where(np.round(V[:,9])==k)[0]; assert h["mats"][k]["n"]==name and len(rows)==len(used),(k,name,len(rows),len(used)); k+=1
        if "targets" not in p: continue
        tn=(p.get("extras") or M.get("extras") or {})["targetNames"]; X=P[used]; Y=V[rows,:3]; ax=int(np.argmax(np.ptp(X,axis=0))); sc=np.ptp(Y[:,ax])/np.ptp(X[:,ax]); off=Y.mean(0)-X.mean(0)*sc; err=max(err,np.abs(X*sc+off-Y).max())
        D=np.stack([acc(p["targets"][next(i for i,t in enumerate(tn) if t.endswith(w))]["POSITION"]).astype(float)[used]*sc for w in WANT],1)
        for r,x in zip(rows,D):
            if np.abs(x).max()>1e-5: out.append(struct.pack("<I12f",r,*x.reshape(-1)))
open(sys.argv[2]+".face","wb").write(struct.pack("<I",len(out))+b"".join(out)); print(sys.argv[2],"wierzchołki",len(out),"błąd dopasowania",round(float(err),6))
