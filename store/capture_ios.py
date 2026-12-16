"""Takes the App Store screenshots' captures: runs the real app in the iPhone simulator and
photographs it. Run it on a Mac, with Xcode:

    python3 store/capture_ios.py "iPhone 17 Pro Max"

The simulator has no face tracking, so the debug build shows store/demo-face.jpg, a made-up person,
in place of the camera, with her face from store/demo-face.json (Blarf/Camera/StandIn.swift says how
it's made). The captures go to store/captures/ios/, named after the screens in screens.json;
render.py puts them in frames.
"""
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

STORE = Path(__file__).resolve().parent
DEST = STORE / "captures" / "ios"
APP = "com.blarf.app"
DEVICE = sys.argv[1] if len(sys.argv) > 1 else sys.exit(__doc__)
SMILE = "mouthSmileLeft=0.6,mouthSmileRight=0.6"

# The screen's name, what to launch the app with, and how many seconds later to photograph it.
SHOTS = [
    ("1-blarf", dict(WEAR="blarf", ACT="jawOpen=0.75"), 8),
    ("2-pup", dict(WEAR="dog", ACT=SMILE), 7),
    ("3-pile", dict(WEAR="googly,fancy", ACT=SMILE), 7),
    ("4-bigeyes", dict(WEAR="bigeyes", AMOUNT="0.93"), 7),
    ("5-squishy", dict(WEAR="squishy", SCENE="squish"), 10),
    ("6-video", dict(WEAR="blarf", ACT="jawOpen=0.75", SCENE="video"), 9),
    ("7-photo", dict(SCENE="edit", PHOTO_WEAR="royal"), 11),
    ("8-free", dict(WEAR="hearts", ACT=SMILE), 7),
]


def run(*command: str, **options) -> None:
    subprocess.run(command, check=True, **options)


def simctl(*args: str, **options) -> None:
    run("xcrun", "simctl", *args, **options)


def main() -> None:
    DEST.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        run("xcodebuild", "-project", str(STORE.parent / "Blarf.xcodeproj"), "-scheme", "Blarf", "-configuration", "Debug",
            "-destination", "generic/platform=iOS Simulator", "-derivedDataPath", str(work / "build"),
            "CODE_SIGNING_ALLOWED=NO", "-quiet", "build")
        subprocess.run(["xcrun", "simctl", "boot", DEVICE], capture_output=True)  # fails if it's on already
        simctl("bootstatus", DEVICE, stdout=subprocess.DEVNULL)
        simctl("install", DEVICE, str(work / "build/Build/Products/Debug-iphonesimulator/Blarf.app"))
        simctl("privacy", DEVICE, "grant", "microphone", APP)
        simctl("status_bar", DEVICE, "override", "--time", "9:41", "--batteryState", "charged", "--batteryLevel", "100",
               "--cellularBars", "4", "--wifiBars", "3")

        # The photo mirrored, like the front camera, and the outlines Vision finds in it for photo mode.
        stand = work / "stand"
        stand.mkdir()
        run("sips", "--flip", "horizontal", str(STORE / "demo-face.jpg"), "--out", str(stand / "face.jpg"), stdout=subprocess.DEVNULL)
        shutil.copy(STORE / "demo-face.json", stand / "face.json")
        marks = stand / "marks.json"
        marks.write_bytes(subprocess.run(["swift", str(STORE / "face-landmarks.swift"), str(stand / "face.jpg")],
                                         check=True, capture_output=True).stdout)
        try:
            for name, want, wait in SHOTS:
                settings = {"STAND_IN": str(stand), "PHOTO_LANDMARKS": str(marks), **want}
                simctl("launch", "--terminate-running-process", DEVICE, APP, "-hasRecorded", "YES", stdout=subprocess.DEVNULL,
                       env={**os.environ, **{f"SIMCTL_CHILD_BLARF_{key}": value for key, value in settings.items()}})
                time.sleep(wait)
                simctl("io", DEVICE, "screenshot", str(DEST / f"{name}.png"), stderr=subprocess.DEVNULL)
                print(name)
        finally:
            subprocess.run(["xcrun", "simctl", "terminate", DEVICE, APP], capture_output=True)
            simctl("status_bar", DEVICE, "clear")


if __name__ == "__main__":
    main()
