"""Takes the Google Play screenshots' captures: drives the real app and photographs it.

    python store/capture_android.py emulator-5580

Needs adb, and an emulator (or a phone you don't mind it tapping on) with the debug build installed.
The debug build shows store/demo-face.jpg, a made-up person, in place of the camera. The captures go
to store/captures/android/, named after the screens in screens.json; render.py puts them in frames.
"""
import re
import subprocess
import sys
import time
from pathlib import Path

STORE = Path(__file__).resolve().parent
DEST = STORE / "captures" / "android"
APP = "com.blarf.app"
FILES = f"/sdcard/Android/data/{APP}/files"
UI = "/data/local/tmp/blarf-ui.xml"
DEVICE = sys.argv[1] if len(sys.argv) > 1 else sys.exit(__doc__)


def adb(*args: str) -> bytes:
    return subprocess.run(["adb", "-s", DEVICE, *args], check=True, capture_output=True).stdout


def shell(command: str) -> str:
    return adb("shell", command).decode(errors="replace")


def find(label: str) -> tuple[int, int, int, int] | None:
    """Where the thing with exactly this text or description is."""
    shell(f"uiautomator dump {UI}")
    for node in re.findall(r"<node [^>]*>", shell(f"cat {UI}")):
        if f'text="{label}"' in node or f'content-desc="{label}"' in node:
            return tuple(map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node).groups()))
    return None


def wait_for(label: str) -> tuple[int, int, int, int]:
    for _ in range(15):
        if box := find(label):
            return box
        time.sleep(1)
    sys.exit(f"Can't see {label!r}")


def tap(label: str) -> None:
    box = wait_for(label)
    shell(f"input tap {(box[0] + box[2]) // 2} {(box[1] + box[3]) // 2}")
    time.sleep(1)


def wear(name: str) -> None:
    """Swipes the carousel along until the filter shows, then picks it."""
    for _ in range(25):
        box = find(name)
        if box and box[0] > 60 and box[2] < 1020:
            tap(name)
            return
        row = find("Take photo")
        y = row[1] - 110
        shell(f"input swipe 900 {y} 450 {y} 350")
        time.sleep(0.6)
    sys.exit(f"No {name} in the carousel")


def act(**expressions: float) -> None:
    lines = "\\n".join(f"{name}={much}" for name, much in expressions.items())
    shell(f"printf '{lines}\\n' > {FILES}/camera.txt; chmod 666 {FILES}/camera.txt")


def start(**expressions: float) -> None:
    act(**expressions)
    shell(f"am start -S -n {APP}/.MainActivity")
    time.sleep(6)
    wait_for("Take photo")
    time.sleep(2)


def shoot(name: str) -> None:
    DEST.mkdir(parents=True, exist_ok=True)
    (DEST / f"{name}.png").write_bytes(adb("exec-out", "screencap", "-p"))
    print(name)


def main() -> None:
    shell(f"mkdir -p {FILES}")
    adb("push", str(STORE / "demo-face.jpg"), f"{FILES}/camera.jpg")
    adb("push", str(STORE / "demo-face.jpg"), "/sdcard/Pictures/demo-face.jpg")
    shell("am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/demo-face.jpg")
    for permission in ("CAMERA", "RECORD_AUDIO"):
        shell(f"pm grant {APP} android.permission.{permission}")
    # A tidy status bar.
    shell("settings put global sysui_demo_allowed 1")
    demo = "am broadcast -a com.android.systemui.demo -e command"
    for command in ("enter", "clock -e hhmm 0941", "battery -e level 100 -e plugged false",
                    "network -e wifi show -e level 4 -e mobile hide", "notifications -e visible false"):
        shell(f"{demo} {command}")
    try:
        # Record something first, so the "hold for a video" hint has been seen and goes away.
        start(jawOpen=0.75)
        box = wait_for("Take photo")
        x, y = (box[0] + box[2]) // 2, (box[1] + box[3]) // 2
        wear("Blarf")
        hold = subprocess.Popen(["adb", "-s", DEVICE, "shell", f"input swipe {x} {y} {x} {y} 6000"])
        time.sleep(4.5)
        shoot("6-video")
        hold.wait()
        time.sleep(2)
        tap("Retake")
        time.sleep(2)
        shoot("1-blarf")

        act()
        start(mouthSmileLeft=0.6, mouthSmileRight=0.6)
        shoot("2-pup")
        wear("Googly")
        tap("+ Add")
        wear("Big Mouth")
        wear("Fancy")
        shoot("3-pile")

        start()
        wear("Big Eyes")
        slider = wait_for("How big")
        shell(f"input tap {slider[0] + (slider[2] - slider[0]) * 93 // 100} {(slider[1] + slider[3]) // 2}")
        time.sleep(1)
        shoot("4-bigeyes")

        start()
        wear("Squishy")
        for path in ("540 1290 790 1210", "440 1480 290 1400"):  # the nose, then a corner of the mouth
            shell(f"input swipe {path} 900")
            time.sleep(0.5)
        shoot("5-squishy")

        start()
        tap("Put filters on a photo")
        time.sleep(2)
        shell(f"uiautomator dump {UI}")
        tap(re.search(r'content-desc="(Photo taken[^"]*)"', shell(f"cat {UI}"))[1])
        time.sleep(5)
        wear_photo("Royal")
        shoot("7-photo")

        start(mouthSmileLeft=0.6, mouthSmileRight=0.6)
        wear("Hearts")
        shoot("8-free")
    finally:
        shell(f"{demo} exit")
        shell(f"rm -f {UI} {FILES}/camera.txt")


def wear_photo(name: str) -> None:
    for _ in range(15):
        if find(name):
            return tap(name)
        row = find("+ Add")
        y = row[3] + 120
        shell(f"input swipe 900 {y} 450 {y} 350")
        time.sleep(0.6)


if __name__ == "__main__":
    main()
