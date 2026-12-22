# small Open Cloud helpers for this game (the session's proxy adds the key)
import json,subprocess,sys,time
import os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'))
import run_luau
CREATOR=run_luau.CFG['creator_user_id']
def curl(*a):
    o=subprocess.run(['curl','-sS',*a],capture_output=True,text=True,check=True).stdout
    return json.loads(o) if o.strip() else {}
def wait(op,tries=120):
    if 'path' not in op: raise SystemExit('refused: %s'%op)
    if op.get('done') and 'response' in op: return op['response']
    for _ in range(tries):
        time.sleep(2); st=curl('https://apis.roblox.com/assets/v1/'+op['path'])
        if st.get('done'):
            if 'error' in st: raise SystemExit('failed: %s'%st['error'])
            return st['response']
    raise SystemExit('still processing')
def upload(path,name,desc,asset=None):
    if asset:
        req={'assetId':str(asset)}
        return wait(curl('-X','PATCH',f'https://apis.roblox.com/assets/v1/assets/{asset}','--form-string','request='+json.dumps(req),'--form',f'fileContent=@{path};type=model/gltf-binary'))
    req={'assetType':'Model','displayName':name,'description':desc,'creationContext':{'creator':{'userId':str(CREATOR)}}}
    return wait(curl('-X','POST','https://apis.roblox.com/assets/v1/assets','--form-string','request='+json.dumps(req),'--form',f'fileContent=@{path};type=model/gltf-binary'))
def lua(src,version=None):
    t=run_luau.execute(src,version)
    if t['state']!='COMPLETE': raise SystemExit(json.dumps(t.get('error'),indent=1))
    return t['output']['results']
