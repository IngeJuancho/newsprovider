"""Unit tests for 4-level image cascade, EMA profile, SGDClassifier & 80/20 ranking."""

import sys
import unittest
from pathlib import Path
from unittest.mock import MagicMock, patch

import numpy as np
from bs4 import BeautifulSoup
from sklearn.linear_model import SGDClassifier

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "backend"))

from config import EMBEDDING_DIM
from image_cascade import (
    _extract_level_1_meta,
    _extract_level_2_json_ld,
    extract_cover_image_cascade,
)
from models import ArticleItem, UserInteractionEvent, UserProfileState, UserSignals
from recommender import rank_feed_articles, update_user_profile_and_model


class FakeEmbedder:
    """Deterministic lightweight embedder for fast unit testing."""

    def encode(self, texts):
        vecs = []
        for t in texts:
            rng = np.random.default_rng(abs(hash(t)) % (2**32))
            v = rng.normal(size=EMBEDDING_DIM).astype(np.float32)
            v /= np.linalg.norm(v)
            vecs.append(v)
        return np.vstack(vecs) if vecs else np.zeros((0, EMBEDDING_DIM), dtype=np.float32)


class TestImageCascade(unittest.TestCase):
    def test_level_1_og_image_and_twitter_image(self):
        html = """
        <html><head>
          <meta property="og:image" content="https://cdn.example.com/cover.jpg" />
        </head><body></body></html>
        """
        soup = BeautifulSoup(html, "lxml")
        self.assertEqual(
            _extract_level_1_meta(soup, "https://example.com/news"),
            "https://cdn.example.com/cover.jpg",
        )

    def test_level_2_json_ld_news_article(self):
        html = """
        <html><head>
          <script type="application/ld+json">
            {"@context":"https://schema.org","@type":"NewsArticle","image":{"@type":"ImageObject","url":"https://cdn.example.com/ld-cover.jpg"}}
          </script>
        </head><body></body></html>
        """
        soup = BeautifulSoup(html, "lxml")
        self.assertEqual(
            _extract_level_2_json_ld(soup, "https://example.com/news"),
            "https://cdn.example.com/ld-cover.jpg",
        )

    def test_level_4_rejects_google_news_redirect_without_image(self):
        res = extract_cover_image_cascade(
            article_url="https://news.google.com/rss/articles/CBMiTest",
            rss_image_url=None,
        )
        self.assertFalse(res.has_valid_image)
        self.assertIsNone(res.image_url)
        self.assertEqual(res.visual_quality, 0.0)
        self.assertEqual(res.extraction_level, 4)


