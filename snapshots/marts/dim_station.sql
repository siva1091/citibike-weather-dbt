{% snapshot dim_station %}

{{
    config(
        unique_key='station_id',
        strategy='check',
        tags = 'dim_station',
        check_cols=['station_name', 'latitude', 'longitude'],
        updated_at='last_seen_ts',
        snapshot_meta_column_names={
            "dbt_valid_from": "valid_from",
            "dbt_valid_to": "valid_to",
            "dbt_scd_id": "d_station_key",
            "dbt_updated_at": "updated_at"
        }
    )
}}

select
    station_id,
    station_name,
    latitude,
    longitude,
    date(last_seen_ts) last_seen_ts,
       -- informational only: most recent trip referencing this station, not the SCD trigger
    current_timestamp() as dbt_load_run_time
from {{ ref('int_stations') }}

{% endsnapshot %}