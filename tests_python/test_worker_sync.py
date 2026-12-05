"""Unit tests for Cloudflare Worker sync helpers in backend/storage.py."""

import sys
import unittest
from pathlib import Path
from unittest.mock import MagicMock, patch

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "backend"))

from models import ArticleItem, UserProfileState, UserSignals
from storage import (
    _merge_signals,
    fetch_signals_from_worker_if_configured,
    sync_feed_to_worker_if_configured,
)


class TestCloudflareWorkerSync(unittest.TestCase):
    def test_fetch_pending_and_merge_signals_with_env(self):
        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.json.return_value = {
            "pendingCount": 2,
            "searchCounts": {"TSMC": 2},
            "preferredCountries": ["México", "Japón"],
            "preferredCompanies": ["Nvidia"],
            "interactions": [
                {
                    "articleId": "w-1",
                    "title": "TSMC expands fab capacity",
                    "summary": "AI chip demand surges",
                    "eventType": "like",
                    "dwellTimeSec": 18.0,
                    "timestamp": "2026-12-04T20:00:00Z",
                    "tags": ["TSMC", "Tecnología"],
                }
            ],
            "updatedAt": "2026-12-04T20:01:00Z",
        }

        with patch.dict(
            "os.environ",
            {"WORKER_URL": "https://worker.example.dev", "ADMIN_API_KEY": "secret-123"},
            clear=False,
        ), patch("storage.requests.get", return_value=mock_resp) as mock_get:
            pending = fetch_signals_from_worker_if_configured()

        self.assertIsNotNone(pending)
        mock_get.assert_called_once()
        called_url = mock_get.call_args.args[0]
        self.assertEqual(called_url, "https://worker.example.dev/api/signals/pending")
        self.assertEqual(
            mock_get.call_args.kwargs["headers"]["Authorization"],
            "Bearer secret-123",
        )

        base = UserSignals(
            searchCounts={"Nvidia": 3, "TSMC": 1},
            preferredCountries=["México"],
            preferredCompanies=["Apple"],
        )
        merged = _merge_signals(base, pending)
        self.assertEqual(merged.searchCounts["TSMC"], 3)
        self.assertEqual(merged.searchCounts["Nvidia"], 3)
        self.assertEqual(merged.preferredCountries, ["México", "Japón"])
        self.assertEqual(len(merged.interactions), 1)

    def test_sync_feed_to_worker_posts_expected_schema(self):
        mock_resp = MagicMock()
        mock_resp.status_code = 200

        article = ArticleItem(
            id="sync-1",
            title="Wall Street rallies",
            summary="Markets close higher",
            url="https://example.com/ws",
            publishedAt="2026-12-04T19:00:00Z",
            sourceName="Reuters",
            isHero=True,
            visualQuality=1.0,
            hasValidImage=True,
            imageExtractionLevel=1,
            recommendationScore=0.92,
            semanticSimilarity=0.81,
            feedBucket="exploitation",
        )
        profile = UserProfileState(
            totalPositiveEvents=4,
            totalNegativeEvents=1,
            topTopics=["Wall Street", "Nvidia"],
        )

        with patch.dict(
            "os.environ",
            {"WORKER_URL": "https://worker.example.dev/", "ADMIN_API_KEY": "secret-123"},
            clear=False,
        ), patch("storage.requests.post", return_value=mock_resp) as mock_post:
            ok = sync_feed_to_worker_if_configured([article], profile)

        self.assertTrue(ok)
        mock_post.assert_called_once()
        self.assertEqual(
            mock_post.call_args.args[0],
            "https://worker.example.dev/api/sync-feed",
        )
        body = mock_post.call_args.kwargs["json"]
        self.assertEqual(body["totalArticles"], 1)
        self.assertEqual(body["topTopics"], ["Wall Street", "Nvidia"])
        self.assertEqual(body["articles"][0]["id"], "sync-1")
        self.assertEqual(body["articles"][0]["recommendationScore"], 0.92)


if __name__ == "__main__":
    unittest.main()
