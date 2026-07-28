{{
    config(
        incremental_strategy='delete+insert',
        unique_key='date_key'
    )
}}

with trips as (

    select * from {{ ref('fact_trips') }}
    {% if is_incremental() %}
    where start_ts >= (
        select dateadd(
            day,
            -{{ var('daily_ridership_lookback_days') | int }},
            to_date(to_varchar(max(date_key)), 'YYYYMMDD')
        )
        from {{ this }}
    )
    {% endif %}

),

daily_trip_stats as (

    select
        start_date_key,
        count(*)                                                        as trip_count,
        avg(trip_duration_sec)                                          as avg_trip_duration_sec,
        sum(case when user_type = 'Subscriber' then 1 else 0 end)        as subscriber_trip_count,
        sum(case when user_type = 'Customer' then 1 else 0 end)          as customer_trip_count,
        avg(case when birth_year is not null
                  then year(current_date()) - birth_year end)            as avg_rider_age,
        sum(case when gender_code = 1 then 1 else 0 end)                 as male_trip_count,
        sum(case when gender_code = 2 then 1 else 0 end)                 as female_trip_count

    from trips
    group by 1

),

weather as (

    select * from {{ ref('int_weather_daily') }}

),

final as (

    select
        t.start_date_key                                as date_key,
        t.trip_count,
        t.avg_trip_duration_sec,
        t.subscriber_trip_count,
        t.customer_trip_count,
        t.avg_rider_age,
        t.male_trip_count,
        t.female_trip_count,
        w.avg_temp_c,
        w.min_temp_c,
        w.max_temp_c,
        w.avg_humidity_pct,
        w.avg_wind_speed,
        w.avg_cloud_pct,
        w.had_precipitation,
        w.dominant_condition,
        current_timestamp()                              as dbt_load_run_time

    from daily_trip_stats t
     join weather w
        on t.start_date_key = to_number(to_char(w.weather_date, 'YYYYMMDD'))

)

select * from final