unit wlreact;
{$mode objfpc}{$H+}
interface
uses fpjson;
const NativeReactionSchema='CREATE TABLE IF NOT EXISTS _wl_comment_reactions('+
  'commentId TEXT NOT NULL REFERENCES card_comments(id) ON DELETE CASCADE,'+
  'code TEXT NOT NULL,userId TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,'+
  'PRIMARY KEY(commentId,code,userId)); ';

// models/lib/importedReactions.js and models/cardCommentReactions.js
function ReactionCodepoint(Entry:TJSONObject):string;
function ReactionEmoji(const Encoded:string):string;
function MappedReactions(Source:TJSONData; Members:TJSONObject; out Unknown, Unmapped:Int64):TJSONArray;

function ReactionMembersSql(const Storage,BoardId,CardId,CommentId:string):string;
function CardReactionMembersSql(const Storage,BoardId,CardId:string):string;

implementation
uses SysUtils, Math;

// Both mail and issue export must select the same typed relationship.
// A BSON regex can have exactly the same JSON text as a real user ID.
function CardReactionMembersSql(const Storage,BoardId,CardId:string):string;
var TableName,Doc,Meta:string;
begin
  Result:='SELECT NULL AS code,NULL AS person,NULL AS seq,NULL AS commentId WHERE 0';
  if (BoardId='') or (CardId='') or
    (Pos(#0,Storage+BoardId+CardId)>0) then Exit;
  if Storage='' then
    Exit('SELECT r.code,r.userId AS person,r.rowid AS seq,r.commentId FROM _wl_comment_reactions r '+
      'JOIN card_comments c ON c.id=r.commentId WHERE c.boardId='+QuotedStr(BoardId)+
      ' AND c.cardId='+QuotedStr(CardId));
  TableName:='"'+StringReplace(Storage,'"','""',[rfReplaceAll])+'"';
  Doc:='d._ferretdb_sjson';
  Meta:='''$.$s.p.reactions.i[''||r.key||''].$s.p.';
  Result:='SELECT json_extract(r.value,''$.reactionCodepoint'') AS code,u.value AS person,'+
    'json_extract('+Doc+',''$.cardCommentId'') AS commentId,'+
    'row_number() OVER (ORDER BY d.rowid,r.key,u.key) AS seq '+
    'FROM '+TableName+' d,json_each('+Doc+',''$.reactions'') r,'+
    'json_each(CASE WHEN r.type=''object'' THEN r.value END,''$.userIds'') u '+
    'WHERE json_extract('+Doc+',''$.boardId'')='+QuotedStr(BoardId)+
    ' AND json_extract('+Doc+',''$.cardId'')='+QuotedStr(CardId)+
    ' AND json_type('+Doc+',''$.cardCommentId'')=''text'''+
    ' AND json_extract('+Doc+',''$.$s.p.boardId.t'')=''string'''+
    ' AND json_extract('+Doc+',''$.$s.p.cardId.t'')=''string'''+
    ' AND json_extract('+Doc+',''$.$s.p.cardCommentId.t'')=''string'''+
    ' AND json_extract('+Doc+',''$.$s.p.reactions.t'')=''array'''+
    ' AND r.type=''object'' AND typeof(r.key)=''integer'' AND typeof(u.key)=''integer'''+
    ' AND json_extract('+Doc+','+Meta+'reactionCodepoint.t'')=''string'''+
    ' AND json_extract('+Doc+','+Meta+'userIds.t'')=''array'''+
    ' AND json_extract('+Doc+','+Meta+'userIds.i[''||u.key||''].t'')=''string'''+
    ' AND u.type=''text'' AND u.value<>'''' AND instr(u.value,char(0))=0';
end;


function ReactionMembersSql(const Storage,BoardId,CardId,CommentId:string):string;
begin
  Result:='SELECT code,person,seq FROM ('+CardReactionMembersSql(Storage,BoardId,CardId)+') WHERE ';
  if (CommentId='') or (Pos(#0,CommentId)>0) then Exit(Result+'0');
  Result:=Result+'commentId='+QuotedStr(CommentId);
end;

function ValidPoint(Code:Integer):Boolean;
begin
  Result:=(Code>=1000) and (Code<=999999) and ((Code<$D800) or (Code>$DFFF));
end;

function ReactionEmoji(const Encoded:string):string;
var I,Code:Integer; Pair:UnicodeString;
begin
  Result:='';
  if (Length(Encoded)<7) or (Length(Encoded)>9) or (Copy(Encoded,1,2)<>'&#') or
     (Encoded[Length(Encoded)]<>';') then Exit;
  Code:=0;
  for I:=3 to Length(Encoded)-1 do
  begin
    if not (Encoded[I] in ['0'..'9']) then Exit;
    Code:=Code*10+Ord(Encoded[I])-Ord('0');
  end;
  if not ValidPoint(Code) or (Encoded[3]='0') then Exit;
  if Code<$10000 then Pair:=WideChar(Code)
  else
  begin
    Dec(Code,$10000); SetLength(Pair,2);
    Pair[1]:=WideChar($D800+(Code shr 10));
    Pair[2]:=WideChar($DC00+(Code and $3FF));
  end;
  Result:=UTF8Encode(Pair);
end;

function ReactionCodepoint(Entry:TJSONObject):string;
var Code,I,N:Integer; Emoji:UnicodeString; Key:string; Part:TJSONData;
begin
  Result:='';
  Part:=Entry.Find('emoji');
  if (Part is TJSONString) and (Part.AsString<>'') then
  begin
    Emoji:=UTF8Decode(Part.AsString);
    N:=0;
    for I:=1 to Length(Emoji) do
      if (Ord(Emoji[I])<>$FE0E) and (Ord(Emoji[I])<>$FE0F) then
      begin
        Inc(N);
        if N>2 then Exit;
        Emoji[N]:=Emoji[I];
      end;
    if N=1 then Code:=Ord(Emoji[1])
    else if (N=2) and (Ord(Emoji[1])>=$D800) and (Ord(Emoji[1])<=$DBFF) and
      (Ord(Emoji[2])>=$DC00) and (Ord(Emoji[2])<=$DFFF) then
      Code:=$10000+(Ord(Emoji[1])-$D800)*1024+Ord(Emoji[2])-$DC00
    else Exit;
  end
  else
  begin
    Part:=Entry.Find('name');
    if not (Part is TJSONString) then Exit;
    Key:=LowerCase(Trim(Part.AsString));
    if Copy(Key,1,1)=':' then Delete(Key,1,1);
    if (Key<>'') and (Key[Length(Key)]=':') then Delete(Key,Length(Key),1);
    case Key of
      {$I tpl/reactions.inc}
      else Exit;
    end;
  end;
  if ValidPoint(Code) then Result:='&#'+IntToStr(Code)+';';
end;

function MappedReactions(Source:TJSONData; Members:TJSONObject; out Unknown, Unmapped:Int64):TJSONArray;
var Entry:TJSONObject; Authors,Value,User:TJSONData; Ids:TJSONArray;
    Code,Key:string; I,J,K,Count,Valid:Integer; Seen,Groups:TJSONObject;
begin
  Unknown:=0; Unmapped:=0; Result:=TJSONArray.Create;
  if not (Source is TJSONArray) then Exit;
  Groups:=TJSONObject.Create;
  try
    for I:=0 to Source.Count-1 do
    begin
      if not (Source.Items[I] is TJSONObject) then Continue;
      Entry:=TJSONObject(Source.Items[I]);
      Code:=ReactionCodepoint(Entry);
      Authors:=Entry.Find('authors');
      Valid:=0;
      Seen:=TJSONObject.Create;
      try
        if Authors is TJSONArray then
          for J:=0 to Authors.Count-1 do
          begin
            Value:=Authors.Items[J];
            if not (Value.JSONType in [jtString,jtNumber]) then Continue;
            Key:=Value.AsString;
            if (Key='') or (Pos(#0,Key)>0) then Continue;
            Inc(Valid);
            if (Code='') or (Members=nil) then Continue;
            User:=Members.Find(Key);
            if not (User is TJSONString) or (User.AsString='') or (Pos(#0,User.AsString)>0) then Continue;
            if Seen.Find(User.AsString)=nil then Seen.Add(User.AsString,True);
          end;
        Count:=Valid;
        Value:=Entry.Find('count');
        if (Value<>nil) and (Value.JSONType in [jtString,jtNumber]) then
          Count:=Max(Valid,StrToIntDef(Value.AsString,0));
        if Code='' then begin Inc(Unknown,Count); Continue; end;
        Inc(Unmapped,Count-Seen.Count);
        if Seen.Count=0 then Continue;
        if Groups.Find(Code)=nil then Groups.Add(Code,TJSONObject.Create);
        for K:=0 to Seen.Count-1 do
          if Groups.Objects[Code].Find(Seen.Names[K])=nil then Groups.Objects[Code].Add(Seen.Names[K],True);
      finally Seen.Free; end;
    end;
    for I:=0 to Groups.Count-1 do
    begin
      Ids:=TJSONArray.Create;
      Result.Add(TJSONObject.Create(['reactionCodepoint',Groups.Names[I],'userIds',Ids]));
      Entry:=Groups.Objects[Groups.Names[I]];
      for J:=0 to Entry.Count-1 do Ids.Add(Entry.Names[J]);
    end;
  finally Groups.Free;end;
end;

end.
