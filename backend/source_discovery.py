"""Dynamic source discovery & RSS ingestion guided by user search history."""

from __future__ import annotations

import hashlib
import logging
import re
import threading
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from typing import Dict, List, Optional, Tuple
from urllib.parse import parse_qs, quote_plus, urlparse

import feedparser
import requests
from bs4 import BeautifulSoup

from config import (
    BROWSER_HEADERS,
    MAX_ARTICLES_PER_CHANNEL,
    MAX_ARTICLES_PER_DISCOVERY_QUERY,
    REQUEST_TIMEOUT_SEC,
    SEED_SOURCES,
)
from image_cascade import extract_cover_image_cascade
from models import ArticleItem, EntityTagDTO, UserProfileState, UserSignals

logger = logging.getLogger(__name__)


def _clean_html(raw: str) -> str:
    if not raw:
        return ""
    text = BeautifulSoup(raw, "lxml").get_text(" ", strip=True)
    return re.sub(r"\s+", " ", text).strip()


def _parse_published_iso(entry: dict) -> str:
    raw_date = entry.get("published") or entry.get("updated") or ""
    if raw_date:
        try:
            dt = parsedate_to_datetime(raw_date)
            if dt.tzinfo is None:
                dt = dt.replace(tzinfo=timezone.utc)
            return dt.astimezone(timezone.utc).isoformat()
        except Exception:
            pass
    if entry.get("published_parsed"):
        try:
            tm = entry["published_parsed"]
            dt = datetime(*tm[:6], tzinfo=timezone.utc)
            return dt.isoformat()
        except Exception:
            pass
    return datetime.now(timezone.utc).isoformat()


def _unwrap_aggregator_url(raw_url: str) -> str:
    """Unwraps Bing News apiclick redirect URLs to get the real publisher URL."""
    if not raw_url:
        return raw_url
    try:
        parsed = urlparse(raw_url)
        if "bing.com" in parsed.netloc and "apiclick" in parsed.path:
            qs = parse_qs(parsed.query)
            if "url" in qs and qs["url"]:
                return qs["url"][0]
    except Exception:
        pass
    return raw_url


def _extract_rss_image_hint(entry: dict) -> Optional[str]:
    for key in ("media_content", "media_thumbnail"):
        items = entry.get(key) or []
        for item in items:
            if isinstance(item, dict) and item.get("url"):
                return str(item["url"])

    for enc in entry.get("enclosures") or []:
        if isinstance(enc, dict) and enc.get("href"):
            enc_type = str(enc.get("type", ""))
            if "image" in enc_type or any(
                ext in str(enc["href"]).lower()
                for ext in (".jpg", ".jpeg", ".png", ".webp")
            ):
                return str(enc["href"])

    raw_summary = entry.get("summary") or entry.get("description") or ""
    if "<img" in raw_summary.lower():
        soup = BeautifulSoup(raw_summary, "lxml")
        img = soup.find("img")
        if img and img.get("src"):
            return str(img["src"])
    return None


def _build_dynamic_queries(
    signals: UserSignals,
    profile: Optional[UserProfileState] = None,
    max_queries: int = 10,
) -> List[str]:
    """Selects top user searches, evolved ML topics, liked topics & preferred entities."""
    ranked_terms: List[Tuple[str, float]] = []
    if profile and profile.topicWeights:
        for topic, weight in profile.topicWeights.items():
            clean = topic.strip()
            if clean and weight > 0:
                ranked_terms.append((clean, float(weight)))
    elif profile and profile.topTopics:
        for idx, topic in enumerate(profile.topTopics):
            if topic.strip():
                ranked_terms.append((topic.strip(), max(1.0, 4.0 - 0.3 * idx)))

    for term, count in signals.searchCounts.items():
        clean = term.strip()
        if clean:
            ranked_terms.append((clean, float(count)))

    for country in signals.preferredCountries:
        if country.strip():
            ranked_terms.append((country.strip(), 1.5))

    for company in signals.preferredCompanies:
        if company.strip():
            ranked_terms.append((company.strip(), 2.0))

    # Boost topics from liked articles & penalize topics from disliked articles
    for ev in signals.interactions:
        if ev.eventType == "like":
            for tag in ev.tags:
                if tag.strip():
                    ranked_terms.append((tag.strip(), 1.5))
        elif ev.eventType == "dislike":
            for tag in ev.tags:
                if tag.strip():
                    ranked_terms.append((tag.strip(), -1.5))

    # Aggregate weights case-insensitively
    merged: Dict[str, Tuple[str, float]] = {}
    for term, weight in ranked_terms:
        key = term.lower()
        if key in merged:
            existing_label, existing_w = merged[key]
            merged[key] = (existing_label, existing_w + weight)
        else:
            merged[key] = (term, weight)

    positive_terms = [v for v in merged.values() if v[1] > 0]
    sorted_terms = sorted(positive_terms, key=lambda x: x[1], reverse=True)
    return [t[0] for t in sorted_terms[:max_queries]]


def _fetch_feed_entries(
    url: str,
    session: requests.Session,
    limit: int,
) -> List[dict]:
    try:
        resp = session.get(url, headers=BROWSER_HEADERS, timeout=REQUEST_TIMEOUT_SEC)
        if resp.status_code >= 400 or not resp.content:
            return []
        parsed = feedparser.parse(resp.content)
        return list(parsed.entries[:limit])
    except Exception as exc:
        logger.debug("Failed fetching feed %s: %s", url, exc)
        return []


_thread_local = threading.local()


def _get_thread_session() -> requests.Session:
    sess = getattr(_thread_local, "session", None)
    if sess is None:
        sess = requests.Session()
        _thread_local.session = sess
    return sess


