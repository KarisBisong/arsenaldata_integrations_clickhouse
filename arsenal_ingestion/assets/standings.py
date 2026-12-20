import dagster as dg

from arsenal_ingestion.espn import RETRY_POLICY, current_season, get_json, standings_url
from arsenal_ingestion.r2 import put_json


@dg.asset(group_name="arsenal_raw", retry_policy=RETRY_POLICY)
def arsenal_standings_raw(context: dg.AssetExecutionContext) -> dg.MaterializeResult:
    """The full Premier League table as it stands now."""
    season = current_season()
    url = standings_url(season)
    data, pulled_at = get_json(url)

    teams = len(data["children"][0]["standings"]["entries"])
    key = (
        f"arsenal/standings/season={season}/dt={pulled_at:%Y-%m-%d}/"
        f"standings_{pulled_at:%Y%m%dT%H%M%SZ}.json"
    )
    put_json(key, data, source_url=url, pulled_at=pulled_at)

    context.log.info(f"Wrote {teams} teams to {key}")
    return dg.MaterializeResult(metadata={"season": season, "teams": teams, "r2_key": key})
