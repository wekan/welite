"""Run two independent hourly workers against the same due set."""
import json, os, sqlite3, subprocess, tempfile, time
from pathlib import Path
root=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(dir=os.environ['TMPDIR']) as folder:
    for backend,flags in [('linked',[]),('cli',['-dWLDB_CLI'])]:
        out=Path(folder)/backend
        out.mkdir()
        subprocess.run([os.environ.get('FPC','fpc'),'-B',*flags,'-Fu'+str(root/'src'),'-FU'+str(out),'-FE'+str(out),str(root/'tests/maint.lpr')],check=True)
        db=out/'cards.db'
        with sqlite3.connect(db) as con:
            con.executescript((root/'src/schema.sql').read_text())
        def sql(statement,args=()):
            with sqlite3.connect(db) as con:return con.execute(statement,args).fetchall()
        sql("INSERT INTO boards(id,title,slug,createdAt) VALUES('b','Board','board','date')")
        for name in ['daily','weekly','monthly','none','archived','deleted','recent']:
            attrs={'recurrenceInterval':name if name in ['weekly','monthly','none'] else 'daily'}
            if name=='recent':attrs['lastRecurrenceAt']='2099-01-01T00:00:00Z'
            sql("INSERT INTO cards(id,title,userId,boardId,listId,createdAt,dateLastActivity,modifiedAt,extra_json,archived,deletedAt,dueAt) VALUES(?,?,'u','b','list','2020-01-31T12:00:00Z','date','date',?,?,?,'date')",
                (name,name,json.dumps(attrs),name=='archived','date' if name=='deleted' else None))
        sql("INSERT INTO card_labels VALUES('daily','label')")
        sql("INSERT INTO card_custom_field_values VALUES('daily','field','42')")
        for run in range(2):
            worker=subprocess.Popen([str(out/'maint'),str(db)],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
            try:
                assert worker.stdout.readline().strip()=='ready'
                for _ in range(100):
                    copies=sql("SELECT title,cardNumber,dueAt FROM cards WHERE json_extract(extra_json,'$.recurrenceSourceId') IS NOT NULL ORDER BY title")
                    if copies:break
                    time.sleep(.05)
                else:raise AssertionError('No recurring copies')
                time.sleep(.3)
                output,_=worker.communicate('status\nstop\n',timeout=10)
                assert output.splitlines()==['0','stopped'],output
            finally:
                if worker.poll() is None:worker.kill();worker.wait()
            assert sql("SELECT title,cardNumber,dueAt FROM cards WHERE json_extract(extra_json,'$.recurrenceSourceId') IS NOT NULL ORDER BY title")==[('daily',1,None),('monthly',2,None),('weekly',3,None)]
            assert sql("SELECT labelId,value FROM card_labels JOIN card_custom_field_values USING(cardId) WHERE cardId<>'daily'")==[('label','42')]
        print('PASS recurrence',backend)
