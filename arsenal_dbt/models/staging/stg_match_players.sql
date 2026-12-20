with teams as (

    select
        cast(_file as String)                   as source_file,
        toDateTime(_time, 'UTC')                as pulled_at,
        JSONExtractString(json, 'header', 'id') as match_id,
        team
    from {{ source('raw', 'match_details_r2') }}
    array join JSONExtractArrayRaw(json, 'rosters') as team

),

players as (

    select
        source_file,
        pulled_at,
        match_id,
        JSONExtractString(team, 'team', 'id')          as team_id,
        JSONExtractString(team, 'team', 'displayName') as team_name,
        player,
        {{ stats_map('player', 'stats') }}             as stats
    from teams
    array join JSONExtractArrayRaw(team, 'roster') as player

)

select
    -- lineage
    source_file,
    pulled_at,

    match_id,
    team_id,
    team_name,
    JSONExtractString(player, 'athlete', 'id')           as player_id,
    JSONExtractString(player, 'athlete', 'displayName')  as player_name,
    nullIf(JSONExtractString(player, 'jersey'), '')      as shirt_number,
    -- ESPN gives "Substitute" as the position of anyone who did not start.
    nullIf(JSONExtractString(player, 'position', 'name'), '') as position,

    -- appearance
    JSONExtractBool(player, 'starter')                   as is_starter,
    JSONExtractBool(player, 'subbedIn')                  as is_subbed_in,
    JSONExtractBool(player, 'subbedOut')                 as is_subbed_out,

    -- stats
    toInt32OrNull(stats['totalGoals'])                   as goals,
    toInt32OrNull(stats['goalAssists'])                  as assists,
    toInt32OrNull(stats['totalShots'])                   as shots,
    toInt32OrNull(stats['shotsOnTarget'])                as shots_on_target,
    toInt32OrNull(stats['offsides'])                     as offsides,
    toInt32OrNull(stats['ownGoals'])                     as own_goals,
    toInt32OrNull(stats['saves'])                        as saves,
    toInt32OrNull(stats['foulsCommitted'])               as fouls_committed,
    toInt32OrNull(stats['foulsSuffered'])                as fouls_suffered,
    toInt32OrNull(stats['yellowCards'])                  as yellow_cards,
    toInt32OrNull(stats['redCards'])                     as red_cards

from players
