#!/usr/bin/env python3
"""Builds ZT Phone's spam list (P24) for the daily "Spam list" workflow.

Usage: build_spam_list.py <out.txt> [--reported spam/reported.tsv]
                          [--state ftc-days.json.gz] [--days 30]
                          [--min-reports 3] [--max-requests 900]
                          [--max-minutes 20]
       build_spam_list.py --check-api

Sources, both public:
  * Complaints to the US National Do Not Call Registry, published by the
    FTC (public domain) through its API, api.ftc.gov/v0/dnc-complaints.
    A number is listed when at least --min-reports complaints in the last
    --days days name it. The FTC's website refuses downloads of its daily
    files from GitHub's servers, so the API is the way in. It needs a free
    api.data.gov key in the DATA_GOV_API_KEY environment variable.
  * spam/reported.tsv in this repository: numbers reported to ZT Phone and
    checked by hand (any country), one per line: +E.164, tab, note.

The API gives 50 complaints a request and limits requests by the hour, so
one run cannot read 30 days. --state names a file that keeps each day's
counts between runs (the workflow stores it on the "spam-list" release).
Each run reads the days it lacks, newest first, stops at --max-requests,
--max-minutes or the API's own limit, and carries on from there next time.
The file holds reported numbers and counts only, nothing about the people
who complained.

--check-api reads one page and says whether the API still answers the way
this script expects (for pull requests; works with the public DEMO_KEY).

The output format is what SpamList.kt reads:
  # ZT Phone spam list, format 1.
  # list-date: yyyy-mm-ddThh:mm   (UTC)
  +12025550123<TAB>reports
"""
import argparse
import datetime as dt
import gzip
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

HEADER = '# ZT Phone spam list, format 1.'
API_URL = 'https://api.ftc.gov/v0/dnc-complaints'
KEY_ENV = 'DATA_GOV_API_KEY'
KEY_HELP = ('Add the DATA_GOV_API_KEY secret (Settings > Secrets and variables > '
            'Actions): a free key from https://api.data.gov/signup/.')
PAGE = 50
STATE_FORMAT = 1
MAX_ENTRIES = 300_000
# Requests left in the API's hourly allowance at which a run stops, so a
# rerun the same hour still has a few.
RATE_RESERVE = 2


class Stop(Exception):
    """The API cannot be read further in this run; what was read is kept."""


class Unknown(Stop):
    """The API answered, but not in the form this script reads."""


class Fatal(Exception):
    """Nothing will work until someone fixes it (a missing or refused key)."""


def us_number(raw):
    digits = re.sub(r'\D', '', raw or '')
    if len(digits) == 11 and digits.startswith('1'):
        digits = digits[1:]
    # NANP: area code and exchange never start with 0 or 1.
    if len(digits) != 10 or digits[0] in '01' or digits[3] in '01':
        return None
    return '+1' + digits


class Api:
    """One page of complaints at a time from the FTC's API."""

    def __init__(self, key, url=API_URL, max_requests=900, pause=0.1,
                 retry_wait=5.0, sleep=time.sleep):
        self.key = key
        self.url = url
        self.left = max_requests
        self.pause = pause
        self.retry_wait = retry_wait
        self.sleep = sleep
        self.requests = 0
        self.rate_left = None

    def page(self, date, offset):
        """The complaints made on `date`, from row `offset` on.

        Returns (ids, numbers): the page's row ids, and the US numbers its
        rows complain about. Raises Stop when the run should end here.
        """
        if self.rate_left is not None and self.rate_left <= RATE_RESERVE:
            raise Stop('the API\'s hourly allowance is nearly used up')
        query = urllib.parse.urlencode({
            'created_date': f'"{date}"',
            'items_per_page': PAGE,
            'offset': offset,
            'sort_order': 'ASC',
        })
        # The key goes in a header, never the address, so it stays out of logs.
        req = urllib.request.Request(f'{self.url}?{query}', headers={
            'X-Api-Key': self.key,
            'Accept': 'application/json',
            'User-Agent': 'ZT-Phone-spam-list (+https://github.com/EdoSag/Zero-Trust-Phone)',
        })
        body = self._send(req)
        try:
            data = json.loads(body)['data']
            if not isinstance(data, list):
                raise TypeError('data is not a list')
            ids = []
            numbers = []
            for row in data:
                ids.append(str(row.get('id')))
                n = us_number(str(row['attributes'].get('company-phone-number') or ''))
                if n:
                    numbers.append(n)
        except (ValueError, KeyError, TypeError, AttributeError) as e:
            raise Unknown(f'the API answered in a form this script does not know ({e})')
        return ids, numbers

    def _send(self, req):
        last = None
        for attempt in range(3):
            if self.left <= 0:
                raise Stop('this run\'s request budget is used up')
            self.left -= 1
            self.requests += 1
            self.sleep(self.pause)
            try:
                with urllib.request.urlopen(req, timeout=60) as r:
                    left = r.headers.get('X-RateLimit-Remaining')
                    if left is not None and left.strip().isdigit():
                        self.rate_left = int(left)
                    return r.read(16 * 1024 * 1024)
            except urllib.error.HTTPError as e:
                if e.code == 429:
                    self.rate_left = 0
                    raise Stop('the API\'s hourly allowance is used up (HTTP 429)')
                if e.code in (401, 403):
                    raise Fatal(f'The FTC API refused the request (HTTP {e.code}'
                                f'{_error_code(e)}). {KEY_HELP}')
                last = f'HTTP {e.code}'
            except (urllib.error.URLError, OSError) as e:
                last = str(e)
            if attempt < 2:
                self.sleep(self.retry_wait * (attempt + 1))
        raise Stop(f'the API did not answer ({last})')


