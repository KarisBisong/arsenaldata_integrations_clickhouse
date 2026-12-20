-- Fails if an event was loaded more than once.
select
    match_id,
    event_id,
    count(*) as rows_per_event
from {{ ref('fct_match_events') }}
group by match_id, event_id
having rows_per_event > 1
