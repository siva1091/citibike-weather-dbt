with source as (

    select * from {{ source('raw', 'weather_nyc') }}

),

flattened as (

    select
        raw_json:time::number                            as epoch_time,
        to_timestamp_ntz(raw_json:time::number)       as reading_ts,

        -- city
        raw_json:city.id::number                          as city_id,
        raw_json:city.name::string                        as city_name,
        raw_json:city.country::string                      as city_country,
        raw_json:city.findname::string                     as city_findname,
        raw_json:city.coord.lat::float                     as city_latitude,
        raw_json:city.coord.lon::float                     as city_longitude,
        raw_json:city.zoom::number                          as city_zoom,

        -- main
        raw_json:main.temp::float - 273.15                 as temp_c,
        raw_json:main.temp_min::float - 273.15             as temp_min_c,
        raw_json:main.temp_max::float - 273.15             as temp_max_c,
        raw_json:main.humidity::number                     as humidity_pct,
        raw_json:main.pressure::float                       as pressure_hpa,

        -- clouds / wind
        raw_json:clouds.all::number                          as cloud_pct,
        raw_json:wind.speed::float                            as wind_speed,
        raw_json:wind.deg::number                              as wind_deg,

        -- weather condition — dominant (first) entry, kept as before
        raw_json:weather[0].id::number                          as weather_condition_id,
        raw_json:weather[0].main::string                        as weather_main,
        raw_json:weather[0].description::string                 as weather_description,
        raw_json:weather[0].icon::string                        as weather_icon,

        -- full weather array kept as-is too, in case more than one condition ever matters later
        raw_json:weather::variant                               as weather_conditions_raw,
        array_size(raw_json:weather)                             as weather_condition_count,

        _file_row_number

    from source

),

deduped as (

    select *
    from flattened
    where city_id = 5128581   -- real NYC coordinates only; excludes 5128638
    qualify row_number() over (
        partition by city_id, epoch_time -- remove duplicate records with the same city_id and timestamp.
        order by _file_row_number
    ) = 1

)

select * from deduped