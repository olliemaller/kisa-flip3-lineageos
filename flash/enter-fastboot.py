# Asks a MediaTek phone's preloader to start fastboot: waits for its brief USB serial port,
# then sends the word FASTBOOT. Writes nothing to storage.
import glob,os,select,sys,termios,time,tty
before=set(glob.glob("/dev/cu.usbmodem*")); end=time.time()+1700
print(time.strftime("%T"),"waiting for the preloader port",flush=True)
while time.time()<end:
    for p in set(glob.glob("/dev/cu.usbmodem*"))-before:
        try:
            fd=os.open(p,os.O_RDWR|os.O_NOCTTY|os.O_NONBLOCK); tty.setraw(fd); got=b""; t=time.time()
            print(time.strftime("%T"),"port",p,flush=True)
            while time.time()-t<3:
                if select.select([fd],[],[],0.02)[0]: got+=os.read(fd,256)
                if b"READY" in got or time.time()-t>0.3: os.write(fd,b"FASTBOOT")
                if b"TOOBTSAF" in got: print(time.strftime("%T"),"accepted: starting fastboot",flush=True); sys.exit(0)
            print("  reply",got[-60:],flush=True)
        except (OSError,termios.error) as e: print("  port went away:",e,flush=True); time.sleep(0.1)
    time.sleep(0.02)
sys.exit("no preloader port seen")
