{{
    config(
        materialized='incremental',
        engine='MergeTree()',
        order_by='(snapshot_date, team_id)',
        unique_key='snapshot_date, team_id'
    )
}}

-- The table can be pulled several times a day; keep the latest pull per day.
-- Incremental: each run only processes files newer than the latest one loaded.

with latest_pull as (

    select
        *,
        toDate(pulled_at, 'Europe/London') as snapshot_date
    from {{ ref('stg_standings') }}
    {% if is_incremental() %}
    where pulled_at > (select max(last_pulled_at) from {{ this }})
    {% endif %}
    order by pulled_at desc
    limit 1 by snapshot_date, team_id

)

select
    -- grain: one row per team per day
    snapshot_date,
    team_id,
    team_name,
    team_id = '{{ var("arsenal_team_id") }}'    as is_arsenal,
    season,

    position,
    played,
    wins,
    draws,
    losses,
    goals_for,
    goals_against,
    goals_for - goals_against                   as goal_difference,
    points,
    round(points / nullIf(played, 0), 2)        as points_per_match,
    qualification,

    -- lineage
    pulled_at                                   as last_pulled_at,
    source_file

from latest_pull
