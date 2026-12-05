# Linux on NeXT: roadmap

Goal: boot Debian m68k (Debian Ports, sid) on the NeXT computers with our
kernel, first in the Previous emulator, then on real hardware, and get the
work upstream.

Kernel work lives on the `next68k` branch of `../linux`; tooling in this
directory; emulator patches in `previous/`.

## Where things stand (2026-12-05)

- Next, in this order: find why dhcpcd's seccomp filter kills it on
  m68k (Open issues), since a kernel bug behind it should be fixed
  before the kernel goes upstream; then the kernel series for
  linux-m68k (Part 2, step 12), which doesn't need real hardware; real
  hardware (step 11) whenever a NeXT is at hand. The review's four
  remaining items and the performance decisions below can go in between.
- Review (Done, step 24): seven agents reviewed this tree part by part.
  Fixed: scripts that could signal a process that had taken over a stale
  PID (the user's own Previous among them), disks of 4 GB and more that
  didn't boot, initrd sizes the loader refused, tests that passed on a
  failure, and a dozen smaller bugs. All of it built in Docker and tested
  in Previous. The testing found that the installer no longer netbooted,
  its image having outgrown the 16 MiB the ROM loads; its initrd is now
  compressed with zstd. What the review found and left is under Open
  issues.
- Performance (Done, step 23): the audit in
  `docs/performance-audit.md`, then a first round of fixes. The image
  reaches the serial `login:` in 290 s instead of 397 and logs in in
  11–15 s instead of a minute; the kernel, now built with `-O2`, boots
  Debian 13% faster with 15–38% cheaper page faults, reads, pipes, forks
  and system calls; an install takes 8 hours at a real 68040's speed
  instead of 14 (90 minutes instead of 160 in Previous at `FAST=8`). Open
  decisions: IPv6 off, password hashing rounds, journal on disk or in
  memory, a prebuilt base system for the installer.
- Part 1, steps 1–6: done. The overnight soak ran 8 hours at `FAST=0`
  on a NeXTcube: 84 rounds, no failures, no new kernel warnings (Done,
  step 24).
- Part 2, step 7 (framebuffer): done (Done, step 11). Monochrome and
  Color displays, the framebuffer console and userspace DRM, all checked
  on screenshots of the emulated screen. Debian on a 32 MB machine used to
  thrash at boot: fixed in step 10.5.
- Part 2, step 8 (keyboard and mouse): done (Done, step 12). Logging in
  on the screen with the NeXT keyboard works; tested through a host input
  FIFO added to Previous.
- Part 2, step 10.6 (NeXTdimension): done (Done, step 16). A DRM driver
  for the board's 32-bit display, whose console the board's i860 draws
  with our own firmware.
- NeXTdimension in `/proc/hardware` and fastfetch (Done, step 18): the
  board's slot, processor (from the i860's EPSR), memory (sized at boot)
  and display.
- NeXTdimension, X drawn by the i860 (Done, step 20): an X driver
  (`xorg-nextdimension/`) keeps X's framebuffer and pixmaps in the board's
  memory, where the i860 fills, copies and draws text, and copies the
  changes to the screen: fills, scrolls and window moves 12 to 120 times
  faster than with modesetting, text about 3 times; images hardly, since
  the 68040 still has to send them. The i860 now starts after
  a warm reboot too (the driver interrupted the ROM before it was ready);
  the console scrolls by copying on the board; Previous can run the i860
  faster (`I860=`); boards in slots 4 and 6 work.
- A 68060 NeXT (Done, step 21): Previous patched to put a 68060 in a
  Turbo (`CPU=68060`), and the loader and kernel taught about it; Debian
  boots to a login and fastfetch shows "Motorola 68060".
- A Debian installer for the NeXT (Done, step 22): `build-installer.sh` builds
  debian-installer from Debian Ports' udebs with our kernel and two NeXT
  steps of our own (a NeXT-label partitioner and the kernel install), from
  GitHub or the local trees, as a netboot image, a disk image and a
  tarball to pass on; `test-installer.sh` runs a whole install in Previous
  (about 1½ hours on the 64 MB NeXTcube at `FAST=8`), which then boots
  on its own.
- X and WindowMaker (Done, step 19): xdm on the screen, WindowMaker as
  the session, installed on the host into `out/disk.img`
  (`scripts/install-packages.sh`). Tested on the NeXTcube Turbo with a
  NeXTdimension at `FAST=0`, now with the board's own X driver.
- Licensing (Done, step 17): this tree is GPL-2.0 (`LICENSE`). The
  NeXTdimension facts first read in NeXT's unlicensed, confidential
  sources are now cited from the Bt463 data sheet, `tgafb` and experiment
  in Previous. Still unconfirmed by any public source: sync on green, and
  whether the ROM leaves the i860's caches on (step 20 found it clearing
  the board's cache enable before it jumps to our program).
- Part 2, step 10.5 (polish in the emulator): done (Done, step 15). The
  run script had given every machine the wrong SCSI chip and the Turbos the
  wrong clock; the Ethernet driver recovers the frames it used to drop; an
  8 MB disk read-ahead made the 32 MB NeXTstation boot for hours and now
  it boots in 7 minutes; and the 68030 NeXT Computer
  now boots Debian fully, under systemd, to a serial login with no failed
  units.
- Part 2, step 10 (Turbo and 68030): done (Done, step 14). The Turbo boots
  Debian with SCSI DMA and Ethernet (an Ethernet receive race found on the
  way is fixed for all machines); the 68030 needed loader and memory-map
  fixes.
- Part 2, step 9 (boot from disk): done (Done, step 13). Previous boots
  Debian from `out/disk.img` with the Ethernet cable out, and installing a
  kernel package updates the kernel it boots. `out/disk.img` got its boot
  partition from the end of swap (now 224 MB); the image before that is
  `out/disk.img.pre-bootpart`.
- Committed on 2026-11-11: the kernel as 11 commits by subsystem on
  `next68k-linux` of https://github.com/dannydorazio/linux (local branch
  `next68k`; the Torvalds tree is the `upstream` remote), and this tree on
  `main` of https://github.com/dannydorazio/next68k-linux. Neither has
  Signed-off-by lines yet. On the Mac's case-insensitive disk, 13 kernel
  files whose names differ only in case (netfilter's `xt_DSCP.c` and
  `xt_dscp.c`, ...) are marked `skip-worktree`, since they can't both
  exist there.

## Open issues

Known problems and loose ends, newest first. Each says where it was found;
when one is fixed, move what was learned into that step's Done section and
delete it here.

- **Left from the review** (step 24), each checked against the code:
  - Patch 0008's idle stop jumps to the next event before it delivers an
    interrupt that was already pending when the guest ran STOP, so the
    guest sees it up to one event late in emulated time
    (`run_other_MPUs`, `newcpu.c`). Measure at `FAST=0` before changing.
  - Patch 0011: a bus error outside the MMU on the 68060 reports an FSLW
    with neither RE nor WE, so Linux takes it for an access error rather
    than a fault, and exception fixups don't run.
  - X driver, once it gives up on the i860: the drawing in hand is
    dropped; `READY` stays set, so each X restart waits 10 s again; the
    i860 isn't stopped, and the 10 s count guest time, which runs ahead
    under `FAST=`.
  - next-installer keeps an earlier attempt's `root=` after going back to
    partition another disk; a reinstall whose kernel hook did nothing
    passes the `NXBK` check on the old boot partition.
- **dhcpcd is killed by its seccomp filter** ("Bad system call") on m68k,
  so Debian's ifupdown can't get a DHCP lease on the NeXT; the installer
  and the image use systemd-networkd instead. Whether the filter lacks an
  m68k syscall or our kernel answers wrongly is unknown. Step 22.
- **GCC 14's `fold-mem-offsets` pass miscompiles `lib/maple_tree.c`**
  at `-O2` on m68k; `arch/m68k/Makefile` turns it off for GCC 14 (step
  23). Not reported to GCC, and the workaround isn't upstream.
- **Synchronous SCSI transfers** stay off: Previous doesn't emulate them.
  Direct DMA to aligned buffers (step 23) is untested on real hardware.
- **The installer takes 8 hours** at a real 25 MHz 68040's speed (90
  minutes in Previous at `FAST=8`), still mostly debootstrap's passes over
  the 82 MB package index and apt rebuilding its cache. Step 23.
- **NeXTdimension's X driver, what the i860 doesn't do yet** (step 20):
  core (non-Render) text and images go through the CPU: the 68040 copies
  a 256x256 image in 116 ms, most of it sending it to X. Render beyond
  text (Over with an image source, gradients, transforms) falls back to
  the CPU on the board's uncached memory. MIT-SHM isn't tried. With 4 MB
  banks X gets only 456 KB of the board's memory for pixmaps. The driver
  must be built against the X server on the disk (`build-xdriver.sh`
  prints its version), or X falls back to modesetting.
- **Console scrolling is bound by the 68040, not the i860** (step 20):
  fbcon's `SCROLL_MOVE` copies only the runs of characters that changed,
  row by row, comparing every cell: about 12 ms a line at 33 MHz. One
  copy of the whole screen per line would take a change to fbcon (it only
  copies the whole screen when it can pan, which the board can't).
- **While the command ring is full, the CPU spins** (step 16): the
  console can't sleep; X waits with `usleep`. Since step 20 the console's
  scrolling rarely fills the 64 KB ring.
- **NeXTdimension, unconfirmed on real hardware:** sync on green (`0x203`
  = `0x80`); whether the ROM leaves the i860's caches on (in Previous it
  clears CSR0 bit 12, which Previous calls `i860_CACHE_EN`, before it
  jumps to our program, but Previous doesn't emulate the caches); how a
  bank of DRAM that isn't there answers the memory probe; that the ROM
  sets CSR0's i860 interrupt enable last before it waits (the driver
  waits for that); whether the 68040 may use `move16` on the board's
  uncached memory (glibc's `memcpy` doesn't). Steps 17, 18 and 20.
- **Spotlight opens `out/disk.img`** after Previous has written it, for a
  few seconds, and `run-previous.sh` refuses to start meanwhile. Wait, or
  keep `out/` out of Spotlight (System Settings, Spotlight, Search
  Privacy). Seen in step 20.
- **Full Debian upgrade:** retry `apt-get update && apt-get -y
  dist-upgrade` once sid has newer packages; `out/disk.img.pre-upgrade` is
  the rollback. Step 10.
- **Disk request stuck in D state,** seen once on the 68030 and not
  reproduced. Step 14.
- **`/proc/hardware` memory banks in whole MB** show the NeXTcube's 65528K
  as "63 MB"; printing KB would be better. Step 8.

## Done

Steps 1–4 below were tested in Previous on a non-Turbo NeXTstation (68040,
25 MHz, 32 MB); step 5 moved to a NeXTcube (68040, 64 MB).

### 1. Boot loader, early boot, early console

- `loader/`: the ROM netboots it from Previous's TFTP server as
  `/private/tftpboot/boot` (a.out OMAGIC, loads at `0x04380000`). It:
  - sizes RAM from the ROM's SIMM table;
  - builds the Linux/m68k bootinfo (`MACH_NEXT` = 15, `BI_NEXT_*` records);
  - moves the kernel and initrd into place with a trampoline;
  - switches off the caches and the ROM's TT registers, then starts the
    kernel.
- `head.S`: maps the device space at `0xf0000000` and writes the early
  console to SCC channel A.
- `arch/m68k/next/config.c`: parses the bootinfo and reports the model.

### 2. Interrupts, timer, serial shell

- `next/ints.c`: demultiplexes the 32-source interrupt controller.
  Non-Turbo machines can't mask some sources in hardware, so the kernel
  keeps its own enable mask.
- `next/time.c`: the system timer is the clockevent and the 20-bit event
  counter is the clocksource.
- Serial ports via `pmac_zilog` (`ttyPZ0`/`ttyPZ1`). The driver now
  accepts a separate data-register resource; the Mac path is unchanged.
- Busybox initramfs, root shell on `ttyPZ0`.
- Bug found and fixed: the ROM leaves the Ethernet receive DMA running after
  a netboot, and incoming frames overwrote kernel memory. The kernel and the
  loader now stop the Ethernet controller and every DMA channel except
  video.

### 3. SCSI, disk labels, RTC, power-off, reboot

- `drivers/scsi/next_esp.c`: an NCR53C90A front end for the ESP core.
- `block/partitions/next.c`: NeXT disk labels v1–v3 with checksums.
  Partitions a–h appear as 1–8.
- `next/rtc.c`: bit-banged MC68HC68T1/MCS1850 clock through SCR2, used for
  `mach_hwclk`, `rtc-generic` and power-off.
- Reboot: switches the MMU off and restarts the ROM from its reset vector.
- Root file system on a SCSI disk (ext4 inside a NeXT label) works.

### 4. DMA, Ethernet, NFS

- The DMA channel registers are defined in `asm/nexthw.h`. Only non-Turbo
  machines are supported; `next_is_turbo()` lets drivers check.
- SCSI DMA: a 64 KB coherent bounce buffer is used for transfers whose
  length is a multiple of 16 bytes; anything else uses PIO.
