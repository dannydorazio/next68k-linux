#!/bin/sh
# Test the installer from build-installer.sh in Previous: install Debian on
# a blank disk with every question answered (installer/test-preseed.cfg,
# added to the initrd), on the serial console, then boot the installed
# disk and log in.  Uses installer-test/ in RUN's directory only (by
# default out/installer-test/): its own target disk and netboot
# directory, never out/disk.img.
#
#   MEDIA=net (default): netboot the installer, the target disk at SCSI ID 0
#   MEDIA=disk: boot the installer's disk (a copy of installer.img) at ID 0,
#     with the target disk at ID 1; the installed system then boots with the
#     target alone, as sda
#
# MACHINE, CPU and FAST are run-previous.sh's (default cube: 64 MB).  SIZE is
# the target disk in MB (default 2048).  TIMEOUT is in seconds for the
# install (default 6 hours).  RUN= as for run-previous.sh; two tests at
# once need different ones.  Leaves the installed disk in
# installer-test/target.img, logs in installer-test/.
#
# The install is timed by the host's clock: the installer's syslog goes to
# the host over UDP (log_host=10.0.2.2), and install-timeline.py stamps it
# and the serial console into out/installer-test/timeline/, with the
# guest's CPU use every 30 s (test-preseed.cfg's early_command), and
# writes the phases to out/installer-test/phases.txt.
#
# usage: [MEDIA=net|disk] [MACHINE=...] test-installer.sh
set -e

top=$(cd "$(dirname "$0")/.." && pwd)
inst=$top/out/installer
work=$inst/build
run=$top/${RUN:-out}
test=$run/installer-test
media=${MEDIA:-net}
size=${SIZE:-2048}
timeout=${TIMEOUT:-21600}
# a free UDP port on the host for the installer's syslog
logport=$(python3 -c 'import socket; s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
cmdline="console=ttyPZ0,9600 priority=critical log_host=10.0.2.2 log_port=$logport"

[ -f "$work/initrd.zst" ] || { echo "no installer: run build-installer.sh" >&2; exit 1; }
if pid=$("$top/scripts/previous-pid.sh"); then
	echo "Previous is running (PID $pid): stop it first" >&2
	exit 1
fi

rm -rf "$test"
mkdir -p "$run" "$test/nfsroot/private/tftpboot" "$test/preseed"

# The answers, as /preseed.cfg in a second cpio archive after the
# installer's, in the same zstd stream: the kernel unpacks both.  The
# installer loads it after its own defaults, and with it runs only on the
# serial console.
disk=sda
[ $media = net ] || disk=sdb
sed "s|^d-i next-partitioner/disk select .*|d-i next-partitioner/disk select $disk|" \
	"$top/installer/test-preseed.cfg" > "$test/preseed/preseed.cfg"
docker run --rm -v "$work":/work -v "$test":/test next68k-build sh -ec '
	cd /test/preseed
	{ zstd -dcq /work/initrd.zst; echo preseed.cfg | cpio -o -H newc --quiet -R 0:0; } |
		zstd -19 -q > /test/initrd'


truncate -s ${size}M "$test/target.img" 2>/dev/null ||
	mkfile -n ${size}m "$test/target.img"
case $media in
net)
	python3 "$work/mkimage.py" --loader "$work/loader.elf" \
		--loader-bin "$work/loader.bin" --kernel "$work/kernel/vmlinux" \
		--initrd "$test/initrd" --cmdline "$cmdline" \
		-o "$test/nfsroot/private/tftpboot/boot" > /dev/null
	set -- BOOT=net DISK="$test/target.img"
	;;
disk)
	cp "$inst/installer.img" "$test/installer.img"
	python3 "$top/scripts/nextboot.py" kernel "$test/installer.img" \
		"$work/vmlinuz" --initrd "$test/initrd" --cmdline "$cmdline" > /dev/null
	set -- BOOT=disk DISK="$test/installer.img" DISK2="$test/target.img"
	;;
*)
	echo "MEDIA must be net or disk" >&2
	exit 1
	;;
esac

