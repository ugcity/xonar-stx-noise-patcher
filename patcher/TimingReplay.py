"""Offline. Runs patched driver code in private memory with fake ports and clocks. No device access."""
import sys,struct
import hashlib, csv, pefile, capstone
from pathlib import Path
from unicorn import Uc,UC_ARCH_X86,UC_MODE_64,UC_HOOK_CODE,UC_HOOK_INSN
from unicorn.x86_const import *
here=Path(__file__).resolve().parent
OBJ,E,F,STACK,END=0x5000000,0x5010000,0x5020000,0x507f008,0x5080000
VOL=[UC_X86_REG_RCX,UC_X86_REG_RDX,UC_X86_REG_R8,UC_X86_REG_R9,UC_X86_REG_R10,UC_X86_REG_R11]
NV=[UC_X86_REG_RBX,UC_X86_REG_RBP,UC_X86_REG_RSI,UC_X86_REG_RDI,UC_X86_REG_R12,UC_X86_REG_R13,UC_X86_REG_R14,UC_X86_REG_R15]
class M:
    def __init__(s,path,step=9766):
        pe=path;s.im=bytes(pe.get_memory_mapped_image()).ljust(0x330000,b'\0')
        s.u=u=Uc(UC_ARCH_X86,UC_MODE_64);u.mem_map(B,0x340000);u.mem_write(B,s.im);u.mem_map(OBJ,0x81000)
        s.t=10**12;s.step=step;s.log=[];s.ports=bytearray(256);s.ports[0xa6]=0x30;s.alloc=OBJ+0x30000
        # fake OS routines live at magic addresses, installed through the import table
        s.api={}
        for k,(a,n) in enumerate(sorted(imports(pe).items())):
            m=0x6000000+16*k;s.api[m]=n;u.mem_write(B+a,struct.pack('<Q',m))
        u.mem_map(0x6000000,0x10000);u.mem_write(0x6000000,b'\xc3'*0x10000)
        u.hook_add(UC_HOOK_CODE,s.code,None,0x6000000,0x6010000)
        if self_start: u.hook_add(UC_HOOK_CODE,s.special,None,B+self_start,B+self_start+0x63)
        u.hook_add(UC_HOOK_INSN,s.rd,None,1,0,UC_X86_INS_IN);u.hook_add(UC_HOOK_INSN,s.wr,None,1,0,UC_X86_INS_OUT)
    def special(s,u,a,size,_):
        r=a-B
        if r==self_start:u.reg_write(UC_X86_REG_RAX,s.alloc);s.alloc+=0x100
        elif r-self_start in (0x17,0x22,0x5f):u.reg_write(UC_X86_REG_RAX,0)
        else:return
        u.reg_write(UC_X86_REG_RIP,a+size)
    def sys(s):return s.t//s.step*s.step
    def code(s,u,a,size,_):
        n=s.api[a];cx=u.reg_read(UC_X86_REG_RCX);v=0;s.t+=1
        assert u.reg_read(UC_X86_REG_RSP)%16==8,('stack misaligned calling',n)
        if n=='ExAllocatePoolWithTag':
            assert u.reg_read(UC_X86_REG_RDX) == 0x30
            v=s.alloc
            s.alloc+=0x100
        elif n=='KeQueryPerformanceCounter':assert cx==0;v=s.t;s.t+=4
        elif n=='PcGetTimeInterval':v=s.sys()-cx
        elif n=='KeStallExecutionProcessor':s.t+=10*cx
        elif n in('KeAcquireSpinLockRaiseToDpc','KeReleaseSpinLock'):pass
        else:raise AssertionError(n)
        u.reg_write(UC_X86_REG_RAX,v&(2**64-1))
        for r in VOL:u.reg_write(r,0xDEAD0000DEAD0000+r)      # real calls may destroy these
    def rd(s,u,p,size,_):s.t+=10;s.log.append((s.t,'R',p,s.ports[p]));return s.ports[p]
    def wr(s,u,p,size,v,_):s.t+=10;s.ports[p]=v;s.log.append((s.t,'W',p,v))
    def run(s,a,z):s.u.emu_start(B+a,z,count=3000000);assert s.u.reg_read(UC_X86_REG_RIP)==z,hex(s.u.reg_read(UC_X86_REG_RIP)-B)
    def put(s,a,v,n=8):s.u.mem_write(a,(v&(2**(8*n)-1)).to_bytes(n,'little'))
def cmds(log):
    o=[];m=v=None;tm=0
    for t,k,p,x in log:
        if k=='W' and p==0x91:m=x;tm=t
        if k=='W' and p==0x92:v=x
        if k=='W' and p==0x90:o.append((x,m,v,tm,t))
    return o
