"""4-level cascading cover image extraction & visual quality scoring."""

from __future__ import annotations

import json
import logging
from dataclasses import dataclass
from io import BytesIO
from typing import Any, Iterable, Optional, Tuple
from urllib.parse import urljoin

import requests
import trafilatura
from bs4 import BeautifulSoup
from PIL import Image

from config import (
    BROWSER_HEADERS,
    MAX_IMAGE_DOWNLOAD_BYTES,
    MIN_IMAGE_HEIGHT,
    MIN_IMAGE_WIDTH,
    REQUEST_TIMEOUT_SEC,
)

logger = logging.getLogger(__name__)

REJECTED_IMAGE_PATTERNS = (
    "logo",
    "favicon",
    "icon",
    "avatar",
    "sprite",
    "pixel",
    "tracker",
    "doubleclick",
    "feedsportal",
    "1x1",
    "spacer",
    "badge",
    "button",
    "ads/",
    ".svg",
)


@dataclass
class ImageExtractionResult:
    image_url: Optional[str]
    visual_quality: float
    has_valid_image: bool
    extraction_level: int  # 1, 2, 3, or 4 (none)


def _normalize_url(raw_url: Optional[str], base_url: str) -> Optional[str]:
    if not raw_url:
        return None
    cleaned = raw_url.strip().replace("&amp;", "&")
    if not cleaned or cleaned.startswith("data:"):
        return None
    if cleaned.startswith("//"):
        cleaned = f"https:{cleaned}"
    elif not cleaned.startswith(("http://", "https://")):
        cleaned = urljoin(base_url, cleaned)

    lower = cleaned.lower()
    if any(pat in lower for pat in REJECTED_IMAGE_PATTERNS):
        return None

    # Upgrade BBC 240px thumbnails to 800px HD cover photos
    if "ichef.bbci.co.uk/ace/ws/240/" in cleaned:
        cleaned = cleaned.replace("/ace/ws/240/", "/ace/ws/800/")
    elif "ichef.bbci.co.uk/ace/standard/240/" in cleaned:
        cleaned = cleaned.replace("/ace/standard/240/", "/ace/standard/800/")

    return cleaned


def _inspect_image_dimensions(
    image_url: str,
    session: requests.Session,
) -> Optional[Tuple[int, int]]:
    """Downloads image header/bytes (up to cap) and returns (width, height) via Pillow."""
    try:
        headers = {
            **BROWSER_HEADERS,
            "Accept": "image/jpeg,image/png,image/gif,*/*;q=0.5",
        }
        resp = session.get(
            image_url,
            headers=headers,
            timeout=REQUEST_TIMEOUT_SEC,
            stream=True,
        )
        if resp.status_code >= 400:
            return None

        content_type = (resp.headers.get("Content-Type") or "").lower()
        if content_type and "image" not in content_type:
            return None

        buf = BytesIO()
        downloaded = 0
        for chunk in resp.iter_content(chunk_size=16384):
            if not chunk:
                continue
            buf.write(chunk)
            downloaded += len(chunk)
            if downloaded >= MAX_IMAGE_DOWNLOAD_BYTES:
                break

        buf.seek(0)
        with Image.open(buf) as img:
            if img.mode == "CMYK":
                return None
            return img.size
    except Exception:
        return None


def _is_usable_cover(dims: Optional[Tuple[int, int]], min_width: int = 300) -> bool:
    if dims is None:
        return False
    width, height = dims
    return width >= min_width and height >= 150 and (width / max(height, 1)) >= 0.75


def _is_horizontal_hd(dims: Optional[Tuple[int, int]]) -> bool:
    if dims is None:
        return False
    width, height = dims
    return width > MIN_IMAGE_WIDTH and height >= MIN_IMAGE_HEIGHT and width >= height


def _extract_level_1_meta(soup: BeautifulSoup, base_url: str) -> Optional[str]:
    """Level 1: og:image & twitter:image meta tags."""
    selectors = [
        ("property", "og:image:secure_url"),
        ("property", "og:image"),
        ("name", "twitter:image:src"),
        ("name", "twitter:image"),
        ("property", "twitter:image"),
    ]
    for attr_name, attr_val in selectors:
        tag = soup.find("meta", attrs={attr_name: attr_val})
        if tag and tag.get("content"):
            normalized = _normalize_url(str(tag["content"]), base_url)
            if normalized:
                return normalized
    return None


def _iter_json_ld_objects(node: Any) -> Iterable[dict]:
    if isinstance(node, dict):
        yield node
        for val in node.values():
            yield from _iter_json_ld_objects(val)
    elif isinstance(node, list):
        for item in node:
            yield from _iter_json_ld_objects(item)


def _extract_image_from_ld_value(val: Any, base_url: str) -> Optional[str]:
    if isinstance(val, str):
        return _normalize_url(val, base_url)
    if isinstance(val, dict):
        return _normalize_url(val.get("url") or val.get("contentUrl"), base_url)
    if isinstance(val, list):
        for item in val:
            found = _extract_image_from_ld_value(item, base_url)
            if found:
                return found
    return None


