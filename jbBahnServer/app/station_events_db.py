from table_db import TableDB
from paths import dir_path_station_events


table_head_new = ['station', 'trip_id', 'event_type', 'stop_index', 'train_type', 'train_number', 'time', 'platform', 'line', 'dest_station']


class StationEventsDB(TableDB):
    def __init__(self, path=dir_path_station_events):
        super().__init__("station_events", table_head_new, "time", path, uniques=['trip_id', 'event_type', 'stop_index'])
