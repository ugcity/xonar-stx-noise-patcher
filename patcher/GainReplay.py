"""Offline gain replay. Emulate only pinned x64 mixer routines on synthetic stereo."""
import csv
import hashlib
import struct
import sys
from pathlib import Path

import numpy as np
import pefile
from unicorn import Uc, UC_ARCH_X86, UC_MODE_64, UC_HOOK_CODE
from unicorn.x86_const import (UC_X86_REG_RAX, UC_X86_REG_RCX, UC_X86_REG_RDX,
                               UC_X86_REG_RIP, UC_X86_REG_RSP, UC_X86_REG_R8, UC_X86_REG_R9)

# init, target update, sample rate, mode, mixer, allocator, external call site
ROUTINES = {
    "8.1.8.1823": (0x28a50, 0x1b7d60, 0x28e40, 0x28bd0, 0x299c0, 0x1b0160, 0x290f4),
    "8.1.11.5": (0x28aa0, 0x1b7df0, 0x28e90, 0x28c20, 0x29a10, 0x1b01a0, 0x29144),
    "10.0.8.1825": (0x10890, 0x1c1840, 0x10c60, 0x10a00, 0x117c0, 0x1ba150, 0x10f14),
}
ROUTINES["7.0.11.5"] = ROUTINES["8.1.11.5"]
D, STACK, END = 0x500000, 0x57f008, 0x580000


def replay(image, routines, db, n, simd, patched=False, control=False,
           mode=0, rate=48000, change=None, right=None, early=False, seed=0.0):
    B, img = image
    init, update, set_rate, set_mode, process, allocate, external = routines
    # Allocation and the external call are simulated. No host driver is loaded.
    u=Uc(UC_ARCH_X86,UC_MODE_64)
    u.mem_map(B,(len(img)+4095)&~4095);u.mem_write(B,img)
    u.mem_map(D,0x81000)
    S,M,P=D+0x5000,D+0x6000,D+0x7000
    def put(a,v,n=8):u.mem_write(a,int(v).to_bytes(n,'little',signed=True))
    def fl(a):return struct.unpack('<f',u.mem_read(a,4))[0]
    alloc=D+0x20000
    def hook(uc,addr,size,_):
       nonlocal alloc
       if addr==B+external:
           u.reg_write(UC_X86_REG_RAX,0)
           u.reg_write(UC_X86_REG_RIP,addr+size)
           return
       u.reg_write(UC_X86_REG_RAX,alloc)
       alloc+=(u.reg_read(UC_X86_REG_RCX)+63)&~63
       assert alloc<D+0x70000
       sp=u.reg_read(UC_X86_REG_RSP)
       u.reg_write(UC_X86_REG_RIP,int.from_bytes(u.mem_read(sp,8),'little'))
       u.reg_write(UC_X86_REG_RSP,sp+8)
    u.hook_add(UC_HOOK_CODE,hook,None,B+allocate,B+allocate)
    u.hook_add(UC_HOOK_CODE,hook,None,B+external,B+external)
    def call(a,*args):
       put(STACK,END)
       u.reg_write(UC_X86_REG_RSP,STACK)
       for r,v in zip([UC_X86_REG_RCX,UC_X86_REG_RDX,UC_X86_REG_R8,UC_X86_REG_R9],args):u.reg_write(r,v)
       try:u.emu_start(B+a,END,count=500000)
       except Exception:print(hex(a),hex(u.reg_read(UC_X86_REG_RIP)-B));raise
       assert u.reg_read(UC_X86_REG_RIP)==END
    put(STACK+40,simd)
    u.mem_write(D+0x90, struct.pack("<ff", seed, seed))
    call(init,D,2,n,S)
    put(M+0x150,D);put(M+0x50,S);put(M+0x168,1,4);put(S+0x508,1,4)
    put(S+0x4c4,32767,4)
    for j in range(8):put(S+0x520+4*j,round((right if right is not None and j==1 else db)*65536),4)
    if not early:call(update,M)
    call(set_rate,D,rate)
    call(set_mode,D,mode)
    g=fl(D+0x90)
    assert all(fl(D+0xd4+i)==(0 if patched else 1) for i in (0,4))
    if control:u.mem_write(D+0xd4,bytes(u.mem_read(D+0x90,8)))
    out=[]
    for block in range(2 if change is None else 4):
       if early and block==1:call(update,M)
       if block==2:
           put(S+0x508,1,4)
           for j in range(8):put(S+0x520+4*j,round(change*65536),4)
           call(update,M)
       for j in range(2):
           a=D+0x8000+j*4096;put(P+8*j,a)
           u.mem_write(a,struct.pack('<f',1024.)*n)
       call(process,D,P,n)
       arr=np.frombuffer(u.mem_read(D+0x8000,4*n),dtype='<f')/1024
       other=np.frombuffer(u.mem_read(D+0x9000,4*n),dtype="<f")/1024
       if right is None:assert np.array_equal(arr,other)
       out.append(arr if right is None else np.stack((arr,other)))
    return g,*out


def image(path, expected, patched):
    raw = Path(path).read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected:
        raise ValueError("File digest does not match the selected profile")
    pe = pefile.PE(data=raw, fast_load=True)
    if patched and not pe.verify_checksum():
        raise ValueError("Incorrect patched PE checksum")
    return pe.OPTIONAL_HEADER.ImageBase, bytes(pe.get_memory_mapped_image())