- `drivers/net/ethernet/next/mb8795.c`:
  - receive uses two chained buffers, and the saved-limit register
    identifies the frame;
  - transmit sends one frame at a time with the EOP/`+15` limit encoding.
- DHCP, TCP to the host, and NFSv2 over UDP to Previous's built-in server.
- Measured in Previous: about 600 KB/s receive and 360 KB/s transmit over
  10 Mbit, about 0.5 MB/s SCSI. Concurrent disk and network stress shows
  no errors.

### 5. Toward Debian (Part 1, steps 1–3)

- **64 MB:** `run-previous.sh` now emulates a NeXTcube (68040) by default.
  Previous gives it four 16 MB banks; `MACHINE=station` selects the 32 MB
  NeXTstation. Disk, network and the busybox system work unchanged; the
  kernel reports 65528K.
- **Kernel configuration:** `next_defconfig` adds what systemd needs on top
  of what was already on (inotify, signalfd, timerfd, epoll, fhandle,
  seccomp, swap, IPv6): `CGROUPS`, `MEMCG`, `CGROUP_PIDS`, `AUTOFS_FS`,
  `TMPFS_POSIX_ACL`, `TMPFS_XATTR`, `EXT4_FS_POSIX_ACL`, `POSIX_MQUEUE`,
  `FANOTIFY`. Everything is built in (no modules). `build-kernel-deb.sh`
  packages it as `linux-image-7.4.0-rc2-next`.
- **Debian root file system:** `build-debian.sh` runs `mmdebstrap` from
  Debian Ports `unstable` and builds `out/debian-root.img` (1.5 GB ext4,
  188 MB used, 122 packages) in about 4 minutes:
  - systemd 262 as init;
  - DHCP on eth0 via systemd-networkd;
  - hostname `next`, root password `next`;
  - our kernel package installed.

  The m68k half runs under `qemu-user-static`, registered with
  `binfmt_misc` in the Docker VM.

### 6. Debian disk with swap (Part 1, step 4)

- `build-disk.sh debian` builds a 2 GB `out/disk.img`:
  - partition a is `out/debian-root.img`, grown with `resize2fs` to
    1.75 GB;
  - partition b is 256 MB of swap (`SWAP=` to change).

  `build-disk.sh` with no argument still builds the 128 MB busybox disk.
- `mkdisk.py --swap MB` writes the swap header itself, big-endian, for
  4 KB pages. It skips zero blocks, so the 2 GB image takes about 200 MB on
  the host. The Debian `fstab` has `/dev/sda2 none swap sw,nofail`.
- Tested from the busybox initramfs with the Debian disk attached:
  - the kernel finds `sda: [NeXT linux] sda1 sda2` (1.75 GB and 256 MB),
    and `swapon /dev/sda2` adds 262140K;
  - 96 MB of random data in a tmpfs, against 59 MB of usable RAM, sent
    36744 pages to swap and read 25087 back, and all six checksums
    matched;
  - no SCSI errors. Swap ran at about 0.2 MB/s, and the test took about
    20 minutes.

### 7. First Debian boot (Part 1, step 5)

Debian forky/sid with systemd 262 boots from the SCSI disk to `login:` on
the serial console. DHCP works through systemd-networkd, and swap is on. In
the emulator a first boot takes about 7 minutes to `login:` at 25 MHz, and
logging in another minute and a half; later boots about 6 minutes, and 7½ to
a shell.

- **`apt-get update` works, but is slow.** On the NeXT it took 50 minutes,
  33 of them CPU time, mostly unpacking the 16 MB m68k index into 82 MB and
  building apt's cache. `apt install strace` works too.

  `build-debian.sh` now does that work on the host instead. It keeps the
  package lists and m68k apt's caches in the image, and installs the
  packages listed in `debian-packages` there. apt on the NeXT is still
  slow: any command spends a minute or so loading its 37 MB cache, and
  `apt-get install -s hello` took 18 minutes, mostly paging through the
  cache and index in 64 MB of RAM. Adding packages to `debian-packages` is
  the fast way.
- **The disk is persistent.** `build-disk.sh` only replaces `out/disk.img`
  with `FORCE=1`, keeping the old one as `out/disk.img.old`.
  `update-disk.sh` copies `debian-root/` into the existing disk instead.

Four problems turned up on the way:

1. **systemd hung after "Hostname set".** Previous's 68040 MMU emulation was
   wrong: the read cycle of a locked read-modify-write (`cas`, `tas`) to a
   write-protected page produced a fault frame with a valid pending writeback
   of 0. Linux performed that write, then the CPU restarted the `cas`, which
   now compared against the bogus value.

   glibc's `fork()` releases an internal rwlock (`__abort_lock`) with `cas`
   right after the `clone` syscall, while the page is copy-on-write. So the
   lock ended up with a reader count of −1 in both processes. The next
   `sigaction(SIGABRT)` (systemd's `reset_all_signal_handlers()` in every
   forked child) then waited for it forever.

   Fixed in Previous (`cpummu.c`): such a fault now reports LK and RW with no
   pending writeback, as the 68040 does. `tests/cascheck.c` reproduces the bug
   in a few lines, and `tests/forkabrt.c` with glibc. qemu-user doesn't model
   the MMU, so it never showed the problem.
2. **No serial getty, and no swap, on the first boot.** udev's coldplug takes
   minutes at 25 MHz, longer than systemd's 90-second default for devices to
   appear, so `dev-ttyPZ0.device` and `dev-sda2.device` timed out.
   `debian-root/` raises `DefaultDeviceTimeoutSec` to 10 minutes.
3. **`login` timed out before asking for the password.** The `login:`
   prompt appears while the rest of the system is still starting. `login`
   then needed over a minute of CPU just to load its PAM modules, longer
   than its 60-second `LOGIN_TIMEOUT`. (`su`, with the same PAM stack, takes
   5 seconds on an idle system.) An strace showed no waiting, only slow
   work; carrier detect, which looked likely at first, wasn't it.
   `build-debian.sh` sets `LOGIN_TIMEOUT` to 300.

   After that, checking the password timed out instead. Debian hashes
   passwords with yescrypt, which is deliberately expensive and takes
   minutes at 25 MHz. `build-debian.sh` uses SHA-512 crypt (5000 rounds),
   for root's password and in PAM and `login.defs` for new ones.
4. **Slow boots.**
   - `e2scrub_reap` took 6–12 minutes of CPU at every boot, and it only
     cleans up LVM snapshots. `build-debian.sh` disables it.
   - udev processed 651 devices at boot, 581 of them ttys: 512 legacy BSD
     pseudo-terminals and the virtual consoles, neither of which is any use
     here. `next_defconfig` turns off `CONFIG_LEGACY_PTYS` and `CONFIG_VT`
     (VT needs `CONFIG_EXPERT`). Bring VT back with the framebuffer
     (step 7).

New debugging aids:

- **Magic SysRq over the serial console:** `scripts/sysrq.sh`. Previous turns
  SIGUSR1 into a break on SCC channel A.
- **Kernel watchdogs:** `CONFIG_SOFTLOCKUP_DETECTOR` and
  `CONFIG_DETECT_HUNG_TASK` in `next_defconfig`.
- **`tests/ptdump.c`:** ptrace-based dumps of user registers, stack and
  memory.
- **A root shell without `login`:** `systemd.debug_shell=/dev/ttyPZ0` with
  `systemd.mask=serial-getty@ttyPZ0.service`.

### 8. Hardware details (`/proc/hardware`, fastfetch)

- **Kernel:** `next_get_hardware_list()` in `arch/m68k/next/config.c` adds
  these lines to `/proc/hardware`, after the model and memory size:
  - from the bootinfo: board revision and Ethernet address;
  - from the memory map: the memory banks;
  - detected at boot: the clock chip (`next_rtc_chip()` in `rtc.c`);
  - from the model: the nominal CPU clock (25 MHz, or 33 MHz on Turbo), the
    display (1120x832, 2-bit grayscale or 12-bit color) and the on-board
    chips (NCR53C90A, MB8795, Z85C30, DSP56001).

  Each memory bank is printed in whole MB, so the NeXTcube's 65528K shows
  as "63 MB"; printing KB would be better.
- **Debian:** fastfetch finds the host and CPU through DMI or the device
  tree, which m68k doesn't have. `debian-root/etc/xdg/fastfetch/config.jsonc`
  adds Host, CPU, FPU, DSP, Display, SCSI, Ethernet and Clock chip lines from
  `/proc/hardware` and `/proc/cpuinfo`. `fastfetch` is in `debian-packages`.
  On the NeXT it takes about 8 seconds. Installing it with apt there took 21
  minutes.
- **Second serial port:** `run-previous.sh` puts SCC channel B (`ttyPZ1`) on
  `out/ttyB`, and `serial-run.py --port b` drives it, e.g. for a
  `systemd.debug_shell=/dev/ttyPZ1` while the login stays on `ttyPZ0`.

### 9. Hardening (Part 1, step 6)

- **The "unhandled level 3/5 interrupt" messages are gone.** They were
  ordinary interrupt nesting, not lost interrupts. The sequence:
  1. interrupt X (say the SCSI interrupt, level 3) is taken;
  2. before X's handler has called `irq_enter()`, a level 6 timer interrupt
     preempts it;
  3. on its way out, the timer handler runs softirqs and, since nothing
     else counts as in interrupt, m68k's `local_irq_enable()` lowers the
     interrupt mask to 0;
  4. a second level 3 interrupt then services the SCSI request, and X finds
     nothing left.

  This can happen on real hardware too. Mac's VIA demultiplexers likewise
  return quietly when nothing is pending. `next_irq_demux()` now does the
  same, and only warns (and counts in `irq_err_count`) when a source on the
  level is asserted with no handler, which won't go away by itself. Under
  the load that produced 21 messages before: none, `ERR: 0`.

  Traced with temporary instrumentation in Previous: an event history of
  interrupt acknowledges, exceptions, interrupt status reads and source
  clears, dumped when a handler found its level empty. It isn't in the
  patch; put it back from this description if needed.
- **NMI:** the keyboard's NMI key combination raises it, and on non-Turbo
  machines it can't be masked. Level 7 is edge-triggered, so an uncleared
  NMI doesn't storm, but every later one is lost. The handler now clears it
  at the keyboard/mouse controller (`NEXT_KM_CTRL_OFFSET`,
  `NEXT_KM_NMI_RECEIVED`). Previous raises an NMI on SIGUSR2
  (`scripts/nmi.sh`), which also makes the kernel print the interrupted
  registers when nothing else gets through. Tested: two NMIs, two reports,
  system fine.
- **Ethernet:**
  - when both receive buffers fill before the interrupt is serviced, one
    frame is lost; it's now counted (`rx_missed_errors`) instead of
    vanishing;
  - transmit timeout already stops the DMA channel and wakes the queue;
  - the MB8795 has no link indication, so operstate `UNKNOWN` is correct
    and nothing to fix.

  A 20 MB download took 29 s (about 690 KB/s) with no errors, drops or
  missed frames.
- **SCSI partial bursts: deferred.** Only transfers that aren't a multiple
  of 16 bytes use PIO, and in practice that's small control commands
  (INQUIRY, REQUEST SENSE, MODE SENSE, READ CAPACITY), a few dozen bytes
  each. Block I/O is in 512-byte multiples, and the 65520-byte DMA limit
  keeps the pieces of a 64 KB transfer aligned, so it always uses DMA.
- **PID 1's CPU use: not a problem.** At idle it used 1 second in 2
  minutes; its time goes on booting (1 min 39 s) and on reacting to
  apt/dpkg. The earlier "fifth of the CPU" was measured during apt work.

### 10. A faster emulator

Profiling Previous (macOS `sample`) at real speed: its CPU thread slept
about half the time to stay in step with real time, and of the rest about
29% went on MMU address translation, 15% on system calls from `setjmp()`
and 15% on the guest's idle `stop` loop. Three changes, in the patch:

- **Fast-forward:** `PREVIOUS_FAST_FORWARD=N` lets emulated time run up to
  N times as fast as real time, measured per sync interval. Unlimited
  (`max`) made an idle guest's clock race ahead (login's timeout passing
  while typing, a 20 MB download taking 7 minutes of guest time), hence the
  cap. `run-previous.sh` uses `FAST=8` by default.
- **`_setjmp`/`_longjmp`** for the CPU core's `TRY`/`THROW`: plain
  `setjmp()` saves the signal mask, which costs system calls on macOS.
- **Idle skipping:** while the CPU is stopped, `run_other_MPUs()` adds the
  cycles up to the next event at once instead of executing `stop` every 4
  cycles. Events still fire at the same emulated times.

Debian boot to a shell: 7½ minutes at real speed; 128 s with fast-forward
alone; 96 s with `_setjmp`; 85 s with idle skipping (uncapped); 94 s with
the 8x cap. `cascheck` and `regcheck` still pass. Networking works with
fast-forward: DHCP, a 20 MB download, and `apt-get update` (41½ minutes of
guest time, about 9½ minutes of wall time) followed by `apt-get
dist-upgrade` (nothing to upgrade the same day the image was built). Try a
real upgrade once sid has moved on; `out/disk.img.pre-upgrade` is an APFS
clone of the disk from before.

