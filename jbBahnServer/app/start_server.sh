#!/usr/bin/env bash

# go to bash script location
parent_path=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)

cd "$parent_path"

#cd "app"

# set environment for scripts
#export PYTHONPATH="${PYTHONPATH}:${parent_path}"

# Check if station_info.json exists
if [ ! -f "data/processed/station_info.json" ]; then
    echo "File data/processed/station_info.json not found. Starting static_files_generator.py..."
    python3 static_files_generator.py &
    pid3=$!
    wait $pid3
    echo "static_files_generator.py completed. Proceeding to start other scripts."
fi

terminate() {
    echo "Received termination signal. Stopping scripts..."
    
    # Send SIGTERM to both Python scripts
    kill -s SIGTERM $pid1
    kill -s SIGTERM $pid2

    # Wait for both Python scripts to exit
    wait $pid1
    wait $pid2

    echo "Scripts stopped. Exiting."
    exit 0
}

# Trap the SIGTERM signal
trap terminate TERM

# Start the first Python script in the background and save its PID
python3 background_downloader.py &
pid1=$!

# Start the second Python script in the background and save its PID
python3 path_finder_server.py &
pid2=$!

# Wait for the termination signal
wait $pid1
wait $pid2