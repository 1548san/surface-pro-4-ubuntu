#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ALL_MODE=0
OPT_HIBERNATE=0
OPT_MITIGATIONS=0
OPT_NO_AUTO_UPDATES=0

for arg in "$@"; do
    case "$arg" in
        --all) ALL_MODE=1 ;;
        --full)
            ALL_MODE=1
            OPT_HIBERNATE=1
            OPT_MITIGATIONS=1
            OPT_NO_AUTO_UPDATES=1
            ;;
        --setup-hibernate) OPT_HIBERNATE=1 ;;
        --enable-mitigations-off) OPT_MITIGATIONS=1 ;;
        --disable-auto-updates) OPT_NO_AUTO_UPDATES=1 ;;
        -h|--help)
            cat <<'USAGE'
Usage: ./install.sh [OPTIONS]

Options:
  --all                     Install all standard modules (1-7) non-interactively
  --full                    Exact 1:1 reference setup (--all + hibernate + mitigations=off + no-auto-updates)
  --setup-hibernate         Create 4.5G zero-filled /swap.img and enable 30m suspend-then-hibernate
  --enable-mitigations-off  Add mitigations=off to GRUB (optional Skylake perf boost)
  --disable-auto-updates    Disable APT auto-updates & hold Snap refreshes forever
  -h, --help                Show this help
USAGE
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 2
            ;;
    esac
done

if [ "$(id -u)" -eq 0 ]; then
    echo "Error: Do not run this script with sudo. Run ./install.sh as your normal desktop user." >&2
    exit 1
fi

ask() {
    local prompt="$1"
    if [ "$ALL_MODE" -eq 1 ]; then
        return 0
    fi
    read -r -p "$prompt [Y/n] " ans
    case "${ans:-Y}" in
        [Yy]*) return 0 ;;
        *) return 1 ;;
    esac
}

echo "=== Surface Pro 4 Ubuntu Tuning Installer ==="
if ! uname -r | grep -qi "surface"; then
    echo "Note: Current kernel ($(uname -r)) is not linux-surface."
    echo "      Install linux-surface first for full touchscreen and hardware support."
fi
echo "Requesting sudo privileges..."
sudo -v

# 1. Wi-Fi stability & suspend hook
if ask "1/8 Install Wi-Fi fixes (Marvell 88W8897 powersave off, ASPM L1.2 off, suspend hook)?"; then
    echo "-> Installing Wi-Fi module..."
    sudo mkdir -p /etc/NetworkManager/conf.d /etc/modprobe.d /etc/udev/rules.d /usr/lib/systemd/system-sleep
    sudo cp "$REPO_DIR/wifi/zz-wifi-powersave-off.conf" /etc/NetworkManager/conf.d/
    sudo cp "$REPO_DIR/wifi/mwifiex.conf" /etc/modprobe.d/
    sudo cp "$REPO_DIR/wifi/99-mwifiex-aspm.rules" /etc/udev/rules.d/
    sudo install -m 755 "$REPO_DIR/wifi/99-surface-wifi" /usr/lib/systemd/system-sleep/99-surface-wifi

    sudo nmcli general reload 2>/dev/null || true
    WIFI_DEV=$(nmcli -t -f DEVICE,TYPE dev 2>/dev/null | awk -F: '$2=="wifi"{print $1; exit}')
    if [ -n "${WIFI_DEV:-}" ] && command -v iw >/dev/null 2>&1; then
        sudo iw dev "$WIFI_DEV" set power_save off 2>/dev/null || true
    fi
fi

