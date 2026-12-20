import time
from datetime import datetime, timedelta, timezone

import dagster as dg

from arsenal_ingestion.espn import RETRY_POLICY, current_season, get_json, match_url, results_url
from arsenal_ingestion.r2 import list_keys, put_json

# Recent matches are pulled again, to pick up corrections (e.g. a goal
# credited to another player). Older ones are pulled only if missing.
REFRESH_WINDOW = timedelta(days=3)
# Pause between calls, to go easy on a free API.
REQUEST_DELAY_SECONDS = 0.5


@dg.asset(group_name="arsenal_raw", retry_policy=RETRY_POLICY)
def arsenal_match_details_raw(context: dg.AssetExecutionContext) -> dg.MaterializeResult:
    """Team stats, lineups, player stats and key events of each finished match.

    Files are named by match ID, so a re-pull overwrites the old file. The
    first run backfills the season so far; a retry resumes where it stopped.
    """
    season = current_season()
    prefix = f"arsenal/match_details/season={season}/"
    landed = list_keys(prefix)
    refresh_after = datetime.now(timezone.utc) - REFRESH_WINDOW

    schedule, _ = get_json(results_url(season))
    finished = [
        event
        for event in schedule.get("events", [])
        if event["competitions"][0]["status"]["type"]["completed"]
    ]

    keys = []
    for event in finished:
        key = f"{prefix}{event['id']}.json"
        if key in landed and datetime.fromisoformat(event["date"]) < refresh_after:
            continue
        url = match_url(event["id"])
        data, pulled_at = get_json(url)
        keys.append(put_json(key, data, source_url=url, pulled_at=pulled_at))
        time.sleep(REQUEST_DELAY_SECONDS)

    context.log.info(f"Season {season}: wrote {len(keys)} of {len(finished)} finished matches")
    return dg.MaterializeResult(
        metadata={
            "season": season,
            "matches_finished": len(finished),
            "matches_written": len(keys),
            "r2_keys": dg.MetadataValue.json(keys),
        }
    )
