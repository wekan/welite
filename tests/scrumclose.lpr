program scrumclose;
{$mode objfpc}{$H+}
uses SysUtils,fpjson,wldb,wlchhist;

var Db:TWLDb; Prior,Target:TJSONObject; OldCards,NewCards:TJSONArray; I:Integer;
    Rows:TWLRows;

function Entry(Index:Integer; Active:Boolean):TJSONObject;
var Id:string; Meta:TJSONObject;
begin
  Id:='card'+IntToStr(Index);
  Meta:=TJSONObject.Create;
  if Active then Meta.Add('sprintId','sprint');
  Result:=TJSONObject.Create(['type','card','id',Id,'document',
    TJSONObject.Create(['_id',Id,'boardId','board','scrum',Meta])]);
end;

function Restore:Boolean;
begin
  Result:=RecordScrumCloseHistory(Db,'user','board','sprint','batch',Prior,Target,OldCards,NewCards,
    'source','UPDATE sprint SET state=''closed''; ');
end;

procedure Require(Ok:Boolean;const Message:string);
begin
  if not Ok then raise Exception.Create(Message);
end;

begin
  Db:=TWLDb.Create(ParamStr(1));
  Prior:=TJSONObject.Create(['_id','sprint','boardId','board','state','active']);
  Target:=TJSONObject.Create(['_id','sprint','boardId','board','state','closed']);
  OldCards:=TJSONArray.Create;
  NewCards:=TJSONArray.Create;
  try
    // Exactly 1000 cards fill the first part. The sprint is the last part.
    for I:=1 to 1000 do
    begin
      OldCards.Add(Entry(I,True));
      NewCards.Add(Entry(I,False));
    end;
    Require(Db.Exec('CREATE TABLE sprint(state TEXT); INSERT INTO sprint VALUES(''active''); '+
      'CREATE TABLE _wl_change_history(id TEXT PRIMARY KEY,boardId TEXT,userId TEXT,integrityHash TEXT,document TEXT); '+
      'CREATE TRIGGER skip_last BEFORE INSERT ON _wl_change_history '+
      'WHEN json_extract(NEW.document,''$.newContent.records[0].type'')=''scrum-sprint'' '+
      'BEGIN SELECT RAISE(IGNORE); END;'),'fixture');
    Require(not Restore,'last part must fail');
    Rows:=Db.Query('SELECT state,(SELECT count(*) FROM _wl_change_history) FROM sprint;');
    Require((Length(Rows)=1) and (Rows[0][0]='active') and (Rows[0][1]='0'),'partial restore');
    Require(Db.Exec('DROP TRIGGER skip_last;'),'drop trigger');
    Require(Restore,'retry');
    Rows:=Db.Query('SELECT state,integrityHash,json_extract(document,''$.previousHash''),'+
      'json_array_length(document,''$.newContent.records'') FROM sprint,_wl_change_history '+
      'WHERE json_extract(document,''$.batchId'')=''batch'' AND json_extract(document,''$.restoredFromId'')=''source'' '+
      'ORDER BY _wl_change_history.rowid;');
    Require((Length(Rows)=2) and (Rows[0][0]='closed') and (Length(Rows[0][1])=64) and
      (Rows[1][2]=Rows[0][1]) and (Rows[0][3]='1000') and (Rows[1][3]='1'),'batch history');
    WriteLn('PASS: last part failure rolls back 1000 card records and the sprint, retry chains both parts');
  finally NewCards.Free;OldCards.Free;Target.Free;Prior.Free;Db.Free;end;
end.