# 2. Audio (ALC298 mic fix + PipeWire native 20-band Speaker EQ)
if ask "2/8 Install Audio fixes (ALC298 phantom jack/suspend COEF fix + PipeWire 20-band Speaker EQ)?"; then
    echo "-> Installing Audio & Speaker EQ module..."
    sudo mkdir -p /lib/firmware /etc/modprobe.d /usr/local/sbin /etc/systemd/system /usr/lib/systemd/system-sleep
    sudo cp "$REPO_DIR/audio/alc298-surface.fw" /lib/firmware/
    sudo cp "$REPO_DIR/audio/snd-hda-intel-surface.conf" /etc/modprobe.d/
    sudo install -m 755 "$REPO_DIR/audio/alc298-suspend-fix.py" /usr/local/sbin/alc298-suspend-fix.py
    sudo cp "$REPO_DIR/audio/alc298-save-boot-state.service" /etc/systemd/system/
    sudo install -m 755 "$REPO_DIR/audio/99-surface-audio" /usr/lib/systemd/system-sleep/99-surface-audio
    sudo systemctl daemon-reload
    sudo systemctl enable alc298-save-boot-state.service

    mkdir -p "$HOME/.config/pipewire/pipewire.conf.d" "$HOME/.local/bin" "$HOME/.config/systemd/user"
    cp "$REPO_DIR/audio/10-speaker-eq.conf" "$HOME/.config/pipewire/pipewire.conf.d/"
    cp "$REPO_DIR/audio/11-headphone-raw.conf" "$HOME/.config/pipewire/pipewire.conf.d/"
    install -m 755 "$REPO_DIR/audio/speaker-eq-autoswitch.py" "$HOME/.local/bin/speaker-eq-autoswitch.py"
    cp "$REPO_DIR/audio/speaker-eq-autoswitch.service" "$HOME/.config/systemd/user/"
    gsettings set org.gnome.desktop.sound allow-volume-above-100-percent false 2>/dev/null || true
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user restart pipewire pipewire-pulse wireplumber 2>/dev/null || true
    sleep 2
    python3 - <<'PY'
import json, subprocess
try:
    nodes = json.loads(subprocess.check_output(['pw-dump'], text=True))
    hw_id = eq_id = hp_id = None
    route = ""
    for obj in nodes:
        info = obj.get('info') or {}
        props = info.get('props') or {}
        name = props.get('node.name')
        if name == 'alsa_output.pci-0000_00_1f.3.analog-stereo':
            hw_id = obj.get('id')
        elif name == 'speaker_eq_sink':
            eq_id = obj.get('id')
        elif name == 'headphone_raw_sink':
            hp_id = obj.get('id')
        elif props.get('device.name') == 'alsa_card.pci-0000_00_1f.3':
            for r in (info.get('params') or {}).get('Route') or []:
                if r.get('direction') == 'Output':
                    route = (r.get('name') or '').lower()
                    break
    if hp_id is not None:
        subprocess.run(['wpctl', 'set-volume', str(hp_id), '0.40'], check=False)
    target_id = hp_id if ('headphone' in route and hp_id is not None) else eq_id
    if target_id is not None:
        subprocess.run(['wpctl', 'set-default', str(target_id)], check=False)
    if hw_id is not None:
        subprocess.run(['wpctl', 'set-mute', str(hw_id), '0'], check=False)
        subprocess.run(['wpctl', 'set-volume', str(hw_id), '1.0'], check=False)
except Exception:
    pass
PY
    systemctl --user enable --now speaker-eq-autoswitch.service 2>/dev/null || true
fi

# 3. Touchscreen (iptsd tuning)
if ask "3/8 Install Touchscreen tuning (iptsd stability + raw IPTS ignore rule)?"; then
    echo "-> Installing Touchscreen module..."
    sudo mkdir -p /etc/iptsd.d /etc/udev/rules.d
    sudo cp "$REPO_DIR/touch/90-touch-stability.conf" /etc/iptsd.d/
    sudo cp "$REPO_DIR/touch/99-ignore-raw-ipts.rules" /etc/udev/rules.d/
    sudo systemctl restart 'iptsd@*' 2>/dev/null || true
fi