class Checked(M):
    depth=0
    calls=0
    status=0
    late=0
    def code(s,u,a,size,x):
        name=s.api[a]
        if name=='KeAcquireSpinLockRaiseToDpc':s.depth+=1
        if name=='KeReleaseSpinLock':s.depth-=1
        assert s.depth>=0
        if name!='KeDelayExecutionThread':return super().code(u,a,size,x)
        assert s.depth==0 and u.reg_read(UC_X86_REG_CR8)<=1
        sp=u.reg_read(UC_X86_REG_RSP)
        assert sp%16==8 and u.reg_read(UC_X86_REG_R8)==sp+40
        assert struct.unpack('<q',u.mem_read(sp+40,8))[0]==-10000
        assert u.reg_read(UC_X86_REG_RCX)==u.reg_read(UC_X86_REG_RDX)==0
        s.calls+=1
        if not s.status:s.t+=10000+s.late
        for r in VOL:u.reg_write(r,0xdeadbeef)
        u.reg_write(UC_X86_REG_RAX,s.status)

    def unrelated(s,chip,reg):
        s.log=[];w=s.u.reg_write
        for k,r in enumerate(NV):w(r,0x1111*(k+1))
        w(UC_X86_REG_RSP,STACK);s.put(STACK,END)
        w(UC_X86_REG_RCX,OBJ+0x18);w(UC_X86_REG_RDX,reg);w(UC_X86_REG_R8,16);w(UC_X86_REG_R9,chip)
        s.run(0x1b3470 if isinstance(s,Trial) else 0x23f50,END)
        assert all(s.u.reg_read(r)==0x1111*(k+1) for k,r in enumerate(NV))
        assert s.u.reg_read(UC_X86_REG_RSP)==STACK+8
        return s.log

class STX(Checked):
    def board(s):
        w=s.u.reg_write;w(UC_X86_REG_RSP,STACK-8);w(UC_X86_REG_RDI,OBJ);w(UC_X86_REG_R12,1);w(UC_X86_REG_RSI,OBJ+0x1000);w(UC_X86_REG_RBX,OBJ+0x1100)
        s.put(OBJ+0x110,subsystem,4);s.run(0x319238,B+0x3195cc);s.run(0x2e1cd8,B+0x2e1ce3)
        w(UC_X86_REG_RSI,4);w(UC_X86_REG_RBP,0x30);w(UC_X86_REG_RBX,0x10);s.run(0x31a1a6,B+0x31a314)
        s.put(E+0x40,OBJ)
    def fmt(s,rate):
        s.log=[];w=s.u.reg_write
        s.u.mem_write(F,struct.pack('<HHIIHHH',1,2,rate,rate*8,8,32,0));w(UC_X86_REG_RSP,STACK);s.put(STACK,END)
        for k,r in enumerate(NV):w(r,0x1111*(k+1))
        w(UC_X86_REG_RCX,E);w(UC_X86_REG_RDX,F);s.run(0x31fc38,END)
        assert s.u.reg_read(UC_X86_REG_EAX)==0 and all(s.u.reg_read(r)==0x1111*(k+1) for k,r in enumerate(NV)),'register not preserved'
        assert s.u.reg_read(UC_X86_REG_RSP)==STACK+8
        return s.log
class STXII(Checked):
    def board(s):
        w=s.u.reg_write;w(UC_X86_REG_RSP,STACK-8);w(UC_X86_REG_RDI,OBJ);w(UC_X86_REG_R12,1);w(UC_X86_REG_RSI,OBJ+0x1000);w(UC_X86_REG_RBX,OBJ+0x1100)
        s.put(OBJ+0x110,subsystem,4);s.run(0x319254,B+0x3195e8);s.run(0x2e1ca4,B+0x2e1caf)
        w(UC_X86_REG_RSI,4);w(UC_X86_REG_RBP,0x30);w(UC_X86_REG_RBX,0x10);s.run(0x31a1c2,B+0x31a330)
        s.put(E+0x40,OBJ)
    def fmt(s,rate):
        s.log=[];w=s.u.reg_write
        s.u.mem_write(F,struct.pack('<HHIIHHH',1,2,rate,rate*8,8,32,0));w(UC_X86_REG_RSP,STACK);s.put(STACK,END)
        for k,r in enumerate(NV):w(r,0x1111*(k+1))
        w(UC_X86_REG_RCX,E);w(UC_X86_REG_RDX,F);s.run(0x31fc60,END)
        assert s.u.reg_read(UC_X86_REG_EAX)==0 and all(s.u.reg_read(r)==0x1111*(k+1) for k,r in enumerate(NV)),'register not preserved'
        assert s.u.reg_read(UC_X86_REG_RSP)==STACK+8
        return s.log
