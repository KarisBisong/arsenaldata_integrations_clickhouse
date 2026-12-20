-- Fails if any day's table has missing or duplicated teams.
select
    snapshot_date,
    count(*)                as row_count,
    count(distinct team_id) as teams
from {{ ref('fct_league_table_daily') }}
group by snapshot_date
having row_count != 20 or teams != 20
