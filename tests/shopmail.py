"""Run from the WeLite root with the standalone wlhttp binary as argument."""
import email
import email.policy
import http.client
import json
import os
import re
import socket
import socketserver
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path
from urllib.parse import urlencode


class Relay(socketserver.StreamRequestHandler):
    def handle(self):
        self.wfile.write(b"220 localhost\r\n")
        for line in self.rfile:
            if line.startswith(b"rcpt") and self.server.reject:
                self.wfile.write(b"450 retry\r\n")
                continue
            if line.lower().startswith(b"data"):
                self.wfile.write(b"354 go\r\n")
                raw = b""
                for part in self.rfile:
                    if part == b".\r\n":
                        break
                    raw += part
                self.server.messages.append(email.message_from_bytes(raw, policy=email.policy.default))
            self.wfile.write(b"250 OK\r\n")


def request(path, fields=None):
    con = http.client.HTTPConnection("127.0.0.1", port, timeout=15)
    headers = {"Host": "localhost", "Origin": "http://localhost",
               "Cookie": "welite-shop-store=item:2",
               "Content-Type": "application/x-www-form-urlencoded"}
    con.request("POST" if fields else "GET", path, urlencode(fields) if fields else None, headers)
    res = con.getresponse()
    body = res.read().decode()
    con.close()
    return res.status, body


def recovery(db, relay, drain):
    for ui in ("html4", "html5"):
        assert '/forgot-password' in request('/sign-in?ui='+ui)[1]
    db.execute("INSERT INTO users(id,username,createdAt,modifiedAt,services_json) VALUES('recover','alice','now','now',?)",
               (json.dumps(dict(password='old', other='keep')),))
    db.execute("INSERT INTO user_emails VALUES('recover','Alice@example.org',0)")
    db.execute("INSERT INTO login_tokens VALUES('old','recover','now',NULL)")
    db.commit()
    unknown = request('/forgot-password', dict(email='unknown@example.org'))
    known = request('/forgot-password', dict(email='alice@example.org'))
    assert known == unknown and known[0] == 200 and 'js-email-sent' in known[1], known
    assert drain() == 0 and len(relay.messages) == 2, relay.messages
    msg = relay.messages[-1]
    assert msg['To'] == 'Alice@example.org'
    url = re.search(r'http://localhost(/reset-password[?]token=([a-fA-F0-9]{64}))', msg.get_content())
    assert url, msg.get_content()
    token = url[2]
    assert token in request(url[1])[1]
    assert request('/forgot-password', dict(email='alice@example.org')) == known
    assert drain() == 0 and len(relay.messages) == 2
    db.execute("CREATE TABLE _wl_account_settings(id TEXT PRIMARY KEY,booleanValue INTEGER NOT NULL)")
    db.execute("INSERT INTO _wl_account_settings VALUES('disableForgotPassword',1)")
    db.commit()
    assert request('/forgot-password')[0] == request('/forgot-password', dict(email='alice@example.org'))[0] == 404
    assert '/forgot-password' not in request('/sign-in?ui=html5')[1]
    fields = dict(token=token, password='new-password', password2='new-password')
    def reset(**changes):
        return request('/reset-password', dict(fields, **changes))[0]
    assert reset(token='0'*64) == reset(password2='wrong') == reset(password='x', password2='x') == 400
    for sql, restore in [
        ("UPDATE _wl_resets SET issued=issued-259200", "UPDATE _wl_resets SET issued=issued+259200"),
        ("UPDATE users SET loginDisabled=1", "UPDATE users SET loginDisabled=0"),
        ("UPDATE user_emails SET address='other@example.org' WHERE userId='recover'",
         "UPDATE user_emails SET address='Alice@example.org' WHERE userId='recover'"),
    ]:
        db.execute(sql)
        db.commit()
        assert reset() == 400
        db.execute(restore)
        db.commit()
    results = reset(), reset()
    assert results == (303, 400), results
    assert not db.execute("SELECT * FROM login_tokens WHERE userId='recover'").fetchall()
    assert db.execute("SELECT verified FROM user_emails WHERE userId='recover'").fetchone() == (1,)
    assert json.loads(db.execute("SELECT services_json FROM users WHERE id='recover'").fetchone()[0])['other'] == 'keep'
    assert request('/users/login', dict(username='alice', password='new-password'))[0] == 200
    print('PASS: standalone SMTP recovery, expiry, account checks, session revocation and single use')