def _error_code(error):
    """api.data.gov names what is wrong, such as API_KEY_INVALID."""
    try:
        code = json.loads(error.read(4096))['error']['code']
        return f', {code}' if re.fullmatch(r'[A-Z_]{1,40}', str(code)) else ''
    except (ValueError, KeyError, TypeError, OSError):
        return ''


def load_state(path):
    """Each day's counts from earlier runs: {date: {offset, done, counts}},
    and for a day read in part, "last": the mark of its last page."""
    if not path or not os.path.exists(path):
        return {}
    try:
        opener = gzip.open if path.endswith('.gz') else open
        with opener(path, 'rt', encoding='utf-8') as f:
            raw = json.load(f)
        if raw.get('format') != STATE_FORMAT:
            raise ValueError('unknown format')
        days = {}
        for date, day in raw['days'].items():
            dt.date.fromisoformat(date)
            days[date] = {
                'offset': int(day['offset']),
                'done': bool(day['done']),
                'counts': {str(n): int(c) for n, c in day['counts'].items()},
            }
            if isinstance(day.get('last'), str):
                days[date]['last'] = day['last']
        return days
    except (OSError, ValueError, KeyError, TypeError, AttributeError, EOFError) as e:
        print(f'::warning::The saved days could not be read ({e}); starting again.')
        return {}


def save_state(path, days):
    if not path:
        return
    opener = gzip.open if path.endswith('.gz') else open
    tmp = path + '.tmp'
    with opener(tmp, 'wt', encoding='utf-8') as f:
        json.dump({'format': STATE_FORMAT, 'days': days}, f, sort_keys=True,
                  separators=(',', ':'))
    os.replace(tmp, path)


def page_mark(ids):
    """A short mark of a page's rows, to notice the same page coming twice."""
    return hashlib.sha256('\n'.join(ids).encode()).hexdigest()[:32]


def window(today, days):
    """The last `days` whole days before `today`, newest first."""
    return [(today - dt.timedelta(days=back)).isoformat() for back in range(1, days + 1)]


def update_days(state, api, today, days, deadline=None, clock=time.monotonic):
    """Reads the days the state lacks, newest first. Returns why it stopped,
    or None when every day is in."""
    wanted = window(today, days)
    for date in list(state):
        if date not in wanted:
            del state[date]
    for date in wanted:
        day = state.get(date)
        if day and day['done'] and day['offset'] > 0:
            continue
        # A day that had no rows is asked for again each run: the FTC adds
        # days late, and weekend complaints arrive with Monday's.
        if not day or day['done']:
            day = state[date] = {'offset': 0, 'done': False, 'counts': {}}
        try:
            while not day['done']:
                if deadline is not None and clock() >= deadline:
                    raise Stop('this run\'s time is used up')
                ids, numbers = api.page(date, day['offset'])
                # The last page's mark is kept with the day, so a page that
                # comes again is noticed in a later run too.
                if ids and page_mark(ids) == day.get('last'):
                    # Counting the same rows again would list numbers that
                    # too few people reported. Drop the day and say so.
                    del state[date]
                    raise Stop(f'the API gave the same page of {date} twice')
                for n in numbers:
                    day['counts'][n] = day['counts'].get(n, 0) + 1
                day['offset'] += len(ids)
                if len(ids) < PAGE:
                    day['done'] = True
                    day.pop('last', None)
                else:
                    day['last'] = page_mark(ids)
        except Stop as e:
            return str(e)
    return None


def reported(path):
    out = {}
    if not path or not os.path.exists(path):
        return out
    with open(path, encoding='utf-8') as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith('#'):
                continue
            number = line.split('\t')[0].strip()
            if re.fullmatch(r'\+[1-9]\d{6,14}', number):
                out[number] = max(out.get(number, 0), 1)
            else:
                print(f'  skipped "{number}": not +E.164', file=sys.stderr)
    return out


