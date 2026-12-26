#!/bin/bash
# Copies every partition of the phone to ./files over adb and compares checksums. Only reads from the phone.
# Private: nvram, nvdata, proinfo and protect hold the IMEI and radio calibration. Never publish them.
# Run it again to retry: a finished copy is never overwritten.
mkdir -p "$(dirname "$0")/files" && cd "$(dirname "$0")/files" || exit 1
map=$(adb shell 'ls -l /dev/block/platform/mtk-msdc.0/11120000.msdc0/by-name' | tr -d '\r' | awk '/->/{print $(NF-2)":"$NF}')
[ -n "$map" ] || { echo "Can't read the partition list. Is the phone connected and adb allowed?"; exit 1; }
order="preloader_a preloader_b proinfo nvram nvdata protect1 protect2 seccfg lk lk2 para frp boot recovery logo odmdtbo secro keystore oemkeystore metadata flashinfo expdb vendor system cache userdata"
bad=0
[ "$(echo "$map" | wc -l)" -eq "$(echo $order | wc -w)" ] || { echo "PROBLEM: this phone's partition list is different, so something may be left out"; bad=1; }
for n in $order; do
  [ -f "$n.img" ] && { echo "$(date +%T) $n already copied"; continue; }
  d=$(echo "$map" | sed -n "s/^$n://p"); [ -n "$d" ] || { echo "PROBLEM: $n is missing"; bad=1; continue; }
  want=$(adb shell "su 0 cat /sys/class/block/${d##*/}/size" </dev/null | tr -cd '0-9'); want=$((${want:-0}*512))
  adb exec-out "su 0 cat $d 2>/dev/null" </dev/null > "$n.tmp"
  got=$(stat -f %z "$n.tmp")
  a=$(shasum -a 256 "$n.tmp" | cut -d' ' -f1); b=$(adb shell "su 0 sha256sum $d" </dev/null | tr -d '\r' | cut -d' ' -f1)
  if [ "$want" -eq 0 ] || [ "$got" != "$want" ] || [ "${#b}" -ne 64 ]; then r="PROBLEM: got $got of $want bytes, not kept"; bad=1; rm "$n.tmp"
  elif [ "$a" = "$b" ]; then r="match"; mv "$n.tmp" "$n.img"
  elif [ "$n" = cache ] || [ "$n" = userdata ]; then r="copied, but it changed while copying (normal: it's in use)"; mv "$n.tmp" "$n.img"
  else r="PROBLEM: checksum differs, not kept"; bad=1; rm "$n.tmp"; fi
  echo "$(date +%T) $n $got $r"
done
shasum -a 256 *.img > SHA256SUMS
[ "$bad" = 0 ] && echo "Backup complete." || { echo "NOT COMPLETE. Fix the problems above and run this again before you unlock the phone."; exit 1; }
