with weather as (

    select
        date(reading_ts) as weather_date,
        temp_c,
        temp_min_c,
        temp_max_c,
        humidity_pct,
        wind_speed,
        cloud_pct,
        weather_main,
        case
            when weather_main in ('Rain', 'Drizzle', 'Thunderstorm', 'Squall') then 'Rainy'
            when weather_main = 'Snow'                                          then 'Snowy'
            when weather_main in ('Mist', 'Haze', 'Fog', 'Smoke', 'Dust')        then 'Low Visibility'
            when weather_main = 'Clouds'                                        then 'Cloudy'
            when weather_main = 'Clear'                                         then 'Clear'
            else 'Other'
        end as weather_category

    from {{ ref('stg_weather__nyc') }}

),

category_counts as (

    select
        weather_date,
        weather_category,
        count(*) as category_count

    from weather
    group by 1, 2

),

dominant as (

    select
        weather_date,
        weather_category as dominant_condition

    from category_counts
    qualify row_number() over (
        partition by weather_date
        order by
            category_count desc,
            -- tiebreak when counts are equal: more disruptive condition wins
            case weather_category
                when 'Rainy'          then 1
                when 'Snowy'          then 2
                when 'Low Visibility' then 3
                when 'Cloudy'         then 4
                when 'Clear'          then 5
                else 6
            end
    ) = 1

),

daily_metrics as (

    select
        weather_date,
        avg(temp_c)                                                as avg_temp_c,
        min(temp_min_c)                                            as min_temp_c,
        max(temp_max_c)                                            as max_temp_c,
        avg(humidity_pct)                                          as avg_humidity_pct,
        avg(wind_speed)                                            as avg_wind_speed,
        avg(cloud_pct)                                             as avg_cloud_pct,
        count(*)                                                   as reading_count,
        max(case when weather_main in ('Rain','Snow','Drizzle','Thunderstorm','Squall')
                 then 1 else 0 end)                                as had_precipitation

    from weather
    group by 1

)

select
    m.weather_date,
    m.avg_temp_c,
    m.min_temp_c,
    m.max_temp_c,
    m.avg_humidity_pct,
    m.avg_wind_speed,
    m.avg_cloud_pct,
    m.reading_count,
    m.had_precipitation,
    d.dominant_condition,
    current_timestamp() as dbt_load_run_time,

from daily_metrics m
left join dominant d
    on m.weather_date = d.weather_date