def main(profile, source, candidate):
    with Path(__file__).with_name("profiles.csv").open() as f:
        row = {r["Profile"]: r for r in csv.DictReader(f)}[profile]
    original = image(source, row["SYS_SHA256"], False)
    fixed = image(candidate, row["Unsigned_SHA256"], True)
    routines = ROUTINES[row["Version"]]

    # Check the allocation, channel flag and direct call order for this path.
    site = {0x28a50: 0x1b99e7, 0x28aa0: 0x1b9a77, 0x10890: 0x1c3457}[routines[0]]
    for _, code in (original, fixed):
        def direct(pc):
            assert code[pc] == 0xe8
            return pc + 5 + struct.unpack_from("<i", code, pc+1)[0]
        assert code[site-0x4a:site-0x44].hex() == "098108050000"
        factory = direct(site)
        assert direct(factory+0x27) == routines[5]
        assert direct(factory+0x40) == routines[0]
        assert tuple(direct(site+i) for i in (15, 38, 61)) == routines[1:4]
    print("Factory, update, rate and mode call sites verified at", hex(site))

    def run(variant, *args, **kwargs):
        return replay(fixed if variant == 1 else original, routines, *args,
                      patched=variant == 1, control=variant == 2, **kwargs)

    count = stereo = surge = early = 0
    print(profile, row["SYS_SHA256"], row["Unsigned_SHA256"])
    print("rate frames mode simd min_stock_peak_below_unity max_diff_block2 max_diff_later")
    for rate, n in [(44100, 128), (48000, 128), (96000, 256), (192000, 512),
                    (192000, 128), (48000, 512), (44100, 441), (48000, 480)]:
        for simd in (0, 1):
            for mode in (0, 1):
                second = later = 0
                peaks = []
                # Exercise the case where one block precedes the first target update.
                for variant in (0, 1):
                    default, first, next_block = run(variant, -24, n, simd, mode=mode,
                                                     rate=rate, early=True)
                    assert default == 0 and np.isfinite([first, next_block]).all()
                    if variant:
                        assert not first.any()
                    else:
                        assert first.max() > .98
                    assert 0 < next_block.max() < .064
                # A synthetic stale target is a negative control. Zero initial gain alone
                # cannot mute a unity target if updating it is delayed.
                for variant in (0, 1):
                    stale, first, _ = run(variant, -24, n, simd, mode=mode,
                                          rate=rate, early=True, seed=1.0)
                    assert stale == 1 and first.max() > .98
                    target, first, _ = run(variant, -24, n, simd, mode=mode,
                                           rate=rate, seed=1.0)
                    assert 0 < target < .064
                    if variant:
                        assert first.max() <= target + 1e-6
                early += 1
                for db in [-100, -60, -28.354431, -24.354431, -12, 0]:
                    change = -12 if db < -24 else -28.354431
                    runs = [run(v, db, n, simd, mode=mode, rate=rate, change=change)
                            for v in range(3)]
                    g, a, b, c, d = runs[0]
                    assert np.isfinite([a, b, c, d]).all()
                    if db < 0:
                        assert a.max() > .98 and a.max() > g
                        peaks.append(a.max())
                        surge += 1
                    else:
                        assert g == 1 and runs[1][1][0] <= 8/n and runs[1][1][-1] > .98
                    for target, x, y, z, w in runs[1:]:
                        assert target == g and np.isfinite([x, y, z, w]).all()
                        assert x.max() <= g + 1e-6 and x.min() >= -1e-6
                        if db == -100:
                            assert not x.any()
                        delta = np.max(abs(np.array([c, d]) - np.array([z, w])))
                        second = max(second, np.max(abs(b - y)))
                        later = max(later, delta)
                        assert second < 1e-5
                        if n == 512 and simd == 0 and mode == 1:
                            assert delta < 1e-7
                        elif n in (441, 480) and not simd:
                            assert delta < (1e-5 if mode == 0 else 1e-7)
                        elif n == 480 and simd and mode == 1:
                            assert delta < 1e-10
                        else:
                            assert delta == 0
                    if mode == 0:
                        assert np.allclose(b, g, atol=1e-5)
                        assert np.allclose(runs[2][1], g)
                    count += 1
                print(rate, n, mode, simd, min(peaks), second, later)
                for v in range(3):
                    for left, right in [(-100, -24.354431), (-12, -60), (0, -100)]:
                        a, b = run(v, left, n, simd, mode=mode, rate=rate, right=right)[1:]
                        for j, db in enumerate([left, right]):
                            x, y = run(v, db, n, simd, mode=mode, rate=rate)[1:]
                            assert np.array_equal([a[j], b[j]], [x, y])
                        stereo += 1
    assert (count, surge, stereo, early) == (192, 160, 288, 32)
    print(profile, "PASS", count, "conditions x 3 variants,", surge, "surge checks,",
          stereo, "stereo cases,", early, "early groups (zero and unity seeds plus update-first)")


if __name__ == "__main__":
    if not __debug__ or len(sys.argv) != 4:
        raise SystemExit("Use python without -O and supply Profile original.sys unsigned.sys")
    main(*sys.argv[1:])
