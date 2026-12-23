#!/usr/bin/env python3
"""Tests for build_spam_list.py against a stand-in for the FTC's API.

Run: python3 -I tool/test_build_spam_list.py
"""
import contextlib
import datetime as dt
import http.server
import importlib.util
import io
import json
import os
import tempfile
import threading
import unittest
import urllib.parse

_HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location(
    'build_spam_list', os.path.join(_HERE, 'build_spam_list.py'))
bsl = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(bsl)

TODAY = dt.date(2026, 12, 23)


class FakeFtc(http.server.ThreadingHTTPServer):
    """Answers like api.ftc.gov/v0/dnc-complaints, from `days`."""

    def __init__(self):
        super().__init__(('127.0.0.1', 0), _Handler)
        self.days = {}          # date -> list of company phone numbers
        self.key = 'good-key'
        self.rate_left = None   # when set, counts down; 429 once it is 0
        self.fail = 0           # answer this many requests with HTTP 500
        self.stuck = False      # ignore the offset, like a broken API
        self.shape = None       # answer with this instead of the usual JSON
        self.requests = []
        threading.Thread(target=self.serve_forever, daemon=True).start()

    @property
    def url(self):
        return f'http://127.0.0.1:{self.server_address[1]}/v0/dnc-complaints'


class _Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def _send(self, code, payload, headers=()):
        body = json.dumps(payload).encode()
        self.send_response(code)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        for name, value in headers:
            self.send_header(name, value)
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        s = self.server
        q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        s.requests.append(q)
        if 'api_key' in q:
            return self._send(400, {'error': 'the key must not be in the address'})
        if self.headers.get('X-Api-Key') != s.key:
            return self._send(403, {'error': {'code': 'API_KEY_INVALID'}})
        if s.fail:
            s.fail -= 1
            return self._send(500, {'error': 'try later'})
        headers = []
        if s.rate_left is not None:
            if s.rate_left <= 0:
                return self._send(429, {'error': {'code': 'OVER_RATE_LIMIT'}})
            s.rate_left -= 1
            headers.append(('X-Ratelimit-Remaining', str(s.rate_left)))
        if s.shape is not None:
            return self._send(200, s.shape, headers)
        date = q['created_date'][0].strip('"')
        offset = 0 if s.stuck else int(q['offset'][0])
        size = int(q['items_per_page'][0])
        rows = s.days.get(date, [])
        page = [
            {'type': 'dnc_complaint', 'id': f'{date}-{offset + i}',
             'attributes': {'company-phone-number': number,
                            'created-date': f'{date} 10:00:00',
                            'consumer-city': 'Nowhere'}}
            for i, number in enumerate(rows[offset:offset + size])
        ]
        # The real API's "record-total" holds a record, not a count.
        self._send(200, {'data': page, 'meta': {'records-this-page': len(page),
                                                'record-total': {'_id': 'x'}}},
                   headers)


def api(server, **kw):
    kw.setdefault('pause', 0)
    kw.setdefault('retry_wait', 0)
    kw.setdefault('sleep', lambda s: None)
    return bsl.Api(kw.pop('key', 'good-key'), server.url, **kw)


class Numbers(unittest.TestCase):
    def test_us_numbers_only(self):
        self.assertEqual(bsl.us_number('2025550123'), '+12025550123')
        self.assertEqual(bsl.us_number('1 (202) 555-0123'), '+12025550123')
        for junk in ('', None, '06/10/2026', '20261235', '1025550123',
                     '2021550123', '44207946000'):
            self.assertIsNone(bsl.us_number(junk), junk)


