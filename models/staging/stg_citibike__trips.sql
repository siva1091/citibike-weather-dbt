with source as (

    select * from {{ source('raw', 'citibike_trips') }}

),

cleaned as (

    select
        {{ dbt_utils.generate_surrogate_key(['starttime', 'stoptime', 'bikeid', 'start_station_id']) }} as trip_key,
        try_cast(tripduration as number)              as trip_duration_sec,
        try_cast(starttime as timestamp_ntz)               as start_ts,
        try_cast(stoptime as timestamp_ntz)                 as stop_ts,
        try_cast(start_station_id as number)            as start_station_id,
        trim(start_station_name)                        as start_station_name,
        try_cast(start_station_latitude as float)       as start_station_latitude,
        try_cast(start_station_longitude as float)      as start_station_longitude,
        try_cast(end_station_id as number)              as end_station_id,
        trim(end_station_name)                          as end_station_name,
        try_cast(end_station_latitude as float)         as end_station_latitude,
        try_cast(end_station_longitude as float)        as end_station_longitude,
        try_cast(bikeid as number)                      as bike_id,
        nullif(trim(usertype), '')                      as user_type,
        try_cast(birth_year as number)                  as birth_year,
        try_cast(gender as number)                      as gender_code,
        nullif(trim(col_13_unused), '')                 as membership_plan_type

    from source 
  where 
  --- Remove records that refer to cities other than NYC.
  coalesce(cast(try_cast(start_station_latitude as float) as int), 0) in (0, 40, 41)
      and coalesce(cast(try_cast(end_station_latitude as float) as int), 0) in (0, 40, 41)
    

  qualify row_number() over (
        partition by starttime, stoptime, bikeid, start_station_id
        order by _file_row_number
    ) = 1
)

select * from cleaned