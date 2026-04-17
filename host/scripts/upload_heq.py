"""
Request histogram from FPGA, compute equalization LUT, upload it back.
Run once after warm-up frames to calibrate.
"""

import serial
import numpy as np
import argparse
import struct

CMD_GET_HIST = 0x20
CMD_SET_HEQ  = 0x05


def fetch_histogram(ser) -> np.ndarray:
    ser.write(bytes([CMD_GET_HIST]))
    raw = b""
    while len(raw) < 256 * 3:
        chunk = ser.read(256 * 3 - len(raw))
        if not chunk:
            raise TimeoutError("histogram read timed out")
        raw += chunk
    hist = np.zeros(256, dtype=np.uint32)
    for i in range(256):
        hist[i] = (raw[i*3] << 16) | (raw[i*3+1] << 8) | raw[i*3+2]
    return hist


def compute_equalization_lut(hist: np.ndarray) -> np.ndarray:
    cdf = np.cumsum(hist).astype(np.float64)
    cdf_min = cdf[cdf > 0][0]
    total = cdf[-1]
    lut = np.round((cdf - cdf_min) / (total - cdf_min) * 255).astype(np.uint8)
    lut = np.clip(lut, 0, 255)
    return lut


def upload_lut(ser, lut: np.ndarray):
    ser.write(bytes([CMD_SET_HEQ]) + bytes(lut))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", default="/dev/ttyUSB0")
    ap.add_argument("--baud", type=int, default=921600)
    args = ap.parse_args()

    ser = serial.Serial(args.port, args.baud, timeout=2)
    print("Fetching histogram...")
    hist = fetch_histogram(ser)
    print(f"Total pixels counted: {hist.sum():,}")

    lut = compute_equalization_lut(hist)
    print("Uploading LUT...")
    upload_lut(ser, lut)
    print("Done. Histogram equalization active.")
    ser.close()


if __name__ == "__main__":
    main()
