"""Lightweight auto-translation helper for non-Spanish articles in feed.json."""

from __future__ import annotations

import logging
import re
from concurrent.futures import ThreadPoolExecutor
from typing import List, Optional, Tuple

import requests

from config import BROWSER_HEADERS
from models import ArticleItem

logger = logging.getLogger(__name__)

_SPANISH_COMMON_WORDS = re.compile(
    r"\b(el|la|los|las|de|del|en|para|por|con|que|una|uno|sobre|según|tras|entre|país|economía|mercado|gobierno)\b",
    re.IGNORECASE,
)


def looks_spanish(text: str) -> bool:
    """Quick local check to avoid unnecessary translation calls on Spanish text."""
    if not text:
        return True
    if any(ch in text for ch in ("á", "é", "í", "ó", "ú", "ñ", "¿", "¡")):
        return True
    matches = _SPANISH_COMMON_WORDS.findall(text)
    return len(matches) >= 2


def translate_to_spanish(
    text: str,
    session: Optional[requests.Session] = None,
) -> Tuple[str, str]:
    """
    Translates text to Spanish via Google Translate public gtx endpoint.
    Returns (translated_text, detected_source_lang).
    """
    clean = (text or "").strip()
    if not clean:
        return clean, "es"

    if looks_spanish(clean):
        return clean, "es"

    own_session = session is None
    sess = session or requests.Session()
    try:
        resp = sess.get(
            "https://translate.googleapis.com/translate_a/single",
            params={
                "client": "gtx",
                "sl": "auto",
                "tl": "es",
                "dt": "t",
                "q": clean[:2500],
            },
            headers=BROWSER_HEADERS,
            timeout=6,
        )
        if resp.status_code != 200:
            return clean, "unknown"

        data = resp.json()
        if not isinstance(data, list) or not data or not isinstance(data[0], list):
            return clean, "unknown"

        src_lang = str(data[2]) if len(data) > 2 and data[2] else "unknown"
        if src_lang.startswith("es"):
            return clean, "es"

        translated = "".join(
            str(seg[0]) for seg in data[0] if isinstance(seg, list) and seg and seg[0]
        ).strip()
        return (translated or clean), src_lang
    except Exception as exc:
        logger.debug("Translation fallback for text snippet: %s", exc)
        return clean, "unknown"
    finally:
        if own_session:
            sess.close()


def _translate_single_article(
    article: ArticleItem,
    session: requests.Session,
) -> ArticleItem:
    combined_sample = f"{article.title} {article.summary}"
    if looks_spanish(combined_sample):
        return article

    new_title, lang = translate_to_spanish(article.title, session=session)
    if lang == "es":
        return article

    new_summary, _ = translate_to_spanish(article.summary, session=session)
    article.title = new_title
    article.summary = new_summary
    if article.content and article.content == article.summary:
        article.content = new_summary
    elif article.content:
        new_content, _ = translate_to_spanish(article.content, session=session)
        article.content = new_content

    return article


def translate_feed_articles_to_spanish(
    articles: List[ArticleItem],
    max_workers: int = 6,
) -> List[ArticleItem]:
    """Translates non-Spanish ranked articles into Spanish concurrently."""
    if not articles:
        return articles

    with requests.Session() as session:
        with ThreadPoolExecutor(max_workers=max_workers) as pool:
            translated = list(
                pool.map(lambda a: _translate_single_article(a, session), articles)
            )
    return translated
