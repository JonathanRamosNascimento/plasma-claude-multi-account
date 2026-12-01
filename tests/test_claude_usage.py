import json
import os
import sys
import tempfile
import time
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "package/contents/scripts"))
import claude_usage as cu  # noqa: E402

NOW = 1_800_000_000.0
BODY = json.dumps({
    "five_hour": {"utilization": 62.0, "resets_at": "2027-01-15T10:00:00+00:00"},
    "seven_day": {"utilization": 41.0, "resets_at": "2027-01-20T10:00:00+00:00"},
    "limits": [
        {"kind": "session", "percent": 62},
        {"kind": "weekly_scoped", "percent": 7, "scope": {"model": {"display_name": "Fable"}}},
    ],
})


class Fake:
    def __init__(self, *responses):
        self.responses = list(responses)
        self.calls = 0

    def __call__(self, token):
        self.calls += 1
        response = self.responses.pop(0)
        if isinstance(response, Exception):
            raise response
        return response


class CollectTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.dir = self.root / "conta"
        self.dir.mkdir()
        self.write_token()

    def write_token(self, expires=NOW + 3600, account="a"):
        (self.dir / ".credentials.json").write_text(json.dumps({
            "mcpOAuth": {"x": {"accessToken": "token-de-mcp"}},
            "claudeAiOauth": {"accessToken": "t", "expiresAt": int(expires * 1000),
                              "subscriptionType": "team", "accountUuid": account,
                              "rateLimitTier": "default_claude_max_5x"},
        }))

    def collect(self, get, at=NOW, **kw):
        return cu.collect(str(self.dir), now=at, get=get, cache_dir=self.root / "cache", **kw)

    def test_ok(self):
        result = self.collect(Fake((200, BODY, 0)))
        self.assertEqual(result["status"], "ok")
        self.assertEqual(result["plan"], "Team 5x")
        self.assertEqual(result["session"]["percent"], 62.0)
        self.assertEqual(result["limits"], [{"label": "Fable", "percent": 7, "resets_at": None}])
        self.assertIsNone(result["credits"])

    def test_only_oauth_token_is_sent(self):
        seen = []
        self.collect(lambda token: seen.append(token) or (200, BODY, 0))
        self.assertEqual(seen, ["t"])

    def test_cache_avoids_repeated_calls(self):
        get = Fake((200, BODY, 0), (200, BODY, 0))
        self.collect(get)
        self.collect(get, at=NOW + 60)
        self.assertEqual(get.calls, 1)
        self.collect(get, at=NOW + 301)
        self.assertEqual(get.calls, 2)

    def test_force_has_a_floor(self):
        get = Fake((200, BODY, 0), (200, BODY, 0))
        self.collect(get)
        self.collect(get, at=NOW + 5, force=True)
        self.assertEqual(get.calls, 1)
        self.collect(get, at=NOW + 40, force=True)
        self.assertEqual(get.calls, 2)

    def test_rate_limit_is_respected_even_when_forced(self):
        get = Fake((429, "", 3000), (200, BODY, 0))
        first = self.collect(get)
        self.assertEqual((first["status"], first["retry_at"]), ("rate_limited", NOW + 3000))
        again = self.collect(get, at=NOW + 600, force=True)
        self.assertEqual((again["status"], get.calls), ("rate_limited", 1))
        self.assertEqual(self.collect(get, at=NOW + 3001)["status"], "ok")

    def test_new_token_clears_rate_limit(self):
        get = Fake((429, "", 3000), (200, BODY, 0))
        self.collect(get)
        self.write_token(expires=NOW + 7200)
        self.assertEqual(self.collect(get, at=NOW + 60)["status"], "ok")

    def test_expired_token_makes_no_call_and_keeps_last_value(self):
        get = Fake((200, BODY, 0))
        self.collect(get)
        result = self.collect(get, at=NOW + 4000)
        self.assertEqual((result["status"], get.calls), ("expired", 1))
        self.assertEqual(result["weekly"]["percent"], 41.0)
        self.assertEqual(result["fetched_at"], NOW)

    def test_stale_value_is_dropped_after_window_resets(self):
        self.collect(Fake((200, BODY, 0)))
        after = cu.epoch("2027-01-15T10:00:01+00:00")
        result = self.collect(Fake(), at=after)
        self.assertIsNone(result["session"]["percent"])
        self.assertEqual(result["weekly"]["percent"], 41.0)

    def test_offline_keeps_value_and_retries(self):
        get = Fake((200, BODY, 0), OSError("x"), (200, BODY, 0))
        self.collect(get)
        offline = self.collect(get, at=NOW + 400)
        self.assertEqual((offline["status"], offline["session"]["percent"]), ("error", 62.0))
        self.assertEqual(self.collect(get, at=NOW + 460)["status"], "ok")

    def test_account_switch_drops_cache(self):
        self.collect(Fake((200, BODY, 0)))
        self.write_token(account="b")
        result = self.collect(Fake((429, "", 60)), at=NOW + 10)
        self.assertNotIn("session", result)

    def test_missing_credentials(self):
        result = cu.collect(str(self.root / "nada"), get=Fake(), cache_dir=self.root / "cache")
        self.assertEqual(result["status"], "no_credentials")

    def test_extra_credits(self):
        parsed = cu.parse_usage({"extra_usage": {
            "is_enabled": True, "used_credits": 1250, "monthly_limit": 5000}})
        self.assertEqual(parsed["credits"], {"used": 12.5, "limit": 50.0, "currency": "USD"})
        self.assertIsNone(parsed["session"])


class RenewTest(unittest.TestCase):
    """Usa um 'claude' falso: nenhuma conta real é tocada."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.creds = self.root / ".credentials.json"
        self.creds.write_text(json.dumps({"claudeAiOauth": {"accessToken": "t", "expiresAt": 1}}))

    def fake_claude(self, body):
        path = self.root / "claude"
        path.write_text("#!/bin/sh\n" + body)
        path.chmod(0o755)
        return str(path)

    def test_stops_as_soon_as_token_is_renewed(self):
        fresh = json.dumps({"claudeAiOauth": {"accessToken": "t2",
                                              "expiresAt": int((time.time() + 3600) * 1000)}})
        claude = self.fake_claude(
            f'[ -t 0 ] || exit 1\nprintf %s \'{fresh}\' > "$CLAUDE_CONFIG_DIR/.credentials.json"\n'
            "sleep 60\n")
        started = time.time()
        self.assertTrue(cu.renew(str(self.root), claude=claude, timeout=20))
        self.assertLess(time.time() - started, 10)

    def test_reports_failure_on_timeout(self):
        self.assertFalse(cu.renew(str(self.root), claude=self.fake_claude("sleep 60\n"), timeout=2))


if __name__ == "__main__":
    unittest.main()
