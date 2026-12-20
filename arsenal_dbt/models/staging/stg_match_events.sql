with events as (

    select
        cast(_file as String)                   as source_file,
        toDateTime(_time, 'UTC')                as pulled_at,
        JSONExtractString(json, 'header', 'id') as match_id,
        event
    from {{ source('raw', 'match_details_r2') }}
    array join JSONExtractArrayRaw(json, 'keyEvents') as event

)

select
    -- lineage
    source_file,
    pulled_at,

    match_id,
    JSONExtractString(event, 'id')                                  as event_id,
    JSONExtractString(event, 'type', 'type')                        as event_type,
    JSONExtractString(event, 'type', 'text')                        as event_name,
    JSONExtractBool(event, 'scoringPlay')                           as is_goal,
    JSONExtractInt(event, 'period', 'number')                       as period,
    -- Match clock as shown, e.g. 45'+3'. The seconds value stops at the end of
    -- the half, so it does not count stoppage time.
    JSONExtractString(event, 'clock', 'displayValue')               as minute,
    JSONExtractInt(event, 'clock', 'value')                         as clock_seconds,
    nullIf(JSONExtractString(event, 'team', 'id'), '')              as team_id,
    nullIf(JSONExtractString(event, 'team', 'displayName'), '')     as team_name,
    nullIf(JSONExtractString(event, 'participants', 1, 'athlete', 'displayName'), '') as player_name,
    nullIf(JSONExtractString(event, 'participants', 2, 'athlete', 'displayName'), '') as second_player_name,
    nullIf(JSONExtractString(event, 'text'), '')                    as description

from events
