"""Test the standalone bootstrap with a temporary home and a fixture release.

Test map:
- test_fresh_repeat_and_failed_update creates one launcher, preserves settings and rejects a bad checksum.
- test_conflicting_launcher preserves a launcher owned by another installation.
- test_late_download_keeps_newer_binary prevents an in-flight download from replacing another update.
- test_activation_uses_shared_flow_lock refuses activation while another installer holds the Flow lock and succeeds on retry.
- test_setup_from_piped_installer reads setup answers from a zsh terminal using the README install block.
- test_agent_setup_from_readme uses the Flow skill's noninteractive install block and leaves setup to the caller.
- test_background_is_optional_and_repeatable starts the watcher with explicit consent and reuses an existing watcher.
"""
import fcntl
import hashlib
import os
import pathlib
import pty
import re
import select
import subprocess
import sys
import tarfile
import tempfile
import time
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]


@unittest.skipUnless(sys.platform == "darwin", "macOS bootstrap")
class InstallFlow(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = pathlib.Path(self.tmp.name)
        self.home = self.root / "home with spaces"
        self.home.mkdir()
        self.launcher = self.home / ".local/bin/flow"
        flow = self.root / "flow"
        flow.write_text('#!/bin/bash\ncase "$1" in --version) echo "flow 1.2.3" ;; setup) echo "Repository for test?"; read -r answer; echo "$answer" > "$HOME/answer" ;; esac\n')
        flow.chmod(0o755)
        self.archive = self.root / "flow-macos-arm64.tar.gz"
        with tarfile.open(self.archive, "w:gz") as archive:
            archive.add(flow, arcname="flow")
        digest = hashlib.sha256(self.archive.read_bytes()).hexdigest()
        (self.root / "SHA256SUMS").write_text(f"{digest}  {self.archive.name}\n")
        curl = self.root / "curl"
        curl.write_text('''#!/bin/bash
case "${!#}" in
  https://raw.githubusercontent.com/Carmezim/agent-companion-releases/main/install-flow.sh)
    /bin/cat "$FIXTURE/bootstrap"; exit ;;
  */latest) printf https://github.com/Carmezim/agent-companion-releases/releases/tag/v1.2.3; exit ;; esac
for arg in "$@"; do
  case "$arg" in */releases/download/v1.2.3/*) asset=${arg##*/} ;; esac
done
if [[ $asset == flow-macos-arm64.tar.gz && -n "${FIXTURE_REPLACE_ACTIVE_FLOW:-}" ]]; then
  /bin/mv -f "$FIXTURE_REPLACE_ACTIVE_FLOW" "$HOME/.local/share/flow-standalone/flow"
fi
/bin/cp "$FIXTURE/$asset" "${!#}"
''')
        curl.chmod(0o755)
        self.script = (ROOT / "install-flow.sh").read_text().replace("/usr/bin/curl", str(curl))
        self.env = dict(TERM="xterm", HOME=str(self.home), FIXTURE=str(self.root), PATH="/usr/bin:/bin", SHELL="/bin/bash")

    def install(self):
        return subprocess.run(["/bin/bash", "-s", "--", "--no-setup"], input=self.script, text=True, env=self.env, capture_output=True, timeout=20)

    def test_fresh_repeat_and_failed_update(self):
        first = self.install()
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertEqual(subprocess.check_output([self.launcher, "--version"], text=True).strip(), "flow 1.2.3")
        self.assertIn("setup", first.stdout)
        settings = self.home / ".config/flow/config.json"
        settings.parent.mkdir(parents=True)
        settings.write_text("keep me")
        self.assertEqual(self.install().returncode, 0)
        before = self.launcher.read_bytes()
        self.archive.write_bytes(b"corrupt")
        failed = self.install()
        self.assertNotEqual(failed.returncode, 0)
        self.assertIn("checksum", failed.stderr)
        self.assertEqual(self.launcher.read_bytes(), before)
        self.assertEqual(settings.read_text(), "keep me")

    def test_conflicting_launcher(self):
        self.launcher.parent.mkdir(parents=True)
        self.launcher.write_text("another program")
        result = self.install()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("already exists", result.stderr)
        self.assertEqual(self.launcher.read_text(), "another program")

    def test_late_download_keeps_newer_binary(self):
        installed = self.install()
        self.assertEqual(installed.returncode, 0, installed.stderr)
        target = self.launcher.readlink()
        newer = self.root / "winning update"
        newer.write_text('#!/bin/bash\necho "flow 1.2.4"\n')
        newer.chmod(0o755)
        self.env["FIXTURE_REPLACE_ACTIVE_FLOW"] = str(newer)
        late = self.install()
        self.assertNotEqual(late.returncode, 0)
        self.assertIn("installation changed", late.stderr)
        self.assertEqual(self.launcher.readlink(), target)
        self.assertEqual(subprocess.check_output([self.launcher, "--version"], text=True).strip(), "flow 1.2.4")
        self.assertEqual(list(target.parent.iterdir()), [target])

    def test_activation_uses_shared_flow_lock(self):
        first = self.install()
        self.assertEqual(first.returncode, 0, first.stderr)
        active = self.launcher.readlink()
        inode = active.stat().st_ino
        lock = active.parent / ".flow-install.lock"
        with lock.open("wb") as held:
            fcntl.flock(held, fcntl.LOCK_EX | fcntl.LOCK_NB)
            blocked = self.install()
            self.assertNotEqual(blocked.returncode, 0)
            self.assertIn("Another installation is running", blocked.stderr)
            self.assertEqual(lock.stat().st_ino, os.fstat(held.fileno()).st_ino)
            self.assertEqual(active.stat().st_ino, inode)
        retried = self.install()
        self.assertEqual(retried.returncode, 0, retried.stderr)
        self.assertFalse(lock.exists())

    def guide_command(self, heading, source="README.md"):
        section = (ROOT / source).read_text().split(heading + "\n", 1)[1]
        command = re.search(r"^```sh\n(.*?)\n```$", section, re.MULTILINE | re.DOTALL)
        self.assertIsNotNone(command)
        (self.root / "bootstrap").write_text(self.script)
        self.env["PATH"] = f"{self.root}:/usr/bin:/bin"
        return command.group(1)

    def run_interactive(self, answers):
        command = self.guide_command("## Install Flow on its own")
        pid, fd = pty.fork()
        if pid == 0:
            os.execve("/bin/zsh", ["zsh", "-dfc", command], self.env)
        try:
            transcript = b""
            deadline = time.monotonic() + 10
            for prompt, reply in answers:
                while prompt not in transcript:
                    remaining = deadline - time.monotonic()
                    self.assertGreater(remaining, 0, transcript)
                    self.assertTrue(select.select([fd], [], [], remaining)[0], transcript)
                    data = os.read(fd, 8192)
                    self.assertTrue(data, transcript)
                    transcript += data
                os.write(fd, reply + b"\n")
            while time.monotonic() < deadline:
                if select.select([fd], [], [], 0.05)[0]:
                    try:
                        data = os.read(fd, 8192)
                    except OSError:
                        data = b""
                    transcript += data
                child, status = os.waitpid(pid, os.WNOHANG)
                if child:
                    pid = 0
                    self.assertEqual(os.waitstatus_to_exitcode(status), 0)
                    break
                time.sleep(0.02)
            self.assertEqual(pid, 0, transcript)
            return transcript
        finally:
            os.close(fd)
            if pid:
                os.kill(pid, 9)
                os.waitpid(pid, 0)

    def test_setup_from_piped_installer(self):
        self.run_interactive([(b"Repository for test?", b"octocat/hello-world")])
        self.assertEqual((self.home / "answer").read_text(), "octocat/hello-world\n")

    def test_agent_setup_from_readme(self):
        skill = "skills/flow/SKILL.md"
        prompt = (ROOT / "README.md").read_text().split("```text\n", 1)[1].split("\n```", 1)[0]
        self.assertIn(f"https://github.com/Carmezim/agent-companion-releases/blob/main/{skill}", prompt.splitlines())
        command = self.guide_command("## Install and configure", skill)
        result = subprocess.run(["/bin/zsh", "-dfc", command], env=self.env,
                                stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=20)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(subprocess.check_output([self.launcher, "--version"], text=True).strip(), "flow 1.2.3")
        self.assertFalse((self.home / "answer").exists())

    def test_background_is_optional_and_repeatable(self):
        config = self.home / ".config/flow/config.json"
        config.parent.mkdir(parents=True)
        config.write_text("{}")
        screen = self.root / "screen"
        screen.write_text('''#!/bin/bash
if [[ $1 == -ls ]]; then
    [[ ! -e "$HOME/started" ]] || echo '  123.flow-pr  (Detached)'
    exit 1
fi
[[ "$1 $2 $3 $4" == "-c /dev/null -dmS flow-pr" && "$6 $7" == "pr watch" ]] || exit 1
echo start >> "$HOME/started"
''')
        screen.chmod(0o755)
        self.script = self.script.replace("/usr/bin/screen", str(screen))
        first = (b"Repository for test?", b"test/repo")
        prompt = b"in the background now?"
        self.run_interactive([first, (prompt, b"")])
        marker = self.home / "started"
        self.assertFalse(marker.exists())
        self.assertIn(b"background terminal is running", self.run_interactive([first, (prompt, b"y")]))
        self.assertIn(b"already exists", self.run_interactive([first, (prompt, b"y")]))
        self.assertEqual(marker.read_text(), "start\n")


if __name__ == "__main__":
    unittest.main()
