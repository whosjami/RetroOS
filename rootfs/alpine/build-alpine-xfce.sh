#!/bin/sh
set -eu

ALPINE_VERSION=3.24.1
ALPINE_BRANCH=v3.24
ALPINE_ARCH=armv7
MINIROOTFS=alpine-minirootfs-${ALPINE_VERSION}-${ALPINE_ARCH}.tar.gz
MINIROOTFS_SHA256=50942d567e6ee422c16cb46d5c282ed9d8adc9007c2a483faf4148a18c64ce32
MIRROR=https://dl-cdn.alpinelinux.org/alpine
OUT=${1:-/root/n94-rootfs}
DOWNLOAD_DIR=${2:-/root/n94-downloads}

mkdir -p "$DOWNLOAD_DIR"
if [ ! -f "$DOWNLOAD_DIR/$MINIROOTFS" ]; then
	wget -O "$DOWNLOAD_DIR/$MINIROOTFS" \
		"$MIRROR/$ALPINE_BRANCH/releases/$ALPINE_ARCH/$MINIROOTFS"
fi
echo "$MINIROOTFS_SHA256  $DOWNLOAD_DIR/$MINIROOTFS" | sha256sum -c -

if [ -e "$OUT" ]; then
	echo "refusing to replace existing rootfs: $OUT" >&2
	exit 1
fi

mkdir -p "$OUT"
tar -xzf "$DOWNLOAD_DIR/$MINIROOTFS" -C "$OUT"
cat > "$OUT/etc/apk/repositories" <<EOF
$MIRROR/$ALPINE_BRANCH/main
$MIRROR/$ALPINE_BRANCH/community
EOF

apk --root "$OUT" --arch "$ALPINE_ARCH" --no-cache --no-scripts add \
	alpine-base \
	busybox-extras \
	dbus \
	dbus-x11 \
	dropbear \
	font-dejavu \
	libxkbcommon \
	xauth \
	xf86-input-libinput \
	xf86-video-fbdev \
	xfce4-appfinder \
	xfce4-panel \
	xfce4-session \
	xfdesktop \
	xfwm4 \
	xsetroot \
	xterm \
	xinit \
	xorg-server

install -d "$OUT/dev" "$OUT/proc" "$OUT/sys" "$OUT/run" "$OUT/tmp" \
	"$OUT/root" "$OUT/etc/X11" "$OUT/etc/xdg/xfce4/xfconf/xfce-perchannel-xml"
chmod 1777 "$OUT/tmp"

install -d -m 0700 "$OUT/root/.ssh"
if [ -f /root/n94_authorized_keys ]; then
	install -m 0600 /root/n94_authorized_keys "$OUT/root/.ssh/authorized_keys"
fi

# The N94 port does not expose a hardware RNG yet.  Generate the persistent
# SSH host identity on the trusted build VM so Dropbear never blocks creating
# it from an uninitialised entropy pool on the phone.
install -d -m 0700 "$OUT/etc/dropbear"
if command -v qemu-arm >/dev/null 2>&1; then
	qemu-arm -L "$OUT" "$OUT/usr/bin/dropbearkey" -t ed25519 \
		-f "$OUT/etc/dropbear/dropbear_ed25519_host_key"
else
	echo 'qemu-arm is required to generate the ARM rootfs host key' >&2
	exit 1
fi

# D-Bus clients require a stable machine identifier.  Package scripts are not
# run while cross-building this rootfs, so provide one in the image.
printf '%s\n' '4e39346950686f6e6534535846434534' > "$OUT/etc/machine-id"

cat > "$OUT/etc/X11/xorg.conf" <<'EOF'
Section "ServerFlags"
    Option "AutoAddDevices" "false"
    Option "DontVTSwitch" "true"
    Option "BlankTime" "0"
    Option "StandbyTime" "0"
    Option "SuspendTime" "0"
    Option "OffTime" "0"
EndSection

Section "Device"
    Identifier "N94 simple framebuffer"
    Driver "fbdev"
    Option "fbdev" "/dev/fb0"
EndSection

Section "Monitor"
    Identifier "N94 panel"
EndSection

Section "Screen"
    Identifier "N94 screen"
    Device "N94 simple framebuffer"
    Monitor "N94 panel"
    DefaultDepth 24
EndSection
EOF

cat > "$OUT/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="use_compositing" type="bool" value="false"/>
  </property>
</channel>
EOF

cat > "$OUT/init" <<'EOF'
#!/bin/sh
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
export HOME=/root
export USER=root
export LOGNAME=root
export DISPLAY=:0
export XDG_RUNTIME_DIR=/run/user/0

