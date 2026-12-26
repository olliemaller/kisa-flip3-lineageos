#!/system/bin/sh
# Kisa Flip 3 front screen: shows the clock for 30 s after the main screen goes off.
# /dev/sub_lcm: 2 bytes = wake, 1 byte = sleep, one 40960-byte write = 128x160 picture. It only draws while the main screen is off.
A=/data/kisa-front; F=/dev/kisa-front.img; S=/dev/sub_lcm; L=/sys/class/leds/lcd-backlight/brightness
light() { read v < $L; [ "$v" != 0 ]; }
draw() {
  set -- $(date "+%I %M %u %m%d"); h=$1; [ "$h" = 12 ] && h=00
  read b < /sys/class/power_supply/battery/capacity
  cat $A/t$h$2 $A/w$3 $A/d$4 $A/b$b > $F && dd if=$F of=$S bs=40960 count=1 2>/dev/null
}
# Message symbol (green LED): on while the main screen is off and a notification (default importance or higher, not ongoing) is unseen.
# Missed-call symbol (blue LED): always off. Battery symbol (red LED): left to Android.
unread() {
  dumpsys notification 2>/dev/null | awk '
    /^  Snoozed notifications:/ { exit }
    /^    NotificationRecord\(/ { imp = 0; ongoing = 0; if (match($0, /importance=[0-9]/)) imp = substr($0, RSTART + 11, 1) }
    /^      flags=0x/ { f = $1; sub(/.*0x/, "", f); ongoing = (substr(f, length(f)) ~ /[2367abef]/) }
    /^      seen=false/ && imp >= 3 && !ongoing { n = 1 }
    END { exit !n }'
}
symbols() {
  g=0; if ! light && unread; then g=255; fi
  echo $g > /sys/class/leds/green/brightness; echo 0 > /sys/class/leds/blue/brightness
}
# Android logs these events, so nothing has to poll while the phone sleeps.
logcat -b events -T 1 -v raw -s notification_enqueue notification_cancel notification_cancel_all screen_toggled battery_status | while read -r e; do
  echo "kisa-symbols 5000000000" > /sys/power/wake_lock
  sleep 1; symbols
done &

while :; do
  echo kisa-front > /sys/power/wake_lock
  while light; do sleep 0.5; done
  dd if=/dev/zero of=$S bs=2 count=1 2>/dev/null; sleep 0.3; n=0; last=
  while ! light && [ $n -lt 30 ]; do
    now=$(date +%H%M); [ "$now" != "$last" ] && draw && last=$now
    n=$((n+1)); sleep 1
  done
  dd if=/dev/zero of=$S bs=1 count=1 2>/dev/null
  echo kisa-front > /sys/power/wake_unlock
  while ! light; do sleep 1; done
done
