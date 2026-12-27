"""Soft local signal to exercise the output. No recording, no changes to volume."""
import math
from pathlib import Path
import struct
import subprocess
import tempfile
import wave

inspector = Path(__file__).resolve().parents[1] / "_build" / "InspectOutput"
if not inspector.exists():
    raise SystemExit("Run ./build.sh to build the output checker first.")
subprocess.run([str(inspector)],check=True)
subprocess.run(["pgrep", "-x", "ScreenVolume"],check=True)
with tempfile.TemporaryDirectory() as directory:
    path = Path(directory) / "test.wav"
    rate, length = 48000, 18500
    with wave.open(str(path), "wb") as out:
        out.setparams((2, 2, rate, 0, "NONE", "not compressed"))
        for i in range(length):
            envelope = math.sin(math.pi*i / length)**2
            sample = round(105 * envelope * math.sin(2*math.pi*523.25*i/rate))
            out.writeframesraw(struct.pack("<hh", sample,sample))
    subprocess.run([str(inspector)], check=True, stdout=subprocess.DEVNULL)
    subprocess.run(["afplay",str(path)],check=True)
