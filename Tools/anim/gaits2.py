# gaits2.py - every re-authored locomotion clip (Dec 15 2026). Text block "gaits2" in TLN_R6_Anims.blend.
# Each entry: clip name -> (folder, old clip to copy priority / joints / held poses from, parameters).
# Angles in degrees, distances in studs. See gait2.py for what each parameter does.

WALK = dict(V=13.0, frames=16, beta=0.5, coverage=0.9, swing_tan=0.45, lift=0.30, lift_peak=0.42,
            lean=4.0, pitch_wobble=1.0, twist=4.0, sway=0.06, roll=1.5,
            arm_amp=24.0, arm_fwd=3.0, arm_out=3.0, arm_lag=0.06,
            head_counter=0.8, head_nod=1.0, head_lean_keep=0.6, leg_out=1.5, blur=0.03)
SHUFFLE = dict(WALK, mode="shuffle", frames=18, coverage=0.6, swing_tan=0.3, lift=0.26, lift_peak=0.45,
               lean=3.0, pitch_wobble=0.6, twist=0.0, sway=0.05, roll=1.2, roll_base=2.5,
               arm_amp=8.0, arm_fwd=4.0, arm_out=7.0, head_nod=0.6, adduct_max=4.0)
SPRINT = dict(WALK, V=19.0, frames=15, beta=0.36, coverage=0.92, swing_tan=0.8, lift=0.45, lift_peak=0.38,
              lean=11.0, pitch_wobble=1.5, twist=6.0, sway=0.05, arm_amp=50.0, arm_fwd=10.0, arm_out=6.0,
              arm_lag=0.05, head_counter=0.85, head_nod=1.5, head_lean_keep=0.7, flight_rise=0.06, blur=0.02)
HURT = dict(WALK, frames=18, betaL=0.6, coverage=0.7, swing_tan=0.35, liftL=0.30, liftR=0.10,
            use_old_base=True, keep_torso=True, keep_head=True, lean=0.0, pitch_wobble=2.5, twist=3.0,
            sway=0.07, roll=2.0, fixed_arm="Left Arm", arm_amp=16.0, arm_fwd=2.0)
HURT_SHUFFLE = dict(SHUFFLE, frames=20, coverage=0.65, use_old_base=True, keep_torso=True, keep_head=True,
                    keep_torso_axes=(1, 0.3, 0), lean=0.0, pitch_wobble=1.8, fixed_arm="Left Arm", lift=0.24)
SPRINT_HURT = dict(SPRINT, frames=17, betaL=0.40, betaR=0.30, strikeR=0.80, coverage=0.85,
                   liftL=0.42, liftR=0.15, use_old_base=True, keep_torso=True, keep_head=True, lean=0.0,
                   pitch_wobble=2.5, fixed_arm="Left Arm", arm_amp=40.0)
CROUCH = dict(WALK, V=6.0, frames=24, coverage=0.75, ground="fixed", root_drop=0.78, bob_amp=0.035,
              use_old_base=True, keep_torso=True, keep_head=True, lean=0.0, pitch_wobble=0.8,
              leg_base=12.0, lift=0.18, twist=2.0, sway=0.04, arm_amp=8.0, arm_fwd=7.0, arm_out=6.0)
CROUCH_SHUFFLE = dict(SHUFFLE, V=6.0, frames=24, coverage=0.75, ground="fixed", root_drop=0.78, bob_amp=0.03,
                      use_old_base=True, keep_torso=True, keep_head=True, lean=0.0, leg_base=12.0, lift=0.15,
                      arm_amp=5.0, arm_fwd=7.0)
# holding a gun: torso, head and arms stay exactly in the clip's gun pose (grips were tuned on it)
GUN = dict(use_old_base=True, keep_torso=True, keep_head=True, arms="fixed", arm_sway=1.0,
           lean=0.0, twist=1.5, pitch_wobble=0.6)

def d(base, **kw):
    x = dict(base); x.update(kw); return x

