"""Central configuration for the NewsProvider serverless recommendation pipeline."""

from dataclasses import dataclass
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT_DIR / "data"

FEED_OUTPUT_PATH = DATA_DIR / "feed.json"
SIGNALS_PATH = DATA_DIR / "user_signals.json"
PROFILE_PATH = DATA_DIR / "user_profile.json"
MODEL_STATE_PATH = DATA_DIR / "model_state.joblib"

EMBEDDING_MODEL_NAME = "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2"
EMBEDDING_DIM = 384

REQUEST_TIMEOUT_SEC = 8
MAX_ARTICLES_PER_CHANNEL = 12
MAX_ARTICLES_PER_DISCOVERY_QUERY = 10
MAX_FINAL_FEED_SIZE = 60

# Image cascade constraints
MIN_IMAGE_WIDTH = 400
MIN_IMAGE_HEIGHT = 200
MAX_IMAGE_DOWNLOAD_BYTES = 1_500_000  # 1.5 MB cap for dimension inspection

# User interaction thresholds
POSITIVE_DWELL_TIME_SEC = 15.0
NEGATIVE_SKIP_DWELL_SEC = 3.0
EMA_DECAY_ALPHA = 0.35  # Weight of newer interactions

# Ranking weights
WEIGHT_SEMANTIC_SIM = 0.40
WEIGHT_SGD_PROB = 0.25
WEIGHT_SEARCH_FREQ = 0.20
WEIGHT_VISUAL_QUALITY = 0.15
AGE_PENALTY_PER_HOUR = 0.015
MAX_AGE_PENALTY = 0.35

# 80/20 Exploitation vs Exploration ratio
EXPLOITATION_RATIO = 0.80

BROWSER_HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) "
        "Chrome/124.0.0.0 Safari/537.36"
    ),
    "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8",
    "Accept-Language": "es-419,es;q=0.9,en;q=0.8",
}


@dataclass(frozen=True)
class SeedFeedSource:
    id: str
    name: str
    url: str
    default_category: str


SEED_SOURCES = [
    SeedFeedSource(
        id="bbc_mundo",
        name="BBC Mundo",
        url="https://feeds.bbci.co.uk/mundo/rss.xml",
        default_category="geopolitics",
    ),
    SeedFeedSource(
        id="elpais_economia",
        name="El País Economía",
        url="https://feeds.elpais.com/mrss-s/pages/ep/site/elpais.com/section/economia/portada",
        default_category="markets",
    ),
    SeedFeedSource(
        id="france24_es",
        name="France 24",
        url="https://www.france24.com/es/rss",
        default_category="geopolitics",
    ),
    SeedFeedSource(
        id="bbc_business",
        name="BBC Business",
        url="https://feeds.bbci.co.uk/news/business/rss.xml",
        default_category="economy",
    ),
    SeedFeedSource(
        id="dw_espanol",
        name="Deutsche Welle (DW)",
        url="https://rss.dw.com/xml/rss-sp-all",
        default_category="geopolitics",
    ),
    SeedFeedSource(
        id="yahoo_finance",
        name="Yahoo Finance",
        url="https://feeds.finance.yahoo.com/rss/2.0/headline?s=^GSPC,NVDA,AAPL,TSLA,MSFT&region=US&lang=en-US",
        default_category="markets",
    ),
]
