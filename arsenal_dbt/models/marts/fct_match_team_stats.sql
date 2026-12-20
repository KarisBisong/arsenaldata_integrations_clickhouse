{{
    config(
        materialized='incremental',
        engine='MergeTree()',
        order_by='(match_id, team_id)',
        unique_key='match_id'
    )
}}

-- Incremental: each run only processes match files written since the last one,
-- and replaces all rows of those matches. >= rather than > because several
-- files can be written in the same second.

select
    -- grain: one row per team per match (Arsenal and the opponent)
    match_id,
    team_id,
    team_name,
    team_id = '{{ var("arsenal_team_id") }}'                    as is_arsenal,
    home_away,

    -- attack
    possession_pct,
    shots,
    shots_on_target,
    shots_blocked,
    corners,
    offsides,

    -- passing
    passes,
    passes_completed,
    round(100 * passes_completed / nullIf(passes, 0), 1)        as pass_completion_pct,
    crosses,
    crosses_completed,
    long_balls,
    long_balls_completed,

    -- defence
    tackles,
    tackles_won,
    interceptions,
    clearances,
    saves,

    -- discipline
    fouls,
    yellow_cards,
    red_cards,

    -- lineage
    pulled_at                                                   as last_pulled_at,
    source_file

from {{ ref('stg_match_team_stats') }}
{% if is_incremental() %}
where pulled_at >= (select max(last_pulled_at) from {{ this }})
{% endif %}
