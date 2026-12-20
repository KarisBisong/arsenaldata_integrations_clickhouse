with teams as (

    select
        cast(_file as String)                 as source_file,
        -- Files are overwritten in place, so the pull time is the file's modified time.
        toDateTime(_time, 'UTC')              as pulled_at,
        JSONExtractString(json, 'header', 'id') as match_id,
        team,
        {{ stats_map('team', 'statistics') }} as stats
    from {{ source('raw', 'match_details_r2') }}
    array join JSONExtractArrayRaw(json, 'boxscore', 'teams') as team

)

select
    -- lineage
    source_file,
    pulled_at,

    match_id,
    JSONExtractString(team, 'team', 'id')           as team_id,
    JSONExtractString(team, 'team', 'displayName')  as team_name,
    JSONExtractString(team, 'homeAway')             as home_away,

    -- attack
    toFloat64OrNull(stats['possessionPct'])         as possession_pct,
    toInt32OrNull(stats['totalShots'])              as shots,
    toInt32OrNull(stats['shotsOnTarget'])           as shots_on_target,
    toInt32OrNull(stats['blockedShots'])            as shots_blocked,
    toInt32OrNull(stats['wonCorners'])              as corners,
    toInt32OrNull(stats['offsides'])                as offsides,

    -- passing
    toInt32OrNull(stats['totalPasses'])             as passes,
    toInt32OrNull(stats['accuratePasses'])          as passes_completed,
    toInt32OrNull(stats['totalCrosses'])            as crosses,
    toInt32OrNull(stats['accurateCrosses'])         as crosses_completed,
    toInt32OrNull(stats['totalLongBalls'])          as long_balls,
    toInt32OrNull(stats['accurateLongBalls'])       as long_balls_completed,

    -- defence
    toInt32OrNull(stats['totalTackles'])            as tackles,
    toInt32OrNull(stats['effectiveTackles'])        as tackles_won,
    toInt32OrNull(stats['interceptions'])           as interceptions,
    toInt32OrNull(stats['totalClearance'])          as clearances,
    toInt32OrNull(stats['saves'])                   as saves,

    -- discipline
    toInt32OrNull(stats['foulsCommitted'])          as fouls,
    toInt32OrNull(stats['yellowCards'])             as yellow_cards,
    toInt32OrNull(stats['redCards'])                as red_cards

from teams
