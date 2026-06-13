import asyncio
import aiohttp
from datetime import datetime, timedelta
from time import sleep
import time
import xml.etree.ElementTree as ElementTree
import shutil
from os.path import join as join_path
import os
import logging
import sys
import signal

from station_info import StationInfo
from station_events_db import StationEventsDB
from time_helpers import min_requestable_time, max_requestable_time, get_full_hour_times, date_to_string, \
    string_to_date, seconds_to_time_string
from paths import file_path_last_download_time, dir_path_station_events, dir_path_station_events_backup, dir_path_logs
from file_helpers import read_string, write_string, create_dir
from bahn_api import BahnAPI
from events_combiner import EventsCombiner


# Configure logging
log_path = join_path(dir_path_logs, 'background_downloader.log')
create_dir(log_path)
logging.basicConfig(filename=log_path, level=logging.INFO,
                    format='%(asctime)s - %(levelname)s - %(message)s')


def loginfo(msg):
    print(f"+++ {msg} +++")
    logging.info(msg)


def logerror(msg):
    print(f"+++ ERROR: {msg} +++")
    logging.error(msg)


class TaskFailError(Exception):
    pass


def _backup_hour(hour_string):
    print(f"backing up {hour_string}")
    path_from = join_path(dir_path_station_events, f"{hour_string}.db")
    path_to = join_path(dir_path_station_events_backup, f"{hour_string}.db")
    create_dir(path_to)
    try:
        shutil.copy(path_from, path_to)
        print(f"successfully backed up {hour_string}")
    except FileNotFoundError:
        logerror(f"could not copy {path_from}")


