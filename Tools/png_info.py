import struct, os, glob
d = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons\tex"
for p in sorted(glob.glob(os.path.join(d, "*.png"))):
    with open(p, "rb") as f:
        head = f.read(33)
    w, h, depth, ctype = struct.unpack(">IIBB", head[16:26])
    print("%-28s %5dx%-5d depth=%d ctype=%d size=%7d KB" % (os.path.basename(p), w, h, depth, ctype, os.path.getsize(p) // 1024))
