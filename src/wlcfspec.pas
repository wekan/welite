unit wlcfspec;
{$mode objfpc}{$H+}{$CODEPAGE UTF8}
interface
uses SysUtils,Classes,fpjson,wlsjson,wldb,wlcfjson;
function SettingsInput(Value:TJSONData;out Settings:TJSONObject):Boolean;
function SettingsLiteral(Settings:TJSONObject;const Name:string):string;
function SettingsRemainder(Settings:TJSONObject):string;
function DropdownScript(Db:TWLDb;const Identity:string;Settings:TJSONObject;out Guards:string;AppendExisting:Boolean=False):string;
function ReplaceDefinitionSettings(Db:TWLDb;const Identity:string;Settings:TJSONObject;out Guards:string):string;
function DropdownRenameScript(Db:TWLDb;const Identity,ItemId,Name:string):string;
function ReadDefinition(Db:TWLDb;const Identity:string):TJSONObject;
function InitializeCardFields(Db:TWLDb;const BoardId,CardId:string):string;
function BoardDefinitionAdminRequired(Db:TWLDb;const BoardId:string):Boolean;
function RenderStringTemplate(Db:TWLDb;const BoardId,CardId,Format,Separator:string;Items:TJSONArray;const DisplayTitle:string=''):string;
implementation
uses jsonparser,wlmodels,wlselscp,wlregex;
function RenderStringTemplate(Db:TWLDb;const BoardId,CardId,Format,Separator:string;Items:TJSONArray;const DisplayTitle:string):string;
const Tokens: array[0..4] of string = ('value','card.title','board.title','list.title','swimlane.title');
var Titles:TWLRows; Item:TJSONData; i, StartAt, EndAt, Cursor, TokenIndex:Integer;
  Token, Name, Text, Part:string; Encoded, Loaded, HasItem, RegexToken:Boolean;

  procedure LoadTitles;
  begin
    if Loaded then Exit;
    Loaded:=True;
    if Db=nil then Exit;
    Titles:=Db.Query('SELECT c.title,b.title,COALESCE(l.title,''''),COALESCE(s.title,''''),l.id IS NOT NULL,s.id IS NOT NULL FROM cards c'+
      ' JOIN boards b ON b.id=c.boardId LEFT JOIN lists l ON l.id=c.listId AND l.boardId=b.id'+
      ' LEFT JOIN swimlanes s ON s.id=c.swimlaneId AND s.boardId=b.id WHERE c.id='+QuotedStr(CardId)+
      ' AND b.id='+QuotedStr(BoardId)+';');
  end;

  function EncodeComponent(const Value:string):string;
  var Ch:Char;
  begin
    Result:='';
    for Ch in Value do
      if Ch in ['A'..'Z','a'..'z','0'..'9','-','_','.','!','~','*','''','(',')'] then Result:=Result+Ch
      else Result:=Result+'%'+IntToHex(Ord(Ch),2);
  end;

  function RegexValue(const Token,Value:string):string;
  var Spec:TJSONObject; Pattern,Replacement,Flags:TJSONData; Output,Options:string;
  begin
    Result:=Token;
    try Spec:=ExactObject(Copy(Token,2,MaxInt)); except Exit; end;
    try
      Pattern:=Spec.Find('regex');
      Replacement:=Spec.Find('replace');
      Flags:=Spec.Find('flags');
      if not (Pattern is TJSONString) or not (Replacement is TJSONString) or
        ((Flags<>nil) and not (Flags is TJSONString)) then Exit;
      Options:=Spec.Get('flags','');
      if TemplateRegexReplace(Value,Pattern.AsString,Options,Replacement.AsString,Output) then Result:=Output;
    finally Spec.Free; end;
  end;

  function TokenEnd(OpenAt:Integer; Regex:Boolean):Integer;
  var k:Integer; InString,Escaped:Boolean; Ch:Char;
  begin
    Result:=0; InString:=False; Escaped:=False;
    for k:=OpenAt+2 to Length(Format) do
    begin
      Ch:=Format[k];
      if Regex and InString then
      begin
        if Escaped then Escaped:=False
        else if Ch=#92 then Escaped:=True
        else if Ch='"' then InString:=False;
      end
      else if Ch='}' then Exit(k)
      else if Ch='{' then Exit
      else if Regex and (Ch='"') then InString:=True;
    end;
  end;

begin
  Result:='';
  if Items=nil then Exit;
  Loaded:=False; HasItem:=False;
  for i:=0 to Items.Count-1 do
  begin
    Item:=Items.Items[i];
    if (Item.JSONType<>jtString) or (Trim(Item.AsString)='') then Continue;
    if HasItem then Result:=Result+Separator;
    HasItem:=True;
    Text:=Item.AsString;
    Cursor:=1;
    StartAt:=1;
    while StartAt<Length(Format) do
    begin
      Token:=Copy(Format,StartAt,2);
      RegexToken:=Token='${';
      if RegexToken or (Token='%{') or (Token='{%') then EndAt:=TokenEnd(StartAt,RegexToken)
      else EndAt:=0;
      if EndAt=0 then
      begin
        Inc(StartAt);
        Continue;
      end;
      Result:=Result+Copy(Format,Cursor,StartAt-Cursor);
      Token:=Copy(Format,StartAt,EndAt-StartAt+1);
      Cursor:=EndAt+1;
      if RegexToken then
      begin
        Result:=Result+RegexValue(Token,Text);
        StartAt:=Cursor;
        Continue;
      end;
      Name:=LowerCase(Copy(Format,StartAt+2,EndAt-StartAt-2));
      Encoded:=Copy(Name,Length(Name)-9,10)='|urlencode';
      if Encoded then SetLength(Name,Length(Name)-10);
      TokenIndex:=0;
      while (TokenIndex<=High(Tokens)) and (Tokens[TokenIndex]<>Name) do Inc(TokenIndex);
      if TokenIndex=0 then Part:=Text
      else if (TokenIndex=1) and (DisplayTitle<>'') then Part:=DisplayTitle
      else if TokenIndex<=High(Tokens) then
      begin
        LoadTitles;
        if (Length(Titles)=1) and ((TokenIndex<3) or (Titles[0][TokenIndex+1]='1')) then
          Part:=Titles[0][TokenIndex-1]
        else begin Part:=Token; Encoded:=False; end;
      end
      else begin Part:=Token; Encoded:=False; end;
      if Encoded then Part:=EncodeComponent(Part);
      Result:=Result+Part;
      StartAt:=Cursor;
    end;
    Result:=Result+Copy(Format,Cursor,MaxInt);
  end;
end;

function Utf16Length(const Text:string):Integer;
var i,N:Integer;B:Byte;
begin
  i:=1;Result:=0;
  while i<=Length(Text) do
  begin
    B:=Ord(Text[i]);N:=1;
    if B>=$f0 then begin N:=4;Inc(Result);end
    else if B>=$e0 then N:=3 else if B>=$c0 then N:=2;
    Inc(Result);Inc(i,N);
  end;
end;
function ValidOpenProjectLink(const Text:string; Parent:Boolean):Boolean;
const Prefix='/api/v3/';
var Tail,Resource,Id:string; Slash,I:Integer;
begin
  Result:=False;
  if Copy(Text,1,Length(Prefix))<>Prefix then Exit;
  Tail:=Copy(Text,Length(Prefix)+1,MaxInt);
  Slash:=Pos('/',Tail);
  if Slash=0 then Exit;
  Resource:=Copy(Tail,1,Slash-1);
  if Parent then
  begin
    if Resource<>'custom_field_items' then Exit;
  end else if (Resource<>'users') and (Resource<>'groups') and
    (Resource<>'placeholder_users') and (Resource<>'versions') and
    (Resource<>'custom_options') and (Resource<>'custom_field_items') then Exit;
  Id:=Copy(Tail,Slash+1,MaxInt);
  if (Length(Id)<1) or (Length(Id)>16) then Exit;
  if not (Id[1] in ['1'..'9']) then Exit;
  for I:=2 to Length(Id) do if not (Id[I] in ['0'..'9']) then Exit;
  Result:=True;
end;
function ValidOpenProjectWeight(const Text:string):Boolean;
var I:Integer;
  function AtChar(const Choices:TSysCharSet):Boolean;
  begin
    Result:=(I<=Length(Text)) and (Text[I] in Choices);
  end;
  function Digits(Limit:Integer):Boolean;
  var Start:Integer;
  begin
    Start:=I;
    while AtChar(['0'..'9']) do Inc(I);
    Result:=(I>Start) and (I-Start<=Limit);
  end;
begin
  Result:=False;I:=1;
  if AtChar(['+','-']) then Inc(I);
  if not Digits(40) then Exit;
  if AtChar(['.']) then
  begin
    Inc(I);
    if not Digits(40) then Exit;
  end;
  if AtChar(['e','E']) then
  begin
    Inc(I);
    if AtChar(['+','-']) then Inc(I);
    if not Digits(4) then Exit;
  end;
  Result:=I>Length(Text);
end;
function ValidDropdownMetadata(Item:TJSONObject):Boolean;
var I:Integer; Key:string; Field:TJSONData;
begin
  Result:=False;
  for I:=0 to Item.Count-1 do
  begin
    Key:=Item.Names[I];Field:=Item.Items[I];
    if (Key='_id') or (Key='name') then Continue;
    if Key='openProjectUnweighted' then
    begin
      if Field.JSONType<>jtBoolean then Exit;
      Continue;
    end;
    if Field.JSONType<>jtString then Exit;
    if Pos(#0,Field.AsString)>0 then Exit;
    case Key of
      'openProjectLabel','openProjectShort':
        if Utf16Length(Field.AsString)>500 then Exit;
      'openProjectParentHref','openProjectHref':
        if not ValidOpenProjectLink(Field.AsString,Key='openProjectParentHref') then Exit;
      'openProjectWeight':
        if not ValidOpenProjectWeight(Field.AsString) then Exit;
      else Exit;
    end;
  end;
  Result:=True;
end;
function DropdownMetadata(Item:TJSONObject):TJSONObject;
begin
  Result:=TJSONObject(Item.Clone);
  Result.Delete('_id');Result.Delete('name');
end;

function SettingsInput(Value:TJSONData;out Settings:TJSONObject):Boolean;
const Strings:array[0..9] of string=('currencyCode','stringtemplateFormat','stringtemplateSeparator',
  'jiraTimeField','jiraEstimateFieldId','jiraEstimateUnit','openProjectChoiceBinding',
  'openProjectEmptyChoiceResource','openProjectCommentKey','openProjectScalarType');
const Booleans:array[0..5] of string=('jiraDateOnly','jiraDateTime','openProjectDateOnly',
  'openProjectDerivedDate','openProjectLink','openProjectFormattable');
var Data,Item:TJSONData;Text,Number:string;i,j:Integer;Seen:TStringList;
begin
  Result:=False;Settings:=nil;
  try
    try
      if Value=nil then Settings:=TJSONObject.Create
      else if Value is TJSONObject then Settings:=TJSONObject(Value.Clone)
      else if Value.JSONType=jtString then Settings:=ExactObject(Value.AsString)
      else Exit;
      // Reuse strict recursive UTF-8, key, finite-number and depth validation.
      TypedDocument('{"settings":'+Settings.AsJSON+'}','','{}');
      Data:=Settings.Find('dropdownItems');
      if Data<>nil then
      begin
        if not (Data is TJSONArray) then Exit;
        Seen:=TStringList.Create;
        try
          Seen.CaseSensitive:=True;
          for i:=0 to Data.Count-1 do
          begin
            Item:=Data.Items[i];
            if not (Item is TJSONObject) or not ValidDropdownMetadata(TJSONObject(Item)) then Exit;
            if not (TJSONObject(Item).Find('_id') is TJSONString) or
              not (TJSONObject(Item).Find('name') is TJSONString) then Exit;
            Text:=TJSONObject(Item).Get('_id','');
            if (Text='') or (Pos(#0,Text)>0) or (Seen.IndexOf(Text)>=0) then Exit;
            Seen.Add(Text);Text:=TJSONObject(Item).Get('name','');
            if (Trim(Text)='') or (Pos(#0,Text)>0) then Exit;
          end;
        finally Seen.Free;end;
      end;
      for i:=0 to High(Booleans) do
      begin
        Data:=Settings.Find(Booleans[i]);
        if (Data<>nil) and (Data.JSONType<>jtBoolean) then Exit;
      end;
      for i:=0 to High(Strings) do
      begin
        Data:=Settings.Find(Strings[i]);if Data=nil then Continue;
        if Data.JSONType<>jtString then Exit;
        Text:=Data.AsString;if Pos(#0,Text)>0 then Exit;
        if Strings[i]='jiraTimeField' then
          if (Text<>'original') and (Text<>'remaining') then Exit;
        if Strings[i]='jiraEstimateFieldId' then
        begin
          if (Copy(Text,1,12)<>'customfield_') or (Length(Text)<13) or (Length(Text)>32) then Exit;
          for j:=13 to Length(Text) do if not (Text[j] in ['0'..'9']) then Exit;
        end;
        if (Strings[i]='jiraEstimateUnit') and (Utf16Length(Text)>80) then Exit;
        if Strings[i]='openProjectChoiceBinding' then
        begin
          if Length(Text)<>64 then Exit;
          for j:=1 to Length(Text) do if not (Text[j] in ['a'..'f','0'..'9']) then Exit;
        end;
        if Strings[i]='openProjectEmptyChoiceResource' then
          if (Text<>'principals') and (Text<>'versions') and
            (Text<>'custom_field_items') and (Text<>'custom_options') then Exit;
        if Strings[i]='openProjectScalarType' then
          if (Text<>'Integer') and (Text<>'Float') and (Text<>'Boolean') and
            (Text<>'String') and (Text<>'DateTime') then Exit;
        if Strings[i]='openProjectCommentKey' then
        begin
          if Copy(Text,1,11)='customField' then Number:=Copy(Text,12,MaxInt)
          else if Copy(Text,1,13)='customComment' then Number:=Copy(Text,14,MaxInt)
          else Exit;
          if (Length(Number)<1) or (Length(Number)>16) then Exit;
          if not (Number[1] in ['1'..'9']) then Exit;
          for j:=2 to Length(Number) do if not (Number[j] in ['0'..'9']) then Exit;
        end;
      end;
      Result:=True;
    except Result:=False;end;
  finally if not Result then FreeAndNil(Settings);end;
end;
function SettingsLiteral(Settings:TJSONObject;const Name:string):string;
var Value:TJSONData;
begin
  Value:=Settings.Find(Name);if Value=nil then Exit('NULL');Result:=QuotedStr(Value.AsString);
end;
function SettingsRemainder(Settings:TJSONObject):string;
var CopyValue:TJSONObject;
begin
  CopyValue:=TJSONObject(Settings.Clone);
  try
    CopyValue.Delete('currencyCode');CopyValue.Delete('stringtemplateFormat');CopyValue.Delete('stringtemplateSeparator');CopyValue.Delete('dropdownItems');
    Result:=QuotedStr(CopyValue.AsJSON);
  finally CopyValue.Free;end;
end;
function DropdownScript(Db:TWLDb;const Identity:string;Settings:TJSONObject;out Guards:string;AppendExisting:Boolean):string;
var Items:TJSONData;Rows:TWLRows;Scope:TSelectionScope;Specs:TJSONArray;Spec:TJSONObject;
  TableName,Doc,Match,Expression,SpecText:string;i:Integer;Shared:Boolean;Command,Metadata:TJSONObject;
  function Q(const Text:string):string;
  begin Result:=QuotedStr(Text);end;
begin
  Result:='';Guards:='';Shared:=False;Items:=Settings.Find('dropdownItems');if Items=nil then Exit;
  Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''custom_fields'';');
  if Length(Rows)<>1 then raise Exception.Create('Missing definition source');
  if Rows[0][0]='table' then
    Result:='UPDATE custom_fields SET dropdownItemsPresent=1 WHERE id='+Q(Identity)+'; '
  else if Rows[0][0]='view' then
  begin
    Shared:=True;Scope:=TSelectionScope.Create(Db);Specs:=nil;
    try
      Scope.StringField('custom_field_dropdown_items','id');
      for i:=0 to Scope.Bindings.Count-1 do Guards:=Guards+Scope.Bindings[i];
      Rows:=Db.Query('SELECT table_name FROM _wl_models WHERE name=''custom_fields'';');
      if Length(Rows)<>1 then raise Exception.Create('Ambiguous definition source');
      TableName:='"'+StringReplace(Rows[0][0],'"','""',[rfReplaceAll])+'"';
      Specs:=TJSONArray(GetJSON(RelationJson));Spec:=nil;
      for i:=0 to Specs.Count-1 do if Specs.Objects[i].Get('table','')='custom_field_dropdown_items' then Spec:=Specs.Objects[i];
      if Spec=nil then raise Exception.Create('Missing dropdown descriptor');
      SpecText:=Spec.AsJSON;Doc:='"_ferretdb_sjson"';
      Match:='json_type('+Doc+',''$._id'')=''text'' AND json_extract('+Doc+',''$._id'')='+Q(Identity)+
        ' AND json_extract('+Doc+',''$.$s.p._id.t'')=''string''';
      Expression:='wl_relation(json('+Doc+'),''{"op":"init","old":{},"values":{}}'','+Q(Spec.AsJSON)+')';
      if not AppendExisting then Result:=Guards+'SELECT CASE WHEN (SELECT count(*) FROM '+TableName+' WHERE json_extract('+Doc+',''$._id'')='+Q(Identity)+')=1 AND '+
        '(SELECT count(*) FROM '+TableName+' WHERE '+Match+')=1 '+
        'THEN 1 ELSE json(''Ambiguous dropdown parent'') END; UPDATE '+TableName+' SET '+Doc+'=CASE WHEN wl_storage('+Q(Rows[0][0])+')=''blob'' '+
        'THEN jsonb('+Expression+') ELSE '+Expression+' END WHERE '+Match+'; ';
    finally Specs.Free;Scope.Free;end;
  end else raise Exception.Create('Invalid definition source');
  for i:=0 to Items.Count-1 do
    if Shared then
    begin
      Command:=TJSONObject.Create(['op','append','old',TJSONObject.Create,'values',
        TJSONObject.Create(['id',TJSONObject(Items.Items[i]).Get('_id',''),'name',TJSONObject(Items.Items[i]).Get('name','')])]);
      try
        Metadata:=DropdownMetadata(TJSONObject(Items.Items[i]));
        if Metadata.Count=0 then Metadata.Free else Command.Add('metadata',Metadata);
        Expression:='wl_relation(json('+Doc+'),'+Q(Command.AsJSON)+','+Q(SpecText)+')';
      finally Command.Free;end;
      Result:=Result+'UPDATE '+TableName+' SET '+Doc+'=CASE WHEN wl_storage('+Q(Rows[0][0])+')=''blob'' '+
        'THEN jsonb('+Expression+') ELSE '+Expression+' END WHERE '+Match+'; ';
    end
    else
    begin
      Expression:=IntToStr(i);
      if AppendExisting then Expression:='(SELECT COALESCE(MAX(sort),-1)+1 FROM custom_field_dropdown_items WHERE customFieldId='+Q(Identity)+')';
      Metadata:=DropdownMetadata(TJSONObject(Items.Items[i]));
      try
        Result:=Result+'INSERT INTO custom_field_dropdown_items(customFieldId,id,name,sort,metadata_json) VALUES('+
          Q(Identity)+','+Q(TJSONObject(Items.Items[i]).Get('_id',''))+','+Q(TJSONObject(Items.Items[i]).Get('name',''))+','+Expression+','+Q(Metadata.AsJSON)+'); ';
      finally Metadata.Free;end;
    end;
end;
function InitializeCardFields(Db:TWLDb;const BoardId,CardId:string):string;
var Scope:TSelectionScope;Rows:TWLRows;Flags,Source:string;i:Integer;
begin
  Scope:=TSelectionScope.Create(Db);
  try
    Flags:='(automaticallyOnCard=1 OR alwaysOnCard=1)';
    Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''custom_fields'';');
    if Length(Rows)<>1 then raise Exception.Create('Missing definition source');
    if Rows[0][0]='view' then
    begin
      Rows:=Db.Query('SELECT table_name FROM _wl_models WHERE name=''custom_fields'';');
      if Length(Rows)<>1 then raise Exception.Create('Ambiguous definition source');
      Source:='"'+StringReplace(Rows[0][0],'"','""',[rfReplaceAll])+'"';
      Flags:='EXISTS(SELECT 1 FROM '+Source+' f WHERE json_extract(f._ferretdb_sjson,''$._id'')=custom_fields.id AND '+
        '(json_type(f._ferretdb_sjson,''$.automaticallyOnCard'')=''true'' OR json_type(f._ferretdb_sjson,''$.alwaysOnCard'')=''true''))';
    end
    else if Rows[0][0]<>'table' then raise Exception.Create('Invalid definition source');
    Result:='INSERT INTO card_custom_field_values(cardId,customFieldId,value) SELECT '+QuotedStr(CardId)+',id,NULL '+
      'FROM custom_fields WHERE '+Flags+' AND '+Scope.StringField('custom_fields','id')+
      ' AND EXISTS(SELECT 1 FROM custom_field_boards WHERE customFieldId=custom_fields.id AND boardId='+QuotedStr(BoardId)+
      ' AND '+Scope.StringField('custom_field_boards','boardId')+') ORDER BY id COLLATE BINARY; ';
    for i:=0 to Scope.Bindings.Count-1 do Result:=Scope.Bindings[i]+Result;
  finally Scope.Free;end;
end;

function ReplaceDefinitionSettings(Db:TWLDb;const Identity:string;Settings:TJSONObject;out Guards:string):string;
var Rows:TWLRows;Scope:TSelectionScope;TableName,Doc,Expression,Init:string;i:Integer;
begin
  Guards:='';
  Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''custom_fields'';');
  if Length(Rows)<>1 then raise Exception.Create('Missing definition source');
  if Rows[0][0]='table' then
  begin
    Result:='UPDATE custom_fields SET currencyCode='+SettingsLiteral(Settings,'currencyCode')+
      ',stringtemplateFormat='+SettingsLiteral(Settings,'stringtemplateFormat')+
      ',stringtemplateSeparator='+SettingsLiteral(Settings,'stringtemplateSeparator')+
      ',settings_json='+SettingsRemainder(Settings)+',dropdownItemsPresent=0 WHERE id='+QuotedStr(Identity)+'; '+
      'DELETE FROM custom_field_dropdown_items WHERE customFieldId='+QuotedStr(Identity)+'; ';
    Exit(Result+DropdownScript(Db,Identity,Settings,Init));
  end;
  if Rows[0][0]<>'view' then raise Exception.Create('Invalid definition source');
  Scope:=TSelectionScope.Create(Db);
  try
    Scope.StringField('custom_fields','id');
    for i:=0 to Scope.Bindings.Count-1 do Guards:=Guards+Scope.Bindings[i];
    Rows:=Db.Query('SELECT table_name FROM _wl_models WHERE name=''custom_fields'';');
    if Length(Rows)<>1 then raise Exception.Create('Ambiguous definition source');
    TableName:='"'+StringReplace(Rows[0][0],'"','""',[rfReplaceAll])+'"';
    Doc:='json(_ferretdb_sjson)';
    Expression:='wl_sjson(json_set(wl_plain('+Doc+'),''$.settings'',json('+QuotedStr(Settings.AsJSON)+')),'+Doc+',''{}'')';
    Result:='UPDATE '+TableName+' SET _ferretdb_sjson=CASE WHEN wl_storage('+QuotedStr(Rows[0][0])+')=''blob'' THEN jsonb('+Expression+
      ') ELSE '+Expression+' END WHERE json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(Identity)+'; ';
  finally Scope.Free;end;
end;

// The caller pins typed parent/item scope and model bindings around this write.
function DropdownRenameScript(Db:TWLDb;const Identity,ItemId,Name:string):string;
var Rows:TWLRows;Specs:TJSONArray;Command:TJSONObject;i:Integer;Expression,TableName,SpecText:string;
begin
  Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''custom_fields'';');
  if Length(Rows)<>1 then raise Exception.Create('Missing definition source');
  if Rows[0][0]='table' then Exit('UPDATE custom_field_dropdown_items SET name='+QuotedStr(Name)+
    ' WHERE customFieldId='+QuotedStr(Identity)+' AND id='+QuotedStr(ItemId)+'; ');
  if Rows[0][0]<>'view' then raise Exception.Create('Invalid definition source');
  Rows:=Db.Query('SELECT table_name FROM _wl_models WHERE name=''custom_fields'';');
  if Length(Rows)<>1 then raise Exception.Create('Ambiguous definition source');
  TableName:='"'+StringReplace(Rows[0][0],'"','""',[rfReplaceAll])+'"';
  Specs:=TJSONArray(GetJSON(RelationJson));SpecText:='';
  try
    for i:=0 to Specs.Count-1 do if Specs.Objects[i].Get('table','')='custom_field_dropdown_items' then SpecText:=Specs.Objects[i].AsJSON;
  finally Specs.Free;end;
  if SpecText='' then raise Exception.Create('Missing dropdown descriptor');
  Command:=TJSONObject.Create(['op','update','old',TJSONObject.Create(['_id',ItemId]),'values',TJSONObject.Create(['name',Name])]);
  try Expression:='wl_relation(json(_ferretdb_sjson),'+QuotedStr(Command.AsJSON)+','+QuotedStr(SpecText)+')';finally Command.Free;end;
  Result:='UPDATE '+TableName+' SET _ferretdb_sjson=CASE WHEN wl_storage('+QuotedStr(Rows[0][0])+')=''blob'' THEN jsonb('+Expression+') ELSE '+Expression+
    ' END WHERE json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(Identity)+'; '+
    'SELECT CASE WHEN (SELECT count(*) FROM '+TableName+' p,json_each(json_extract(p._ferretdb_sjson,''$.settings.dropdownItems'')) e '+
    'WHERE json_extract(p._ferretdb_sjson,''$._id'')='+QuotedStr(Identity)+
    ' AND json_extract(e.value,''$._id'')='+QuotedStr(ItemId)+' AND json_type(e.value,''$.name'')=''text'' '+
    'AND json_extract(e.value,''$.name'')='+QuotedStr(Name)+
    ' AND json_extract(p._ferretdb_sjson,''$.$s.p.settings.$s.p.dropdownItems.i[''||e.key||''].$s.p.name.t'')=''string'')=1 '+
    'THEN 1 ELSE json(''Dropdown name type changed'') END; ';
end;
function DefinitionSettings(const Stored:string;const Columns,Nulls:array of string):TJSONObject;
const Keys:array[0..2] of string=('currencyCode','stringtemplateFormat','stringtemplateSeparator');
var i:Integer;
begin
  Result:=ExactObject(Stored);
  try
    for i:=0 to High(Keys) do
    begin
      if Result.Find(Keys[i])<>nil then raise Exception.Create('Shadowed setting');
      if Nulls[i]='0' then Result.Add(Keys[i],Columns[i]);
    end;
    if Result.Find('dropdownItems')<>nil then raise Exception.Create('Shadowed dropdown');
  except Result.Free;raise;end;
end;
type
  TDefinitionScan=class
    Shared,SeenHeader,AdminRequired:Boolean;
    procedure ReadRow(const Row:TWLRow);
  end;
procedure TDefinitionScan.ReadRow(const Row:TWLRow);
var Doc:TJSONObject;Flag:TJSONData;Width:Integer;
begin
  Width:=11;if Shared then Width:=3;
  if not SeenHeader then
  begin
    if (Length(Row)<>Width) or (Row[0]<>'ok') then raise Exception.Create('Missing definition batch');
    SeenHeader:=True;Exit;
  end;
  if Length(Row)<>Width then raise Exception.Create('Invalid definition batch');
  if Shared then
  begin
    if Row[1]<>'1' then raise Exception.Create('Ambiguous definition');
    // Inspect storage truth before JSON Date/special-double null conversion.
    Doc:=ExactObject(PlainDocument(Row[2]));
    try
      Flag:=Doc.Find('adminOnly');
      if (Flag<>nil) and (Flag.JSONType<>jtNull) then
      begin
        if Flag.JSONType<>jtBoolean then raise Exception.Create('Invalid definition flag');
        AdminRequired:=AdminRequired or Flag.AsBoolean;
      end;
    finally Doc.Free;end;
  end
  else
  begin
    if Row[9]<>'1' then raise Exception.Create('Ambiguous definition');
    if (Row[10]<>'integer') or ((Row[1]<>'0') and (Row[1]<>'1')) then
      raise Exception.Create('Invalid definition flag');
    Doc:=DefinitionSettings(Row[2],[Row[3],Row[4],Row[5]],[Row[6],Row[7],Row[8]]);
    Doc.Free;AdminRequired:=AdminRequired or (Row[1]='1');
  end;
end;
function BoardDefinitionAdminRequired(Db:TWLDb;const BoardId:string):Boolean;
var Rows:TWLRows;Name,Binding,Match,Sql,Kind:string;Reader:TDefinitionScan;
begin
  Result:=False;
  Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''custom_fields'';');
  if Length(Rows)<>1 then raise Exception.Create('Missing definition source');
  Kind:=Rows[0][0];
  if Kind='view' then
  begin
    Rows:=Db.Query('SELECT m.table_name FROM _wl_models m JOIN _ferretdb_collections c ON c.table_name=m.table_name '+
      'WHERE m.name=''custom_fields'' AND c.name=''customFields'';');
    if Length(Rows)<>1 then raise Exception.Create('Missing definition ownership');
    Name:='"'+StringReplace(Rows[0][0],'"','""',[rfReplaceAll])+'"';
    Binding:='(SELECT count(*) FROM _wl_models m JOIN _ferretdb_collections c ON c.table_name=m.table_name '+
      'WHERE m.name=''custom_fields'' AND c.name=''customFields'')=1 AND '+
      '(SELECT count(*) FROM _wl_models m JOIN _ferretdb_collections c ON c.table_name=m.table_name '+
      'WHERE m.name=''custom_fields'' AND c.name=''customFields'' AND m.table_name='+QuotedStr(Rows[0][0])+')=1';
    // Preserve quoted-text lookup semantics without CAST comparison affinity.
    Match:=' FROM '+Name+' s WHERE json_extract(s._ferretdb_sjson,''$."_id"'')=(CAST(v.id AS TEXT)||'''')';
    Sql:='SELECT CASE WHEN '+Binding+' THEN ''ok'' ELSE json(''Stale definition source'') END,''0'','''' '+
      'UNION ALL SELECT v.id,(SELECT count(*)'+Match+'),(SELECT json(s._ferretdb_sjson)'+Match+' LIMIT 1) '+
      'FROM (SELECT DISTINCT f.id FROM custom_fields f JOIN custom_field_boards x ON x.customFieldId=f.id '+
      'WHERE x.boardId='+QuotedStr(BoardId)+') v;';
  end
  else if Kind='table' then
  begin
    Sql:='SELECT ''ok'','''','''','''','''','''','''','''','''','''','''' UNION ALL '+
      'SELECT f.id,f.adminOnly,f.settings_json,f.currencyCode,f.stringtemplateFormat,f.stringtemplateSeparator,'+
      'f.currencyCode IS NULL,f.stringtemplateFormat IS NULL,f.stringtemplateSeparator IS NULL,'+
      '(SELECT count(*) FROM custom_fields q WHERE q.id=f.id),typeof(f.adminOnly) FROM custom_fields f '+
      'WHERE f.id IN (SELECT customFieldId FROM custom_field_boards WHERE boardId='+QuotedStr(BoardId)+');';
  end else raise Exception.Create('Invalid definition source');
  Reader:=TDefinitionScan.Create;
  try
    Reader.Shared:=Kind='view';
    if not Db.Scan(Sql,@Reader.ReadRow) or not Reader.SeenHeader then
      raise Exception.Create('Invalid definition batch');
    Result:=Reader.AdminRequired;
  finally Reader.Free;end;
end;
function ReadDefinition(Db:TWLDb;const Identity:string):TJSONObject;
const Flags:array[0..6] of string=('showOnCard','automaticallyOnCard','alwaysOnCard','showLabelOnMiniCard','showSumAtTopOfList','readOnly','adminOnly');
var Option:TJSONObject;Rows,Children:TWLRows;Settings:TJSONObject;Boards,Items:TJSONArray;TypeName:string;i:Integer;
begin
  Result:=nil;Settings:=nil;Boards:=nil;Items:=nil;
  Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''custom_fields'';');
  if Length(Rows)<>1 then raise Exception.Create('Missing definition source');
  TypeName:=Rows[0][0];
  if TypeName='view' then Exit(DocumentJson(ReadModelSjson(Db,'custom_fields','customFields',Identity)));
  if TypeName<>'table' then raise Exception.Create('Invalid definition source');
  Rows:=Db.Query('SELECT id,name,type,showOnCard,automaticallyOnCard,alwaysOnCard,showLabelOnMiniCard,showSumAtTopOfList,'+
    'readOnly,adminOnly,createdAt,modifiedAt,currencyCode,stringtemplateFormat,stringtemplateSeparator,settings_json,'+
    'currencyCode IS NULL,stringtemplateFormat IS NULL,stringtemplateSeparator IS NULL,dropdownItemsPresent,typeof(dropdownItemsPresent) FROM custom_fields WHERE id='+QuotedStr(Identity)+';');
  if Length(Rows)=0 then Exit;
  if (Length(Rows)<>1) or (Length(Rows[0])<>21) then raise Exception.Create('Ambiguous definition');
  try
    try
      Settings:=DefinitionSettings(Rows[0][15],[Rows[0][12],Rows[0][13],Rows[0][14]],
        [Rows[0][16],Rows[0][17],Rows[0][18]]);
      Children:=Db.Query('SELECT id,name,COALESCE(metadata_json,''{}'') FROM custom_field_dropdown_items WHERE customFieldId='+QuotedStr(Identity)+' ORDER BY sort,id;');
      if (Rows[0][20]<>'integer') or ((Rows[0][19]<>'0') and (Rows[0][19]<>'1')) then raise Exception.Create('Invalid dropdown presence');
      if (Length(Children)>0) or (Rows[0][19]='1') then
      begin
        Items:=TJSONArray.Create;
        for i:=0 to High(Children) do
        begin
          Option:=ExactObject(Children[i][2]);
          Items.Add(Option);
          Option.Delete('_id');Option.Delete('name');
          Option.Add('_id',Children[i][0]);Option.Add('name',Children[i][1]);
        end;
        Settings.Add('dropdownItems',Items);Items:=nil;
      end;
      Result:=TJSONObject.Create(['_id',Rows[0][0],'name',Rows[0][1],'type',Rows[0][2]]);
      for i:=0 to High(Flags) do Result.Add(Flags[i],StrToIntDef(Rows[0][3+i],0)<>0);
      if Rows[0][10]<>'' then Result.Add('createdAt',Rows[0][10]);
      if Rows[0][11]<>'' then Result.Add('modifiedAt',Rows[0][11]);
      Result.Add('settings',Settings);Settings:=nil;
      Boards:=TJSONArray.Create;Children:=Db.Query('SELECT boardId FROM custom_field_boards WHERE customFieldId='+QuotedStr(Identity)+' ORDER BY boardId;');
      for i:=0 to High(Children) do Boards.Add(Children[i][0]);Result.Add('boardIds',Boards);Boards:=nil;
    except FreeAndNil(Result);raise;end;
  finally Items.Free;Boards.Free;Settings.Free;end;
end;
end.