Not done: Previous's MMU translation caches (`MMU_DPAGECACHE`,
`MMU_IPAGECACHE`) are compiled out. Turning them on could save part of the
29%, but the data cache's lookup for a locked RMW read ignores write
protection, which would bring back the `cas` copy-on-write bug (Done, step
7) unless fixed there too.

### 11. Framebuffer (Part 2, step 7)

`drivers/gpu/drm/tiny/nextdisplay.c`, a DRM driver for the 1120×832
display. `config.c` registers `next-display` on monochrome machines (video
memory at `0x0b000000`, 1152 pixels per line) and `next-color-display` on
Color ones (`0x2c000000`, 1152 pixels of RGBA4444, plus the video control
register at `0x02118180`); on Turbo machines both are at `0x0c000000` with
1120-pixel lines (untested). Framebuffers live in system memory (GEM shmem)
and changed areas are copied to the video memory a 32-bit word at a time.

- **Monochrome:** 2-bit pixels, leftmost in the high bits, 0 white and 3
  black. The native format is `DRM_FORMAT_C2`, whose 4-entry gamma LUT is
  the palette, mapped to the nearest grey through a 256-byte table.
- **Color:** 16-bit RGBA4444 in the CPU's byte order; the display ignores
  alpha. fbcon uses `DRM_FORMAT_C4` with a 16-entry palette, two pixels per
  byte through a table of 256 words: a quarter of the memory of a 16-bit
  shadow, and cell-aligned for fbcon (an 8-pixel cell is one 32-bit word).
  `HOST_RGB565` (what X asks for at depth 16) is converted with shifts.
  The control register's unblank bit follows the CRTC.
- **Both:** XRGB8888, and BGRX8888 (what legacy `ADDFB` hands big-endian
  drivers with `quirk_addfb_prefer_host_byte_order`, without which `ADDFB2`
  fails on big-endian) are converted, with shifts: a division per pixel
  made a full screen take 10 s.
- A palette change commits only the CRTC, so the driver's atomic check
  adds the plane to such commits and the plane update redraws with the new
  palette.
- **fbcon fix** (`drivers/video/fbdev/core/fbcon.c`): below 16 colours,
  `fbcon_set_palette()` copies the 4-entry default palette but leaves its
  colour map 16 entries long, and DRM's `setcmap` refuses more entries
  than the gamma LUT has. So fbcon's palette never reached a monochrome
  NeXT: text was dark grey (level 1) instead of fbcon's light grey. It now
  sets the length to match the depth. Worth sending upstream on its own.
- **DRM fbdev fix** (`drivers/gpu/drm/clients/drm_fbdev_helper.c`): when a
  DRM master exits, the fbdev restore commits the mode but not the palette,
  so the console kept the program's palette until a VT switch. The restore
  now re-applies fbdev's colour map for pseudo-colour visuals, clamped to
  2^bpp entries (`info->cmap` has 256, and `setcmap` rejects more than the
  gamma LUT holds). Also for upstream; it depends on the fbcon fix, without
  which `info->cmap` still holds the default VGA colours on monochrome
  (all near black in grey).
- **Checked on screen** (Previous saves its screen on SIGHUP,
  `scripts/screenshot.sh`): fbcon on both; `tests/drmtest.c` in C2 and
  XRGB8888 on monochrome, C4, XRGB8888 and RGB565 on Color, with palettes
  through `DRM_IOCTL_MODE_SETGAMMA`; the console palette after drmtest
  exits; kernel messages on the screen with `console=tty0` (a full Debian
  boot, no journald timeouts any more).
- **Pitfall:** with the emulator's fast-forward, a guest that sleeps runs
  up to 8 times faster than the wall clock. drmtest's "show for 10
  seconds" was over before a screenshot; that, not the driver, was the
  "image doesn't appear" of the first tests. Sleep long and kill it.
- `next_defconfig`: `CONFIG_VT` back on, `DRM`, `DRM_NEXTDISPLAY`,
  `DRM_FBDEV_EMULATION`, `FB_DEVICE`, `FRAMEBUFFER_CONSOLE` and
  `FRAMEBUFFER_CONSOLE_LEGACY_ACCELERATION`. Without the last one fbcon
  redraws every character on each scroll; with it, it moves runs of
  characters with `copyarea`.
- **Console speed** (`tests/scrollbench.sh`, guest time, 25 MHz): 52 ms
  per scrolled line of full-width text and 31 ms for short lines, the same
  on monochrome (C2) and Color (C4). A profile (`profile=2`): fbcon's
  character drawing (`sys_imageblit`) 22%, its cell-by-cell comparison
  (`fbcon_redraw_blit`) 20%, the generic `copyarea` about 13%, the copy to
  video memory 6%. Tried and dropped: moving the whole text area at once
  in `SCROLL_MOVE` (4–7 times slower: the generic `copyarea` moves about
  2 MB/s), and C4 on monochrome (no faster than C2). What's left is
  generic fbcon and fbdev code; good enough for a console.
- **32 MB machines:** Debian's first boot on the NeXTstation Color (26 MB
  usable) thrashes for half an hour of guest time: until systemd enables
  swap, the page cache keeps rereading programs from disk. Not the
  display: the tests above ran with `init=/bin/bash`. Fix in Part 1 terms
  (swap earlier, fewer early services, or zram).

### 12. Keyboard and mouse (Part 2, step 8)

`drivers/input/keyboard/nextkbd.c` (`CONFIG_KEYBOARD_NEXT`). `config.c`
registers `next-kbd` with the sound and keyboard/mouse interface's
registers (`0x0200e000`, 16 bytes) and its interrupt (bit 3, level 3).

- **Interface** (from Previous's `kms.c`; NetBSD's `nextkbd.c` reads the
  same registers): the interface polls the keyboard, and the mouse plugged
  into it, by itself. Each event sets "received" in the keyboard/mouse
  status byte (`0x0200e001`) and interrupts. Reading the data register
  (`0x0200e008`) takes the event and clears the interrupt. An event that
  arrives before the last was read sets "overrun", cleared by writing that
  bit. The data's top byte is the device address (bit 24 set: mouse);
  answers to commands (bits 29, 30) are skipped. The ROM has already
  enabled the interface and set the poll mask; the driver relies on that.
- **Keyboard:** a 7-bit key code with an up bit, plus the state of all
  seven modifiers (Control, both Shifts, Commands and Alternates) in every
  event; a modifier change alone comes as an event with key 0. The driver
  reports each modifier that changed, then the key. Command maps to
  `KEY_LEFTMETA`/`KEY_RIGHTMETA`, Alternate to `KEY_LEFTALT`/`KEY_RIGHTALT`,
  Delete to `KEY_BACKSPACE`, the brightness and volume keys to their
  `KEY_` codes. The table is the driver's keymap (`EV_MSC`/`MSC_SCAN` and
  `EVIOCSKEYCODE` work). The keyboard doesn't repeat; the input core does
  (`EV_REP`).
- **Mouse:** a separate input device. 7-bit two's complement counts that
  run the other way (negative is right and down) and active-low buttons.
- **Overrun:** a lost event may be a key release, so the driver releases
  every key still down rather than leave one repeating. Untested: the host
  input below never overruns.
- **NumLock:** NeXT keyboards have no NumLock key, and with the console's
  default NumLock off the keypad digits are cursor keys. As parisc does for
  HIL keyboards, `arch/m68k/include/asm/kbdleds.h` makes NumLock start on
  when the NeXT driver is built and the machine is a NeXT (and
  `drivers/tty/vt/keyboard.c` includes it on m68k).
- **Testing:** Previous reads keyboard and mouse commands from the FIFO
  `out/input` (`PREVIOUS_INPUT`, `scripts/input.sh`), and sends them one
  event at a time, 10 ms apart and only once the guest has taken the last
  one. Checked on the NeXTcube, on screenshots and with an evdev dump over
  serial:
  - logging in on tty1;
  - every printable ASCII character, Return, Tab and Delete (typed into
    `cat`, compared with `od -c`);
  - both Shifts, Control (Ctrl-C, Ctrl-D), the arrows (shell history,
    editing) and key repeat;
  - the keypad, NumLock on from boot;
  - mouse movement in both directions, moves larger than 63 split into
    steps, and both buttons;
  - no errors in `dmesg`, `ERR: 0` in `/proc/interrupts`.
- **Limits:**
  - NeXT keyboards have no function keys, so Alt+F*n* can't switch
    virtual terminals; use `chvt`.
  - The default console keymap has nothing for keypad `=`. A keymap
    (`loadkeys`) or X can assign one.
  - The keyboard's LEDs aren't driven.
  - The power key never reaches Linux: Previous turns it into a
    power-down request.
  - Not tried on the Color (its interface is the same), on Turbo, or with
    the ADB keyboards of later Turbos.
- `next_defconfig`: `KEYBOARD_NEXT`, `INPUT_EVDEV`; `KEYBOARD_ATKBD`,
  `MOUSE_PS2` and `SERIO` off (no PS/2 on a NeXT).

### 13. Boot from disk (Part 2, step 9)

The loader doubles as the disk's boot block: `make bootblock` (and
`build-image.sh`) writes it alone as `out/bootblock`, an 8.6 KB a.out
image.

- **ROM:** booting from `sd`, the ROM reads the NeXT label, loads the a.out
  image from the boot block it names (`cd_boot_blkno`, in label sectors:
  32 and 96, i.e. 32 KB and 96 KB, where NeXTSTEP and NetBSD put theirs;
  each copy has 64 KB) and calls it with `sd()` plus the label's boot file
  name. With no boot file name (`cd_kernel`) it stops with "No bootfile in
  label", so the label names `linux`, which the loader ignores.
- **Loader** (`loader/disk.c`, `loader/scsi.c`): when the ROM's boot
  device is `sd`, it turns off the data cache (the instruction cache stays
  on), finds the disk (the *n*th SCSI target to answer, from `sd(n,lun,part)`,
  default the first), reads the label and the partition of type `boot`.
  That holds a header (`struct bootpart`: "NXBK", kernel and initrd offsets
  and sizes, a 256-byte command line), the kernel's ELF file as Debian
  installs it in `/boot`, and optionally an initrd. The loader reads the
  `PT_LOAD` segments into memory after itself, clears the gaps, finds
  `_stext` by the bootinfo version table, and continues as for a netboot.
  The loader also added anything after the boot file in the ROM's boot
  command to the command line, but the ROM passes none of it (step 24).
