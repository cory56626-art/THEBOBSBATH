"""Lighting for Larry's apartment: warm interior, future lighting, gentle bloom."""
from rbx import Inst


def build_lighting():
    li = Inst("Lighting", "Lighting")
    li.set("TimeOfDay", "string", "14:00:00")
    li.set("Brightness", "float", 2.0)
    li.set("Technology", "token", 4)  # Future
    li.set("Ambient", "Color3", (70, 60, 52))
    li.set("OutdoorAmbient", "Color3", (120, 110, 100))
    li.set("EnvironmentDiffuseScale", "float", 0.6)
    li.set("EnvironmentSpecularScale", "float", 0.5)
    li.set("GlobalShadows", "bool", True)
    cc = Inst("ColorCorrectionEffect", "Mood", Brightness=("float", 0.02), Contrast=("float", 0.08),
              Saturation=("float", 0.12), TintColor=("Color3", (255, 246, 236)))
    bloom = Inst("BloomEffect", "Bloom", Intensity=("float", 0.6), Size=("float", 24), Threshold=("float", 1.4))
    atm = Inst("Atmosphere", "Atmosphere", Density=("float", 0.32), Offset=("float", 0.1), Color=("Color3", (200, 190, 200)),
               Decay=("Color3", (120, 110, 130)), Glare=("float", 0.1), Haze=("float", 1.2))
    li.add(cc, bloom, atm)
    return li
