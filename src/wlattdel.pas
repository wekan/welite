unit wlattdel;
{$mode objfpc}{$H+}
interface
uses wldb;
function SharedAttachmentRemovalSQL(Db:TWLDb;const Actor,BoardId,Scope,Claim:string;ClearCardCover:Boolean; RecordActivity:Boolean=True):string;
procedure RecordSharedAttachmentRemovals(Db:TWLDb;const Actor,BoardId,BatchId:string);
procedure RetrySharedAttachmentHistory(Db:TWLDb;const BoardId,AttachmentId:string);
function SharedAttachmentRestoreSQL(Db:TWLDb;const BoardId,CardId,AttachmentId,BatchId:string):string;
function RestoreSharedAttachment(Db:TWLDb;const BoardId,CardId,AttachmentId,BatchId,Grant:string;out Name:string):Boolean;
function NativeAttachmentRemovalSQL(const Scope,BatchId:string):string;
function NativeAttachmentRestoreSQL(const Scope:string):string;
function RestoreNativeAttachment(Db:TWLDb;const BoardId,CardId,AttachmentId,BatchId,Grant:string;out Name:string):Boolean;
implementation
uses SysUtils,StrUtils,DateUtils,wlshared,wlferr,wlchhist;
const
  NativeColumns='id,boardId,swimlaneId,listId,cardId,name,type,size,storageBackend,userId,createdAt';

function NativeAttachmentRemovalSQL(const Scope,BatchId:string):string;
begin
  Result:='CREATE TABLE IF NOT EXISTS _wl_removed_attachments AS SELECT '+NativeColumns+
    ',CAST(NULL AS TEXT) AS batchId FROM attachments WHERE 0; '+
    'CREATE UNIQUE INDEX IF NOT EXISTS _wl_removed_attachments_id ON _wl_removed_attachments(id); '+
    'INSERT INTO _wl_removed_attachments('+NativeColumns+',batchId) SELECT '+NativeColumns+','+
    QuotedStr(BatchId)+' FROM attachments WHERE '+Scope+'; DELETE FROM attachments WHERE '+Scope+'; ';
end;

function NativeAttachmentRestoreSQL(const Scope:string):string;
begin
  Result:='INSERT INTO attachments('+NativeColumns+') SELECT '+NativeColumns+' FROM _wl_removed_attachments WHERE '+
    Scope+'; DELETE FROM _wl_removed_attachments WHERE '+Scope+'; ';
end;

function RestoreNativeAttachment(Db:TWLDb;const BoardId,CardId,AttachmentId,BatchId,Grant:string;out Name:string):Boolean;
var Scope:string; Rows:TWLRows;
begin
  Result:=False;Name:='';
  if BatchId='' then Exit;
  Scope:='id='+QuotedStr(AttachmentId)+' AND boardId='+QuotedStr(BoardId)+' AND cardId='+QuotedStr(CardId)+
    ' AND batchId='+QuotedStr(BatchId);
  Rows:=Db.Query('SELECT name FROM _wl_removed_attachments WHERE '+Scope+';');
  if Length(Rows)<>1 then Exit;
  Result:=Db.Exec('BEGIN IMMEDIATE; '+Grant+'SELECT CASE WHEN EXISTS(SELECT 1 FROM _wl_removed_attachments WHERE '+Scope+
    ') AND EXISTS(SELECT 1 FROM cards WHERE id='+QuotedStr(CardId)+' AND boardId='+QuotedStr(BoardId)+
    ' AND deletedAt IS NULL) THEN 1 ELSE json(''Attachment restore scope changed'') END; '+
    NativeAttachmentRestoreSQL(Scope)+Grant+'COMMIT;');
  if Result then Name:=Rows[0][0] else Db.Exec('ROLLBACK;');
end;

function SharedAttachmentRemovalSQL(Db:TWLDb;const Actor,BoardId,Scope,Claim:string;ClearCardCover,RecordActivity:Boolean):string;
var Live,Registry,Files,Cards,Patch,ClearCover,Stamp:string;Rows:TWLRows;AtTime:TDateTime;
  function StoreExpression(const Physical,Expression:string):string;
  begin Result:='CASE WHEN wl_storage('+QuotedStr(Physical)+')=''blob'' THEN jsonb('+Expression+') ELSE '+Expression+' END';end;
  function PhysicalName(const Name:string):string;
  begin Result:='"'+StringReplace(Name,'"','""',[rfReplaceAll])+'"';end;
