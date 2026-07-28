{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='trip_key',
        on_schema_change='sync_all_columns'
    )
}}

with trips as (

    select * from {{ ref('stg_citibike__trips') }}
    {% if is_incremental() %}
    where start_ts > (select max(start_ts) from {{ this }})
    {% endif %}

),

final as (

    select
        t.trip_key,
        coalesce(to_number(to_char(t.start_ts, 'YYYYMMDD')), 19000101) as start_date_key,
        t.start_ts,
        t.stop_ts,
        t.trip_duration_sec,
        coalesce(t.start_station_id, -1) as start_station_id,
        coalesce(t.end_station_id, -1)   as end_station_id,
        t.bike_id,
        t.user_type,
        t.birth_year,
        t.gender_code,
        t.membership_plan_type,
        current_timestamp()              as dbt_load_run_time

    from trips t

)

select * from final