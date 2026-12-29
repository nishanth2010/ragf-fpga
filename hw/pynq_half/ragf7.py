"""The smaller design (stored tables, colour filtered at a quarter of the size) on a PYNQ-Z2. One register write starts the whole image: the DMA reads a list of descriptors (sampled rows, then the image) from memory by itself.
python3 ragf7.py 1920x1080 [frames]     check every output value against the model, then measure time
python3 ragf7.py in.png out.png         enhance one image (its size must match a bitstream)"""
import sys, os, time, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); PITCH = {400: 16, 720: 32, 1080: 64}; NW = 3882; NB = 1008; MAXB = (1 << 20)-1
def strip_rows(H, p): o = (p-8)//2//8*8; return [o+p*k for k in range((H-8-o)//p+1)]
pack = lambda x: x[..., 0].astype(np.uint32) | x[..., 1].astype(np.uint32) << 8 | x[..., 2].astype(np.uint32) << 16

class Ring:
    """Two copies of one image's descriptor list, linked in a circle. They are used in turn, so the tail pointer always moves. 16 words per descriptor."""
    def __init__(s, pieces, alloc):
        n = len(pieces); s.n = n; s.d = alloc((2*n, 16), np.uint32); s.d[:] = 0; p = s.d.physical_address; s.p = p
        for k in range(2*n):
            a, l = pieces[k % n]; s.d[k, 0] = p+64*((k+1) % (2*n)); s.d[k, 2] = a; s.d[k, 6] = l | ((k % n == 0) << 27) | ((k % n == n-1) << 26)
        s.half = 0
    def open(s, r, b):          # r: DMA registers, b: first word of this channel
        r[b] = 4                # reset (both channels)
        while r[b] & 4: pass
        s.d[:, 7] = 0; s.half = 0; s.r = r; s.b = b
    def arm(s): s.r[s.b+2] = s.p; s.r[s.b] = 1
    def go(s):
        h = s.half; s.d[(1-h)*s.n:(2-h)*s.n, 7] = 0; s.half = 1-h; s.r[s.b+4] = s.p+64*((h+1)*s.n-1)      # one write starts everything
        s.last = (h+1)*s.n-1
    def wait(s):
        t = time.perf_counter()
        while not (int(s.d[s.last, 7]) >> 31):
            if time.perf_counter()-t > 2: raise RuntimeError(f'DMA did not finish, status {int(s.r[s.b+1]):08x}')
        assert not (int(s.r[s.b+1]) & 0x770), f'DMA error, status {int(s.r[s.b+1]):08x}'

