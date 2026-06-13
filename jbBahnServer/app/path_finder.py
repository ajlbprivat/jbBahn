from datetime import timedelta, datetime

from station_info import StationInfo
from time_helpers import string_to_date, date_to_string
from station_events_combined_db import StationEventsCombinedDB


class PathFinder:
    def __init__(self, transition_time=None, wait_time=None, station_info=StationInfo(),
                 station_events_combined_db=None):
        self.transition_time = timedelta(minutes=1) if transition_time is None else transition_time
        self.wait_time = timedelta(minutes=60) if wait_time is None else wait_time
        self.station_info = station_info
        if station_events_combined_db is None:  # can not just do in parameters because than not initialized twice
            self.station_events_combined_db = StationEventsCombinedDB()
        else:
            self.station_events_combined_db = station_events_combined_db

    def get_departures_from_arrival(self, event):
        arrival_time = string_to_date(event['time_a'])
        connected_stations_a = self.station_info.get(event['station_a'], 'meta')
        filter_string = " OR ".join([f"station_d = {station_a}" for station_a in connected_stations_a])
        new_events = self.station_events_combined_db.get_filter_events_between(arrival_time,
                                                                               arrival_time + self.transition_time + self.wait_time,
                                                                               filter_string)
        return new_events

    def get_parent_from_event(self, event):
        return self.station_info.get(event['station_a'], 'parent')

    def dijkstra(self, start_station: str, start_time: datetime, max_nodes: int = None,
                 max_trip_time: timedelta = None, end_station=None, train_types=None, train_types_exclude=None,
                 found_node_func=(lambda x, y: None)):
        train_types_lower = [s.lower() for s in train_types] if train_types is not None else None
        start_time_str = date_to_string(start_time)
        start_event = {
            'trip_id': "",
            'train_type': "",
            'line': "",
            'train_number': "",
            'stop_index_d': "",
            'station_d': "",
            'station_a': start_station,
            'time_d': "",
            'time_a': start_time_str,
            'platform_d': "",
            'platform_a': "",
            'dest_station': "",
            'coords_a': [],
            'coords_d': [],
            'transitions': 0
        }
        start_parent = self.get_parent_from_event(start_event)
        possible_events = {start_parent: start_event}  # {station_parent: event}
        found_node_events = {}  # {station_parent: event}
        end_parent_station = self.station_info.get(end_station, 'parent') if end_station is not None else None

        while len(possible_events) > 0:
            # als nächstes event mit geringster arrival time betrachten
            old_parent, old_event = min(possible_events.items(), key=lambda item: (item[1]['time_a'], item[1]['transitions']))
            possible_events.pop(old_parent)  # remove from possible_events
            old_time_a = string_to_date(old_event['time_a'])

            # add coords
            old_event['coords_a'] = list(map(float, self.station_info.get(old_parent, 'coords')))
            prev_parent = self.station_info.get(old_event['station_d'], 'parent')
            old_event['coords_d'] = found_node_events[prev_parent]['coords_a'] if prev_parent is not None else []

            # found the fastest route -> final
            found_node_events[old_parent] = old_event
            found_node_func(old_parent, old_event)

            # interpolate coords if some missing
            if old_event['coords_a'] and not old_event['coords_d'] and prev_parent is not None:  # coords_a not empty but coords_d empty
                current_event = old_event
                start_coords = current_event['coords_a']
                missing_events = [old_parent]
                while not current_event['coords_d']:
                    current_parent = self.station_info.get(current_event['station_d'], 'parent')
                    if current_parent is None:
                        break
                    current_event = found_node_events[current_parent]
                    missing_events.append(self.station_info.get(current_event['station_a'], 'parent'))  # append ids
                end_coords = current_event['coords_d']
                if end_coords:
                    for i in range(len(missing_events) - 1):
                        latitude = round(start_coords[0] + (i + 1) * (end_coords[0] - start_coords[0]) / len(missing_events), 6)
                        longitude = round(start_coords[1] + (i + 1) * (end_coords[1] - start_coords[1]) / len(missing_events), 6)
                        coords = [latitude, longitude]
                        found_node_events[missing_events[i]]['coords_d'] = coords
                        found_node_events[missing_events[i + 1]]['coords_a'] = coords
                        # update because new coords for station
                        found_node_func(missing_events[i], found_node_events[missing_events[i]])
                        found_node_func(missing_events[i + 1], found_node_events[missing_events[i + 1]])

            if not (max_nodes is None or len(found_node_events) < max_nodes):
                # max Anzahl Knoten erreicht -> keine weiteren Knoten hinzufügen
                break

            if end_parent_station is not None and old_parent == end_parent_station:
                # found end_station
                break

            new_events = self.get_departures_from_arrival(old_event)
            for new_event in new_events:
                new_parent = self.get_parent_from_event(new_event)
                new_time_d = string_to_date(new_event['time_d'])
                new_time_a = string_to_date(new_event['time_a'])
                new_train_type = new_event['train_type'].lower()
                competing_event = possible_events.get(new_parent)
                competing_time_a = string_to_date(
                    competing_event['time_a']) if competing_event is not None else None
                if (
                 new_parent is not None and
                 new_parent not in found_node_events.keys() and       # station not already finished
                 ((competing_time_a is None and                       # station not found previously, add not replace
                  (max_trip_time is None or                           # no limit for trip time
                   new_time_a - start_time <= max_trip_time)) or      # trip not too long
                  (competing_time_a is not None and
                   new_time_a < competing_time_a)) and                # new trip must be faster, replace not add
                 (new_time_d >= old_time_a + self.transition_time or  # transition time long enough
                  new_event['trip_id'] == old_event['trip_id']) and   # or same trip (no transition neccessary)
                 (train_types_lower is None or                        # no allowed/forbidden train types
                  (not train_types_exclude and                        # train types allowed
                   new_train_type in train_types_lower) or            # train type is allowed
                  (train_types_exclude and                            # train types forbidden
                   new_train_type not in train_types_lower))          # train type not forbidden
                ):
                    new_event['transitions'] = old_event['transitions']
                    if new_event['trip_id'] != old_event['trip_id']:  # not same line -> new transition
                        new_event['transitions'] += 1
                    possible_events[new_parent] = new_event
        return found_node_events
