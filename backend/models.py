"""Data models and JSON schemas shared between Python worker and Flutter app."""

from __future__ import annotations

from dataclasses import dataclass, field, asdict
from typing import Any, Dict, List, Optional


@dataclass
class EntityTagDTO:
    id: str
    name: str
    type: str  # country | company | organization | category
    symbol: Optional[str] = None
    icon: Optional[str] = None
    marketChangePercent: Optional[float] = None

    def to_dict(self) -> Dict[str, Any]:
        return {
            "id": self.id,
            "name": self.name,
            "type": self.type,
            "symbol": self.symbol,
            "icon": self.icon,
            "marketChangePercent": self.marketChangePercent,
        }


@dataclass
class ArticleItem:
    id: str
    title: str
    summary: str
    url: str
    publishedAt: str
    sourceName: str
    content: Optional[str] = None
    imageUrl: Optional[str] = None
    sourceIconUrl: Optional[str] = None
    tags: List[EntityTagDTO] = field(default_factory=list)
    isHero: bool = False
    isBreaking: bool = False
    # New ML / Visual Quality metadata
    visualQuality: float = 0.0
    hasValidImage: bool = False
    imageExtractionLevel: int = 4  # 1=meta, 2=json-ld, 3=body-img, 4=no-image
    recommendationScore: float = 0.0
    semanticSimilarity: float = 0.0
    feedBucket: str = "exploitation"  # exploitation | exploration
    discoveredByQuery: Optional[str] = None

    def to_dict(self) -> Dict[str, Any]:
        data = asdict(self)
        data["tags"] = [t.to_dict() for t in self.tags]
        return data


@dataclass
class UserInteractionEvent:
    articleId: str
    title: str
    summary: str
    eventType: str  # open | read | skip | bookmark
    dwellTimeSec: float
    timestamp: str
    tags: List[str] = field(default_factory=list)

    @classmethod
    def from_dict(cls, raw: Dict[str, Any]) -> "UserInteractionEvent":
        return cls(
            articleId=str(raw.get("articleId", "")),
            title=str(raw.get("title", "")),
            summary=str(raw.get("summary", "")),
            eventType=str(raw.get("eventType", "open")),
            dwellTimeSec=float(raw.get("dwellTimeSec", 0.0)),
            timestamp=str(raw.get("timestamp", "")),
            tags=[str(x) for x in raw.get("tags", [])],
        )

    def to_dict(self) -> Dict[str, Any]:
        return asdict(self)


@dataclass
class UserSignals:
    searchCounts: Dict[str, int] = field(default_factory=dict)
    preferredCountries: List[str] = field(default_factory=list)
    preferredCompanies: List[str] = field(default_factory=list)
    interactions: List[UserInteractionEvent] = field(default_factory=list)
    updatedAt: str = ""

    @classmethod
    def from_dict(cls, raw: Dict[str, Any]) -> "UserSignals":
        return cls(
            searchCounts={
                str(k): int(v) for k, v in (raw.get("searchCounts") or {}).items()
            },
            preferredCountries=[str(x) for x in raw.get("preferredCountries", [])],
            preferredCompanies=[str(x) for x in raw.get("preferredCompanies", [])],
            interactions=[
                UserInteractionEvent.from_dict(ev)
                for ev in (raw.get("interactions") or [])
                if isinstance(ev, dict)
            ],
            updatedAt=str(raw.get("updatedAt", "")),
        )

    def to_dict(self) -> Dict[str, Any]:
        return {
            "searchCounts": dict(self.searchCounts),
            "preferredCountries": list(self.preferredCountries),
            "preferredCompanies": list(self.preferredCompanies),
            "interactions": [ev.to_dict() for ev in self.interactions],
            "updatedAt": self.updatedAt,
        }


@dataclass
class UserProfileState:
    interestVector: List[float] = field(default_factory=list)
    totalPositiveEvents: int = 0
    totalNegativeEvents: int = 0
    processedEventIds: List[str] = field(default_factory=list)
    topTopics: List[str] = field(default_factory=list)
    topicWeights: Dict[str, float] = field(default_factory=dict)
    seedSignature: str = ""
    updatedAt: str = ""

    @classmethod
    def from_dict(cls, raw: Dict[str, Any]) -> "UserProfileState":
        return cls(
            interestVector=[float(x) for x in (raw.get("interestVector") or [])],
            totalPositiveEvents=int(raw.get("totalPositiveEvents", 0)),
            totalNegativeEvents=int(raw.get("totalNegativeEvents", 0)),
            processedEventIds=[str(x) for x in (raw.get("processedEventIds") or [])],
            topTopics=[str(x) for x in (raw.get("topTopics") or [])],
            topicWeights={
                str(k): float(v) for k, v in (raw.get("topicWeights") or {}).items()
            },
            seedSignature=str(raw.get("seedSignature", "")),
            updatedAt=str(raw.get("updatedAt", "")),
        )

    def to_dict(self) -> Dict[str, Any]:
        return asdict(self)
