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
MAX_ARTICLES_PER_CHANNEL = 15
MAX_ARTICLES_PER_DISCOVERY_QUERY = 12
MAX_FINAL_FEED_SIZE = 100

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
    SeedFeedSource(
        id="yahoo_tech_tickers",
        name="Yahoo Finance Tech",
        url="https://feeds.finance.yahoo.com/rss/2.0/headline?s=NVDA,AMD,GOOGL,AMZN,META,TSM&region=US&lang=en-US",
        default_category="tech",
    ),
    SeedFeedSource(
        id="cnbc_markets",
        name="CNBC Markets",
        url="https://search.cnbc.com/rs/search/combinedcms/view.xml?partnerId=wrss01&id=10000664",
        default_category="markets",
    ),
    SeedFeedSource(
        id="cnbc_tech",
        name="CNBC Tech",
        url="https://search.cnbc.com/rs/search/combinedcms/view.xml?partnerId=wrss01&id=19854910",
        default_category="tech",
    ),
    SeedFeedSource(
        id="investing_es",
        name="Investing.com Español",
        url="https://es.investing.com/rss/news.rss",
        default_category="markets",
    ),
    SeedFeedSource(
        id="expansion_mx",
        name="Expansión Economía",
        url="https://expansion.mx/rss/economia",
        default_category="economy",
    ),
    SeedFeedSource(
        id="nyt_business",
        name="NYT Business",
        url="https://rss.nytimes.com/services/xml/rss/nyt/Business.xml",
        default_category="economy",
    ),
    SeedFeedSource(
        id="nyt_tech",
        name="NYT Technology",
        url="https://rss.nytimes.com/services/xml/rss/nyt/Technology.xml",
        default_category="tech",
    ),
    SeedFeedSource(
        id="techcrunch",
        name="TechCrunch",
        url="https://techcrunch.com/feed/",
        default_category="tech",
    ),
    SeedFeedSource(
        id="theverge",
        name="The Verge",
        url="https://www.theverge.com/rss/index.xml",
        default_category="tech",
    ),
    SeedFeedSource(
        id="arstechnica",
        name="Ars Technica",
        url="https://feeds.arstechnica.com/arstechnica/index",
        default_category="tech",
    ),
    SeedFeedSource(
        id="wired",
        name="Wired",
        url="https://www.wired.com/feed/rss",
        default_category="tech",
    ),
    SeedFeedSource(
        id="mit_tech",
        name="MIT Technology Review",
        url="https://www.technologyreview.com/feed/",
        default_category="tech",
    ),
    SeedFeedSource(
        id="xataka",
        name="Xataka",
        url="https://www.xataka.com/feedburner.xml",
        default_category="tech",
    ),
    SeedFeedSource(
        id="elpais_tech",
        name="El País Tecnología",
        url="https://feeds.elpais.com/mrss-s/pages/ep/site/elpais.com/section/tecnologia/portada",
        default_category="tech",
    ),
    SeedFeedSource(
        id="bbc_tech",
        name="BBC Technology",
        url="https://feeds.bbci.co.uk/news/technology/rss.xml",
        default_category="tech",
    ),
    SeedFeedSource(
        id="bbc_world",
        name="BBC World",
        url="https://feeds.bbci.co.uk/news/world/rss.xml",
        default_category="geopolitics",
    ),
    SeedFeedSource(
        id="oilprice",
        name="OilPrice Energy",
        url="https://oilprice.com/rss/main",
        default_category="energy",
    ),
]