# 4. Power button + 3-tier automatic RAPL/GPU/C-state/ASPM profile
if ask "4/8 Install Power button (short=lock, long=shutdown) & 3-tier auto AC/Battery performance profile?"; then
    echo "-> Installing Power & Performance module..."
    sudo mkdir -p /usr/local/sbin /etc/systemd/system /etc/systemd/logind.conf.d /etc/udev/rules.d /etc/tmpfiles.d /usr/lib/systemd/system-sleep
    sudo install -m 755 "$REPO_DIR/power/surface-power-button.py" /usr/local/sbin/surface-power-button.py
    sudo cp "$REPO_DIR/power/surface-power-button.service" /etc/systemd/system/
    sudo cp "$REPO_DIR/power/99-surface-power-button.conf" /etc/systemd/logind.conf.d/
    gsettings set org.gnome.settings-daemon.plugins.power power-button-action 'nothing' 2>/dev/null || true
    gsettings set org.gnome.settings-daemon.plugins.power ambient-enabled false 2>/dev/null || true
    gsettings set org.gnome.settings-daemon.plugins.power idle-dim false 2>/dev/null || true
    gsettings set org.gnome.desktop.session idle-delay 300 2>/dev/null || true
    gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-battery-timeout 900 2>/dev/null || true
    gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout 3600 2>/dev/null || true

    sudo install -m 755 "$REPO_DIR/power/auto-power-profile.sh" /usr/local/sbin/auto-power-profile.sh
    sudo cp "$REPO_DIR/power/auto-power-profile.service" /etc/systemd/system/
    sudo cp "$REPO_DIR/power/auto-power-profile.timer" /etc/systemd/system/
    sudo cp "$REPO_DIR/power/99-auto-power-profile.rules" /etc/udev/rules.d/
    sudo install -m 755 "$REPO_DIR/power/99-auto-power-profile" /usr/lib/systemd/system-sleep/99-auto-power-profile
    sudo cp "$REPO_DIR/power/99-intel-hwp-boost.conf" /etc/tmpfiles.d/
    sudo cp "$REPO_DIR/power/99-rapl-read.rules" /etc/udev/rules.d/

    sudo systemctl daemon-reload
    sudo systemctl enable --now surface-power-button.service auto-power-profile.timer
    sudo systemd-tmpfiles --create /etc/tmpfiles.d/99-intel-hwp-boost.conf 2>/dev/null || true
    id -Gn | grep -qw adm || sudo usermod -aG adm "$USER" 2>/dev/null || true
    sudo /usr/local/sbin/auto-power-profile.sh 2>/dev/null || true
fi

# 5. Low-RAM (zRAM zstd, KSM, sysctl), Kernel/GPU/NVMe, BBR & DoT DNS, Chrome Memory Saver
if ask "5/8 Install System tuning (zRAM zstd, KSM, BBR, DoT DNS, i915 FBC/HuC, preempt=full, Chrome Memory Saver)?"; then
    echo "-> Installing System & Memory module..."
    MISSING_PKGS=()
    dpkg -s systemd-zram-generator >/dev/null 2>&1 || MISSING_PKGS+=(systemd-zram-generator)
    dpkg -s intel-media-va-driver-non-free >/dev/null 2>&1 || MISSING_PKGS+=(intel-media-va-driver-non-free)
    if [ "${#MISSING_PKGS[@]}" -gt 0 ]; then
        echo "   Installing packages: ${MISSING_PKGS[*]}..."
        sudo apt-get update -qq && sudo apt-get install -y "${MISSING_PKGS[@]}" || true
    fi

    sudo mkdir -p /etc/systemd /etc/sysctl.d /etc/modules-load.d /etc/systemd/resolved.conf.d /etc/modprobe.d /etc/udev/rules.d /etc/tmpfiles.d /etc/systemd/journald.conf.d /etc/opt/chrome/policies/managed /etc/default/grub.d
    sudo cp "$REPO_DIR/system/zram-generator.conf" /etc/systemd/
    sudo cp "$REPO_DIR/system/99-surface-lowram-zram.conf" /etc/sysctl.d/
    sudo cp "$REPO_DIR/system/99-surface-net-perf.conf" /etc/sysctl.d/
    sudo cp "$REPO_DIR/system/bbr.conf" /etc/modules-load.d/
    sudo cp "$REPO_DIR/system/99-dot-fast-dns.conf" /etc/systemd/resolved.conf.d/
    sudo cp "$REPO_DIR/system/i915-surface.conf" /etc/modprobe.d/
    sudo cp "$REPO_DIR/system/99-nvme-readahead.rules" /etc/udev/rules.d/
    sudo cp "$REPO_DIR/system/99-ksm.conf" /etc/tmpfiles.d/
    sudo cp "$REPO_DIR/system/99-size-limit.conf" /etc/systemd/journald.conf.d/
    sudo cp "$REPO_DIR/system/99-memory-saver.json" /etc/opt/chrome/policies/managed/

    mkdir -p "$HOME/.config/systemd/user/service.d" "$HOME/.config/systemd/user/scope.d" "$HOME/.config/environment.d"
    cp "$REPO_DIR/system/user-ksm-service.conf" "$HOME/.config/systemd/user/service.d/99-ksm.conf"
    cp "$REPO_DIR/system/user-ksm-scope.conf" "$HOME/.config/systemd/user/scope.d/99-ksm.conf"
    cp "$REPO_DIR/system/90-wayland-touch.conf" "$HOME/.config/environment.d/"

    # If Google Chrome is installed, enable Wayland touch + Intel VA-API zero-copy decode
    if [ -f /usr/share/applications/google-chrome.desktop ]; then
        mkdir -p "$HOME/.local/share/applications"
        CHROME_FLAGS="--ozone-platform-hint=auto --enable-wayland-ime --wayland-text-input-version=3 --touch-events=enabled --ignore-gpu-blocklist --enable-gpu-rasterization --enable-zero-copy --enable-features=AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL,VaapiIgnoreDriverChecks,TouchpadOverscrollHistoryNavigation --disable-features=BrowserInitiatedAutomaticPictureInPicture"
        sed -E "s|^Exec=/usr/bin/google-chrome-stable|Exec=/usr/bin/google-chrome-stable ${CHROME_FLAGS}|" \
            /usr/share/applications/google-chrome.desktop > "$HOME/.local/share/applications/google-chrome.desktop"
        update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
    fi

    sudo tee /etc/default/grub.d/99-surface-perf.cfg >/dev/null <<'EOF'
GRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT preempt=full"
EOF
    sudo tee /etc/default/grub.d/99-timeout.cfg >/dev/null <<'EOF'
GRUB_TIMEOUT_STYLE=menu
GRUB_TIMEOUT=1
EOF

    sudo modprobe tcp_bbr 2>/dev/null || true
    sudo sysctl --system >/dev/null 2>&1 || true
    sudo systemd-tmpfiles --create /etc/tmpfiles.d/99-ksm.conf 2>/dev/null || true
    sudo systemctl daemon-reload
    sudo systemctl start systemd-zram-setup@zram0.service 2>/dev/null || true
    sudo systemctl restart systemd-journald systemd-resolved 2>/dev/null || true
    systemctl --user daemon-reload 2>/dev/null || true
fi

# 6. GNOME desktop polish, extensions & Dock screenshot button
if ask "6/8 Install GNOME extensions (0.6x anim speed, CPU/Watt/RAM desktop widget, OSK helpers) & Dock Screenshot button?"; then
    echo "-> Installing GNOME extensions & Dock Screenshot..."
    mkdir -p "$HOME/.local/share/gnome-shell/extensions" "$HOME/.local/share/applications"
    for ext in anim-speed@local sysmon-desktop@local osk-toggle@local osk-no-autocap@local; do
        mkdir -p "$HOME/.local/share/gnome-shell/extensions/$ext"
        cp -r "$REPO_DIR/gnome-extensions/$ext/." "$HOME/.local/share/gnome-shell/extensions/$ext/"
    done

    sudo mkdir -p /usr/local/libexec /usr/local/bin /etc/sudoers.d
    sudo install -m 755 "$REPO_DIR/screenshot/emit-prtsc.py" /usr/local/libexec/emit-prtsc.py
    sudo install -m 755 "$REPO_DIR/screenshot/system-screenshot" /usr/local/bin/system-screenshot
    cp "$REPO_DIR/screenshot/system-screenshot.desktop" "$HOME/.local/share/applications/"

    # Allow passwordless execution of emit-prtsc.py only so the Dock Screenshot button works
    SUDOERS_TARGET="%sudo"
    id -Gn | grep -qw sudo || SUDOERS_TARGET="$USER"
    printf '%s ALL=(root) NOPASSWD: /usr/local/libexec/emit-prtsc.py\n' "$SUDOERS_TARGET" | sudo tee /etc/sudoers.d/surface-screenshot >/dev/null
    sudo chmod 0440 /etc/sudoers.d/surface-screenshot
    if ! sudo visudo -cf /etc/sudoers.d/surface-screenshot >/dev/null 2>&1; then
        echo "WARNING: Invalid sudoers syntax for surface-screenshot; removing file." >&2
        sudo rm -f /etc/sudoers.d/surface-screenshot
    fi

    # GNOME HiDPI, Dock & subtle animation trims
    gsettings set org.gnome.mutter experimental-features "['scale-monitor-framebuffer', 'xwayland-native-scaling']" 2>/dev/null || true
    gsettings set org.gnome.shell.extensions.tiling-assistant enable-tile-animations false 2>/dev/null || true
    gsettings set org.gnome.shell.extensions.tiling-assistant enable-untile-animations false 2>/dev/null || true
    gsettings set org.gnome.shell.extensions.dash-to-dock transparency-mode 'FIXED' 2>/dev/null || true
    gsettings set org.gnome.shell.extensions.dash-to-dock background-opacity 0.86 2>/dev/null || true
    gsettings set org.gnome.shell.extensions.dash-to-dock animation-time 0.12 2>/dev/null || true
    gsettings set org.gnome.shell.extensions.dash-to-dock show-delay 0.12 2>/dev/null || true
    gsettings set org.gnome.shell.extensions.dash-to-dock hide-delay 0.10 2>/dev/null || true

    gsettings set org.gnome.shell disable-user-extensions false 2>/dev/null || true
    python3 - <<'PY'
