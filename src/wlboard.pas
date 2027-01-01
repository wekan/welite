unit wlboard;
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}
interface
uses SysUtils, Classes, HTTPDefs, fpjson, jsonparser, wldb, wlauth, wltenant,
  wlhtml, wli18n, wlcolors, wlmove, wlaccess, wldesign, wlenhanc, wlbrowse;
function CommentReactionsHtml(const Counts:TWLRows;Words:TWLTranslator;const CommentId,Action,Hidden:string;CanComment:Boolean):string;
function MiniCardFieldsInSnapshot(Db:TWLDb;const S:TWLSession;const BoardId,CardId:string;Words:TWLTranslator):string;
function BoardListHtml(Db:TWLDb; const S:TWLSession; const LanguageTag:string=''):string;
function BoardHtml(Db:TWLDb; const BoardId:string; const S:TWLSession; const Dir:string; X:Integer=1; Y:Integer=1; AllItems:Boolean=False; const OriginWidget:string=''; const OriginPath:string='';const LanguageTag:string='';const ExpandedList:string='';const SubtaskCard:string='';const HeaderNavigation:string='';Columns:Integer=6;VisibleRows:Integer=4;const ViewCommand:string=''):string;
function BoardMoveDirection(Db:TWLDb;const S:TWLSession;Request:TRequest;out Rtl:Boolean):Boolean;
procedure BoardEndpoint(aRequest:TRequest; aResponse:TResponse);
procedure BoardCalendarEndpoint(Request:TRequest;Response:TResponse);
procedure BoardCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardSwimlaneCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardListCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardCardCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardCardUpdateEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardCommentCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardChecklistCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardChecklistItemEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardCardEndpoint(aRequest:TRequest; aResponse:TResponse);
procedure BoardAttachmentsEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardAttachmentEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardAttachmentUploadEndpoint(aRequest:TRequest;aResponse:TResponse);
function ValidAttachmentStem(const Name:string):Boolean;
function RenameCardAttachment(Db:TWLDb; const UserId,Board,Card,Id,NewStem:string):Integer;
procedure BoardAttachmentRenameEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardAttachmentDeleteEndpoint(aRequest:TRequest;aResponse:TResponse);
procedure BoardDropdownEndpoint(aRequest:TRequest;aResponse:TResponse);
implementation
uses wlreact,DateUtils,Math,wlguard,wlsec,wllocale,wladmin,wlcfpol,wlselscp,wlstore,wlferr,wlapi,wlcfjson,wlcfspec,wlroutes,wlchhist,wlmd,wlshared;
// WeKan's card route /b/:boardId/:slug/:cardId (wlroutes), with the board's own slug.
function CardUrl(Db:TWLDb;const BoardId,CardId:string;const S:TWLSession):string;
begin
  Result:=SessionUrl(CardRoute(BoardId,BoardSlug(Db,BoardId),CardId),S);
end;

function CardCaption(const Title:string;Words:TWLTranslator):string;
begin
  if Trim(Title)='' then Result:=Words.Text('card','Card')
  else Result:=Title;
end;

function BoardAttachmentsUrl(const Board:string;const S:TWLSession):string;
begin
  Result:=SessionUrl('/board/attachments?id='+HTTPEncode(Board),S);
end;

function AttachmentReturnUrl(Db:TWLDb;Request:TRequest;const Board,Card:string;const S:TWLSession):string;
begin
  if Request.QueryFields.Values['from']='attachments' then Result:=BoardAttachmentsUrl(Board,S)
  else Result:=CardUrl(Db,Board,Card,S);
end;

function ChecklistItemHidden(const Board,Card,Checklist,Item,Operation:string):string;
  function Field(const Name,Value:string):string;
  begin Result:='<input type="hidden" name="'+Name+'" value="'+HtmlAttr(Value)+'">';end;
begin
  Result:=Field('boardId',Board)+Field('cardId',Card)+Field('checklistId',Checklist)+
    Field('itemId',Item)+Field('op',Operation);
end;

function ChecklistItemForm(const Board,Card,Checklist,Item,Operation,Caption:string;const S:TWLSession):string;
begin
  Result:='<form method="POST" action="/board/checklist/item" style="display:inline">'+
    AuthHiddenFields(S,'board:checklist:item')+ChecklistItemHidden(Board,Card,Checklist,Item,Operation)+
    '<input type="submit" value="'+HtmlAttr(Caption)+'"></form>';
end;

function AttachmentUploadAction(const Board,Card:string):string;
begin
  Result:='board:attachment-upload:'+IntToStr(Length(Board))+':'+Board+Card;
end;

function AttachmentEditAction(const Operation,Board,Card,Id:string):string;
begin
  Result:='board:attachment-'+Operation+':'+IntToStr(Length(Board))+':'+Board+
    IntToStr(Length(Card))+':'+Card+Id;
end;

function AttachmentPath(const Board,Card,Id:string):string;
begin
  Result:='/board/attachment?id='+HTTPEncode(Board)+'&card='+HTTPEncode(Card)+'&file='+HTTPEncode(Id);
end;

function AttachmentLink(const Board,Card,Id,Name:string;const S:TWLSession):string;
begin
  Result:='<a href="'+HtmlAttr(SessionUrl(AttachmentPath(Board,Card,Id),S))+'">'+HtmlEncode(Name)+'</a>';
end;

function AttachmentForms(const Board,Card,Id,Name,Origin:string;const S:TWLSession;Words:TWLTranslator):string;
begin
  Result:='<form method="POST" action="'+HtmlAttr('/board/attachment/rename?id='+
    HTTPEncode(Board)+'&card='+HTTPEncode(Card)+'&file='+HTTPEncode(Id)+Origin)+'">'+
    AuthHiddenFields(S,AttachmentEditAction('rename',Board,Card,Id))+
    '<label>'+HtmlEncode(Words.Text('rename','Rename'))+
    ' <input name="name" required value="'+HtmlAttr(ChangeFileExt(Name,''))+'"></label> '+
    '<input type="submit" value="'+HtmlAttr(Words.Text('save','Save'))+'"></form>'+
    '<form method="POST" action="'+HtmlAttr('/board/attachment/delete?id='+
    HTTPEncode(Board)+'&card='+HTTPEncode(Card)+'&file='+HTTPEncode(Id)+Origin)+'">'+
    AuthHiddenFields(S,AttachmentEditAction('delete',Board,Card,Id))+
    '<label><input type="checkbox" name="confirm" value="1" required> '+
    HtmlEncode(Words.Text('attachmentDeletePopup-title','Delete attachment?'))+'</label> '+
    '<input type="submit" value="'+HtmlAttr(Words.Text('delete','Delete'))+'"></form>';
end;

function ActiveCardAttachments(Db:TWLDb;Selector:TSelectionScope;const Board,Card:string):string;
begin
  Result:='boardId='+QuotedStr(Board)+' AND cardId='+QuotedStr(Card)+
    ' AND '+Selector.StringField('attachments','id')+' AND '+Selector.StringField('attachments','boardId')+
    ' AND '+Selector.StringField('attachments','cardId')+' AND '+LiveAttachmentSQL(Db);
end;

function BoardListHtml(Db:TWLDb; const S:TWLSession; const LanguageTag:string):string;
var R:TWLRows; i,Count:Integer;Words:TWLTranslator;Tag:string;Navigation:TWLSession;
begin
  Tag:=LanguageTag;if Tag='' then Tag:=S.LanguageTag;
  Words:=TWLTranslator.Create(ResolveLanguage(Tag,SessionLanguage(Db,S),''));
  try
    R:=Db.Query('SELECT id,title,color,slug FROM boards WHERE archived=0 ORDER BY sort,id;');
    Result:='<h2>'+HtmlEncode(Words.Text('boards','Boards'))+'</h2><ul>'; Count:=0;
    for i:=0 to High(R) do if BoardCanRead(Db,S.UserId,R[i][0]) then
    begin
      Inc(Count);
      Navigation:=S;
      Navigation.LanguageTag:=Tag;
      Result:=Result+'<li>'+NavigationButton(BoardRoute(R[i][0],R[i][3]),R[i][1],Navigation)+'</li>';
    end;
    if Count=0 then Result:=Result+'<li>'+HtmlEncode(Words.Text('no-items-message','No items.'))+'</li>';
    Result:=Result+'</ul>';
    if (S.UserId<>'') and MayCreateBoard(Db,S.UserId) then
    begin
      Result:=Result+'<h2>'+HtmlEncode(Words.Text('add-board','Add Board'))+'</h2>'+
        '<form method="POST" action="/board/create">'+
        AuthHiddenFields(S,'board:create')+
        '<input type="hidden" name="sessionId" value="'+HtmlAttr(S.SessionId)+'">'+
        '<label>'+HtmlEncode(Words.Text('title','Title'))+' '+
        '<input type="text" name="title" required></label> '+
        '<input type="submit" value="'+HtmlEncode(Words.Text('add-board','Add Board'))+'"></form>';
    end;
  finally Words.Free;end;
end;
function MiniCardFieldValue(Db:TWLDb;const BoardId,CardId:string;Definition:TJSONObject;Value:TJSONData;Words:TWLTranslator):string;
var Options,Selection,Parsed,Item:TJSONData;Kind,Display:string;I:Integer;
  function OptionName(const Id:string):string;
  var J:Integer;Option:TJSONData;
  begin
    Result:=Id;
    if not (Options is TJSONArray) then Exit;
    for J:=0 to TJSONArray(Options).Count-1 do
    begin
      Option:=TJSONArray(Options).Items[J];
      if (Option is TJSONObject) and (TJSONObject(Option).Get('_id','')=Id) then
        Exit(TJSONObject(Option).Get('name',Id));
    end;
  end;
begin
  Result:='';
  Kind:=Definition.Get('type','');
  Options:=Definition.FindPath('settings.dropdownItems');
  if Kind='stringtemplate' then
  begin
    Parsed:=nil;Selection:=Value;
    try
      if Value.JSONType=jtString then
      begin
        try Parsed:=GetJSON(Value.AsString);except Exit;end;
        Selection:=Parsed;
      end;
      if not (Selection is TJSONArray) then Exit;
      Item:=Definition.FindPath('settings.stringtemplateFormat');
      if (Item<>nil) and (Item.JSONType=jtString) then Display:=Item.AsString else Display:='%{value}';
      Item:=Definition.FindPath('settings.stringtemplateSeparator');
      if (Item<>nil) and (Item.JSONType=jtString) then Kind:=Item.AsString else Kind:=' ';
      Result:=RenderStringTemplate(Db,BoardId,CardId,Display,Kind,TJSONArray(Selection));
    finally Parsed.Free; end;
  end
  else if Kind='dropdownMultiSelect' then
  begin
    Parsed:=nil;Selection:=Value;
    try
      if Value.JSONType=jtString then
      begin
        try Parsed:=GetJSON(Value.AsString);except Exit;end;
        Selection:=Parsed;
      end;
      if not (Selection is TJSONArray) then Exit;
      for I:=0 to TJSONArray(Selection).Count-1 do
      begin
        Item:=TJSONArray(Selection).Items[I];
        if Item.JSONType<>jtString then Continue;
        Display:=OptionName(Item.AsString);
        if Trim(Display)='' then Continue;
        if Result<>'' then Result:=Result+', ';
        Result:=Result+Display;
      end;
    finally Parsed.Free;end;
  end
  else if Value.JSONType in [jtString,jtNumber,jtBoolean] then
  begin
    Result:=Value.AsString;
    if (Kind='dropdown') and (Value.JSONType=jtString) then Result:=OptionName(Result);
    if Kind='checkbox' then
    begin
      if SameText(Result,'true') or (Result='1') then Result:=Words.Text('yes','Yes')
      else if SameText(Result,'false') or (Result='0') then Result:=Words.Text('no','No')
      else Result:='';
    end;
  end;
end;

function DropdownAction(const Board,Card,Field:string):string;
begin
  Result:='board:dropdown:'+IntToStr(Length(Board))+':'+Board+IntToStr(Length(Card))+':'+Card+Field;
end;

function DropdownForm(const S:TWLSession;const Board,Card,Field,Current:string;
  Definition:TJSONObject;Words:TWLTranslator):string;
var Options,Item:TJSONData;Id,Name,Selected,Choices:string;I:Integer;HasCurrent:Boolean;
begin
  Result:='';
  Options:=Definition.FindPath('settings.dropdownItems');
  if not (Options is TJSONArray) or (TJSONArray(Options).Count=0) then Exit;
  Result:='<form method="POST" action="/board/card/dropdown?id='+
    HtmlAttr(HTTPEncode(Board)+'&card='+HTTPEncode(Card)+'&field='+HTTPEncode(Field))+'">'+
    AuthHiddenFields(S,DropdownAction(Board,Card,Field))+
    '<label>'+HtmlEncode(Definition.Get('name',''))+' <select name="option">';
  Choices:='';HasCurrent:=False;
  for I:=0 to TJSONArray(Options).Count-1 do
  begin
    Item:=TJSONArray(Options).Items[I];
    if not (Item is TJSONObject) then Continue;
    Id:=TJSONObject(Item).Get('_id','');Name:=TJSONObject(Item).Get('name','');
    if Id='' then Continue;
    Selected:='';
    if Id=Current then begin Selected:=' selected';HasCurrent:=True;end;
    Choices:=Choices+'<option value="'+HtmlAttr(Id)+'"'+Selected+'>'+HtmlEncode(Name)+'</option>';
  end;
  if not HasCurrent then Result:=Result+'<option value="" selected disabled></option>';
  Result:=Result+Choices+'</select></label> <input type="submit" value="'+
    HtmlAttr(Words.Text('save','Save'))+'"></form>';
