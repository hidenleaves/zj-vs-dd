"""Windows GUI smoke: launch only this game, click controls, capture its client.

Requires Python 3 + Pillow on Windows. Never reads credentials or captures the
whole desktop; screenshots are cropped to the game client after foregrounding.
"""
import argparse
import ctypes
from ctypes import wintypes
import subprocess
import time
from pathlib import Path
from PIL import ImageGrab


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--godot', required=True)
    args = parser.parse_args()
    project = Path(__file__).resolve().parents[1]
    artifacts = project / 'artifacts'
    screenshots = project / 'docs/screenshots'
    artifacts.mkdir(exist_ok=True)
    screenshots.mkdir(parents=True, exist_ok=True)
    user32 = ctypes.windll.user32
    user32.SetProcessDPIAware()
    user32.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
    user32.PostMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
    user32.SetForegroundWindow.argtypes = [wintypes.HWND]
    user32.GetClientRect.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.RECT)]
    user32.ClientToScreen.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.POINT)]
    user32.GetForegroundWindow.restype = wintypes.HWND
    callback_type = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    output = artifacts / 'gui-smoke.log'
    with output.open('w', encoding='utf-8') as log:
        process = subprocess.Popen([args.godot, '--path', str(project), '--position', '60,60', '--resolution', '1280x720'], stdout=log, stderr=subprocess.STDOUT)
        hwnd = None
        try:
            deadline = time.monotonic() + 15
            while time.monotonic() < deadline:
                found = []
                @callback_type
                def visit(window, _):
                    pid = wintypes.DWORD()
                    user32.GetWindowThreadProcessId(window, ctypes.byref(pid))
                    title = ctypes.create_unicode_buffer(256)
                    user32.GetWindowTextW(window, title, len(title))
                    if pid.value == process.pid and user32.IsWindowVisible(window) and 'zj vs dd' in title.value:
                        found.append(window)
                    return True
                user32.EnumWindows(visit, 0)
                if found:
                    hwnd = found[0]
                    break
                if process.poll() is not None:
                    raise RuntimeError('Game exited before its window appeared')
                time.sleep(0.1)
            if not hwnd:
                raise RuntimeError('No game window found')
            user32.SetForegroundWindow(hwnd)
            time.sleep(0.8)
            if user32.GetForegroundWindow() != hwnd:
                raise RuntimeError('Cannot foreground game safely; screenshot cancelled')
            rect = wintypes.RECT()
            user32.GetClientRect(hwnd, ctypes.byref(rect))
            width, height = rect.right, rect.bottom
            assert width >= 640 and height >= 360
            scale = min(width / 640, height / 360)
            scale = max(1, int(scale))
            offset_x, offset_y = (width - 640 * scale) // 2, (height - 360 * scale) // 2
            def click(x, y):
                px, py = int(offset_x + x * scale), int(offset_y + y * scale)
                packed = (py << 16) | px
                user32.PostMessageW(hwnd, 0x0200, 0, packed)
                user32.PostMessageW(hwnd, 0x0201, 1, packed)
                user32.PostMessageW(hwnd, 0x0202, 0, packed)
                time.sleep(0.2)
            def capture(filename):
                if user32.GetForegroundWindow() != hwnd:
                    raise RuntimeError('Game lost foreground; screenshot cancelled')
                origin = wintypes.POINT(0, 0)
                user32.ClientToScreen(hwnd, ctypes.byref(origin))
                ImageGrab.grab(bbox=(origin.x, origin.y, origin.x + width, origin.y + height)).save(screenshots / filename)
            click(465, 315)  # disable automatic preview
            click(280, 317)  # next preset -> black hole
            time.sleep(0.2)
            capture('foundation-black-hole.png')
            click(379, 317)  # reset -> dimensional slash
            click(183, 317)  # play button
            time.sleep(0.2)
            capture('foundation.png')
            def key(vk):
                scan = user32.MapVirtualKeyW(vk, 0) << 16
                user32.PostMessageW(hwnd, 0x0100, vk, scan | 1)
                user32.PostMessageW(hwnd, 0x0101, vk, scan | 0xC0000001)
                time.sleep(0.2)
            # Next remains focused: Space must play, not activate Next again.
            click(280, 317)
            key(0x20)  # Space
            key(0x56)  # V wraps to slash
            key(0x52)  # R resets
            key(0x56)  # V returns to black hole
            time.sleep(0.3)
            user32.PostMessageW(hwnd, 0x0010, 0, 0)
            process.wait(timeout=10)
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=10)
    text = output.read_text(encoding='utf-8')
    assert 'FOUNDATION_READY' in text, text
    assert text.count('FX_SELECTED 黑洞 / MIT') >= 2, 'Button or V keyboard action did not select black hole: ' + text
    assert 'FX_PLAYED 0' in text, 'Reset click did not reach UI: ' + text
    assert 'FX_PLAYED 1' in text, 'Play click did not reach UI: ' + text
    assert 'SCRIPT ERROR' not in text and '\nERROR:' not in text, text
    assert 'FX_PLAYED 3' in text, 'Space did not play while Next button held focus: ' + text
    assert text.count('FX_PLAYED 0') >= 2, 'R shortcut did not reset: ' + text
    print('GUI_SMOKE_OK: next/reset/play buttons + Space/V/R shortcuts; two game-client screenshots captured.')


if __name__ == '__main__':
    main()
