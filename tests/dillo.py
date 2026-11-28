"""Optional Dillo and NetSurf HTML4 board checks on isolated Xvfb displays."""
from contextlib import contextmanager
import http.client
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import select
import shlex
import subprocess
import tempfile
from threading import Thread
import time
from urllib.parse import parse_qs, urljoin, urlsplit
from homelang import Page


def run(base):
    for width, height in [(640, 480), (320, 480)]:
        check_viewport(base, width, height, "Dillo")
    if os.environ.get("WELITE_NETSURF") == "1":
        check_viewport(base, 640, 480, "NetSurf")
        check_viewport(base, 320, 480, "NetSurf")


@contextmanager
def observe_board_requests(base, observe=None, upstream_host=None, upstream_agent=None):
    upstream = urlsplit(base)
    exchanges = []
    links = {}

    class Observer(BaseHTTPRequestHandler):
        def log_message(self, format, *args):
            pass

        def do_GET(self):
            self.forward()

        def do_POST(self):
            self.forward(self.rfile.read(int(self.headers['Content-Length'])))

        def forward(self, data=None):
            connection = http.client.HTTPConnection(upstream.hostname, upstream.port, timeout=10)
            try:
                headers = {name: value for name, value in self.headers.items() if name.lower() != 'host'}
                if upstream_host is not None:
                    headers['Host'] = upstream_host
                if upstream_agent is not None:
                    headers['User-Agent'] = upstream_agent
                connection.request(self.command, self.path, body=data, headers=headers)
                response = connection.getresponse()
                body = response.read()
                route = urlsplit(self.path)
                query = parse_qs(route.query)
                observed_path = self.path if route.path in ('/board', '/sign-in') else ''
                if route.path == '/' and query.get('sessionId') and b'administrator' in body:
                    observed_path = '/'
                    for tag, attributes, _ in Page(body).items:
                        if tag != 'a':
                            continue
                        link = urlsplit(attributes['href'])
                        if link.path == '/board' and parse_qs(link.query).get('id') == ['boardtxt']:
                            links['board'] = attributes['href']
                            break
                elif route.path == '/board' and query.get('sessionId'):
                    observed_path = '/board'
                    for tag, attributes, _ in Page(body).items:
                        if tag == 'a' and urlsplit(attributes['href']).path == '/board/attachments':
                            links['attachments'] = attributes['href']
                            observed_path = '/signed-in-board'
                            break
                elif route.path == '/board/attachments' and query.get('sessionId'):
                    observed_path = '/signed-in-attachments'
                    assert Page(body).captions('/board')
                if observe is not None:
                    observe(self.path, self.headers, response, body)
                if observed_path:
                    exchanges.append((observed_path, self.headers.get('Cookie'),
                                      response.getheader('Set-Cookie'), response.status,
                                      response.getheader('Content-Language')))
                self.send_response(response.status)
                for name, value in response.getheaders():
                    if name.lower() not in ('connection', 'content-length', 'transfer-encoding', 'date', 'server'):
                        self.send_header(name, value)
                self.send_header('Content-Length', str(len(body)))
                self.end_headers()
                self.wfile.write(body)
            finally:
                connection.close()

    with ThreadingHTTPServer(('127.0.0.1', 0), Observer) as server:
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield f'http://127.0.0.1:{server.server_port}', exchanges, links
        finally:
            server.shutdown()
            thread.join()