import ast, subprocess
def parse_gsettings_list(raw):
    raw = raw.strip()
    if raw.startswith('@as '):
        raw = raw[4:].strip()
    return ast.literal_eval(raw) if raw else []
try:
    cur = subprocess.check_output(['gsettings', 'get', 'org.gnome.shell', 'enabled-extensions'], text=True)
    exts = parse_gsettings_list(cur)
    for e in ['anim-speed@local', 'sysmon-desktop@local', 'osk-toggle@local', 'osk-no-autocap@local']:
        if e not in exts:
            exts.append(e)
    subprocess.run(['gsettings', 'set', 'org.gnome.shell', 'enabled-extensions', str(exts)], check=False)
except Exception:
    pass
try:
    cur = subprocess.check_output(['gsettings', 'get', 'org.gnome.shell', 'favorite-apps'], text=True)
    apps = parse_gsettings_list(cur)
    if 'system-screenshot.desktop' not in apps:
        apps.append('system-screenshot.desktop')
        subprocess.run(['gsettings', 'set', 'org.gnome.shell', 'favorite-apps', str(apps)], check=False)
except Exception:
    pass
PY
    update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
fi

# 7. Disable unused bloat services
if ask "7/8 Disable unused system & user background services (cloud-init, spice-vdagent, bolt, apport, tracker, etc.)?"; then
    echo "-> Disabling unused services..."
    sudo systemctl disable --now \
        cloud-init-local.service cloud-init-main.service cloud-init-network.service \
        cloud-config.service cloud-final.service sssd.service openvpn.service \
        ubuntu-advantage.service ua-reboot-cmds.service apport.service \
        sysstat.service gpu-manager.service fwupd-refresh.timer man-db.timer 2>/dev/null || true
    sudo systemctl mask bolt.service colord.service saned.service 2>/dev/null || true
    sudo systemctl --global disable spice-vdagent.service 2>/dev/null || true

    # Mask unused user background daemons (frees RAM on 4 GB devices)
    for u in \
        evolution-addressbook-factory.service evolution-calendar-factory.service \
        evolution-source-registry.service localsearch-3.service \
        gvfs-afc-volume-monitor.service gvfs-goa-volume-monitor.service \
        gvfs-gphoto2-volume-monitor.service \
        org.gnome.SettingsDaemon.Color.service org.gnome.SettingsDaemon.Housekeeping.service \
        org.gnome.SettingsDaemon.PrintNotifications.service org.gnome.SettingsDaemon.Sharing.service \
        org.gnome.SettingsDaemon.Smartcard.service org.gnome.SettingsDaemon.UsbProtection.service \
        org.gnome.SettingsDaemon.Wwan.service \
        snap.firmware-updater.firmware-notifier.timer \
        ubuntu-insights-collect.timer ubuntu-insights-upload.timer; do
        systemctl --user mask "$u" 2>/dev/null || true
    done

    mkdir -p "$HOME/.config/autostart"
    for app in \
        geoclue-demo-agent localsearch-3 orca-autostart org.gnome.Evolution-alarm-notify \
        org.gnome.SettingsDaemon.DiskUtilityNotify snap-userd-autostart spice-vdagent \
        ubuntu-advantage-notification ubuntu-report-on-upgrade update-notifier; do
        if [ -f "/etc/xdg/autostart/${app}.desktop" ]; then
            printf '[Desktop Entry]\nType=Application\nName=%s\nHidden=true\n' "$app" \
                > "$HOME/.config/autostart/${app}.desktop"
        fi
    done
