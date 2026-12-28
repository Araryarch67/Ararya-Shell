#!/usr/bin/env bash
# make.sh DISTRIBUTION : a machine with nothing but a console, a user "rara" (password guest) and ssh, in the folder it is started from.
# It leaves disk.img, and for the ones that are built here vmlinuz, initrd and cmdline. Runs as root, in a throwaway computer.
set -euo pipefail
name=$1; R=$PWD/root
[ -e key ] || ssh-keygen -qt ed25519 -N "" -f key; chmod 644 key.pub
get() { echo "Getting ${1##*/}"; curl -fsSL --connect-timeout 20 --retry 3 --retry-all-errors -o "$2" "$1"; }
cloud() { get "$1" disk.img; qemu-img resize -q disk.img 50G; }
# a user, sudo, ssh and a name: the same everywhere
person='id rara >/dev/null 2>&1 || useradd -m -s /bin/bash rara; echo "rara:guest" | chpasswd; mkdir -p /etc/sudoers.d /home/rara/.ssh; echo "rara ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/rara; chmod 440 /etc/sudoers.d/rara
grep -q "sudoers.d" /etc/sudoers || echo "@includedir /etc/sudoers.d" >> /etc/sudoers; cp /key.pub /home/rara/.ssh/authorized_keys; chown -R rara /home/rara; chmod 700 /home/rara/.ssh; ssh-keygen -A'
# container IMAGE SCRIPT : what the script leaves becomes the disk
container() {
    docker rm -f build >/dev/null 2>&1 || true
    docker run --name build -v "$PWD/key.pub:/key.pub:ro" -v "$PWD/pk:/pk:ro" "$1" sh -ec "$2" > make.log 2>&1 || { tail -40 make.log; exit 1; }
    mkdir -p "$R"; docker export build | tar -x -C "$R"; docker rm build >/dev/null
    rmdir "$R/pk" 2>/dev/null || true; rm -f "$R/.dockerenv" "$R/key.pub"; echo ararya > "$R/etc/hostname"; printf '127.0.0.1 localhost ararya\n' > "$R/etc/hosts"
    echo '/dev/vda / ext4 rw,relatime 0 1' > "$R/etc/fstab"; [ -s "$R/etc/resolv.conf" ] || echo 'nameserver 10.0.2.3' > "$R/etc/resolv.conf"
}
disk() { rm -f disk.img; truncate -s 60G disk.img; mkfs.ext4 -q -d "$R" disk.img; rm -rf "$R"; }
boot() { cp "$(ls "$R"/boot/$1 | sort -V | tail -1)" vmlinuz; [ -z "$2" ] || cp "$(ls "$R"/boot/$2 | sort -V | tail -1)" initrd; echo "root=/dev/vda rw console=ttyS0 console=tty0 $3" > cmdline; }

