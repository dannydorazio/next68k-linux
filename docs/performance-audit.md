# Performance audit (2026-11-13)

Analysis only: nothing here is fixed yet. Measured in Previous on the
NeXTcube (68040, 64 MB), booted from `out/disk.img` (kernel #93, Debian
sid with systemd 262, X and xdm installed) at `FAST=0`, so guest time is
emulated real time. The raw logs, benchmark sources and sampling scripts
are in `out/perf/`.

Savings given below are estimates until each change is measured.

**Since then (2026-11-14):** a first round of fixes, measured, is in
ROADMAP.md's step 23: items 1, 3–6, 10, 12, 14–16, 18, 19 and 21–23 are
fixed or improved; 13 (`-O2`) is done (2026-11-17), with GCC 14's
`fold-mem-offsets` pass turned off because it miscompiles
`lib/maple_tree.c`; 17 was profiled and nothing safe was found; 2 and 11
improved as a side effect. The findings below are as audited.

## Where a boot goes

388 s from starting Previous to `login:` on the serial port; systemd
reports 18 s kernel + 6 min 37 s userspace until it has finished, and
`graphical.target` after 5 min 37 s.

| Host time | Phase | Seconds |
|---|---|---|
| 0–11.7 | ROM self-test and boot | 11.7 |
| 11.7–15.9 | Loader reads the 5.8 MB kernel (about 1.4 MB/s) | 4.2 |
| 15.9–29.0 | Kernel to `Run /sbin/init` | 13 |
| 29.0–43.5 | systemd starts: loading and relocating its libraries | 14.5 |
| 43.5–100.5 | systemd runs its generators and loads the units | 57 |
| 100.5–171 | Early services, up to journald | 70 |
| 171–226 | tmpfiles, journal flush, udev coldplug | 55 |
| 226–388 | Network, logind, dbus, getty, xdm and X | 162 |

The boot is CPU-bound. At 600 s of uptime the CPU had spent 390 s in
user mode, 190 s in the kernel, 13 s waiting for the disk and 5 s idle.
The disk had read 51 MB; only 905 pages were read twice, so 64 MB is not
short of memory during boot.

CPU time by process, about 580 s in all (the udev and X figures are from
a first boot, read 10 minutes later):

| Process | CPU seconds |
|---|---|
| udevd and its workers | about 185 |
| Short-lived children of PID 1 (generators, service helpers) | 117 |
| systemd (PID 1) | 101 |
| Xorg | 62 |
| journald | 22 |
| kswapd | 18 |
| logind, dbus, networkd, xdm, login | 12–14 each |

## What things cost on this machine

| Operation | Cost |
|---|---|
| Simple loop iteration (about 6 instructions) | 0.88 µs |
| `getppid` | 15.6 µs |
| `get_thread_area` (what glibc calls to find thread-local storage) | 8.5 µs |
| `read` of 1 byte from `/dev/zero` | 78 µs |
| Pipe round trip between two processes (2 switches, 4 calls) | 1,150 µs |
| Anonymous page fault | 440–1,120 µs |
| Fault on a cached file page (16 mapped per fault) | 62 µs a page |
| `mmap` + `munmap` of 1 MB, untouched | 2.0 ms |
| `fork` of a small process / with 4 MB touched | 5–10 ms / 30 ms |
| Child exit and `wait` after that | 14–27 ms / 50–57 ms |
| `vfork` + `exec` + `wait`: static program / `/bin/true` | 43 ms / 95 ms |
| `systemctl --version` (dynamic linking of libsystemd-shared) | 0.97 s |
| `bash -lic true` | 1.8 s |
| `memcpy` / `memset` in user space | 8–9 MB/s / 16 MB/s |
| Kernel zeroing to user (`/dev/zero`) / copy from page cache | 8.3 MB/s / 5.3 MB/s |
| Disk read, uncached, 8 MB | 1.0 MB/s, 61% of it CPU |
| `systemctl daemon-reload` | 109 s (70 s of it PID 1 in user mode) |
| Starting one trivial service (`systemd-run /bin/true`) | 19 s |
| Login on an idle system | 59 s |

## Findings: boot

