from wshots import *
def sd(a,b,c,d,n=13): u=np.linspace(0,1,n)[:,None]; P=a+(b-a)*u; Q=c+(d-c)*u; return np.linalg.norm(P[:,None]-Q[None],axis=2).min()
RA=[.088,.062,.045,.03,.02]; RL=[.125,.095]
for n in WORD:
    s=WS[n](); te=s.tc or s.dur; S=[s.r.state(t) for t in np.arange(0,s.dur,1/60)]; tt=np.arange(0,s.dur,1/60); m={}
    for q,t in zip(S,tt):
        for a in 'lr':
            for l in 'lr': d=min(sd(q['a'+a][i],q['a'+a][i+1],q['l'+l][j],q['l'+l][j+1])-RA[i]-RL[j] for i in range(5) for j in range(2)); m[a+l]=min(m.get(a+l,(9,0)),(d,t))
            d=min(sd(q['a'+a][i],q['a'+a][i+1],q['pel'],q['chest'])-RA[i]-.17 for i in range(1,5)); m[a+' body']=min(m.get(a+' body',(9,0)),(d,t))
        d=sd(q['ll'][0],q['ll'][1],q['lr'][1],q['lr'][2])-.2; d=min(d,sd(q['ll'][1],q['ll'][2],q['lr'][1],q['lr'][2])-.17,sd(q['ll'][2],q['ll'][3],q['lr'][2],q['lr'][3])-.11); m['legs']=min(m.get('legs',(9,0)),(d,t))
    print(n,'%.2f s'%s.dur,'gaps',{k:'%.2f@%.2f'%v for k,v in m.items()})
    print('  lowest fingertip %.2f'%min(min(q['al'][5][2],q['ar'][5][2]) for q in S),'head top %.2f of 3.05'%max((q['head']+q['headup']*.17)[2] for q in S))
