import threading
from datetime import timedelta
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import logging
from os.path import join as join_path
import sys
import signal

from path_finder import PathFinder
from time_helpers import string_to_date
from station_info import StationInfo
from paths import dir_path_logs
from file_helpers import create_dir


# Configure logging
log_path = join_path(dir_path_logs, 'path_finder_server.log')
create_dir(log_path)
logging.basicConfig(filename=log_path, level=logging.INFO,
                    format='%(asctime)s - %(levelname)s - %(message)s')


class PathFinderServer:

    class CustomRequestHandler(BaseHTTPRequestHandler):
        is_complete = []
        found = {}
        parts = {}
        station_info = StationInfo()
        cache_limit = 100

        def log_message(self, format, *args):
            message = format % args
            log_entry = "%s - - [%s] %s" % (
                self.address_string(),
                self.log_date_time_string(),
                message.translate(self._control_char_table)
            )
            logging.info(log_entry)

        def respond(self, status_code, content=None):
            self.send_response(status_code)
            if type(content) == str:
                self.send_header('Content-type', 'text/plain')
                response_body = content
            elif type(content) == dict:
                self.send_header('Content-type', 'application/json')
                response_body = json.dumps(content)
            else:
                response_body = ""
            self.end_headers()
            self.wfile.write(response_body.encode('utf-8'))

        def handle_request(self, request_string):
            # request A: start_station/start_time/max_nodes/max_trip_time(minutes)/end_station/
            # request B: start_station/start_time
            # request C: start_station/start_time///end_station

            # parse request
            request_string = request_string.strip('/')
            request_parts = request_string.split('/')

            try:
                if len(request_parts) == 2 and request_parts[1] == 'station_info':
                    self.station_info = StationInfo()
                    self.respond(200, self.station_info.station_info)
                    return
                if len(request_parts) < 4:
                    raise ValueError("too few arguments")
                request_id = request_string.split('/', 2)[2]  # remove mode
                client_id = request_parts[0]
                mode = request_parts[1]
                if not (mode == 'full' or mode == 'part'):
                    raise ValueError("mode must be 'full' or 'part'")
                start_station = request_parts[2]
                start_time = string_to_date(request_parts[3])
                max_nodes = int(request_parts[4]) if len(request_parts) > 4 and request_parts[4] != '' else None
                max_trip_time = timedelta(minutes=int(request_parts[5])) if len(request_parts) > 5 and request_parts[5] != '' else None
                end_station = request_parts[6] if len(request_parts) > 6 and request_parts[6] != '' else None
                transition_time = timedelta(minutes=int(request_parts[7])) if len(request_parts) > 7 and request_parts[7] != '' else None
                wait_time = timedelta(minutes=int(request_parts[8])) if len(request_parts) > 8 and request_parts[8] != '' else None
                filter_string = request_parts[9] if len(request_parts) > 9 and request_parts[9] != '' else None
                if filter_string is None:
                    train_types_exclude = None
                    train_types = None
                else:
                    if filter_string[0] == '+':
                        train_types_exclude = False
                    elif filter_string[0] == '-':
                        train_types_exclude = True
                    else:
                        raise ValueError(f"train_type_filter must start with '+' or '-'")
                    train_types = filter_string[1:].split('&')
                if start_station not in self.station_info.station_info.keys():
                    raise ValueError(f"start station {start_station} not in database")
                if end_station is not None and end_station not in self.station_info.station_info.keys():
                    raise ValueError(f"end station {end_station} not in database")
            except ValueError as e:
                logging.error(f"request failed: {e}")
                self.respond(400, f"{e}")
                return

            if request_id in self.is_complete:  # complete
                if mode == 'full':
                    self.respond(200, self.found[request_id])
                else:  # 'part'
                    if request_id in self.parts and client_id in self.parts[request_id].keys():  # this client already requested before
                        self.respond(200, self.parts[request_id][client_id])
                        if len(self.parts[request_id]) == 1:  # only this client interested in request
                            self.parts.pop(request_id)  # delete request in parts because complete
                        else:  # other clients still interested in request
                            self.parts[request_id].pop(client_id)  # remove client from request because complete
                    else:  # client has not requested before
                        self.respond(200, self.found[request_id])  # in this case identical to 'full'

            elif request_id in self.found.keys():  # started
                if mode == 'full':
                    self.respond(503)
                else:  # 'part'
                    if client_id in self.parts[request_id].keys():  # this client already requested before
                        self.respond(206, self.parts[request_id][client_id])
                    else:  # client has not requested before
                        self.respond(206, self.found[request_id])
                    self.parts[request_id][client_id] = {}  # reset part

            else:  # not started yet
                # delete old cache (limit memory usage)
                while len(self.is_complete) >= self.cache_limit:
                    to_be_deleted = self.is_complete.pop(0)
                    if to_be_deleted in self.found.keys():
                        self.found.pop(to_be_deleted)
                    if to_be_deleted in self.parts.keys():
                        self.parts.pop(to_be_deleted)
                if mode == 'full':
                    self.respond(503)
                    self.parts[request_id] = {}
                else:  # part
                    self.respond(206, {})
                    self.parts[request_id] = {client_id: {}}
                self.found[request_id] = {}

                # start search
                path_finder = PathFinder(transition_time=transition_time, wait_time=wait_time, station_info=self.station_info)

                def found_node_func(parent, event):
                    self.found[request_id][parent] = event
                    for client_id_i in self.parts[request_id].keys():
                        self.parts[request_id][client_id_i][parent] = event

                def thread_func():
                    path_finder.dijkstra(start_station, start_time, max_nodes, max_trip_time, end_station,
                                         train_types, train_types_exclude, found_node_func)
                    self.is_complete.append(request_id)

                threading.Thread(target=thread_func).start()

        def do_GET(self):
            request_string = self.path
            self.handle_request(request_string)

    def run(self, port=8000):
        server_address = ('', port)
        httpd = HTTPServer(server_address, self.CustomRequestHandler)
        print(f'Starting path_finder_server on port {port}')
        logging.info(f'Starting path_finder_server on port {port}')
        httpd.serve_forever()


def signal_handler(signum, frame):
    print(f"Received signal {signum}. Terminating gracefully.")
    # Additional cleanup or termination logic can be added here
    sys.exit(0)


def main():
    # Register the signal handler for SIGTERM
    signal.signal(signal.SIGTERM, signal_handler)
    path_finder_server = PathFinderServer()
    path_finder_server.run()
    # for i in range(10):
    #     path_finder_server.got_request("/part/8098160/2401290800/100/", "me1")
    #     time.sleep(.05)
    #     path_finder_server.got_request("/full/8098160/2401290900/100/", "me1")
    #     time.sleep(.05)
    # path_finder_server.got_request("/full/8098160/2401290800/100/", "me2")
    # path_finder_server.got_request("/part/8098160/2401290800/100/", "me3")


if __name__ == '__main__':
    main()
