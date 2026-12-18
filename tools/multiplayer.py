"""Independent Godot processes. Files are only barriers, logs and images."""
import os
import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path

engine = sys.argv[1]
coop = "--coop" in sys.argv
if coop: sys.argv.remove("--coop")
capture = "--capture" in sys.argv
out = Path(sys.argv[-1]).resolve() if capture else None
work = Path(tempfile.mkdtemp(dir=".local-test", prefix="enet.")).resolve()
print(work, flush=True)
if out:
    out.mkdir(parents=True, exist_ok=True)
children = {}
hops = []
delayed = coop and "--delay" in sys.argv
if delayed:
    sys.argv.remove("--delay")
    sys.dont_write_bytecode = True
    from loopback_delay import Delay
deadline = time.monotonic() + (650 if capture else (320 if coop else 170))


def wait(condition):
    while not condition():
        for label, proc in children.items():
            if proc.poll() not in (None, 0):
                raise RuntimeError(label)
        if time.monotonic() > deadline:
            raise TimeoutError("ENet tests")
        time.sleep(.05)


def start(i, scenario="play"):
    label = f"{size}-{scenario}-{i}"
    folder = work / label
    folder.mkdir()
    env = os.environ.copy()
    for key in ["DATA", "CONFIG", "CACHE"]:
        env[f"XDG_{key}_HOME"] = str(folder / key)
    render = capture and i < 2
    if render and i==1:
        env["DISPLAY"]=os.environ["CLIENT_DISPLAY"]
    mode = ["--windowed", "--audio-driver", "Dummy", "--disable-render-loop"] if render else ["--headless"]
    target = port
    if delayed and scenario == "play" and i:
        hop = Delay(port, i*50, i, 41+i)
        hops.append(hop)
        hop.start()
        target = hop.port
    cmd = [engine, *mode, "--max-fps", str(120 if coop else [60, 35, 48, 25][i % 4]), "--script",
           str(Path("tests/coop.gd" if coop else "tests/network.gd").resolve()), "--", str(sync), str(i), str(size), str(target), scenario]
    if capture:
        cmd.append(str(out))
    with (folder / "test.log").open("w") as log:
        children[label] = subprocess.Popen(cmd, env=env, stdout=log, stderr=subprocess.STDOUT)
    return children[label]


try:
    sizes = [int(sys.argv[2])] if len(sys.argv)>2 and not capture else [2, 4]
    if capture and os.getenv("IR_CAPTURE_SIZE"):
        sizes=[int(os.environ["IR_CAPTURE_SIZE"])]
    for size in sizes:
        sync = work / str(size)
        sync.mkdir()
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        host = start(0)
        wait(lambda: (sync / "joined0").exists())
        if size == 2 and not capture and not coop:
            for case in ["busy", "wrong", "invalid"]:
                test = start(4, case)
                wait(lambda: test.poll() == 0)
            abrupt = start(4, "abrupt")
            wait(lambda: (sync / "abrupt4").exists())
            abrupt.kill()
            abrupt.wait()
            del children["2-abrupt-4"]
            wait(lambda: (sync / "clear0").exists())
        for rank in range(1, size):
            start(rank)
            wait(lambda: (sync / f"joined{rank}").exists())
        if coop and not capture:
            wait(lambda: (sync / "combat0").exists())
            probe = start(4, "locked")
            wait(lambda: probe.poll() == 0)
            if size == 4:
                wait(lambda: (sync / "stop0").exists())
                host.kill()
                host.wait()
                del children["4-play-0"]
        if not capture and not coop:
            test = start(4,"full")
            wait(lambda: test.poll() == 0)
            if size == 2:
                wait(lambda: (sync / "kill0").exists())
                host.kill()
                host.wait()
                del children["2-play-0"]
        wait(lambda: all(p.poll() == 0 for p in children.values()))
        if size == 2 and not capture and not coop:
            test = start(4,"absent")
            wait(lambda: test.poll() == 0)
        if coop and not capture:
            for i in range(size):
                folder = work / f"{size}-play-{i}"
                env = os.environ.copy()
                for key in ["DATA", "CONFIG", "CACHE"]:
                    env[f"XDG_{key}_HOME"] = str(folder / key)
                result = subprocess.run([engine,"--headless","--script","tests/coop_reload.gd"],
                                        env=env,timeout=15,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,check=True)
                if "RELOAD, ROLLBACK, RETRY PASS" not in result.stdout or "ERROR" in result.stdout:
                    raise RuntimeError(result.stdout)
                print(f"Profile {i}: reload and retry passed")
        print(f"PASS {size} processes",flush=True)
    for path in work.glob("*/test.log"):
        data = path.read_text()
        if "-busy-" in path.parent.name:
            data = data.replace("ERROR: Couldn't create an ENet host.", "Expected occupied port", 1)
        killed = ({"4-play-0"} if coop else {"2-play-0", "2-abrupt-4"}) if not capture else set()
        if "ERROR" in data or ("NETWORK PASS" not in data and path.parent.name not in killed):
            raise RuntimeError(str(path))
finally:
    for hop in hops:
        hop.close()
    for proc in children.values():
        if proc.poll() is None:
            proc.kill()
        proc.wait()
    for path in work.glob("*/test.log"):
        print(path.parent.name, path.read_text()[-520:])