fi

# 8. Optional: Hibernate (suspend-then-hibernate)
if [ "$OPT_HIBERNATE" -eq 1 ] || ( [ "$ALL_MODE" -eq 0 ] && ask "8/8 [Optional] Setup 4.5 GB /swap.img and 30-min suspend-then-hibernate (requires Secure Boot OFF)?" ); then
    if grep -q "\[none\]" /sys/kernel/security/lockdown 2>/dev/null; then
        echo "-> Configuring 4.5 GB zero-filled /swap.img & suspend-then-hibernate..."
        sudo swapoff /swap.img 2>/dev/null || true
        sudo rm -f /swap.img
        sudo dd if=/dev/zero of=/swap.img bs=1M count=4608 status=none
        sudo chmod 600 /swap.img
        sudo mkswap /swap.img >/dev/null
        sudo swapon /swap.img
        if ! grep -qE '^/swap\.img[[:space:]]' /etc/fstab 2>/dev/null; then
            echo '/swap.img none swap sw 0 0' | sudo tee -a /etc/fstab >/dev/null
        fi

        ROOT_UUID=$(findmnt -no UUID /)
        RESUME_OFFSET=$(sudo filefrag -v /swap.img | awk '$1=="0:"{gsub(/\.\./,"",$4); print $4}')
        sudo tee /etc/default/grub.d/99-hibernate.cfg >/dev/null <<EOF
GRUB_CMDLINE_LINUX_DEFAULT="\$GRUB_CMDLINE_LINUX_DEFAULT resume=UUID=$ROOT_UUID resume_offset=$RESUME_OFFSET"
EOF
        sudo mkdir -p /etc/systemd/sleep.conf.d /etc/systemd/logind.conf.d /etc/polkit-1/rules.d
        sudo cp "$REPO_DIR/power/99-suspend-then-hibernate.conf" /etc/systemd/sleep.conf.d/
        sudo tee /etc/systemd/logind.conf.d/99-surface-lid-hibernate.conf >/dev/null <<'EOF'
[Login]
HandleLidSwitch=suspend-then-hibernate
HandleLidSwitchExternalPower=suspend
EOF
        sudo cp "$REPO_DIR/power/10-enable-hibernate.rules" /etc/polkit-1/rules.d/

        if command -v dracut >/dev/null 2>&1; then
            sudo mkdir -p /etc/dracut.conf.d
            echo 'add_dracutmodules+=" resume "' | sudo tee /etc/dracut.conf.d/99-resume.conf >/dev/null
            sudo dracut --force --kver "$(uname -r)"
        elif [ -d /etc/initramfs-tools/conf.d ]; then
            printf 'RESUME=UUID=%s\nRESUME_OFFSET=%s\n' "$ROOT_UUID" "$RESUME_OFFSET" | sudo tee /etc/initramfs-tools/conf.d/resume >/dev/null
            sudo update-initramfs -u
        fi
    else
        echo "WARNING: Kernel lockdown is active (Secure Boot enabled). Skipping hibernation setup."
    fi
fi

# Optional aggressive flags
if [ "$OPT_MITIGATIONS" -eq 1 ]; then
    sudo tee /etc/default/grub.d/99-mitigations-off.cfg >/dev/null <<'EOF'
GRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT mitigations=off"
EOF
fi

if [ "$OPT_NO_AUTO_UPDATES" -eq 1 ]; then
    sudo systemctl disable --now apt-daily.timer apt-daily-upgrade.timer unattended-upgrades.service 2>/dev/null || true
    sudo tee /etc/apt/apt.conf.d/20auto-upgrades >/dev/null <<'EOF'
APT::Periodic::Update-Package-Lists "0";
APT::Periodic::Download-Upgradeable-Packages "0";
APT::Periodic::AutocleanInterval "0";
APT::Periodic::Unattended-Upgrade "0";
EOF
    sudo snap refresh --hold=forever 2>/dev/null || true
    sudo snap set system refresh.retain=2 2>/dev/null || true
fi

sudo udevadm control --reload-rules 2>/dev/null || true
sudo udevadm trigger --subsystem-match=powercap --action=change 2>/dev/null || true
sudo update-grub 2>/dev/null || true

echo ""
echo "=== Done! Please reboot once so all kernel, audio, hibernate, and GNOME extension changes take full effect. ==="
