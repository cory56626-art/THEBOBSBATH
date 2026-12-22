import sys,json,base64; import cloud as rbx
def build(src): 
    r=rbx.lua(src)[0]; return base64.b64decode(r)
def put(path,name=None,desc=None,asset=None):
    if asset: return rbx.wait(rbx.curl('-X','PATCH',f'https://apis.roblox.com/assets/v1/assets/{asset}','--form-string','request='+json.dumps({'assetId':str(asset)}),'--form',f'fileContent=@{path};type=model/x-rbxm'))
    req={'assetType':'Model','displayName':name,'description':desc,'creationContext':{'creator':{'userId':str(rbx.CREATOR)}}}
    return rbx.wait(rbx.curl('-X','POST','https://apis.roblox.com/assets/v1/assets','--form-string','request='+json.dumps(req),'--form',f'fileContent=@{path};type=model/x-rbxm'))
def thumb(asset,out,tries=25,size='420x420',old=None):
    import subprocess,time
    for _ in range(tries):
        d=rbx.curl(f'https://thumbnails.roblox.com/v1/assets?assetIds={asset}&size={size}&format=Png')['data'][0]
        if d['state']=='Completed' and d['imageUrl']!=old: subprocess.run(['curl','-sS','-o',out,d['imageUrl']],check=True); return d['imageUrl']
        time.sleep(2)
    return d['state']
if __name__=='__main__':
    b=build(open(sys.argv[1]).read()); open(sys.argv[2],'wb').write(b); print(len(b)); print(put(sys.argv[2],asset=int(sys.argv[3])) if len(sys.argv)>3 else '')
