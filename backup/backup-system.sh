#!/bin/bash
# Copies the system partition in 64 MB pieces, so a dropout only loses one piece. Run again to resume. Only reads from the phone.
mkdir -p "$(dirname "$0")/files" && cd "$(dirname "$0")/files" || exit 1
[ -f system.img ] && { echo "system is already copied"; exit 0; }
d=$(adb shell 'readlink /dev/block/platform/mtk-msdc.0/11120000.msdc0/by-name/system' | tr -d '\r')
total=$(adb shell "su 0 cat /sys/class/block/${d##*/}/size" | tr -cd '0-9'); total=$((${total:-0}*512))
[ "$total" -gt 0 ] || { echo "Can't read the phone"; exit 1; }
piece=67108864; f=system.part
[ -f "$f" ] || : > "$f"
while :; do
  have=$(stat -f %z "$f"); n=$((have/piece)); [ "$have" -ge "$total" ] && break
  truncate -s $((n*piece)) "$f"
  want=$((total-n*piece)); [ $want -gt $piece ] && want=$piece
  adb exec-out "su 0 dd if=$d bs=1048576 skip=$((n*64)) count=64 2>/dev/null" </dev/null > piece.tmp
  [ "$(stat -f %z piece.tmp)" = "$want" ] || { echo "$(date +%T) stopped at piece $n; run again to resume"; exit 1; }
  cat piece.tmp >> "$f"; echo "$(date +%T) $(( (n*piece+want)/1048576 )) of $((total/1048576)) MB"
done
rm -f piece.tmp
a=$(shasum -a 256 "$f" | cut -d' ' -f1); b=$(adb shell "su 0 sha256sum $d" </dev/null | tr -d '\r' | cut -d' ' -f1)
[ "$a" = "$b" ] && mv "$f" system.img && shasum -a 256 *.img > SHA256SUMS && echo "$(date +%T) system matches" || { echo "PROBLEM: system doesn't match. Delete files/$f and try again"; exit 1; }
