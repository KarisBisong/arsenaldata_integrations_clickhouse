{{
    config(
        materialized='incremental',
        engine='MergeTree()',
        order_by='(match_id, event_id)',
        unique_key='match_id'
    )
}}

-- Incremental: each run only processes match files written since the last one,
-- and replaces all rows of those matches. >= rather than > because several
-- files can be written in the same second.

select
    -- grain: one row per key event (goals, cards, substitutions, period starts and ends)
    match_id,
    event_id,
    event_type,
    event_name,
    is_goal,
    period,
    minute,
    clock_seconds,
    team_id,
    team_name,
    coalesce(team_id = '{{ var("arsenal_team_id") }}', false)   as is_arsenal,
    player_name,
    second_player_name,
    description,

    -- lineage
    pulled_at                                                   as last_pulled_at,
    source_file

from {{ ref('stg_match_events') }}
{% if is_incremental() %}
where pulled_at >= (select max(last_pulled_at) from {{ this }})
{% endif %}
