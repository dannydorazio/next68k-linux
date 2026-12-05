#!/bin/sh
# Copy debian-root/ into the root file system (partition a) of the existing
# out/disk.img, keeping everything else on it: installed packages, apt's
# package lists and caches, logs.  Also the NeXTdimension's X driver, if
# scripts/build-xdriver.sh has built it and X is installed.  Previous must
# not be running.
#
# usage: update-disk.sh
set -e

top=$(cd "$(dirname "$0")/.." && pwd)

if users=$(lsof -t "$top/out/disk.img" 2>/dev/null); then
	echo "out/disk.img is in use by PID $(echo $users); power the NeXT off first" >&2
	exit 1
fi

# partition a starts after the 160 KB label and front porch (mkdisk.py)
exec docker run --rm --privileged -v "$top":/work next68k-build sh -ec '
	mkdir /tmp/root
	mount -o loop,offset=163840 /work/out/disk.img /tmp/root
	# not piped to sed: sh -e would miss a failing cp
	cp -rv --no-preserve=ownership /work/debian-root/. /tmp/root/ > /tmp/copied
	sed "s|^.* -> .*/tmp/root|  |" /tmp/copied
	d=/usr/lib/xorg/modules/drivers
	if [ -f /work/out/xdriver/nextdimension_drv.so ] && [ -d /tmp/root$d ]; then
		install -v -m 644 /work/out/xdriver/nextdimension_drv.so /tmp/root$d/
	fi
	umount /tmp/root
'
