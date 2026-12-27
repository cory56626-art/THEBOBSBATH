# same skin, but the shoulders melt into the body instead of bulging when the arm swings out
import numpy as np; from rig5 import *
class Skin3(Skin):
    def __init__(s,f):
        Skin.__init__(s,f); V_=s.v; w=s.w.copy(); t=IDX['t'][0]
        nb=[[] for _ in V_]; e=np.concatenate([s.f[:,[0,1]],s.f[:,[1,2]],s.f[:,[2,3 if s.f.shape[1]>3 else 0]]]+([s.f[:,[3,0]]] if s.f.shape[1]>3 else [])); from scipy.sparse import coo_matrix
        n=len(V_); A=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(n,n)).tocsr(); A.data[:]=1; dg=np.asarray(A.sum(1)).ravel(); 
        d=np.min([np.linalg.norm(V_-J['a'+q][0],axis=1) for q in 'lr'],0); m=np.clip((.30-d)/.12,0,1)[:,None]
        for _ in range(60): w=w*(1-m*.8)+(A@w)/dg[:,None]*m*.8
        w[w<.01]=0; w/=w.sum(1,keepdims=True); s.w=w; s.k=np.argsort(-w,1)[:,:4]; s.kw=np.take_along_axis(w,s.k,1); s.kw/=s.kw.sum(1,keepdims=True); s.loc=np.einsum('bji,nbj->nbi',Q0,V_[:,None]-P0[None]).astype(np.float32); s.loc=np.take_along_axis(s.loc,s.k[:,:,None],1)
