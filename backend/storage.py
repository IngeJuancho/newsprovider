"""Persistence layer for JSON artifacts, joblib model state, Cloudflare Worker & Gist sync."""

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


def _default_seed_signals() -> UserSignals:
    return UserSignals(
        searchCounts={"Nvidia": 3, "México": 3, "Reserva Federal": 2},
        preferredCountries=["México", "Estados Unidos", "Alemania"],
        preferredCompanies=["Nvidia", "Apple", "Tesla"],
        interactions=[],
        updatedAt=datetime.now(timezone.utc).isoformat(),
    )


def _merge_signals(base: UserSignals, pending: UserSignals) -> UserSignals:
    merged_counts: Dict[str, int] = dict(base.searchCounts)
    for term, count in pending.searchCounts.items():
        clean_term = term.strip()
        if clean_term and count > 0:
            merged_counts[clean_term] = merged_counts.get(clean_term, 0) + count

    preferred_countries = (
        list(pending.preferredCountries)
        if pending.preferredCountries
        else list(base.preferredCountries)
    )
    preferred_companies = (
        list(pending.preferredCompanies)
        if pending.preferredCompanies
        else list(base.preferredCompanies)
    )

    seen_keys = {
        (ev.articleId, ev.eventType, ev.timestamp) for ev in base.interactions
    }
    merged_interactions = list(base.interactions)
    for ev in pending.interactions:
        key = (ev.articleId, ev.eventType, ev.timestamp)
        if key not in seen_keys:
            seen_keys.add(key)
            merged_interactions.append(ev)

    if len(merged_interactions) > 250:
        merged_interactions = merged_interactions[-250:]

    return UserSignals(
        searchCounts=merged_counts,
        preferredCountries=preferred_countries,
        preferredCompanies=preferred_companies,
        interactions=merged_interactions,
        updatedAt=pending.updatedAt or datetime.now(timezone.utc).isoformat(),
    )


def fetch_signals_from_worker_if_configured() -> Optional[UserSignals]:
    """
    Fetches pending unprocessed user signals from the Cloudflare Worker D1 API
    (`GET /api/signals/pending`) when WORKER_URL and ADMIN_API_KEY env vars exist.
    """
    worker_url = os.environ.get("WORKER_URL", "").strip().rstrip("/")
    admin_key = os.environ.get("ADMIN_API_KEY", "").strip()
    if not worker_url or not admin_key:
        return None

    try:
        resp = requests.get(
            f"{worker_url}/api/signals/pending",
            headers={
                "Authorization": f"Bearer {admin_key}",
                "Accept": "application/json",
            },
            timeout=15,
        )
        if resp.status_code != 200:
            logger.warning("Worker /api/signals/pending returned HTTP %s", resp.status_code)
            return None

        parsed = resp.json()
        if not isinstance(parsed, dict):
            return None
        logger.info(
            "Fetched %s pending signals from Cloudflare Worker.",
            parsed.get("pendingCount", len(parsed.get("interactions") or [])),
        )
        return UserSignals.from_dict(parsed)
    except Exception as exc:
        logger.warning("Could not fetch signals from Cloudflare Worker: %s", exc)
        return None


def sync_feed_to_worker_if_configured(
    articles: List[ArticleItem],
    profile: UserProfileState,
) -> bool:
    """
    Pushes the final ranked feed to Cloudflare Worker (`POST /api/sync-feed`)
    when WORKER_URL and ADMIN_API_KEY env vars exist.
    """
    worker_url = os.environ.get("WORKER_URL", "").strip().rstrip("/")
    admin_key = os.environ.get("ADMIN_API_KEY", "").strip()
    if not worker_url or not admin_key:
        return False

    payload = {
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "totalArticles": len(articles),
        "topTopics": profile.topTopics,
        "totalPositiveEvents": profile.totalPositiveEvents,
        "totalNegativeEvents": profile.totalNegativeEvents,
        "articles": [a.to_dict() for a in articles],
    }

    try:
        resp = requests.post(
            f"{worker_url}/api/sync-feed",
            json=payload,
            headers={
                "Authorization": f"Bearer {admin_key}",
                "Content-Type": "application/json",
            },
            timeout=20,
        )
        if resp.status_code in (200, 201):
            logger.info("Synced %d ranked articles to Cloudflare Worker D1.", len(articles))
            return True
        logger.warning(
            "Worker /api/sync-feed returned HTTP %s: %s",
            resp.status_code,
            resp.text[:300],
        )
        return False
    except Exception as exc:
        logger.warning("Could not sync feed to Cloudflare Worker: %s", exc)
        return False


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
    raw = _read_json(path)
    base_signals = UserSignals.from_dict(raw) if raw is not None else _default_seed_signals()

    worker_signals = fetch_signals_from_worker_if_configured()
    if worker_signals is not None:
        return _merge_signals(base_signals, worker_signals)

    gist_signals = fetch_signals_from_gist_if_configured()
    if gist_signals is not None:
        return gist_signals

    return base_signals


def save_user_signals(signals: UserSignals, path: Path = SIGNALS_PATH) -> None:
    _write_json(path, signals.to_dict())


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
