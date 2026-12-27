#!/usr/bin/env python3
import math, os, struct, wave
os.makedirs('app/src/main/res/raw', exist_ok=True)
path = 'app/src/main/res/raw/expose_notification.wav'
rate = 22050
notes = [(659.25, 0.16), (783.99, 0.16), (987.77, 0.24), (783.99, 0.18)]
frames = bytearray()
for freq, duration in notes:
    count = int(rate * duration)
    for i in range(count):
        attack = min(1.0, i / max(1, int(rate * 0.012)))
        release = min(1.0, (count - i) / max(1, int(rate * 0.04)))
        envelope = max(0.0, min(attack, release))
        sample = int(10000 * envelope * math.sin(2 * math.pi * freq * i / rate))
        frames += struct.pack('<h', sample)
    frames += b'\x00\x00' * int(rate * 0.035)
with wave.open(path, 'wb') as out:
    out.setnchannels(1)
    out.setsampwidth(2)
    out.setframerate(rate)
    out.writeframes(frames)
print('Generated EXPOSE AIR notification tone:', path)