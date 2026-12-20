import hashlib
import os
from pathlib import Path
import socket
import struct
import subprocess
import tempfile

assert os.getuid() != 0
bin = Path("build/fixture-helper").resolve()
osa = Path("mac/Scanner.swift").read_text().split('"""')[1]
osa = osa.replace(r'\(sha)', hashlib.sha256(bin.read_bytes()).hexdigest())
assert osa.count("with administrator privileges") == 1
subprocess.run(["/usr/bin/osacompile","-e",osa,"-o","build/approval.scpt"],check=True)
osa = osa.replace("with administrator privileges", "")
assert "administrator" not in osa
with tempfile.TemporaryDirectory(dir="/private/tmp") as root, socket.socket(socket.AF_UNIX) as sock:
    path = Path(root)
    dir = path / "Fixture"
    dir.mkdir()
    (dir / "Dotted 'name'.zip").write_bytes(b"123")
    copy = path / "helper"
    copy.write_bytes(bin.read_bytes())
    chan = str(path / "scan")
    sock.bind(chan)
    sock.listen(1)
    sock.settimeout(5)
    run=subprocess.run(["/usr/bin/osascript", "-e", osa, str(copy), chan,
                    str(os.getuid())], check=True,timeout=12,capture_output=True)
    assert run.stdout.strip()==b"0",run.stderr
    bad=osa.replace(hashlib.sha256(bin.read_bytes()).hexdigest(),"invalid")
    fail=subprocess.run(["/usr/bin/osascript","-e",bad,str(copy),chan,str(os.getuid())],check=True,capture_output=True,timeout=10)
    assert fail.stdout.strip()==b"66"
    with sock.accept()[0] as conn, conn.makefile("rb") as f:
        def read(tag):
            assert f.read(1) == bytes([tag])
            size, = struct.unpack("<I", f.read(4))
            return f.read(size).decode()
        assert read(1) == str(dir)
        assert read(2) == "Dotted 'name'.zip"
        assert struct.unpack("<QQQqq", f.read(40))[0] == 3
        assert f.read() == b"\x00"
print("Unprivileged helper staging, digest, peer check and framed transfer OK")