- **SCSI** (after NetBSD's `stand/boot/scsi.c`): the 53C90A, polled. Select
  with ATN, then data in, then status and message in. Sector data goes by
  DMA straight into the destination (16-byte aligned, 32 KB per READ(10)),
  with NetBSD's flush of the DMA interface's buffer at the end; short
  answers such as READ CAPACITY's 8 bytes come through the FIFO a byte at
  a time. Commands are retried on CHECK CONDITION or BUSY (unit attention
  after reset). Timeouts use the event counter. The chip is reset but not
  the bus: the ROM has just used it.
- **Disks:** `mkdisk.py --boot MB --bootblock FILE` makes new ones;
  `build-disk.sh debian` now gives 224 MB swap, a 32 MB boot partition
  (`sda3`) holding the image's kernel, and the boot blocks.
  `nextboot.py setup` converts an existing disk: it adds the boot
  partition from free space at the end, or else from the end of a swap
  partition (rewriting the swap header), and writes the boot blocks.
  `nextboot.py kernel` writes a kernel from the host.
- **Debian:** `debian-root/etc/kernel/postinst.d/zz-next-boot` (Perl, which
  Debian always has) runs when a kernel package is installed. It finds the
  boot partition from the NeXT label of `/dev/sd?` and writes the kernel,
  the initrd if there is one, and `/etc/kernel/cmdline` (else the running
  kernel's command line). It clears the header first and writes it last,
  after an fsync, so a partly written kernel never looks bootable. Without
  a boot partition (as when the image is built on the host) it does
  nothing.
- **Previous:** `run-previous.sh` takes `BOOT=disk` (boot device SCSI) and
  `NET=0` (Ethernet unplugged).
- **Tested:**
  - the existing disk converted with `nextboot.py setup`, then booted with
    `BOOT=disk NET=0` on the NeXTcube to `login:` (swap on, 224 MB);
  - `dpkg -i` of a new kernel package on the NeXT ran the hook, and the
    next reboot from disk ran that kernel (#46);
  - the loader and kernel on the NeXTstation Color (8 MB banks), up to
    mounting the root file system (Debian itself thrashes there, see
    step 11);
  - netbooting with the new loader;
  - `build-disk.sh debian`'s steps on a scratch image.
- **Not tested:** the 68030 (data cache code), several disks or a disk
  other than target 0, an initrd from disk, real hardware (the SCSI code
  follows NetBSD's boot blocks, which work on real NeXTs).

### 14. Turbo and 68030 (Part 2, step 10)

`run-previous.sh` now also takes `MACHINE=turbo`, `turbo-color`,
`cube-turbo` (33 MHz, 4 x 32 MB, the MCS1850 clock, the original NeXT
keyboard rather than ADB) and `cube030` (68030 + 68882, the 1.0 ROM, the
NCR 53C90, 64 MB).

**Turbo** (tested on the NeXTstation Turbo):

- **No disk, SCC or memory-to-memory DMA channels:** their CSRs bus error.
  The loader's and the kernel's "stop all DMA" now skip them on Turbo
  machines; the loader stopped with "Exception #2 ... faultaddr
  0x2000050" before that.
- **DMA controller:** a channel's buffer is reset with bit 0x00800000;
  0x00200000, the non-Turbo bit, means "set complete" there.
  `next_dma_initbuf()` picks the right one. There are no saved
  next/limit/start/stop registers, except the ethernet receive channel's
  saved limit at `0x02004050`.
- **SCSI:** with that, the ESP driver uses DMA on Turbo machines too (it
  was PIO only). 20 MB written, caches dropped, read back: same checksum.
- **Ethernet** (an AT&T 7213 in place of the MB8795, after NetBSD and what
  Previous emulates; `mb8795.c`):
  - the receiver has an enable bit (0x80) and its own match modes (0x02
    own address and broadcast, 0x01 everything; no multicast filter, so
    multicast takes everything);
  - a frame goes out when the transmit mode's start bit (0x80) is set,
    with no end-of-packet flag or "+15" in the DMA limit, and the mode
    goes back afterwards;
  - transmit mode bit 0x04 selects twisted pair; the driver tries it and
    falls back to thin wire if the control register reports no
    twisted-pair link (`BADTPE`);
  - the saved limit is read from `0x02004050`;
  - the receiver switches itself off when a frame arrives with the
    receive DMA channel stopped, so restarting the channel also rewrites
    the receive mode.
- **Ethernet receive race** (all machines): when the other buffer filled
  while the interrupt handler was still queueing the one just emptied,
  the channel stopped, and the handler's "clear complete" hid that frame's
  interrupt: receive stopped for good (on the Turbo after about 1.5 MB of
  a download). The handler now checks the channel after queueing; if it
  stopped, it takes the frame in the other buffer and restarts.
- **Tested:** Debian netbooted and booted from disk (`BOOT=disk NET=0`),
  128 MB (121 MB free for Linux), the display and keyboard (login on the
  screen), reboot, ping, a 20 MB download with the right checksum in
  76 s (about 270 KB/s, against 690 KB/s on the non-Turbo cube: about one
  frame in 1,700 is missed because both receive buffers filled before the
  interrupt was handled, and TCP retransmits).

**68030** (the original NeXT Computer):

- **ROM globals:** the 1.0 ROM's monitor globals are 804 bytes long and
  end at the top of memory, before the machine type and board revision
  (offsets 936, 937): reading them bus errors. The loader now detects the
  CPU (the 68040's CACR has an instruction cache enable bit in bit 15)
  and on a 68030 takes the machine to be the NeXT Computer.
- **Memory mapping:** the loader took the ROM's 8 KB off the top of the
  last memory chunk. On a 68030, `map_node()` (`arch/m68k/mm/motorola.c`)
  maps memory in 256 KB steps and counts the size down unsigned, so a
  size that isn't a multiple of 256 KB wraps around and goes on mapping
  virtual = physical - 0x04000000 over everything above, including the
  device space at `0xf0000000`. The first console write after
  `paging_init()` then bus errored at `0xf4018001`. The loader now passes
  whole banks and `config_next()` reserves the ROM's 8 KB with
  `memblock_reserve()`. (`map_node()` could round down itself; other
  platforms pass whole megabytes.)
- **Tested** with `init=/bin/bash` on the Debian disk: Debian's programs
  run (68882 floating point included), 20 MB written, caches dropped and
  read back with the same checksum, ping, a 20 MB download with the right
  checksum in 159 s (about 125 KB/s; 325 frames missed, see above), the
  reboot path (kernel restart, ROM, netboot again) and booting from disk
  with the cable out.
- **Full Debian boot: not practical.** The emulated 68030 is about a third
  as fast as the 68040 (3.55 against 9.68 BogoMIPS), and systemd never
  settles: services hit their start timeouts and are restarted, systemd
  and udev used 19 and 16 minutes of CPU, and there was still no serial
  login after 88 minutes of guest time (the screen's getty did come up
  once). A lighter init (sysvinit) or longer timeouts would be needed.
- **Open:** in the first full boot, `systemctl` stayed in D state waiting
  for a free disk request tag, with no SCSI timeout or error logged. A
  second boot, sampled once a minute for 88 minutes of guest time, never
  had a request in flight for long. Not reproduced since.
- Not tried: `turbo-color`, `cube-turbo`.

### 15. Polish in the emulator (Part 2, step 10.5)

- **The run script's machine settings.** Previous reads `nSCSI` and `nRTC`
  as booleans (`TRUE`/`FALSE`) and ignores anything else. Step 10's
  `run-previous.sh` wrote `0` and `1`, so every run since had Previous's
  defaults, which are the 68030's: the NCR53C90 on every machine and the
  MC68HC68T1 clock on the Turbos. Fixed:
  - the 68040 machines have the NCR53C90A again;
  - the Turbos have the MCS1850, whose kernel code (a seconds counter) had
    never run. Setting the clock, reading it, letting it run and rolling
    over into 2100 all work, tested with the RTC ioctls.
- **Turbo Color and Turbo cube.** Both boot Debian to a login, netbooted
  and from disk with the cable out:
  - the Turbo Color's 12-bit display is checked with `drmtest`;
  - downloads are correct;
  - `/proc/hardware` now names the Turbo's AT&T 7213 and the 68030's
    NCR53C90.
- **Ethernet.**
  - When both receive buffers fill before the interrupt is serviced, the
    DMA channel keeps only the second frame's end, and the earlier frame
    used to be dropped. The driver now takes it, with its length from its
    IPv4, IPv6 or ARP header; only other kinds still count as missed.
  - The frames still lost after that were dropped by Previous while the
    channel was stopped. The receive interrupt had been held off for over
    a millisecond by the page allocator, which moves free pages between
    pageblocks with interrupts off. With 256 KB pageblocks
    (`PAGE_BLOCK_MAX_ORDER=6`, down from 4 MB), drops fell from about 20 per
    20 MB to between 0 and 2.
  - Previous delivered a received frame every 500 µs, 2.4 times as fast
    as a real 10 Mbit/s wire. It now spaces them at wire speed
    (`previous/patches/0004-ethernet-wire-speed.patch`).
  - The slow Turbo downloads of step 10 (270 KB/s) were a measurement
    artifact. Under fast-forward, an idle guest's clock races ahead while
    Previous's network runs on host time. In real time (`FAST=0`) a 20 MB
    download takes 59 s on the cube (340 KB/s), limited by the CPU (most of
    it `sed`).
- **Disk read-ahead.** A rotational disk that reports no optimal transfer
  size gets twice its largest transfer as read-ahead, which here was 8 MB,
  since the ESP allowed 0xffff sectors.
  - On 32 MB that pushed programs out of memory at every page fault:
    276,000 file pages were read back in while booting, and the
    NeXTstation took from 17 minutes to hours to boot.
  - `next_esp` now limits commands to 64 KB, which is more than its DMA
    moves at a time anyway, so read-ahead is the usual 128 KB.
  - The 32 MB NeXTstation now boots in 7 minutes like the cube, with 9,383
    refaults. A memory test of 48 MB, with 104 MB going through swap,
    passes.
- **Kernel configuration.** `MEMCG` is off, which makes the boot 6% faster
  (7:30 to 7:03 in real time). `PAGE_BLOCK_MAX_ORDER=6`.
- **The Debian image** (`debian-root/`):
  - systemd's start and device timeouts are 30 minutes, since udev takes
    about 16 minutes on the 68030;
  - `next-early-swap.service` turns swap on before udev;
  - udev runs at most 2 workers. It otherwise runs at least 10 at once,
    however little memory there is.
- **68030:** Debian boots fully under systemd, from disk with the cable out,
  to a serial login with no failed units. It takes 21 minutes of emulated
  time, about 3 minutes in wall time at `FAST=8`. In step 10, systemd's
  90-second timeouts killed the slow services, and the 8 MB read-ahead
  slowed everything. `login`'s own 300-second limit can still run out
  while the boot is busy, so log in once it has settled.
- **Kernel package:** `out/disk.img` has kernel #74, installed with
  `dpkg -i`, whose hook wrote it to the boot partition.
- **Not reproduced:** the D-state wait from step 10.

### 16. NeXTdimension (Part 2, step 10.6)

The RAMDAC setup and the ROM's boot handshake were first read from NeXT's
sources for the board; step 17 re-sourced both from Brooktree's data sheet,
`tgafb` and experiment in Previous, which emulates the board. `ND=1` in `run-previous.sh` puts
one in slot 2 of a cube and shows its screen in the main window and in
screenshots.

- **Detection** (`arch/m68k/next/config.c`). On cubes, the kernel reads
  the NBIC ID at the end of each slot's slot space, catching the bus error
  of an empty slot with `hwreg_present()`. For ID `0xc0000001` it registers
  `next-dimension` with the board's video memory, memory controller,
  RAMDAC and the start of its DRAM.
- **DRM driver** (`drivers/gpu/drm/tiny/nextdimension.c`).
  - 1120×832 in 32 bits, from 4 MB of video memory 1152 pixels wide. A
    pixel is a big-endian word of red, green, blue and an unused byte:
    `XBGR8888` in DRM's terms. XRGB8888 in either byte order is
    converted.
  - The Bt463 RAMDAC is set up for 24-bit true color through a linear
    palette (the register values are in `docs/hardware.md`).
  - The memory controller unblanks the screen. Its registers are
    big-endian, while `writel()` is little-endian on m68k.
- **Acceleration.** The console is drawn by the board's i860.
  - The program is `nd-firmware/ndfw.s`: 192 words of i860 assembly, since
    GCC dropped the i860 in 2005. It is assembled by binutils 2.30, the
    last release with the i860 (`scripts/build-i860-binutils.sh`), into
    `nextdimension_fw.h` (`nd-firmware/build.sh`).
  - At probe the driver resets the i860 into its ROM and loads the
    program. It stores each instruction word at its address XOR 4, because
    the i860 fetches instructions little-endian. It then interrupts the
    i860, upon which the ROM jumps to the start of DRAM.
  - The program takes fill, copy and glyph commands from a 64 KB ring in
    DRAM. Copies and fills use 128-bit loads and stores when aligned,
    which full-width scrolling always is.
  - The fbdev emulation then draws straight into the video memory through
    the i860. XOR fills, colour images and `read`/`write` wait for the i860
    and use the CPU.
  - When a DRM client gives the screen back, the console is redrawn
    (`fb_restore`, then `fb_set_var_from_user()`). If the i860 takes no
    command for 10 seconds, it's stopped and the CPU draws.
- **Previous** (`previous/patches/`):
  - Previous runs the i860 in a thread of its own. On the Apple Silicon
    host, it could see the ring's head index before the commands the
    index announced, and then misread the ring. The board's DRAM now has
    ordered word accesses (acquire loads and release stores in
    `nd_mem.cpp`).
  - The screenshot is taken from whichever slot the window shows.
- **Results** (2000 lines on the console at `FAST=8`):
  - 84 s without acceleration, 54 s with it;
  - text, colours, `drmtest` and the return to the console all check out
    on screenshots;
  - booting from disk with the cable out works;
  - a cube without the board is unaffected;
  - a NeXTcube Turbo (33 MHz, 128 MB) with the board at its largest, 4 ×
    16 MB (`ND_BANK=16`), boots Debian from disk at `FAST=0` to a login
    on the board's screen in 270 s (2026-11-11).
- **Limits:**
  - while the ring is full, the CPU waits (the console can't sleep);
  - scrolling is bound by how fast Previous emulates the i860: about 27 ms
    for a full-screen copy;
  - DRM clients other than the console still copy with the CPU;
  - one board (slot 2) has been tested, and the ROM handshake has never
    run on real hardware.

### 17. Licensing and provenance

What each reference's license means for this work, and where the facts
taken from NeXT's sources now come from.

- **Our code** is GPL-2.0 throughout: `LICENSE` at the top of this tree,
  SPDX tags in the loader, most tests and every kernel file (the scripts,
  `ndfw.s` and the config files have none yet). Comparing every line of 30 characters or more in the
  loader, the firmware, the scripts, the tests and the kernel's NeXT files
  against NetBSD's next68k and m68k code and NeXT's NeXTdimension tree
  found one shared line, a register address (`SCR2_RTDATA`). The keyboard
  map is a Linux scancode-to-`KEY_*` table, not NetBSD's wskbd map.
- **NetBSD next68k** is BSD-licensed and was used as documentation only.
  Rolf Grossmann's `stand/boot/*` and Matt DeBergalis's `nextkbd.c` and
  `nextdisplay.c` carry the 4-clause advertising clause, which is
  incompatible with the GPL: never copy from them. The NetBSD Foundation's
  and Darrin Jewell's files are 2-clause.
- **NeXT's NeXTdimension sources** (github.com/johnsonjh/NeXTDimension)
  have no license; 57 files are marked "CONFIDENTIAL … unpublished work.
  All Rights Reserved" by NeXT, now Apple. No text was copied, but the
  RAMDAC values and the ROM handshake were first learned there, which
  matters for upstream review. Now:
  - the RAMDAC values are explained by Brooktree's Bt463 data sheet (1993
    Graphics and Imaging Product Databook) and match `tgafb`'s setup of
    the same chip except for the cursor, sync and pedestal. The data
    sheet showed the old comment was wrong: command register 0 = `0x40`
    is 4:1 multiplexing, not 1:1, as the pixel clock requires (1:1 stops
    at 66 MHz). Sync on green (`0x203` = `0x80`) has no public source yet:
    confirm it on a real board and its monitor;
  - the ROM handshake is cited as found by experiment in Previous, which
    runs the board's ROM image; Previous's `nd_devs.cpp` names the CSR0
    bits;
  - "uncached" is no longer claimed: Previous doesn't emulate the i860's
    caches, so it can't be confirmed (paging off can, since Previous
    emulates paging).
  - `../NeXTDimension` stays a local reference only: nothing submitted
    upstream should cite it.
- **Previous** is GPL-2 (`../trunk/gpl.txt`); the patches in
  `previous/patches/` are under the same license. The NeXT ROMs in its tree are Apple's and are
  not redistributed here.
- **Debian, BusyBox, i860 binutils** are only downloaded into `out/`. A
  published `out/disk.img` would carry the GPL's source obligations for
  its packages.
- **Tested:** none of this changes code, only comments and documentation
  (the kernel's `nextdimension.c` comments included).

### 18. NeXTdimension in `/proc/hardware` and fastfetch

- **Kernel** (`arch/m68k/next/config.c`): `next_slots_init()` remembers
  each slot's NBIC ID, and for a NeXTdimension sizes its DRAM:
  `next_nd_bank_mb()` writes a mark every 4 MB of each bank's 16 MB, the
  first last, counts the marks that survive (a 4 MB bank repeats, an empty
  one keeps nothing) and puts the old contents back. `/proc/hardware` gets
  a line per occupied slot, e.g. `Slot 2: NeXTdimension: i860XR stepping
  6 at 33 MHz, 64 MB memory, 4 MB video memory, 1120x832 32-bit color
  display`. The boot message became `NeXT: NeXTdimension in slot 2, 64 MB`.
- **What's detected:** the board and its slot (NBIC ID), its memory (the
  probe) and the processor: the firmware (`nd-firmware/ndfw.s`) stores the
  i860's extended processor status register at shared `+12` before READY,
  and the driver hands it to `next_nd_set_epsr()` in `config.c`, which
  decodes the type (bits 7-0: 1 is the XR, 2 the XP) and stepping (bits
  12-8; Intel's i860 manuals; Previous reports `0x00040601`, an XR at
  stepping 6). Until the driver has run the i860 the line says just
  `i860`. The 33 MHz clock, the 4 MB of video memory and the display mode
  are the same on every board and are nominal, not detected.
- **Debian:** `debian-root/etc/xdg/fastfetch/config.jsonc` adds a second
  Display line for the board and a NeXTdimension line (`Intel i860XR
  (stepping 6) @ 33 MHz, 64 MB + 4 MB VRAM (slot 2)`); both are empty, so
  hidden, without a board.
- **Tested** on a NeXTcube Turbo with a 64 MB board (`ND_BANK=16`, kernels
  #81 and #83 installed with `dpkg -i`): `/proc/hardware` and fastfetch
  show the board, with `i860XR stepping 6` from the EPSR (#83); the i860
  still runs the console after a fresh start.
- **Found:** after `systemctl reboot` the i860 didn't start (the driver
  timed out after about 100 s and drew with the CPU). Only the 68040 is
  reset then; the i860 is still in our firmware from the last boot. The
  memory probe can't be the cause (the i860 starts after a fresh start
  with it, and the firmware never touches the marks), so this most likely
  predates step 18, but it wasn't checked with an older kernel. Not yet
  investigated.

### 19. X and WindowMaker

- **Installing:** `scripts/install-packages.sh` installs packages into the
  existing `out/disk.img` on the host, with apt under qemu-user in Docker
  (the way `build-debian.sh` does for new images), keeping the rest of the
  disk. It starts no services (`policy-rc.d`) and refuses kernel packages,
  whose hook would write the container's `/dev/sda3`. X, xdm, WindowMaker,
  xterm, the core fonts and the X utilities came to 140 packages
  (`--no-install-recommends`), installed in 3 minutes 15 seconds, with no
  upgrades; the root file system went from 506 to 670 MB. They're also in
  `debian-packages` now. `out/disk.img.pre-windowmaker` (an APFS clone) is
  the image before.
- **X** uses the modesetting driver on `/dev/dri/card0`, the
  NeXTdimension's when there is one (it registers first). Colours are
  right since both drivers set `quirk_addfb_prefer_host_byte_order`.
  `debian-root/etc/X11/xorg.conf.d/20-next.conf`:
  - `AccelMethod none`: otherwise glamor draws through Mesa's software
    OpenGL (softpipe), which took 70 s just to start, long enough for xdm
    to give up ("Hung in XOpenDisplay"); without it X starts in about 12 s;
  - `AutoAddGPU false`: otherwise the built-in display is added as a second
    GPU, which X spent another minute setting up.
- **xdm** runs X on vt7 and starts `x-window-manager`, which is WindowMaker.
  The greeter's first start took about 4 minutes while fontconfig built its
  cache (`/var/cache/fontconfig`); later ones don't.
- **Tested** on the NeXTcube Turbo with a 64 MB NeXTdimension at `FAST=0`:
  the greeter on the board's screen, a login as root typed through
  `scripts/input.sh`, WindowMaker's desktop and dock; 37 of 121 MB in use.
  The config was installed while xdm was running and xdm restarted (an
  old xdm still held `/var/run/xdm.pid`, so the first restart failed); a
  boot straight into the greeter with it in place hasn't been timed yet.
- **xterm font:** JetBrains Mono Nerd Font (v3.5.1, the "Mono" variant,
  whose icons are one cell wide) in `/usr/local/share/fonts`, installed by
  hand (README.md), and `debian-root/etc/X11/Xresources/xterm-next`, which
  Debian's Xsession merges at login. The locale is C, so xterm's `locale`
  resource (default `medium`) put it in Latin-1 and `utf8: always` alone
  didn't help: `locale: false` does. Loaded into a running session with
  `xrdb -merge`; tested by printing Nerd Font icons in a new xterm.
- **Dockapps** wmoiia and wmaapl from `../powerbook-debian/tools`, built on
  the host by `scripts/build-dockapps.sh` (4 minutes the first time, with
  the m68k chroot) with no warnings. Their libraries (`libdockapp3`,
  `libcjson1`, `libcurl4t64`, 11 packages with dependencies) took 10
  minutes with apt on the running NeXT. Both ask for `JetBrainsMonoNL Nerd
  Font Mono`; without it fontconfig gave them DejaVu Sans Mono and wmaapl's
  Apple logo was a box. Tested at `FAST=0`: the quote fetched over HTTPS
  from Yahoo Finance with its sparkline, and the cat. They were started by
  hand and aren't docked yet, so they won't come back after a reboot.
- **Not tried:** the built-in displays (2-bit grayscale needs X in a
  format the mono driver converts: XRGB8888 is offered), the 25 MHz
  machines, the 68030.

### 20. NeXTdimension: warm reboot, X drawn by the i860, a faster i860

- **Warm reboot.** The i860 didn't start after `systemctl reboot`, and
  sometimes not after a cold start either. Traced in Previous (a
  temporary log of CSR0 writes, the i860's DRAM writes and its jumps):
  - after the driver's reset, the ROM tests the start of DRAM (patterns
    such as `db6db6db`) and writes CSR0 several times, setting the i860's
    interrupt enable (bit 2) last, then waits for the interrupt;
  - the driver loaded the program and set `INT860` right away: the ROM's
    test could overwrite the program, and its next CSR0 write cleared
    `INT860`, so it waited for an interrupt that had come and gone. A
    fresh start of Previous only worked because the ROM was usually ready
    by the time the driver got there;
  - the reset write also cleared CSR0's `CS8` bit (bit 1), the i860's pin
    for booting from its 8-bit ROM, which Previous ignores but a real
    board wouldn't;
  - the driver now writes `CS8 | RESET`, waits for the interrupt enable,
    then loads the program and interrupts the i860 (`readx_poll_timeout`).
    The ROM clears CSR0 bit 12, which Previous calls `i860_CACHE_EN`,
    before it jumps;
  - the timeout took 100 s instead of 10: with `HZ=100` and no
    high-resolution timers, each `usleep_range(1000, 2000)` slept a whole
    10 ms tick. `readx_poll_timeout` counts real time.
  - Tested: cold boots at `FAST=0` and `FAST=8`, and three warm reboots in
    a row with boards in slots 2 and 4: all 8 starts logged `i860
    console`, in about 1 s.
- **Console scrolling.** fbcon only scrolls with copies when imageblit
  isn't accelerated (`fast_copyarea && !fast_imageblit` in
  `updatescrollmode()`), and the driver said it was, so every scroll had
  redrawn each changed character from the CPU. Without
  `FBINFO_HWACCEL_IMAGEBLIT` (the i860 still draws the glyphs), fbcon
  copies on the board. 500 short lines took 10.6 s at `FAST=0` before,
  6.1 s after (with `I860=max`). What's left is fbcon walking every cell
  on the 68040 (Open issues).
- **Firmware** (`nd-firmware/ndfw.s`, 452 words):
  - fills and copies of whole quads go four at a time, four loads before
    the four stores, so overlapping copies stay right in both directions;
  - commands for X, with the i860's addresses and each surface's pitch:
    `FILLP`, `COPYP` and `PRESENT` (X's 0xXXRRGGBB to the screen's
    0xRRGGBBXX, a byte shift per pixel), and for Render's text `FILL8`,
    `ADD8` (bytes, saturating) and `OVERMASK` (a premultiplied color over
    32-bit pixels through an 8-bit mask);
  - the i860 has no integer multiply, so the program builds a 64 KB table
    of a·b/255 at DRAM offset 0x20000 before it's READY, rounding down:
    (x + 1 + x/256)/256 is exact for every product, and rounding down
    keeps Over's sums within 255 for premultiplied colors (both checked
    over all values in Python).
- **Kernel:**
  - the DRAM resource is now the board's whole DRAM space (4 × 16 MB);
    the driver maps only its first 128 KB itself;
  - `config.c` hands the driver each bank's size as platform data
    (`include/linux/platform_data/nextdimension.h`). The driver picks the
    largest piece of DRAM in one run, past the first MB (the program's),
    for X: banks follow each other only from a full 16 MB one, so with
    4 × 4 MB it's bank 1. It writes that piece at shared `+16`/`+20`
    (`ARENA`, `ARENA_SIZE`) and makes the DRAM fbdev's MMIO region;
  - the console reads `HEAD` back from DRAM before each command, so it
    carries on where X left the ring.
- **X driver** (`xorg-nextdimension/nextdimension_drv.c`, built by
  `scripts/build-xdriver.sh` in an m68k chroot with `xserver-xorg-dev`):
  - Render has formats only for ARGB, ABGR and BGRA orders
    (`PictureCreateDefaultFormats`), not the board's RGBX, so X can't draw
    in the video memory without losing Render, and every Xft program with
    it. X's framebuffer is in the board's DRAM instead, in X's XRGB; the
    shadow layer collects the damage and queues `PRESENT` for it;
  - EXA (classic, offscreen pixmaps in the rest of the arena: 60 MB with a
    64 MB board): solid fills at 32 and 8 bits per pixel (`GXcopy`,
    `GXclear`, `GXset`), copies, and Render's two steps for text: glyphs
    added into an 8-bit mask, and the text's color put over the window
    through it; `UploadToScreen` puts new glyphs in EXA's cache;
  - X writes the ring through the MMIO mapping, waits for `TAIL` when EXA
    needs the CPU, leaves the ring idle at a VT switch and shows all of its
    framebuffer again when it's back;
  - without the program running or with too little DRAM, the framebuffer
    is in system memory and the CPU converts the changes;
  - `20-next.conf` picks it by the DRM driver's name (OutputClass
    `MatchDriver "nextdimension"`), with modesetting next. An OutputClass
    without a `Driver` line puts a NULL into X's list of drivers, which
    ends it: X then failed instead of falling back to modesetting.
- **Previous** (`0010-i860-speed`): `PREVIOUS_I860_SPEED=N` (`I860=N` in
  `run-previous.sh`) multiplies the i860's budget of 33 million cycles a
  second of emulated time; `max` removes it. `PREVIOUS_I860_STATS=1`
  prints the rate: about 45 million cycles a second on this Mac idling and
  55 to 65 million busy, so `max` is about twice a real i860. Tried and
  reverted for lack of a measurable gain: a direct path into DRAM for the
  i860's loads and stores (only the ring's first 64 KB needs ND_RAM's
  ordered accesses) and checking messages every 64 cycles instead of 16;
  at `max`, X's tests are bound by the 68040, not the i860.
- **More boards:** `ND_SLOTS="2 4"` in `run-previous.sh` (Previous's
  `bEnabled1`, `bEnabled2`). Two boards: both found, both i860s running
  their consoles, `/proc/hardware` lists both; X uses the first, with 4 ×
  4 MB banks its framebuffer in bank 1 and 456 KB for pixmaps.
- **Results** (`tests/xbench.c`, ms per operation, `FAST=0`, NeXTcube
  Turbo, 64 MB board):

  | | modesetting | i860, `I860=1` | i860, `I860=max` |
  |---|---|---|---|
  | fill 400x300 | 829 | 6.9 | 3.5 |
  | scroll 800x584 by 16 | 545 | 45 | 23 |
  | PutImage 256x256 | 175 | 116 | 115 |
  | core text, 48 characters | 7.9 | 4.1 | 4.1 |
  | Xft text, 48 characters | 25 | 9.2 | 8.0 |
  | move a 400x300 window | 1224 | 32 | 33 |

  Before the Render commands, Xft text took 43 ms with the i860 driver:
  EXA's fallbacks read the board's uncached memory.
- **Tested** on screenshots: xdm's greeter, WindowMaker, an xterm with
  fastfetch, Xft text in eight colors, the console after X and X after the
  console, and X falling back to modesetting without the driver. Kernel
  #88 installed on the disk with `dpkg -i` boots from it (`BOOT=disk`).

### 21. A 68060 NeXT

NeXT never made one; Previous's CPU core (WinUAE's) has a 68060, and
`CPU=68060` in `run-previous.sh` now puts it in a Turbo
(`0011-m68060`). What it took, in the order the boot hit it:

