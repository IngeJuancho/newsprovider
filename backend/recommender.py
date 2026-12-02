"""Semantic embeddings, EMA user profile, incremental SGDClassifier & 80/20 ranker."""

from __future__ import annotations

import logging
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import joblib
import numpy as np
from sklearn.linear_model import SGDClassifier

from config import (
    AGE_PENALTY_PER_HOUR,
    EMA_DECAY_ALPHA,
    EMBEDDING_DIM,
    EMBEDDING_MODEL_NAME,
    EXPLOITATION_RATIO,
    MAX_AGE_PENALTY,
    MAX_FINAL_FEED_SIZE,
    NEGATIVE_SKIP_DWELL_SEC,
    POSITIVE_DWELL_TIME_SEC,
    WEIGHT_SEARCH_FREQ,
    WEIGHT_SEMANTIC_SIM,
    WEIGHT_SGD_PROB,
    WEIGHT_VISUAL_QUALITY,
)
from models import ArticleItem, UserProfileState, UserSignals

logger = logging.getLogger(__name__)


class SemanticEmbedder:
    """Wrapper around sentence-transformers with lazy loading."""

    def __init__(self, model_name: str = EMBEDDING_MODEL_NAME) -> None:
        self.model_name = model_name
        self._model = None

    def _load(self):
        if self._model is None:
            from sentence_transformers import SentenceTransformer

            self._model = SentenceTransformer(self.model_name)
        return self._model

    def encode(self, texts: List[str]) -> np.ndarray:
        if not texts:
            return np.zeros((0, EMBEDDING_DIM), dtype=np.float32)
        model = self._load()
        vecs = model.encode(
            texts,
            normalize_embeddings=True,
            show_progress_bar=False,
        )
        return np.asarray(vecs, dtype=np.float32)


def _normalize_vec(vec: np.ndarray) -> np.ndarray:
    norm = float(np.linalg.norm(vec))
    if norm <= 1e-8:
        return np.zeros_like(vec, dtype=np.float32)
    return (vec / norm).astype(np.float32)


def load_sgd_model(model_path: Path) -> SGDClassifier:
    if model_path.exists():
        try:
            clf = joblib.load(model_path)
            if isinstance(clf, SGDClassifier):
                return clf
        except Exception as exc:
            logger.warning("Could not load existing SGDClassifier, reinitializing: %s", exc)
    return SGDClassifier(loss="log_loss", penalty="l2", alpha=1e-4, random_state=42)


def save_sgd_model(clf: SGDClassifier, model_path: Path) -> None:
    model_path.parent.mkdir(parents=True, exist_ok=True)
    joblib.dump(clf, model_path)