wait_for() {	# pattern seconds
	t=0
	while ! grep -qaE "$1" "$run/serial-a.log" 2>/dev/null; do
		if [ $t -ge $2 ]; then
			echo "timed out after $2 s waiting for: $1" >&2
			return 1
		fi
		if [ $((t % 600)) = 0 ]; then
			"$top/scripts/screenshot.sh" "$test/screen-$t.png" > /dev/null 2>&1 || true
			echo "  $(date +%H:%M) $(tr -c '[:print:]\n' ' ' < "$run/serial-a.log" |
				grep -aoE '(Installing|Configuring|Unpacking|Retrieving|Validating|Extracting|Partitioning|Setting up|Downloading|Running)[^ ]*( [^ ]+){0,4}' |
				tail -1)"
		fi
		sleep 10
		t=$((t + 10))
	done
}

# Start Previous and wait until it runs.  The serial log is emptied first:
# run-previous.sh empties it too, but only after checking the disks with
# lsof, which can take longer than the wait on a busy host, and a log
# still ending in the last run's "reboot: Power down" ends the install at
# once.
start() {
	: > "$run/serial-a.log"
	nohup env "$@" NFSROOT="$test/nfsroot" "$top/scripts/run-previous.sh" \
		> "$test/previous-stdout.log" 2>&1 &
	starter=$!
	i=0
	until [ "$(cat "$run/previous.pid" 2>/dev/null)" = $starter ]; do
		if ! kill -0 $starter 2>/dev/null || [ $i -ge 120 ]; then
			echo "Previous didn't start:" >&2
			cat "$test/previous-stdout.log" >&2
			exit 1
		fi
		sleep 1
		i=$((i + 1))
	done
	sleep 5
}

echo "Installing ($media, ${MACHINE:-cube}${CPU:+, $CPU}${FAST:+, FAST=$FAST}): started $(date +%H:%M)"
t0=$(date +%s)
start "$@"
python3 "$top/scripts/install-timeline.py" record --serial "$run/serial-a.log" \
	--port $logport --out "$test/timeline" --t0 $t0 &
recorder=$!
trap 'kill $recorder 2>/dev/null || true' EXIT
wait_for "reboot: Power down|Kernel panic" $timeout || {
	cp "$run/serial-a.log" "$test/install-serial.log"; exit 1; }
cp "$run/serial-a.log" "$test/install-serial.log"
echo "Install finished in $((($(date +%s) - t0) / 60)) minutes"
sleep 2
kill $recorder 2>/dev/null || true
python3 "$top/scripts/install-timeline.py" report "$test/timeline" > "$test/phases.txt" || true
cat "$test/phases.txt"
"$top/scripts/stop-previous.sh"
grep -qa "Kernel panic" "$test/install-serial.log" && { echo "kernel panic" >&2; exit 1; }

echo "Booting the installed disk"
sleep 5
start BOOT=disk DISK="$test/target.img"
wait_for "login:|Kernel panic" 3600 || exit 1
cp "$run/serial-a.log" "$test/boot-serial.log"
if grep -qa "Kernel panic" "$test/boot-serial.log"; then
	"$top/scripts/stop-previous.sh"
	echo "the installed system panicked: see $test/boot-serial.log" >&2
	exit 1
fi
checked=yes
python3 "$top/scripts/serial-run.py" --login --timeout 900 \
	"uname -a" "cat /proc/cmdline" "df -h /" "swapon --show" \
	"ip -4 -br addr" "systemctl is-system-running" "systemctl --failed" \
	"fastfetch --pipe" > "$test/check.log" || checked=no
cat "$test/check.log"
"$top/scripts/screenshot.sh" "$test/installed.png" > /dev/null 2>&1 || true
python3 "$top/scripts/serial-run.py" --login poweroff > /dev/null || true
wait_for "reboot: Power down" 900 || true
"$top/scripts/stop-previous.sh"
[ $checked = yes ] || { echo "no shell on the installed system: see $test/check.log" >&2; exit 1; }
echo "Done: logs and screenshots in $test"