class Trial(Checked):
    def board(s):
        w = s.u.reg_write
        w(UC_X86_REG_RSP, STACK-8)
        w(UC_X86_REG_RBX, OBJ)
        w(UC_X86_REG_RDI, OBJ+0x1100)
        w(UC_X86_REG_RSI, OBJ+0x1000)
        w(UC_X86_REG_R12, 1)
        w(UC_X86_REG_RDX, 5)
        s.put(OBJ+0x110, subsystem, 4)
        s.run(0x32aa88, B+0x32ae8a)
        assert s.u.mem_read(OBJ+0xaa8,4) == bytes([1,0,0,0])
        w(UC_X86_REG_RCX, OBJ)
        s.run(0x329496, B+0x3294a1)
        w(UC_X86_REG_RBP, OBJ+0x1800)
        w(UC_X86_REG_R15, 0)
        s.run(0x32b730, B+0x32b881)
        assert s.u.mem_read(OBJ+0x6e8,1) == bytes([1])
        s.put(E+0x40,OBJ)
    def fmt(s,rate):
        s.log=[];w=s.u.reg_write
        for r in NV:w(r,0)
        w(UC_X86_REG_RSP,STACK-8);w(UC_X86_REG_RDI,E);w(UC_X86_REG_RBP,F);w(UC_X86_REG_RBX,0xa0)
        s.put(F+4,rate,4)
        s.run(0x332bb0,B+0x332d53)
        assert s.u.reg_read(UC_X86_REG_RSP)==STACK-8 and not s.depth
        return s.log
def imports(pe):
    return {item.address - pe.OPTIONAL_HEADER.ImageBase: item.name.decode()
            for module in pe.DIRECTORY_ENTRY_IMPORT for item in module.imports}


def read_pe(path, digest):
    raw = Path(path).read_bytes()
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError("Unexpected input hash")
    return pefile.PE(data=raw)


def check_code(pe, kind):
    cs = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_64)
    start = pe.sections[-1].VirtualAddress
    assert pe.verify_checksum() and pe.sections[-1].Characteristics == 0x68000020
    assert start == (0x33d000 if kind == Trial else 0x32e000)
    site = 0x1b349b if kind == Trial else 0x23f78
    assert pe.get_data(site, 5) == b'\xe8' + struct.pack('<i', start-site-5)
    table = imports(pe)
    returns, calls = [], []
    for pc, size, op, args in cs.disasm_lite(pe.get_data(start, 160), start):
        if op == 'ret':
            break
        if 'rip' in args:
            dest = pc + size + struct.unpack('<i', pe.get_data(pc+size-4, 4))[0]
            if op == 'lea':
                assert pe.get_data(dest-5, 5).hex() == 'b216ff5038'
                returns.append(dest)
            else:
                assert op == 'call'
                calls.append((dest, table[dest]))
    assert returns == {STX:[0x320622,0x3205f8,0x3205e1],
                       STXII:[0x320760,0x320736,0x32071f],
                       Trial:[0x332d0c,0x332cf4,0x332cdc]}[kind]
    if kind == Trial:
        interval = (0x1e3318, 'PcGetTimeInterval')
        assert calls == [(0x1e31b8, 'KeDelayExecutionThread'), interval,
                         (0x1e3000, 'KeStallExecutionProcessor'), interval]
        # Straight-line writer suffix must restore saved RBX before any use.
        cs.detail = True
        pc = 0x1b34be
        saved = False
        for ins in cs.disasm(pe.get_data(pc, 0x1b358f-pc), pc):
            assert ins.address == pc and not ins.mnemonic.startswith('j')
            pc += ins.size
            if ins.address == 0x1b3572:
                assert ins.mnemonic == 'mov' and ins.op_str == 'rbx, qword ptr [rsp + 0x30]'
                saved = True
            elif not saved:
                assert not {'rbx','ebx','bx','bl','bh'}.intersection(
                    ins.reg_name(reg) for reg in ins.regs_access()[0])
        assert pc == 0x1b358f and saved and ins.mnemonic == 'ret'
        print("1825 writer restores RBX before use")
    else:
        assert calls == [(0x1da020, 'KeDelayExecutionThread')]
    print("Caller RVAs", [hex(x) for x in returns], "imports", calls)
    return start + (0x44 if kind == Trial else 0x43)


