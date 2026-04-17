"""
Real-time webcam -> UART -> FPGA -> display
Sends grayscale frames over serial, receives processed frames back.
"""

import cv2
import serial
import numpy as np
import tkinter as tk
from tkinter import ttk
from PIL import Image, ImageTk
import threading
import queue
import time
import struct
import argparse

IMG_W = 320
IMG_H = 240

CMD_SET_FILTER  = 0x01
CMD_SET_THRESH  = 0x02
CMD_SET_BRIGHT  = 0x03
CMD_FRAME_START = 0x10
CMD_GET_HIST    = 0x20
CMD_GET_PERF    = 0x21
CMD_SET_MORPH   = 0x04
CMD_SET_HEQ     = 0x05
CMD_DIFF_MODE   = 0x06

FRAME_SOF = 0xAA
FRAME_EOF = 0x55

FILTER_NAMES = ["Passthrough", "Sobel", "Gaussian", "Laplacian", "Sharpen", "Emboss"]
MORPH_NAMES  = ["Off", "Erode", "Dilate"]


class FPGASession:
    def __init__(self, port, baud=921600):
        self.ser = serial.Serial(port, baud, timeout=0.5)
        self.lock = threading.Lock()

    def send(self, data: bytes):
        with self.lock:
            self.ser.write(data)

    def set_filter(self, idx):
        self.send(bytes([CMD_SET_FILTER, idx]))

    def set_threshold(self, val):
        self.send(bytes([CMD_SET_THRESH, val]))

    def set_brightness_contrast(self, contrast_q44, brightness_s8):
        b = brightness_s8 & 0xFF
        self.send(bytes([CMD_SET_BRIGHT, contrast_q44, b]))

    def set_morph(self, mode):
        self.send(bytes([CMD_SET_MORPH, mode]))

    def set_diff_mode(self, enabled, thresh):
        self.send(bytes([CMD_DIFF_MODE, int(enabled), thresh]))

    def send_frame(self, gray: np.ndarray):
        h, w = gray.shape
        header = bytes([
            CMD_FRAME_START,
            (w >> 8) & 0xFF, w & 0xFF,
            (h >> 8) & 0xFF, h & 0xFF,
        ])
        self.send(header + gray.tobytes())

    def recv_frame(self, expected_pixels) -> tuple[np.ndarray | None, dict]:
        """
        Reads until 0xAA, then expected_pixels bytes, then 0x55 + 5 status bytes.
        Returns (frame_array, metadata) or (None, {}) on timeout/error.
        """
        meta = {}
        raw = self.ser.read(1)
        if not raw or raw[0] != FRAME_SOF:
            return None, meta

        data = b""
        while len(data) < expected_pixels:
            chunk = self.ser.read(expected_pixels - len(data))
            if not chunk:
                return None, meta
            data += chunk

        tail = self.ser.read(6)  # 0x55 + 4 cycle bytes + 1 motion byte
        if len(tail) >= 1 and tail[0] == FRAME_EOF:
            if len(tail) >= 5:
                meta["cycles"]       = struct.unpack(">I", tail[1:5])[0]
            if len(tail) >= 6:
                meta["motion"]       = bool(tail[5] & 0x01)

        frame = np.frombuffer(data, dtype=np.uint8).reshape(IMG_H, IMG_W)
        return frame, meta

    def request_histogram(self) -> np.ndarray | None:
        self.send(bytes([CMD_GET_HIST]))
        raw = self.ser.read(256 * 3)
        if len(raw) < 256 * 3:
            return None
        hist = np.zeros(256, dtype=np.uint32)
        for i in range(256):
            hist[i] = (raw[i*3] << 16) | (raw[i*3+1] << 8) | raw[i*3+2]
        return hist

    def close(self):
        self.ser.close()


