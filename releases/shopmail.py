"""Run periodically for each standalone WeLite tenant using Shop or recovery mail."""
import os
import re
import secrets
import smtplib
import sqlite3
import ssl
import sys
import time
from email.message import EmailMessage
from email.policy import SMTP
from email.utils import formatdate
from pathlib import Path
from urllib.parse import unquote, urlsplit


def mailbox(value):
    # A single envelope address only. Never accept a display name or list here.
    if not re.fullmatch(r"[a-zA-Z0-9.!#$%&'*+/=?^_{}|~-]+@[a-zA-Z0-9.-]+", value):
        raise ValueError("Invalid mailbox")
    return value


def deliver(server, sender, job):
    order, recipient, subject, body, attempts = job
    message = EmailMessage(policy=SMTP)
    message["From"] = sender
    message["To"] = mailbox(recipient)
    message["Subject"] = subject
    message["Date"] = formatdate(localtime=False)
    message["Message-ID"] = f"<{order}@{sender.split('@')[1]}>"
    message.set_content(body, charset="utf-8", cte="base64")
    secure = server.scheme == "smtps"
    context = ssl.create_default_context()
    if secure:
        client = smtplib.SMTP_SSL(server.hostname, server.port or 465, timeout=15, context=context)
    else:
        client = smtplib.SMTP(server.hostname, server.port or 25, timeout=15)
    try:
        if not secure and (server.username or server.hostname not in ("localhost", "127.0.0.1", "::1")):
            client.starttls(context=context)
        if server.username:
            client.login(unquote(server.username), unquote(server.password or ""))
        client.send_message(message, from_addr=sender, to_addrs=[recipient])
    finally:
        client.close()


def drain(db, server, sender, table):
    assert table in ("_wl_shop_mail", "_wl_reset_mail")
    if not db.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?", (table,)).fetchone():
        return 0
    failed = 0
    for _ in range(50):
        token = secrets.token_hex(16)
        with db:
            db.execute("BEGIN IMMEDIATE")
            now = int(time.time())
            if table == "_wl_reset_mail":
                db.execute("DELETE FROM _wl_reset_mail WHERE expires<=? OR id NOT IN (SELECT userId FROM _wl_resets)", (now,))
            job = db.execute(f"SELECT id,recipient,subject,body,attempts FROM {table} "
                             "WHERE due<=? ORDER BY due,rowid LIMIT 1", (now,)).fetchone()
            if not job:
                break
            db.execute(f"UPDATE {table} SET lease=?,due=? WHERE id=?", (token, now+600, job[0]))
        # Release the SQLite write lock before contacting the relay.
        try:
            deliver(server, sender, (token, *job[1:]) if table == "_wl_reset_mail" else job)
        except (OSError, ValueError, smtplib.SMTPException) as error:
            failed = 1
            attempts = job[4]+1
            due = int(time.time()) + 60 * 2**(attempts-1) if attempts < 8 else None
            print("Mail delivery failed", table, type(error).__name__, file=sys.stderr)
            with db:
                db.execute(f"UPDATE {table} SET attempts=?,due=?,lease=NULL WHERE id=? AND lease=?",
                           (attempts, due, job[0], token))
        else:
            with db:
                db.execute(f"DELETE FROM {table} WHERE id=? AND lease=?", (job[0], token))
    return failed


if __name__ == "__main__":
    server = urlsplit(os.environ["MAIL_URL"])
    if server.scheme not in ("smtp", "smtps") or not server.hostname:
        sys.exit("Set MAIL_URL to an SMTP or SMTPS relay")
    sender = mailbox(os.environ["MAIL_FROM"])
    db = sqlite3.connect(Path(sys.argv[1]).resolve().as_uri()+"?mode=rw", uri=True)
    try:
        sys.exit(max(drain(db, server, sender, table) for table in ("_wl_reset_mail", "_wl_shop_mail")))
    finally:
        db.close()
