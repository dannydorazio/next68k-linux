// SPDX-License-Identifier: GPL-2.0
/*
 * pkgfilter: cut a Debian Packages file down for debootstrap's pkgdetails,
 * for next-installer's debootstrap script.  debootstrap reads the whole
 * index once per step of resolving dependencies, a few dozen times in
 * all, and on a 25 MHz 68040 each pass over the 82 MB index of Debian
 * Ports' m68k takes minutes.  busybox's grep -E would do the same about
 * fifteen times as slowly as this (timed under qemu-m68k).
 *
 *   pkgfilter DEPS < Packages > PACKAGES
 *
 * PACKAGES gets the fields any of pkgdetails' commands reads, a third of
 * the size: Package, Version, Architecture, Provides, Depends,
 * Pre-Depends, Essential, Filename, Size, the SHA checksums, and Priority
 * when it is required, important or standard (debootstrap asks only for
 * those).  DEPS gets only what resolving dependencies reads (pkgdetails
 * GETDEPS, FIELD Priority and PKGS REAL), an eighth of the size: Package,
 * Provides, Depends, Pre-Depends, Essential and Priority.  FIELD and PKGS
 * print every package's version, file name, checksum and size as well,
 * which debootstrap then ignores; pkgdetails keeps them from the last
 * stanza that had them, so DEPS starts with a stanza that has them all,
 * for a package nothing asks for.
 *
 * Both keep the blank lines between stanzas, and continuation lines go
 * with their field.
 */
#include <stdio.h>
#include <string.h>

enum { PKGS = 1, DEPS = 2 };

static const struct {
	const char *name;
	int to;
} keep[] = {
	{ "Package:", PKGS | DEPS },
	{ "Version:", PKGS },
	{ "Architecture:", PKGS },
	{ "Provides:", PKGS | DEPS },
	{ "Depends:", PKGS | DEPS },
	{ "Pre-Depends:", PKGS | DEPS },
	{ "Essential:", PKGS | DEPS },
	{ "Filename:", PKGS },
	{ "Size:", PKGS },
	{ "SHA256:", PKGS },
	{ "SHA512:", PKGS },
	{ "Priority: required", PKGS | DEPS },
	{ "Priority: important", PKGS | DEPS },
	{ "Priority: standard", PKGS | DEPS },
	{ NULL, 0 }
};

int main(int argc, char **argv)
{
	static char line[65536];
	static char obuf[1 << 16], dbuf[1 << 16];
	FILE *deps;
	int to = 0, whole = 1;	/* whole: the last read ended a line */

	if (argc != 2) {
		fprintf(stderr, "usage: pkgfilter DEPS < Packages > PACKAGES\n");
		return 2;
	}
	deps = fopen(argv[1], "w");
	if (!deps) {
		perror(argv[1]);
		return 1;
	}
	setvbuf(stdout, obuf, _IOFBF, sizeof(obuf));
	setvbuf(deps, dbuf, _IOFBF, sizeof(dbuf));
	fputs("Package: next-installer-pkgfilter-placeholder\n"
	      "Version: 0\nArchitecture: all\nFilename: none\nSize: 0\n"
	      "SHA256: none\nSHA512: none\n\n", deps);

	while (fgets(line, sizeof(line), stdin)) {
		size_t n = strlen(line);
		int start = whole;

		whole = n && line[n - 1] == '\n';
		if (!start || line[0] == ' ' || line[0] == '\t') {
			/* more of the line or field before */
		} else if (line[0] == '\n') {
			to = PKGS | DEPS;
		} else {
			int k;

			to = 0;
			for (k = 0; keep[k].name; k++)
				if (line[0] == keep[k].name[0] &&
				    line[1] == keep[k].name[1] &&
				    !strncmp(line, keep[k].name,
					     strlen(keep[k].name))) {
					to = keep[k].to;
					break;
				}
		}
		if ((to & PKGS) && fputs(line, stdout) == EOF)
			return 1;
		if ((to & DEPS) && fputs(line, deps) == EOF)
			return 1;
	}
	if (ferror(stdin) || fflush(stdout) == EOF || fclose(deps) == EOF)
		return 1;
	return 0;
}
