-- Fails if a match does not have exactly two teams, one of them Arsenal.
select
    match_id,
    count(*)            as teams,
    countIf(is_arsenal) as arsenal_rows
from {{ ref('fct_match_team_stats') }}
group by match_id
having teams != 2 or arsenal_rows != 1
