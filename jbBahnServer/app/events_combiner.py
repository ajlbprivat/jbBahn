from datetime import timedelta

from station_events_db import StationEventsDB
from station_events_combined_db import StationEventsCombinedDB
from time_helpers import date_to_string, string_to_date


# from helpers import remove_duplicates_from_dictlist


def loginfo(msg):
    print(f"+++ {msg} +++")


known_train_types = ["s", "bus", "re", "rb", "ic", "ice"]


def fix_type_and_line(train_type: str, line: str, train_number: str):
    if train_type.lower() in known_train_types or len(line) == 0 or line[0].isdigit():
        train_type1 = train_type
        line1 = line
    else:
        index_of_first_digit = next((index for index, char in enumerate(line) if char.isdigit()), len(line))
        train_type1 = line[:index_of_first_digit]
        line1 = line[index_of_first_digit:]
    if line1 == '':
        line2 = f"{train_type1} {train_number}"
    elif train_type1.lower() == 'bus':
        line2 = f"{train_type1} {line1}"
    else:
        line2 = f"{train_type1}{line1}"
    return train_type1, line2


class EventsCombiner:
    def __init__(self, max_hours_stations_apart=12, loginfo_func=loginfo):  # bisher hab ich nur 8h gesehen
        self.db_origin = StationEventsDB()
        self.db_target = StationEventsCombinedDB()
        self.max_hours_stations_apart = max_hours_stations_apart
        self.loginfo = loginfo_func

    def combine_events_hour(self, hour_string_arrival):
        loginfo(f"combining {hour_string_arrival}")
        counter_found = 0
        counter_failed = 0
        counter_arrival_duplicates = 0
        arrivals = self.db_origin.get_filter_events(hour_string_arrival, "event_type = 'a'")
        self.db_origin.delete_filter_events(hour_string_arrival, "event_type = 'a'")
        # print("deleting duplicates")
        # arrivals = remove_duplicates_from_dictlist(arrivals_tmp)
        # print("done deleting duplicates")
        # arrivals = []
        # for arrival_tmp in arrivals_tmp:  # delete duplicates
        #     if arrival_tmp not in arrivals:
        #         arrivals.append(arrival_tmp)
        max_elements = len(arrivals)
        one_percent_progress = 100 / max_elements if max_elements != 0 else 100
        for index, arrival in enumerate(arrivals):
            time_a = arrival['time']
            if time_a[:-2] != hour_string_arrival:
                counter_arrival_duplicates += 1
                # print("ignoring arrival duplicate")
                continue
            stop_index_d = int(arrival['stop_index']) - 1
            trip_id = arrival['trip_id']
            filter_string = f"trip_id = '{trip_id}' AND stop_index = {stop_index_d} AND event_type = 'd'"
            departure = None
            for i in range(self.max_hours_stations_apart + 1):
                hour_string_departure = date_to_string(string_to_date(hour_string_arrival) - timedelta(hours=i))[:-2]
                departures = self.db_origin.get_filter_events(hour_string_departure, filter_string)
                if len(departures) > 0:
                    self.db_origin.delete_filter_events(hour_string_departure, filter_string)
                    departure = departures[0]
                    break
            if departure is not None:
                # fix train_type and line (because DB don't know what they are doing)
                train_type, line = fix_type_and_line(departure['train_type'], departure['line'], departure['train_number'])
                self.db_target.put_event({'trip_id': trip_id,
                                          'train_type': train_type,
                                          'line': line,
                                          'train_number': departure['train_number'],
                                          'stop_index_d': stop_index_d,
                                          'station_d': departure['station'],
                                          'station_a': arrival['station'],
                                          'time_d': departure['time'],
                                          'time_a': time_a,
                                          'platform_d': departure['platform'],
                                          'platform_a': arrival['platform'],
                                          'dest_station': departure['dest_station']})
                counter_found += 1
                # print(f"{trip_id}-{arrival['stop_index']}: found")
            else:
                counter_failed += 1
                self.db_origin.put_event(arrival)  # write back if not found
                # print(f"{trip_id}-{arrival['stop_index']}: failed")
            progress = ((index + 1) * 100) / max_elements
            progress_int = int(progress)
            if progress - progress_int <= one_percent_progress:
                print(f"combined {progress_int}%")
        loginfo(f"successfully combined {hour_string_arrival}: found {counter_found}, failed {counter_failed}")