begin
  Result:='';
  if not SharedStore(Db) then Exit;
  Rows:=Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name=''attachments'';');
  if Length(Rows)<>1 then raise Exception.Create('Missing attachment collection');
  Files:=Rows[0][0];
  Registry:='(SELECT count(*) FROM _ferretdb_collections WHERE name=''attachments'' AND table_name='+QuotedStr(Files)+')=1';
  Live:=Scope+' AND '+LiveAttachmentSQL(Db);
  AtTime:=Now;
  Stamp:=QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',LocalTimeToUniversal(AtTime)));
  Patch:='wl_sjson(json_set(wl_plain(json(_ferretdb_sjson)),''$.deletedAt'','+
    IntToStr(UnixMillis(AtTime))+',''$.deletedBy'','+QuotedStr(Actor)+',''$.deleteBatchId'','+Claim+
    '),json(_ferretdb_sjson),''{"deletedAt":"date"}'')';
  if ClearCardCover then
  begin
    Rows:=Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name=''cards'';');
    if Length(Rows)<>1 then raise Exception.Create('Missing card collection');
    Cards:=Rows[0][0];
    Registry:=Registry+' AND (SELECT count(*) FROM _ferretdb_collections WHERE name=''cards'' AND table_name='+QuotedStr(Cards)+')=1';
    ClearCover:='wl_sjson(json_remove(wl_plain(json(_ferretdb_sjson)),''$.coverId''),json(_ferretdb_sjson),''{}'')';
    Result:='UPDATE '+PhysicalName(Cards)+' SET _ferretdb_sjson='+StoreExpression(Cards,ClearCover)+
      ' WHERE json_extract(_ferretdb_sjson,''$.boardId'')='+QuotedStr(BoardId)+
      ' AND EXISTS(SELECT 1 FROM attachments WHERE '+Live+' AND cardId=json_extract('+PhysicalName(Cards)+
      '._ferretdb_sjson,''$._id'') AND id=json_extract('+PhysicalName(Cards)+'._ferretdb_sjson,''$.coverId'')); ';
  end;
  Result:='SELECT CASE WHEN '+Registry+' THEN 1 ELSE json(''Attachment collection changed'') END; '+
    IfThen(RecordActivity,'INSERT INTO activities(id,activityType,userId,boardId,cardId,listId,swimlaneId,createdAt,modifiedAt,data_json) '+
    'SELECT '+Claim+'||'':''||id,''deleteAttachment'','+QuotedStr(Actor)+',boardId,cardId,listId,swimlaneId,'+
    Stamp+','+Stamp+',json_object(''attachmentId'',id,''attachmentName'',name,''type'',''card'') FROM attachments WHERE '+
    Live+' AND COALESCE(cardId,'''')<>''''; ','')+Result+
    'UPDATE '+PhysicalName(Files)+' SET _ferretdb_sjson='+StoreExpression(Files,Patch)+
    ' WHERE json_extract(_ferretdb_sjson,''$._id'') IN (SELECT id FROM attachments WHERE '+Live+'); '+
    'SELECT CASE WHEN '+Registry+' AND NOT EXISTS(SELECT 1 FROM attachments WHERE '+Live+
    ') THEN 1 ELSE json(''Attachment deletion failed'') END; ';
end;

function AttachmentDocumentTable(Db:TWLDb):string;
var Rows:TWLRows;
begin
  Result:='';
  Rows:=Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name=''attachments'';');
  if Length(Rows)=1 then Result:='"'+StringReplace(Rows[0][0],'"','""',[rfReplaceAll])+'"';
end;

function SharedAttachmentRestoreSQL(Db:TWLDb;const BoardId,CardId,AttachmentId,BatchId:string):string;
var Physical, Scope, Patch:string;
begin
  Result:='';
  if not SharedStore(Db) then Exit;
  Physical:=AttachmentDocumentTable(Db);
  if Physical='' then Exit;
  Scope:='id='+QuotedStr(AttachmentId)+' AND boardId='+QuotedStr(BoardId)+' AND cardId='+QuotedStr(CardId);
  Scope:='json_extract(_ferretdb_sjson,''$._id'') IN (SELECT id FROM attachments WHERE '+Scope+')'+
    ' AND json_extract(_ferretdb_sjson,''$."$s".p.deletedAt.t'')=''date'''+
    ' AND EXISTS(SELECT 1 FROM cards WHERE id='+QuotedStr(CardId)+' AND boardId='+QuotedStr(BoardId)+
    ' AND deletedAt IS NULL)';
  if BatchId<>'' then Scope:=Scope+' AND json_extract(_ferretdb_sjson,''$.deleteBatchId'')='+QuotedStr(BatchId);
  Patch:='wl_sjson(json_remove(wl_plain(json(_ferretdb_sjson)),''$.deletedAt'',''$.deletedBy'',''$.deleteBatchId''),'+
    'json(_ferretdb_sjson),''{}'')';
  Result:='SELECT CASE WHEN (SELECT count(*) FROM '+Physical+' WHERE '+Scope+
    ')=1 THEN 1 ELSE json(''Attachment restore scope changed'') END; UPDATE '+Physical+
    ' SET _ferretdb_sjson=CASE WHEN typeof(_ferretdb_sjson)=''blob'' THEN jsonb('+Patch+') ELSE '+Patch+
    ' END WHERE '+Scope+'; SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Attachment restore failed'') END; ';
