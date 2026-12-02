"""Persistence layer for JSON artifacts, joblib model state, and optional Gist sync."""

from __future__ import annotations

import json
import logging
import os
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

import requests

from config import FEED_OUTPUT_PATH, PROFILE_PATH, SIGNALS_PATH
from models import ArticleItem, UserProfileState, UserSignals

logger = logging.getLogger(__name__)


def _read_json(path: Path) -> Optional[Dict[str, Any]]:
    if not path.exists():
        return None
    try:
        with path.open("r", encoding="utf-8") as f:
            return json.load(f)
    except Exception as exc:
        logger.warning("Failed reading %s: %s", path, exc)
        return None


def _write_json(path: Path, payload: Dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = path.with_suffix(".tmp")
    with tmp_path.open("w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, indent=2)
    tmp_path.replace(path)


def fetch_signals_from_gist_if_configured() -> Optional[UserSignals]:
    """
    Optional sync: if GIST_ID and GH_GIST_TOKEN env vars are set, pulls the latest
    user_signals.json uploaded by the Flutter app from a private GitHub Gist.
    """
    gist_id = os.environ.get("GIST_ID", "").strip()
    token = os.environ.get("GH_GIST_TOKEN", "").strip()
    if not gist_id or not token:
        return None

    try:
        resp = requests.get(
            f"https://api.github.com/gists/{gist_id}",
            headers={
                "Authorization": f"Bearer {token}",
                "Accept": "application/vnd.github+json",
            },
            timeout=10,
        )
        if resp.status_code != 200:
            logger.warning("Gist fetch returned HTTP %s", resp.status_code)
            return None

        files = resp.json().get("files") or {}
        signal_file = files.get("user_signals.json")
        if not signal_file or not signal_file.get("content"):
            return None

        parsed = json.loads(signal_file["content"])
        return UserSignals.from_dict(parsed)
    except Exception as exc:
        logger.warning("Could not fetch signals from Gist: %s", exc)
        return None


def load_user_signals(path: Path = SIGNALS_PATH) -> UserSignals:
    gist_signals = fetch_signals_from_gist_if_configured()
    if gist_signals is not None:
        return gist_signals

    raw = _read_json(path)
    if raw is None:
        return UserSignals(
            searchCounts={"Nvidia": 3, "México": 3, "Reserva Federal": 2},
            preferredCountries=["México", "Estados Unidos", "Alemania"],
            preferredCompanies=["Nvidia", "Apple", "Tesla"],
            interactions=[],
            updatedAt=datetime.now(timezone.utc).isoformat(),
        )
    return UserSignals.from_dict(raw)


def load_user_profile(path: Path = PROFILE_PATH) -> UserProfileState:
    raw = _read_json(path)
    if raw is None:
        return UserProfileState()
    return UserProfileState.from_dict(raw)


def save_user_profile(profile: UserProfileState, path: Path = PROFILE_PATH) -> None:
    _write_json(path, profile.to_dict())


def save_feed_json(
    articles: List[ArticleItem],
    profile: UserProfileState,
    path: Path = FEED_OUTPUT_PATH,
) -> None:
    payload = {
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "totalArticles": len(articles),
        "topTopics": profile.topTopics,
        "articles": [a.to_dict() for a in articles],
    }
    _write_json(path, payload)