def check_data_pages(base, first_path, routes, browser_name='Dillo'):
    tools = Path(os.environ['WELITE_DILLO_TOOLS']).resolve()
    for width in (640, 320):
        observed_pages = {}

        def observe(path, headers, response, body):
            if urlsplit(path).path.startswith('/wekan'):
                observed_pages[path] = (headers.get('Cookie'), response.getheader('Set-Cookie'), response.status, body)

        with (observe_board_requests(base, observe, 'admin', 'Welite-test') as (proxy, _, _),
              tempfile.TemporaryDirectory(prefix='wk-dillo-', dir=os.environ['TMPDIR']) as folder):
            profile = Path(folder) / '.dillo'
            profile.mkdir()
            (profile / 'cookiesrc').write_text('DEFAULT DENY\n')
            env = dict(os.environ, HOME=folder, no_proxy='127.0.0.1')
            libraries = [tools / 'usr/lib/aarch64-linux-gnu', tools / 'lib/aarch64-linux-gnu']
            env['LD_LIBRARY_PATH'] = os.pathsep.join(map(str, libraries)) + (
                os.pathsep + env['LD_LIBRARY_PATH'] if env.get('LD_LIBRARY_PATH') else '')
            read_fd, write_fd = os.pipe()
            with (Path(folder) / 'browser.log').open('w+') as log:
                display_args = shlex.split(os.environ.get('WELITE_XVFB_ARGS', ''))
                display = subprocess.Popen([str(tools / 'usr/bin/Xvfb'), '-displayfd', str(write_fd),
                                            '-screen', '0', f'{width}x480x24', '-nolisten', 'tcp', *display_args],
                                           env=env, stdout=log, stderr=log, pass_fds=(write_fd,))
                os.close(write_fd)
                browser = None
                try:
                    with os.fdopen(read_fd) as display_number:
                        assert select.select([display_number], [], [], 10)[0], 'Xvfb startup timed out'
                        number = display_number.readline().strip()
                    if not number.isdecimal():
                        log.seek(0)
                        raise AssertionError(log.read())
                    env['DISPLAY'] = ':' + number
                    url = urljoin(proxy, first_path)
                    if browser_name == 'NetSurf':
                        env.update(GDK_BACKEND='x11', GDK_SCALE='1', GDK_DPI_SCALE='1', GTK_IM_MODULE='xim',
                                   NETSURFRES=str(tools / 'usr/share/netsurf'),
                                   XDG_CONFIG_HOME=str(Path(folder) / 'config'),
                                   XDG_CACHE_HOME=str(Path(folder) / 'cache'))
                        args = ['netsurf-gtk', '--enable_javascript=0', f'--window_width={width}',
                                '--window_height=480', url]
                    else:
                        args = ['dillo', '-f', '-g', f'{width}x480+0+0', url]
                    browser = subprocess.Popen([str(tools / 'usr/bin' / args[0]), *args[1:]],
                                               env=env, stdout=log, stderr=log)
                    xdotool = str(tools / 'usr/bin/xdotool')

                    def wait_for(path):
                        for _ in range(100):
                            if path in observed_pages:
                                cookie, issued, status, body = observed_pages[path]
                                assert cookie is None and issued is None and status == 200, (path, cookie, issued, status)
                                assert body.startswith(b'<!DOCTYPE HTML PUBLIC'), path
                                return body
                            time.sleep(.1)
                        log.seek(0)
                        raise AssertionError(f'No {browser_name} request for {path}: {log.read()}')

                    body = wait_for(first_path)
                    # The HTTP fixture minted the session with its own User-Agent.
                    for route, fields, text in routes:
                        links = [attributes['href'] for tag, attributes, _ in Page(body).items if tag == 'a'
                                 and urlsplit(attributes['href']).path == route
                                 and all(parse_qs(urlsplit(attributes['href']).query).get(k) == [v]
                                         for k, v in fields.items())]
                        assert len(links) == 1, (route, fields, links)
                        subprocess.run([xdotool, 'key', 'ctrl+l'], env=env, check=True)
                        subprocess.run([xdotool, 'type', '--file', '-'], input=urljoin(proxy, links[0]), text=True,
                                       env=env, check=True)
                        subprocess.run([xdotool, 'key', 'Return'], env=env, check=True)
                        body = wait_for(links[0])
                        assert text in body, route
                finally:
                    if browser is not None and browser.poll() is None:
                        browser.terminate()
                        browser.wait(timeout=10)
                    display.terminate()
                    display.wait(timeout=10)
        print(f'PASS: {browser_name} at {width}x480 opened WeKan data pages without cookies')


