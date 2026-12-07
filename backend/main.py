"""Main CLI entrypoint for the NewsProvider serverless recommendation worker."""

from __future__ import annotations

import argparse
import logging
import sys
from pathlib import Path

# Ensure backend/ directory is on sys.path when invoked from repo root
sys.path.insert(0, str(Path(__file__).resolve().parent))

from config import MODEL_STATE_PATH
from recommender import (
    SemanticEmbedder,
    load_sgd_model,
    rank_feed_articles,
    save_sgd_model,
    update_user_profile_and_model,
)
from source_discovery import discover_and_collect_articles
from storage import (
    load_user_profile,
    load_user_signals,
    save_feed_json,
    save_user_profile,
    save_user_signals,
    sync_feed_to_worker_if_configured,
)

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger("newsprovider.worker")


def run_pipeline(dry_run: bool = False) -> int:
    logger.info("1. Loading user signals and profile state...")
    signals = load_user_signals()
    profile = load_user_profile()
    clf = load_sgd_model(MODEL_STATE_PATH)
    embedder = SemanticEmbedder()

    logger.info("2. Updating EMA interest vector & incremental SGDClassifier...")
    profile, clf = update_user_profile_and_model(profile, signals, clf, embedder)

    logger.info("3. Discovering & collecting articles with 4-level image cascade...")
    candidates = discover_and_collect_articles(signals, profile=profile)
    logger.info("Collected %d unique candidate articles.", len(candidates))

    if not candidates:
        logger.warning("No candidate articles collected; keeping existing feed if present.")
        return 0

    valid_img_count = sum(1 for a in candidates if a.hasValidImage)
    logger.info(
        "Image cascade stats: %d/%d articles have verified cover images.",
        valid_img_count,
        len(candidates),
    )

    logger.info("4. Ranking feed with semantic similarity + 80/20 rule...")
    ranked_feed = rank_feed_articles(candidates, profile, signals, clf, embedder)

    if dry_run:
        logger.info("Dry-run enabled; skipping disk writes. Top 3 articles:")
        for art in ranked_feed[:3]:
            logger.info(
                "  [%.3f | %s | imgL%d] %s",
                art.recommendationScore,
                art.feedBucket,
                art.imageExtractionLevel,
                art.title,
            )
        return 0

    logger.info("5. Persisting local backups (feed.json, user_profile.json, user_signals.json, model_state.joblib)...")
    save_feed_json(ranked_feed, profile)
    save_user_profile(profile)
    save_user_signals(signals)
    save_sgd_model(clf, MODEL_STATE_PATH)

    logger.info("6. Syncing ranked feed to Cloudflare Worker (if configured)...")
    sync_feed_to_worker_if_configured(ranked_feed, profile)

    logger.info("Pipeline completed successfully (%d articles saved).", len(ranked_feed))
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="NewsProvider Serverless ML Worker")
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Run pipeline without overwriting data/ artifacts.",
    )
    args = parser.parse_args()
    return run_pipeline(dry_run=args.dry_run)


if __name__ == "__main__":
    raise SystemExit(main())