def update_user_profile_and_model(
    profile: UserProfileState,
    signals: UserSignals,
    clf: SGDClassifier,
    embedder: SemanticEmbedder,
) -> Tuple[UserProfileState, SGDClassifier]:
    """
    Updates the EMA user interest vector and incrementally trains SGDClassifier
    on new positive/negative interaction events + frequent search keywords.
    """
    processed_set = set(profile.processedEventIds)
    current_vec = (
        np.asarray(profile.interestVector, dtype=np.float32)
        if len(profile.interestVector) == EMBEDDING_DIM
        else np.zeros(EMBEDDING_DIM, dtype=np.float32)
    )

    # 1. Seed / refresh profile anchor when search terms or preferred entities change
    seed_texts: List[str] = []
    seed_weights: List[float] = []
    for term, count in sorted(signals.searchCounts.items()):
        if term.strip():
            seed_texts.append(term.strip())
            seed_weights.append(min(float(count), 10.0))
    for item in sorted(signals.preferredCountries) + sorted(signals.preferredCompanies):
        if item.strip():
            seed_texts.append(item.strip())
            seed_weights.append(2.5)

    seed_signature = "|".join(f"{t}:{w}" for t, w in zip(seed_texts, seed_weights))
    if seed_texts and (
        float(np.linalg.norm(current_vec)) <= 1e-8
        or seed_signature != profile.seedSignature
    ):
        seed_vecs = embedder.encode(seed_texts)
        weights_arr = np.asarray(seed_weights, dtype=np.float32).reshape(-1, 1)
        weighted_avg = _normalize_vec(np.sum(seed_vecs * weights_arr, axis=0))
        if float(np.linalg.norm(current_vec)) <= 1e-8:
            current_vec = weighted_avg
        else:
            current_vec = _normalize_vec(0.80 * current_vec + 0.20 * weighted_avg)
        profile.seedSignature = seed_signature

    # 2. Process new interaction events chronologically (keyed by articleId:eventType)
    new_events = [
        ev
        for ev in signals.interactions
        if ev.articleId and f"{ev.articleId}:{ev.eventType}" not in processed_set
    ]
    new_events.sort(key=lambda e: e.timestamp)

    X_train: List[np.ndarray] = []
    y_train: List[int] = []

    if new_events:
        texts = [f"{ev.title}. {ev.summary}".strip() for ev in new_events]
        ev_vecs = embedder.encode(texts)

        for ev, vec in zip(new_events, ev_vecs):
            is_like = ev.eventType == "like"
            is_dislike = ev.eventType == "dislike"
            is_positive = (
                is_like
                or ev.eventType in ("bookmark", "read")
                or ev.dwellTimeSec >= POSITIVE_DWELL_TIME_SEC
            )
            is_negative = (
                is_dislike
                or ev.eventType == "skip"
                or (ev.eventType == "open" and ev.dwellTimeSec <= NEGATIVE_SKIP_DWELL_SEC)
            )

            if is_positive:
                alpha = min(0.50, EMA_DECAY_ALPHA * (1.35 if is_like else 1.0))
                if float(np.linalg.norm(current_vec)) <= 1e-8:
                    current_vec = vec
                else:
                    current_vec = _normalize_vec(
                        (1.0 - alpha) * current_vec + alpha * vec
                    )
                X_train.append(vec)
                y_train.append(1)
                profile.totalPositiveEvents += 1
            elif is_negative:
                neg_step = EMA_DECAY_ALPHA * (0.60 if is_dislike else 0.25)
                if float(np.linalg.norm(current_vec)) > 1e-8:
                    current_vec = _normalize_vec(current_vec - neg_step * vec)
                X_train.append(vec)
                y_train.append(0)
                profile.totalNegativeEvents += 1

            processed_set.add(f"{ev.articleId}:{ev.eventType}")

    # 3. Incremental partial_fit on SGDClassifier
    if X_train:
        X_arr = np.vstack(X_train)
        y_arr = np.asarray(y_train, dtype=np.int32)
        clf.partial_fit(X_arr, y_arr, classes=np.array([0, 1], dtype=np.int32))

    # Keep bounded history of processed IDs
    sorted_topics = sorted(
        signals.searchCounts.items(), key=lambda kv: kv[1], reverse=True
    )
    profile.interestVector = [round(float(v), 6) for v in current_vec.tolist()]
    profile.processedEventIds = list(processed_set)[-500:]
    profile.topTopics = [k for k, _ in sorted_topics[:10]]
    profile.updatedAt = datetime.now(timezone.utc).isoformat()

    return profile, clf


def _compute_age_penalty(published_iso: str, now_utc: datetime) -> float:
    try:
        dt = datetime.fromisoformat(published_iso.replace("Z", "+00:00"))
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        hours = max(0.0, (now_utc - dt).total_seconds() / 3600.0)
        return min(MAX_AGE_PENALTY, hours * AGE_PENALTY_PER_HOUR)
    except Exception:
        return 0.1


def _compute_search_freq_boost(article: ArticleItem, signals: UserSignals) -> float:
    term_weights: Dict[str, float] = {}
    for term, count in signals.searchCounts.items():
        clean = term.strip().lower()
        if clean:
            term_weights[clean] = max(term_weights.get(clean, 0.0), float(count))
    for item in signals.preferredCountries + signals.preferredCompanies:
        clean = item.strip().lower()
        if clean:
            term_weights[clean] = max(term_weights.get(clean, 0.0), 2.5)

    if not term_weights:
        return 0.0
    max_weight = max(term_weights.values()) or 1.0
    haystack = f"{article.title} {article.summary} {article.discoveredByQuery or ''}".lower()
    best_boost = 0.0
    for term, weight in term_weights.items():
        if term in haystack:
            best_boost = max(best_boost, weight / max_weight)
    return best_boost


