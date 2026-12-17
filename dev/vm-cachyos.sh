#!/usr/bin/env bash
# vm-cachyos.sh — a clean CachyOS "No Desktop"-like virtual machine for real installer tests (4.22):
# UEFI (OVMF), btrfs (@, @home, @root, @srv, @cache, @tmp, @log), limine, linux-cachyos, fish, user
# `tester` (password `tester` at the console, sudo without password), sshd taking the build's key only
# (no password logins), root's password locked. Built from this machine's own CachyOS repos with
# pacstrap — no ISO, nothing interactive. Each run starts from a fresh qcow2 overlay over the built disk,
# so every test begins on a clean machine.
#   dev/vm-cachyos.sh build          as root (sudo -S bash dev/vm-cachyos.sh build): the base disk (~10 min)
#   dev/vm-cachyos.sh run [--keep]   start it in the background (--keep: reuse the last overlay)
#   dev/vm-cachyos.sh ssh [cmd…]     ssh tester@ the VM (key made at build)
#   dev/vm-cachyos.sh put <file…>    copy files to the VM's home
#   dev/vm-cachyos.sh shot <out.png> screenshot of the VM's screen (qemu monitor screendump)
#   dev/vm-cachyos.sh key <keys…>    send keys (qemu sendkey names: ctrl-alt-f2, ret, a, shift-a …)
#   dev/vm-cachyos.sh stop           power it off
# VM_DIR (default ~/.cache/hoangducdt-vm), VM_MEM (8G), VM_CPUS (6), VM_SSH_PORT (2222), VM_GL (1 = virtio-vga-gl).
# Needs: arch-install-scripts gptfdisk qemu-img qemu-system-x86_64 edk2-ovmf limine socat imagemagick; for the
# VM's GPU (VM_GL=1) QEMU's display modules (qemu-ui-egl-headless, qemu-hw-display-virtio-*, virglrenderer).
# A screenshot of the session: `ssh` + grim inside the VM (the monitor's screendump of egl-headless is black).
set -euo pipefail
dir="${VM_DIR:-${SUDO_USER:+$(getent passwd "$SUDO_USER" | cut -d: -f6)/.cache/hoangducdt-vm}}"
dir="${dir:-$HOME/.cache/hoangducdt-vm}"
base="$dir/cachyos.raw" over="$dir/run.qcow2" mon="$dir/monitor.sock" port="${VM_SSH_PORT:-2222}"
code=/usr/share/edk2/x64/OVMF_CODE.4m.fd vars0=/usr/share/edk2/x64/OVMF_VARS.4m.fd
sshv() { ssh -i "$dir/key" -p "$port" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 tester@127.0.0.1 "$@"; }
monitor() { printf '%s\n' "$1" | socat - "UNIX-CONNECT:$mon" >/dev/null; }

