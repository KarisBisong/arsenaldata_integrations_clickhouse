with teams as (

    select
        cast(_file as String) as source_file,
        parseDateTime(extract(source_file, '(\d{8}T\d{6}Z)'), '%Y%m%dT%H%i%sZ', 'UTC') as pulled_at,
        JSONExtractInt(json, 'children', 1, 'standings', 'season') as season,
        team,
        {{ stats_map('team', 'stats') }} as stats
    from {{ source('raw', 'standings_r2') }}
    array join JSONExtractArrayRaw(json, 'children', 1, 'standings', 'entries') as team

)

select
    -- lineage
    source_file,
    pulled_at,

    season,
    JSONExtractString(team, 'team', 'id')               as team_id,
    JSONExtractString(team, 'team', 'displayName')      as team_name,

    toInt32OrNull(stats['rank'])                        as position,
    toInt32OrNull(stats['gamesPlayed'])                 as played,
    toInt32OrNull(stats['wins'])                        as wins,
    toInt32OrNull(stats['ties'])                        as draws,
    toInt32OrNull(stats['losses'])                      as losses,
    toInt32OrNull(stats['pointsFor'])                   as goals_for,
    toInt32OrNull(stats['pointsAgainst'])               as goals_against,
    toInt32OrNull(stats['points'])                      as points,
    -- Where this position leads, e.g. Champions League, Relegation.
    nullIf(JSONExtractString(team, 'note', 'description'), '') as qualification

from teams