def rank_feed_articles(
    articles: List[ArticleItem],
    profile: UserProfileState,
    signals: UserSignals,
    clf: SGDClassifier,
    embedder: SemanticEmbedder,
    max_items: int = MAX_FINAL_FEED_SIZE,
) -> List[ArticleItem]:
    """
    Scores all candidate articles using semantic similarity, SGDClassifier probability,
    topic search frequency, age decay, and visual quality; then applies the 80/20
    exploitation/exploration split.
    """
    if not articles:
        return []

    texts = [f"{a.title}. {a.summary}".strip() for a in articles]
    art_vecs = embedder.encode(texts)

    user_vec = (
        np.asarray(profile.interestVector, dtype=np.float32)
        if len(profile.interestVector) == EMBEDDING_DIM
        else np.zeros(EMBEDDING_DIM, dtype=np.float32)
    )
    has_user_vec = float(np.linalg.norm(user_vec)) > 1e-8
    has_trained_clf = hasattr(clf, "coef_") and len(getattr(clf, "classes_", [])) == 2

    now_utc = datetime.now(timezone.utc)

    for idx, article in enumerate(articles):
        vec = art_vecs[idx]
        sim = float(np.dot(vec, user_vec)) if has_user_vec else 0.35
        sim_norm = max(0.0, min(1.0, (sim + 1.0) / 2.0))

        if has_trained_clf:
            try:
                proba = float(clf.predict_proba(vec.reshape(1, -1))[0][1])
            except Exception:
                proba = sim_norm
        else:
            proba = sim_norm

        freq_boost = _compute_search_freq_boost(article, signals)
        age_penalty = _compute_age_penalty(article.publishedAt, now_utc)

        score = (
            WEIGHT_SEMANTIC_SIM * sim_norm
            + WEIGHT_SGD_PROB * proba
            + WEIGHT_SEARCH_FREQ * freq_boost
            + WEIGHT_VISUAL_QUALITY * article.visualQuality
            - age_penalty
        )
        article.semanticSimilarity = round(sim_norm, 4)
        article.recommendationScore = round(score, 4)

    # Sort descending by recommendationScore
    sorted_by_score = sorted(
        articles, key=lambda a: a.recommendationScore, reverse=True
    )

    capped = sorted_by_score[:max_items]
    total = len(capped)
    exploit_target = max(1, int(round(total * EXPLOITATION_RATIO)))

    exploitation_pool = capped[:exploit_target]
    for a in exploitation_pool:
        a.feedBucket = "exploitation"

    # Exploration pool: pick from remaining articles, preferring fresh & visually rich items
    remaining = sorted_by_score[exploit_target:]
    exploration_pool = sorted(
        remaining,
        key=lambda a: (a.hasValidImage, a.visualQuality, a.publishedAt),
        reverse=True,
    )[: max(0, total - exploit_target)]

    for a in exploration_pool:
        a.feedBucket = "exploration"

    # Interleave 80/20 (1 exploration item every 4 exploitation items)
    final_feed: List[ArticleItem] = []
    exp_idx = 0
    for i, item in enumerate(exploitation_pool):
        final_feed.append(item)
        if (i + 1) % 4 == 0 and exp_idx < len(exploration_pool):
            final_feed.append(exploration_pool[exp_idx])
            exp_idx += 1

    while exp_idx < len(exploration_pool):
        final_feed.append(exploration_pool[exp_idx])
        exp_idx += 1

    # Assign Hero ONLY to an article that has a valid cover image
    hero_assigned = False
    for art in final_feed:
        if art.hasValidImage:
            art.isHero = True
            art.isBreaking = True
            hero_assigned = True
            break
    if not hero_assigned and final_feed:
        final_feed[0].isHero = True

    return final_feed
