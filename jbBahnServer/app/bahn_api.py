import time
import requests

from passwords import CLIENT_ID, API_KEY


def logerror(msg):
    print(f"+++ ERROR: {msg} +++")


class BahnAPI:

    def __init__(self, client_id=CLIENT_ID, api_key=API_KEY, timeout=30, retries=10, retry_interval=30, logerror_func=logerror):
        self.client_id = client_id
        self.api_key = api_key
        self.timeout = timeout
        self.retries = retries
        self.retry_interval = retry_interval
        self.logerror = logerror_func
        self.headers = {
            "DB-Client-Id": self.client_id,
            "DB-Api-Key": self.api_key
        }

    def print_error_code(self, status_code, header, content):
        if status_code != 200:
            status_code_string = ""
            if status_code == 400:
                status_code_string = "Bad Request"
            elif status_code == 404:
                status_code_string = "Not Found"
            elif status_code == 410:
                status_code_string = "Gone"
            elif status_code == 401:
                status_code_string = "Unauthorized"
            elif status_code == 406:
                status_code_string = "Not Acceptable"
            elif status_code == 503:
                status_code_string = "Service Unavailable"
            if status_code_string != "":
                status_code_string = " " + status_code_string
            self.logerror(f"BahnAPI status_code: {status_code} {status_code_string}\n"
                          f"header: {header}\n"
                          f"content: {content}")

    def do_request(self, url):
        """
        returns (response: string, status: int)
        """
        exception = None
        for i in range(self.retries + 1):
            try:
                response = requests.get(url, headers=self.headers, timeout=self.timeout)
                self.print_error_code(response.status_code, response.headers, response.text)
                return response.text, response.status_code
            except Exception as e:
                # e.g. lost connection, no response
                exception = e
                self.logerror(f"retrying: {e} {url}")
            if i != 0:  # first retry should be instant as it probably already waited long for timeout
                time.sleep(self.retry_interval)
        raise exception

    def request_timetables_fchg(self, eva):
        """
        returns all changes to station from now on until ndefinitely into the future
        eva: EVA_NR, e.g. 8011306
        """
        url = f"https://apis.deutschebahn.com/db-api-marketplace/apis/timetables/v1/fchg/{eva}"
        return self.do_request(url)

    def request_timetables_plan(self, eva, date, hour):
        """
        returns all stops for all trips that arrive or depart within the given hour
            data is static meaning it does not change between requests
            (unofficial) data is available for the past 13 hours and the coming 18 hours (32 in total)
        eva: EVA_NR, e.g. 8011306
        date: YYMMDD, e.g. 240112
        hour: HH, e.g. 12
        """
        url = f"https://apis.deutschebahn.com/db-api-marketplace/apis/timetables/v1/plan/{eva}/{date}/{hour}"
        return self.do_request(url)

    def request_timetables_rchg(self, eva):
        """
        returns all changes that became known within the last 2 minutes
        eva: EVA_NR, e.g. 8011306
        """
        url = f"https://apis.deutschebahn.com/db-api-marketplace/apis/timetables/v1/rchg/{eva}"
        return self.do_request(url)

    def request_timetables_station(self, station_string):
        """
        returns information about the station
        station_string: can be a station name (prefix), eva number, ds100/rl100 code, wildcard (*); doesn't seem to work with umlauten in station name (prefix)
        (unofficial) works with umlauten, does not work with spaces, how regex?
        * returns all
        """
        url = f"https://apis.deutschebahn.com/db-api-marketplace/apis/timetables/v1/station/{station_string}"
        return self.do_request(url)

    def request_stada_station(self, searchstring=None, offset=None, limit=None, category=None, federalstate=None, eva=None, ril=None, logicaloperator=None):
        """
        returns information about the station including coordinates and possibly multiple eva_nr
        """
        parameters = {
            'offset': offset,
            'limit': limit,
            'searchstring': searchstring,
            'category': category,
            'federalstate': federalstate,
            'eva': eva,
            'ril': ril,
            'logicaloperator': logicaloperator
        }

        # Remove None values and build the parameter string
        parameter_string = "&".join(f"{key}={value}" for key, value in parameters.items() if value is not None)

        # Construct the final URL
        url = f"https://apis.deutschebahn.com/db-api-marketplace/apis/station-data/v2/stations?{parameter_string}"
        return self.do_request(url)