1. **udev coldplug, about 3 minutes of CPU.** udev processes 147
   devices; 93 of them are the virtual consoles (`tty0`–`tty63`, `vcs*`)
   that `CONFIG_VT` creates, and nothing uses more than one or two. A
   later `udevadm trigger` of everything took 96 s and 66 s of CPU.
   Options: restrict `systemd-udev-trigger` to the subsystems that
   matter (block, net, input, drm, the serial ports, `tty1`); remove the
   14 MB `hwdb.bin`; cut the 53 rule files down. Worth profiling udevd
   itself first: the daemon, not its workers, used 150 s.
2. **Unit loading, 57 s.** PID 1 spends it parsing 250 unit files and
   building its tables. A sampled profile of a reload shows no single
   hot spot: 46% in libsystemd-shared (SipHash, which is 64-bit
   arithmetic, and path handling), 21% in libc string functions, 26% in
   the kernel. Fewer installed and wanted units is the only lever short
   of another init.
3. **Units that do nothing here but still cost a process each.** Every
   systemd helper pays about 1 s of dynamic linking (44,478 relative
   relocations and 5,504 symbol lookups), more under load:
   `modprobe@fuse`, `modprobe@configfs`, `modprobe@efi_pstore` and
   `systemd-modules-load` (the kernel has no modules),
   `systemd-network-generator`, `systemd-udev-load-credentials`,
   `systemd-hostnamed` (1 min), and the sysext, creds, factory-reset and
   sysinstall sockets. Mask them.
4. **Timers that fire during or right after boot.**
   `dpkg-db-backup.service` ran during boot (1 min 48 s), and
   `apt-daily-upgrade` started `apt-get` (15 MB) 15 minutes in.
   `apt-daily`, `e2scrub_all` and `fstrim` are also armed. Disable them.
5. **The journal.** 166.7 MB of journals are on the disk; journald took
   a minute to start, 26 s to flush, and 22 s of CPU. Cap its size, or
   keep it in memory.
6. **X starts at boot.** Xorg uses 62 s of CPU and xdm 12 s before the
   serial login is usable. Start xdm after `multi-user.target` is
   reached, or on demand.
7. **Console output on real hardware.** A boot prints 46 KB on the
   serial console. Previous doesn't time serial output, but at 9600 baud
   that is 48 s, and kernel messages are written with interrupts off.
   `quiet`, `systemd.show_status=0` or a faster baud rate. No gain in
   the emulator.
8. **Kernel start-up, 11.7 s:** 3 s for the SCSI bus reset to settle,
   2 s to switch to the framebuffer console, 1.7 s of domain validation.
   Small next to the rest.
9. **Another init** (sysvinit, or busybox init with a few scripts) would
   remove most of items 1–5 at once: probably a boot of 1–2 minutes. It
   is the largest change and departs from stock Debian.

## Findings: general use

10. **Login takes 59 s** on an idle system: 28 s from the user name to
    `Password:`, 28 s from the password to the banner, 3 s for the
    shell. Not yet explained: tracing `login` with strace hung the
    console. Suspects are loading the PAM modules and their libraries,
    and SHA-512 with 5,000 rounds (64-bit arithmetic again).
11. **Starting a process is slow:** about 0.3 s for `/bin/true` from
    bash. This is kernel time (items 13–15 and 17), plus 50 ms of
    dynamic linking per program.
12. **bash:** a login shell takes 1.8 s to start, and systemd's
    `/etc/profile.d` hook prints a context escape sequence before and
    after every command. Remove the hook.
13. **The kernel is built with `-Os`** (`CONFIG_CC_OPTIMIZE_FOR_SIZE`).
    A third of the boot's CPU time is kernel time. Try `-O2`.
14. **`CONFIG_INIT_STACK_ALL_ZERO=y`** zeroes every function's stack
    variables. Also on: the soft lockup and hung task detectors,
    `SLUB_DEBUG`. Turn them off and measure.
15. **One kernel for the 68030, 68040 and 68060** means page copy and
    clear use plain `memcpy`/`memset` instead of `move16`, the compiler
    targets the 68020, and CPU type is tested at run time. A page clear
    is about a quarter to a half of a page fault. Try a 68040/68060-only
    configuration next to the 68030 one.
