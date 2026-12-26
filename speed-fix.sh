#!/bin/bash
# Adds the Kisa Flip 3 settings to /system/build.prop, keeping the original as build.prop.original.
# Stops before changing the phone unless it has a complete copy, and checks the result.
cd "$(dirname "$0")" || exit 1
P=/system/build.prop
adb exec-out "su 0 cat $P" </dev/null | tr -d '\r' > build.prop.now   # LineageOS's su adds carriage returns
want=$(adb shell "su 0 sha256sum $P" </dev/null | tr -d '\r' | cut -d' ' -f1)
[ "${#want}" -eq 64 ] && [ "$(shasum -a 256 build.prop.now | cut -d' ' -f1)" = "$want" ] || { echo "Couldn't read $P properly. Nothing changed."; exit 1; }
if [ ! -e build.prop.original ]; then
  grep -q '^ro.build.version.release=' build.prop.now || { echo "$P looks incomplete, and there's no saved original. Nothing changed."; exit 1; }
  cp build.prop.now build.prop.original
fi
{ cat build.prop.original; printf '\n# Kisa Flip 3\nro.config.low_ram=true\nro.sf.lcd_density=120\ndebug.sf.nobootanimation=1\nro.sf.hwvsync.disable=1\ndebug.sf.sw_vsync_fps=60\n'; } > build.prop.new
# The phone's file must be the original, the finished file, or a cut-short copy of it. Anything else is a different system.
head -c "$(stat -f %z build.prop.now)" build.prop.new 2>/dev/null | cmp -s - build.prop.now || { echo "build.prop.original doesn't belong to this system. Move it away and run this again. Nothing changed."; exit 1; }
cmp -s build.prop.now build.prop.new && { echo "The settings are already there. Nothing changed."; exit 0; }
[ "$1" = --dry-run ] && { diff build.prop.now build.prop.new; exit 0; }
new=$(shasum -a 256 build.prop.new | cut -d' ' -f1)
adb push build.prop.new /data/local/tmp/build.prop.new >/dev/null || { echo "Couldn't copy to the phone. Nothing changed."; exit 1; }
adb shell "su 0 sh -c 'mount -o remount,rw /system; cat /data/local/tmp/build.prop.new > $P; sync; mount -o remount,ro /system'" </dev/null
got=$(adb shell "su 0 sha256sum $P" </dev/null | tr -d '\r' | cut -d' ' -f1)
[ "$got" = "$new" ] && echo "OK. Restart with: adb reboot" || { echo "PROBLEM: DO NOT RESTART. Run this again, or put build.prop.original back."; exit 1; }