end;

function CardFieldsHtml(Db:TWLDb;const S:TWLSession;const BoardId,CardId:string;Words:TWLTranslator;MiniCard:Boolean;Html5Minicard:Boolean=False):string;
var Values:TJSONArray;Field,Definition:TJSONObject;Value,ShowLabel:TJSONData;
  Policy:TFieldPolicy;Id,Caption,Display,Icon,AccessibleName:string;I:Integer;
begin
  Result:='';
  if S.UserId='' then Exit;
  Values:=nil;Policy:=nil;
  try
    try
      Values:=ReadCustomFields(Db,CardId);
      Policy:=TFieldPolicy.Create(Db,S.UserId,BoardId,CardId);
      for I:=0 to Values.Count-1 do
      begin
        Field:=TJSONObject(Values.Items[I]);
        Id:=Field.Get('_id','');Value:=Field.Find('value');
        if not Policy.Allowed(Id,False) then Continue;
        if Length(Db.Query('SELECT 1 WHERE '+FieldCardKindExpression(QuotedStr(Id),QuotedStr(CardId))+';'))<>1 then Continue;
        Definition:=ReadDefinition(Db,Id);
        if Definition=nil then Continue;
        try
          if Html5Minicard and not Definition.Get('showOnCard',True) then Continue;
          Display:='';
          if (Value<>nil) and (Value.JSONType<>jtNull) then Display:=MiniCardFieldValue(Db,BoardId,CardId,Definition,Value,Words);
          if not MiniCard and (Definition.Get('type','')='dropdown') and Policy.Allowed(Id,True) then
          begin
            if (Value<>nil) and (Value.JSONType=jtString) then Caption:=Value.AsString else Caption:='';
            Result:=Result+DropdownForm(S,BoardId,CardId,Id,Caption,Definition,Words);
          end;
          if Trim(Display)='' then Continue;
          Caption:='';
          ShowLabel:=Definition.Find('showLabelOnMiniCard');
          if not MiniCard or ((ShowLabel<>nil) and (ShowLabel.JSONType=jtBoolean) and ShowLabel.AsBoolean) then
            Caption:=HtmlEncode(Definition.Get('name',''))+': ';
          if Html5Minicard and (Definition.Get('type','')='checkbox') then
          begin
            if SameText(Value.AsString,'true') or (Value.AsString='1') then Icon:='fa-check-circle minicard-custom-field-checkbox-true'
            else Icon:='fa-times-circle minicard-custom-field-checkbox-false';
            AccessibleName:=Definition.Get('name','');
            if AccessibleName<>'' then AccessibleName:=AccessibleName+': ';
            Result:=Result+'<p class="minicard-custom-field">'+Caption+
              '<i class="fa minicard-custom-field-checkbox-icon '+Icon+'" role="img" aria-label="'+
              HtmlAttr(AccessibleName+Display)+
              '" title="'+HtmlAttr(Display)+'"></i></p>';
          end
          else if Html5Minicard and (Definition.Get('type','')='stringtemplate') then
            Result:=Result+'<div class="minicard-custom-field">'+Caption+
              MarkdownViewer(Display,SharedSettingOn(Db,'renderLinksAsPlainText'),SharedSettingOn(Db,'alwaysShowCodeAsText'))+'</div>'
          else if MiniCard then
            Result:=Result+'<p class="minicard-custom-field">'+Caption+HtmlEncode(Display)+'</p>'
          else Result:=Result+'<p>'+Caption+HtmlEncode(Display)+'</p>';
        finally Definition.Free;end;
      end;
    except Result:='';end;
  finally Values.Free;Policy.Free;end;
end;

function MiniCardFieldsInSnapshot(Db:TWLDb;const S:TWLSession;const BoardId,CardId:string;Words:TWLTranslator):string;
begin
  Result:=CardFieldsHtml(Db,S,BoardId,CardId,Words,True,True);
end;

function MiniCardFields(Db:TWLDb;const S:TWLSession;const BoardId,CardId:string;Words:TWLTranslator):string;
begin
  Result:='';
  if (S.UserId='') or not Db.BeginRead then Exit;
  try Result:=CardFieldsHtml(Db,S,BoardId,CardId,Words,True);
  finally if not Db.EndRead then Result:='';end;
end;

function BoardHtml(Db:TWLDb; const BoardId:string; const S:TWLSession; const Dir:string; X:Integer; Y:Integer; AllItems:Boolean;const OriginWidget,OriginPath,LanguageTag,ExpandedList,SubtaskCard,HeaderNavigation:string;Columns,VisibleRows:Integer;const ViewCommand:string):string;
var B,Lanes,Lists,Cards,Subtasks,Permissions:TWLRows; i,j,k,c,Child,Width,MapX,MapY,MapCol,MapCols,BlockWidth,BlockHeight:Integer;
  MapLists:array of TWLRows;
  Writable,ShowSpentTime,ShowCustomFields,Occupied,Edge:Boolean; Route,Back,BoardPath,Align,CellDir,Map,Url,Color,CellText,MapBottom,ViewDir,SizeQuery,Grant:string; Words:TWLTranslator;Tag:string;Language:TWLLanguage;Policy:TFieldPolicy;NavState:TWLSession;
  AddForms,ListOptions:string;
  MoveFormAt:Integer;
  function CreateForm(const Action,SwimlaneId,Fields,Caption:string):string;
  begin
    Result:='<form method="POST" action="/board/'+Action+'/create">'+
      AuthHiddenFields(NavState,'board:'+Action+':create')+
      '<input type="hidden" name="sessionId" value="'+HtmlAttr(NavState.SessionId)+'">'+
      '<input type="hidden" name="boardId" value="'+HtmlAttr(BoardId)+'">'+
      '<input type="hidden" name="swimlaneId" value="'+HtmlAttr(SwimlaneId)+'">'+
      '<label>'+HtmlEncode(Caption)+' '+Fields+
      '<input type="text" name="title" required></label> '+
      '<input type="submit" value="'+HtmlAttr(Caption)+'"></form>';
  end;
  function ViewPath(AX,AY:Integer):string;
  begin
    Result:=Route+'?x='+IntToStr(AX)+'&y='+IntToStr(AY)+SizeQuery;
  end;
  function MapLabel(Row,Column:Integer):string;
  var Letters:string;
  begin
    Letters:='';
    while Row>0 do
    begin
      Dec(Row);
      Letters:=Chr(Ord('A')+Row mod 26)+Letters;
      Row:=Row div 26;
    end;
    Result:=Letters+IntToStr(Column);
  end;
  function MapRange(Row,FirstColumn,LastColumn:Integer):string;
  begin
    Result:=MapLabel(Row,FirstColumn);
    if FirstColumn<>LastColumn then Result:=Result+' - '+MapLabel(Row,LastColumn);
  end;
  function SizeSelect(const Axis,Name:string;Selected:Integer):string;
  var N:Integer;
  begin
    Result:='<label>'+Axis+' <select name="'+Name+'">';
    for N:=1 to 40 do
    begin
      Result:=Result+'<option value="'+IntToStr(N)+'"';
      if N=Selected then Result:=Result+' selected="selected"';
      Result:=Result+'>'+IntToStr(N)+'</option>';
    end;
    Result:=Result+'</select></label> ';
  end;
  function ItemButton(const Command,Id,Path,Caption:string;const Attributes:string=''):string;
  begin
    if Writable then
      Result:='<button type="submit" name="'+Command+'" value="'+HtmlAttr(Id)+'"'+Attributes+'>'+
        HtmlEncode(Caption)+'</button>'
    else
      Result:=NavigationButton(Path,Caption,NavState,Attributes);
  end;
  function Selection(const Kind,Id:string):string;
  begin
    if Writable then Result:=SelectCheckbox(Kind,Id)+' ' else Result:='';
  end;
