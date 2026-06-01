import argparse
import cv2
import json
import msvcrt
import os
import subprocess
import time
from io import BytesIO
from datetime import datetime
from pathlib import Path
from PIL import Image

BASE_DIR = Path(__file__).resolve().parents[1]
CONFIG_PATH = BASE_DIR / "config.json"
DEFAULT_IMAGE_DIR = Path(r"D:\Automobile\images")


def load_config() -> dict:
    if not CONFIG_PATH.exists():
        raise FileNotFoundError(f"Missing config: {CONFIG_PATH}")
    return json.loads(CONFIG_PATH.read_text(encoding="utf-8-sig"))


def run_checked(args, timeout=20):
    print(">", " ".join(str(a) for a in args))
    return subprocess.run(args, capture_output=True, text=True, timeout=timeout, check=True)


def adb_cmd(adb_path: str, serial: str, *args: str):
    return [adb_path, "-s", serial, *args]


def ensure_device(adb_path: str, serial: str):
    result = run_checked([adb_path, "devices"])
    lines = [ln.strip() for ln in result.stdout.splitlines()[1:] if ln.strip()]
    online = [ln.split()[0] for ln in lines if len(ln.split()) >= 2 and ln.split()[1] == "device"]
    if serial not in online:
        raise RuntimeError(
            f"Device '{serial}' not in adb devices online list: {online}. "
            f"Check USB cable + USB debugging + Allow RSA prompt on phone."
        )


def capture_screen_png(adb_path: str, serial: str, out_path: Path):
    out_path.parent.mkdir(parents=True, exist_ok=True)
    raw = subprocess.run(
        adb_cmd(adb_path, serial, "exec-out", "screencap", "-p"),
        capture_output=True,
        check=True,
        timeout=20,
    ).stdout
    png = _select_valid_png_bytes(raw)
    if png is None:
        png = _capture_via_pull(adb_path, serial, out_path)
    else:
        out_path.write_bytes(png)
    print(f"Saved screenshot: {out_path}")


def _select_valid_png_bytes(raw: bytes):
    if not raw:
        return None

    sig = b"\x89PNG\r\n\x1a\n"
    candidates = [
        raw,
        raw.replace(b"\r\r\n", b"\r\n"),
        raw.replace(b"\r\r\n", b"\n"),
        raw.replace(b"\r\n", b"\n"),
    ]
    seen = set()
    for candidate in candidates:
        if candidate in seen:
            continue
        seen.add(candidate)

        idx = candidate.find(sig)
        if idx >= 0:
            candidate = candidate[idx:]
        if not _is_valid_png(candidate):
            continue
        return candidate
    return None


def _is_valid_png(data: bytes) -> bool:
    try:
        with Image.open(BytesIO(data)) as im:
            im.verify()
        return True
    except Exception:
        return False


def _capture_via_pull(adb_path: str, serial: str, out_path: Path) -> bytes:
    remote = "/sdcard/__automobile_capture.png"
    subprocess.run(adb_cmd(adb_path, serial, "shell", "screencap", "-p", remote), check=True, timeout=20)
    subprocess.run(adb_cmd(adb_path, serial, "pull", remote, str(out_path)), check=True, timeout=20)
    subprocess.run(adb_cmd(adb_path, serial, "shell", "rm", remote), check=False, timeout=20)
    data = out_path.read_bytes()
    if not _is_valid_png(data):
        raise RuntimeError("Captured PNG is invalid even after adb pull fallback.")
    return data


def capture_with_timestamp(adb_path: str, serial: str, image_dir: Path) -> Path:
    out_png = build_short_timestamp_path(image_dir, "image", ".png")
    capture_screen_png(adb_path, serial, out_png)
    return out_png


def build_short_timestamp_path(base_dir: Path, prefix: str, suffix: str) -> Path:
    base_dir.mkdir(parents=True, exist_ok=True)
    ts = datetime.now().strftime("%y%m%d%H%M%S")
    path = base_dir / f"{prefix}_{ts}{suffix}"
    if not path.exists():
        return path
    idx = 2
    while True:
        alt = base_dir / f"{prefix}_{ts}_{idx}{suffix}"
        if not alt.exists():
            return alt
        idx += 1


