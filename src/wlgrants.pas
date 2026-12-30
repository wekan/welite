unit wlgrants;
{$mode objfpc}{$H+}
interface

// Both paths operate on the member's original JSON and an ordered array
// of remaining grants. Missing grantedBy means a direct membership.
function MemberAfterRemoval(const Member,Keep:string):string;
function UpgradeGroupGrants(const Boards,Users:string):string;

implementation

uses SysUtils;

function MemberAfterRemoval(const Member,Keep:string):string;
begin
  Result:='CASE WHEN json_array_length('+Keep+')>0 THEN json_set('+Member+',''$.grantedBy'',json('+Keep+')) '+
    'WHEN json_type('+Member+',''$.isAdmin'')=''true'' THEN json(json_remove('+Member+',''$.grantedBy'')) '+
    'ELSE json_set('+Member+',''$.grantedBy'',json(''[]''),''$.isActive'',json(''false'')) END';
end;

function UpgradeGroupGrants(const Boards,Users:string):string;
const
  BoardDoc='b._ferretdb_sjson';
  UserDoc='u._ferretdb_sjson';
var Binding,Keep,Document,BoardTable,UserTable:string;
  function Ident(const Name:string):string;
  begin Result:='"'+StringReplace(Name,'"','""',[rfReplaceAll])+'"';end;
  function Current(const Kind:string):string;
  begin
    Result:='EXISTS(SELECT 1 FROM json_each('+UserDoc+',''$.'+Kind+'s'') link '+
      'WHERE CASE WHEN link.type=''object'' THEN json_extract('+UserDoc+
      ',''$.$s.p.'+Kind+'s.i[''||link.key||''].$s.p.'+Kind+'Id.t'')=''string'' AND '+
      QuotedStr(Kind+':')+'||json_extract(link.value,''$.'+Kind+'Id'')=g.value ELSE 0 END)';
  end;
begin
  BoardTable:=Ident(Boards);UserTable:=Ident(Users);
  // Bind the upgrade to both collection identities, including re-created
  // collections. The caller holds BEGIN IMMEDIATE through the final marker.
  Binding:='SELECT json_array(b.table_name,json_extract(b.settings,''$.uuid''),'+
    'u.table_name,json_extract(u.settings,''$.uuid'')) FROM _ferretdb_collections b '+
    'JOIN _ferretdb_collections u ON u.name=''users'' WHERE b.name=''boards'' AND b.table_name='+
    QuotedStr(Boards)+' AND u.table_name='+QuotedStr(Users);
  // Never infer grants from board groups. Only remove recorded team/org
  // grants whose owner is known and no longer has the corresponding link.
  Keep:='(SELECT json_group_array(CASE g.type WHEN ''true'' THEN json(''true'') WHEN ''false'' THEN json(''false'') '+
    'WHEN ''array'' THEN json(g.value) WHEN ''object'' THEN json(g.value) ELSE g.value END ORDER BY g.key) '+
    'FROM json_each(m.value,''$.grantedBy'') g WHERE '+
    'json_extract('+BoardDoc+',''$.$s.p.members.i[''||m.key||''].$s.p.grantedBy.i[''||g.key||''].t'') IS NOT ''string'' OR '+
    'CASE WHEN substr(g.value,1,5)=''team:'' THEN '+Current('team')+
    ' WHEN substr(g.value,1,4)=''org:'' THEN '+Current('org')+' ELSE 1 END)';
  Document:='wl_sjson(json_set(wl_plain(json('+BoardDoc+')),''$.members'',json(('+
    'SELECT json_group_array(CASE WHEN c.slot IS NOT NULL THEN '+MemberAfterRemoval('m.value','c.kept')+
    ' WHEN m.type IN (''object'',''array'') THEN json(m.value) WHEN m.type=''true'' THEN json(''true'') '+
    'WHEN m.type=''false'' THEN json(''false'') ELSE m.value END ORDER BY m.key) FROM json_each('+BoardDoc+',''$.members'') m '+
    'LEFT JOIN wl_grant_changes c ON c.board=b.rowid AND c.slot=m.key))),json('+BoardDoc+'),''{}'')';
  Result:='CREATE TABLE IF NOT EXISTS _wl_upgrades(name TEXT PRIMARY KEY,binding TEXT NOT NULL) STRICT; '+
    'SELECT CASE WHEN ('+Binding+') IS NULL THEN json(''Group collection changed'') ELSE 1 END; '+
    'CREATE TEMP TABLE wl_grant_changes(board INTEGER,slot INTEGER,kept TEXT,PRIMARY KEY(board,slot)) WITHOUT ROWID; '+
    'WITH pending AS MATERIALIZED (SELECT 1 WHERE NOT EXISTS(SELECT 1 FROM _wl_upgrades '+
    'WHERE name=''stale-group-grants'' AND binding=('+Binding+'))), '+
    'candidates AS MATERIALIZED (SELECT b.rowid AS board,m.key AS slot,'+
    'json_array_length(m.value,''$.grantedBy'') AS total,'+Keep+' AS kept FROM pending CROSS JOIN '+BoardTable+' b '+
    'JOIN json_each('+BoardDoc+',''$.members'') m JOIN '+UserTable+' u ON json_extract('+UserDoc+',''$."_id"'')='+
    'CASE WHEN m.type=''object'' THEN json_extract(m.value,''$.userId'') END '+
    'WHERE json_extract('+UserDoc+',''$.$s.p._id.t'')=''string'' AND json_type('+BoardDoc+',''$.members'')=''array'' '+
    'AND json_extract('+BoardDoc+',''$.$s.p.members.i[''||m.key||''].$s.p.userId.t'')=''string'' '+
    'AND CASE WHEN m.type=''object'' THEN json_type(m.value,''$.grantedBy'')=''array'' '+
    'AND json_array_length(m.value,''$.grantedBy'')>0 ELSE 0 END) '+
    'INSERT INTO wl_grant_changes SELECT board,slot,kept FROM candidates WHERE json_array_length(kept)<total; '+
    'UPDATE '+BoardTable+' AS b SET _ferretdb_sjson=CASE WHEN wl_storage('+QuotedStr(Boards)+
    ')=''blob'' THEN jsonb('+Document+') ELSE '+Document+' END WHERE b.rowid IN (SELECT board FROM wl_grant_changes); '+
    'SELECT CASE WHEN changes()<>(SELECT count(DISTINCT board) FROM wl_grant_changes) '+
    'THEN json(''Skipped group repair'') ELSE 1 END; DROP TABLE temp.wl_grant_changes; '+
    'INSERT INTO _wl_upgrades(name,binding) VALUES(''stale-group-grants'',('+Binding+')) '+
    'ON CONFLICT(name) DO UPDATE SET binding=excluded.binding WHERE binding<>excluded.binding; ';
end;
end.
