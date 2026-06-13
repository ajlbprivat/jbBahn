import xml.etree.ElementTree as ElementTree
import csv
import requests

from file_helpers import write_json, write_string, write_bytes
from paths import file_path_stations_stada, file_path_stations_timetables, file_path_stations_haltestellen, file_path_station_info


def download_stations_haltestellen():
    url = "https://download-data.deutschebahn.com/static/datasets/haltestellen/D_Bahnhof_2020_alle.CSV"
    response = requests.get(url)
    if response.status_code != 200:
        raise Exception(f"Request failed {response.status_code}")
    write_bytes(file_path_stations_haltestellen, response.content)


def download_stations_timetables(bahn_api):
    response, status_code = bahn_api.request_timetables_station("*")
    if status_code != 200:
        raise Exception(f"Request failed {status_code}")
    write_string(file_path_stations_timetables, response)


def download_stations_stada(bahn_api):  # not used
    response, status_code = bahn_api.request_stada_station(searchstring="*")
    if status_code != 200:
        raise Exception(f"Request failed {status_code}")
    write_string(file_path_stations_stada, response)


# def connect(output_dict, eva_code):
#     meta_values = output_dict[eva_code]['meta']
#     for meta_value in meta_values:
#         if eva_code not in output_dict[meta_value]['meta']:  # B war nicht mit A verbunden
#             # alles von A in B.meta schreiben
#             output_dict[meta_value]['meta'].append(eva_code)
#             for meta_value2 in meta_values:
#                 if meta_value2 != meta_value and meta_value2 not in output_dict[meta_value]['meta']:
#                     output_dict[meta_value]['meta'].append(meta_value2)
#
#             connect(output_dict, meta_value)


def get_all_meta_values(output_dict, eva_code, connected_list):
    connected_list.append(eva_code)
    meta_values = output_dict[eva_code]['meta']
    for meta_value in meta_values:
        if meta_value not in connected_list:
            if meta_value in output_dict.keys():
                get_all_meta_values(output_dict, meta_value, connected_list)
            else:
                print(f"did not find {meta_value}")


def generate_station_info():

    output_dict = {}

    # xml, timetables
    tree = ElementTree.parse(file_path_stations_timetables)
    stations_timetables = tree.getroot()

    # convert xml to dict
    for station_timetables in stations_timetables.findall('station'):
        eva_code = station_timetables.get('eva')
        name = station_timetables.get('name')

        if station_timetables.get('meta') is not None:
            meta_values = station_timetables.get('meta').split('|')
        else:
            meta_values = []

        output_dict[eva_code] = {'name': name, 'meta': meta_values, 'parent': None, 'coords': []}

    # sort output_dict by eva_code
    # output_dict = dict(sorted(output_dict.items()))

    # csv, haltestellen, add coords
    with open(file_path_stations_haltestellen, 'r', encoding='utf-8') as csv_file:
        stations_haltestellen = csv.DictReader(csv_file, delimiter=';')

        for station_haltestellen in stations_haltestellen:
            eva_code = station_haltestellen['EVA_NR']
            if eva_code in output_dict.keys():
                output_dict[eva_code]['coords'] = [station_haltestellen['Breite'].replace(',', '.'), station_haltestellen['Laenge'].replace(',', '.')]

    # connect meta values
    for eva_code in output_dict.keys():
        meta_list = []
        get_all_meta_values(output_dict, eva_code, meta_list)
        # meta_list = sorted(meta_list)
        for meta_value in meta_list:
            output_dict[meta_value]['meta'] = meta_list.copy()

    # make parent
    for station in output_dict.values():
        if station['parent'] is None:  # noch keiner der Gruppe angetroffen, kein parent bestimmt
            # select parent
            parent = None
            parent_len = None
            coords = []
            for meta_value in station['meta']:
                current_len = len(output_dict[meta_value]['name'])
                if parent_len is None or current_len < parent_len:  # find the shortest name
                    parent_len = current_len
                    parent = meta_value
                if not coords:  # only overright coords if saved coords empty
                    coords = output_dict[meta_value]['coords']

            # set coords if parent has none
            if not output_dict[parent]['coords']:
                output_dict[parent]['coords'] = coords

            # set all meta to this parent
            for meta_value in station['meta']:
                output_dict[meta_value]['parent'] = parent

    write_json(file_path_station_info, output_dict)


def make_new_station_info(bahn_api):
    print("+++ generating station info +++")
    download_stations_haltestellen()
    print("+++ done haltestellen +++")
    download_stations_timetables(bahn_api)
    print("+++ done timetables +++")
    generate_station_info()
    print("+++ done generating station info +++")


def update_station_info(bahn_api):
    print("+++ updating station info +++")
    download_stations_timetables(bahn_api)
    print("+++ done timetables +++")
    generate_station_info()
    print("+++ done updating station info +++")


def main():
    from bahn_api import BahnAPI
    bahn_api = BahnAPI()
    update_station_info(bahn_api)


if __name__ == '__main__':
    main()
