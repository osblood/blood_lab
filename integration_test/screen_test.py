#!/usr/bin/env python3
"""The screens of happs2/lab from their source, on the hlab that runs, in a window that is not on the screen.
It looks and asks: every question is answered with Cancel. Nothing is pulled, built, updated or restarted. What it does for real, it
does to things of its own, and takes them away: a checkout test_lab_screens whose Forge is a folder, and a secret TEST_LAB_SCREENS.

    screen_test.py [--pictures FOLDER]
"""
import os, re, shutil, subprocess, sys, time

sys.path.insert(0, (os.environ.get("BLOOD_LIB") or os.path.expanduser("~/hero/code/blood_lib")) + "/testing")
from blood_ui import Ui

HAPP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/services/blood_lab/happs2/lab"
HNAV = os.environ.get("HNAV") or os.path.expanduser("~/hero/bin/hnav")
PICTURES = sys.argv[sys.argv.index("--pictures") + 1] if "--pictures" in sys.argv else ""
WINDOW = "test_lab_screens"
REPO = os.path.expanduser("~/hero/code/test_lab_screens")
FORGE = os.path.expanduser("~/hero/var/test_lab_screens.git")
SECRET = "TEST_LAB_SCREENS"
HLAB = os.path.expanduser("~/hero/bin/hlab")


def git(*args, at=REPO): return subprocess.run(["git", "-C", at, *args], check=True, capture_output=True, text=True).stdout.strip()


def make_repo():
    subprocess.run(["git", "init", "-q", "--bare", "-b", "development", FORGE], check=True)
    subprocess.run(["git", "clone", "-q", FORGE, REPO], check=True, capture_output=True)
    git("config", "user.name", "test"); git("config", "user.email", "test@localhost")
    git("checkout", "-q", "-b", "development")
    open(f"{REPO}/one.txt", "w").write("one\n")
    git("add", "-A"); git("commit", "-qm", "base"); git("push", "-q", "origin", "development")
    open(f"{REPO}/two.txt", "w").write("two\n")


def leave_merge_open():
    """The Forge and the checkout change the same line, and the merge stops halfway."""
    git("checkout", "-q", "-b", "other"); open(f"{REPO}/one.txt", "w").write("theirs\n"); git("commit", "-qam", "theirs")
    git("checkout", "-q", "development"); open(f"{REPO}/one.txt", "w").write("ours\n"); git("commit", "-qam", "ours")
    subprocess.run(["git", "-C", REPO, "merge", "other"], capture_output=True)
    assert git("ls-files", "--unmerged")