# what a step needs, said up front with the package to install — a fresh machine lacked sgdisk /
# pacstrap / qemu-img, a kernel upgraded but not booted yet has no loop module (losetup: "No such file
# or directory"), run lacked QEMU's display modules (2026-12-10, audit 6)
needs() {
    local miss=() c p
    for c in "$@"; do p="${c#*:}"; c="${c%%:*}"; command -v "$c" >/dev/null || miss+=("$p"); done
    [ ${#miss[@]} -eq 0 ] || { echo "vm-cachyos: missing — install: sudo pacman -S --needed ${miss[*]}" >&2; exit 2; }
}
build() {
    [ "$(id -u)" = 0 ] || { echo "build: as root" >&2; exit 2; }
    local owner="${SUDO_USER:-root}" uuid f
    # The VM folder is the user's (~/.cache): root never writes in it — a link there (pacstrap.log ->
    # /etc/shadow) would have root write through it. Root builds in a folder of its own; the user
    # copies the result in at the end (audit 5 R2#8)
    for f in "$dir" "$base" "$over" "$dir/pacstrap.log" "$dir/key" "$dir/key.pub" "$dir/vars0.fd" "$dir/vars.fd"; do
        [ ! -L "$f" ] || { echo "build: $f is a symbolic link — refused" >&2; exit 1; }
    done
    # (after the links: those are refused whatever the machine has — CI 2026-12-11)
    needs sgdisk:gptfdisk pacstrap:arch-install-scripts qemu-img:qemu-img mkfs.fat:dosfstools mkfs.btrfs:btrfs-progs limine:limine
    if ! [ -d "/lib/modules/$(uname -r)" ] && ! grep -qw loop /proc/modules; then
        echo "build: the running kernel's modules are gone (upgraded, not booted yet: no loop device) — reboot first" >&2; exit 2
    fi
    asown() { if [ "$owner" = root ]; then "$@"; else runuser -u "$owner" -- "$@"; fi; }
    asown mkdir -p "$dir"; asown rm -f "$base" "$over"
    work="$(mktemp -d /var/tmp/hoangducdt-vm.XXXXXXXXXX)" loop1="" loop2="" mnt=""
    local wbase="$work/cachyos.raw"
    # (on failure: the pacstrap log handed to the user, root's folder removed)
    trap '[ -z "$mnt" ] || { umount -R "$mnt" 2>/dev/null; rmdir "$mnt" 2>/dev/null; }
        [ -z "$loop1" ] || losetup -d "$loop1" "$loop2" 2>/dev/null
        [ ! -f "$work/pacstrap.log" ] || { chmod 711 "$work"; chown "$owner:" "$work/pacstrap.log"; asown cp "$work/pacstrap.log" "$dir/pacstrap.log"; }
        rm -rf "$work"' EXIT
    truncate -s 40G "$wbase"
    sgdisk -o -n1:0:+1G -t1:ef00 -n2:0:0 -t2:8300 "$wbase" >/dev/null   # (-q writes nothing, exit 0)
    # one loop device per partition, by offset (losetup -P gives no partition nodes when the loop
    # module has max_part=0)
    local first2 last2; first2="$(sgdisk -i 2 "$wbase" | awk '/^First sector/ { print $3 }')"
    last2="$(sgdisk -i 2 "$wbase" | awk '/^Last sector/ { print $3 }')"   # (the backup GPT sits after it)
    loop1="$(losetup -f --show -o $((2048 * 512)) --sizelimit $(((first2 - 2048) * 512)) "$wbase")"
    loop2="$(losetup -f --show -o $((first2 * 512)) --sizelimit $(((last2 - first2 + 1) * 512)) "$wbase")"; mnt="$(mktemp -d)"
    mkfs.fat -F32 -n EFI "$loop1" >/dev/null; mkfs.btrfs -q -f -L cachyos "$loop2"
    mount "$loop2" "$mnt"
    for s in @ @home @root @srv @cache @tmp @log; do btrfs -q subvolume create "$mnt/$s"; done
    umount "$mnt"
    local o=compress=zstd,noatime
    mount -o "subvol=@,$o" "$loop2" "$mnt"
    mkdir -p "$mnt"/{home,root,srv,var/cache,var/tmp,var/log,boot}
    mount -o "subvol=@home,$o" "$loop2" "$mnt/home"; mount -o "subvol=@root,$o" "$loop2" "$mnt/root"
    mount -o "subvol=@srv,$o" "$loop2" "$mnt/srv"; mount -o "subvol=@cache,$o" "$loop2" "$mnt/var/cache"
    mount -o "subvol=@tmp,$o" "$loop2" "$mnt/var/tmp"; mount -o "subvol=@log,$o" "$loop2" "$mnt/var/log"
    mount "$loop1" "$mnt/boot"
    chmod 750 "$mnt/root"; chmod 1777 "$mnt/var/tmp"
    pacstrap -K -C /etc/pacman.conf "$mnt" base base-devel mkinitcpio linux-cachyos btrfs-progs limine efibootmgr \
        cachyos-keyring cachyos-mirrorlist cachyos-v3-mirrorlist cachyos-v4-mirrorlist cachyos-settings \
        networkmanager openssh sudo nano fish cachyos-fish-config git less > "$work/pacstrap.log" 2>&1 \
        || echo "vm-cachyos: pacstrap reported an error (a hook in the chroot) — checked below" >&2
    if ! [ -x "$mnt/usr/bin/sshd" ] || ! compgen -G "$mnt/usr/lib/modules/*/vmlinuz" >/dev/null; then echo "vm-cachyos: pacstrap failed" >&2; exit 1; fi
    cp /etc/pacman.conf "$mnt/etc/pacman.conf"
    # (CachyOS's installer writes /etc/os-release itself — no package owns it: this machine's copy)
    rm -f "$mnt/etc/os-release"; cp /etc/os-release "$mnt/etc/os-release"
    genfstab -U "$mnt" >> "$mnt/etc/fstab"
    uuid="$(blkid -s UUID -o value "$loop2")"
    # shellcheck disable=SC2016 # expanded inside the chroot
    arch-chroot "$mnt" bash -euo pipefail -c '
        echo cachyvm > /etc/hostname
        ln -sf /usr/share/zoneinfo/UTC /etc/localtime
        sed -i "s/^#en_US.UTF-8/en_US.UTF-8/" /etc/locale.gen; locale-gen >/dev/null; echo LANG=en_US.UTF-8 > /etc/locale.conf
        echo KEYMAP=us > /etc/vconsole.conf
        # (tester'"'"'s password for the console only: ssh takes the key made below, root has none)
        useradd -m -G wheel -s /usr/bin/fish tester; echo tester:tester | chpasswd; passwd -l root >/dev/null
        # (no password: tests run over ssh without a TTY — the installer asking for sudo is not what is tested here)
        echo "%wheel ALL=(ALL:ALL) NOPASSWD: ALL" > /etc/sudoers.d/10-wheel; chmod 440 /etc/sudoers.d/10-wheel
        mkdir -p /etc/ssh/sshd_config.d
        printf "%s\n" "PasswordAuthentication no" "KbdInteractiveAuthentication no" "PermitRootLogin no" > /etc/ssh/sshd_config.d/10-vm.conf
        grep -q "^Include /etc/ssh/sshd_config.d/" /etc/ssh/sshd_config || sed -i "1i Include /etc/ssh/sshd_config.d/*.conf" /etc/ssh/sshd_config
        systemctl enable NetworkManager sshd >/dev/null 2>&1
        # (built in a chroot: autodetect would keep only this machine'"'"'s modules)
        sed -i "s/^MODULES=.*/MODULES=(virtio_blk virtio_pci virtio_gpu btrfs)/; s/ autodetect//" /etc/mkinitcpio.conf
        # (the initcpio hook does not run inside pacstrap: kernel + image by hand)
        k=$(ls /usr/lib/modules | head -n1); cp "/usr/lib/modules/$k/vmlinuz" /boot/vmlinuz-linux-cachyos
        mkinitcpio -k "$k" -g /boot/initramfs-linux-cachyos.img >/dev/null 2>&1
        mkdir -p /boot/EFI/BOOT; cp /usr/share/limine/BOOTX64.EFI /boot/EFI/BOOT/'
    cat > "$mnt/boot/limine.conf" <<EOF
timeout: 1
/CachyOS
    protocol: linux
    path: boot():/vmlinuz-linux-cachyos
    cmdline: root=UUID=$uuid rootflags=subvol=@ rw console=tty0 console=ttyS0
    module_path: boot():/initramfs-linux-cachyos.img
EOF
    ssh-keygen -q -t ed25519 -N "" -f "$work/key" >/dev/null 2>&1
    install -d -m 700 -o 1000 -g 1000 "$mnt/home/tester/.ssh"
    install -m 600 -o 1000 -g 1000 "$work/key.pub" "$mnt/home/tester/.ssh/authorized_keys"
    # (pacman's keyring left a gpg-agent running inside: the mount stays busy)
    gpgconf --homedir "$mnt/etc/pacman.d/gnupg" --kill all 2>/dev/null || true
    fuser -km "$mnt" 2>/dev/null || true; sleep 1
    sync; umount -R "$mnt"; losetup -d "$loop1" "$loop2"; rmdir "$mnt"; mnt="" loop1=""
    # handed to the user: its own copy into its own folder (sparse: the disk is mostly holes)
    chmod 711 "$work"; chown "$owner:" "$work"/{cachyos.raw,key,key.pub,pacstrap.log}
    asown cp --sparse=always "$wbase" "$base"
    for f in key key.pub pacstrap.log; do asown cp "$work/$f" "$dir/$f"; done
    asown cp "$vars0" "$dir/vars0.fd"
    rm -rf "$work"; trap - EXIT
    echo "vm-cachyos: built $base"
}

run() {
    [ -f "$base" ] || { echo "run: build first" >&2; exit 2; }
    # (a VM still running: its overlay is not removed under it)
    if [ -f "$dir/qemu.pid" ] && kill -0 "$(cat "$dir/qemu.pid")" 2>/dev/null; then echo "run: the VM still runs (dev/vm-cachyos.sh stop first)" >&2; exit 2; fi
    needs qemu-system-x86_64:qemu-system-x86 socat:socat
    # the GPU the VM gets (virtio-vga-gl + egl-headless) comes in QEMU's display modules
    if [ "${VM_GL:-1}" = 1 ] && ! grep -qw egl-headless < <(qemu-system-x86_64 -display help 2>/dev/null); then
        echo "run: QEMU has no egl-headless display — install: sudo pacman -S --needed qemu-ui-egl-headless qemu-ui-opengl qemu-hw-display-virtio-gpu qemu-hw-display-virtio-gpu-gl qemu-hw-display-virtio-vga qemu-hw-display-virtio-vga-gl qemu-hw-display-virtio-gpu-pci qemu-hw-display-virtio-gpu-pci-gl virglrenderer (or VM_GL=0)" >&2; exit 2
    fi
    [ "${1:-}" = --keep ] && [ -f "$over" ] || { rm -f "$over"; qemu-img create -q -f qcow2 -b "$base" -F raw "$over"; cp "$dir/vars0.fd" "$dir/vars.fd"; }
    local gpu=(-device virtio-vga-gl -display egl-headless)
    [ "${VM_GL:-1}" = 1 ] || gpu=(-device virtio-vga -display none)
    rm -f "$mon"
    qemu-system-x86_64 -name cachyvm -enable-kvm -machine q35 -cpu host -smp "${VM_CPUS:-6}" -m "${VM_MEM:-8G}" \
        -drive "if=pflash,format=raw,readonly=on,file=$code" -drive "if=pflash,format=raw,file=$dir/vars.fd" \
        -drive "file=$over,format=qcow2,if=virtio" "${gpu[@]}" \
        -device virtio-keyboard-pci -device virtio-tablet-pci \
        -nic "user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:$port-:22" \
        -monitor "unix:$mon,server,nowait" -serial "file:$dir/serial.log" -daemonize -pidfile "$dir/qemu.pid"
    for _ in $(seq 60); do sshv true 2>/dev/null && { echo "vm-cachyos: up (ssh -p $port)"; return 0; }; sleep 3; done
    echo "vm-cachyos: no ssh after 3 min (see $dir/serial.log)" >&2; return 1
}

case "${1:-}" in
    build) build ;;
    run) shift; run "$@" ;;
    ssh) shift; sshv "$@" ;;
    put) shift; scp -i "$dir/key" -P "$port" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -r "$@" tester@127.0.0.1: ;;
    # (egl-headless, VM_GL=1: the monitor writes no screendump — said, not magick's "unable to open")
    shot) out="${2:?out.png}"; rm -f "$dir/shot.ppm"; monitor "screendump $dir/shot.ppm"; sleep 1
          [ -s "$dir/shot.ppm" ] || { echo "shot: no screendump from the VM's monitor — with VM_GL=1 (egl-headless) the console can't be captured: take it inside the session (dev/vm-cachyos.sh ssh 'grim /tmp/s.png', then scp), or run the VM with VM_GL=0" >&2; exit 2; }
          magick "$dir/shot.ppm" "$out" ;;
    key) shift; for k; do monitor "sendkey $k"; sleep 0.1; done ;;
    # (the VM already off after the powerdown: kill finds nothing — not an error, the pid file goes)
    stop) monitor "system_powerdown" 2>/dev/null || true; sleep 5; { [ -f "$dir/qemu.pid" ] && kill "$(cat "$dir/qemu.pid")" 2>/dev/null; } || true; rm -f "$dir/qemu.pid" ;;
    *) sed -n '2,20p' "$0"; exit 2 ;;
esac