begin
  Result:='';
  AddForms:='';
  if not BoardCanRead(Db,S.UserId,BoardId) then Exit;
  B:=Db.Query('SELECT title,color,CASE WHEN json_type(settings_json,''$.allowsSpentTimeOnMinicard'') IN (''true'',''false'') '+
    'THEN json_extract(settings_json,''$.allowsSpentTimeOnMinicard'') ELSE COALESCE(json_extract(settings_json,''$.allowsSpentTime''),1) END, '+
    'json_type(settings_json,''$.allowsCustomFieldsOnMinicard'')=''true'' '+
    'FROM boards WHERE id='+QuotedStr(BoardId)+';');
  if Length(B)<>1 then Exit;
  ShowSpentTime:=B[0][2]='1';
  ShowCustomFields:=B[0][3]='1';
  Writable:=BoardCanWrite(Db,S.UserId,BoardId);
  Tag:=LanguageTag;if Tag='' then Tag:=S.LanguageTag;
  Language:=ResolveLanguage(Tag,SessionLanguage(Db,S),'');
  Words:=TWLTranslator.Create(Language);
  try
  if SameText(Dir,'rtl') then begin Align:='right'; CellDir:='rtl'; end
  else begin Align:='left'; CellDir:='ltr'; end;
  if (Columns<1) or (Columns>40) then Columns:=6;
  if (VisibleRows<1) or (VisibleRows>40) then VisibleRows:=4;
  SizeQuery:='&cols='+IntToStr(Columns)+'&rows='+IntToStr(VisibleRows);
  // WeKan's board route (wlroutes); every view of the board is a query on it.
  Route:=BoardRoute(BoardId,BoardSlug(Db,BoardId));
  Back:=Route;
  NavState:=S;
  NavState.LanguageTag:=Language.Tag;
  Result:='<h1>'+HtmlEncode(B[0][0])+'</h1><div class="board-nav">'+HeaderNavigation;
  if HeaderNavigation='' then
    Result:=Result+NavigationButton('/',Words.Text('all-boards','All Boards'),NavState);
  Result:=Result+NavigationButton('/board/calendar?id='+HTTPEncode(BoardId),
    Words.Text('calendar','Calendar'),NavState);
  if S.UserId<>'' then
  begin
    Result:=Result+NavigationButton('/board/attachments?id='+HTTPEncode(BoardId),
      Words.Text('attachments','Attachments'),NavState);
    Url:='/board/export?id='+HTTPEncode(BoardId);
    Result:=Result+NavigationButton(Url,Words.Text('export-board','Export board')+' (JSON)',NavState)+
      NavigationButton(Url+'&attachments=false',Words.Text('export-board','Export board')+' (JSON, '+
        Words.Text('export-board-without-attachments','without attachments')+')',NavState);
    Policy:=nil;
    try
      try
        Policy:=TFieldPolicy.Create(Db,S.UserId,BoardId,'');
        Permissions:=Db.Query('SELECT '+Policy.ScopeAdminExpression(True)+';');
      except Permissions:=nil;end;
    finally Policy.Free;end;
    if (Length(Permissions)=1) and (Permissions[0][0]='1') and
      not SharedSettingOn(Db,'webhooksDisabled') then
      Result:=Result+NavigationButton('/board/webhooks?id='+HTTPEncode(BoardId),
        Words.Text('outgoing-webhooks','Outgoing Webhooks'),NavState);
  end;
  Result:=Result+NavigationButton(Route+'?view=all'+SizeQuery,Words.Text('view-all','View all'),NavState)+'</div>';
  if Writable then
  begin
    Result:=Result+'<form method="POST" action="/board/swimlane/create">'+
      AuthHiddenFields(NavState,'board:swimlane:create')+
      '<input type="hidden" name="sessionId" value="'+HtmlAttr(NavState.SessionId)+'">'+
      '<input type="hidden" name="boardId" value="'+HtmlAttr(BoardId)+'">'+
      '<label>'+HtmlEncode(Words.Text('add-swimlane','Add Swimlane'))+' '+
      '<input type="text" name="title" required></label> '+
      '<input type="submit" value="'+HtmlEncode(Words.Text('add-swimlane','Add Swimlane'))+'"></form>';
  end;
  Lanes:=Db.Query('SELECT id,title,color FROM swimlanes WHERE boardId='+QuotedStr(BoardId)+
    ' AND archived=0 ORDER BY sort,id;');
  if X<1 then X:=1;
  if Y<1 then Y:=1;
  if Length(Lanes)=0 then begin X:=1;Y:=1;end
  else if Y>Length(Lanes) then Y:=Length(Lanes);
  Width:=1;
  SetLength(MapLists,Length(Lanes));
  for MapY:=0 to High(Lanes) do
  begin
    MapLists[MapY]:=Db.Query('SELECT EXISTS(SELECT 1 FROM cards c WHERE c.boardId=l.boardId '+
      'AND c.listId=l.id AND c.swimlaneId='+QuotedStr(Lanes[MapY][0])+' AND c.archived=0 AND c.deletedAt IS NULL) '+
      'FROM lists l WHERE l.boardId='+QuotedStr(BoardId)+
      ' AND (l.swimlaneId='+QuotedStr(Lanes[MapY][0])+' OR l.swimlaneId='+QuotedStr('')+
      ') AND l.archived=0 AND l.deletedAt IS NULL ORDER BY l.sort,l.id;');
    Width:=Max(Width,Length(MapLists[MapY]));
  end;
  X:=Min(X,Width);
  if ArrowDirection(ViewCommand,ViewDir,Edge) then
  begin
    if Align='right' then
      if ViewDir='left' then ViewDir:='right' else if ViewDir='right' then ViewDir:='left';
    case ViewDir of
      'left': if Edge then X:=1 else X:=Max(1,X-1);
      'right': if Edge then X:=Max(X,Width-Columns+1) else X:=Min(Width,X+1);
      'up': if Edge then Y:=1 else Y:=Max(1,Y-1);
      'down': if Edge then Y:=Max(Y,Length(Lanes)-VisibleRows+1)
              else Y:=Min(Max(1,Length(Lanes)),Y+1);
    end;
    AllItems:=False;
  end;
  MapCols:=(Width+Columns-1) div Columns;
  Map:='<table dir="ltr" data-board-map="'+HtmlAttr(BoardId)+'" border="1" cellpadding="0" cellspacing="0" summary="'+
    HtmlAttr(Words.Text('board','Board')+' / '+Words.Text('view','View'))+'">';
  MapY:=0;
  while MapY<Length(Lanes) do
  begin
    BlockHeight:=Min(VisibleRows,Length(Lanes)-MapY);
    Map:=Map+'<tr>';
    for MapCol:=0 to MapCols-1 do
    begin
      if Align='right' then MapX:=(MapCols-1-MapCol)*Columns else MapX:=MapCol*Columns;
      BlockWidth:=Min(Columns,Width-MapX);
      Occupied:=False;
      for i:=MapY to MapY+BlockHeight-1 do
        for j:=MapX to Min(High(MapLists[i]),MapX+BlockWidth-1) do
          if MapLists[i][j][0]='1' then Occupied:=True;
      if Occupied then Color:='#cccccc' else Color:='#ffffff';
      CellText:=MapRange(MapY+1,MapX+1,MapX+BlockWidth);
      MapBottom:='';
      if BlockHeight>1 then MapBottom:=MapRange(MapY+BlockHeight,MapX+1,MapX+BlockWidth);
      if (X>MapX) and (X<=MapX+BlockWidth) and (Y>MapY) and (Y<=MapY+BlockHeight) then
        Color:='#ffff66';
      Map:=Map+'<td align="center" bgcolor="'+Color+'" width="'+IntToStr(BlockWidth*24)+
        '" height="'+IntToStr(BlockHeight*16)+'" data-map-columns="'+IntToStr(BlockWidth)+
        '" data-map-rows="'+IntToStr(BlockHeight)+'">'+
        '<button type="submit" name="view_map" value="'+IntToStr(MapX+1)+':'+IntToStr(MapY+1)+
        '" style="white-space:nowrap" title="X '+IntToStr(MapX+1)+'-'+IntToStr(MapX+BlockWidth)+
        ' Y '+IntToStr(MapY+1)+'-'+IntToStr(MapY+BlockHeight)+'">'+HtmlEncode(CellText);
      if MapBottom<>'' then Map:=Map+'<br>|<br>'+HtmlEncode(MapBottom);
      Map:=Map+'</button></td>';
    end;
    Map:=Map+'</tr>';
    Inc(MapY,BlockHeight);
  end;
  Map:=Map+'</table>';
  BoardPath:=ViewPath(X,Y);
  if AllItems then BoardPath:=BoardPath+'&view=all';
  Back:=BoardPath;
  if OriginWidget<>'' then Back:=SafeReturnPath(OriginPath);
  MoveFormAt:=Length(Result)+1;
  if Writable then Result:=Result+MoveFormBegin(NavState,'/board/move')+
    '<input type="hidden" name="boardWidget" value="'+HtmlAttr(OriginWidget)+'">'+
    '<input type="hidden" name="boardId" value="'+HtmlAttr(BoardId)+'">'+
    '<input type="hidden" name="back" value="'+HtmlAttr(Back)+'">'+
    '<input type="hidden" name="view_x" value="'+IntToStr(X)+'">'+
    '<input type="hidden" name="view_y" value="'+IntToStr(Y)+'">'+
    '<input type="hidden" name="view_cols" value="'+IntToStr(Columns)+'">'+
    '<input type="hidden" name="view_rows" value="'+IntToStr(VisibleRows)+'">'+
    '<input type="hidden" name="view_all" value="'+BoolToStr(AllItems,'all','')+'">'+
    '<input type="hidden" name="view_list" value="'+HtmlAttr(ExpandedList)+'">'+
    '<input type="hidden" name="view_subtask" value="'+HtmlAttr(SubtaskCard)+'">'
  else
  begin
    Result:=Result+'<form method="POST" action="'+HtmlAttr(BoardPath)+'">'+LanguageHiddenField(NavState)+
      '<input type="hidden" name="viewport_only" value="1">';
    if NavState.SessionId<>'' then
      Result:=Result+'<input type="hidden" name="sessionId" value="'+HtmlAttr(NavState.SessionId)+'">';
  end;
  Result:=Result+'<div class="board-view-settings" dir="ltr"><span>X '+IntToStr(X)+' Y '+IntToStr(Y)+'</span> '+
    SizeSelect('X','cols',Columns)+SizeSelect('Y','rows',VisibleRows)+
    '<input type="submit" name="view_resize" value="'+HtmlAttr(Words.Text('apply','Apply'))+'"></div>';
  if Writable then Result:=Result+MoveKeypad(NavState,0,0,0,True,True,Language.Tag,False);
  Result:=Result+'<table class="board-viewport" dir="ltr" border="0" cellpadding="2" cellspacing="0"><tr>'+
    '<td valign="middle">'+MoveArrowButtons+'</td><td valign="middle">'+Map+'</td></tr></table>';
  if not Writable then Result:=Result+'</form>';

  if Length(Lanes)=0 then Result:=Result+'<p>'+HtmlEncode(Words.Text('no-items-message','No items.'))+'</p>';
  for i:=0 to High(Lanes) do
  begin
    if not AllItems and ((i<Y-1) or (i>=Y-1+VisibleRows)) then Continue;
    Result:=Result+'<h2'+BgColorAttr(Lanes[i][2])+'>'+Selection('swimlane',Lanes[i][0])+
      HtmlEncode(Lanes[i][1])+'</h2>';
    // Forms must not nest, and the board is inside the move form, so the
    // create forms are collected here and written before it.
    if Writable then
      AddForms:=AddForms+'<h3>'+HtmlEncode(Lanes[i][1])+'</h3>'+
        CreateForm('list',Lanes[i][0],'',Words.Text('add-list','Add list'));
    ListOptions:='';
    Lists:=Db.Query('SELECT id,title,color,collapsed FROM lists WHERE boardId='+QuotedStr(BoardId)+
      ' AND (swimlaneId='+QuotedStr(Lanes[i][0])+' OR swimlaneId='''') AND archived=0 AND deletedAt IS NULL ORDER BY sort,id;');
    if Length(Lists)=0 then begin Result:=Result+'<p>'+HtmlEncode(Words.Text('no-items-message','No items.'))+'</p>'; Continue; end;
    Result:=Result+'<table dir="ltr" width="100%" border="1" cellpadding="5" cellspacing="0"><tr>';
    for j:=0 to High(Lists) do
    begin
      if Align='right' then c:=High(Lists)-j else c:=j;
      if not AllItems and ((c<X-1) or (c>=X-1+Columns)) then Continue;
      Result:=Result+'<th dir="'+CellDir+'" align="'+Align+'"'+BgColorAttr(Lists[c][2])+'>'+
        Selection('list',Lists[c][0])+HtmlEncode(Lists[c][1]);
      if Lists[c][3]='1' then
      begin
        Url:=BoardPath;
        if ExpandedList=Lists[c][0] then CellText:=Words.Text('collapse','Collapse')
        else
        begin
          CellText:=Words.Text('uncollapse','Expand');
          Url:=Url+'&expand='+HTTPEncode(Lists[c][0]);
        end;
        Result:=Result+' '+ItemButton('view_expand',Lists[c][0],Url,CellText,
          ' data-list-toggle="'+HtmlAttr(Lists[c][0])+'"');
      end;
      Result:=Result+'</th>';
    end;
    Result:=Result+'</tr><tr>';
    for j:=0 to High(Lists) do
    begin
      if Align='right' then c:=High(Lists)-j else c:=j;
      if not AllItems and ((c<X-1) or (c>=X-1+Columns)) then Continue;
      Result:=Result+'<td dir="'+CellDir+'" valign="top" align="'+Align+'" data-list="'+HtmlAttr(Lists[c][0])+'" data-lane="'+HtmlAttr(Lanes[i][0])+'">';
      if (Lists[c][3]='1') and (ExpandedList<>Lists[c][0]) then
      begin
        Result:=Result+'</td>';
        Continue;
      end;
      Cards:=Db.Query('SELECT c.id,c.title,c.color,EXISTS(SELECT 1 FROM cards child WHERE child.parentId=c.id'+
        ' AND child.boardId=c.boardId AND child.archived=0 AND child.deletedAt IS NULL),CASE WHEN c.spentTime<>0 THEN c.spentTime END,c.isOvertime FROM cards c WHERE c.boardId='+
        QuotedStr(BoardId)+' AND c.swimlaneId='+QuotedStr(Lanes[i][0])+' AND c.listId='+QuotedStr(Lists[c][0])+
        ' AND c.archived=0 AND c.deletedAt IS NULL ORDER BY c.sort,c.id;');
      for k:=0 to High(Cards) do
      begin
        Result:=Result+'<p'+DraggableAttrs('card',Cards[k][0],'/board/move')+
          BgColorAttr(Cards[k][2])+'>'+Selection('card',Cards[k][0])+
          ItemButton('view_card',Cards[k][0],CardRoute(BoardId,BoardSlug(Db,BoardId),Cards[k][0]),
            CardCaption(Cards[k][1],Words))+'</p>';
        if ShowCustomFields then Result:=Result+MiniCardFields(Db,S,BoardId,Cards[k][0],Words);
        if ShowSpentTime and (Cards[k][4]<>'') then
        begin
          if Cards[k][5]='1' then CellText:=Words.Text('overtime-hours','Overtime (hours)')
          else CellText:=Words.Text('spent-time-hours','Spent time (hours)');
          Result:=Result+'<p data-card-time="'+HtmlAttr(Cards[k][0])+'">'+
            HtmlEncode(CellText+': '+Cards[k][4])+'</p>';
        end;
        if Cards[k][3]<>'1' then Continue;
        Url:=BoardPath;
        if ExpandedList<>'' then Url:=Url+'&expand='+HTTPEncode(ExpandedList);
        if SubtaskCard=Cards[k][0] then
        begin
          Result:=Result+ItemButton('view_tasks',Cards[k][0],Url,
            Words.Text('collapse','Collapse')+' '+Words.Text('subtasks','Subtasks'))+'<ul>';
          Subtasks:=Db.Query('SELECT title FROM cards WHERE boardId='+QuotedStr(BoardId)+
            ' AND parentId='+QuotedStr(Cards[k][0])+' AND archived=0 AND deletedAt IS NULL ORDER BY sort,id;');
          for Child:=0 to High(Subtasks) do Result:=Result+'<li>'+HtmlEncode(Subtasks[Child][0])+'</li>';
          Result:=Result+'</ul>';
        end else
          Result:=Result+ItemButton('view_tasks',Cards[k][0],Url+'&subtasks='+HTTPEncode(Cards[k][0]),
            Words.Text('subtasks','Subtasks'));
      end;
      if Length(Cards)=0 then Result:=Result+'<p>'+HtmlEncode(Words.Text('no-items-message','No items.'))+'</p>';
      ListOptions:=ListOptions+'<option value="'+HtmlAttr(Lists[c][0])+'">'+
        HtmlEncode(Lists[c][1])+'</option>';
      Result:=Result+'</td>';
    end;
    Result:=Result+'</tr></table>';
    if Writable and (ListOptions<>'') then
      AddForms:=AddForms+CreateForm('card',Lanes[i][0],
        '<select name="listId">'+ListOptions+'</select> ',Words.Text('add-card','Add Card'));
  end;
  if Writable then
  begin
    Result:=Result+MoveFormEnd;
    Insert(AddForms,Result,MoveFormAt);
  end;
  if S.UserId<>'' then
  begin
    Lists:=Db.Query('SELECT id,title,deleteBatchId FROM lists WHERE boardId='+QuotedStr(BoardId)+
      ' AND deletedAt IS NOT NULL ORDER BY deletedAt DESC,id;');
    for i:=0 to High(Lists) do
      if ListReplayGrant(Db,S.UserId,BoardId,Lists[i][0],Lists[i][2],Grant) then
        Result:=Result+'<form method="POST" action="/board/restore-list">'+
        AuthHiddenFields(S,RestoreListAction(BoardId,Lists[i][0],Lists[i][2]))+
        '<input type="hidden" name="sessionId" value="'+HtmlAttr(S.SessionId)+'">'+
        '<input type="hidden" name="boardId" value="'+HtmlAttr(BoardId)+'">'+
        '<input type="hidden" name="listId" value="'+HtmlAttr(Lists[i][0])+'">'+
        '<input type="hidden" name="deleteBatchId" value="'+HtmlAttr(Lists[i][2])+'">'+
        '<input type="submit" value="'+HtmlAttr(Words.Text('restore','Restore')+' '+Lists[i][1])+'"></form>';
  end;
  finally Words.Free;end;
end;
// A published widget may override viewer direction. Re-read its owned page and
// binding rather than trusting a posted direction flag or return URL.
function BoardMoveDirection(Db:TWLDb;const S:TWLSession;Request:TRequest;out Rtl:Boolean):Boolean;
var Id:string;Rows:TWLRows;P:TPage;Widgets:TWidgetArray;i:Integer;D:TJSONData;
  Language:TWLLanguage;
begin
  Language:=ViewerLanguage(Db,S,Request);Rtl:=Language.Rtl;Result:=True;
  Id:=Request.ContentFields.Values['boardWidget'];if Id='' then Exit;
  Result:=False;
  Rows:=Db.Query('SELECT pageId FROM page_widgets WHERE id='+QuotedStr(Id)+';');
  if (Length(Rows)<>1) or not LoadPageById(Db,Rows[0][0],P) then Exit;
  if not P.Enabled or not RoleAllows(Db,P.MinRole,S) then Exit;
  Widgets:=LoadWidgets(Db,P.Id);
  for i:=0 to High(Widgets) do if Widgets[i].Id=Id then
  begin
    if not SameText(Widgets[i].Typ,'dataview') or
      not (SameText(Widgets[i].Binding,'board') or SameText(Widgets[i].Binding,'swimlanes')) then Exit;
    D:=nil;
    try
      try
        D:=GetJSON(Widgets[i].OptionsJson);
        if not (D is TJSONObject) or
          (TJSONObject(D).Get('boardId','')<>Request.ContentFields.Values['boardId']) then Exit;
      except Exit;end;
    finally D.Free;end;
    Rtl:=ResolveDir(Request,P.Dir,SessionLanguage(Db,S))='rtl';Result:=True;Exit;
  end;
end;

procedure BoardMutationFail(aRequest:TRequest;aResponse:TResponse;Code:Integer;const Title,Message:string);
var Language:TWLLanguage;
begin
  Language:=ViewerLanguage(nil,Default(TWLSession),aRequest);
  aResponse.Code:=Code;
  aResponse.ContentType:='text/html; charset=utf-8';
  aResponse.Content:=LanguagePage(aResponse,Language,Title,'<h1>'+HtmlEncode(Title)+'</h1><p>'+HtmlEncode(Message)+'</p>','','html4');
  aResponse.SendContent;
end;

procedure BoardCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;BoardId,Error,Title:string;Code:Integer;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin BoardMutationFail(aRequest,aResponse,404,'Board','Board not found');Exit;end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then
  begin BoardMutationFail(aRequest,aResponse,403,'Board','Sign in required');Exit;end;
  if not VerifyActionToken(aRequest,S,'board:create') then
  begin BoardMutationFail(aRequest,aResponse,403,'Board','Bad token');Exit;end;
  Title:=Trim(aRequest.ContentFields.Values['title']);
  if (Title='') or (Pos(#0,Title)>0) then
  begin BoardMutationFail(aRequest,aResponse,400,'Board','A board title is required');Exit;end;
  Code:=CreateViewBoard(T,S.UserId,Title,'Default',BoardId,Error);
  if Code<>200 then
  begin BoardMutationFail(aRequest,aResponse,Code,'Board',Error);Exit;end;
  aResponse.Code:=303;
  aResponse.SetCustomHeader('Location',SessionUrl(BoardRoute(BoardId,BoardSlug(T.Db,BoardId)),S));
  aResponse.SendContent;
end;

procedure BoardSwimlaneCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;BoardId,AfterId,LaneId,Title,Error:string;Code:Integer;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin BoardMutationFail(aRequest,aResponse,404,'Swimlane','Board not found');Exit;end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then
  begin BoardMutationFail(aRequest,aResponse,403,'Swimlane','Sign in required');Exit;end;
  if not VerifyActionToken(aRequest,S,'board:swimlane:create') then
  begin BoardMutationFail(aRequest,aResponse,403,'Swimlane','Bad token');Exit;end;
  BoardId:=aRequest.ContentFields.Values['boardId'];AfterId:=aRequest.ContentFields.Values['afterId'];Title:=Trim(aRequest.ContentFields.Values['title']);
  if (BoardId='') or (Pos(#0,BoardId+AfterId+Title)>0) or (Title='') then
  begin BoardMutationFail(aRequest,aResponse,400,'Swimlane','Invalid swimlane request');Exit;end;
  Code:=CreateViewSwimlane(T,S.UserId,BoardId,AfterId,False,Title,False,LaneId,Error);
  if Code<>200 then
  begin BoardMutationFail(aRequest,aResponse,Code,'Swimlane',Error);Exit;end;
  aResponse.Code:=303;
  aResponse.SetCustomHeader('Location',SessionUrl(BoardRoute(BoardId,BoardSlug(T.Db,BoardId))+'?view=all',S));
  aResponse.SendContent;
end;

procedure BoardListCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;BoardId,SwimlaneId,AfterId,ListId,Title,Error:string;Code:Integer;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin BoardMutationFail(aRequest,aResponse,404,'List','Board not found');Exit;end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then
  begin BoardMutationFail(aRequest,aResponse,403,'List','Sign in required');Exit;end;
  if not VerifyActionToken(aRequest,S,'board:list:create') then
  begin BoardMutationFail(aRequest,aResponse,403,'List','Bad token');Exit;end;
  BoardId:=aRequest.ContentFields.Values['boardId'];SwimlaneId:=aRequest.ContentFields.Values['swimlaneId'];
  AfterId:=aRequest.ContentFields.Values['afterId'];Title:=Trim(aRequest.ContentFields.Values['title']);
  if (BoardId='') or (Pos(#0,BoardId+SwimlaneId+AfterId+Title)>0) or (Title='') then
  begin BoardMutationFail(aRequest,aResponse,400,'List','Invalid list request');Exit;end;
  Code:=CreateViewList(T,S.UserId,BoardId,SwimlaneId,AfterId,Title,ListId,Error);
  if Code<>200 then
  begin BoardMutationFail(aRequest,aResponse,Code,'List',Error);Exit;end;
  aResponse.Code:=303;
  aResponse.SetCustomHeader('Location',SessionUrl(BoardRoute(BoardId,BoardSlug(T.Db,BoardId))+'?view=all',S));
  aResponse.SendContent;
end;

procedure BoardCardCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;BoardId,SwimlaneId,ListId,CardId,Title,Error:string;Code:Integer;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin BoardMutationFail(aRequest,aResponse,404,'Card','Board not found');Exit;end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then
  begin BoardMutationFail(aRequest,aResponse,403,'Card','Sign in required');Exit;end;
  if not VerifyActionToken(aRequest,S,'board:card:create') then
  begin BoardMutationFail(aRequest,aResponse,403,'Card','Bad token');Exit;end;
  BoardId:=aRequest.ContentFields.Values['boardId'];SwimlaneId:=aRequest.ContentFields.Values['swimlaneId'];
  ListId:=aRequest.ContentFields.Values['listId'];Title:=Trim(aRequest.ContentFields.Values['title']);
  if (BoardId='') or (ListId='') or (Pos(#0,BoardId+SwimlaneId+ListId+Title)>0) or (Title='') then
  begin BoardMutationFail(aRequest,aResponse,400,'Card','Invalid card request');Exit;end;
  Code:=CreateViewCard(T,S.UserId,BoardId,ListId,SwimlaneId,Title,'bottom',CardId,Error);
  if Code<>200 then
  begin BoardMutationFail(aRequest,aResponse,Code,'Card',Error);Exit;end;
  aResponse.Code:=303;
  aResponse.SetCustomHeader('Location',SessionUrl(CardRoute(BoardId,BoardSlug(T.Db,BoardId),CardId),S));
  aResponse.SendContent;
end;

procedure BoardCardUpdateEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;BoardId,CardId,Title,Description,Error:string;Code:Integer;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin BoardMutationFail(aRequest,aResponse,404,'Card','Board not found');Exit;end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then
  begin BoardMutationFail(aRequest,aResponse,403,'Card','Sign in required');Exit;end;
  if not VerifyActionToken(aRequest,S,'board:card:update') then
  begin BoardMutationFail(aRequest,aResponse,403,'Card','Bad token');Exit;end;
  BoardId:=aRequest.ContentFields.Values['boardId'];CardId:=aRequest.ContentFields.Values['cardId'];
  Title:=Trim(aRequest.ContentFields.Values['title']);Description:=aRequest.ContentFields.Values['description'];
  if (BoardId='') or (CardId='') or (Pos(#0,BoardId+CardId+Title+Description)>0) or (Title='') then
  begin BoardMutationFail(aRequest,aResponse,400,'Card','Invalid card update');Exit;end;
  Code:=RenameViewCard(T,S.UserId,BoardId,CardId,Title,Error);
  if Code<>200 then begin BoardMutationFail(aRequest,aResponse,Code,'Card',Error);Exit;end;
  Code:=SetViewCardDescription(T,S.UserId,BoardId,CardId,Description,Error);
  if Code<>200 then begin BoardMutationFail(aRequest,aResponse,Code,'Card',Error);Exit;end;
  aResponse.Code:=303;
  aResponse.SetCustomHeader('Location',SessionUrl(CardRoute(BoardId,BoardSlug(T.Db,BoardId),CardId),S));
  aResponse.SendContent;
end;

procedure BoardCommentCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;BoardId,CardId,CommentId,Text,Error:string;Code:Integer;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin BoardMutationFail(aRequest,aResponse,404,'Comment','Board not found');Exit;end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then
  begin BoardMutationFail(aRequest,aResponse,403,'Comment','Sign in required');Exit;end;
  if not VerifyActionToken(aRequest,S,'board:comment:create') then
  begin BoardMutationFail(aRequest,aResponse,403,'Comment','Bad token');Exit;end;
  BoardId:=aRequest.ContentFields.Values['boardId'];CardId:=aRequest.ContentFields.Values['cardId'];
  Text:=Trim(aRequest.ContentFields.Values['comment']);
  if (BoardId='') or (CardId='') or (Pos(#0,BoardId+CardId+Text)>0) or (Text='') then
  begin BoardMutationFail(aRequest,aResponse,400,'Comment','Invalid comment');Exit;end;
  Code:=AddViewComment(T,S.UserId,BoardId,CardId,Text,CommentId,Error);
  if Code<>200 then begin BoardMutationFail(aRequest,aResponse,Code,'Comment',Error);Exit;end;
  aResponse.Code:=303;
  aResponse.SetCustomHeader('Location',SessionUrl(CardRoute(BoardId,BoardSlug(T.Db,BoardId),CardId),S));
  aResponse.SendContent;
end;

procedure BoardChecklistCreateEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;BoardId,CardId,ChecklistId,Title,Error:string;Code:Integer;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin BoardMutationFail(aRequest,aResponse,404,'Checklist','Board not found');Exit;end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then
  begin BoardMutationFail(aRequest,aResponse,403,'Checklist','Sign in required');Exit;end;
  if not VerifyActionToken(aRequest,S,'board:checklist:create') then
  begin BoardMutationFail(aRequest,aResponse,403,'Checklist','Bad token');Exit;end;
  BoardId:=aRequest.ContentFields.Values['boardId'];CardId:=aRequest.ContentFields.Values['cardId'];
  Title:=Trim(aRequest.ContentFields.Values['title']);
  if (BoardId='') or (CardId='') or (Pos(#0,BoardId+CardId+Title)>0) or (Title='') then
  begin BoardMutationFail(aRequest,aResponse,400,'Checklist','Invalid checklist');Exit;end;
  Code:=CreateViewChecklist(T,S.UserId,BoardId,CardId,Title,ChecklistId,Error);
  if Code<>200 then begin BoardMutationFail(aRequest,aResponse,Code,'Checklist',Error);Exit;end;
  aResponse.Code:=303;
  aResponse.SetCustomHeader('Location',SessionUrl(CardRoute(BoardId,BoardSlug(T.Db,BoardId),CardId),S));
  aResponse.SendContent;
end;

// The retro card page's checklist forms: add, toggle and delete an item, or
// delete a checklist. The wlapi helpers check board and card permissions.
procedure BoardChecklistItemEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;BoardId,CardId,ChecklistId,ItemId,Op,Title,Error:string;Code:Integer;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin BoardMutationFail(aRequest,aResponse,404,'Checklist','Board not found');Exit;end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then
  begin BoardMutationFail(aRequest,aResponse,403,'Checklist','Sign in required');Exit;end;
  if not VerifyActionToken(aRequest,S,'board:checklist:item') then
  begin BoardMutationFail(aRequest,aResponse,403,'Checklist','Bad token');Exit;end;
  BoardId:=aRequest.ContentFields.Values['boardId'];CardId:=aRequest.ContentFields.Values['cardId'];
  ChecklistId:=aRequest.ContentFields.Values['checklistId'];ItemId:=aRequest.ContentFields.Values['itemId'];
  Op:=aRequest.ContentFields.Values['op'];Title:=Trim(aRequest.ContentFields.Values['title']);
  if (BoardId='') or (CardId='') or (ChecklistId='') or
    (Pos(#0,BoardId+CardId+ChecklistId+ItemId+Title)>0) then
  begin BoardMutationFail(aRequest,aResponse,400,'Checklist','Invalid checklist');Exit;end;
  if (Op='add') and (Title<>'') then
    Code:=AddViewChecklistItem(T,S.UserId,BoardId,CardId,ChecklistId,Title,ItemId,Error)
  else if (Op='toggle') and (ItemId<>'') then
    Code:=ToggleViewChecklistItem(T,S.UserId,BoardId,CardId,ChecklistId,ItemId,Error)
  else if (Op='delete') and (ItemId<>'') then
    Code:=DeleteViewChecklistItem(T,S.UserId,BoardId,CardId,ChecklistId,ItemId,Error)
  else if Op='delete-checklist' then
    Code:=DeleteViewChecklist(T,S.UserId,BoardId,CardId,ChecklistId,Error)
  else begin Code:=400;Error:='Invalid checklist operation';end;
  if Code<>200 then begin BoardMutationFail(aRequest,aResponse,Code,'Checklist',Error);Exit;end;
  aResponse.Code:=303;
  aResponse.SetCustomHeader('Location',SessionUrl(CardRoute(BoardId,BoardSlug(T.Db,BoardId),CardId),S));
  aResponse.SendContent;
end;

procedure BoardEndpoint(aRequest:TRequest; aResponse:TResponse);
var T:TWLTenant; S:TWLSession; Body,Dir,Title,ViewCommand,MapTarget:string; MapSeparator:Integer;Language:TWLLanguage;Words:TWLTranslator;
begin
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin
    aResponse.Code:=404; aResponse.ContentType:='text/html; charset=utf-8';
    aResponse.Content:=LanguagePage(aResponse,ViewerLanguage(nil,Default(TWLSession),aRequest),
      'Not found','<p>Unknown domain</p>','','html4'); aResponse.SendContent; Exit;
  end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then S:=Default(TWLSession);
  S.LanguageTag:=RequestLanguageTag(aRequest);
  Language:=ViewerLanguage(T.Db,S,aRequest);
  if Language.Rtl then Dir:='rtl' else Dir:='ltr';
  Words:=TWLTranslator.Create(Language);
  try
  Title:=Words.Text('board','Board');
  ViewCommand:='';
  if aRequest.ContentFields.Values['viewport_only']='1' then
  begin
    if NormalizeMoveSubmit(aRequest.ContentFields) then
      ViewCommand:=aRequest.ContentFields.Values['dir'];
  end
  else ViewCommand:=aRequest.QueryFields.Values['viewport_dir'];
  MapTarget:=aRequest.ContentFields.Values['view_map'];
  MapSeparator:=Pos(':',MapTarget);
  if MapSeparator>0 then
  begin
    aRequest.QueryFields.Values['x']:=Copy(MapTarget,1,MapSeparator-1);
    aRequest.QueryFields.Values['y']:=Copy(MapTarget,MapSeparator+1,Length(MapTarget));
  end;
  if (MapSeparator>0) or (aRequest.ContentFields.IndexOfName('view_resize')>=0) then
    aRequest.QueryFields.Values['view']:='';
  if (aRequest.ContentFields.IndexOfName('view_resize')>=0) or
    ((aRequest.PathInfo='/board') and (aRequest.ContentFields.Values['viewport_only']<>'1') and
    (aRequest.ContentFields.IndexOfName('cols')>=0) and (aRequest.ContentFields.IndexOfName('rows')>=0)) then
  begin
    aRequest.QueryFields.Values['cols']:=aRequest.ContentFields.Values['cols'];
    aRequest.QueryFields.Values['rows']:=aRequest.ContentFields.Values['rows'];
  end;
  Body:=BoardHtml(T.Db,aRequest.QueryFields.Values['id'],S,Dir,
    StrToIntDef(aRequest.QueryFields.Values['x'],1),StrToIntDef(aRequest.QueryFields.Values['y'],1),
    aRequest.QueryFields.Values['view']='all','','',Language.Tag,aRequest.QueryFields.Values['expand'],aRequest.QueryFields.Values['subtasks'],
    MainNavigation(T.Db,S,Language.Tag,T.IsAdmin,
      BoardRoute(aRequest.QueryFields.Values['id'],BoardSlug(T.Db,aRequest.QueryFields.Values['id']))),
    StrToIntDef(aRequest.QueryFields.Values['cols'],6),
    StrToIntDef(aRequest.QueryFields.Values['rows'],4),ViewCommand);
  if Body='' then begin
    aResponse.Code:=404;
    aResponse.Content:=LanguagePage(aResponse,Language,Title,'<p>'+HtmlEncode(Words.Text('board-not-found','Board not found'))+'</p>','','html4');
  end
  else begin
    aResponse.Code:=200; aResponse.Content:=LanguagePage(aResponse,Language,Title,Body+EnhancementScripts(wbUnknown),Dir,'html4'); end;
  aResponse.ContentType:='text/html; charset=utf-8'; aResponse.SendContent;
  finally Words.Free;end;
end;
procedure BoardCalendarEndpoint(Request:TRequest;Response:TResponse);
const
  WeekdayKeys:array[0..6] of string=('monday','tuesday','wednesday','thursday','friday','saturday','sunday');
  Weekdays:array[0..6] of string=('Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday');
var
  T:TWLTenant; S:TWLSession; Language:TWLLanguage; Words:TWLTranslator;
  Board,MonthArg,MonthKey,NextKey,Title,Body,Path,DayKey,Color:string;
  Today,MonthDate,RequestedDate,NextMonth:TDateTime;
  Year,Month,Day:Word;
  Offset,Slot,Count,Card,Column:Integer;
  Boards,Cards:TWLRows; Available,YearView:Boolean;
  Step,FirstCard:Integer;
  DayDate:TDateTime;
  MonthPath,SelectedMonth:string;
begin
  T:=Default(TWLTenant);
  S:=Default(TWLSession);
  Board:=Request.QueryFields.Values['id'];
  Today:=Date;
  DecodeDate(Today,Year,Month,Day);
  MonthDate:=EncodeDate(Year,Month,1);
  MonthArg:=Request.QueryFields.Values['month'];
  if (Length(MonthArg)=7) and
    TryEncodeDate(StrToIntDef(Copy(MonthArg,1,4),0),StrToIntDef(Copy(MonthArg,6,2),0),1,RequestedDate) and
    (FormatDateTime('yyyy-mm',RequestedDate)=MonthArg) and (YearOf(RequestedDate)<9999) then
    MonthDate:=RequestedDate;
  SelectedMonth:=FormatDateTime('yyyy-mm',MonthDate);
  YearView:=Request.QueryFields.Values['range']='year';
  Step:=1;
  if YearView then
  begin
    MonthDate:=EncodeDate(YearOf(MonthDate),1,1);
    Step:=12;
  end;
  MonthKey:=FormatDateTime('yyyy-mm',MonthDate);
  NextMonth:=IncMonth(MonthDate,Step);
  NextKey:=FormatDateTime('yyyy-mm',NextMonth);
  Available:=False;
  if ResolveTenant(Request,T) and TenantOpen(T) then
  begin
    if not ValidateSession(T.Db,Request,SessionIdFromRequest(Request),S) then S:=Default(TWLSession);
    if (Board<>'') and (Pos(#0,Board)=0) and T.Db.BeginRead then
    try
      if BoardCanRead(T.Db,S.UserId,Board) then
      begin
        Boards:=T.Db.Query('SELECT title FROM boards WHERE id='+QuotedStr(Board)+';');
        Available:=Length(Boards)=1;
        if Available then
          Cards:=T.Db.Query('SELECT c.id,c.title,substr(c.dueAt,1,10),c.color FROM cards c '+
            'JOIN lists l ON l.id=c.listId AND l.boardId=c.boardId AND l.archived=0 AND l.deletedAt IS NULL '+
            'JOIN swimlanes s ON s.id=c.swimlaneId AND s.boardId=c.boardId AND s.archived=0 '+
            'WHERE c.boardId='+QuotedStr(Board)+' AND c.archived=0 AND c.deletedAt IS NULL '+
            'AND c.dueAt>='+QuotedStr(MonthKey+'-01')+' AND c.dueAt<'+QuotedStr(NextKey+'-01')+
            ' ORDER BY substr(c.dueAt,1,10),c.sort,c.id;');
      end;
    finally
      if not T.Db.EndRead then Available:=False;
    end;
  end;
  Language:=ViewerLanguage(T.Db,S,Request);
  S.LanguageTag:=Language.Tag;
  Words:=TWLTranslator.Create(Language);
  try
    Title:=Words.Text('calendar','Calendar');
    Response.ContentType:='text/html; charset=utf-8';
    Response.SetCustomHeader('Cache-Control','no-store');
    Response.SetCustomHeader('Referrer-Policy','no-referrer');
    if not Available then
    begin
      Response.Code:=404;
      Body:='<p>'+HtmlEncode(Words.Text('board-not-found','Board not found'))+'</p>';
    end
    else
    begin
      Response.Code:=200;
      Path:='/board/calendar?id='+HTTPEncode(Board);
      Body:='<h1>'+HtmlEncode(Title+' — '+Boards[0][0])+'</h1>'+
        MainNavigation(T.Db,S,Language.Tag,T.IsAdmin)+
        NavigationButton(BoardRoute(Board,BoardSlug(T.Db,Board))+'?view=all',Words.Text('board','Board'),S);
      MonthPath:=Path+'&month=';
      Body:=Body+NavigationButton(MonthPath+SelectedMonth,Words.Text('month','Month'),S)+
        NavigationButton(MonthPath+SelectedMonth+'&range=year',Words.Text('gantt-view-year','Year'),S);
      if YearView then Path:=Path+'&range=year';
      if MonthDate>EncodeDate(1,1,1) then
        Body:=Body+NavigationButton(Path+'&month='+FormatDateTime('yyyy-mm',IncMonth(MonthDate,-Step)),
          Words.Text('previous','Previous'),S);
      Body:=Body+NavigationButton(Path,Words.Text('today','Today'),S);
      if YearOf(NextMonth)<9999 then
        Body:=Body+NavigationButton(Path+'&month='+NextKey,Words.Text('next','Next'),S);
      if YearView then
      begin
        Body:=Body+'<table border="1" cellpadding="3" cellspacing="0"><caption>'+
          Copy(MonthKey,1,4)+'</caption><thead><tr><th scope="col">'+
          HtmlEncode(Words.Text('month','Month'))+'</th>';
        for Day:=1 to 31 do Body:=Body+'<th scope="col">'+IntToStr(Day)+'</th>';
        Body:=Body+'</tr></thead><tbody>';
        Card:=0;
        for Month:=1 to 12 do
        begin
          DayDate:=EncodeDate(YearOf(MonthDate),Month,1);
          DayKey:=FormatDateTime('yyyy-mm',DayDate);
          Body:=Body+'<tr><th scope="row">'+NavigationButton(MonthPath+DayKey,DayKey,S)+'</th>';
          Count:=DaysInAMonth(YearOf(MonthDate),Month);
          for Day:=1 to 31 do
          begin
            if Day>Count then
            begin
              Body:=Body+'<td bgcolor="#dddddd">&nbsp;</td>';
              Continue;
            end;
            Column:=DayOfTheWeek(DayDate)-1;
            Color:='#ffffff';
            if Column>=5 then Color:='#eeeeee';
            if DayDate=Today then Color:='#d1e7dd';
            DayKey:=FormatDateTime('yyyy-mm-dd',DayDate);
            while (Card<Length(Cards)) and (Cards[Card][2]<DayKey) do Inc(Card);
            FirstCard:=Card;
            while (Card<Length(Cards)) and (Cards[Card][2]=DayKey) do Inc(Card);
            Body:=Body+'<td align="center"'+BgColorAttr(Color)+'>'+
              HtmlEncode(UTF8Encode(Copy(UTF8Decode(Words.Text(WeekdayKeys[Column],Weekdays[Column])),1,2)));
            if Card>FirstCard then Body:=Body+'<br><b>'+IntToStr(Card-FirstCard)+'</b>';
            Body:=Body+'</td>';
            DayDate:=DayDate+1;
          end;
          Body:=Body+'</tr>';
        end;
      end
      else
      begin
        Body:=Body+'<table width="100%" border="1" cellpadding="5" cellspacing="0"><caption>'+
          HtmlEncode(MonthKey)+'</caption><thead><tr>';
        for Column:=0 to 6 do
          Body:=Body+'<th scope="col" bgcolor="#f2f2f2">'+HtmlEncode(Words.Text(WeekdayKeys[Column],Weekdays[Column]))+'</th>';
        Body:=Body+'</tr></thead><tbody>';
        Offset:=DayOfTheWeek(MonthDate)-1;
        Count:=DaysInAMonth(YearOf(MonthDate),MonthOf(MonthDate));
        Slot:=0;
        Card:=0;
        while Slot<Offset+Count do
        begin
          Body:=Body+'<tr>';
          for Column:=0 to 6 do
          begin
            if (Slot<Offset) or (Slot>=Offset+Count) then
              Body:=Body+'<td bgcolor="#eeeeee">&nbsp;</td>'
            else
            begin
              Day:=Slot-Offset+1;
              DayKey:=FormatDateTime('yyyy-mm-dd',MonthDate+Day-1);
              Color:='#ffffff';
              if MonthDate+Day-1=Today then Color:='#d1e7dd';
              Body:=Body+'<td valign="top"'+BgColorAttr(Color)+'><b>'+IntToStr(Day)+'</b>';
              while (Card<Length(Cards)) and (Cards[Card][2]<DayKey) do Inc(Card);
              while (Card<Length(Cards)) and (Cards[Card][2]=DayKey) do
              begin
                Body:=Body+'<div'+BgColorAttr(Cards[Card][3])+'>'+
                  NavigationButton(CardRoute(Board,BoardSlug(T.Db,Board),Cards[Card][0]),
                    CardCaption(Cards[Card][1],Words),S)+'</div>';
                Inc(Card);
              end;
              Body:=Body+'</td>';
            end;
            Inc(Slot);
          end;
          Body:=Body+'</tr>';
        end;
      end;
      Body:=Body+'</tbody></table>';
    end;
    Response.Content:=LanguagePage(Response,Language,Title,Body,'','html4');
    Response.SendContent;
  finally Words.Free;end;
end;

function ReactionAction(const Board,Card,CommentId:string):string;
begin
  Result:='board:reaction:'+IntToStr(Length(Board))+':'+Board+IntToStr(Length(Card))+':'+Card+CommentId;
end;

function CommentReactionsHtml(const Counts:TWLRows;Words:TWLTranslator;const CommentId,Action,Hidden:string;CanComment:Boolean):string;
var Row:TWLRow;Code,Buttons,Caption:string;Seen:Boolean;
  procedure Button(const Encoded,Count:string;Mine:Boolean);
  var Emoji,Verb,Pressed:string;
  begin
    Emoji:=ReactionEmoji(Encoded);
    if Emoji='' then Exit;
    if Count<>'' then Emoji:=Emoji+' '+Count;
    if not CanComment then begin Buttons:=Buttons+'<span>'+HtmlEncode(Emoji)+'</span> ';Exit;end;
    if Mine then begin Verb:='remove:';Pressed:='true';end
    else begin Verb:='add:';Pressed:='false';end;
    Buttons:=Buttons+'<button type="submit" name="reaction" value="'+Verb+Copy(Encoded,3,Length(Encoded)-3)+
      '" aria-pressed="'+Pressed+'">'+HtmlEncode(Emoji)+'</button> ';
  end;
begin
  Buttons:='';
  for Row in Counts do if Row[3]=CommentId then Button(Row[0],Row[1],Row[2]='1');
  if CanComment then
    for Code in ['&#128077;','&#128078;','&#10084;','&#128516;','&#127881;','&#128064;'] do
    begin
      Seen:=False;
      for Row in Counts do if (Row[3]=CommentId) and (Row[0]=Code) then begin Seen:=True;Break;end;
      if not Seen then Button(Code,'',False);
    end;
  if not CanComment then Exit(Buttons);
  Caption:=Words.Text('addReactionPopup-title','Add reaction');
  Result:='<form class="comment-reactions" action="'+HtmlAttr(Action)+'" method="post" aria-label="'+
    HtmlAttr(Caption)+'">'+Hidden+Buttons+'</form>';
end;

procedure BoardCardEndpoint(aRequest:TRequest; aResponse:TResponse);
var T:TWLTenant;S:TWLSession;Language:TWLLanguage;Words:TWLTranslator;Selector:TSelectionScope;
  Board,Card,BoardKey,CardKey,ChecklistKey,Scope,Title,Body,Dir,TimeLabel,FieldsHtml:string;
  ReactionId,Permission,Error,Hidden,Toggle:string;CanComment:Boolean;Comment:TWLRow;
  Rows,Subtasks,Checklists,Items,Files,Counts:TWLRows;Subtask,Checklist,Item,Attached:TWLRow;Open,Snapshot,Writable:Boolean;
  function Assignments(const TableName,Caption:string):string;
  var Names:TWLRows;Name:TWLRow;
  begin
    Result:='';
    Names:=T.Db.Query('SELECT DISTINCT users.username FROM '+TableName+' JOIN users ON users.id='+TableName+
      '.userId WHERE '+TableName+'.cardId='+CardKey+' AND '+Selector.StringField(TableName,'userId')+
      ' AND '+Selector.StringField('users','id')+' ORDER BY users.username;');
    if Length(Names)=0 then Exit;
    Result:='<h2>'+HtmlEncode(Caption)+'</h2><ul>';
    for Name in Names do Result:=Result+'<li>'+HtmlEncode(Name[0])+'</li>';
    Result:=Result+'</ul>';
  end;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  Open:=ResolveTenant(aRequest,T) and TenantOpen(T);
  if Open and not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then S:=Default(TWLSession);
  S.LanguageTag:=RequestLanguageTag(aRequest);
  Language:=ViewerLanguage(T.Db,S,aRequest);
  if Language.Rtl then Dir:='rtl' else Dir:='ltr';
  Words:=TWLTranslator.Create(Language);
  try
    Title:=Words.Text('card','Card');Body:='';aResponse.Code:=404;
    Board:=aRequest.QueryFields.Values['id'];Card:=aRequest.QueryFields.Values['card'];
    if Open and SameText(aRequest.Method,'POST') and (aRequest.ContentFields.Values['reaction']<>'') then
    begin
      ReactionId:=aRequest.ContentFields.Values['commentId'];
      if (S.UserId='') or not VerifyActionToken(aRequest,S,ReactionAction(Board,Card,ReactionId)) then aResponse.Code:=403
      else aResponse.Code:=SetViewReaction(T.Db,S.UserId,Board,Card,ReactionId,aRequest.ContentFields.Values['reaction'],Error);
      if aResponse.Code=200 then
      begin
        aResponse.Code:=303;
        aResponse.SetCustomHeader('Location',CardUrl(T.Db,Board,Card,S));
      end;
      aResponse.SendContent;Exit;
    end;
    if Open and (Board<>'') and (Card<>'') and (Pos(#0,Board+Card)=0) and T.Db.BeginRead then
    begin
      try
        if BoardCanRead(T.Db,S.UserId,Board) then
        begin
          BoardKey:=QuotedStr(Board);CardKey:=QuotedStr(Card);
          Selector:=TSelectionScope.Create(T.Db);
          try
            Rows:=T.Db.Query('SELECT title,description,CASE WHEN spentTime<>0 AND EXISTS(SELECT 1 FROM boards '+
              'WHERE id='+BoardKey+' AND COALESCE(json_extract(settings_json,''$.allowsSpentTime''),1)=1) '+
              'THEN spentTime END,isOvertime,EXISTS(SELECT 1 FROM boards WHERE id='+BoardKey+
              ' AND COALESCE(json_type(settings_json,''$.allowsCustomFields''),'''')<>''false'') FROM cards WHERE id='+CardKey+' AND boardId='+BoardKey+
              ' AND archived=0 AND deletedAt IS NULL AND '+Selector.StringField('cards','id')+
              ' AND '+Selector.StringField('cards','boardId')+';');
            if Length(Rows)=1 then
            begin
              Title:=CardCaption(Rows[0][0],Words);
              Body:='<p><a href="'+HtmlAttr(SessionUrl(BoardRoute(Board,BoardSlug(T.Db,Board)),S))+'">'+
                HtmlEncode(Words.Text('board','Board'))+'</a></p><h1>'+HtmlEncode(Title)+'</h1>'+
                MainNavigation(T.Db,S,Language.Tag,T.IsAdmin);
              if Rows[0][1]<>'' then Body:=Body+'<p>'+HtmlEncode(Rows[0][1])+'</p>';
              if (Rows[0][4]='1') and BoardCanWrite(T.Db,S.UserId,Board) then
              begin
                FieldsHtml:=CardFieldsHtml(T.Db,S,Board,Card,Words,False);
                if FieldsHtml<>'' then Body:=Body+'<div class="card-custom-fields"><h2>'+
                  HtmlEncode(Words.Text('custom-fields','Custom Fields'))+'</h2>'+FieldsHtml+'</div>';
              end;
              if Rows[0][2]<>'' then
              begin
                if Rows[0][3]='1' then TimeLabel:=Words.Text('overtime-hours','Overtime (hours)')
                else TimeLabel:=Words.Text('spent-time-hours','Spent time (hours)');
                Body:=Body+'<h2>'+HtmlEncode(TimeLabel)+'</h2><p>'+HtmlEncode(Rows[0][2])+'</p>';
              end;
              Body:=Body+Assignments('card_members',Words.Text('members','Members'))+
                Assignments('card_assignees',Words.Text('assignees','Assignees'));
              Writable:=(S.UserId<>'') and BoardCanWrite(T.Db,S.UserId,Board);
              if Writable then
              begin
                Body:=Body+'<form method="POST" action="/board/card/update">'+
                  AuthHiddenFields(S,'board:card:update')+
                  '<input type="hidden" name="sessionId" value="'+HtmlAttr(S.SessionId)+'">'+
                  '<input type="hidden" name="boardId" value="'+HtmlAttr(Board)+'">'+
                  '<input type="hidden" name="cardId" value="'+HtmlAttr(Card)+'">'+
                  '<label>'+HtmlEncode(Words.Text('title','Title'))+' '+
                  '<input type="text" name="title" value="'+HtmlAttr(Rows[0][0])+'" required></label><br>'+
                  '<label>'+HtmlEncode(Words.Text('description','Description'))+'<br>'+
                  '<textarea name="description" rows="5" cols="40">'+HtmlEncode(Rows[0][1])+'</textarea></label> '+
                  '<input type="submit" value="'+HtmlEncode(Words.Text('save','Save'))+'"></form>'+
                  '<form method="POST" action="/board/comment/create">'+
                  AuthHiddenFields(S,'board:comment:create')+
                  '<input type="hidden" name="sessionId" value="'+HtmlAttr(S.SessionId)+'">'+
                  '<input type="hidden" name="boardId" value="'+HtmlAttr(Board)+'">'+
                  '<input type="hidden" name="cardId" value="'+HtmlAttr(Card)+'">'+
                  '<label>'+HtmlEncode(Words.Text('comment','Comment'))+'<br>'+
                  '<textarea name="comment" rows="3" cols="40" required></textarea></label> '+
                  '<input type="submit" value="'+HtmlEncode(Words.Text('add','Add'))+'"></form>'+
                  '<form method="POST" action="/board/checklist/create">'+
                  AuthHiddenFields(S,'board:checklist:create')+
                  '<input type="hidden" name="sessionId" value="'+HtmlAttr(S.SessionId)+'">'+
                  '<input type="hidden" name="boardId" value="'+HtmlAttr(Board)+'">'+
                  '<input type="hidden" name="cardId" value="'+HtmlAttr(Card)+'">'+
                  '<label>'+HtmlEncode(Words.Text('checklist','Checklist'))+' '+
                  '<input type="text" name="title" required></label> '+
                  '<input type="submit" value="'+HtmlEncode(Words.Text('add','Add'))+'"></form>';
              end;
              Subtasks:=T.Db.Query('SELECT id,title FROM cards WHERE boardId='+BoardKey+
                ' AND parentId='+CardKey+' AND id<>'+CardKey+' AND archived=0 AND deletedAt IS NULL AND '+
                Selector.StringField('cards','id')+' AND '+Selector.StringField('cards','boardId')+
                ' AND '+Selector.StringField('cards','parentId')+' ORDER BY sort,id;');
              if Length(Subtasks)>0 then
              begin
                Body:=Body+'<h2>'+HtmlEncode(Words.Text('subtasks','Subtasks'))+'</h2><ul>';
                for Subtask in Subtasks do
                  Body:=Body+'<li><a href="'+HtmlAttr(CardUrl(T.Db,Board,Subtask[0],S))+'">'+
                    HtmlEncode(CardCaption(Subtask[1],Words))+'</a></li>';
                Body:=Body+'</ul>';
              end;
              Files:=nil;
              Writable:=(S.UserId<>'') and BoardCanWrite(T.Db,S.UserId,Board);
              if S.UserId<>'' then Files:=T.Db.Query('SELECT id,name FROM attachments WHERE '+ActiveCardAttachments(T.Db,Selector,Board,Card)+
                ' ORDER BY createdAt,id;');
              if Length(Files)>0 then
              begin
                Body:=Body+'<h2>'+HtmlEncode(Words.Text('attachments','Attachments'))+'</h2><ul>';
                for Attached in Files do
                begin
                  Body:=Body+'<li>'+AttachmentLink(Board,Card,Attached[0],Attached[1],S);
                  if Writable then Body:=Body+AttachmentForms(Board,Card,Attached[0],Attached[1],'',S,Words);
                  Body:=Body+'</li>';
                end;
                Body:=Body+'</ul>';
              end;
              if Writable then
                Body:=Body+'<form method="POST" enctype="multipart/form-data" action="/board/attachment/upload?id='+
                  HtmlAttr(HTTPEncode(Board)+'&card='+HTTPEncode(Card))+'">'+
                  AuthHiddenFields(S,AttachmentUploadAction(Board,Card))+
                  '<label for="attachment-file">'+HtmlEncode(Words.Text('attachment','Attachment'))+'</label> '+
                  '<input id="attachment-file" type="file" name="file"> <input type="submit" value="'+
                  HtmlAttr(Words.Text('upload','Upload'))+'"></form>';
              Rows:=T.Db.Query('SELECT id,text FROM card_comments WHERE cardId='+CardKey+' AND boardId='+BoardKey+
                ' AND '+Selector.StringField('card_comments','id')+' AND '+Selector.StringField('card_comments','boardId')+
                ' AND '+Selector.StringField('card_comments','cardId')+' ORDER BY createdAt,id;');
              if Length(Rows)>0 then
              begin
                Body:=Body+'<h2>'+HtmlEncode(Words.Text('comments','Comments'))+'</h2>';
                CanComment:=(S.UserId<>'') and CardReactionPermission(T.Db,S.UserId,Board,Card,Permission);
                Hidden:='';
                Counts:=ViewReactionCounts(T.Db,S.UserId,Board,Card);
                for Comment in Rows do
                begin
                  if CanComment then Hidden:=AuthHiddenFields(S,ReactionAction(Board,Card,Comment[0]))+
                    '<input type="hidden" name="commentId" value="'+HtmlAttr(Comment[0])+'">';
                  Body:=Body+'<p>'+HtmlEncode(Comment[1])+'</p>'+
                    CommentReactionsHtml(Counts,Words,Comment[0],
                      '/board/card?id='+HTTPEncode(Board)+'&card='+HTTPEncode(Card),Hidden,CanComment);
                end;
              end;
              Scope:='cardId='+CardKey+' AND '+Selector.StringField('checklists','cardId')+
                ' AND (COALESCE(boardId,'''')='''' OR (boardId='+BoardKey+' AND '+
                Selector.StringField('checklists','boardId')+'))';
              Checklists:=T.Db.Query('SELECT id,title FROM checklists WHERE '+Scope+' AND '+
                Selector.StringField('checklists','id')+' ORDER BY sort,id;');
              if Length(Checklists)>0 then
                Body:=Body+'<h2>'+HtmlEncode(Words.Text('checklists','Checklists'))+'</h2>';
              for Checklist in Checklists do
              begin
                ChecklistKey:=QuotedStr(Checklist[0]);
                Items:=T.Db.Query('SELECT title,isFinished,id FROM checklist_items WHERE checklistId='+ChecklistKey+
                  ' AND '+Selector.StringField('checklist_items','checklistId')+
                  ' AND cardId='+CardKey+' AND '+Selector.StringField('checklist_items','cardId')+
                  ' AND (COALESCE(boardId,'''')='''' OR (boardId='+BoardKey+' AND '+
                  Selector.StringField('checklist_items','boardId')+')) ORDER BY sort,id;');
                Body:=Body+'<h3>'+HtmlEncode(Checklist[1])+'</h3>';
                if Length(Items)>0 then Body:=Body+'<ul>';
                for Item in Items do
                begin
                  Body:=Body+'<li>';
                  if Writable then
                  begin
                    if Item[1]='1' then Toggle:='[x]' else Toggle:='[ ]';
                    Body:=Body+ChecklistItemForm(Board,Card,Checklist[0],Item[2],'toggle',Toggle,S)+' ';
                  end;
                  if Item[1]='1' then Body:=Body+'<s>'+HtmlEncode(Item[0])+'</s>'
                  else Body:=Body+HtmlEncode(Item[0]);
                  if Writable then
                    Body:=Body+' '+ChecklistItemForm(Board,Card,Checklist[0],Item[2],'delete',
                      Words.Text('delete','Delete'),S);
                  Body:=Body+'</li>';
                end;
                if Length(Items)>0 then Body:=Body+'</ul>';
                if Writable then
                  Body:=Body+'<form method="POST" action="/board/checklist/item">'+
                    AuthHiddenFields(S,'board:checklist:item')+
                    ChecklistItemHidden(Board,Card,Checklist[0],'','add')+
                    '<input type="text" name="title"> <input type="submit" value="'+
                    HtmlAttr(Words.Text('add-checklist-item','Add an item to checklist'))+'"></form>'+
                    ChecklistItemForm(Board,Card,Checklist[0],'','delete-checklist',
                      Words.Text('delete','Delete')+' '+Checklist[1],S);
              end;
            end;
          finally Selector.Free;end;
        end;
      finally Snapshot:=T.Db.EndRead;end;
      if not Snapshot then Body:='';
    end;
    if Body='' then
    begin
      Title:=Words.Text('card','Card');
      Body:='<p>'+HtmlEncode(Words.Text('field-link-not-found','Card not found.'))+'</p>';
    end
    else aResponse.Code:=200;
    aResponse.ContentType:='text/html; charset=utf-8';
    aResponse.Content:=LanguagePage(aResponse,Language,Title,Body,Dir,'html4');
    aResponse.SendContent;
  finally Words.Free;end;
