# kit3 - shared finishes for the v3 guns (Dec 18 2026)
# The audit (Dec 16) found most gun parts baked to a similar mid-grey. These finishes are chosen to sit
# far apart in value and hue, so each gun reads as 2-3 clearly different materials:
# black nitride / satin or polished stainless / gold TiN / FDE or tungsten cerakote / oiled walnut / rosewood.
def add_kinds(G):
    K = G["KINDS"]
    K["nitride"] = dict(base=(0.020, 0.021, 0.024), wear=(0.40, 0.41, 0.43), metal=1, rough=0.40, scratch=0.45, patch=0.35)
    K["blued_deep"] = dict(base=(0.016, 0.022, 0.040), wear=(0.52, 0.53, 0.56), metal=1, rough=0.24, scratch=0.4, patch=0.3)
    K["satin"] = dict(base=(0.40, 0.41, 0.43), wear=(0.66, 0.67, 0.69), metal=1, rough=0.34, scratch=0.30, patch=0.45)
    K["polished"] = dict(base=(0.62, 0.63, 0.65), wear=(0.82, 0.83, 0.85), metal=1, rough=0.16, scratch=0.25, patch=0.2)
    K["case_hard"] = dict(base=(0.30, 0.27, 0.24), wear=(0.62, 0.60, 0.58), metal=1, rough=0.26, mottle=0.9, scratch=0.3)
    K["tin_gold"] = dict(base=(0.66, 0.48, 0.17), wear=(0.88, 0.78, 0.52), metal=1, rough=0.28, scratch=0.25, patch=0.2)
    K["polymer_blk"] = dict(base=(0.026, 0.026, 0.028), wear=(0.13, 0.13, 0.135), metal=0, rough=0.58, stipple=0.5, edge=0.6, patch=0.35)
    K["grip_stipple"] = dict(base=(0.022, 0.022, 0.024), wear=(0.10, 0.10, 0.105), metal=0, rough=0.70, stipple=1.0, edge=0.4)
    K["cerakote_fde"] = dict(base=(0.27, 0.19, 0.105), wear=(0.48, 0.39, 0.28), metal=0, rough=0.50, edge=0.7, scratch=0.3, patch=0.35)
    K["cerakote_grey"] = dict(base=(0.080, 0.084, 0.088), wear=(0.36, 0.37, 0.38), metal=0, rough=0.48, edge=0.8, scratch=0.35, patch=0.3)
    K["cerakote_od"] = dict(base=(0.085, 0.10, 0.052), wear=(0.24, 0.26, 0.19), metal=0, rough=0.50, edge=0.7, scratch=0.3, patch=0.3)
    K["anodized_blk"] = dict(base=(0.030, 0.031, 0.034), wear=(0.34, 0.35, 0.36), metal=0, rough=0.48, scratch=0.3, edge=0.9, patch=0.3)
    K["walnut_fig"] = dict(base=(0.155, 0.062, 0.025), wear=(0.34, 0.19, 0.09), metal=0, rough=0.32, grain=1.0, edge=0.45, mottle=0.35)
    K["rosewood"] = dict(base=(0.080, 0.026, 0.013), wear=(0.21, 0.085, 0.045), metal=0, rough=0.32, grain=1.0, edge=0.45)
    K["ebony"] = dict(base=(0.012, 0.010, 0.009), wear=(0.10, 0.08, 0.07), metal=0, rough=0.22, edge=0.3)
    K["bakelite_red"] = dict(base=(0.15, 0.036, 0.018), wear=(0.32, 0.12, 0.06), metal=0, rough=0.36, mottle=0.6, edge=0.4)
    K["rubber_hogue"] = dict(base=(0.016, 0.016, 0.017), wear=(0.06, 0.06, 0.062), metal=0, rough=0.82, stipple=0.75, edge=0.35, patch=0.3)
    K["shell_red"] = dict(base=(0.55, 0.035, 0.03), wear=(0.70, 0.30, 0.28), metal=0, rough=0.38, edge=0.4)
    return K
