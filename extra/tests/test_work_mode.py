"""Validate that work mode installs no downloads, AI config or personal identity."""

import json
from pathlib import Path
import subprocess
import tempfile
import unittest

from test_codex_config import CHEZMOI, REPO, SOURCE


PERSONAL = {"work": False, "secrets": False, "rclone": []}
WORK = {"work": True, "work_ai_tools": [], "secrets": False, "rclone": []}
SKIPPED = (".claude", ".codex", ".copilot", ".ssh/config.d", ".config/git/github.config",
           ".local/share/shell/gpg-agent-relay2.sh", ".local/share/shell/gpg-agent-relay2.fish",
           ".local/share/shell/plugins", "starship_install.sh")


def chezmoi(*args, data=None):
    """Run chezmoi against this repo with an empty config and home folder."""
    with tempfile.TemporaryDirectory() as tmp:
        config = Path(tmp) / "chezmoi.json"
        config.write_text(json.dumps({"data": data or {}}), encoding="utf-8")
        home = Path(tmp) / "home"
        home.mkdir()
        result = subprocess.run(
            [CHEZMOI, "--source", str(REPO), "--destination", str(home), "--config", str(config),
             "--persistent-state", str(Path(tmp) / "state.boltdb"), "--cache", str(Path(tmp) / "cache"),
             "--no-tty", *args],
            text=True, encoding="utf-8", capture_output=True, timeout=60,
        )
    if result.returncode:
        raise RuntimeError(result.stderr.strip())
    return result.stdout


def render(path, data):
    return chezmoi("execute-template", (SOURCE / path).read_text(encoding="utf-8"), data=data)


@unittest.skipUnless(CHEZMOI, "chezmoi is required")
class WorkModeTests(unittest.TestCase):
    def test_work_skips_risky_targets_and_keeps_the_rest(self):
        work = chezmoi("managed", data=WORK).splitlines()
        for target in SKIPPED:
            with self.subTest(target=target):
                self.assertFalse([t for t in work if t == target or t.startswith(target + "/")])
        self.assertEqual(chezmoi("managed", "--include=externals,encrypted", data=WORK), "")
        for target in (".gitconfig", ".vimrc", ".config/starship.toml", ".config/lazygit/config.yml"):
            self.assertIn(target, work)

    def test_work_installs_only_the_allowed_ai_tools(self):
        for allowed in ("claude", "codex", "copilot"):
            targets = chezmoi("managed", data=WORK | {"work_ai_tools": [allowed]}).splitlines()
            for tool in ("claude", "codex", "copilot"):
                with self.subTest(allowed=allowed, tool=tool):
                    self.assertEqual(f".{tool}" in targets, tool == allowed)
            self.assertNotIn(".claude/skills/icm-architect", targets)

    def test_personal_keeps_ai_config_and_scripts(self):
        personal = chezmoi("managed", "--exclude=externals", data=PERSONAL).splitlines()
        self.assertIn(".claude/settings.json", personal)
        self.assertIn(".codex/config.toml", personal)
        self.assertTrue(chezmoi("managed", "--include=scripts", data=PERSONAL))

    def test_work_on_windows_keeps_the_variables_script(self):
        ignore = (SOURCE / ".chezmoiignore").read_text(encoding="utf-8")
        ignored = chezmoi("execute-template", '{{- $_ := set .chezmoi "os" "windows" -}}\n' + ignore, data=WORK)
        self.assertNotIn("windows_variables.ps1", ignored)
        self.assertIn("starship_install.sh", ignored)

    def test_work_has_no_external_downloads(self):
        self.assertEqual(render(".chezmoiexternal.toml", WORK).strip(), "")
        self.assertIn("icm-architect", render(".chezmoiexternal.toml", PERSONAL))

    def test_work_never_deletes_ai_config(self):
        for text in (".claude/", ".codex/"):
            with self.subTest(text=text):
                self.assertNotIn(text, render(".chezmoiremove", WORK))
                self.assertIn(text, render(".chezmoiremove", PERSONAL))

    def test_work_git_config_has_no_personal_key(self):
        for text in ("signingkey", "gpgsign", "github.config"):
            with self.subTest(text=text):
                self.assertNotIn(text, render("dot_gitconfig.tmpl", WORK))
                self.assertIn(text, render("dot_gitconfig.tmpl", PERSONAL))

    def test_work_gpg_config_has_no_default_key(self):
        path = "AppData/Roaming/gnupg/gpg.conf.tmpl"
        self.assertIn("default-key", render(path, PERSONAL))
        self.assertNotIn("default-key", render(path, WORK))
        self.assertIn("use-agent", render(path, WORK))

    def test_work_init_asks_only_the_work_questions(self):
        template = (SOURCE / ".chezmoi.toml.tmpl").read_text(encoding="utf-8")
        prompt = "Work computer (skip downloads and personal setup)=true"
        rendered = chezmoi("execute-template", "--init", "--promptBool", prompt,
                           "--promptMultichoice", "AI tools IT allows here=claude/codex", template)
        self.assertIn("work = true", rendered)
        self.assertRegex(rendered, r"""work_ai_tools = \[["']claude["'], ["']codex["']\]""")
        self.assertIn("secrets = false", rendered)
        self.assertIn("rclone = []", rendered)


if __name__ == "__main__":
    unittest.main()