class BackgroundDownloader:
    def __init__(self, interval=timedelta(minutes=30)):
        self.station_info = StationInfo()
        self.station_events_db = StationEventsDB()
        self.bahn_api = BahnAPI(logerror_func=logerror)
        self.events_combiner = EventsCombiner(loginfo_func=loginfo)
        # self.station_table = StationTable(station_info=self.station_info)
        self.interval = interval
        self.autosave_interval = 4000  # autosave every n requests, about every 10s
        # self.average_request_duration = 0.02
        self.to_write_events = []
        self.tasks = []
        # self.timeout = max(int(self.autosave_interval * self.average_request_duration * 3), 5)
        self.stop_all = False
        self.num_requests = 1000  # for rate limit
        self.time_requests = 2  # for rate limit

    def _get_events_from_xml(self, station, xml_string):  # string time

        events = []

        root = ElementTree.fromstring(xml_string)

        for s_element in root.findall('.//s'):
            trip_id, stop_index = s_element.get('id').rsplit('-', 1)

            tl_element = s_element.find('./tl')
            train_type = tl_element.get('c', '')
            train_number = tl_element.get('n', '')

            ar_element = s_element.find('./ar')
            if ar_element is not None:
                # prevnext_station = self.station_info.get_eva_from_name(ar_element.get('ppth').rsplit('|', 1)[-1])
                events.append({'station': station,
                               'trip_id': trip_id,
                               'event_type': 'a',
                               'stop_index': stop_index,
                               'train_type': train_type,
                               'train_number': train_number,
                               'time': ar_element.get('pt', ''),
                               'platform': ar_element.get('pp', ''),
                               'line': ar_element.get('l', ''),
                               'dest_station': ""})

            dp_element = s_element.find('./dp')
            if dp_element is not None:
                # prevnext_station = self.station_info.get_eva_from_name(dp_element.get('ppth').split('|', 1)[0])
                dest_station = self.station_info.get_eva_from_name(dp_element.get('ppth').rsplit('|', 1)[-1])
                events.append({'station': station,
                               'trip_id': trip_id,
                               'event_type': 'd',
                               'stop_index': stop_index,
                               'train_type': train_type,
                               'train_number': train_number,
                               'time': dp_element.get('pt', ''),
                               'platform': dp_element.get('pp', ''),
                               'line': dp_element.get('l', ''),
                               'dest_station': dest_station})

        return events

    def _save(self, hour_string):
        write_succ_counter = 0
        write_fail_counter = 0
        print("writing file")
        for to_write_event in self.to_write_events:
            if to_write_event['time'][:-2] == hour_string:
                # only write if in this hour, event will also be in correct hour and will then be written
                self.station_events_db.put_event(to_write_event)
                write_succ_counter += 1
            else:
                write_fail_counter += 1
            # print(f"wrote {to_write_event['station']} @ {hour_string}")
        print(f"wrote {write_succ_counter} events, skipped {write_fail_counter} events")
        self.to_write_events = []

    async def _download_one_hour(self, hour_string, split_stations, len_stations):
        responses = {}

        async def fetch(session, eva):
            date_string = hour_string[:-2]
            hour = hour_string[-2:]
            url = f"https://apis.deutschebahn.com/db-api-marketplace/apis/timetables/v1/plan/{eva}/{date_string}/{hour}"
            for _ in range(self.bahn_api.retries + 1):
                try:
                    async with session.get(url, headers=self.bahn_api.headers, timeout=self.bahn_api.timeout) as response:
                        text = await response.text()
                        if response.status == 200:
                            responses[eva] = text
                            len_responses = len(responses)
                            if len_stations > 0:
                                print(f"{int((len_responses + 1) / len_stations * 100)}% ({len_responses + 1}/{len_stations}) @ {hour_string}")
                            break
                        elif response.status == 400 or response.status == 410:
                            # bei manchen stations (<1%) Daten inkonsistent -> 400 obwohl existiert
                            # oder wenn Datensatz veraltet und Station nicht mehr existiert
                            # dann gibt es einfach keine arrivals/departures von dort
                            # 410: gone, too late, no reason to error
                            return []
                        elif response.status == 429:
                            # Too Many Requests
                            logerror(f"retrying (too many requests): {response.status} {eva}")
                            await asyncio.sleep(5)
                        else:
                            logerror(f"retrying: Request failed: {response.status} {eva}")
                            await asyncio.sleep(self.bahn_api.retry_interval)
                except Exception as e:
                    logerror(f"retrying: Request failed {e} {eva}")
                    await asyncio.sleep(self.bahn_api.retry_interval)

        async with aiohttp.ClientSession() as session:
            for stations in split_stations:
                start = time.time()
                tasks = [fetch(session, eva) for eva in stations]
                await asyncio.gather(*tasks)
                elapsed = time.time() - start
                if elapsed < self.time_requests:
                    await asyncio.sleep(self.time_requests - elapsed)

        return responses

    def download_all_available(self):
        # get stations
        self.station_info.update(self.bahn_api)
        all_stations = list(self.station_info.station_info.keys())
        len_stations = len(all_stations)
        # split stations into packets to not hit rate limit
        split_stations = [all_stations[i:i + self.num_requests] for i in range(0, len(all_stations), self.num_requests)]

        # get times
        last_download_time = read_string(file_path_last_download_time).strip(" \n")
        if last_download_time is None:
            next_request_hour = min_requestable_time()
        else:
            next_request_hour = max(min_requestable_time(),
                                    string_to_date(last_download_time) + timedelta(hours=1))
        first_time = max(min_requestable_time(), next_request_hour)
        last_time = max_requestable_time() + timedelta(hours=1)
        times = get_full_hour_times(first_time, last_time)

        # loop hours
        for time in times:
            loginfo(f"starting {time}")
            hour_string = date_to_string(time)[:-2]

            # download xml responses
            responses = asyncio.run(self._download_one_hour(hour_string, split_stations, len_stations))
            loginfo(f"finished downloading {time}")

            # create single database from responses
            for station, xml_string in responses.items():
                events = self._get_events_from_xml(station, xml_string)
                self.to_write_events.extend(events)
            loginfo(f"converted xml to events for {time}")
            self._save(hour_string)
            loginfo(f"written database for {time}")

            # combine databases
            _backup_hour(hour_string)  # backup data before modifying
            self.events_combiner.combine_events_hour(hour_string)
            delete_time = time - timedelta(hours=self.events_combiner.max_hours_stations_apart)
            delete_path = self.station_events_db.get_hour_path(date_to_string(delete_time)[:-2])
            print(f"deleting {delete_path}")
            try:
                os.remove(delete_path)
            except FileNotFoundError:
                logerror(f"file could not be deleted because file not found {delete_path}")
            write_string(file_path_last_download_time, date_to_string(time))
            loginfo(f"finished processing {time}")

    def run_infinite(self):
        loginfo("started background_downloader")
        while True:
            try:
                start_time = datetime.now()
                try:
                    self.download_all_available()  # might take longer than interval, but then just waits longer
                except TaskFailError as e:
                    logerror(f"in task: {e}")
                else:
                    loginfo("successfully completed all tasks")
                passed_time = datetime.now() - start_time
                sleep_seconds = max((self.interval - passed_time).total_seconds(), 0)
                loginfo(f"elapsed time: {seconds_to_time_string(passed_time.total_seconds())} seconds -> sleeping for {seconds_to_time_string(sleep_seconds)}")
                sleep(sleep_seconds)
            except KeyboardInterrupt:
                print("ending")
                break


def signal_handler(signum, frame):
    loginfo(f"Received signal {signum}. Terminating background_downloader gracefully.")
    # Additional cleanup or termination logic can be added here
    sys.exit(0)


def main():
    # Register the signal handler for SIGTERM
    signal.signal(signal.SIGTERM, signal_handler)
    background_downloader = BackgroundDownloader()
    background_downloader.run_infinite()


if __name__ == '__main__':
    main()
