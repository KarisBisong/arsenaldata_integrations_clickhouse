import dagster as dg

from arsenal_ingestion.espn import RETRY_POLICY, current_season, fixtures_url, get_json, results_url
from arsenal_ingestion.r2 import put_json


@dg.asset(group_name="arsenal_raw", retry_policy=RETRY_POLICY)
def arsenal_schedule_raw(context: dg.AssetExecutionContext) -> dg.MaterializeResult:
    """This season's results and remaining fixtures, in every competition.

    ESPN serves results and fixtures separately. Both files get the same
    timestamp, so together they are one snapshot of the whole season.
    """
    season = current_season()
    results, pulled_at = get_json(results_url(season))
    fixtures, _ = get_json(fixtures_url(season))

    # ESPN can answer 200 with no events. Fail rather than land an empty season.
    if not results.get("events") and not fixtures.get("events"):
        raise dg.Failure(f"ESPN returned no matches for season {season}")

    prefix = (
        f"arsenal/schedule/season={season}/dt={pulled_at:%Y-%m-%d}/"
        f"schedule_{pulled_at:%Y%m%dT%H%M%SZ}"
    )
    keys = [
        put_json(f"{prefix}_results.json", results, results_url(season), pulled_at),
        put_json(f"{prefix}_fixtures.json", fixtures, fixtures_url(season), pulled_at),
    ]

    played, remaining = len(results.get("events", [])), len(fixtures.get("events", []))
    context.log.info(f"Season {season}: {played} results, {remaining} fixtures")
    return dg.MaterializeResult(
        metadata={
            "season": season,
            "results": played,
            "fixtures": remaining,
            "r2_keys": dg.MetadataValue.json(keys),
        }
    )
