PROJECT     := ares-gamepad-linux
VERSION     ?= 1.0.0
PREFIX      ?= /usr/local
DESTDIR     ?=
KVERSION    ?= $(shell uname -r)
UDEVDIR     ?= /etc/udev/rules.d
SYSTEMDDIR  ?= /etc/systemd/system
MODDIR      ?= /lib/modules/$(KVERSION)/updates

.PHONY: all clean install install-files uninstall dist

all:
	$(MAKE) -C driver KVERSION=$(KVERSION)

clean:
	$(MAKE) -C driver KVERSION=$(KVERSION) clean
	rm -rf dist

# Install user-space files, udev rules, systemd service, and DKMS source.
# Safe for distro packaging with DESTDIR=/path/to/pkgroot.
install-files:
	install -Dm755 bin/ares-ctl "$(DESTDIR)$(PREFIX)/bin/ares-ctl"
	install -Dm644 config/70-cosmicbyte-ares.rules "$(DESTDIR)$(UDEVDIR)/70-cosmicbyte-ares.rules"
	install -Dm644 config/usbcore-quirks.service "$(DESTDIR)$(SYSTEMDDIR)/usbcore-quirks.service"
	install -Dm644 driver/dkms.conf "$(DESTDIR)/usr/src/$(PROJECT)-$(VERSION)/dkms.conf"
	install -Dm644 driver/Makefile "$(DESTDIR)/usr/src/$(PROJECT)-$(VERSION)/Makefile"
	install -Dm644 driver/xpad.c "$(DESTDIR)/usr/src/$(PROJECT)-$(VERSION)/xpad.c"

# Full build and install (supports DESTDIR for packaging; live reload runs only when DESTDIR is empty).
install: all install-files
	install -Dm644 driver/xpad.ko "$(DESTDIR)$(MODDIR)/xpad.ko"
ifeq ($(DESTDIR),)
	depmod -a $(KVERSION)
	systemctl daemon-reload 2>/dev/null || true
	systemctl enable usbcore-quirks.service 2>/dev/null || true
	udevadm control --reload-rules 2>/dev/null || true
	udevadm trigger 2>/dev/null || true
endif

uninstall:
	./uninstall.sh

# Build reproducible source archives (.tar.gz, .tar.bz2, .zip) with SHA256SUMS.
dist:
	mkdir -p dist
	git archive --format=tar --prefix=$(PROJECT)-$(VERSION)/ HEAD | gzip -9n > dist/$(PROJECT)-$(VERSION).tar.gz
	git archive --format=tar --prefix=$(PROJECT)-$(VERSION)/ HEAD | bzip2 -9 > dist/$(PROJECT)-$(VERSION).tar.bz2
	git archive --format=zip --prefix=$(PROJECT)-$(VERSION)/ HEAD > dist/$(PROJECT)-$(VERSION).zip
	cd dist && sha256sum $(PROJECT)-$(VERSION).tar.gz $(PROJECT)-$(VERSION).tar.bz2 $(PROJECT)-$(VERSION).zip > SHA256SUMS
	@echo "Created release archives in dist/:"
	@ls -lh dist/
