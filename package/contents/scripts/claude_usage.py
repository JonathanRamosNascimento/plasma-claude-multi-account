#!/usr/bin/env python3
"""Consulta o consumo de várias contas do Claude Code e imprime um JSON.

    claude_usage.py status --dir ~/.claude --dir ~/.claude-work
    claude_usage.py renew --dir ~/.claude

O token só é lido de <dir>/.credentials.json e enviado à api.anthropic.com.
Este script nunca grava no arquivo de credenciais: quem renova o token é o
próprio CLI do Claude.
"""

import argparse
import fcntl
import hashlib
import json
import os
import pty
import select
import shutil
import signal
import subprocess
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime
from pathlib import Path

USAGE_URL = "https://api.anthropic.com/api/oauth/usage"
FORCE_FLOOR = 30  # intervalo mínimo entre consultas, mesmo pelo botão
DEFAULT_BACKOFF = 300


def cache_root():
    base = os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache")
    return Path(base) / "plasma-claude-multi-account"


def load_credentials(config_dir):
    try:
        with open(Path(config_dir) / ".credentials.json", encoding="utf-8") as f:
            oauth = json.load(f).get("claudeAiOauth") or {}
    except (OSError, ValueError, AttributeError):
        return None
    return oauth if oauth.get("accessToken") else None


def plan_name(oauth):
    sub = (oauth.get("subscriptionType") or "").capitalize()
    tier = oauth.get("rateLimitTier") or ""
    for mult in ("5x", "20x"):
        if tier.endswith("_" + mult):
            return f"{sub} {mult}".strip()
    return sub


def epoch(iso):
    if not iso:
        return None
    try:
        return datetime.fromisoformat(iso.replace("Z", "+00:00")).timestamp()
    except ValueError:
        return None


def window(raw):
    if not raw or raw.get("utilization") is None:
        return None
    return {"percent": raw["utilization"], "resets_at": epoch(raw.get("resets_at"))}


def parse_usage(data):
    limits = []
    for entry in data.get("limits") or []:
        if entry.get("kind") in ("session", "weekly_all"):
            continue
        scope = entry.get("scope") or {}
        model = scope.get("model") or {}
        limits.append({
            "label": model.get("display_name") or scope.get("surface") or entry.get("kind"),
            "percent": entry.get("percent") or 0,
            "resets_at": epoch(entry.get("resets_at")),
        })

    credits = None
    extra = data.get("extra_usage") or {}
    if extra.get("is_enabled"):
        places = extra.get("decimal_places")
        scale = 10 ** (2 if places is None else places)
        limit = extra.get("monthly_limit")
        credits = {
            "used": (extra.get("used_credits") or 0) / scale,
            "limit": limit / scale if limit else None,
            "currency": extra.get("currency") or "USD",
        }

    return {
        "session": window(data.get("five_hour")),
        "weekly": window(data.get("seven_day")),
        "limits": limits,
        "credits": credits,
    }


def http_get(token):
    """Devolve (status HTTP, corpo, retry-after em segundos)."""
    request = urllib.request.Request(USAGE_URL, headers={
        "Authorization": f"Bearer {token}",
        "anthropic-beta": "oauth-2025-04-20",
        "Content-Type": "application/json",
        "User-Agent": "plasma-claude-multi-account/1.0",
    })
    try:
        with urllib.request.urlopen(request, timeout=15) as response:
            return response.status, response.read().decode("utf-8", "replace"), 0
    except urllib.error.HTTPError as error:
        try:
            retry = int(error.headers.get("retry-after") or 0)
        except ValueError:
            retry = 0
        return error.code, "", retry


def read_json(path):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def write_json(path, value):
    tmp = path.with_suffix(".tmp")
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(value, f)
    os.replace(tmp, path)


def window_rolled_over(cache, now):
    fetched = cache.get("fetched_at") or 0
    usage = cache.get("usage") or {}
    for key in ("session", "weekly"):
        resets = (usage.get(key) or {}).get("resets_at")
        if resets and fetched < resets <= now:
            return True
    return False


def refresh_cache(cache, oauth, now, force, min_interval, get):
    """Consulta a API se for o caso. Devolve (status, detalhe)."""
    expires = (oauth.get("expiresAt") or 0) / 1000
    if expires and expires <= now:
        return "expired", None

    # Token renovado zera qualquer espera anterior.
    if cache.get("token_expires_at") != expires:
        cache.pop("retry_at", None)
        cache.pop("error", None)
        cache.pop("attempted_at", None)

    if cache.get("retry_at", 0) > now:
        error = cache.get("error") or {}
        return error.get("status", "error"), error.get("detail")

    age = now - cache.get("attempted_at", 0)
    fresh = age < min_interval and not window_rolled_over(cache, now)
    if "usage" in cache and not cache.get("error") and (age < FORCE_FLOOR or (fresh and not force)):
        return "ok", None

    cache["attempted_at"] = now
    cache["token_expires_at"] = expires
    cache.pop("retry_at", None)
    cache.pop("error", None)

    def fail(status, detail, wait):
        cache["error"] = {"status": status, "detail": detail}
        if wait:
            cache["retry_at"] = now + wait
        return status, detail

    try:
        code, body, retry_after = get(oauth["accessToken"])
    except (OSError, ValueError) as error:
        # Sem rede: tenta de novo no próximo ciclo.
        return fail("error", {"code": "offline", "arg": type(error).__name__}, 0)

    if code == 200:
        try:
            cache["usage"] = parse_usage(json.loads(body))
        except (ValueError, TypeError, AttributeError, KeyError):
            return fail("error", {"code": "bad_response"}, min_interval)
        cache["fetched_at"] = now
        return "ok", None
    if code == 429:
        return fail("rate_limited", None, retry_after or DEFAULT_BACKOFF)
    if code == 401:
        return fail("expired", None, min_interval)
    return fail("error", {"code": "http", "arg": code}, min_interval)


