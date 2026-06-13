from datetime import datetime, timedelta
import pytz


def string_to_date(date_string):
    """
    :param date_string: a string formatted 'yyMMddHHmm' or 'yyMMddHH', representing german time
    :return: datetime without timezone
    """

    # Check if the input string has the expected length
    if not (len(date_string) == 10 or len(date_string) == 8):
        raise ValueError(f"Invalid date string length. Expected format: 'yyMMddHHmm' or 'yyMMddHH'. Got: {date_string}")

    # Extract components from the string
    year = int('20' + date_string[:2])
    month = int(date_string[2:4])
    day = int(date_string[4:6])
    hour = int(date_string[6:8])
    if len(date_string) == 10:
        minute = int(date_string[8:])
    else:
        minute = 0

    # Create and return a datetime object
    return datetime(year, month, day, hour, minute)


def date_to_string(input_date):
    # Extract components from the datetime object
    year = input_date.year % 100  # Taking the last two digits of the year
    month = input_date.month
    day = input_date.day
    hour = input_date.hour
    minute = input_date.minute

    # Format components into a string
    formatted_string = "{:02d}{:02d}{:02d}{:02d}{:02d}".format(year, month, day, hour, minute)

    return formatted_string


def get_current_time():
    """
    gets time for germany, because deutsche bahn is located in germany
    """

    germany_timezone = pytz.timezone('Europe/Berlin')  # Define the time zone for Germany
    now_germany = datetime.now(tz=germany_timezone)  # Convert UTC time to Germany time zone
    now = now_germany.replace(tzinfo=None)

    return now


def min_requestable_time():
    now_hour_time = get_current_time().replace(minute=0, second=0, microsecond=0)
    return now_hour_time - timedelta(hours=13)


def max_requestable_time():
    now_hour_time = get_current_time().replace(minute=0, second=0, microsecond=0)
    return now_hour_time + timedelta(hours=17)


def get_full_hour_times(time_from: datetime, time_to: datetime):
    result = []

    # Adjust time_from to the prev full hour
    time_from = time_from.replace(minute=0, second=0, microsecond=0)

    while time_from < time_to:
        result.append(time_from)
        time_from += timedelta(hours=1)

    return result


def seconds_to_time_string(seconds):
    hours, remainder = divmod(int(seconds), 3600)
    minutes, seconds = divmod(remainder, 60)

    return f"{hours:02}:{minutes:02}:{seconds:02}"