def select_manual_crop(full_png: Path) -> tuple[Path | None, dict | None]:
    img = cv2.imread(str(full_png), cv2.IMREAD_UNCHANGED)
    if img is None:
        raise RuntimeError(f"Khong doc duoc anh de crop: {full_png}")

    view = img
    if len(img.shape) == 3 and img.shape[2] == 4:
        view = cv2.cvtColor(img, cv2.COLOR_BGRA2BGR)

    window_name = "Automobile Crop - Keo chuot, ENTER/SPACE de luu, C de bo"
    cv2.namedWindow(window_name, cv2.WINDOW_NORMAL)
    cv2.resizeWindow(window_name, 1200, 800)
    x, y, w, h = [int(v) for v in cv2.selectROI(window_name, view, showCrosshair=True, fromCenter=False)]
    cv2.destroyWindow(window_name)
    cv2.waitKey(1)

    if w <= 0 or h <= 0:
        print("Crop bi huy (khong co vung hop le).")
        return None, None

    cropped = img[y:y + h, x:x + w]
    crop_path = full_png.with_name(full_png.stem + "_crop.png")
    if not cv2.imwrite(str(crop_path), cropped):
        raise RuntimeError(f"Khong luu duoc anh crop: {crop_path}")

    roi_meta = {
        "left": x,
        "top": y,
        "width": w,
        "height": h,
        "center_x": x + w // 2,
        "center_y": y + h // 2,
    }
    return crop_path, roi_meta


def tap(adb_path: str, serial: str, x: int, y: int):
    run_checked(adb_cmd(adb_path, serial, "shell", "input", "tap", str(x), str(y)))


def launch_scrcpy(scrcpy_path: str, serial: str):
    scrcpy = Path(scrcpy_path)
    if not scrcpy.exists():
        raise FileNotFoundError(f"scrcpy.exe not found: {scrcpy}")
    args = [str(scrcpy), "-s", serial]
    print(">", " ".join(args))
    subprocess.Popen(args, cwd=str(scrcpy.parent))


def interactive_capture_loop(adb_path: str, serial: str, image_dir: Path):
    print("\nUSB debug interactive mode")
    print("- Bam P de chup anh FULL va mo cua so keo chuot crop thu cong")
    print("- Bam K de chup anh FULL only (khong crop)")
    print("- Sau khi keo: ENTER/SPACE de luu crop, C de bo crop")
    print("- Bam Q de thoat\n")

    while True:
        if msvcrt.kbhit():
            key = msvcrt.getwch().lower()
            if key == "p":
                try:
                    full_png = capture_with_timestamp(adb_path, serial, image_dir)
                    crop_png, roi_meta = select_manual_crop(full_png)
                    if crop_png:
                        print(f"Saved crop image: {crop_png}")
                        print(f"Crop ROI: {roi_meta}")
                except Exception as exc:
                    print(f"Capture failed: {exc}")
            elif key == "k":
                try:
                    full_png = capture_with_timestamp(adb_path, serial, image_dir)
                    print(f"Saved full image only: {full_png}")
                except Exception as exc:
                    print(f"Capture failed: {exc}")
            elif key == "q":
                print("Exit interactive mode.")
                return
        time.sleep(0.05)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--once", action="store_true", help="Capture one frame then exit")
    parser.add_argument("--no-scrcpy", action="store_true", help="Do not launch scrcpy window")
    args = parser.parse_args()

    cfg = load_config()
    adb_path = str((BASE_DIR / cfg["adb_path"]).resolve())
    scrcpy_path = str((BASE_DIR / cfg["scrcpy_path"]).resolve())
    serial = (os.environ.get("ADB_SERIAL") or cfg["phone_serial"]).strip()

    image_dir_cfg = str(cfg.get("image_dir", "")).strip()
    image_dir = Path(image_dir_cfg) if image_dir_cfg else DEFAULT_IMAGE_DIR

    if serial == "YOUR_DEVICE_SERIAL":
        print("Please edit config.json -> phone_serial first.")
        return

    if not Path(adb_path).exists():
        raise FileNotFoundError(f"adb.exe not found: {adb_path}")

    run_checked([adb_path, "start-server"])
    ensure_device(adb_path, serial)

    if not args.no_scrcpy:
        launch_scrcpy(scrcpy_path, serial)

    if args.once:
        full_png = capture_with_timestamp(adb_path, serial, image_dir)
        print(f"Captured one frame: {full_png}")
        return

    interactive_capture_loop(adb_path, serial, image_dir)


if __name__ == "__main__":
    main()
