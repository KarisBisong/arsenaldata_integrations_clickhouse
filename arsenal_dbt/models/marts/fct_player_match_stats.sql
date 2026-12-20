{{
    config(
        materialized='incremental',
        engine='MergeTree()',
        order_by='(match_id, team_id, player_id)',
        unique_key='match_id'
    )
}}

-- Incremental: each run only processes match files written since the last one,
-- and replaces all rows of those matches. >= rather than > because several
-- files can be written in the same second.

select
    -- grain: one row per squad player per match (both teams)
    match_id,
    team_id,
    player_id,
    team_name,
    team_id = '{{ var("arsenal_team_id") }}'    as is_arsenal,
    player_name,
    shirt_number,
    position,

    -- appearance
    is_starter,
    is_subbed_in,
    is_subbed_out,
    is_starter or is_subbed_in                  as has_played,

    -- stats
    goals,
    assists,
    shots,
    shots_on_target,
    offsides,
    own_goals,
    saves,
    fouls_committed,
    fouls_suffered,
    yellow_cards,
    red_cards,

    -- lineage
    pulled_at                                   as last_pulled_at,
    source_file

from {{ ref('stg_match_players') }}
{% if is_incremental() %}
where pulled_at >= (select max(last_pulled_at) from {{ this }})
{% endif %}
