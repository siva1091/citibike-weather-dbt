{{
    config(
        materialized='incremental',
        unique_key='station_id',
        incremental_strategy='merge'
    )
}}

with trips as (

    select * from {{ ref('stg_citibike__trips') }}
    {% if is_incremental() %}
    where start_ts > (select coalesce(min(last_seen_ts), '1900-01-01'::timestamp) from {{ this }})
    {% endif %}

),

start_stations as (
    select start_station_id as station_id, start_station_name as station_name,
           start_station_latitude as latitude, start_station_longitude as longitude,
           start_ts as trip_ts
    from trips where start_station_id is not null
),

end_stations as (
    select end_station_id as station_id, end_station_name as station_name,
           end_station_latitude as latitude, end_station_longitude as longitude,
           stop_ts as trip_ts
    from trips where end_station_id is not null
),

unioned as (
    select * from start_stations
    union all
    select * from end_stations
)

select
    station_id,
    station_name,
    latitude,
    longitude,
    max(trip_ts) as last_seen_ts,
    current_timestamp() as dbt_load_run_time
from unioned
group by 1, 2, 3, 4
qualify row_number() over (partition by station_id order by last_seen_ts desc) = 1