end;

function RestoreSharedAttachment(Db:TWLDb;const BoardId,CardId,AttachmentId,BatchId,Grant:string;out Name:string):Boolean;
var Rows:TWLRows; Mutation:string;
begin
  Result:=False; Name:='';
  Mutation:=SharedAttachmentRestoreSQL(Db,BoardId,CardId,AttachmentId,BatchId);
  if Mutation='' then Exit;
  Rows:=Db.Query('SELECT name FROM attachments WHERE id='+QuotedStr(AttachmentId)+
    ' AND boardId='+QuotedStr(BoardId)+' AND cardId='+QuotedStr(CardId)+' AND NOT ('+LiveAttachmentSQL(Db)+');');
  if Length(Rows)<>1 then Exit;
  Result:=Db.Exec('BEGIN IMMEDIATE; '+Grant+Mutation+Grant+'COMMIT;');
  if Result then Name:=Rows[0][0] else Db.Exec('ROLLBACK;');
end;

procedure RecordSharedAttachmentRemovals(Db:TWLDb;const Actor,BoardId,BatchId:string);
var Rows:TWLRows;Row:TWLRow;Physical:string;
begin
  if not SharedStore(Db) then Exit;
  Physical:=AttachmentDocumentTable(Db);
  if Physical='' then Exit;
  Rows:=Db.Query('SELECT id,swimlaneId,listId,cardId,name,'+
    'strftime(''%Y-%m-%dT%H:%M:%fZ'',json_extract(a._ferretdb_sjson,''$.deletedAt'')/1000.0,''unixepoch'') '+
    'FROM attachments JOIN '+Physical+' a ON json_extract(a._ferretdb_sjson,''$._id'')=attachments.id '+
    'WHERE boardId='+QuotedStr(BoardId)+' AND json_extract(a._ferretdb_sjson,''$.deleteBatchId'')='+QuotedStr(BatchId)+
    ' AND json_extract(a._ferretdb_sjson,''$.deletedBy'')='+QuotedStr(Actor)+
    ' AND json_extract(a._ferretdb_sjson,''$."$s".p.deletedAt.t'')=''date'' ORDER BY id;');
  for Row in Rows do
    try RecordAttachmentRemoval(Db,Actor,BoardId,Row[1],Row[2],Row[3],Row[0],Row[4],BatchId,Row[5]);except end;
end;

procedure RetrySharedAttachmentHistory(Db:TWLDb;const BoardId,AttachmentId:string);
var Rows:TWLRows;Physical:string;
begin
  Physical:=AttachmentDocumentTable(Db);
  if Physical='' then Exit;
  Rows:=Db.Query('SELECT json_extract(_ferretdb_sjson,''$.deletedBy''),json_extract(_ferretdb_sjson,''$.deleteBatchId'') '+
    'FROM '+Physical+' WHERE json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(AttachmentId)+
    ' AND json_extract(_ferretdb_sjson,''$.meta.boardId'')='+QuotedStr(BoardId)+
    ' AND json_extract(_ferretdb_sjson,''$."$s".p.deletedAt.t'')=''date'''+
    ' AND json_extract(_ferretdb_sjson,''$."$s".p.deletedBy.t'')=''string'''+
    ' AND json_extract(_ferretdb_sjson,''$."$s".p.deleteBatchId.t'')=''string'';');
  if (Length(Rows)=1) and (Rows[0][0]<>'') and (Rows[0][1]<>'') then
    RecordSharedAttachmentRemovals(Db,Rows[0][0],BoardId,Rows[0][1]);
end;

end.