class Reading(unittest.TestCase):
    def setUp(self):
        self.server = FakeFtc()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)

    def test_reads_every_page_of_a_day(self):
        self.server.days['2026-12-22'] = ['2025550123'] * 120 + ['junk'] * 5
        state = {}
        why = bsl.update_days(state, api(self.server), TODAY, 1)
        self.assertIsNone(why)
        day = state['2026-12-22']
        self.assertEqual((day['offset'], day['done']), (125, True))
        self.assertEqual(day['counts'], {'+12025550123': 120})
        self.assertEqual([q['offset'][0] for q in self.server.requests], ['0', '50', '100'])
        self.assertEqual(self.server.requests[0]['sort_order'], ['ASC'])

    def test_a_day_of_exactly_one_page_ends_on_the_empty_page(self):
        self.server.days['2026-12-22'] = ['2025550123'] * 50
        state = {}
        self.assertIsNone(bsl.update_days(state, api(self.server), TODAY, 1))
        self.assertEqual(state['2026-12-22']['offset'], 50)
        self.assertEqual(len(self.server.requests), 2)

    def test_budget_stops_the_run_and_the_next_carries_on(self):
        self.server.days['2026-12-22'] = ['2025550123'] * 60
        self.server.days['2026-12-21'] = ['2025550199'] * 130
        state = {}
        why = bsl.update_days(state, api(self.server, max_requests=3), TODAY, 2)
        self.assertIn('budget', why)
        self.assertTrue(state['2026-12-22']['done'])
        self.assertEqual((state['2026-12-21']['offset'], state['2026-12-21']['done']),
                         (50, False))
        self.server.requests.clear()
        self.assertIsNone(bsl.update_days(state, api(self.server), TODAY, 2))
        self.assertEqual(state['2026-12-21']['counts'], {'+12025550199': 130})
        # Only the unfinished day was asked for, from where it stopped.
        self.assertEqual([(q['created_date'][0], q['offset'][0]) for q in self.server.requests],
                         [('"2026-12-21"', '50'), ('"2026-12-21"', '100')])

    def test_stops_before_the_hourly_allowance_runs_out(self):
        self.server.days['2026-12-22'] = ['2025550123'] * 500
        self.server.rate_left = 5
        state = {}
        why = bsl.update_days(state, api(self.server), TODAY, 1)
        self.assertIn('allowance', why)
        self.assertEqual(self.server.rate_left, bsl.RATE_RESERVE)
        self.assertEqual(state['2026-12-22']['offset'], 150)

    def test_a_429_keeps_what_was_read(self):
        self.server.days['2026-12-22'] = ['2025550123'] * 500
        self.server.rate_left = 0
        state = {}
        why = bsl.update_days(state, api(self.server), TODAY, 1)
        self.assertIn('429', why)
        self.assertEqual(state['2026-12-22']['offset'], 0)

    def test_a_refused_key_is_an_error_that_names_the_secret(self):
        with self.assertRaises(bsl.Fatal) as e:
            bsl.update_days({}, api(self.server, key='wrong'), TODAY, 1)
        self.assertIn('DATA_GOV_API_KEY', str(e.exception))
        self.assertIn('API_KEY_INVALID', str(e.exception))

    def test_retries_when_the_api_hiccups(self):
        self.server.days['2026-12-22'] = ['2025550123'] * 3
        self.server.fail = 2
        state = {}
        self.assertIsNone(bsl.update_days(state, api(self.server), TODAY, 1))
        self.assertEqual(state['2026-12-22']['counts'], {'+12025550123': 3})

    def test_gives_up_on_an_api_that_stays_down(self):
        self.server.fail = 99
        why = bsl.update_days({}, api(self.server), TODAY, 1)
        self.assertIn('HTTP 500', why)

    def test_a_repeated_page_is_never_counted_twice(self):
        self.server.days['2026-12-22'] = ['2025550123'] * 50
        self.server.stuck = True
        state = {}
        why = bsl.update_days(state, api(self.server), TODAY, 1)
        self.assertIn('same page', why)
        self.assertNotIn('2026-12-22', state)

    def test_a_repeated_page_is_noticed_in_a_later_run_too(self):
        # One request a run: each run stops between pages, then the API
        # starts ignoring the offset.
        self.server.days['2026-12-22'] = ['2025550123'] * 120
        state = {}
        why = bsl.update_days(state, api(self.server, max_requests=1), TODAY, 1)
        self.assertIn('budget', why)
        self.assertEqual(state['2026-12-22']['counts'], {'+12025550123': 50})
        # The mark of the last page survives being saved and loaded.
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, 'state.json.gz')
            bsl.save_state(path, state)
            state = bsl.load_state(path)
        self.server.stuck = True
        why = bsl.update_days(state, api(self.server, max_requests=1), TODAY, 1)
        self.assertIn('same page', why)
        self.assertNotIn('2026-12-22', state)

    def test_a_finished_day_keeps_no_page_mark(self):
        self.server.days['2026-12-22'] = ['2025550123'] * 60
        state = {}
        self.assertIsNone(bsl.update_days(state, api(self.server), TODAY, 1))
        self.assertNotIn('last', state['2026-12-22'])

    def test_empty_days_are_asked_again_and_old_days_dropped(self):
        state = {
            '2026-11-01': {'offset': 9, 'done': True, 'counts': {'+12025550123': 9}},
            '2026-12-22': {'offset': 0, 'done': True, 'counts': {}},
            '2026-12-21': {'offset': 4, 'done': True, 'counts': {'+12025550123': 4}},
        }
        self.server.days['2026-12-22'] = ['2025550123'] * 2
        self.assertIsNone(bsl.update_days(state, api(self.server), TODAY, 2))
        self.assertNotIn('2026-11-01', state)
        self.assertEqual(state['2026-12-22']['counts'], {'+12025550123': 2})
        self.assertEqual([q['created_date'][0] for q in self.server.requests], ['"2026-12-22"'])

    def test_time_limit(self):
        self.server.days['2026-12-22'] = ['2025550123'] * 500
        ticks = iter(range(100))
        why = bsl.update_days({}, api(self.server), TODAY, 1, deadline=2,
                              clock=lambda: next(ticks))
        self.assertIn('time', why)
        self.assertEqual(len(self.server.requests), 2)


