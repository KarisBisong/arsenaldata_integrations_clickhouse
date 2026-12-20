-- Fails if a finished match has no score.
select match_id, status
from {{ ref('fct_matches') }}
where is_finished and result is null
