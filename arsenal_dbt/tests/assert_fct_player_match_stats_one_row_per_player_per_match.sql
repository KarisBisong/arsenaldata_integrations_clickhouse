-- Fails if a player appears more than once in the same match.
select
    match_id,
    player_id,
    count(*) as rows_per_player
from {{ ref('fct_player_match_stats') }}
group by match_id, player_id
having rows_per_player > 1