- **Previous didn't build the 68060 core** (WinUAE's number 33, with its
  MMU): it stopped with "no CPU emulation cores available". gencpu now
  generates it and the CPU table lists it. Its run loop lacked Previous's
  `run_other_MPUs()`, so no emulated time passed: the machine looked hung
  and `screenshot.sh` got nothing.
- **The ROM keeps data in MSP and ISP**, from its first instructions;
  the 68060 has neither, and its illegal-instruction trap came before any
  vector table: a double fault. This 68060 still reaches them with MOVEC
  (SR's M bit still works in WinUAE's 68060).
- **The ROM's bus error handler** pops the frame itself, by a table of
  frame formats, to recover from its probes; the 68060's access fault frame
  (format 4) is "bogus" to it and the probe stopped at the monitor prompt.
  `rom.c` points format 4 at a 4-instruction stub in the zeros at the end
  of the ROM (pop 8 bytes more, then as the 68040's format 7). That broke
  the ROM's CRC-32 (over offset `0x1e` on, stored at `0x1a`), which made
  it blink the LED once per round, so the patch corrects the CRC too.
  Found by printing each exception's vector and PC, then the PC every few
  million instructions: the CPU was in the LED loop. The table is found by
  its contents, which ROM 2.5 doesn't have: only the Turbos boot.
- **The ROM's FPU test uses FScc**, which the 68060 leaves to software
  (an F-line trap): this 68060's FPU executes everything the 68040's did.
  The integer instructions it lacks still trap (vector 61); the kernel's
  060 package emulates them, 284 times on the way to a login.
- **Speed:** Previous divides the 68040's cycle counts by 3 (calibrated
  with NXbench) in gencpu's `adjust_cycles`, which had no 68060 case: it
  ran at 3.76 BogoMIPS against the 68040's 12.87, slow enough that
  `login` timed out. The 68060 now counts half the 68040's cycles (about
  twice the work per clock, as Motorola's figures have it), DBcc kept at
  the 68040's for the ROM's delay loops: 32.56 BogoMIPS.
