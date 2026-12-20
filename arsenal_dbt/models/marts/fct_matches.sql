{{
    config(
        materialized='incremental',
        engine='MergeTree()',
        order_by='(season, kickoff_at, match_id)',
        unique_key='season'
    )
}}

-- Every pull is a snapshot of the whole season, so each run takes the latest
-- one and replaces the season's rows. That also drops fixtures ESPN removed.
-- When nothing new has landed, the table is left as it is.
-- Full rebuild: dbt build --full-refresh -s fct_matches

with new_pulls as (

    select *
    from {{ ref('stg_matches') }}
    {% if is_incremental() %}
    where pulled_at > (select max(last_pulled_at) from {{ this }})
    {% endif %}

),

latest_snapshot as (

    select *
    from new_pulls
    where (season, pulled_at) in (select season, max(pulled_at) from new_pulls group by season)
    -- A match moving from fixtures to results mid-pull can be in both files.
    order by is_finished desc
    limit 1 by match_id

),

arsenal_view as (

    select
        *,
        home_team_id = '{{ var("arsenal_team_id") }}'                  as is_home,
        if(is_home, away_team_id, home_team_id)                        as opponent_id,
        if(is_home, away_team_name, home_team_name)                    as opponent_name,
        if(is_finished, if(is_home, home_goals, away_goals), null)     as goals_for,
        if(is_finished, if(is_home, away_goals, home_goals), null)     as goals_against,
        if(is_home, home_shootout_goals, away_shootout_goals)          as shootout_goals_for,
        if(is_home, away_shootout_goals, home_shootout_goals)          as shootout_goals_against
    from latest_snapshot

)

select
    -- grain: one row per Arsenal match
    match_id,
    season,

    -- context
    kickoff_at,
    toDate(kickoff_at, 'Europe/London')                                as match_date,
    is_kickoff_confirmed,
    competition_code,
    competition_name,
    match(competition_code, 'friendly')                                as is_friendly,
    status,
    is_finished,

    -- venue
    multiIf(is_neutral_venue, 'neutral', is_home, 'home', 'away')      as venue_type,
    venue_name,
    venue_city,
    attendance,

    -- opponent and score, from Arsenal's side
    opponent_id,
    opponent_name,
    goals_for,
    goals_against,
    goals_for - goals_against                                          as goal_difference,

    -- Worked out from the score because ESPN's own winner flag is sometimes
    -- wrong. Excludes shootouts: a cup tie won on penalties is a draw here.
    multiIf(
        goals_for is null or goals_against is null, null,
        goals_for > goals_against, 'W',
        goals_for < goals_against, 'L',
        'D'
    )                                                                  as result,
    if(competition_code = 'eng.1',
        multiIf(result = 'W', 3, result = 'D', 1, result = 'L', 0, null),
        null)                                                          as league_points,

    -- penalty shootout (null when there was none)
    shootout_goals_for,
    shootout_goals_against,
    multiIf(
        shootout_goals_for is null or shootout_goals_against is null, null,
        shootout_goals_for > shootout_goals_against, 'W',
        'L'
    )                                                                  as shootout_result,

    -- lineage
    pulled_at                                                          as last_pulled_at,
    source_file

from arsenal_view
