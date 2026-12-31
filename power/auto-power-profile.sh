#!/bin/sh
AC_ONLINE=0
for ps in /sys/class/power_supply/*; do
    if [ -r "$ps/type" ] && [ "$(cat "$ps/type" 2>/dev/null)" = "Mains" ]; then
        if [ "$(cat "$ps/online" 2>/dev/null)" = "1" ]; then
            AC_ONLINE=1
            break
        fi
    fi
done

BAT_CAP=100
for ps in /sys/class/power_supply/*; do
    if [ -r "$ps/type" ] && [ "$(cat "$ps/type" 2>/dev/null)" = "Battery" ] && [ -r "$ps/capacity" ]; then
        BAT_CAP=$(cat "$ps/capacity" 2>/dev/null || echo 100)
        break
    fi
done

if [ "$AC_ONLINE" = "1" ]; then
    TARGET="performance"
    PL1=22000000
    PL2=25000000
    PL1_WIN=56000000
    EPP="performance"
    GOV="performance"
    MIN_PERF=60
    GPU_MIN=850
    GPU_PM="on"
    ASPM="performance"
    DISABLE_DEEP_C=1
elif [ "$BAT_CAP" -lt 20 ] 2>/dev/null; then
    TARGET="power-saver"
    PL1=4500000
    PL2=8000000
    PL1_WIN=28000000
    EPP="balance_power"
    GOV="powersave"
    MIN_PERF=18
    GPU_MIN=300
    GPU_PM="auto"
    ASPM="powersave"
    DISABLE_DEEP_C=0
else
    TARGET="balanced"
    PL1=6000000
    PL2=15000000
    PL1_WIN=28000000
    EPP="balance_performance"
    GOV="powersave"
    MIN_PERF=18
    GPU_MIN=300
    GPU_PM="auto"
    ASPM="powersave"
    DISABLE_DEEP_C=0
fi

CURRENT=$(/usr/bin/powerprofilesctl get 2>/dev/null || true)
if [ "$CURRENT" != "$TARGET" ]; then
    /usr/bin/powerprofilesctl set "$TARGET" 2>/dev/null || true
fi

# 1. Intel RAPL power limits & time window
RAPL="/sys/class/powercap/intel-rapl:0"
[ -w "$RAPL/constraint_0_power_limit_uw" ] && echo "$PL1" > "$RAPL/constraint_0_power_limit_uw" 2>/dev/null || true
[ -w "$RAPL/constraint_1_power_limit_uw" ] && echo "$PL2" > "$RAPL/constraint_1_power_limit_uw" 2>/dev/null || true
[ -w "$RAPL/constraint_0_time_window_us" ] && echo "$PL1_WIN" > "$RAPL/constraint_0_time_window_us" 2>/dev/null || true

# 2. CPU governor, EPP, minimum performance floor & deep C-states (C8/C9/C10)
for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
    [ -w "$f" ] && echo "$GOV" > "$f" 2>/dev/null || true
done
for f in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
    [ -w "$f" ] && echo "$EPP" > "$f" 2>/dev/null || true
done
[ -w /sys/devices/system/cpu/intel_pstate/min_perf_pct ] && echo "$MIN_PERF" > /sys/devices/system/cpu/intel_pstate/min_perf_pct 2>/dev/null || true
for cpu in /sys/devices/system/cpu/cpu[0-9]*; do
    for st in "$cpu"/cpuidle/state*; do
        case "$(cat "$st/name" 2>/dev/null)" in
            C8*|C9*|C10*) [ -w "$st/disable" ] && echo "$DISABLE_DEEP_C" > "$st/disable" 2>/dev/null || true ;;
        esac
    done
done

# 3. Intel HD 515 GPU minimum frequency & PCIe runtime PM
for g in /sys/class/drm/card*/gt_min_freq_mhz; do
    [ -w "$g" ] || continue
    d=$(dirname "$g")
    MAX_F=$(cat "$d/gt_max_freq_mhz" 2>/dev/null || echo 850)
    TARGET_GPU="$GPU_MIN"
    [ "$TARGET_GPU" -gt "$MAX_F" ] 2>/dev/null && TARGET_GPU="$MAX_F"
    echo "$TARGET_GPU" > "$g" 2>/dev/null || true
done
[ -w /sys/bus/pci/devices/0000:00:02.0/power/control ] && echo "$GPU_PM" > /sys/bus/pci/devices/0000:00:02.0/power/control 2>/dev/null || true

# 4. PCIe ASPM policy (keep Marvell 88W8897 L1.2 disabled even under powersave)
[ -w /sys/module/pcie_aspm/parameters/policy ] && echo "$ASPM" > /sys/module/pcie_aspm/parameters/policy 2>/dev/null || true
for dev in /sys/bus/pci/devices/*; do
    if [ "$(cat "$dev/vendor" 2>/dev/null)" = "0x11ab" ] && [ "$(cat "$dev/device" 2>/dev/null)" = "0x2b38" ]; then
        for f in "$dev/link/l1_2_aspm" "$dev/link/l1_2_pcipm"; do
            [ -w "$f" ] && echo 0 > "$f" 2>/dev/null || true
        done
    fi
done