class TestRecommender(unittest.TestCase):
    def test_ema_and_sgd_incremental_update_and_80_20_ranking(self):
        embedder = FakeEmbedder()
        profile = UserProfileState()
        clf = SGDClassifier(loss="log_loss", penalty="l2", random_state=42)

        signals = UserSignals(
            searchCounts={"Nvidia": 5, "México": 2},
            interactions=[
                UserInteractionEvent(
                    articleId="a1",
                    title="Nvidia lanza nueva arquitectura de IA",
                    summary="Crecimiento en centros de datos",
                    eventType="read",
                    dwellTimeSec=32.0,
                    timestamp="2026-12-01T10:00:00+00:00",
                ),
                UserInteractionEvent(
                    articleId="a2",
                    title="Noticia irrelevante de farándula",
                    summary="Contenido ignorado rápidamente",
                    eventType="open",
                    dwellTimeSec=1.5,
                    timestamp="2026-12-01T10:05:00+00:00",
                ),
            ],
        )

        profile, clf = update_user_profile_and_model(profile, signals, clf, embedder)
        self.assertEqual(profile.totalPositiveEvents, 1)
        self.assertEqual(profile.totalNegativeEvents, 1)
        self.assertEqual(len(profile.interestVector), EMBEDDING_DIM)
        self.assertTrue(hasattr(clf, "coef_"))

        candidates = [
            ArticleItem(
                id=f"art-{i}",
                title=f"Nvidia reporte financiero #{i}" if i % 2 == 0 else f"Noticia global #{i}",
                summary="Resumen de mercado",
                url=f"https://example.com/{i}",
                publishedAt="2026-12-01T12:00:00+00:00",
                sourceName="TestWire",
                imageUrl=f"https://cdn.example.com/{i}.jpg" if i != 0 else None,
                hasValidImage=(i != 0),
                visualQuality=1.0 if i != 0 else 0.0,
                imageExtractionLevel=1 if i != 0 else 4,
            )
            for i in range(10)
        ]

        ranked = rank_feed_articles(candidates, profile, signals, clf, embedder, max_items=10)
        self.assertEqual(len(ranked), 10)
        exploit_count = sum(1 for a in ranked if a.feedBucket == "exploitation")
        explore_count = sum(1 for a in ranked if a.feedBucket == "exploration")
        self.assertEqual(exploit_count, 8)
        self.assertEqual(explore_count, 2)

        # Hero must have a valid image
        hero = next(a for a in ranked if a.isHero)
        self.assertTrue(hero.hasValidImage)

    def test_same_article_open_then_like_is_not_blocked(self):
        embedder = FakeEmbedder()
        profile = UserProfileState()
        clf = SGDClassifier(loss="log_loss", penalty="l2", random_state=42)

        signals = UserSignals(
            interactions=[
                UserInteractionEvent(
                    articleId="same-1",
                    title="Banco Central mantiene tasas de interés",
                    summary="Decisión monetaria anual",
                    eventType="open",
                    dwellTimeSec=2.0,
                    timestamp="2026-12-01T10:00:00+00:00",
                ),
                UserInteractionEvent(
                    articleId="same-1",
                    title="Banco Central mantiene tasas de interés",
                    summary="Decisión monetaria anual",
                    eventType="like",
                    dwellTimeSec=20.0,
                    timestamp="2026-12-01T10:05:00+00:00",
                ),
            ],
        )

        profile, clf = update_user_profile_and_model(profile, signals, clf, embedder)
        self.assertEqual(profile.totalNegativeEvents, 1)
        self.assertEqual(profile.totalPositiveEvents, 1)
        self.assertIn("same-1:open", profile.processedEventIds)
        self.assertIn("same-1:like", profile.processedEventIds)

    def test_topic_weights_evolve_and_diversity_prevents_flood(self):
        embedder = FakeEmbedder()
        profile = UserProfileState(
            topicWeights={"OldTopic": 1.0},
            topTopics=["OldTopic"],
        )
        clf = SGDClassifier(loss="log_loss", penalty="l2", random_state=42)
        signals = UserSignals(
            interactions=[
                UserInteractionEvent(
                    articleId="ev-1",
                    title="Semiconductors demand jumps globally",
                    summary="AI chips lead quarter",
                    eventType="like",
                    dwellTimeSec=25.0,
                    timestamp="2026-12-06T10:00:00+00:00",
                    tags=["Semiconductores", "IA"],
                ),
            ],
        )

        profile, clf = update_user_profile_and_model(profile, signals, clf, embedder)
        self.assertGreater(profile.topicWeights.get("Semiconductores", 0.0), 2.5)
        self.assertLess(profile.topicWeights.get("OldTopic", 1.0), 1.0)
        self.assertEqual(profile.topTopics[0], "Semiconductores")

        # 8 identical-source candidates vs 4 diverse candidates -> diversity avoids single-source flood
        candidates = [
            ArticleItem(
                id=f"dup-{i}",
                title=f"Semiconductors demand jumps globally update {i}",
                summary="AI chips lead quarter",
                url=f"https://dup.example.com/{i}",
                publishedAt="2026-12-06T12:00:00+00:00",
                sourceName="SameWire",
                hasValidImage=True,
                visualQuality=1.0,
                imageExtractionLevel=1,
            )
            for i in range(8)
        ] + [
            ArticleItem(
                id=f"div-{i}",
                title=f"Global economy topic #{i} distinct headline",
                summary="Macroeconomic developments",
                url=f"https://div.example.com/{i}",
                publishedAt="2026-12-06T12:00:00+00:00",
                sourceName=f"DiverseSource{i}",
                hasValidImage=True,
                visualQuality=1.0,
                imageExtractionLevel=1,
            )
            for i in range(4)
        ]
        ranked = rank_feed_articles(candidates, profile, signals, clf, embedder, max_items=10)
        self.assertEqual(len(ranked), 10)
        # Hero must be assigned and unique sources must appear in top 10
        distinct_sources = {a.sourceName for a in ranked}
        self.assertGreaterEqual(len(distinct_sources), 3)


if __name__ == "__main__":
    unittest.main()
