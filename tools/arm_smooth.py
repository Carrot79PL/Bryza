import sys,math
from collections import defaultdict
for n,f in zip(('zlozenie','skok','slizg'),sys.argv[1:]):
    t=defaultdict(list)
    for l in open(f):
        p=l.split()
        if p and p[0]=='ARM': t[(p[1],p[2])].append([float(x) for x in p[3:]])
    ids=list(dict.fromkeys(k[0] for k in t))
    for (i,sd),r in t.items():
        out=[]
        for a in (1,4):
            v=[[(r[j][a+c]-r[j-1][a+c])/r[j][0] for c in range(3)] for j in range(1,len(r))]
            sp=[math.hypot(*x) for x in v]; dv=[math.dist(v[j],v[j-1]) for j in range(1,len(v))]
            m=max(range(len(dv)),key=dv.__getitem__); out.append('%s max %.1f m/s, skok predkosci %.2f (kl. %d)'%('lokiec' if a==1 else 'dlon',max(sp),dv[m],m))
        print(n,'gracz' if i==ids[0] else 'rywal','L' if float(sd)<0 else 'P',len(r),'kl.;','; '.join(out))
