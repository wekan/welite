#!/usr/bin/env python3
"""Run the Amiga m68k build of WeLite under vamos, with Amiga sqlite3:
initadmin, then the server: sign in, add a board and open it.

Needs build/bin/wami68k.exe (./build.sh ami68k), an Amiga sqlite3 binary
(releases/amiga/sqlite.sh) and a Python that can import amitools (vamos):

    python3 tests/amiga_vamos.py path/to/sqlite3 [binary]
"""
import http.client
import json
import os
import re
import shutil
import socket
import sqlite3
import subprocess
import sys
import tempfile
import time
import urllib.parse
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PASSWORD = "vamos-test-password"
# Amiga has no OS random source, so it uses a one-use entropy stock made on the host.
ENV = {"WELITE_ADMIN_PASSWORD": PASSWORD, "WELITE_ENTROPY_FILE": "work:data/random.db"}


def run_vamos(argv):
    """Inside the vamos process: let GetVar see the test's environment."""
    from amitools.tools.vamos import main
    from amitools.vamos.lib.BsdSocketLibrary import BsdSocketLibrary, REG_D0, REG_D1, REG_A0, REG_A1
    from amitools.vamos.lib.dos import Var

    ENV.update(json.loads(os.environ.get("WELITE_VAMOS_ENV", "{}")))

    def listen(self, ctx):
        sock = self.socks.get(ctx.cpu.r_reg(REG_D0))
        if sock is None or sock.getsockname()[0] != "127.0.0.1":
            return self._fail(ctx, "EACCES")
        sock.listen(ctx.cpu.r_reg(REG_D1))
        print("READY", sock.getsockname()[1], flush=True)
        return 0

    def accept(self, ctx):
        sock = self.socks.get(ctx.cpu.r_reg(REG_D0))
        if sock is None:
            return self._fail(ctx, "EBADF")
        conn, address = sock.accept()
        conn.settimeout(30)
        number = self.putSock(conn)
        if number < 0:
            return self._fail(ctx, "EMFILE")
        return number

    BsdSocketLibrary.listen = listen
    BsdSocketLibrary.accept = accept
    original = Var.get_var

    def get_var(dos, ctx, name_ptr, buff_ptr, size, flags):
        # vamos keeps its own global variables instead of reading ENV:.
        name = ctx.mem.r_cstr(name_ptr)
        if name in ENV:
            ctx.mem.w_cstr(buff_ptr, ENV[name][: size - 1])
            return len(ENV[name])
        return original(dos, ctx, name_ptr, buff_ptr, size, flags)

    Var.get_var = get_var
    sys.argv = ["vamos"] + argv
    return main()


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    sqlite = Path(sys.argv[1]).resolve()
    binary = Path(sys.argv[2]).resolve() if len(sys.argv) > 2 else ROOT / "build/bin/wami68k.exe"
    for needed in (sqlite, binary):
        if not needed.is_file():
            print("missing", needed)
            return 2

    with tempfile.TemporaryDirectory(prefix="welite-vamos-") as temp:
        work = Path(temp)
        shutil.copy(binary, work / "welite")
        shutil.copy(sqlite, work / "sqlite3")
        (work / "src").mkdir()
        shutil.copy(ROOT / "src/schema.sql", work / "src")
        for name in ("data", "t", "env"):
            (work / name).mkdir()
        for name, value in ENV.items():
            (work / "env" / name).write_text(value)
        stock = sqlite3.connect(work / "data/random.db")
        stock.execute("CREATE TABLE entropy(id INTEGER PRIMARY KEY,"
                      "value BLOB NOT NULL CHECK(length(value)=32))")
        stock.executemany("INSERT INTO entropy(value) VALUES(?)",
                          [(os.urandom(32),) for _ in range(256)])
        stock.commit()
        stock.close()
        result = subprocess.run(
            vamos_command(work, "initadmin", "admin"),
            capture_output=True, text=True, timeout=1800,
        )
        print(result.stdout[-4000:])
        if "Global Admin initialized" not in result.stdout:
            print(result.stderr[-4000:])
            print("FAIL: initadmin did not finish")
            return 1
        db = sqlite3.connect(work / "data/admin/files/db/wekan.db")
        try:
            users = db.execute("SELECT username, isAdmin FROM users").fetchall()
            check = db.execute("PRAGMA integrity_check").fetchone()[0]
        finally:
            db.close()
        if users != [("admin", 1)] or check != "ok":
            print("FAIL:", users, check)
            return 1
        stock = sqlite3.connect(work / "data/random.db")
        left = stock.execute("SELECT count(*) FROM entropy").fetchone()[0]
        stock.close()
        if left >= 256:
            print("FAIL: entropy stock was not consumed")
            return 1
        leftovers = [p.name for p in (work / "data/temp").glob("*") if p.is_dir()]
        if leftovers:
            print("FAIL: SQL scratch directories left behind", leftovers)
            return 1
        if serve(work) != 0:
            return 1
    print("OK: Amiga initadmin and server with Amiga sqlite3")
    return 0