- **Loader:** `cpu_is_060()` sets the 68060's branch cache enable (CACR
  bit 23, 0 on a 68040) and reads it back; the bootinfo then says 68060
  for CPU, FPU and MMU. The 68060 is otherwise a 68040 to the loader.
- **Kernel:** `next_defconfig` adds `M68060` (with the 060 package); the
  NeXT code's 68040 checks (the SCC and devices behind the BMAP, the I/O
  mapping in `head.S`, the reboot path) become 68040-or-68060.
- **`patches.py refresh`** read `diff` in text mode, which turned the CRLF
  lines of `i860.cpp` into LF: `0010` as pushed didn't apply to a fresh
  tree. It now keeps the bytes; `0010` is repaired, and the whole series
  applies to pristine r1864 again.
- **Tested:** `MACHINE=cube-turbo CPU=68060 BOOT=disk`, kernel #93 written
  to `out/disk.img`'s boot partition with `nextboot.py` (no `dpkg`, so the
  Debian package database still names the old kernel): the loader reports
  a 68060, the kernel enables its errata I14 workaround, Debian boots to a
  login in 78 s at `FAST=8`, `/proc/cpuinfo` shows a 68060 CPU, MMU and
  FPU, and fastfetch on `tty1` shows "Motorola 68060 @ 33 MHz".

### 22. A Debian installer for the NeXT

