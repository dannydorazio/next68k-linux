#!/usr/bin/env python3
"""Time an install in Previous by the host's clock (test-installer.sh).

  record --serial LOG --port N --out DIR [--t0 SECONDS]
      Until stopped (SIGTERM): stamp, with host seconds since t0, every
      line of the installer's syslog, which its busybox syslogd sends to
      UDP port N on the host (the installer's log_host=10.0.2.2 and
      log_port=N), into DIR/syslog; every piece of the serial console
      LOG (Previous's serial-a.log) into DIR/serial; and the host's load
      average once a minute into DIR/hostload.  Lines of the form
      "next-tick: up UPTIME | cpu ... | ..." are the guest's /proc/stat
      and the like, logged every 30 s by test-preseed.cfg's
      early_command.

  report DIR
      The phases of the install: host time, guest time (which under
      fast-forward is the emulated machine's own: right for work the
      CPU does, too fast while it waits for the network), the guest's
      CPU use (busy, of which system, and disk wait) from the ticks, and
      the host's load.
"""
import argparse
import os
import re
import select
import signal
import socket
import sys
import time


def record(args):
    t0 = args.t0 or time.time()
    os.makedirs(args.out, exist_ok=True)
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind(("127.0.0.1", args.port))
    syslog = open(os.path.join(args.out, "syslog"), "a")
    serial = open(os.path.join(args.out, "serial"), "a")
    load = open(os.path.join(args.out, "hostload"), "a")
    signal.signal(signal.SIGTERM, lambda *a: sys.exit(0))
    pos = 0
    next_load = 0
    while True:
        now = time.time()
        if now >= next_load:
            load.write("%9.2f %.2f %.2f %.2f\n" % ((now - t0,) + os.getloadavg()))
            load.flush()
            next_load = now + 60
        r, _, _ = select.select([sock], [], [], 0.5)
        if r:
            data = sock.recv(65536)
            for line in data.decode("latin1").splitlines():
                syslog.write("%9.2f %s\n" % (time.time() - t0, line))
            syslog.flush()
        try:
            with open(args.serial, "rb") as f:
                if os.fstat(f.fileno()).st_size < pos:
                    pos = 0
                f.seek(pos)
                d = f.read()
        except FileNotFoundError:
            d = b""
        if d:
            pos += len(d)
            text = re.sub(rb"\x1b\[[0-9;?]*[A-Za-z]|\x1b[()][0-9A-Z]", b" ", d)
            text = re.sub(rb"[^\x20-\x7e\n]+", b" ", text)
            text = re.sub(rb" {2,}", b"  ", text).strip()
            if text:
                for line in text.decode("latin1").splitlines():
                    if line.strip():
                        serial.write("%9.2f %s\n" % (time.time() - t0, line.strip()))
                serial.flush()


# Phase boundaries, in the order they happen: each starts at the first
# line of its log ("syslog" or "serial") matching its pattern after the
# previous one's start.  Phases whose marker doesn't turn up are left out.
PHASES = [
    ("boot, start, questions", None, None),
    ("partitioning", "syslog", r"Menu item 'next-partitioner' selected"),
    ("base: Release", "syslog", r"Menu item 'bootstrap-base' selected"),
    ("base: Packages index (get, check, unpack)", "serial", r"Retrieving Packages"),
    ("base: resolving dependencies", "serial", r"Resolving dependencies"),
    ("base: package sizes", "serial", r"Checking component|Finding package sizes"),
    ("base: downloading debs", "serial", r"Retrieving (?!Packages|InRelease|Release)\S"),
    ("base: extracting required", "serial", r"Extracting"),
    ("base: core packages", "serial", r"Installing core packages"),
    ("base: unpack required", "serial", r"Unpacking required packages"),
    ("base: configure required", "serial", r"Configuring required packages"),
    ("base: unpack base", "serial", r"Unpacking the base system|Unpacking base system"),
    ("base: configure base", "serial", r"Configuring the base system|Configuring base system"),
    ("base-installer: after debootstrap", "syslog", r"Base system installed successfully|base-installer: info: Running|05next-apt"),
    ("base-installer: apt-get update, apt's cache", "syslog", r"base-installer: (Hit|Get|Ign):"),
    ("locales: apt-get install", "syslog", r"in-target: Reading package lists"),
    ("locales: generating the locale", "syslog", r"localechooser: Generating added locales"),
    ("NeXT setup, firmware, kernel search", "syslog", r"in-target: Created symlink"),
    ("queued packages", "syslog", r"Installing queued packages"),
    ("apt-setup", "syslog", r"Menu item 'apt-setup-udeb' selected"),
    ("pkgsel: hooks (installation-report, popcon)", "syslog", r"Menu item 'pkgsel' selected"),
    ("pkgsel: pkgsel/include", "syslog", r"pkgsel: installing additional packages"),
    ("next-installer (kernel)", "syslog", r"Menu item 'next-installer' selected"),
    ("finish-install", "syslog", r"Menu item 'finish-install' selected"),
    ("finish-install: apt-get clean, gencaches", "syslog", r"finish-install.d/60cleanup"),
    ("finish-install: the rest", "syslog", r"finish-install.d/70mtab"),
]

