# cuts the body into parts small enough for Roblox (20,000 triangles for one mesh) without losing any detail, and saves them with one shared skeleton
import os; HERE=os.path.dirname(os.path.abspath(__file__))+'/'
import numpy as np, sys
from skin5 import Skin3
from rig5 import IDX, NB, CH
LIMIT=20000; OUT=HERE+'../roblox/remainder.fbx'
# part names never match bone names: Studio has crashed when they did
PARTS=dict(Mesh_Head=[('t',3),('t',4)],Mesh_Body=[('t',1),('t',2)],Mesh_Hips=[('t',0)],
    Mesh_LeftArm=[('al',0)],Mesh_LeftHand=[('al',i) for i in range(1,5)],Mesh_RightArm=[('ar',0)],Mesh_RightHand=[('ar',i) for i in range(1,5)],
    Mesh_LeftThigh=[('ll',0)],Mesh_LeftShin=[('ll',1),('ll',2)],Mesh_RightThigh=[('lr',0)],Mesh_RightShin=[('lr',1),('lr',2)])
BONES={'t':['Hips','Waist','Chest','Neck','Head'],'a':['UpperArm','Forearm','Palm','Fingers','FingerTips'],'l':['Thigh','Shin','Foot']}
def bone_names():
    o=[None]*NB
    for c,(a,m) in IDX.items():
        for i in range(m): o[a+i]=BONES[c[0]][i] if c=='t' else {'l':'Left','r':'Right'}[c[1]]+BONES[c[0]][i]
    return o
def parent(c,i): return (c,i-1) if i else {'t':None,'a':('t',2),'l':('t',0)}[c[0]]
def cut():
    s=Skin3(HERE+'rest5.npz'); v,f=s.v,s.f
    if np.einsum('ij,ij->i',v[f[:,0]],np.cross(v[f[:,1]],v[f[:,2]])).sum()<0: f=f[:,::-1]
    n=np.zeros_like(v); fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
    for k in range(3): np.add.at(n,f[:,k],fn)
    n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-20
    own=s.w[f].sum(1).argmax(1); part=np.zeros(len(f),int)-1
    for i,bs in enumerate(PARTS.values()):
        for c,j in bs: part[own==IDX[c][0]+j]=i
    # a loose speck on the wrong side of a cut joins whatever is around it
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    e=np.sort(np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]),1); t=np.tile(np.arange(len(f)),3); o=np.lexsort((e[:,1],e[:,0])); e,t=e[o],t[o]; q=np.flatnonzero((e[1:]==e[:-1]).all(1)); A,B=t[q],t[q+1]
    for _ in range(20):
        k=part[A]==part[B]; nc,lab=connected_components(coo_matrix((np.ones(k.sum()),(A[k],B[k])),shape=(len(f),)*2),directed=False); size=np.bincount(lab); big={}
        for l in range(nc): p=part[np.flatnonzero(lab==l)[0]] if size[l]<400 else -1; big[l]=p
        small=size[lab]<400
        if not small.any(): break
        for x,y in((A,B),(B,A)): m=small[x]&~small[y]; part[x[m]]=part[y[m]]
    out={}
    for i,name in enumerate(PARTS):
        mine=part==i; vs=np.zeros(len(v),bool); vs[f[mine].ravel()]=True; keep=mine|vs[f].any(1)      # one extra ring of triangles, tucked under the neighbour, so a seam can never open
        g=f[keep]; u,r=np.unique(g,return_inverse=True); out[name]=dict(v=v[u],n=n[u],f=r.reshape(-1,3),k=s.k[u],w=s.kw[u],id=u,own=int(mine.sum()))
    assert sum(p['own'] for p in out.values())==len(f)
    return out
def save(parts,path,scale=1.):                                      # scale: units for one metre (the game uses 3 studs)
    import bpy; from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.preferences.addon_enable(module='io_scene_fbx'); sc=bpy.context.scene
    arm=bpy.data.armatures.new('Skeleton'); ao=bpy.data.objects.new('Remainder',arm); sc.collection.objects.link(ao); bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT'); names=bone_names()
    root=arm.edit_bones.new('Root'); root.head=(0,0,0); root.tail=(0,0,.2*scale); root.use_deform=True; made={}
    for c,p,_,_ in CH:
        for i in range(len(p)-1):
            b=arm.edit_bones.new(names[IDX[c][0]+i]); b.head=Vector(map(float,p[i]*scale)); b.tail=Vector(map(float,p[i+1]*scale)); q=parent(c,i); b.parent=made[q] if q else root; made[c,i]=b
    bpy.ops.object.mode_set(mode='OBJECT'); mat=bpy.data.materials.new('Black'); mat.use_nodes=True; mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.004,.004,.004,1); mat.diffuse_color=(.004,.004,.004,1)
    for name,p in parts.items():
        me=bpy.data.meshes.new(name); me.from_pydata((p['v']*scale).tolist(),[],p['f'].tolist()); me.polygons.foreach_set('use_smooth',np.ones(len(p['f']),bool)); me.normals_split_custom_set_from_vertices(p['n'].tolist()); me.materials.append(mat)
        ob=bpy.data.objects.new(name,me); sc.collection.objects.link(ob); ob.parent=ao; m=ob.modifiers.new('Skeleton','ARMATURE'); m.object=ao
        for b in range(NB):
            hit=(p['k']==b)&(p['w']>0)
            if hit.any():
                g=ob.vertex_groups.new(name=names[b])
                for i,j in zip(*np.nonzero(hit)): g.add([int(i)],float(p['w'][i,j]),'REPLACE')
    os.makedirs(os.path.dirname(path),exist_ok=True)
    bpy.ops.export_scene.fbx(filepath=path,object_types={'ARMATURE','MESH'},add_leaf_bones=False,bake_anim=False,apply_scale_options='FBX_SCALE_UNITS',mesh_smooth_type='OFF',use_mesh_modifiers=False)
if __name__=='__main__':
    P=cut(); print(len(P),'parts')
    for k,p in P.items(): print('  %-16s %6d triangles %6d points'%(k,len(p['f']),len(p['v']))); assert len(p['f'])<LIMIT
    out,scale=(sys.argv[1],float(sys.argv[2])) if len(sys.argv)>2 else (OUT,1.)
    save(P,out,scale); print(os.path.getsize(out)/1e6,'MB')