`scripts/build-installer.sh` builds debian-installer for the NeXT into
`out/installer/`: a netboot image, a disk image that boots it, the parts,
a README for whoever gets it (`installer/README.txt`), a manifest and a
tarball of it all. By default it fetches the kernel and this tree from
GitHub as pushed (shallow fetches into bare repositories, so the kernel's
case-only file names don't matter on the Mac), so it can be rerun from
nothing but the network; `FROM=local` builds `../linux` and this
checkout as they are.

- **Assembled, not built:** `installer/mkinitrd.py` takes Debian Ports'
  current udebs (`installer/packages`: debian-installer's netboot lists
  plus everything a netboot install normally downloads later), checks
  InRelease with the ports keyring (`sqv`) and every file's SHA-256,
  unpacks them with `dpkg --root` and merges `/usr` as d-i's build does,
  and adds libgcc_s and libatomic (no udebs) from the archive. A check
  that every ELF file finds its libraries (with RPATH) caught the first
  attempts' gaps. With everything in the initrd and
  `anna/standard_modules` off, the installer downloads no components, so
  it can't get out of step with the archive mid-install.
- **Two NeXT components** (`installer/udebs/`), since parted has no NeXT
  labels and Debian's kernels don't support the NeXT:
  `next-partitioner` (menu 4200, in partman's place: provides
  `created-fstab`, `mounted-partitions`, ...) labels a whole disk with
  `nextlabel` (`installer/nextlabel.c`, `mkdisk.py`'s layout in C): root,
  swap, a 32 MB boot partition and the loader in the boot blocks; makes
  ext4 and swap, turns swap on at once and writes fstab. `next-installer`
  (menu 7400, `bootable-system`) writes `/etc/kernel/cmdline` and installs
  our kernel package, whose `zz-next-boot` hook fills the boot partition;
  its post-base-installer hook applies what `build-debian.sh` does
  (`debian-root/` files, SHA-512 passwords, login timeout, early swap,
  networkd). main-menu orders steps by dependencies before menu numbers:
  with the partitioner depending on `next-installer` (for shared files),
  partitioning came after the base system, which then had no `/target`.
- **Memory:** every NeXT is in d-i's low memory mode (under 120 MB on
  m68k). The first initrd, 28 MB unpacked, overflowed the kernel's rootfs
  tmpfs (half of 64 MB): "Initramfs unpacking failed: write error".
  Dropping the templates' translations (7 MB, as d-i's `DROP_LANG` does)
  and keyboard selection (console-setup and its 4 MB xkb database; the
  NeXT keyboard driver feeds the kernel's US keymap) brought it to 19 MB.
  xz took 255 emulated seconds to decompress on the 68040 (and failed
  with "junk within compressed archive" with a second archive appended);
  gzip takes 49, for 2 MB more.
- **wget:** busybox-udeb has no wget applet, so the mirror check failed;
  wget-udeb would add 6 MB of OpenSSL. The regular busybox package's
  binary, as `/usr/bin/wget`, does: d-i's fetch-url knows busybox's wget.
- **Network on the new system:** ifupdown's dhcpcd dies at once with
  "Bad system call" (its seccomp filter) on m68k, so `preseed.cfg` has
  netcfg write only the loopback, and the new system uses networkd, as
  the image does.
- **`zz-next-boot`** now writes the boot partition of the disk holding
  `/` first: started from its own disk, the installer's is the first disk
  with a boot partition.
- **Consoles:** with a `/preseed.cfg` in the initrd, rootskel's
  `reopen-console` runs the installer on the kernel's preferred console
  only, and with `console=ttyPZ0,9600 console=tty0` that was the serial
  port: the screen stayed on the kernel's messages. The defaults are now
  loaded by `next-partitioner`'s `S29next-preseed` from
  `/usr/lib/next-installer/preseed.cfg`, so the installer runs on the
  screen and the serial port both; the low memory notice, shown before
  that on the preferred console alone, is preseeded away. Checked on the
  screen: the language question, answered with the NeXT keyboard.
- **Disk names:** the kernel names SCSI disks in ID order; root= and
  fstab name the target as it will be named once the installer's disk
  (its NeXT label is named "Debian installer") is gone.
- **Tested:** `scripts/test-installer.sh` (every question answered by
  `installer/test-preseed.cfg`, the installer on the serial console) on
  the 64 MB NeXTcube at `FAST=8`, onto a blank 2 GB disk: netbooted, the
  install took 146 minutes (most of it debootstrap unpacking and
  configuring on the 68040, and apt's first update), powered off by
  itself, and the disk then booted on its own to a login: 148 packages,
  386 MB used, swap on, SHA-512 passwords, fastfetch showing the NeXTcube.
  That run found the dhcpcd failure. Then `MEDIA=disk` (142 minutes)
  started the installer from `installer.img` at SCSI ID 0, its kernel and
  10 MB initrd loaded from the boot partition (the first test of an initrd
  from disk), installing to the disk at ID 1, which booted alone as sda.
  Last, with the defaults loaded by `S29next-preseed`, netbooted again
  (156 minutes): the new system boots to `running` with no failed units,
  eth0 up through networkd, swap on, 385 MB used.
- **ROM:** `b sd(1,0,0)` at the ROM monitor boots the installer's disk at
  SCSI ID 1, as `installer/README.txt` says (`run-previous.sh BOOT=rom`
  and `input.sh`).
- **`FROM=github`:** fetched both repositories and built the kernel
  package from `next68k-linux`, then stopped at `installer/`, which isn't
  on GitHub until this step is pushed.
- **Not tested:** real hardware; a whole install driven from the screen
  (only its first questions); machines other than the 64 MB NeXTcube.

### 23. Performance

`docs/performance-audit.md` measured where a boot, everyday use and an
install go on the emulated NeXTcube (`FAST=0`) and listed 26 findings;
three agents then fixed what was known and profiled the rest, each with
its own Previous (`RUN=`, below). Full write-ups: `out/perf-results/`
(`image.md`, `kernel.md`, `installer.md`); raw data `out/perf/`. Nothing
is committed yet.

- **Running several Previous at once:** `RUN=out/NAME` gives a Previous
  its own serial ports, logs, PID, input FIFO and settings; every script
  that talks to Previous takes it. `update-disk.sh` now refuses only while
  `out/disk.img` itself is open.
- **The image** (`debian-root/`, `build-debian.sh`), measured on
  `out/disk.img` against a boot of the image as audited (kept read-only as
  `out/disk-baseline.img`):
  - Serial `login:` 397 → 290 s; unit loading 57 → 34 s; udevd's CPU
    4 min 27 s → 38 s; disk read during boot 254 → 71 MB; journal 167 →
    8 MB (capped at 16 MB, still on disk).
  - 42 units and 6 generators masked (links to `/dev/null`), the apt,
    dpkg-db-backup, e2scrub and fstrim timers masked; networkd no longer
    starts hostnamed at each lease (`UseHostname=no`).
  - Coldplug triggers about 20 devices (the serial ports first, then
    block, net, input, drm, graphics, rtc) instead of about 250, mostly
    virtual consoles; 29 udev rule files masked; the 14 MB `hwdb.bin`
    removed and kept out by a dpkg exclude. udevd itself was fine: about
    half a second per event, 250 events, at boot under full load.
  - xdm starts after the gettys and `multi-user.target`; the graphical
    login still comes up by itself (logged in with the emulated keyboard,
    WindowMaker, mouse).
  - Login 61 → 11–15 s: pam_unix's `unix_chkpwd` hashed the password
    twice at 28 s each, once for an empty one because of `nullok`.
    `nullok` is gone and SHA-512 uses 1000 rounds (13.9 → 3 s of CPU).
    Found by watching `ps` from the second serial port; the SysRq sampler
    pointed only at libpam.
  - systemd's `/etc/profile.d` OSC hook removed (tmpfiles, so it stays
    removed after upgrades).
- **The kernel** (`../linux`), measured with `out/perf/pbench*.c` and
  boots of clones of a prepared image, two baseline boots agreeing to
  0.1 s: `Startup finished` 408 → 354 s (384 s at `-Os`); serial
  `login:` 348 → 288 s; anonymous page fault 447 → 278 µs; pipe round
  trip 1142 → 815 µs; `vfork` and exec 95 → 75 ms; uncached 16 MB read
  15.6 → 12.7 s. The kernel is 1.1 MB bigger and leaves 1 MB less memory
  available (at `-Os` it was 300 KB smaller than before).
  - `-O2` instead of `-Os` (the defconfig no longer sets
    `CC_OPTIMIZE_FOR_SIZE`): 8% off `Startup finished` and 4–24% off
    the kernel paths on its own, for 1.35 MB of memory. GCC 14 at `-O2`
    miscompiles `lib/maple_tree.c`: a udev worker looped forever in
    `mas_wr_store_entry()`, and the kernel's maple tree self-test
    (`CONFIG_TEST_MAPLE_TREE`) never finishes in QEMU's m68k virt
    machine (`out/perf/kernel/qmt.sh`, a minute). The cause is GCC 14's
    new `fold-mem-offsets` pass: Debian's 14.2 and kernel.org's 14.4
    fail, 13.5, 15.3 and 16.2 pass all 3,809,889 tests
    (`out/gcc/run.sh`), as does 14.2 with `-fno-fold-mem-offsets`, which
    `arch/m68k/Makefile` now adds for GCC 14 only. Debian has disabled
    the pass on m68k before (Debian bug #1107416).
  - `next_defconfig`: `INIT_STACK_ALL_ZERO`, `SLUB_DEBUG` and
    `DEBUG_MISC` off; io_uring, kyber, unused decompressors, wireless,
    HID, USB, PTP/PPS, hwmon, hw_random, the firmware loader and virtio
    off. Kept: SysRq, early printk, kallsyms, the lockup detectors (the
    soft lockup detector caught the `-O2` hang), BPF, seccomp, cgroups,
    NFS. IPv6 is still on; the image doesn't need it.
  - `copy_page`/`clear_page` use `move16` on the 68040 and 68060, chosen
    at run time, so one kernel still serves all three CPUs; `clear_page`
    was a fifth of a page fault.
  - `get_thread_area` (glibc calls it for every thread-local access,
    errno included: 5.6 million calls by the login prompt, about 7% of the
    boot's CPU) returns from the top of `system_call` unless the task is
    traced or under seccomp: 8.3 → 5.65 µs on the 68040, 2.04 µs on the
    68060.
  - `next_esp`: DMA straight to and from buffers that start on 16 bytes,
    the bounce buffer for the rest, and segments up to 64 KB instead of a
    page. On the way: m68k's `paging_init()` set `min_low_pfn` to the end
    of the kernel, so DMA mapping refused freed init memory; `next/config.c`
    now sets it as the virt machine does.
  - Profiled and left: context switches (the scheduler and its load
    tracking), fork and exit (unmapping and freeing pages); the 68040 cache
    and TLB flushes aren't hot.
  - Tested: integrity of SCSI reads and writes (md5 of every chunk of a
    random disk, direct, buffered and misaligned SG_IO, an ext4 copy and
    fsck) on the cube, cube030 and turbo; TLS with four threads and strace
    on the 68030, 68040 and 68060; full boots on the cube. The `-O2`
    kernel: full boots on the cube, cube030 and turbo with a 68060, no
    failed units and no lockups or oopses, and the maple tree self-test.
- **The installer**, timed by `test-installer.sh` itself (syslog to the
  host over UDP, `scripts/install-timeline.py`, guest CPU counters every
  30 s): every phase is CPU-bound, so guest seconds are valid even at
  `FAST=8`. 14.0 → 8.0 hours of guest time.
  - debootstrap (71% of it) went through its own `base-installer`
    script: the index as `.gz`, cut by `installer/pkgfilter.c` to the
    fields debootstrap reads (27.7 MB) and a deps-only copy (10.8 MB); the
    same 142 packages. 35,300 → 17,300 s.
  - `force-unsafe-io` and debian-root's dpkg excludes are in place before
    debootstrap (no hwdb compile: configuring the base 1,444 → 843 s; the
    unsafe I/O itself changes nothing in Previous, whose disk has no write
    latency).
  - apt-setup's source checks no longer rebuild apt's cache (2,413 →
    834 s); the kernel search looks at names only (674 → 183 s).
  - `build-installer.sh` copies all of `debian-root/` with `cp -a` (the
    masks stay links), and `40next-config` does what `build-debian.sh`
    does; `KERNEL=DIR` reuses a built kernel.
  - Tested: the final tree's installer, built by `build-installer.sh`:
    the installed disk boots to a login with no failed units, 358 MB used.
  - A prebuilt base system would save about 3½ hours more but needs 50–80
    MB hosted outside the netboot image and goes stale; not built.

### 24. A review of this tree

Seven agents each reviewed one part of this tree: the loader, the
NeXTdimension firmware and X driver, the Previous patches, the installer,
the host scripts, the image's configuration and the tests, and the
documentation. Each finding was checked against the code before it was
fixed; what was left is under Open issues. Fixed:

- **Stale PIDs.** `stop-previous.sh`, `sysrq.sh`, `nmi.sh`,
  `screenshot.sh`, `input.sh`, `serial-run.py` and `test-installer.sh`
  signalled, or typed into, whatever `previous.pid` and `ttyA` named.
  Both outlive Previous (`out/` held 34 stale `previous.pid` files), so a
  PID the system had given to another process, even the user's own
  Previous, got SIGTERM and SIGKILL. They now ask `previous-pid.sh`,
  which accepts the PID only if that process has the run's
  `serial-a.log` open. Tested with a stand-in Previous and with a `sleep`
  behind a stale PID: the `sleep` survives every script, and the
  stand-in is signalled and stopped. In Previous: every script works on
  the running emulator, and refuses one whose PID another `RUN=`'s
  `previous.pid` names. `stop-previous.sh` also no longer fails when
  Previous exits just before it is signalled.
- **`boot-wait.sh`** read the last run's PID and serial log when
  `run-previous.sh` refused to start because the disk was in use, and
  reported that old boot. It now waits for `run-previous.sh`'s own PID
  and stops waiting when Previous exits. In Previous, with the disk in
  use, it printed the refusal and failed at once.
- **Disks of 4 GB and more didn't boot.** The loader kept disk byte
  offsets in 32 bits, and the installer puts the boot partition at the
  end of the disk. The loader now addresses the partition by block.
  Tested with `disk.c` built on the host, against disks of 2 to 64 GB
  labelled by `nextlabel` and blocks of 512 to 2048 bytes: on 8 GB the
  old code read zeros where the kernel's header is. In Previous, an 8 GB
  Debian disk (`mkdisk.py`, boot partition at block 16709952) boots from
  its boot blocks on a NeXTcube to a login.
- **Initrd sizes the loader refused** when booting from disk. The ROM's
  stack is deeper then (`sp` 0x07ffef5c on a 64 MB NeXTcube, 0x0bffee88
  on a Turbo, against 0x07fff2f0 netbooting), and reaches below the 8 KB
  kept for the ROM, so the loader stopped with "ROM stack is in the way"
  for the initrds whose last page came within 4 KB of it: 164 of the 4096
  size remainders on a NeXTcube, 376 on a Turbo. It now puts the initrd
  below the stack instead. Booted in Previous from disk with a
  954368-byte initrd (a multiple of 4096, which the old loader refused):
  it went to 0x07f14000, under the stack, and the kernel unpacked it.
- **`build-disk.sh FORCE=1`** moved `out/disk.img` over `disk.img.old`
  before it checked its inputs, so a typo or a missing
  `debian-root.img` lost the backup. It checks first, and refuses while
  the disk is open.
- **`test-installer.sh`** said "Done" when the installed system panicked
  or gave no shell, and failed with a `RUN=` directory that didn't exist
  yet. With `MEDIA=disk` it installed in 82 minutes, and the installed
  disk booted to a login with no failed units; netbooting needed the
  smaller initrd below.
- **`serial-run.py`** exits 1 when a command times out (checked in
  Previous). With `--login`
  it no longer waits three timeouts for a `login:` when a kernel line
  came after the root prompt (45 minutes in `time-download.sh`).
- **`patches.py`** ran `patch` without `-f`. When the later patches
  weren't applied, `refresh` folded them into the patch it rewrote and
  said "refreshed"; on a terminal, `patch` waited for an answer to a
  question nobody saw. Tested on a copy of `../trunk`: that case now
  stops with an error, every patch still refreshes byte for byte, and
  `apply` gives the tree `../trunk` has.
- **Tests that passed on a failure.** `cascheck` counted a child killed
  by a signal as a pass. `regcheck`'s FPSP check loaded `fp0` 20 bytes
  below its operand, because the `moveml` before it moved `%sp`, so it
  never tried its six values (seen in the built binary); its `uname`
  wrote 390 bytes into a 256-byte buffer. `forkabrt` didn't look at how
  its children ended. `soak.sh` checked the last round's file when a
  download failed. Rebuilt, `regcheck` loads `fp0` before the `moveml`,
  and `cascheck`, `regcheck`, `forkabrt` and `rwlock` pass on a
  NeXTcube with the current kernel; `soak.sh` passes a round
  against `soak-server.sh`, and against a server without the file
  reports the download failed and skips the disk check.
- **X driver.** Stopping X from a text console hung. `nd_wait` waited
  for a ring position the console had since moved past, and gives up
  only once the i860 has taken no command for 10 s; it never logged that
  it gave up, presumably because the console kept the i860 busy. With
  the old driver, `systemctl stop xdm` from
  tty1 took 104 s: systemd killed X at 90 s, and the xdm it killed kept
  a lock that stopped xdm from starting again until a reboot. `nd_sync`
  now does nothing while X is switched away: the same stop takes 12.5 s
  and X exits normally, and X switched to tty1 and back still draws
  (`xbench`). NeXTcube with a NeXTdimension, `FAST=8`.
- **The installer no longer netbooted** (found testing this step).
  Netboot images over 16 MiB don't load: the ROM stops with "tftp:
  timeout" before the loader runs. An image of 16,775,000 bytes loads,
  one of 16,785,000 doesn't (NeXTcube, ROM 2.5). Previous's TFTP server
  counts 512-byte blocks in an unsigned 16-bit number and reads at an
  `int` offset, so the limit is probably the ROM's, and then real
  hardware's too. The installer's image had grown to 17,215,637 bytes:
  the kernel to 6.9 MB with `-O2` (step 23), and the initrd was 10.3 MB
  with gzip. `mkinitrd.py` now compresses it with `zstd -19`, as the
  kernel's own build does: 8.5 MB, so the image is 15,581,401 bytes, 1.2
  MB under the limit. The kernel takes 94 s to unpack it on a 64 MB
  NeXTcube, against gzip's 46 and xz's 255; without zstd's checksum it
  takes 83 s, but the checksum is what catches a damaged image. A 1 MB
  window instead of zstd's 8 MB, all of which the kernel allocates for an
  initramfs, would cost 337 KB of the margin. `mkimage.py` refuses to
  write a netboot image over 16 MiB. `test-installer.sh` with the default
  netboot then installed in 84 minutes (with the soak test running
  alongside), and the installed disk booted with no failed units.
- **The loader read a kernel and initrd from disk without checking that
  they fit** below the ROM's stack, which it runs on. It now sizes memory
  first and stops instead: a 60 MB initrd on a 64 MB NeXTcube gives
  "error: not enough memory: 62914560 bytes at 04a1b000, free memory ends
  at 07ffe000", and the ROM tries again. The installer's disk still boots
  with it.
- **Arguments in the ROM's boot command.** The loader added anything
  after the boot file to the kernel's command line, up to 511 characters
  where the kernel keeps 255. The ROM passes none of it: `b en()boot
  foo=bar` and `b en()boot -s` reach the loader as `en()boot` (ROM 2.5 on
  a NeXTcube, 3.3 on a NeXTstation Turbo), `b sd()boot foo=bar` as
  `sd()boot`. That code is gone, and `README.md` no longer suggests it.
- **Previous took the focus** every time it started, since SDL brings a
  Mac app to the front. `run-previous.sh` sets the SDL 3 hints that leave
  it behind the app in use: the frontmost app stayed the same while
  Previous started, and its window still draws (`screenshot.sh`).
- **The overnight soak** (Part 1, step 6, postponed until now) ran
  `tests/soak.sh` for 8 hours on `out/disk.img` at `FAST=0` (NeXTcube,
  64 MB, the current kernel), against `scripts/soak-server.sh`: 84
  rounds, 0 failures. Each round downloads 20 MB from the host, copies it
  to disk and checks both, and reads 32 MB from `sda1`; one in six also
  runs `apt-get -s dist-upgrade`. Plain rounds took about 200 s (median
  202) and the 14 apt rounds 861–919 s, with no drift from the first hour
  to the last.
  The kernel log kept the 4 warnings it had at boot (drive cache, no
  memory protection, systemd's BPF firewall twice). 12 MB of swap in use
  at the end; the guest then powered off normally. The installer test
  ran alongside for part of it.
- **Scripts the review left** (the first round went in above):
  - `run-previous.sh` checked the disks with `lsof` before Previous
    opened them, so two runs started at the same moment on one disk both
    passed, and a second start on the same `RUN=` with another disk took
    over the first's PID file and logs. It now also takes an `flock` on
    each disk and on the run's `previous.lock` (Previous itself never
    locks files) and keeps them through `exec` into Previous, until it
    exits. Tested with the real Previous on the NeXTcube: a start on its
    disk and one on its `RUN=` are refused and leave its log and PID
    alone; with a stand-in for Previous, of two starts at the same moment
    one is refused. Paths with `\`, `&` or `|` broke its `sed`; a
    `DISK=` and `NFSROOT=` with `&` and `|` now reach `previous.cfg`
    intact.
  - `soak.sh` counted kernel warnings by `dmesg` lines, which go down once
    the log buffer is full; it now remembers the last warning's timestamp
    (and how many lines share it) and reports the lines after it (tested
    with mawk, which the NeXT has, and the Mac's awk, including an
    8-hour timestamp, which awk's default number format would round). Its
    `fetch` took a 404 page for `big.md5`; it now wants a 200, and the
    soak stops when it has no checksum. `soak-server.sh` moved to port
    8766, off `time-download.sh`'s 8765. On the NeXTcube at `FAST=8`: a
    warning written to `/dev/kmsg` mid-round was reported once and
    counted as a failure; a server without the files gave "GET /big.md5:
    HTTP/1.0 404 File not found" and stopped the soak; a round with apt
    against `soak-server.sh` passed, not counting that warning again.
  - `test-installer.sh` used `out/installer-test/` whatever the `RUN=`,
    so two tests at once destroyed each other's disks; it now uses
    `installer-test/` in the `RUN=` directory (checked up to the start
    of Previous: `out/installer-test/` stayed untouched).
  - `update-disk.sh` piped `cp` to `sed`, which hid a failed copy from
    `sh -e`; `nextboot.py` wrote a disk without checking that nothing
    had it open, and now refuses one that `lsof` lists;
    `install-timeline.py` failed with a single CPU sample and now leaves
    the CPU columns empty; `docs/setup.md` lists `../powerbook-debian`,
    which `build-dockapps.sh` needs.
- Smaller: the loader's Makefile rebuilds after a change to the kernel's
  bootinfo headers; `build-tests.sh` leaves out `xbench`, which needs X;
  `build-i860-binutils.sh` is executable; Previous's log goes in the
  `RUN=` directory; the documentation matches the scripts again.

### Tooling

- **Build:** a cross-build container (with m68k glibc headers), plus
  scripts for:
  - the kernel and its Debian package;
  - the busybox initramfs and disk;
  - the Debian image (`build-debian.sh`, with `debian-root/` and
    `debian-packages`);
  - the disk (`build-disk.sh`; `mkdisk.py` writes NeXT labels and swap,
    `update-disk.sh` updates an existing disk);
  - the netboot image and boot block (`build-image.sh`), and disks that
    boot without the network (`nextboot.py`);
  - m68k programs built in a Debian chroot under qemu-user: the dockapps
    (`build-dockapps.sh`) and the NeXTdimension's X driver
    (`build-xdriver.sh`).
- **Emulator:** Previous configuration and run script, both serial ports on
  PTYs (`out/ttyA`, `out/ttyB`); `BOOT=disk`, `BOOT=rom`, `NET=0`,
  `MACHINE=`, `CPU=68060`, `ND=1` with `ND_BANK=`, `ND_SLOTS=` and
  `I860=`; `DISK=`, `DISK2=` and `NFSROOT=` for other disk images and
  netboot directories.
- **Two emulators on one disk:** leftover Previous instances (SIGTERM
  doesn't reliably stop Previous) shared `out/disk.img`: one ran Debian
  from 16:54 on 2026-11-10 alongside every later session, until they were
  killed on 2026-11-11. After a journal replay, `e2fsck` found only wrong
  free block and inode counts and fixed them; the unrepaired image is
  `out/disk.img.before-fsck`, and `out/disk.img.pre-upgrade` checks
  clean. `stop-previous.sh` came out of it, and `run-previous.sh` refuses
  a disk something has open; since step 24 it also locks its disks until
  Previous exits.
- **Installer:** `build-installer.sh` (debian-installer for the NeXT,
  `installer/`) and `test-installer.sh` (a whole install in Previous).
- **Console:** `console.py` (interactive), `serial-run.py` (scripted,
  `--port b`, `--login`), `sysrq.sh` (magic SysRq), `screenshot.sh` (the
  emulated screen as a PNG), `input.sh` (types on the NeXT keyboard, moves
  the mouse).
- **Tests:**
  - `regcheck.c`: register preservation across syscalls (including
    `rt_sigprocmask` as glibc uses it) and FPSP;
  - `nfsmount.c`: NFS mounts with text options;
  - `cascheck.c`: `cas.l` and copy-on-write around faults and `fork()`;
  - `ptdump.c`: ptrace dump of a stuck process;
  - `forkabrt.c`, `rwlock.c`: glibc `fork()`/`sigaction`/rwlock checks for
    the Debian root;
  - `drmtest.c`: a DRM test image in each format;
  - `scrollbench.sh`: framebuffer console scrolling speed;
  - `xbench.c`: X fills, scrolling, images, text and window moves.

### Previous patches (`previous/patches/`)

Since 2026-11-12 a series of one patch per change, applied in order by
`previous/patches.py apply` and kept up to date with `patches.py refresh`;
`previous/README.md` lists them and which could go upstream. Before that
they were one combined `previous-linux.patch`; split, the series rebuilds
the same tree. What the patches do:


- The SCC is connected to the host: `PREVIOUS_SCC_A_PTY` gives a pseudo
  terminal and `PREVIOUS_SCC_A_LOG` a transcript.
- ESP non-DMA data-out transfers were unimplemented and aborted the
  emulator; implemented.
- ESP non-DMA data-in did not set the bus-service interrupt status; fixed.
- SIGUSR1 sends a break on SCC channel A, for magic SysRq
  (`scripts/sysrq.sh`); ext/status interrupts are emulated for it, and the
  reset command now releases them (a fix of its own, `0001`).
- 68040 MMU: a fault on the read cycle of a locked RMW (`cas`, `tas`) no
  longer reports a pending writeback (see Done, step 7).
- SIGUSR2 raises an NMI (`scripts/nmi.sh`).
- SIGHUP saves the screen as a PNG to `PREVIOUS_SCREENSHOT`
  (`scripts/screenshot.sh`), which works while the Mac's display is locked.
- `PREVIOUS_INPUT` names a FIFO of keyboard and mouse commands (`type`,
  `key`, `down`/`up`, `move`, `button`; `scripts/input.sh`), sent one event
  at a time at typing speed, for when there's no window to type into.
- Speed (see Done, step 10): `PREVIOUS_FAST_FORWARD=N`, `_setjmp`/`_longjmp`
  in the CPU core's exception macros, skipping idle `stop` time to the
  next event.
- `PREVIOUS_I860_SPEED=N` runs the NeXTdimension's i860 faster than
  33 MHz, and `PREVIOUS_I860_STATS=1` reports how fast it ran (see Done,
  step 20).
- A 68060 in a Turbo, `nCpuLevel = 5` (see Done, step 21).
- Not patched: the built-in NFS server drops pipelined requests over TCP.
  Use UDP until that's fixed and reported.

## Part 1: boot Debian (serial console)

**1. 64 MB of RAM. (done)** Previous only populates two banks on a non-Turbo
NeXTstation (32 MB). Switch the emulated machine to a NeXTcube with a 68040
(four 16 MB banks, same DMA, Ethernet and SCSI hardware).
*Done when:* the loader reports 64 MB and the disk and network tests pass on
the Cube.

**2. Kernel configuration for Debian. (done)**
- Add what systemd needs:
  - control groups: `CGROUPS` (and `MEMCG` if possible);
  - event and timer interfaces: `INOTIFY_USER`, `SIGNALFD`, `TIMERFD`,
    `EPOLL`;
  - file handles and automount: `FHANDLE`, `AUTOFS_FS`;
  - tmpfs extras: `TMPFS_POSIX_ACL`, `TMPFS_XATTR`;
  - IPC: `POSIX_MQUEUE`.
- Also add `SWAP` and keep IPv6.
- Build everything in (no modules, no initramfs), and produce a kernel
  `.deb` with `make bindeb-pkg`.

*Done when:* the busybox disk still boots and nothing is built as a module.

**3. Debian root file system, built on the host. (done)**
- Use `mmdebstrap` from Debian Ports `unstable` with
  `debian-ports-archive-keyring`, in a privileged container.
- Run the m68k half under `qemu-user-static`.
- Pre-configure the image:
  - `fstab`, hostname, root password, apt sources;
  - DHCP on `eth0`;
  - a serial login on `ttyPZ0`;
  - our kernel package.
- Fallback: if registering QEMU with `binfmt_misc` fails under OrbStack, run
  the second debootstrap stage inside Previous.

*Done when:* `scripts/build-debian.sh` reproducibly builds the ext4 image.

**4. Bigger disk with swap. (done)** Extend `build-disk.sh`/`mkdisk.py`: about
2 GB, partition a for root and b for 128–256 MB of swap.
*Done when:* the kernel shows `sda1` and `sda2`, and `swapon` works.

**5. First Debian boot. (done)**
- Netboot with
  `root=/dev/sda1 rootwait rw console=ttyPZ0,9600 ip=dhcp`.
- Expect slow boots. Trim services, or use `sysvinit-core` if systemd is
  too heavy.
- Chase any Debian-only kernel bugs (glibc, systemd syscalls, FPU-heavy
  code) with focused tests like `regcheck`.

*Done when:* `login:` appears on the serial console, and
`apt update && apt install` works through Previous's network.

**6. Hardening.**
- ~~SCSI: flush partial DMA bursts~~ (deferred: only small control
  commands are affected).
- ~~Ethernet: receive overrun, transmit timeout, carrier~~ (done; there
  is no carrier to report).
- ~~Speed: PID 1's CPU use~~ (not a problem at idle).
- ~~Interrupts: NMI; "unhandled level 3/5 interrupt" messages~~ (done).
- ~~Soak test (`tests/soak.sh`)~~ (done: 8 hours, no errors; Done, step 24).

*Done when:* an overnight soak (apt upgrades plus disk and network load)
leaves no errors in `dmesg`.

## Part 2: a complete NeXT system

**7. Framebuffer.** Done (Done, step 11): a DRM driver for the 1120×832
display, 2-bit greyscale on monochrome machines and RGBA4444 on Color, with
fbdev emulation and the framebuffer console.
*Done when:* the kernel console shows on the NeXT screen.

**8. Keyboard and mouse.** Done (Done, step 12): an input driver for the
NeXT keyboard/mouse bus (see NetBSD `nextkbd.c` and Previous `kms.c`), with
the NeXT keymap.
*Done when:* you can log in locally without the serial port.

**9. Boot from disk without the network.** Done (Done, step 13): the loader
in the NeXT label's boot blocks, with a polled SCSI reader (after NetBSD
`stand/boot`) that loads the kernel from a raw boot partition, and a
Debian kernel hook that writes new kernels there.
*Done when:* Previous boots from SCSI with Ethernet disconnected.

**10. Turbo and 68030.** Done (Done, step 14): the Turbo DMA variant and
Ethernet, with 128 MB; the 68030 NeXT Computer boots, runs Debian's
programs and reboots (a full systemd boot came in step 10.5).

**10.5. Polish in the emulator.** Done (Done, step 15): the Turbo
Color and Turbo cube; settings, Ethernet, read-ahead and boot fixes that
make the 32 MB NeXTstation and the 68030 boot Debian.

**10.6. NeXTdimension.** Done (Done, steps 16 and 20): a DRM driver for the
board's 32-bit display, with the console drawn by its i860, and an X
driver that draws with it too.

**11. Real hardware.** Netboot from a host via BOOTP/TFTP with a serial
cable, then rerun the step 5 and 6 tests. This validates timing assumptions
and the reboot path.

**12. Upstream.**
- **Linux:** split into a reviewable series (platform, interrupts and timer,
  `pmac_zilog`, SCSI, partitions, Ethernet), add a MAINTAINERS entry, and
  post to linux-m68k. The human submitter adds `Signed-off-by` and notes the
  AI assistance (`Documentation/process/coding-assistants.rst`).
- **Previous:** send the fixes upstream (`previous/README.md` says which),
  starting with the SCC, ESP and 68040 locked-RMW patches,
  and report the NFS TCP bug. The locked-RMW fault frame code comes from
  WinUAE, so check whether WinUAE has the same bug.
- **Debian:** once it's upstream, `CONFIG_NEXT` in Debian's m68k kernel.

## Risks

- **Memory:** systemd in 64 MB. Mitigated with swap, or sysvinit.
- **Speed:** the emulator is slow for large installs, hence building the
  root file system and installing packages on the host. The emulated
  68040 reports BogoMips 9.68 ("Clocking: 14.5MHz"), about 60% of a real
  25 MHz 68040, so Previous may be slower than real hardware and these
  timings pessimistic. Check on real hardware (step 11). Fast-forward
  (Done, step 10) makes day-to-day work about 5 times faster.
- **Package churn:** sid on Debian Ports is sometimes uninstallable.
