"""
Send one image, receive processed result, save to disk.
Useful for latency measurement and regression testing.
"""

import serial
import numpy as np
import cv2
import struct
import time
import argparse

CMD_FRAME_START = 0x10
CMD_GET_PERF    = 0x21
FRAME_SOF       = 0xAA
FRAME_EOF       = 0x55


def send_image(ser, gray: np.ndarray):
    h, w = gray.shape
    header = bytes([
        CMD_FRAME_START,
        (w >> 8) & 0xFF, w & 0xFF,
        (h >> 8) & 0xFF, h & 0xFF,
    ])
    ser.write(header + gray.tobytes())


def recv_image(ser, w, h) -> tuple:
    while True:
        b = ser.read(1)
        if not b:
            return None, {}
        if b[0] == FRAME_SOF:
            break

    pixels = w * h
    data = b""
    while len(data) < pixels:
        chunk = ser.read(pixels - len(data))
        if not chunk:
            return None, {}
        data += chunk

    tail = ser.read(6)
    meta = {}
    if len(tail) >= 5 and tail[0] == FRAME_EOF:
        meta["cycles"] = struct.unpack(">I", tail[1:5])[0]
    if len(tail) >= 6:
        meta["motion"] = bool(tail[5] & 0x01)

    return np.frombuffer(data, dtype=np.uint8).reshape(h, w), meta


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("input",  help="Input image path")
    ap.add_argument("output", help="Output image path")
    ap.add_argument("--port", default="/dev/ttyUSB0")
    ap.add_argument("--baud", type=int, default=921600)
    ap.add_argument("--width",  type=int, default=320)
    ap.add_argument("--height", type=int, default=240)
    args = ap.parse_args()

    img = cv2.imread(args.input, cv2.IMREAD_GRAYSCALE)
    img = cv2.resize(img, (args.width, args.height))

    ser = serial.Serial(args.port, args.baud, timeout=3)
    time.sleep(0.1)

    t0 = time.perf_counter()
    send_image(ser, img)
    result, meta = recv_image(ser, args.width, args.height)
    t1 = time.perf_counter()

    if result is None:
        print("No response from FPGA")
        ser.close()
        return

    cv2.imwrite(args.output, result)
    round_trip_ms = (t1 - t0) * 1000
    print(f"Saved: {args.output}")
    print(f"Round-trip: {round_trip_ms:.1f} ms")
    if "cycles" in meta:
        print(f"FPGA cycles: {meta['cycles']:,}")
        print(f"FPGA time @ 100MHz: {meta['cycles'] / 100e6 * 1000:.3f} ms")
    if meta.get("motion"):
        print("Motion detected in frame")

    ser.close()


if __name__ == "__main__":
    main()
