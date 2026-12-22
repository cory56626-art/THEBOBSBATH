"""scene.py: put posed characters side by side, saved as the test asset, and fetch Roblox's own picture of them.
   scene.shoot([(asset, '#tint', pose, x, turn)], out, cam=(from, to, fov), size)"""
import numpy as np, sys, json, os; here = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [here]
import rbxm; from pose import UP, AT, POSES, rot; from rig import V
TEST = 92805558569356
def worlds(p):
    P, M = POSES[p] if isinstance(p, str) else p, {}
    def w(b):
        if b in M: return M[b]
        a = w(UP[b]) if b in UP else np.eye(4); t = P.get(b, (0, 0, 0)); m = np.eye(4); m[:3, :3] = rot(*t[:3]); h = AT.get(b, V(0, 0, 0)); m[:3, 3] = h - m[:3, :3] @ h + V(0, t[3] if len(t) > 3 else 0, 0); M[b] = a @ m; return M[b]
    for b in AT: w(b)
    return M
cf = lambda m: '{' + ','.join(f'{q:.5f}' for q in list(m[:3, 3]) + list(m[:3, :3].ravel())) + '}'
def shoot(items, out, cam=((0, .6, -20), (0, -.7, 0), 34), size='700x700', floor=True, extra=''):
    it = []
    for a, tint, p, x, turn in items:
        M = worlds(p); T = np.eye(4); T[:3, :3] = rot(0, turn, 0); T[0, 3] = x; body = {b: T @ m for b, m in M.items() if b not in ('Jaw',) and b[:3] not in ('Eye', 'Lid', 'Low', 'Bro') or b.startswith('LowerTorso')}
        it.append('{a=%d,tint="%s",P={%s},F={%s}}' % (a, tint, ','.join(f'{b}={cf(m)}' for b, m in body.items()), ','.join(f'{b}={cf(T @ M[b])}' for b in M if b not in body)))
    src = '''local IS=game:GetService("InsertService") local C={} local function load(id) if C[id] then return C[id] end for i=1,6 do local ok,r=pcall(function() return IS:LoadAsset(id) end) if ok then C[id]=r:FindFirstChildWhichIsA("Model") for _,h in C[id]:GetDescendants() do if h:IsA("Humanoid") then h.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None h.HealthDisplayType=Enum.HumanoidHealthDisplayType.AlwaysOff end end return C[id] end task.wait(i) end error("no asset "..id) end
local out=Instance.new("Model") out.Name="Crash Crew"
for i,k in {%s} do local m=load(k.a):Clone() m.Name="d"..i m.Parent=out
 for _,d in m:GetDescendants() do if d:IsA("Constraint") or d:IsA("NoCollisionConstraint") or d:IsA("Folder") or d:IsA("AnimationController") or d:IsA("JointInstance") then d:Destroy() end end
 for _,d in m:GetChildren() do if d:IsA("BasePart") then d.Anchored=true d.Color=Color3.fromHex(k.tint) local c=k.P[d.Name] if c then d.CFrame=CFrame.new(table.unpack(c))*d.CFrame end end end
 local h=m:FindFirstChild("Head") if h then local home=load(k.a).Head for _,b in h:GetChildren() do if b:IsA("Bone") and k.F[b.Name] then local rest=home[b.Name].WorldCFrame local want=CFrame.new(table.unpack(k.F[b.Name]))*rest b.CFrame=h.CFrame:ToObjectSpace(want) end end end
end
%s
%s
local cam=Instance.new("Camera") cam.Name="ThumbnailCamera" cam.CFrame=CFrame.lookAt(Vector3.new(%s),Vector3.new(%s)) cam.FieldOfView=%s cam.Parent=out out.WorldPivot=CFrame.new()
local buf=game:GetService("SerializationService"):SerializeInstancesAsync({out}) return buffer.tostring(game:GetService("EncodingService"):Base64Encode(buf))''' % (','.join(it), 'local f=Instance.new("Part") f.Anchored=true f.Size=Vector3.new(60,.2,60) f.Position=Vector3.new(0,-3.74,0) f.Color=Color3.fromRGB(120,126,134) f.Material=Enum.Material.Concrete f.Parent=out' if floor else '', extra, ','.join(map(str, cam[0])), ','.join(map(str, cam[1])), cam[2])
    old = rbxm.rbx.curl(f'https://thumbnails.roblox.com/v1/assets?assetIds={TEST}&size={size}&format=Png')['data'][0]['imageUrl']; b = rbxm.build(src); f = out + '.rbxm'; open(f, 'wb').write(b); r = rbxm.put(f, asset=TEST); return r.get('revisionId'), rbxm.thumb(TEST, out, 40, size, old)
if __name__ == '__main__':
    A = 98687109401026
    print(shoot([(A, '#f0c428', 'rest', 3.0, 0), (A, '#ec7824', 'scared', 1.0, 0), (A, '#6080a8', 'angry', -1.0, 0), (A, '#e8e2d2', 'ko', -3.0, 0)], 'w/scene.png', cam=((0,1.2,-9),(0,1.1,0),50)))