def main(profile, source, candidate):
    global B, self_start, subsystem
    with Path(__file__).with_name("profiles.csv").open() as f:
        row = {r["Profile"]: r for r in csv.DictReader(f)}[profile]
    subsystem = int(row['Subsystem'],16)
    kind, self_start = {'8.1.8.1823': (STX, 0x32170e), '8.1.11.5': (STXII, 0x32189a),
                        '7.0.11.5': (STXII, 0x32189a), '10.0.8.1825': (Trial, 0)}[row['Version']]
    orig = read_pe(source, row['SYS_SHA256'])
    new = read_pe(candidate, row['Unsigned_SHA256'])
    B = orig.OPTIONAL_HEADER.ImageBase
    assert B == new.OPTIONAL_HEADER.ImageBase and imports(orig) == imports(new)
    print(profile, row['SYS_SHA256'], row['Unsigned_SHA256'])
    irql_pc = check_code(new, kind)

    # Model only the CR8 read. Execute the real flags test, comparison and branches.
    def read_irql(u, pc, size, _):
        assert bytes(u.mem_read(pc, 4)).hex() == '440f20c0'
        u.reg_write(UC_X86_REG_RAX, level)
        u.reg_write(UC_X86_REG_RIP, pc+4)

    sites = {STX:(0x320622,0x3205f8,0x3205e1),
             STXII:(0x320760,0x320736,0x32071f),
             Trial:(0x332d0c,0x332cf4,0x332cdc)}[kind]
    site_for = dict(zip((44100,48000,96000,192000), (*sites,sites[-1])))
    for level, enabled, status, skew in [(0,True,0,0), (1,True,0,0), (2,True,0,0),
                                        (0,False,0,0), (0,True,0xc0000001,0),
                                        (0,True,0,-9900), (0,True,0,156250)]:
        a, b = kind(orig), kind(new)
        a.board()
        b.board()
        assert a.log == b.log and not b.calls
        for model in (a, b):
            assert model.u.mem_read(OBJ+0xaa8,4) == bytes([1,0,0,0])
            assert model.u.mem_read(OBJ+0x6e8,1) == bytes([1])
        if not level and enabled and not status and not skew:
            print("Subsystem", hex(subsystem), "selected single DAC setup")
        b.u.hook_add(UC_HOOK_CODE, read_irql, None, B+irql_pc, B+irql_pc)
        b.status = status
        for trial in (a, b):
            trial.u.reg_write(UC_X86_REG_CR8, level)
            trial.u.reg_write(UC_X86_REG_EFLAGS, 0x202 if enabled else 2)
        b.late = skew
        seen = []
        def observe(u, pc, size, _):
            sp = u.reg_read(UC_X86_REG_RSP)
            seen.append(int.from_bytes(u.mem_read(sp+0x30, 8), "little")-B)
        entry = B+new.sections[-1].VirtualAddress
        b.u.hook_add(UC_HOOK_CODE, observe, None, entry, entry)
        if not level and enabled and not status and not skew:
            for chip, reg in [(156,22),(152,20),(156,2),(152,16),(156,3)]:
                assert a.unrelated(chip,reg) == b.unrelated(chip,reg) and b.calls == 0
            assert seen == [END-B]*5
            print("PASS 5 unrelated writer calls including 9C/16")
        delayed, unchanged = [], []
        for rate in (32000,44100,48000,64000,88200,96000,176400,192000):
            seen.clear()
            a.t = b.t
            before = b.calls
            x, y = a.fmt(rate), b.fmt(rate)
            assert not b.depth and [e[1:] for e in x] == [e[1:] for e in y]
            assert all(a.u.reg_read(reg) == b.u.reg_read(reg) for reg in NV)
            eligible = rate in (44100,48000,96000,192000) and enabled and level <= 1
            assert b.calls - before == int(eligible)
            (delayed if b.calls > before else unchanged).append(rate)
            if rate in site_for:
                assert site_for[rate] in seen
                if not level and enabled and not status and not skew:
                    print(rate, "return", hex(site_for[rate]))
            if eligible and not status:
                first, second = cmds(y)
                assert first[:2] == (152,20) and second[:2] == (156,22)
                assert 10000+skew <= second[3]-first[4] <= 10200+skew
            else:
                assert x == y
        if not level and enabled and not status and not skew:
            print("Delay requested (Hz):", *delayed)
            print("Unchanged timing (Hz):", *unchanged)
        print("PASS 8 rates, modeled IRQL", level, "IF", enabled, "delay result", hex(status), "wake skew ticks", skew)


if __name__ == "__main__":
    if not __debug__ or len(sys.argv) != 4:
        raise SystemExit("Use python without -O and supply Profile original.sys unsigned.sys")
    main(*sys.argv[1:])
