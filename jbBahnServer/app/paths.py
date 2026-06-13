from os.path import join as join_path
import os


dir_name_data = "data"
dir_name_logs = "logs"
dir_name_downloads = "downloads"
dir_name_processed = "processed"
dir_name_station_events_old = "station_events_old"
dir_name_station_events_combined = "station_events_combined"
dir_name_station_events = "station_events"
dir_name_station_events_backup = "station_events_backup"

file_name_stations_stada = "stations_stada.json"
file_name_stations_timetables = "stations_timetables.xml"
file_name_stations_haltestellen = "stations_haltestellen.csv"
file_name_station_info = "station_info.json"
# file_name_station_events = "station_events.json"
# file_name_station_events_db = "station_events.db"
file_name_last_download_time = "last_download_time.txt"

dir_path_data = join_path(os.path.dirname(__file__), dir_name_data)
file_path_stations_stada = join_path(dir_path_data, dir_name_downloads, file_name_stations_stada)
file_path_stations_timetables = join_path(dir_path_data, dir_name_downloads, file_name_stations_timetables)
file_path_stations_haltestellen = join_path(dir_path_data, dir_name_downloads, file_name_stations_haltestellen)
file_path_station_info = join_path(dir_path_data, dir_name_processed, file_name_station_info)
# file_path_station_events = join_path(dir_path_data, dir_name_processed, file_name_station_events)
# file_path_station_events_db = join_path(dir_path_data, dir_name_processed, file_name_station_events_db)
file_path_last_download_time = join_path(dir_path_data, dir_name_processed, file_name_last_download_time)
dir_path_station_events_old = join_path(dir_path_data, dir_name_processed, dir_name_station_events_old)
dir_path_station_events_combined = join_path(dir_path_data, dir_name_processed, dir_name_station_events_combined)
dir_path_station_events = join_path(dir_path_data, dir_name_processed, dir_name_station_events)
dir_path_station_events_backup = join_path(dir_path_data, dir_name_processed, dir_name_station_events_backup)
dir_path_logs = join_path(dir_path_data, dir_name_logs)