mount -t devtmpfs devtmpfs /dev
mkdir -p /dev/pts /run/dbus "$XDG_RUNTIME_DIR" /tmp/.X11-unix
mount -t devpts devpts /dev/pts
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /run
mkdir -p /run/dbus "$XDG_RUNTIME_DIR" /tmp/.X11-unix
chmod 0700 "$XDG_RUNTIME_DIR"

echo 'N94 ALPINE ARMV7 USERSPACE REACHED -- PID 1' > /dev/console

# Keep the framebuffer console in control during USB/touch bring-up.
echo 'N94 HARDWARE BRINGUP CONSOLE' > /dev/console
if [ -r /proc/n94_usb_probe ]; then
	cat /proc/n94_usb_probe > /dev/console
else
	echo 'N94 USB probe proc file missing' > /dev/console
fi
mkdir -p /sys/kernel/config
mount -t configfs none /sys/kernel/config
G=/sys/kernel/config/usb_gadget/n94
mkdir -p "$G"
echo 0x1d6b > "$G/idVendor"
echo 0x0104 > "$G/idProduct"
mkdir -p "$G/strings/0x409" "$G/configs/c.1/strings/0x409"
echo N94LINUX > "$G/strings/0x409/serialnumber"
echo 'N94 Linux' > "$G/strings/0x409/manufacturer"
echo 'iPhone 4S Linux ACM + Ethernet' > "$G/strings/0x409/product"
echo 'ACM and ECM' > "$G/configs/c.1/strings/0x409/configuration"
mkdir -p "$G/functions/acm.usb0" "$G/functions/ecm.usb0"
echo 02:00:00:00:94:01 > "$G/functions/ecm.usb0/dev_addr"
echo 02:00:00:00:94:02 > "$G/functions/ecm.usb0/host_addr"
ln -s "$G/functions/acm.usb0" "$G/configs/c.1/acm.usb0"
ln -s "$G/functions/ecm.usb0" "$G/configs/c.1/ecm.usb0"
UDC=$(ls /sys/class/udc 2>/dev/null | head -n 1)
if [ -n "$UDC" ]; then
	echo "$UDC" > "$G/UDC"
	echo "N94 USB GADGET BOUND -- $UDC" > /dev/console
	i=0
	while [ ! -e /sys/class/net/usb0 ] && [ "$i" -lt 100 ]; do
		sleep 0.05
		i=$((i + 1))
	done
	if [ -e /sys/class/net/usb0 ]; then
		ip addr add 172.16.42.2/24 dev usb0
		ip link set usb0 up
		/usr/sbin/dropbear -E
		echo 'N94 USB SSH READY -- 172.16.42.2' > /dev/console
	fi
	i=0
	while [ ! -e /dev/ttyGS0 ] && [ "$i" -lt 100 ]; do
		sleep 0.05
		i=$((i + 1))
	done
	if [ -e /dev/ttyGS0 ]; then
		setsid sh -c 'exec sh </dev/ttyGS0 >/dev/ttyGS0 2>&1' &
		echo 'N94 USB ACM READY -- ttyGS0' > /dev/console
	else
		echo 'N94 USB ACM FAILED -- NO ttyGS0' > /dev/console
	fi
else
	echo 'N94 USB GADGET FAILED -- NO UDC' > /dev/console
fi
echo 'N94 ROOT SHELL READY' > /dev/console
exec sh </dev/console >/dev/console 2>&1

EOF
chmod 0755 "$OUT/init"

rm -rf "$OUT/var/cache/apk"/* "$OUT/usr/share/man" "$OUT/usr/share/doc" \
	"$OUT/usr/share/gtk-doc" "$OUT/usr/share/locale"
find "$OUT" -xdev -type f -name '*.a' -delete

# xorg-server depends on Mesa to offer GLX, but N94 currently exposes only a
# simple framebuffer.  GLX is disabled above, so the Gallium/LLVM software 3D
# chain can never be loaded and would consume most of the 512 MiB RAM budget.
rm -f "$OUT/usr/lib/xorg/modules/extensions/libglx.so"
rm -f "$OUT"/usr/lib/libLLVM* "$OUT"/usr/lib/libgallium-*.so
rm -f "$OUT"/usr/lib/libGL.so* "$OUT"/usr/lib/libEGL.so*
rm -f "$OUT"/usr/lib/libGLESv1_CM.so* "$OUT"/usr/lib/libGLESv2.so*
rm -f "$OUT/usr/lib/gbm/dri_gbm.so"

du -sh "$OUT"
echo "rootfs ready: $OUT"