def _enrich_raw_article(raw: dict) -> ArticleItem:
    url = raw["url"]
    session = _get_thread_session()
    img_res = extract_cover_image_cascade(
        article_url=url,
        rss_image_url=raw.get("rss_image_hint"),
        session=session,
    )

    tags: List[EntityTagDTO] = []
    if raw.get("default_category"):
        cat_id = raw["default_category"]
        cat_names = {
            "markets": ("Bolsa y Mercados", "📈"),
            "geopolitics": ("Geopolítica", "🌍"),
            "economy": ("Macroeconomía", "📊"),
            "tech": ("Tecnología e IA", "⚡"),
            "energy": ("Energía", "🔋"),
        }
        name, icon = cat_names.get(cat_id, ("Actualidad", "📰"))
        tags.append(
            EntityTagDTO(id=cat_id, name=name, type="category", icon=icon)
        )

    if raw.get("discovered_by_query"):
        q = raw["discovered_by_query"]
        tags.insert(
            0,
            EntityTagDTO(
                id=re.sub(r"\W+", "_", q.lower()).strip("_") or "topic",
                name=q,
                type="category",
                icon="🔍",
            ),
        )

    article_hash = hashlib.sha256(url.encode("utf-8")).hexdigest()[:16]
    return ArticleItem(
        id=f"np-{article_hash}",
        title=raw["title"],
        summary=raw["summary"],
        content=raw["summary"],
        url=url,
        imageUrl=img_res.image_url,
        publishedAt=raw["published_at"],
        sourceName=raw["source_name"],
        tags=tags,
        visualQuality=img_res.visual_quality,
        hasValidImage=img_res.has_valid_image,
        imageExtractionLevel=img_res.extraction_level,
        discoveredByQuery=raw.get("discovered_by_query"),
    )


def discover_and_collect_articles(
    signals: UserSignals,
    profile: Optional[UserProfileState] = None,
    max_workers: int = 12,
) -> List[ArticleItem]:
    """
    Collects articles concurrently from expanded seed channels + dynamic search-driven
    open aggregators (Bing News + Google News ES/EN), deduplicates them, and runs
    the 4-level image extraction cascade concurrently.
    """
    raw_candidates: Dict[str, dict] = {}

    def _fetch_seed(src):
        sess = _get_thread_session()
        return src, _fetch_feed_entries(src.url, sess, MAX_ARTICLES_PER_CHANNEL)

    def _fetch_discovery(task):
        feed_url, fallback_source, query = task
        sess = _get_thread_session()
        return (
            fallback_source,
            query,
            _fetch_feed_entries(feed_url, sess, MAX_ARTICLES_PER_DISCOVERY_QUERY),
        )

    queries = _build_dynamic_queries(signals, profile=profile)
    discovery_tasks = []
    for idx, query in enumerate(queries):
        encoded = quote_plus(query)
        discovery_tasks.append((
            f"https://www.bing.com/news/search?q={encoded}&format=rss&mkt=es-MX",
            "Bing News Discovery",
            query,
        ))
        discovery_tasks.append((
            f"https://news.google.com/rss/search?q={encoded}&hl=es-419&gl=MX&ceid=MX:es-419",
            "Google News Discovery",
            query,
        ))
        if idx < 3:
            discovery_tasks.append((
                f"https://www.bing.com/news/search?q={encoded}&format=rss&mkt=en-US",
                "Bing Global Discovery",
                query,
            ))

    with ThreadPoolExecutor(max_workers=max_workers) as pool:
        seed_results = list(pool.map(_fetch_seed, SEED_SOURCES))
        for src, entries in seed_results:
            for entry in entries:
                title = _clean_html(str(entry.get("title", "")))
                link = _unwrap_aggregator_url(str(entry.get("link", "")).strip())
                if not title or not link or link in raw_candidates:
                    continue
                summary = _clean_html(
                    str(entry.get("summary") or entry.get("description") or title)
                )
                raw_candidates[link] = {
                    "title": title,
                    "summary": summary or title,
                    "url": link,
                    "published_at": _parse_published_iso(entry),
                    "source_name": src.name,
                    "rss_image_hint": _extract_rss_image_hint(entry),
                    "default_category": src.default_category,
                    "discovered_by_query": None,
                }

        disc_results = list(pool.map(_fetch_discovery, discovery_tasks))
        for fallback_source, query, entries in disc_results:
            for entry in entries:
                raw_title = _clean_html(str(entry.get("title", "")))
                link = _unwrap_aggregator_url(str(entry.get("link", "")).strip())
                if not raw_title or not link or link in raw_candidates:
                    continue

                source_name = fallback_source
                if " - " in raw_title:
                    idx = raw_title.rfind(" - ")
                    source_name = raw_title[idx + 3 :].strip() or fallback_source
                    raw_title = raw_title[:idx].strip()
                elif isinstance(entry.get("source"), dict) and entry["source"].get("title"):
                    source_name = str(entry["source"]["title"])

                summary = _clean_html(
                    str(entry.get("summary") or entry.get("description") or raw_title)
                )
                raw_candidates[link] = {
                    "title": raw_title,
                    "summary": summary or raw_title,
                    "url": link,
                    "published_at": _parse_published_iso(entry),
                    "source_name": source_name,
                    "rss_image_hint": _extract_rss_image_hint(entry),
                    "default_category": "economy",
                    "discovered_by_query": query,
                }

        # 3. Enrich all deduplicated candidates concurrently with thread-local sessions
        articles: List[ArticleItem] = []
        futures = [
            pool.submit(_enrich_raw_article, raw)
            for raw in raw_candidates.values()
        ]
        for fut in as_completed(futures):
            try:
                articles.append(fut.result())
            except Exception as exc:
                logger.debug("Error enriching article: %s", exc)

    return articles
