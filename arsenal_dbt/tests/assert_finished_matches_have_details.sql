-- Warns if a finished match has no team stats: its details were not pulled,
-- or ESPN has none.
{# The test reads two models. meta tells Dagster which one it belongs to;
   without it there is no asset check, so warnings are not emailed. #}
{{
    config(
        severity='warn',
        meta={'dagster': {'ref': {'name': 'fct_matches'}}}
    )
}}

select match_id, match_date, opponent_name
from {{ ref('fct_matches') }}
where is_finished
  and match_id not in (select match_id from {{ ref('fct_match_team_stats') }})
