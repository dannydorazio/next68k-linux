#!/bin/bash
# Soak test for Debian on the NeXT: network, disk and apt load in a loop,
# checking the data and the kernel log.  Needs scripts/soak-server.sh on the
# host, which serves a 20 MB file and its MD5 sum.
#
# Each round:
#   - download the file from the host and check it (network, receive DMA);
#   - copy it to the disk, drop the page cache and check the copy (SCSI
#     write and read DMA);
#   - read 32 MB straight from sda1;
#   - every APT_EVERY rounds, a simulated apt-get dist-upgrade (CPU, memory,
#     swap);
#   - log new kernel warnings and errors.
# apt-get update runs once at the start.  Results go to /root/soak.log; the
# last line says whether anything failed.
#
# usage: soak.sh [HOURS] [HOST:PORT]   (default 8, 10.0.2.2:8766)
# For a quick check: DURATION=seconds overrides HOURS, SKIP_UPDATE=1 skips
# apt-get update, APT_EVERY=n changes how often apt runs.

hours=${1:-8}
server=${2:-10.0.2.2:8766}
host=${server%:*}
port=${server#*:}
apt_every=${APT_EVERY:-6}
log=/root/soak.log
work=/root/soak
end=$(( $(date +%s) + ${DURATION:-$((hours * 3600))} ))
round=0
failures=0

mkdir -p "$work"
exec >> "$log" 2>&1

note() {
	echo "$(date '+%F %T') $*"
}

# Fetch /NAME from the host into FILE, without the HTTP headers.  Fails
# unless the server answers 200: an error page isn't the file.
fetch() {
	local name=$1 file=$2 len

	rm -f "$file"
	exec 3<>"/dev/tcp/$host/$port" || return 1
	printf 'GET /%s HTTP/1.0\r\n\r\n' "$name" >&3
	cat <&3 > "$file.http"
	exec 3<&-
	if ! head -1 "$file.http" | grep -q '^HTTP/[0-9.]* 200 '; then
		note "GET /$name: $(head -1 "$file.http" | tr -d '\r')"
		return 1
	fi
	len=$(sed -n 's/^Content-Length: *\([0-9]*\).*/\1/p' "$file.http" | head -1)
	[ -n "$len" ] || return 1
	tail -c "$len" "$file.http" > "$file"
	rm -f "$file.http"
}

check() {
	local what=$1 ok=$2

	if [ "$ok" = 0 ]; then
		note "round $round: $what ok"
	else
		note "round $round: $what FAILED"
		failures=$((failures + 1))
	fi
}

# The kernel's warnings and errors.  Counting them isn't enough to find the
# new ones: once the kernel's log buffer is full, old lines drop out.
kernel_problems() {
	dmesg --level=emerg,alert,crit,err,warn
}

# The lines of kernel_problems output ($1) that are newer than the mark:
# a later timestamp than $mark_time, or more lines at that time than the
# $mark_count seen there.  Without timestamps (printk.time=0) every line
# has time 0, and this counts lines.
since_mark() {
	printf '%s\n' "$1" | awk -v t="$mark_time" -v n="$mark_count" '
		NF == 0 { next }
		{ time = /^\[/ ? substr($0, 2, index($0, "]") - 2) + 0 : 0 }
		time > t + 0 || (time == t + 0 && ++same > n + 0)'
}

# Set the mark after the last line of kernel_problems output ($1).
set_mark() {
	set -- $(printf '%s\n' "$1" | awk '
		NF == 0 { next }
		{ time = /^\[/ ? substr($0, 2, index($0, "]") - 2) : 0 }
		time + 0 != last + 0 { last = time; count = 0 }
		{ count++ }
		END { print (last == "" ? 0 : last), count + 0 }')
	mark_time=$1 mark_count=$2
}

note "soak: $(( (end - $(date +%s)) / 60 )) minutes, server $server, apt every $apt_every rounds"
fetch big.md5 "$work/big.md5"; check "fetch checksum" $?
if [ $failures != 0 ]; then
	note "soak stopped: nothing to check the downloads against"
	exit 1
fi
expected=$(cut -d' ' -f1 "$work/big.md5")
klog=$(kernel_problems)
set_mark "$klog"
note "kernel warnings and errors so far: $(printf '%s' "$klog" | grep -c .)"

if [ -z "$SKIP_UPDATE" ]; then
	apt-get update -q > "$work/apt-update.log" 2>&1; check "apt-get update" $?
fi

while [ "$(date +%s)" -lt "$end" ]; do
	round=$((round + 1))
	start=$(date +%s)

	fetch big "$work/big" &&
		[ "$(md5sum < "$work/big" | cut -d' ' -f1)" = "$expected" ]
	got=$?
	check "network (20 MB)" $got

	# the file to copy is the one just downloaded
	if [ $got = 0 ]; then
		cp "$work/big" "$work/copy" && sync &&
			echo 3 > /proc/sys/vm/drop_caches &&
			[ "$(md5sum < "$work/copy" | cut -d' ' -f1)" = "$expected" ]
		check "disk write and read back" $?
		rm -f "$work/copy"
	fi

	dd if=/dev/sda1 of=/dev/null bs=64k count=512 2> /dev/null
	check "disk read (32 MB)" $?

	if [ $((round % apt_every)) = 0 ]; then
		apt-get -s -q dist-upgrade > "$work/apt-upgrade.log" 2>&1
		check "apt-get -s dist-upgrade" $?
	fi

	klog=$(kernel_problems)
	new=$(since_mark "$klog")
	if [ -n "$new" ]; then
		note "round $round: new kernel warnings or errors:"
		printf '%s\n' "$new"
		failures=$((failures + $(printf '%s\n' "$new" | wc -l)))
		set_mark "$klog"
	fi
	note "round $round took $(( $(date +%s) - start ))s"
done

note "soak finished: $round rounds, $failures failures"
