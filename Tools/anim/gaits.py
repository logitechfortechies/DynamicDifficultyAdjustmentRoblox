# gaits.py - gait parameters for the re-authored R6 locomotion clips (Dec 15 2026)
# Kept as the text block "gaits" inside TLN_R6_Anims.blend. Angles in degrees, distances in studs.
#   V         ground speed the clip is authored for (rate 1.0 at this speed)
#   frames    samples per cycle at 30 fps (cycle length = frames / 30)
#   beta      share of the cycle each foot is on the ground (0.5 = walk exchange, < 0.5 = flight)
#   coverage  how much of the body's travel the planted foot rolls through (1.0 = no sliding)
#   swing_tan how much the foot keeps its stance speed into / out of the swing (overshoot)
#   lift      how far the swinging leg tucks up (fake knee), lift_peak = where in the swing it peaks
GAITS = {
    "Walk Forward": dict(
        V=13.0, frames=16, beta=0.5, coverage=0.9, swing_tan=0.45, lift=0.30, lift_peak=0.42,
        lean=4.0, pitch_wobble=1.0, twist=4.0, sway=0.06, roll=1.5,
        arm_amp=24.0, arm_fwd=3.0, arm_out=4.0, arm_lag=0.06,
        head_counter=0.8, head_nod=1.0, head_lean_keep=0.6, leg_out=1.5, blur=0.03),
}
