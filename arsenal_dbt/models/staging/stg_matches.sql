with files as (

    -- _file is LowCardinality(String); cast to a plain String so derived
    -- columns (like pulled_at) can be stored in downstream tables.
    select
        cast(_file as String) as source_file,
        parseDateTime(extract(source_file, '(\d{8}T\d{6}Z)'), '%Y%m%dT%H%i%sZ', 'UTC') as pulled_at,
        json
    from {{ source('raw', 'schedule_r2') }}

),

matches as (

    select
        source_file,
        pulled_at,
        JSONExtractInt(json, 'requestedSeason', 'year') as season,
        match,
        JSONExtractRaw(match, 'competitions', 1) as competition,
        JSONExtractArrayRaw(competition, 'competitors') as teams,
        arrayFirst(t -> JSONExtractString(t, 'homeAway') = 'home', teams) as home,
        arrayFirst(t -> JSONExtractString(t, 'homeAway') = 'away', teams) as away
    from files
    array join JSONExtractArrayRaw(json, 'events') as match

)

select
    -- lineage
    source_file,
    pulled_at,

    -- match
    JSONExtractString(match, 'id')                                          as match_id,
    season,
    parseDateTimeBestEffort(JSONExtractString(match, 'date'), 'UTC')        as kickoff_at,
    JSONExtractBool(match, 'timeValid')                                     as is_kickoff_confirmed,
    JSONExtractString(match, 'league', 'slug')                              as competition_code,
    JSONExtractString(match, 'league', 'name')                              as competition_name,
    JSONExtractString(competition, 'status', 'type', 'name')                as status,
    JSONExtractBool(competition, 'status', 'type', 'completed')             as is_finished,

    -- venue
    JSONExtractBool(competition, 'neutralSite')                             as is_neutral_venue,
    nullIf(JSONExtractString(competition, 'venue', 'fullName'), '')         as venue_name,
    nullIf(JSONExtractString(competition, 'venue', 'address', 'city'), '')  as venue_city,
    nullIf(JSONExtractInt(competition, 'attendance'), 0)                    as attendance,

    -- teams (scores are null until the match is played)
    JSONExtractString(home, 'team', 'id')                                   as home_team_id,
    JSONExtractString(home, 'team', 'displayName')                          as home_team_name,
    JSONExtract(home, 'score', 'value', 'Nullable(Int32)')                  as home_goals,
    JSONExtract(home, 'score', 'shootoutScore', 'Nullable(Int32)')          as home_shootout_goals,
    JSONExtractString(away, 'team', 'id')                                   as away_team_id,
    JSONExtractString(away, 'team', 'displayName')                          as away_team_name,
    JSONExtract(away, 'score', 'value', 'Nullable(Int32)')                  as away_goals,
    JSONExtract(away, 'score', 'shootoutScore', 'Nullable(Int32)')          as away_shootout_goals

from matches
