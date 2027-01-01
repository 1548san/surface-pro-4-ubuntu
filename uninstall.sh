#!/usr/bin/env bash
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
    echo "Error: Do not run this script with sudo. Run ./uninstall.sh as your normal desktop user." >&2
    exit 1
fi

echo "=== Surface Pro 4 Ubuntu Tuning Uninstaller / Rollback ==="
sudo -v

# Stop & disable custom services
sudo systemctl disable --now surface-power-button.service auto-power-profile.timer auto-power-profile.service alc298-save-boot-state.service 2>/dev/null || true

# Remove custom system files
sudo rm -f \
    /etc/NetworkManager/conf.d/zz-wifi-powersave-off.conf \
    /etc/modprobe.d/mwifiex.conf \
    /etc/modprobe.d/snd-hda-intel-surface.conf \
    /etc/modprobe.d/i915-surface.conf \
    /lib/firmware/alc298-surface.fw \
    /etc/iptsd.d/90-touch-stability.conf \
    /etc/udev/rules.d/99-mwifiex-aspm.rules \
    /etc/udev/rules.d/99-ignore-raw-ipts.rules \
    /etc/udev/rules.d/99-auto-power-profile.rules \
    /etc/udev/rules.d/99-rapl-read.rules \
    /etc/udev/rules.d/99-nvme-readahead.rules \
    /etc/tmpfiles.d/99-intel-hwp-boost.conf \
    /etc/tmpfiles.d/99-ksm.conf \
    /etc/sysctl.d/99-surface-lowram-zram.conf \
    /etc/sysctl.d/99-surface-net-perf.conf \
    /etc/modules-load.d/bbr.conf \
    /etc/systemd/resolved.conf.d/99-dot-fast-dns.conf \
    /etc/systemd/journald.conf.d/99-size-limit.conf \
    /etc/systemd/zram-generator.conf \
    /etc/systemd/logind.conf.d/99-surface-power-button.conf \
    /etc/systemd/logind.conf.d/99-surface-lid-hibernate.conf \
    /etc/systemd/sleep.conf.d/99-suspend-then-hibernate.conf \
    /etc/polkit-1/rules.d/10-enable-hibernate.rules \
    /etc/opt/chrome/policies/managed/99-memory-saver.json \
    /etc/default/grub.d/99-surface-perf.cfg \
    /etc/default/grub.d/99-timeout.cfg \
    /etc/default/grub.d/99-hibernate.cfg \
    /etc/default/grub.d/99-mitigations-off.cfg \
    /etc/dracut.conf.d/99-resume.conf \
    /etc/initramfs-tools/conf.d/resume \
    /etc/systemd/system/alc298-save-boot-state.service \
    /etc/systemd/system/auto-power-profile.service \
    /etc/systemd/system/auto-power-profile.timer \
    /etc/systemd/system/surface-power-button.service \
    /usr/lib/systemd/system-sleep/99-surface-wifi \
    /usr/lib/systemd/system-sleep/99-surface-audio \
    /usr/lib/systemd/system-sleep/99-auto-power-profile \
    /usr/local/sbin/alc298-suspend-fix.py \
    /usr/local/sbin/auto-power-profile.sh \
    /usr/local/sbin/surface-power-button.py \
    /usr/local/libexec/emit-prtsc.py \
    /usr/local/bin/system-screenshot \
    /etc/sudoers.d/surface-screenshot \
    /var/lib/alc298-boot-state.json

# Stop user audio autoswitch service & remove user configs & extensions
systemctl --user disable --now speaker-eq-autoswitch.service 2>/dev/null || true
rm -f \
    "$HOME/.config/pipewire/pipewire.conf.d/10-speaker-eq.conf" \
    "$HOME/.config/pipewire/pipewire.conf.d/11-headphone-raw.conf" \
    "$HOME/.local/bin/speaker-eq-autoswitch.py" \
    "$HOME/.config/systemd/user/speaker-eq-autoswitch.service" \
    "$HOME/.config/systemd/user/service.d/99-ksm.conf" \
    "$HOME/.config/systemd/user/scope.d/99-ksm.conf" \
    "$HOME/.config/environment.d/90-wayland-touch.conf" \
    "$HOME/.local/share/applications/system-screenshot.desktop" \
    "$HOME/.local/share/applications/google-chrome.desktop"

# Unmask user & system services masked by module 7
sudo systemctl unmask bolt.service colord.service saned.service 2>/dev/null || true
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
    systemctl --user unmask "$u" 2>/dev/null || true
done

for app in \
    geoclue-demo-agent localsearch-3 orca-autostart org.gnome.Evolution-alarm-notify \
    org.gnome.SettingsDaemon.DiskUtilityNotify snap-userd-autostart spice-vdagent \
    ubuntu-advantage-notification ubuntu-report-on-upgrade update-notifier; do
    rm -f "$HOME/.config/autostart/${app}.desktop"
done

for ext in anim-speed@local sysmon-desktop@local osk-toggle@local osk-no-autocap@local; do
    gnome-extensions disable "$ext" 2>/dev/null || true
    rm -rf "$HOME/.local/share/gnome-shell/extensions/$ext"
done

# Restore GNOME defaults
gsettings reset org.gnome.settings-daemon.plugins.power power-button-action 2>/dev/null || true
gsettings reset org.gnome.settings-daemon.plugins.power ambient-enabled 2>/dev/null || true
gsettings reset org.gnome.settings-daemon.plugins.power idle-dim 2>/dev/null || true
gsettings reset org.gnome.desktop.session idle-delay 2>/dev/null || true
gsettings reset org.gnome.settings-daemon.plugins.power sleep-inactive-battery-timeout 2>/dev/null || true
gsettings reset org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout 2>/dev/null || true
gsettings reset org.gnome.shell.extensions.tiling-assistant enable-tile-animations 2>/dev/null || true
gsettings reset org.gnome.shell.extensions.tiling-assistant enable-untile-animations 2>/dev/null || true
gsettings reset org.gnome.shell.extensions.dash-to-dock transparency-mode 2>/dev/null || true
gsettings reset org.gnome.shell.extensions.dash-to-dock background-opacity 2>/dev/null || true
gsettings reset org.gnome.shell.extensions.dash-to-dock animation-time 2>/dev/null || true
gsettings reset org.gnome.shell.extensions.dash-to-dock show-delay 2>/dev/null || true
gsettings reset org.gnome.shell.extensions.dash-to-dock hide-delay 2>/dev/null || true

sudo systemctl daemon-reload
sudo udevadm control --reload-rules 2>/dev/null || true
sudo update-grub 2>/dev/null || true
sudo snap refresh --unhold 2>/dev/null || true
systemctl --user daemon-reload 2>/dev/null || true
systemctl --user restart pipewire pipewire-pulse wireplumber 2>/dev/null || true

echo "=== Rollback complete. Please reboot to restore stock Ubuntu defaults. ==="