def clean():
    for d in (REPO, FORGE): shutil.rmtree(d, ignore_errors=True)
    subprocess.run([HLAB, "secrets", "delete", SECRET], capture_output=True)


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
        m, was = self.wait(kind, label), ""
        # A question that just got its text still moves.
        while m[0] != was:
            time.sleep(0.3)
            was, m = m[0], self.wait(kind, label)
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

    def type(self, label, text, kind="text field"):
        self.press(label, kind)
        self.ui("ui_key", keys=["ctrl+a"])
        self.ui("ui_type", text=text)
        time.sleep(0.4)

    def sees(self, text): return re.search(rf'^w\w+\s.*{re.escape(text)}', self.ui("ui_elements", find=text), re.M)

    def says(self, text, seconds=30):
        """Somewhere on the page, also within a longer text."""
        end = time.time() + seconds
        while not self.sees(text):
            if time.time() > end:
                self.picture("failed")
                raise AssertionError(f"nothing says {text!r}")
            time.sleep(0.2)

    def cancel(self):
        self.press("Cancel", "button")
        self.gone("button", "Cancel")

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
    s.type("Part of its name", "test_lab_no_such_repo")
    s.says("None has that name")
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
        if not seen: s.picture("failed")
        assert seen, f"the Forge says nothing of {name}"
        s.picture(name)
        s.press("Close", "button")
    s.ui("ui_scroll", x=8, y=500, dy=-3000)
    s.type("Find", "test_lab_screens")
    s.press("Open", "button")
    s.press("", "text field")
    s.ui("ui_type", text="only a test")
    s.press("Commit and push", "button")
    s.says("would push: 1 changed file(s)")
    for x in ("two.txt", "only a test", "an AI agent (claude)"): s.says(x)
    s.picture("push_question")
    open(f"{REPO}/three.txt", "w").write("three\n")
    there = git("rev-parse", "development", at=FORGE)
    s.press("Push", "button")
    s.says("It changed since you were asked")
    s.says("three.txt")
    s.picture("push_changed")
    assert git("rev-parse", "development", at=FORGE) == there and "two.txt" in git("status", "--porcelain"), "it was pushed all the same"
    # The Forge says no: the message stays for the next time.
    hook = f"{FORGE}/hooks/pre-receive"
    open(hook, "w").write("#!/bin/sh\nexit 1\n"); os.chmod(hook, 0o755)
    s.press("Push", "button")
    s.wait(r"\w+", "Forget what is done")
    s.says("Exit code 1")
    time.sleep(7)
    s.tab("Repos")
    s.says("only a test")
    s.picture("push_failed")
    os.remove(hook)
    s.press("Commit and push", "button")
    s.says("would push: 0 changed file(s), 1 commit(s)")
    s.press("Push", "button")
    s.wait(r"\w+", "Forget what is done")
    s.says("Exit code 0")
    assert git("log", "-1", "--format=%s", "development", at=FORGE) == "only a test"
    time.sleep(7)
    s.tab("Repos")
    s.wait("button", "Commit and push")
    assert not s.sees("only a test"), "the message is still there after the push"
    print("ok: Repos: the message stays when a push fails, and goes when it went well")

    s.type("development", "test_branch")
    s.tab("System"); s.tab("Repos")
    s.says("test_branch")
    print("ok: Repos: a typed branch is there after another tab")

    leave_merge_open()
    s.press("Look again", "button")
    s.press("", "text field")
    s.ui("ui_type", text="only a test")
    s.press("Commit and push", "button")
    s.says("A merge was left open here")
    s.wait("button", "Let the agent solve it")
    s.picture("merge_question")
    # It is new, so hlab says no: no agent is started.
    head = git("rev-parse", "HEAD")
    s.press("Let the agent solve it", "button")
    s.wait(r"\w+", "Forget what is done")
    s.says("Nothing is changed")
    assert git("ls-files", "--unmerged") and git("rev-parse", "HEAD") == head
    print("ok: Repos: a merge that was left open can go to the agent, and a new one is left alone")

    # Only with an address on our Forge it is one of all. A dry run stops at the merge, before it asks that address.
    forge = git("remote", "get-url", "origin", at=os.path.expanduser("~/hero/code/blood_lab"))
    git("remote", "set-url", "origin", forge.rsplit("/", 1)[0] + "/test_lab_screens.git")
    s.tab("Repos")
    s.press("Push all", "button")
    s.press("", "text field")
    s.ui("ui_type", text="only a test")
    s.press("Push all…", "button")
    s.says("In these a merge was left open, with conflicts: test_lab_screens", 180)
    s.picture("push_all_question")
    time.sleep(1)
    s.cancel()
    git("remote", "set-url", "origin", FORGE)
    print("ok: Repos: Push all says what happens to a merge that was left open")
    print("ok: Repos: a push asks with what goes along, and stops when that changed")
    print("ok: Repos: what the Forge knows belongs to the repo that is open")

    s.tab("Apps")
    s.press("What is old?", "button")
    s.says("looked at")
    s.tab("System"); s.tab("Apps")
    s.says("looked at")
    s.picture("apps")
    print("ok: Apps: the dry run stays, with what was looked at")

    s.press("Close", "button")
    for verb in ("Update", "Download"):
        s.press(verb, "button")
        s.says("hoschema?")
        s.cancel()
    print("ok: Apps: Update and Download ask, with the name")

    s.tab("Deployments")
    assert "disabled" in s.wait("button", "Restart")[0], "Only say what would be done is not on at first"
    s.press("Only say what would be done")
    s.type("hboard, hdocs", "test_nothing")
    s.tab("System"); s.tab("Deployments")
    s.picture("deployments")
    assert "disabled" not in s.wait("button", "Restart")[0], "the switch went back"
    s.says("Do something with test_nothing")
    for verb in ("Install", "Update", "Update all that is here", "Download", "Download the last commit", "Start", "Restart", "Stop"):
        s.press(verb, "button")
        s.wait("button", "Cancel")
        if verb == "Restart": s.picture("ask_restart")
        s.cancel()
    print("ok: Deployments: each asks, and the switch stays")

    s.tab("Secrets")
    for value in ("first", "second"):
        s.press("New", "button")
        s.type("OPENROUTER_API_KEY", SECRET)
        s.press("The value", "text field")
        s.ui("ui_type", text=value)
        s.press("The name is right, also when it looks like another")
        s.press("Save", "button")
        if value == "first": s.says(f"Saved {SECRET}")
    s.says(f"Replace {SECRET}?")
    s.picture("secret")
    s.cancel()
    got = subprocess.run([HLAB, "secrets", "get", SECRET], capture_output=True, text=True).stdout.strip()
    assert got == "first", "the value was replaced without a question"
    s.ui("ui_key", keys=["Escape"])
    print("ok: Secrets: a name that is there already asks")

    s.tab("Tools")
    s.press("Check", "button")
    s.says("checks are good")
    s.picture("tools")
    s.tab("System"); s.tab("Tools")
    s.says("checks are good")
    print("ok: Tools: without a folder too, and it is there after another tab")

    s.tab("Skills")
    s.press("Text", "text")
    s.type("What to find", "test_lab_no_such_skill")
    s.says("No skill found")
    s.picture("skills")
    print("ok: Skills: a search without an answer")

    s.tab("Build")
    s.press("Only say what would be done")
    s.press("Restart by force")
    s.press("Build", "button")
    s.says("restarted by force")
    s.picture("build_force")
    s.cancel()
    s.press("Only check, build nothing")
    s.press("Only say what would be done")
    s.wait("button", "Say what would be checked")
    print("ok: Build: a restart by force is named, and the button says what it does")


if __name__ == "__main__":
    assert not os.path.exists(REPO) and not os.path.exists(FORGE), f"{REPO} or {FORGE} is left of an earlier run: look, and take it away"
    make_repo()
    with Ui() as ui:
        ui("ui_start", window=WINDOW, command=[HNAV, "--app", HAPP, "--debug", WINDOW])
        try: use(Screen(ui))
        finally:
            clean()
            ui("ui_stop", window=WINDOW)