class App:
    def __init__(self, root, fpga: FPGASession):
        self.root = root
        self.fpga = fpga
        self.running = True
        self.rx_queue = queue.Queue(maxsize=2)
        self.cap = cv2.VideoCapture(0)
        self.cap.set(cv2.CAP_PROP_FRAME_WIDTH,  IMG_W)
        self.cap.set(cv2.CAP_PROP_FRAME_HEIGHT, IMG_H)

        self._build_ui()
        self._start_threads()

    def _build_ui(self):
        self.root.title("FPGA Image Processor")
        self.root.configure(bg="#1a1a1a")
        self.root.resizable(False, False)

        top_row = tk.Frame(self.root, bg="#1a1a1a")
        top_row.pack(padx=10, pady=10)

        # Original feed
        lf1 = tk.LabelFrame(top_row, text="Camera", bg="#1a1a1a", fg="#aaaaaa",
                             font=("Helvetica", 9))
        lf1.pack(side=tk.LEFT, padx=5)
        self.canvas_orig = tk.Label(lf1, bg="#000000")
        self.canvas_orig.pack()

        # FPGA output
        lf2 = tk.LabelFrame(top_row, text="FPGA Output", bg="#1a1a1a", fg="#aaaaaa",
                             font=("Helvetica", 9))
        lf2.pack(side=tk.LEFT, padx=5)
        self.canvas_proc = tk.Label(lf2, bg="#000000")
        self.canvas_proc.pack()

        ctrl = tk.Frame(self.root, bg="#1a1a1a")
        ctrl.pack(padx=10, pady=(0, 10), fill=tk.X)

        # Filter selector
        tk.Label(ctrl, text="Filter", bg="#1a1a1a", fg="#cccccc",
                 font=("Helvetica", 9)).grid(row=0, column=0, sticky="w", padx=(0,4))
        self.filter_var = tk.IntVar(value=1)
        for i, name in enumerate(FILTER_NAMES):
            tk.Radiobutton(ctrl, text=name, variable=self.filter_var, value=i,
                           command=self._on_filter,
                           bg="#1a1a1a", fg="#cccccc", selectcolor="#333333",
                           font=("Helvetica", 9), activebackground="#1a1a1a").grid(
                           row=0, column=i+1, padx=3)

        # Threshold
        tk.Label(ctrl, text="Threshold", bg="#1a1a1a", fg="#cccccc",
                 font=("Helvetica", 9)).grid(row=1, column=0, sticky="w", pady=4)
        self.thresh_var = tk.IntVar(value=50)
        ts = ttk.Scale(ctrl, from_=0, to=255, variable=self.thresh_var,
                       orient=tk.HORIZONTAL, length=200,
                       command=lambda _: self._on_thresh())
        ts.grid(row=1, column=1, columnspan=3, sticky="w")
        self.thresh_lbl = tk.Label(ctrl, textvariable=self.thresh_var,
                                   bg="#1a1a1a", fg="#cccccc", font=("Helvetica", 9), width=4)
        self.thresh_lbl.grid(row=1, column=4, sticky="w")

        # Morph
        tk.Label(ctrl, text="Morph", bg="#1a1a1a", fg="#cccccc",
                 font=("Helvetica", 9)).grid(row=2, column=0, sticky="w")
        self.morph_var = tk.IntVar(value=0)
        for i, name in enumerate(MORPH_NAMES):
            tk.Radiobutton(ctrl, text=name, variable=self.morph_var, value=i,
                           command=self._on_morph,
                           bg="#1a1a1a", fg="#cccccc", selectcolor="#333333",
                           font=("Helvetica", 9), activebackground="#1a1a1a").grid(
                           row=2, column=i+1, padx=3)

        # Motion detection toggle
        self.diff_var = tk.BooleanVar(value=False)
        tk.Checkbutton(ctrl, text="Motion Detection", variable=self.diff_var,
                       command=self._on_diff,
                       bg="#1a1a1a", fg="#cccccc", selectcolor="#333333",
                       font=("Helvetica", 9), activebackground="#1a1a1a").grid(
                       row=2, column=4, padx=10)

        # Status bar
        self.status_var = tk.StringVar(value="Connecting...")
        tk.Label(self.root, textvariable=self.status_var,
                 bg="#111111", fg="#888888", font=("Helvetica", 8),
                 anchor="w").pack(fill=tk.X, padx=0, pady=0)

    def _on_filter(self):   self.fpga.set_filter(self.filter_var.get())
    def _on_thresh(self):   self.fpga.set_threshold(self.thresh_var.get())
    def _on_morph(self):    self.fpga.set_morph(self.morph_var.get())
    def _on_diff(self):     self.fpga.set_diff_mode(self.diff_var.get(), 20)

    def _start_threads(self):
        threading.Thread(target=self._capture_loop,  daemon=True).start()
        threading.Thread(target=self._receive_loop,  daemon=True).start()
        self.root.after(16, self._ui_loop)

    def _capture_loop(self):
        """Grabs webcam frames, converts to gray, sends over UART."""
        while self.running:
            ret, frame = self.cap.read()
            if not ret:
                time.sleep(0.05)
                continue
            gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
            gray = cv2.resize(gray, (IMG_W, IMG_H))
            self.fpga.send_frame(gray)
            self._update_orig(gray)
            time.sleep(1/30)  # cap at 30fps send rate

    def _receive_loop(self):
        """Waits for processed frames from FPGA."""
        while self.running:
            frame, meta = self.fpga.recv_frame(IMG_W * IMG_H)
            if frame is not None:
                if self.rx_queue.full():
                    try: self.rx_queue.get_nowait()
                    except: pass
                self.rx_queue.put((frame, meta))

    def _ui_loop(self):
        try:
            frame, meta = self.rx_queue.get_nowait()
            self._update_proc(frame)
            fps_est = ""
            if "cycles" in meta:
                fps_est = f"  |  {meta['cycles']:,} cycles"
            motion = "  MOTION" if meta.get("motion") else ""
            self.status_var.set(f"{IMG_W}x{IMG_H} @ 921600 baud{fps_est}{motion}")
        except queue.Empty:
            pass
        if self.running:
            self.root.after(16, self._ui_loop)

    def _update_orig(self, gray):
        img = Image.fromarray(gray)
        photo = ImageTk.PhotoImage(img)
        self.canvas_orig.configure(image=photo)
        self.canvas_orig._photo = photo

    def _update_proc(self, gray):
        img = Image.fromarray(gray)
        photo = ImageTk.PhotoImage(img)
        self.canvas_proc.configure(image=photo)
        self.canvas_proc._photo = photo

    def quit(self):
        self.running = False
        self.cap.release()
        self.fpga.close()
        self.root.destroy()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", default="/dev/ttyUSB0",
                        help="Serial port (e.g. COM3 on Windows, /dev/ttyUSB0 on Linux)")
    parser.add_argument("--baud", type=int, default=921600)
    args = parser.parse_args()

    fpga = FPGASession(args.port, args.baud)

    root = tk.Tk()
    app = App(root, fpga)
    root.protocol("WM_DELETE_WINDOW", app.quit)
    root.mainloop()


if __name__ == "__main__":
    main()
