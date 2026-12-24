"""Exercise the download UI on disposable CPCSyntaxError cards using loopback."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
import shutil
import subprocess
import tempfile
import threading

parser = argparse.ArgumentParser()
parser.add_argument("emulator", type=Path)
parser.add_argument("slot7", type=Path, help="ParaDOS ROM")
args = parser.parse_args()
exe = args.emulator.resolve(strict=True)
rom = Path(__file__).with_name("M4-Navigator-v1.1.ROM").read_bytes()
snapshot = bytearray(256 + 65536)
snapshot[:8] = b"MV - SNA"
snapshot[16] = 2
snapshot[0x6b] = 64
snapshot = bytes(snapshot)
responses = {"12345": snapshot, "12346": snapshot[:-256],
             "12347": b"<html>Error</html>" * 30}
requests = []


class Attachment(BaseHTTPRequestHandler):
    def do_GET(self):
        requests.append(self.path)
        if self.path.endswith("/find?type=game&q=test"):
            data = b"*02*" + b" " * 234 + f"12345 {'Test':64}{'Gaming related stuff':164}".encode()
        else:
            data = responses[self.path[-5:]]
        self.send_response(200)
        self.send_header("Content-Disposition", 'attachment; filename="IGNORE.BIN"')
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


target = "Test [12345].SNA"
original = {target: b"original"}
saved = {target: snapshot}
cases = [
    ("new", "12345", "", {}, saved),
    ("choose-source", "12345", "", {}, saved),
    ("missing", "12345", "", {}, {}),
    ("blank", "12345", "", {}, {}),
    ("invalid-source", "12345", "", {}, {}),
    ("bad-download", "12345", "", {}, {}),
    ("nul", "12345", "", {}, {}),
    ("oversize", "12345", "", {}, {}),
    ("too-many", "12345", "", {}, {}),
    ("empty-folder", "12345", "", {}, saved),
    ("prefix", "12345", "", {target + ".old": b"keep", "M4GET.BAK2": b"old"},
     {**saved, target + ".old": b"keep", "M4GET.BAK2": b"old"}),
    ("lowercase", "12345", ",KeyN,r80", {target.lower(): b"old"}, None),
    ("cancel", "12345", ",KeyN,r80", original, original),
    ("replace", "12345", ",KeyY,r80", original, saved),
    ("backup", "12345", ",KeyY,r80", {**original, "M4GET.BAK": b"backup"}, None),
    ("occupied", "12345", "", {"M4GET.TMP": b"keep"}, None),
    ("truncated", "12346", "", {}, {}),
    ("html", "12347", "", {}, {}),
    ("invalid", "12&45", "", {}, {}),
]


def run(case):
    label, ident, keys, initial, expected = case
    with tempfile.TemporaryDirectory(prefix="m4-download-") as tmp:
        work = Path(tmp)
        card = work / "sd"
        card.mkdir()
        row = f"{ident} {'Test':64}{'Gaming related stuff':164}".encode()
        listing = b"*02*" + b" " * 234 + row
        config = service
        download = True
        if label == "empty-folder":
            (card / "M4FE.CFG").write_bytes(config)
            card = card / "DOWNLOAD"
            card.mkdir()
            sequence = "r130,Enter,r90,KeyR,r75,Digit1,r60,KeyT,r10,KeyE,r10,KeyS,r10,KeyT,r10,Enter,r160"
            extra = {}
        else:
            sequence = "r130,KeyR,r80,Digit1,r60,Tab,r120"
            extra = {"SEARCH.TXT": listing}
            configs = {
                "missing": None, "blank": b"",
                "invalid-source": service + b"Broken|https://example.invalid/|1\n",
                "bad-download": service.rstrip() + b">FILE",
                "nul": service + b"\0bad",
                "oversize": b"x" * 769,
                "too-many": service * 9,
            }
            if label in configs:
                config = configs[label]
                download = False
                sequence = "r130,KeyR,r80,Space,r90"
            if label == "choose-source":
                config = b"Other|127.0.0.1:8080/games/|2\r\n" + service.rstrip()
                sequence = sequence.replace("Digit1", "Digit2")
            if config is not None:
                extra["M4FE.CFG"] = config
            for path, data in extra.items():
                (card / path).write_bytes(data)
        for name, data in initial.items():
            (card / name).write_bytes(data)
        shutil.copyfile(args.slot7, work / "para.rom")
        (work / "test.rom").write_bytes(rom)
        subprocess.run([str(exe), "--model", "cpc6128plus", "--m4", "sd",
                        "--xrom", "7=para.rom", "--xrom", "5=test.rom",
                        "--shot", "out.bmp", "--type", r"|NAV\n", "--frames", "820",
                        "--keys", sequence + (",KeyD,r150" if download else "") + keys],
                       cwd=work, timeout=90, check=True,
                       creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        actual = {p.name: p.read_bytes() for p in card.iterdir()}
        wanted = initial if expected is None else expected
        if actual != {**extra, **wanted}:
            raise RuntimeError((label, {k: len(v) for k, v in actual.items()}))
        print(label, "OK")


with HTTPServer(("127.0.0.1", 0), Attachment) as server:
    host = f"127.0.0.1:{server.server_port}"
    service = f"Local search|{host}/find?type=game&q=|{host}/fetch?id=\r\n".encode()
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        with ThreadPoolExecutor(max_workers=3) as pool:
            list(pool.map(run, cases))
    finally:
        server.shutdown()
assert sorted(requests) == sorted(["/fetch?id=12345"] * 8 + ["/fetch?id=12346", "/fetch?id=12347", "/find?type=game&q=test"]), requests
