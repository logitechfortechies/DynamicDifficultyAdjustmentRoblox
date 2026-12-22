# run_queue.py: builds spell models one after another (one Blender at a time, low priority), retries a bake that ran out of memory
#   python run_queue.py spell_old20.py:SK_Kiri spell_yokai.py:SK_Suzaku ...      -> queue.log
import subprocess, sys, os, time
WK = os.path.dirname(os.path.abspath(__file__))
BL = r"D:\SteamLibrary\steamapps\common\Blender\blender.exe"
LOG = os.path.join(WK, "queue.log")


def say(*a):
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(time.strftime("%H:%M:%S ") + " ".join(map(str, a)) + "\n")


open(LOG, "w").close()
for job in sys.argv[1:]:
    script, name = job.split(":")
    for attempt in range(1, 4):
        t = time.time()
        r = subprocess.run([BL, "-b", "--factory-startup", "--python", os.path.join(WK, script), "--", name], capture_output=True, text=True, encoding="utf-8", errors="replace",
                           creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS | subprocess.CREATE_NO_WINDOW)
        out = r.stdout + r.stderr
        with open(os.path.join(WK, "queue_last.log"), "w", encoding="utf-8") as f:
            f.write(out)
        oom = "out of GPU memory" in out or "Out of memory" in out or "EXCEPTION" in out
        built = [l for l in out.splitlines() if l.startswith("UNK_BUILT") or l.startswith("UNK_FAIL")]
        err = [l for l in out.splitlines() if "Error:" in l or l.startswith("  File")][-4:]
        say(name, "try", attempt, f"{time.time() - t:.0f}s", "OOM" if oom else "ok", built[-1] if built else "NO RESULT", "" if built and built[-1].startswith("UNK_BUILT") else err)
        if not oom:
            break
        time.sleep(8)
say("QUEUE_DONE")