class Ragf7:
    def __init__(s, size='600x400', params='lol'):
        from pynq import Overlay, allocate, Clocks, MMIO
        s.W, s.H = map(int, size.split('x')); s.ol = Overlay(f'{HERE}/ragf7_{size}.bit'); Clocks.fclk0_mhz = 142.857 if s.W == 1920 else 100; time.sleep(.05); s.mhz = Clocks.fclk0_mhz
        r = s.reg = s.ol.ragf4.mmio.array; assert (int(r[1]), int(r[2]), int(r[3])) == (s.W, s.H, 0x52414737), 'the loaded design does not match'
        s.a = allocate((s.H, s.W), np.uint32); s.b = allocate((s.H, s.W), np.uint32)
        s.rows = strip_rows(s.H, PITCH[s.H]); Ns = 8*s.W*len(s.rows); w = np.fromfile(f'{HERE}/net7_{params}.bin', np.uint32).tolist(); t = time.perf_counter(); r[0x710] = 0
        for v in w[:NW]: r[0x711] = v
        for v in w[NW:NW+NB]: r[0x713] = v          # the 16 stored tables
        assert len(w) == NW+NB+10; k = w[NW+NB:]; r[0x712] = k[0]
        for i in range(8): r[0x715+i] = k[2+i]      # noise fit and index constants
        r[0x714] = ((1 << 34)//Ns+1) >> 1; r[0x702] = Ns; r[0x703] = len(s.rows) << 22 | PITCH[s.H] << 11 | s.rows[0]; r[0x700] = 0; s.setup_ms = (time.perf_counter()-t)*1e3
        L = 4*s.W; m = MAXB//L; img = lambda q: [(q+k*L, min(m, s.H-k)*L) for k in range(0, s.H, m)]; A = s.a.physical_address
        s.tx = {1: Ring([(A+k*L, 8*L) for k in s.rows]+img(A), allocate), 2: Ring(img(A), allocate)}; s.rx = Ring(img(s.b.physical_address), allocate)
        s.dma = MMIO(s.ol.ip_dict['dma']['phys_addr'], 0x10000).array
    def mode(s, m): s.reg[0x701] = m; s.m = m; s.tx[m].open(s.dma, 0); s.rx.open(s.dma, 12); s.tx[m].arm(); s.rx.arm()
    def run(s): s.rx.go(); s.tx[s.m].go(); s.rx.wait()
    def info(s): z = int(s.reg[4]); return dict(overflow=int(s.reg[0]) >> 31, frames=int(s.reg[0]) & 0xffff, z=(z & 0xffff, z >> 16), table_clocks=int(s.reg[6]))

if __name__ == '__main__':
    if len(sys.argv) == 3 and not sys.argv[2].isdigit():
        from PIL import Image
        im = np.array(Image.open(sys.argv[1]).convert('RGB')); d = Ragf7(f'{im.shape[1]}x{im.shape[0]}'); d.mode(1); d.a[:] = pack(im); d.run(); o = np.array(d.b)
        Image.fromarray(np.stack([o & 255, o >> 8 & 255, o >> 16 & 255], -1).astype(np.uint8)).save(sys.argv[2]); print(d.info())
    else:
        size = sys.argv[1] if len(sys.argv) > 1 else '600x400'; N = int(sys.argv[2]) if len(sys.argv) > 2 else 200
        g = np.load(f'{HERE}/golden7_{size}.npz'); X = [pack(x) for x in g['x']]; Y = {k: pack(g[k]) for k in ('y00', 'y11', 'y01', 'y10')}     # yAB: image A with the tables of image B
        d = Ragf7(size); print(f'{size}: clock {d.mhz:.3f} MHz, set-up {d.setup_ms:.0f} ms (once), {d.tx[1].n} descriptors per image, one start'); ok = True
        for name, m in (('image with its own tables', 1), ('video, tables of the image before', 2)):
            d.mode(m); t = []; wrong = 0; last = 1 if m == 2 else None
            for n in range(N):
                i = (n >> 1) & 1 if m == 2 else n & 1; d.a[:] = X[i]; d.b[:] = 0; a = time.perf_counter(); d.run(); t.append((time.perf_counter()-a)*1e3)
                w = Y[f'y{i}{i if m == 1 else last}']; last = i; wrong += int(((np.asarray(d.b) & 0xffffff) != w).sum())
            t = np.array(t); q = d.info(); ok &= wrong == 0 and not q['overflow']; md = float(np.median(t))
            print(f'{name}: {N} frames, wrong pixels {wrong} of {N*d.W*d.H}, overflow {q["overflow"]}, whole time per image median {md:.3f} ms (min {t.min():.3f}, max {t.max():.3f}) = {1e3/md:.1f} images/s, table computation {q["table_clocks"]} clocks = {q["table_clocks"]/d.mhz/1e3:.3f} ms')
        for name, m in (('image with its own tables', 1), ('video', 2)):
            d.mode(m); d.run(); a = time.perf_counter()
            for n in range(N): d.run()
            a = (time.perf_counter()-a)*1e3/N; print(f'{name}, {N} images without pause: {a:.3f} ms per image = {1e3/a:.1f} images/s')
        print('PASS' if ok else 'FAIL')