def _extract_level_2_json_ld(soup: BeautifulSoup, base_url: str) -> Optional[str]:
    """Level 2: <script type='application/ld+json'> NewsArticle schema."""
    article_types = {
        "newsarticle",
        "article",
        "reportagenewsarticle",
        "analysisnewsarticle",
        "blogposting",
    }
    for script in soup.find_all("script", attrs={"type": "application/ld+json"}):
        raw_json = script.string or script.get_text() or ""
        if not raw_json.strip():
            continue
        try:
            parsed = json.loads(raw_json)
        except Exception:
            continue

        for obj in _iter_json_ld_objects(parsed):
            obj_type = obj.get("@type")
            types_lower = set()
            if isinstance(obj_type, str):
                types_lower.add(obj_type.lower())
            elif isinstance(obj_type, list):
                types_lower.update(str(t).lower() for t in obj_type)

            if types_lower & article_types and "image" in obj:
                img = _extract_image_from_ld_value(obj["image"], base_url)
                if img:
                    return img
    return None


def _extract_level_3_body_image(
    html: str,
    soup: BeautifulSoup,
    base_url: str,
    session: requests.Session,
) -> Optional[str]:
    """Level 3: Main body <img> via trafilatura/BeautifulSoup with dimension filtering."""
    candidates: list[str] = []

    # 3a. Try trafilatura XML extraction to isolate main article body
    try:
        xml_body = trafilatura.extract(
            html,
            output_format="xml",
            include_images=True,
            include_comments=False,
        )
        if xml_body:
            xml_soup = BeautifulSoup(xml_body, "lxml-xml")
            for graphic in xml_soup.find_all("graphic"):
                src = graphic.get("src")
                norm = _normalize_url(src, base_url)
                if norm and norm not in candidates:
                    candidates.append(norm)
    except Exception:
        pass

    # 3b. Fallback to <article> or <main> <img> tags in BeautifulSoup
    container = soup.find("article") or soup.find("main") or soup.body
    if container:
        for img in container.find_all("img"):
            raw_src = img.get("src") or img.get("data-src") or img.get("data-original")
            norm = _normalize_url(raw_src, base_url)
            if norm and norm not in candidates:
                candidates.append(norm)

    # Validate dimensions on up to top 5 candidates
    for candidate_url in candidates[:5]:
        dims = _inspect_image_dimensions(candidate_url, session)
        if _is_horizontal_hd(dims):
            return candidate_url

    return None


def extract_cover_image_cascade(
    article_url: str,
    rss_image_url: Optional[str] = None,
    session: Optional[requests.Session] = None,
) -> ImageExtractionResult:
    """
    Executes the 4-level image extraction cascade for a given article URL.
    If rss_image_url is already provided and valid, verifies or accepts it as Level 1.
    """
    own_session = session is None
    sess = session or requests.Session()

    try:
        # Fast path: if RSS already supplied a valid normalized image URL
        norm_rss = _normalize_url(rss_image_url, article_url)
        if norm_rss:
            dims = _inspect_image_dimensions(norm_rss, sess)
            if _is_usable_cover(dims, min_width=240):
                quality = 1.0 if (dims and dims[0] > MIN_IMAGE_WIDTH) else 0.90
                return ImageExtractionResult(
                    image_url=norm_rss,
                    visual_quality=quality,
                    has_valid_image=True,
                    extraction_level=1,
                )

        # Skip HTML fetch for non-HTTP or Google News encrypted redirect URLs
        if not article_url.startswith(("http://", "https://")) or (
            "news.google.com/rss/articles" in article_url
        ):
            return ImageExtractionResult(
                image_url=None,
                visual_quality=0.0,
                has_valid_image=False,
                extraction_level=4,
            )

        resp = sess.get(
            article_url,
            headers=BROWSER_HEADERS,
            timeout=REQUEST_TIMEOUT_SEC,
            allow_redirects=True,
        )
        if resp.status_code >= 400 or not resp.text:
            return ImageExtractionResult(
                image_url=None,
                visual_quality=0.0,
                has_valid_image=False,
                extraction_level=4,
            )

        final_url = resp.url or article_url
        html = resp.text
        soup = BeautifulSoup(html, "lxml")

        # Level 1: og:image / twitter:image
        l1_url = _extract_level_1_meta(soup, final_url)
        if l1_url:
            dims = _inspect_image_dimensions(l1_url, sess)
            if _is_usable_cover(dims, min_width=300):
                return ImageExtractionResult(
                    image_url=l1_url,
                    visual_quality=1.0,
                    has_valid_image=True,
                    extraction_level=1,
                )

        # Level 2: JSON-LD NewsArticle schema
        l2_url = _extract_level_2_json_ld(soup, final_url)
        if l2_url:
            dims = _inspect_image_dimensions(l2_url, sess)
            if _is_usable_cover(dims, min_width=300):
                return ImageExtractionResult(
                    image_url=l2_url,
                    visual_quality=0.95,
                    has_valid_image=True,
                    extraction_level=2,
                )

        # Level 3: Body <img> filtered by dimensions (>400px, horizontal)
        l3_url = _extract_level_3_body_image(html, soup, final_url, sess)
        if l3_url:
            return ImageExtractionResult(
                image_url=l3_url,
                visual_quality=0.85,
                has_valid_image=True,
                extraction_level=3,
            )

        # Level 4: No valid image found -> penalize & mark for compact typographic card
        return ImageExtractionResult(
            image_url=None,
            visual_quality=0.0,
            has_valid_image=False,
            extraction_level=4,
        )
    except Exception as exc:
        logger.debug("Image cascade failed for %s: %s", article_url, exc)
        return ImageExtractionResult(
            image_url=None,
            visual_quality=0.0,
            has_valid_image=False,
            extraction_level=4,
        )
    finally:
        if own_session:
            sess.close()
