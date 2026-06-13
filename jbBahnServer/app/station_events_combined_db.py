from table_db import TableDB
from paths import dir_path_station_events_combined


table_head = ['trip_id', 'train_type', 'line', 'train_number', 'stop_index_d', 'station_d', 'station_a', 'time_d', 'time_a', 'platform_d', 'platform_a', 'dest_station']


class StationEventsCombinedDB(TableDB):
    def __init__(self):
        super().__init__("station_events_combined", table_head, "time_d", dir_path_station_events_combined)
