#!/usr/bin/env python3
"""Which graphics card does the work, and tools for AI, for Ararya Shell Settings > Drivers.
  gpu.py state                       cards, the choice for everything, the choice per app, AI packages
  gpu.py all auto|nvidia|main        for every app started from now on
  gpu.py app ID auto|nvidia|main     for one app, through its entry in ~/.local/share/applications
  gpu.py size SET                    how much a set of packages downloads
  gpu.py install SET                 in a terminal; pacman shows the list and asks first
  gpu.py try cuda|torch|npu          really calculates something"""
import ctypes, json, os, re, shlex, shutil, subprocess, sys, time
from pathlib import Path

HOME = Path.home()
HYPR = Path(os.environ.get("ARARYA_HYPR") or HOME / ".config/hypr")
APPS = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "applications"
RUN = str(Path(__file__).resolve().parent / "bin/ararya-gpu")
DATA = HYPR / "gpu-data.lua"
V, E = Path("/usr/share/vulkan/icd.d"), Path("/usr/share/glvnd/egl_vendor.d")
SETS = {"cuda": ["cuda", "cudnn"], "torch": ["python-pytorch-cuda", "python-numpy"], "ollama": ["ollama-cuda"], "docker": ["nvidia-container-toolkit"],
    "npu": ["intel-npu-driver", "intel-npu-compiler", "openvino", "openvino-intel-npu-plugin", "python-openvino", "python-numpy"], "opencl": ["opencl-nvidia", "intel-compute-runtime", "clinfo"]}


def run(*a, t=30, **k):
    try: r = subprocess.run(a, capture_output=True, text=True, errors="replace", timeout=t, stdin=subprocess.DEVNULL, **k); return r.returncode, r.stdout, r.stderr
    except FileNotFoundError: return 127, "", ""
    except subprocess.TimeoutExpired: return 124, "", ""
def read(p):
    try: return Path(p).read_text(errors="replace")
    except OSError: return ""
def say(**k): print(json.dumps(k), flush=True)


def cards():
    out = []
    for d in Path("/sys/bus/pci/devices").iterdir():
        if read(d / "class").startswith("0x03"): out.append({"maker": {"0x10de": "nvidia", "0x8086": "intel", "0x1002": "amd"}.get(read(d / "vendor").strip(), "other"), "main": read(d / "boot_vga").strip() == "1", "power": read(d / "power/runtime_status").strip(), "driver": os.path.basename(os.path.realpath(d / "driver")) if (d / "driver").exists() else ""})
    return sorted(out, key=lambda c: not c["main"])
def npu(): return any(read(d / "class").startswith("0x1200") and read(d / "vendor").strip() == "0x8086" for d in Path("/sys/bus/pci/devices").iterdir())


def env(mode):
    main = [str(f) for f in sorted(V.glob("*.json")) if "nvidia" not in f.name]
    every = main + [str(f) for f in sorted(V.glob("*nvidia*.json"))]
    egl = [str(f) for f in sorted(E.glob("*.json"))]
    if mode == "nvidia": return {"__NV_PRIME_RENDER_OFFLOAD": "1", "__VK_LAYER_NV_optimus": "NVIDIA_only", "__GLX_VENDOR_LIBRARY_NAME": "nvidia", "VK_DRIVER_FILES": ":".join(every), "__EGL_VENDOR_LIBRARY_FILENAMES": ":".join(egl)}
    if mode == "main": return {"__NV_PRIME_RENDER_OFFLOAD": "0", "__VK_LAYER_NV_optimus": "", "__GLX_VENDOR_LIBRARY_NAME": "mesa", "VK_DRIVER_FILES": ":".join(main), "__EGL_VENDOR_LIBRARY_FILENAMES": str(E / "50_mesa.json")}
    return {"__NV_PRIME_RENDER_OFFLOAD": "0", "__VK_LAYER_NV_optimus": "", "__GLX_VENDOR_LIBRARY_NAME": "mesa", "VK_DRIVER_FILES": ":".join(every), "__EGL_VENDOR_LIBRARY_FILENAMES": ":".join(egl)}
def mode():
    m = re.search(r'^-- mode: (\w+)', read(DATA), re.M); return m[1] if m else "auto"


