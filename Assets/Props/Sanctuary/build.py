"""python3 build.py <AssetName|all> [--no-preview] [--samples N] [--angle az,el]
Builds the asset(s), exports FBX + manifest to out/fbx, renders out/preview/<name>.png."""
import sys, os, importlib, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets"))
import kit

MODULES = ["lanterns", "gates", "shrines", "halls", "statues", "props", "foliage"]


def registry():
    reg = {}
    for m in MODULES:
        try:
            mod = importlib.import_module(m)
        except ModuleNotFoundError:
            continue
        reg.update(getattr(mod, "BUILDERS", {}))
    return reg


def main():
    args = sys.argv[1:]
    preview = "--no-preview" not in args
    reuse = "--reuse-bake" in args
    samples = 24
    angle = (-35, 22)
    names = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--samples":
            samples = int(args[i + 1]); i += 1
        elif a == "--angle":
            angle = tuple(float(x) for x in args[i + 1].split(",")); i += 1
        elif not a.startswith("--"):
            names.append(a)
        i += 1
    reg = registry()
    if names == ["all"]:
        names = list(reg)
    for n in names:
        t = time.time()
        kit.reset()
        A = reg[n]()
        objs = kit.bake_atlas(A, reuse=reuse) if getattr(A, "bake", False) else A.build()
        man = A.export()
        print(f"{n}: {man['tris']} tris, size {man['size']} studs, parts {[(k, v['tris']) for k, v in man['parts'].items()]}  ({time.time() - t:.1f}s)")
        if preview:
            p = kit.preview(n, objs, angle=angle, samples=samples)
            print("  preview", p, f"({time.time() - t:.1f}s)")


if __name__ == "__main__":
    main()
