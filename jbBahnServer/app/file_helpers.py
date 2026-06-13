import os
import json


def create_dir(file_path):
    # Extract the directory path from the file path
    directory = os.path.dirname(file_path)

    # Check if the directory exists, and create it if it doesn't
    if not os.path.exists(directory):
        os.makedirs(directory)


def write_json(file_path, output_dict):
    create_dir(file_path)
    with open(file_path, 'w', encoding='utf-8') as json_file:
        json.dump(output_dict, json_file, ensure_ascii=False, indent=2)


def write_string(file_path, output_string):
    create_dir(file_path)
    with open(file_path, 'w') as file:
        file.write(output_string)


def read_string(file_path):
    try:
        with open(file_path, 'r') as file:
            return file.read()
    except FileNotFoundError:
        return None


def write_bytes(file_path, output_bytes):
    create_dir(file_path)
    with open(file_path, 'wb') as file:
        file.write(output_bytes)


def read_json(file_path):
    with open(file_path, 'r') as file:
        json_data = json.load(file)
    return json_data