def set_all(m):
    if m not in ("auto", "nvidia", "main"): sys.exit("auto, nvidia or main")
    was = mode()
    if m == "auto": DATA.unlink(missing_ok=True)
    else: DATA.write_text(f"-- Written by Ararya Shell Settings > Drivers\n-- mode: {m}\nreturn {{\n" + "".join(f"    [{json.dumps(k)}] = {json.dumps(v)},\n" for k, v in env(m).items()) + "}\n")
    if m != was:
        # what is running keeps its card; what starts from now on gets the new one, without logging in again
        e = env(m); run("hyprctl", "eval", " ".join(f"hl.env({json.dumps(k)}, {json.dumps(v)})" for k, v in e.items()))
        run("systemctl", "--user", "set-environment", *[f"{k}={v}" for k, v in e.items()])
    say(ok=True)


def entry(app):
    if "/" in app or app.startswith("."): sys.exit("bad name")
    mine = APPS / (app + ".desktop")
    dirs = [Path(d) / "applications" for d in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")] + [HOME / ".local/share/flatpak/exports/share/applications", Path("/var/lib/flatpak/exports/share/applications")]
    return mine, next((d / mine.name for d in dirs if (d / mine.name).exists()), None)


def set_app(app, m):
    mine, theirs = entry(app)
    text = read(mine) or (read(theirs) if theirs else "")
    if not text: sys.exit("no such app")
    ours = "\nX-Ararya-Copy=true" in text
    if ours and theirs: text = read(theirs)                      # always from the original, so an update of the app gets in
    text = re.sub(r"^X-Ararya-.*\n", "", text, flags=re.M)
    strip = re.compile(r"^(Exec=)(?:\S*/ararya-gpu (?:nvidia|main|second) )", re.M)
    text = strip.sub(r"\1", text)
    if m == "auto":
        if ours or not mine.exists(): mine.unlink(missing_ok=True)
        else: mine.write_text(text)
    else:
        text = re.sub(r"^Exec=", f"Exec={RUN} {m} ", text, flags=re.M)
        text = re.sub(r"^DBusActivatable=.*$", "DBusActivatable=false", text, flags=re.M)
        copy = "X-Ararya-Copy=true\n" if ours or not mine.exists() else ""
        text = re.sub(r"^\[Desktop Entry\]\n", f"[Desktop Entry]\nX-Ararya-GPU={m}\n{copy}", text, count=1, flags=re.M)
        APPS.mkdir(parents=True, exist_ok=True); mine.write_text(text)
        if mine.stat().st_mode & 0o111 == 0 and theirs is None: mine.chmod(0o755)
    run("update-desktop-database", str(APPS)); say(ok=True)


def state():
    code, have, _ = run("pacman", "-Q"); have = {l.split(" ")[0]: l.split(" ")[1] for l in have.splitlines() if " " in l}
    sync = set(run("pacman", "-Slq")[1].split())
    chosen = {}
    for f in APPS.glob("*.desktop") if APPS.exists() else []:
        m = re.search(r"^X-Ararya-GPU=(\w+)", read(f), re.M)
        if m: chosen[f.stem] = m[1]
    cs = cards()
    sets = {k: {"have": all(p in have for p in v if p in sync or p in have), "missing": [p for p in v if p not in have and p in sync], "gone": [p for p in v if p not in have and p not in sync]} for k, v in SETS.items()}
    if have.get("python-pytorch-opt-cuda"): sets["torch"] = {"have": True, "missing": [], "gone": []}
    say(cards=cs, mode=mode(), apps=chosen, sets=sets, npu=npu(), nvidia=any(c["driver"] == "nvidia" for c in cs), docker="docker" in have or "podman" in have)


def names(s):
    code, have, _ = run("pacman", "-Qq"); have, sync = set(have.split()), set(run("pacman", "-Slq")[1].split())
    return [p for p in SETS[s] if p not in have and p in sync]
def size(s):
    p = names(s)
    if not p: return say(set=s, down=0, disk=0)
    code, out, err = run("pacman", "-Sp", "--print-format", "%n %s", *p)
    all_ = [l.split() for l in out.splitlines() if len(l.split()) == 2 and l.split()[1].isdigit()]
    say(set=s, down=sum(int(n) for _, n in all_), count=len(all_), free=shutil.disk_usage("/").free)


def install(s):
    p = names(s)
    print("Installing:", " ".join(p) or "nothing, everything is there", "\n")
    if p and subprocess.run(["sudo", "pacman", "-S", "--needed", *p]).returncode:
        print("\nNot finished. If a download was not found, update first with: sudo pacman -Syu")
    else:
        me = os.environ.get("USER", "")
        if s == "npu" and not os.access("/dev/accel/accel0", os.W_OK):
            subprocess.run(["sudo", "usermod", "-aG", "render", me]); print("You may use the NPU after you log in again.")
        if s == "ollama" and input("\nStart Ollama with the computer? [y/N] ").lower() == "y": subprocess.run(["sudo", "systemctl", "enable", "--now", "ollama"])
        if s == "docker" and shutil.which("docker"): subprocess.run(["sudo", "nvidia-ctk", "runtime", "configure", "--runtime=docker"]); print("Restart Docker to use it: sudo systemctl restart docker")
        if s in ("cuda", "torch") and Path("/opt/cuda").exists(): print("\nnvcc is in new terminals after you log in again.")
        print("\nDone. Press Try in Settings to see it calculate.")
    input("\nPress Enter to close ")


# y = a * x + y on 16 million numbers, written in the card's own language so no toolkit is needed
PTX = b""".version 7.0
.target sm_60
.address_size 64
.visible .entry work(.param .u64 px, .param .u64 py, .param .f32 pa, .param .u32 rounds) {
.reg .u64 %rd<8>; .reg .f32 %f<4>; .reg .u32 %r<12>; .reg .pred %p<2>;
ld.param.u64 %rd1,[px]; ld.param.u64 %rd2,[py]; ld.param.f32 %f1,[pa]; ld.param.u32 %r6,[rounds];
mov.u32 %r1,%tid.x; mov.u32 %r2,%ntid.x; mov.u32 %r3,%ctaid.x; mad.lo.u32 %r4,%r3,%r2,%r1; mul.wide.u32 %rd3,%r4,4;
cvta.to.global.u64 %rd1,%rd1; cvta.to.global.u64 %rd2,%rd2; add.u64 %rd4,%rd1,%rd3; add.u64 %rd5,%rd2,%rd3;
ld.global.f32 %f2,[%rd4]; ld.global.f32 %f3,[%rd5]; mov.u32 %r5,0;
again: fma.rn.f32 %f3,%f1,%f2,%f3; add.u32 %r5,%r5,1; setp.lt.u32 %p1,%r5,%r6; @%p1 bra again;
st.global.f32 [%rd5],%f3; ret; }
\0"""
def try_cuda():
    try: c = ctypes.CDLL("libcuda.so.1")
    except OSError: return say(ok=False, text="The NVIDIA driver has no CUDA library. Install nvidia-utils")
    def do(name, *a):
        r = getattr(c, name)(*a)
        if r:
            s = ctypes.c_char_p(); c.cuGetErrorString(r, ctypes.byref(s)); raise RuntimeError(f"{name}: {(s.value or b'?').decode()}")
    ref, P, S = ctypes.byref, ctypes.c_void_p, ctypes.c_size_t
    N, ROUNDS = 1 << 24, 2000
    try:
        do("cuInit", 0); dev, ctx, mod, fn = ctypes.c_int(), P(), P(), P()
        do("cuDeviceGet", ref(dev), 0); buf = ctypes.create_string_buffer(100); do("cuDeviceGetName", buf, 100, dev)
        ver = ctypes.c_int(); do("cuDriverGetVersion", ref(ver)); mem = S(); do("cuDeviceTotalMem_v2", ref(mem), dev)
        do("cuCtxCreate_v2", ref(ctx), 0, dev)
        try:
            do("cuModuleLoadData", ref(mod), PTX); do("cuModuleGetFunction", ref(fn), mod, b"work")
            x, y = ctypes.c_uint64(), ctypes.c_uint64()
            for p, v in ((x, 0x3F800000), (y, 0x40000000)): do("cuMemAlloc_v2", ref(p), S(N * 4)); do("cuMemsetD32_v2", p, ctypes.c_uint(v), S(N))      # 1.0 and 2.0
            a, r = ctypes.c_float(0.5), ctypes.c_uint(ROUNDS); args = (P * 4)(*[ctypes.addressof(q) for q in (x, y, a, r)])
            t = time.time(); do("cuLaunchKernel", fn, N // 256, 1, 1, 256, 1, 1, 0, None, args, None); do("cuCtxSynchronize"); t = time.time() - t
            out = (ctypes.c_float * 4)(); do("cuMemcpyDtoH_v2", out, y, S(16)); last = (ctypes.c_float * 1)(); do("cuMemcpyDtoH_v2", last, ctypes.c_uint64(y.value + (N - 1) * 4), S(4))
        finally: do("cuCtxDestroy_v2", ctx)
        right = all(abs(v - (2 + 0.5 * ROUNDS)) < 1e-3 for v in [*out, *last])
        text = f"{buf.value.decode()}: {2 * N * ROUNDS / 1e9:.0f} billion sums in {t * 1000:.0f} ms, all {'right' if right else 'WRONG'}. CUDA {ver.value // 1000}.{ver.value % 1000 // 10}"
        nvcc = shutil.which("nvcc") or ("/opt/cuda/bin/nvcc" if Path("/opt/cuda/bin/nvcc").exists() else "")
        if right and nvcc:
            import tempfile
            with tempfile.TemporaryDirectory() as d:
                Path(d, "a.cu").write_text('#include <cstdio>\n__global__ void f(int* p){p[threadIdx.x]=threadIdx.x*2;}\nint main(){int*p;int h[64];cudaMalloc(&p,256);f<<<1,64>>>(p);cudaMemcpy(h,p,256,cudaMemcpyDeviceToHost);int s=0;for(int v:h)s+=v;printf("%d",s);}\n')
                code, o, e = run(nvcc, "-o", d + "/a", d + "/a.cu", t=90, env=os.environ | {"PATH": "/opt/cuda/bin:" + os.environ.get("PATH", "")})
                good = code == 0 and run(d + "/a")[1] == "4032"
            text += ". The compiler works too" if good else ". The compiler did not work: " + (e.strip().split("\n")[0][:140] or "wrong result"); right = good
        say(ok=right, text=text)
    except (RuntimeError, AttributeError) as e: say(ok=False, text=str(e))


def child(code, t=120):
    c, o, e = run(sys.executable, "-c", code, t=t)
    say(ok=c == 0 and bool(o.strip()), text=(o.strip().split("\n")[-1] if c == 0 and o.strip() else "It took too long" if c == 124 else e.strip().split("\n")[-1][:200] or "It stopped without a word"))
def try_torch(): child("""import torch,time
assert torch.cuda.is_available(), "PyTorch does not see the card"
a=torch.randn(4096,4096,device="cuda"); b=torch.randn(4096,4096,device="cuda"); (a@b).sum().item()
t=time.time()
for _ in range(20): c=a@b
torch.cuda.synchronize(); t=time.time()-t
m=torch.nn.Linear(64,1).cuda(); o=torch.optim.SGD(m.parameters(),0.05); x=torch.randn(4096,64,device="cuda"); y=x.sum(1,keepdim=True)
first=None
for _ in range(200):
    l=((m(x)-y)**2).mean(); first=first or l.item(); o.zero_grad(); l.backward(); o.step()
assert l.item()<first/20, "The training did not learn"
print(f"PyTorch {torch.__version__} on {torch.cuda.get_device_name(0)}: {20*2*4096**3/t/1e12:.1f} trillion operations a second, and a small training learned")""")
def try_npu(): child("""import openvino as ov, numpy as np, time
from openvino import opset13 as op
c=ov.Core()
assert "NPU" in c.available_devices, "OpenVINO does not see the NPU, only "+", ".join(c.available_devices)
x=op.parameter([1,512],np.float32); w=np.random.default_rng(1).standard_normal((512,512)).astype(np.float32)/16
n=x
for _ in range(4): n=op.relu(op.matmul(n,op.constant(w),False,False))
m=ov.Model([n],[x]); v=np.random.default_rng(2).standard_normal((1,512)).astype(np.float32)
a=c.compile_model(m,"CPU")(v)[0]; q=c.compile_model(m,"NPU"); q(v); t=time.time()
for _ in range(200): b=q(v)[0]
t=time.time()-t
assert np.allclose(a,b,rtol=0.05,atol=0.05*abs(a).max()), "The NPU gave another answer than the processor"
print(f"{c.get_property('NPU','FULL_DEVICE_NAME')}: 200 runs of a small network in {t*1000:.0f} ms, same answer as the processor")""")


if __name__ == "__main__":
    a = sys.argv[1:]
    try:
        if a == ["state"]: state()
        elif len(a) == 2 and a[0] == "all": set_all(a[1])
        elif len(a) == 3 and a[0] == "app" and a[2] in ("auto", "nvidia", "main"): set_app(a[1], a[2])
        elif len(a) == 2 and a[0] == "size" and a[1] in SETS: size(a[1])
        elif len(a) == 2 and a[0] == "install" and a[1] in SETS: install(a[1])
        elif len(a) == 2 and a[0] == "try" and a[1] in ("cuda", "torch", "npu"): globals()["try_" + a[1]]()
        else: sys.exit(__doc__)
    except (KeyboardInterrupt, EOFError): print()
