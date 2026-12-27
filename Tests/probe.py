"""Soft local signal to exercise the output. No recording, no changes to volume."""
import math
from pathlib import Path
import re
import struct
import subprocess
import tempfile
import wave

state = subprocess.check_output(["system_profiler", "SPAudioDataType"], text=True)
if not re.search(r"P27QBD-RG:\s+Default Output Device: Yes", state):
    raise SystemExit("Skipping. P27QBD-RG is not the default.")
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
    subprocess.run(["afplay",str(path)],check=True)
