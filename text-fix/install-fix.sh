# On the phone, as root. Writes in place (same size), so it needs no free space on /system. Undo: sh install-fix.sh libhwui.original.so
L=/system/lib/libhwui.so; N=/data/local/tmp/tf/${1:-libhwui.minus.so}; O=/data/local/tmp/tf/libhwui.original.so
sum() { sha256sum "$1" | cut -d' ' -f1; }
[ "$(stat -c %s $N)" = 5142012 ] && [ "$(stat -c %s $O)" = 5142012 ] || { echo "Wrong or missing file. Nothing changed."; exit 1; }
grep -q " $L " /proc/mounts && { echo "Something is mounted over the library: restart first. Nothing changed."; exit 1; }
stop; sleep 2
mount -o remount,rw /system && dd if=$N of=$L conv=notrunc bs=65536 2>/dev/null; sync
echo 3 > /proc/sys/vm/drop_caches
if [ "$(sum $L)" = "$(sum $N)" ]; then echo "OK: written correctly. Restart now."; r=0
else echo "PROBLEM: DO NOT RESTART. Run this again, or with libhwui.original.so"; r=1; fi
mount -o remount,ro /system
find /data/user_de/0 /data/user/0 -name "com.android.skia.shaders_cache" -type f -exec rm {} \; 2>/dev/null
exit $r