STAMP = re.compile(r"^\s*([\d.]+) (.*)$")
TICK = re.compile(r"next-tick: up ([\d.]+) \| cpu\s+(.*?) \|")


def read_log(path):
    out = []
    try:
        for l in open(path, encoding="latin1"):
            m = STAMP.match(l.rstrip("\n"))
            if m:
                out.append((float(m.group(1)), m.group(2)))
    except FileNotFoundError:
        pass
    return out


def report(args):
    logs = {n: read_log(os.path.join(args.dir, n)) for n in ("syslog", "serial")}
    ticks = []	# (host, guest uptime, [user nice system idle iowait irq softirq])
    for h, l in logs["syslog"]:
        t = TICK.search(l)
        if t:
            ticks.append((h, float(t.group(1)), [int(x) for x in t.group(2).split()[:7]]))
    loads = [(t, l) for t, l in read_log(os.path.join(args.dir, "hostload"))]
    loads = [(t, float(l.split()[0])) for t, l in loads]
    end = max([e[-1][0] for e in logs.values() if e] + [0])

    def at(h):	# guest uptime and CPU counters at host time h, interpolated
        if not ticks:
            return None, None
        if h <= ticks[0][0]:
            k = 0
        elif h >= ticks[-1][0]:
            k = len(ticks) - 2
        else:
            k = max(i for i in range(len(ticks) - 1) if ticks[i][0] <= h)
        if k < 0:
            return None, None
        (h0, g0, c0), (h1, g1, c1) = ticks[k], ticks[k + 1]
        f = (h - h0) / (h1 - h0) if h1 > h0 else 0
        if h <= ticks[0][0] or h >= ticks[-1][0]:
            f = min(max(f, 0), 1)
        return g0 + f * (g1 - g0), [x + f * (y - x) for x, y in zip(c0, c1)]

    starts = [(PHASES[0][0], 0.0)]
    last = 0.0
    for name, src, pat in PHASES[1:]:
        rx = re.compile(pat)
        for h, l in logs[src]:
            if h >= last and rx.search(l):
                starts.append((name, h))
                last = h
                break
    starts.append(("end", end))
    print("Host seconds by the host's clock; guest seconds by the guest's uptime")
    print("(emulated time: under fast-forward too short for waits on the host).")
    print("CPU: the guest's busy share (user+system), system share, and disk")
    print("wait; load: the host's 1-minute load average.\n")
    print("%-44s %7s %7s %5s %5s %5s %5s" % (
        "phase", "host s", "guest s", "busy%", "sys%", "wait%", "load"))
    th = tg = 0
    for k in range(len(starts) - 1):
        name, h0 = starts[k]
        _, h1 = starts[k + 1]
        g0, c0 = at(h0)
        g1, c1 = at(h1)
        dg = busy = sysp = wait = float("nan")
        if g0 is not None and h0 >= ticks[0][0]:
            dg = g1 - g0
            d = [y - x for x, y in zip(c0, c1)]
            tot = sum(d) or 1
            busy = 100.0 * (d[0] + d[1] + d[2] + d[5] + d[6]) / tot
            sysp = 100.0 * (d[2] + d[5] + d[6]) / tot
            wait = 100.0 * d[4] / tot
            tg += dg
        ld = [x[1] for x in loads if h0 <= x[0] <= h1]
        lavg = sum(ld) / len(ld) if ld else float("nan")
        print("%-44s %7.0f %7.0f %5.0f %5.0f %5.0f %5.1f" % (
            name, h1 - h0, dg, busy, sysp, wait, lavg))
        th += h1 - h0
    print("%-44s %7.0f %7.0f" % ("total (guest: from the first tick)", th, tg))


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("record")
    r.add_argument("--serial", required=True)
    r.add_argument("--port", type=int, required=True)
    r.add_argument("--out", required=True)
    r.add_argument("--t0", type=float)
    s = sub.add_parser("report")
    s.add_argument("dir")
    args = p.parse_args()
    {"record": record, "report": report}[args.cmd](args)


if __name__ == "__main__":
    main()
