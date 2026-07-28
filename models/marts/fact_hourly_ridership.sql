{% set start_dt = modules.datetime.datetime.strptime(var('dim_date_start_date'), '%Y-%m-%d') %}
{% set end_dt = modules.datetime.datetime.strptime(var('dim_date_end_date'), '%Y-%m-%d') %}
{% set total_hours = ((end_dt - start_dt).days + 1) * 24 %}

{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='hourly_key'
    )
}}

with trips as (

    select * from {{ ref('fact_trips') }}
    {% if is_incremental() %}
    where start_ts >= (
        select dateadd(
            hour,
            -{{ var('daily_ridership_lookback_days') | int * 24 }},
            (select max(trip_hour) from {{ this }})
        )
    )
    {% endif %}

),

hourly as (

    select
        to_number(to_char(start_ts,'YYYYMMDD')) as date_key,
        date_trunc('hour', start_ts)             as trip_hour,
        hour(start_ts)                           as hour_of_day,
        count(*)                                 as trip_count

    from trips
    group by 1, 2, 3

),

weather_readings as (

    select
        date_trunc('hour', reading_ts) as reading_hour,
        temp_c,
        humidity_pct,
        wind_speed,
        case
            when weather_main in ('Rain','Drizzle','Thunderstorm','Squall') then 'Rainy'
            when weather_main = 'Snow' then 'Snowy'
            when weather_main in ('Mist','Haze','Fog','Smoke','Dust') then 'Low Visibility'
            when weather_main = 'Clouds' then 'Cloudy'
            when weather_main = 'Clear' then 'Clear'
            else 'Other'
        end as weather_category
    from {{ ref('stg_weather__nyc') }}

),

hour_spine_raw as (

    select dateadd(hour, seq4(), '{{ var("dim_date_start_date") }}'::timestamp_ntz) as spine_hour
    from table(generator(rowcount => {{ total_hours }}))

),

hour_spine as (

    select spine_hour
    from hour_spine_raw
    where spine_hour <= '{{ var("dim_date_end_date") }}'::timestamp_ntz

),

spine_with_weather as (

    select
        s.spine_hour,
        w.weather_category as raw_category,
        w.temp_c            as raw_temp_c,
        w.humidity_pct       as raw_humidity_pct,
        w.wind_speed          as raw_wind_speed
    from hour_spine s
    left join weather_readings w on s.spine_hour = w.reading_hour

),

filled as (

    select
        spine_hour,
        last_value(raw_category ignore nulls)     over (order by spine_hour rows between unbounded preceding and current row) as weather_category_filled,
        last_value(raw_temp_c ignore nulls)        over (order by spine_hour rows between unbounded preceding and current row) as temp_c_filled,
        last_value(raw_humidity_pct ignore nulls)   over (order by spine_hour rows between unbounded preceding and current row) as humidity_pct_filled,
        last_value(raw_wind_speed ignore nulls)      over (order by spine_hour rows between unbounded preceding and current row) as wind_speed_filled
    from spine_with_weather

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['h.date_key', 'h.hour_of_day']) }} as hourly_key,
        h.date_key,
        h.hour_of_day,
        h.trip_hour,
        h.trip_count,
        f.weather_category_filled as weather_category,
        f.temp_c_filled            as temp_c,
        f.humidity_pct_filled       as humidity_pct,
        f.wind_speed_filled          as wind_speed,
        current_timestamp()          as dbt_load_run_time

    from hourly h
    left join filled f on h.trip_hour = f.spine_hour

)

select * from final