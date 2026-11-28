# ally_masks.py (Nov 21 2026): respiratory protection for the ally cast (Alex: everyone masked for
# the Kegare outbreak, except the shrine keeper). Exec'd into ally_lite.py's namespace, so it uses the
# same helpers (shell / cyl / rbox / head_decal from ally_r6 + ally_cast). Head space: the R6 head
# cylinder, radius HEAD_R = 0.62, z 0.92..2.1, face towards -Y; eyes at z ~1.48, x +-0.19.
# Only existing palette tails are used, so AllyPalette_* stays valid.
import math


def _front(r, deg, z):
    a = math.radians(deg)
    return (r * math.sin(a), -r * math.cos(a), z)


def _straps(z_list, tail="Head_Black", a0=60, a1=300, r=(0.615, 0.64), h=0.06):
    for z in z_list:
        shell(tail, r[0], r[1], z, z + h, a0, a1, segs=24)


def gas_mask(canister="Head_Gear", body="Head_Black", top=1.66):
    """JGSDF-style full-face respirator: rubber facepiece, two lenses in metal rims, a front
    canister on a threaded port, an exhale valve under the chin, head harness"""
    # facepiece: the face plate plus a raised snout over nose and mouth
    shell(body, 0.6, 0.685, 0.97, top, -64, 64, segs=30)
    shell(body, 0.66, 0.73, 1.02, 1.34, -40, 40, segs=24)
    shell(body, 0.66, 0.705, 0.95, 1.02, -48, 48, segs=24)        # chin cup lip
    # lenses
    for deg in (-19, 19):
        cyl("Head_Metal", _front(0.672, deg, 1.48), _front(0.725, deg, 1.48), 0.16, segs=24)
        cyl("Head_Lens", _front(0.69, deg, 1.48), _front(0.738, deg, 1.48), 0.128, segs=24)
    # front canister (threaded port, drum, grille cap)
    cyl(body, (0, -0.72, 1.18), (0, -0.8, 1.16), 0.12, segs=20)
    cyl("Head_Metal", (0, -0.79, 1.162), (0, -0.83, 1.152), 0.15, segs=24)
    cyl(canister, (0, -0.82, 1.155), (0, -1.0, 1.11), 0.17, segs=28)
    cyl("Head_Black", (0, -0.995, 1.112), (0, -1.025, 1.104), 0.13, segs=24)
    # exhale valve housing under the chin, voicemitter disc
    rbox(body, (0.16, 0.12, 0.1), (0, -0.7, 0.98), r=0.03, segs=2)
    cyl("Head_Metal", _front(0.69, -42, 1.2), _front(0.73, -42, 1.2), 0.07, segs=16)
    # harness straps round the back of the head
    _straps((1.18, 1.44, 1.66), tail=body if body.endswith("Black") else "Head_Black")


def half_mask(body="Head_Black", cartridge="Head_Grey", band="Head_Black"):
    """half-face respirator over nose and mouth with twin cartridges on the cheeks"""
    shell(body, 0.6, 0.68, 1.0, 1.4, -50, 50, segs=26)
    shell(body, 0.66, 0.72, 1.06, 1.3, -26, 26, segs=16)            # nose bridge / valve boss
    cyl("Head_Metal", (0, -0.71, 1.14), (0, -0.76, 1.13), 0.07, segs=16)   # exhale valve
    for deg in (-40, 40):
        cyl(cartridge, _front(0.64, deg, 1.18), _front(0.79, deg, 1.18), 0.14, segs=24)
        cyl("Head_Black", _front(0.785, deg, 1.18), _front(0.805, deg, 1.18), 0.1, segs=20)
    _straps((1.22, 1.5), tail=band, a0=52, a1=308)


def scba_mask():
    """firefighter's SCBA facepiece: rubber seal, one wide panoramic lens, regulator with a red
    ring and a hose stub dropping to the chest"""
    shell("Head_Black", 0.6, 0.68, 0.96, 1.86, -66, 66, segs=32)
    shell("Head_Lens", 0.675, 0.7, 1.28, 1.8, -54, 54, segs=30)
    shell("Head_Black", 0.695, 0.715, 1.26, 1.3, -56, 56, segs=30)  # lens frame, bottom
    shell("Head_Black", 0.695, 0.715, 1.78, 1.82, -56, 56, segs=30) # lens frame, top
    cyl("Head_Black", (0, -0.7, 1.12), (0, -0.86, 1.08), 0.16, segs=24, r2=0.14)
    cyl("Head_Red", (0, -0.83, 1.088), (0, -0.87, 1.078), 0.15, segs=24)
    cyl("Head_Black", (0, -0.86, 1.08), (0.18, -0.86, 0.95), 0.06, segs=12)
    _straps((1.2, 1.5, 1.8), tail="Head_Black", a0=66, a1=294)


MASKS = {
    "Soldier": lambda: gas_mask(),
    "Medic": lambda: gas_mask(),
    "Officer": lambda: gas_mask(canister="Head_Uniform"),
    "Police": lambda: half_mask(body="Head_Black", cartridge="Head_Grey"),
    "Worker": lambda: half_mask(body="Head_Grey", cartridge="Head_Yellow", band="Head_Black"),
    "Firefighter": lambda: scba_mask(),
    # Doctor: already wears the surgical mask; Keeper: the priest goes bare-faced
}
