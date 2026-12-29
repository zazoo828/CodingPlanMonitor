#!/usr/bin/env python3
"""Phase 1 provider API probe for Coding Plan Monitor (read-only).

Reads credentials from environment variables and prints a short summary.
It never prints or stores the credential itself.

Usage:
    GLM_API_KEY=... python3 scripts/phase1_probe.py glm
    MINIMAX_API_KEY=... python3 scripts/phase1_probe.py minimax
    STEPFUN_API_KEY=... python3 scripts/phase1_probe.py stepfun
    GLM_API_KEY=... MINIMAX_API_KEY=... python3 scripts/phase1_probe.py all

See PROVIDER_API_RESEARCH.md for the field mapping and evidence.
"""
from __future__ import annotations

import datetime
import json
import os
import sys
import urllib.error
import urllib.request

TIMEOUT = 20

GLM_URL = "https://open.bigmodel.cn/api/monitor/usage/quota/limit"
MINIMAX_URL_CN = "https://api.minimax.cn/backend/account/token_plan/remains_percent"
MINIMAX_URL_GLOBAL = "https://api.minimax.io/backend/account/token_plan/remains_percent"
STEPFUN_URL = "https://api.stepfun.com/step_plan/v1/usage"


def _get(url: str, headers: dict[str, str]) -> tuple[int, str]:
    req = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
            return resp.status, resp.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as exc:
        return exc.code, exc.read().decode("utf-8", "replace")


def _ms(value) -> str:
    try:
        return datetime.datetime.fromtimestamp(int(value) / 1000).strftime("%Y-%m-%d %H:%M:%S %Z")
    except Exception:
        return "?"


def probe_glm(api_key: str) -> bool:
    status, text = _get(GLM_URL, {
        "Authorization": api_key,  # no Bearer prefix for GLM
        "Content-Type": "application/json",
        "Accept-Language": "en-US,en",
    })
    print(f"[GLM] HTTP {status}")
    body = json.loads(text)
    print(f"[GLM] success={body.get('success')} code={body.get('code')} level={body.get('data', {}).get('level')}")
    for item in body.get("data", {}).get("limits", []):
        print(f"  type={item.get('type')} unit={item.get('unit')} number={item.get('number')} "
              f"usage={item.get('usage')} currentValue={item.get('currentValue')} "
              f"remaining={item.get('remaining')} percentage={item.get('percentage')} "
              f"nextResetTime={item.get('nextResetTime')} ({_ms(item.get('nextResetTime'))})")
    return bool(body.get("success"))


def probe_minimax(api_key: str) -> bool:
    url = MINIMAX_URL_GLOBAL if os.environ.get("MINIMAX_REGION") == "global" else MINIMAX_URL_CN
    status, text = _get(url, {"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"})
    print(f"[MiniMax] HTTP {status} url={url}")
    body = json.loads(text)
    print(f"[MiniMax] base_resp={body.get('base_resp')}")
    for item in body.get("model_remains", []):
        if item.get("model_name") != "general":
            continue
        print(f"  general: 5h used={item.get('current_interval_used_percent')} "
              f"status={item.get('current_interval_status')} end_time={item.get('end_time')} ({_ms(item.get('end_time'))})")
        print(f"           weekly used={item.get('current_weekly_used_percent')} "
              f"status={item.get('current_weekly_status')} weekly_end_time={item.get('weekly_end_time')} "
              f"({_ms(item.get('weekly_end_time'))})")
    return body.get("base_resp", {}).get("status_code") == 0


def probe_stepfun(api_key: str | None) -> bool:
    headers = {"Accept": "application/json"}
    if api_key:
        headers["Authorization"] = f"Bearer {api_key}"
    status, text = _get(STEPFUN_URL, headers)
    print(f"[StepFun] HTTP {status}")
    try:
        print(json.dumps(json.loads(text), ensure_ascii=False)[:500])
    except Exception:
        print(text[:300])
    return status == 200


def main() -> int:
    target = sys.argv[1] if len(sys.argv) > 1 else "all"
    ok = True
    if target in ("glm", "all"):
        key = os.environ.get("GLM_API_KEY")
        if not key:
            print("[GLM] SKIP: GLM_API_KEY 未设置")
            ok = False
        else:
            ok &= probe_glm(key)
    if target in ("minimax", "all"):
        key = os.environ.get("MINIMAX_API_KEY")
        if not key:
            print("[MiniMax] SKIP: MINIMAX_API_KEY 未设置")
            ok = False
        else:
            ok &= probe_minimax(key)
    if target in ("stepfun", "all"):
        probe_stepfun(os.environ.get("STEPFUN_API_KEY"))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
