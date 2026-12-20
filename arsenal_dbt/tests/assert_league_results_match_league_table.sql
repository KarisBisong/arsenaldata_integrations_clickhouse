-- Warns if Arsenal's record built from our match results differs from the
-- official table. They come from separate API calls, so a brief mismatch
-- around a live match is possible.
{# The test reads two models. meta tells Dagster which one it belongs to;
   without it there is no asset check, so warnings are not emailed. #}
{{
    config(
        severity='warn',
        meta={'dagster': {'ref': {'name': 'fct_matches'}}}
    )
}}

with from_matches as (

    select
        season,
        count(*)            as played,
        sum(league_points)  as points,
        sum(goals_for)      as goals_for,
        sum(goals_against)  as goals_against
    from {{ ref('fct_matches') }}
    where competition_code = 'eng.1' and is_finished
    group by season

),

from_table as (

    select season, played, points, goals_for, goals_against
    from {{ ref('fct_league_table_daily') }}
    where is_arsenal
    order by snapshot_date desc
    limit 1 by season

)

select *
from from_matches as m
inner join from_table as t on m.season = t.season
where m.played != t.played
   or m.points != t.points
   or m.goals_for != t.goals_for
   or m.goals_against != t.goals_against
