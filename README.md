# LineageOS on the Kisa Flip 3

Scripts and fixes for running LineageOS 17.1 (Android 10) on the Kisa Flip 3, a big-button flip phone with a MediaTek MT6580M, 512 MB of memory and two screens.

The story behind it: [LineageOS on a flip phone](https://maller.com.au/projects/kisa-flip3/)

| Original | LineageOS | New front clock |
|---|---|---|
| ![Original home screen](images/original.png) | ![LineageOS home screen](images/finished.png) | ![Front clock](images/front-clock.png) |

> **Before you start**
> - Unlocking the bootloader **erases the phone**.
> - It can also make the **SD card unreadable**. If the card is set up as internal storage, its key is on the phone. Copy anything you want off the card first.
> - This was done on one phone. Partition names, sizes and offsets may differ on yours, and a mistake can leave it unable to start.
> - The phone is 2G/3G only, so it can't make calls in countries that have closed those networks, including Australia.
> - LineageOS 17.1 no longer gets security updates. Don't use it for anything sensitive.

## What works

| Works | Doesn't, or not tested |
|---|---|
| Both screens, hinge, Wi-Fi, speaker, SD card | Sound driver crashes a few times during start-up, then runs |
| Front clock, battery and message lights | Camera, side volume keys and calls: not tested |

## You need

A Mac with `adb`, `fastboot`, `xz`, Python 3 and Swift (`xcode-select --install`). The scripts use macOS commands, so on Linux you'd need to change `stat -f`, `shasum`, and the serial port name in `enter-fastboot.py`. Charge the phone well first, because the bootloader refuses to write when the battery is low. Use a good cable.

## 1. Back up

Turn on USB debugging. The original system includes a working `su`, so this needs no exploit.

```sh
bash backup/backup.sh
```

**Don't go on until it says "Backup complete."** If something drops out, run it again: it keeps the good copies and retries the rest. If `system` is the one that keeps failing, `bash backup/backup-system.sh` copies it in pieces and can resume. Then run `backup.sh` once more.

Copies go in `backup/files/`. **Keep them private.** `nvram`, `nvdata`, `proinfo` and the `protect` partitions hold your IMEI and radio calibration. `system.img` is your way back.

## 2. Prepare the image

Download `lineage-17.1-20210808-UNOFFICIAL-treble_arm_avS.img.xz` from [AndyYan's builds](https://sourceforge.net/projects/andyyan-gsi/files/lineage-17.x/) and check it against the MD5 on that page.

```sh
xz -dk lineage-17.1-20210808-UNOFFICIAL-treble_arm_avS.img.xz
python3 flash/prepare-image.py lineage-17.1-20210808-UNOFFICIAL-treble_arm_avS.img system-flash.img
```

The full image is 13.5 MB too big. The script leaves off the verification data at the end, which this phone never checks, and tells you whether the rest fits.

## 3. Unlock and flash

Turn on **OEM unlocking** in Developer options. Turn the phone off, then run:

```sh
python3 flash/enter-fastboot.py
```

Plug the phone in while it waits. The script catches it as it powers up. The screen shows only the logo in fastboot, with no menu and no questions.

```sh
fastboot flashing unlock   # ERASES THE PHONE. Press the side volume up key to say yes
```

USB stops answering after one fastboot command, so start again: unplug the phone, take the battery out and put it back, run `enter-fastboot.py`, and plug the phone in. Then do the rest in one go:

```sh
fastboot flash system system-flash.img reboot
```

The first start takes a few minutes.

**My route was slightly different.** I also ran `fastboot format:ext4` on `cache` and `userdata`, and that left me with a black screen, because newer versions turn on an ext4 feature that the phone's 3.18 kernel rejects. So the steps above leave it out, but I haven't tested them without it.

If this **first** start is still black after 10 minutes, check whether storage mounted:

```sh
adb shell 'grep -E " /(data|cache) " /proc/mounts'
```

If that prints two lines, storage is fine and formatting won't help. If they're missing, format both on the phone. This **erases them**, so never do it on a phone that's already set up:

```sh
adb shell 'ls -l /dev/block/platform/mtk-msdc.0/11120000.msdc0/by-name'   # check these are cache and userdata
adb shell 'su 0 mke2fs -t ext4 -b 4096 /dev/block/mmcblk0p22'
adb shell 'su 0 mke2fs -t ext4 -b 4096 /dev/block/mmcblk0p23'
adb reboot
```

## 4. Fix the speed

The display driver sends its timing signal with a timestamp of zero. Android 10 ignores it and draws about one frame a second. These settings fix that:

```
ro.config.low_ram=true
ro.sf.lcd_density=120
debug.sf.nobootanimation=1
ro.sf.hwvsync.disable=1
debug.sf.sw_vsync_fps=60
```

This script adds them to `/system/build.prop`. It keeps the original and checks the result:

```sh
bash speed-fix.sh
```

Restart with `adb reboot` **only if it says "OK"**.

The last two lines are the speed fix. In the same scrolling test, frames went from 4 to 311. The others save memory, set the right text size, and stop the loading animation from freezing on screen.

**From now on, a black screen for up to two minutes while it starts is normal.**

## 5. The front screen, hinge and lights

`/dev/sub_lcm` is a 128 × 160 screen. Write 2 bytes to wake it, 1 byte to put it to sleep, or one 40,960-byte picture (RGB565, high byte first) in a single write. It only updates while the main screen is off.

```sh
cd front-clock
mkdir -p art && swift render.swift art   # draws the pictures (macOS)
adb push art kisa-front.sh kisa-front.rc mtk-kpd.kl /data/local/tmp/
adb shell
su 0 sh
mkdir -p /data/kisa-front && cp /data/local/tmp/art/* /data/kisa-front/
mount -o remount,rw /system
cp /data/local/tmp/kisa-front.sh /system/bin/ && chmod 755 /system/bin/kisa-front.sh
cp /data/local/tmp/kisa-front.rc /system/etc/init/ && chmod 644 /system/etc/init/kisa-front.rc
cp /data/local/tmp/mtk-kpd.kl /system/usr/keylayout/ && chmod 644 /system/usr/keylayout/mtk-kpd.kl
restorecon /system/bin/kisa-front.sh /system/etc/init/kisa-front.rc /system/usr/keylayout/mtk-kpd.kl
settings put secure doze_enabled 0
reboot
```

- **Hinge:** closing sends F10 and opening sends F11. `mtk-kpd.kl` turns them into sleep and wake.
- **Clock:** shows for 30 seconds after the main screen goes off.
- **Lights:** the message symbol is the green LED and comes on for unseen notifications. The battery symbol is red, and Android controls it. The missed-call symbol is blue and stays off.
- **Known gap:** with four unread notifications from one app, the message light stayed on after the list was opened.

## 6. Fix the damaged letters

Some letters slip a pixel in the app list. `patch-hwui.py` changes the text shader stored inside Android's `libhwui.so`, nudging where each letter is read from by a fifth of a pixel. The file stays the same size.

```sh
cd ../text-fix
[ -e libhwui.original.so ] || adb pull /system/lib/libhwui.so libhwui.original.so   # keep this copy
python3 patch-hwui.py libhwui.original.so libhwui.minus.so -0.2
adb shell mkdir -p /data/local/tmp/tf
adb push libhwui.original.so libhwui.minus.so install-fix.sh /data/local/tmp/tf/
adb shell 'su 0 sh /data/local/tmp/tf/install-fix.sh'
```

The screen goes black while it works. Restart with `adb reboot` **only if it says "OK"**.

To undo it, run `install-fix.sh libhwui.original.so` the same way. It only fits the LineageOS build above.

## Going back

Flash your own `system.img` the way you flashed LineageOS, then format `cache` and `userdata` on the phone as in step 3, which **erases them**. I haven't needed to try this.

## Thanks

To the [LineageOS](https://lineageos.org/) project, [phhusson](https://github.com/phhusson/treble_experimentations) for the generic Treble builds, and AndyYan for this one. No firmware or LineageOS files are included here. Not affiliated with Kisa, MediaTek or LineageOS.

I had help from an AI assistant with the investigation, the scripts and this write-up.