def check_viewport(base, width, height, browser_name):
    size = f'{width}x{height}'
    tools = Path(os.environ['WELITE_DILLO_TOOLS']).resolve()
    with (observe_board_requests(base) as (observed, exchanges, links),
          tempfile.TemporaryDirectory(prefix='wldillo-', dir=os.environ['TMPDIR']) as directory):
        profile = Path(directory) / '.dillo'
        profile.mkdir()
        (profile / 'cookiesrc').write_text('DEFAULT DENY\n')
        env = dict(os.environ, HOME=directory)
        library = tools / 'usr/lib/aarch64-linux-gnu'
        env['LD_LIBRARY_PATH'] = str(library) + (os.pathsep + env['LD_LIBRARY_PATH'] if env.get('LD_LIBRARY_PATH') else '')
        read_fd, write_fd = os.pipe()
        with (Path(directory) / 'xvfb.log').open('w+') as log:
            display = subprocess.Popen([str(tools / 'usr/bin/Xvfb'), '-displayfd', str(write_fd),
                                        '-screen', '0', size + 'x24', '-nolisten', 'tcp'],
                                       env=env, stdout=log, stderr=log, pass_fds=(write_fd,))
            os.close(write_fd)
            browser = None
            try:
                with os.fdopen(read_fd) as display_number:
                    assert select.select([display_number], [], [], 10)[0], 'Xvfb startup timed out'
                    number = display_number.readline().strip()
                log.seek(0)
                assert number.isdecimal(), log.read()
                env['DISPLAY'] = ':' + number
                url = observed + '/board?id=boardtxt&lang=en'
                if browser_name == 'NetSurf':
                    env.update(GDK_BACKEND='x11', GDK_SCALE='1', GDK_DPI_SCALE='1', GTK_IM_MODULE='xim',
                               NETSURFRES=str(tools / 'usr/share/netsurf'),
                               XDG_CONFIG_HOME=str(Path(directory) / 'config'),
                               XDG_CACHE_HOME=str(Path(directory) / 'cache'))
                    args = ['netsurf-gtk', '--enable_javascript=0', f'--window_width={width}',
                            f'--window_height={height}', url]
                else:
                    args = ['dillo', '-f', '-g', size + '+0+0', url]
                browser = subprocess.Popen([str(tools / 'usr/bin' / args[0]), *args[1:]], env=env)
                def highlight():
                    pixels = subprocess.check_output([
                        'ffmpeg', '-v', 'error', '-f', 'x11grab', '-video_size', size,
                        '-i', env['DISPLAY'], '-frames:v', '1', '-threads', '1',
                        '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], env=env, timeout=10)
                    return [(offset // 3 % width, offset // 3 // width)
                            for offset in range(0, len(pixels), 3)
                            if pixels[offset:offset + 3] == b'\xff\xff\x66']
                for _ in range(8):
                    points = highlight()
                    if points:
                        break
                    assert browser.poll() is None
                    time.sleep(.5)
                assert len(points) > 20, f'{browser_name} did not render the HTML4 minimap highlight'
                left = min(x for x, _ in points)
                top = min(y for _, y in points)
                bottom = max(y for _, y in points)
                assert top < bottom and left > width // 2
                # The neighboring marker is one cell to the right of the first
                # viewport; click the center of that marker, not its border.
                right = max(x for x, _ in points)
                step = right - left + 3
                subprocess.run([str(tools / 'usr/bin/xdotool'), 'mousemove',
                                str((left + right) // 2 + step), str((top + bottom) // 2),
                                'click', '1'], env=env, check=True)
                for _ in range(8):
                    moved = highlight()
                    if moved and min(x for x, _ in moved) > right:
                        break
                    time.sleep(.5)
                else:
                    raise AssertionError(f'{browser_name} minimap click did not move the viewport highlight')
                assert len(exchanges) >= 2 and len({path for path, _, _, _, _ in exchanges}) >= 2, exchanges
                assert all(cookie is None and issued is None and status == 200
                           for _, cookie, issued, status, _ in exchanges), exchanges
                if width == 640:
                    assert_language_form(tools, env, observed, exchanges, links, browser_name)

            finally:
                if browser is not None and browser.poll() is None:
                    browser.terminate()
                    browser.wait(timeout=10)
                display.terminate()
                display.wait(timeout=10)
    print(f'PASS: {browser_name} at {size} rendered the HTML4 minimap and followed a viewport link without cookies')


def assert_language_form(tools, env, observed, exchanges, links, browser_name):
    xdotool = str(tools / 'usr/bin/xdotool')

    def send(*args):
        subprocess.run([xdotool, *args], env=env, check=True)

    def wait_for(path):
        for _ in range(40):
            if any(route == path for route, _, _, _, _ in exchanges):
                return
            time.sleep(.1)
        raise AssertionError(f'No browser request for {path}: {exchanges}')

    send('key', 'ctrl+l')
    send('type', observed + '/sign-in?lang=fi&source=test')
    send('key', 'Return')
    wait_for('/sign-in?lang=fi&source=test')
    time.sleep(.4)
    if browser_name == 'NetSurf':
        # At the fixed 640-pixel viewport and GTK scale, Apply is beside the picker.
        send('mousemove', '390', '65', 'click', '1')
    else:
        send('mousemove', '500', '220', 'click', '1')
        send('key', 'Tab', 'Tab', 'Return')
    wait_for('/sign-in?lang=fi')
    assert all(cookie is None and issued is None and status == 200 and language == 'fi'
               for route, cookie, issued, status, language in exchanges
               if urlsplit(route).path == '/sign-in')
    print(f'PASS: {browser_name} submitted the Finnish HTML sign-in language form without cookies')

    if browser_name == 'NetSurf':
        send('mousemove', '180', '184', 'click', '1')
    else:
        send('mousemove', '500', '220', 'click', '1')
        send('key', 'Tab', 'Tab', 'Tab')
    send('type', 'administrator')
    send('key', 'Tab')
    send('type', 'test-password')
    send('key', 'Tab', 'Tab', 'Return')
    wait_for('/')
    assert any(
        route == '/sign-in?lang=fi' and cookie is None and issued is None and status in (302, 303)
        for route, cookie, issued, status, _ in exchanges)
    assert ('/', None, None, 200, 'fi') in exchanges
    print(f'PASS: {browser_name} signed in and rendered the Finnish home page without cookies')

    for link, route in [('board', '/signed-in-board'), ('attachments', '/signed-in-attachments')]:
        assert link in links
        send('key', 'ctrl+l')
        subprocess.run([xdotool, 'type', '--file', '-'], input=urljoin(observed, links[link]),
                       text=True, env=env, check=True)
        send('key', 'Return')
        wait_for(route)
        assert (route, None, None, 200, 'fi') in exchanges
    print(f'PASS: {browser_name} opened the signed-in Finnish board and attachment pages without cookies')
