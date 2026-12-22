import sys,os,glob
from PIL import Image,ImageDraw
P=r"C:\\Users\\ACER\\Documents\\TheLastNoobian\\Assets\\Spells_Unknown\\preview"
n=sys.argv[1]
main=Image.open(os.path.join(P,n+".png")).convert("RGB")
subs=sorted(glob.glob(os.path.join(P,n+"__*.png")))
S=main.height//2
cols=(len(subs)+1)//2
W=Image.new("RGB",(main.width+cols*S,main.height))
W.paste(main,(0,0))
for i,f in enumerate(subs):
    im=Image.open(f).convert("RGB").resize((S,S)); ImageDraw.Draw(im).text((6,6),os.path.basename(f)[:-4].split("__")[1],fill=(255,255,120))
    W.paste(im,(main.width+(i//2)*S,(i%2)*S))
W.save(os.path.join(P,"_"+n+"_sheet.png")); print("SHEET",W.size)