class WholeRun(unittest.TestCase):
    def setUp(self):
        self.server = FakeFtc()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.out = os.path.join(self.dir.name, 'spam-list.txt')
        self.state = os.path.join(self.dir.name, 'ftc-days.json.gz')
        self.reported = os.path.join(self.dir.name, 'reported.tsv')
        with open(self.reported, 'w', encoding='utf-8') as f:
            f.write('# notes\n+972501234567\tchecked by hand\nnot-a-number\tx\n')
        old = os.environ.get(bsl.KEY_ENV)
        self.addCleanup(lambda: os.environ.__setitem__(bsl.KEY_ENV, old) if old is not None
                        else os.environ.pop(bsl.KEY_ENV, None))
        os.environ[bsl.KEY_ENV] = 'good-key'

    def run_main(self, *extra):
        log = io.StringIO()
        with contextlib.redirect_stdout(log), contextlib.redirect_stderr(io.StringIO()):
            code = bsl.main([self.out, '--reported', self.reported, '--state', self.state,
                             '--api-url', self.server.url, '--days', '3', *extra],
                            today=TODAY)
        return code, log.getvalue()

    def test_list_counts_reports_across_days_and_keeps_the_state(self):
        self.server.days['2026-12-22'] = ['2025550123', '2025550123', '3035550111']
        self.server.days['2026-12-21'] = ['2025550123', '3035550111']
        code, log = self.run_main()
        self.assertEqual(code, 0, log)
        with open(self.out, encoding='utf-8') as f:
            lines = f.read().split('\n')
        self.assertEqual(lines[0], bsl.HEADER)
        self.assertRegex(lines[1], r'^# list-date: \d{4}-\d\d-\d\dT\d\d:\d\d$')
        self.assertEqual(lines[2], '# sources: FTC Do Not Call complaints (2 days, '
                                   '3+ reports), spam/reported.tsv')
        # 3 reports lists a number, 2 do not; the hand-checked one is always in.
        self.assertEqual(lines[3:], ['+12025550123\t3', '+972501234567\t1', ''])
        # A second run asks only for the day that had nothing.
        self.server.requests.clear()
        code, log = self.run_main()
        self.assertEqual(code, 0, log)
        self.assertEqual([q['created_date'][0] for q in self.server.requests], ['"2026-12-20"'])
        self.assertTrue(all('X-Api-Key' not in q and 'api_key' not in q
                            for q in self.server.requests))

    def test_no_key_says_which_secret_to_add(self):
        os.environ.pop(bsl.KEY_ENV)
        code, log = self.run_main()
        self.assertEqual(code, 1)
        self.assertIn('::error::Add the DATA_GOV_API_KEY secret', log)
        self.assertFalse(self.server.requests)
        self.assertFalse(os.path.exists(self.out))

    def test_refused_key_fails_and_writes_no_list(self):
        os.environ[bsl.KEY_ENV] = 'wrong'
        code, log = self.run_main()
        self.assertEqual(code, 1)
        self.assertIn('::error::The FTC API refused', log)
        self.assertFalse(os.path.exists(self.out))

    def test_nothing_at_all_is_an_error(self):
        with open(self.reported, 'w', encoding='utf-8') as f:
            f.write('# empty\n')
        code, log = self.run_main()
        self.assertEqual(code, 1)
        self.assertIn('::error::No numbers', log)

    def test_only_reported_numbers_warns(self):
        code, log = self.run_main()
        self.assertEqual(code, 0, log)
        self.assertIn('::warning::No FTC complaints', log)

    def test_a_broken_state_file_starts_again(self):
        with open(self.state, 'wb') as f:
            f.write(b'not gzip')
        self.server.days['2026-12-22'] = ['2025550123'] * 3
        code, log = self.run_main()
        self.assertEqual(code, 0, log)
        self.assertIn('could not be read', log)
        self.assertEqual(bsl.load_state(self.state)['2026-12-22']['counts'],
                         {'+12025550123': 3})

    def test_check_api(self):
        os.environ.pop(bsl.KEY_ENV)
        self.server.key = 'DEMO_KEY'
        self.server.days['2026-12-21'] = ['2025550123'] * 3
        log = io.StringIO()
        with contextlib.redirect_stdout(log):
            code = bsl.main(['--check-api', '--api-url', self.server.url], today=TODAY)
        self.assertEqual(code, 0, log.getvalue())
        self.assertIn('3 rows for 2026-12-21', log.getvalue())
        # A changed format fails the check; a used-up demo key only warns.
        self.server.days = {'2026-12-22': ['x'] * 3}
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(bsl.main(['--check-api', '--api-url', self.server.url],
                                      today=TODAY), 1)
        self.server.rate_left = 0
        log = io.StringIO()
        with contextlib.redirect_stdout(log):
            self.assertEqual(bsl.main(['--check-api', '--api-url', self.server.url],
                                      today=TODAY), 0)
        self.assertIn('::warning::Could not check', log.getvalue())

    def test_check_api_fails_on_an_answer_it_cannot_read(self):
        os.environ.pop(bsl.KEY_ENV)
        self.server.key = 'DEMO_KEY'
        for shape in ({'results': []}, {'data': {'rows': []}},
                      {'data': [{'id': '1', 'fields': {}}]}, {'data': ['x']}):
            self.server.shape = shape
            log = io.StringIO()
            with contextlib.redirect_stdout(log):
                code = bsl.main(['--check-api', '--api-url', self.server.url], today=TODAY)
            self.assertEqual(code, 1, shape)
            self.assertIn('::error::The API answered in a form', log.getvalue())


if __name__ == '__main__':
    unittest.main()