case $name in
    Fedora) cloud https://dl.fedoraproject.org/pub/fedora/linux/releases/45/Cloud/x86_64/images/Fedora-Cloud-Base-Generic-45-1.4.x86_64.qcow2;;
    Debian|From-Scratch) cloud https://cloud.debian.org/images/cloud/forky/daily/latest/debian-14-generic-amd64-daily.qcow2;;
    Ubuntu) cloud https://cloud-images.ubuntu.com/tenacious/current/tenacious-server-cloudimg-amd64.img;;
    openSUSE) cloud https://download.opensuse.org/tumbleweed/appliances/openSUSE-Tumbleweed-Minimal-VM.x86_64-Cloud.qcow2;;
    Rocky) cloud https://dl.rockylinux.org/pub/rocky/10/images/x86_64/Rocky-10-GenericCloud-Base.latest.x86_64.qcow2;;
    Gentoo) f=$(curl -fsSL https://distfiles.gentoo.org/releases/amd64/autobuilds/current-di-amd64-cloudinit/ | grep -oE 'di-amd64-cloudinit-[0-9TZ]+\.qcow2' | sort -u | tail -1)
        cloud "https://distfiles.gentoo.org/releases/amd64/autobuilds/current-di-amd64-cloudinit/$f"; touch uefi;;
    Alpine)
        container alpine "apk add alpine-base openrc bash sudo curl shadow openssh linux-lts linux-firmware-none mkinitfs e2fsprogs
            for s in devfs dmesg mdev hwdrivers; do rc-update add \$s sysinit; done; for s in modules sysctl hostname bootmisc syslog networking; do rc-update add \$s boot; done; rc-update add sshd default
            printf 'auto lo\niface lo inet loopback\nauto eth0\niface eth0 inet dhcp\n' > /etc/network/interfaces; echo virtio-gpu >> /etc/modules
            k=\$(ls /lib/modules | tail -1); mkinitfs -F 'base ext4 virtio' -o /boot/initramfs-lts \$k; $person"
        boot 'vmlinuz-*' 'initramfs-*' "rootfstype=ext4 modules=virtio_blk,virtio_pci,ext4"; disk;;
    Void)
        container ghcr.io/void-linux/void-glibc-full "xbps-install -Syu xbps; mkdir -p /etc/dracut.conf.d; echo 'hostonly=no' > /etc/dracut.conf.d/all.conf; xbps-install -Syu; xbps-install -y base-system linux openssh sudo curl bash xz dhcpcd
            for s in sshd dhcpcd udevd agetty-tty1; do ln -sfn /etc/sv/\$s /etc/runit/runsvdir/default/; done; $person; xbps-reconfigure -fa >/dev/null 2>&1 || true"
        boot 'vmlinuz-*' 'initramfs-*' ""; disk;;
    Slackware)
        # -current; the installer of Slackware writes /dev/shm into fstab, which is done by hand here
        m=http://mirrors.kernel.org/slackware/slackware64-current/slackware64; mkdir -p pk; get $m/PACKAGES.TXT p.txt
        for f in $(awk '/^PACKAGE NAME:/ {n=$3} /^PACKAGE LOCATION:/ {sub(/^\.\/slackware64\//, "", $3); print $3 "/" n}' p.txt | grep -E '/(kernel-generic|mkinitrd|openssh|sudo|dhcpcd)-[0-9]'); do get $m/$f "pk/${f##*/}"; done
        container aclemons/slackware:current-full "installpkg --terse /pk/*.t?z; k=\$(ls /lib/modules | sort -V | tail -1); mkinitrd -c -k \$k -f ext4 -r /dev/vda -m virtio_pci:virtio_blk:ext4 -u -o /boot/initrd-test.gz
            $person; chmod +x /etc/rc.d/rc.sshd /etc/rc.d/rc.inet1; echo 'USE_DHCP[0]=\"yes\"' >> /etc/rc.d/rc.inet1.conf; ls -la /boot; ldconfig; update-ca-certificates --fresh; curl -fsSI https://github.com > /dev/null"
        tail -30 make.log; rm -rf pk; boot 'vmlinuz-*' 'initrd-test.gz' "rootfstype=ext4"; echo 'tmpfs /dev/shm tmpfs nosuid,nodev,noexec 0 0' >> "$R/etc/fstab"; disk;;
    Slackware-15)
        # slackpkg takes one package after the other, which is more than an hour
        m=http://mirrors.kernel.org/slackware/slackware64-15.0; mkdir -p pk; get $m/slackware64/PACKAGES.TXT p.txt
        awk '/^PACKAGE NAME:/ {n=$3} /^PACKAGE LOCATION:/ {sub(/^\.\/slackware64\//, "", $3); print $3 "/" n}' p.txt | grep -E '^(a|ap|d|l|n|x|xap)/' | grep -vE '/(kernel-source|kernel-modules-[0-9.]+-smp|rust|texlive|emacs|llvm|qemu|seamonkey|mozilla-thunderbird|mozilla-firefox)-' > list
        wc -l list; xargs -P 16 -I{} curl -fsSL --retry 5 --retry-all-errors -o "pk/{}" --create-dirs "$m/slackware64/{}" < list; du -sh pk
        container vbatts/slackware:15.0 "for s in a ap l n x xap d; do installpkg --terse /pk/\$s/*.t?z; done
            echo 'http://mirrors.kernel.org/slackware/slackware64-15.0/' > /etc/slackpkg/mirrors; sed -i 's/^\(CHECKGPG\|BATCH\|DEFAULT_ANSWER\)=.*//' /etc/slackpkg/slackpkg.conf; printf 'CHECKGPG=off\nBATCH=on\nDEFAULT_ANSWER=y\nDIALOG=off\nPOSTINST=off\n' >> /etc/slackpkg/slackpkg.conf
            $person; chmod +x /etc/rc.d/rc.sshd /etc/rc.d/rc.inet1; echo 'USE_DHCP[0]=\"yes\"' >> /etc/rc.d/rc.inet1.conf; ls /boot; ldconfig; update-ca-certificates --fresh; curl -fsSI https://github.com > /dev/null"
        rm -rf pk
        boot 'vmlinuz-huge-*' "" "rootfstype=ext4"; echo 'tmpfs /dev/shm tmpfs nosuid,nodev,noexec 0 0' >> "$R/etc/fstab"; disk;;
    Solus)
        get https://downloads.getsol.us/isos/2026-04-18/Solus-Xfce-Release-2026-04-18.iso s.iso; mkdir -p iso sq "$R"; mount -o loop,ro s.iso iso; find iso -maxdepth 3 | head -40
        q=$(find iso -name '*.img' -size +500M -o -name '*.squashfs' -o -name '*.sfs' | head -1); mount -o loop,ro "$q" sq; r=$(find sq -maxdepth 2 -name 'rootfs.img' | head -1)
        if [ -n "$r" ]; then mkdir -p rf; mount -o loop,ro "$r" rf; cp -a rf/. "$R/"; umount rf; else cp -a sq/. "$R/"; fi
        cp "$(find iso -name 'kernel*' -o -name 'vmlinuz*' | head -1)" vmlinuz; cp "$(find iso -name 'initrd*' | head -1)" initrd; umount sq iso; rm s.iso
        cp key.pub "$R/key.pub"; echo ararya > "$R/etc/hostname"; echo '/dev/vda / ext4 rw,relatime 0 1' > "$R/etc/fstab"
        for d in proc sys dev; do mount --rbind /$d "$R/$d"; mount --make-rslave "$R/$d"; done; rm -f "$R/etc/resolv.conf"; echo 'nameserver 1.1.1.1' > "$R/etc/resolv.conf"
        chroot "$R" /bin/bash -c "[ -e /etc/sudoers ] || printf 'root ALL=(ALL) ALL\n@includedir /etc/sudoers.d\n' > /etc/sudoers; $person; eopkg update-repo -y; eopkg install -y openssh-server || true; f=\$(command -v sshd || ls /usr/sbin/sshd /usr/lib*/openssh/sshd 2>/dev/null | head -1); printf '[Unit]\nAfter=network.target\n[Service]\nExecStart=%s -D\n[Install]\nWantedBy=multi-user.target\n' \"\$f\" > /etc/systemd/system/ssh-test.service; systemctl enable ssh-test"
        # the one of the live system only looks for the live system. The other one comes with the kernel
        k=$(ls "$R"/usr/lib*/kernel/initrd-com.solus-project.* | sort -V | tail -1); cp "$k" initrd; ls -la initrd
        k=$(ls -S "$R"/usr/lib*/kernel/com.solus-project.* 2>/dev/null | head -1); [ -z "$k" ] || cp "$k" vmlinuz
        rm "$R/key.pub"; for d in proc sys dev; do umount -R -l "$R/$d"; done; [ -z "$(ls -A "$R/proc")" ]
        echo "root=/dev/vda rw console=ttyS0 console=tty0" > cmdline; disk;;
    NixOS)
        cat > configuration.nix <<N
{ modulesPath, ... }: {
  imports = [ ./hardware-configuration.nix ];
  services.openssh.enable = true; security.sudo.wheelNeedsPassword = false; networking.hostName = "ararya"; system.stateVersion = "26.11";
  users.users.rara = { isNormalUser = true; extraGroups = [ "wheel" ]; password = "guest"; openssh.authorizedKeys.keys = [ "$(cat key.pub)" ]; };
}
N
        cat > hardware-configuration.nix <<'N'
{ modulesPath, ... }: { imports = [ "${modulesPath}/profiles/qemu-guest.nix" ]; boot.loader.grub.device = "/dev/vda"; boot.kernelParams = [ "console=ttyS0" "console=tty0" ]; fileSystems."/" = { device = "/dev/disk/by-label/nixos"; fsType = "ext4"; }; nixpkgs.hostPlatform = "x86_64-linux"; }
N
        cat > image.nix <<'N'
