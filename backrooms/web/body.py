# Remainder as the web page wants him: python body.py DIR (remainder3.fbx and order.json, the bones in the order of Clips, are in DIR; body.bin and bones.json go there)
import bpy, json, numpy as np, struct
W=__import__('sys').argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=W+'/remainder3.fbx')
bones=json.load(open('/home/user/THEBOBSBATH/backrooms/assets/bones.json'))
print([k for k in bones if k!='bones'], {k:(v if len(str(v))<200 else '...') for k,v in bones.items() if k!='bones'})
bones=bones['bones']
for o in bpy.data.objects: print(o.type,o.name,len(o.data.vertices) if o.type=='MESH' else len(o.data.bones) if o.type=='ARMATURE' else '')
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; me=[o for o in bpy.data.objects if o.type=='MESH']
P=[];Q=[]
for b in arm.data.bones:
    if b.name in bones: P.append(arm.matrix_world@b.head_local); Q.append(bones[b.name]['world'][:3])
P=np.array(P);Q=np.array(Q); print(len(P),len(bones),[b.name for b in arm.data.bones if b.name not in bones],[b for b in bones if b not in arm.data.bones])
p,q=P.mean(0),Q.mean(0); U,S,Vt=np.linalg.svd((P-p).T@(Q-q)); D=np.diag([1,1,np.sign(np.linalg.det(U@Vt))]); R=(U@D@Vt); s=(S*np.diag(D)).sum()/((P-p)**2).sum(); f=lambda x:(x-p)@R*s+q
print('scale',s,'worst',np.abs(f(P)-Q).max())
np.set_printoptions(precision=3,suppress=True); print(R)
order=json.load(open(W+'/order.json'))
A=[]
off=0
for o in me:
    bpy.context.view_layer.objects.active=o; d=o.modifiers.new('d','DECIMATE'); d.ratio=.42; o.modifiers.move(len(o.modifiers)-1,0) if len(o.modifiers)>1 else None; bpy.ops.object.modifier_apply(modifier='d'); m=o.data; m.calc_loop_triangles(); n=len(m.vertices); X=f(np.array([o.matrix_world@v.co for v in m.vertices])); print(o.name,n,len(m.loop_triangles),X.min(0),X.max(0),[mt.name for mt in m.materials],[u.name for u in m.uv_layers])
    gi={g.index:order.index(g.name) if g.name in order else -1 for g in o.vertex_groups}
    J=np.zeros((n,4),np.uint8);Wt=np.zeros((n,4),np.float32)
    for i,v in enumerate(m.vertices):
        l=sorted([(g.weight,gi[g.group]) for g in v.groups if gi[g.group]>=0 and g.weight>0],reverse=True)[:4]; t=sum(a for a,_ in l) or 1
        for k,(a,j) in enumerate(l): J[i,k]=j;Wt[i,k]=a/t
        assert l
    T=np.array([t.vertices for t in m.loop_triangles]); N=np.array([(o.matrix_world.to_3x3()@v.normal).normalized() for v in m.vertices])@R
    a,b,c=X[T[:,0]],X[T[:,1]],X[T[:,2]]; g=np.cross(b-a,c-a); print('normals agree',(np.einsum('ij,ij->i',g,N[T].mean(1))>0).mean())
    A.append((X,N,J,Wt,T+off)); off+=n
X,N,J,Wt,T=[np.concatenate(c) for c in zip(*A)]
print('all',len(X),len(T),X.min(0),X.max(0))
assert len(X)<65536
w=np.round(Wt*255).astype(int); w[:,0]+=255-w.sum(1)
lo,hi=X.min(0),X.max(0); x=np.round((X-lo)/(hi-lo)*65535).astype('<u2')
nb=np.round(N*127).astype('i1')
raw=struct.pack('<II6f',len(X),len(T),*lo,*hi)+x.tobytes()+(b'\0'*(-x.nbytes%4))+np.pad(nb,((0,0),(0,1))).tobytes()+J.tobytes()+w.astype('u1').tobytes()+T.astype('<u2').tobytes()
open(W+'/body.bin','wb').write(raw); print(len(raw))
import json; json.dump({k:dict(parent=bones[k]['parent'],cf=bones[k]['cf'],world=bones[k]['world']) for k in bones},open(W+'/bones.json','w'))
