import sys, pickle, time
from blocks import *
for n in sys.argv[1:]:
    t = time.time(); M = PARTS[n](); pickle.dump(M, open(f'/root/zk/hi/{n}.pkl', 'wb')); print(n, len(M['f']), '%.0fs' % (time.time() - t), flush=True)
