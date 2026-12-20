import dagster as dg
from dagster_dbt import DbtCliResource

from arsenal_ingestion.assets.dbt_models import arsenal_dbt_models, arsenal_dbt_project
from arsenal_ingestion.assets.match_details import arsenal_match_details_raw
from arsenal_ingestion.assets.schedule import arsenal_schedule_raw
from arsenal_ingestion.assets.standings import arsenal_standings_raw
from arsenal_ingestion.notifications import email_on_run_failure, email_on_run_success

# One job that runs everything in dependency order:
# API -> R2 (schedule, match details, standings), then dbt build (staging -> marts).
arsenal_daily_job = dg.define_asset_job(
    name="arsenal_daily_job",
    selection=dg.AssetSelection.all(),
)

# Every day at 6:00am London time, after any evening match has finished.
arsenal_daily_schedule = dg.ScheduleDefinition(
    job=arsenal_daily_job,
    cron_schedule="0 6 * * *",
    execution_timezone="Europe/London",
)

defs = dg.Definitions(
    assets=[
        arsenal_schedule_raw,
        arsenal_match_details_raw,
        arsenal_standings_raw,
        arsenal_dbt_models,
    ],
    jobs=[arsenal_daily_job],
    schedules=[arsenal_daily_schedule],
    sensors=[email_on_run_success, email_on_run_failure],
    resources={"dbt": DbtCliResource(project_dir=arsenal_dbt_project)},
)