end;

procedure BoardDropdownEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;Board,Card,Field,Option,Condition,Guard:string;
  Policy:TFieldPolicy;Selector:TSelectionScope;Rows:TWLRows;I:Integer;
  procedure Reject(Status:Integer);
  var Language:TWLLanguage;Words:TWLTranslator;Title,Body:string;
  begin
    Language:=ViewerLanguage(T.Db,S,aRequest);
    Words:=TWLTranslator.Create(Language);
    try
      Title:=Words.Text('error','Error');
      Body:='<h1>'+HtmlEncode(Title)+'</h1>';
      if (S.UserId<>'') and (Board<>'') and (Card<>'') and (Pos(#0,Board+Card)=0) then
        Body:=Body+'<p><a href="'+HtmlAttr(CardUrl(T.Db,Board,Card,S))+'">'+
          HtmlEncode(Words.Text('card','Card'))+'</a></p>';
      aResponse.Code:=Status;
      aResponse.ContentType:='text/html; charset=utf-8';
      aResponse.Content:=LanguagePage(aResponse,Language,Title,Body);
      aResponse.SendContent;
    finally Words.Free;end;
  end;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin Reject(404);Exit;end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then
  begin Reject(403);Exit;end;
  S.LanguageTag:=RequestLanguageTag(aRequest);
  Board:=aRequest.QueryFields.Values['id'];Card:=aRequest.QueryFields.Values['card'];
  Field:=aRequest.QueryFields.Values['field'];Option:=aRequest.ContentFields.Values['option'];
  if (Board='') or (Card='') or (Field='') or (Option='') or (Pos(#0,Board+Card+Field+Option)>0) then
  begin Reject(400);Exit;end;
  Policy:=nil;Selector:=nil;
  try
    try
      Policy:=TFieldPolicy.Create(T.Db,S.UserId,Board,Card);
      if not Policy.Allowed(Field,True) then
      begin Reject(403);Exit;end;
      Selector:=TSelectionScope.Create(T.Db);
      Condition:='EXISTS(SELECT 1 FROM boards WHERE id='+QuotedStr(Board)+
        ' AND COALESCE(json_type(settings_json,''$.allowsCustomFields''),'''')<>''false'')'+
        ' AND EXISTS(SELECT 1 FROM cards WHERE id='+QuotedStr(Card)+' AND boardId='+QuotedStr(Board)+
        ' AND archived=0 AND deletedAt IS NULL)'+
        ' AND EXISTS(SELECT 1 FROM card_custom_field_values WHERE cardId='+QuotedStr(Card)+
        ' AND customFieldId='+QuotedStr(Field)+')'+
        ' AND EXISTS(SELECT 1 FROM custom_fields WHERE id='+QuotedStr(Field)+' AND type=''dropdown'')'+
        ' AND (SELECT count(*) FROM custom_field_dropdown_items WHERE customFieldId='+QuotedStr(Field)+
        ' AND id='+QuotedStr(Option)+' AND '+Selector.StringField('custom_field_dropdown_items','id')+')=1';
      Rows:=T.Db.Query('SELECT '+Condition+';');
      if (Length(Rows)<>1) or (Rows[0][0]<>'1') then
      begin Reject(404);Exit;end;
      if not VerifyActionToken(aRequest,S,DropdownAction(Board,Card,Field)) then
      begin Reject(403);Exit;end;
      Guard:=Policy.Guard(Field);
      for I:=0 to Selector.Bindings.Count-1 do Guard:=Guard+Selector.Bindings[I];
      Guard:=Guard+'SELECT CASE WHEN '+Condition+' THEN 1 ELSE json(''Dropdown scope changed'') END; ';
      if not SaveCardFieldValue(T.Db,Card,Field,QuotedStr(Option),Guard) then
      begin Reject(500);Exit;end;
    except Reject(500);Exit;end;
  finally Selector.Free;Policy.Free;end;
  aResponse.Code:=303;
  aResponse.SetCustomHeader('Location',CardUrl(T.Db,Board,Card,S));
  aResponse.SendContent;
end;

procedure BoardAttachmentUploadEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;Board,Card,FileType,Id:string;
  Rows:TWLRows;Upload:TUploadedFile;Stream:TStream;Selector:TSelectionScope;
  procedure Reject(Status:Integer;const Key,Message:string);
  var Language:TWLLanguage;Words:TWLTranslator;
  begin
    Language:=ViewerLanguage(T.Db,S,aRequest);
    Words:=TWLTranslator.Create(Language);
    try
      aResponse.Code:=Status;
      aResponse.ContentType:='text/html; charset=utf-8';
      aResponse.Content:=LanguagePage(aResponse,Language,Words.Text(Key,Message),
        '<p>'+HtmlEncode(Words.Text(Key,Message))+'</p>');
      aResponse.SendContent;
    finally Words.Free;end;
  end;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin Reject(404,'page-not-found','Page not found.');Exit;end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then
  begin Reject(403,'upload-failed','Upload failed');Exit;end;
  S.LanguageTag:=RequestLanguageTag(aRequest);
  Board:=aRequest.QueryFields.Values['id'];Card:=aRequest.QueryFields.Values['card'];
  if (Board='') or (Card='') or (Pos(#0,Board+Card)>0) or not BoardCanWrite(T.Db,S.UserId,Board) then
  begin Reject(403,'upload-failed','Upload failed');Exit;end;
  Selector:=TSelectionScope.Create(T.Db);
  try
    Rows:=T.Db.Query('SELECT swimlaneId,listId FROM cards WHERE id='+QuotedStr(Card)+
      ' AND boardId='+QuotedStr(Board)+' AND archived=0 AND deletedAt IS NULL AND '+
      Selector.StringField('cards','id')+' AND '+Selector.StringField('cards','boardId')+
      ' AND '+Selector.StringField('cards','swimlaneId')+' AND '+Selector.StringField('cards','listId')+';');
  finally Selector.Free;end;
  if Length(Rows)<>1 then
  begin Reject(404,'field-link-not-found','Card not found.');Exit;end;
  if aRequest.Files.Count<>1 then
  begin Reject(400,'upload-failed','Upload failed');Exit;end;
  Upload:=aRequest.Files[0];
  if (Upload.FieldName<>'file') or (Upload.FileName='') or
    (Pos(#0,Upload.FileName+Upload.ContentType)>0) or (Pos(#13,Upload.ContentType)>0) or
    (Pos(#10,Upload.ContentType)>0) then
  begin Reject(400,'upload-failed','Upload failed');Exit;end;
  if not VerifyActionToken(aRequest,S,AttachmentUploadAction(Board,Card)) then
  begin Reject(403,'upload-failed','Upload failed');Exit;end;
  try
    Stream:=Upload.Stream;
  except
    Reject(400,'upload-failed','Upload failed');Exit;
  end;
  FileType:=Upload.ContentType;
  if FileType='' then FileType:='application/octet-stream';
  if not StoreAttachment(T,S.UserId,Board,Rows[0][0],Rows[0][1],Card,Upload.FileName,FileType,Stream,Id,True) then
  begin Reject(500,'upload-failed','Upload failed');Exit;end;
  aResponse.Code:=303;
  aResponse.SetCustomHeader('Location',CardUrl(T.Db,Board,Card,S));
  aResponse.SendContent;
end;

function ValidAttachmentStem(const Name:string):Boolean;
var I:Integer;
begin
  if (Name='') or (Name='.') or (Name='..') or (Pos('/',Name)>0) or (Pos(#92,Name)>0) then Exit(False);
  for I:=1 to Length(Name) do
    if (Name[I]<#32) or (Name[I]=#127) then Exit(False);
  Result:=True;
end;

function RenameCardAttachment(Db:TWLDb; const UserId,Board,Card,Id,NewStem:string):Integer;
var Name,Scope,CardScope,Guard,Sql,Permission:string; Before,After:TJSONObject; Rows:TWLRows; Selector:TSelectionScope; I:Integer;
begin
  Name:=Trim(NewStem);
  if (Board='') or (Card='') or (Id='') or (Pos(#0,Board+Card+Id)>0) or not ValidAttachmentStem(Name) then Exit(400);
  if not BoardCanWrite(Db,UserId,Board) then Exit(403);
  Selector:=TSelectionScope.Create(Db);
  try
    CardScope:='id='+QuotedStr(Card)+' AND boardId='+QuotedStr(Board)+
      ' AND archived=0 AND deletedAt IS NULL AND '+Selector.StringField('cards','id')+
      ' AND '+Selector.StringField('cards','boardId');
    Scope:='id='+QuotedStr(Id)+' AND '+ActiveCardAttachments(Db,Selector,Board,Card)+
      ' AND (SELECT count(*) FROM cards WHERE '+CardScope+')=1';
    Rows:=Db.Query('SELECT name,(SELECT listId FROM cards WHERE '+CardScope+') FROM attachments WHERE '+Scope+';');
    if Length(Rows)<>1 then Exit(404);
    if not CardChange(Db,UserId,Board,Rows[0][1],
      Card,wlsec.EditCard,False,Permission) then Exit(403);
    Name:=Name+ExtractFileExt(Rows[0][0]);
    if Name=Rows[0][0] then Exit(200);
    Scope:=Scope+' AND name='+QuotedStr(Rows[0][0]);
    Guard:='';
    for I:=0 to Selector.Bindings.Count-1 do Guard:=Guard+Selector.Bindings[I];
    Sql:='BEGIN IMMEDIATE;'+LineEnding+Guard+LineEnding+'SELECT CASE WHEN '+Permission+
      ' AND (SELECT count(*) FROM attachments WHERE '+Scope+')=1 THEN 1 '+
      'ELSE json(''Attachment scope changed'') END;'+LineEnding+'UPDATE attachments SET name='+QuotedStr(Name)+
      ' WHERE '+Scope+';'+LineEnding+'COMMIT;';
    if not Db.Exec(Sql) then
    begin Db.Exec('ROLLBACK;');Exit(500);end;
    Before:=TJSONObject.Create(['field','name','value',Rows[0][0]]);
    After:=TJSONObject.Create(['field','name','value',Name]);
    try
      RecordHistoryRow(Db,UserId,Board,'attachment',Id,'attachments','edited',Before,After,'','',Card);
    finally
      After.Free;
      Before.Free;
    end;
  finally Selector.Free;end;
  Result:=200;
end;

procedure BoardAttachmentRenameEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;Board,Card,Id,Name:string; Status:Integer;
  procedure Reject(Status:Integer;const Key:string='error';const Message:string='Error');
  var Language:TWLLanguage;Words:TWLTranslator;
  begin
    Language:=ViewerLanguage(T.Db,S,aRequest);
    Words:=TWLTranslator.Create(Language);
    try
      aResponse.Code:=Status;
      aResponse.ContentType:='text/html; charset=utf-8';
      aResponse.Content:=LanguagePage(aResponse,Language,Words.Text('error','Error'),
        '<p>'+HtmlEncode(Words.Text(Key,Message))+'</p>');
      aResponse.SendContent;
    finally Words.Free;end;
  end;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then
  begin Reject(404);Exit;end;
  if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then
  begin Reject(403);Exit;end;
  S.LanguageTag:=RequestLanguageTag(aRequest);
  Board:=aRequest.QueryFields.Values['id'];Card:=aRequest.QueryFields.Values['card'];
  Id:=aRequest.QueryFields.Values['file'];Name:=Trim(aRequest.ContentFields.Values['name']);
  if (Board='') or (Card='') or (Id='') or (Pos(#0,Board+Card+Id)>0) then
  begin Reject(400);Exit;end;
  if not ValidAttachmentStem(Name) then
  begin Reject(400,'invalid-file','If filename is invalid, upload or rename is cancelled.');Exit;end;
  if not BoardCanWrite(T.Db,S.UserId,Board) or
    not VerifyActionToken(aRequest,S,AttachmentEditAction('rename',Board,Card,Id)) then
  begin Reject(403);Exit;end;
  Status:=RenameCardAttachment(T.Db,S.UserId,Board,Card,Id,Name);
  if Status<>200 then begin Reject(Status);Exit;end;
  aResponse.Code:=303;
  aResponse.SetCustomHeader('Location',CardUrl(T.Db,Board,Card,S));
  aResponse.SendContent;
end;

procedure BoardAttachmentDeleteEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;Board,Card,Id:string;Language:TWLLanguage;Words:TWLTranslator;
  Status:Integer;MessageKey,Message:string;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  Board:=aRequest.QueryFields.Values['id'];Card:=aRequest.QueryFields.Values['card'];
  Id:=aRequest.QueryFields.Values['file'];
  MessageKey:='error';Message:='Error';
  if not (ResolveTenant(aRequest,T) and TenantOpen(T)) then Status:=404
  else if not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then Status:=403
  else if (Board='') or (Card='') or (Id='') or (Pos(#0,Board+Card+Id)>0) then Status:=400
  else if not BoardCanWrite(T.Db,S.UserId,Board) then Status:=403
  else if aRequest.ContentFields.Values['confirm']<>'1' then
  begin
    Status:=400;
    MessageKey:='attachmentDeletePopup-title';Message:='Delete attachment?';
  end
  else if not VerifyActionToken(aRequest,S,AttachmentEditAction('delete',Board,Card,Id)) then Status:=403
  else if not DeleteStoredAttachment(T,S.UserId,Board,Id,Card) then Status:=409
  else
  begin
    S.LanguageTag:=RequestLanguageTag(aRequest);
    aResponse.Code:=303;
    aResponse.SetCustomHeader('Location',AttachmentReturnUrl(T.Db,aRequest,Board,Card,S));
    aResponse.SendContent;Exit;
  end;
  Language:=ViewerLanguage(T.Db,S,aRequest);
  Words:=TWLTranslator.Create(Language);
  try
    aResponse.Code:=Status;
    aResponse.ContentType:='text/html; charset=utf-8';
    aResponse.Content:=LanguagePage(aResponse,Language,Words.Text('error','Error'),
      '<p>'+HtmlEncode(Words.Text(MessageKey,Message))+'</p>');
    aResponse.SendContent;
  finally Words.Free;end;
end;

procedure BoardAttachmentsEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;Language:TWLLanguage;Words:TWLTranslator;Selector:TSelectionScope;
  Board,Body,Title,Scope,Card,FilePath:string;Rows:TWLRows;Attached:TWLRow;Allowed,Writable,Snapshot:Boolean;
begin
  T:=Default(TWLTenant);S:=Default(TWLSession);
  Board:=aRequest.QueryFields.Values['id'];
  Allowed:=False;Snapshot:=False;Rows:=nil;Writable:=False;
  if ResolveTenant(aRequest,T) and TenantOpen(T) and
    ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) and
    (Board<>'') and (Pos(#0,Board)=0) and T.Db.BeginRead then
  begin
    try
      Allowed:=BoardCanRead(T.Db,S.UserId,Board);
      if Allowed then
      begin
        Writable:=BoardCanWrite(T.Db,S.UserId,Board);
        Selector:=TSelectionScope.Create(T.Db);
        try
          Scope:='attachments.boardId='+QuotedStr(Board)+' AND '+LiveAttachmentSQL(T.Db)+
            ' AND '+Selector.StringField('attachments','id')+' AND '+Selector.StringField('attachments','cardId')+
            ' AND '+Selector.StringField('attachments','boardId');
          Rows:=T.Db.Query('SELECT attachments.id,attachments.name,attachments.cardId,attachments.type FROM attachments '+
            'JOIN cards ON cards.id=attachments.cardId AND cards.boardId=attachments.boardId WHERE '+Scope+
            ' AND cards.archived=0 AND cards.deletedAt IS NULL AND '+Selector.StringField('cards','id')+
            ' AND '+Selector.StringField('cards','boardId')+' ORDER BY attachments.name,attachments.id;');
        finally Selector.Free;end;
      end;
    finally Snapshot:=T.Db.EndRead;end;
  end;
  S.LanguageTag:=RequestLanguageTag(aRequest);
  Language:=ViewerLanguage(T.Db,S,aRequest);
  Words:=TWLTranslator.Create(Language);
  try
    Title:=Words.Text('attachments','Attachments');
    aResponse.Code:=404;
    Body:='<p>'+HtmlEncode(Words.Text('board-not-found','Board not found'))+'</p>';
    if Allowed and Snapshot then
    begin
      aResponse.Code:=200;
      Body:='<p><a href="'+HtmlAttr(SessionUrl(BoardRoute(Board,BoardSlug(T.Db,Board)),S))+'">'+
        HtmlEncode(Words.Text('board','Board'))+'</a></p><h1>'+HtmlEncode(Title)+'</h1>'+
                MainNavigation(T.Db,S,Language.Tag,T.IsAdmin);
      if Length(Rows)=0 then Body:=Body+'<p>'+HtmlEncode(Words.Text('no-items-message','No items.'))+'</p>'
      else
      begin
        Body:=Body+'<ul>';
        for Attached in Rows do
        begin
          Card:=Attached[2];
          Body:=Body+'<li>'+AttachmentLink(Board,Card,Attached[0],Attached[1],S);
          if RasterAttachment(Attached[3]) then
          begin
            FilePath:=SessionUrl(AttachmentPath(Board,Card,Attached[0])+'&preview=1',S);
            Body:=Body+' <a href="'+HtmlAttr(FilePath)+'">'+HtmlEncode(Words.Text('preview','Preview'))+'</a>';
          end;
          if Writable then Body:=Body+AttachmentForms(Board,Card,Attached[0],Attached[1],'&from=attachments',S,Words);
          Body:=Body+'</li>';
        end;
        Body:=Body+'</ul>';
      end;
    end;
    aResponse.ContentType:='text/html; charset=utf-8';
    aResponse.Content:=LanguagePage(aResponse,Language,Title,Body,'','html4');
    aResponse.SendContent;
  finally Words.Free;end;
end;

procedure BoardAttachmentEndpoint(aRequest:TRequest;aResponse:TResponse);
var T:TWLTenant;S:TWLSession;Board,Card,Id,Scope,PreviewType:string;
  Selector:TSelectionScope;Rows:TWLRows;Readable,Snapshot,Open:Boolean;Language:TWLLanguage;Words:TWLTranslator;
begin
  Board:=aRequest.QueryFields.Values['id'];Card:=aRequest.QueryFields.Values['card'];Id:=aRequest.QueryFields.Values['file'];
  T:=Default(TWLTenant);S:=Default(TWLSession);
  Open:=ResolveTenant(aRequest,T) and TenantOpen(T);
  if Open and not ValidateSession(T.Db,aRequest,SessionIdFromRequest(aRequest),S) then S:=Default(TWLSession);
  Readable:=False;
  if Open and (S.UserId<>'') and (Board<>'') and (Card<>'') and (Id<>'') and (Pos(#0,Board+Card+Id)=0) and T.Db.BeginRead then
  begin
    try
      if BoardCanRead(T.Db,S.UserId,Board) then
      begin
        Selector:=TSelectionScope.Create(T.Db);
        try
          Scope:='id='+QuotedStr(Card)+' AND boardId='+QuotedStr(Board)+' AND archived=0 AND deletedAt IS NULL'+
            ' AND '+Selector.StringField('cards','id')+' AND '+Selector.StringField('cards','boardId');
          if Length(T.Db.Query('SELECT 1 FROM cards WHERE '+Scope+';'))=1 then
          begin
            Rows:=T.Db.Query('SELECT id,name,type FROM attachments WHERE id='+QuotedStr(Id)+
              ' AND '+ActiveCardAttachments(T.Db,Selector,Board,Card)+';');
            Readable:=Length(Rows)=1;
          end;
        finally Selector.Free;end;
      end;
    finally Snapshot:=T.Db.EndRead;end;
    if Snapshot and Readable then
    begin
      PreviewType:='';
      if aRequest.QueryFields.Values['preview']='1' then PreviewType:=Rows[0][2];
      if SendStoredDownload(aResponse,AttachmentReadPath(T,Id),Rows[0][1],PreviewType,aRequest) then Exit;
    end;
  end;
  aResponse.Code:=404;
  Language:=ViewerLanguage(T.Db,S,aRequest);
  Words:=TWLTranslator.Create(Language);
  try
    aResponse.ContentType:='text/html; charset=utf-8';
    aResponse.Content:=LanguagePage(aResponse,Language,Words.Text('attachments','Attachments'),
      '<p>'+HtmlEncode(Words.Text('attachment-repair-broken','Not found'))+'</p>','','html4');
    aResponse.SendContent;
  finally Words.Free;end;
end;

function BoardsView(Db:TWLDb; const W:TWidget; const S:TWLSession;const Dir,PageUrl:string):string;
begin Result:=BoardListHtml(Db,S); end;
function BoardView(Db:TWLDb; const W:TWidget; const S:TWLSession;const Dir,PageUrl:string):string;
var D:TJSONData; Id:string;Words:TWLTranslator;
begin
  Id:=''; D:=nil;
  try
    try D:=GetJSON(W.OptionsJson); if D is TJSONObject then Id:=TJSONObject(D).Get('boardId',''); except end;
  finally D.Free; end;
  Result:=BoardHtml(Db,Id,S,Dir,1,1,True,W.Id,PageUrl);
  if Result='' then
  begin
    Words:=TWLTranslator.Create(ResolveLanguage(S.LanguageTag,SessionLanguage(Db,S),''));
    try Result:='<p>'+HtmlEncode(Words.Text('board-not-found','Board not found'))+'</p>';
    finally Words.Free;end;
  end;
end;
initialization
  RegisterDataView('boards',@BoardsView);
  RegisterDataView('swimlanes',@BoardView);
  RegisterDataView('board',@BoardView);
end.