def build(state, today, days, min_reports, reported_numbers):
    """(listed numbers with counts, FTC days with complaints, newest such day)."""
    counts = {}
    with_rows = []
    for date in window(today, days):
        day = state.get(date)
        if not day or not day['counts']:
            continue
        with_rows.append(date)
        for n, c in day['counts'].items():
            counts[n] = counts.get(n, 0) + c
    listed = {n: c for n, c in counts.items() if c >= min_reports}
    for n, c in reported_numbers.items():
        listed[n] = max(listed.get(n, 0), c)
    return listed, len(with_rows), (with_rows[0] if with_rows else None)


def check_api(api, today):
    """Reads a page to see that the API still answers as this script expects."""
    try:
        for date in window(today, 6):
            ids, numbers = api.page(date, 0)
            if ids:
                if not numbers:
                    print(f'::error::The FTC API answered for {date} but none of its '
                          f'{len(ids)} rows held a US number: has its format changed?')
                    return 1
                print(f'The FTC API answers: {len(ids)} rows for {date}, '
                      f'{len(numbers)} with a US number.')
                return 0
        print('::warning::The FTC API answers but has no complaints for the last 6 days.')
        return 0
    except Unknown as e:
        print(f'::error::{str(e)[0].upper()}{str(e)[1:]}: has its format changed?')
        return 1
    except Stop as e:
        # The shared demo key allows few requests an hour: not the change's fault.
        print(f'::warning::Could not check the FTC API: {e}.')
        return 0


def main(argv=None, today=None):
    p = argparse.ArgumentParser()
    p.add_argument('out', nargs='?')
    p.add_argument('--reported', default='spam/reported.tsv')
    p.add_argument('--state')
    p.add_argument('--days', type=int, default=30)
    p.add_argument('--min-reports', type=int, default=3)
    p.add_argument('--max-requests', type=int, default=900)
    p.add_argument('--max-minutes', type=float, default=20)
    p.add_argument('--api-url', default=API_URL, help=argparse.SUPPRESS)
    p.add_argument('--check-api', action='store_true')
    a = p.parse_args(argv)
    today = today or dt.datetime.now(dt.timezone.utc).date()
    key = os.environ.get(KEY_ENV, '').strip()

    if a.check_api:
        try:
            return check_api(Api(key or 'DEMO_KEY', a.api_url, max_requests=6), today)
        except Fatal as e:
            print(f'::error::{e}')
            return 1
    if not a.out:
        p.error('the output file is missing')
    if not key:
        print(f'::error::{KEY_HELP}')
        return 1

    state = load_state(a.state)
    api = Api(key, a.api_url, max_requests=a.max_requests)
    try:
        stopped = update_days(state, api, today, a.days,
                              deadline=time.monotonic() + a.max_minutes * 60)
    except Fatal as e:
        print(f'::error::{e}')
        return 1
    finally:
        save_state(a.state, state)
    whole = sum(1 for d in window(today, a.days) if state.get(d, {}).get('done'))
    print(f'{api.requests} requests; {whole} of {a.days} days read in full.')
    if stopped:
        print(f'Stopped early: {stopped}. The next run carries on from here.')

    listed, ftc_days, newest = build(state, today, a.days, a.min_reports, reported(a.reported))
    if not listed:
        why = f' (stopped early: {stopped})' if stopped else ''
        print(f'::error::No numbers: nothing came from the FTC API{why} and '
              'spam/reported.tsv is empty.')
        return 1
    if ftc_days == 0:
        print('::warning::No FTC complaints in the list; it has only spam/reported.tsv.')
    elif (today - dt.date.fromisoformat(newest)).days > 7:
        print(f'::warning::The newest FTC complaints are from {newest}: '
              'the API has not added a day for over a week.')
    top = sorted(listed.items(), key=lambda kv: (-kv[1], kv[0]))[:MAX_ENTRIES]
    now = dt.datetime.now(dt.timezone.utc).strftime('%Y-%m-%dT%H:%M')
    with open(a.out, 'w', encoding='utf-8', newline='\n') as f:
        f.write(HEADER + '\n')
        f.write(f'# list-date: {now}\n')
        f.write(f'# sources: FTC Do Not Call complaints ({ftc_days} days, '
                f'{a.min_reports}+ reports), spam/reported.tsv\n')
        for n, c in sorted(top):
            f.write(f'{n}\t{c}\n')
    print(f'{len(top)} numbers from {ftc_days} FTC days')
    return 0


if __name__ == '__main__':
    sys.exit(main())