def vamos_command(work, *command):
    return [sys.executable, __file__, "--vamos",
            "-S", "-C", "68020", "-H", "disable", "-m", "65536", "-s", "512",
            "-V", "work:" + str(work), "-a", "T:work:t", "-a", "ENV:work:env",
            "--cwd", "work:", "--", "work:welite", *command]


def serve(work):
    """Sign in, add a board and open it: one request at a time, each minutes at worst."""
    for name in ("public", "i18n"):
        shutil.copytree(ROOT / name, work / name)
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        port = probe.getsockname()[1]
    env = {"WELITE_PORT": str(port), "WELITE_ADDRESS": "127.0.0.1"}
    for name, value in env.items():
        (work / "env" / name).write_text(value)

    def request(method, path, fields=None):
        conn = http.client.HTTPConnection("127.0.0.1", port, timeout=900)
        body = urllib.parse.urlencode(fields) if fields else None
        headers = {"Host": "admin"}
        if body:
            headers["Content-Type"] = "application/x-www-form-urlencoded"
        conn.request(method, path, body, headers)
        response = conn.getresponse()
        page = response.read().decode("utf-8", "replace")
        conn.close()
        print(method, path, response.status, flush=True)
        return response.status, response.getheader("Location"), page

    def hidden(page, action):
        for form in re.findall(r"<form\b.*?</form>", page, re.S):
            if 'action="%s"' % action in form:
                return dict(re.findall(r'type="hidden" name="([^"]+)"\s+value="([^"]*)"', form))
        raise AssertionError("no form " + action + "\n" + page[-2000:])

    log = work / "server.log"
    with open(log, "w") as output:
        server = subprocess.Popen(
            vamos_command(work), stdout=output, stderr=subprocess.STDOUT,
            env=dict(os.environ, WELITE_VAMOS_ENV=json.dumps(env)))
    try:
        deadline = time.time() + 900
        while "READY" not in log.read_text(errors="replace"):
            if server.poll() is not None or time.time() > deadline:
                raise AssertionError("server did not listen")
            time.sleep(1)
        status, _, page = request("POST", "/sign-in", {
            "lang": "en", "username": "admin", "password": PASSWORD, "code": ""})
        assert status == 200 and 'name="sessionId"' in page, (status, page[-2000:])
        session = re.search(r'name="sessionId" value="([0-9a-f]+)"', page).group(1)
        status, _, page = request("GET", "/?sessionId=" + session)
        fields = hidden(page, "/board/create")
        status, location, page = request("POST", "/board/create", dict(fields, title="Amiga Board"))
        if status == 303:
            if "sessionId=" not in location:
                location += ("&" if "?" in location else "?") + "sessionId=" + session
            status, _, page = request("GET", location)
        assert status == 200 and "Amiga Board" in page, (status, page[-2000:])
        assert "database is locked" not in log.read_text(errors="replace")
        locks = list((work / "data").rglob("*.lock"))
        assert not locks, locks
    except (AssertionError, OSError, http.client.HTTPException) as error:
        print(log.read_text(errors="replace")[-4000:])
        print("FAIL:", error)
        return 1
    finally:
        server.kill()
        server.wait()
    return 0


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--vamos":
        sys.exit(run_vamos(sys.argv[2:]))
    sys.exit(main())