def collect(config_dir, now=None, force=False, min_interval=300, get=http_get, cache_dir=None):
    now = time.time() if now is None else now
    config_dir = os.path.realpath(os.path.expanduser(config_dir))
    result = {"dir": config_dir, "status": "no_credentials"}

    oauth = load_credentials(config_dir)
    if not oauth:
        return result

    cache_dir = Path(cache_dir) if cache_dir else cache_root()
    cache_dir.mkdir(mode=0o700, parents=True, exist_ok=True)
    key = hashlib.sha1(config_dir.encode()).hexdigest()[:12]
    path = cache_dir / f"{key}.json"
    owner = f"{oauth.get('accountUuid')}/{oauth.get('organizationUuid')}"

    # A trava evita consulta em dobro quando o widget está em mais de um painel.
    with open(cache_dir / f"{key}.lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        cache = read_json(path)
        if cache.get("owner") != owner:
            cache = {"owner": owner}
        status, detail = refresh_cache(cache, oauth, now, force, min_interval, get)
        write_json(path, cache)

    usage = json.loads(json.dumps(cache.get("usage") or {}))
    # Janela que já virou depois da última leitura: o número antigo não vale mais.
    for item in [usage.get("session"), usage.get("weekly"), *usage.get("limits", [])]:
        if item and item.get("resets_at") and item["resets_at"] <= now:
            item["percent"] = None

    result.update(usage)
    result.update({
        "status": status,
        "detail": detail,
        "plan": plan_name(oauth),
        "fetched_at": cache.get("fetched_at"),
        "retry_at": cache.get("retry_at"),
        "expires_at": (oauth.get("expiresAt") or 0) / 1000 or None,
    })
    return result


def find_claude():
    found = shutil.which("claude")
    if found:
        return found
    fallback = os.path.expanduser("~/.local/bin/claude")
    return fallback if os.access(fallback, os.X_OK) else None


def token_valid(config_dir):
    oauth = load_credentials(config_dir)
    return bool(oauth) and (oauth.get("expiresAt") or 0) / 1000 > time.time()


def renew(config_dir, claude=None, timeout=30):
    """Abre o CLI num pseudo-terminal, sem digitar nada, até o token renovar."""
    config_dir = os.path.realpath(os.path.expanduser(config_dir))
    claude = claude or find_claude()
    if not claude:
        return False

    env = {k: v for k, v in os.environ.items() if not k.startswith("CLAUDE")}
    # A conta padrão (~/.claude) precisa rodar SEM a variável: com ela definida
    # o CLI passa a procurar o .claude.json dentro da pasta, e não na home.
    if config_dir != os.path.realpath(os.path.expanduser("~/.claude")):
        env["CLAUDE_CONFIG_DIR"] = config_dir
    env.setdefault("TERM", "xterm-256color")

    master, slave = pty.openpty()
    try:
        process = subprocess.Popen(
            [claude], stdin=slave, stdout=slave, stderr=slave, env=env,
            cwd=os.path.expanduser("~"), start_new_session=True)
        os.close(slave)
        deadline = time.time() + timeout
        while time.time() < deadline and process.poll() is None and not token_valid(config_dir):
            if select.select([master], [], [], 0.5)[0]:
                try:
                    os.read(master, 65536)  # descarta a tela para o CLI não travar
                except OSError:
                    break
        if process.poll() is None:
            os.killpg(process.pid, signal.SIGTERM)
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                os.killpg(process.pid, signal.SIGKILL)
                process.wait()
    finally:
        os.close(master)
    return token_valid(config_dir)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    commands = parser.add_subparsers(dest="command", required=True)
    status = commands.add_parser("status")
    status.add_argument("--dir", action="append", required=True)
    status.add_argument("--min-interval", type=int, default=300)
    status.add_argument("--force", action="store_true")
    renewal = commands.add_parser("renew")
    renewal.add_argument("--dir", required=True)
    args = parser.parse_args()

    if args.command == "renew":
        ok = renew(args.dir)
        print(json.dumps({"dir": args.dir, "renewed": ok}))
        return 0 if ok else 1

    accounts = [collect(d, force=args.force, min_interval=args.min_interval) for d in args.dir]
    print(json.dumps({"now": time.time(), "accounts": accounts}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
