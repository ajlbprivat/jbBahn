import asyncio

from file_helpers import read_json
from paths import file_path_station_info
from static_files_generator import update_station_info


class StationInfo:
    def __init__(self):
        self.station_info = read_json(file_path_station_info)

    def update(self, bahn_api):
        update_station_info(bahn_api)
        self.station_info = read_json(file_path_station_info)

    def get_eva_from_name(self, name):
        if len(name) > 29 and name[:29] == "Betriebsstelle nicht bekannt ":
            return name[29:]
        for eva, value in self.station_info.items():
            if value['name'] == name:
                return eva
        raise ValueError(f"name {name} not in database!")

    def get(self, station, key):
        if station in self.station_info.keys():
            return self.station_info[station][key]
        else:
            return None

