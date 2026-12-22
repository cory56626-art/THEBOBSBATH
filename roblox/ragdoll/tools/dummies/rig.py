"""The dummies' skeleton in studs, in Roblox axes (x = the dummy's right, y up, -z = front), origin at the root part.
Heights are the game's own R15 skeleton; hips and shoulders are narrower than Roblox's boxes, like a real body."""
import numpy as np
V = lambda *a: np.array(a, float)
HIP_X, SHO_X, ELB_X, WRI_X = 0.345, 0.80, 1.045, 1.10
J = {  # where each joint turns
    "Root": V(0, -0.80, 0), "Waist": V(0, -0.598, 0.02), "Neck": V(0, 1.300, 0.03),
    "RightShoulder": V(SHO_X, 1.010, 0.03), "RightElbow": V(ELB_X, 0.163, 0.06), "RightWrist": V(WRI_X, -0.700, -0.02),
    "RightHip": V(HIP_X, -1.000, 0.01), "RightKnee": V(HIP_X + .015, -2.151, -0.01), "RightAnkle": V(HIP_X + .02, -3.330, 0.09),
}
for k in list(J):
    if k.startswith("Right"): J["Left" + k[5:]] = J[k] * V(-1, 1, 1)
PARTS = ["Head", "UpperTorso", "LowerTorso"] + [s + p for s in ("Left", "Right") for p in
         ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")]
SOLE, TOP = -3.642, 2.446
