{{
    config(
        incremental_strategy='delete+insert',
        unique_key='date_key'
    )
}}

with date_spine as (

    select
        dateadd(day, seq4(), '{{ var("dim_date_start_date") }}'::date) as date_day
    from table(generator(rowcount => 40000))   -- fixed constant, ~109 years of buffer; trimmed below
    where dateadd(day, seq4(), '{{ var("dim_date_start_date") }}'::date)
          <= '{{ var("dim_date_end_date") }}'::date

),

real_dates as (

    select
        to_number(to_char(date_day, 'YYYYMMDD'))          as date_key,
        date_day,
        dayname(date_day)                                  as day_name,
        dayofweek(date_day)                                 as day_of_week_num,
        case when dayofweek(date_day) in (0, 6) then true
             else false end                                 as is_weekend,
        monthname(date_day)                                  as month_name,
        month(date_day)                                       as month_num,
        quarter(date_day)                                      as quarter_num,
        year(date_day)                                          as year_num,
        case
            when month(date_day) in (12, 1, 2) then 'Winter'
            when month(date_day) in (3, 4, 5)  then 'Spring'
            when month(date_day) in (6, 7, 8)  then 'Summer'
            else 'Fall'
        end                                                       as season

    from date_spine

),

unknown_date as (

    select
        19000101                as date_key,
        '1900-01-01'::date      as date_day,
        'Unknown'                as day_name,
        null                      as day_of_week_num,
        false                      as is_weekend,
        'Unknown'                   as month_name,
        null                          as month_num,
        null                            as quarter_num,
        1900                              as year_num,
        'Unknown'                          as season

),

final as (

    select * from real_dates
    union all
    select * from unknown_date

)

select *,current_timestamp() as dbt_load_run_time from final