P, W = "PlayerAnimSaves", "WeaponAnimSaves"
CLIPS = {
    "Walk Forward":        (P, "Walk Forward", d(WALK)),
    "Walk Back":           (P, "Walk Back", d(WALK, dir=180, lean=1.0, arm_amp=18.0, twist=3.0, coverage=0.85, swing_tan=0.35, lift=0.26)),
    # diagonals cross-step: the feet land toward the line of travel, so no in-swing limit
    "Walk Forward Left":   (P, "Walk Forward", d(WALK, dir=-45, arm_amp=20.0, twist=3.0, adduct_max=40.0)),
    "Walk Forward Right":  (P, "Walk Forward", d(WALK, dir=45, arm_amp=20.0, twist=3.0, adduct_max=40.0)),
    "Walk Back Left":      (P, "Walk Back", d(WALK, dir=-135, lean=1.0, arm_amp=16.0, twist=2.5, coverage=0.85, swing_tan=0.35, lift=0.26, adduct_max=40.0)),
    "Walk Back Right":     (P, "Walk Back", d(WALK, dir=135, lean=1.0, arm_amp=16.0, twist=2.5, coverage=0.85, swing_tan=0.35, lift=0.26, adduct_max=40.0)),
    "Walk Left":           (P, "Walk Left", d(SHUFFLE, dir=-90)),
    "Walk Right":          (P, "Walk Right", d(SHUFFLE, dir=90)),
    "Sprint":              (P, "Sprint", d(SPRINT)),
    "Walk Forward Hurt":   (P, "Walk Forward Hurt", d(HURT)),
    "Walk Hurt Back":      (P, "Walk Hurt Back", d(HURT, dir=180, coverage=0.65)),
    "Walk Left Hurt":      (P, "Walk Left Hurt", d(HURT_SHUFFLE, dir=-90)),
    "Walk Right Hurt":     (P, "Walk Right Hurt", d(HURT_SHUFFLE, dir=90)),
    "Sprint Hurt":         (P, "Sprint Hurt", d(SPRINT_HURT)),
    "Crouch (Walk)":       (P, "Crouch (Walk)", d(CROUCH)),
    "Crouch Walk Back":    (P, "Crouch Walk Back", d(CROUCH, dir=180)),
    "Crouch Walk Left":    (P, "Crouch Walk Left", d(CROUCH_SHUFFLE, dir=-90)),
    "Crouch Walk Right":   (P, "Crouch Walk Right", d(CROUCH_SHUFFLE, dir=90)),
}
for gun in ("Rifle", "Pistol"):
    CLIPS.update({
        gun + " Walk Forward":      (W, gun + " Walk Forward", d(WALK, **GUN)),
        gun + " Walk Back":         (W, gun + " Walk Back", d(WALK, dir=180, coverage=0.85, swing_tan=0.35, lift=0.26, **GUN)),
        gun + " Walk Left":         (W, gun + " Walk Left", d(SHUFFLE, dir=-90, **GUN)),
        gun + " Walk Right":        (W, gun + " Walk Right", d(SHUFFLE, dir=90, **GUN)),
        gun + " Sprint":            (W, gun + " Sprint", d(SPRINT, **d(GUN, twist=3.0, pitch_wobble=1.2))),
        gun + " Walk Hurt":         (W, gun + " Walk Hurt", d(HURT, fixed_arm=None, **GUN)),
        gun + " Crouch Walk":       (W, gun + " Crouch Walk", d(CROUCH, **GUN)),
        gun + " Crouch Walk Back":  (W, gun + " Crouch Walk Back", d(CROUCH, dir=180, **GUN)),
        gun + " Crouch Walk Left":  (W, gun + " Crouch Walk Left", d(CROUCH_SHUFFLE, dir=-90, **GUN)),
        gun + " Crouch Walk Right": (W, gun + " Crouch Walk Right", d(CROUCH_SHUFFLE, dir=90, **GUN)),
    })
