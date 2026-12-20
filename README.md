# Arsenal Data Platform

An ELT pipeline that pulls Arsenal's current season from ESPN's public API, lands it unchanged in a **data lake** (Cloudflare R2), and models it with **dbt** into tested tables in a local **ClickHouse** warehouse. **Dagster** runs it daily. It follows the same design as [nhldata_integrations_clickhouse](../nhldata_integrations_clickhouse).

```mermaid
flowchart LR
    API["ESPN API<br/>site.api.espn.com"] -->|"Dagster assets<br/>(Python)"| R2[("Cloudflare R2<br/>raw JSON lake")]
    R2 -->|"S3 table engine<br/>(reads in place)"| RAW["ClickHouse<br/>raw.*"]
    RAW -->|"dbt views"| STG["staging.*<br/>typed"]
    STG -->|"dbt tables"| MART["marts.*<br/>analytics-ready"]
```

## What you get

All tables are in the `marts` database and join on `match_id`.

| Table | One row per | Contents |
|---|---|---|
| `fct_matches` | Arsenal match, played or upcoming | Opponent, competition, venue, score, result, shootout, attendance |
| `fct_match_team_stats` | team per match | Possession, shots, passing, tackles, cards |
| `fct_player_match_stats` | squad player per match | Starts, goals, assists, shots, cards (both teams) |
| `fct_match_events` | key event per match | Goals with assists, cards, substitutions, with the minute |
| `fct_league_table_daily` | team per day | The full Premier League table |

It covers every competition, including friendlies (`is_friendly`).

## Running it locally

You need Docker, Python 3.12, and an R2 bucket with an API token (Object Read & Write).

**1. Configure.** Copy `.env.example` to `.env` and fill in your values. The R2 values can be the same as the NHL project's: everything here goes under the `arsenal/` prefix. Keep `CH_USER=de`, or change the element name in `clickhouse/users.d/named_collections.xml` to match.

**2. Install, start ClickHouse and create the raw tables.**
```
python3.12 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
docker compose up -d
./scripts/setup_clickhouse_raw.sh
```

**3. Run the pipeline.** Open http://localhost:3001 and launch `arsenal_daily_job`. The first run backfills the season so far.
```
dagster dev -m arsenal_ingestion.definitions -p 3001
```

For the daily 6:00am London run, turn on the schedule in the Dagster UI and leave `dagster dev` running.

**4. Query** on `localhost:8124` (HTTP) or `localhost:9001` (native):
```sql
select match_date, competition_name, opponent_name, venue_type, goals_for, goals_against, result
from marts.fct_matches
where is_finished
order by match_date desc;
```

The ports, container name and volume differ from the NHL project's, so both can run at once.

## How it works

| Asset | R2 key | Behaviour |
|---|---|---|
| `arsenal_schedule_raw` | `arsenal/schedule/season=2026/dt=2026-12-19/schedule_<ts>_{results,fixtures}.json` | New snapshot every run |
| `arsenal_match_details_raw` | `arsenal/match_details/season=2026/<match_id>.json` | Pulled once per finished match, and again for 3 days to pick up corrections |
| `arsenal_standings_raw` | `arsenal/standings/season=2026/dt=2026-12-19/standings_<ts>.json` | New snapshot every run |

- **Season.** `2026` means 2026-27. It is worked out from the date and rolls over on 1 July. Past seasons stay in the lake and the marts.
- **Failures.** API pulls retry 3 times. After each run an email reports success, warning or failure; leave the `SMTP_*` values empty to turn this off.
- **Tests.** `dbt build` runs the data tests too. One rebuilds Arsenal's league record from the match results and compares it with the official table.

### Things to know about the data

- **The API is unofficial.** It needs no key, but ESPN does not document it and can change it without notice. Raw responses are kept, so a parsing fix can be replayed over history.
- **Results come from the score, not ESPN's `winner` flag,** which is wrong for some matches.
- **`result` excludes shootouts.** A cup tie decided on penalties is usually `D`, with the outcome in `shootout_result`.
- **Attendance is missing** for some matches.

To rebuild the marts from the lake without calling the API:
```
set -a; source .env; set +a
cd arsenal_dbt
dbt build --profiles-dir . --full-refresh
```
