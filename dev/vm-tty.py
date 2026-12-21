#!/usr/bin/env python3
import os
import pty
import re
import select
import signal
import sys
import time

ESC = {"n": "\n", "r": "\r", "t": "\t", "\\": "\\"}

def keys(s):
    return re.sub(r"\\(x[0-9a-fA-F]{2}|[nrt\\])",
                  lambda m: ESC.get(m.group(1)) or chr(int(m.group(1)[1:], 16)), s).encode()

def main():
    cmd, rules = sys.argv[1], [r.split("=>", 1) for r in sys.argv[2:]]
    d = os.environ.get("VM_DIR", os.path.expanduser("~/.cache/hoangducdt-vm"))
    port = os.environ.get("VM_SSH_PORT", "2222")
    argv = ["ssh", "-tt", "-i", f"{d}/key", "-p", port, "-o", "StrictHostKeyChecking=no",
            "-o", "UserKnownHostsFile=/dev/null", "-o", "LogLevel=ERROR", "tester@127.0.0.1", cmd]
    os.environ.setdefault("TERM", "xterm-256color")
    pid, fd = pty.fork()
    if pid == 0:
        os.execvp(argv[0], argv)
    buf, pos, deadline = "", 0, time.time() + float(os.environ.get("VM_TTY_TIMEOUT", "600"))
    while time.time() < deadline:
        r, _, _ = select.select([fd], [], [], 0.5)
        if r:
            try:
                data = os.read(fd, 65536).decode("utf-8", "replace")
            except OSError:
                break
            if not data:
                break
            sys.stdout.write(data); sys.stdout.flush()
            buf += data
        if rules:
            m = re.search(rules[0][0], buf[pos:])
            if m:
                pos += m.end()
                time.sleep(0.3)
                os.write(fd, keys(rules[0][1]))
                rules.pop(0)
    else:
        print("\nvm-tty: no end after VM_TTY_TIMEOUT — stopped", file=sys.stderr)
        try:
            os.kill(pid, signal.SIGTERM)
            time.sleep(1)
            os.kill(pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        os.waitpid(pid, 0)
        sys.exit(124)
    _, status = os.waitpid(pid, 0)
    if rules:
        print(f"\nvm-tty: prompts never seen: {[r[0] for r in rules]}", file=sys.stderr)
        sys.exit(3)
    sys.exit(os.waitstatus_to_exitcode(status))

main()
