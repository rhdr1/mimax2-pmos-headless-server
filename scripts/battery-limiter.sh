#!/bin/sh
# battery-limiter.sh — best-effort charge limiter untuk msm8953 mainline (postmarketOS).
# Mekanisme: throttle qcom-smbchg-usb/input_current_limit (min 100mA) untuk "starve" charging
# saat SoC >= CAP_HI, resume saat SoC <= CAP_LO. Lihat docs/03-charge-limiter.md.
# CATATAN: best-effort — efektivitas tergantung draw vs 100mA. Bukan charge-stop hardware.
#
# Kernel mainline TIDAK punya charge-stop hardware (no charge_control_threshold /
# charging_enabled / input_suspend; online=0 & ICL=0 & CCC=0 ditolak driver).
# Lever satu-satunya yang diterima: input_current_limit (min 100mA).
# Strategi: cap>=CAP_HI -> ICL=100mA (starve, HP makan baterai, SoC turun)
#           cap<=CAP_LO -> ICL tinggi (resume charging normal)
# Tujuan: jaga baterai muter di band CAP_LO-CAP_HI, bukan pin 100% (server selalu dicolok).

U=/sys/class/power_supply/qcom-smbchg-usb
B=/sys/class/power_supply/qcom-battery

# Ambang bisa di-tune sesuai selera (default 90/85).
CAP_HI=90
CAP_LO=85

ICL_LOW=100000      # 100mA = minimum yang diterima driver (starve)
ICL_FULL=1000000    # 1A = charge normal saat resume
LOG=/var/log/battery-limiter.log
state=""

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }
log "start (CAP_HI=${CAP_HI}% CAP_LO=${CAP_LO}%, mekanisme=ICL-throttle best-effort, ICL_LOW=${ICL_LOW} ICL_FULL=${ICL_FULL})"

while true; do
  cap=$(cat "$B/capacity" 2>/dev/null)
  st=$(cat "$B/status" 2>/dev/null)
  icl=$(cat "$U/input_current_limit" 2>/dev/null)
  if [ -n "$cap" ]; then
    if [ "$cap" -ge "$CAP_HI" ]; then
      [ "$icl" != "$ICL_LOW" ] && echo "$ICL_LOW" > "$U/input_current_limit" 2>/dev/null
      [ "$state" != "throttle" ] && { state=throttle; log "cap=${cap}% >= ${CAP_HI} -> THROTTLE ICL=${ICL_LOW} (status=$st)"; }
    elif [ "$cap" -le "$CAP_LO" ]; then
      [ "$icl" != "$ICL_FULL" ] && echo "$ICL_FULL" > "$U/input_current_limit" 2>/dev/null
      [ "$state" != "charge" ] && { state=charge; log "cap=${cap}% <= ${CAP_LO} -> RESUME ICL=${ICL_FULL} (status=$st)"; }
    fi
    # zona CAP_LO<cap<CAP_HI: biarkan ICL apa adanya (histeresis)
  fi
  sleep 30
done
