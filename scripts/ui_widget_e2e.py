#!/usr/bin/env python3
"""Adds the BatteryBot Full widget to the emulator home screen through the
real user path: open Settings in the app, tap "Add BatteryBot Full widget",
confirm the launcher's pin dialog, then read the home screen back to prove
the widget rendered live battery text.

Run by scripts/ci_e2e.sh after the real debug APK is installed and launched.
"""
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

PKG = os.environ.get('APP_PKG', 'com.darshancomputing.BatteryIndicatorPro')
ART = os.environ.get('ARTIFACTS', 'artifacts')
os.makedirs(ART, exist_ok=True)


def adb(*args, timeout=40):
    try:
        return subprocess.run(['adb', *args], capture_output=True, text=True, timeout=timeout).stdout
    except subprocess.TimeoutExpired:
        return ''


def dump():
    for _ in range(4):
        adb('shell', 'uiautomator', 'dump', '/sdcard/ui.xml', timeout=60)
        xml = adb('shell', 'cat', '/sdcard/ui.xml')
        if '<hierarchy' in xml:
            try:
                return ET.fromstring(xml)
            except ET.ParseError:
                pass
        time.sleep(1.0)
    return None


def text_of(node):
    return (node.attrib.get('text') or node.attrib.get('content-desc') or '').strip()


def center(node):
    m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', node.attrib.get('bounds', ''))
    if not m:
        return None
    x1, y1, x2, y2 = map(int, m.groups())
    return (x1 + x2) // 2, (y1 + y2) // 2


def tap(node):
    c = center(node)
    if not c:
        return False
    adb('shell', 'input', 'tap', str(c[0]), str(c[1]))
    return True


def find(root, pred):
    if root is None:
        return None
    for n in root.iter('node'):
        if pred(n):
            return n
    return None


def save(root, name):
    if root is not None:
        try:
            ET.ElementTree(root).write(os.path.join(ART, name), encoding='utf-8', xml_declaration=True)
        except OSError:
            pass


def home_has_widget():
    for _ in range(3):
        time.sleep(1.5)
        root = dump()
        save(root, 'widget_step4_home.xml')
        joined = '\n'.join(text_of(n) for n in root.iter('node')) if root is not None else ''
        has_brand = 'BATTERYBOT' in joined.upper()
        has_percent = re.search(r'\d{1,3}%', joined) is not None
        if has_brand and has_percent:
            print('HOME_WIDGET_TEXT:', ' | '.join(t for t in joined.split('\n') if t)[:900])
            return True
        adb('shell', 'input', 'swipe', '950', '1200', '150', '1200', '300')
    return False


def main():
    adb('shell', 'am', 'start', '-n', PKG + '/.MainActivity')
    time.sleep(3.5)

    # Open the Settings tab from the bottom navigation.
    root = dump()
    save(root, 'widget_step1_app.xml')
    settings = find(root, lambda n: text_of(n).split('\n')[0].strip() == 'Settings')
    if settings is None:
        visible = [text_of(n) for n in root.iter('node') if text_of(n)] if root is not None else []
        print('WIDGET_FAIL: Settings tab not found; visible:', visible[:12])
        return 1
    tap(settings)
    time.sleep(1.8)

    # Scroll until the Full widget row is visible.
    btn = None
    for _ in range(18):
        root = dump()
        btn = find(root, lambda n: 'Add BatteryBot Full widget' in text_of(n))
        if btn is not None:
            break
        adb('shell', 'input', 'swipe', '540', '1750', '540', '600', '350')
        time.sleep(1.0)
    save(root, 'widget_step2_settings.xml')
    if btn is None:
        print('WIDGET_FAIL: Add BatteryBot Full widget row not found in Settings')
        return 1
    c = center(btn)
    print('TAP_PIN_BUTTON', c)
    # Tap the row text itself (the row is the tap target).
    adb('shell', 'input', 'tap', str(c[0]), str(c[1]))

    # Confirm the launcher's pin dialog.
    added = False
    for _ in range(16):
        time.sleep(1.2)
        root = dump()
        save(root, 'widget_step3_dialog.xml')
        if root is None:
            continue
        other_pkg = lambda n: not n.attrib.get('package', '').startswith(PKG)
        confirm = find(root, lambda n: other_pkg(n) and n.attrib.get('resource-id', '').endswith(':id/button1'))
        if confirm is None:
            confirm = find(
                root,
                lambda n: other_pkg(n)
                and n.attrib.get('clickable') == 'true'
                and any(w in text_of(n).lower() for w in ('add', 'pin'))
                and 'cancel' not in text_of(n).lower()
                and 'pick' not in text_of(n).lower(),
            )
        if confirm is not None:
            print('TAP_DIALOG_CONFIRM', text_of(confirm), center(confirm))
            tap(confirm)
            added = True
            break
    if not added:
        print('WIDGET_FAIL: launcher pin confirmation not found')
        return 1

    time.sleep(3.0)
    adb('shell', 'input', 'keyevent', 'KEYCODE_HOME')
    time.sleep(1.0)

    if not home_has_widget():
        print('WIDGET_FAIL: widget text not found on home screen')
        return 1
    print('WIDGET_OK: home-screen widget shows live battery text')
    return 0


if __name__ == '__main__':
    sys.exit(main())