def checkout(db, path):
    config = dict(updatedBy="seller", enabled=True, guestCheckout=True, confirmationEmail=True, priceFieldId="price",
                  ordersBoardId="private", ordersListId="orders", currency="EUR")
    db.executescript("""
        INSERT INTO boards(id,title,slug,permission,createdAt) VALUES
          ('store','Café','store','public','now'),('private','Orders','private','private','now');
        INSERT INTO board_members(boardId,userId,isAdmin) VALUES('store','seller',1),('private','seller',1);
        INSERT INTO swimlanes(id,boardId,title,createdAt) VALUES
          ('s','store','Sale','now'),('p','private','Private','now');
        INSERT INTO lists(id,boardId,title,createdAt) VALUES
          ('sale','store','Sale','now'),('orders','private','Orders','now');
        INSERT INTO cards(id,boardId,listId,swimlaneId,title,createdAt,userId,dateLastActivity,modifiedAt) VALUES
          ('item','store','sale','s','Buyer’s tea','now','seller','now','now');
        INSERT INTO custom_fields(id,name,type,modifiedAt) VALUES('price','Price','number','now');
        INSERT INTO custom_field_boards VALUES('price','store');
        INSERT INTO card_custom_field_values VALUES('item','price','12');
    """)
    db.execute("UPDATE boards SET settings_json=? WHERE id='store'", (json.dumps(dict(shopSettings=config)),))
    db.commit()

    def submit():
        status, body = request("/b/store/store?ui=html5&view=shop&checkout=1")
        fields = dict(re.findall('name="(id|quote)" value="([^"]+)"', body))
        assert "quote" in fields, (status, body[-800:])
        fields.update(name="Buyer", email="buyer@example.org")
        return request("/b/store/store/shop/order", fields)

    status, body = submit()
    assert status == 201, (status, body[-400:])
    snapshot = json.loads(db.execute("SELECT extra_json FROM cards WHERE boardId='private'").fetchone()[0])["shopOrder"]
    invoice = json.loads(db.execute("SELECT document FROM _wl_billing_invoices").fetchone()[0])
    assert invoice["number"] == snapshot["invoiceNumber"] and invoice["number"] in body
    assert invoice["lines"] == snapshot["invoiceLines"] and invoice["customer"] == "Buyer"
    assert snapshot["netMinor"] == snapshot["totalMinor"] == 2400 and snapshot["vatMinor"] == 0
    assert snapshot["invoiceLines"] == [dict(kind="product", cardId="item", title="2 × Buyer’s tea",
                                             quantity=2, amountMinor=2400, unitMinor=1200)], snapshot
    assert db.execute("SELECT count(*) FROM _wl_shop_mail").fetchone() == (1,)
    db.execute("CREATE TRIGGER reject_mail BEFORE INSERT ON _wl_shop_mail BEGIN SELECT RAISE(ABORT,'full'); END")
    db.commit()
    assert submit()[0] == 409
    assert db.execute("SELECT count(*) FROM cards WHERE boardId='private'").fetchone() == (1,)
    assert db.execute("SELECT count(*) FROM _wl_billing_invoices").fetchone() == (1,)
    db.execute("DROP TRIGGER reject_mail")
    db.execute("UPDATE boards SET settings_json=json_set(settings_json,'$.shopSettings.confirmationEmail',0) WHERE id='store'")
    db.commit()
    assert submit()[0] == 201
    assert db.execute("SELECT count(*) FROM _wl_shop_mail").fetchone() == (1,)
    with socketserver.TCPServer(("127.0.0.1", 0), Relay) as relay:
        relay.messages = []
        relay.reject = True
        threading.Thread(target=relay.serve_forever, daemon=True).start()
        try:
            def drain():
                env = dict(os.environ, MAIL_URL="smtp://127.0.0.1:%s" % relay.server_address[1],
                           MAIL_FROM="store@example.org")
                return subprocess.call([sys.executable, "-I", "releases/shopmail.py", str(path)], env=env)
            assert drain() == 1
            assert db.execute("SELECT attempts,due>0 FROM _wl_shop_mail").fetchone() == (1, 1)
            relay.reject = False
            assert drain() == 0 and not relay.messages
            db.execute("UPDATE _wl_shop_mail SET due=0")
            db.commit()
            assert drain() == drain() == 0
            assert len(relay.messages) == 1
            msg = relay.messages[0]
            assert msg["To"] == "buyer@example.org" and "Café" in msg["Subject"], msg["Subject"]
            assert "Buyer’s tea" in msg.get_content() and "24.00 EUR" in msg.get_content(), msg.get_content()
            assert not db.execute("SELECT * FROM _wl_shop_mail").fetchall()
            recovery(db, relay, drain)
        finally:
            relay.shutdown()


with tempfile.TemporaryDirectory() as data:
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    env = dict(os.environ, WELITE_SHARED="0", WELITE_DATA=data, WELITE_PORT=str(port),
               WELITE_RESET_MAIL="1", ROOT_URL="http://localhost", WELITE_SHOP_MAIL="1", WELITE_ADMIN_PASSWORD="test-password")
    server = subprocess.Popen([sys.argv[1]], env=env)
    try:
        for attempt in range(300):
            try:
                request("/")
                break
            except OSError:
                assert server.poll() is None
                time.sleep(.05)
        path = Path(data)/"local/files/db/wekan.db"
        assert path.exists(), list(Path(data).rglob("*.db"))
        with sqlite3.connect(path) as db:
            checkout(db, path)
    finally:
        server.terminate()
        server.wait()
