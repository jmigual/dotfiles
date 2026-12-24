"""Validate the Claude agent definitions chezmoi renders from templates."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from test_codex_config import CHEZMOI, SOURCE, render


CLAUDE = SOURCE / "dot_claude"


def split_frontmatter(text):
    """Return (frontmatter dict, body) of a Markdown agent definition."""
    _, meta, body = text.split("---\n", 2)
    fields = dict(line.split(": ", 1) for line in meta.splitlines())
    return fields, body.strip()


@unittest.skipUnless(CHEZMOI, "chezmoi is required")
class ClaudeAgentTests(unittest.TestCase):
    def test_deep_agents_escalate_their_base_agent(self):
        for base in ("coder", "reviewer"):
            with self.subTest(agent=base):
                base_meta, base_body = split_frontmatter(
                    (CLAUDE / "agents" / f"{base}.md").read_text(encoding="utf-8"))
                deep_meta, deep_body = split_frontmatter(
                    render(CLAUDE / "agents" / f"{base}-deep.md.tmpl"))
                self.assertEqual(deep_meta["name"], f"{base}-deep")
                self.assertEqual(deep_meta["model"], "opus")
                self.assertEqual(deep_meta["effort"], "high")
                self.assertEqual(deep_meta["tools"], base_meta["tools"])
                self.assertEqual(deep_meta.get("isolation"), base_meta.get("isolation"))
                self.assertEqual(json.loads(deep_meta["mcpServers"]), json.loads(base_meta["mcpServers"]))
                self.assertEqual(json.loads(deep_meta.get("experimental", "null")),
                                 json.loads(base_meta.get("experimental", "null")))
                self.assertIn(base_meta["description"], deep_meta["description"])
                self.assertEqual(deep_body, base_body)

    def test_settings_merge_keeps_local_state_and_is_idempotent(self):
        original = json.dumps({
            "permissions": {"allow": ["Bash(ls *)"], "deny": ["Read(//local)"], "defaultMode": "default"},
            "statusLine": {"type": "command", "command": "local-statusline"},
            "worktree": {"baseRef": "fresh"},
            "autoMode": {"environment": ["local-environment"]},
            "hooks": {
                "PreToolUse": [
                    {"matcher": "", "hooks": [{"type": "command", "command": "local-hook"}]},
                    {"matcher": "", "hooks": [{"type": "command",
                                               "command": "serena-hooks remind --client=claude-code"}]},
                    {"matcher": "", "hooks": [{"type": "command", "command":
                        'cd ~ && mise exec -- node "/var/home/test user/.claude/hooks/serena-remind.mjs"'}]},
                    {"matcher": "Bash", "hooks": [{"type": "command", "command": "rtk hook claude"}]},
                ],
                "UserPromptSubmit": [{"hooks": [{"type": "command", "command": "codegraph prompt-hook"}]}],
                "Stop": [{"hooks": [{"type": "command", "command": "local-stop"}]}],
            },
        })
        first = render(CLAUDE / "modify_settings.json", existing=original)
        settings = json.loads(first)
        self.assertEqual(settings["worktree"], {"baseRef": "head"})
        self.assertEqual(settings["permissions"]["allow"], ["Bash(ls *)"])
        self.assertEqual(settings["permissions"]["defaultMode"], "auto")
        self.assertEqual(settings["permissions"]["deny"][0], "Read(//local)")
        self.assertIn("Read(//**/.env)", settings["permissions"]["deny"])
        self.assertEqual(settings["statusLine"]["command"], "local-statusline")
        pre = [h["command"] for e in settings["hooks"]["PreToolUse"] for h in e["hooks"]]
        self.assertNotIn("serena-hooks remind --client=claude-code", pre)
        node = "mise exec -- node" if shutil.which("mise") else "node"
        self.assertEqual([c for c in pre if "serena-remind.mjs" in c],
                         [f'cd ~ && {node} "/home/test user/.claude/hooks/serena-remind.mjs"'])
        self.assertIn("local-hook", pre)
        self.assertNotIn("rtk hook claude", pre)
        environment = settings["autoMode"]["environment"]
        self.assertEqual(environment[0], "local-environment")
        self.assertEqual(sum(e.startswith("**rtk**") for e in environment), 1)
        self.assertNotIn("UserPromptSubmit", settings["hooks"])
        self.assertEqual(settings["hooks"]["Stop"][0]["hooks"][0]["command"], "local-stop")
        self.assertIn("SessionStart", settings["hooks"])
        self.assertEqual(first, render(CLAUDE / "modify_settings.json", existing=first))
        fresh = json.loads(render(CLAUDE / "modify_settings.json"))
        self.assertEqual(fresh["worktree"], {"baseRef": "head"})
        self.assertIn("SessionEnd", fresh["hooks"])
        self.assertEqual(fresh["autoMode"]["environment"][0], "$defaults")
        self.assertNotIn("claudeMdExcludes", fresh)
        self.assertIn("Read(//**/.ssh/id_*)", fresh["permissions"]["deny"])

    def test_distrobox_skips_the_host_home_instructions(self):
        for home_dir in ("/home/test/Documents/Distrobox/dev", "/var/home/test/Documents/Distrobox/dev"):
            with self.subTest(home=home_dir):
                settings = json.loads(render(CLAUDE / "modify_settings.json", home_dir=home_dir))
                self.assertEqual(settings["claudeMdExcludes"],
                                 ["/home/test/.claude/**", "/var/home/test/.claude/**"])

    @unittest.skipUnless(shutil.which("node") and shutil.which("serena-hooks"), "node and Serena required")
    def test_serena_remind_never_blocks(self):
        payload = json.dumps({"session_id": "test", "hook_event_name": "PreToolUse",
                              "tool_name": "Grep", "tool_input": {"pattern": "x"}})
        with tempfile.TemporaryDirectory() as serena_home:
            outputs = [subprocess.run(
                [shutil.which("node"), str(CLAUDE / "hooks/serena-remind.mjs")],
                input=payload, env={**os.environ, "SERENA_HOME": serena_home},
                text=True, encoding="utf-8", capture_output=True, check=True, timeout=15,
            ).stdout for _ in range(3)]
        self.assertEqual(outputs[:2], ["", ""])
        hook = json.loads(outputs[2])["hookSpecificOutput"]
        self.assertNotIn("permissionDecision", hook)
        self.assertTrue(hook["additionalContext"])


if __name__ == "__main__":
    unittest.main()
