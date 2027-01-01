#!/usr/bin/env python3
"""The screens of happs2/lab from their source, on the hlab that runs, in a window that is not on the screen.
It only looks and asks: every question is answered with Cancel. Nothing is pushed, pulled, built, updated or restarted.

    screen_test.py [--pictures FOLDER]
"""
import os, re, sys, time

sys.path.insert(0, (os.environ.get("BLOOD_LIB") or os.path.expanduser("~/hero/code/blood_lib")) + "/testing")
from blood_ui import Ui

HAPP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/services/blood_lab/happs2/lab"
HNAV = os.environ.get("HNAV") or os.path.expanduser("~/hero/bin/hnav")
PICTURES = sys.argv[sys.argv.index("--pictures") + 1] if "--pictures" in sys.argv else ""
WINDOW = "test_lab_screens"


class Screen:
    def __init__(self, ui): self.ui = ui

    def find(self, kind, label):
        return re.search(rf'^(\S+)\s+{kind} "{re.escape(label)}".*$', self.ui("ui_elements", find=label), re.M)

    def wait(self, kind, label, seconds=30):
        end = time.time() + seconds
        while time.time() < end:
            m = self.find(kind, label)
            if m: return m
            time.sleep(0.2)
        self.picture("failed")
        raise AssertionError(f"no {kind} {label!r}")

    def gone(self, kind, label, seconds=8):
        end = time.time() + seconds
        while self.find(kind, label):
            assert time.time() < end, f"{kind} {label!r} is still there"
            time.sleep(0.2)

    def press(self, label, kind=r"\w+"):
        """A click does not reach what is out of view, so the page goes down until it is in view."""
        m = self.wait(kind, label)
        for _ in range(12):
            y = int(re.search(r"at -?\d+,(-?\d+) size", m[0])[1])
            if 40 < y < 760: break
            self.ui("ui_scroll", x=8, y=500, dy=max(-500, min(500, y - 400)))
            time.sleep(0.2)
            m = self.wait(kind, label)
        self.ui("ui_click", on=m[1])

    def tab(self, name):
        for _ in range(8): self.ui("ui_scroll", x=8, y=500, dy=-3000)
        self.press(name, "text")
        time.sleep(0.5)

    def picture(self, name):
        if PICTURES: open(f"{PICTURES}/lab_{name}.png", "wb").write(self.ui.picture("ui_screenshot"))


def use(s):
    s.wait("text", "hero_proc alive")
    # What is lowest on the longest page can be reached.
    s.press("Keep a repo", "button")
    s.wait("text", "Commit or build")
    s.ui("ui_key", keys=["Escape"])
    s.gone("text", "Commit or build")
    s.picture("services")
    print("ok: Services: the bottom of the page")

    s.tab("System")
    s.press("Kimi", "text")
    s.wait("text", "hlab agent --kimi")
    s.picture("system")
    print("ok: System: the agent line")

    s.tab("Repos")
    s.press("Push all", "button")
    s.wait("text", "The same message for all")
    for x in ("Also to main or integration", "Also to a protected branch"): s.wait(r"\w+", x)
    s.picture("push_all")
    s.ui("ui_key", keys=["Escape"])
    s.gone("text", "The same message for all")
    print("ok: Repos: Push all shows its two switches")

    # Of two repos one after the other, the second never stands with what is known of the first.
    for name in ("blood_lab", "blood_lib"):
        s.ui("ui_scroll", x=8, y=500, dy=-3000)
        s.press("Find", "text field")
        s.ui("ui_key", keys=["ctrl+a"])
        s.ui("ui_type", text=name)
        time.sleep(0.5)
        s.press("Open", "button")
        for _ in range(60):
            seen = set(re.findall(r'text "(?:blood_code/)(\w+), (?:public|private)', s.ui("ui_elements", find="blood_code/")))
            assert seen <= {name}, f"{name} shows {seen}"
            if seen: break
            time.sleep(0.2)
        assert seen, f"the Forge says nothing of {name}"
        s.picture(name)
        s.press("Close", "button")
    print("ok: Repos: what the Forge knows belongs to the repo that is open")

    s.tab("Apps")
    s.press("What is old?", "button")
    s.wait("text", "This would go: nothing is changed yet")
    s.picture("apps")
    print("ok: Apps: the dry run stays, with what was looked at")

    s.tab("Tools")
    s.press("Check", "button")
    end = time.time() + 20
    while "checks are good" not in s.ui("ui_elements", find="checks are good"):
        assert time.time() < end, "no answer"
        time.sleep(0.2)
    s.picture("tools")
    print("ok: Tools: without a folder too")


if __name__ == "__main__":
    with Ui() as ui:
        ui("ui_start", window=WINDOW, command=[HNAV, "--app", HAPP, "--debug", WINDOW])
        try: use(Screen(ui))
        finally: ui("ui_stop", window=WINDOW)
