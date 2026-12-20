"""Client for ESPN's public soccer JSON API.

No API key is needed, but the API is undocumented, so its format can change
without notice. Responses are landed unchanged and parsed later, in dbt.
"""

from datetime import datetime, timezone
from zoneinfo import ZoneInfo

import dagster as dg
import requests

SITE_URL = "https://site.api.espn.com/apis/site/v2/sports/soccer"
STANDINGS_URL = "https://site.api.espn.com/apis/v2/sports/soccer/eng.1/standings"
ARSENAL_TEAM_ID = "359"

# Retry transient failures (API timeouts, 5xx, R2 hiccups) before failing the run:
# up to 3 retries, waiting 30s, 60s, then 120s.
RETRY_POLICY = dg.RetryPolicy(
    max_retries=3,
    delay=30,
    backoff=dg.Backoff.EXPONENTIAL,
)


def current_season() -> int:
    """The year the season starts in, as ESPN names it: 2026 means 2026-27.

    Rolls over on 1 July, when pre-season friendlies begin.
    """
    today = datetime.now(ZoneInfo("Europe/London"))
    return today.year if today.month >= 7 else today.year - 1


def get_json(url: str) -> tuple[dict, datetime]:
    """Return the response body and the UTC time it was requested."""
    pulled_at = datetime.now(timezone.utc)
    resp = requests.get(url, timeout=30)
    resp.raise_for_status()
    return resp.json(), pulled_at


# "all" covers every competition: league, cups, Europe and friendlies.
def results_url(season: int) -> str:
    return f"{SITE_URL}/all/teams/{ARSENAL_TEAM_ID}/schedule?season={season}"


def fixtures_url(season: int) -> str:
    return f"{results_url(season)}&fixture=true"


def match_url(match_id: str) -> str:
    return f"{SITE_URL}/all/summary?event={match_id}"


def standings_url(season: int) -> str:
    return f"{STANDINGS_URL}?season={season}"