16. **The SCSI driver** copies every byte through a 64 KB bounce buffer
    mapped uncached, takes an interrupt per 4 KB (`dma_boundary` is one
    page, 17 interrupts per 64 KB command) and has synchronous transfers
    off. Of 8.7 s for 8 MB, 5.3 s is CPU; the copy to user space
    accounts for 1.7 s of that. At boot that is about 35 s of CPU for
    51 MB. Options: DMA straight into the page when it is 16-byte
    aligned (block I/O is), longer segments, and synchronous transfers
    for real disks.
17. **Context switches (about 0.5 ms), `fork`, `exit` and `mmap`** cost
    thousands of instructions each. Not yet profiled: the 68040 TLB and
    cache flush calls in those paths are the first place to look.
18. **Thread-local storage needs a system call on m68k**
    (`get_thread_area`, 8.5 µs). PID 1 made 19,441 of them while
    restarting one service. A fast path in the kernel's system call
    entry could return it without saving registers. How much of total
    time this is hasn't been measured.
19. **Unused kernel features** take memory, which matters on the 32 MB
    machines: IPv6, NFS and SUNRPC (needed only for NFS root), io_uring,
    BPF, the kyber scheduler. The image is 5.8 MB.
20. **Tools that query systemd are expensive.** `systemd-analyze blame`
    and `critical-chain` cost PID 1 about 5 minutes of CPU between them,
    and `systemctl list-unit-files` timed out.

## Findings: the installer (lower priority)

An install takes about 2½ hours. Its log's clock ran under fast-forward
and can't be trusted for durations, so this needs a `FAST=0` run with
host timestamps before choosing. From the log's order of events:

21. **debootstrap** (unpacking and configuring the base system package
    by package) is most of it. Shipping a ready-made base system
    tarball in the installer, built on the host as `build-debian.sh`
    does, would replace it with one unpack.
22. **Every apt run** re-reads the 82 MB package index and rebuilds the
    dependency tree (minutes each), and there are at least five: after
    debootstrap, for `locales`, for queued packages, `apt-setup`
    (twice), and `pkgsel`. Combine or skip them, and skip generating
    locales.
23. **dpkg syncs every file.** `force-unsafe-io` during the install.
24. Items 13–16 above speed the installer up too.

## The emulator

25. **Previous's 68040 looks slower than a real one.** It reports 9.68
    BogoMIPS; figures I remember for a real 25 MHz 68040 are around
    16.6, which I haven't checked against a source. If right, every
    time here is about 1.7 times too long, and the same holds for the
    68030 (3.55). Calibrating Previous's cycle counts would make our
    measurements match hardware, not make anything faster.
26. **The ROM's self-test** takes 11.7 s before the loader runs.

## Suggested order

1. Cheap image changes: items 3, 4, 5, 6 and 12. No risk, measured with
   one boot each.
2. Kernel build options: items 13, 14 and 15, compared with
   `out/perf/pbench.c` and `pbench2.c` and a boot.
3. udev coldplug: item 1.
4. Login: item 10, profiled with the SysRq sampler
   (`out/perf/sample.sh`, `parse.py`, `sym.py`).
5. SCSI driver: item 16.
6. Kernel paths: items 17 and 18, sampled the same way.
7. Decide on item 9 once 1–3 show how far systemd can be trimmed.
8. Installer: items 21–23, after a timed run.

## How this was measured

- Boot timeline: host timestamps on each serial line
  (`out/perf/stamp.py`, result in `out/perf/boot2.stamped`).
- CPU use: `/proc/stat`, `/proc/PID/stat`, `/proc/vmstat` and
  `/sys/block/sda/stat` read at the first login.
- Costs: `out/perf/pbench.c` and `pbench2.c`, built with
  `m68k-linux-gnu-gcc -O2`. The TLS and `malloc` lines of `pbench` were
  optimized away by the compiler and mean nothing.
- Profile: a SysRq `p` once a second prints the interrupted program
  counter; `parse.py` assigns each to a library through
  `/proc/1/maps`, and `sym.py`/`ksym.py` to the nearest exported symbol
  or `System.map` entry. Static functions are credited to the exported
  one before them, so names are approximate.
- strace on PID 1 slowed it enough that `systemctl` timed out, and each
  traced call took about 4 ms, so its timings say nothing about where
  untraced time goes.