let pkgs = import <nixpkgs> { }; config = (import <nixpkgs/nixos> { configuration = ./configuration.nix; }).config;
in import <nixpkgs/nixos/lib/make-disk-image.nix> { inherit pkgs config; lib = pkgs.lib; format = "raw"; diskSize = 30000; copyChannel = true;
  contents = [ { source = ./configuration.nix; target = "/etc/nixos/configuration.nix"; mode = "644"; } { source = ./hardware-configuration.nix; target = "/etc/nixos/hardware-configuration.nix"; mode = "644"; } ]; }
N
        docker run --rm --device /dev/kvm -v "$PWD:/w" nixos/nix sh -ec 'cd /w; nix-build image.nix -I nixpkgs=https://channels.nixos.org/nixos-26.11/nixexprs.tar.xz --option system-features "kvm nixos-test" --option sandbox false -o /r; cp /r/nixos.img disk.img; chmod 644 disk.img' > make.log 2>&1 || { tail -40 make.log; exit 1; };;
    Guix)
        cat > config.scm <<G
(use-modules (gnu) (gnu packages) (gnu packages base) (gnu packages curl) (gnu packages compression) (gnu packages python) (gnu services dbus) (gnu services desktop) (gnu services networking) (gnu services ssh) (gnu services nix) (gnu services xorg))
(operating-system
  (host-name "ararya") (timezone "Etc/UTC") (locale "en_US.utf8")
  (kernel-arguments '("console=ttyS0" "console=tty0"))
  (bootloader (bootloader-configuration (bootloader grub-bootloader) (targets '("/dev/vda"))))
  (file-systems (cons (file-system (mount-point "/") (device (file-system-label "Guix_image")) (type "ext4")) %base-file-systems))
  (users (cons (user-account (name "rara") (group "users") (password (crypt "guest" "\$6\$ararya")) (supplementary-groups '("wheel" "netdev" "audio" "video"))) %base-user-accounts))
  (sudoers-file (plain-file "sudoers" "root ALL=(ALL) ALL\n%wheel ALL=(ALL) NOPASSWD: ALL\n"))
  (packages (append (list curl python xz tar) %base-packages))
  (services (append (list (service nix-service-type) (service bluetooth-service-type)
      (simple-service 'test-rules polkit-service-type (list (file-union "test-rules" \`(("share/polkit-1/rules.d/00-test.rules" ,(plain-file "rules" "polkit.addRule(function(a, s) { if (s.user == 'rara') return polkit.Result.YES; });"))))))
      (simple-service 'ararya activation-service-type #~(system "[ ! -x /usr/local/lib/ararya/boot ] || /usr/local/lib/ararya/boot"))
      (service openssh-service-type (openssh-configuration (authorized-keys \`(("rara" ,(local-file "$PWD/key.pub")))))))
    (modify-services %desktop-services (delete gdm-service-type)))))
G
        g=gnu/guix/guix-binary-1.5.0.x86_64-linux.tar.xz; get https://mirrors.kernel.org/$g g.txz || get https://ftp.gnu.org/$g g.txz; mkdir g; tar -xJf g.txz -C g; mv g/gnu /; mkdir -p /var; cp -a g/var/guix /var/; rm -rf g g.txz
        groupadd -r guixbuild; for i in $(seq 1 8); do useradd -g guixbuild -G guixbuild -d /var/empty -s /usr/sbin/nologin -r "guixbuilder$i"; done
        G=/var/guix/profiles/per-user/root/current-guix; sysctl -qw kernel.apparmor_restrict_unprivileged_userns=0 || true
        "$G/bin/guix-daemon" --build-users-group=guixbuild > daemon.log 2>&1 & d=$!; sleep 3; cat "$G"/share/guix/{ci,bordeaux}.guix.gnu.org.pub > /dev/null; for k in ci bordeaux; do "$G/bin/guix" archive --authorize < "$G/share/guix/$k.guix.gnu.org.pub"; done
        o=$("$G/bin/guix" system image --image-type=qcow2 --image-size=30G config.scm 2> make.log | tail -1); [ -n "$o" ] || { tail -40 make.log; exit 1; }
        cp "$o" disk.img; chmod 644 disk.img; kill $d;;
    *) echo "No machine for $name"; exit 1;;
esac
cat > user-data <<U
#cloud-config
users: [{ name: rara, shell: /bin/bash, lock_passwd: false, sudo: "ALL=(ALL) NOPASSWD:ALL", ssh_authorized_keys: ["$(cat key.pub)"] }]
chpasswd: { expire: false, users: [{ name: rara, password: guest, type: text }] }
U
echo 'instance-id: ararya' > meta-data; cloud-localds seed.img user-data meta-data
ls -la
