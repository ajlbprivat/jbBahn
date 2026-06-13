import sqlite3
import os
from os.path import join as join_path
from datetime import datetime
# from functools import cache

from file_helpers import create_dir
from time_helpers import get_full_hour_times, date_to_string


class TableDB:
    def __init__(self, table_name, table_head, time_name, path, uniques=None, uid=False):
        self.file_conns = {}
        self.file_cursors = {}
        # self.memory_conns = {}
        # self.memory_cursors = {}
        self.conn = None
        self.cursor = None
        self.count_get = 0
        self.path = path
        self.table_name = table_name
        self.time_name = time_name
        self.table_head = table_head
        # self.datas = {}
        if uniques is None:
            self.uniques = []
        else:
            self.uniques = uniques
        self.uid = uid

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc_val, exc_tb):
        self.close_connections()

    def dict_to_row(self, event_dict):
        row = []
        for key in self.table_head:
            row.append(event_dict[key])
        return row

    def hour_exists(self, hour_string):
        path = join_path(self.path, f"{hour_string}.db")
        return os.path.exists(path)

    def get_hour_path(self, hour_string):
        return join_path(self.path, f"{hour_string}.db")

    def _load_hour_file(self, hour_string):
        if hour_string not in self.file_conns.keys():
            # load file
            path = self.get_hour_path(hour_string)
            create_dir(path)
            conn = sqlite3.connect(path)
            cursor = conn.cursor()
            unique_string = f", UNIQUE ({', '.join(self.uniques)})" if self.uniques != [] else ""
            if self.uid:
                table_create_string = f"{self.table_head[0]} TEXT PRIMARY KEY, " + ", ".join([f"{element} TEXT" for element in self.table_head[1:]])
            else:
                table_create_string = ", ".join([f"{element} TEXT" for element in self.table_head])
            cursor.execute(f"CREATE TABLE IF NOT EXISTS {self.table_name} ({table_create_string}{unique_string})")
            conn.commit()
            self.file_conns[hour_string] = conn
            self.file_cursors[hour_string] = cursor

        # set working elements
        self.conn = self.file_conns[hour_string]
        self.cursor = self.file_cursors[hour_string]

    # def _load_data(self, hour_string):
    #     if hour_string not in self.datas.keys():
    #         if not self.hour_exists(hour_string):
    #             return []
    #         self.count_get += 1
    #         self._load_hour_file(hour_string)
    #
    #         # Fetch events for the specified station and time
    #         self.cursor.execute(f'''
    #             SELECT * FROM {self.table_name}
    #         ''')
    #         rows = self.cursor.fetchall()
    #         self.datas[hour_string] = rows

    # def get_all_events(self, hour_string):
    #     self._load_data(hour_string)
    #     return self.datas[hour_string]

    # def _load_hour_memory(self, hour_string):
    #     self._load_hour_file(hour_string)
    #     if hour_string not in self.memory_conns.keys():
    #         memory_conn = sqlite3.connect(':memory:')
    #         self.conn.backup(memory_conn)
    #         memory_cursor = memory_conn.cursor()
    #         self.memory_conns[hour_string] = memory_conn
    #         self.memory_cursors[hour_string] = memory_cursor
    #
    #     # set working elements
    #     self.conn = self.memory_conns[hour_string]
    #     self.cursor = self.memory_cursors[hour_string]

    # @cache
    def get_filter_events(self, hour_string, filter_string):
        if not self.hour_exists(hour_string):
            return []
        self.count_get += 1
        self._load_hour_file(hour_string)

        # Fetch events for the specified station and time
        self.cursor.execute(f'''
            SELECT * FROM {self.table_name}
            WHERE {filter_string}
        ''')
        rows = self.cursor.fetchall()

        result_data = [dict(zip(self.table_head, row)) for row in rows]

        return result_data

    def get_filter_events_between(self, time_from: datetime, time_to: datetime, filter_string):  # time_to exclusive
        hour_times = get_full_hour_times(time_from, time_to)
        result_data = []
        for hour_time in hour_times:
            hour_string = date_to_string(hour_time)[:-2]
            new_filter_string = f"{self.time_name} >= {date_to_string(time_from)} AND {self.time_name} < {date_to_string(time_to)} AND ({filter_string})"
            new_events = self.get_filter_events(hour_string, new_filter_string)
            for new_event in new_events:
                if new_event not in result_data:
                    result_data.append(new_event)
        return result_data

    def put_event(self, event_dict):
        hour_string = event_dict[self.time_name][:-2]
        self._load_hour_file(hour_string)
        table_insert_string = ", ".join([f"'{element}'" for element in self.dict_to_row(event_dict)])
        self.cursor.execute(f"INSERT OR IGNORE INTO {self.table_name} VALUES ({table_insert_string})")

        self.conn.commit()

    def delete_filter_events(self, hour_string, filter_string):
        if not self.hour_exists(hour_string):
            return
        self._load_hour_file(hour_string)

        # Fetch events for the specified station and time
        self.cursor.execute(f'''
            DELETE FROM {self.table_name}
            WHERE {filter_string}
        ''')
        self.conn.commit()

    def close_connections(self):
        for conn in self.file_conns.values():
            conn.close()
        # for memory_conn in self.memory_conns.values():
        #     memory_conn.close()
        # normaly write memory back into file, but for put we write directly on file
