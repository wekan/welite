unit wlh5;

{
  WeKan-Lite — the HTML5 view: Weddy's pages, which are WeKan's own markup,
  class names, CSS and script (caddy-wekan-plugin's web/templates/*.pug and
  web/static), rendered from WeLite's data. A modern browser gets these; a
  retro one gets the HTML4 view (wlview.pas chooses).

  What is here, page by page, as Weddy has it:

    layout.pug    the header: All Boards, the board's title, the HTML4/HTML5
                  toggle, the user and Log Out
    signin.pug    the sign-in form (useraccounts' #at-pwd-form)
    boards.pug    All Boards with its sections (Starred, Remaining)
    board.pug     the board: .board-wrapper, its header, the canvas with
                  swimlanes, lists and minicards, and the opened card's
                  details (.js-card-details)
    notfound.pug  "Board not found"

  Everything is read with the same queries and the same access checks as the
  HTML4 view (wlboard.pas): a board the viewer may not read is not found.
  The static files are Weddy's, under 8.3 names in public/static/.

  The HTML5 view signs in with the meteor_login_token cookie, as WeKan and
  Weddy do: a WeLite session, or a Meteor login token of a shared store.
}

{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, HTTPDefs, fpjson, wldb, wlauth, wli18n;

function MoveCardToAnotherBoard(Db: TWLDb; const UserId, Source, CardId, Destination, LaneId, ListId,
  Reason: string; out Error: string): Integer;
function CrossBoardCardScrumSql(Db:TWLDb; const Source,Destination:string;
  const CardSelection:string='SELECT id FROM structural_moving_cards'):string;
function RemapSwimlaneScrumSql(Db:TWLDb; const Source,Destination,LaneSelection:string;
  CopyRevision:Boolean=False):string;
function ReadScrumContainer(Db:TWLDb; const BoardId,Kind,Id:string;
  out TableName,ColumnName,Original:string):TJSONObject;
function ScrumContainerStorageSql(Db:TWLDb; const BoardId,Kind,Id,Tbl,Col,Original:string;
  Doc,Metadata:TJSONObject; Revision:Int64; var Guard:string):string;
function CloneScrumContainerSql(Db:TWLDb; const Kind,BoardId,OldId,NewId:string; const DestinationBoard:string=''; Metadata:TJSONObject=nil):string;
function ScrumImportIncomplete(Db:TWLDb; const BoardId:string):Boolean;
function ImportScrumTransfer(Db:TWLDb; const UserId:string; Args:TJSONArray; out Answer:string;
  NativeCards:TJSONObject=nil; NativeLists:TJSONObject=nil; NativeFields:TJSONObject=nil; NativeSql:PAnsiString=nil):Integer;
procedure CaptureScrumDaily(Db:TWLDb; const BoardId,SprintId:string);
procedure ResumeScrumRollovers(Db:TWLDb);
procedure CaptureActiveScrumDays(Db:TWLDb);

const
  LOGIN_COOKIE = 'meteor_login_token';

// The signed-in user of an HTML5 request, from the login cookie. S.SessionId
// is set when the cookie is a WeLite session (it may then also do actions).
function Html5User(Db: TWLDb; Request: TRequest; out S: TWLSession): Boolean;

// Serve a GET of the HTML5 view: /, /allboards/:section, /sign-in, a board and
// a card. Returns False when the request is not one of these, so the HTML4
// view serves it instead.
function ServeHtml5(Request: TRequest; Response: TResponse): Boolean;

// A POST of the HTML5 view's forms and of weddy.js's /_methods/ calls, by a
// viewer signed in with the login cookie and carrying no WeLite form session
// (the HTML4 view's forms always do): POST /b/:id/cards adds a card, and the
// board is drawn again for Unpoly to take its .board-wrapper. Returns False
// when the request is not one of these.
function ServeHtml5Action(Request: TRequest; Response: TResponse): Boolean;

// The Filter sidebar's Advanced Filter over a board's cards: the ids of the
// cards it selects; False when the filter does not parse. wlrules' advanced
// filter trigger reads a card with it.
function AdvancedFilterCards(Db: TWLDb; const BoardId, Filter: string; out Ids: TStringArray): Boolean;

// After a successful sign-in in the HTML5 view: the login cookie, and back to
// All Boards.
procedure Html5SignedIn(Response: TResponse; const SessionId: string);

// A sign-in refused in the HTML5 view: the sign-in form again, with WeKan's
// error and the username that was typed.
procedure Html5SignInFailed(Request: TRequest; Response: TResponse; const Username: string);

// The HTML5 view's sign-up form (Weddy's signup.pug), with an error by its
// translation key when there is one, and what was typed.
procedure Html5ExternalImport(Request: TRequest; Response: TResponse);
procedure Html5SignUpPage(Request: TRequest; Response: TResponse; Code: Integer; const ErrorKey, Fallback, Username, Email: string);

// The HTML4 view's toggle is a POST of ?ui=html5 with the page's session: put
// that session into the login cookie and send the viewer to the same page by
// GET, now in the HTML5 view. Returns True when it answered.
function SwitchToHtml5(Request: TRequest; Response: TResponse): Boolean;

// The HTML4 view after the toggle from the HTML5 view: the login cookie's
// WeLite session, when the request carries none of its own.
procedure CarryCookieSession(Request: TRequest);

// POST /logout, the HTML5 header's Log Out: the cookie's token is revoked as
// the REST API's logout revokes it, the cookie is cleared, and the viewer is
// sent to the sign-in page.
procedure Html5LogoutEndpoint(Request: TRequest; Response: TResponse);

// A request starts with no board's date format or board of its own: a
// thread's earlier request leaves none behind.
procedure ResetViewState;

// Localized summary and breakdown rows shared by the Time view and export.
function TimeBreakdown(Db:TWLDb; Words:TWLTranslator; const BoardId,Filter:string;
  People:TJSONObject=nil; Mentions:TJSONObject=nil):TJSONObject;

implementation

uses wlboard, wlthumb, wlcolors, wlanon, Math,
  StrUtils, wltenant, wlhtml, wllocale, wlaccess, wlroutes,
  wlview, wlselscp, wlrevoke, wlapi, wlferr, wlstore, wlmd, wlshared, wlpasswd, wlattemp, DateUtils, wlflag, wladvf, wlsvg, wlrules, wlchhist, wlcfjson, wlsjson, fphttpserver, ssockets, wlcfpol, wlprob, wlavatar, wldatef, wlcardst, wlrisk, wlfore, wlchtxt,
  wlmaint, wlcrypt, wlchhash, wlscrummerge, wlselect, wlcfspec;

const
  STATIC_HEAD =
    '<link rel="stylesheet" href="/static/unpoly.css">' +
    '<link rel="stylesheet" href="/static/wekan.css">' +
    '<link rel="stylesheet" href="/static/welite.css">' +
    '<script src="/static/unpoly.js"></script>' +
    '<script src="/static/interact.js"></script>' +
    '<script src="/static/weddy.js"></script>' +
    '<script src="/static/welite.js"></script>';

function E(const Value: string): string;
begin
  Result := HtmlEncode(Value);
end;

function SelectionCheckbox(Words: TWLTranslator; const Kind, Id, Title: string): string;
var Attributes: string;
begin
  if Kind = 'card' then
    Attributes := 'js-toggle-multi-selection" data-card="' + HtmlAttr(Id) + '"'
  else
    Attributes := 'js-structural-selection" data-kind="' + Kind + '" data-id="' + HtmlAttr(Id) + '"';
  Result := '<button type="button" class="materialCheckBox multi-selection-checkbox is-hidden ' + Attributes +
    ' role="checkbox" aria-checked="false" aria-label="' +
    HtmlAttr(Words.Text('multi-selection', 'Multi-Selection') + ': ' + Title) + '"></button>';
end;

// allowIsBoardAdmin: an admin of the board's own (WeKan's Boards allow rule).
function BoardOwnAdmin(Db: TWLDb; const UserId, BoardId: string): Boolean;
begin
  Result := (UserId <> '') and (BoardId <> '') and (Pos(#0, BoardId) = 0) and
    (Length(Db.Query('SELECT 1 FROM board_members WHERE boardId=' + QuotedStr(BoardId) + ' AND userId=' + QuotedStr(UserId) +
      ' AND isActive=1 AND isAdmin=1;')) > 0);
end;


function UserName(Db: TWLDb; const UserId: string): string;
var R: TWLRows;
begin
  Result := '';
  R := Db.Query('SELECT username FROM users WHERE id=' + QuotedStr(UserId) +
    ' AND COALESCE(loginDisabled,0)=0 LIMIT 1;');
  if (Length(R) = 1) and (Length(R[0]) = 1) then Result := R[0][0];
end;

function Html5User(Db: TWLDb; Request: TRequest; out S: TWLSession): Boolean;
var Token, UserId: string;
begin
  S := Default(TWLSession);
  Token := Trim(Request.CookieFields.Values[LOGIN_COOKIE]);
  Result := False;
  if Token = '' then Exit;
  if ValidateSession(Db, Request, Token, S) then Exit(True);
  S := Default(TWLSession);
  if ValidateLoginToken(Db, Request, Token, UserId) then
  begin
    S.UserId := UserId;
    S.Username := UserName(Db, UserId);
    // The token is this tenant's: its user's profile (their language) is read here.
    S.TenantDb := ExpandFileName(Db.Path);
    Result := S.Username <> '';
  end;
end;

procedure Html5SignedIn(Response: TResponse; const SessionId: string);
var C: TCookie;
begin
  C := Response.Cookies.Add;
  C.Name := LOGIN_COOKIE;
  C.Value := SessionId;
  C.Path := '/';
  C.HttpOnly := True;
  C.SameSite := ssLax;
  Response.Code := 302;
  Response.SetCustomHeader('Location', '/');
  Response.SetCustomHeader('Cache-Control', 'no-store');
  SendResponse(Response);
end;

function SwitchToHtml5(Request: TRequest; Response: TResponse): Boolean;
var T: TWLTenant; S: TWLSession; Target, Query, Slug: string; C: TCookie; i: Integer; Open: Boolean;
begin
  Result := False;
  if (Request.Method <> 'POST') or (Request.QueryFields.Values['ui'] <> 'html5') or
    (Request.ContentFields.Values['nav_view'] <> '1') then Exit;
  Result := True;
  Open := ResolveTenant(Request, T) and TenantOpen(T);
  if Open and ValidateSession(T.Db, Request, Trim(Request.ContentFields.Values['sessionId']), S) then
  begin
    C := Response.Cookies.Add;
    C.Name := LOGIN_COOKIE;
    C.Value := S.SessionId;
    C.Path := '/';
    C.HttpOnly := True;
    C.SameSite := ssLax;
  end;
  // The same page: its path and query, without the toggle's ui=.
  Target := Request.PathInfo;
  if Target = '' then Target := '/';
  Query := '';
  for i := 0 to Request.QueryFields.Count - 1 do
    if (Request.QueryFields.Names[i] <> 'ui') and (Request.QueryFields.Names[i] <> 'sessionId') and
      (Request.QueryFields.Names[i] <> '') then
    begin
      if Query <> '' then Query := Query + '&';
      Query := Query + HTTPEncode(Request.QueryFields.Names[i]) + '=' + HTTPEncode(Request.QueryFields.ValueFromIndex[i]);
    end;
  // A board or a card is shown by its WeKan route again.
  if (Target = '/board') or (Target = '/board/card') then
  begin
    if Open then Slug := BoardSlug(T.Db, Request.QueryFields.Values['id']) else Slug := 'board';
    if Target = '/board/card' then
      Target := CardRoute(Request.QueryFields.Values['id'], Slug, Request.QueryFields.Values['card'])
    else
      Target := BoardRoute(Request.QueryFields.Values['id'], Slug);
    Query := '';
  end;
  if Query <> '' then Target := Target + '?' + Query;
  Response.Code := 303;
  Response.SetCustomHeader('Location', Target);
  Response.SetCustomHeader('Cache-Control', 'no-store');
  SendResponse(Response);
end;

procedure CarryCookieSession(Request: TRequest);
var Token: string;
begin
  if SessionIdFromRequest(Request) <> '' then Exit;
  Token := Trim(Request.CookieFields.Values[LOGIN_COOKIE]);
  // Only a WeLite session id: 64 hex digits. A Meteor login token is not one,
  // and the HTML4 view never treats it as a session.
  if (Length(Token) <> 64) or (Token <> LowerCase(Token)) then Exit;
  Request.QueryFields.Values['sessionId'] := Token;
end;

// The login cookie, cleared.
procedure Html5ClearLoginCookie(Response: TResponse);
var C: TCookie;
begin
  C := Response.Cookies.Add;
  C.Name := LOGIN_COOKIE;
  C.Value := '';
  C.Path := '/';
  C.HttpOnly := True;
  C.SameSite := ssLax;
  C.Expires := EncodeDate(1970, 1, 2);
end;

procedure Html5LogoutEndpoint(Request: TRequest; Response: TResponse);
var T: TWLTenant; S: TWLSession; Token: string;
begin
  if (ResolveTenant(Request, T) and TenantOpen(T)) and Html5User(T.Db, Request, S) then
  begin
    Token := Trim(Request.CookieFields.Values[LOGIN_COOKIE]);
    try
      if not T.Db.Exec('BEGIN IMMEDIATE; ' + RevokeTokenSQL(T.Db, S.UserId, Token) + 'COMMIT;') then
        T.Db.Exec('ROLLBACK;');
    except
      T.Db.Exec('ROLLBACK;');
    end;
  end;
  Html5ClearLoginCookie(Response);
  Response.Code := 302;
  Response.SetCustomHeader('Location', '/sign-in');
  Response.SetCustomHeader('Cache-Control', 'no-store');
  SendResponse(Response);
end;

function PathAndQuery(Request: TRequest): string;
begin
  Result := Request.URI;
  if Result = '' then Result := Request.PathInfo;
end;

// WeKan's editProfilePopup (Weddy's layout.pug): the full name and initials,
// the username and the address editable when Admin Panel allows changing
// them - for a site admin always.
function EditProfilePopup(Db: TWLDb; Words: TWLTranslator; const UserId: string): string;
var R: TWLRows; Admin, Names, Mails: Boolean;
begin
  Result := '';
  R := Db.Query('SELECT u.username,COALESCE(CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.fullname'') END,''''),' +
    'COALESCE(CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.initials'') END,''''),' +
    'COALESCE((SELECT address FROM user_emails e WHERE e.userId=u.id LIMIT 1),'''') FROM users u WHERE u.id=' + QuotedStr(UserId) + ';');
  if Length(R) <> 1 then Exit;
  Admin := IsSiteAdmin(Db, UserId);
  Names := Admin or AccountSettingOn(Db, 'accounts-allowUserNameChange');
  Mails := Admin or AccountSettingOn(Db, 'accounts-allowEmailChange');
  Result := '<template class="js-pop-over-template" data-pop="edit-profile" data-title="' + HtmlAttr(Words.Text('editProfilePopup-title', 'Edit Profile')) +
    '"><form class="js-edit-profile-form" method="post" action="/profile"><label>' + E(Words.Text('fullname', 'Full Name')) +
    '<textarea class="js-profile-fullname" name="fullname" rows="2">' + E(R[0][1]) + '</textarea></label><label>' +
    E(Words.Text('username', 'Username')) + '<input class="js-profile-username" type="text" ' + IfThen(Names, 'name="username" ', '') +
    'value="' + HtmlAttr(R[0][0]) + '"' + IfThen(Names, '', ' readonly') + '></label><label>' + E(Words.Text('initials', 'Initials')) +
    '<input class="js-profile-initials" type="text" name="initials" maxlength="8" value="' + HtmlAttr(R[0][2]) + '"></label><label>' +
    E(Words.Text('email', 'Email')) + '<input class="js-profile-email" type="email" ' + IfThen(Mails, 'name="email" ', '') + 'value="' +
    HtmlAttr(R[0][3]) + '"' + IfThen(Mails, '', ' readonly') + '></label><div class="buttonsContainer"><input class="primary wide" type="submit" value="' +
    HtmlAttr(Words.Text('save', 'Save')) + '"></div></form></template>';
end;

// header.jade's quick access: Home, the toggle that collapses the header's
// icons and the page's title, in that order; then the mobile/desktop toggle,
// the first of the icons it collapses. weddy.js keeps both choices: the
// collapse for this session, the mode in localStorage's wekan-mobile-mode and
// in the user's profile.mobileMode (WeKan's setMobileMode), given here as
// data-profile.
function QuickAccessBar(Words: TWLTranslator; const TitleHtml, MobileChoice: string): string;
begin
  Result := '<div id="header-quick-access" class="nodragscroll" role="navigation" aria-label="' +
    HtmlAttr(Words.Text('all-boards', 'All Boards')) + '"><span class="home-icon allBoards">' +
    '<a class="header-home-link" href="/" up-follow title="' + HtmlAttr(Words.Text('all-boards', 'All Boards')) +
    '" aria-label="' + HtmlAttr(Words.Text('all-boards', 'All Boards')) + '"><i class="fa fa-home"></i></a>' +
    '<a class="board-header-btn js-toggle-header-icons-collapsed" href="#" title="' +
    HtmlAttr(Words.Text('toggle-header-icons-collapsed', 'Collapse/expand header icons (mobile/desktop toggle to notifications)')) +
    '" aria-label="' + HtmlAttr(Words.Text('toggle-header-icons-collapsed',
    'Collapse/expand header icons (mobile/desktop toggle to notifications)')) + '"><i class="fa fa-angle-double-left"></i></a>' +
    TitleHtml + '</span><div class="mobile-mode-toggle js-header-collapsible-icon"><a class="board-header-btn js-mobile-mode-toggle desktop-active" ' +
    'href="#" title="' + HtmlAttr(Words.Text('mobile-desktop-toggle', 'Toggle between Mobile and Desktop Mode')) + '" aria-label="' +
    HtmlAttr(Words.Text('mobile-desktop-toggle', 'Toggle between Mobile and Desktop Mode')) + '" data-profile="' + HtmlAttr(MobileChoice) +
    '"><i class="desktop-icon"><i class="fa fa-desktop"></i></i></a></div></div>';
end;

// The user's profile.mobileMode: 'true', 'false', or '' when never chosen.
function MobileModeChoice(Db: TWLDb; const UserId: string): string;
var R: TWLRows;
begin
  Result := '';
  if (Db = nil) or (UserId = '') then Exit;
  R := Db.Query('SELECT CASE json_type(profile_json,''$.mobileMode'') WHEN ''true'' THEN ''true'' WHEN ''false'' THEN ''false'' ' +
    'ELSE '''' END FROM users WHERE id=' + QuotedStr(UserId) + ' AND json_valid(profile_json);');
  if Length(R) = 1 then Result := R[0][0];
end;

// layout.pug: the document, its head, and the header bar.
// WeKan's changeLanguagePopup (userHeader.jade): every language, by its
// name, each with its language's flag, its region's flag and name, and (RTL)
// for one written right to left; the language now checked. Sent when the
// member menu's Change Language is opened, not on every page.
function LanguagePopup(Words: TWLTranslator; const Current: TWLLanguage): string;
var i, j: Integer; L: TWLLanguage; Order: array of TWLLanguage; Flag, Country, Name, Region, Dir: string;
begin
  SetLength(Order, LanguageCount);
  for i := 0 to LanguageCount - 1 do Order[i] := LanguageAt(i);
  // By name, as WeKan sorts them; a tag breaks a tie, for a stable order.
  for i := 1 to High(Order) do
  begin
    L := Order[i]; j := i - 1;
    while (j >= 0) and ((CompareStr(Order[j].Name, L.Name) > 0) or
      ((Order[j].Name = L.Name) and (CompareStr(Order[j].Tag, L.Tag) > 0))) do
    begin
      Order[j + 1] := Order[j]; Dec(j);
    end;
    Order[j + 1] := L;
  end;
  Dir := IfThen(Current.Rtl, 'rtl', 'ltr');
  Result := '<template class="js-pop-over-template" data-pop="change-language" data-popup="changeLanguagePopup" data-title="' +
    E(Words.Text('changeLanguagePopup-title', 'Change Language')) + '"><div class="header"><span class="header-title">' +
    E(Words.Text('changeLanguagePopup-title', 'Change Language')) + '</span><a class="close-btn js-close-pop-over" href="#" aria-label="' +
    E(Words.Text('close', 'Close')) + '">&times;</a></div><div class="content"><ul class="pop-over-list">';
  for i := 0 to High(Order) do
  begin
    L := Order[i];
    LanguageFlags(L.Tag, Flag, Country);
    LanguageLabelParts(L.Name, Country, Name, Region);
    Result := Result + '<li' + IfThen(L.Tag = Current.Tag, ' class="active"', '') + '><a class="js-set-language" href="#" dir="' + Dir +
      '" data-language="' + E(L.Tag) + '"><span class="language-label"><span class="language-main-line">' +
      '<span class="emoji-icon language-flags" dir="ltr" aria-hidden="true">' + Flag + '</span><bdi class="language-name">' + E(Name) +
      '</bdi>' + IfThen(L.Rtl, '<span class="language-rtl" dir="ltr">(RTL)</span>', '') + '</span>';
    if Country <> '' then
      Result := Result + '<span class="language-region">(<span class="emoji-icon language-country-flag" dir="ltr" aria-hidden="true">' +
        Country + '</span>' + IfThen(Region <> '', '&nbsp;<bdi>' + E(Region) + '</bdi>', '') + ')</span>';
    Result := Result + '</span>' + IfThen(L.Tag = Current.Tag, '<i class="fa fa-check"></i>', '') + '</a></li>';
  end;
  Result := Result + '</ul></div></template>';
end;

// Member Settings' Change Password (WeKan's changePasswordPopup, with
// AccountsTemplates' fields as Weddy's profile.pug has them): the password
// now, the new one twice, within the password policy's minimum.
function ChangePasswordContent(Db: TWLDb; Words: TWLTranslator; const ErrorKey: string): string;
var MinLength: Integer; Enforce: Boolean; Shown: string;
begin
  PasswordPolicy(Db, MinLength, Enforce);
  Shown := '';
  if ErrorKey = 'error-password-policy' then
    Shown := StringReplace(Words.Text('password-too-short', 'The password must be at least __min__ characters long.'),
      '__min__', IntToStr(MinLength), [rfReplaceAll])
  else if ErrorKey = 'password-mismatch' then Shown := Words.Text('password-mismatch', 'Passwords do not match')
  else if ErrorKey = 'login-refused-bad-password' then Shown := Words.Text('login-refused-bad-password', 'Wrong password')
  else if ErrorKey = 'login-refused-braked' then Shown := Words.Text('login-refused-braked', 'Too many failed attempts')
  else if ErrorKey <> '' then Shown := Words.Text('error-undefined', 'Something went wrong');
  Result := '<div class="setting-content profile"><h2>' + E(Words.Text('changePasswordPopup-title', 'Change Password')) + '</h2>' +
    IfThen(Shown <> '', '<p class="at-error js-profile-error">' + E(Shown) + '</p>', '') +
    '<form class="js-password-form at-form" method="post" action="/profile/password">' +
    '<label for="at-field-current_password">' + E(Words.Text('password', 'Password')) + '</label>' +
    '<input id="at-field-current_password" type="password" name="oldPassword" autocomplete="current-password" required>' +
    '<label for="at-field-password">' + E(Words.Text('change-password', 'Change password')) + '</label>' +
    '<input id="at-field-password" type="password" name="newPassword" autocomplete="new-password"' +
    IfThen(Enforce, ' minlength="' + IntToStr(MinLength) + '"', '') + ' required>' +
    '<label for="at-field-password_again">' + E(Words.Text('password-again', 'Password (again)')) + '</label>' +
    '<input id="at-field-password_again" type="password" name="newPassword2" autocomplete="new-password"' +
    IfThen(Enforce, ' minlength="' + IntToStr(MinLength) + '"', '') + ' required>' +
    '<button id="at-btn" class="at-btn primary" type="submit">' + E(Words.Text('change-password', 'Change password')) + '</button>' +
    '</form></div>';
end;

// Every language tag the view has, space-separated, for welite.js to
// choose among the browser's own as WeKan's matchBrowserLanguage does.
function LanguageTags: string;
var i: Integer;
begin
  Result := '';
  for i := 0 to LanguageCount - 1 do
  begin
    if Result <> '' then Result := Result + ' ';
    Result := Result + LanguageAt(i).Tag;
  end;
end;

// WeKan's notificationsDrawer, as Weddy's notifications_drawer.go: the
// activity types whose act-* sentence a notification shows.
const
  DRAWER_SENTENCES: array[0..53] of string = (
    'createCard', 'moveCard', 'archivedCard', 'restoredCard', 'addComment', 'joinMember', 'unjoinMember',
    'joinAssignee', 'unjoinAssignee', 'addChecklist', 'addAttachment', 'createList', 'createSwimlane', 'createBoard',
    'addedLabel', 'removedLabel', 'addBoardMember', 'removeBoardMember', 'deleteCard', 'checkedItem', 'uncheckedItem',
    'addChecklistItem', 'addLabel', 'addSubtask', 'archivedBoard', 'archivedList', 'archivedSwimlane',
    'changedBoardTitle', 'changedListTitle', 'changedSwimlaneTitle', 'completeChecklist', 'createCustomField',
    'deleteAttachment', 'deleteBoard', 'deleteComment', 'deleteCustomField', 'editCard', 'editComment',
    'importBoard', 'importCard', 'importList', 'moveCardBoard', 'moveCardToOtherBoard', 'removeBoard',
    'removeChecklist', 'removeChecklistItem', 'removedChecklistItem', 'removeLabel', 'removeList', 'removeSwimlane',
    'restoredList', 'restoredSwimlane', 'setCustomField', 'uncompleteChecklist');
  // The names an act-* sentence may hold, in the order DrawerItems reads them.
  DRAWER_PARAMS: array[0..17] of string = ('board', 'user', 'card', 'list', 'swimlane', 'oldList', 'oldSwimlane',
    'oldBoard', 'checklist', 'checklistItem', 'attachment', 'comment', 'customField', 'customFieldValue', 'label', 'member', 'assignee', 'newTitle');

// WeKan's renderNotificationItem: the board, the actor, then the sentence
// with each name in bold and quoted - the card's a link to it - and a name
// that is not there left out. Everything but the markup is escaped.
function ClearNotificationItem(const Sentence: string; const Params: array of string; const CardUrl: string): string;
var i, j, k: Integer; Body, Key, Value, Head: string; Escaped: string;
begin
  Escaped := E(Sentence); Body := ''; i := 1;
  while i <= Length(Escaped) do
  begin
    if (Copy(Escaped, i, 2) = '__') then
    begin
      j := i + 2;
      while (j <= Length(Escaped)) and (Escaped[j] in ['A'..'Z', 'a'..'z', '0'..'9', '_']) and (Copy(Escaped, j, 2) <> '__') do Inc(j);
      if (j > i + 2) and (Copy(Escaped, j, 2) = '__') then
      begin
        Key := Copy(Escaped, i + 2, j - i - 2); Value := '';
        for k := 0 to High(DRAWER_PARAMS) do
          if (DRAWER_PARAMS[k] = Key) and (k <= High(Params)) then Value := Params[k];
        if Value <> '' then
        begin
          if (Key = 'card') and (CardUrl <> '') then
            Body := Body + '<b><a href="' + E(CardUrl) + '">' + E('"' + Value + '"') + '</a></b>'
          else Body := Body + '<b>' + E('"' + Value + '"') + '</b>';
        end;
        i := j + 2; Continue;
      end;
    end;
    Body := Body + Escaped[i]; Inc(i);
  end;
  Head := '';
  if Params[0] <> '' then Head := Head + '<b>' + E(Params[0]) + '</b>: ';
  if Params[1] <> '' then Head := Head + '<b>' + E(Params[1]) + '</b> ';
  Result := '<div class="wekan-notification-item">' + Head + Trim(Body) + '</div>';
end;

// WeKan's trayDeliveryFor(boardId).grouping: the member's tray setting, else
// the board's, else Admin Panel's, else none.
function TrayGrouping(Db: TWLDb; const UserId, BoardId: string): string;
var R: TWLRows;
  function Valid(const G: string): Boolean;
  begin
    Result := (G = 'none') or (G = 'card') or (G = 'board');
  end;
begin
  R := Db.Query('SELECT COALESCE(CASE WHEN json_valid(profile_json) THEN json_extract(profile_json,''$.notificationDelivery.tray.grouping'') END,'''') ' +
    'FROM users WHERE id=' + QuotedStr(UserId) + ';');
  if (Length(R) = 1) and Valid(R[0][0]) then Exit(R[0][0]);
  if BoardId <> '' then
  begin
    R := Db.Query('SELECT COALESCE(CASE WHEN json_valid(settings_json) THEN json_extract(settings_json,''$.notificationDelivery.tray.grouping'') END,'''') ' +
      'FROM boards WHERE id=' + QuotedStr(BoardId) + ';');
    if (Length(R) = 1) and Valid(R[0][0]) then Exit(R[0][0]);
  end;
  Result := SharedSettingText(Db, 'notificationDelivery.tray.grouping');
  if not Valid(Result) then Result := 'none';
end;

threadvar
  // The date format of the page being drawn (wldatef): set where a board's
  // page starts, '' (YYYY-MM-DD) elsewhere.
  ViewDateFormat: string;
  ViewWeekOfYear: Boolean;
  // The board whose page is being drawn, for the member menu's Date.
  ViewBoardId: string;
  // The order of the minicard's pieces and of the card's dates on this
  // board (Card Settings' panes, wlcardst).
  ViewMinicardPieces, ViewCardDates: TStringArray;
  // The Archive's answer to the restore just made (#6772): the card whose
  // list was full - its "restore to another list" opened at once - and how
  // many cards Restore all left out.
  ViewRestoreBlocked: string;
  ViewRestoreSkipped: Integer;
  // The board is drawn for an assigned-only member (WeKan's Boards.isVisibleBy
  // with assignedOnlyCardScope): their id, and only the cards assigned to
  // them are on the page; '' for everybody else.
  ViewAssignedOnly: string;

// WeKan's resolveDateFormat for this viewer on this board: the member's own
// format while their override is on, the board's, Admin Panel's.
function IsoWeekBadge(const Value: string): string;
var At: TDateTime;
begin
  Result := '';
  if ViewWeekOfYear and TryISO8601ToDate(Value, At, True) then
    Result := '<b class="card-date-iso-week">' + IntToStr(WeekOfTheYear(At)) + '</b>';
end;

function ViewDateFor(Db: TWLDb; const UserId, BoardId: string): string;
var U, B: TWLRows; Member, Board: string; MemberOn, BoardOn: Boolean;
begin
  Member := ''; Board := ''; MemberOn := False; BoardOn := False;
  if UserId <> '' then
  begin
    U := Db.Query('SELECT COALESCE(CASE WHEN json_valid(profile_json) THEN json_extract(profile_json,''$.dateFormat'') END,''''),' +
      'CASE WHEN json_valid(profile_json) AND json_type(profile_json,''$.dateFormatOverride'')=''true'' THEN 1 ELSE 0 END ' +
      'FROM users WHERE id=' + QuotedStr(UserId) + ' LIMIT 1;');
    if Length(U) = 1 then begin Member := U[0][0]; MemberOn := U[0][1] = '1'; end;
  end;
  if BoardId <> '' then
  begin
    B := Db.Query('SELECT COALESCE(CASE WHEN json_valid(settings_json) THEN json_extract(settings_json,''$.dateFormat'') END,''''),' +
      'CASE WHEN json_valid(settings_json) AND json_type(settings_json,''$.dateFormatOverride'')=''true'' THEN 1 ELSE 0 END ' +
      'FROM boards WHERE id=' + QuotedStr(BoardId) + ' LIMIT 1;');
    if Length(B) = 1 then begin Board := B[0][0]; BoardOn := B[0][1] = '1'; end;
  end;
  Result := ResolveDateFormat(Member, MemberOn, Board, BoardOn, SharedSettingText(Db, 'globalDateFormat'),
    SharedSettingOn(Db, 'hideDateFormat'));
end;

// The drawer's rows: the user's notifications, newest first, at most 100, of
// boards the user may still read (a board left keeps none of its activity
// here), an entry scheduled for later (#5171 showAt) not before its time;
// and - #5171, when the tray grouping says so - one card's or one board's
// entries in one row, its first shown until the row is opened.
function DrawerItems(Db: TWLDb; Words: TWLTranslator; const UserId: string): string;
type TItem = record Html, Read, Activity, Shown, Board, Card, BoardTitle, CardTitle, Key: string; end;
var R: TWLRows; i, j, k, n, Count: Integer; Items: array of TItem; Params: array of string;
  Sentence, CardUrl, Grouping, Key, Label_: string; Known: Boolean; Keys: TStringList;
  function Data(const Field: string): string;
  begin
    Result := 'CASE WHEN json_valid(a.data_json) THEN json_extract(a.data_json,''$.' + Field + ''') END';
  end;
  function Title(const Table, IdSql: string): string;
  begin
    Result := 'COALESCE((SELECT title FROM ' + Table + ' WHERE id=' + IdSql + '),'''')';
  end;
begin
  Result := '';
  R := Db.Query('SELECT json_extract(n.value,''$.activity''),CASE WHEN json_extract(n.value,''$.read'') IS NULL THEN 0 ELSE 1 END,' +
    'a.activityType,COALESCE(a.boardId,''''),COALESCE(a.cardId,''''),COALESCE(a.createdAt,''''),' +
    Title('boards', 'a.boardId') + ',COALESCE((SELECT slug FROM boards WHERE id=a.boardId),''''),' +
    'COALESCE((SELECT COALESCE(NULLIF(CASE WHEN json_valid(x.profile_json) THEN json_extract(x.profile_json,''$.fullname'') END,''''),x.username) FROM users x WHERE x.id=a.userId),''''),' +
    'COALESCE(NULLIF(' + Data('cardTitle') + ',''''),(SELECT title FROM cards WHERE id=a.cardId),''''),' +
    'CASE WHEN a.activityType=''removeList'' THEN COALESCE('+Data('title')+','+Title('lists','a.listId')+
    ') ELSE '+Title('lists','a.listId')+' END,'+
    'CASE WHEN a.activityType=''removeSwimlane'' THEN COALESCE('+Data('title')+','+Title('swimlanes','a.swimlaneId')+
    ') ELSE '+Title('swimlanes','a.swimlaneId')+' END,'+
    Title('lists', Data('oldListId')) + ',' + Title('swimlanes', Data('oldSwimlaneId')) + ',' + Title('boards', Data('oldBoardId')) + ',' +
    'COALESCE(NULLIF('+Data('checklistName')+',''''),'+Title('checklists', Data('checklistId'))+'),' + 'COALESCE(NULLIF('+Data('checklistItemName')+',''''),'+Title('checklist_items', Data('checklistItemId'))+'),' +
    'COALESCE(' + Data('attachmentName') + ',''''),' +
    'COALESCE(' + Data('commentText') + ',(SELECT text FROM card_comments WHERE id=' + Data('commentId') + '),''''),' +
    'COALESCE(' + Data('customFieldName') + ',(SELECT name FROM custom_fields WHERE id=' + Data('customFieldId') + '),''''),' +
    // #3141: an admin-only field's value reaches only board admins.
    'CASE WHEN COALESCE((SELECT adminOnly FROM custom_fields WHERE id=' + Data('customFieldId') + '),0)=0 OR EXISTS(SELECT 1 FROM board_members m ' +
    'WHERE m.boardId=a.boardId AND m.userId=' + QuotedStr(UserId) + ' AND m.isAdmin=1) THEN COALESCE(CAST(' + Data('value') + ' AS TEXT),'''') ELSE '''' END,' +
    'COALESCE('+Data('labelName')+', (SELECT COALESCE(NULLIF(l.name,''''),l.color) FROM board_labels l WHERE l.boardId=a.boardId AND l.id=' + Data('labelId') + '),''''), ' +
    'COALESCE((SELECT username FROM users WHERE id='+Data('memberId')+'),''''),' +
    'COALESCE((SELECT username FROM users WHERE id='+Data('assigneeId')+'),''''),' +
    'COALESCE('+Data('oldValue')+','''') ' +
    'FROM users u, json_each(CASE WHEN json_valid(u.profile_json) AND json_type(u.profile_json,''$.notifications'')=''array'' ' +
    'THEN json_extract(u.profile_json,''$.notifications'') ELSE ''[]'' END) n ' +
    'JOIN activities a ON a.id=json_extract(n.value,''$.activity'') ' +
    'WHERE u.id=' + QuotedStr(UserId) + ' AND (COALESCE(json_type(n.value,''$.showAt''),'''') NOT IN (''integer'',''real'') OR ' +
    'json_extract(n.value,''$.showAt'')<=CAST((julianday(''now'')-2440587.5)*86400000 AS INTEGER)) ' +
    'ORDER BY n.key DESC LIMIT 500;');
  SetLength(Items, 0);
  for i := 0 to High(R) do
  begin
    if Length(Items) >= 100 then Break;
    if (R[i][3] <> '') and not BoardCanRead(Db, UserId, R[i][3]) then Continue;
    SetLength(Params, Length(DRAWER_PARAMS));
    Params[0] := R[i][6]; Params[1] := R[i][8];
    Params[2] := IfThen(R[i][4] <> '', R[i][9], '');
    for k := 3 to High(DRAWER_PARAMS) - 1 do Params[k] := R[i][k + 7];
    if R[i][2] = 'a-changedTitle' then
    begin
      Params[17] := Params[2];
      if R[i][24] <> '' then Params[2] := R[i][24];
    end;
    CardUrl := '';
    if (R[i][3] <> '') and (R[i][4] <> '') and (R[i][2] <> 'deleteCard') then
      CardUrl := '/b/' + HTTPEncode(R[i][3]) + '/' + HTTPEncode(R[i][7]) + '/' + HTTPEncode(R[i][4]);
    Known := False;
    for k := 0 to High(DRAWER_SENTENCES) do
      if DRAWER_SENTENCES[k] = R[i][2] then Known := True;
    Sentence := '';
    if Known then Sentence := Words.Text('act-' + R[i][2], '');
    if R[i][2] = 'a-changedTitle' then
    begin
      Sentence := Words.Text('activity-changedTitle', 'changed title to %s of %s');
      Sentence := StringReplace(Sentence, '%s', '__newTitle__', []);
      Sentence := StringReplace(Sentence, '%s', '__card__', []);
    end;
    if R[i][2] = 'a-changedDescription' then
      Sentence := StringReplace(Words.Text('activity-changedDescription', 'changed description of %s'), '%s', '__card__', []);
    if R[i][2] = 'unsetCustomField' then
    begin
      Sentence := Words.Text('activity-unset-customfield', 'unset custom field ''%s'' in %s');
      Sentence := StringReplace(Sentence, '%s', '__customField__', []);
      Sentence := StringReplace(Sentence, '%s', '__card__', []);
    end;
    n := Length(Items); SetLength(Items, n + 1);
    if Sentence <> '' then Items[n].Html := ClearNotificationItem(Sentence, Params, CardUrl)
    // An activity with no sentence of its own shows its type, as WeKan's.
    else Items[n].Html := E(R[i][2]);
    Items[n].Read := R[i][1]; Items[n].Activity := R[i][0];
    Items[n].Shown := FormatShownDate(R[i][5], ViewDateFormat);
    Items[n].Board := R[i][3]; Items[n].Card := R[i][4];
    Items[n].BoardTitle := R[i][6]; Items[n].CardTitle := R[i][9];
  end;
  // WeKan's groupEntries: the grouping key of each entry, by its board's grouping.
  Keys := TStringList.Create;
  try
    for i := 0 to High(Items) do
    begin
      Grouping := TrayGrouping(Db, UserId, Items[i].Board);
      if (Grouping = 'card') and (Items[i].Card <> '') then Items[i].Key := 'card:' + Items[i].Card
      else if (Grouping = 'card') or (Grouping = 'board') then Items[i].Key := 'board:' + Items[i].Board
      else Items[i].Key := 'single:' + IntToStr(i);
      if Keys.IndexOf(Items[i].Key) < 0 then Keys.Add(Items[i].Key);
    end;
    for j := 0 to Keys.Count - 1 do
    begin
      Key := Keys[j]; Count := 0;
      for i := 0 to High(Items) do if Items[i].Key = Key then Inc(Count);
      Label_ := '';
      if Count > 1 then
      begin
        for i := 0 to High(Items) do
          if Items[i].Key = Key then
          begin
            if Copy(Key, 1, 5) = 'card:' then
              Label_ := StringReplace(StringReplace(Words.Text('notification-group-card', '__count__ notifications on card __card__'),
                '__count__', IntToStr(Count), [rfReplaceAll]), '__card__', Items[i].CardTitle, [rfReplaceAll])
            else
              Label_ := StringReplace(StringReplace(Words.Text('notification-group-board', '__count__ notifications on board __board__'),
                '__count__', IntToStr(Count), [rfReplaceAll]), '__board__', Items[i].BoardTitle, [rfReplaceAll]);
            Break;
          end;
        Result := Result + '<li class="notification-group" data-key="' + E(Key) + '"><a class="js-toggle-notification-group" href="#" ' +
          'data-key="' + E(Key) + '" aria-expanded="false">&#9656; ' + E(Label_) + '</a></li>';
      end;
      n := 0;
      for i := 0 to High(Items) do
        if Items[i].Key = Key then
        begin
          Result := Result + '<li class="notification' + IfThen(Items[i].Read = '1', ' is-read', '') +
            IfThen((Count > 1) and (n > 0), ' is-group-rest', '') + '" data-activity="' + E(Items[i].Activity) +
            '" data-group="' + IfThen(Count > 1, E(Key), '') + '"><div class="notification-clear-item">' + Items[i].Html +
            '</div><div class="notification-date"><small class="quiet">' + E(Items[i].Shown) + '</small></div></li>';
          Inc(n);
        end;
    end;
  finally
    Keys.Free;
  end;
end;

// The user's own profile field Key (a plain name) set to a JSON value, or
// removed with JsonValue ''.
function SetProfileField(Db: TWLDb; const UserId, Key, JsonValue: string): Boolean;
var Profile: string;
begin
  Profile := 'CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END';
  if JsonValue = '' then
    Result := Db.Exec('UPDATE users SET profile_json=json_remove(' + Profile + ',''$.' + Key + ''') WHERE id=' + QuotedStr(UserId) + ';')
  else
    Result := Db.Exec('UPDATE users SET profile_json=json_set(' + Profile + ',''$.' + Key + ''',json(' + QuotedStr(JsonValue) +
      ')) WHERE id=' + QuotedStr(UserId) + ';');
end;

// The profile field Key as SQLite gives it ('' when missing).
function ProfileField(Db: TWLDb; const UserId, Key: string): string;
var R: TWLRows;
begin
  R := Db.Query('SELECT COALESCE(CASE WHEN json_valid(profile_json) THEN json_extract(profile_json,''$.' + Key + ''') END,'''') ' +
    'FROM users WHERE id=' + QuotedStr(UserId) + ' LIMIT 1;');
  if Length(R) = 1 then Result := R[0][0] else Result := '';
end;

const
  // dateFormatSettings.js weekDays: Sunday first, as profile.startDayOfWeek counts.
  WEEKDAY_KEYS: array[0..6] of string = ('sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday');
  // WeKan's imports/lib/calendarSystems.js CALENDAR_SYSTEM_IDS.
  CALENDAR_SYSTEMS: array[0..17] of string = ('gregorian', 'jalali', 'buddhist', 'chinese', 'coptic', 'dangi',
    'ethioaa', 'ethiopic', 'hebrew', 'indian', 'islamic', 'islamic-civil', 'islamic-rgsa', 'islamic-tbla',
    'islamic-umalqura', 'iso8601', 'japanese', 'roc');
  // Member Settings / Change Settings (userHeader.jade changeSettingsPopup):
  // each toggle's method, its profile field, and whether it is shown unless
  // turned off (hideFocusOutline stores the hiding).
  SETTING_TOGGLES: array[0..7] of array[0..1] of string = (
    ('toggleKeepTitleTags', 'keepTitleTags'), ('toggleHideFocusOutline', 'hideFocusOutline'),
    ('toggleKeepAddCardFormOpen', 'keepAddCardFormOpen'), ('toggleTitleBracketLabel', 'titleBracketLabel'),
    ('toggleSubmitOnEnter', 'submitOnEnter'), ('toggleOpenManyCardsAtOnce', 'openManyCardsAtOnce'),
    ('toggleChecklistDingSound', 'checklistDingSound'), ('toggleShowWeekOfYear', 'showWeekOfYear'));

function KnownCalendar(const Id: string): Boolean;
var i: Integer;
begin
  for i := 0 to High(CALENDAR_SYSTEMS) do if CALENDAR_SYSTEMS[i] = Id then Exit(True);
  Result := False;
end;

// The member's date and display preferences, as WeKan's server/models/users.js
// and boards.js answer them: 200, or a Meteor error's code and reason.
function PreferenceMethod(const T: TWLTenant; const UserId, Name: string; Args: TJSONArray; out Error: string): Integer;
var i: Integer; Flag: Boolean; R: TWLRows;
  function Str(k: Integer): Boolean;
  begin Result := (Args.Count > k) and (Args.Items[k].JSONType = jtString); end;
  function Bool(k: Integer): Boolean;
  begin Result := (Args.Count > k) and (Args.Items[k].JSONType = jtBoolean); end;
begin
  Error := 'Match failed';
  Result := 400;
  if Name = 'changeDateFormat' then
  begin
    // [format, override = true]: one of WeKan's six formats.
    if not Str(0) or ((Args.Count > 1) and not Bool(1)) or (Args.Count > 2) then Exit;
    if not ValidDateFormat(Args.Strings[0]) then begin Error := 'invalid-date-format'; Exit; end;
    Flag := (Args.Count < 2) or Args.Booleans[1];
    if not (SetProfileField(T.Db, UserId, 'dateFormat', '"' + Args.Strings[0] + '"') and
      SetProfileField(T.Db, UserId, 'dateFormatOverride', IfThen(Flag, 'true', 'false'))) then begin Error := 'Could not save'; Exit(500); end;
  end
  else if Name = 'changeStartDayOfWeek' then
  begin
    if (Args.Count <> 1) or (Args.Items[0].JSONType <> jtNumber) or (Frac(Args.Items[0].AsFloat) <> 0) or
      (Args.Items[0].AsFloat < 0) or (Args.Items[0].AsFloat > 6) then Exit;
    if not SetProfileField(T.Db, UserId, 'startDayOfWeek', IntToStr(Round(Args.Items[0].AsFloat))) then begin Error := 'Could not save'; Exit(500); end;
  end
  else if Name = 'changeCalendarSystem' then
  begin
    if (Args.Count <> 1) or not Str(0) then Exit;
    if not KnownCalendar(Args.Strings[0]) then begin Error := 'invalid-calendar-system'; Exit; end;
    if not SetProfileField(T.Db, UserId, 'calendarSystem', '"' + Args.Strings[0] + '"') then begin Error := 'Could not save'; Exit(500); end;
  end
  else if Name = 'setBoardDateFormat' then
  begin
    // server/models/boards.js: [boardId, format, override], for a board admin.
    if (Args.Count <> 3) or not Str(0) or not Str(1) or not Bool(2) then Exit;
    // allowIsBoardAdmin: an admin of this board's own, not the site admin.
    if (Pos(#0, Args.Strings[0]) > 0) or (Length(T.Db.Query('SELECT 1 FROM board_members WHERE boardId=' + QuotedStr(Args.Strings[0]) +
      ' AND userId=' + QuotedStr(UserId) + ' AND isActive=1 AND isAdmin=1;')) = 0) then
    begin
      // Board Settings / Date is offered to the board's admins only.
      if Length(T.Db.Query('SELECT 1 FROM boards WHERE id=' + QuotedStr(Args.Strings[0]) + ';')) = 1 then
        try
          RecordSecurityEvent(T.Db, UserId, 'AuthBleed', 'method:setBoardDateFormat', 'authz', 'high', 'CWE-862', 'blocked',
            'Board date format change refused: not an admin of the board');
        except
          // logging must never break the guard
        end;
      Error := 'not-authorized'; Exit(403);
    end;
    if not ValidDateFormat(Args.Strings[1]) then begin Error := 'invalid-date-format'; Exit; end;
    if not T.Db.Exec('UPDATE boards SET settings_json=json_set(CASE WHEN json_valid(settings_json) THEN settings_json ELSE ''{}'' END,' +
      '''$.dateFormat'',' + QuotedStr(Args.Strings[1]) + ',''$.dateFormatOverride'',json(''' + IfThen(Args.Booleans[2], 'true', 'false') +
      ''')),modifiedAt=' + QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now))) + ' WHERE id=' + QuotedStr(Args.Strings[0]) + ';') then begin Error := 'Could not save'; Exit(500); end;
  end
  else if Name = 'toggleDesktopDragHandles' then
  begin
    // [show]: shown or hidden as asked, else the other way round.
    if (Args.Count > 1) or ((Args.Count = 1) and not Bool(0) and (Args.Items[0].JSONType <> jtNull)) then Exit;
    if (Args.Count = 1) and Bool(0) then Flag := Args.Booleans[0]
    else Flag := ProfileField(T.Db, UserId, 'showDesktopDragHandles') <> '1';
    if not SetProfileField(T.Db, UserId, 'showDesktopDragHandles', IfThen(Flag, 'true', 'false')) then begin Error := 'Could not save'; Exit(500); end;
  end
  else if Name = 'setCardCollapsed' then
  begin
    // [value]: the user's own fold of the card's details.
    if (Args.Count <> 1) or not Bool(0) then Exit;
    if not SetProfileField(T.Db, UserId, 'cardCollapsed', IfThen(Args.Booleans[0], 'true', 'false')) then begin Error := 'Could not save'; Exit(500); end;
  end
  else if Name = 'toggleUnreadChanges' then
  begin
    // On records since when, so cards never opened are not all marked.
    if Args.Count <> 0 then Exit;
    if ProfileField(T.Db, UserId, 'unreadChangesSince') <> '' then Flag := SetProfileField(T.Db, UserId, 'unreadChangesSince', '')
    else Flag := SetProfileField(T.Db, UserId, 'unreadChangesSince',
      '"' + FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now)) + '"');
    if not Flag then begin Error := 'Could not save'; Exit(500); end;
  end
  else
  begin
    if Args.Count <> 0 then Exit;
    Error := 'Method not found';
    for i := 0 to High(SETTING_TOGGLES) do
      if SETTING_TOGGLES[i][0] = Name then
      begin
        R := nil;
        Flag := ProfileField(T.Db, UserId, SETTING_TOGGLES[i][1]) <> '1';
        if Name = 'toggleShowWeekOfYear' then Flag := ProfileField(T.Db, UserId, 'showWeekOfYear') = '0';
        if not SetProfileField(T.Db, UserId, SETTING_TOGGLES[i][1], IfThen(Flag, 'true', 'false')) then begin Error := 'Could not save'; Exit(500); end;
        Error := '';
        Exit(200);
      end;
    Exit(404);
  end;
  Error := '';
  Result := 200;
end;

// The methods PreferenceMethod answers.
function IsPreferenceMethod(const Name: string): Boolean;
var i: Integer;
begin
  for i := 0 to High(SETTING_TOGGLES) do if SETTING_TOGGLES[i][0] = Name then Exit(True);
  Result := (Name = 'changeDateFormat') or (Name = 'changeStartDayOfWeek') or (Name = 'changeCalendarSystem') or
    (Name = 'setBoardDateFormat') or (Name = 'toggleDesktopDragHandles') or (Name = 'toggleUnreadChanges') or
    (Name = 'setCardCollapsed');
end;

// dateFormatSettings.js formatLabel: a format's name, and " · Time" unless it
// is date-only; an unknown one is the first.
function DateFormatLabel(Words: TWLTranslator; const Format: string): string;
var F: string;
begin
  F := Format;
  if not ValidDateFormat(F) then F := DATE_FORMATS[0];
  if Copy(F, Length(F) - 9, 10) = '-date-only' then
    Result := Words.Text('date-format-' + LowerCase(Copy(F, 1, Length(F) - 10)), Copy(F, 1, Length(F) - 10))
  else
    Result := Words.Text('date-format-' + LowerCase(F), F) + ' '#$C2#$B7' ' + Words.Text('time', 'Time');
end;

// dateFormatSettings.jade dateFormatEditor: Admin Panel's format and the
// board's as they stand, then the form for this scope - the board's (Board
// Settings / Date), or the member's with the first day of the week and the
// calendar (Member Settings / Date).
function DateFormatEditor(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId: string; Member: Boolean): string;
var R: TWLRows; Format, Day, Calendar: string; Enabled: Boolean; i: Integer;
  function Status(const Cls, Heading: string; On_: Boolean; const F: string): string;
  begin
    Result := '<div class="' + Cls + '"><strong>' + E(Heading) + '</strong><p><span>' +
      E(IfThen(On_, Words.Text('r-rule-enabled', 'Enabled'), Words.Text('r-rule-disabled', 'Disabled'))) + '</span>: ' +
      E(DateFormatLabel(Words, F)) + '</p></div>';
  end;
  function Opt(const Value, Name: string; Selected: Boolean): string;
  begin
    Result := '<option value="' + HtmlAttr(Value) + '"' + IfThen(Selected, ' selected', '') + '>' + E(Name) + '</option>';
  end;
begin
  Format := ''; Enabled := False; Day := '1'; Calendar := 'gregorian';
  if Member then
    R := Db.Query('SELECT COALESCE(json_extract(p,''$.dateFormat''),''''),CASE WHEN json_type(p,''$.dateFormatOverride'')=''true'' THEN 1 ELSE 0 END,' +
      'COALESCE(json_extract(p,''$.startDayOfWeek''),1),COALESCE(json_extract(p,''$.calendarSystem''),''gregorian'') ' +
      'FROM (SELECT CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END p FROM users WHERE id=' + QuotedStr(UserId) + ' LIMIT 1);')
  else
    R := Db.Query('SELECT COALESCE(json_extract(p,''$.dateFormat''),''''),CASE WHEN json_type(p,''$.dateFormatOverride'')=''true'' THEN 1 ELSE 0 END,1,''gregorian'' ' +
      'FROM (SELECT CASE WHEN json_valid(settings_json) THEN settings_json ELSE ''{}'' END p FROM boards WHERE id=' + QuotedStr(BoardId) + ' LIMIT 1);');
  if Length(R) = 1 then
  begin
    Format := R[0][0]; Enabled := R[0][1] = '1'; Day := R[0][2]; Calendar := R[0][3];
  end;
  if not ValidDateFormat(Format) then Format := DATE_FORMATS[0];
  if not KnownCalendar(Calendar) then Calendar := 'gregorian';
  Result := '<div class="date-format-inherited">' +
    Status('js-global-date-format-status', Words.Text('date-format-for-everyone', 'Date Format for everyone'),
      SharedSettingOn(Db, 'hideDateFormat'), SharedSettingText(Db, 'globalDateFormat'));
  if Member then
  begin
    // The board's line on a board's page only.
    if BoardId <> '' then
    begin
      R := Db.Query('SELECT COALESCE(json_extract(p,''$.dateFormat''),''''),CASE WHEN json_type(p,''$.dateFormatOverride'')=''true'' THEN 1 ELSE 0 END ' +
        'FROM (SELECT CASE WHEN json_valid(settings_json) THEN settings_json ELSE ''{}'' END p FROM boards WHERE id=' + QuotedStr(BoardId) + ' LIMIT 1);');
      if Length(R) = 1 then
        Result := Result + Status('js-board-date-format-status', Words.Text('board', 'Board') + ': ' + Words.Text('date-format', 'Date Format'),
          R[0][1] = '1', R[0][0]);
    end;
  end
  else Result := Result + '<hr>';
  Result := Result + '</div><form class="js-date-format-form"' + IfThen(Member, '', ' data-board="' + HtmlAttr(BoardId) + '"') + '>';
  if Member then
    Result := Result + '<strong class="js-member-date-format-heading">' + E(Words.Text('memberMenuPopup-title', 'Member Settings')) + ': ' +
      E(Words.Text('date-format', 'Date Format')) + '</strong>';
  Result := Result + '<label class="flex"><input class="js-date-format-override" type="checkbox"' + IfThen(Enabled, ' checked', '') + '>';
  if Member then
    Result := Result + '<span class="js-member-date-format-enabled" data-enabled="' + HtmlAttr(Words.Text('r-rule-enabled', 'Enabled')) +
      '" data-disabled="' + HtmlAttr(Words.Text('r-rule-disabled', 'Disabled')) + '">' +
      E(IfThen(Enabled, Words.Text('r-rule-enabled', 'Enabled'), Words.Text('r-rule-disabled', 'Disabled'))) + '</span>'
  else
    Result := Result + E(Words.Text('date-format', 'Date Format'));
  Result := Result + '</label><select class="js-date-format-select" aria-label="' + HtmlAttr(Words.Text('date-format', 'Date Format')) + '">';
  for i := 0 to High(DATE_FORMATS) do Result := Result + Opt(DATE_FORMATS[i], DateFormatLabel(Words, DATE_FORMATS[i]), DATE_FORMATS[i] = Format);
  Result := Result + '</select>';
  if Member then
  begin
    Result := Result + '<hr><label class="bold clear" for="start-day-of-week"><i class="fa fa-calendar"></i> ' +
      E(Words.Text('start-day-of-week', 'Set day of the week start')) + '</label><select id="start-day-of-week">';
    for i := 0 to 6 do
      Result := Result + Opt(IntToStr(i), Words.Text(WEEKDAY_KEYS[i], WEEKDAY_KEYS[i]), IntToStr(i) = Day);
    Result := Result + '</select><hr><label class="bold clear" for="calendar-system"><i class="fa fa-calendar-check-o"></i> ' +
      E(Words.Text('calendar-system', 'Calendar system (date display)')) + '</label><select id="calendar-system">';
    for i := 0 to High(CALENDAR_SYSTEMS) do
      Result := Result + Opt(CALENDAR_SYSTEMS[i], Words.Text('calendar-system-' + CALENDAR_SYSTEMS[i], CALENDAR_SYSTEMS[i]),
        CALENDAR_SYSTEMS[i] = Calendar);
    Result := Result + '</select>';
  end;
  Result := Result + '<p class="error js-date-format-error" hidden></p><button class="primary" type="submit">' +
    E(Words.Text('save', 'Save')) + '</button></form>';
end;

// boardDateSettingsPopup: the board's date format, and the week of the year
// (the member's own) under it.
function BoardDateSettingsPopup(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId: string): string;
begin
  Result := '<template class="js-pop-over-template" data-pop="board-date-settings" data-popup="boardDateSettingsPopup" data-title="' + HtmlAttr(Words.Text('date', 'Date')) + '">' +
    '<div class="content">' + DateFormatEditor(Db, Words, UserId, BoardId, False) +
    '<hr><ul class="show-week-of-year-toggle"><button type="button" class="flex js-show-week-of-year-toggle" title="' +
    HtmlAttr(Words.Text('show-week-of-year', 'Show week of year (ISO 8601)')) + '"><i class="fa ' +
    IfThen(ProfileField(Db, UserId, 'showWeekOfYear') <> '0', 'fa-check', 'fa-square-o') + '"></i><span>' +
    E(Words.Text('show-week-of-year', 'Show week of year (ISO 8601)')) + '</span></button></ul></div></template>';
end;

// The member menu's Date and Change Settings pop-overs (memberDateSettingsPopup,
// changeSettingsPopup): each row of Change Settings a toggle, its check mark
// while on.
function MemberSettingsPopups(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId: string): string;
type TRow = record Cls, Icon, Key, Fallback, Hint, Method, Field: string; Shown: Boolean; end;
const ROWS: array[0..8] of TRow = (
  (Cls: 'js-toggle-desktop-drag-handles'; Icon: 'fa-arrows'; Key: 'show-desktop-drag-handles'; Fallback: 'Show desktop drag handles'; Hint: ''; Method: 'toggleDesktopDragHandles'; Field: 'showDesktopDragHandles'; Shown: False),
  (Cls: 'js-toggle-unread-changes'; Icon: 'fa-circle'; Key: 'show-unread-changes'; Fallback: 'Mark cards changed since I last opened them'; Hint: 'show-unread-changes-desc'; Method: 'toggleUnreadChanges'; Field: 'unreadChangesSince'; Shown: False),
  (Cls: 'js-toggle-keep-title-tags'; Icon: 'fa-hashtag'; Key: 'keep-title-tags'; Fallback: 'Keep #label and @member in new card titles'; Hint: 'keep-title-tags-description'; Method: 'toggleKeepTitleTags'; Field: 'keepTitleTags'; Shown: False),
  (Cls: 'js-toggle-hide-focus-outline'; Icon: 'fa-square-o'; Key: 'show-focus-outline'; Fallback: 'Show focus outline'; Hint: ''; Method: 'toggleHideFocusOutline'; Field: 'hideFocusOutline'; Shown: True),
  (Cls: 'js-toggle-keep-add-card-form-open'; Icon: 'fa-plus-square'; Key: 'keep-add-card-form-open'; Fallback: 'Keep the Add card form open after adding a card'; Hint: 'keep-add-card-form-open-description'; Method: 'toggleKeepAddCardFormOpen'; Field: 'keepAddCardFormOpen'; Shown: False),
  (Cls: 'js-toggle-title-bracket-label'; Icon: 'fa-tag'; Key: 'title-bracket-label'; Fallback: 'Turn [label] at the start of a new card title into a label'; Hint: 'title-bracket-label-description'; Method: 'toggleTitleBracketLabel'; Field: 'titleBracketLabel'; Shown: False),
  (Cls: 'js-toggle-submit-on-enter'; Icon: 'fa-level-down'; Key: 'submit-on-enter'; Fallback: 'Submit editors with Enter'; Hint: 'submit-on-enter-description'; Method: 'toggleSubmitOnEnter'; Field: 'submitOnEnter'; Shown: False),
  (Cls: 'js-toggle-open-many-cards-at-once'; Icon: 'fa-clone'; Key: 'open-many-cards-at-once'; Fallback: 'Open many cards at once'; Hint: 'open-many-cards-at-once-description'; Method: 'toggleOpenManyCardsAtOnce'; Field: 'openManyCardsAtOnce'; Shown: False),
  (Cls: 'js-toggle-checklist-ding-sound'; Icon: 'fa-bell'; Key: 'checklist-ding-sound'; Fallback: 'Play a sound when a checklist item is completed'; Hint: 'checklist-ding-sound-description'; Method: 'toggleChecklistDingSound'; Field: 'checklistDingSound'; Shown: False));
var i: Integer; Value: string; On_: Boolean; P: TWLRows; Profile: TJSONData; V: TJSONData;
begin
  // The user's profile, read once for every row.
  Profile := nil;
  P := Db.Query('SELECT CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END FROM users WHERE id=' + QuotedStr(UserId) + ' LIMIT 1;');
  if Length(P) = 1 then
    try
      Profile := GetJSON(P[0][0]);
    except
      Profile := nil;
    end;
  try
  Result := '<template class="js-pop-over-template" data-pop="member-date-settings" data-popup="memberDateSettingsPopup" data-title="' +
    HtmlAttr(Words.Text('date-format', 'Date Format')) + '"><div class="content">' +
    DateFormatEditor(Db, Words, UserId, BoardId, True) + '</div></template>' +
    '<template class="js-pop-over-template" data-pop="change-settings" data-popup="changeSettingsPopup" data-title="' +
    HtmlAttr(Words.Text('changeSettingsPopup-title', 'Change Settings')) + '"><div class="content"><ul class="pop-over-list change-settings-list">';
  for i := 0 to High(ROWS) do
  begin
    Value := '';
    if Profile is TJSONObject then
    begin
      V := TJSONObject(Profile).Find(ROWS[i].Field);
      if V <> nil then
        case V.JSONType of
          jtBoolean: Value := IfThen(V.AsBoolean, '1', '0');
          jtString: Value := V.AsString;
          jtNumber: Value := V.AsString;
        end;
    end;
    if ROWS[i].Field = 'unreadChangesSince' then On_ := Value <> ''
    else if ROWS[i].Shown then On_ := Value <> '1'
    else On_ := Value = '1';
    // The submit-on-enter check keeps weddy.js's own class: it toggles it.
    Result := Result + '<li><a class="' + ROWS[i].Cls + IfThen(ROWS[i].Method = 'toggleSubmitOnEnter', '', ' js-welite-setting') +
      '" href="#" data-method="' + ROWS[i].Method + '"' +
      IfThen(ROWS[i].Method = 'toggleChecklistDingSound', ' role="switch" aria-checked="' + IfThen(On_, 'true', 'false') + '"', '') +
      IfThen(ROWS[i].Hint <> '', ' title="' + HtmlAttr(Words.Text(ROWS[i].Hint, '')) + '"', '') + '><i class="fa ' + ROWS[i].Icon + '"></i>' +
      E(Words.Text(ROWS[i].Key, ROWS[i].Fallback)) + '<i class="fa fa-check' +
      IfThen(ROWS[i].Method = 'toggleSubmitOnEnter', ' js-submit-on-enter-check', ' js-setting-check') + '"' +
      IfThen(On_, '', ' hidden') + '></i></a></li>';
  end;
  Result := Result + '</ul><button class="primary js-apply-user-settings" type="button">' + E(Words.Text('apply', 'Apply')) +
    '</button></div></template>';
  finally
    Profile.Free;
  end;
end;

// Admin Panel / Settings / Appearance (settingBody.jade): what the HTML5 view
// has of it - Hide Logo as it stands, and the date format for everyone with
// its own Save (js-visibility-date-save), which writes only those two.
function AppearanceContent(Db: TWLDb; Words: TWLTranslator): string;
var Doc: TJSONData; Id, Format: string; DateOn, Logo, MinicardMenu, MinicardCollapse, ListTitle, Forecast: Boolean; i: Integer;
  function Flag(const Name: string): Boolean;
  var V: TJSONData;
  begin
    V := TJSONObject(Doc).Find(Name);
    Result := (V <> nil) and (V.JSONType = jtBoolean) and V.AsBoolean;
  end;
  function Shown(const Path: string): Boolean;
  var V: TJSONData;
  begin
    V := Doc.FindPath(Path);
    Result := (V = nil) or (V.JSONType <> jtBoolean) or V.AsBoolean;
  end;
  function MinicardSwitch(const Field, Caption: string; On_: Boolean): string;
  begin
    Result := '<button class="js-admin-minicard-control" type="button" role="switch" data-field="' + Field +
      '" aria-checked="' + IfThen(On_, 'true', 'false') + '"><span class="materialCheckBox' +
      IfThen(On_, ' is-checked', '') + '" aria-hidden="true"></span><span>' + E(Caption) + '</span></button>';
  end;
begin
  MinicardMenu := True; MinicardCollapse := True; ListTitle := True; Forecast := True;
  Id := ''; Format := ''; DateOn := False; Logo := False;
  Doc := nil;
  try
    try
      Doc := GetJSON(SharedFirstDocument(Db, 'settings'));
    except
      Doc := nil;
    end;
    if Doc is TJSONObject then
    begin
      Id := TJSONObject(Doc).Get('_id', '');
      Format := TJSONObject(Doc).Get('globalDateFormat', '');
      DateOn := Flag('hideDateFormat');
      Logo := Flag('hideLogo');
      MinicardMenu := Shown('cardFieldStates.minicardMenu');
      MinicardCollapse := Shown('cardFieldStates.collapse');
      ListTitle := Shown('cardFieldStates.listTitle');
      Forecast := Shown('cardFieldStates.forecast');
    end;
  finally
    Doc.Free;
  end;
  if not ValidDateFormat(Format) then Format := DATE_FORMATS[0];
  Result := '<div class="setting-content admin-appearance" data-setting="' + HtmlAttr(Id) + '"><h1>' +
    E(Words.Text('admin-panel', 'Admin Panel')) + ': ' + E(Words.Text('layout', 'Layout')) + '</h1><ul class="admin-pane-list">' +
    '<li><a href="/admin/settings/security">'+E(Words.Text('disable-all-import','Disable all import'))+'</a></li>' +
    '<li class="tableVisibilityMode-form"><a class="flex js-toggle-hide-logo" href="#"><div class="materialCheckBox' +
    IfThen(Logo, ' is-checked', '') + '" id="hide-logo"></div><span>' + E(Words.Text('hide-logo', 'Hide Logo')) + '</span></a></li>' +
    '<li class="admin-pane-group-separator"><hr></li><li><h2 class="admin-pane-group-title">' + E(Words.Text('date', 'Date')) + '</h2></li>' +
    '<li class="tableVisibilityMode-form"><a class="flex js-toggle-date-format" href="#"><div class="materialCheckBox' +
    IfThen(DateOn, ' is-checked', '') + '" id="global-date-format-enabled"></div><span>' + E(Words.Text('date-format', 'Date Format')) +
    ':</span></a><select class="wekan-form-control" id="global-date-format" aria-label="' + HtmlAttr(Words.Text('date-format', 'Date Format')) + '">';
  for i := 0 to High(DATE_FORMATS) do
    Result := Result + '<option value="' + DATE_FORMATS[i] + '"' + IfThen(DATE_FORMATS[i] = Format, ' selected', '') + '>' +
      E(DateFormatLabel(Words, DATE_FORMATS[i])) + '</option>';
  Result := Result + '</select></li><li><button class="js-visibility-date-save primary" type="button">' + E(Words.Text('save', 'Save')) +
    '</button></li></ul><section class="admin-minicard-controls" data-setting="' + HtmlAttr(Id) +
    '"><h2>' + E(Words.Text('show-on-minicard', 'Show on Minicard')) + '</h2>' +
    MinicardSwitch('minicardMenu', Words.Text('cardDetailsActionsPopup-title', 'Card Actions'), MinicardMenu) +
    MinicardSwitch('collapse', Words.Text('collapse', 'Collapse'), MinicardCollapse) +
    MinicardSwitch('listTitle', Words.Text('list', 'List') + ' ' + Words.Text('title', 'Title'), ListTitle) +
    MinicardSwitch('forecast', Words.Text('forecast', 'Forecast'), Forecast) +
    '<p class="error js-admin-minicard-error" role="alert" hidden></p></section></div>';
end;

function ImportSecurityContent(Db:TWLDb; Words:TWLTranslator):string;
var Doc:TJSONData; Id, Caption:string; Enabled:Boolean;
begin
  Id:='';
  Doc:=nil;
  try
    try Doc:=GetJSON(SharedFirstDocument(Db,'settings')); except Doc:=nil; end;
    if Doc is TJSONObject then Id:=TJSONObject(Doc).Get('_id','');
  finally Doc.Free; end;
  Enabled:=SharedSettingOn(Db,'disableAllImport');
  Caption:=E(Words.Text('disable-all-import','Disable all import'));
  Result:='<div class="setting-content admin-import-security"><h1>'+Caption+'</h1>'+
    '<button type="button" class="js-toggle-disable-all-import" role="switch" data-setting="'+HtmlAttr(Id)+
    '" aria-checked="'+IfThen(Enabled,'true','false')+'">'+Caption+'</button>'+
    '<p>'+E(Words.Text('disable-all-import-description','Disable all board imports.'))+'</p>'+
    '<p class="js-admin-import-error" role="alert" hidden></p></div>';
end;

// WeKan's /settings/update for a site admin, as Settings' allow rule lets it
// through: the one settings document by its _id, $set or $unset of the
// fields the HTML5 view's Admin Panel writes - the date format for everyone
// (one of WeKan's six) and whether it is on, and Hide Logo. Anything else is
// refused, nothing written.
function SettingsUpdate(Db: TWLDb; const UserId: string; Args: TJSONArray; out Error: string): Integer;
var Selector, Modifier, Fields: TJSONObject; Part: TJSONData; i, k: Integer; Name, Op: string; Doc: TJSONData;
begin
  Error := 'Match failed';
  Result := 400;
  if not IsSiteAdmin(Db, UserId) then
  begin
    // Nothing on a page sends it for anybody else: an attempt.
    try
      RecordSecurityEvent(Db, UserId, 'AuthBleed', 'method:/settings/update', 'authz', 'high', 'CWE-862', 'blocked',
        'Admin Panel settings change refused: not the site admin');
    except
      // logging must never break the guard
    end;
    Error := 'Access denied'; Exit(403);
  end;
  if (Args.Count <> 2) or not (Args.Items[0] is TJSONObject) or not (Args.Items[1] is TJSONObject) then Exit;
  Selector := TJSONObject(Args.Items[0]); Modifier := TJSONObject(Args.Items[1]);
  if (Selector.Count <> 1) or (Selector.Find('_id') = nil) or (Selector.Find('_id').JSONType <> jtString) or (Modifier.Count = 0) then Exit;
  Doc := nil;
  try
    try
      Doc := GetJSON(SharedFirstDocument(Db, 'settings'));
    except
      Doc := nil;
    end;
    if not (Doc is TJSONObject) or (TJSONObject(Doc).Get('_id', '') <> Selector.Get('_id', '')) then
    begin Error := 'Not found'; Exit(404); end;
  finally
    Doc.Free;
  end;
  Fields := TJSONObject.Create;
  try
    for i := 0 to Modifier.Count - 1 do
    begin
      Op := Modifier.Names[i]; Part := Modifier.Items[i];
      if ((Op <> '$set') and (Op <> '$unset')) or not (Part is TJSONObject) then Exit;
      for k := 0 to TJSONObject(Part).Count - 1 do
      begin
        Name := TJSONObject(Part).Names[k];
        if (Name <> 'hideDateFormat') and (Name <> 'globalDateFormat') and (Name <> 'hideLogo') and (Name <> 'disableAllImport') and
          (Name <> 'cardFieldStates.minicardMenu') and (Name <> 'cardFieldStates.collapse') and
          (Name <> 'cardFieldStates.listTitle') and (Name <> 'cardFieldStates.forecast') then
        begin Error := 'Access denied'; Exit(403); end;
        if Op = '$unset' then Fields.Add(Name, TJSONNull.Create)
        else if Name = 'globalDateFormat' then
        begin
          if (TJSONObject(Part).Items[k].JSONType <> jtString) or not ValidDateFormat(TJSONObject(Part).Items[k].AsString) then
          begin Error := 'invalid-date-format'; Exit(400); end;
          Fields.Add(Name, TJSONObject(Part).Items[k].AsString);
        end
        else
        begin
          if TJSONObject(Part).Items[k].JSONType <> jtBoolean then Exit;
          Fields.Add(Name, TJSONObject(Part).Items[k].AsBoolean);
        end;
      end;
    end;
    if not SaveSettingsFields(Db, Selector.Get('_id', ''), Fields) then begin Error := 'Could not save'; Exit(500); end;
  finally
    Fields.Free;
  end;
  Error := '';
  Result := 200;
end;

// A user's own profile setting (below).
function ProfileFlag(Db: TWLDb; const UserId, Name: string): Boolean; forward;

// What the board is now (below, with the live board).
function BoardSignature(Db: TWLDb; const BoardId: string): string; forward;
function LinkedContextSignature(Db: TWLDb; const BoardId, UserId: string): string; forward;

// WeKan's changeAvatarPopup (below, with the avatar upload).
function ChangeAvatarPopup(Db: TWLDb; Words: TWLTranslator; const UserId, Error: string): string; forward;

function ImportRecoveryContent(Db: TWLDb; Words: TWLTranslator): string;
var Rows: TJSONArray; Row: TJSONObject; I: Integer;
begin
  Result:='<main><h1>'+E(Words.Text('recoveryReportTitle','Recovery'))+'</h1><table><tbody>';
  Rows:=ImportRecoveryRows(Db,'','');
  try
    for I:=0 to Rows.Count-1 do
    begin
      Row:=Rows.Objects[I];
      Result:=Result+'<tr><td>'+E(Row.Get('type',''))+'</td><td>'+E(Row.Get('createdAt',''))+
        '</td><td>'+E(Row.Get('detail',''))+'</td></tr>';
    end;
  finally Rows.Free; end;
  Result:=Result+'</tbody></table></main>';
end;

function BoardZipImportPopup(Words: TWLTranslator; const BoardId: string): string;
var Action, Popup, Caption: string;
begin
  Action := '/api/boards/import';
  Popup := 'board-zip-import';
  Caption := Words.Text('import-board-c', 'Import board');
  if BoardId <> '' then
  begin
    Action := '/api/import/zip?boardId=' + HTTPEncode(BoardId);
    Popup := 'existing-board-zip-import';
    Caption := Words.Text('import', 'Import');
  end;
  Result := '<template class="js-pop-over-template" data-pop="' + Popup + '" data-title="' +
    HtmlAttr(Caption) + '"><form class="js-board-zip-import-form" method="post" action="' + HtmlAttr(Action) +
    '" data-board="' + HtmlAttr(BoardId) + '" data-failed="' + HtmlAttr(Words.Text('import-scoped-failed', 'Import failed')) +
    '" data-progress="' + HtmlAttr(Words.Text('importing', 'Importing...')) + '"><label>WeKan ZIP' +
    '<input type="file" name="archive" accept=".zip,application/zip" required></label>' +
    '<p class="js-board-zip-import-status" role="status" hidden></p><button class="primary wide" type="submit">' +
    E(Words.Text('import', 'Import')) + '</button></form>' +
    IfThen(BoardId='', '<p><a href="/import/kanboard">Kanboard JSON</a></p><p><a href="/import/deck">Nextcloud Deck JSON</a></p><p><a href="/import/github">GitHub JSON</a></p><p><a href="/import/gitlab">GitLab JSON</a></p><p><a href="/import/gitea">Gitea JSON</a></p><p><a href="/import/forgejo">Forgejo JSON</a></p><p><a href="/import/asana">Asana JSON</a></p><p><a href="/import/openproject">OpenProject JSON</a></p><p><a href="/import/zenkit">Zenkit JSON</a></p><p><a href="/import/jira">Jira JSON</a></p><p><a href="/import/kanri">Kanri JSON</a></p><p><a href="/import/markdown">Markdown</a></p><p><a href="/import/wekan">WeKan JSON</a></p><p><a href="/import/trello">Trello</a></p><p><a href="/import/pivotal">Pivotal Tracker CSV</a></p><p><a href="/import/redmine">Redmine CSV</a></p><p><a href="/import/tasksorg">Tasks.org JSON</a></p><p><a href="/import/superproductivity">Super Productivity JSON</a></p><p><a href="/import/clickup">ClickUp CSV</a></p><p><a href="/import/ticktick">TickTick CSV</a></p><p><a href="/import/linear">Linear CSV</a></p><p><a href="/import/quire">Quire CSV</a></p><p><a href="/import/obsidian">Obsidian Kanban</a></p><p><a href="/import/meistertask">MeisterTask CSV</a></p><p><a href="/import/nullboard">Nullboard NBX</a></p><p><a href="/import/monday">monday.com XLSX</a></p><p><a href="/import/wrike">Wrike XLSX</a></p><p><a href="/import/teamwork">Teamwork.com XLSX</a></p><p><a href="/import/businessmap">Businessmap XLSX</a></p><p><a href="/import/opml">OPML</a></p><p><a href="/import/leo">Leo</a></p><p><a href="/import/todotxt">todo.txt</a></p><p><a href="/import/taskwarrior">Taskwarrior JSON</a></p><p><a href="/import/orgmode">Org mode</a></p><p><a href="/import/focalboard">Focalboard JSONL</a></p><p><a href="/import/todoist">Todoist CSV</a></p><p><a href="/import/csv">CSV / TSV</a></p><p><a href="/import/excel">Excel XLSX</a></p><p><a href="/import/planner">Microsoft Planner XLSX</a></p><p><a href="/import/vikunja">Vikunja ZIP / JSON</a></p><p><a href="/import/notion">Notion ZIP / CSV</a></p><p><a href="/import/azuredevops">Azure DevOps Boards CSV</a></p><p><a href="/import/mslists">Microsoft Lists CSV</a></p><p><a href="/import/plane">Plane ZIP / JSON / CSV / XLSX</a></p><p><a href="/import/taiga">Taiga JSON</a></p>', '') + '</template>';
end;

function AdminQuickAccess(Words: TWLTranslator; const Section, Caption: string): string;
var Title: string;
begin
  Title := Words.Text('admin-panel', 'Admin Panel') + ' / ' + Section + ' / ' + Caption;
  Result := QuickAccessBar(Words, '<span class="header-page-title" role="heading" aria-level="1" title="' +
    HtmlAttr(Title) + '">' + E(Title) + '</span>', '');
end;

function SiteLogo(Db: TWLDb; const Field: string): string;
var Settings: TJSONData; Value, Prefix: string;
begin
  Result := '';
  Settings := nil;
  try
    try
      Settings := GetJSON(SharedFirstDocument(Db, 'settings'));
      if not (Settings is TJSONObject) then Exit;
      if (Field = 'customTopLeftCornerLogoImageUrl') and TJSONObject(Settings).Get('hideLogo', False) then Exit;
      Value := Trim(TJSONObject(Settings).Get(Field, ''));
      for Prefix in ['https://', 'http://', 'data:image/png;base64,', 'data:image/jpeg;base64,',
        'data:image/gif;base64,', 'data:image/webp;base64,'] do
        if StartsStr(Prefix, Value) then Exit(Value);
    except
      Result := '';
    end;
  finally
    Settings.Free;
  end;
end;

function Page(Request: TRequest; const Language: TWLLanguage; Words: TWLTranslator;
  const S: TWLSession; const Title, BoardTitle, Content: string; const QuickAccess: string = ''): string;
var Dir, Header, ProfilePopup, Drawer, DateAttributes, Logo: string; SiteAdmin: Boolean; T: TWLTenant;
begin
  SiteAdmin := (S.UserId <> '') and ResolveTenant(Request, T) and TenantOpen(T) and IsSiteAdmin(T.Db, S.UserId);
  ProfilePopup := ''; Drawer := ''; DateAttributes := '';
  if (S.UserId <> '') and ResolveTenant(Request, T) and TenantOpen(T) then
  begin
    ProfilePopup := EditProfilePopup(T.Db, Words, S.UserId) + MemberSettingsPopups(T.Db, Words, S.UserId, ViewBoardId) +
      ChangeAvatarPopup(T.Db, Words, S.UserId, Request.QueryFields.Values['avatarError']);
    Drawer := DrawerItems(T.Db, Words, S.UserId);
    DateAttributes := ' data-calendar-system="' + HtmlAttr(ProfileField(T.Db, S.UserId, 'calendarSystem')) +
      '" data-start-day="' + HtmlAttr(ProfileField(T.Db, S.UserId, 'startDayOfWeek')) +
      '" data-date-format="' + HtmlAttr(ViewDateFor(T.Db, S.UserId, ViewBoardId)) + '"';
  end;
  if Language.Rtl then Dir := 'rtl' else Dir := 'ltr';
  Header := '';
  if S.UserId <> '' then
  begin
    Header := '<div id="header" class="header-bar">' +
      '<a class="header-all-boards js-all-boards" href="/" up-follow>' + E(Words.Text('all-boards', 'All Boards')) + '</a>';
    if ResolveTenant(Request, T) and TenantOpen(T) then
    begin
      Logo := SiteLogo(T.Db, 'customTopLeftCornerLogoImageUrl');
      if Logo <> '' then Header := Header + '<img class="header-logo" src="' + HtmlAttr(Logo) + '" alt="WeKan" height="27">';
    end;
    Header := Header + '<a class="board-header-btn js-global-search" href="/global-search" title="' +
      HtmlAttr(Words.Text('globalSearch-title', 'Search All Boards')) + '" aria-label="' +
      HtmlAttr(Words.Text('globalSearch-title', 'Search All Boards')) + '"><i class="fa fa-search"></i></a>';
    // header.jade's Create Board pop-over (createBoardForm), for whoever may
    // make a board - checked, not attempted, so nothing is recorded.
    if ResolveTenant(Request, T) and TenantOpen(T) and MayCreateBoard(T.Db, S.UserId) then
    begin
      Header := Header + '<a id="header-new-board-icon" class="board-header-btn js-create-board" href="#" title="' +
        HtmlAttr(Words.Text('add-board', 'Add Board')) + '" aria-label="' + HtmlAttr(Words.Text('add-board', 'Add Board')) +
        '"><i class="fa fa-plus"></i></a><template class="js-pop-over-template" data-pop="create-board" data-title="' +
        HtmlAttr(Words.Text('add-board', 'Add Board')) + '"><form class="js-create-board-form" method="post" action="/boards"><label>' +
        E(Words.Text('title', 'Title')) + '<textarea class="js-new-board-title" name="title" rows="3" dir="auto" placeholder="' +
        HtmlAttr(Words.Text('bucket-example', 'Like "Bucket List" for example')) + '" required></textarea></label>' +
        '<fieldset class="multiline-title-choice"><legend>' + E(Words.Text('add-many-lines-as', 'Add many lines as')) + '</legend>' +
        '<label><input class="js-multiline-title-mode" type="radio" name="titleMode" value="one" checked> 1 ' + E(Words.Text('board', 'Board')) +
        '</label><label><input class="js-multiline-title-mode" type="radio" name="titleMode" value="separate"> ' +
        E(StringReplace(Words.Text('many-items', '__items__'), '__items__', Words.Text('boards', 'Boards'), [rfReplaceAll])) + '</label></fieldset>' +
        '<input class="primary wide" type="submit" value="' + HtmlAttr(Words.Text('create', 'Create')) + '"></form></template>';
      if not SharedSettingOn(T.Db, 'disableAllImport') then
        Header := Header + '<a class="board-header-btn js-open-board-zip-import" href="#" title="' +
          HtmlAttr(Words.Text('import-board-c', 'Import board')) + '" aria-label="' +
          HtmlAttr(Words.Text('import-board-c', 'Import board')) + '"><i class="fa fa-upload"></i></a>' +
          BoardZipImportPopup(Words, '');
    end;
    // header.jade's quick access: the board's title, renamed by its admin.
    if QuickAccess <> '' then Header := Header + QuickAccess
    else if BoardTitle <> '' then
      Header := Header + QuickAccessBar(Words, '<span class="header-page-title" role="heading" aria-level="1" title="' +
        HtmlAttr(BoardTitle) + '">' + E(BoardTitle) + '</span>', '');
    Header := Header +
      Html5ViewToggle(PathAndQuery(Request), Words.Text('html4-html5-toggle', 'Toggle between HTML4 and HTML5 view')) +
      // layout.pug: the notifications indicator and its drawer. weddy.js keeps
      // the signed-in user fresh from it (refreshUser, GET /api/user).
      '<div id="notifications" class="notifications"><a class="notifications-drawer-toggle js-toggle-notifications-drawer" href="#" title="' +
      HtmlAttr(Words.Text('notifications', 'Notifications')) + '" aria-label="' + HtmlAttr(Words.Text('notifications', 'Notifications')) +
      '" data-unread="0">&#128276;<span class="notifications-count"></span></a></div>' +
      '<section id="notifications-drawer" class="is-hidden"><div class="header"><a class="notification-menu-toggle" href="#" title="' +
      HtmlAttr(Words.Text('menu', 'Menu')) + '">&#9776;</a><div class="notification-menu is-hidden">' +
      '<a class="menu-item js-filter-unread selected" href="#">' + E(Words.Text('filter-by-unread', 'Filter by unread')) + '</a>' +
      '<a class="menu-item js-view-all" href="#">' + E(Words.Text('view-all', 'View All')) + '</a>' +
      '<a class="menu-item mark-all-read" href="#">' + E(Words.Text('mark-all-as-read', 'Mark all as read')) + '</a>' +
      '<a class="menu-item delete-all" href="#" data-confirm="' + E(Words.Text('delete-all-notifications-confirm',
      'Are you sure you want to delete all notifications? This action cannot be undone.')) + '">' +
      E(Words.Text('delete-all-notifications', 'Delete all notifications')) + '</a></div><h5>' + E(Words.Text('notifications', 'Notifications')) +
      '</h5><a class="close" href="#" title="' + HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div><ul class="notifications">' +
      Drawer + '</ul></section>' +
      '<a class="header-user js-open-header-member-menu" href="/">' + E(S.Username) + '</a>' +
      // The sidebar hamburger, on a board (header.jade).
      IfThen(BoardTitle <> '', '<div class="board-header-btns header-sidebar-toggle"><div class="separator"></div>' +
        '<a class="board-header-btn js-toggle-page-sidebar" href="#" title="' + HtmlAttr(Words.Text('sidebar-open', 'Open Sidebar')) +
        '" aria-label="' + HtmlAttr(Words.Text('sidebar-open', 'Open Sidebar')) + '">&#9776;</a></div>', '') +
      // WeKan's memberMenuPopup: what the HTML5 view has of it.
      '<template class="js-pop-over-template" data-pop="member-menu" data-title="' +
      HtmlAttr(Words.Text('memberMenuPopup-title', 'Member Settings')) + '"><div class="header"><span class="header-title">' +
      E(Words.Text('memberMenuPopup-title', 'Member Settings')) + '</span><a class="close-btn js-close-pop-over" href="#" aria-label="' +
      HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div><div class="content"><ul class="pop-over-list">' +
      '<li><a href="/" up-follow><i class="fa fa-home"></i> ' + E(Words.Text('all-boards', 'All Boards')) + '</a></li><hr>' +
      '<li><a class="board-header-btn js-open-archived-board" href="/allboards/archive"><i class="fa fa-archive"></i> ' +
      E(Words.Text('archives', 'Archives')) + '</a></li>' +
      '<li><a class="js-edit-profile" href="#"><i class="fa fa-user"></i> ' + E(Words.Text('edit-profile', 'Edit Profile')) + '</a></li>' +
      '<li><a href="/profile/history"><i class="fa fa-history"></i> ' + E(Words.Text('history', 'History')) + '</a></li>' +
      '<li><a class="js-change-password" href="/profile/password"><i class="fa fa-key"></i> ' +
      E(Words.Text('changePasswordPopup-title', 'Change Password')) + '</a></li>' +
      '<li><a class="js-change-language" href="/language/popup"><i class="fa fa-globe"></i> ' +
      E(Words.Text('changeLanguagePopup-title', 'Change Language')) + '</a></li>' +
      // Member Settings / Date and Change Settings (userHeader.jade).
      '<li><a class="js-member-date-settings" href="#"><i class="fa fa-calendar"></i> ' + E(Words.Text('date', 'Date')) + '</a></li>' +
      '<li><a class="js-change-settings" href="#"><i class="fa fa-cog"></i> ' +
      E(Words.Text('change-settings', 'Change Settings')) + '</a></li>' +
      '<li><a class="js-change-avatar" href="#"><i class="fa fa-picture-o"></i> ' +
      E(Words.Text('change-avatar', 'Change Avatar')) + '</a></li>' +
      // The Admin Panel, for a site admin (memberMenuPopup's js-go-setting).
      IfThen(SiteAdmin, '<li><a class="js-go-setting" href="/admin/people"><i class="fa fa-lock"></i> ' +
        E(Words.Text('admin-panel', 'Admin Panel')) + '</a></li>', '') + '</ul></div></template>' + ProfilePopup +
      '<form class="js-logout" method="post" action="/logout"><button class="js-logout-button" type="submit">' +
      E(Words.Text('log-out', 'Log Out')) + '</button></form></div>';
  end
  else
    Header := '<div id="header" class="header-bar">' +
      Html5ViewToggle(PathAndQuery(Request), Words.Text('html4-html5-toggle', 'Toggle between HTML4 and HTML5 view')) + '</div>';
  Result := '<!DOCTYPE html>' + LineEnding +
    '<html lang="' + HtmlAttr(StringReplace(Language.Tag, '_', '-', [rfReplaceAll])) + '" dir="' + Dir + '"' + DateAttributes +
    // No language chosen: welite.js tells the server the browser's own.
    IfThen(not ((S.UserId <> '') and ResolveTenant(Request, T) and TenantOpen(T) and ProfileLanguageSet(T.Db, S)),
      ' data-language-source="browser" data-language-tags="' + E(LanguageTags) + '"', '') + '>' +
    '<head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">' +
    '<title>' + E(Title) + ' - WeKan</title>' + STATIC_HEAD + '</head>' +
    // Member Settings / Change Settings / Submit editors with Enter, as
    // Weddy's body: weddy.js reads it for every editor of the page.
    '<body data-submit-on-enter="' + IfThen((S.UserId <> '') and ResolveTenant(Request, T) and TenantOpen(T) and
      ProfileFlag(T.Db, S.UserId, 'submitOnEnter'), 'true', '') + '"' +
    IfThen((S.UserId <> '') and ResolveTenant(Request, T) and TenantOpen(T) and
      ProfileFlag(T.Db, S.UserId, 'keepAddCardFormOpen'), ' data-keep-add-card-form-open="true"', '') +
    IfThen((S.UserId <> '') and ResolveTenant(Request, T) and TenantOpen(T) and
      ProfileFlag(T.Db, S.UserId, 'checklistDingSound'), ' data-checklist-ding-sound="true"', '') +
    IfThen((S.UserId <> '') and ResolveTenant(Request, T) and TenantOpen(T) and
      ProfileFlag(T.Db, S.UserId, 'hideFocusOutline'), ' class="has-hide-focus-outline"', '') + '>' + Header + '<main id="content">' + Content + '</main></body></html>' + LineEnding;
end;

// signin.pug
// Weddy's signup.pug, WeKan's register form: username, address, the
// password twice, each password with its visibility button.
function SignUpContent(Words: TWLTranslator; const Error, Username, Email: string; MinLength: Integer): string;
  function Toggle: string;
  begin
    Result := '<button class="password-toggle-btn primary" type="button" aria-label="' + HtmlAttr(Words.Text('password', 'Password') + ': ' +
      Words.Text('visibility', 'Visibility')) + '" title="' + HtmlAttr(Words.Text('password', 'Password') + ': ' +
      Words.Text('visibility', 'Visibility')) + '">&#128065;</button>';
  end;
begin
  Result := '<div class="auth-layout"><div class="auth-dialog at-form"><h1 class="at-title">' + E(Words.Text('register', 'Register')) + '</h1>';
  if Error <> '' then Result := Result + '<div class="at-error js-signup-error">' + E(Error) + '</div>';
  Result := Result + '<form id="at-signup-form" method="post" action="/sign-up">' +
    '<label for="at-field-username">' + E(Words.Text('username', 'Username')) + '</label>' +
    '<input id="at-field-username" type="text" name="username" value="' + HtmlAttr(Username) + '" autocomplete="username" required>' +
    '<label for="at-field-email">' + E(Words.Text('email', 'Email')) + '</label>' +
    '<input id="at-field-email" type="email" name="email" value="' + HtmlAttr(Email) + '" autocomplete="email" required>' +
    '<label for="at-field-password">' + E(Words.Text('password', 'Password')) + '</label>' +
    '<div class="password-input-container"><input id="at-field-password" class="password-field" type="password" name="password" ' + IfThen(MinLength > 0, 'minlength="' + IntToStr(MinLength) + '" ', '') +
    'autocomplete="new-password" required>' + Toggle + '</div>' +
    '<label for="at-field-password_again">' + E(Words.Text('password-again', 'Password (again)')) + '</label>' +
    '<div class="password-input-container"><input id="at-field-password_again" class="password-field" type="password" name="confirm" ' + IfThen(MinLength > 0, 'minlength="' + IntToStr(MinLength) + '" ', '') +
    'autocomplete="new-password" required>' + Toggle + '</div>' +
    '<button id="at-btn" class="at-btn submit primary" type="submit">' + E(Words.Text('create-account', 'Create Account')) + '</button>' +
    '</form><p><a href="/sign-in">' + E(Words.Text('log-in', 'Log In')) + '</a></p></div></div>';
end;

function SignInContent(Words: TWLTranslator; const Error, Username: string; const Logo: string = ''): string;
begin
  Result := '<div class="auth-layout"><div class="auth-dialog at-form">' +
    IfThen(Logo <> '', '<img class="auth-logo" src="' + HtmlAttr(Logo) + '" alt="WeKan">', '') +
    '<h1 class="at-title">' + E(Words.Text('log-in', 'Log In')) + '</h1>';
  if Error <> '' then
    Result := Result + '<div class="at-error js-login-error">' + E(Error) + '</div>';
  Result := Result +
    '<form id="at-pwd-form" method="post" action="/sign-in">' +
    '<label for="at-field-username_and_email">' + E(Words.Text('username', 'Username')) + '</label>' +
    '<input id="at-field-username_and_email" type="text" name="username" value="' + HtmlAttr(Username) +
    '" autocomplete="username" required>' +
    '<label for="at-field-password">' + E(Words.Text('password', 'Password')) + '</label>' +
    '<div class="password-input-container"><input id="at-field-password" class="password-field" type="password" name="password" autocomplete="current-password" required>' +
    '<button class="password-toggle-btn primary" type="button" aria-label="' + HtmlAttr(Words.Text('password', 'Password') + ': ' +
    Words.Text('visibility', 'Visibility')) + '" title="' + HtmlAttr(Words.Text('password', 'Password') + ': ' + Words.Text('visibility', 'Visibility')) +
    '">&#128065;</button></div>' +
    '<button id="at-btn" class="at-btn submit primary" type="submit">' + E(Words.Text('log-in', 'Log In')) + '</button>' +
    '</form>' +
    '<p class="at-signup-link"><a class="js-sign-up" href="/sign-up">' + E(Words.Text('register', 'Register')) + '</a></p>' +
    '</div></div>';
end;

// notfound.pug
function NotFoundContent(Words: TWLTranslator): string;
begin
  Result := '<div class="big-message quiet board-not-found js-board-not-found"><h1>' +
    E(Words.Text('board-not-found', 'Board not found')) + '</h1><a href="/" up-follow>' +
    E(Words.Text('all-boards', 'All Boards')) + '</a></div>';
end;

// boards.pug: All Boards, by section. Starred are the user's favorites
// (users.profile.starredBoards), Remaining the readable boards that are not.
function BoardsContent(Db: TWLDb; const S: TWLSession; Words: TWLTranslator; const Section: string): string;
var R: TWLRows; i, Starred, Remaining: Integer; Sec, Items: string; IsStarred: Boolean;
  StarredIds: TStringList;
  function StarredSet: TStringList;
  var P: TWLRows; Data: TJSONData; Arr: TJSONArray; k: Integer;
  begin
    Result := TStringList.Create;
    Result.Sorted := True;
    try
      P := Db.Query('SELECT COALESCE(json_extract(profile_json,''$.starredBoards''),''[]'') FROM users WHERE id=' +
        QuotedStr(S.UserId) + ' LIMIT 1;');
    except
      P := nil;
    end;
    if (Length(P) <> 1) or (Length(P[0]) <> 1) then Exit;
    try
      Data := GetJSON(P[0][0]);
    except
      Exit;
    end;
    try
      if Data is TJSONArray then
      begin
        Arr := TJSONArray(Data);
        for k := 0 to Arr.Count - 1 do
          if Arr.Items[k].JSONType = jtString then Result.Add(Arr.Items[k].AsString);
      end;
    finally
      Data.Free;
    end;
  end;
  function MenuItem(const Kind, Icon, Key, Caption: string; Count: Integer): string;
  begin
    Result := '<li class="menu-item' + IfThen(Sec = Kind, ' active', '') + '">' +
      '<a class="js-select-menu" href="/allboards/' + Kind + '" data-type="' + Kind + '">' +
      '<span class="menu-label"><i class="fa ' + Icon + '"></i> ' + E(Words.Text(Key, Caption)) + '</span>' +
      '<span class="menu-count">' + IntToStr(Count) + '</span></a></li>';
  end;
  function AllBoardExportMenu:string;
  var Entry:TBoardTextExportFormat;
    function Link(const Key,Caption:string):string;
    begin
      Result:='<li><a class="export-all-boards-format" download href="/api/export-all-boards/'+
        Key+'">'+E(Caption)+'</a></li>';
    end;
  begin
    if SharedSettingOn(Db,'disableAllExport') then Exit('');
    Result:='<details class="js-export-all-boards"><summary>'+E(Words.Text('export-all-boards','Export all boards'))+
      '</summary><ul>'+Link('excel','Excel (.xlsx)');
    for Entry in BoardArchiveFormats do
      Result:=Result+Link(Entry.Key,Entry.Caption+' (.zip)');
    for Entry in BoardTextExportFormats do
      Result:=Result+Link(Entry.Key,Entry.Caption+' (.zip)');
    Result:=Result+'</ul></details>';
  end;

begin
  Sec := Section;
  if (Sec <> 'starred') and (Sec <> 'remaining') and (Sec <> 'archive') then Sec := 'starred';
  StarredIds := StarredSet;
  try
    // WeKan's Archive (#allboards/archive): the archived boards the user is an
    // active member of - every one for a site admin. (BoardCanRead answers for
    // a board that is not archived.)
    if Sec = 'archive' then
      R := Db.Query('SELECT b.id,b.title,b.color,b.slug FROM boards b WHERE b.archived=1 AND (EXISTS(SELECT 1 FROM board_members m ' +
        'WHERE m.boardId=b.id AND m.userId=' + QuotedStr(S.UserId) + ' AND m.isActive=1) OR EXISTS(SELECT 1 FROM users u WHERE u.id=' +
        QuotedStr(S.UserId) + ' AND u.isAdmin=1 AND COALESCE(u.loginDisabled,0)=0)) ORDER BY b.sort,b.id;')
    else
      R := Db.Query('SELECT id,title,color,slug FROM boards WHERE archived=0 ORDER BY sort,id;');
    Starred := 0; Remaining := 0; Items := '';
    for i := 0 to High(R) do
      if Sec = 'archive' then
        Items := Items + '<li class="js-board ' + HtmlAttr(R[i][0]) + ' archived" data-id="' + HtmlAttr(R[i][0]) +
          '"><span class="board-list-item board-color-' + HtmlAttr(R[i][2]) + '"><span class="board-list-item-name">' + E(R[i][1]) +
          '</span></span></li>'
      else if (Sec <> 'archive') and BoardCanRead(Db, S.UserId, R[i][0]) then
      begin
        IsStarred := StarredIds.IndexOf(R[i][0]) >= 0;
        if IsStarred then Inc(Starred) else Inc(Remaining);
        if IsStarred = (Sec = 'starred') then
          Items := Items + '<li class="js-board ' + HtmlAttr(R[i][0]) + IfThen(IsStarred, ' starred', '') +
            '" data-id="' + HtmlAttr(R[i][0]) + '"><a class="board-list-item board-color-' + HtmlAttr(R[i][2]) +
            '" href="' + HtmlAttr(BoardRoute(R[i][0], R[i][3])) + '" up-follow><span class="board-list-item-name">' +
            E(R[i][1]) + '</span></a></li>';
      end;
  finally
    StarredIds.Free;
  end;
  Result := '<div class="board-list-wrapper"><h1 class="board-list-title">' + E(Words.Text('all-boards', 'All Boards')) + '</h1>' +
    '<ul class="board-list-menu js-board-sections">' +
    MenuItem('starred', 'fa-star', 'starred-boards', 'Starred Boards', Starred) +
    MenuItem('remaining', 'fa-th-large', 'remaining', 'Remaining', Remaining) +
    '</ul><ul class="board-list js-boards">' + Items + '</ul>' +
    AllBoardExportMenu+'</div>';
end;

// The user's own profile flag (users.profile.<Name>), as WeKan's profile keeps it.
function ProfileFlag(Db: TWLDb; const UserId, Name: string): Boolean;
var R: TWLRows;
begin
  Result := False;
  if UserId = '' then Exit;
  R := Db.Query('SELECT CASE WHEN json_valid(profile_json) AND json_extract(profile_json,''$.' + Name +
    ''')=1 THEN 1 ELSE 0 END FROM users WHERE id=' + QuotedStr(UserId) + ' LIMIT 1;');
  Result := (Length(R) = 1) and (Length(R[0]) = 1) and (R[0][0] = '1');
end;

// _cardsec_checklists.pug: the opened card's checklists, each with its
// progress and items; for whoever may change the card, a checklist added (the
// title line's "+" before there is one, the bottom one after), an item added
// under its checklist, an item checked, and the checklist's menu.
function BoardSettingFlag(Db: TWLDb; const BoardId, Setting: string; Default: Boolean): Boolean; forward;

function ChecklistsSection(Db: TWLDb; Words: TWLTranslator; const BoardId, CardId: string; Writable, PlainLinks, PlainSource, DragHandles: Boolean): string;
var Lists, Items, Counts: TWLRows; i, k, Done, Percent: Integer; Base, Checklist, ItemsHtml, Finished, ChecklistUrl, ItemUrl, DueLabel, AssigneeLabel: string;
  ShowDue, CanDrag, ShowHeading: Boolean;
  function InlinedForm(const Cls, Action, Label_: string; const Title: string = ''; Editing: Boolean = False; const DeleteUrl: string = ''): string;
  begin
    // Its fields are on the page only while it is open (WeKan's inlinedForm).
    Result := '<form class="' + Cls + ' js-inlined-form is-hidden" method="post" action="' + HtmlAttr(Action) +
      '" up-submit up-target=".board-wrapper"><template class="js-inlined-form-body">' +
      '<textarea class="js-' + IfThen(Editing, 'edit', 'add') + '-checklist-item" name="title" rows="1" dir="auto" aria-label="' +
      HtmlAttr(Label_) + '" required>' + E(Title) + '</textarea>' +
      '<div class="edit-controls clearfix"><button class="primary confirm js-submit-' + IfThen(Editing, 'edit', 'add') + '-checklist-item-form" type="submit">' +
      E(Words.Text('save', 'Save')) + '</button><a class="js-close-inlined-form" href="#" aria-label="' +
      HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a>';
    if DeleteUrl <> '' then
      Result := Result + '<a class="js-delete-checklist-item" href="#" data-url="' + HtmlAttr(DeleteUrl) + '">' +
        E(Words.Text('delete', 'Delete')) + '…</a>';
    Result := Result + '</div></template></form>';
  end;
  function Deadline(const Value, Url, Kind: string): string;
  var Target: string;
  begin
    Result := '';
    if not ShowDue then Exit;
    Target := ' data-url="' + HtmlAttr(Url + '/due') + '"';
    if Value <> '' then
    begin
      Result := '<a class="card-date due-date ' + Kind + '-due-date' +
        IfThen(Writable, ' js-edit-date') + '" title="' + DueLabel + '"';
      if Writable then
        Result := Result + ' href="#"' + Target + ' data-date="' + HtmlAttr(Value) + '"';
      Result := Result + '><time datetime="' + HtmlAttr(Value) + '">' +
        E(FormatShownDate(Value, ViewDateFormat)) + '</time></a>';
    end
    else if Writable then
      Result := '<button class="js-' + Kind + '-due-date ' + Kind + '-due-date-add" type="button" title="' +
        DueLabel + '" aria-label="' + DueLabel + '"' + Target + '><i class="fa fa-clock-o"></i></button>';
  end;

begin
  Result := '';
  Base := '/b/' + HTTPEncode(BoardId) + '/cards/' + HTTPEncode(CardId) + '/checklists';
  Lists := Db.Query('SELECT id,title,COALESCE(dueAt,''''),COALESCE(hideCheckedChecklistItems,0),'+
    'COALESCE(hideAllChecklistItems,0) FROM checklists WHERE cardId=' + QuotedStr(CardId) +
    ' AND (boardId IS NULL OR boardId=' + QuotedStr(BoardId) + ') ORDER BY sort,id;');
  if (Length(Lists) = 0) and not Writable then Exit;
  ShowHeading := BoardSettingFlag(Db, BoardId, 'allowsChecklistTitle', True);
  Result := '<div class="card-checklist-attachmentGallery card-checklists js-checklists-section">';
  if ShowHeading or (Writable and (Length(Lists) = 0)) then
  begin
    Result := Result + '<div class="checklists-title"><h3 class="card-details-item-title">';
    if ShowHeading then Result := Result + '<i class="fa fa-check"></i> ' + E(Words.Text('checklists', 'Checklists'));
    if Writable and (Length(Lists) = 0) then
    Result := Result + '<a class="add-checklist-top js-open-inlined-form" href="#" data-opens="add-checklist" title="' +
      HtmlAttr(Words.Text('add-checklist', 'Add Checklist')) + '" aria-label="' + HtmlAttr(Words.Text('add-checklist', 'Add Checklist')) +
      '"><i class="fa fa-plus"></i></a>';
    Result := Result + '</h3></div>';
  end;
  if (Length(Lists) > 0) and BoardSettingFlag(Db, BoardId, 'allowsChecklistCountBadgeOnCard', False) then
  begin
    Counts := Db.Query('SELECT COALESCE(SUM(CASE WHEN i.isFinished=1 THEN 1 ELSE 0 END),0),COUNT(i.id) ' +
      'FROM checklists c LEFT JOIN checklist_items i ON i.checklistId=c.id AND i.cardId=c.cardId WHERE c.cardId=' +
      QuotedStr(CardId) + ' AND (c.boardId IS NULL OR c.boardId=' + QuotedStr(BoardId) + ');');
    if Length(Counts) = 1 then Result := Result + '<h4 class="card-details-item-subtitle checklist-count-on-card">' +
      E(Counts[0][0]) + '/' + E(Counts[0][1]) + '</h4>';
  end;
  Result := Result + '<div class="card-checklist-items">';
  ShowDue := BoardAllows(Db, BoardId, 'allowsChecklistDueDate');
  CanDrag := Writable and BoardAllows(Db, BoardId, 'allowsChecklistItemDragging');
  DueLabel := HtmlAttr(Words.Text('card-due', 'Due'));
  AssigneeLabel := HtmlAttr(Words.Text('checklist-item-assignee', 'Assignee'));
  for i := 0 to High(Lists) do
  begin
    ChecklistUrl := Base + '/' + HTTPEncode(Lists[i][0]);
    Items := Db.Query('SELECT i.id,i.title,COALESCE(i.isFinished,0),COALESCE(i.dueAt,''''),COALESCE(i.assigneeId,''''),' +
      'COALESCE(NULLIF(json_extract(u.profile_json,''$.fullname''),''''),u.username,'''') ' +
      'FROM checklist_items i LEFT JOIN users u ON u.id=i.assigneeId ' +
      'WHERE i.checklistId=' + QuotedStr(Lists[i][0]) + ' AND i.cardId=' + QuotedStr(CardId) + ' ORDER BY i.sort,i.id;');
    Done := 0;
    ItemsHtml := '';
    for k := 0 to High(Items) do
    begin
      if Items[k][2] = '1' then begin Inc(Done); Finished := ' is-checked'; end else Finished := '';
      if (Lists[i][4] = '1') or ((Lists[i][3] = '1') and (Finished <> '')) then Continue;
      ItemsHtml := ItemsHtml + '<div class="js-checklist-item checklist-item' + Finished + '" data-item="' + HtmlAttr(Items[k][0]) +
        '" role="checkbox" aria-checked="' + IfThen(Finished <> '', 'true', 'false') + '" aria-readonly="' +
        IfThen(Writable, 'false', 'true') + '" tabindex="' + IfThen(Writable, '0', '-1') + '">';
      if Writable then
        ItemsHtml := ItemsHtml + '<form class="check-box-container js-toggle-checklist-item" method="post" action="' +
          HtmlAttr(Base + '/' + HTTPEncode(Lists[i][0]) + '/items/' + HTTPEncode(Items[k][0]) + '/toggle') +
          '" up-submit up-target=".board-wrapper"><button class="check-box materialCheckBox' + Finished +
          '" type="submit" aria-label="' + HtmlAttr(Items[k][1]) + '"></button></form>'
      else
        ItemsHtml := ItemsHtml + '<div class="check-box-container"><div class="check-box materialCheckBox' + Finished + '"></div></div>';
      if Writable then
        ItemsHtml := ItemsHtml + SelectionCheckbox(Words, 'item', Items[k][0], Items[k][1]);
      if CanDrag and DragHandles then
        ItemsHtml := ItemsHtml + '<span class="fa fa-arrows checklistitem-handle" title="' +
          HtmlAttr(Words.Text('move-scope', 'Move')) + '"></span>';
      ItemUrl := ChecklistUrl + '/items/' + HTTPEncode(Items[k][0]);
      ItemsHtml := ItemsHtml + '<div class="item-title' + Finished +
        IfThen(Writable, ' js-open-inlined-form is-editable" data-opens="edit-checklist-item', '') + '">' +
        MarkdownViewer(Items[k][1], PlainLinks, PlainSource) + '</div>';
      if Writable then
        ItemsHtml := ItemsHtml + InlinedForm('js-edit-checklist-item', ItemUrl + '/title',
          Words.Text('add-checklist-item', 'Checklist item'), Items[k][1], True, ItemUrl + '/delete');
      ItemsHtml := ItemsHtml + Deadline(Items[k][3], ItemUrl, 'checklist-item');
      if Writable then
        ItemsHtml := ItemsHtml + '<a class="checklist-item-assignee js-checklist-item-assignee" href="#" title="' +
          AssigneeLabel + '" aria-label="' + AssigneeLabel + '" data-url="' + HtmlAttr(ItemUrl + '/assignee') +
          '" data-assignee="' + HtmlAttr(Items[k][4]) + '">' +
          IfThen(Items[k][5] <> '', '<span class="member js-checklist-item-assignee-name">' + E(Items[k][5]) + '</span>',
            '<i class="fa fa-user-plus"></i>') + '</a>'
      else if Items[k][5] <> '' then
        ItemsHtml := ItemsHtml + '<span class="checklist-item-assignee"><span class="member">' + E(Items[k][5]) + '</span></span>';
      ItemsHtml := ItemsHtml + '</div>';
    end;
    Checklist := '<div class="js-checklist checklist" data-checklist="' + HtmlAttr(Lists[i][0]) + '"><div class="checklist-title">';
    if Writable then
      Checklist := Checklist + SelectionCheckbox(Words, 'checklist', Lists[i][0], Lists[i][1]);
    if Lists[i][2] = '' then
      Checklist := Checklist + Deadline('', ChecklistUrl, 'checklist');
    if Writable then
      Checklist := Checklist + '<a class="fa fa-navicon checklist-details-menu js-open-checklist-details-menu" href="#" data-checklist="' +
        HtmlAttr(Lists[i][0]) + '" data-edit-text="' + HtmlAttr(ChecklistUrl + '/items/text') +
        '" title="' + HtmlAttr(Words.Text('checklistActionsPopup-title', 'Checklist Actions')) +
        '" aria-label="' + HtmlAttr(Words.Text('checklistActionsPopup-title', 'Checklist Actions')) + '"></a>';
    Checklist := Checklist + '<h4 class="title' +
      IfThen(Writable, ' js-open-inlined-form is-editable" data-opens="edit-checklist-title', '') + '">' +
      MarkdownViewer(Lists[i][1], PlainLinks, PlainSource) + '</h4></div>';
    if Writable then
      Checklist := Checklist + InlinedForm('js-edit-checklist-title', ChecklistUrl + '/title',
        Words.Text('checklist', 'Checklist'), Lists[i][1], True);
    if Writable then
      Checklist := Checklist + '<noscript><a class="js-edit-checklist-items-as-text" href="' + HtmlAttr(ChecklistUrl + '/items/text') +
        '">' + E(Words.Text('edit-checklist-items-as-text', 'Edit as text')) + '</a></noscript>';
    if Writable then
      Checklist := Checklist + '<form class="js-checklist-visibility" method="post" action="' +
        HtmlAttr(ChecklistUrl + '/visibility') + '" up-submit up-target=".board-wrapper">' +
        '<button type="submit" name="hideCheckedChecklistItems" value="' +
        IfThen(Lists[i][3]='1','false','true') + '" aria-pressed="' + IfThen(Lists[i][3]='1','true','false') +
        '">' + E(Words.Text('hideCheckedChecklistItems','Hide checked checklist items')) + '</button>' +
        '<button type="submit" name="hideAllChecklistItems" value="' +
        IfThen(Lists[i][4]='1','false','true') + '" aria-pressed="' + IfThen(Lists[i][4]='1','true','false') +
        '">' + E(Words.Text('hideAllChecklistItems','Hide all checklist items')) + '</button></form>';
    if Lists[i][2] <> '' then
      Checklist := Checklist + Deadline(Lists[i][2], ChecklistUrl, 'checklist');
    // WeKan's progress: the share of its items checked, shown once one is.
    if (Length(Items) > 0) and (Done > 0) then
    begin
      Percent := (Done * 100) div Length(Items);
      Checklist := Checklist + '<div class="checklist-progress-bar-container"><div class="checklist-progress-text">' +
        IntToStr(Percent) + '%</div><div class="checklist-progress-bar" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="' +
        IntToStr(Percent) + '" aria-label="' + HtmlAttr(Lists[i][1]) + '"><div class="checklist-progress" style="width:' +
        IntToStr(Percent) + '%"></div></div></div>';
    end;
    Checklist := Checklist + '<div class="checklist-items js-checklist-items"';
    if CanDrag and (Lists[i][3] <> '1') and (Lists[i][4] <> '1') then
      Checklist := Checklist + ' data-sort-url="' + HtmlAttr(ChecklistUrl + '/items/sort') +
        '" data-handles="' + IfThen(DragHandles, 'true', 'false') + '"';
    Checklist := Checklist + '>' + ItemsHtml + '</div>';
    if Writable then
      Checklist := Checklist + '<a class="add-checklist-item js-open-inlined-form" href="#" data-opens="add-checklist-item" title="' +
        HtmlAttr(Words.Text('add-checklist-item', 'Add an item to checklist')) + '" aria-label="' +
        HtmlAttr(Words.Text('add-checklist-item', 'Add an item to checklist')) + '"><i class="fa fa-plus"></i></a>' +
        InlinedForm('js-add-checklist-item', Base + '/' + HTTPEncode(Lists[i][0]) + '/items',
          Words.Text('add-checklist-item', 'Add an item to checklist'));
    Result := Result + Checklist + '</div>';
  end;
  Result := Result + '</div>';
  if Writable then
  begin
    Result := Result + '<div class="checklists-bottom-actions">';
    if Length(Lists) > 0 then
      Result := Result + '<a class="add-checklist js-open-inlined-form" href="#" data-opens="add-checklist" title="' +
        HtmlAttr(Words.Text('add-checklist', 'Add Checklist')) + '" aria-label="' + HtmlAttr(Words.Text('add-checklist', 'Add Checklist')) +
        '"><i class="fa fa-plus"></i></a>';
    Result := Result + InlinedForm('js-add-checklist', Base, Words.Text('add-checklist', 'Add Checklist')) + '</div>';
  end;
  Result := Result + '</div>';
end;

// _cardsec_comments.pug: the card's comments, newest last, and the form for
// whoever may comment on the board.
// The board's active members for the comment editor's @ mention menu
// (editor.js's mentions strategy: board.activeMembers()), as JSON
// [{"u":username,"f":full name}] - welite.js draws the menu from it.
function MentionMembersJson(Db: TWLDb; const BoardId: string): string;
var R: TWLRows; i: Integer;
begin
  R := Db.Query('SELECT u.username,COALESCE(CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.fullname'') END,'''') ' +
    'FROM board_members m JOIN users u ON u.id=m.userId WHERE m.boardId=' + QuotedStr(BoardId) +
    ' AND m.isActive=1 AND COALESCE(u.loginDisabled,0)=0 ORDER BY u.username;');
  Result := '[';
  for i := 0 to High(R) do
  begin
    if i > 0 then Result := Result + ',';
    Result := Result + '{"u":"' + StringToJSONString(R[i][0]) + '","f":"' + StringToJSONString(R[i][1]) + '"}';
  end;
  Result := Result + ']';
end;

function CommentsSection(Db: TWLDb; Words: TWLTranslator; const BoardId, CardId, UserId: string; Writable, CanComment, PlainLinks, PlainSource: Boolean): string;
var R: TWLRows; i: Integer; Shown: string;
begin
  Result := '<h3 class="card-details-item-title js-toggle-card-section" data-section="comments" role="button" tabindex="0">' +
    '<i class="fa fa-comment-o" aria-hidden="true"></i> ' + E(Words.Text('comments', 'Comments')) + '</h3><div class="comments">';
  if CanComment then
    Result := Result + '<div class="new-comment js-new-comment"><form class="js-new-comment-form" method="post" action="/b/' +
      HtmlAttr(HTTPEncode(BoardId)) + '/cards/' + HtmlAttr(HTTPEncode(CardId)) + '/comments" up-submit up-target=".board-wrapper">' +
      '<textarea class="editor js-new-comment-input" name="comment" aria-label="' + HtmlAttr(Words.Text('comment', 'Comment')) +
      '" data-mentions="' + E(MentionMembersJson(Db, BoardId)) + '" required></textarea><button class="primary confirm js-add-comment" type="submit">' + E(Words.Text('comment', 'Comment')) +
      '</button></form></div>';
  R := Db.Query('SELECT c.id,c.text,COALESCE(c.createdAt,''''),COALESCE(u.username,''''),c.userId FROM card_comments c LEFT JOIN users u ON u.id=c.userId ' +
    'WHERE c.cardId=' + QuotedStr(CardId) + ' AND (c.boardId IS NULL OR c.boardId=' + QuotedStr(BoardId) + ') ORDER BY c.createdAt,c.id;');
  for i := 0 to High(R) do
  begin
    // The stored time, as minutes: 2026-11-26T01:02:03.456Z -> 2026-11-26 01:02.
    Shown := FormatShownDate(R[i][2], ViewDateFormat);
    Result := Result + '<div class="comment" data-id="' + HtmlAttr(R[i][0]) + '"><span class="comment-member">' + E(R[i][3]) +
      '</span><div class="comment-text">' + MarkdownViewer(R[i][1], PlainLinks, PlainSource) + '</div><time class="activity-time" datetime="' +
      HtmlAttr(R[i][2]) + '">' + E(Shown) + '</time>';
    if Writable and ((R[i][4]=UserId) or BoardCanAdmin(Db,UserId,BoardId)) then
      Result := Result + '<details class="js-edit-comment"><summary>' + E(Words.Text('edit','Edit')) +
        '</summary><form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/cards/' +
        HtmlAttr(HTTPEncode(CardId)) + '/comments/' + HtmlAttr(HTTPEncode(R[i][0])) +
        '/edit" up-submit up-target=".board-wrapper"><textarea name="comment" required aria-label="' +
        HtmlAttr(Words.Text('comment','Comment')) + '">' + E(R[i][1]) + '</textarea><button type="submit">' +
        E(Words.Text('save','Save')) + '</button></form></details>';
    if Writable and (R[i][4]=UserId) then
      Result := Result + '<details class="js-delete-comment"><summary>' + E(Words.Text('delete','Delete')) +
        '</summary><form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/cards/' +
        HtmlAttr(HTTPEncode(CardId)) + '/comments/' + HtmlAttr(HTTPEncode(R[i][0])) +
        '/delete" up-submit up-target=".board-wrapper"><button type="submit">' +
        E(Words.Text('deleteCommentPopup-title','Delete comment?')) + '</button></form></details>';
    Result := Result + '</div>';
  end;
  Result := Result + '</div>';
end;

// board.pug's checklistActionsPopup and checklistDeletePopup, for the opened card.
function ChecklistAssigneePopup(Db: TWLDb; Words: TWLTranslator; const BoardId: string): string;
var Members: TWLRows; Member: TWLRow;
begin
  Members := Db.Query('SELECT u.id,COALESCE(NULLIF(json_extract(u.profile_json,''$.fullname''),''''),u.username) ' +
    'FROM board_members m JOIN users u ON u.id=m.userId WHERE m.boardId=' + QuotedStr(BoardId) +
    ' AND m.isActive=1 ORDER BY u.username,u.id;');
  Result := '<template class="js-pop-over-template" data-pop="checklist-item-assignee" data-title="' +
    HtmlAttr(Words.Text('checklist-item-assignee', 'Assignee')) + '">' +
    '<form class="js-checklist-item-assignee-form" method="post" action="#" up-submit up-target=".board-wrapper">' +
    '<ul class="pop-over-list"><li><button class="js-set-checklist-item-assignee" type="submit" name="userId" value="">' +
    '<i class="fa fa-ban"></i> ' + E(Words.Text('checklist-item-assignee-none', 'Nobody')) + '</button></li>';
  for Member in Members do
    Result := Result + '<li><button class="js-set-checklist-item-assignee" type="submit" name="userId" value="' +
      HtmlAttr(Member[0]) + '" data-user-id="' + HtmlAttr(Member[0]) + '"><span class="member">' +
      E(Member[1]) + '</span></button></li>';
  Result := Result + '</ul></form></template>';
end;

function BoardTitleOf(Db: TWLDb; const BoardId: string): string; forward;

function ChecklistPopups(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId, LaneId, ListId: string; CanExport: Boolean): string;
var Boards: TWLRows; Row: TWLRow; Choices: string;
  function Target(const Kind, Action, Key: string): string;
  begin
    Result := '<template class="js-pop-over-template" data-pop="checklist-' + Kind + '" data-path="' + Action +
      '" data-title="' + HtmlAttr(Words.Text(Key, Key)) + '"><form class="js-checklist-target" method="post" action="#" up-submit ' +
      'up-target=".board-wrapper" data-board="' + HtmlAttr(BoardId) + '" data-card="' + HtmlAttr(CardId) +
      '" data-swimlane="' + HtmlAttr(LaneId) + '" data-list="' + HtmlAttr(ListId) + '">' +
      '<label>' + E(Words.Text('boards', 'Boards')) + '<select class="js-select-boards" name="boardId">' + Choices + '</select></label>' +
      '<label>' + E(Words.Text('swimlanes', 'Swimlanes')) + '<select class="js-select-swimlanes"></select></label>' +
      '<label>' + E(Words.Text('lists', 'Lists')) + '<select class="js-select-lists"></select></label>' +
      '<label>' + E(Words.Text('cards', 'Cards')) + '<select class="js-select-cards" name="cardId" required></select></label>' +
      '<button class="primary confirm js-done" type="submit">' + E(Words.Text('done', 'Done')) + '</button></form></template>';
  end;
begin
  Choices := '<option value="' + HtmlAttr(BoardId) + '" selected>' + E(BoardTitleOf(Db, BoardId)) + '</option>';
  Boards := Db.Query('SELECT b.id,b.title FROM boards b JOIN board_members m ON m.boardId=b.id AND m.userId=' + QuotedStr(UserId) +
    ' AND m.isActive=1 WHERE b.archived=0 AND b.id<>' + QuotedStr(BoardId) + ' AND COALESCE(b.type,''board'')=''board'' ORDER BY b.title,b.id;');
  for Row in Boards do
    if BoardCanWrite(Db, UserId, Row[0]) then Choices := Choices + '<option value="' + HtmlAttr(Row[0]) + '">' + E(Row[1]) + '</option>';

  Result := '<template class="js-pop-over-template" data-pop="checklist-actions" data-title="' +
    HtmlAttr(Words.Text('checklistActionsPopup-title', 'Checklist Actions')) + '"><div class="content"><ul class="pop-over-list"><li>' +
    '<a class="js-edit-checklist-items-as-text" href="#"><i class="fa fa-pencil"></i> ' +
    E(Words.Text('edit-checklist-items-as-text', 'Edit as text')) + ' ...</a></li><li>' +
    '<a class="js-delete-checklist delete-checklist" href="#"><i class="fa fa-trash"></i> ' + E(Words.Text('delete', 'Delete')) +
    ' ...</a></li>' + IfThen(CanExport, '<li><a class="js-export-checklist" href="#">' +
      E(Words.Text('export', 'Export')) + '</a></li>', '') +
    '<li><a class="js-move-checklist" href="#">' + E(Words.Text('moveChecklist', 'Move Checklist')) + '</a></li>' +
    '<li><a class="js-copy-checklist" href="#">' + E(Words.Text('copyChecklist', 'Copy Checklist')) + '</a></li></ul></div></template>' +
    Target('move', 'move-to', 'moveChecklistPopup-title') + Target('copy', 'copy-to', 'copyChecklistPopup-title') +
    '<template class="js-pop-over-template" data-pop="checklist-item-delete" data-title="' +
    HtmlAttr(Words.Text('delete', 'Delete')) + '"><div class="content"><p>' +
    E(Words.Text('confirm-checklist-item-delete-popup', 'Are you sure you want to delete the checklist item?')) +
    '</p><form class="js-checklist-item-delete-form" method="post" action="#" up-submit up-target=".board-wrapper">' +
    '<button class="js-confirm negate full" type="submit">' + E(Words.Text('delete', 'Delete')) +
    '</button></form></div></template>' +
    '<template class="js-pop-over-template" data-pop="checklist-delete" data-title="' +
    HtmlAttr(Words.Text('checklistActionsPopup-title', 'Checklist Actions')) + '" data-board="' + HtmlAttr(BoardId) +
    '" data-card="' + HtmlAttr(CardId) + '"><div class="content"><p>' +
    E(Words.Text('confirm-checklist-delete-popup', 'Are you sure you want to delete the checklist?')) +
    '</p><form class="js-checklist-delete-form" method="post" action="#" up-submit up-target=".board-wrapper">' +
    '<button class="js-confirm negate full" type="submit">' + E(Words.Text('delete', 'Delete')) + '</button></form></div></template>';
end;

// board.pug: the board, and when CardId is given, its opened card.
// _cardsec_date.pug: Received, Start, Due and End, as the board allows them -
// a badge, or a "+" for whoever may set them, opening the date picker.
function DatesSection(Db: TWLDb; Words: TWLTranslator; const BoardId, CardId: string; const Values: array of string;
  CanSet: Boolean; const ForecastMarkup, RiskMarkup: string): string;
const
  Kinds: array[0..3] of string = ('received', 'start', 'due', 'end');
  Icons: array[0..3] of string = ('fa-sign-out', 'fa-hourglass-start', 'fa-clock-o', 'fa-hourglass-end');
  Captions: array[0..3] of string = ('Received', 'Start', 'Due', 'End');
  Titles: array[0..3] of string = ('editCardReceivedDatePopup-title', 'editCardStartDatePopup-title',
    'editCardDueDatePopup-title', 'editCardEndDatePopup-title');
  TitleCaptions: array[0..3] of string = ('Change received date', 'Change start date', 'Change due date', 'Change end date');
  Defaults: array[0..3] of string = ('now', 'now', '17:00', 'now');
var i, n: Integer; Field, Setting, Label_, Url, Common, Shown: string;
begin
  Result := '';
  // In the Card pane's row order (wlcardst), WeKan's own without one.
  for n := 0 to High(ViewCardDates) do
  begin
    if ViewCardDates[n] = 'atRisk' then
    begin
      Result := Result + RiskMarkup;
      Continue;
    end;
    if ViewCardDates[n] = 'forecast' then
    begin
      Result := Result + ForecastMarkup;
      Continue;
    end;
    i := IndexStr(ViewCardDates[n], Kinds);
    if i < 0 then Continue;
    ViewDateKindField(Kinds[i], Field, Setting);
    if not BoardAllows(Db, BoardId, Setting) then Continue;
    Label_ := Words.Text('card-' + Kinds[i], Captions[i]);
    Url := '/b/' + HTTPEncode(BoardId) + '/cards/' + HTTPEncode(CardId) + '/dates/' + Kinds[i];
    Common := ' title="' + HtmlAttr(Label_) + '" data-url="' + HtmlAttr(Url) + '" data-default-time="' + Defaults[i] +
      '" data-title="' + HtmlAttr(Words.Text(Titles[i], TitleCaptions[i])) + '"';
    Result := Result + '<div class="card-details-item card-details-item-' + Kinds[i] + '"><h3 class="card-details-item-title">' +
      '<i class="fa ' + Icons[i] + '"></i> ' + E(Label_) + '</h3>';
    if Values[i] <> '' then
    begin
      // The stored time, to the minute: 2026-08-20T17:00:00.000Z -> 2026-08-20 17:00.
      Shown := FormatShownDate(Values[i], ViewDateFormat);
      if CanSet then
        Result := Result + '<a class="js-edit-date card-date ' + Kinds[i] + '-date" href="#"' + Common + ' data-date="' +
          HtmlAttr(Values[i]) + '"><time datetime="' + HtmlAttr(Values[i]) + '">' + E(Shown) + '</time>' + IsoWeekBadge(Values[i]) + '</a>'
      else
        Result := Result + '<a class="card-date ' + Kinds[i] + '-date" title="' + HtmlAttr(Label_) + '"><time datetime="' +
          HtmlAttr(Values[i]) + '">' + E(Shown) + '</time>' + IsoWeekBadge(Values[i]) + '</a>';
    end
    else if CanSet then
      Result := Result + '<a class="card-label add-label js-' + Kinds[i] + '-date" href="#"' + Common +
        '><i class="fa fa-plus"></i></a>';
    Result := Result + '</div>';
  end;
end;

// board.pug's date picker (WeKan's editCard*DatePopup and calendarDateInput):
// weddy.js draws the month and sends the time made of the day and time picked.
function DatePopup(Words: TWLTranslator): string;
  function T(const Key, Caption: string): string;
  begin
    Result := HtmlAttr(Words.Text(Key, Caption));
  end;
begin
  Result := '<template class="js-pop-over-template" data-pop="edit-date" data-title="' +
    T('editCardDueDatePopup-title', 'Change due date') + '"><div class="header"><span class="header-title">' +
    T('editCardDueDatePopup-title', 'Change due date') + '</span><a class="close-btn js-close-pop-over" href="#" aria-label="' +
    T('close', 'Close') + '">&times;</a></div>' +
    '<button class="js-date-popup-resize" type="button" aria-label="' + T('size', 'Size') + '" title="' + T('size', 'Size') +
    '"><span aria-hidden="true">&#9698;</span></button>' +
    '<div class="datepicker-container"><form class="edit-date" method="post" action="#" up-submit up-target=".board-wrapper">' +
    '<input type="hidden" name="at"><input type="hidden" name="delete" value="">' +
    '<div class="fields"><div class="left"><div class="calendar-date-input">' +
    '<input class="js-calendar-native-value js-date-field" id="date" type="hidden" name="date">' +
    '<div class="selected-calendar-picker"><div class="selected-calendar-heading">' +
    '<button class="primary js-calendar-year-previous" type="button" aria-label="' + T('previous', 'Previous') + ' ' +
    T('predicate-year', 'year') + '">&laquo;</button>' +
    '<button class="primary js-calendar-previous" type="button" aria-label="' + T('previous', 'Previous') + ' ' +
    T('month', 'Month') + '">&lsaquo;</button>' +
    '<span class="js-calendar-month-label" aria-live="polite"></span>' +
    '<button class="primary js-calendar-today" type="button" aria-label="' + T('today', 'Today') + '">' + T('today', 'Today') +
    '</button><button class="primary js-calendar-next" type="button" aria-label="' + T('next', 'Next') + ' ' +
    T('month', 'Month') + '">&rsaquo;</button>' +
    '<button class="primary js-calendar-year-next" type="button" aria-label="' + T('next', 'Next') + ' ' +
    T('predicate-year', 'year') + '">&raquo;</button></div>' +
    '<table><thead><tr class="js-calendar-weekdays"></tr></thead><tbody class="js-calendar-weeks"></tbody></table>' +
    '<div class="selected-calendar-selects"><input class="js-calendar-year" type="number" step="1" inputmode="numeric" aria-label="' +
    T('predicate-year', 'year') + '"><select class="js-calendar-month" aria-label="' + T('month', 'Month') +
    '"></select><select class="js-calendar-day-select" aria-label="' + T('day', 'Day') + '"></select></div></div></div></div>' +
    '<div class="right"><label>' + T('time', 'Time') + '</label><div class="calendar-time-input">' +
    '<input class="js-calendar-native-time js-time-field" id="time" type="hidden" name="time">' +
    '<select class="js-calendar-hour" aria-label="' + T('hours', 'hours') + '"></select><span aria-hidden="true">:</span>' +
    '<select class="js-calendar-minute" aria-label="' + T('minutes', 'minutes') + '"></select></div></div></div>' +
    '<div class="warning js-date-error" hidden data-invalid-date="' + T('invalid-date', 'Invalid date') +
    '" data-invalid-time="' + T('invalid-time', 'Invalid time') + '" data-invalid-year="' + T('invalid-year', 'Invalid year') +
    '"></div><button class="primary wide left js-submit-date" type="submit">' + T('save', 'Save') +
    '</button><button class="js-delete-date negate wide right" type="button">' + T('delete', 'Delete') +
    '</button></form></div></template>';
end;

// _cardsec_customFields.pug: for whoever may change the card, on a board that
// uses custom fields, one section - its hamburger the picker of the board's
// fields (cardCustomFieldsPopup), its layout toggle (toggleCustomFieldsGrid)
// - and each field of the card the user may see, with its cardCustomField-*
// editor, whose fields are on the page only while it is open.
function CustomFieldsSection(Db: TWLDb; Words: TWLTranslator; const S: TWLSession; const BoardId, CardId: string;
  Writable: Boolean; LinkedTemplateView: Boolean = False): string;
var R, Items: TWLRows; i, j: Integer; Id, Name, Kind, Value, Shown, Action, Editor, Body, Close, Copy_: string;
  Editable, Checked: Boolean; Parsed: TJSONData; Arr: TJSONArray;
  function ItemName(const ItemId: string): string;
  var k: Integer;
  begin
    Result := '';
    for k := 0 to High(Items) do if Items[k][0] = ItemId then Exit(Items[k][1]);
  end;
begin
  Result := '';
  if not ((Writable or LinkedTemplateView) and BoardAllows(Db, BoardId, 'allowsCustomFields')) then Exit;
  R := Db.Query('SELECT f.id,f.name,f.type,COALESCE(v.value,''''),COALESCE(f.currencyCode,''''),' +
    'COALESCE(f.stringtemplateFormat,''%{value}''),COALESCE(f.stringtemplateSeparator,'' '') FROM card_custom_field_values v ' +
    'JOIN custom_fields f ON f.id=v.customFieldId JOIN custom_field_boards b ON b.customFieldId=f.id AND b.boardId=' +
    QuotedStr(BoardId) + ' WHERE v.cardId=' + QuotedStr(CardId) + ' AND ' +
    FieldCardKindExpression('f.id', 'v.cardId') + IfThen(LinkedTemplateView, ' AND f.type=''stringtemplate''', '') + ' ORDER BY f.sort IS NOT NULL,f.sort,f.createdAt,f.id;');
  Result := '<div class="card-details-group card-details-group-custom-fields">' +
    '<h3 class="card-details-item-title js-toggle-card-section" data-section="customFields" role="button" tabindex="0">' +
    '<i class="fa fa-caret-down"></i><i class="fa fa-list-alt"></i> ' + E(Words.Text('custom-fields', 'Custom Fields')) +
    IfThen(not LinkedTemplateView, '<a class="card-details-section-menu js-open-custom-fields-settings" href="#" title="' +
    HtmlAttr(Words.Text('custom-fields', 'Custom Fields')) + '" aria-label="' + HtmlAttr(Words.Text('custom-fields', 'Custom Fields')) +
    '"><i class="fa fa-navicon"></i></a><button class="custom-fields-layout-toggle js-section-open-only" id="toggleCustomFieldsGridButton" ' +
    'type="button" title="' + HtmlAttr(Words.Text('change', 'Change') + ' ' + Words.Text('custom-fields', 'Custom Fields') + ' ' +
    Words.Text('layout', 'Layout')) + '" aria-label="' + HtmlAttr(Words.Text('change', 'Change') + ' ' +
    Words.Text('custom-fields', 'Custom Fields') + ' ' + Words.Text('layout', 'Layout')) + '"><i class="fa fa-th-large"></i></button>', '') + '</h3>' +
    '<div class="card-details-group-body ' + IfThen(ProfileFlag(Db, S.UserId, 'customFieldsGrid'), 'custom-fields-one-per-row',
    'custom-fields-grid') + '">';
  Close := '<div class="edit-controls clearfix"><button class="primary" type="submit">' + E(Words.Text('save', 'Save')) +
    '</button><a class="fa fa-times-thin js-close-inlined-form" href="#" title="' + HtmlAttr(Words.Text('close', 'Close')) + '"></a></div>';
  for i := 0 to High(R) do
  begin
    Id := R[i][0]; Name := R[i][1]; Kind := R[i][2]; Value := R[i][3];
    if not ViewFieldAllowed(Db, S.UserId, BoardId, CardId, Id, False) then Continue;
    Editable := Writable and ViewFieldAllowed(Db, S.UserId, BoardId, CardId, Id, True);
    Items := Db.Query('SELECT id,name FROM custom_field_dropdown_items WHERE customFieldId=' + QuotedStr(Id) + ' ORDER BY sort,id;');
    // The value as it is shown.
    Shown := Value;
    Arr := nil;
    if (Kind = 'dropdownMultiSelect') or (Kind = 'stringtemplate') then
    begin
      Shown := '';
      try
        Parsed := GetJSON(Value);
        if Parsed is TJSONArray then Arr := TJSONArray(Parsed) else Parsed.Free;
      except
        Arr := nil;
      end;
      if Kind = 'stringtemplate' then
        Shown := RenderStringTemplate(Db, BoardId, CardId, R[i][5], R[i][6], Arr)
      else if Arr <> nil then
        for j := 0 to Arr.Count - 1 do
          Shown := Shown + IfThen(Shown <> '', ', ', '') + ItemName(Arr.Items[j].AsString);
    end
    else if Kind = 'dropdown' then Shown := ItemName(Value)
    else if Kind = 'currency' then begin if Value <> '' then Shown := Value + IfThen(R[i][4] <> '', ' ' + R[i][4], ''); end
    else if Kind = 'date' then Shown := FormatShownDate(Value, ViewDateFormat);
    Checked := (Value = '1') or (Value = 'true');
    Action := '/b/' + HTTPEncode(BoardId) + '/cards/' + HTTPEncode(CardId) + '/custom-fields/' + HTTPEncode(Id);
    Copy_ := '<span class="custom-field-copy-control"><a class="fa fa-copy js-copy-custom-field" href="#" title="' +
      HtmlAttr(Words.Text('copy-text-to-clipboard', 'Copy text to clipboard')) + '" data-value="' + HtmlAttr(Shown) + '"></a></span>';
    Result := Result + '<div class="card-details-item card-details-item-customfield" data-field="' + HtmlAttr(Id) + '" data-type="' +
      HtmlAttr(Kind) + '"><h3 class="card-details-item-title' + IfThen(Editable, ' js-edit-card-custom-field-value is-editable', '') +
      '"' + IfThen(Editable, ' role="button" tabindex="0" title="' + HtmlAttr(Words.Text('edit', 'Edit')) + '"', ' tabindex="-1"') +
      '><i class="fa fa-list"></i> ' + E(Name) + '</h3>';
    if (Kind = 'date') and Editable then
    begin
      Result := Result + '<a class="js-edit-date js-custom-field-edit-trigger" href="#" title="' + HtmlAttr(Name + ': ' + Shown) +
        '" aria-label="' + HtmlAttr(Words.Text('edit', 'Edit')) + '" data-url="' + HtmlAttr(Action) + '" data-date="' + HtmlAttr(Value) +
        '" data-default-time="now" data-title="' + HtmlAttr(Name) + '">';
      if Value <> '' then
        Result := Result + '<div class="card-date"><time datetime="' + HtmlAttr(Value) + '">' + E(Shown) + '</time></div>'
      else
        Result := Result + '<i class="fa fa-pencil-square-o" aria-hidden="true"></i>';
      Result := Result + '</a>';
    end
    else if (Kind = 'checkbox') and Editable then
      Result := Result + '<form class="js-card-custom-field-checkbox-toggle" method="post" action="' + HtmlAttr(Action) +
        '" up-submit up-target=".board-wrapper"><input type="hidden" name="value" value="' + IfThen(Checked, 'false', 'true') +
        '"></form><div class="js-card-custom-field-checkbox js-edit-card-custom-field-value checklist-item' +
        IfThen(Checked, ' is-checked', '') + '" title="' + HtmlAttr(Words.Text('edit', 'Edit')) + '" aria-label="' +
        HtmlAttr(Words.Text('edit', 'Edit')) + '" role="button" tabindex="0"><div class="check-box-container"><div class="check-box materialCheckBox' +
        IfThen(Checked, ' is-checked', '') + '"></div></div></div>' +
        '<form class="js-inlined-form is-hidden js-card-customfield-checkbox-editor" method="post" action="' + HtmlAttr(Action) +
        '" up-submit up-target=".board-wrapper"><template class="js-inlined-form-body">' + Copy_ +
        '<label class="check-box-container"><input class="js-card-customfield-checkbox-input" type="checkbox" name="value" value="true"' +
        IfThen(Checked, ' checked', '') + '><div class="check-box materialCheckBox' + IfThen(Checked, ' is-checked', '') +
        '"></div></label><input type="hidden" name="value" value="false">' + Close + '</template></form>'
    else if Editable then
    begin
      if (Kind='stringtemplate') and (Shown<>'') then
        Result:=Result+MarkdownViewer(Shown,SharedSettingOn(Db,'renderLinksAsPlainText'),SharedSettingOn(Db,'alwaysShowCodeAsText'))
      else
      Result := Result + '<a class="js-edit-card-custom-field-value" href="#" title="' + HtmlAttr(Words.Text('edit', 'Edit')) +
        '" aria-label="' + HtmlAttr(Words.Text('edit', 'Edit')) + '">' +
        IfThen(Shown <> '', E(Shown), '<i class="fa fa-pencil-square-o" aria-hidden="true"></i>') + '</a>';
      if Kind = 'text' then
        Editor := '<textarea class="editor" name="value" dir="auto" aria-label="' + HtmlAttr(Name) + '">' + E(Value) + '</textarea>'
      else if Kind = 'number' then
        Editor := '<input type="number" step="any" name="value" value="' + HtmlAttr(Value) + '" aria-label="' + HtmlAttr(Name) + '">'
      else if Kind = 'dropdown' then
      begin
        Editor := '<select class="inline" name="value" aria-label="' + HtmlAttr(Name) + '"><option value="">&ndash;</option>';
        for j := 0 to High(Items) do
          Editor := Editor + '<option value="' + HtmlAttr(Items[j][0]) + '"' + IfThen(Items[j][0] = Value, ' selected', '') + '>' +
            E(Items[j][1]) + '</option>';
        Editor := Editor + '</select>';
      end
      else if Kind = 'dropdownMultiSelect' then
      begin
        Editor := '<div class="js-card-customfield-dropdown-multi-select-items"><input type="hidden" name="value" value="">';
        for j := 0 to High(Items) do
          Editor := Editor + '<label class="custom-field-multi-select-item"><input type="checkbox" name="value" value="' +
            HtmlAttr(Items[j][0]) + '"' + IfThen((Arr <> nil) and (Pos('"' + Items[j][0] + '"', Value) > 0), ' checked', '') + '> ' +
            E(Items[j][1]) + '</label>';
        Editor := Editor + '</div>';
      end
      else if Kind = 'stringtemplate' then
      begin
        Editor := '';
        if Arr <> nil then
          for j := 0 to Arr.Count - 1 do
            Editor := Editor + '<input class="js-card-customfield-stringtemplate-item" type="text" name="value" value="' +
              HtmlAttr(Arr.Items[j].AsString) + '" autocomplete="off">';
        Editor := Editor + '<input class="js-card-customfield-stringtemplate-item last" type="text" name="value" value="" placeholder="' +
          HtmlAttr(Words.Text('custom-field-stringtemplate-item-placeholder', 'Press enter to add more items')) + '" autocomplete="off">';
      end
      else
        Editor := '<input type="text" name="value" value="' + HtmlAttr(Value) + '" aria-label="' + HtmlAttr(Name) + '" autocomplete="off">';
      Body := Copy_ + Editor + Close;
      Result := Result + '<form class="js-inlined-form is-hidden js-card-customfield-' + HtmlAttr(Kind) + '" method="post" action="' +
        HtmlAttr(Action) + '" up-submit up-target=".board-wrapper"><template class="js-inlined-form-body">' + Body + '</template></form>';
    end
    else if Shown <> '' then
      if Kind='stringtemplate' then
        Result:=Result+MarkdownViewer(Shown,SharedSettingOn(Db,'renderLinksAsPlainText'),SharedSettingOn(Db,'alwaysShowCodeAsText'))
      else Result := Result + '<div class="viewer">' + E(Shown) + '</div>';
    Arr.Free;
    Result := Result + '</div>';
  end;
  Result := Result + '</div></div>';
end;

// Currency choices from WeKan's custom field settings.
const FieldCurrencyCodes: array[0..9] of string =
  ('USD', 'EUR', 'JPY', 'GBP', 'AUD', 'CAD', 'CHF', 'CNY', 'HKD', 'NZD');
const FieldCurrencyNames: array[0..9] of string =
  ('US Dollar', 'Euro', 'Yen', 'Pound Sterling', 'Australian Dollar', 'Canadian Dollar',
   'Swiss Franc', 'Yuan Renminbi', 'Hong Kong Dollar', 'New Zealand Dollar');

function FieldCurrencySelect(Words: TWLTranslator; const Current: string): string;
var i: Integer;
begin
  Result := '<label>' + E(Words.Text('custom-field-currency-option', 'Currency Code')) +
    '<select class="js-field-currency">';
  if not MatchStr(Current, FieldCurrencyCodes) then
    Result := Result + '<option value="' + HtmlAttr(Current) + '" selected>' + E(Current) + '</option>';
  for i := Low(FieldCurrencyCodes) to High(FieldCurrencyCodes) do
    Result := Result + '<option value="' + FieldCurrencyCodes[i] + '"' +
      IfThen(Current = FieldCurrencyCodes[i], ' selected', '') + '>' +
      E(FieldCurrencyCodes[i] + ' - ' + FieldCurrencyNames[i]) + '</option>';
  Result := Result + '</select></label>';
end;

// cardCustomFieldsPopup: every field of the board the user may see, ticked
// when it is on this card; a click puts it on or takes it off.
function CustomFieldsPopup(Db: TWLDb; Words: TWLTranslator; const S: TWLSession; const BoardId, CardId, BoardTitle: string): string;
var R, Boards, Options: TWLRows; i: Integer; Board, Option: TWLRow; BoardAdmin, CanEdit: Boolean; Edits, Popup, OptionsHtml: string;

  function FieldFlag(const FieldName, Key, Caption, Value: string): string;
  begin
    Result := '<label><input type="checkbox" name="' + FieldName + '"' +
      IfThen(Value = '1', ' checked', '') + '> ' + E(Words.Text(Key, Caption)) + '</label>';
  end;

begin
  R := Db.Query('SELECT f.id,f.name,EXISTS(SELECT 1 FROM card_custom_field_values v WHERE v.cardId=' + QuotedStr(CardId) +
    ' AND v.customFieldId=f.id),f.showOnCard,f.automaticallyOnCard,f.alwaysOnCard,f.showLabelOnMiniCard,f.adminOnly,f.readOnly' +
    ',EXISTS(SELECT 1 FROM custom_field_card_kinds WHERE customFieldId=f.id AND kind=''story'')' +
    ',EXISTS(SELECT 1 FROM custom_field_card_kinds WHERE customFieldId=f.id AND kind=''task''),' +
    FieldCardKindExpression('f.id', QuotedStr(CardId)) + ',f.type,f.showSumAtTopOfList,COALESCE(f.currencyCode,'''')' +
    ',COALESCE(f.stringtemplateFormat,''%{value}''),COALESCE(f.stringtemplateSeparator,'' '')' +
    ' FROM custom_fields f JOIN custom_field_boards b ON b.customFieldId=f.id AND b.boardId=' +
    QuotedStr(BoardId) + ' ORDER BY f.name,f.id;');
  Edits := '';
  BoardAdmin := BoardOwnAdmin(Db, S.UserId, BoardId);
  Result := '<template class="js-pop-over-template" data-pop="card-custom-fields" data-title="' +
    HtmlAttr(Words.Text('custom-fields', 'Custom Fields')) + '"><ul class="pop-over-list">';
  for i := 0 to High(R) do
  begin
    if not ViewFieldAllowed(Db, S.UserId, BoardId, CardId, R[i][0], False) then Continue;
    CanEdit := BoardAdmin;
    if CanEdit then
    begin
      Boards := Db.Query('SELECT boardId FROM custom_field_boards WHERE customFieldId=' + QuotedStr(R[i][0]) +
        ' AND boardId<>' + QuotedStr(BoardId) + ';');
      for Board in Boards do
        if not BoardOwnAdmin(Db, S.UserId, Board[0]) then begin CanEdit := False; Break; end;
    end;
    if (R[i][11] <> '1') and not CanEdit then Continue;
    Result := Result + '<li class="item">';
    if (R[i][11] = '1') and ((R[i][8] <> '1') or BoardAdmin) then
      Result := Result + '<form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/cards/' +
        HtmlAttr(HTTPEncode(CardId)) + '/custom-fields/' + HtmlAttr(HTTPEncode(R[i][0])) + '/toggle" up-submit up-target=".board-wrapper">' +
        '<button class="name js-select-field" type="submit" title="' + HtmlAttr(Words.Text('show-field-on-card', 'Show this field on card')) +
        '"><div class="materialCheckBox' + IfThen(R[i][2] = '1', ' is-checked', '') + '"></div><span class="full-name">' +
        E(R[i][1]) + '</span></button></form>'
    else
      Result := Result + '<span class="name"><span class="materialCheckBox' + IfThen(R[i][2] = '1', ' is-checked', '') +
        '"></span><span class="full-name">' + E(R[i][1]) + '</span></span>';
    if CanEdit then
    begin
      Popup := 'edit-custom-field-' + IntToStr(i);
      Result := Result + '<button type="button" class="quiet-button js-open-edit-custom-field" data-edit-popup="' + Popup +
        '">' + E(Words.Text('editCustomFieldPopup-title', 'Edit Field')) + '</button>';
      OptionsHtml := '';
      if (R[i][12] = 'dropdown') or (R[i][12] = 'dropdownMultiSelect') then
      begin
        Options := Db.Query('SELECT id,name FROM custom_field_dropdown_items WHERE customFieldId=' +
          QuotedStr(R[i][0]) + ' ORDER BY sort,id;');
        OptionsHtml := '<fieldset class="js-field-dropdown-options"><legend>' +
          E(Words.Text('custom-field-dropdown-options', 'List Options')) + '</legend>';
        for Option in Options do
          OptionsHtml := OptionsHtml + '<input class="js-field-dropdown-option" type="text" maxlength="1000" data-option-id="' +
            HtmlAttr(Option[0]) + '" value="' + HtmlAttr(Option[1]) + '" aria-label="' +
            HtmlAttr(Words.Text('custom-field-dropdown-options', 'List Options')) + '">';
        OptionsHtml := OptionsHtml + '<input class="js-field-dropdown-option last" type="text" maxlength="1000" data-option-id=""' +
          ' placeholder="' + HtmlAttr(Words.Text('custom-field-dropdown-options-placeholder', 'Press enter to add more options')) +
          '" aria-label="' + HtmlAttr(Words.Text('custom-field-dropdown-options', 'List Options')) + '"></fieldset>';
      end;
      Edits := Edits + '<template class="js-pop-over-template" data-pop="' + Popup + '" data-title="' +
        HtmlAttr(Words.Text('editCustomFieldPopup-title', 'Edit Field')) + '"><form class="js-edit-custom-field" data-field-id="' +
        HtmlAttr(R[i][0]) + '"><label>' + E(Words.Text('name', 'Name')) +
        '<input type="text" name="name" required maxlength="200" value="' + HtmlAttr(R[i][1]) + '"></label>' +
        IfThen(R[i][12] = 'currency', FieldCurrencySelect(Words, R[i][14]), '') +
        OptionsHtml +
        IfThen(R[i][12] = 'stringtemplate',
          '<label>' + E(Words.Text('custom-field-stringtemplate-format', 'Format (use %{value} as placeholder)')) +
          '<input type="text" data-template-setting="stringtemplateFormat" maxlength="8192" value="' + HtmlAttr(R[i][15]) +
          '"></label><p class="quiet">' + E(Words.Text('custom-field-stringtemplate-context-hint',
            'Use %{card.title}, %{board.title}, %{list.title} or %{swimlane.title}. Add |urlencode to encode a variable.')) +
          '</p><label>' + E(Words.Text('custom-field-stringtemplate-separator', 'Separator')) +
          '<input type="text" data-template-setting="stringtemplateSeparator" maxlength="8192" value="' + HtmlAttr(R[i][16]) +
          '"></label>', '') +
        FieldFlag('showOnCard', 'show-field-on-card', 'Show this field on card', R[i][3]) +
        FieldFlag('automaticallyOnCard', 'automatically-field-on-card', 'Add field to new cards', R[i][4]) +
        FieldFlag('alwaysOnCard', 'always-field-on-card', 'Add field to all cards', R[i][5]) +
        FieldFlag('showLabelOnMiniCard', 'showLabel-field-on-card', 'Show field label on minicard', R[i][6]) +
        IfThen(R[i][12] = 'number', FieldFlag('showSumAtTopOfList', 'showSum-field-on-list', 'Show sum of fields at top of list', R[i][13]), '') +
        IfThen(R[i][12] = 'date', FieldFlag('showSumAtTopOfList', 'date-range-of-fields', 'Date range at top of list', R[i][13]), '') +
        '<fieldset><legend>' + E(Words.Text('custom-field-card-kinds', 'Only on these card kinds (none ticked: every card):')) +
        '</legend><label><input type="checkbox" data-card-kind="story"' + IfThen(R[i][9] = '1', ' checked', '') +
        '> ' + E(Words.Text('card-kind-story', 'Story')) +
        '</label><label><input type="checkbox" data-card-kind="task"' + IfThen(R[i][10] = '1', ' checked', '') +
        '> ' + E(Words.Text('card-kind-task', 'Task')) + '</label></fieldset>' +
        FieldFlag('adminOnly', 'admin-only-field', 'Visible only to board admins', R[i][7]) +
        FieldFlag('readOnly', 'read-only-field', 'Read-only: every member sees the value, only board admins change it', R[i][8]) +
        '<p class="warning" role="alert" hidden></p><button class="primary wide" type="submit">' +
        E(Words.Text('save', 'Save')) + '</button>' +
        '<button type="button" class="negate wide js-confirm-delete-custom-field" data-edit-popup="' + Popup +
        '" data-delete-popup="delete-custom-field-' + IntToStr(i) + '">' + E(Words.Text('delete', 'Delete')) +
        '</button></form></template>' +
        '<template class="js-pop-over-template" data-pop="delete-custom-field-' + IntToStr(i) + '" data-title="' +
        HtmlAttr(Words.Text('delete', 'Delete')) + '"><form class="js-delete-custom-field" method="post" action="/b/' +
        HtmlAttr(HTTPEncode(BoardId)) + '/cards/' + HtmlAttr(HTTPEncode(CardId)) + '/custom-fields/' +
        HtmlAttr(HTTPEncode(R[i][0])) + '/delete"><p>' + E(R[i][1]) + ' — ' + E(BoardTitle) + '</p>' +
        '<p class="warning" role="alert" hidden></p><button class="negate full" type="submit">' +
        E(Words.Text('delete', 'Delete')) + '</button></form></template>';
    end;
    Result := Result + '</li>';
  end;
  Result := Result + '</ul><div class="card-custom-fields-more">' + IfThen(Length(R) > 0, '<hr>', '') +
    '<a class="quiet-button full js-open-create-custom-field" href="#"><i class="fa fa-plus"></i><span> ' +
    E(Words.Text('createCustomField', 'Create Field')) + '</span></a></div></template>' +
    // createCustomFieldPopup: a field's name and type, shown on cards.
    '<template class="js-pop-over-template" data-pop="create-custom-field" data-title="' +
    HtmlAttr(Words.Text('createCustomFieldPopup-title', 'Create Field')) + '"><form class="create-custom-field" method="post" action="/b/' +
    HtmlAttr(HTTPEncode(BoardId)) + '/custom-fields" up-submit up-target=".board-wrapper"><input type="hidden" name="card" value="' +
    HtmlAttr(CardId) + '"><label>' + E(Words.Text('name', 'Name')) +
    '<input class="js-field-name" type="text" name="name" required maxlength="200" autocomplete="off"></label><label>' +
    E(Words.Text('type', 'Type')) + '<select class="js-field-type" name="type">' +
    '<option value="text">' + E(Words.Text('custom-field-text', 'Text')) + '</option>' +
    '<option value="number">' + E(Words.Text('custom-field-number', 'Number')) + '</option>' +
    '<option value="date">' + E(Words.Text('custom-field-date', 'Date')) + '</option>' +
    '<option value="checkbox">' + E(Words.Text('custom-field-checkbox', 'Checkbox')) + '</option>' +
    '<option value="currency">' + E(Words.Text('custom-field-currency', 'Currency')) + '</option>' +
    '<option value="dropdown">' + E(Words.Text('custom-field-dropdown', 'Dropdown List')) + '</option>' +
    '<option value="stringtemplate">' + E(Words.Text('custom-field-stringtemplate', 'String Template')) + '</option>' +
    '</select></label><div class="js-field-settings-stringtemplate" hidden><p class="quiet">' +
    E(Words.Text('custom-field-stringtemplate-context-hint','Use %{card.title}, %{board.title}, %{list.title}, or %{swimlane.title}.')) +
    '</p></div><button class="primary wide" type="submit">' + E(Words.Text('create', 'Create')) + '</button></form></template>' + Edits;
end;

// The kind of preview WeKan's attachmentViewer gives a file: a raster image
// in the overlay, as the file route serves only those inline
// (SendStoredDownload); anything else is opened, and so downloaded, in its own tab.
function AttachmentPreviewKind(const MimeType: string): string;
begin
  // An SVG is an image again: sanitized, and served under a script-free sandbox.
  if RasterAttachment(MimeType) or SupportsAttachmentThumbnail(MimeType) or (MimeType = 'image/svg+xml') then
    Result := 'image'
  else Result := 'none';
end;

function SizeText(const Bytes: string): string;
var N: Int64;
begin
  N := StrToInt64Def(Bytes, 0);
  if N >= 1048576 then Result := FormatFloat('0.0', N / 1048576) + ' MB'
  else if N >= 1024 then Result := FormatFloat('0.0', N / 1024) + ' kB'
  else Result := IntToStr(N) + ' B';
end;

// _cardsec_attachments.pug: WeKan's attachmentGallery - a "+" opening
// cardAttachmentsPopup for whoever may change the card, and each attachment
// as a tile, its thumbnail or its extension opening attachmentViewer, with
// its name, size, download and delete.
function AttachmentsSection(Db: TWLDb; Words: TWLTranslator; const BoardId, CardId: string; Writable, Admin: Boolean): string;
var R, C: TWLRows; i: Integer; Id, Name, Kind, Src, PreviewSrc, Ext, Act, Cover, Background, Count: string; ThumbnailOnly: Boolean;
begin
  C := Db.Query('SELECT COALESCE((SELECT coverId FROM cards WHERE id=' + QuotedStr(CardId) + '),''''),' +
    'COALESCE((SELECT backgroundImageURL FROM boards WHERE id=' + QuotedStr(BoardId) + '),'''');');
  Cover := ''; Background := '';
  if Length(C) = 1 then begin Cover := C[0][0]; Background := C[0][1]; end;
  R := Db.Query('SELECT id,COALESCE(name,''''),COALESCE(type,''''),COALESCE(size,0) FROM attachments WHERE boardId=' +
    QuotedStr(BoardId) + ' AND cardId=' + QuotedStr(CardId) + ' AND ' + LiveAttachmentSQL(Db) + ' ORDER BY createdAt,id;');
  Count := '';
  if (Length(R) > 0) and BoardSettingFlag(Db, BoardId, 'allowsAttachmentCountOnCard', False) then
    Count := ' <span class="card-details-item-count card-attachment-count">(' +
      IntToStr(Length(R)) + ')</span>';
  Result := '<div class="card-checklist-attachmentGallery card-attachmentGallery">' +
    '<h3 class="card-details-item-title js-toggle-card-section" data-section="attachments" role="button" tabindex="0">' +
    '<i class="fa fa-caret-down"></i><i class="fa fa-paperclip"></i> ' + E(Words.Text('attachments', 'Attachments')) + Count + '</h3>' +
    '<div class="attachment-gallery attachments js-attachments">';
  if Writable then
    Result := Result + '<a class="card-label add-label add-attachment js-add-attachment" href="#" title="' +
      HtmlAttr(Words.Text('add-attachment', 'Add Attachment')) + '" aria-label="' +
      HtmlAttr(Words.Text('add-attachment', 'Add Attachment')) + '"><i class="fa fa-plus"></i></a>';
  for i := 0 to High(R) do
  begin
    Id := R[i][0]; Name := R[i][1]; Kind := AttachmentPreviewKind(R[i][2]);
    Src := '/cdn/storage/attachments/' + HTTPEncode(Id) + '/original/' + HTTPEncode(Name);
    ThumbnailOnly := SupportsAttachmentThumbnail(R[i][2]) and not RasterAttachment(R[i][2]);
    PreviewSrc := Src;
    if ThumbnailOnly then PreviewSrc := '/cdn/storage/attachments/' + HTTPEncode(Id) + '/thumbnail';
    Ext := LowerCase(ExtractFileExt(Name));
    if Ext <> '' then Delete(Ext, 1, 1);
    Result := Result + '<div class="attachment-item js-attachment" data-attachment="' + HtmlAttr(Id) + '">' +
      '<button class="attachment-thumbnail-container open-preview" type="button" aria-label="' +
      HtmlAttr(Words.Text('preview', 'Preview') + ': ' + Name) + '" data-attachment-id="' + HtmlAttr(Id) + '" data-kind="' + Kind +
      '" data-name="' + HtmlAttr(Name) + '" data-src="' + HtmlAttr(PreviewSrc) + '">';
    if Kind = 'image' then
      Result := Result + '<img class="attachment-thumbnail" src="/cdn/storage/attachments/' + HtmlAttr(HTTPEncode(Id)) +
        IfThen(RasterAttachment(R[i][2]) or SupportsAttachmentThumbnail(R[i][2]), '/thumbnail', '') + '" alt="' + HtmlAttr(Name) + '" title="' + HtmlAttr(Name) + '" loading="lazy">'
    else
      Result := Result + '<span class="attachment-thumbnail-text">' + E(Ext) + '</span>';
    Result := Result + '</button><div class="attachment-details-container"><div class="attachment-details"><div>' +
      '<b class="attachment-name">' + E(Name) + '</b> <span class="file-size">(' + E(SizeText(R[i][3])) + ')</span></div>' +
      '<div class="attachment-actions"><a class="js-download" href="' + HtmlAttr(Src) + '?download=true" download="' +
      HtmlAttr(Name) + '" title="' + HtmlAttr(Words.Text('download', 'Download')) + '" aria-label="' +
      HtmlAttr(Words.Text('download', 'Download')) + '"><i class="fa fa-arrow-down"></i></a>';
    if Writable then
      Result := Result + '<form class="js-attachment-delete" method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/cards/' +
        HtmlAttr(HTTPEncode(CardId)) + '/attachments/' + HtmlAttr(HTTPEncode(Id)) + '/delete" up-submit up-target=".board-wrapper">' +
        '<button class="js-confirm-delete" type="submit" title="' + HtmlAttr(Words.Text('delete', 'Delete')) + '" aria-label="' +
        HtmlAttr(Words.Text('delete', 'Delete')) + '"><i class="fa fa-trash"></i></button></form>';
    if Writable then
      Result := Result + '<form class="js-attachment-rename" method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/cards/' +
        HtmlAttr(HTTPEncode(CardId)) + '/attachments/' + HtmlAttr(HTTPEncode(Id)) + '/rename" up-submit up-target=".board-wrapper">' +
        '<label>' + E(Words.Text('rename', 'Rename')) + ' <input name="name" required value="' +
        HtmlAttr(ChangeFileExt(Name, '')) + '"></label> <button type="submit">' + E(Words.Text('save', 'Save')) + '</button></form>';
    // attachmentActionsPopup: the card's cover, and the board's background
    // for a board admin.
    if Writable and (Kind = 'image') then
    begin
      Act := '/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/cards/' + HtmlAttr(HTTPEncode(CardId)) + '/attachments/' + HtmlAttr(HTTPEncode(Id));
      Result := Result + '<a class="js-open-attachment-menu" href="#" data-attachment="' + HtmlAttr(Id) + '" title="' +
        HtmlAttr(Words.Text('attachmentActionsPopup-title', 'Attachment Actions')) + '" aria-label="' +
        HtmlAttr(Words.Text('attachmentActionsPopup-title', 'Attachment Actions')) + '"><i class="fa fa-bars"></i></a>' +
        '<template class="js-pop-over-template" data-pop="attachment-actions-' + HtmlAttr(Id) + '" data-title="' +
        HtmlAttr(Words.Text('attachmentActionsPopup-title', 'Attachment Actions')) + '"><ul class="pop-over-list"><li><form method="post" action="' +
        Act + '/cover" up-submit up-target=".board-wrapper">' + IfThen(Id = Cover,
        '<button class="js-remove-cover" type="submit">' + E(Words.Text('remove-cover', 'Remove cover image from minicard')) + '</button>',
        '<button class="js-add-cover" type="submit">' + E(Words.Text('add-cover', 'Add cover image to minicard')) + '</button>') + '</form></li>';
      if Admin then
        Result := Result + '<li><form method="post" action="' + Act + '/background" up-submit up-target=".board-wrapper">' +
          IfThen('/cdn/storage/attachments/' + Id = Background,
          '<button class="js-remove-background-image" type="submit">' + E(Words.Text('remove-background-image', 'Remove background image')) + '</button>',
          '<button class="js-add-background-image" type="submit">' + E(Words.Text('add-background-image', 'Add background image')) + '</button>') +
          '</form></li>';
      Result := Result + '</ul></template>';
    end;
    Result := Result + '</div></div></div></div>';
  end;
  Result := Result + '</div></div>';
end;

// board.pug's cardAttachmentsPopup (a file from the computer) and
// attachmentViewer, hidden until a tile is opened.
function AttachmentsPopups(Words: TWLTranslator; const BoardId, CardId: string; Writable: Boolean): string;
begin
  Result := '';
  if Writable then
    Result := '<template class="js-pop-over-template" data-pop="card-attachments" data-title="' +
      HtmlAttr(Words.Text('cardAttachmentsPopup-title', 'Attach From…')) + '"><form class="js-attachment-upload" method="post" action="/b/' +
      HtmlAttr(HTTPEncode(BoardId)) + '/cards/' + HtmlAttr(HTTPEncode(CardId)) + '/attachments" enctype="multipart/form-data" ' +
      'up-submit up-target=".board-wrapper"><ul class="pop-over-list"><li><input class="js-attach-file hide" type="file" name="file" aria-label="' +
      HtmlAttr(Words.Text('add-attachment', 'Add Attachment')) + '" required><a class="js-computer-upload" href="#">' +
      E(Words.Text('computer', 'Computer')) + '</a></li></ul></form></template>';
  Result := Result + '<div class="hidden" id="viewer-overlay" role="dialog" aria-modal="true" aria-labelledby="attachment-name">' +
    '<div id="viewer-top-bar"><span id="attachment-name"></span><button id="viewer-close" type="button" aria-label="' +
    HtmlAttr(Words.Text('close', 'Close')) + '"><i class="fa fa-times-thin"></i></button></div><div id="viewer-container">' +
    '<div id="viewer-content"><img class="hidden" id="image-viewer" alt="' + HtmlAttr(Words.Text('preview', 'Preview')) + '">' +
    '<video class="hidden" id="video-viewer" controls></video><audio class="hidden" id="audio-viewer" controls></audio>' +
    '<object class="hidden" id="pdf-viewer" type="application/pdf"><span class="pdf-preview-error">' +
    E(Words.Text('preview-pdf-not-supported', 'Your device does not support previewing PDF. Try downloading instead.')) +
    '</span></object><object class="hidden" id="txt-viewer" type="text/plain"></object><div class="hidden" id="office-viewer"></div>' +
    '</div></div></div>';
end;

function BoardTitleOf(Db: TWLDb; const BoardId: string): string;
var R: TWLRows;
begin
  R := Db.Query('SELECT title FROM boards WHERE id=' + QuotedStr(BoardId) + ';');
  if Length(R) = 1 then Result := R[0][0] else Result := '';
end;

// The lists of the card's swimlane on its board (every swimlane's, and that
// one's), for the list picker and the move and copy pop-overs, numbered as
// WeKan's selects number them.
function BoardPlaces(Db: TWLDb; const BoardId, LaneId: string; out Lanes, Lists: TWLRows): Boolean;
begin
  Lanes := Db.Query('SELECT id,title FROM swimlanes WHERE boardId=' + QuotedStr(BoardId) + ' AND archived=0 ORDER BY sort,id;');
  Lists := Db.Query('SELECT id,title FROM lists WHERE boardId=' + QuotedStr(BoardId) + ' AND archived=0 AND deletedAt IS NULL' +
    IfThen(LaneId <> '', ' AND (COALESCE(swimlaneId,'''')='''' OR swimlaneId=' + QuotedStr(LaneId) + ')', '') + ' ORDER BY sort,id;');
  Result := True;
end;

function PlaceOptions(const Rows: TWLRows; const Selected: string): string;
var i: Integer;
begin
  Result := '';
  for i := 0 to High(Rows) do
    Result := Result + '<option value="' + HtmlAttr(Rows[i][0]) + '"' + IfThen(Rows[i][0] = Selected, ' selected', '') + '>' +
      IntToStr(i + 1) + '. ' + E(Rows[i][1]) + '</option>';
end;

// _cardsec_card.pug: the card's list, and the picker of another of its board.
function ListPickerSection(Db: TWLDb; Words: TWLTranslator; const BoardId, CardId, LaneId, ListId: string; Writable: Boolean): string;
var Lanes, Lists: TWLRows; i: Integer; Current: string;
begin
  BoardPlaces(Db, BoardId, LaneId, Lanes, Lists);
  Current := '';
  for i := 0 to High(Lists) do if Lists[i][0] = ListId then Current := Lists[i][1];
  Result := '<div class="card-details-item card-details-item-list"><h3 class="card-details-item-title">' +
    E(Words.Text('list', 'List')) + '</h3>';
  if not Writable then Exit(Result + '<span>' + E(Current) + '</span></div>');
  // The list's name as WeKan's viewer draws it, under Admin Panel's text display.
  Result := Result + '<details class="card-details-list-picker"><summary>' +
    MarkdownViewer(Current, SharedSettingOn(Db, 'renderLinksAsPlainText'), SharedSettingOn(Db, 'alwaysShowCodeAsText')) + '</summary>' +
    '<div class="card-details-list-options" role="listbox" aria-label="' + HtmlAttr(Words.Text('list', 'List')) + '">';
  for i := 0 to High(Lists) do
    Result := Result + '<form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/cards/' + HtmlAttr(HTTPEncode(CardId)) +
      '/move-to" up-submit up-target=".board-wrapper"><input type="hidden" name="boardId" value="' + HtmlAttr(BoardId) +
      '"><input type="hidden" name="swimlaneId" value="' + HtmlAttr(LaneId) + '"><input type="hidden" name="listId" value="' +
      HtmlAttr(Lists[i][0]) + '"><button class="js-select-card-details-list-option" type="submit" role="option" data-list-id="' +
      HtmlAttr(Lists[i][0]) + '" aria-selected="' + IfThen(Lists[i][0] = ListId, 'true', 'false') + '">' + E(Lists[i][1]) +
      '</button></form>';
  Result := Result + '</div></details></div>';
end;

// board.pug's cardDetailsActionsPopup - copy link, move, copy, archive - and
// the moveCardPopup, copyCardPopup and cardArchivePopup it opens.
function CardMenuPopups(Db: TWLDb; Words: TWLTranslator; const S: TWLSession; const BoardId, Slug, CardId, Title,
  LaneId, ListId: string; CanExport: Boolean): string;
var Lanes, Lists, Boards, Preference, KindRows: TWLRows; Base, BoardOptions, CopyBoards, PrefBoard, PrefCard, PrefItem, KindTitle, CurrentKind, KindItem, KindPopup: string; i: Integer;
  function Target(const Kind, Action, Extra, ButtonText: string; const Choices: string): string;
  begin
    Result := '<template class="js-pop-over-template" data-pop="' + Kind + '" data-title="' + HtmlAttr(ButtonText) + '">' +
      '<form class="js-card-target" method="post" action="' + HtmlAttr(Base + Action) + '" up-submit up-target=".board-wrapper">' + Extra +
      '<label>' + E(Words.Text('boards', 'Boards')) + '</label><select class="js-select-boards" name="boardId">' + Choices + '</select>' +
      '<label>' + E(Words.Text('swimlane', 'Swimlane')) + '</label><select class="js-select-swimlanes" name="swimlaneId">' +
      PlaceOptions(Lanes, LaneId) + '</select><label>' + E(Words.Text('list', 'List')) + '</label><select class="js-select-lists" name="listId">' +
      PlaceOptions(Lists, ListId) + '</select><button class="primary confirm js-done" type="submit">' + E(Words.Text('done', 'Done')) +
      '</button></form></template>';
  end;
  function KindOption(const Value, Key, Caption: string): string;
  begin
    Result := '<option value="' + Value + '"' + IfThen(Value = CurrentKind, ' selected', '') + '>' +
      E(Words.Text(Key, Caption)) + '</option>';
  end;

begin
  BoardPlaces(Db, BoardId, '', Lanes, Lists);
  Base := '/b/' + HTTPEncode(BoardId) + '/cards/' + HTTPEncode(CardId);
  BoardOptions := '<option value="' + HtmlAttr(BoardId) + '" selected>' + E(BoardTitleOf(Db, BoardId)) + '</option>';
  // A copy may go to any board the user may change, this one first.
  CopyBoards := BoardOptions;
  Boards := Db.Query('SELECT b.id,b.title FROM boards b JOIN board_members m ON m.boardId=b.id AND m.userId=' + QuotedStr(S.UserId) +
    ' AND m.isActive=1 WHERE b.archived=0 AND b.id<>' + QuotedStr(BoardId) + ' AND COALESCE(b.type,''board'')=''board'' ORDER BY b.title,b.id;');
  for i := 0 to High(Boards) do
    if BoardCanWrite(Db, S.UserId, Boards[i][0]) then
      CopyBoards := CopyBoards + '<option value="' + HtmlAttr(Boards[i][0]) + '">' + E(Boards[i][1]) + '</option>';
  PrefItem := '';
  if ViewCardSource(Db, BoardId, CardId, PrefBoard, PrefCard) and BoardCanWrite(Db, S.UserId, PrefBoard) then
  begin
    Preference := Db.Query('SELECT COALESCE(showListOnMinicard,0) FROM cards WHERE id=' + QuotedStr(PrefCard) +
      ' AND boardId=' + QuotedStr(PrefBoard) + ' AND COALESCE(type,''cardType-card'')=''cardType-card'' AND deletedAt IS NULL;');
    if Length(Preference) = 1 then
      PrefItem := '<li><button class="js-toggle-show-list-on-minicard" type="button" role="checkbox" aria-checked="' +
        IfThen(Preference[0][0] = '1', 'true', 'false') + '" data-card="' + HtmlAttr(PrefCard) +
        '"><i class="fa ' + IfThen(Preference[0][0] = '1', 'fa-check-square-o', 'fa-square-o') +
        '" aria-hidden="true"></i> ' + E(Words.Text('show-list-on-minicard', 'Show List on Minicard')) + '</button></li>';
  end;
  KindItem := ''; KindPopup := '';
  KindRows := Db.Query('SELECT COALESCE(json_extract(extra_json,''$.cardKind''),'''') FROM cards WHERE id=' +
    QuotedStr(CardId) + ' AND boardId=' + QuotedStr(BoardId) +
    ' AND archived=0 AND deletedAt IS NULL AND COALESCE(type,''cardType-card'')=''cardType-card'';');
  if Length(KindRows) = 1 then
  begin
    CurrentKind := KindRows[0][0];
    if (CurrentKind <> 'story') and (CurrentKind <> 'task') then CurrentKind := '';
    KindTitle := Words.Text('cardKindPopup-title', 'Card Kind');
    KindItem := '<li><button class="js-open-card-kind" type="button">' + E(KindTitle) + '</button></li>';
    KindPopup := '<template class="js-pop-over-template" data-pop="card-kind" data-title="' + HtmlAttr(KindTitle) +
      '"><form class="js-card-kind-form" method="post" action="' + HtmlAttr(Base + '/kind') +
      '"><label>' + E(KindTitle) + '<select name="kind">' +
      KindOption('story', 'card-kind-story', 'Story') + KindOption('task', 'card-kind-task', 'Task') +
      KindOption('', 'card-kind-none', 'Ordinary Card') + '</select></label>' +
      '<button class="primary wide" type="submit">' + E(Words.Text('save', 'Save')) + '</button></form></template>';
  end;
  Result := '<template class="js-pop-over-template" data-pop="card-actions" data-title="' +
    HtmlAttr(Words.Text('cardDetailsActionsPopup-title', 'Card Actions')) + '"><ul class="pop-over-list">' +
    '<li><a class="js-copy-card-link" href="#" data-path="' + HtmlAttr(CardRoute(BoardId, Slug, CardId)) + '"><i class="fa fa-link"></i> ' +
    E(Words.Text('copy-card-link-to-clipboard', 'Copy card link to clipboard')) + '</a></li>' +
    PrefItem + KindItem + '<li><a class="js-move-card" href="#"><i class="fa fa-arrow-right"></i> ' + E(Words.Text('moveCardPopup-title', 'Move Card')) + '</a></li>' +
    '<li><a class="js-copy-card" href="#"><i class="fa fa-copy"></i> ' + E(Words.Text('copyCardPopup-title', 'Copy Card')) + '</a></li>' +
    IfThen(CanExport, '<li><a class="js-open-card-export js-export-card" href="#"><i class="fa fa-download"></i> ' +
      E(Words.Text('export-card', 'Export card')) + '</a></li>', '') +
    IfThen(S.UserId<>'', '<li><a class="js-open-card-history" href="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
      '/history?card=' + HtmlAttr(HTTPEncode(CardId)) + '" data-close="' + HtmlAttr(Words.Text('close', 'Close')) + '"><i class="fa fa-history"></i> ' +
      E(Words.Text('history', 'History')) + '</a></li>', '') +
    '<li><a class="js-archive" href="#"><i class="fa fa-archive"></i> ' + E(Words.Text('archive', 'Archive')) + '</a></li></ul></template>' +
    KindPopup + Target('move-card', '/move-to', '<label for="move-card-reason">' + E(Words.Text('move-reason', 'Move reason')) +
      '</label><input id="move-card-reason" name="reason" maxlength="1000">', Words.Text('moveCardPopup-title', 'Move Card'), CopyBoards) +
    Target('copy-card', '/copy-to', '<label for="copy-card-title">' + E(Words.Text('title', 'Title')) +
      '</label><textarea id="copy-card-title" name="title" rows="2">' + E(Title) + '</textarea>',
      Words.Text('copyCardPopup-title', 'Copy Card'), CopyBoards) +
    '<template class="js-pop-over-template" data-pop="card-archive" data-title="' + HtmlAttr(Words.Text('archive', 'Archive')) + '">' +
    '<form method="post" action="' + HtmlAttr(Base + '/archive') + '" up-submit up-target=".board-wrapper" up-history="true"><p>' +
    E(Words.Text('card-archive-pop', 'The card will not be visible in this list after archiving it.')) + '</p><p>' +
    E(Words.Text('card-archive-suggest-cancel', 'You can later restore card from Archive.')) +
    '</p><button class="js-confirm negate full" type="submit">' + E(Words.Text('archive', 'Archive')) + '</button></form></template>';
end;

// GET /b/:id/places (weddy.js, another board chosen in the move or copy
// pop-over): that board's swimlanes and lists, for a user who may change it.
function PlacesJson(Db: TWLDb; const UserId, BoardId: string; IncludeCards: Boolean; out Json: string): Boolean;
var Lanes, Lists, Cards: TWLRows; i: Integer; Part: string;
begin
  Result := (UserId <> '') and (BoardId <> '') and (Pos(#0, BoardId) = 0) and BoardCanWrite(Db, UserId, BoardId);
  if not Result then Exit;
  BoardPlaces(Db, BoardId, '', Lanes, Lists);
  Json := '{"swimlanes":[';
  for i := 0 to High(Lanes) do
    Json := Json + IfThen(i > 0, ',', '') + '{"_id":"' + StringToJSONString(Lanes[i][0]) + '","n":' + IntToStr(i + 1) +
      ',"title":"' + StringToJSONString(Lanes[i][1]) + '"}';
  Part := '';
  for i := 0 to High(Lists) do
    Part := Part + IfThen(i > 0, ',', '') + '{"_id":"' + StringToJSONString(Lists[i][0]) + '","n":' + IntToStr(i + 1) +
      ',"title":"' + StringToJSONString(Lists[i][1]) + '"}';
  Json := Json + '],"lists":[' + Part + ']';
  if IncludeCards then
  begin
    Cards := Db.Query('SELECT id,title,listId,swimlaneId FROM cards WHERE boardId=' + QuotedStr(BoardId) +
      ' AND archived=0 AND deletedAt IS NULL ORDER BY sort,id;');
    Json := Json + ',"cards":[';
    for i := 0 to High(Cards) do
      Json := Json + IfThen(i > 0, ',', '') + '{"_id":"' + StringToJSONString(Cards[i][0]) +
        '","title":"' + StringToJSONString(Cards[i][1]) + '","listId":"' + StringToJSONString(Cards[i][2]) +
        '","swimlaneId":"' + StringToJSONString(Cards[i][3]) + '"}';
    Json := Json + ']';
  end;
  Json := Json + '}';
end;

// header.jade's quick access on a board: its title, which opens the rename
// pop-over (boardChangeTitlePopup) for a board admin.
function BoardQuickAccess(Db: TWLDb; Words: TWLTranslator; const S: TWLSession; const BoardId, Title: string): string;
begin
  if not BoardCanAdmin(Db, S.UserId, BoardId) then
    Exit(QuickAccessBar(Words, '<span class="header-page-title" role="heading" aria-level="1" title="' +
      HtmlAttr(Title) + '">' + E(Title) + '</span>', MobileModeChoice(Db, S.UserId)));
  Result := QuickAccessBar(Words, '<span class="header-page-title js-edit-board-title is-editable" ' +
    'role="heading" aria-level="1" title="' + HtmlAttr(Title) + '">' + E(Title) + '</span>' +
    '<template class="js-pop-over-template" data-pop="board-title" data-title="' + HtmlAttr(Words.Text('rename', 'Rename')) + '">' +
    '<form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/title"><label>' + E(Words.Text('title', 'Title')) +
    '<textarea class="js-board-name" name="title" rows="2" dir="auto" required>' + E(Title) + '</textarea></label>' +
    '<input class="primary wide" type="submit" value="' + HtmlAttr(Words.Text('rename', 'Rename')) + '"></form></template>',
    MobileModeChoice(Db, S.UserId));
end;

// The board's star (boardStarButton), the user's own (profile.starredBoards).
function BoardStarButton(Db: TWLDb; Words: TWLTranslator; const S: TWLSession; const BoardId: string): string;
var R: TWLRows; Starred: Boolean;
begin
  Result := '';
  if S.UserId = '' then Exit;
  R := Db.Query('SELECT EXISTS(SELECT 1 FROM json_each(COALESCE(json_extract(CASE WHEN json_valid(profile_json) THEN profile_json ' +
    'ELSE ''{}'' END,''$.starredBoards''),''[]'')) WHERE value=' + QuotedStr(BoardId) + ') FROM users WHERE id=' + QuotedStr(S.UserId) + ';');
  Starred := (Length(R) = 1) and (R[0][0] = '1');
  Result := '<a class="board-header-btn js-star-board' + IfThen(Starred, ' is-active', '') + '" href="#" title="' +
    HtmlAttr(IfThen(Starred, Words.Text('click-to-unstar', 'Click to unstar this board.'), Words.Text('click-to-star', 'Click to star this board.'))) +
    '" data-star="' + HtmlAttr(Words.Text('click-to-star', 'Click to star this board.')) + '" data-unstar="' +
    HtmlAttr(Words.Text('click-to-unstar', 'Click to unstar this board.')) + '"><i class="fa ' + IfThen(Starred, 'fa-star', 'fa-star-o') + '"></i></a>';
end;

// The board's watch level (boardHeader.jade's js-watch-board) and
// boardChangeWatchPopup's three levels, the user's own.
function BoardWatchButton(Db: TWLDb; Words: TWLTranslator; const S: TWLSession; const BoardId: string): string;
const Levels: array[0..2] of string = ('watching', 'tracking', 'muted');
var Level: string; i: Integer;
begin
  Result := '';
  if S.UserId = '' then Exit;
  Level := BoardWatchLevel(Db, S.UserId, BoardId);
  Result := '<a class="board-header-btn js-watch-board" href="#" title="' + HtmlAttr(Words.Text(Level, Level)) +
    '"><span class="board-header-btn-label">' + E(Words.Text(Level, Level)) + '</span></a>' +
    '<template class="js-pop-over-template" data-pop="watch" data-title="' +
    HtmlAttr(Words.Text('boardChangeWatchPopup-title', 'Change Watch')) + '"><div class="header"><span class="header-title">' +
    E(Words.Text('boardChangeWatchPopup-title', 'Change Watch')) + '</span><a class="close-btn js-close-pop-over" href="#" aria-label="' +
    HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div><div class="content"><ul class="pop-over-list described-list">';
  for i := 0 to High(Levels) do
    Result := Result + '<li><a class="js-select-watch" href="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/watch?level=' + Levels[i] +
      '" up-method="post" up-target=".board-wrapper" data-level="' + Levels[i] + '">' + E(Words.Text(Levels[i], Levels[i])) +
      IfThen(Level = Levels[i], ' &#10003;', '') + '</a><span class="sub-name">' +
      E(Words.Text(Levels[i] + '-info', '')) + '</span></li>';
  Result := Result + '</ul></div></template>';
end;

// The card's watch (cardDetails.jade's js-toggle-watch-card), as Weddy
// places it: under the card's header.
function CardWatchLink(Db: TWLDb; Words: TWLTranslator; const S: TWLSession; const BoardId, CardId: string): string;
var Watching: Boolean;
begin
  Result := '';
  if S.UserId = '' then Exit;
  Watching := CardWatching(Db, S.UserId, CardId);
  Result := '<a class="js-toggle-watch-card' + IfThen(Watching, ' is-checked', '') + '" href="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
    '/cards/' + HtmlAttr(HTTPEncode(CardId)) + '/watch" up-method="post" up-target=".board-wrapper">' +
    IfThen(Watching, E(Words.Text('watching', 'Watching')) + ' &#10003;', E(Words.Text('watch', 'Watch'))) + '</a>';
end;

// The Filter sidebar's card text and label filters (WeKan's
// client/lib/filter.js; board_filter.go in Weddy), kept in the board's URL
// by weddy.js and applied here, by the board drawn with only the cards they
// match. A display filter of a board the viewer already reads, never an
// access check:
//   ?text=      the card text (#3361): title, description, comments,
//               checklist and item titles, case-insensitive
//   ?labels=    labels a card must carry, comma separated; __none__ is no label
//   ?xlabels=   labels a card must not carry (#2886: exclusion wins)
//   ?labelMode=and   every chosen label instead of any (#2044)
const
  MAX_FILTER_TEXT = 512; // sidebarFilters.jade's maxlength
  NO_LABEL = '__none__';
type
  TBoardFilter = record
    Text: string;
    Labels, Excluded: TStringArray;
    NoLabel, AndMode: Boolean;
    // The Advanced Filter: as typed, the one applied (typed, else the last
    // that parsed), and the cards it shows.
    Advanced, Applied: string;
    HasAdvanced: Boolean;
    AdvancedIds: TStringArray;
  end;

function HasString(const Items: TStringArray; const Value: string): Boolean;
var i: Integer;
begin
  Result := False;
  for i := 0 to High(Items) do if Items[i] = Value then Exit(True);
end;

// The board's own label ids named in Raw, each once; NoLabel says whether
// __none__ was among them.
function FilterLabelIds(const Known: TWLRows; const Raw: string; out NoLabel: Boolean): TStringArray;
var Parts: TStringArray; i, j: Integer;
begin
  Result := nil; NoLabel := False;
  if Raw = '' then Exit;
  Parts := Raw.Split([',']);
  for i := 0 to High(Parts) do
  begin
    if Parts[i] = NO_LABEL then begin NoLabel := True; Continue; end;
    for j := 0 to High(Known) do
      if (Known[j][0] = Parts[i]) and not HasString(Result, Known[j][0]) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Known[j][0];
      end;
  end;
end;

// The board's cards an Advanced Filter shows (src/wladvf.pas, with the
// board's custom fields by name and a dropdown's options by name, as WeKan's
// buildAdvancedFilterResolversFromCustomFields); False for one that does not
// parse.
function AdvancedFilterCards(Db: TWLDb; const BoardId, Filter: string; out Ids: TStringArray): Boolean;
var R, V: TWLRows; Fields: array of TAdvField; Cards: array of TAdvCard; i, j, n: Integer; Node: TAdvNode;
begin
  Ids := nil;
  R := Db.Query('SELECT f.id,f.name,f.type,COALESCE((SELECT group_concat(d.name || ''='' || d.id, char(10)) FROM ' +
    '(SELECT name,id FROM custom_field_dropdown_items WHERE customFieldId=f.id ORDER BY sort,id) d),'''') FROM custom_fields f ' +
    // No rowid: in a shared store these are views.
    'JOIN custom_field_boards b ON b.customFieldId=f.id WHERE b.boardId=' + QuotedStr(BoardId) + ';');
  Fields := nil;
  for i := 0 to High(R) do
  begin
    // A name the board has twice is the first field of that name.
    n := -1;
    for j := 0 to High(Fields) do if Fields[j].Name = R[i][1] then n := j;
    if n >= 0 then Continue;
    n := Length(Fields); SetLength(Fields, n + 1);
    Fields[n].Id := R[i][0]; Fields[n].Name := R[i][1]; Fields[n].Kind := R[i][2];
    if R[i][3] <> '' then Fields[n].Options := R[i][3].Split([#10]) else Fields[n].Options := nil;
  end;
  Node := ParseAdvancedFilter(Filter, Fields);
  if Node = nil then Exit(False);
  try
    R := Db.Query('SELECT id,COALESCE(createdAt,''''),COALESCE(receivedAt,''''),COALESCE(startAt,''''),COALESCE(dueAt,''''),' +
      'COALESCE(endAt,''''),COALESCE(CASE WHEN json_valid(extra_json) THEN json_extract(extra_json,''$.listEnteredAt'') END,'''') ' +
      'FROM cards WHERE boardId=' + QuotedStr(BoardId) + ' AND deletedAt IS NULL;');
    V := Db.Query('SELECT v.cardId,v.customFieldId,COALESCE(CAST(v.value AS TEXT),''''),v.value IS NULL FROM card_custom_field_values v ' +
      'JOIN cards c ON c.id=v.cardId WHERE c.boardId=' + QuotedStr(BoardId) + ' AND c.deletedAt IS NULL ORDER BY v.cardId;');
    SetLength(Cards, 1);
    for i := 0 to High(R) do
    begin
      Cards[0] := Default(TAdvCard);
      for j := 0 to 5 do Cards[0].Dates[j] := R[i][j + 1];
      for j := 0 to High(V) do
        if V[j][0] = R[i][0] then
        begin
          n := Length(Cards[0].Values); SetLength(Cards[0].Values, n + 1);
          Cards[0].Values[n].FieldId := V[j][1]; Cards[0].Values[n].Value := V[j][2]; Cards[0].Values[n].IsNull := V[j][3] = '1';
        end;
      if AdvancedFilterMatches(Node, Cards[0]) then
      begin
        SetLength(Ids, Length(Ids) + 1);
        Ids[High(Ids)] := R[i][0];
      end;
    end;
  finally
    Node.Free;
  end;
  Result := True;
end;

function ParseBoardFilter(Db: TWLDb; const BoardId: string; Query: TStrings): TBoardFilter;
var Known: TWLRows; Unused: Boolean; Wide: UnicodeString; Candidate: string; k: Integer;
begin
  Result := Default(TBoardFilter);
  if Query = nil then Exit;
  Result.Text := Trim(Query.Values['text']);
  Wide := UTF8Decode(Result.Text);
  if Length(Wide) > MAX_FILTER_TEXT then Result.Text := UTF8Encode(Copy(Wide, 1, MAX_FILTER_TEXT));
  if Pos(#0, Result.Text) > 0 then Result.Text := '';
  Result.AndMode := Query.Values['labelMode'] = 'and';
  Known := Db.Query('SELECT id FROM board_labels WHERE boardId=' + QuotedStr(BoardId) + ';');
  Result.Labels := FilterLabelIds(Known, Query.Values['labels'], Result.NoLabel);
  Result.Excluded := FilterLabelIds(Known, Query.Values['xlabels'], Unused);
  // The Advanced Filter typed when it parses, else the last that did
  // (?last=), as WeKan's sidebar keeps its last selector.
  Result.Advanced := Copy(Trim(Query.Values['advanced']), 1, 2000);
  if Pos(#0, Result.Advanced) > 0 then Result.Advanced := '';
  for k := 0 to 1 do
  begin
    if k = 0 then Candidate := Result.Advanced else Candidate := Copy(Trim(Query.Values['last']), 1, 2000);
    if (Candidate = '') or (Pos(#0, Candidate) > 0) then Continue;
    if AdvancedFilterCards(Db, BoardId, Candidate, Result.AdvancedIds) then
    begin
      Result.Applied := Candidate; Result.HasAdvanced := True;
      Break;
    end;
  end;
end;

function FilterActive(const F: TBoardFilter): Boolean;
begin
  Result := (F.Text <> '') or (Length(F.Labels) > 0) or F.NoLabel or (Length(F.Excluded) > 0) or F.HasAdvanced;
end;

function SqlList(const Items: TStringArray): string;
var i: Integer;
begin
  Result := '';
  for i := 0 to High(Items) do
  begin
    if Result <> '' then Result := Result + ',';
    Result := Result + QuotedStr(Items[i]);
  end;
end;

function SearchColumnContains(const Column, Text: string): string;
begin
  Result := 'instr(lower(COALESCE(' + Column + ','''')),lower(' + QuotedStr(Text) + '))>0';
end;

function ChecklistTextMatchSql(const Text: string): string;
begin
  Result := '(EXISTS(SELECT 1 FROM checklists l WHERE l.cardId=c.id AND (l.boardId IS NULL OR l.boardId=c.boardId) AND ' +
    SearchColumnContains('l.title', Text) + ') OR EXISTS(SELECT 1 FROM checklist_items i JOIN checklists l ON l.id=i.checklistId ' +
    'AND l.cardId=c.id WHERE i.cardId=c.id AND (l.boardId IS NULL OR l.boardId=c.boardId) AND ' +
    SearchColumnContains('i.title', Text) + '))';
end;

function BoardTextMatchSql(const Text: string): string;
begin
  Result := '(' + SearchColumnContains('c.title', Text) + ' OR ' + SearchColumnContains('c.description', Text) +
    ' OR EXISTS(SELECT 1 FROM card_comments m WHERE m.cardId=c.id AND (m.boardId IS NULL OR m.boardId=c.boardId) AND ' +
    SearchColumnContains('m.text', Text) + ') OR ' + ChecklistTextMatchSql(Text) + ')';
end;

// ' AND ...' on cards c: the cards the filter matches; '' for no filter.
function BoardFilterSql(Db: TWLDb; const F: TBoardFilter): string;
var Alts, Has: string;
begin
  Result := '';
  Alts := '';
  if Length(F.Labels) > 0 then
  begin
    Has := 'SELECT count(DISTINCT labelId) FROM card_labels WHERE cardId=c.id AND labelId IN (' + SqlList(F.Labels) + ')';
    if F.AndMode then Alts := '(' + Has + ')=' + IntToStr(Length(F.Labels))
    else Alts := '(' + Has + ')>0';
  end;
  if F.NoLabel then
  begin
    if Alts <> '' then Alts := Alts + ' OR ';
    Alts := Alts + 'NOT EXISTS(SELECT 1 FROM card_labels WHERE cardId=c.id)';
  end;
  if Alts <> '' then Result := Result + ' AND (' + Alts + ')';
  if Length(F.Excluded) > 0 then
    Result := Result + ' AND NOT EXISTS(SELECT 1 FROM card_labels WHERE cardId=c.id AND labelId IN (' + SqlList(F.Excluded) + '))';
  if F.HasAdvanced then
  begin
    if Length(F.AdvancedIds) = 0 then Result := Result + ' AND 0'
    else Result := Result + ' AND c.id IN (' + SqlList(F.AdvancedIds) + ')';
  end;
  if F.Text <> '' then Result := Result + ' AND (' + BoardTextMatchSql(F.Text) + IndexedAttachmentMatchSql(Db, F.Text) + ')';
end;

// boardHeader.jade's Filter button - on, with its reset, while a filter is -
// and filterSidebar's card text and label filters.
function FilterButton(Words: TWLTranslator; const F: TBoardFilter): string;
begin
  if FilterActive(F) then
    Result := '<a class="board-header-btn js-open-filter-view js-filter-active" href="#" title="' +
      HtmlAttr(Words.Text('filter-on-desc', 'You are filtering cards on this board. Click here to edit filter.')) +
      '"><i class="fa fa-filter"></i><span class="board-header-btn-label">' +
      E(Words.Text('filter-on-desc', 'You are filtering cards on this board. Click here to edit filter.')) + '</span></a>' +
      '<a class="board-header-btn-close js-filter-reset" href="#" title="' + HtmlAttr(Words.Text('filter-clear', 'Clear filter')) +
      '">&#10005;</a>'
  else
    Result := '<a class="board-header-btn js-open-filter-view" href="#" title="' + HtmlAttr(Words.Text('filter', 'Filter')) +
      '"><i class="fa fa-filter"></i><span class="board-header-btn-label">' + E(Words.Text('filter', 'Filter')) + '</span></a>';
end;

function FilterSidebar(Db: TWLDb; Words: TWLTranslator; const BoardId: string; const F: TBoardFilter): string;
var R: TWLRows; i: Integer; Chosen, Excluded: Boolean;
begin
  Result := '<div class="filter-sidebar js-filter-view is-hidden" data-applied="' + E(F.Applied) + '"><h3><i class="fa fa-list"></i> ' +
    E(Words.Text('filter-card-text-label', 'Filter by card text')) + '</h3>' +
    '<input class="js-field-card-filter" type="text" maxlength="' + IntToStr(MAX_FILTER_TEXT) + '" value="' + HtmlAttr(F.Text) +
    '" aria-label="' + HtmlAttr(Words.Text('filter-card-text-label', 'Filter by card text')) + '"><hr>' +
    '<h3><i class="fa fa-tag"></i> ' + E(Words.Text('filter-labels-label', 'Filter by labels')) + '</h3>' +
    '<select class="js-label-filter-mode" aria-label="' + HtmlAttr(Words.Text('filter-labels-label', 'Filter by labels')) + '">' +
    IfThen(F.AndMode, '<option value="or">OR</option><option value="and" selected>AND</option>',
      '<option value="or" selected>OR</option><option value="and">AND</option>') + '</select>' +
    '<ul class="sidebar-list js-label-filters"><li' + IfThen(F.NoLabel, ' class="active"', '') + '>' +
    '<label class="name filter-native-choice js-toggle-label-filter" data-filter-id="' + NO_LABEL + '" data-state="' +
    IfThen(F.NoLabel, 'in', '') + '"><input type="checkbox"' + IfThen(F.NoLabel, ' checked', '') +
    '><span class="sidebar-list-item-description">' + E(Words.Text('filter-no-label', 'No label')) + '</span></label></li>';
  R := Db.Query('SELECT id,COALESCE(name,''''),color FROM board_labels WHERE boardId=' + QuotedStr(BoardId) + ';');
  for i := 0 to High(R) do
  begin
    Chosen := HasString(F.Labels, R[i][0]);
    Excluded := HasString(F.Excluded, R[i][0]);
    Result := Result + '<li class="' + IfThen(Chosen, 'active', '') + IfThen(Excluded, ' excluded', '') + '">' +
      '<label class="name filter-native-choice js-toggle-label-filter" data-filter-id="' + HtmlAttr(R[i][0]) + '" data-state="' +
      IfThen(Chosen, 'in', IfThen(Excluded, 'out', '')) + '"><input type="checkbox"' +
      IfThen(Chosen, ' checked', IfThen(Excluded, ' data-indeterminate="true"', '')) +
      '><span class="card-label square card-label-' + HtmlAttr(R[i][2]) + '"></span><span class="sidebar-list-item-description">' +
      E(R[i][1]) + '</span></label></li>';
  end;
  // filterSidebar's Advanced Filter, with WeKan's help and the card dates hint.
  Result := Result + '</ul><hr><h3>' + E(Words.Text('advanced-filter-label', 'Advanced Filter')) + '</h3>' +
    '<input class="js-field-advanced-filter" type="text" value="' + E(F.Advanced) + '" aria-label="' +
    E(Words.Text('advanced-filter-label', 'Advanced Filter')) + '"><span>' + E(Words.Text('advanced-filter-description', '')) +
    '</span><p class="quiet">' + E(Words.Text('advanced-filter-card-dates-hint', '')) + '</p></div>';
end;

// WeKan's Sort Cards (cardsSortPopup; board_sort.go in Weddy): a display
// order of each list's cards, kept in the board's URL (?sort=) by weddy.js.
// No card's sort changes, and ties keep the manual order.
const
  CARD_SORTS: array[0..5] of string = ('due', 'title', 'created-desc', 'created-asc', 'votes', 'label-order');
  CARD_SORT_ICONS: array[0..5] of string = ('fa-calendar', 'fa-sort-alpha-asc', 'fa-arrow-down', 'fa-arrow-up',
    'fa-thumbs-o-up', 'fa-tags');
  CARD_SORT_LABELS: array[0..5] of string = ('due-date', 'title-alphabetically', 'created-at-newest-first',
    'created-at-oldest-first', 'sort-by-votes', 'sort-by-label-order');
  CARD_SORT_FALLBACKS: array[0..5] of string = ('Due Date', 'Title (Alphabetically)', 'Created At (Newest First)',
    'Created At (Oldest First)', 'Sort by votes', 'Label order');

// The ?sort= of the URL when it is one of WeKan's, else ''.
function ParseCardSort(Query: TStrings): string;
var i: Integer;
begin
  Result := '';
  if Query = nil then Exit;
  for i := 0 to High(CARD_SORTS) do
    if Query.Values['sort'] = CARD_SORTS[i] then Exit(CARD_SORTS[i]);
end;

// The ORDER BY of the board's cards c for the order: WeKan's {dueAt: 1} puts
// cards without a due date first; votes are positive minus negative (#3050);
// the label order is where a card's first label comes in the board's labels,
// cards without one last (#2040).
function CardSortSql(Db: TWLDb; const BoardId, Key: string): string;
var R: TWLRows; i: Integer; Rank: string;
begin
  if Key = 'due' then Result := 'CASE WHEN COALESCE(c.dueAt,'''')='''' THEN 0 ELSE 1 END,c.dueAt,'
  else if Key = 'title' then Result := 'c.title,'
  else if Key = 'created-desc' then Result := 'c.createdAt DESC,'
  else if Key = 'created-asc' then Result := 'c.createdAt,'
  else if Key = 'votes' then
    Result := '(SELECT count(*) FROM json_each(CASE WHEN json_valid(c.extra_json) THEN c.extra_json ELSE ''{}'' END,''$.vote.positive''))-' +
      '(SELECT count(*) FROM json_each(CASE WHEN json_valid(c.extra_json) THEN c.extra_json ELSE ''{}'' END,''$.vote.negative'')) DESC,'
  else if Key = 'label-order' then
  begin
    R := Db.Query('SELECT id FROM board_labels WHERE boardId=' + QuotedStr(BoardId) + ';');
    Rank := '';
    for i := 0 to High(R) do Rank := Rank + ' WHEN ' + QuotedStr(R[i][0]) + ' THEN ' + IntToStr(i);
    if Rank = '' then Result := ''
    else Result := 'COALESCE((SELECT min(CASE l.labelId' + Rank + ' END) FROM card_labels l WHERE l.cardId=c.id),' +
      IntToStr(Length(R) + 1) + '),';
  end
  else Result := '';
end;

// boardHeader.jade's Sort Cards - Sort is on, with its reset, while an order
// is - and cardsSortPopup.
function SortButton(Words: TWLTranslator; const Key: string): string;
var i: Integer;
begin
  if Key <> '' then
    Result := '<a class="board-header-btn js-sort-cards emphasis" href="#" title="' + HtmlAttr(Words.Text('sort-is-on', 'Sort is on')) +
      '"><i class="fa fa-sort"></i><span class="board-header-btn-label">' + E(Words.Text('sort-is-on', 'Sort is on')) + '</span></a>' +
      '<a class="board-header-btn-close js-sort-reset" href="#" title="' + HtmlAttr(Words.Text('remove-sort', 'Remove sort')) + '">&#10005;</a>'
  else
    Result := '<a class="board-header-btn js-sort-cards" href="#" title="' + HtmlAttr(Words.Text('sort-cards', 'Sort Cards')) +
      '"><i class="fa fa-sort"></i><span class="board-header-btn-label">' + E(Words.Text('sort-cards', 'Sort Cards')) + '</span></a>';
  Result := Result + '<template class="js-pop-over-template" data-pop="cards-sort" data-title="' +
    HtmlAttr(Words.Text('sort-cards', 'Sort Cards')) + '"><div class="header"><span class="header-title">' +
    E(Words.Text('sort-cards', 'Sort Cards')) + '</span><a class="close-btn js-close-pop-over" href="#" aria-label="' +
    HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div><div class="content"><ul class="pop-over-list">';
  for i := 0 to High(CARD_SORTS) do
    Result := Result + '<li><a class="js-sort-card-order js-sort-' + CARD_SORTS[i] + IfThen(Key = CARD_SORTS[i], ' is-active', '') +
      '" href="#" data-sort="' + CARD_SORTS[i] + '"><i class="fa ' + CARD_SORT_ICONS[i] + '"></i> ' +
      E(Words.Text(CARD_SORT_LABELS[i], CARD_SORT_FALLBACKS[i])) + IfThen(Key = CARD_SORTS[i], ' &#10003;', '') + '</a><hr></li>';
  Result := Result + '</ul></div></template>';
end;

// The role flags of a plain member (no role), as ChangeBoardMembership takes them.
procedure PlainMemberFlags(out Columns, Values, Sets: string);
const Flags: array[0..7] of string = ('isAdmin', 'isNoComments', 'isCommentOnly', 'isWorker',
  'isNormalAssignedOnly', 'isCommentAssignedOnly', 'isReadOnly', 'isReadAssignedOnly');
var i: Integer;
begin
  Columns := ''; Values := ''; Sets := '';
  for i := 0 to High(Flags) do
  begin
    Columns := Columns + ',' + Flags[i]; Values := Values + ',0'; Sets := Sets + ',' + Flags[i] + '=0';
  end;
end;

// addMemberPopup's search (members.go's searchMembers in Weddy): for a board
// admin, up to ten enabled users whose username, full name or address starts
// with Q, case-insensitive, who are not active members yet.
function MemberSearchJson(Db: TWLDb; const UserId, BoardId, Q: string; out Json: string): Boolean;
var R: TWLRows; i: Integer; Text, Starts: string;
  function Prefix(const Column: string): string;
  begin
    Result := 'substr(lower(COALESCE(' + Column + ','''')),1,' + IntToStr(Length(Text)) + ')=lower(' + QuotedStr(Text) + ')';
  end;
begin
  Json := '[]';
  Result := (UserId <> '') and (Pos(#0, BoardId + Q) = 0) and BoardCanAdmin(Db, UserId, BoardId);
  if not Result then Exit;
  Text := Trim(Q);
  if (Text = '') or (Length(Text) > 100) then Exit;
  Starts := '(' + Prefix('u.username') + ' OR ' + Prefix('CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.fullname'') END') +
    ' OR EXISTS(SELECT 1 FROM user_emails e WHERE e.userId=u.id AND ' + Prefix('e.address') + '))';
  R := Db.Query('SELECT u.id,u.username,COALESCE(CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.fullname'') END,'''') ' +
    'FROM users u WHERE COALESCE(u.loginDisabled,0)=0 AND ' + Starts + ' AND NOT EXISTS(SELECT 1 FROM board_members m WHERE m.boardId=' +
    QuotedStr(BoardId) + ' AND m.userId=u.id AND m.isActive=1) ORDER BY u.username LIMIT 10;');
  Json := '[';
  for i := 0 to High(R) do
  begin
    if i > 0 then Json := Json + ',';
    Json := Json + '{"_id":"' + StringToJSONString(R[i][0]) + '","username":"' + StringToJSONString(R[i][1]) +
      '","fullname":"' + StringToJSONString(R[i][2]) + '"}';
  end;
  Json := Json + ']';
end;

// membersWidget's memberPopup and removeMemberPopup for each active member,
// and addMemberPopup, for a board admin (board.pug in Weddy).
function MemberPopups(Db: TWLDb; Words: TWLTranslator; const S: TWLSession; const BoardId: string): string;
var R: TWLRows; i: Integer; Admin: Boolean;
begin
  Result := '';
  Admin := (S.UserId <> '') and BoardCanAdmin(Db, S.UserId, BoardId);
  R := Db.Query('SELECT u.id,u.username,COALESCE(CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.fullname'') END,'''') ' +
    'FROM board_members m JOIN users u ON u.id=m.userId WHERE m.boardId=' + QuotedStr(BoardId) +
    ' AND m.isActive=1 AND COALESCE(u.loginDisabled,0)=0 ORDER BY u.username;');
  for i := 0 to High(R) do
  begin
    Result := Result + '<template class="js-pop-over-template" data-pop="member-' + HtmlAttr(R[i][0]) + '" data-title="' +
      HtmlAttr(IfThen(R[i][2] <> '', R[i][2], R[i][1])) + '"><div class="board-member-menu"><div class="miniprofile-header"><div class="info"><h3>' +
      '<div class="js-profile">' + E(R[i][2]) + '</div></h3><p class="quiet">@' + E(R[i][1]) + '</p></div></div><ul class="pop-over-list">';
    if Admin and (R[i][0] <> S.UserId) then
      Result := Result + '<li><a class="js-remove-member" href="#" data-user="' + HtmlAttr(R[i][0]) + '">' +
        E(Words.Text('remove-from-board', 'Remove from Board')) + '</a></li>';
    Result := Result + '</ul></div></template>';
    if Admin then
      Result := Result + '<template class="js-pop-over-template" data-pop="remove-member-' + HtmlAttr(R[i][0]) + '" data-title="' +
        HtmlAttr(Words.Text('remove-member', 'Remove Member')) + '"><form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
        '/members/' + HtmlAttr(HTTPEncode(R[i][0])) + '/remove" up-submit up-target=".board-wrapper"><p>' +
        E(Words.Text('remove-member', 'Remove Member')) + ': ' + E(R[i][2]) + ' (@' + E(R[i][1]) + ')</p>' +
        '<button class="js-confirm negate full" type="submit">' + E(Words.Text('remove-member', 'Remove Member')) + '</button></form></template>';
  end;
  if Admin then
    Result := Result + '<template class="js-pop-over-template" data-pop="add-member" data-title="' +
      HtmlAttr(Words.Text('add-members', 'Add Members')) + '"><div class="js-search-member"><input class="js-search-member-input" type="text" placeholder="' +
      HtmlAttr(Words.Text('email-address', 'Email Address')) + '" aria-label="' + HtmlAttr(Words.Text('add-members', 'Add Members')) +
      '"></div><ul class="pop-over-list js-member-search-results"></ul></template>';
end;

// Admin Panel / People (peopleBody.jade, Weddy's people.pug): its tabs, its
// left menu and the People pane - the users, edited in editUserPopup, with
// Admin and Active switched in the table - for a site admin.
function PeopleContent(Db: TWLDb; const S: TWLSession; Words: TWLTranslator; const ErrorKey: string): string;
var R: TWLRows; i: Integer; Id, YesNo: string;
  function Opt(const Value, Caption: string; Selected: Boolean): string;
  begin
    Result := '<option value="' + Value + '"' + IfThen(Selected, ' selected', '') + '>' + E(Caption) + '</option>';
  end;
begin
  R := Db.Query('SELECT u.id,u.username,COALESCE(CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.fullname'') END,''''),' +
    'COALESCE(CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.initials'') END,''''),' +
    'COALESCE((SELECT group_concat(address,'' '') FROM user_emails e WHERE e.userId=u.id),''''),COALESCE(u.isAdmin,0),COALESCE(u.loginDisabled,0) ' +
    'FROM users u ORDER BY u.username LIMIT 1000;');
  Result := '<div class="setting-content people"><div class="admin-panel-tabs"><a class="people is-active" href="/admin/people">' +
    E(Words.Text('people', 'People')) + '</a></div><div class="content-body"><div class="side-menu"><ul>' +
    '<li class="active"><a class="js-left-menu-item" href="/admin/people" data-id="people-setting">' + E(Words.Text('people', 'People')) +
    '</a></li></ul></div><div class="main-body"><h2 class="pane-title">' + E(Words.Text('people', 'People')) + '</h2>';
  if ErrorKey <> '' then Result := Result + '<p class="at-error js-people-error">' + E(Words.Text(ErrorKey, ErrorKey)) + '</p>';
  Result := Result + '<p>' + E(Words.Text('people-number', 'The number of people is:')) + ' ' + IntToStr(Length(R)) + '</p>' +
    '<table class="people-table"><thead><tr><th>' + E(Words.Text('edit', 'Edit')) + '</th><th>' + E(Words.Text('username', 'Username')) +
    '</th><th>' + E(Words.Text('fullname', 'Full Name')) + '</th><th>' + E(Words.Text('email', 'Email')) + '</th><th>' +
    E(Words.Text('admin', 'Admin')) + '</th><th>' + E(Words.Text('active', 'Active')) + '</th></tr></thead><tbody>';
  for i := 0 to High(R) do
  begin
    Id := R[i][0];
    Result := Result + '<tr class="js-person" data-user="' + HtmlAttr(Id) + '"><td><a class="edit-user" href="#" data-user-id="' + HtmlAttr(Id) +
      '"><i class="fa fa-pencil-square-o"></i> ' + E(Words.Text('edit', 'Edit')) + '</a>' +
      '<template class="js-pop-over-template" data-pop="edit-user-' + HtmlAttr(Id) + '" data-title="' + HtmlAttr(Words.Text('edit', 'Edit')) + '">' +
      '<form class="js-edit-user" method="post" action="/admin/people/' + HtmlAttr(HTTPEncode(Id)) + '/edit">' +
      '<label>' + E(Words.Text('username', 'Username')) + '<input class="js-profile-username" type="text" name="username" value="' +
      HtmlAttr(R[i][1]) + '" required></label><label>' + E(Words.Text('fullname', 'Full Name')) +
      '<textarea class="js-profile-fullname" name="fullname" rows="2">' + E(R[i][2]) + '</textarea></label><label>' +
      E(Words.Text('initials', 'Initials')) + '<input class="js-profile-initials" type="text" name="initials" maxlength="8" value="' +
      HtmlAttr(R[i][3]) + '"></label>';
    if Id <> S.UserId then
      Result := Result + '<label>' + E(Words.Text('admin', 'Admin')) + '<select class="select-role js-profile-isadmin" name="isAdmin">' +
        Opt('false', Words.Text('no', 'No'), R[i][5] <> '1') + Opt('true', Words.Text('yes', 'Yes'), R[i][5] = '1') + '</select></label>';
    Result := Result + '<label>' + E(Words.Text('email', 'Email')) + '<input class="js-profile-email" type="email" name="email" value="' +
      HtmlAttr(Trim(Copy(R[i][4], 1, Pos(' ', R[i][4] + ' ') - 1))) + '"></label>';
    if Id <> S.UserId then
      Result := Result + '<label>' + E(Words.Text('active-person', 'Active')) + '<select class="select-active js-profile-isactive" name="loginDisabled">' +
        Opt('false', Words.Text('yes', 'Yes'), R[i][6] <> '1') + Opt('true', Words.Text('no', 'No'), R[i][6] = '1') + '</select></label>';
    Result := Result + '<label>' + E(Words.Text('password', 'Password')) +
      '<input class="js-profile-password" type="password" name="password" autocomplete="new-password"></label>' +
      '<div class="buttonsContainer"><input class="primary wide" type="submit" value="' + HtmlAttr(Words.Text('save', 'Save')) +
      '"></div></form></template></td><td class="username">' + E(R[i][1]) + '</td><td>' + E(R[i][2]) + '</td><td>' + E(R[i][4]) + '</td><td>';
    YesNo := IfThen(R[i][5] = '1', Words.Text('yes', 'Yes'), Words.Text('no', 'No'));
    if Id <> S.UserId then
      Result := Result + '<form method="post" action="/admin/people/' + HtmlAttr(HTTPEncode(Id)) + '"><input type="hidden" name="isAdmin" value="' +
        IfThen(R[i][5] = '1', 'false', 'true') + '"><button class="js-toggle-admin" type="submit">' + E(YesNo) + '</button></form>'
    else Result := Result + E(Words.Text('yes', 'Yes'));
    Result := Result + '</td><td class="account-active-status">';
    if Id = S.UserId then Result := Result + E(Words.Text('yes', 'Yes'))
    else if R[i][6] = '1' then
      Result := Result + '<span class="text-red js-toggle-active-status" data-user-id="' + HtmlAttr(Id) + '" data-is-active="false" title="' +
        HtmlAttr(Words.Text('admin-people-user-inactive', 'User is inactive - click to activate')) + '" role="button" tabindex="0">&#10005;</span>'
    else
      Result := Result + '<span class="text-green js-toggle-active-status" data-user-id="' + HtmlAttr(Id) + '" data-is-active="true" title="' +
        HtmlAttr(Words.Text('admin-people-user-active', 'User is active - click to deactivate')) + '" role="button" tabindex="0">&#10003;</span>';
    Result := Result + '</td></tr>';
  end;
  Result := Result + '</tbody></table></div></div></div>';
end;

// WeKan's activities (client/components/activities, Weddy's activities.go):
// the newest first, each its member and its sentence in the reader's
// language - the sentence escaped, each name in it escaped too.
function ActivityRows(Db: TWLDb; Words: TWLTranslator; const BoardId, CardId: string; Limit: Integer;
  PlainLinks, PlainSource: Boolean): string;
var R: TWLRows; i, k: Integer; Key, Fallback, Board, Text, Sentence, Part, Color, Foreground: string; RGB: LongInt; Args: array of string;
  function Data(const Field: string): string;
  begin
    Result := 'CASE WHEN json_valid(a.data_json) THEN json_extract(a.data_json,''$.' + Field + ''') END';
  end;
  function Person(const Column: string): string;
  begin
    Result := '(SELECT COALESCE(NULLIF(CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.fullname'') END,''''),u.username) ' +
      'FROM users u WHERE u.id=' + Column + ')';
  end;
  procedure Say(const AKey, AFallback: string; const AArgs: array of string);
  var j: Integer;
  begin
    Key := AKey; Fallback := AFallback;
    SetLength(Args, Length(AArgs));
    for j := 0 to High(AArgs) do Args[j] := AArgs[j];
  end;
begin
  Result := '';
  if Pos(#0, BoardId + CardId) > 0 then Exit;
  R := Db.Query('SELECT a.id,a.activityType,COALESCE(' + Person('a.userId') + ',''''),' +
    'COALESCE((SELECT title FROM cards WHERE id=a.cardId),' + Data('cardTitle') + ',''''),' +
    'COALESCE((SELECT title FROM lists WHERE id=a.listId),' + Data('listName') + ',''''),' +
    'COALESCE((SELECT title FROM lists WHERE id=' + Data('oldListId') + '),' + Data('oldListName') + ',''''),' +
    'COALESCE(' + Data('checklistName') + ',(SELECT title FROM checklists WHERE id=' + Data('checklistId') + '),''''),' +
    'COALESCE(' + Person(Data('memberId')) + ',''''),COALESCE(' + Data('attachmentName') + ',''''),' +
    'COALESCE(' + Data('commentText') + ',''''),COALESCE(' + Data('title') + ',''''),' +
    'COALESCE((SELECT title FROM swimlanes WHERE id=a.swimlaneId),''''),' +
    'COALESCE(' + Data('customFieldName') + ',(SELECT name FROM custom_fields WHERE id=' + Data('customFieldId') + '),''''),' +
    'COALESCE(' + Data('value') + ',''''),COALESCE(a.createdAt,''''),(SELECT title FROM boards WHERE id=a.boardId),' +
    'COALESCE(' + Data('checklistItemName') + ',(SELECT title FROM checklist_items WHERE id=' + Data('checklistItemId') + '),''''),' +
    'COALESCE(l.name,' + Data('labelName') + ',''''),COALESCE(l.color,'''') ' +

    'FROM activities a LEFT JOIN board_labels l ON l.boardId=a.boardId AND l.id=' + Data('labelId') +
    ' WHERE a.boardId=' + QuotedStr(BoardId) + IfThen(CardId <> '', ' AND a.cardId=' + QuotedStr(CardId), '') +
    ' ORDER BY a.createdAt DESC LIMIT ' + IntToStr(Limit) + ';');
  for i := 0 to High(R) do
  begin
    Board := R[i][15];
    case R[i][1] of
      'addedLabel': Say('activity-added-label', 'added label %s to %s', [R[i][17], R[i][3]]);
      'removedLabel': Say('activity-removed-label', 'removed label %s from %s', [R[i][17], R[i][3]]);
      'a-changedTitle': Say('activity-changedTitle', 'changed title to %s of %s', [R[i][13], R[i][3]]);
      'a-changedDescription': Say('activity-changedDescription', 'changed description of %s', [R[i][3]]);
      'createBoard': Say('activity-created', 'created %s', [Board]);
      'addBoardMember': Say('activity-added', 'added %s to %s', [R[i][7], Board]);
      'removeBoardMember': Say('activity-excluded', 'excluded %s from %s', [R[i][7], Board]);
      'createCard': Say('activity-added', 'added %s to %s', [R[i][3], R[i][4]]);
      'moveCard': Say('activity-moved', 'moved %s from %s to %s', [R[i][3], R[i][5], R[i][4]]);
      'archivedCard': Say('activity-archived', '%s moved to Archive', [R[i][3]]);
      'restoredCard': Say('activity-sent', 'sent %s to %s', [R[i][3], Board]);
      'addChecklist': Say('activity-checklist-added', 'added checklist to %s', [R[i][3]]);
      'removedChecklist': Say('activity-checklist-removed', 'removed a checklist from %s', [R[i][3]]);
      'addChecklistItem', 'addedChecklistItem': Say('activity-checklist-item-added', 'added checklist item to ''%s'' in %s', [R[i][6], R[i][3]]);
      'checkedItem': Say('activity-checked-item', 'checked %s in checklist %s of %s',
        [R[i][16], IfThen(R[i][6] <> '', R[i][6], Words.Text('checklist', 'Checklist')), R[i][3]]);
      'uncheckedItem': Say('activity-unchecked-item', 'unchecked %s in checklist %s of %s',
        [R[i][16], IfThen(R[i][6] <> '', R[i][6], Words.Text('checklist', 'Checklist')), R[i][3]]);
      'completeChecklist': Say('activity-checklist-completed', 'completed checklist %s of %s', [R[i][6], R[i][3]]);
      'uncompleteChecklist': Say('activity-checklist-uncompleted', 'uncompleted the checklist %s of %s', [R[i][6], R[i][3]]);
      'addComment': Say('activity-on', 'on %s', [R[i][3]]);
      'editComment': Say('activity-editComment', 'edited comment %s', [R[i][9]]);
      'deleteComment': Say('activity-deleteComment', 'deleted comment %s', [R[i][9]]);
      'addAttachment': Say('activity-attached', 'attached %s to %s', [R[i][8], R[i][3]]);
      'deleteAttachment': Say('activity-delete-attach', 'deleted an attachment from %s', [R[i][3]]);
      'createList': Say('activity-added', 'added %s to %s', [R[i][4], Board]);
      'archivedList': Say('activity-archived', '%s moved to Archive', [R[i][4]]);
      'removeList': Say('activity-removed', 'removed %s from %s', [R[i][10], Board]);
      'joinMember': Say('activity-added', 'added %s to %s', [R[i][7], R[i][3]]);
      'unjoinMember': Say('activity-removed', 'removed %s from %s', [R[i][7], R[i][3]]);
      'createSwimlane': Say('activity-added', 'added %s to %s', [R[i][11], Board]);
      'createCustomField': Say('activity-customfield-created', 'created custom field %s', [R[i][12]]);
    else
      // WeKan: {{_ activity.activityType}}
      Say(R[i][1], R[i][1], []);
    end;
    Sentence := Words.Text(Key, Fallback);
    Text := ''; k := 0;
    Color := ResolveColor(R[i][18]);
    while Pos('%s', Sentence) > 0 do
    begin
      Part := Copy(Sentence, 1, Pos('%s', Sentence) - 1);
      Text := Text + E(Part);
      if k <= High(Args) then
        if (k = 0) and (R[i][1] = 'a-changedTitle') then
          Text := Text + MarkdownViewer(Args[k], PlainLinks, PlainSource)
        else if (k = 0) and ((R[i][1] = 'addedLabel') or (R[i][1] = 'removedLabel')) and
          (Length(Color) = 7) and TryStrToInt('$' + Copy(Color, 2, 6), RGB) then
        begin
          Foreground := '#fff';
          if 299 * (RGB shr 16) + 587 * ((RGB shr 8) and 255) + 114 * (RGB and 255) >= 128000 then
            Foreground := '#000';
          Text := Text + '<span class="activity-label" style="background-color:' + Color +
            ';color:' + Foreground + ';border-radius:4px;padding:0 4px">' + E(Args[k]) + '</span>';
        end
        else
          Text := Text + E(Args[k]);
      Inc(k);
      Delete(Sentence, 1, Length(Part) + 2);
    end;
    Text := Text + E(Sentence);
    Result := Result + '<div class="activity" data-id="' + HtmlAttr(R[i][0]) + '"><div class="activity-desc"><span class="activity-member">' +
      E(R[i][2]) + '</span> ' + Text + '</div><time class="activity-time" datetime="' + HtmlAttr(R[i][14]) + '">' +
      E(FormatShownDate(R[i][14], ViewDateFormat)) + '</time></div>';
  end;
end;

// board.pug's sidebar: the board's members, the board menu (boardMenuPopup,
// its Archived Items) and the Archive (archivesSidebar) with its restore.
function BoardExportPopup(Words: TWLTranslator; const BoardId: string; const CardId: string = '';
  const ListId: string = ''; Scoped: Boolean = False; NativeOnly: Boolean = False): string;
const
  Parts: array[0..16] of string = ('description','board-info','people','labels','dates','voting','custom-fields','board-header','activities','checklists','comments','attachments','subtasks',
    'poker','stickers','locations','dependencies');
  Keys: array[0..16] of string = ('description','export-card-field-board-info','export-card-field-people',
    'labels','export-card-field-dates','voting','custom-fields','board','activities','checklists','comments','attachments','export-card-subtasks',
    'poker-question','stickers','location','card-dependencies');
  Captions: array[0..16] of string = ('Description','Board info','People','Labels','Dates','Voting','Custom Fields','Board','Activities','Checklists','Comments','Attachments','Subtasks',
    'Planning Poker','Stickers','Location','Dependencies');
var I: Integer; Base, BoardBase, Popup, Caption, Attributes: string;
begin
  BoardBase := '/api/boards/' + HtmlAttr(HTTPEncode(BoardId));
  Base := BoardBase;
  Popup := 'export';
  Caption := Words.Text('export', 'Export');
  Attributes := '';
  if Scoped then
  begin
    Popup := 'export-scope';
    Attributes := ' data-board="' + HtmlAttr(BoardId) + '" data-title-list="' +
      HtmlAttr(Words.Text('export-list', 'Export list')) + '" data-title-swimlane="' +
      HtmlAttr(Words.Text('export-swimlane', 'Export swimlane')) + '" data-title-checklist="' +
      HtmlAttr(Words.Text('export', 'Export')) + '"';
  end;
  if CardId <> '' then
  begin
    Popup := 'card-export';
    Caption := Words.Text('export-card', 'Export card');
    Base := Base + '/lists/' + HtmlAttr(HTTPEncode(ListId)) + '/cards/' + HtmlAttr(HTTPEncode(CardId));
  end;
  Result := '<template class="js-pop-over-template" data-pop="' + Popup + '" data-title="' +
    HtmlAttr(Caption) + '"' + Attributes + '><div class="header"><span class="header-title js-scope-title">' +
    E(Caption) + '</span><a class="close-btn js-close-pop-over" href="#" aria-label="' +
    HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div><div class="content"><ul class="pop-over-list export-scope-select">';
  if CardId = '' then
    Result := Result + '<li><a class="flex js-export-card-details-toggle" href="#" role="checkbox" aria-checked="true">' +
      '<span class="materialCheckBox is-checked"></span><span>' +
      E(Words.Text('export-card-details', 'Card details')) + '</span></a></li>';
  for I := Low(Parts) to High(Parts) do
  begin
    if ((CardId <> '') or Scoped) and (Parts[I] = 'board-header') then Continue;
    if (CardId <> '') and (Parts[I] = 'activities') then Continue;
    Result := Result + '<li><a class="flex js-export-field-toggle" href="#" data-field="' + Parts[I] +
      '"' + IfThen(I > 6, ' data-document-only="true"', '') +
      ' role="checkbox" aria-checked="true"><span class="materialCheckBox is-checked"></span><span>' +
      E(Words.Text(Keys[I], Captions[I])) + '</span></a></li>';
  end;
  Result := Result + '</ul><ul class="pop-over-list export-board-pane-formats">';
  if NativeOnly then
    Exit(Result+'<li><a class="js-export-fields" download href="'+Base+'/export?download=1">WeKan JSON</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export?download=1&amp;attachments=false">WeKan JSON ('+
      E(Words.Text('export-board-without-attachments','without attachments'))+')</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/exportZip">WeKan ZIP</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/csv?delimiter=%2C">CSV (,)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/csv?delimiter=%3B">CSV (;)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/csv?delimiter=%09">TSV</a></li>' +
      '<li><a class="js-export-fields" download href="'+Base+'/export/markdown?fields=">Markdown (.md)</a></li>' +
      '<li><a class="js-export-fields" download href="'+Base+'/exportExcel?fields=">Excel (.xlsx)</a></li>' +
      '<li><a class="js-export-fields" download href="'+Base+'/exportPDF?fields=">PDF (.pdf)</a></li>' +
      '<li><a class="js-export-fields" download href="'+Base+'/export/opml?fields=">OPML (.opml)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/leo?fields=">Leo (.leo)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/orgmode?fields=">Org mode (.org)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/obsidian?fields=">Obsidian Kanban (.md)</a></li>'+
      '<li><a download href="'+Base+'/calendar.ics">iCalendar (.ics)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/todotxt?fields=">todo.txt (.txt)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/taskwarrior?fields=">Taskwarrior (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/todoist?fields=">Todoist (.csv)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/nullboard?fields=">Nullboard (.nbx)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/kanri?fields=">Kanri (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/kanboard?fields=">Kanboard (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/trello?fields=">Trello (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/trellozip?fields=">Trello (.zip)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/deck?fields=">Nextcloud Deck (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/focalboard?fields=">Focalboard (.boardarchive)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/github?fields=">GitHub (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/gitea?fields=">Gitea (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/forgejo?fields=">Forgejo (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/gitlab?fields=">GitLab (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/asana?fields=">Asana (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/zenkit?fields=">Zenkit (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/linear?fields=">Linear (.csv)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/quire?fields=">Quire (.csv)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/pivotal?fields=">Pivotal Tracker (.csv)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/redmine?fields=">Redmine (.csv)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/clickup?fields=">ClickUp (.csv)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/ticktick?fields=">TickTick (.csv)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/tasksorg?fields=">Tasks.org (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/openproject?fields=">OpenProject (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/superproductivity?fields=">Super Productivity (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/meistertask?fields=">MeisterTask (.csv)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/notion?fields=">Notion (.csv)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/mslists?fields=">Microsoft Lists (.csv)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/azuredevops?fields=">Azure DevOps Boards (.csv)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/jira?fields=">Jira (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/taiga?fields=">Taiga (.json)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/planner?download=1&amp;fields=">Microsoft Planner (.xlsx)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/teamwork?download=1&amp;fields=">Teamwork.com (.xlsx)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/businessmap?download=1&amp;fields=">Businessmap (.xlsx)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/monday?download=1&amp;fields=">monday.com (.xlsx)</a></li>'+
      '<li><a class="js-export-fields" download href="'+Base+'/export/wrike?download=1&amp;fields=">Wrike (.xlsx)</a></li>'+
      '<li><a download href="'+Base+'/export/wrikeworkflow">Wrike workflow (.json)</a></li>'+
      '<li><a download href="'+Base+'/export/vikunja?download=1">Vikunja (.zip)</a></li></ul></div></template>');
  if (CardId = '') and not Scoped then Result := Result + '<li><a download href="' + Base +
    '/export?download=1">WeKan JSON</a></li><li><a download href="' + Base +
    '/export?download=1&amp;attachments=false">WeKan JSON (' +
    E(Words.Text('export-board-without-attachments', 'without attachments')) + ')</a></li>' +
    '<li><a download href="' + Base + '/export?download=1&amp;archived=false">WeKan JSON (' +
    E(Words.Text('export-board-without-archive', 'without archived items')) + ')</a></li>' +
    '<li><a class="js-export-fields" download href="' + Base +
    '/export/csv?delimiter=%2C">CSV (,)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/csv?delimiter=%3B">CSV (;)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/csv?delimiter=%09">TSV</a></li><li><a download href="' + Base +
    '/calendar.ics">iCalendar (.ics)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/markdown?fields=">Markdown (.md)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/leo?fields=">Leo (.leo)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/opml?fields=">OPML (.opml)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/taskwarrior?fields=">Taskwarrior (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/obsidian?fields=">Obsidian Kanban (.md)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/wrikeworkflow?fields=">Wrike workflow (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/superproductivity?fields=">Super Productivity (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/focalboard?fields=">Focalboard (.boardarchive)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/jira?fields=">Jira (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/taiga?fields=">Taiga (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/openproject?fields=">OpenProject (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/tasksorg?fields=">Tasks.org (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/mslists?fields=">Microsoft Lists (.csv)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/azuredevops?fields=">Azure DevOps Boards (.csv)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/notion?fields=">Notion (.csv)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/ticktick?fields=">TickTick (.csv)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/clickup?fields=">ClickUp (.csv)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/redmine?fields=">Redmine (.csv)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/pivotal?fields=">Pivotal Tracker (.csv)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/quire?fields=">Quire (.csv)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/linear?fields=">Linear (.csv)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/meistertask?fields=">MeisterTask (.csv)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/todoist?fields=">Todoist (.csv)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/todotxt?fields=">todo.txt (.txt)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/orgmode?fields=">Org mode (.org)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/nullboard?fields=">Nullboard (.nbx)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/kanri?fields=">Kanri (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/kanboard?fields=">Kanboard (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/github?fields=">GitHub (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/gitea?fields=">Gitea (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/forgejo?fields=">Forgejo (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/gitlab?fields=">GitLab (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/zenkit?fields=">Zenkit (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/asana?fields=">Asana (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/deck?fields=">Nextcloud Deck (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/trello?fields=">Trello (.json)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/trellozip?fields=">Trello (.zip)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/wrike?download=1">Wrike (.xlsx)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/teamwork?download=1">Teamwork.com (.xlsx)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/businessmap?download=1">Businessmap (.xlsx)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/monday?download=1">monday.com (.xlsx)</a></li><li><a class="js-export-fields" download href="' + Base +
    '/export/planner?download=1&amp;fields=">Microsoft Planner (.xlsx)</a></li><li><a download href="' + Base +
    '/export/vikunja?download=1">Vikunja (.zip)</a></li><li><a download href="' + Base +
    '/exportZip">WeKan ZIP</a></li><li><form method="get" action="' + Base + '/exportZip">' +
    '<input type="hidden" name="archived" value="false"><button class="export-download-button" type="submit">WeKan ZIP (' +
    E(Words.Text('export-board-without-archive', 'without archived items')) + ')</button></form></li>';
  if Scoped then
    Result := Result + '<li><a class="js-export-fields js-scope-link" data-path="export" data-query="download=1" download href="#">WeKan JSON</a></li>' +
      '<li><a class="js-export-fields js-scope-link" data-path="exportZip" download href="#">WeKan ZIP</a></li>' +
      '<li><a class="js-export-fields js-scope-link" data-path="exportExcel" download href="#">Excel (.xlsx)</a></li>' +
      '<li><a class="js-export-fields js-scope-link" data-path="exportPDF" download href="#">PDF (.pdf)</a></li>'
  else
  begin
    if CardId <> '' then
      Result := Result + '<li><a class="js-export-fields" download href="' + BoardBase +
        '/export?download=1&amp;cardId=' + HtmlAttr(HTTPEncode(CardId)) + '">WeKan JSON</a></li>' +
        '<li><a class="js-export-fields" download href="' + BoardBase + '/exportZip?cardId=' + HtmlAttr(HTTPEncode(CardId)) + '">WeKan ZIP</a></li>';
    Result := Result + '<li><a class="js-export-fields" download href="' + Base +
      '/exportExcel?fields=">Excel (.xlsx)</a></li><li><a class="js-export-fields" download href="' + Base +
      '/exportPDF?fields=">PDF (.pdf)</a></li>';
  end;
  Result := Result + '</ul></div></template>';
end;

function BoardSidebar(Db: TWLDb; Words: TWLTranslator; const S: TWLSession; const BoardId: string; Writable: Boolean;
  const FilterView: string; PlainLinks, PlainSource: Boolean): string;
var R, Rooms: TWLRows; i: Integer; Archived, ListTitle: string; HasCards, CanExport, CanImport: Boolean;
  function SelectionLabels: string;
  var Labels:TWLRows; Row:TWLRow;
  begin
    Result:='';
    Labels:=Db.Query('SELECT id,COALESCE(name,''''),COALESCE(color,'''') FROM board_labels WHERE boardId='+
      QuotedStr(BoardId)+' ORDER BY name,id;');
    if Length(Labels)=0 then Exit;
    Result:='<div class="js-selection-labels is-hidden"><h3>'+E(Words.Text('multi-selection-label','Labels'))+'</h3><ul class="sidebar-list">';
    for Row in Labels do
      Result:=Result+'<li><button type="button" class="name js-toggle-label-multiselection" aria-pressed="false" data-label="'+
        HtmlAttr(Row[0])+'"><span class="card-label square card-label-'+HtmlAttr(Row[2])+'"></span>'+
        '<span class="sidebar-list-item-description">'+E(IfThen(Row[1]<>'',Row[1],Row[2]))+
        '</span><span class="js-selection-state" aria-hidden="true"></span></button></li>';
    Result:=Result+'</ul><p class="js-selection-label-error" role="alert"></p></div>';
  end;
  function SelectionMembers: string;
  var Members:TWLRows; Row:TWLRow;
  begin
    Result:='';
    Members:=Db.Query('SELECT u.id,u.username FROM board_members m JOIN users u ON u.id=m.userId WHERE m.boardId='+
      QuotedStr(BoardId)+' AND m.isActive=1 AND COALESCE(u.loginDisabled,0)=0 ORDER BY u.username,u.id;');
    if Length(Members)=0 then Exit;
    Result:='<div class="js-selection-members is-hidden"><h3>'+E(Words.Text('multi-selection-member','Members'))+'</h3><ul class="sidebar-list">';
    for Row in Members do
      Result:=Result+'<li><button type="button" class="name js-toggle-member-multiselection" aria-pressed="false" data-user="'+
        HtmlAttr(Row[0])+'"><span class="sidebar-list-item-description">'+E(Row[1])+
        '</span><span class="js-selection-state" aria-hidden="true"></span></button></li>';
    Result:=Result+'</ul><p class="js-selection-member-error" role="alert"></p></div>';
  end;
  function SelectionPopup(const Kind,PopupName,RemoveClass,AddClass,RemoveKey,AddKey: string): string;
  var Prompt: string;
  begin
    Prompt:=Words.Text('what-to-do','What to do?');
    Result:='<template class="js-pop-over-template" data-pop="selection-'+Kind+'" data-popup="'+PopupName+
      '" data-title="'+HtmlAttr(Prompt)+'"><p>'+E(Prompt)+'</p><button type="button" class="wide '+RemoveClass+
      '" data-action="remove">'+E(Words.Text(RemoveKey,'Remove'))+'</button><button type="button" class="wide '+AddClass+
      '" data-action="add">'+E(Words.Text(AddKey,'Add'))+'</button></template>';
  end;
  function MoveObjectsPopup: string;
    function Destination(const Field, LabelText, EmptyText: string): string;
    begin
      Result := '<label>' + E(LabelText) + '<select class="js-object-destination" data-field="' + Field +
        '" data-empty="' + HtmlAttr(EmptyText) + '" disabled></select></label>';
    end;
  var MoveTitle: string;
  begin
    MoveTitle := Words.Text('move-selection', 'Move selection');
    Result := '<template class="js-pop-over-template" data-pop="move-objects" data-popup="moveObjects" data-title="' +
      HtmlAttr(MoveTitle) + '"><div class="header"><a class="close-btn js-close-pop-over" href="#" aria-label="' +
      HtmlAttr(Words.Text('close', 'Close')) + '"><i class="fa fa-times"></i></a><span class="header-title">' +
      E(MoveTitle) + '</span></div><form class="content js-move-objects-form">' +
      '<p class="warning js-move-objects-error is-hidden" role="alert"></p>' +
      Destination('boardId', Words.Text('boards', 'Boards'), '') +
      Destination('swimlaneId', Words.Text('swimlanes', 'Swimlanes'), '—') +
      Destination('listId', Words.Text('lists', 'Lists'), '—') +
      Destination('cardId', Words.Text('cards', 'Cards'), Words.Text('add-card', 'Add Card')) +
      Destination('checklistId', Words.Text('checklists', 'Checklists'), Words.Text('add-checklist', 'Add Checklist')) +
      Destination('itemId', Words.Text('r-item', 'Item'), '—') +
      '<select class="js-object-position" aria-label="' + HtmlAttr(MoveTitle) + '"><option value="before">' +
      E(Words.Text('move-selection-before', 'Before')) + '</option><option value="after">' +
      E(Words.Text('move-selection-after', 'After')) + '</option></select><button type="submit" ' +
      'class="primary js-move-objects" disabled>' + E(MoveTitle) + '</button></form></template>';
  end;
  function AutoArchiveForm:string;
  begin
    Result:='';
    if not IsShared(Db) or not BoardCanAdmin(Db,S.UserId,BoardId) then Exit;
    Result:='<li><form method="post" action="/b/'+HtmlAttr(HTTPEncode(BoardId))+
      '/auto-archive" up-submit up-target=".board-wrapper"><label for="auto-archive-days">'+
      E(Words.Text('auto-archive-days','Archive cards after this many days without activity'))+
      '</label><input id="auto-archive-days" class="js-auto-archive-days" type="number" name="days" min="1" max="3650" '+
      'placeholder="'+HtmlAttr(Words.Text('auto-archive-off','Off'))+'" value="'+HtmlAttr(BoardAutoArchiveDays(Db,BoardId))+
      '" aria-describedby="auto-archive-hint"><p id="auto-archive-hint" class="quiet">'+
      E(Words.Text('auto-archive-hint','Leave empty to turn it off.'))+'</p>'+
      '<p class="warning js-auto-archive-error" role="alert" hidden>'+E(Words.Text('server-error','Server Error'))+
      '</p><button type="submit">'+
      E(Words.Text('save','Save'))+'</button></form></li>';
  end;
  // WeKan's restoreArchivedCardToListPopup (#6772): the card's list is gone,
  // or full at a hard WIP limit - one of the lists with room instead.
  function BlockedPopup(const Id, ListId: string): string;
  var k: Integer; Options: string;
  begin
    Options := '';
    for k := 0 to High(Rooms) do
      Options := Options + '<option value="' + HtmlAttr(Rooms[k][0]) + '">' + E(Rooms[k][1]) + '</option>';
    Result := '<template class="js-pop-over-template" data-pop="restore-card-' + HtmlAttr(Id) + '" data-title="' +
      HtmlAttr(Words.Text('restore', 'Restore')) + '"><div class="content"><p class="js-restore-wip-reached">';
    if ListTitle <> '' then
      Result := Result + E(StringReplace(Words.Text('restore-card-wip-limit-reached',
        'The list __list__ has reached its WIP limit. Restore the card to another list:'), '__list__', ListTitle, [rfReplaceAll]))
    else
      Result := Result + E(Words.Text('error-list-doesNotExist', 'This list does not exist'));
    Result := Result + '</p>';
    if Options <> '' then
      Result := Result + '<form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/archive/restore" up-submit ' +
        'up-target=".board-wrapper"><input type="hidden" name="kind" value="cards"><input type="hidden" name="id" value="' +
        HtmlAttr(Id) + '"><select class="js-select-restore-target-list" name="toList" autofocus>' + Options + '</select>' +
        '<div class="edit-controls clearfix"><button class="primary confirm js-restore-card-to-list" type="submit">' +
        E(Words.Text('restore', 'Restore')) + '</button></div></form>'
    else
      Result := Result + '<p class="js-restore-no-list-with-room">' + E(Words.Text('restore-card-no-list-with-room',
        'Every list on this board has reached its WIP limit. Raise a limit, or move or archive cards, to restore this card.')) + '</p>';
    Result := Result + '</div></template>';
    if ViewRestoreBlocked = Id then
      Result := Result + '<span class="js-open-pop-on-load" data-pop="restore-card-' + HtmlAttr(Id) + '" hidden></span>';
  end;
  function Item(const Kind, Id, Title: string; Card: Boolean; const ListId: string = ''): string;
  var Restore, Pop: string; Blocked: Boolean;
  begin
    Restore := ''; Pop := '';
    Blocked := Card and Writable and not ListHasRoom(Db, BoardId, ListId, ListTitle);
    if Writable then
      Restore := '<form class="js-restore-form" method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
        '/archive/restore" up-submit up-target=".board-wrapper"><input type="hidden" name="kind" value="' + Kind +
        '"><input type="hidden" name="id" value="' + HtmlAttr(Id) + '"><a class="' + IfThen(Card, 'js-restore-card', 'js-restore') +
        // No data-pop: the page may be older than the list's limit, so the
        // server decides, and answers a full list with this popup open.
        '" href="#">' + E(Words.Text('restore', 'Restore')) + '</a></form>';
    if Blocked then Pop := BlockedPopup(Id, ListId);
    if Card then
      Result := '<div class="minicard-wrapper archived-item archived-card-item" data-kind="cards" data-id="' + HtmlAttr(Id) +
        '"><div class="minicard"><div class="minicard-title">' + E(Title) + '</div></div>' + Restore + Pop + '</div>'
    else
      Result := '<div class="archived-item" data-kind="' + Kind + '" data-id="' + HtmlAttr(Id) + '"><span class="archived-item-title">' +
        E(Title) + '</span>' + Restore + '</div>';
  end;
  function RuleMenuLink(const Cls, View, Icon, Key, Fallback: string): string;
  begin
    Result := '<li><a class="' + Cls + '" href="' + HtmlAttr(BoardRoute(BoardId, BoardSlug(Db, BoardId)) + '/rules' + View) +
      '" title="' + HtmlAttr(Words.Text(Key, Fallback)) + '"><i class="fa ' + Icon + '"></i> ' + E(Words.Text(Key, Fallback)) +
      '</a></li>';
  end;
begin
  Archived := '';
  // The open lists a card can be restored into: not full at a hard limit.
  Rooms := Db.Query('SELECT l.id,l.title FROM lists l WHERE l.boardId=' + QuotedStr(BoardId) + ' AND l.archived=0 AND l.deletedAt IS NULL ' +
    'AND NOT (COALESCE(l.wip_enabled,0)=1 AND COALESCE(l.wip_soft,0)=0 AND (SELECT count(*) FROM cards c WHERE c.listId=l.id AND ' +
    'c.archived=0 AND c.deletedAt IS NULL)>=COALESCE(l.wip_value,1)) ORDER BY l.sort,l.title;');
  R := Db.Query('SELECT id,title,COALESCE(listId,'''') FROM cards WHERE boardId=' + QuotedStr(BoardId) +
    ' AND archived=1 AND deletedAt IS NULL' + IfThen(ViewAssignedOnly <> '', ' AND EXISTS(SELECT 1 FROM card_assignees ao WHERE ' +
    'ao.cardId=cards.id AND ao.userId=' + QuotedStr(ViewAssignedOnly) + ')', '') + ' ORDER BY archivedAt DESC,id;');
  HasCards := Length(R) > 0;
  for i := 0 to High(R) do Archived := Archived + Item('cards', R[i][0], R[i][1], True, R[i][2]);
  R := Db.Query('SELECT id,title FROM lists WHERE boardId=' + QuotedStr(BoardId) + ' AND archived=1 AND deletedAt IS NULL ORDER BY sort,id;');
  for i := 0 to High(R) do Archived := Archived + Item('lists', R[i][0], R[i][1], False);
  R := Db.Query('SELECT id,title FROM swimlanes WHERE boardId=' + QuotedStr(BoardId) + ' AND archived=1 ORDER BY sort,id;');
  for i := 0 to High(R) do Archived := Archived + Item('swimlanes', R[i][0], R[i][1], False);
  if Archived = '' then
    Archived := '<p class="no-items-message">' + E(Words.Text('no-archived-cards', 'No archived cards.')) + '</p>'
  else if HasCards and Writable then
    // archivesSidebar's Restore all, of the cards.
    Archived := '<form class="js-restore-all-form" method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
      '/archive/restore-all-cards" up-submit up-target=".board-wrapper"><a class="js-restore-all-cards" href="#">' +
      E(Words.Text('restore-all', 'Restore all')) + '</a></form>' + Archived;
  // WeKan's restoreAllSkippedPopup: Restore all left cards out (#6772).
  if ViewRestoreSkipped > 0 then
    Archived := Archived + '<template class="js-pop-over-template" data-pop="restore-all-skipped" data-title="' +
      HtmlAttr(Words.Text('restore-all', 'Restore all')) + '"><div class="content"><p class="js-restore-all-skipped">' +
      E(StringReplace(Words.Text('restore-all-skipped-wip-limit', '__count__ card(s) were not restored: their lists have reached ' +
      'their WIP limits. Restore them one at a time to choose another list.'), '__count__', IntToStr(ViewRestoreSkipped), [rfReplaceAll])) +
      '</p></div></template><span class="js-open-pop-on-load" data-pop="restore-all-skipped" hidden></span>';
  CanImport := Writable and BoardCanWrite(Db, S.UserId, BoardId) and not SharedSettingOn(Db, 'disableAllImport');
  CanExport := (ViewAssignedOnly = '') and BoardCanRead(Db, S.UserId, BoardId) and
    not SharedSettingOn(Db, 'disableAllExport');
  Result := '<div class="board-sidebar sidebar"><a class="sidebar-xmark js-close-sidebar" href="#" aria-label="' +
    HtmlAttr(Words.Text('close', 'Close')) + '">&#10005;</a>' +
    '<div class="sidebar-content js-board-search is-hidden"><a class="fa fa-arrow-left js-back-home" href="#" aria-label="' +
    HtmlAttr(Words.Text('go-back', 'Go back')) + '">&#8592;</a><form class="js-search-term-form"><input type="text" name="searchTerm" dir="auto" ' +
    'maxlength="' + IntToStr(MAX_FILTER_TEXT) + '" aria-label="' + HtmlAttr(Words.Text('search', 'Search')) + '" placeholder="' +
    HtmlAttr(Words.Text('search-example', 'Search')) + '"><button type="submit">' + E(Words.Text('search', 'Search')) +
    '</button></form><p class="quiet search-step is-hidden"><button class="js-search-step" type="button" data-direction="-1" aria-label="' +
    HtmlAttr(Words.Text('previous', 'Previous')) + '">&#8249;</button> <span class="js-search-step-count" aria-live="polite" data-caption="' +
    HtmlAttr(Words.Text('search-step', '%s of %s - press Enter for the next')) + '"></span> ' +
    '<button class="js-search-step" type="button" data-direction="1" aria-label="' + HtmlAttr(Words.Text('next', 'Next')) +
    '">&#8250;</button></p><ul class="js-board-search-results sidebar-list js-minicards" aria-live="polite"></ul></div>' +
    '<div class="sidebar-content js-board-sidebar-content">' +
    FilterView +
    // sidebar.jade: an invitation to this board, to accept or decline.
    IfThen(ViewInvited(Db, S.UserId, BoardId), '<div class="js-board-invitation"><p><i class="fa fa-exclamation-triangle"></i> ' +
      E(Words.Text('just-invited', 'You are just invited to this board')) + '</p><button class="js-member-invite-accept primary" type="button">' +
      E(Words.Text('accept', 'Accept')) + '</button><button class="js-member-invite-decline" type="button">' + E(Words.Text('decline', 'Decline')) +
      '</button></div><hr>', '') +
    // WeKan's multiselectionSidebar: what to do with the selected cards.
    IfThen(Writable, '<div class="multiselection-sidebar js-multiselection-view is-hidden"><h3>' +
      E(Words.Text('multi-selection-on', 'Multi-Selection is on')) + '</h3>' + SelectionLabels + SelectionMembers +
      SelectionPopup('label','disambiguateMultiLabel','js-remove-selection-label','js-add-selection-label','remove-label','add-label') +
      SelectionPopup('member','disambiguateMultiMember','js-unassign-member','js-assign-member','unassign-member','assign-member') + '<ul class="pop-over-list"><li><a class="js-archive-selection" href="#">' +
      E(Words.Text('archive-selection', 'Move selection to Archive')) + '</a></li><li><a class="js-move-selection" href="#">' +
      E(Words.Text('move-selection', 'Move selection')) + '</a></li></ul></div>' + MoveObjectsPopup, '') +
    '<div class="archives-sidebar js-archives-view is-hidden"><h3>' + E(Words.Text('archives', 'Archives')) + '</h3>' + Archived + '</div>' +
    '<div class="board-widget board-widget-members membersWidget"><h3 class="board-widget-title">' + E(Words.Text('members', 'Members')) +
    '</h3><div class="board-widget-content">';
  R := Db.Query('SELECT u.id,u.username,COALESCE(CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.avatarUrl'') END,'''') ' +
    'FROM board_members m JOIN users u ON u.id=m.userId WHERE m.boardId=' + QuotedStr(BoardId) +
    ' AND m.isActive=1 AND COALESCE(u.loginDisabled,0)=0 ORDER BY u.username;');
  for i := 0 to High(R) do
  begin
    Result := Result + '<a class="member js-member" href="#" data-user="' + HtmlAttr(R[i][0]) + '" title="' + HtmlAttr(R[i][1]) +
      '" aria-label="' + HtmlAttr(R[i][1]) + '">';
    // An uploaded avatar, at the path WeKan is served under now
    // (avatarDisplayUrl, wlavatar); its initials otherwise.
    if R[i][2] <> '' then
      Result := Result + '<img class="avatar avatar-image" src="' + E(AvatarDisplayUrl(R[i][2], '')) + '" alt="' + E(R[i][1]) + '">'
    else
      Result := Result + '<span class="member-initials">' + E(R[i][1]) + '</span>';
    Result := Result + '</a>';
  end;
  // membersWidget's add, for whoever may invite: a board admin.
  if (S.UserId <> '') and BoardCanAdmin(Db, S.UserId, BoardId) then
    Result := Result + '<a class="member add-member js-manage-board-members" href="#" title="' +
      HtmlAttr(Words.Text('add-members', 'Add Members')) + '" aria-label="' + HtmlAttr(Words.Text('add-members', 'Add Members')) +
      '"><i class="fa fa-plus"></i></a>';
  Result := Result + '</div></div><h3><a class="board-header-btn js-open-board-menu js-board-info-on-my-boards" href="#" title="' +
    HtmlAttr(Words.Text('boardMenuPopup-title', 'Board Settings')) + '">' + E(Words.Text('boardMenuPopup-title', 'Board Settings')) +
    '</a></h3>' +
    // The board's activities, for a board admin, put on the page when opened.
    IfThen((S.UserId <> '') and (ViewAssignedOnly = '') and BoardCanAdmin(Db, S.UserId, BoardId), '<hr><h3 class="activity-title js-toggle-show-activities" role="button" tabindex="0" title="' +
      HtmlAttr(Words.Text('activities', 'Activities')) + '"><i class="fa fa-caret-right"></i><i class="fa fa-comment-o"></i> ' +
      E(Words.Text('activities', 'Activities')) + '</h3><div class="activities js-sidebar-activities is-hidden"><template class="js-stamp-on-open">' +
      ActivityRows(Db, Words, BoardId, '', 50, PlainLinks, PlainSource) + '</template></div>', '') +
    '</div></div>' +
    '<template class="js-pop-over-template" data-pop="board-menu" data-popup="boardInfoOnMyBoardsPopup" data-title="' + HtmlAttr(Words.Text('boardMenuPopup-title', 'Board Settings')) +
    '"><div class="header"><span class="header-title">' + E(Words.Text('boardMenuPopup-title', 'Board Settings')) +
    '</span><a class="close-btn js-close-pop-over" href="#" aria-label="' + HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div>' +
    '<div class="content"><ul class="pop-over-list"><li><a class="js-open-archives" href="#"><i class="fa fa-archive"></i> ' +
    E(Words.Text('archived-items', 'Archived Items')) + '</a></li>' +
    // WeKan's Board announcement (#1566), for a board admin.
    IfThen((S.UserId <> '') and BoardCanAdmin(Db, S.UserId, BoardId), '<li><a class="js-open-board-announcement" href="#" ' +
      'data-pop="board-announcement" title="' + HtmlAttr(Words.Text('board-announcement', 'Board announcement')) + '"><i class="fa fa-bullhorn"></i> ' +
      E(Words.Text('board-announcement', 'Board announcement')) + '</a></li>', '') +
    IfThen((S.UserId <> '') and BoardCanAdmin(Db, S.UserId, BoardId), '<li><a class="js-open-board-wip-limit-groups" href="#">' +
      E(Words.Text('wip-limit-groups', 'WIP Limit Groups')) + '</a></li>', '') +
    AutoArchiveForm +
    IfThen(BoardCanAdmin(Db, S.UserId, BoardId),
      '<li><a class="js-open-board-swimlane-settings" href="#">' + E(Words.Text('swimlane', 'Swimlane')) +
      '</a></li><li><a class="js-open-board-list-settings" href="#">' + E(Words.Text('list', 'List')) + '</a></li>', '') +
    // Board Settings / Card (sidebar.jade boardMenuPopup), for a member.
    IfThen(S.UserId <> '', '<li><a class="js-open-board-card-settings" href="#" title="' + HtmlAttr(Words.Text('card-settings', 'Card Settings')) +
      '"><i class="fa fa-id-card-o"></i> ' + E(Words.Text('card-settings', 'Card Settings')) + '</a></li>', '') +
    // Board Settings / Date (sidebar.jade boardMenuPopup).
    IfThen(S.UserId <> '', '<li><a class="js-open-board-date-settings" href="#" title="' + HtmlAttr(Words.Text('date', 'Date')) +
      '"><i class="fa fa-calendar"></i> ' + E(Words.Text('date', 'Date')) + '</a></li>', '') +
    // Board Settings / Rules, for a board admin: the Rules page and its views
    // (wlrules), as Weddy's board.pug links them.
    IfThen((S.UserId <> '') and BoardCanAdmin(Db, S.UserId, BoardId),
      RuleMenuLink('js-open-rules-view', '', 'fa-magic', 'rules', 'Rules') +
      RuleMenuLink('js-open-rules-list-view', '?view=list', 'fa-list', 'r-list-view', 'List view') +
      RuleMenuLink('js-open-rules-workflow-view', '?view=workflow', 'fa-sitemap', 'r-workflow-view', 'Workflow view') +
      '<li><a class="js-open-rules-history" href="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
      '/history?group=rules"><i class="fa fa-history"></i> ' + E(Words.Text('history', 'History')) + '</a></li>' +
      RuleMenuLink('js-open-rules-import-export', '?view=import', 'fa-exchange', 'rulesImportExportPopup-title', 'Import / Export'), '') +
    IfThen(S.UserId <> '', '<li><a class="js-open-board-history" href="/b/' +
      HtmlAttr(HTTPEncode(BoardId)) + '/history" data-close="' + HtmlAttr(Words.Text('close', 'Close')) + '"><i class="fa fa-history"></i> ' +
      E(Words.Text('history', 'History')) + '</a></li>', '') +
    IfThen(CanExport, '<li><a class="js-export-board" href="#">' + E(Words.Text('export', 'Export')) + '</a></li>', '') +
    IfThen(CanImport, '<li><a class="js-open-board-zip-import" data-pop="existing-board-zip-import" href="#">' +
      E(Words.Text('import', 'Import')) + '</a></li>', '') +
    '</ul></div></template>' + IfThen(CanExport, BoardExportPopup(Words, BoardId, '', '', False, SharedSettingOn(Db,'anonymizeExportUsers')), '') +
    IfThen(CanImport, BoardZipImportPopup(Words, BoardId), '') +
    IfThen(BoardCanAdmin(Db, S.UserId, BoardId), ContainerSettingsPopup(Db, Words, BoardId, 'swimlane') +
      ContainerSettingsPopup(Db, Words, BoardId, 'list'), '') +
    IfThen(S.UserId <> '', BoardDateSettingsPopup(Db, Words, S.UserId, BoardId) +
      CardSettingsPopup(Db, Words, S.UserId, BoardId, BoardOwnAdmin(Db, S.UserId, BoardId),
        ProfileField(Db, S.UserId, 'showDesktopDragHandles') = '1'), '');
end;

// _cardsec_labels.pug: the card's labels, and the "+" that opens
// cardLabelsPopup for whoever may change the card.
function LabelsSection(Db: TWLDb; Words: TWLTranslator; const BoardId, CardId: string; Writable: Boolean): string;
var R: TWLRows; i: Integer;
begin
  R := Db.Query('SELECT l.id,COALESCE(l.name,''''),l.color FROM card_labels c JOIN board_labels l ON l.id=c.labelId AND ' +
    'l.boardId=' + QuotedStr(BoardId) + ' WHERE c.cardId=' + QuotedStr(CardId) + ';');
  Result := '<div class="card-details-item card-details-item-labels"><h3 class="card-details-item-title">' +
    E(Words.Text('labels', 'Labels')) + '</h3>';
  for i := 0 to High(R) do
    Result := Result + '<span class="card-label card-label-' + HtmlAttr(R[i][2]) + '" data-label="' + HtmlAttr(R[i][0]) +
      '">' + E(R[i][1]) + '</span>';
  if Writable then
    Result := Result + '<a class="card-details-item-add-button js-add-labels" href="#" title="' +
      HtmlAttr(Words.Text('cardLabelsPopup-title', 'Labels')) + '" aria-label="' +
      HtmlAttr(Words.Text('cardLabelsPopup-title', 'Labels')) + '">+</a>';
  Result := Result + '</div>';
end;

// board.pug's cardLabelsPopup - every label of the board, each a form that
// puts it on the card or takes it off - and, for a board admin,
// createLabelPopup: a name and a color of WeKan's label palette.
function LabelsPopups(Db: TWLDb; Words: TWLTranslator; const BoardId, CardId: string; CanCreate: Boolean): string;
const Palette: array[0..23] of string = ('green', 'yellow', 'orange', 'red', 'purple', 'blue', 'sky', 'lime', 'pink',
  'black', 'silver', 'peachpuff', 'crimson', 'plum', 'darkgreen', 'slateblue', 'magenta', 'gold', 'navy', 'gray',
  'saddlebrown', 'paleturquoise', 'mistyrose', 'indigo');
var R: TWLRows; i: Integer; Selected: Boolean; Name: string;
begin
  R := Db.Query('SELECT l.id,COALESCE(l.name,''''),l.color,EXISTS(SELECT 1 FROM card_labels c WHERE c.cardId=' +
    QuotedStr(CardId) + ' AND c.labelId=l.id) FROM board_labels l WHERE l.boardId=' + QuotedStr(BoardId) + ';');
  Result := '<template class="js-pop-over-template" data-pop="card-labels" data-title="' +
    HtmlAttr(Words.Text('cardLabelsPopup-title', 'Labels')) + '"><ul class="edit-labels-pop-over">';
  for i := 0 to High(R) do
  begin
    Selected := R[i][3] = '1';
    Name := R[i][1];
    if Selected then Name := Name + ' ' + #$E2#$9C#$93;
    Result := Result + '<li class="js-card-label-item"><form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
      '/cards/' + HtmlAttr(HTTPEncode(CardId)) + '/labels/' + HtmlAttr(HTTPEncode(R[i][0])) +
      '" up-submit up-target=".board-wrapper"><button class="card-label card-label-selectable js-select-label card-label-' +
      HtmlAttr(R[i][2]) + IfThen(Selected, ' active', '') + '" type="submit">' + E(Name) + '</button></form></li>';
  end;
  Result := Result + '</ul>';
  if CanCreate then
    Result := Result + '<a class="quiet-button full js-add-label" href="#">' +
      E(Words.Text('createLabelPopup-title', 'Create Label')) + '</a>';
  Result := Result + '</template>';
  if not CanCreate then Exit;
  Result := Result + '<template class="js-pop-over-template" data-pop="create-label" data-title="' +
    HtmlAttr(Words.Text('createLabelPopup-title', 'Create Label')) + '"><form class="create-label" method="post" action="/b/' +
    HtmlAttr(HTTPEncode(BoardId)) + '/labels" up-submit up-target=".board-wrapper"><input type="hidden" name="card" value="' +
    HtmlAttr(CardId) + '"><label for="labelName">' + E(Words.Text('name', 'Name')) + '</label>' +
    '<textarea class="js-label-name" id="labelName" rows="2" name="name"></textarea><label>' +
    E(Words.Text('select-color', 'Select a color')) + '</label><div class="palette-colors">';
  for i := 0 to High(Palette) do
    Result := Result + '<label class="card-label palette-color js-palette-color card-label-' + Palette[i] + '" title="' +
      Palette[i] + '"><input type="radio" name="color" value="' + Palette[i] + '"></label>';
  Result := Result + '</div><button class="primary wide" type="submit">' + E(Words.Text('create', 'Create')) +
    '</button></form></template>';
end;

// _cardsec_members.pug: the card's members, and the "+" that opens the
// card-members pop-over (cardMembersPopup) for whoever may change the card.
function MembersSection(Db: TWLDb; Words: TWLTranslator; const CardId: string; Writable: Boolean): string;
var R: TWLRows; i: Integer;
begin
  R := Db.Query('SELECT u.id,u.username FROM card_members c JOIN users u ON u.id=c.userId WHERE c.cardId=' +
    QuotedStr(CardId) + ' ORDER BY u.username;');
  Result := '<div class="card-details-item card-details-item-members"><h3 class="card-details-item-title">' +
    E(Words.Text('members', 'Members')) + '</h3>';
  for i := 0 to High(R) do
    Result := Result + '<span class="card-member js-member member" data-user="' + HtmlAttr(R[i][0]) + '">' +
      E(R[i][1]) + '</span>';
  if Writable then
    Result := Result + '<a class="card-details-item-add-button js-add-members" href="#" title="' +
      HtmlAttr(Words.Text('add-members', 'Add Members')) + '" aria-label="' +
      HtmlAttr(Words.Text('add-members', 'Add Members')) + '">+</a>';
  Result := Result + '</div>';
end;

function MembersPopup(Db: TWLDb; Words: TWLTranslator; const BoardId, CardId: string): string;
var R: TWLRows; i: Integer; Selected: Boolean; Name: string;
begin
  R := Db.Query('SELECT u.id,u.username,COALESCE(json_extract(u.profile_json,''$.fullname''),''''),' +
    'EXISTS(SELECT 1 FROM card_members c WHERE c.cardId=' + QuotedStr(CardId) + ' AND c.userId=u.id) ' +
    'FROM board_members m JOIN users u ON u.id=m.userId WHERE m.boardId=' + QuotedStr(BoardId) +
    ' AND m.isActive=1 AND COALESCE(u.loginDisabled,0)=0 ORDER BY u.username;');
  Result := '<template class="js-pop-over-template" data-pop="card-members" data-title="' +
    HtmlAttr(Words.Text('cardMembersPopup-title', 'Members')) + '"><div class="header"><span class="header-title">' +
    E(Words.Text('cardMembersPopup-title', 'Members')) + '</span><a class="close-btn js-close-pop-over" href="#" aria-label="' +
    HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div><div class="content"><ul class="pop-over-list js-card-member-list">';
  for i := 0 to High(R) do
  begin
    Selected := R[i][3] = '1';
    Name := R[i][1];
    if R[i][2] <> '' then Name := Name + ' (' + R[i][2] + ')';
    if Selected then Name := Name + ' ' + #$E2#$9C#$93;
    Result := Result + '<li><form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/cards/' +
      HtmlAttr(HTTPEncode(CardId)) + '/members/' + HtmlAttr(HTTPEncode(R[i][0])) + '" up-submit up-target=".board-wrapper">' +
      '<button class="js-select-member' + IfThen(Selected, ' is-active', '') + '" type="submit" data-user="' +
      HtmlAttr(R[i][0]) + '">' + E(Name) + '</button></form></li>';
  end;
  Result := Result + '</ul></div></template>';
end;

// _cardsec_members.pug's people: WeKan's Requested By and Assigned By, free
// text, each on a board that shows it; Edit when set, Add when empty.
function PeopleSection(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId, RequestedBy, AssignedBy: string;
  Editable: Boolean): string;
  function Person(const Field, Setting, Key, Caption, Icon, Value: string): string;
  var Label_, Role, Endpoint, Options, TargetBoard, TargetCard: string; People: TWLRows; Row: TWLRow;
    Picked, CanPick: Boolean;
  begin
    Result := '';
    if not BoardAllows(Db, BoardId, Setting) then Exit;
    Label_ := Words.Text(Key, Caption);
    Result := '<div class="card-details-item card-details-item-name card-details-item-' + Key +
      '"><h3 class="card-details-item-title"><i class="fa ' + Icon + '"></i> ' + E(Label_) + '</h3>';
    if Value <> '' then Result := Result + '<div class="viewer">' + E(Value) + '</div>';
    if Editable then
    begin
      Result := Result + '<div class="card-details-person-controls">';
      if Value <> '' then
        Result := Result + '<a class="js-open-inlined-form" href="#" title="' + HtmlAttr(Words.Text('edit', 'Edit')) +
          '" aria-label="' + HtmlAttr(Words.Text('edit', 'Edit')) + '"><i class="fa fa-pencil-square-o" aria-hidden="true"></i></a>'
      else
        Result := Result + '<a class="js-open-inlined-form" href="#" title="' + HtmlAttr(Words.Text('add', 'Add')) +
          '" aria-label="' + HtmlAttr(Words.Text('add', 'Add')) + '"><i class="fa fa-plus" aria-hidden="true"></i></a>';
      Result := Result + '</div><form class="js-inlined-form is-hidden" method="post" action="/b/' +
        HtmlAttr(HTTPEncode(BoardId)) + '/cards/' + HtmlAttr(HTTPEncode(CardId)) + '/people" up-submit up-target=".board-wrapper">' +
        '<input type="hidden" name="field" value="' + Field + '"><input type="text" name="value" value="' + HtmlAttr(Value) +
        '" aria-label="' + HtmlAttr(Label_) + '"><button class="primary" type="submit">' + E(Words.Text('save', 'Save')) +
        '</button><a class="js-close-inlined-form" href="#" aria-label="' + HtmlAttr(Words.Text('close', 'Close')) +
        '">&times;</a></form>';
    end;
    if Field = 'requestedBy' then Role := 'requester' else Role := 'assigner';
    if ViewCardSource(Db, BoardId, CardId, TargetBoard, TargetCard) and
      (BoardCanRead(Db, UserId, TargetBoard) or
      (AssignedOnlyMember(Db, UserId, TargetBoard) and CardAssignedTo(Db, UserId, TargetBoard, TargetCard))) then
    begin
      CanPick := Editable and BoardCanWrite(Db, UserId, TargetBoard) and
        BoardCanEditCardText(Db, UserId, TargetBoard) and BoardAllows(Db, TargetBoard, Setting);
      Endpoint := '/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/cards/' + HtmlAttr(HTTPEncode(CardId)) + '/people';
      People := Db.Query('SELECT u.id,u.username,EXISTS(SELECT 1 FROM json_each(c.extra_json,' + QuotedStr('$.' + Role + 's') + ') ' +
        'WHERE type=''text'' AND value=u.id) FROM board_members m JOIN users u ON u.id=m.userId ' +
        'JOIN cards c ON c.boardId=m.boardId WHERE c.id=' + QuotedStr(TargetCard) + ' AND m.boardId=' + QuotedStr(TargetBoard) +
        ' AND m.isActive=1 AND COALESCE(u.loginDisabled,0)=0 ORDER BY u.username,u.id;');
      Options := '';
      for Row in People do
      begin
        Picked := Row[2] = '1';
        if Picked then
        begin
          Result := Result + '<span class="card-' + Role + '">' + E(Row[1]) + '</span>';
          if CanPick then
            Result := Result + '<form class="js-remove-card-' + Role + '" method="post" action="' + Endpoint +
              '" up-submit up-target=".board-wrapper"><input type="hidden" name="field" value="' + Role + '-remove">' +
              '<input type="hidden" name="value" value="' + HtmlAttr(Row[0]) + '"><button type="submit">' +
              E(Words.Text('remove', 'Remove')) + ' ' + E(Row[1]) + '</button></form>';
        end
        else if CanPick then
          Options := Options + '<option value="' + HtmlAttr(Row[0]) + '">' + E(Row[1]) + '</option>';
      end;
      if Options <> '' then
        Result := Result + '<form class="js-add-card-' + Role + '" method="post" action="' + Endpoint +
          '" up-submit up-target=".board-wrapper"><input type="hidden" name="field" value="' + Role + '-add">' +
          '<select name="value" aria-label="' + HtmlAttr(Label_) + '">' + Options +
          '</select><button type="submit">' + E(Words.Text('add', 'Add')) + '</button></form>';
    end;
    Result := Result + '</div>';
  end;
begin
  Result := Person('requestedBy', 'allowsRequestedBy', 'requested-by', 'Requested By', 'fa-shopping-cart', RequestedBy) +
    Person('assignedBy', 'allowsAssignedBy', 'assigned-by', 'Assigned By', 'fa-user-plus', AssignedBy);
end;

// _cardsec_description.pug: the description, and for whoever may change it
// the pencil - and the text - that open its editor, whose field is on the
// page only while open (weddy.js clones it from the template).
// The card's vote (cardDetails.jade's vote section, _cardsec_vote.pug in
// Weddy): the counts - names to see when the vote is public - the question,
// and the two buttons for whoever showVotingButtons lets vote.
function VoteSection(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId: string): string;
var V: TCardVote; Tag: string;
begin
  Result := '';
  V := ReadCardVote(Db, UserId, BoardId, CardId);
  if not V.Present then Exit;
  if V.IsPublic then Tag := 'a' else Tag := 'div';
  Result := '<div class="card-details-group card-details-group-vote">' +
    '<h3 class="card-details-item-title js-toggle-card-section" data-section="vote" role="button" tabindex="0">' +
    '<i class="fa fa-caret-down"></i> ' + E(Words.Text('vote-question', 'Voting question')) + '</h3>' +
    '<div class="card-details-section" data-section="vote"><div class="vote-result">' +
    '<' + Tag + ' class="card-label card-label-green' + IfThen(V.IsPublic, ' js-show-positive-votes', '') + '">' +
    IntToStr(V.Positive) + '</' + Tag + '>' +
    '<' + Tag + ' class="card-label card-label-red' + IfThen(V.IsPublic, ' js-show-negative-votes', '') + '">' +
    IntToStr(V.Negative) + '</' + Tag + '></div>' +
    '<div class="viewer">' + E(V.Question) + '</div>';
  if V.CanVote then
    Result := Result + '<form class="js-vote-form" method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/cards/' +
      HtmlAttr(HTTPEncode(CardId)) + '/vote" up-submit up-target=".board-wrapper">' +
      '<button class="card-details-green js-vote js-vote-positive' + IfThen(V.ForIt, ' voted', '') +
      '" type="submit" name="vote" value="positive">' + E(Words.Text('vote-for-it', 'for it')) + '</button>' +
      '<button class="card-details-red js-vote js-vote-negative' + IfThen(V.Against, ' voted', '') +
      '" type="submit" name="vote" value="negative">' + E(Words.Text('vote-against', 'against')) + '</button></form>';
  Result := Result + '</div></div>';
end;

// The card's Planning Poker (_cardsec_poker.pug in Weddy): the question and
// WeKan's deck, the user's card marked, for whoever may play.
function PokerSection(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId: string): string;
const Classes: array[0..9] of string = ('one', 'two', 'three', 'five', 'eight', 'thirteen', 'twenty', 'forty',
  'one-hundred', 'unsure');
  Fallbacks: array[0..9] of string = ('1', '2', '3', '5', '8', '13', '20', '40', '100', '?');
var P: TCardPoker; i: Integer;
begin
  Result := '';
  P := ReadCardPoker(Db, UserId, BoardId, CardId);
  if not P.Present then Exit;
  Result := '<div class="card-details-group card-details-group-poker">' +
    '<h3 class="card-details-item-title js-toggle-card-section" data-section="poker" role="button" tabindex="0">' +
    '<i class="fa fa-caret-down"></i> ' + E(Words.Text('poker-question', 'Planning Poker')) + '</h3>' +
    '<div class="card-details-section" data-section="poker"><div class="viewer">' + E(P.Question) + '</div>';
  if P.CanVote then
  begin
    Result := Result + '<form class="poker-result" method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/cards/' +
      HtmlAttr(HTTPEncode(CardId)) + '/poker" up-submit up-target=".board-wrapper">';
    for i := 0 to High(POKER_FIELDS) do
      Result := Result + '<div class="poker-deck"><div class="poker-card"><button class="inner js-poker js-poker-vote-' + Classes[i] +
        IfThen(P.Voted = POKER_FIELDS[i], ' poker-voted', '') + '" type="submit" name="state" value="' + POKER_FIELDS[i] + '">' +
        E(Words.Text('poker-' + POKER_FIELDS[i], Fallbacks[i])) + '</button></div></div>';
    Result := Result + '</form>';
  end;
  Result := Result + '</div></div>';
end;

function DescriptionSection(Db: TWLDb; Words: TWLTranslator; const BoardId, CardId, Text: string; CanEdit: Boolean): string;
var Viewer: string;
  ShowTitle, ShowText: Boolean;
begin
  Result := '';
  if not CanEdit and (Text = '') then Exit;
  ShowTitle := BoardAllows(Db, BoardId, 'allowsDescriptionTitle');
  ShowText := BoardAllows(Db, BoardId, 'allowsDescriptionText');
  if not (ShowTitle or ShowText) then Exit;
  Result := '<div class="card-details-group card-details-group-description">';
  if ShowTitle then
    Result := Result + '<h3 class="card-details-item-title"><i class="fa fa-file-text-o"></i> ' +
      E(Words.Text('description', 'Description')) + '</h3>';
  if ShowText then
  begin
    Viewer := '';
    if Text <> '' then Viewer := MarkdownViewer(Text, SharedSettingOn(Db, 'renderLinksAsPlainText'), SharedSettingOn(Db, 'alwaysShowCodeAsText'));
    if CanEdit then
      Result := Result + '<a class="js-open-inlined-form" href="#" data-opens="edit-description" title="' +
        HtmlAttr(Words.Text('edit', 'Edit')) + '" aria-label="' + HtmlAttr(Words.Text('edit', 'Edit')) +
        '"><i class="fa fa-pencil-square-o" aria-hidden="true"></i></a>' +
        '<a class="js-open-inlined-form card-description-view" href="#" data-opens="edit-description" title="' +
        HtmlAttr(Words.Text('edit', 'Edit')) + '">' + Viewer + '</a>' +
        '<form class="card-description js-card-description js-inlined-form is-hidden" method="post" action="/b/' +
        HtmlAttr(HTTPEncode(BoardId)) + '/cards/' + HtmlAttr(HTTPEncode(CardId)) + '/description" up-submit up-target=".board-wrapper">' +
        '<template class="js-inlined-form-body"><div class="new-description js-new-description is-open">' +
        '<textarea class="editor js-new-description-input" name="description" dir="auto" aria-label="' +
        HtmlAttr(Words.Text('description', 'Description')) + '">' + E(Text) + '</textarea></div>' +
        '<div class="edit-controls clearfix"><button class="primary" type="submit">' + E(Words.Text('save', 'Save')) +
        '</button><a class="js-close-inlined-form" href="#" aria-label="' + HtmlAttr(Words.Text('close', 'Close')) +
        '">&times;</a></div></template></form>'
    else if Text <> '' then
      Result := Result + '<div class="card-description">' + Viewer + '</div>';
  end;
  Result := Result + '</div>';
end;

// What WeKan's minicard shows of its card, each where the board shows it on
// the minicard (Card Settings' *OnMinicard): its labels, its dates - for
// whoever may set them, opening the date picker, as WeKan's minicard dates -
// and its members.
type
  TMinicardShows = record
    Flowtime, Pomodoro, AtRisk, Forecast, ForecastOnCard: Boolean;
    ForecastNow: TDateTime;
    ForecastHistory: array of record
      BoardId: string;
      Samples: TCycleTimes;
    end;
    Labels, LabelsAbove, LabelText, Cover, Collapse, LinkedCard, Menu, CustomFields, Vote, Poker, Stickers, Subtasks, ChecklistTitle, ChecklistDue, ShowLists, AllowIndividualList, Members, Assignees, Comments, CommentCount, Complete, ChecklistCount, CardNumber, SortingNumber, Attachments, AttachmentCount, Creator, Dependencies: Boolean;
    // Card Settings' minicard sides (wlcardst's table, each with its default).
    RequestedBy, AssignedBy, SpentTime, SwimlaneName, Location, LastActivity, DescriptionBadge, DescriptionText, DescriptionTitle, CardColor: Boolean;
    Dates: array[0..3] of Boolean;
    DateOrder: TStringArray;
    TextNotesTable, ParentMode: string;
    SetDates: Boolean;
  end;

// A board's card setting as stored (settings_json), Default when it has none.
function BoardSettingFlag(Db: TWLDb; const BoardId, Setting: string; Default: Boolean): Boolean;
var R: TWLRows;
begin
  Result := Default;
  R := Db.Query('SELECT json_type(settings_json,''$.' + Setting + ''') FROM boards WHERE id=' + QuotedStr(BoardId) + ' AND json_valid(settings_json);');
  if (Length(R) = 1) and ((R[0][0] = 'true') or (R[0][0] = 'false')) then Result := R[0][0] = 'true'
  else if (Length(R) = 1) and (R[0][0] = 'integer') then
    Result := Db.Query('SELECT json_extract(settings_json,''$.' + Setting + ''') FROM boards WHERE id=' + QuotedStr(BoardId) + ';')[0][0] <> '0';
end;

// A person's initials as the minicard shows them: their own, or the first
// letters of the first two words of their name.
function PersonInitials(const Initials, Name: string): string;
var Words_: TStringArray; i: Integer; W: UnicodeString;
begin
  if Initials <> '' then Exit(Initials);
  Result := '';
  Words_ := Trim(Name).Split([' '], TStringSplitOptions.ExcludeEmpty);
  for i := 0 to High(Words_) do
  begin
    if i > 1 then Break;
    W := UTF8Decode(Words_[i]);
    if W <> '' then Result := Result + UpperCase(UTF8Encode(Copy(W, 1, 1)));
  end;
end;

function MinicardShows(Db: TWLDb; const BoardId, UserId: string; SetDates: Boolean): TMinicardShows;
const Settings: array[0..3] of string = ('allowsReceivedDate', 'allowsStartDate', 'allowsDueDate', 'allowsEndDate');
var i: Integer; Profile: TWLRows; Site, Setting: TJSONData; Raw: string;
  Board: TJSONObject;

  function Flag(const Field: string; Default: Boolean): Boolean;
  var Value: TJSONData; Number: Int64;
  begin
    Result := Default;
    if Board = nil then Exit;
    Value := Board.Find(Field);
    if Value = nil then Exit;
    if Value.JSONType = jtBoolean then Result := Value.AsBoolean
    else if (Value.JSONType = jtNumber) and TryStrToInt64(Value.AsJSON, Number) then Result := Number <> 0;
  end;

begin
  Board := BoardSettings(Db, BoardId);
  try
    Result.Labels := Flag('allowsLabelsOnMinicard', Flag('allowsLabels', True));
    Result.LinkedCard := Flag('allowsLinkedCardOnMinicard', True);
    Result.Subtasks := Flag('allowsSubtasksOnMinicard', Flag('allowsSubtasks', True));
    Result.Stickers := Flag('allowsStickersOnMinicard', True);
    Result.Poker := Flag('allowsPokerOnMinicard', True);
    Result.Vote := Flag('allowsVoteOnMinicard', True);
    Result.CustomFields := Flag('allowsCustomFieldsOnMinicard', False);
    Result.Menu := Flag('allowsMinicardMenu', True);
    Result.Collapse := Flag('allowsMinicardCollapse', True);
    Result.ShowLists := Flag('allowsShowListsOnMinicard', False);
    Result.AllowIndividualList := True;
    Result.Forecast := Flag('allowsForecastOnMinicard', False);
    Result.ForecastOnCard := Flag('allowsForecastOnCard', True);
    Result.ForecastNow := LocalTimeToUniversal(Now);
    Raw := SharedFirstDocument(Db, 'settings');
    if Raw <> '' then
    begin
      Site := GetJSON(Raw);
      try
        Setting := Site.FindPath('cardFieldStates.minicardMenu');
        if (Setting <> nil) and (Setting.JSONType = jtBoolean) and not Setting.AsBoolean then Result.Menu := False;
        Setting := Site.FindPath('cardFieldStates.listTitle');
        if (Setting <> nil) and (Setting.JSONType = jtBoolean) and not Setting.AsBoolean then Result.AllowIndividualList := False;
        Setting := Site.FindPath('cardFieldStates.forecast');
        if (Setting <> nil) and (Setting.JSONType = jtBoolean) and not Setting.AsBoolean then
        begin
          Result.Forecast := False;
          Result.ForecastOnCard := False;
        end;
        Setting := Site.FindPath('cardFieldStates.collapse');
        if (Setting <> nil) and (Setting.JSONType = jtBoolean) and not Setting.AsBoolean then Result.Collapse := False;
      finally
        Site.Free;
      end;
    end;
    Result.Cover := Flag('allowsCoverAttachmentOnMinicard', True);
    Result.LabelsAbove := Flag('labelsAboveTitleOnMinicard', False);
    Result.LabelText := Flag('showLabelText', True);
    if Result.Labels and (UserId <> '') then
    begin
      Profile := Db.Query('SELECT json_type(p,''$.showLabelTextOverride'') FROM (' +
        'SELECT CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END AS p FROM users WHERE id=' +
        QuotedStr(UserId) + ');');
      if Length(Profile) > 0 then
        if Profile[0][0] = 'true' then Result.LabelText := True
        else if Profile[0][0] = 'false' then Result.LabelText := False;
    end;
    Result.Members := Flag('allowsMembersOnMinicard', Flag('allowsMembers', True));
    // getMinicardFlag: allowsAssigneeOnMinicard, else allowsAssignee, else on.
    Result.Assignees := Flag('allowsAssigneeOnMinicard', Flag('allowsAssignee', True));
    // Off unless the board turns them on.
    Result.CommentCount := Flag('allowsCommentCountOnMinicard', True);
    Result.Comments := Flag('allowsCommentsOnMinicard', False);
    Result.Dependencies := Flag('allowsDependenciesOnMinicard', True);
    Result.Creator := Flag('allowsCreatorOnMinicard', False);
    Result.AttachmentCount := Flag('allowsBadgeAttachmentOnMinicard', False);
    Result.Attachments := Flag('allowsAttachmentListOnMinicard', False);
    Result.ChecklistTitle := Flag('allowsChecklistTitleOnMinicard', True);
    Result.ChecklistDue := Flag('allowsChecklistDueDateOnMinicard', False);
    Result.ChecklistCount := Flag('allowsChecklistCountBadgeOnMinicard', False);
    Result.Complete := SetDates and Flag('allowsDueCompleteOnMinicard', False);
    Result.SwimlaneName := Flag('allowsSwimlaneNameOnMinicard', False);
    Result.SortingNumber := Flag('allowsCardSortingByNumber', True) and
      Flag('allowsCardSortingByNumberOnMinicard', False);
    Result.CardNumber := Flag('allowsCardNumberOnMinicard', Flag('allowsCardNumber', False));
    Result.RequestedBy := Flag('allowsRequestedByOnMinicard', True);
    Result.AssignedBy := Flag('allowsAssignedByOnMinicard', True);
    Result.SpentTime := Flag('allowsSpentTimeOnMinicard', Flag('allowsSpentTime', True));
    Result.Flowtime := Flag('allowsFlowtimeOnMinicard', False);
    Result.Pomodoro := Flag('allowsPomodoroOnMinicard', False);
    Result.AtRisk := Flag('allowsAtRiskOnMinicard', True);
    Result.Location := Flag('allowsLocationOnMinicard', False);
    Result.LastActivity := Flag('allowsActivitiesOnMinicard', False);
    Result.DescriptionBadge := Flag('allowsDescriptionBadgeOnMinicard', True);
    Result.DescriptionText := Flag('allowsDescriptionTextOnMinicard', False);
    Result.DescriptionTitle := Flag('allowsDescriptionTitleOnMinicard', True);
    Result.CardColor := Flag('allowsCardColorOnMinicard', True);
    for i := 0 to 3 do
      Result.Dates[i] := Flag(Settings[i] + 'OnMinicard',
        Flag(Settings[i], True));
    Result.DateOrder := CardDateOrder(Db, BoardId, 'minicard');
    Result.ParentMode := '';
    if Flag('allowsParentCardOnMinicard', True) then
    begin
      Profile := Db.Query('SELECT presentParentTask FROM boards WHERE id=' + QuotedStr(BoardId) + ';');
      if Length(Profile) = 1 then
        case Profile[0][0] of
          'prefix-with-full-path', 'prefix-with-parent', 'subtext-with-full-path', 'subtext-with-parent':
            Result.ParentMode := Profile[0][0];
        end;
    end;
    Result.TextNotesTable := '';
    if IsShared(Db) and Flag('allowsTextNotesOnMinicard', False) then
    begin
      Profile := Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name=''card_text_notes'';');
      if Length(Profile) = 1 then
        Result.TextNotesTable := '"' + StringReplace(Profile[0][0], '"', '""', [rfReplaceAll]) + '"';
    end;
    Result.SetDates := SetDates;
  finally
    Board.Free;
  end;
end;

type
  // Each section's content by its id: HTML may hold line breaks, which a
  // TStringList's name=value pairs would split.
  TSectionBodies = array of record Id, Html: string; end;

procedure PutSection(var Bodies: TSectionBodies; const Id, Html: string);
var i: Integer;
begin
  for i := 0 to High(Bodies) do
    if Bodies[i].Id = Id then begin Bodies[i].Html := Bodies[i].Html + Html; Exit; end;
  SetLength(Bodies, Length(Bodies) + 1);
  Bodies[High(Bodies)].Id := Id;
  Bodies[High(Bodies)].Html := Html;
end;

function SectionOf(const Bodies: TSectionBodies; const Id: string): string;
var i: Integer;
begin
  for i := 0 to High(Bodies) do if Bodies[i].Id = Id then Exit(Bodies[i].Html);
  Result := '';
end;

// A card colour fit for a class name (minicard-<color>, card-details-<color>):
// WeKan's colour names are lowercase words.
function ColorName(const Color: string): Boolean;
var i: Integer;
begin
  Result := (Color <> '') and (Length(Color) <= 24);
  for i := 1 to Length(Color) do if not (Color[i] in ['a'..'z']) then Exit(False);
end;

// A card's places: use each name or address, then the legacy single location.
function LocationNames(const Json, Single: string): TStringArray;
var D: TJSONData; i: Integer; Location: TJSONObject; Caption: string;
begin
  Result := nil;
  D := nil;
  try
    try
      D := GetJSON(Json);
    except
      D := nil;
    end;
    if D is TJSONArray then
      for i := 0 to TJSONArray(D).Count - 1 do
        if TJSONArray(D).Items[i] is TJSONObject then
        begin
          Location := TJSONObject(TJSONArray(D).Items[i]);
          Caption := Location.Get('name', '');
          if Caption = '' then Caption := Location.Get('address', '');
          if Caption = '' then Continue;
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := Caption;
        end;
  finally
    D.Free;
  end;
  if (Length(Result) = 0) and (Single <> '') then
  begin
    SetLength(Result, 1);
    Result[0] := Single;
  end;
end;

function MinicardPeople(Db: TWLDb; const BoardId, PeopleIDs, Role: string): string;
var People: TWLRows; i: Integer; Avatar: string;
begin
  Result := '';
  if (PeopleIDs = '') or (PeopleIDs = '[]') then Exit;
  People := Db.Query('SELECT u.username,COALESCE(json_extract(p,''$.fullname''),u.username),' +
    'COALESCE(json_extract(p,''$.initials''),''''),COALESCE(json_extract(p,''$.avatarUrl''),'''') FROM (' +
    'SELECT u.*,CASE WHEN json_valid(u.profile_json) THEN u.profile_json ELSE ''{}'' END AS p FROM users u) u ' +
    'JOIN board_members m ON m.userId=u.id AND m.boardId=' + QuotedStr(BoardId) + ' AND m.isActive=1 ' +
    'JOIN (SELECT value,MIN(key) AS ordinal FROM json_each(' + QuotedStr(PeopleIDs) +
    ') WHERE type=''text'' GROUP BY value) picked ON picked.value=u.id ' +
    'WHERE COALESCE(u.loginDisabled,0)=0 ORDER BY picked.ordinal;');
  for i := 0 to High(People) do
  begin
    Result := Result + '<span class="member minicard-' + Role + '" title="' + HtmlAttr(People[i][1]) + '">';
    Avatar := AvatarDisplayUrl(People[i][3], '');
    if StartsStr('/cdn/storage/avatars/', Avatar) or StartsStr('/cfs/files/avatars/', Avatar) then
      Result := Result + '<img class="avatar avatar-image" src="' + HtmlAttr(Avatar) + '" alt="' + HtmlAttr(People[i][1]) + '">'
    else
      Result := Result + '<span class="member-initials">' + E(PersonInitials(People[i][2], People[i][1])) + '</span>';
    Result := Result + '</span>';
  end;
end;

function MinicardChecklists(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId, FoldCardId: string;
  Writable, ShowTitle, ShowDue: Boolean): string;
var Rows: TWLRows; Row: TWLRow; ChecklistId, LabelText, ItemUrl: string; Folded, Finished, DragEnabled, Sortable, Handles: Boolean; Done, Total, Percent: Int64; PercentText: string;
begin
  Result := '';
  ChecklistId := '';
  Folded := False;
  Sortable := False;
  DragEnabled := Writable and BoardAllows(Db, BoardId, 'allowsChecklistItemDragging');
  Handles := DragEnabled and ProfileFlag(Db, UserId, 'showDesktopDragHandles');
  Rows := Db.Query('WITH progress AS (SELECT checklistId,COUNT(*) AS total,SUM(CASE WHEN isFinished=1 THEN 1 ELSE 0 END) AS done ' +
    'FROM checklist_items WHERE cardId=' + QuotedStr(CardId) + ' GROUP BY checklistId) ' +
    'SELECT c.id,c.title,i.id,i.title,i.isFinished,c.dueAt,COALESCE(p.done,0),COALESCE(p.total,0),COALESCE(c.hideAllChecklistItems,0),COALESCE(c.hideCheckedChecklistItems,0) FROM checklists c ' +
    'LEFT JOIN progress p ON p.checklistId=c.id LEFT JOIN checklist_items i ' +
    'ON i.checklistId=c.id AND i.cardId=c.cardId AND COALESCE(c.hideAllChecklistItems,0)=0 ' +
    'AND (COALESCE(c.hideCheckedChecklistItems,0)=0 OR COALESCE(i.isFinished,0)=0) WHERE c.cardId=' + QuotedStr(CardId) +
    ' AND (c.boardId IS NULL OR c.boardId=' + QuotedStr(BoardId) + ') AND c.showChecklistAtMinicard=1 ORDER BY c.sort,c.id,i.sort,i.id;');
  for Row in Rows do
  begin
    if Row[0] <> ChecklistId then
    begin
      if ChecklistId <> '' then Result := Result + IfThen(Folded, '</div>', '</div></div>');
      ChecklistId := Row[0];
      Folded := ProfileFold(Db, UserId, 'collapsedCardSections', FoldCardId, 'checklist-' + ChecklistId);
      Result := Result + '<div class="minicard-checklist" data-checklist="' + HtmlAttr(ChecklistId) +
        '"><div class="checklist-header">' +
        IfThen(Writable, SelectionCheckbox(Words, 'checklist', ChecklistId, Row[1]), '');
      if UserId <> '' then
      begin
        LabelText := IfThen(Folded, Words.Text('expand-checklist', 'Expand checklist'), Words.Text('collapse-checklist', 'Collapse checklist'));
        Result := Result + '<a href="#" role="button" class="fa checklist-collapse js-collapse-checklist ' +
          IfThen(Folded, 'fa-caret-right', 'fa-caret-down') + '" data-checklist="' + HtmlAttr(ChecklistId) +
          '" data-collapsed="' + IfThen(Folded, 'true', '') + '" aria-expanded="' + IfThen(Folded, 'false', 'true') +
          '" aria-label="' + HtmlAttr(LabelText) + '" title="' + HtmlAttr(LabelText) + '"></a>';
      end;
      if ShowTitle then Result := Result + '<h4 class="checklist-title">' + E(Row[1]) + '</h4>';
      if ShowDue and (Row[5] <> '') then
        Result := Result + '<span class="minicard-checklist-due" title="' + HtmlAttr(Words.Text('card-due', 'Due')) +
          '"><i class="fa fa-clock-o"></i> ' + E(FormatShownDate(Row[5], ViewDateFormat)) + '</span>';
      Result := Result + '</div>';
      Done := StrToInt64Def(Row[6], 0);
      Total := StrToInt64Def(Row[7], 0);
      if Total > 0 then
      begin
        Percent := (Done * 100 + Total div 2) div Total;
        if Percent > 0 then
        begin
          PercentText := IntToStr(Percent);
          Result := Result + '<div class="checklist-progress-bar-container"><div class="checklist-progress-text">' +
            PercentText + '%</div><div class="checklist-progress-bar" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="' +
            PercentText + '" aria-label="' + HtmlAttr(Row[1]) + '"><div class="checklist-progress" style="width:' +
            PercentText + '%"></div></div></div>';
        end;
      end;
      Sortable := DragEnabled and (Row[8] <> '1') and (Row[9] <> '1');
      if not Folded then
      begin
        Result := Result + '<div class="minicard-checklist-items js-checklist-items"';
        if Sortable then Result := Result + ' data-sort-url="' +
          HtmlAttr('/b/' + HTTPEncode(BoardId) + '/cards/' + HTTPEncode(CardId) + '/checklists/' + HTTPEncode(ChecklistId) + '/items/sort') +
          '" data-handles="' + IfThen(Handles, 'true', 'false') + '"';
        Result := Result + '>';
      end;
    end;
    if Folded or (Row[2] = '') then Continue;
    Finished := Row[4] = '1';
    Result := Result + '<div class="minicard-checklist-item js-checklist-item' + IfThen(Finished, ' is-checked', '') +
      '" data-item="' + HtmlAttr(Row[2]) + '">' +
      IfThen(Writable, SelectionCheckbox(Words, 'item', Row[2], Row[3]), '');
    if Writable then
    begin
      ItemUrl := '/b/' + HTTPEncode(BoardId) + '/cards/' + HTTPEncode(CardId) + '/checklists/' +
        HTTPEncode(ChecklistId) + '/items/' + HTTPEncode(Row[2]) + '/toggle';
      Result := Result + '<form class="check-box-container js-toggle-checklist-item" method="post" action="' +
        HtmlAttr(ItemUrl) + '" up-submit up-target=".board-wrapper"><input type="hidden" name="returnBoard" value="1">' +
        '<button class="check-box materialCheckBox' + IfThen(Finished, ' is-checked', '') +
        '" type="submit" role="checkbox" aria-checked="' + IfThen(Finished, 'true', 'false') +
        '" aria-label="' + HtmlAttr(Row[3]) + '"></button></form>';
    end
    else Result := Result + '<span aria-hidden="true" class="materialCheckBox' + IfThen(Finished, ' is-checked', '') + '"></span>';
    Result := Result + IfThen(Sortable and Handles, '<span class="fa fa-arrows checklistitem-handle" title="' +
      HtmlAttr(Words.Text('move-scope', 'Move')) + '"></span>', '') + '<span class="item-title">' + E(Row[3]) + '</span></div>';
  end;
  if ChecklistId <> '' then Result := Result + IfThen(Folded, '</div>', '</div></div>');
end;

function MinicardCardKey(const Key, Number: string): string;
var i: Integer;
begin
  if Number = '' then Exit('');
  Result := '#' + Number;
  if (Length(Key) < 2) or (Length(Key) > 10) or not (Key[1] in ['A'..'Z']) then Exit;
  for i := 2 to Length(Key) do
    if not (Key[i] in ['A'..'Z', '0'..'9']) then Exit;
  Result := Key + '-' + Number;
end;

function LinkedMinicardKey(Db: TWLDb; const UserId, BoardId, CardId: string): string;
var TargetBoard, TargetCard: string; Rows: TWLRows;
begin
  Result := '';
  if not ViewCardSource(Db, BoardId, CardId, TargetBoard, TargetCard) then Exit;
  if not (BoardCanRead(Db, UserId, TargetBoard) or
    (AssignedOnlyMember(Db, UserId, TargetBoard) and CardAssignedTo(Db, UserId, TargetBoard, TargetCard))) then Exit;
  Rows := Db.Query('SELECT COALESCE(json_extract(b.settings_json,''$.key''),''''),COALESCE(c.cardNumber,'''') ' +
    'FROM cards c JOIN boards b ON b.id=c.boardId WHERE c.id=' + QuotedStr(TargetCard) +
    ' AND c.boardId=' + QuotedStr(TargetBoard) + ';');
  if Length(Rows) = 1 then Result := MinicardCardKey(Rows[0][0], Rows[0][1]);
end;

function MinicardDuration(const Value: string): string;
var Hours: Double; Seconds: Int64;
  procedure UnitPart(Divisor: Int64; const Suffix: string);
  begin
    if Seconds >= Divisor then Result := Result + IntToStr(Seconds div Divisor) + Suffix;
    Seconds := Seconds mod Divisor;
  end;
begin
  Result := '';
  if not TryStrToFloat(Value, Hours, DefaultFormatSettings) or IsNan(Hours) or (Hours <= 0) or (Hours > 1E12) then Exit;
  Seconds := Trunc(Hours * 3600 + 0.5);
  UnitPart(86400, 'd');
  UnitPart(3600, 'h');
  UnitPart(60, 'm');
  if (Seconds <> 0) or (Result = '') then Result := Result + IntToStr(Seconds) + 's';
end;

function MinicardAttachments(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId, LinkedId: string; CountOnly: Boolean): string;
var SourceBoard, SourceCard, Filter, Total: string; Names: TWLRows; Row: TWLRow;
begin
  Result := '';
  SourceBoard := BoardId;
  SourceCard := CardId;
  if LinkedId <> '' then
  begin
    if not ViewCardSource(Db, BoardId, CardId, SourceBoard, SourceCard) then Exit;
    if not (BoardCanRead(Db, UserId, SourceBoard) or
      (AssignedOnlyMember(Db, UserId, SourceBoard) and CardAssignedTo(Db, UserId, SourceBoard, SourceCard))) then Exit;
  end;
  Filter := ' FROM attachments WHERE boardId=' + QuotedStr(SourceBoard) + ' AND cardId=' +
    QuotedStr(SourceCard) + ' AND ' + LiveAttachmentSQL(Db);
  if CountOnly then
  begin
    Names := Db.Query('SELECT COUNT(*)' + Filter + ';');
    if Length(Names) = 0 then Exit;
    Total := Names[0][0];
    if (Total <> '') and (Total <> '0') then
      Result := '<div class="badge minicard-attachment-count" title="' +
        HtmlAttr(Words.Text('attachment-count', 'Attachment count')) +
        '"><span class="badge-icon"><i class="fa fa-paperclip"></i></span><span class="badge-text">' +
        E(Total) + '</span></div>';
    Exit;
  end;
  Names := Db.Query('SELECT COALESCE(name,'''')' + Filter + ' ORDER BY createdAt DESC,id DESC LIMIT 5;');
  for Row in Names do
    if Row[0] <> '' then
      Result := Result + '<div class="minicard-attachment-name"><i class="fa fa-paperclip" aria-hidden="true"></i> ' +
        E(Row[0]) + '</div>';
end;

function MinicardDependencies(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId, LinkedId: string): string;
var SourceBoard, SourceCard, Color, Icon, TargetFilter: string; Rows: TWLRows; Ch: Char;
begin
  Result := '';
  SourceBoard := BoardId;
  SourceCard := CardId;
  if LinkedId <> '' then
  begin
    if not ViewCardSource(Db, BoardId, CardId, SourceBoard, SourceCard) then Exit;
    if not (BoardCanRead(Db, UserId, SourceBoard) or
      (AssignedOnlyMember(Db, UserId, SourceBoard) and CardAssignedTo(Db, UserId, SourceBoard, SourceCard))) then Exit;
  end;
  TargetFilter := '';
  if not BoardCanRead(Db, UserId, SourceBoard) then
    TargetFilter := ' AND EXISTS(SELECT 1 FROM card_assignees a WHERE a.cardId=target.id AND a.userId=' +
      QuotedStr(UserId) + ')';
  Rows := Db.Query('SELECT d.color,d.icon FROM card_dependencies d JOIN cards target ON target.id=d.targetCardId ' +
    'WHERE d.cardId=' + QuotedStr(SourceCard) + ' AND target.boardId=' + QuotedStr(SourceBoard) +
    ' AND target.deletedAt IS NULL' + TargetFilter + ' ORDER BY d.targetCardId,d.type;');
  if Length(Rows) = 0 then Exit;
  Color := NormalizeHex(Rows[0][0]);
  if Color = '' then Color := '#eb144c';
  Icon := Rows[0][1];
  for Ch in Icon do
    if not (Ch in ['a'..'z', '0'..'9', '-']) then begin Icon := ''; Break; end;
  if Icon = '' then Icon := 'link';
  Result := '<div class="badge badge-state-image-only minicard-dependencies" title="' +
    HtmlAttr(Words.Text('card-dependencies', 'Dependencies')) + '"><span class="badge-icon" style="color:' + Color +
    '"><i class="fa fa-' + Icon + '"></i></span><span class="badge-text">' + IntToStr(Length(Rows)) + '</span></div>';
end;

function MinicardSourceLink(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId, CardType, LinkedId: string): string;
var SourceBoard, SourceCard, Url, Icon, Caption: string; Rows: TWLRows;
begin
  Result := '';
  if LinkedId = '' then Exit;
  SourceCard := '';
  if CardType = 'cardType-linkedCard' then
  begin
    if not ViewCardSource(Db, BoardId, CardId, SourceBoard, SourceCard) then Exit;
    if not (BoardCanRead(Db, UserId, SourceBoard) or
      (AssignedOnlyMember(Db, UserId, SourceBoard) and CardAssignedTo(Db, UserId, SourceBoard, SourceCard))) then Exit;
    Icon := 'fa-id-card';
  end
  else if CardType = 'cardType-linkedBoard' then
  begin
    SourceBoard := LinkedId;
    if not (BoardCanRead(Db, UserId, SourceBoard) or AssignedOnlyMember(Db, UserId, SourceBoard)) then Exit;
    Icon := 'fa-folder';
  end
  else Exit;
  Rows := Db.Query('SELECT slug FROM boards WHERE id=' + QuotedStr(SourceBoard) + ' AND archived=0;');
  if Length(Rows) = 0 then Exit;
  if SourceCard = '' then Url := BoardRoute(SourceBoard, Rows[0][0])
  else Url := CardRoute(SourceBoard, Rows[0][0], SourceCard);
  Caption := HtmlAttr(Words.Text('card-settings-linked-card', 'Linked card'));
  Result := '<a class="js-linked-link" href="' + HtmlAttr(Url) + '" title="' + Caption + '" aria-label="' + Caption +
    '"><span class="linked-icon"><i class="fa ' + Icon + '" aria-hidden="true"></i></span></a>';
end;

function MinicardLabels(Db: TWLDb; const UserId, BoardId, CardId, LinkedId: string; ShowText: Boolean): string;
var SourceBoard, SourceCard: string; Rows: TWLRows; Row: TWLRow;
begin
  Result := '';
  SourceBoard := BoardId;
  SourceCard := CardId;
  if LinkedId <> '' then
  begin
    if not ViewCardSource(Db, BoardId, CardId, SourceBoard, SourceCard) then Exit;
    if not (BoardCanRead(Db, UserId, SourceBoard) or
      (AssignedOnlyMember(Db, UserId, SourceBoard) and CardAssignedTo(Db, UserId, SourceBoard, SourceCard))) then Exit;
  end;
  Rows := Db.Query('SELECT COALESCE(l.name,''''),l.color FROM card_labels c JOIN board_labels l ON l.id=c.labelId AND l.boardId=' +
    QuotedStr(SourceBoard) + ' WHERE c.cardId=' + QuotedStr(SourceCard) + ';');
  if Length(Rows) = 0 then Exit;
  Result := '<div class="minicard-labels">';
  for Row in Rows do
    Result := Result + '<span class="card-label card-label-' + HtmlAttr(Row[1]) + '" title="' + HtmlAttr(Row[0]) +
      '">' + IfThen(ShowText, E(Row[0]), '') + '</span>';
  Result := Result + '</div>';
end;

function MinicardStickers(Db: TWLDb; const UserId, BoardId, CardId, LinkedId: string): string;
var SourceBoard, SourceCard, Icon, Name, Highlight: string; Rows: TWLRows; Row: TWLRow;
  function ClassToken(const Value: string): Boolean;
  var Ch: Char;
  begin
    if (Value = '') or (Length(Value) > 40) then Exit(False);
    for Ch in Value do if not (Ch in ['a'..'z', '0'..'9', '-']) then Exit(False);
    Result := True;
  end;
begin
  Result := '';
  SourceBoard := BoardId;
  SourceCard := CardId;
  if LinkedId <> '' then
  begin
    if not ViewCardSource(Db, BoardId, CardId, SourceBoard, SourceCard) then Exit;
    if not (BoardCanRead(Db, UserId, SourceBoard) or
      (AssignedOnlyMember(Db, UserId, SourceBoard) and CardAssignedTo(Db, UserId, SourceBoard, SourceCard))) then Exit;
  end;
  Rows := Db.Query('SELECT j.value FROM cards c,json_each(CASE WHEN json_valid(c.extra_json) THEN ' +
    'c.extra_json ELSE ''{}'' END,''$.stickers'') j WHERE c.id=' + QuotedStr(SourceCard) +
    ' AND c.boardId=' + QuotedStr(SourceBoard) + ' AND j.type=''object'' ORDER BY j.key;');
  for Row in Rows do
  begin
    with TJSONObject(GetJSON(Row[0])) do
    try
      Icon := Get('icon', '');
      Name := Get('name', '');
      Highlight := Get('highlight', '');
    finally
      Free;
    end;
    if not ClassToken(Icon) then Continue;
    if Name = '' then Name := Icon;
    Result := Result + '<span class="badge-icon minicard-sticker" title="' + HtmlAttr(Name) +
      '"><i class="fa fa-' + Icon + IfThen(ClassToken(Highlight), ' sticker-' + Highlight, '') + '"></i></span>';
  end;
  if Result <> '' then Result := '<div class="badge badge-state-image-only minicard-stickers">' + Result + '</div>';
end;

function MinicardParentPath(Db: TWLDb; const UserId, CardId, ParentId: string; FullPath: Boolean): string;
var NextId: string; Rows: TWLRows; Seen: TStringList;
begin
  Result := '';
  NextId := ParentId;
  Seen := TStringList.Create;
  try
    Seen.CaseSensitive := True;
    Seen.Add(CardId);
    while (NextId <> '') and (Seen.IndexOf(NextId) < 0) do
    begin
      Seen.Add(NextId);
      Rows := Db.Query('SELECT c.title,c.boardId,c.parentId FROM cards c JOIN boards b ON b.id=c.boardId ' +
        'WHERE c.id=' + QuotedStr(NextId) + ' AND c.deletedAt IS NULL AND b.archived=0;');
      if Length(Rows) <> 1 then Break;
      if not (BoardCanRead(Db, UserId, Rows[0][1]) or
        (AssignedOnlyMember(Db, UserId, Rows[0][1]) and CardAssignedTo(Db, UserId, Rows[0][1], NextId))) then Break;
      if Result = '' then Result := Rows[0][0]
      else Result := Rows[0][0] + ' > ' + Result;
      if not FullPath then Break;
      NextId := Rows[0][2];
    end;
  finally
    Seen.Free;
  end;
end;

function MinicardSubtaskProgress(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId, LinkedId: string): string;
var SourceBoard, SourceCard: string; Rows: TWLRows; Row: TWLRow; Done, Total: Integer;
begin
  Result := '';
  SourceBoard := BoardId;
  SourceCard := CardId;
  if LinkedId <> '' then
  begin
    if not ViewCardSource(Db, BoardId, CardId, SourceBoard, SourceCard) then Exit;
    if not (BoardCanRead(Db, UserId, SourceBoard) or
      (AssignedOnlyMember(Db, UserId, SourceBoard) and CardAssignedTo(Db, UserId, SourceBoard, SourceCard))) then Exit;
  end;
  Rows := Db.Query('SELECT c.id,c.boardId,CASE WHEN c.archived=1 OR c.dueComplete=1 THEN 1 ELSE 0 END ' +
    'FROM cards c JOIN boards b ON b.id=c.boardId WHERE ' + SubtaskParentSql(SourceCard, 'c.') +
    ' AND c.deletedAt IS NULL AND b.archived=0;');
  Done := 0;
  Total := 0;
  for Row in Rows do
    if BoardCanRead(Db, UserId, Row[1]) or
       (AssignedOnlyMember(Db, UserId, Row[1]) and CardAssignedTo(Db, UserId, Row[1], Row[0])) then
    begin
      Inc(Total);
      if Row[2] = '1' then Inc(Done);
    end;
  if Total > 0 then
    Result := '<div class="badge minicard-subtask-progress" title="' + HtmlAttr(Words.Text('subtasks', 'Subtasks')) +
      '"><span class="badge-icon"><i class="fa fa-globe"></i></span><span class="badge-text check-list-text">' +
      IntToStr(Done) + '/' + IntToStr(Total) + '</span></div>';
end;

function CardRiskMarkup(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId: string; Opened: Boolean): string;
var SourceBoard, SourceCard, Visible, Caption, Text: string;
    Rows, Lists: TWLRows;
    Input: TMinicardRiskInput;
    Reason: TMinicardRiskReason;
    i: Integer;
begin
  Result := '';
  if Opened and not BoardSettingFlag(Db, BoardId, 'allowsAtRiskOnCard', True) then Exit;
  if not ViewCardSource(Db, BoardId, CardId, SourceBoard, SourceCard) then Exit;
  if not (BoardCanRead(Db, UserId, SourceBoard) or
    (AssignedOnlyMember(Db, UserId, SourceBoard) and CardAssignedTo(Db, UserId, SourceBoard, SourceCard))) then Exit;
  Rows := Db.Query('SELECT c.dueAt,c.dateLastActivity,c.modifiedAt,c.listId,COALESCE(l.swimlaneId,'''') ' +
    'FROM cards c LEFT JOIN lists l ON l.id=c.listId WHERE c.id=' + QuotedStr(SourceCard) +
    ' AND c.boardId=' + QuotedStr(SourceBoard) + ' AND c.archived=0 AND c.deletedAt IS NULL ' +
    'AND COALESCE(c.dueComplete,0)=0 AND COALESCE(c.endAt,'''')='''';');
  if Length(Rows) = 0 then Exit;
  Input := Default(TMinicardRiskInput);
  Input.NowUTC := LocalTimeToUniversal(Now);
  Input.HasDue := TryISO8601ToDate(Rows[0][0], Input.DueUTC, True);
  Input.HasLastActivity := TryISO8601ToDate(Rows[0][1], Input.LastActivityUTC, True);
  if not Input.HasLastActivity then
    Input.HasLastActivity := TryISO8601ToDate(Rows[0][2], Input.LastActivityUTC, True);
  if Input.HasLastActivity and (Input.NowUTC - Input.LastActivityUTC >= 14) then
  begin
    Lists := Db.Query('SELECT id FROM lists WHERE boardId=' + QuotedStr(SourceBoard) +
      ' AND archived=0 AND deletedAt IS NULL AND COALESCE(swimlaneId,'''')=' + QuotedStr(Rows[0][4]) + ' ORDER BY sort,id;');
    for i := 1 to High(Lists) - 1 do
      if Lists[i][0] = Rows[0][3] then Input.MiddleList := True;
  end;
  if Input.HasDue and (Input.DueUTC >= Input.NowUTC) and (Input.DueUTC - Input.NowUTC <= 2) then
  begin
    Rows := Db.Query('SELECT COUNT(*),COALESCE(SUM(i.isFinished=1),0) FROM checklist_items i ' +
      'JOIN checklists l ON l.id=i.checklistId WHERE l.cardId=' + QuotedStr(SourceCard) + ';');
    if Length(Rows) > 0 then
    begin
      Input.ChecklistTotal := StrToIntDef(Rows[0][0], 0);
      Input.ChecklistDone := StrToIntDef(Rows[0][1], 0);
    end;
  end;
  Visible := '';
  if not BoardCanRead(Db, UserId, SourceBoard) then
    Visible := ' AND EXISTS(SELECT 1 FROM card_assignees a WHERE a.cardId=c.id AND a.userId=' +
      QuotedStr(UserId) + ')';
  Rows := Db.Query('SELECT c.title FROM card_dependencies d JOIN cards c ON c.id=d.targetCardId ' +
    'WHERE d.cardId=' + QuotedStr(SourceCard) + ' AND d.type=''is-blocked-by'' AND c.boardId=' +
    QuotedStr(SourceBoard) + ' AND c.deletedAt IS NULL AND c.archived=0 AND COALESCE(c.dueComplete,0)=0 ' +
    'AND COALESCE(c.endAt,'''')=''''' + Visible + ' ORDER BY d.rowid;');
  Input.OpenBlockerCount := Length(Rows);
  for i := 0 to High(Rows) do
  begin
    if i > 0 then Input.OpenBlockerTitles := Input.OpenBlockerTitles + ', ';
    Input.OpenBlockerTitles := Input.OpenBlockerTitles + Rows[i][0];
  end;
  if Opened then
  begin
    Rows := Db.Query('SELECT COUNT(*) FROM activities a JOIN lists destination ON destination.id=a.listId ' +
      'JOIN lists origin ON origin.id=json_extract(CASE WHEN json_valid(a.data_json) THEN a.data_json ELSE ''{}'' END,''$.oldListId'') ' +
      'WHERE a.activityType=''moveCard'' AND a.cardId=' + QuotedStr(SourceCard) + ' AND a.boardId=' + QuotedStr(SourceBoard) +
      ' AND origin.boardId=a.boardId AND destination.boardId=a.boardId AND origin.archived=0 AND destination.archived=0 ' +
      'AND origin.deletedAt IS NULL AND destination.deletedAt IS NULL AND (destination.sort,destination.id)<(origin.sort,origin.id);');
    if Length(Rows) = 1 then Input.BackMoves := StrToIntDef(Rows[0][0], 0);
  end;
  Caption := '';
  for Reason in MinicardRisk(Input) do
  begin
    case Reason.Key of
      'at-risk-reason-overdue': Text := Words.Text('at-risk-reason-overdue', 'overdue');
      'at-risk-reason-due-soon': Text := Words.Text('at-risk-reason-due-soon', 'due within two days with less than half of its checklist done');
      'at-risk-reason-blocked': Text := StringReplace(Words.Text('at-risk-reason-blocked', 'blocked by __card__'), '__card__', Reason.Value, [rfReplaceAll]);
      'at-risk-reason-sent-back': Text := StringReplace(Words.Text('at-risk-reason-sent-back', 'moved back __count__ times'), '__count__', Reason.Value, [rfReplaceAll]);
      'at-risk-reason-idle': Text := StringReplace(Words.Text('at-risk-reason-idle', 'no activity for __days__ days'), '__days__', Reason.Value, [rfReplaceAll]);
    end;
    if Caption <> '' then Caption := Caption + '; ';
    Caption := Caption + Text;
  end;
  if Caption = '' then Exit;
  if Opened then
    Result := '<div class="card-details-at-risk js-card-at-risk"><i class="fa fa-exclamation-triangle" aria-hidden="true"></i> ' +
      E(Words.Text('at-risk', 'At risk') + ': ' + Caption) + '</div>'
  else
    Result := '<div class="badge badge-state-image-only minicard-at-risk js-minicard-at-risk" title="' +
      HtmlAttr(Caption) + '"><span class="badge-icon"><i class="fa fa-exclamation-triangle" aria-hidden="true"></i></span></div>';
end;

function ViewForecast(Db: TWLDb; const UserId, BoardId, CardId: string; var Shows: TMinicardShows;
  out Forecast: TCardForecast; out Enough: Boolean): Boolean;
var SourceBoard, SourceCard: string; Rows: TWLRows;
    Card: TForecastCard; i: Integer;
begin
  Result := False;
  Enough := False;
  if (UserId = '') or not ViewCardSource(Db, BoardId, CardId, SourceBoard, SourceCard) then Exit;
  if not (BoardCanRead(Db, UserId, SourceBoard) or
    (AssignedOnlyMember(Db, UserId, SourceBoard) and CardAssignedTo(Db, UserId, SourceBoard, SourceCard))) then Exit;
  Rows := Db.Query('SELECT c.startAt,c.createdAt FROM cards c WHERE c.id=' + QuotedStr(SourceCard) +
    ' AND c.boardId=' + QuotedStr(SourceBoard) + ' AND c.archived=0 AND c.deletedAt IS NULL ' +
    'AND COALESCE(c.dueComplete,0)=0 AND COALESCE(c.endAt,'''')='''';');
  if Length(Rows) = 0 then Exit;
  Card := Default(TForecastCard);
  if not TryISO8601ToDate(Rows[0][0], Card.Started, True) then Card.Started := 0;
  if not TryISO8601ToDate(Rows[0][1], Card.Created, True) then Card.Created := 0;
  i := 0;
  while (i < Length(Shows.ForecastHistory)) and (Shows.ForecastHistory[i].BoardId <> SourceBoard) do Inc(i);
  if i = Length(Shows.ForecastHistory) then
  begin
    SetLength(Shows.ForecastHistory, i + 1);
    Shows.ForecastHistory[i].BoardId := SourceBoard;
    Shows.ForecastHistory[i].Samples := LoadForecastSamples(Db, SourceBoard, UserId,
      AssignedOnlyMember(Db, UserId, SourceBoard), Shows.ForecastNow);
  end;
  if (Card.Started = 0) and (Card.Created = 0) then Exit;
  Enough := ForecastForCard(Card, Shows.ForecastHistory[i].Samples, Shows.ForecastNow, Forecast);
  Result := True;
end;

function ForecastDateText(Value: TDateTime): string;
begin
  Result := FormatShownDate(Copy(DateToISO8601(Value, True), 1, 10), ViewDateFormat);
end;

function ForecastCaption(Words: TWLTranslator; const Forecast: TCardForecast): string;
begin
  Result := Words.Text('forecast-done', '50 % by __p50__, 85 % by __p85__');
  Result := StringReplace(Result, '__p50__', ForecastDateText(Forecast.P50), [rfReplaceAll]);
  Result := StringReplace(Result, '__p85__', ForecastDateText(Forecast.P85), [rfReplaceAll]);
end;

function MinicardForecastBadge(Db: TWLDb; Words: TWLTranslator;
  const UserId, BoardId, CardId: string; var Shows: TMinicardShows): string;
var Forecast: TCardForecast; Enough: Boolean;
begin
  Result := '';
  if not ViewForecast(Db, UserId, BoardId, CardId, Shows, Forecast, Enough) or not Enough then Exit;
  Result := '<div class="badge minicard-forecast js-minicard-forecast" title="' + HtmlAttr(ForecastCaption(Words, Forecast)) +
    '"><span class="badge-icon"><i class="fa fa-line-chart" aria-hidden="true"></i></span>' +
    '<span class="badge-text">' + E(ForecastDateText(Forecast.P85)) + '</span></div>';
end;

function CardForecastRow(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId: string;
  var Shows: TMinicardShows): string;
var Forecast: TCardForecast; Enough: Boolean;
begin
  Result := '';
  if not Shows.ForecastOnCard or not ViewForecast(Db, UserId, BoardId, CardId, Shows, Forecast, Enough) then Exit;
  Result := '<div class="card-details-item card-details-forecast js-card-forecast"><h3 class="card-details-item-title">' +
    '<i class="fa fa-line-chart" aria-hidden="true"></i> ' + E(Words.Text('forecast', 'Forecast')) + '</h3>';
  if Enough then Result := Result + '<span class="card-details-forecast-text">' + E(ForecastCaption(Words, Forecast))
  else Result := Result + '<span class="card-details-forecast-text quiet">' +
    E(Words.Text('forecast-not-enough', 'Not enough finished cards to forecast'));
  Result := Result + '</span></div>';
end;

function MinicardBadges(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId: string; Writable: Boolean; var Shows: TMinicardShows; const RuleButtons: string;
  const Dates: array of string; const Extra: array of string; PlainLinks, PlainSource: Boolean; const Scrum, IssueBadge, LinkedId, SortNumber, LaneTitle, LabelMarkup, FieldMarkup, ListTitle, CardKind, FlowCount, PomodoroCount:string): string;
const
  Kinds: array[0..3] of string = ('received', 'start', 'due', 'end');
  Icons: array[0..3] of string = ('fa-sign-out', 'fa-hourglass-start', 'fa-clock-o', 'fa-hourglass-end');
  Captions: array[0..3] of string = ('Received', 'Start', 'Due', 'End');
  Titles: array[0..3] of string = ('editCardReceivedDatePopup-title', 'editCardStartDatePopup-title',
    'editCardDueDatePopup-title', 'editCardEndDatePopup-title');
  TitleCaptions: array[0..3] of string = ('Change received date', 'Change start date', 'Change due date', 'Change end date');
  Defaults: array[0..3] of string = ('now', 'now', '17:00', 'now');
var R, Source: TWLRows; i, n, Mark: Integer; Line, Shown, Label_, Cls, CommentBoard, CommentCard, ChecklistBoard, ChecklistCard, PeopleBoard, RequesterText, RequesterIDs, AssignerText, AssignerIDs, Hours, Overtime, CreatorID: string; Pieces: TSectionBodies; Places: TStringArray; Vote: TCardVote; Poker: TCardPoker;
  // What was drawn since Mark is the piece Key: kept aside, put back in the
  // Minicard pane's order at the end.
  procedure Piece(const Key: string);
  begin
    PutSection(Pieces, Key, Copy(Result, Mark + 1, MaxInt));
    SetLength(Result, Mark);
  end;
begin
  Result := '';
  Pieces := nil;
  Mark := 0;
  if not Shows.LabelsAbove then Result := Result + LabelMarkup;
  Piece('labels');
  if FieldMarkup <> '' then Result := Result + '<div class="minicard-custom-fields">' + FieldMarkup + '</div>';
  Piece('customFields');
  if Shows.Dependencies then Result := Result + MinicardDependencies(Db, Words, UserId, BoardId, CardId, LinkedId);
  Piece('dependencies');
  if Shows.SortingNumber then
    Result := Result + '<div class="badge"><span class="badge-icon"><i class="fa fa-sort-numeric-asc"></i></span>' +
      '<span class="badge-text check-list-sort">' + E(SortNumber) + '</span></div>';
  Piece('cardSortingByNumber');
  Result := Result + RuleButtons;
  Piece('cardButtons');
  if Shows.SwimlaneName then
  begin
    Line := LaneTitle;
    if LinkedId <> '' then
    begin
      Line := '';
      if ViewCardSource(Db, BoardId, CardId, CommentBoard, CommentCard) and
        (BoardCanRead(Db, UserId, CommentBoard) or
          (AssignedOnlyMember(Db, UserId, CommentBoard) and CardAssignedTo(Db, UserId, CommentBoard, CommentCard))) then
      begin
        R := Db.Query('SELECT l.title FROM swimlanes l JOIN cards c ON c.swimlaneId=l.id AND c.boardId=l.boardId ' +
          'WHERE c.id=' + QuotedStr(CommentCard) + ' AND l.boardId=' + QuotedStr(CommentBoard) +
          ' AND l.archived=0 AND l.deletedAt IS NULL;');
        if Length(R) > 0 then Line := R[0][0];
      end;
    end;
    if Line <> '' then Result := Result +
      '<div class="minicard-swimlane-name"><i class="fa fa-list-alt"></i> ' + E(Line) + '</div>';
  end;
  Piece('swimlaneName');
  if ListTitle <> '' then
    Result := Result + '<div class="minicard-list-name"><i class="fa fa-list"></i> ' + E(ListTitle) + '</div>';
  Piece('showLists');
  Line := '';
  for n := 0 to High(Shows.DateOrder) do
  begin
    if (Shows.DateOrder[n] = 'atRisk') and Shows.AtRisk then
      Line := Line + CardRiskMarkup(Db, Words, UserId, BoardId, CardId, False);
    if (Shows.DateOrder[n] = 'forecast') and Shows.Forecast then
      Line := Line + MinicardForecastBadge(Db, Words, UserId, BoardId, CardId, Shows);
    i := IndexStr(Shows.DateOrder[n], Kinds);
    if (i >= 0) and Shows.Dates[i] and (Dates[i] <> '') then
    begin
      Label_ := Words.Text('card-' + Kinds[i], Captions[i]);
      Shown := FormatShownDate(Dates[i], ViewDateFormat);
      Cls := 'badge card-date minicard-date minicard-date-' + Kinds[i] + ' date ' + Kinds[i] + '-date';
      if Shows.SetDates then
        Line := Line + '<a class="' + Cls + ' js-edit-date js-' + Kinds[i] + '-date" href="#" title="' + HtmlAttr(Label_) +
          '" data-url="' + HtmlAttr('/b/' + HTTPEncode(BoardId) + '/cards/' + HTTPEncode(CardId) + '/dates/' + Kinds[i]) +
          '" data-date="' + HtmlAttr(Dates[i]) + '" data-default-time="' + Defaults[i] + '" data-title="' +
          HtmlAttr(Words.Text(Titles[i], TitleCaptions[i])) + '">'
      else
        Line := Line + '<span class="' + Cls + '" title="' + HtmlAttr(Label_) + '">';
      Line := Line + '<i class="fa ' + Icons[i] + '"></i> <time datetime="' + HtmlAttr(Dates[i]) + '">' + E(Shown) + '</time>' + IsoWeekBadge(Dates[i]) +
        IfThen(Shows.SetDates, '</a>', '</span>');
    end;
  end;
  if Line <> '' then Result := Result + '<div class="dates">' + Line + '</div>';
  Piece('dates');
  if Shows.Members then
  begin
    R := Db.Query('SELECT u.username FROM card_members c JOIN users u ON u.id=c.userId WHERE c.cardId=' + QuotedStr(CardId) +
      ' ORDER BY u.username;');
    if Length(R) > 0 then
    begin
      Result := Result + '<div class="minicard-members js-minicard-members">';
      for i := 0 to High(R) do
        Result := Result + '<span class="member" title="' + HtmlAttr(R[i][0]) + '">' + E(UpperCase(Copy(R[i][0], 1, 2))) + '</span>';
      Result := Result + '</div>';
    end;
  end;
  Piece('members');
  // WeKan's minicard assignees: an avatar each, their name its title.
  if Shows.Assignees then
  begin
    R := Db.Query('SELECT COALESCE(NULLIF(CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.fullname'') END,''''),u.username),' +
      'COALESCE(CASE WHEN json_valid(u.profile_json) THEN json_extract(u.profile_json,''$.initials'') END,'''') ' +
      'FROM card_assignees c JOIN users u ON u.id=c.userId WHERE c.cardId=' + QuotedStr(CardId) + ' ORDER BY u.username;');
    if Length(R) > 0 then
    begin
      Result := Result + '<div class="minicard-assignees js-minicard-assignees">';
      for i := 0 to High(R) do
        Result := Result + '<span class="member" title="' + HtmlAttr(R[i][0]) + '">' + E(PersonInitials(R[i][1], R[i][0])) + '</span>';
      Result := Result + '</div>';
    end;
  end;
  Piece('assignees');
  ChecklistBoard := BoardId;
  ChecklistCard := CardId;
  if LinkedId <> '' then
    if not ViewCardSource(Db, BoardId, CardId, ChecklistBoard, ChecklistCard) or
      not (BoardCanRead(Db, UserId, ChecklistBoard) or
        (AssignedOnlyMember(Db, UserId, ChecklistBoard) and CardAssignedTo(Db, UserId, ChecklistBoard, ChecklistCard))) then
      ChecklistCard := '';
  if Shows.ChecklistCount and (ChecklistCard <> '') then
  begin
    R := Db.Query('SELECT COUNT(i.id),COALESCE(SUM(CASE WHEN i.isFinished=1 THEN 1 ELSE 0 END),0) ' +
      'FROM checklists l LEFT JOIN checklist_items i ON i.checklistId=l.id AND i.cardId=l.cardId ' +
      'WHERE l.cardId=' + QuotedStr(ChecklistCard) + ' AND (l.boardId IS NULL OR l.boardId=' + QuotedStr(ChecklistBoard) + ') ' +
      'HAVING COUNT(l.id)>0;');
    if Length(R) > 0 then
      Result := Result + '<div class="badge' + IfThen((R[0][0] <> '0') and (R[0][0] = R[0][1]), ' is-finished', '') +
        '" title="' + HtmlAttr(Words.Text('checklists', 'Checklists')) + '"><span class="badge-icon">' +
        '<i class="fa fa-check-square-o"></i></span><span class="badge-text check-list-text">' +
        E(R[0][1]) + '/' + E(R[0][0]) + '</span></div>';
  end;
  Piece('checklistCount');
  if Shows.Subtasks then Result := Result + MinicardSubtaskProgress(Db, Words, UserId, BoardId, CardId, LinkedId);
  Piece('subtasks');
  if ChecklistCard <> '' then
    Result := Result + MinicardChecklists(Db, Words, UserId, ChecklistBoard, ChecklistCard, CardId,
      Writable and (LinkedId = ''), Shows.ChecklistTitle, Shows.ChecklistDue);
  Piece('checklists');
  // Requested By, its location, its last activity and the description's
  // badge, as Card Settings shows them on the minicard (board.pug).
  // Extra, from the board's cards query: requestedBy, description,
  // dateLastActivity, locationName, the locations and the picked requesters.
  if Length(Extra) = 11 then
  begin
    SetLength(R, 1);
    SetLength(R[0], 5);
    for i := 0 to 4 do R[0][i] := Extra[i];
    PeopleBoard := BoardId;
    RequesterText := R[0][0]; RequesterIDs := Extra[5];
    AssignerText := Extra[6]; AssignerIDs := Extra[7];
    Hours := Extra[8]; Overtime := Extra[9]; CreatorID := Extra[10];
    if (Shows.RequestedBy or Shows.AssignedBy or Shows.SpentTime or Shows.Creator) and (LinkedId <> '') then
    begin
      RequesterText := ''; RequesterIDs := '[]';
      AssignerText := ''; AssignerIDs := '[]';
      Hours := ''; Overtime := ''; CreatorID := '[]';
      Source := Db.Query('SELECT c.boardId,COALESCE(c.requestedBy,''''),COALESCE(c.assignedBy,''''), ' +
        'CASE WHEN json_valid(c.extra_json) AND json_type(c.extra_json,''$.requesters'')=''array'' THEN ' +
        'json_extract(c.extra_json,''$.requesters'') ELSE ''[]'' END, ' +
        'CASE WHEN json_valid(c.extra_json) AND json_type(c.extra_json,''$.assigners'')=''array'' THEN ' +
        'json_extract(c.extra_json,''$.assigners'') ELSE ''[]'' END ' +
        ',COALESCE(c.spentTime,''''),COALESCE(c.isOvertime,0),json_array(c.userId) ' +
        'FROM cards c JOIN boards b ON b.id=c.boardId WHERE c.id=' + QuotedStr(LinkedId) +
        ' AND b.archived=0 AND c.archived=0 AND c.deletedAt IS NULL AND c.type=''cardType-card'';');
      if (Length(Source) = 1) and (BoardCanRead(Db, UserId, Source[0][0]) or
        (AssignedOnlyMember(Db, UserId, Source[0][0]) and CardAssignedTo(Db, UserId, Source[0][0], LinkedId))) then
      begin
        PeopleBoard := Source[0][0];
        RequesterText := Source[0][1]; RequesterIDs := Source[0][3];
        AssignerText := Source[0][2]; AssignerIDs := Source[0][4];
        Hours := Source[0][5]; Overtime := Source[0][6]; CreatorID := Source[0][7];
      end;
    end;
    if Shows.RequestedBy then
    begin
      Line := MinicardPeople(Db, PeopleBoard, RequesterIDs, 'requester');
      if (Line <> '') or (RequesterText <> '') then
        Result := Result + '<div class="minicard-requested-by" title="' + HtmlAttr(Words.Text('requested-by', 'Requested By')) +
          '"><i class="fa fa-shopping-cart"></i>' + Line + IfThen(RequesterText <> '', '<span>' + E(RequesterText) + '</span>', '') + '</div>';
    end;
    Piece('requestedBy');
    if Shows.AssignedBy then
    begin
      Line := MinicardPeople(Db, PeopleBoard, AssignerIDs, 'assigner');
      if (Line <> '') or (AssignerText <> '') then
        Result := Result + '<div class="minicard-assigned-by" title="' + HtmlAttr(Words.Text('assigned-by', 'Assigned By')) +
          '"><i class="fa fa-user-plus"></i>' + Line + IfThen(AssignerText <> '', '<span>' + E(AssignerText) + '</span>', '') + '</div>';
    end;
    Piece('assignedBy');
    if Shows.Creator then
    begin
      Line := MinicardPeople(Db, PeopleBoard, CreatorID, 'creator-avatar');
      if Line <> '' then Result := Result + '<div class="minicard-creator">' + Line + '</div>';
    end;
    Piece('creator');
    if Shows.SpentTime then
    begin
      Line := MinicardDuration(Hours);
      if Line <> '' then
        Result := Result + '<div class="date"><span class="card-time ' +
          IfThen(Overtime = '1', 'card-label-red', 'card-label-green') + '" title="' +
          HtmlAttr(Words.Text('time', 'Time')) + '"><i class="fa fa-clock-o"></i> ' + E(Line) + '</span></div>';
    end;
    Piece('spentTime');
  if Shows.Flowtime and (FlowCount <> '') then
    Result := Result + '<div class="badge minicard-flowtime" title="' + HtmlAttr(Words.Text('flowtime', 'Flowtime')) +
      '"><span class="badge-icon"><i class="fa fa-bolt" aria-hidden="true"></i></span><span class="badge-text">' +
      E(StringReplace(Words.Text('flow-interruptions', '%s interruptions'), '%s', FlowCount, [rfReplaceAll])) + '</span></div>';
  Piece('flowtime');
  if Shows.Pomodoro and (PomodoroCount <> '') then
    Result := Result + '<div class="badge minicard-pomodoro" title="' + HtmlAttr(Words.Text('pomodoro', 'Pomodoro')) +
      '"><span class="badge-icon"><i class="fa fa-clock-o" aria-hidden="true"></i></span><span class="badge-text">' +
      E(StringReplace(Words.Text('pomodoro-completed', '%s completed'), '%s', PomodoroCount, [rfReplaceAll])) + '</span></div>';
  Piece('pomodoro');
    if Shows.Location then
    begin
      Places := LocationNames(R[0][4], R[0][3]);
      for i := 0 to High(Places) do
        Result := Result + '<div class="minicard-location"><i class="fa fa-map-marker"></i>' + E(Places[i]) + '</div>';
    end;
    Piece('location');
    if Shows.LastActivity and (R[0][2] <> '') then
      Result := Result + '<div class="minicard-last-activity" title="' + HtmlAttr(Words.Text('activities', 'Activities')) +
        '"><i class="fa fa-history"></i>' + E(FormatShownDate(R[0][2], ViewDateFormat)) + '</div>';
    Piece('activities');
    if Trim(R[0][1]) <> '' then
      if Shows.DescriptionText then
      begin
        if Shows.DescriptionTitle then
          Result := Result + '<div class="minicard-description-title"><i class="fa fa-file-text-o"></i> ' +
            E(Words.Text('description', 'Description')) + '</div>';
        Result := Result + '<div class="minicard-description">' + MarkdownViewer(R[0][1], PlainLinks, PlainSource) + '</div>';
      end
      else if Shows.DescriptionBadge then
        Result := Result + '<div class="badges"><div class="badge badge-state-image-only" title="' + HtmlAttr(R[0][1]) +
          '"><span class="badge-icon"><i class="fa fa-file-text-o"></i></span></div></div>';
    Piece('descriptionBadge');
  end;
  // Its newest three comments, each cut at 140 characters, each on a line
  // of its own (the 2026-10-08 report).
  if Shows.Comments then
  begin
    R := Db.Query('SELECT text FROM card_comments WHERE boardId=' + QuotedStr(BoardId) + ' AND cardId=' + QuotedStr(CardId) +
      ' ORDER BY createdAt DESC LIMIT 3;');
    if Length(R) > 0 then
    begin
      Result := Result + '<div class="minicard-comments">';
      for i := 0 to High(R) do
      begin
        Shown := R[i][0];
        if Length(UTF8Decode(Shown)) > 140 then Shown := UTF8Encode(Copy(UTF8Decode(Shown), 1, 140)) + '…';
        Result := Result + '<div class="minicard-comment"><span class="minicard-comment-icon"><i class="fa fa-comment-o"></i></span>' +
          '<span class="minicard-comment-text">' + E(Shown) + '</span></div>';
      end;
      Result := Result + '</div>';
    end;
  end;
  Piece('comments');
  if Shows.CommentCount then
  begin
    CommentBoard := BoardId;
    CommentCard := CardId;
    R := nil;
    if (LinkedId = '') or (ViewCardSource(Db, BoardId, CardId, CommentBoard, CommentCard) and
      (BoardCanRead(Db, UserId, CommentBoard) or
        (AssignedOnlyMember(Db, UserId, CommentBoard) and CardAssignedTo(Db, UserId, CommentBoard, CommentCard)))) then
      R := Db.Query('SELECT COUNT(*) FROM card_comments WHERE boardId=' + QuotedStr(CommentBoard) +
        ' AND cardId=' + QuotedStr(CommentCard) + ';');
    if (Length(R) > 0) and (R[0][0] <> '0') then
      Result := Result + '<div class="badge minicard-comment-count" title="' +
        HtmlAttr(Words.Text('comments', 'Comments')) + '"><span class="badge-icon badge-comment badge-text">' +
        '<i class="fa fa-comment-o"></i> ' + E(R[0][0]) + '</span></div>';
  end;
  Piece('commentCount');
  if Shows.Vote and (UserId <> '') then
  begin
    CommentBoard := BoardId;
    CommentCard := CardId;
    if (LinkedId = '') or (ViewCardSource(Db, BoardId, CardId, CommentBoard, CommentCard) and
      (BoardCanRead(Db, UserId, CommentBoard) or
        (AssignedOnlyMember(Db, UserId, CommentBoard) and CardAssignedTo(Db, UserId, CommentBoard, CommentCard)))) then
    begin
      Vote := ReadCardVote(Db, UserId, CommentBoard, CommentCard);
      if Vote.Present then
        Result := Result + '<div class="badge badge-state-image-only minicard-vote" title="' + HtmlAttr(Vote.Question) +
          '"><span class="badge-icon' + IfThen(Vote.ForIt, ' text-green', '') + '"><i class="fa fa-thumbs-up"></i></span>' +
          '<span class="badge-text">' + IntToStr(Vote.Positive) + '</span><span class="badge-icon' +
          IfThen(Vote.Against, ' text-red', '') + '"><i class="fa fa-thumbs-down"></i></span>' +
          '<span class="badge-text">' + IntToStr(Vote.Negative) + '</span></div>';
    end;
  end;
  Piece('vote');
  if Shows.Stickers then Result := Result + MinicardStickers(Db, UserId, BoardId, CardId, LinkedId);
  Piece('stickers');
  if Shows.Poker and (UserId <> '') then
  begin
    CommentBoard := BoardId;
    CommentCard := CardId;
    if (LinkedId = '') or (ViewCardSource(Db, BoardId, CardId, CommentBoard, CommentCard) and
      (BoardCanRead(Db, UserId, CommentBoard) or
        (AssignedOnlyMember(Db, UserId, CommentBoard) and CardAssignedTo(Db, UserId, CommentBoard, CommentCard)))) then
    begin
      Poker := ReadCardPoker(Db, UserId, CommentBoard, CommentCard, True);
      if Poker.Present then
        Result := Result + '<div class="badge badge-state-image-only minicard-poker" title="' + HtmlAttr(Poker.Question) +
          '"><span class="badge-icon' + IfThen(Poker.Voted <> '', ' text-green', '') + '"><i class="fa fa-check-square"></i></span>' +
          IfThen(Poker.EndedEstimate <> '', '<span class="badge-text">' + E(Poker.EndedEstimate) + '</span>', '') + '</div>';
    end;
  end;
  Piece('poker');
  if Shows.AttachmentCount then Result := Result + MinicardAttachments(Db, Words, UserId, BoardId, CardId, LinkedId, True);
  Piece('attachmentCount');
  if Shows.Attachments then Result := Result + MinicardAttachments(Db, Words, UserId, BoardId, CardId, LinkedId, False);
  Piece('attachments');
  if Shows.TextNotesTable <> '' then
  begin
    R := Db.Query('SELECT COUNT(*) FROM ' + Shows.TextNotesTable +
      ' WHERE json_extract(_ferretdb_sjson,''$.boardId'')=' + QuotedStr(BoardId) +
      ' AND json_extract(_ferretdb_sjson,''$.cardId'')=' + QuotedStr(CardId) +
      ' AND json_extract(_ferretdb_sjson,''$.deletedAt'') IS NULL;');
    if (Length(R) = 1) and (R[0][0] <> '0') then
      Result := Result + '<div class="badge minicard-text-notes" title="' + HtmlAttr(Words.Text('text-notes', 'Text notes')) +
        '"><span class="badge-icon"><i class="fa fa-file-text-o"></i></span><span class="badge-text">' +
        E(R[0][0]) + '</span></div>';
  end;
  Piece('textNotes');
  if CardKind = 'story' then
    Result := Result + '<div class="badge card-kind-badge" title="' + HtmlAttr(Words.Text('card-kind-story', 'Story')) +
      '"><span class="badge-icon"><i class="fa fa-book" aria-hidden="true"></i></span></div>'
  else if CardKind = 'task' then
    Result := Result + '<div class="badge card-kind-badge" title="' + HtmlAttr(Words.Text('card-kind-task', 'Task')) +
      '"><span class="badge-icon"><i class="fa fa-check-square-o" aria-hidden="true"></i></span></div>';
  Piece('cardKind');
  Result:=Result+Scrum; Piece('scrum');
  Result:=Result+IssueBadge; Piece('scrumIssueType');
  // The Minicard pane's order (wlcardst): its sections, its rows.
  if Length(ViewMinicardPieces) = 0 then ViewMinicardPieces := MinicardPieceOrder(nil, '');
  for i := 0 to High(ViewMinicardPieces) do Result := Result + SectionOf(Pieces, ViewMinicardPieces[i]);
end;

// The width a list is drawn at for the user, in Weddy's (WeKan's) order: the
// user's own same width for the board while it is on (220 without one), the
// user's personal width while the board allows them; 0 for the stylesheet's.
function ListWidthOf(Db: TWLDb; const UserId, BoardId, ListId, OwnWidth: string; SharedWidth: Integer; AutoWidth: Boolean): Integer;
var R: TWLRows; W: Double;
  function Valid(const V: string; out N: Double): Boolean;
  begin
    N := StrToFloatDef(V, -1, DefaultFormatSettings);
    Result := (N >= 200) and (N <= 1000);
  end;
begin
  Result := 0;
  if AutoWidth then Exit;
  if SharedWidth > 0 then Exit(SharedWidth);
  if Valid(OwnWidth, W) then Result := Round(W);
  if (UserId = '') or (Pos('"', BoardId + ListId) > 0) or (Pos(#0, BoardId + ListId) > 0) then Exit;
  R := Db.Query('SELECT json_extract(profile_json,''$.fixedListWidthBoards."' + BoardId + '"''),' +
    'json_extract(profile_json,''$.fixedListWidths."' + BoardId + '"''),json_extract(profile_json,''$.listWidths."' + BoardId + '"."' + ListId + '"'') ' +
    'FROM users WHERE id=' + QuotedStr(UserId) + ' AND json_valid(profile_json);');
  if Length(R) <> 1 then Exit;
  if R[0][0] = '1' then
  begin
    if Valid(R[0][1], W) then Exit(Round(W));
    Exit(220);
  end;
  if BoardSettingFlag(Db, BoardId, 'allowsPersonalListWidth', False) and Valid(R[0][2], W) then Result := Round(W);
end;

function VisibilityButton(Words: TWLTranslator; const BoardId, Permission: string): string;
const Values: array[0..2] of string = ('private', 'instance', 'public');
  Icons: array[0..2] of string = ('fa-lock', 'fa-users', 'fa-globe');
  Captions: array[0..2] of string = ('Private', 'Signed-in users', 'Public');
var i, At: Integer;
begin
  At := 0;
  for i := 0 to 2 do if Values[i] = Permission then At := i;
  Result := '<a class="board-header-btn js-change-visibility" href="#" title="' + HtmlAttr(Words.Text(Values[At], Captions[At])) +
    '"><i class="fa ' + Icons[At] + '"></i><span class="board-header-btn-label">' + E(Words.Text(Values[At], Captions[At])) + '</span></a>' +
    '<template class="js-pop-over-template" data-pop="visibility" data-title="' +
    HtmlAttr(Words.Text('boardChangeVisibilityPopup-title', 'Change Visibility')) + '"><ul class="pop-over-list described-list">';
  for i := 0 to 2 do
    Result := Result + '<li><form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/visibility"><input type="hidden" name="visibility" value="' +
      Values[i] + '"><button class="js-select-visibility" type="submit"><i class="fa ' + Icons[i] + '"></i> ' + E(Words.Text(Values[i], Captions[i])) +
      '<span class="sub-name">' + E(Words.Text(Values[i] + '-desc', '')) + '</span></button></form></li>';
  Result := Result + '</ul></template>';
end;

// The board's background (Weddy's BackgroundStyle): only ever one of its own
// raster image attachments, by its address.
function BackgroundStyle(Db: TWLDb; const BoardId, Url: string): string;
const Prefix = '/cdn/storage/attachments/';
var Id, MimeType, ImageUrl: string; i: Integer; Rows: TWLRows;
begin
  Result := '';
  if Copy(Url, 1, Length(Prefix)) <> Prefix then Exit;
  Id := Copy(Url, Length(Prefix) + 1, MaxInt);
  if (Id = '') or (Length(Id) > 64) then Exit;
  for i := 1 to Length(Id) do if not (Id[i] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']) then Exit;
  Rows := Db.Query('SELECT COALESCE(type,'''') FROM attachments WHERE id=' + QuotedStr(Id) + ' AND boardId=' + QuotedStr(BoardId) +
    ' AND ' + LiveAttachmentSQL(Db) + ';');
  if Length(Rows) <> 1 then Exit;
  MimeType := Rows[0][0];
  ImageUrl := Prefix + Id;
  if not RasterAttachment(MimeType) and (MimeType <> 'image/svg+xml') then
  begin
    if not SupportsAttachmentThumbnail(MimeType) then Exit;
    ImageUrl := ImageUrl + '/thumbnail';
  end;
  Result := ' style="background-image: url(' + ImageUrl + '); background-size: cover;"';
end;

threadvar
  // WeKan's mobile view for this request (body.mobile-mode, as weddy.js
  // decides it, told in the welite-mobile cookie), and its Session
  // currentList as list:swimlane (the welite-list cookie).
  BoardMobile: Boolean;
  BoardCurrentList, BoardCurrentLane: string;

// The request's mobile view and current list, from welite.js's cookies.
procedure ReadBoardView(Request: TRequest);
var V: string; At: Integer;
begin
  BoardMobile := Request.CookieFields.Values['welite-mobile'] = '1';
  V := HTTPDecode(Request.CookieFields.Values['welite-list']);
  At := Pos(':', V);
  if (At > 1) and (Length(V) <= 200) and (Pos(#0, V) = 0) then
  begin
    BoardCurrentList := Copy(V, 1, At - 1); BoardCurrentLane := Copy(V, At + 1, MaxInt);
  end
  else begin BoardCurrentList := ''; BoardCurrentLane := ''; end;
end;

type
  TCardSection = record Id, Icon, Key, Fallback: string; Header: Boolean; end;


const
  // WeKan's cardSettingsSections.js SECTIONS, in the Card pane's default
  // order: each section's icon and title. Header: drawn with its heading here
  // - the others open with a title of their own (Labels, Members, ...) or fold
  // under their own (custom fields, vote, attachments), as Weddy's
  // card_sections.go has it.
  CARD_SECTIONS: array[0..13] of TCardSection = (
    (Id: 'labels'; Icon: 'fa-tag'; Key: 'labels'; Fallback: 'Labels'; Header: False),
    (Id: 'date'; Icon: 'fa-calendar'; Key: 'date'; Fallback: 'Date'; Header: True),
    (Id: 'members'; Icon: 'fa-users'; Key: 'members'; Fallback: 'Members'; Header: False),
    (Id: 'card'; Icon: 'fa-id-card-o'; Key: 'card'; Fallback: 'Card'; Header: True),
    (Id: 'time'; Icon: 'fa-clock-o'; Key: 'time'; Fallback: 'Time'; Header: True),
    (Id: 'customFields'; Icon: 'fa-list-alt'; Key: 'custom-fields'; Fallback: 'Custom Fields'; Header: False),
    (Id: 'vote'; Icon: 'fa-thumbs-up'; Key: 'vote-question'; Fallback: 'Vote'; Header: False),
    (Id: 'poker'; Icon: 'fa-check-square'; Key: 'poker-question'; Fallback: 'Planning Poker'; Header: False),
    (Id: 'description'; Icon: 'fa-file-text-o'; Key: 'description'; Fallback: 'Description'; Header: False),
    (Id: 'scrum'; Icon: 'fa-repeat'; Key: 'scrum-settings'; Fallback: 'Scrum'; Header: True),
    (Id: 'checklists'; Icon: 'fa-check'; Key: 'checklists'; Fallback: 'Checklists'; Header: False),
    (Id: 'subtasks'; Icon: 'fa-sitemap'; Key: 'subtasks'; Fallback: 'Subtasks'; Header: False),
    (Id: 'attachments'; Icon: 'fa-paperclip'; Key: 'attachments'; Fallback: 'Attachments'; Header: False),
    (Id: 'comments'; Icon: 'fa-comment-o'; Key: 'comments'; Fallback: 'Comments'; Header: False));

// WeKan's sectionOrder(stored, 'card'): the board's stored ids that are known,
// once each, then the rest in the default order.
function CardSectionOrder(Db: TWLDb; const BoardId: string): TStringArray;
var R: TWLRows; i, n: Integer; L: TStringArray;
  function Known(const Id: string): Boolean;
  var k: Integer;
  begin
    for k := 0 to High(CARD_SECTIONS) do if CARD_SECTIONS[k].Id = Id then Exit(True);
    Result := False;
  end;
  function Has(const Id: string): Boolean;
  var k: Integer;
  begin
    for k := 0 to n - 1 do if L[k] = Id then Exit(True);
    Result := False;
  end;
begin
  SetLength(L, Length(CARD_SECTIONS));
  n := 0;
  R := Db.Query('SELECT j.value FROM boards b, json_each(CASE WHEN json_valid(b.settings_json) AND ' +
    'json_type(b.settings_json,''$.cardSettingsSectionOrder'')=''array'' THEN json_extract(b.settings_json,''$.cardSettingsSectionOrder'') ' +
    'ELSE ''[]'' END) j WHERE b.id=' + QuotedStr(BoardId) + ' AND j.type=''text'' ORDER BY j.key;');
  for i := 0 to High(R) do
    if Known(R[i][0]) and not Has(R[i][0]) then begin L[n] := R[i][0]; Inc(n); end;
  for i := 0 to High(CARD_SECTIONS) do
    if not Has(CARD_SECTIONS[i].Id) then begin L[n] := CARD_SECTIONS[i].Id; Inc(n); end;
  SetLength(L, n);
  Result := L;
end;

// The sections Card Settings hides on the card (cardSettingsHiddenOnCard).
function CardSectionHidden(Db: TWLDb; const BoardId, Id: string): Boolean;
begin
  Result := Length(Db.Query('SELECT 1 FROM boards b, json_each(CASE WHEN json_valid(b.settings_json) AND ' +
    'json_type(b.settings_json,''$.cardSettingsHiddenOnCard'')=''array'' THEN json_extract(b.settings_json,''$.cardSettingsHiddenOnCard'') ' +
    'ELSE ''[]'' END) j WHERE b.id=' + QuotedStr(BoardId) + ' AND j.value=' + QuotedStr(Id) + ';')) > 0;
end;

// cardDetails.jade's .card-details-items: each section this card has
// something for, in the Card pane's order, headed where it has no heading of
// its own. Bodies holds each section's content by its id ('' for none).
function CardSectionsHtml(Db: TWLDb; Words: TWLTranslator; const BoardId: string; const Bodies: TSectionBodies): string;
var Order: TStringArray; i, k: Integer; Body: string;
begin
  Result := '<div class="card-details-left"><div class="card-details-items">';
  Order := CardSectionOrder(Db, BoardId);
  for i := 0 to High(Order) do
  begin
    Body := SectionOf(Bodies, Order[i]);
    // Card is there on every card: its heading is the card's own place.
    if ((Body = '') and (Order[i] <> 'card')) or CardSectionHidden(Db, BoardId, Order[i]) then Continue;
    for k := 0 to High(CARD_SECTIONS) do
      if CARD_SECTIONS[k].Id = Order[i] then
      begin
        Result := Result + '<div class="card-details-section card-details-section-' + Order[i] + '" data-card-section="' + Order[i] + '">';
        if CARD_SECTIONS[k].Header then
          Result := Result + '<h3 class="card-details-item-title js-toggle-card-section" data-section="' + Order[i] +
            '" role="button" tabindex="0"><i class="fa ' + CARD_SECTIONS[k].Icon + '" aria-hidden="true"></i> ' +
            E(Words.Text(CARD_SECTIONS[k].Key, CARD_SECTIONS[k].Fallback)) + '</h3>';
        Result := Result + '<div class="card-details-section-body">' + Body + '</div></div>';
      end;
  end;
  Result := Result + '</div></div>';
end;

// WeKan's boardAnnouncement (#1566): the board's announcement, plain text,
// above the canvas - so nothing lies over its close button - until this member
// dismisses it at its version; and boardAnnouncementPopup, a board admin's.
function AnnouncementHtml(Db: TWLDb; Words: TWLTranslator; const S: TWLSession; const BoardId: string): string;
var Enabled: Boolean; Body, Version, Seen: string; R: TWLRows;
begin
  Result := '';
  ReadBoardAnnouncement(Db, BoardId, Enabled, Body, Version);
  if Enabled and (Trim(Body) <> '') then
  begin
    Seen := '';
    if S.UserId <> '' then
    begin
      R := Db.Query('SELECT COALESCE(json_extract(CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END,' +
        QuotedStr('$.dismissedBoardAnnouncements."' + BoardId + '"') + '),'''') FROM users WHERE id=' + QuotedStr(S.UserId) + ';');
      if Length(R) = 1 then Seen := R[0][0];
    end;
    if (Version = '') or (Seen <> Version) then
      Result := '<div class="announcement board-announcement js-board-announcement" role="status" aria-live="polite"><ul><li>' +
        '<i class="fa fa-bullhorn" aria-hidden="true"></i> ' + E(Body) + '<a class="js-close-board-announcement" href="#" aria-label="' +
        HtmlAttr(Words.Text('close', 'Close')) + '" title="' + HtmlAttr(Words.Text('close', 'Close')) +
        '"><i class="fa fa-times-thin" aria-hidden="true">&times;</i></a></li></ul></div>';
  end;
  if (S.UserId <> '') and BoardCanAdmin(Db, S.UserId, BoardId) then
    Result := Result + '<template class="js-pop-over-template" data-pop="board-announcement" data-popup="boardAnnouncementPopup" data-title="' +
      HtmlAttr(Words.Text('board-announcement', 'Board announcement')) + '"><div class="header"><span class="header-title">' +
      E(Words.Text('board-announcement', 'Board announcement')) + '</span><a class="close-btn js-close-pop-over" href="#" aria-label="' +
      HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div><div class="content"><form class="js-board-announcement-form" method="post" ' +
      'action="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/announcement" up-submit up-target=".board-wrapper"><label for="board-announcement-text">' +
      E(Words.Text('board-announcement', 'Board announcement')) + '</label><textarea class="js-board-announcement-text" id="board-announcement-text" ' +
      'name="body" rows="5" maxlength="2000">' + E(Body) + '</textarea><input class="js-board-announcement-enabled-value" type="hidden" name="enabled" value="' +
      IfThen(Enabled, 'true', '') + '"><a class="flex js-board-announcement-enabled' + IfThen(Enabled, ' is-checked', '') + '" href="#"><div class="materialCheckBox' +
      IfThen(Enabled, ' is-checked', '') + '"></div><span>' + E(Words.Text('board-announcement-enabled', 'Show it to everyone on this board')) +
      '</span></a><button class="primary wide js-board-announcement-save" type="submit">' + E(Words.Text('save', 'Save')) + '</button></form></div></template>';
end;

function SubtasksSection(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId: string;
  Writable: Boolean): string;
var Rows: TWLRows; Row: TWLRow; AddTitle, Items, Toggle, Status, Kind, TargetBoard, TargetId: string; Done, Total: Integer; Checked, TargetReadable: Boolean;
begin
  Items := ''; Done := 0; Total := 0;
  Rows := Db.Query('SELECT c.id,c.title,c.boardId,b.slug,COALESCE(target.dueComplete,0),COALESCE(target.boardId,''''),COALESCE(target.id,'''') ' +
    'FROM cards c JOIN boards b ON b.id=c.boardId LEFT JOIN cards target ON ' +
    'target.id=CASE WHEN c.type=''cardType-linkedCard'' THEN c.linkedId ELSE c.id END ' +
    'AND COALESCE(target.type,''cardType-card'')=''cardType-card'' AND target.archived=0 AND target.deletedAt IS NULL WHERE ' +
    SubtaskParentSql(CardId, 'c.') + ' AND c.archived=0 AND c.deletedAt IS NULL AND b.archived=0 ORDER BY c.subtaskSort,c.sort,c.id;');
  for Row in Rows do
    if BoardCanRead(Db, UserId, Row[2]) or
       (AssignedOnlyMember(Db, UserId, Row[2]) and CardAssignedTo(Db, UserId, Row[2], Row[0])) then
    begin
      TargetBoard := Row[5]; TargetId := Row[6];
      TargetReadable := (TargetId <> '') and (BoardCanRead(Db, UserId, TargetBoard) or
        (AssignedOnlyMember(Db, UserId, TargetBoard) and CardAssignedTo(Db, UserId, TargetBoard, TargetId)));
      Checked := TargetReadable and (Row[4] = '1');
      if TargetReadable then Inc(Total);
      if Checked then Inc(Done);
      Status := ' role="checkbox" aria-checked="' + IfThen(TargetReadable, IfThen(Checked, 'true', 'false'), 'mixed') + '"';
      Kind := '<div class="materialCheckBox' + IfThen(Checked, ' is-checked', '') + '"></div>';
      if TargetReadable and BoardCanWrite(Db, UserId, TargetBoard) then
        Toggle := '<a class="subtask-done-toggle js-toggle-subtask-done" href="#"' + Status + ' data-parent="' +
          HtmlAttr(CardId) + '" data-subtask="' + HtmlAttr(Row[0]) + '" title="' +
          HtmlAttr(IfThen(Checked, Words.Text('subtask-mark-not-done', 'Mark subtask not done'),
            Words.Text('subtask-mark-done', 'Mark subtask done'))) + '">' + Kind + '</a>'
      else Toggle := '<span class="subtask-done-toggle is-disabled"' + Status + ' aria-disabled="true" title="' +
        HtmlAttr(Words.Text('subtask-done-no-permission', 'You cannot change this subtask')) + '">' + Kind + '</span>';
      Items := Items + '<div class="js-subtasks subtask"><div class="subtask-title' + IfThen(Checked, ' is-done', '') + '">' +
        Toggle + '<h2 class="title"><a href="' + HtmlAttr(CardRoute(Row[2], Row[3], Row[0])) +
        '" up-follow up-target=".board-wrapper">' + E(Row[1]) + '</a></h2></div></div>';
    end;
  Result := '<div class="card-details-item card-details-subtasks"><h3 class="card-details-item-title js-toggle-card-section" data-section="subtasks">' +
    E(Words.Text('subtasks', 'Subtasks')) + IfThen(Total > 0, ' <span class="card-details-item-count">(' +
    IntToStr(Done) + '/' + IntToStr(Total) + ')</span>', '') + '</h3><div class="card-subtasks-items">' + Items + '</div>';
  if Writable then
  begin
    AddTitle := HtmlAttr(Words.Text('add-subtask', 'Add Subtask'));
    Result := Result + '<a class="js-open-inlined-form" href="#" data-opens="add-subtask" title="' + AddTitle +
      '" aria-label="' + AddTitle + '">+</a><form class="js-add-subtask js-inlined-form is-hidden" method="post" action="/b/' +
      HtmlAttr(HTTPEncode(BoardId)) + '/cards/' + HtmlAttr(HTTPEncode(CardId)) + '/subtasks" up-submit up-target=".board-wrapper">' +
      '<template class="js-inlined-form-body"><textarea class="js-add-subtask-item" name="title" rows="1" dir="auto" aria-label="' +
      AddTitle + '" required></textarea><label class="subtask-inherit-labels"><input type="checkbox" ' +
      'class="js-add-subtask-inherit-labels" name="inheritLabels"> ' +
      E(Words.Text('subtask-inherit-parent-labels', 'Inherit parent labels')) +
      '</label><button class="primary confirm" type="submit">' + E(Words.Text('save', 'Save')) +
      '</button><a class="js-close-inlined-form" href="#" aria-label="' + HtmlAttr(Words.Text('close', 'Close')) +
      '">&times;</a></template></form>';
  end;
  Result := Result + '</div>';
end;

function BoardCalendar(Db: TWLDb; Words: TWLTranslator; const BoardId, Slug, UserId, FilterCond: string;
  Writable, Multi: Boolean; Query: TStrings): string;
const Keys: array[0..9] of string = ('previous', 'next', 'today', 'day', 'week', 'month', 'list', 'r-create-card', 'add-card', 'close');
var Events: TJSONArray; Labels, Event: TJSONObject; Rows, Landing, Boards: TWLRows; Row, Board: TWLRow;
  Key, ListId, LaneId, EventBoard, EventSlug, Prefix, Conditions: string; StartAt, EndAt: TDateTime;
  procedure Push(const Caption, EventClass: string; StartDate, EndDate: TDateTime);
  begin
    Event := TJSONObject.Create;
    Events.Add(Event);
    Event.Add('id', Row[0]);
    Event.Add('title', Prefix + Caption);
    Event.Add('start', DateToISO8601(StartDate, True));
    Event.Add('end', DateToISO8601(EndDate, True));
    Event.Add('allDay', Abs(EndDate - StartDate - 1) < 0.00000001);
    Event.Add('url', CardRoute(EventBoard, EventSlug, Row[0]));
    Event.Add('className', EventClass);
  end;
  procedure PushDate(const DateValue, DateKey, EventClass: string);
  var At: TDateTime;
  begin
    if TryISO8601ToDate(DateValue, At, True) then
      Push(Row[1] + ' ' + Words.Text(DateKey, DateKey), EventClass, At, IncHour(At));
  end;
  procedure AppendEvents;
  begin
    Rows := Db.Query('SELECT c.id,c.title,COALESCE(c.receivedAt,''''),COALESCE(c.startAt,''''),' +
      'COALESCE(c.dueAt,''''),COALESCE(c.endAt,'''') FROM cards c ' +
      'JOIN lists l ON l.id=c.listId AND l.boardId=c.boardId AND l.archived=0 AND l.deletedAt IS NULL ' +
      'JOIN swimlanes sw ON sw.id=c.swimlaneId AND sw.boardId=c.boardId AND sw.archived=0 ' +
      'WHERE c.boardId=' + QuotedStr(EventBoard) + ' AND c.archived=0 AND c.deletedAt IS NULL' + Conditions + ' ORDER BY c.id;');
    for Row in Rows do
    begin
      if TryISO8601ToDate(Row[3], StartAt, True) and TryISO8601ToDate(Row[5], EndAt, True) and (EndAt > StartAt) then
        Push(Row[1], '', StartAt, EndAt);
      PushDate(Row[2], 'card-received', 'calendar-event-received');
      PushDate(Row[4], 'card-due', 'calendar-event-due');
      PushDate(Row[5], 'card-end', 'calendar-event-end');
    end;
  end;
begin
  ListId := ''; LaneId := '';
  if Writable and not Multi then
  begin
    Landing := Db.Query('SELECT l.id,sw.id FROM lists l JOIN swimlanes sw ON sw.boardId=l.boardId AND sw.archived=0 ' +
      'AND (l.swimlaneId='''' OR l.swimlaneId=sw.id) WHERE l.boardId=' + QuotedStr(BoardId) +
      ' AND l.archived=0 AND l.deletedAt IS NULL ORDER BY l.sort,l.id,sw.sort,sw.id LIMIT 1;');
    if Length(Landing) = 1 then begin ListId := Landing[0][0]; LaneId := Landing[0][1]; end;
  end;
  Events := TJSONArray.Create;
  Labels := TJSONObject.Create;
  try
    for Key in Keys do Labels.Add(Key, Words.Text(Key, Key));
    if Multi then
    begin
      Boards := Db.Query('SELECT b.id,b.slug,b.title FROM boards b JOIN board_members m ON m.boardId=b.id ' +
        'WHERE m.userId=' + QuotedStr(UserId) + ' AND m.isActive=1 AND b.archived=0 AND b.type=''board'' ' +
        'AND NOT (length(b.title)>=2 AND substr(b.title,1,1)=''^'' AND substr(b.title,-1)=''^'') ORDER BY b.title,b.id;');
      for Board in Boards do
      begin
        Conditions := BoardFilterSql(Db, ParseBoardFilter(Db, Board[0], Query));
        if not BoardCanRead(Db, UserId, Board[0]) then
        begin
          if not AssignedOnlyMember(Db, UserId, Board[0]) then Continue;
          Conditions := Conditions + ' AND EXISTS(SELECT 1 FROM card_assignees ca WHERE ca.cardId=c.id AND ca.userId=' +
            QuotedStr(UserId) + ')';
        end;
        EventBoard := Board[0]; EventSlug := Board[1]; Prefix := '[' + Board[2] + '] ';
        AppendEvents;
      end;
    end
    else
    begin
      EventBoard := BoardId; EventSlug := Slug; Prefix := ''; Conditions := FilterCond;
      AppendEvents;
    end;
    Result := '<div class="calendar-view swimlane"><div id="' + IfThen(Multi, 'multiboard-calendar-view', 'calendar-view') +
      '" data-calendar-system="' + HtmlAttr(ProfileField(Db, UserId, 'calendarSystem')) +
      '" data-start-day="' + HtmlAttr(ProfileField(Db, UserId, 'startDayOfWeek')) + '" data-board="' + HtmlAttr(BoardId) +
      '" data-list="' + HtmlAttr(ListId) + '" data-swimlane="' + HtmlAttr(LaneId) + '" data-readonly="' +
      IfThen(not Multi and Writable and (ListId <> ''), 'false', 'true') + '" data-events="' + HtmlAttr(Events.AsJSON) +
      '" data-labels="' + HtmlAttr(Labels.AsJSON) + '"></div></div>';
  finally
    Labels.Free;
    Events.Free;
  end;
end;

function BoardCalendarMode(Db: TWLDb; Words: TWLTranslator; const BoardId, Slug, FilterCond: string): string;
var Cards: TJSONArray; Item: TJSONObject; Rows: TWLRows; Row: TWLRow; DueAt: TDateTime; NumberFormat: TFormatSettings;
  function Button(const Classes, Key, Attributes: string): string;
  begin
    Result := '<button type="button" class="' + Classes + '"' + Attributes + '>' + E(Words.Text(Key, Key)) + '</button>';
  end;
begin
  NumberFormat := DefaultFormatSettings;
  NumberFormat.DecimalSeparator := '.';
  Cards := TJSONArray.Create;
  try
    Rows := Db.Query('SELECT c.id,c.title,c.dueAt,COALESCE(l.sort,0),COALESCE(c.sort,0),COALESCE(c.color,''''),' +
      '(SELECT json_group_array(json_object(''name'',COALESCE(lb.name,''''),''color'',lb.color)) FROM card_labels cl ' +
      'JOIN board_labels lb ON lb.boardId=c.boardId AND lb.id=cl.labelId WHERE cl.cardId=c.id) FROM cards c ' +
      'JOIN lists l ON l.id=c.listId AND l.boardId=c.boardId AND l.archived=0 AND l.deletedAt IS NULL ' +
      'JOIN swimlanes sw ON sw.id=c.swimlaneId AND sw.boardId=c.boardId AND sw.archived=0 WHERE c.boardId=' +
      QuotedStr(BoardId) + ' AND c.archived=0 AND c.deletedAt IS NULL AND c.dueAt IS NOT NULL' + FilterCond + ';');
    for Row in Rows do
      if TryISO8601ToDate(Row[2], DueAt, True) then
      begin
        Item := TJSONObject.Create;
        Cards.Add(Item);
        Item.Add('_id', Row[0]);
        Item.Add('title', Row[1]);
        Item.Add('dueAt', DateToISO8601(DueAt, True));
        Item.Add('listSort', StrToFloatDef(Row[3], 0, NumberFormat));
        Item.Add('sort', StrToFloatDef(Row[4], 0, NumberFormat));
        Item.Add('color', Row[5]);
        Item.Add('url', CardRoute(BoardId, Slug, Row[0]));
        Item.Add('labels', GetJSON(Row[6]));
      end;
    Result := '<div class="calendar-mode-view js-calendar-mode-view" data-cards="' + HtmlAttr(Cards.AsJSON) +
      '"><div class="calendar-mode-toolbar"><h2 class="calendar-mode-title"></h2><div class="calendar-mode-buttons">' +
      Button('js-calendar-mode-today', 'today', '') + Button('js-calendar-mode-prev', 'previous', '') +
      Button('js-calendar-mode-next', 'next', '') + Button('js-calendar-mode-range', 'week', ' data-range="week"') +
      Button('js-calendar-mode-range', 'month', ' data-range="month"') +
      '</div></div><div class="calendar-mode-grid" role="grid"></div></div>';
  finally Cards.Free; end;
end;

const WipGroupsJson = 'CASE WHEN json_valid(settings_json) THEN CASE WHEN json_type(settings_json,''$.wipLimitGroups'')=''array'' ' +
  'THEN json_extract(settings_json,''$.wipLimitGroups'') ELSE ''[]'' END ELSE ''[]'' END';

function BoardWipGroupCounts(Db: TWLDb; const BoardId, AssignedUser: string): TWLRows;
var Assigned: string;
begin
  Assigned := '';
  if AssignedUser <> '' then
    Assigned := ' AND EXISTS(SELECT 1 FROM card_assignees a WHERE a.cardId=c.id AND a.userId=' + QuotedStr(AssignedUser) + ')';
  Result := Db.Query('WITH configs AS (SELECT j.key,CASE WHEN j.type=''object'' THEN j.value ELSE ''{}'' END AS doc ' +
    'FROM boards b,json_each(' + WipGroupsJson + ') j WHERE b.id=' + QuotedStr(BoardId) + '),' +
    'members AS (SELECT DISTINCT g.key,l.id AS listId,COALESCE(json_extract(g.doc,''$.name''),'''') AS name,' +
    'json_extract(g.doc,''$.limit'') AS lim FROM configs g JOIN json_each(CASE WHEN json_type(g.doc,''$.listIds'')=''array'' ' +
    'THEN json_extract(g.doc,''$.listIds'') ELSE ''[]'' END) m JOIN lists l ON m.type=''text'' AND m.value=l.id ' +
    'AND l.boardId=' + QuotedStr(BoardId) + ' AND l.archived=0 AND l.deletedAt IS NULL ' +
    'WHERE json_type(g.doc,''$.enabled'') IS NOT ''false'' AND json_type(g.doc,''$.limit'') IN (''integer'',''real'') ' +
    'AND json_extract(g.doc,''$.limit'')>0),' +
    'totals AS (SELECT m.key,count(c.id) AS n FROM members m LEFT JOIN cards c ON c.listId=m.listId AND c.boardId=' +
    QuotedStr(BoardId) + ' AND c.archived=0 AND c.deletedAt IS NULL' + Assigned + ' GROUP BY m.key) ' +
    'SELECT m.listId,m.name,t.n,m.lim,t.n>m.lim FROM members m JOIN totals t ON t.key=m.key ORDER BY m.key;');
end;

function WipGroupsPopup(Db: TWLDb; Words: TWLTranslator; const BoardId: string): string;
var Lists, Lanes, Rows: TWLRows; Data: TJSONData; Title: string; i: Integer;
  function GroupForm(Group: TJSONObject): string;
  var Row: TWLRow; Ids: TJSONData; Selected: Boolean; k: Integer;
  begin
    Result := '<form class="js-wip-group-form ' + IfThen(Group = nil, 'wip-limit-group-new', 'wip-limit-group') +
      '" data-board="' + HtmlAttr(BoardId) + '"';
    Ids := nil;
    if Group <> nil then
    begin
      Result := Result + ' data-group="' + HtmlAttr(Group.Get('_id', '')) + '"';
      Ids := Group.Find('listIds');
    end;
    Result := Result + '><textarea name="name" placeholder="' +
      HtmlAttr(Words.Text('wip-limit-group-name-placeholder', 'Group name (optional)')) + '">';
    if Group <> nil then Result := Result + E(Group.Get('name', ''));
    Result := Result + '</textarea><input name="limit" type="number" min="1" step="any" required value="' +
      IfThen(Group = nil, '1', '') ;
    if Group <> nil then
    begin
      if (Group.Find('limit') <> nil) and (Group.Find('limit').JSONType = jtNumber) then
        Result := Result + HtmlAttr(Group.Find('limit').AsJSON)
      else Result := Result + '1';
    end;
    Result := Result + '" aria-label="' + HtmlAttr(Words.Text('wip-limit', 'WIP limit')) + '">';
    if Group <> nil then
      Result := Result + '<label>' + E(Words.Text('enable-wip-limit', 'Enable WIP Limit')) +
        ' <select name="enabled"><option value="true"' + IfThen(Group.Get('enabled', True), ' selected', '') +
        '>' + E(Words.Text('yes', 'Yes')) + '</option><option value="false"' + IfThen(Group.Get('enabled', True), '', ' selected') +
        '>' + E(Words.Text('no', 'No')) + '</option></select></label>';
    for Row in Lists do
    begin
      Selected := False;
      if Ids is TJSONArray then
        for k := 0 to TJSONArray(Ids).Count - 1 do
          if TJSONArray(Ids).Strings[k] = Row[0] then Selected := True;
      Result := Result + '<label><input type="checkbox" name="listIds" data-list-id="' + HtmlAttr(Row[0]) +
        '" data-swimlane="' + HtmlAttr(Row[2]) + '" value="' + HtmlAttr(Row[0]) + '"' + IfThen(Selected, ' checked', '') +
        '> ' + E(Row[1]) + '</label>';
    end;
    Result := Result + '<select class="js-wip-limit-group-swimlane"><option value="">' +
      E(Words.Text('wip-limit-group-select-swimlane', 'Select swimlane')) + '</option>';
    for Row in Lanes do Result := Result + '<option value="' + HtmlAttr(Row[0]) + '">' + E(Row[1]) + '</option>';
    Result := Result + '</select><button type="button" class="js-wip-limit-group-apply-swimlane">' +
      E(Words.Text('wip-limit-group-apply-swimlane', 'Apply to swimlane')) + '</button>';
    if Group = nil then
      Result := Result + '<input type="submit" class="primary js-wip-limit-group-new-save" value="' +
        HtmlAttr(Words.Text('wip-limit-group-add', 'Add WIP limit group')) + '">'
    else
      Result := Result + '<button type="submit" class="primary js-wip-limit-group-save">' + E(Words.Text('apply', 'Apply')) +
        '</button><button type="button" class="js-wip-group-delete">' + E(Words.Text('delete', 'Delete')) + '</button>';
    Result := Result + '<p role="alert" class="js-wip-group-error"></p></form>';
  end;
begin
  Lists := Db.Query('SELECT id,title,COALESCE(swimlaneId,'''') FROM lists WHERE boardId=' + QuotedStr(BoardId) +
    ' AND archived=0 AND deletedAt IS NULL ORDER BY sort,id;');
  Lanes := Db.Query('SELECT id,title FROM swimlanes WHERE boardId=' + QuotedStr(BoardId) + ' AND archived=0 ORDER BY sort,id;');
  Rows := Db.Query('SELECT ' + WipGroupsJson + ' FROM boards WHERE id=' + QuotedStr(BoardId) + ';');
  Title := Words.Text('wip-limit-groups', 'WIP Limit Groups');
  Result := '<template class="js-pop-over-template" data-pop="wipLimitGroups" data-popup="wipLimitGroupsPopup" data-title="' + HtmlAttr(Title) +
    '"><div class="header"><span class="header-title">' + E(Title) + '</span><a href="#" class="close-btn js-close-pop-over" aria-label="' +
    HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div><div class="content">';
  if Length(Rows) = 1 then
  begin
    Data := GetJSON(Rows[0][0]);
    try
      if Data is TJSONArray then
        for i := 0 to TJSONArray(Data).Count - 1 do
          if TJSONArray(Data).Items[i] is TJSONObject then
            Result := Result + GroupForm(TJSONObject(TJSONArray(Data).Items[i]));
    finally Data.Free; end;
  end;
  Result := Result + GroupForm(nil) + '</div></template>';
end;

function ChangeWipLimitGroup(Db: TWLDb; const UserId, Name: string; Args: TJSONArray; out Error: string): Integer;
var BoardId, GroupId, Before, Checks, Id, PolicySql: string; Rows: TWLRows; Data, Item: TJSONData;
  Fields, Group: TJSONObject; Groups, ListIds: TJSONArray; Policy: TFieldPolicy; i, k, Previous, Index: Integer;
begin
  Error := 'match-error';
  if (Args.Count < 2) or (Args.Items[0].JSONType <> jtString) or (Args.Items[1].JSONType <> jtString) then Exit(400);
  BoardId := Args.Strings[0]; GroupId := Args.Strings[1];
  if (BoardId = '') or (Pos(#0, BoardId + GroupId) > 0) then Exit(400);
  if not BoardCanAdmin(Db, UserId, BoardId) then begin Error := 'not-authorized'; Exit(403); end;
  Fields := nil;
  if Name <> 'removeWipLimitGroup' then
  begin
    if (Args.Count <> 3) or not (Args.Items[2] is TJSONObject) then Exit(400);
    Fields := TJSONObject(Args.Items[2]);
  end
  else if Args.Count <> 2 then Exit(400);
  Checks := '';
  if Fields <> nil then
    for i := 0 to Fields.Count - 1 do
    begin
      Item := Fields.Items[i];
      case Fields.Names[i] of
        'name': if (Item.JSONType <> jtString) or (Pos(#0, Item.AsString) > 0) then Exit(400);
        'enabled': if Item.JSONType <> jtBoolean then Exit(400);
        'limit':
          begin
            if (Item.JSONType <> jtNumber) or IsNan(Item.AsFloat) or IsInfinite(Item.AsFloat) or (Item.AsFloat < 1) then
            begin Error := 'invalid-limit'; Exit(400); end;
          end;
        'listIds':
          begin
            Error := 'invalid-lists';
            if not (Item is TJSONArray) then Exit(400);
            ListIds := TJSONArray(Item);
            if ListIds.Count < 2 then Exit(400);
            for k := 0 to ListIds.Count - 1 do
            begin
              if ListIds.Items[k].JSONType <> jtString then Exit(400);
              Id := ListIds.Strings[k];
              if (Id = '') or (Pos(#0, Id) > 0) then Exit(400);
              for Previous := 0 to k - 1 do if ListIds.Strings[Previous] = Id then Exit(400);
            end;
            Checks := ' AND (SELECT count(*) FROM lists WHERE boardId=' + QuotedStr(BoardId) +
              ' AND archived=0 AND deletedAt IS NULL AND id IN (SELECT value FROM json_each(' +
              QuotedStr(ListIds.AsJSON) + ')))=' + IntToStr(ListIds.Count);
            if Length(Db.Query('SELECT 1 WHERE 1' + Checks + ';')) <> 1 then Exit(400);
            Error := 'match-error';
          end;
      else Exit(400);
      end;
    end;
  if (Name = 'addWipLimitGroup') and ((Fields.Find('listIds') = nil) or (Fields.Find('limit') = nil)) then Exit(400);
  Rows := Db.Query('SELECT ' + WipGroupsJson + ' FROM boards WHERE id=' + QuotedStr(BoardId) + ' AND archived=0;');
  if Length(Rows) <> 1 then begin Error := 'not-authorized'; Exit(403); end;
  Before := Rows[0][0];
  Data := GetJSON(Before);
  try
    Groups := TJSONArray(Data);
    Index := -1;
    for i := 0 to Groups.Count - 1 do
      if (Groups.Items[i] is TJSONObject) and (TJSONObject(Groups.Items[i]).Get('_id', '') = GroupId) then Index := i;
    if Name = 'addWipLimitGroup' then
    begin
      Group := TJSONObject.Create;
      Groups.Add(Group);
      Group.Add('_id', NewId);
      Group.Add('name', '');
      Group.Add('enabled', True);
    end
    else
    begin
      if Index < 0 then begin Error := 'group-not-found'; Exit(404); end;
      Group := TJSONObject(Groups.Items[Index]);
    end;
    if Fields = nil then Groups.Delete(Index)
    else
      for i := 0 to Fields.Count - 1 do
      begin
        k := Group.IndexOfName(Fields.Names[i]);
        if k >= 0 then Group.Delete(k);
        Group.Add(Fields.Names[i], Fields.Items[i].Clone);
      end;
    Policy := TFieldPolicy.Create(Db, UserId, BoardId, '');
    try PolicySql := Policy.ScopeAdminExpression(True); finally Policy.Free; end;
    if not Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN ' + PolicySql + Checks +
      ' AND EXISTS(SELECT 1 FROM boards WHERE id=' + QuotedStr(BoardId) + ' AND archived=0 AND (' + WipGroupsJson + ')=' +
      QuotedStr(Before) + ') THEN 1 ELSE json(''WIP group changed'') END; UPDATE boards SET settings_json=json_set(' +
      'CASE WHEN json_valid(settings_json) THEN settings_json ELSE ''{}'' END,''$.wipLimitGroups'',json(' + QuotedStr(Groups.AsJSON) +
      ')),modifiedAt=' + QuotedStr(DateToISO8601(LocalTimeToUniversal(Now), True)) + ' WHERE id=' + QuotedStr(BoardId) + '; COMMIT;') then
    begin Db.Exec('ROLLBACK;'); Error := 'conflict'; Exit(409); end;
  finally Data.Free; end;
  Error := '';
  Result := 200;
end;

function TimeChartReport(Db:TWLDb; const BoardId,UserId:string; const Filter:string=''):TJSONObject; forward;

function TimeBreakdown(Db:TWLDb; Words:TWLTranslator; const BoardId,Filter:string;
  People:TJSONObject; Mentions:TJSONObject):TJSONObject;
var Report, Row, Remaining:TJSONObject; Section:TJSONArray; I:Integer; LabelText,Duration:string;
begin
  Report:=TimeChartReport(Db,BoardId,'',Filter);
  try
    Result:=TJSONObject.Create;
    Remaining:=Report.Objects['remaining'];
    Duration:=IntToStr(Abs(Remaining.Integers['days']))+' '+Words.Text('days','Days')+', '+
      IntToStr(Abs(Remaining.Integers['hours']))+' '+Words.Text('hours','Hours');
    if (Remaining.Integers['days']<0) or (Remaining.Integers['hours']<0) then Duration:='-'+Duration;
    Result.Add('remaining',TJSONArray.Create([Words.Text('board-status-remaining-time-total','Remaining time until due'),Duration]));
    Section:=TJSONArray.Create;
    Result.Add('assignees',Section);
    for I:=0 to Report.Arrays['byAssignee'].Count-1 do
    begin
      Row:=Report.Arrays['byAssignee'].Objects[I];
      LabelText:=Row.Strings['label'];
      if Row.Strings['key']='__no_assignee__' then LabelText:=Words.Text('no-assignee','No assignee')
      else if People<>nil then LabelText:=People.Get(Row.Strings['key'],Words.Text('unknown','Unknown'));
      Section.Add(TJSONArray.Create([LabelText,Row.Find('hours').Clone]));
    end;
    Section:=TJSONArray.Create;
    Result.Add('card',Section);
    for I:=0 to Report.Arrays['byCard'].Count-1 do
    begin
      Row:=Report.Arrays['byCard'].Objects[I];
      LabelText:=Row.Strings['title'];
      if Mentions<>nil then LabelText:=RewriteMentions(LabelText,Mentions);
      if Row.Booleans['isOvertime'] then LabelText:=LabelText+' ('+Words.Text('overtime','Overtime')+')';
      Section.Add(TJSONArray.Create([LabelText,Row.Find('hours').Clone]));
    end;
  finally Report.Free;end;
end;

function BoardTimeView(Db:TWLDb; Words:TWLTranslator; const BoardId,UserId,Filter,AssignedOnly:string):string;
var Totals:TWLRows; Changes:TJSONArray; Row:TJSONObject; I:Integer; Fmt:TFormatSettings; CardTitle:string;
  Breakdown:TJSONObject; Section, Cells:TJSONArray; Key:string;
const Sections:array[0..1] of string=('assignees','card');
begin
  Fmt:=DefaultFormatSettings;Fmt.DecimalSeparator:='.';
  Totals:=Db.Query('SELECT COALESCE(SUM(c.spentTime),0) FROM cards c WHERE c.boardId='+QuotedStr(BoardId)+
    ' AND c.archived=0 AND c.deletedAt IS NULL'+Filter+';');
  Result:='<section class="time-view"><h2>'+E(Words.Text('board-view-time','Time'))+'</h2>';
  if Length(Totals)=1 then Result:=Result+'<p>'+E(Words.Text('spent-time-hours','Spent time (hours)'))+' '+E(Totals[0][0])+'</p>';
  if AssignedOnly<>'' then Exit(Result+'</section>');
  if not SharedSettingOn(Db, 'disableAllExport') then
    Result := Result + '<button type="button" class="js-export-chart" data-chart-key="time" data-local-popup="time-export">' +
      E(Words.Text('export', 'Export')) + '</button><template class="js-pop-over-template" data-pop="time-export"><ul class="pop-over-list">' +
      '<li><a href="/api/boards/' + HTTPEncode(BoardId) + '/charts/time/exportPDF" download>PDF</a></li>' +
      '<li><a href="/api/boards/' + HTTPEncode(BoardId) + '/charts/time/exportExcel" download>Excel</a></li></ul></template>';
  Breakdown:=TimeBreakdown(Db,Words,BoardId,Filter);
  try
    Cells:=Breakdown.Arrays['remaining'];
    Result:=Result+'<p class="time-remaining">'+E(Cells.Strings[0])+' '+E(Cells.Strings[1])+'</p>';
    for Key in Sections do
    begin
      Section:=Breakdown.Arrays[Key];
      if Section.Count=0 then Continue;
      Result:=Result+'<section class="stats-view-section time-by-'+Key+'"><h3>'+E(Words.Text(Key,Key))+
        '</h3><table class="stats-view-table chart-data-table"><thead><tr><th>'+E(Words.Text('name','Name'))+
        '</th><th>'+E(Words.Text('hours','Hours'))+'</th></tr></thead><tbody>';
      for I:=0 to Section.Count-1 do
      begin
        Cells:=Section.Arrays[I];
        Result:=Result+'<tr><td>'+E(Cells.Strings[0])+'</td><td>'+E(Cells.Items[1].AsJSON)+'</td></tr>';
      end;
      Result:=Result+'</tbody></table></section>';
    end;
  finally Breakdown.Free;end;
  Result:=Result+'<section class="time-adjustments"><h3>'+E(Words.Text('time-adjustments','Time adjustments by author'))+
    '</h3><p>'+E(Words.Text('time-adjustment-note','Changes to recorded hours. Negative values are corrections.'))+
    '</p><table><thead><tr><th>'+E(Words.Text('card','Card'))+'</th><th>'+E(Words.Text('username','Username'))+
    '</th><th>&#916;</th><th>'+E(Words.Text('spent-time-hours','Spent time (hours)'))+'</th></tr></thead><tbody>';
  Changes:=TimeAdjustmentRows(Db,UserId,BoardId);
  try
    for I:=0 to Changes.Count-1 do
    begin
      Row:=Changes.Objects[I];
      CardTitle:=Row.Get('title','');
      Result:=Result+'<tr><td>'+E(CardTitle)+'</td><td>'+E(UserName(Db,Row.Get('userId','')))+
        '</td><td>'+E(FloatToStr(Row.Floats['delta'],Fmt))+'</td><td>'+E(FloatToStr(Row.Floats['value'],Fmt))+'</td></tr>';
    end;
  finally Changes.Free;end;
  Result:=Result+'</tbody></table></section></section>';
end;

function ScrumRecordTable(Db:TWLDb; const Collection,NativeTable:string; out ColumnName:string):string;
var Rows:TWLRows;
begin
  Result:='';
  if IsShared(Db) then
  begin
    Rows:=Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name='+QuotedStr(Collection));
    if Length(Rows)<>1 then Exit;
    Result:='"'+StringReplace(Rows[0][0],'"','""',[rfReplaceAll])+'"';
    ColumnName:='_ferretdb_sjson';
  end
  else if (NativeTable<>'') and (Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name='+QuotedStr(NativeTable)))=1) then
  begin
    Result:=NativeTable;
    ColumnName:='document';
  end;
end;

function ScrumImportIncomplete(Db:TWLDb; const BoardId:string):Boolean;
var TableName,ColumnName:string;
begin
  TableName:=ScrumRecordTable(Db,'scrumImportPending','',ColumnName);
  if (TableName<>'') and (Length(Db.Query('SELECT 1 FROM '+TableName+' WHERE json_extract('+
    ColumnName+',''$._id'')='+QuotedStr(BoardId)))>0) then Exit(True);
  TableName:=ScrumRecordTable(Db,'scrumSprints','_wl_scrum_sprints',ColumnName);
  Result:=(TableName<>'') and (Length(Db.Query('SELECT 1 FROM '+TableName+' WHERE json_extract('+
    ColumnName+',''$.boardId'')='+QuotedStr(BoardId)+' AND json_type('+ColumnName+
    ',''$.scrumImportPending'')=''true'' LIMIT 1'))>0);
end;

function ScrumRecordNames(Db:TWLDb; const BoardId,Collection,NativeTable:string):TWLRows;
var TableName,ColumnName:string;
begin
  Result:=nil;
  TableName:=ScrumRecordTable(Db,Collection,NativeTable,ColumnName);
  if TableName='' then Exit;
  Result:=Db.Query('SELECT json_extract('+ColumnName+',''$._id''), json_extract('+ColumnName+
    ',''$.name''), json_extract('+ColumnName+',''$.state'') FROM '+TableName+' WHERE json_extract('+ColumnName+',''$.boardId'')='+QuotedStr(BoardId));
end;

function ScrumCardValues(Words:TWLTranslator; const Metadata,Visibility,Side:string;
  const Sprints,Releases:TWLRows; ShowIssueBadge:Boolean; out Badge:string;
  const BoardId:string=''; const CardId:string=''; const Revision:string='0'):string;
const Fields:array[0..5] of record
  Suffix,Key,LabelKey,Caption:string;
end=(
  (Suffix:'Sprint'; Key:'sprintId'; LabelKey:'scrum-sprint'; Caption:'Sprint'),
  (Suffix:'PastSprints'; Key:'pastSprintIds'; LabelKey:'scrum-past-sprints'; Caption:'Past sprints'),
  (Suffix:'Release'; Key:'releaseIds'; LabelKey:'scrum-release'; Caption:'Release'),
  (Suffix:'IssueType'; Key:'issueType'; LabelKey:'scrum-issue-type'; Caption:'Work item type'),
  (Suffix:'AcceptanceCriteria'; Key:'acceptanceCriteria'; LabelKey:'scrum-acceptance-criteria'; Caption:'Acceptance criteria'),
  (Suffix:'BacklogRank'; Key:'backlogRank'; LabelKey:'scrum-backlog-rank'; Caption:'Backlog rank'));
var Data,Visible:TJSONObject; Value:TJSONData; I:Integer; Text,Issue,Icon,Tone,Key,LabelText,Editor,Options:string;

  function Names(const Single,Multiple:string; const Rows:TWLRows):string;
  var Item:TJSONData; Row:TWLRow; IDs:TStringList; Id:string; J:Integer;
    procedure AddId(const Id:string);
    begin if (Id<>'') and (IDs.IndexOf(Id)<0) then IDs.Add(Id); end;
  begin
    Result:='';
    IDs:=TStringList.Create;
    try
      IDs.CaseSensitive:=True;
      if Single<>'' then AddId(Data.Get(Single,''));
      Item:=Data.Find(Multiple);
      if Item is TJSONArray then
        for J:=0 to Item.Count-1 do
          if Item.Items[J] is TJSONString then AddId(Item.Items[J].AsString);
      for Id in IDs do
        for Row in Rows do
          if (Row[0]=Id) and (Row[1]<>'') then
          begin
            if Result<>'' then Result:=Result+', ';
            Result:=Result+Row[1];
            Break;
          end;
    finally IDs.Free; end;
  end;

  function SelectOptions(const Records:TWLRows; IsSprint:Boolean):string;
  var Row:TWLRow; Current:string; Selected, Member:TJSONData; J:Integer; Checked:Boolean;
  begin
    Current:=Data.Get(IfThen(IsSprint,'sprintId','releaseId'),'');
    Selected:=Data.Find('releaseIds');
    Result:='';
    if IsSprint then Result:='<option value="">—</option>';
    for Row in Records do
    begin
      if IsSprint and (Row[0]<>Current) and (Row[2]<>'planned') and (Row[2]<>'active') then Continue;
      Checked:=Row[0]=Current;
      if not IsSprint and (Selected is TJSONArray) then
        for J:=0 to Selected.Count-1 do
        begin
          Member:=Selected.Items[J];
          if (Member is TJSONString) and (Member.AsString=Row[0]) then Checked:=True;
        end;
      Result:=Result+'<option value="'+HtmlAttr(Row[0])+'"'+IfThen(Checked,' selected','')+'>'+E(Row[1])+'</option>';
    end;
  end;

begin
  Result:=''; Badge:='';
  if (Visibility='{}') and (not ShowIssueBadge or (Metadata='{}')) then Exit;
  Editor:=''; Data:=nil; Visible:=nil;
  try
    try
      Data:=ExactObject(Metadata);
      Visible:=ExactObject(Visibility);
    except Exit; end;
    Value:=Data.Find('issueType');
    if ShowIssueBadge and (Value is TJSONString) then
    begin
      Issue:=UTF8Encode(Copy(UTF8Decode(Trim(Value.AsString)),1,100));
      if Issue<>'' then
      begin
        Key:=LowerCase(StringReplace(StringReplace(StringReplace(StringReplace(Issue,' ','',[rfReplaceAll]),
          #9,'',[rfReplaceAll]),'_','',[rfReplaceAll]),'-','',[rfReplaceAll]));
        case Key of
          'bug','defect','incident','problem': begin Icon:='fa-bug'; Tone:='red'; end;
          'story','userstory','requirement': begin Icon:='fa-bookmark'; Tone:='green'; end;
          'task': begin Icon:='fa-check-square-o'; Tone:='blue'; end;
          'subtask','technicaltask': begin Icon:='fa-level-down'; Tone:='blue'; end;
          'epic','initiative','theme': begin Icon:='fa-bolt'; Tone:='purple'; end;
          'improvement','enhancement','changerequest': begin Icon:='fa-arrow-up'; Tone:='green'; end;
          'newfeature','feature': begin Icon:='fa-plus-square'; Tone:='green'; end;
          'spike','research','investigation': begin Icon:='fa-search'; Tone:='orange'; end;
          'test','testcase','qa': begin Icon:='fa-flask'; Tone:='orange'; end;
          else begin Icon:='fa-circle-o'; Tone:='grey'; end;
        end;
        Badge:='<div class="badge minicard-issue-type issue-type-'+Tone+'" title="'+HtmlAttr(Issue)+
          '"><span class="badge-icon"><i class="fa '+Icon+'"></i></span><span class="badge-text">'+E(Issue)+'</span></div>';
      end;
    end;
    for I:=Low(Fields) to High(Fields) do
    begin
      if (Side='minicard') and (Fields[I].Suffix='IssueType') then Continue;
      Value:=Visible.Find(Side+Fields[I].Suffix);
      if not (Value is TJSONBoolean) or not Value.AsBoolean then Continue;
      Text:='';
      case Fields[I].Key of
        'sprintId': Text:=Names('sprintId','',Sprints);
        'pastSprintIds': Text:=Names('','pastSprintIds',Sprints);
        'releaseIds': Text:=Names('releaseId','releaseIds',Releases);
        'backlogRank':
          begin
            Value:=Data.Find(Fields[I].Key);
            if Value is TJSONNumber then Text:=Value.AsJSON;
          end;
        else
          begin
            Value:=Data.Find(Fields[I].Key);
            if Value is TJSONString then Text:=Value.AsString;
          end;
      end;
      LabelText:=E(Words.Text(Fields[I].LabelKey,Fields[I].Caption));
      Result:=Result+'<div><strong>'+LabelText+':</strong> <span>'+E(Text)+'</span></div>';
      if (CardId='') or (Fields[I].Key='pastSprintIds') then Continue;
      case Fields[I].Key of
        'sprintId','releaseIds':
          begin
            if Fields[I].Key='sprintId' then Options:=SelectOptions(Sprints,True)
            else Options:=SelectOptions(Releases,False);
            Editor:=Editor+'<label>'+LabelText+'<select name="'+Fields[I].Key+'"'+
              IfThen(Fields[I].Key='releaseIds',' multiple','')+'>'+Options+'</select></label>';
          end;
        'backlogRank': Editor:=Editor+'<label>'+LabelText+
          '<input type="number" name="backlogRank" min="0" step="any" value="'+HtmlAttr(Text)+'"></label>';
        else Editor:=Editor+'<label>'+LabelText+'<textarea name="'+Fields[I].Key+'">'+E(Text)+'</textarea></label>';
      end;
    end;
    if Editor<>'' then
      Result:=Result+'<details><summary>'+E(Words.Text('edit','Edit'))+'</summary>'+
        '<form class="js-scrum-metadata" data-board="'+HtmlAttr(BoardId)+'" data-card="'+HtmlAttr(CardId)+
        '" data-revision="'+HtmlAttr(Revision)+'">'+Editor+'<button class="primary" type="submit">'+
        E(Words.Text('save','Save'))+'</button></form></details>';
    if Result<>'' then Result:='<div class="scrum-metadata">'+Result+'</div>';
  finally Visible.Free; Data.Free; end;
end;

function SprintSnapshotSummary(Db:TWLDb; Words:TWLTranslator; const BoardId,UserId,SprintId:string; Velocity:Boolean=False):string;
const Labels:array[0..4] of string=('Committed','Completed','Added','Removed','Incomplete');
type TReportRow=record
    Name,UnitName,Source,Policy,Days:string;
    Totals:TScrumReportTotals;
    Partial:Boolean;
  end;
var SprintTable,SprintColumn,ChunkTable,ChunkColumn,PendingTable,PendingColumn,Raw,LabelText,Estimate,UnitName,Source,Policy,
  Series,Cells,Head,Charts,Body,Scope,SavedId,GroupKey,EstimateField:string; Rows,Sprints:TWLRows; Row,SprintRow:TWLRow; Sprint,Start,Close:TJSONObject;
  V,Days:TJSONData; Started,Finished:TJSONArray; Visible:TStringList; Totals:TScrumReportTotals;
  Shared,Partial,Admin:Boolean; I,J,K,MaxCount:Integer; MaxEstimate:Double; Fmt:TFormatSettings;
  Report:array of TReportRow; GroupNames:TStringList; GroupKeys:array of string;

  function Snapshot(const Key,Kind:string; Doc:TJSONObject):TJSONArray;
  begin
    Result:=ReadScrumSnapshotCards(Db,Doc,BoardId,SavedId,Kind,ChunkTable,
      'json_extract('+QuotedStr(Raw)+','+QuotedStr('$.'+Key+'.at')+')');
  end;

  function CanReadEstimate(Doc:TJSONObject):Boolean;
  var Field:string;
  begin
    if (Doc=nil) or (Doc.Get('estimateSource','')<>'customField') then Exit(True);
    Field:=Doc.Get('estimateCustomFieldId','');
    Result:=(Field<>'') and (Length(Db.Query('SELECT 1 FROM custom_fields f JOIN custom_field_boards b '+
      'ON b.customFieldId=f.id WHERE b.boardId='+QuotedStr(BoardId)+' AND f.id='+QuotedStr(Field)+
      IfThen(Admin,'',' AND COALESCE(f.adminOnly,1)=0'))) =1);
  end;

  function NoResult:string;
  begin Result:='<p>'+E(Words.Text('scrum-no-closed-sprints','No closed sprints'))+'</p>'; end;

begin
  Result:=NoResult;
  GroupNames:=TStringList.Create; GroupNames.CaseSensitive:=True; GroupNames.Sorted:=True; GroupNames.Duplicates:=dupIgnore;
  Sprint:=nil; Visible:=nil; Started:=nil; Finished:=nil;
  try
    try
      Partial:=AssignedOnlyMember(Db,UserId,BoardId);
      if not Partial and not BoardCanRead(Db,UserId,BoardId) then Exit;
      PendingTable:=ScrumRecordTable(Db,'scrumImportPending','',PendingColumn);
      if (PendingTable<>'') and (Length(Db.Query('SELECT 1 FROM '+PendingTable+' WHERE json_extract('+
        PendingColumn+',''$._id'')='+QuotedStr(BoardId)))>0) then Exit;
      SprintTable:=ScrumRecordTable(Db,'scrumSprints','_wl_scrum_sprints',SprintColumn);
      if SprintTable='' then Exit;
      if Length(Db.Query('SELECT 1 FROM '+SprintTable+' WHERE json_extract('+SprintColumn+
        ',''$.boardId'')='+QuotedStr(BoardId)+' AND json_type('+SprintColumn+
        ',''$.scrumImportPending'')=''true'' LIMIT 1'))>0 then Exit;
      Scope:='json_extract('+SprintColumn+',''$.boardId'')='+QuotedStr(BoardId)+
        ' AND json_extract('+SprintColumn+',''$.state'')=''closed''';
      if not Velocity then Scope:=Scope+' AND json_extract('+SprintColumn+',''$._id'')='+QuotedStr(SprintId);
      Sprints:=Db.Query('SELECT json('+SprintColumn+') FROM '+SprintTable+' WHERE '+Scope+
        ' ORDER BY json_extract('+SprintColumn+',''$.completedAt''),json_extract('+SprintColumn+',''$._id'')');
      if Length(Sprints)=0 then Exit;
      Shared:=IsShared(Db);
      Admin:=BoardCanAdmin(Db,UserId,BoardId);
      if Partial then
      begin
        Visible:=TStringList.Create; Visible.Sorted:=True; Visible.CaseSensitive:=True;
        Rows:=Db.Query('SELECT c.id FROM cards c JOIN card_assignees a ON a.cardId=c.id WHERE c.boardId='+
          QuotedStr(BoardId)+' AND c.deletedAt IS NULL AND a.userId='+QuotedStr(UserId));
        for Row in Rows do Visible.Add(Row[0]);
      end;
      ChunkTable:=ScrumRecordTable(Db,'scrumSnapshotRows','',ChunkColumn);
      for SprintRow in Sprints do
      begin
        Raw:=SprintRow[0];
        if Shared then Sprint:=ExactObject(PlainDocument(Raw)) else Sprint:=ExactObject(Raw);
        try
          V:=Sprint.Find('closeSnapshot');
          if not (V is TJSONObject) then Continue;
          Close:=TJSONObject(V);
          Start:=nil;
          V:=Sprint.Find('startSnapshot');
          if V is TJSONObject then Start:=TJSONObject(V);
          UnitName:=Close.Get('unit',''); Source:=Close.Get('estimateSource','');
          Policy:=Close.Get('completionPolicy','');
          if Start<>nil then
          begin
            if UnitName='' then UnitName:=Start.Get('unit','');
            if Source='' then Source:=Start.Get('estimateSource','');
            if Policy='' then Policy:=Start.Get('completionPolicy','');
          end;
          if not CanReadEstimate(Start) or not CanReadEstimate(Close) then Continue;
          SavedId:=Sprint.Get('_id','');
          EstimateField:=Close.Get('estimateCustomFieldId','');
          if (EstimateField='') and (Start<>nil) then EstimateField:=Start.Get('estimateCustomFieldId','');
          Started:=Snapshot('startSnapshot','start',Start);
          Finished:=Snapshot('closeSnapshot','close',Close);
          ScrumSnapshotTotals(Started,Finished,Visible,Totals);
          J:=Length(Report); SetLength(Report,J+1); SetLength(GroupKeys,J+1);
          Report[J].Name:=Sprint.Get('name','');
          Report[J].UnitName:=UnitName; Report[J].Source:=Source; Report[J].Policy:=Policy;
          Report[J].Totals:=Totals; Report[J].Partial:=Partial or Close.Get('partial',False);
          Days:=ScrumWorkingDayCount(Sprint,Close);
          Report[J].Days:='—';
          if Days<>nil then try Report[J].Days:=Days.AsString; finally Days.Free; end;
          V:=TJSONArray.Create([UnitName,Source,EstimateField,Policy]);
          try GroupKeys[J]:=V.AsJSON; finally V.Free; end;
        finally FreeAndNil(Finished); FreeAndNil(Started); FreeAndNil(Sprint); end;
      end;
      if Length(Report)=0 then Exit;
      Fmt:=DefaultFormatSettings; Fmt.DecimalSeparator:='.';
      Head:='<th>'+E(Words.Text('scrum-sprint','Sprint'))+'</th><th>'+
        E(Words.Text('scrum-estimate-unit','Estimate unit'))+'</th>';
      for I:=0 to 4 do Head:=Head+'<th>'+E(Words.Text('scrum-'+ScrumReportGroups[I],Labels[I]))+'</th>';
      for GroupKey in GroupKeys do GroupNames.Add(GroupKey);
      Charts:=''; Body:='';
      for GroupKey in GroupNames do
      begin
        MaxCount:=1; MaxEstimate:=1; K:=-1;
        for J:=0 to High(Report) do
          if GroupKeys[J]=GroupKey then
          begin
            K:=J;
            for I:=0 to 4 do
            begin
              MaxCount:=Max(MaxCount,Report[J].Totals[I].Count);
              MaxEstimate:=Max(MaxEstimate,Report[J].Totals[I].Estimate);
            end;
          end;
        if K<0 then Continue;
        Charts:=Charts+'<section class="scrum-chart"><p>'+E(Report[K].UnitName)+' — '+
          E(Words.Text('scrum-source-'+Report[K].Source,Report[K].Source))+' — '+
          E(Words.Text('scrum-policy-'+Report[K].Policy,Report[K].Policy))+'</p>';
        for J:=0 to High(Report) do
        begin
          if GroupKeys[J]<>GroupKey then Continue;
          Totals:=Report[J].Totals;
          Cells:='<td>'+E(Report[J].Name)+
            IfThen(Report[J].Partial,'<p>'+E(Words.Text('scrum-partial-snapshot',
              'This sprint contains only part of the original snapshot.'))+'</p>','')+
            '</td><td>'+E(Report[J].UnitName)+'</td>';
          Series:='';
          for I:=0 to 4 do
          begin
            LabelText:=Words.Text('scrum-'+ScrumReportGroups[I],Labels[I]);
            Estimate:=FloatToStr(Totals[I].Estimate,Fmt);
            Cells:=Cells+'<td>'+IntToStr(Totals[I].Count)+' / '+E(Estimate)+' / '+IntToStr(Totals[I].Unknown)+'</td>';
            Series:=Series+'<div class="scrum-chart-series" data-count="'+IntToStr(Totals[I].Count)+
              '" data-estimate="'+HtmlAttr(Estimate)+'" data-width-count="'+IntToStr(Round(Totals[I].Count/MaxCount*100))+
              '" data-width-estimate="'+IntToStr(Round(Totals[I].Estimate/MaxEstimate*100))+'">'+
              '<span class="scrum-chart-label" data-label="'+HtmlAttr(LabelText)+'">'+E(LabelText)+': '+
              IntToStr(Totals[I].Count)+'</span><div class="scrum-chart-track" aria-hidden="true"><div class="scrum-chart-bar '+
              ScrumReportGroups[I]+'" style="width: '+IntToStr(Round(Totals[I].Count/MaxCount*100))+
              '%"></div></div><small>'+E(Words.Text('scrum-unknown-estimate','Unknown estimate'))+': '+
              IntToStr(Totals[I].Unknown)+'</small></div>';
          end;
          Charts:=Charts+'<figure class="scrum-chart-row"><figcaption><strong>'+E(Report[J].Name)+'</strong>'+
            IfThen(Report[J].Partial,'<p>'+E(Words.Text('scrum-partial-snapshot',
              'This sprint contains only part of the original snapshot.'))+'</p>','')+
            '</figcaption>'+Series+'</figure>';
          Body:=Body+'<tr>'+Cells+'<td class="scrum-working-days">'+E(Report[J].Days)+'</td></tr>';
        end;
        Charts:=Charts+'</section>';
      end;
      Result:=IfThen(Velocity and Partial,'<p class="scrum-partial-report">'+
        E(Words.Text('scrum-partial-report','Partial report: only cards currently assigned to you are included.'))+'</p>','')+
        '<label>'+E(Words.Text('cards','Cards'))+' / '+E(Words.Text('scrum-estimate','Estimate'))+
        '<select class="js-scrum-chart-metric"><option value="count">'+E(Words.Text('cards','Cards'))+
        '</option><option value="estimate">'+E(Words.Text('scrum-estimate','Estimate'))+'</option></select></label>'+
        Charts+'<div class="scrum-table-scroll"><table class="scrum-table"><thead><tr>'+Head+
        '<th>'+E(Words.Text('scrum-working-days','Planned working days'))+'</th></tr></thead><tbody>'+Body+'</tbody></table></div>';
    except Result:=NoResult; end;
  finally
    GroupNames.Free; Visible.Free;
  end;
end;

const ScrumSettingsDefaults='{"enabled":false,"productGoal":"","definitionOfDone":"","definitionOfReady":"","estimateSource":"poker",'+
  '"estimateCustomFieldId":null,"estimateUnit":"points","completionPolicy":"dueComplete",'+
  '"productOwnerId":null,"scrumMasterId":null,"developerIds":[],"workingDays":[1,2,3,4,5],"visibility":{}}';

function ScrumSettingsPanel(Db:TWLDb; Words:TWLTranslator; const BoardId,UserId:string; out RevisionAttr:string):string;
const Days:array[1..7] of string=('monday','tuesday','wednesday','thursday','friday','saturday','sunday');
  DayLabels:array[1..7] of string=('Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday');
var Rows,Members,Fields:TWLRows; Row:TWLRow; Stored,Settings:TJSONObject; V:TJSONData;
  Tbl,Col,Key,Options,Caption,Value:string; I:Integer;

  function LabelText(const Key,Fallback:string):string;
  begin Result:=E(Words.Text(Key,Fallback)); end;

  function OptionHtml(const Value,Caption:string; Selected:Boolean):string;
  begin Result:='<option value="'+HtmlAttr(Value)+'"'+IfThen(Selected,' selected','')+'>'+E(Caption)+'</option>'; end;

  function Contains(Value:TJSONData; const Wanted:string):Boolean;
  var J:Integer;
  begin
    if Value is TJSONArray then
      for J:=0 to Value.Count-1 do
        if Value.Items[J].AsString=Wanted then Exit(True);
    Result:=False;
  end;

  function Area(const Key,Caption:string; Short:Boolean):string;
  begin
    Result:='<label>'+Caption+'<textarea name="'+Key+'"'+IfThen(Short,' rows="1" maxlength="80"','')+'>'+
      E(Settings.Get(Key,''))+'</textarea></label>';
  end;

begin
  Result:=''; RevisionAttr:='';
  Rows:=Db.Query('SELECT json_extract(settings_json,''$.scrum.definitionOfReady'') FROM boards WHERE id='+QuotedStr(BoardId)+' AND archived=0');
  if (Length(Rows)=1) and (Rows[0][0]<>'') then
    Result:='<details class="js-scrum-definition-of-ready"><summary>'+LabelText('scrum-definition-of-ready','Definition of Ready')+
      '</summary><p class="scrum-definition-text">'+E(Rows[0][0])+'</p></details>';
  if not BoardCanAdmin(Db,UserId,BoardId) then Exit;
  Tbl:=ScrumRecordTable(Db,'scrumImportPending','',Col);
  if (Tbl<>'') and (Length(Db.Query('SELECT 1 FROM '+Tbl+' WHERE json_extract('+Col+',''$._id'')='+QuotedStr(BoardId)))>0) then Exit;
  Tbl:=ScrumRecordTable(Db,'scrumSprints','_wl_scrum_sprints',Col);
  if (Tbl<>'') and (Length(Db.Query('SELECT 1 FROM '+Tbl+' WHERE json_extract('+Col+
    ',''$.boardId'')='+QuotedStr(BoardId)+' AND json_type('+Col+',''$.scrumImportPending'')=''true'' LIMIT 1'))>0) then Exit;
  Rows:=Db.Query('SELECT settings_json FROM boards WHERE id='+QuotedStr(BoardId)+' AND archived=0');
  if Length(Rows)<>1 then Exit;
  Stored:=ExactObject(Rows[0][0]); Settings:=ExactObject(ScrumSettingsDefaults);
  try
    RevisionAttr:=' data-settings-revision="'+IntToStr(Stored.Get('scrumRevision',0))+'"';
    V:=Stored.Find('scrum');
    if V is TJSONObject then
      for I:=0 to V.Count-1 do
      begin
        Key:=TJSONObject(V).Names[I]; Settings.Delete(Key); Settings.Add(Key,V.Items[I].Clone);
      end;
    Members:=Db.Query('SELECT u.id,COALESCE(NULLIF(json_extract(u.profile_json,''$.fullname''),''''),u.username) FROM board_members m '+
      'JOIN users u ON u.id=m.userId WHERE m.boardId='+QuotedStr(BoardId)+' AND m.isActive=1 ORDER BY 2,1');
    Fields:=Db.Query('SELECT f.id,f.name FROM custom_fields f JOIN custom_field_boards b ON b.customFieldId=f.id '+
      'WHERE b.boardId='+QuotedStr(BoardId)+' AND f.type=''number'' ORDER BY f.name,f.id');
    Result:=Result+'<details class="scrum-settings"><summary>'+LabelText('scrum-settings','Scrum settings')+
      '</summary><form class="js-scrum-settings"><label><input type="checkbox" name="enabled"'+
      IfThen(Settings.Get('enabled',False),' checked','')+'>'+LabelText('scrum-enabled','Enable Scrum')+'</label>'+
      Area('productGoal',LabelText('scrum-product-goal','Product goal'),False)+
      Area('definitionOfDone',LabelText('scrum-definition-of-done','Definition of Done'),False)+
      Area('definitionOfReady',LabelText('scrum-definition-of-ready','Definition of Ready'),False);
    for Key in ['productOwnerId','scrumMasterId','developerIds'] do
    begin
      if Key='productOwnerId' then Caption:=LabelText('scrum-product-owner','Product Owner')
      else if Key='scrumMasterId' then Caption:=LabelText('scrum-master','Scrum Master')
      else Caption:=LabelText('scrum-developers','Developers');
      Options:='';
      if Key<>'developerIds' then Options:=OptionHtml('','—',Settings.Get(Key,'')='');
      for Row in Members do
        if Key='developerIds' then Options:=Options+OptionHtml(Row[0],Row[1],Contains(Settings.Find(Key),Row[0]))
        else Options:=Options+OptionHtml(Row[0],Row[1],Settings.Get(Key,'')=Row[0]);
      Result:=Result+'<label>'+Caption+'<select name="'+Key+'"'+IfThen(Key='developerIds',' multiple','')+'>'+Options+'</select></label>';
    end;
    Options:='';
    for I:=1 to 7 do Options:=Options+OptionHtml(IntToStr(I),Words.Text(Days[I],DayLabels[I]),Contains(Settings.Find('workingDays'),IntToStr(I)));
    Value:=Settings.Get('estimateSource','poker');
    Result:=Result+'<label>'+LabelText('scrum-working-days','Working days')+'<select name="workingDays" multiple required>'+Options+
      '</select></label><label>'+LabelText('scrum-estimate-source','Estimate source')+'<select name="estimateSource">'+
      OptionHtml('poker',Words.Text('scrum-source-poker','Planning poker estimate'),Value='poker')+
      OptionHtml('customField',Words.Text('scrum-source-customField','Numeric custom field'),Value='customField')+'</select></label>';
    Value:=Settings.Get('estimateCustomFieldId','');
    Options:=OptionHtml('','—',Value='');
    for Row in Fields do Options:=Options+OptionHtml(Row[0],Row[1],Value=Row[0]);
    Result:=Result+'<label>'+LabelText('custom-fields','Custom fields')+'<select name="estimateCustomFieldId">'+Options+
      '</select></label>'+Area('estimateUnit',LabelText('scrum-estimate-unit','Estimate unit'),True);
    Value:=Settings.Get('completionPolicy','dueComplete');
    Result:=Result+'<label>'+LabelText('scrum-completion-policy','Completion policy')+'<select name="completionPolicy">'+
      OptionHtml('dueComplete',Words.Text('scrum-policy-dueComplete','Card marked complete'),Value='dueComplete')+
      OptionHtml('doneLists',Words.Text('scrum-policy-doneLists','Card in a Done-category list'),Value='doneLists')+
      '</select></label><button class="primary" type="submit">'+LabelText('save','Save')+'</button></form></details>';
  finally Settings.Free; Stored.Free; end;
end;

function ScrumHistoryLink(Words:TWLTranslator; const BoardId,UserId:string):string;
begin
  if UserId='' then Exit('');
  Result:='<a class="button js-scrum-history" href="/b/'+HTMLEncode(HTTPEncode(BoardId))+
    '/history?group=scrum">'+E(Words.Text('history','History'))+'</a>';
end;

function BoardSprintReport(Db:TWLDb; Words:TWLTranslator; const BoardId,UserId,Route,SelectedSprint:string):string;
var Sprints:TWLRows; Sprint:TWLRow; IsSelected,Found:Boolean; BoardAttrs,SeriesAttrs,SettingsPanel,SettingsAttr:string;

  function LabelAttr(const Name,Key,Fallback:string):string;
  begin
    Result:=' data-'+Name+'="'+HtmlAttr(Words.Text(Key,Fallback))+'"';
  end;

  function Loading(const BodyClass:string):string;
  begin
    Result:='<div class="'+BodyClass+'"><p role="status">'+E(Words.Text('loading','Loading'))+'</p></div>';
  end;

  function ExportLink(const Key:string):string;
  var Download,SprintQuery:string;
  begin
    if SharedSettingOn(Db,'disableAllExport') then Exit('');
    Download:='/api/boards/'+HTTPEncode(BoardId)+'/charts/'+Key;
    SprintQuery:='?sprintId='+HTTPEncode(SelectedSprint);
    Result:='<button type="button" class="js-export-chart" data-local-popup="'+Key+'-export">'+
      E(Words.Text('export','Export'))+'</button><template class="js-pop-over-template" data-pop="'+Key+
      '-export"><ul class="pop-over-list"><li><a href="'+Download+'/exportPDF'+SprintQuery+
      '" download>PDF</a></li><li><a href="'+Download+'/exportExcel'+SprintQuery+
      '" download>Excel</a></li></ul></template>';
  end;

begin
  Sprints:=ScrumRecordNames(Db,BoardId,'scrumSprints','_wl_scrum_sprints');
  Found:=False;
  SettingsPanel:=ScrumSettingsPanel(Db,Words,BoardId,UserId,SettingsAttr);
  Result:='<section class="scrum-view" data-board="'+HtmlAttr(BoardId)+'" data-link="'+
    HtmlAttr(Route+'?view=sprint-report')+'"'+SettingsAttr+'><h2>'+E(Words.Text('board-view-sprint-report','Sprint Report'))+
    '</h2>'+ScrumHistoryLink(Words,BoardId,UserId)+'<p class="warning js-scrum-error" role="alert" hidden></p>'+SettingsPanel+'<label>'+E(Words.Text('scrum-sprint','Sprint'))+
    '<select class="js-scrum-sprint"><option value="">—</option>';
  for Sprint in Sprints do
  begin
    IsSelected:=Sprint[0]=SelectedSprint;
    Found:=Found or IsSelected;
    Result:=Result+'<option value="'+HtmlAttr(Sprint[0])+'"'+IfThen(IsSelected,' selected','')+'>'+E(Sprint[1])+'</option>';
  end;
  Result:=Result+'</select></label>';
  if not Found then
    Exit(Result+'<p>'+E(Words.Text('scrum-select-sprint','Select a sprint to view its report.'))+'</p></section>');

  BoardAttrs:=' data-board="'+HtmlAttr(BoardId)+'" data-sprint="'+HtmlAttr(SelectedSprint)+'"';
  SeriesAttrs:=LabelAttr('partial','scrum-partial-report','Partial report')+
    LabelAttr('scope','scrum-observed-scope','Scope')+LabelAttr('remaining','scrum-incomplete','Remaining')+
    LabelAttr('completed','scrum-completed','Completed');
  Result:=Result+ExportLink('scrumSprint')+SprintSnapshotSummary(Db,Words,BoardId,UserId,SelectedSprint)+
    '<section class="scrum-daily-history js-scrum-daily"'+BoardAttrs+SeriesAttrs+
    LabelAttr('loading','loading','Loading')+LabelAttr('empty','scrum-daily-empty','No observations')+
    LabelAttr('partial-snapshot','scrum-partial-snapshot','Partial snapshot')+
    LabelAttr('truncated','scrum-daily-truncated','Older observations omitted')+
    LabelAttr('cards','cards','Cards')+LabelAttr('estimate','scrum-estimate','Estimate')+
    LabelAttr('total','scrum-total','Total')+'><h3>'+E(Words.Text('scrum-daily-observations','Daily observations'))+
    '</h3>'+ExportLink('scrumDaily')+'<p>'+E(Words.Text('scrum-daily-observations-help',
      'Missing days are omitted. Unknown estimates are not zero.'))+'</p>'+
    Loading('js-scrum-daily-body')+'</section>'+
    '<section class="scrum-scope-history js-scrum-scope"'+BoardAttrs+SeriesAttrs+
    LabelAttr('empty','scrum-scope-history-empty','No changes since the sprint started.')+
    LabelAttr('inconsistent','scrum-scope-history-inconsistent','History does not reproduce this sprint’s snapshot.')+
    LabelAttr('truncated','scrum-scope-history-truncated','Only the first changes could be read.')+
    LabelAttr('cause-start','scrum-scope-cause-start','Sprint started')+
    LabelAttr('cause-scrum','scrum-scope-cause-scrum','Sprint membership changed')+
    LabelAttr('cause-custom-fields','scrum-scope-cause-customFields','Estimate changed')+
    LabelAttr('cause-dates','scrum-scope-cause-dates','Completion changed')+
    LabelAttr('cause-position','scrum-scope-cause-position','Card moved')+
    LabelAttr('cause-lifecycle','scrum-scope-cause-lifecycle','Card archived or restored')+
    '><h3>'+E(Words.Text('scrum-scope-history','Scope and burndown, change by change'))+'</h3>'+
    Loading('js-scrum-scope-body')+'</section></section>';
end;

function BoardScrumEstimateSql(Db:TWLDb; const BoardId,UserId:string; out ByDoneList:Boolean):string;
var Settings:TWLRows; FieldId:string;
begin
  Result:='json_extract(c.extra_json,''$.poker.estimation'')';
  ByDoneList:=False;
  Settings:=Db.Query('SELECT json_extract(settings_json,''$.scrum.estimateSource''),'+
    'json_extract(settings_json,''$.scrum.estimateCustomFieldId''),'+
    'json_extract(settings_json,''$.scrum.completionPolicy'') FROM boards WHERE id='+QuotedStr(BoardId));
  if Length(Settings)<>1 then Exit;
  ByDoneList:=Settings[0][2]='doneLists';
  if Settings[0][0]<>'customField' then Exit;
  FieldId:=Settings[0][1];
  Result:='(SELECT v.value FROM card_custom_field_values v JOIN custom_fields f ON f.id=v.customFieldId '+
    'JOIN custom_field_boards b ON b.customFieldId=f.id AND b.boardId=c.boardId WHERE v.cardId=c.id AND f.id='+
    QuotedStr(FieldId)+IfThen(BoardCanAdmin(Db,UserId,BoardId),'',' AND COALESCE(f.adminOnly,1)=0')+')';
end;

function BoardScrumCards(Db:TWLDb; Words:TWLTranslator; const BoardId,UserId,Slug,Link,SprintId,LimitText:string):string;
const PageSize=100;
var Limit,I,J,Hidden:Integer; Rows,Sprints,Releases:TWLRows; Row,Option:TWLRow;
  Data:TJSONObject; Item:TJSONData; Titles,Options,Scope,EstimateSql,Rank,SprintName,
  Revision,CardWrite,Estimate,BacklogName,TableName,ColumnName,LinkSeparator,Selection:string;
  ReleaseIds:TStringList; Policy:TFieldPolicy; Pending,ByDoneList:Boolean; N:Double; Fmt:TFormatSettings;

  function LabelText(const Key,Fallback:string):string;
  begin Result:=E(Words.Text(Key,Fallback)); end;

  function OptionHtml(const Value,Caption:string; Selected:Boolean):string;
  begin Result:='<option value="'+HtmlAttr(Value)+'"'+IfThen(Selected,' selected','')+'>'+E(Caption)+'</option>'; end;

begin
  Limit:=StrToIntDef(LimitText,PageSize);
  Limit:=Max(PageSize,Min(Limit,High(Integer)-PageSize));
  Scope:='c.boardId='+QuotedStr(BoardId)+' AND c.archived=0 AND c.deletedAt IS NULL'+
    ' AND COALESCE(json_extract(c.extra_json,''$.scrum.sprintId''),'''')='+QuotedStr(SprintId);
  if AssignedOnlyMember(Db,UserId,BoardId) then Scope:=Scope+
    ' AND EXISTS(SELECT 1 FROM card_assignees a WHERE a.cardId=c.id AND a.userId='+QuotedStr(UserId)+')';
  EstimateSql:=BoardScrumEstimateSql(Db,BoardId,UserId,ByDoneList);
  Rows:=Db.Query('SELECT c.id,c.title,COALESCE(json_extract(c.extra_json,''$.scrum''),''{}''),'+
    'COALESCE(json_extract(c.extra_json,''$.scrumRevision''),0),'+EstimateSql+',count(*) OVER () FROM cards c WHERE '+Scope+
    ' ORDER BY CASE WHEN json_type(c.extra_json,''$.scrum.backlogRank'') IN (''integer'',''real'') '+
    'THEN json_extract(c.extra_json,''$.scrum.backlogRank'') ELSE COALESCE(c.sort,0) END,c.id LIMIT '+IntToStr(Limit));
  Sprints:=ScrumRecordNames(Db,BoardId,'scrumSprints','_wl_scrum_sprints');
  Releases:=ScrumRecordNames(Db,BoardId,'scrumReleases','_wl_scrum_releases');
  TableName:=ScrumRecordTable(Db,'scrumImportPending','',ColumnName);
  Pending:=(TableName<>'') and (Length(Db.Query('SELECT 1 FROM '+TableName+' WHERE json_extract('+
    ColumnName+',''$._id'')='+QuotedStr(BoardId)))>0);
  TableName:=ScrumRecordTable(Db,'scrumSprints','_wl_scrum_sprints',ColumnName);
  Pending:=Pending or ((TableName<>'') and (Length(Db.Query('SELECT 1 FROM '+TableName+' WHERE json_extract('+
    ColumnName+',''$.boardId'')='+QuotedStr(BoardId)+' AND json_type('+ColumnName+',''$.scrumImportPending'')=''true'' LIMIT 1'))>0));
  BacklogName:=Words.Text('scrum-product-backlog','Product Backlog');
  SprintName:=BacklogName;
  for Option in Sprints do if Option[0]=SprintId then SprintName:=Option[1];
  Fmt:=DefaultFormatSettings; Fmt.DecimalSeparator:='.';
  Result:='<div class="scrum-table-scroll"><table class="scrum-table"><thead><tr><th>'+
    LabelText('card','Card')+'</th><th>'+LabelText('scrum-estimate','Estimate')+'</th><th>'+
    LabelText('scrum-sprint','Sprint')+'</th><th>'+LabelText('scrum-backlog-rank','Backlog rank')+'</th><th>'+
    LabelText('scrum-release','Release')+'</th><th>'+LabelText('actions','Actions')+'</th></tr></thead><tbody>';
  if Length(Rows)=0 then Result:=Result+'<tr><td colspan="6">'+LabelText('no-cards-found','No cards found')+'</td></tr>';
  for Row in Rows do
  begin
    Data:=ExactObject(Row[2]); ReleaseIds:=TStringList.Create;
    try
      ReleaseIds.CaseSensitive:=True;
      Selection:=Data.Get('releaseId','');
      if Selection<>'' then ReleaseIds.Add(Selection);
      Item:=Data.Find('releaseIds');
      if Item is TJSONArray then
        for J:=0 to Item.Count-1 do
          if (Item.Items[J] is TJSONString) and (ReleaseIds.IndexOf(Item.Items[J].AsString)<0) then
            ReleaseIds.Add(Item.Items[J].AsString);
      Titles:=''; Options:='';
      for Option in Releases do
      begin
        I:=ReleaseIds.IndexOf(Option[0]);
        Options:=Options+OptionHtml(Option[0],Option[1],I>=0);
        if I<0 then Continue;
        if Titles<>'' then Titles:=Titles+', ';
        Titles:=Titles+Option[1];
      end;
      Rank:='';
      Item:=Data.Find('backlogRank');
      if Item is TJSONNumber then Rank:=Item.AsJSON;
      Estimate:=Words.Text('scrum-unknown-estimate','Unknown estimate');
      if TryStrToFloat(Row[4],N,Fmt) and not IsNan(N) and not IsInfinite(N) and (N>=0) then Estimate:=FloatToStr(N,Fmt);
      Result:=Result+'<tr data-card-id="'+HtmlAttr(Row[0])+'"><td><a href="'+HtmlAttr(CardRoute(BoardId,Slug,Row[0]))+
        '">'+E(Row[1])+'</a></td><td>'+E(Estimate)+'</td><td>'+E(SprintName)+'</td><td>'+E(IfThen(Rank='','—',Rank))+
        '</td><td class="scrum-card-release">'+E(IfThen(Titles='','—',Titles))+'</td><td>';
      if not Pending then
      begin
        Policy:=TFieldPolicy.Create(Db,UserId,BoardId,Row[0]);
        try CardWrite:=Policy.ScopeBoardExpression(True); finally Policy.Free; end;
        if Length(Db.Query('SELECT 1 WHERE '+CardWrite))=1 then
        begin
          Revision:=Row[3];
          Result:=Result+'<form class="js-scrum-card" data-card-id="'+HtmlAttr(Row[0])+
            '" data-revision="'+HtmlAttr(Revision)+'"><label>'+LabelText('scrum-sprint','Sprint')+
            '<select name="sprintId">'+OptionHtml('',BacklogName,SprintId='');
          for Option in Sprints do
            if (Option[2]='planned') or (Option[2]='active') or (Option[0]=SprintId) then
              Result:=Result+OptionHtml(Option[0],Option[1],Option[0]=SprintId);
          Result:=Result+'</select></label><label>'+LabelText('scrum-backlog-rank','Backlog rank')+
            '<input type="number" name="backlogRank" min="0" step="any" value="'+HtmlAttr(Rank)+'"></label><label>'+
            LabelText('scrum-release','Release')+'<select name="releaseIds" multiple>'+Options+'</select><small class="scrum-multiple-help">'+
            LabelText('scrum-releases-select-help','Hold Ctrl or Cmd to select several releases.')+'</small></label><label>'+
            LabelText('scrum-issue-type','Work item type')+'<textarea name="issueType" rows="1">'+E(Data.Get('issueType',''))+
            '</textarea></label><label>'+LabelText('scrum-acceptance-criteria','Acceptance criteria')+
            '<textarea name="acceptanceCriteria">'+E(Data.Get('acceptanceCriteria',''))+
            '</textarea></label><button class="primary" type="submit">'+LabelText('save','Save')+'</button></form>';
        end;
      end;
      Result:=Result+'</td></tr>';
    finally ReleaseIds.Free; Data.Free; end;
  end;
  Result:=Result+'</tbody></table></div>';
  if Length(Rows)>0 then
  begin
    Hidden:=StrToIntDef(Rows[0][5],Length(Rows))-Length(Rows);
    if Hidden>0 then
    begin
      LinkSeparator:=IfThen(Pos('?',Link)>0,'&','?');
      Result:=Result+'<a class="button js-scrum-show-more" href="'+HtmlAttr(Link+LinkSeparator+
        'limit='+IntToStr(Limit+PageSize))+'">'+E(StringReplace(Words.Text('scrum-show-more','Show __count__ more'),
        '__count__',IntToStr(Min(PageSize,Hidden)),[rfReplaceAll]))+'</a>';
    end;
  end;
end;

function ScrumPlanningEditors(Db:TWLDb; Words:TWLTranslator;
  const BoardId,UserId,Slug,SprintId,ReleaseId,EventId:string; CanAdmin:Boolean):string;
var Cards:TWLRows; Card:TWLRow; Group,Selected,Prefix,Title,Notes,Kind,Options,Body,Links,Field,State,Revision,Timebox,CardScope,EstimateSql,DoneSql:string;
  Records:TJSONArray; Item,Current:TJSONObject; J:Integer; ByDoneList:Boolean; Fmt:TFormatSettings;
  procedure ReadRecords(const Collection,Native:string; const SprintOnly:Boolean);
  var Tbl,Col,Filter:string; Rows:TWLRows; Row:TWLRow;
  begin
    Tbl:=ScrumRecordTable(Db,Collection,Native,Col);
    if Tbl='' then Exit;
    Filter:='json_extract('+Col+',''$.boardId'')='+QuotedStr(BoardId);
    if SprintOnly then Filter:=Filter+' AND json_extract('+Col+',''$.sprintId'')='+QuotedStr(SprintId);
    Rows:=Db.Query('SELECT json('+Col+') FROM '+Tbl+' WHERE '+Filter+
      ' ORDER BY json_extract('+Col+',''$.name''),json_extract('+Col+',''$._id'')');
    for Row in Rows do
      if IsShared(Db) then Records.Add(ExactObject(PlainDocument(Row[0]))) else Records.Add(ExactObject(Row[0]));
  end;

  function Text(const Key,Fallback:string):string;
  begin Result:=E(Words.Text(Key,Fallback)); end;

  function StringField(Doc:TJSONObject; const Name:string):string;
  var V:TJSONData;
  begin
    Result:='';
    if Doc=nil then Exit;
    V:=Doc.Find(Name);
    if (V is TJSONString) or (V is TJSONNumber) then Result:=V.AsString;
  end;

  function Instant(Doc:TJSONObject; const Name:string):string;
  var V,D:TJSONData;
  begin
    Result:='';
    if Doc=nil then Exit;
    V:=Doc.Find(Name);
    if V is TJSONString then Exit(V.AsString);
    if V is TJSONNumber then
    begin
      D:=JsonDate(V.AsInt64);
      try Result:=D.AsString; finally D.Free; end;
    end;
  end;

  function Opt(const Id,Name:string; Picked:Boolean):string;
  begin Result:='<option value="'+HtmlAttr(Id)+'"'+IfThen(Picked,' selected','')+'>'+E(Name)+'</option>'; end;

  function LabelInput(const Caption,Html:string):string;
  begin Result:='<label>'+Caption+Html+'</label>'; end;

  function Area(const Name,Caption:string; Short,Required:Boolean):string;
  begin
    Result:=LabelInput(Caption,'<textarea name="'+Name+'"'+IfThen(Short,' rows="1"','')+
      IfThen(Required,' required maxlength="200"','')+'>'+E(StringField(Current,Name))+'</textarea>');
  end;

  function HasFollowUp(Doc:TJSONObject; const Id:string):Boolean;
  var V:TJSONData; I:Integer;
  begin
    if Doc=nil then Exit(False);
    V:=Doc.Find('followUpCardIds');
    if V is TJSONArray then
      for I:=0 to V.Count-1 do
        if (V.Items[I] is TJSONString) and (V.Items[I].AsString=Id) then Exit(True);
    Result:=False;
  end;

  function ReleaseTotals(const Id:string):string;
  var Totals:array[0..1] of TScrumReportTotal; Rows:TWLRows; Row:TWLRow; N:Double; Known:Boolean;
    procedure Add(Index:Integer);
    begin
      Inc(Totals[Index].Count);
      if Known then Totals[Index].Estimate:=Totals[Index].Estimate+N else Inc(Totals[Index].Unknown);
    end;

    function Caption(Index:Integer):string;
    begin
      Result:=Words.Text('scrum-total','__count__ cards / __estimate__ estimate / __unknown__ unknown');
      Result:=StringReplace(Result,'__count__',IntToStr(Totals[Index].Count),[rfReplaceAll]);
      Result:=StringReplace(Result,'__estimate__',FloatToStr(Totals[Index].Estimate,Fmt),[rfReplaceAll]);
      Result:=E(StringReplace(Result,'__unknown__',IntToStr(Totals[Index].Unknown),[rfReplaceAll]));
    end;

  begin
    FillChar(Totals,SizeOf(Totals),0);
    Rows:=Db.Query('SELECT '+EstimateSql+','+DoneSql+' FROM cards c WHERE '+CardScope+' AND c.archived=0 AND ('+
      'json_extract(c.extra_json,''$.scrum.releaseId'')='+QuotedStr(Id)+
      ' OR EXISTS(SELECT 1 FROM json_each(c.extra_json,''$.scrum.releaseIds'') WHERE value='+QuotedStr(Id)+'))');
    for Row in Rows do
    begin
      Known:=TryStrToFloat(Row[0],N,Fmt) and not IsNan(N) and not IsInfinite(N) and (N>=0);
      Add(0);
      if Row[1]='1' then Add(1);
    end;
    Result:='<p class="scrum-release-scope" data-release-id="'+HtmlAttr(Id)+'">'+
      Text('scrum-release-scope','Release scope')+': '+Caption(0)+'</p><p class="scrum-release-done" data-release-id="'+
      HtmlAttr(Id)+'">'+Text('scrum-completed','Completed')+': '+Caption(1)+'</p>';
  end;

begin
  Result:='';
  CardScope:='c.boardId='+QuotedStr(BoardId)+' AND c.deletedAt IS NULL';
  if AssignedOnlyMember(Db,UserId,BoardId) then CardScope:=CardScope+
    ' AND EXISTS(SELECT 1 FROM card_assignees a WHERE a.cardId=c.id AND a.userId='+QuotedStr(UserId)+')';
  Cards:=Db.Query('SELECT c.id,c.title FROM cards c WHERE '+CardScope+' ORDER BY c.title,c.id');
  EstimateSql:=BoardScrumEstimateSql(Db,BoardId,UserId,ByDoneList);
  DoneSql:=IfThen(ByDoneList,'EXISTS(SELECT 1 FROM lists l WHERE l.id=c.listId AND l.boardId=c.boardId AND l.scrum_category=''done'')','COALESCE(c.dueComplete,0)');
  Fmt:=DefaultFormatSettings; Fmt.DecimalSeparator:='.';
  for Group in ['release','event'] do
  begin
    if (Group='event') and (SprintId='') then Continue;
    Records:=TJSONArray.Create;
    try
      Current:=nil;
      if Group='release' then
      begin
        ReadRecords('scrumReleases','_wl_scrum_releases',False);
        Selected:=ReleaseId; Prefix:='scrum-state-'; Title:=Text('scrum-releases','Releases');
      end
      else
      begin
        ReadRecords('scrumEvents','_wl_scrum_events',True);
        Selected:=EventId; Prefix:='scrum-event-'; Title:=Text('scrum-events','Events');
      end;
      Result:=Result+'<section><h3>'+Title+'</h3>';
      Options:=Opt('',Words.Text('add','Add'),Selected='');
      for J:=0 to Records.Count-1 do
      begin
        Item:=Records.Objects[J];
        Field:=StringField(Item,'_id');
        if Field=Selected then Current:=Item;
        Options:=Options+Opt(Field,StringField(Item,'name'),Field=Selected);
        Kind:=StringField(Item,IfThen(Group='release','state','kind'));
        Notes:=StringField(Item,'notes');
        Result:=Result+'<article><h4>'+E(StringField(Item,'name'))+' — '+Text(Prefix+Kind,Kind)+'</h4>';
        if Group='release' then
          Result:=Result+ReleaseTotals(Field)+'<p>'+E(StringField(Item,'goal'))+'</p><p>'+E(Copy(Instant(Item,'plannedStart'),1,10))+
            ' — '+E(Copy(Instant(Item,'plannedEnd'),1,10))+'</p><p>'+E(Instant(Item,'releasedAt'))+'</p>'
        else
        begin
          Result:=Result+'<p>'+E(Instant(Item,'startsAt'))+'</p><p>'+Text('scrum-timebox','Timebox')+
            ': '+E(StringField(Item,'timeboxMinutes'))+'</p>';
          for Card in Cards do
            if HasFollowUp(Item,Card[0]) then Result:=Result+'<p><a href="'+HtmlAttr(CardRoute(BoardId,Slug,Card[0]))+
              '">'+E(Card[1])+'</a></p>';
        end;
        if Notes<>'' then Result:=Result+'<pre>'+E(Notes)+'</pre>';
        Result:=Result+'</article>';
      end;
      if CanAdmin then
      begin
        Revision:=StringField(Current,'revision');
        if (Current<>nil) and (Revision='') then Revision:='0';
        Result:=Result+LabelInput(Title,'<select class="js-scrum-'+Group+'-select">'+Options+'</select>')+
          '<form class="js-scrum-'+Group+'" data-'+Group+'="'+HtmlAttr(StringField(Current,'_id'))+
          '" data-revision="'+HtmlAttr(Revision)+'">';
        Body:=Area('name',Text('name','Name'),True,True);
        if Group='release' then
        begin
          State:=StringField(Current,'state');
          if State='' then State:='planned';
          Options:='';
          for Kind in ['planned','released','cancelled'] do
            Options:=Options+Opt(Kind,Words.Text(Prefix+Kind,Kind),State=Kind);
          Body:=Body+Area('goal',Text('scrum-product-goal','Product goal'),False,False)+
            LabelInput(Text('start','Start'),'<input type="date" name="plannedStart" value="'+HtmlAttr(Copy(Instant(Current,'plannedStart'),1,10))+'">')+
            LabelInput(Text('card-end','End'),'<input type="date" name="plannedEnd" value="'+HtmlAttr(Copy(Instant(Current,'plannedEnd'),1,10))+'">')+
            LabelInput(Text('status','Status'),'<select name="state">'+Options+'</select>')+
            LabelInput(Text('scrum-released-at','Released at'),'<input class="js-scrum-local-time" type="datetime-local" name="releasedAt" step="any" data-iso="'+
              HtmlAttr(Instant(Current,'releasedAt'))+'">');
        end
        else
        begin
          State:=StringField(Current,'kind'); Options:='';
          for Kind in ['planning','daily','review','retrospective'] do
            Options:=Options+Opt(Kind,Words.Text(Prefix+Kind,Kind),State=Kind);
          Timebox:=StringField(Current,'timeboxMinutes');
          if (Current=nil) and (Timebox='') then Timebox:='15';
          Body:=Body+LabelInput(Text('scrum-event-kind','Event type'),'<select name="kind">'+Options+'</select>')+
            LabelInput(Text('date','Date'),'<input class="js-scrum-local-time" type="datetime-local" name="startsAt" step="any" required data-iso="'+
              HtmlAttr(Instant(Current,'startsAt'))+'">')+LabelInput(Text('scrum-timebox','Timebox'),
              '<input type="number" name="timeboxMinutes" min="0" max="10080" value="'+HtmlAttr(Timebox)+'">');
          Links:='';
          for Card in Cards do Links:=Links+Opt(Card[0],Card[1],HasFollowUp(Current,Card[0]));
          Body:=Body+LabelInput(Text('scrum-follow-up-cards','Follow-up cards'),'<select name="followUpCardIds" multiple>'+Links+'</select>');
        end;
        Result:=Result+Body+Area('notes',Text('scrum-notes','Notes'),False,False)+
          '<button class="primary" type="submit">'+Text('save','Save')+'</button></form>';
      end;
      Result:=Result+'</section>';
    finally Records.Free; end;
  end;
end;

function ScrumImportReport(Db:TWLDb; Words:TWLTranslator; const BoardId:string):string;
var Rows:TWLRows; Losses:TJSONData; Loss:TJSONObject; I:Integer;
begin
  Result:='';
  Rows:=Db.Query('SELECT json_extract(settings_json,''$.scrumImportLosses'') FROM boards WHERE id='+QuotedStr(BoardId));
  if (Length(Rows)<>1) or (Rows[0][0]='') then Exit;
  Losses:=GetJSON(Rows[0][0]);
  try
    if not (Losses is TJSONArray) or (Losses.Count=0) then Exit;
    Result:='<details class="scrum-import-report"><summary>'+
      E(Words.Text('import','Import'))+'</summary><ul>';
    for I:=0 to Losses.Count-1 do
      if Losses.Items[I] is TJSONObject then
      begin
        Loss:=TJSONObject(Losses.Items[I]);
        Result:=Result+'<li>'+E(StringReplace(Words.Text('scrum-import-reference-omitted',
          'A source reference could not be restored: __reference__'),'__reference__',
          Loss.Get('sourceId',''),[rfReplaceAll]))+'</li>';
      end;
    Result:=Result+'</ul></details>';
  finally Losses.Free; end;
end;

function ScrumImportNotice(Db:TWLDb; Words:TWLTranslator; const BoardId,UserId:string):string;
var TableName,ColumnName:string;
begin
  Result:='';
  if not ScrumImportIncomplete(Db,BoardId) then Exit;
  Result:='<p class="warning scrum-import-pending" role="alert">'+
    E(Words.Text('scrum-import-pending','The Scrum import is incomplete.'))+'</p>';
  if not BoardCanAdmin(Db,UserId,BoardId) then Exit;
  TableName:=ScrumRecordTable(Db,'scrumImportPending','',ColumnName);
  if (TableName<>'') and (Length(Db.Query('SELECT 1 FROM '+TableName+' WHERE json_extract('+
    ColumnName+',''$._id'')='+QuotedStr(BoardId)))=1) then
    Result:=Result+'<button type="button" class="js-scrum-resume-import">'+
      E(Words.Text('scrum-import-resume','Resume Scrum import'))+'</button>';
end;

function ScrumHistoryJobNotice(Db:TWLDb; Words:TWLTranslator; const BoardId:string):string;
var Tbl,Col,Text:string; Rows:TWLRows; Job:TJSONObject; Done,Total,Percent:Integer;
begin
  Result:='';
  Tbl:=ScrumRecordTable(Db,'scrumBatchJobs','',Col);
  if Tbl='' then Exit;
  Rows:=Db.Query('SELECT json('+Col+') FROM '+Tbl+' WHERE json_extract('+Col+',''$._id'')='+QuotedStr(BoardId));
  if Length(Rows)<>1 then Exit;
  Job:=ExactObject(PlainDocument(Rows[0][0]));
  try
    if Job.Get('state','')='failed' then
      Result:='<p class="warning">'+E(Words.Text('scrum-history-job-failed',
        'A large undo or redo stopped. Press undo or redo again to continue it:'))+' '+E(Job.Get('error',''))+'</p>'
    else if Job.Get('state','')='running' then
    begin
      Total:=Max(0,Job.Get('total',0));
      Done:=EnsureRange(Job.Get('done',0),0,Total);
      Percent:=0;
      if Total>0 then Percent:=Round(100.0*Done/Total);
      Text:=Words.Text('scrum-history-job-running','Undoing or redoing a large change: __done__ of __total__ History rows');
      Text:=StringReplace(StringReplace(Text,'__done__',IntToStr(Done),[rfReplaceAll]),
        '__total__',IntToStr(Total),[rfReplaceAll]);
      Result:='<p>'+E(Text)+'</p><div class="scrum-progress"><div class="scrum-progress-bar" style="width: '+
        IntToStr(Percent)+'%"></div></div>';
    end;
    if Result<>'' then
      Result:='<div class="scrum-background-job js-scrum-history-job" aria-live="polite"'+
        IfThen(Job.Get('state','')='running',' data-history-running="true"','')+'>'+Result+'</div>';
  finally Job.Free; end;
end;

function BoardSprints(Db:TWLDb; Words:TWLTranslator; const BoardId,UserId,Slug,Route,SelectedSprint,SelectedRelease,SelectedEvent,Limit:string):string;
var Sprints,Rows:TWLRows; Row:TWLRow; Sprint:TJSONObject;
  Tbl,Col,Id,State,Revision,Link,Rollover,Capacity,Goal,Name,SettingsPanel,SettingsAttr:string;
  CanAdmin,Pending:Boolean;

  function LabelText(const Key,Fallback:string):string;
  begin Result:=E(Words.Text(Key,Fallback)); end;

  function TransferAttribute(const Name,Key,Fallback:string):string;
  begin Result:=' data-'+Name+'="'+HtmlAttr(Words.Text(Key,Fallback))+'"'; end;

  function Value(const Key:string):string;
  var Item:TJSONData;
  begin
    Result:='';
    if Sprint=nil then Exit;
    Item:=Sprint.Find(Key);
    if (Item is TJSONString) or (Item is TJSONNumber) then Result:=Item.AsString;
  end;

  function DateValue(const Key:string):string;
  var Item,D:TJSONData;
  begin
    Result:='';
    if Sprint=nil then Exit;
    Item:=Sprint.Find(Key);
    if Item is TJSONNumber then
    begin
      D:=JsonDate(Item.AsInt64);
      try Result:=Copy(D.AsString,1,10); finally D.Free; end;
    end
    else if Item is TJSONString then Result:=Copy(Item.AsString,1,10);
  end;

  function JumpOption(const Value,Text:string):string;
  begin Result:='<option value="'+HtmlAttr(Value)+'"'+IfThen(Value=Id,' selected','')+'>'+E(Text)+'</option>'; end;

  function ActionButton(const Css,Key,Fallback:string):string;
  begin
    Result:='<button type="button" class="'+Css+'" data-revision="'+HtmlAttr(Revision)+'">'+LabelText(Key,Fallback)+'</button>';
  end;

begin
  Sprint:=nil;
  Id:=''; Link:=Route+'?view=sprints';
  Sprints:=ScrumRecordNames(Db,BoardId,'scrumSprints','_wl_scrum_sprints');
  Tbl:=ScrumRecordTable(Db,'scrumImportPending','',Col);
  Pending:=(Tbl<>'') and (Length(Db.Query('SELECT 1 FROM '+Tbl+' WHERE json_extract('+Col+',''$._id'')='+
    QuotedStr(BoardId)))>0);
  Tbl:=ScrumRecordTable(Db,'scrumSprints','_wl_scrum_sprints',Col);
  if Tbl<>'' then
  begin
    Pending:=Pending or (Length(Db.Query('SELECT 1 FROM '+Tbl+' WHERE json_extract('+Col+
      ',''$.boardId'')='+QuotedStr(BoardId)+' AND json_type('+Col+',''$.scrumImportPending'')=''true'' LIMIT 1'))>0);
    if (SelectedSprint<>'') and (Pos(#0,SelectedSprint)=0) and (Length(UTF8Decode(SelectedSprint))<=200) then
    begin
      Rows:=Db.Query('SELECT json('+Col+') FROM '+Tbl+' WHERE json_extract('+Col+',''$.boardId'')='+QuotedStr(BoardId)+
        ' AND json_extract('+Col+',''$._id'')='+QuotedStr(SelectedSprint));
      if Length(Rows)=1 then
      begin
        if IsShared(Db) then Sprint:=ExactObject(PlainDocument(Rows[0][0])) else Sprint:=ExactObject(Rows[0][0]);
        Id:=SelectedSprint;
      end;
    end;
  end;
  try
    CanAdmin:=not Pending and BoardCanAdmin(Db,UserId,BoardId);
    if Id<>'' then Link:=Link+'&sprint='+HTTPEncode(Id);
    if SelectedRelease<>'' then Link:=Link+'&release='+HTTPEncode(SelectedRelease);
    if SelectedEvent<>'' then Link:=Link+'&event='+HTTPEncode(SelectedEvent);
    State:=Value('state'); Revision:=Value('revision');
    if (Id<>'') and (Revision='') then Revision:='0';
    Name:=Value('name'); Goal:=Value('goal');
    SettingsPanel:=ScrumSettingsPanel(Db,Words,BoardId,UserId,SettingsAttr);
    Result:='<section class="scrum-view" data-board="'+HtmlAttr(BoardId)+'" data-link="'+HtmlAttr(Link)+
      '" data-sprint="'+HtmlAttr(Id)+'" data-confirm-close="'+HtmlAttr(Words.Text('scrum-confirm-close','Close this sprint?'))+
      '" data-confirm-cancel="'+HtmlAttr(Words.Text('scrum-confirm-cancel','Cancel this sprint?'))+
      '"'+SettingsAttr+'><h2>'+LabelText('board-view-sprints','Sprints')+'</h2><button class="js-scrum-refresh" type="button">'+
      LabelText('refresh','Refresh')+'</button>'+ScrumHistoryLink(Words,BoardId,UserId)+'<p class="warning js-scrum-error" role="alert" hidden></p>';
    Result:=Result+ScrumHistoryJobNotice(Db,Words,BoardId);
    if Pending then Result:=Result+ScrumImportNotice(Db,Words,BoardId,UserId);
    if CanAdmin and not AssignedOnlyMember(Db,UserId,BoardId) and
      not SharedSettingOn(Db,'disableAllExport') then
      Result:=Result+'<p><a class="button js-scrum-transfer-export" download href="/api/boards/'+
        HtmlAttr(HTTPEncode(BoardId))+'/export?download=1">'+LabelText('export-board','Export board')+
        ' (WeKan JSON)</a></p>';
    Result:=Result+SettingsPanel;
    if CanAdmin then
      Result:=Result+'<details class="scrum-transfer-import" data-board="'+HtmlAttr(BoardId)+'"'+
        TransferAttribute('import','import','Import')+
        TransferAttribute('done','scrum-import-into-board-done','The Scrum planning was imported and recorded in History.')+
        TransferAttribute('choose','scrum-import-choose-file','Choose a file first.')+
        TransferAttribute('invalid','scrum-import-invalid-file','This file is not valid JSON.')+
        TransferAttribute('sprints','scrum-import-preview-sprints','Sprints: __created__ new, __matched__ matched, __skipped__ skipped')+
        TransferAttribute('releases','scrum-import-preview-releases','Releases: __created__ new, __matched__ matched, __skipped__ skipped')+
        TransferAttribute('cards','scrum-import-preview-cards','Cards: __updated__ to update, __unchanged__ unchanged, __unmatched__ not matched')+
        TransferAttribute('nothing','scrum-import-preview-nothing','Nothing to change.')+
        TransferAttribute('loss-omitted','scrum-import-reference-omitted','A source reference could not be restored: __reference__')+
        TransferAttribute('loss-card-not-matched','scrum-import-card-not-matched','A card was not found on this board: __reference__')+
        TransferAttribute('loss-card-ambiguous','scrum-import-card-ambiguous','A card matches more than one card: __reference__')+
        TransferAttribute('loss-card-on-another-board','scrum-import-card-on-another-board','A card belongs to another board: __reference__')+
        TransferAttribute('loss-record-ambiguous','scrum-import-record-ambiguous','A planning record matches more than one record: __reference__')+
        TransferAttribute('loss-record-not-imported','scrum-import-record-not-imported','A planning record could not be imported: __reference__')+
        TransferAttribute('loss-sprint-finished','scrum-import-sprint-finished','A card was not moved into a finished sprint: __reference__')+
        '><summary>'+LabelText('scrum-import-preview','Preview')+' (Scrum)</summary><p>'+
        LabelText('scrum-import-into-board-hint','Preview the transfer before importing.')+'</p><label>'+
        LabelText('scrum-import-choose-file','Choose a file first.')+
        '<input class="js-scrum-transfer-file" type="file" accept=".json,application/json"></label>'+
        '<button class="js-scrum-transfer-preview" type="button">'+LabelText('scrum-import-preview','Preview')+
        '</button><div class="js-scrum-transfer-result"></div></details>';
    if CanAdmin then Result:=Result+ScrumImportReport(Db,Words,BoardId);
    Result:=Result+'<label>'+LabelText('scrum-sprint','Sprint')+'<select class="js-scrum-sprint">'+JumpOption('','—');
    for Row in Sprints do Result:=Result+JumpOption(Row[0],Row[1]);
    Result:=Result+'</select></label>';
    if Id<>'' then
    begin
      Result:=Result+'<p>'+E(Goal)+'</p><p>'+LabelText('scrum-state-'+State,State)+'</p>';
      if CanAdmin then
      begin
        if Sprint.Get('rolloverPending',False) and (Sprint.Get('rolloverTotal',Int64(0))>0) then
          Result:=Result+'<p class="js-scrum-rollover-progress"'+
            IfThen(Value('rolloverError')='',' data-rollover-running="true"','')+'>'+E(StringReplace(StringReplace(
            Words.Text('scrum-rollover-progress','Moving the sprint''s cards on: __done__ of __total__'),
            '__done__',IntToStr(Sprint.Get('rolloverDone',Int64(0))),[rfReplaceAll]),
            '__total__',IntToStr(Sprint.Get('rolloverTotal',Int64(0))),[rfReplaceAll]))+'</p>';
        Result:=Result+'<div class="scrum-toolbar">';
        if Value('rolloverError')<>'' then
          Result:=Result+'<p class="warning js-scrum-rollover-error">'+E(Value('rolloverError'))+'</p>';
        if (State='closed') and (((Sprint.Find('rolloverPending') is TJSONArray) and
          (Sprint.Arrays['rolloverPending'].Count>0)) or Sprint.Get('rolloverPending',False)) then
          Result:=Result+'<button type="button" class="primary js-scrum-resume-close" data-revision="'+
            HtmlAttr(Value('closedFromRevision'))+'" data-rollover="'+HtmlAttr(Value('rolloverSprintId'))+'">'+
            LabelText('scrum-resume-close','Resume sprint close')+'</button>';
        if State='planned' then Result:=Result+ActionButton('primary js-scrum-start','scrum-start-sprint','Start sprint');
        if State='active' then
        begin
          Rollover:='<option value="">'+LabelText('scrum-product-backlog','Product Backlog')+'</option>';
          for Row in Sprints do
            if (Row[0]<>Id) and (Row[2]='planned') then
              Rollover:=Rollover+'<option value="'+HtmlAttr(Row[0])+'">'+E(Row[1])+'</option>';
          Result:=Result+'<label>'+LabelText('scrum-rollover-sprint','Move unfinished work to')+
            '<select class="js-scrum-rollover">'+Rollover+'</select></label>'+
            ActionButton('primary js-scrum-close','scrum-close-sprint','Close sprint');
        end;
        if (State='active') or (State='planned') then Result:=Result+'<label>'+
          LabelText('scrum-cancel-reason','Cancellation reason')+'<textarea class="js-scrum-cancel-reason" rows="1"></textarea></label>'+
          ActionButton('js-scrum-cancel','scrum-cancel-sprint','Cancel sprint');
        Result:=Result+'</div>';
      end;
    end;
    if CanAdmin then
    begin
      if (Id='') or (State='planned') then
      begin
        Capacity:=Value('capacity');
        Result:=Result+'<details><summary>'+LabelText('scrum-edit-sprint','Create or edit a planned sprint')+
          '</summary><form class="js-scrum-sprint-form" data-sprint="'+HtmlAttr(Id)+'" data-revision="'+HtmlAttr(Revision)+
          '"><label>'+LabelText('name','Name')+'<textarea name="name" required maxlength="200" rows="1">'+E(Name)+
          '</textarea></label><label>'+LabelText('scrum-sprint-goal','Sprint goal')+'<textarea name="goal">'+E(Goal)+
          '</textarea></label><label>'+LabelText('start','Start')+'<input type="date" name="plannedStart" value="'+
          HtmlAttr(DateValue('plannedStart'))+'"></label><label>'+LabelText('card-end','End')+
          '<input type="date" name="plannedEnd" value="'+HtmlAttr(DateValue('plannedEnd'))+'"></label><label>'+
          LabelText('scrum-capacity','Capacity')+'<input type="number" name="capacity" min="0" step="any" value="'+
          HtmlAttr(Capacity)+'"></label><label>'+LabelText('scrum-estimate-unit','Estimate unit')+
          '<textarea name="capacityUnit" rows="1">'+E(Value('capacityUnit'))+'</textarea></label>'+
          '<button class="primary" type="submit">'+LabelText('save','Save')+'</button>'+
          '<button class="js-scrum-new" type="button">'+LabelText('scrum-new-sprint','New sprint')+'</button></form></details>';
      end
      else Result:=Result+'<button class="js-scrum-new" type="button">'+LabelText('scrum-new-sprint','New sprint')+'</button>';
    end;
    Result:=Result+ScrumPlanningEditors(Db,Words,BoardId,UserId,Slug,Id,SelectedRelease,SelectedEvent,CanAdmin)+
      BoardScrumCards(Db,Words,BoardId,UserId,Slug,Link,Id,Limit)+'</section>';
  finally Sprint.Free; end;
end;

function FlowtimeSection(Db:TWLDb;Words:TWLTranslator;const BoardId,CardId:string;Writable:Boolean):string;
var Rows:TWLRows; StartAt:TDateTime; Active:Boolean; Base:string;

  function Button(const Action, Css, Key, Caption:string):string;
  begin
    Result:='<form method="post" action="'+HtmlAttr(Base+Action)+'" up-submit up-target=".board-wrapper">'+
      '<button class="'+Css+'" type="submit">'+E(Words.Text(Key,Caption))+'</button></form>';
  end;

begin
  Result:='';
  if not BoardAllows(Db,BoardId,'allowsFlowtime') then Exit;
  Rows:=Db.Query('SELECT COALESCE(json_extract(extra_json,''$.flowStartAt''),''''),'+
    'COALESCE(json_extract(extra_json,''$.flowInterruptions''),0) FROM cards WHERE id='+QuotedStr(CardId)+
    ' AND boardId='+QuotedStr(BoardId)+' AND archived=0 AND deletedAt IS NULL'+
    ' AND COALESCE(type,''cardType-card'')=''cardType-card'' AND json_valid(extra_json);');
  if Length(Rows)<>1 then Exit;
  Active:=FlowtimeDate(Rows[0][0],StartAt);
  if not (Active or Writable) then Exit;
  Result:='<div class="card-details-item card-details-item-flow"><h3 class="card-details-item-title">'+
    E(Words.Text('flowtime','Flowtime'))+'</h3><div class="card-flowtime">';
  Base:='/b/'+HTTPEncode(BoardId)+'/cards/'+HTTPEncode(CardId)+'/flowtime/';
  if Active then
  begin
    Result:=Result+'<div class="flow-status"><span class="flow-elapsed" data-flow-start="'+
      HtmlAttr(DateToISO8601(StartAt,True))+'">00:00:00</span><span class="flow-interruptions">'+
      E(StringReplace(Words.Text('flow-interruptions','%s interruptions'),'%s',Rows[0][1],[rfReplaceAll]))+'</span></div>';
    if Writable then Result:=Result+
      Button('interrupt','primary js-add-flow-interruption','flow-add-interruption','Add Interruption')+
      Button('stop','negate js-stop-flow','flow-stop','Stop Flow');
  end
  else Result:=Result+Button('start','primary js-start-flow','flow-start','Start Flow');
  Result:=Result+'</div></div>';
end;

function PomodoroSection(Db:TWLDb;Words:TWLTranslator;const BoardId,CardId:string;Writable:Boolean):string;
var State:TViewPomodoro; Base:string;
begin
  Result:='';
  if not BoardAllows(Db,BoardId,'allowsPomodoro') or not ReadViewPomodoro(Db,BoardId,CardId,State) then Exit;
  if (State.Phase='') and not Writable then Exit;
  Base:='/b/'+HTTPEncode(BoardId)+'/cards/'+HTTPEncode(CardId)+'/pomodoro/';
  Result:='<div class="card-details-item card-details-item-pomodoro"><h3 class="card-details-item-title">'+
    E(Words.Text('pomodoro','Pomodoro'))+'</h3><div class="card-pomodoro">';
  if State.Phase<>'' then
  begin
    Result:=Result+'<div class="pomodoro-status"><span class="pomodoro-phase">'+
      E(IfThen(State.Phase='work',Words.Text('pomodoro-work','Work'),Words.Text('pomodoro-break','Break')))+'</span>'+
      '<span class="pomodoro-remaining" data-pomodoro-end="'+HtmlAttr(DateToISO8601(State.Deadline,True))+
      '" data-started="'+HtmlAttr(DateToISO8601(State.StartAt,True))+'" data-phase="'+HtmlAttr(State.Phase)+
      '" data-advance="'+HtmlAttr(IfThen(Writable,Base+'advance',''))+'">00:00</span><span class="pomodoro-count">'+
      E(StringReplace(Words.Text('pomodoro-completed','%s completed'),'%s',IntToStr(State.Count),[rfReplaceAll]))+'</span></div>';
    if Writable then
      Result:=Result+'<form method="post" action="'+HtmlAttr(Base+'stop')+'" up-submit up-target=".board-wrapper">'+
        '<button class="negate js-stop-pomodoro" type="submit">'+E(Words.Text('stop','Stop'))+'</button></form>';
  end
  else
    Result:=Result+'<form method="post" action="'+HtmlAttr(Base+'start')+'" up-submit up-target=".board-wrapper">'+
      '<input class="js-pomodoro-work-minutes" type="number" name="minutes" min="1" max="1440" value="'+IntToStr(State.Minutes)+
      '" required aria-label="'+HtmlAttr(Words.Text('pomodoro-work','Work')+' ('+Words.Text('minutes','minutes')+')')+'">'+
      '<button class="primary js-start-pomodoro" type="submit">'+E(Words.Text('pomodoro-start','Start Pomodoro'))+'</button></form>';
  Result:=Result+'</div></div>';
end;

function ScrumCheckpointFailed(const ColumnName:string):string;
begin
  Result:='json_extract('+ColumnName+',''$.lastFailure.error'') IN '+
    '(''scrum-conflict'',''not-authorized'',''invalid-scrum-reference'',''invalid-scrum-history'',''invalid-scrum'')';
end;

function ScrumCheckpointKeySql(const ColumnName:string):string;
begin
  Result:='coalesce(nullif(json_extract('+ColumnName+',''$.operationId''),''''),'+
    '''row:'' || nullif(json_extract('+ColumnName+',''$.rowId''),''''))';
end;

function ScrumCheckpointUnclaimedSql(const ColumnName:string):string;
begin
  Result:='coalesce(json_type('+ColumnName+',''$.resolving''),''null'')=''null''';
end;

function StoppedScrumCheckpoint(Db:TWLDb; const BoardId:string):TWLRows;
var TableName,ColumnName:string;
begin
  Result:=nil;
  TableName:=ScrumRecordTable(Db,'scrumHistoryPending','_wl_scrum_history_pending',ColumnName);
  if TableName='' then Exit;
  Result:=Db.Query('SELECT '+ScrumCheckpointKeySql(ColumnName)+', json_extract('+ColumnName+',''$.direction''), json_extract('+ColumnName+',''$.userId''), json('+ColumnName+'), '+ScrumCheckpointUnclaimedSql(ColumnName)+' FROM '+TableName+' WHERE json_extract('+ColumnName+',''$._id'')='+
    QuotedStr(BoardId)+' AND '+ScrumCheckpointFailed(ColumnName)+' LIMIT 1');
end;

function CheckpointPlanningRemovalGuard(Db:TWLDb; const BoardId,Kind,Id:string):string;
var Single,Multiple:string;
  procedure ExcludeReferences(const Collection,Path:string);
  var Tbl,Col:string;
  begin
    Tbl:=ScrumRecordTable(Db,Collection,'',Col);
    if Tbl<>'' then
      Result:=Result+' AND NOT EXISTS(SELECT 1 FROM '+Tbl+' WHERE json_extract('+Col+
        ',''$.boardId'')='+QuotedStr(BoardId)+' AND json_extract('+Col+','+QuotedStr(Path)+')='+QuotedStr(Id)+')';
  end;
begin
  Result:='1';
  if Kind='scrum-event' then Exit;
  if Kind='scrum-sprint' then begin Single:='sprintId'; Multiple:='pastSprintIds'; end
  else begin Single:='releaseId'; Multiple:='releaseIds'; end;
  Result:=Result+' AND NOT EXISTS(SELECT 1 FROM cards WHERE boardId='+QuotedStr(BoardId)+
    ' AND (json_extract(extra_json,'+QuotedStr('$.scrum.'+Single)+')='+QuotedStr(Id)+
    ' OR EXISTS(SELECT 1 FROM json_each(extra_json,'+QuotedStr('$.scrum.'+Multiple)+') WHERE value='+QuotedStr(Id)+')))';
  ExcludeReferences('swimlanes','$.scrum.'+Single);
  if Kind='scrum-sprint' then
  begin
    ExcludeReferences('scrumEvents','$.sprintId');
    ExcludeReferences('scrumSprints','$.rolloverSprintId');
    ExcludeReferences('scrumDailySnapshots','$.sprintId');
  end;
end;

function PrepareCheckpointPlanningUpdate(Db:TWLDb; const BoardId,Kind,Id:string;
  BeforeDoc,AfterDoc:TJSONObject; const BeforeIncarnation,AfterIncarnation:string; Revision:Int64; out Statement:string; out WasApplied:Boolean):Boolean;
const Hints='{"revision":"int","createdAt":"date","updatedAt":"date","plannedStart":"date","plannedEnd":"date",'+
  '"releasedAt":"date","startsAt":"date","startedAt":"date","cancelledAt":"date","completedAt":"date",'+
  '"startSnapshot.at":"date","closeSnapshot.at":"date","provenance.sourceTimestamp":"date"}';
var Collection,Tbl,Col,Scope,Snapshot,Literal,Field,RemovalGuard:string; Rows:TWLRows;
  Live,Comparable,BeforeState,AfterState:TJSONObject; Value:TJSONData; Current:Int64;

  procedure Normalize(Doc:TJSONObject);
  var Name:string; Entry:TJSONData; Millis:Int64;
    procedure ConvertDate(Obj:TJSONObject; const Key:string);
    begin
      Entry:=Obj.Find(Key);
      if (Entry is TJSONString) and HistoryDateMillis(Entry,Millis) then
      begin Obj.Delete(Key); Obj.Add(Key,Millis); end;
    end;
  begin
    StripScrumPlanningRuntime(Doc);
    for Name in ['createdAt','plannedStart','plannedEnd','releasedAt','startsAt','startedAt','cancelledAt','completedAt'] do
      ConvertDate(Doc,Name);
    for Name in ['startSnapshot','closeSnapshot'] do
      if Doc.Find(Name) is TJSONObject then ConvertDate(Doc.Objects[Name],'at');
    if Doc.Find('provenance') is TJSONObject then ConvertDate(Doc.Objects['provenance'],'sourceTimestamp');
  end;

begin
  Result:=False; Statement:=''; WasApplied:=False;
  case Kind of
    'scrum-sprint': Collection:='scrumSprints';
    'scrum-release': Collection:='scrumReleases';
    'scrum-event': Collection:='scrumEvents';
    else Exit;
  end;
  Tbl:=ScrumRecordTable(Db,Collection,'',Col);
  if Tbl='' then Exit;
  Scope:='json_extract('+Col+',''$._id'')='+QuotedStr(Id)+
    ' AND json_extract('+Col+',''$.boardId'')='+QuotedStr(BoardId);
  Rows:=Db.Query('SELECT json('+Col+') FROM '+Tbl+' WHERE '+Scope);
  if Length(Rows)=0 then
  begin
    if BeforeDoc=nil then
    begin
      Statement:='SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM '+Tbl+' WHERE json_extract('+Col+',''$._id'')='+
        QuotedStr(Id)+') THEN 1 ELSE json(''Scrum planning record reappeared'') END; ';
      Exit(True);
    end;
    if AfterDoc<>nil then Exit;
    BeforeState:=TJSONObject(BeforeDoc.Clone);
    try
      Normalize(BeforeState);
      BeforeState.Add('revision',Revision);
      BeforeState.Add('updatedAt',DateTimeToUnix(Now,False)*1000+MilliSecondOf(Now));
      if BeforeIncarnation<>'' then BeforeState.Add('incarnation',BeforeIncarnation);
      Statement:='SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM '+Tbl+' WHERE json_extract('+Col+',''$._id'')='+
        QuotedStr(Id)+') THEN 1 ELSE json(''Scrum planning record reappeared'') END; '+
        InsertDocSql(Db,Collection,BeforeState,Hints);
      WasApplied:=True;
      Exit(True);
    finally BeforeState.Free; end;
  end;
  if Length(Rows)<>1 then Exit;
  Snapshot:=Rows[0][0];
  Live:=ExactObject(PlainDocument(Snapshot));
  Comparable:=TJSONObject(Live.Clone);
  BeforeState:=nil;
  if BeforeDoc<>nil then BeforeState:=TJSONObject(BeforeDoc.Clone);
  AfterState:=nil;
  if AfterDoc<>nil then AfterState:=TJSONObject(AfterDoc.Clone);
  try
    Normalize(Comparable);
    if BeforeState<>nil then Normalize(BeforeState);
    if AfterState<>nil then Normalize(AfterState);
    Current:=Live.Get('revision',Int64(-1));
    Scope:=Scope+' AND json('+Col+')='+QuotedStr(Snapshot);
    Statement:='SELECT CASE WHEN EXISTS(SELECT 1 FROM '+Tbl+' WHERE '+Scope+
      ') THEN 1 ELSE json(''Scrum planning record changed'') END; ';
    if BeforeState=nil then
    begin
      if (Current<>1) or (AfterState=nil) or
        ((AfterIncarnation<>'') and (Live.Get('incarnation','')<>AfterIncarnation)) or
        (CanonicalHistoryValue(Comparable)<>CanonicalHistoryValue(AfterState)) then Exit;
      RemovalGuard:=CheckpointPlanningRemovalGuard(Db,BoardId,Kind,Id);
      if Length(Db.Query('SELECT 1 WHERE '+RemovalGuard))<>1 then Exit;
      Statement:=Statement+'SELECT CASE WHEN '+RemovalGuard+
        ' THEN 1 ELSE json(''Scrum planning record has references'') END; '+
        'DELETE FROM '+Tbl+' WHERE '+Scope+'; ';
      WasApplied:=True;
      Exit(True);
    end;
    if (Current=Revision) and (CanonicalHistoryValue(Comparable)=CanonicalHistoryValue(BeforeState)) then
      Exit((BeforeIncarnation='') or (Live.Get('incarnation','')=BeforeIncarnation));
    if AfterState=nil then Exit;
    if (Current<>Revision+1) or (CanonicalHistoryValue(Comparable)<>CanonicalHistoryValue(AfterState)) then Exit;
    for Field in ['createdAt','createdBy'] do
      if CanonicalHistoryValue(BeforeState.Find(Field))<>CanonicalHistoryValue(AfterState.Find(Field)) then Exit;
    for Field in ['updatedAt','updatedBy','incarnation','rolloverPending','rolloverTotal','rolloverDone','rolloverError','rolloverLease'] do
    begin
      Value:=Live.Find(Field);
      if Value<>nil then BeforeState.Add(Field,Value.Clone);
    end;
    BeforeState.Add('revision',Revision);
    Literal:=QuotedStr(TypedDocument(BeforeState.AsJSON,Snapshot,Hints));
    Statement:=Statement+'UPDATE '+Tbl+' SET '+Col+'=CASE WHEN typeof('+Col+')=''blob'' THEN jsonb('+
      Literal+') ELSE '+Literal+' END WHERE '+Scope+'; ';
    WasApplied:=True;
    Result:=True;
  finally AfterState.Free; BeforeState.Free; Comparable.Free; Live.Free; end;
end;

function PrepareCheckpointMetadataRollback(Db:TWLDb; const BoardId,Raw:string;
  out Sql:string; out Applied,Total:Integer):Boolean;
var Checkpoint,Live:TJSONData; BeforeRows,AfterRows,Revisions,Incarnations:TJSONArray;
  BeforeRow,AfterRow,BeforeDoc,AfterDoc:TJSONObject; BeforeIncarnation,AfterIncarnation:string;
  I:Integer; Revision,Current:Int64; Id,Kind,Scope,BeforeMeta,AfterMeta,LiveMeta,Tbl,Col,Original,Guard,Mutation,SettingsField:string;
  Rows:TWLRows; Seen:TStringList; WasApplied:Boolean; PlanChanged:Boolean;
begin
  Result:=False; Sql:=''; Applied:=0; Total:=0;
  Checkpoint:=GetJSON(Raw);
  Seen:=TStringList.Create;
  try
    Seen.CaseSensitive:=True;
    if not (Checkpoint.FindPath('before.records') is TJSONArray) or
      not (Checkpoint.FindPath('content.records') is TJSONArray) or
      not (Checkpoint.FindPath('revisions') is TJSONArray) then Exit;
    BeforeRows:=TJSONArray(Checkpoint.FindPath('before.records'));
    AfterRows:=TJSONArray(Checkpoint.FindPath('content.records'));
    Revisions:=TJSONArray(Checkpoint.FindPath('revisions'));
    Incarnations:=nil;
    if Checkpoint.FindPath('incarnations') is TJSONArray then
      Incarnations:=TJSONArray(Checkpoint.FindPath('incarnations'));
    Total:=BeforeRows.Count;
    if (Total=0) or (Total<>AfterRows.Count) or (Total<>Revisions.Count) then Exit;
    for I:=0 to Total-1 do
    begin
      if not (BeforeRows.Items[I] is TJSONObject) or not (AfterRows.Items[I] is TJSONObject) then Exit;
      BeforeRow:=BeforeRows.Objects[I]; AfterRow:=AfterRows.Objects[I];
      Id:=BeforeRow.Get('id',''); Kind:=BeforeRow.Get('type','');
      if (Id='') or (Pos(#0,Id)>0) or (Seen.IndexOf(Kind+':'+Id)>=0) or
        (Id<>AfterRow.Get('id','')) or
        (AfterRow.Get('type','')<>Kind) then Exit;
      BeforeDoc:=nil;
      Revision:=-1;
      if BeforeRow.Find('document') is TJSONObject then
      begin
        BeforeDoc:=BeforeRow.Objects['document'];
        if not (Revisions.Items[I] is TJSONNumber) or not TryStrToInt64(Revisions.Items[I].AsJSON,Revision) or
          (Revision<0) or (Revision=High(Int64)) then Exit;
      end
      else if not (BeforeRow.Find('document') is TJSONNull) or not (Revisions.Items[I] is TJSONNull) then Exit;
      AfterDoc:=nil;
      if AfterRow.Find('document') is TJSONObject then AfterDoc:=AfterRow.Objects['document']
      else if not (AfterRow.Find('document') is TJSONNull) then Exit;
      Seen.Add(Kind+':'+Id);
      if (BeforeDoc=nil) and (AfterDoc=nil) then Exit;
      if (BeforeDoc<>nil) and ((BeforeDoc.Get('_id','')<>Id) or (BeforeDoc.Get('boardId','')<>BoardId)) then Exit;
      if (AfterDoc<>nil) and ((AfterDoc.Get('_id','')<>Id) or (AfterDoc.Get('boardId','')<>BoardId)) then Exit;
      if (Kind='board') and (Id<>BoardId) then Exit;
      if (Kind<>'card') and (Kind<>'list') and (Kind<>'swimlane') and (Kind<>'board') then
      begin
        BeforeIncarnation:=''; AfterIncarnation:='';
        if (Incarnations<>nil) and (I<Incarnations.Count) and (Incarnations.Items[I] is TJSONObject) then
        begin
          BeforeIncarnation:=Incarnations.Objects[I].Get('before','');
          AfterIncarnation:=Incarnations.Objects[I].Get('after','');
        end;
        if not PrepareCheckpointPlanningUpdate(Db,BoardId,Kind,Id,BeforeDoc,AfterDoc,
          BeforeIncarnation,AfterIncarnation,Revision,Mutation,WasApplied) then Exit;
        if WasApplied then Inc(Applied);
        Sql:=Sql+Mutation;
        Continue;
      end;
      if (BeforeDoc=nil) or (AfterDoc=nil) or not (BeforeDoc.Find('scrum') is TJSONObject) or not (AfterDoc.Find('scrum') is TJSONObject) then Exit;
      BeforeMeta:=CanonicalHistoryValue(BeforeDoc.Find('scrum'));
      AfterMeta:=CanonicalHistoryValue(AfterDoc.Find('scrum'));
      Scope:='id='+QuotedStr(Id)+' AND boardId='+QuotedStr(BoardId);
      if Kind<>'swimlane' then Scope:=Scope+' AND deletedAt IS NULL';
      Guard:='EXISTS(SELECT 1 FROM '+Kind+'s WHERE '+Scope+')';
      if Kind='board' then
      begin
        Scope:='id='+QuotedStr(BoardId)+' AND COALESCE(archived,0)=0';
        Rows:=Db.Query('SELECT settings_json FROM boards WHERE '+Scope);
        if Length(Rows)<>1 then Exit;
        Original:=Rows[0][0];
        Live:=GetJSON(Original);
        Scope:=Scope+' AND settings_json='+QuotedStr(Original);
        Guard:='EXISTS(SELECT 1 FROM boards WHERE '+Scope+')';
      end
      else if Kind='card' then
      begin
        Rows:=Db.Query('SELECT extra_json FROM cards WHERE '+Scope);
        if Length(Rows)<>1 then Exit;
        Original:=Rows[0][0];
        Live:=GetJSON(Original);
        Scope:=Scope+' AND extra_json='+QuotedStr(Original);
        Guard:='EXISTS(SELECT 1 FROM cards WHERE '+Scope+')';
      end
      else Live:=ReadScrumContainer(Db,BoardId,Kind,Id,Tbl,Col,Original);
      try
        if not (Live is TJSONObject) then Exit;
        Current:=TJSONObject(Live).Get('scrumRevision',Int64(0));
        LiveMeta:=CanonicalHistoryValue(TJSONObject(Live).Find('scrum'));
        if (Kind='list') or (Kind='swimlane') then Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+Tbl+' WHERE json('+Col+')='+QuotedStr(Original)+')';
        Mutation:='';
        if (Current<>Revision) or (LiveMeta<>BeforeMeta) then
        begin
          if (Current<>Revision+1) or (LiveMeta<>AfterMeta) then Exit;
          Inc(Applied);
          if Kind='card' then
            Mutation:='UPDATE cards SET extra_json=json_set(extra_json,''$.scrum'',json('+QuotedStr(BeforeMeta)+
              '),''$.scrumRevision'','+IntToStr(Revision)+') WHERE '+Scope+'; '
          else if Kind='board' then
          begin
            PlanChanged:=False;
            for SettingsField in ['estimateSource','estimateCustomFieldId','estimateUnit','completionPolicy'] do
              if CanonicalHistoryValue(BeforeDoc.Objects['scrum'].Find(SettingsField))<>
                CanonicalHistoryValue(AfterDoc.Objects['scrum'].Find(SettingsField)) then PlanChanged:=True;
            if PlanChanged then
            begin
              Tbl:=ScrumRecordTable(Db,'scrumSprints','',Col);
              if Tbl<>'' then
                Guard:=Guard+' AND NOT EXISTS(SELECT 1 FROM '+Tbl+' WHERE json_extract('+Col+',''$.boardId'')='+
                  QuotedStr(BoardId)+' AND json_extract('+Col+',''$.state'')=''active'')';
            end;
            if Length(Db.Query('SELECT 1 WHERE '+Guard))<>1 then Exit;
            Mutation:='UPDATE boards SET settings_json=json_set(settings_json,''$.scrum'',json('+QuotedStr(BeforeMeta)+
              '),''$.scrumRevision'','+IntToStr(Revision)+') WHERE '+Scope+'; ';
          end
          else Mutation:=ScrumContainerStorageSql(Db,BoardId,Kind,Id,Tbl,Col,Original,
            TJSONObject(Live),BeforeDoc.Objects['scrum'],Revision,Guard);
        end;
        Sql:=Sql+'SELECT CASE WHEN '+Guard+' THEN 1 ELSE json(''Scrum metadata changed'') END; '+Mutation;
      finally Live.Free; end;
    end;
    Result:=True;
  finally Seen.Free; Checkpoint.Free; end;
end;

function ScrumCheckpointNotice(Db:TWLDb; Words:TWLTranslator; const BoardId,UserId:string):string;
var Pending:TWLRows; Sql,Counts:string; Applied,Total:Integer;
begin
  Result:='';
  if (UserId='') or not BoardCanWrite(Db,UserId,BoardId) then Exit;
  Pending:=StoppedScrumCheckpoint(Db,BoardId);
  if Length(Pending)=0 then Exit;
  Result:='<div class="history-recovery-notice history-checkpoint-notice js-history-checkpoint-notice"'+
    ' role="status" aria-live="polite" data-board="'+HtmlAttr(BoardId)+'" data-key="'+HtmlAttr(Pending[0][0])+
    '" data-confirm="'+HtmlAttr(Words.Text('scrum-history-checkpoint-discard-confirm','Keep every record as it is now, including the changes the stopped operation already wrote?'))+'"><p>'+
    E(Words.Text('scrum-history-checkpoint-stuck','A Scrum History operation is blocked.'))+'</p>';
  if not BoardCanAdmin(Db,UserId,BoardId) then
    Result:=Result+'<p class="quiet">'+
      E(Words.Text('scrum-history-checkpoint-ask-admin','A board administrator can roll it back or keep the board as it is.'))+'</p>'
  else if IsShared(Db) and (Pending[0][0]<>'') and (Pending[0][4]='1') then
  begin
    if PrepareCheckpointMetadataRollback(Db,BoardId,Pending[0][3],Sql,Applied,Total) then
    begin
      Counts:=Words.Text('scrum-history-checkpoint-counts','');
      Counts:=StringReplace(Counts,'__applied__',IntToStr(Applied),[rfReplaceAll]);
      Counts:=StringReplace(Counts,'__total__',IntToStr(Total),[rfReplaceAll]);
      Counts:=StringReplace(Counts,'__pending__',IntToStr(Total-Applied),[rfReplaceAll]);
      Counts:=StringReplace(Counts,'__conflicted__','0',[rfReplaceAll]);
      Result:=Result+'<p class="quiet js-history-checkpoint-counts">'+E(Counts)+'</p>'+
        '<p class="quiet">'+E(Words.Text('scrum-history-checkpoint-hint',''))+'</p>'+
        '<button type="button" class="js-history-checkpoint-rollback">'+
        E(Words.Text('scrum-history-checkpoint-rollback','Roll back'))+'</button>';
    end;
    Result:=Result+'<button type="button" class="js-history-checkpoint-discard">'+
      E(Words.Text('scrum-history-checkpoint-discard','Keep the board as it is'))+'</button>'+
      '<p class="warning js-history-checkpoint-error" role="alert" hidden></p>';
  end;
  Result:=Result+'</div>';
end;

function ResolveScrumCheckpoint(Db:TWLDb; const BoardId,UserId,Key,Action:string; out Answer:string):Integer;
var TableName,ColumnName,Scope,Guard,AuditSql,RollbackSql,Detail,State:string; Rows:TWLRows; Event:TJSONObject; Applied,Total:Integer;
begin
  Answer:='{"error":"scrum-history-recovery","reason":"The checkpoint cannot be resolved in its current state."}';
  Result:=409;
  if (Key='') or (Length(Key)>300) or (Pos(#0,Key)>0) or not IsShared(Db) then Exit;
  if not BoardAdminPermission(Db,UserId,BoardId,Guard) then Exit;
  TableName:=ScrumRecordTable(Db,'scrumHistoryPending','',ColumnName);
  Answer:='{"result":{"changed":false,"state":"absent","action":"'+Action+'"}}';
  if TableName='' then Exit(200);
  Scope:='json_extract('+ColumnName+',''$._id'')='+QuotedStr(BoardId)+
    ' AND '+ScrumCheckpointKeySql(ColumnName)+'='+QuotedStr(Key);
  Rows:=Db.Query('SELECT json('+ColumnName+') FROM '+TableName+' WHERE '+Scope);
  if Length(Rows)=0 then Exit(200);
  Answer:='{"error":"scrum-history-recovery","reason":"The checkpoint changed or another recovery is active."}';
  Scope:=Scope+' AND '+ScrumCheckpointFailed(ColumnName)+
    ' AND '+ScrumCheckpointUnclaimedSql(ColumnName);
  Scope:=Scope+' AND json('+ColumnName+')='+QuotedStr(Rows[0][0]);
  RollbackSql:=''; State:='discarded';
  Detail:='Discarded stopped Scrum History checkpoint '+Key+' and left the records as they were.';
  if Action='rollback' then
  begin
    if not PrepareCheckpointMetadataRollback(Db,BoardId,Rows[0][0],RollbackSql,Applied,Total) then Exit;
    State:='rolled-back';
    Detail:='Resolved stopped Scrum History checkpoint '+Key+' and rolled back '+
      IntToStr(Applied)+' of '+IntToStr(Total)+' records.';
  end;
  if not EnsureSharedCollection(Db,'recoveryEvents') then Exit;
  Event:=TJSONObject.Create(['_id',NewId,'type','scrum-history-checkpoint-resolved','severity','warning',
    'source','scrum-history','detail',Detail,
    'userId',UserId,'createdAt',DateTimeToUnix(Now,False)*1000,'done',True,'deletedData',False]);
  try
    Event.Add('boardIds',TJSONArray.Create([BoardId]));
    AuditSql:=InsertDocSql(Db,'recoveryEvents',Event,'{"createdAt":"date"}');
  finally Event.Free; end;
  if AuditSql='' then Exit;
  if not Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN '+Guard+
    ' AND EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Scope+') THEN 1 ELSE json(''Checkpoint changed'') END; '+
    RollbackSql+'DELETE FROM '+TableName+' WHERE '+Scope+'; '+AuditSql+'COMMIT;') then
  begin
    Db.Exec('ROLLBACK;');
    Exit;
  end;
  Answer:='{"result":{"changed":true,"state":"'+State+'","action":"'+Action+'"}}';
  Result:=200;
end;

function BoardContent(Db: TWLDb; const S: TWLSession; Words: TWLTranslator; const BoardId, CardId: string;
  out BoardTitle: string; out Found: Boolean; Query: TStrings = nil): string;
type TListFieldSummary = record
  ListId, LaneId: string;
  Sum, Lowest, Highest: Double;
  FirstDate, LastDate: TDateTime;
  WithValue, WithDate, CardCount: Integer;
end;
var B, Lanes, Lists, Cards, Card, Reveal, WipCounts, R: TWLRows; i, j, k: Integer; Route, Canvas, Details, Composer: string;
  RevealId, RevealLane, RevealList, CurrentList, CurrentLane, AssignedCond: string;
  Selector: TSelectionScope; Writable, CanExport, Maximized, TextEditor, CanCreateLabel, BoardDates, Folded, ListFolded: Boolean;
  SharedRow, FirstLane, CalendarView, CalendarMode, MultiCalendar, TimeView, SprintReport, Velocity, ProductBacklog, SprintPlanning: Boolean;
  Width, SharedWidth, LaneHeight: Integer; PlainLinks, PlainSource, LaneHasCurrent, WidthLocked, FixedWidth, PersonalWidth, AutoWidth, LaneHeightLocked: Boolean;
  HeightValue: Double;
  DesktopDragHandles: Boolean;
  Shows: TMinicardShows; MiniRuleButtons, Header, LaneColor, FilterCond, CardSort, SortSql, SelectedView, WipPopup, WipBadges, SummaryFieldScope, NumericBadge: string; Filter: TBoardFilter; Sections: TSectionBodies; CardCollapse, CardCollapsed, MinicardFolded, WipExceeded: Boolean;
  ScrumVisibility,ScrumValues,IssueBadge,CardKey,LabelMarkup,SourceLink,ParentPath,CoverPath,MiniListTitle,FieldMarkup,FieldBoard,FieldCard,SelectedSprint,SelectedRelease,SelectedEvent,ScrumLimit,SettingsPanel,SettingsAttr:string;
  SprintNames,ReleaseNames,ScrumSettings:TWLRows;
  ShowIssueBadge, ShowNumericTotals:Boolean;
  ListFieldSummaries: array of TListFieldSummary;
  function WipGroupBadges(const ListId: string; out Exceeded: Boolean): string;
  var Row: TWLRow; Caption: string;
  begin
    Result := ''; Exceeded := False;
    for Row in WipCounts do
      if Row[0] = ListId then
      begin
        if Row[4] = '1' then Exceeded := True;
        Caption := Row[1];
        if Caption = '' then Caption := Words.Text('wip-limit-groups', 'WIP Limit Groups');
        Result := Result + '<span class="wip-group-count' + IfThen(Row[4] = '1', ' is-exceeded', '') +
          '" title="' + HtmlAttr(Caption) + '">' + E(Row[2] + '/' + Row[3]) + '</span>';
      end;
  end;
  procedure LoadListFieldSummaries;
  var Rows: TWLRows; Row: TWLRow; Index: Integer; PreviousCard, PreviousValuedCard, PreviousDatedCard: string;
    Number: Double; Fmt: TFormatSettings; Stamp: TDateTime; Millis: Int64;
  begin
    Rows := Db.Query('SELECT c.listId,c.swimlaneId,c.id,COALESCE(v.value,''''),COALESCE(d.type,'''')' +
      ' FROM cards c LEFT JOIN card_custom_field_values v ON v.cardId=c.id AND v.customFieldId IN (SELECT f.id' +
      SummaryFieldScope + ') AND ' + FieldCardKindExpression('v.customFieldId', 'c.id') +
      ' LEFT JOIN custom_fields d ON d.id=v.customFieldId WHERE c.boardId=' + QuotedStr(BoardId) + ' AND c.deletedAt IS NULL AND c.archived=0' + AssignedCond +
      ' ORDER BY c.listId,c.swimlaneId,c.id,v.customFieldId;');
    Index := -1;
    Fmt := DefaultFormatSettings; Fmt.DecimalSeparator := '.'; Fmt.ThousandSeparator := #0;
    for Row in Rows do
    begin
      if (Index < 0) or (ListFieldSummaries[Index].ListId <> Row[0]) or (ListFieldSummaries[Index].LaneId <> Row[1]) then
      begin
        Inc(Index);
        SetLength(ListFieldSummaries, Index + 1);
        ListFieldSummaries[Index].ListId := Row[0];
        ListFieldSummaries[Index].LaneId := Row[1];
        PreviousCard := '';
        PreviousValuedCard := '';
        PreviousDatedCard := '';
      end;
      if PreviousCard <> Row[2] then
      begin
        Inc(ListFieldSummaries[Index].CardCount);
        PreviousCard := Row[2];
      end;
      if Row[4] = 'date' then
      begin
        if (Length(Row[3]) < 10) or (Row[3][5] <> '-') or (Row[3][8] <> '-') or
          not TryISO8601ToDate(Row[3], Stamp, True) then
        begin
          if not TryStrToInt64(Row[3], Millis) or (Millis < -62135596800000) or (Millis > 253402300799999) then Continue;
          Stamp := UnixToDateTime(Millis div 1000, True) + (Millis mod 1000) / MSecsPerDay;
        end;
        with ListFieldSummaries[Index] do
        begin
          if (WithDate = 0) or (Stamp < FirstDate) then FirstDate := Stamp;
          if (WithDate = 0) or (Stamp > LastDate) then LastDate := Stamp;
          if PreviousDatedCard <> Row[2] then
          begin
            Inc(WithDate);
            PreviousDatedCard := Row[2];
          end;
        end;
        Continue;
      end;
      if not TryStrToFloat(StringReplace(Trim(Row[3]), ',', '.', []), Number, Fmt) or
        IsNan(Number) or IsInfinite(Number) then Continue;
      with ListFieldSummaries[Index] do
      begin
        Sum := Sum + Number;
        if WithValue = 0 then
        begin
          Lowest := Number;
          Highest := Number;
        end
        else
        begin
          Lowest := Min(Lowest, Number);
          Highest := Max(Highest, Number);
        end;
        if PreviousValuedCard <> Row[2] then
        begin
          Inc(WithValue);
          PreviousValuedCard := Row[2];
        end;
      end;
    end;
  end;

  function NumericTotalBadge(const ListId, LaneId: string): string;
  var Row: TListFieldSummary; Total, Tooltip, Stats: string; Fmt: TFormatSettings;
  begin
    Result := '';
    if not ShowNumericTotals then Exit;
    Total := '0'; Stats := '';
    Tooltip := Words.Text('sum-of-number-fields', 'Sum of numeric fields');
    Fmt := DefaultFormatSettings; Fmt.DecimalSeparator := '.'; Fmt.ThousandSeparator := #0;
    for Row in ListFieldSummaries do
      if (Row.ListId = ListId) and (Row.LaneId = LaneId) then
      begin
        if IsNan(Row.Sum) or IsInfinite(Row.Sum) then Exit;
        Total := FloatToStr(Row.Sum, Fmt);
        if Row.WithValue > 0 then
          Stats := ' (' + FloatToStr(Row.Lowest, Fmt) + '&#8211;' + FloatToStr(Row.Highest, Fmt) +
            ', ' + IntToStr(Row.WithValue) + '/' + IntToStr(Row.CardCount) + ')';
        Break;
      end;
    Result := '<span class="list-sum-badge" title="' + HtmlAttr(Tooltip) + Stats +
      '">&#8721; ' + E(Total) + '</span>';
  end;
  function DateRangeBadge(const ListId, LaneId: string): string;
  var Row: TListFieldSummary;

    function DateLabel(Stamp: TDateTime): string;
    var Iso: string;
    begin
      Iso := DateToISO8601(Stamp, True);
      Result := '<time datetime="' + HtmlAttr(Iso) + '">' + E(FormatShownDate(Copy(Iso, 1, 10), ViewDateFormat)) + '</time>';
    end;

  begin
    Result := '';
    for Row in ListFieldSummaries do
      if (Row.ListId = ListId) and (Row.LaneId = LaneId) and (Row.WithDate > 0) then
      begin
        Result := '<span class="list-sum-badge" title="' + HtmlAttr(Words.Text('date-range-of-fields', 'Date range')) +
          ' (' + IntToStr(Row.WithDate) + '/' + IntToStr(Row.CardCount) + ')">' + DateLabel(Row.FirstDate);
        if Row.FirstDate <> Row.LastDate then Result := Result + ' &#8211; ' + DateLabel(Row.LastDate);
        Exit(Result + '</span>');
      end;
  end;
  function ViewLink(const View: string): string;
  const Keys: array[0..6] of string = ('text', 'labels', 'xlabels', 'labelMode', 'advanced', 'last', 'sort');
  var Key: string;
  begin
    Result := Route + '?view=' + View;
    if Query <> nil then
      for Key in Keys do
        if Query.Values[Key] <> '' then Result := Result + '&' + Key + '=' + HTTPEncode(Query.Values[Key]);
    Result := HtmlAttr(Result);
  end;
begin
  Result := ''; BoardTitle := ''; Found := False;
  if (BoardId = '') or (Pos(#0, BoardId + CardId) > 0) then Exit;
  // An assigned-only member sees the board, and of its cards only those
  // assigned to them (WeKan's isVisibleBy and assignedOnlyCardScope).
  ViewAssignedOnly := '';
  if not BoardCanRead(Db, S.UserId, BoardId) then
  begin
    if not AssignedOnlyMember(Db, S.UserId, BoardId) then Exit;
    ViewAssignedOnly := S.UserId;
  end;
  B := Db.Query('SELECT title,color,slug,COALESCE(backgroundImageURL,''''),COALESCE(permission,''private''),COALESCE(json_extract(settings_json,''$.key''),'''') FROM boards WHERE id=' + QuotedStr(BoardId) + ' AND archived=0 LIMIT 1;');
  if Length(B) <> 1 then Exit;
  BoardTitle := B[0][0];
  ViewDateFormat := ViewDateFor(Db, S.UserId, BoardId);
  ViewWeekOfYear := (S.UserId <> '') and (ProfileField(Db, S.UserId, 'showWeekOfYear') <> '0');
  ViewBoardId := BoardId;
  ViewMinicardPieces := MinicardPieceOrder(Db, BoardId);
  ViewCardDates := CardDateOrder(Db, BoardId);
  ScrumSettings:=Db.Query('SELECT COALESCE(json_extract(settings_json,''$.scrum.visibility''),''{}'') '+
    'FROM boards WHERE id='+QuotedStr(BoardId)+' AND json_valid(settings_json)');
  ScrumVisibility:='{}';
  if Length(ScrumSettings)=1 then ScrumVisibility:=ScrumSettings[0][0];
  if ScrumVisibility<>'{}' then
  begin
    SprintNames:=ScrumRecordNames(Db,BoardId,'scrumSprints','_wl_scrum_sprints');
    ReleaseNames:=ScrumRecordNames(Db,BoardId,'scrumReleases','_wl_scrum_releases');
  end;
  ShowIssueBadge:=BoardSettingFlag(Db,BoardId,'allowsIssueTypeOnMinicard',True);
  Route := BoardRoute(BoardId, B[0][2]);
  Writable := (S.UserId <> '') and BoardCanWrite(Db, S.UserId, BoardId);
  BoardDates := Writable and BoardCanEditCardText(Db, S.UserId, BoardId);
  DesktopDragHandles := (S.UserId <> '') and ProfileFlag(Db, S.UserId, 'showDesktopDragHandles');
  Shows := MinicardShows(Db, BoardId, S.UserId, BoardDates);
  MiniRuleButtons := '';
  if Writable and BoardSettingFlag(Db, BoardId, 'allowsCardButtonsOnMinicard', False) then
    MiniRuleButtons := RuleButtonsHtml(Db, BoardId, 'card', Words, True);
  // Admin Panel's text display, for every viewer on the page.
  PlainLinks := SharedSettingOn(Db, 'renderLinksAsPlainText');
  PlainSource := SharedSettingOn(Db, 'alwaysShowCodeAsText');
  Filter := ParseBoardFilter(Db, BoardId, Query);
  FilterCond := BoardFilterSql(Db, Filter);
  AssignedCond := '';
  if ViewAssignedOnly <> '' then
    AssignedCond := ' AND EXISTS(SELECT 1 FROM card_assignees ao WHERE ao.cardId=c.id AND ao.userId=' + QuotedStr(ViewAssignedOnly) + ')';
  RevealId := ''; RevealLane := ''; RevealList := '';
  CurrentList := BoardCurrentList; CurrentLane := BoardCurrentLane;
  if Query <> nil then RevealId := Query.Values['searchReveal'];
  if (RevealId <> '') and (Pos(#0, RevealId) = 0) then
  begin
    Reveal := Db.Query('SELECT c.swimlaneId,c.listId FROM cards c JOIN swimlanes sw ON sw.id=c.swimlaneId AND ' +
      'sw.boardId=c.boardId AND sw.archived=0 JOIN lists l ON l.id=c.listId AND l.boardId=c.boardId AND ' +
      'l.archived=0 AND l.deletedAt IS NULL WHERE c.id=' + QuotedStr(RevealId) + ' AND c.boardId=' + QuotedStr(BoardId) +
      ' AND c.archived=0 AND c.deletedAt IS NULL' + AssignedCond + ' LIMIT 1;');
    if Length(Reveal) = 1 then
    begin
      RevealLane := Reveal[0][0]; RevealList := Reveal[0][1];
      CurrentLane := RevealLane; CurrentList := RevealList;
      if FilterCond <> '' then
        FilterCond := ' AND ((1=1' + FilterCond + ') OR c.id=' + QuotedStr(RevealId) + ')';
    end
    else RevealId := '';
  end
  else RevealId := '';
  FilterCond := FilterCond + AssignedCond;
  CardSort := ParseCardSort(Query);
  SortSql := CardSortSql(Db, BoardId, CardSort);
  SelectedView := '';
  if Query <> nil then SelectedView := Query.Values['view'];
  if SelectedView = '' then
    case ProfileField(Db, S.UserId, 'boardView') of
      'board-view-cal': SelectedView := 'calendar';
      'board-view-calendar-mode': SelectedView := 'calendar-mode';
      'board-view-multiboard-cal': SelectedView := 'multiboard-calendar';
    end;
  CalendarMode := SelectedView = 'calendar-mode';
  MultiCalendar := (S.UserId <> '') and (SelectedView = 'multiboard-calendar');
  CalendarView := SelectedView = 'calendar';
  TimeView := SelectedView = 'time';
  SprintReport := SelectedView = 'sprint-report';
  Velocity := SelectedView = 'velocity';
  ProductBacklog := SelectedView = 'product-backlog';
  SprintPlanning := SelectedView = 'sprints';
  ScrumLimit := '';
  if Query<>nil then ScrumLimit:=Query.Values['limit'];
  SelectedSprint := '';
  if (Query<>nil) and (SprintReport or SprintPlanning) then SelectedSprint:=Query.Values['sprint'];
  if (Query<>nil) and SprintPlanning then
  begin SelectedRelease:=Query.Values['release']; SelectedEvent:=Query.Values['event']; end;
  Canvas := '';
  if Velocity or ProductBacklog then SettingsPanel:=ScrumSettingsPanel(Db,Words,BoardId,S.UserId,SettingsAttr);
  if CalendarView or MultiCalendar then
    Canvas := BoardCalendar(Db, Words, BoardId, B[0][2], S.UserId, FilterCond, Writable, MultiCalendar, Query)
  else if CalendarMode then Canvas := BoardCalendarMode(Db, Words, BoardId, B[0][2], FilterCond)
  else if TimeView then Canvas := BoardTimeView(Db, Words, BoardId, S.UserId, FilterCond, ViewAssignedOnly)
  else if SprintReport then Canvas := BoardSprintReport(Db,Words,BoardId,S.UserId,Route,SelectedSprint)
  else if Velocity then Canvas := '<section class="scrum-view" data-board="'+HtmlAttr(BoardId)+'"'+SettingsAttr+'>'+
    '<h2>'+E(Words.Text('board-view-velocity','Velocity'))+'</h2>'+ScrumHistoryLink(Words,BoardId,S.UserId)+'<p class="warning js-scrum-error" role="alert" hidden></p>'+
    '<a class="button js-export-chart" href="#" data-chart-key="scrumVelocity">'+E(Words.Text('export','Export'))+'</a>'+
    SettingsPanel+SprintSnapshotSummary(Db,Words,BoardId,S.UserId,'',True)+'</section>'
  else if ProductBacklog then Canvas := '<section class="scrum-view" data-board="'+HtmlAttr(BoardId)+'" data-link="'+
    HtmlAttr(Route+'?view=product-backlog')+'"'+SettingsAttr+'><h2>'+E(Words.Text('board-view-product-backlog','Product Backlog'))+
    '</h2><button class="js-scrum-refresh" type="button">'+E(Words.Text('refresh','Refresh'))+'</button>'+
    ScrumHistoryLink(Words,BoardId,S.UserId)+'<p class="warning js-scrum-error" role="alert" hidden></p>'+
    SettingsPanel+ScrumImportNotice(Db,Words,BoardId,S.UserId)+'<p>'+E(Words.Text('scrum-backlog-help','Order work by backlog rank. Assign cards to a planned or active sprint.'))+'</p>'+
    BoardScrumCards(Db,Words,BoardId,S.UserId,B[0][2],Route+'?view=product-backlog','',ScrumLimit)+'</section>'
  else if SprintPlanning then Canvas:=BoardSprints(Db,Words,BoardId,S.UserId,B[0][2],Route,SelectedSprint,SelectedRelease,SelectedEvent,ScrumLimit);
  ShowNumericTotals := False;
  if not (CalendarView or CalendarMode or MultiCalendar or TimeView or SprintReport or Velocity or ProductBacklog or SprintPlanning) then
  begin
    SummaryFieldScope := ' FROM custom_fields f JOIN custom_field_boards b ON b.customFieldId=f.id WHERE b.boardId=' +
      QuotedStr(BoardId) + ' AND f.showSumAtTopOfList=1';
    if not BoardOwnAdmin(Db, S.UserId, BoardId) then SummaryFieldScope := SummaryFieldScope + ' AND f.adminOnly=0';
    R := Db.Query('SELECT DISTINCT f.type' + SummaryFieldScope + ' AND f.type IN (''number'',''date'');');
    for j := 0 to High(R) do
      if R[j][0] = 'number' then ShowNumericTotals := True;
    SummaryFieldScope := SummaryFieldScope + ' AND f.type IN (''number'',''date'')';
    if Length(R) > 0 then LoadListFieldSummaries;
  end;
  SharedRow := BoardSettingFlag(Db, BoardId, 'sharedListHeaders', False);
  FirstLane := True;
  Lanes := Db.Query('SELECT id,title,color,COALESCE(type,'''') FROM swimlanes WHERE boardId=' + QuotedStr(BoardId) +
    ' AND archived=0 ORDER BY sort,id;');
  if not (CalendarView or CalendarMode or MultiCalendar or TimeView or SprintReport or Velocity or ProductBacklog or SprintPlanning) then
    WipCounts := BoardWipGroupCounts(Db, BoardId, ViewAssignedOnly);
  if not (CalendarView or CalendarMode or MultiCalendar or TimeView or SprintReport or Velocity or ProductBacklog or SprintPlanning) then
  CanExport := not AssignedOnlyMember(Db, S.UserId, BoardId) and BoardCanRead(Db, S.UserId, BoardId) and
    not SharedSettingOn(Db, 'disableAllExport');
  WidthLocked := BoardSettingFlag(Db, BoardId, 'listWidthResizeLocked', False);
  LaneHeightLocked := BoardSettingFlag(Db, BoardId, 'swimlaneHeightResizeLocked', False);
  PersonalWidth := (S.UserId <> '') and BoardSettingFlag(Db, BoardId, 'allowsPersonalListWidth', False);
  AutoWidth := BoardSettingFlag(Db, BoardId, 'autoWidth', False);
  FixedWidth := False;
  if S.UserId <> '' then
  begin
    R := Db.Query('SELECT json_extract(profile_json,' + QuotedStr('$.fixedListWidthBoards."' + BoardId + '"') +
      '),json_extract(profile_json,' + QuotedStr('$.autoWidthBoards."' + BoardId + '"') +
      ') FROM users WHERE id=' + QuotedStr(S.UserId) + ' AND json_valid(profile_json);');
    if Length(R) = 1 then
    begin
      FixedWidth := R[0][0] = '1';
      if PersonalWidth then AutoWidth := R[0][1] = '1';
    end;
  end;
  SharedWidth := 0;
  if BoardSettingFlag(Db, BoardId, 'sameWidthForAllLists', False) then
  begin
    R := Db.Query('SELECT CAST(json_extract(settings_json,''$.sameWidthForAllListsValue'') AS REAL) FROM boards WHERE id=' +
      QuotedStr(BoardId) + ' AND json_valid(settings_json);');
    SharedWidth := 220;
    if (Length(R) = 1) and (StrToFloatDef(R[0][0], -1) >= 200) and (StrToFloatDef(R[0][0], -1) <= 1000) then
      SharedWidth := Round(StrToFloatDef(R[0][0], 220));
  end;
  if not (CalendarView or CalendarMode or MultiCalendar or TimeView or SprintReport or Velocity or ProductBacklog or SprintPlanning) then
  for i := 0 to High(Lanes) do
  begin
    // swimlaneHeader.jade: the caret folds the swimlane, for this user
    // (setSwimlaneCollapsedState); the "+" opens swimlaneAddPopup. A folded
    // swimlane keeps its header and shows nothing of its lists: it is no
    // .js-swimlane, and has no id.
    Folded := (Lanes[i][0] <> RevealLane) and (S.UserId <> '') and ProfileFold(Db, S.UserId, 'collapsedSwimlanes', BoardId, Lanes[i][0]);
    LaneColor := ResolveColor(Lanes[i][2]);
    Header := '<div class="swimlane-header js-swimlane-header" data-swimlane="' + HtmlAttr(Lanes[i][0]) + '"' +
      IfThen(LaneColor<>'', ' style="border-inline-start: 4px solid '+HtmlAttr(LaneColor)+'"', '') + '>';
    if Writable and DesktopDragHandles then
      Header := Header + '<span class="swimlane-header-handle handle nodragscroll js-swimlane-header-handle" title="' +
        HtmlAttr(Words.Text('moveSwimlanePopup-title', 'Move swimlane')) + '"><i class="fa fa-arrows" aria-hidden="true"></i></span>';
    if S.UserId <> '' then
      Header := Header + '<a class="swimlane-collapse-indicator js-collapse-swimlane swimlane-header-collapse" href="#" data-swimlane="' +
        HtmlAttr(Lanes[i][0]) + '" data-collapsed="' + IfThen(Folded, 'true', '') + '" title="' +
        HtmlAttr(Words.Text('collapse', 'Collapse')) + '" aria-label="' + HtmlAttr(Words.Text('collapse', 'Collapse')) +
        '"><i class="fa ' + IfThen(Folded, 'fa-caret-right', 'fa-caret-down') + '"></i></a>';
    if S.UserId <> '' then
      Header := Header + '<a class="js-open-swimlane-history" href="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
        '/history?swimlane=' + HtmlAttr(HTTPEncode(Lanes[i][0])) + '" data-close="' + HtmlAttr(Words.Text('close', 'Close')) +
        '" aria-label="' + HtmlAttr(Words.Text('history', 'History')) + '" title="' + HtmlAttr(Words.Text('history', 'History')) +
        '"><i class="fa fa-history"></i></a>';
    if Writable and (ViewAssignedOnly = '') then
      Header := Header + SelectionCheckbox(Words, 'swimlane', Lanes[i][0], Lanes[i][1]);
    if Writable and (Lanes[i][3] <> 'template-container') then
      Header := Header + '<details class="swimlane-rename"><summary title="' +
        HtmlAttr(Words.Text('rename', 'Rename')) + '"><span class="swimlane-header-name title">' + E(Lanes[i][1]) +
        '</span></summary><form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
        '/swimlanes/title" up-submit up-target=".board-wrapper"><input type="hidden" name="lane" value="' +
        HtmlAttr(Lanes[i][0]) + '"><input type="text" name="title" value="' + HtmlAttr(Lanes[i][1]) +
        '" required aria-label="' + HtmlAttr(Words.Text('rename', 'Rename')) +
        '"><button class="primary" type="submit">' + E(Words.Text('save', 'Save')) + '</button></form></details>'
    else
      Header := Header + '<span class="swimlane-header-name title">' + E(Lanes[i][1]) + '</span>';
    if CanExport or Writable then
      Header := Header + '<a class="js-open-swimlane-menu" href="#" data-color="' + HtmlAttr(LaneColor) +
        '" data-swimlane="' + HtmlAttr(Lanes[i][0]) +
        '" aria-label="' + HtmlAttr(Words.Text('swimlaneActionPopup-title', 'Swimlane actions')) + '"><i class="fa fa-navicon"></i></a>';
    if Writable then
      Header := Header + '<a class="js-open-add-swimlane-menu swimlane-header-plus-icon" href="#" data-swimlane="' +
        HtmlAttr(Lanes[i][0]) + '" title="' + HtmlAttr(Words.Text('add-swimlane', 'Add Swimlane')) + '" aria-label="' +
        HtmlAttr(Words.Text('add-swimlane', 'Add Swimlane')) + '"><i class="fa fa-plus"></i></a>';
    Header := Header + '</div>';
    if Folded then
    begin
      Canvas := Canvas + '<div class="swimlane swimlane-collapsed" data-swimlane="' + HtmlAttr(Lanes[i][0]) + '">' + Header + '</div>';
      Continue;
    end;
    LaneHeight := 0;
    if S.UserId <> '' then
    begin
      R := Db.Query('SELECT json_extract(profile_json,' +
        QuotedStr('$.swimlaneHeights."' + BoardId + '"."' + Lanes[i][0] + '"') +
        ') FROM users WHERE id=' + QuotedStr(S.UserId) + ' AND json_valid(profile_json);');
      if Length(R) = 1 then
      begin
        HeightValue := StrToFloatDef(R[0][0], -1);
        if (HeightValue >= 100) and (HeightValue <= 2000) then LaneHeight := Round(HeightValue) + 5;
      end;
    end;
    Canvas := Canvas + '<div class="swimlane js-swimlane' + IfThen(FirstLane, ' is-first-swimlane', '') + '" id="swimlane-' +
      HtmlAttr(Lanes[i][0]) + '" data-swimlane="' + HtmlAttr(Lanes[i][0]) + '"' +
      IfThen(LaneHeight > 0, ' style="--swimlane-height:' + IntToStr(LaneHeight) + 'px;height:' + IntToStr(LaneHeight) + 'px"', '') + '>' +
      IfThen((S.UserId <> '') and not LaneHeightLocked and not BoardMobile,
        '<div class="swimlane-resize-handle js-swimlane-resize-handle nodragscroll"></div>', '') +
      Header + '<div class="list-group js-lists">';
    FirstLane := False;
    // #6902, Board Settings / Swimlane / One shared list header row: every
    // swimlane shows every list of the board, in its order, each with the
    // cards of the swimlane it is shown in; nothing is written to a list.
    if SharedRow then
      Lists := Db.Query('SELECT id,title,color,collapsed,width FROM lists WHERE boardId=' + QuotedStr(BoardId) +
        ' AND archived=0 AND deletedAt IS NULL ORDER BY sort,id;')
    else
      Lists := Db.Query('SELECT id,title,color,collapsed,width FROM lists WHERE boardId=' + QuotedStr(BoardId) +
        ' AND (swimlaneId=' + QuotedStr(Lanes[i][0]) + ' OR swimlaneId='''') AND archived=0 AND deletedAt IS NULL ORDER BY sort,id;');
    // WeKan's mobile view (swimlanes.jade, isMiniScreen): the current list
    // opened inside its own swimlane, every other list of a swimlane a
    // compact row (miniList) that opens it.
    LaneHasCurrent := False;
    if BoardMobile and (CurrentList <> '') and (CurrentLane = Lanes[i][0]) then
      for j := 0 to High(Lists) do if Lists[j][0] = CurrentList then LaneHasCurrent := True;
    if LaneHasCurrent then
      Canvas := Canvas + '<button type="button" class="js-close-mobile-list">' +
        E(Words.Text('back', 'Back')) + '</button>';
    for j := 0 to High(Lists) do
    begin
      if BoardMobile and LaneHasCurrent and (Lists[j][0] <> CurrentList) then Continue;
      WipBadges := WipGroupBadges(Lists[j][0], WipExceeded);
      NumericBadge := NumericTotalBadge(Lists[j][0], Lanes[i][0]) + DateRangeBadge(Lists[j][0], Lanes[i][0]);
      if BoardMobile and not LaneHasCurrent then
      begin
        Canvas := Canvas + '<a class="mini-list js-select-list js-list mobile-view" id="js-list-' + HtmlAttr(Lists[j][0]) +
          '" href="#" data-list="' + HtmlAttr(Lists[j][0]) + '" data-swimlane="' + HtmlAttr(Lanes[i][0]) +
          '"><div class="list-header">' + NumericBadge + '<span class="list-header-name' + IfThen(WipExceeded, ' highlight wip-group-exceeded', '') +
          '">' + E(Lists[j][1]) + '</span>' + WipBadges + '</div></a>';
        Continue;
      end;
      Composer := '';
      if Writable then
        // board.pug: the list header's "+" (Add card to top of list), and the
        // composer weddy.js clones from its template into the list.
        Composer := '<a class="js-add-card list-header-plus-top" href="#" data-list="' + HtmlAttr(Lists[j][0]) +
          '" data-swimlane="' + HtmlAttr(Lanes[i][0]) + '" title="' +
          HtmlAttr(Words.Text('add-card-to-top-of-list', 'Add card to top of list')) + '" aria-label="' +
          HtmlAttr(Words.Text('add-card-to-top-of-list', 'Add card to top of list')) + '">+</a>' +
          '<a class="js-open-list-menu" href="#" data-list="' + HtmlAttr(Lists[j][0]) + '" data-swimlane="' +
          HtmlAttr(Lanes[i][0]) + '" title="' + HtmlAttr(Words.Text('listActionPopup-title', 'List Actions')) +
          '" aria-label="' + HtmlAttr(Words.Text('listActionPopup-title', 'List Actions')) + '">&#9776;</a>' +
          // listHeader.jade: the inline Add List composer after this list (#6465).
          '<a class="js-add-list-here list-header-add-list" href="#" data-list="' + HtmlAttr(Lists[j][0]) + '" data-swimlane="' +
          HtmlAttr(Lanes[i][0]) + '" title="' + HtmlAttr(Words.Text('add-list', 'Add list')) + '" aria-label="' +
          HtmlAttr(Words.Text('add-list', 'Add list')) + '"><i class="fa fa-plus-square-o"></i></a>';
      // listHeader.jade's caret: per user, per list in this swimlane (#6712).
      ListFolded := ((Lists[j][0] <> RevealList) or (Lanes[i][0] <> RevealLane)) and (ProfileFold(Db, S.UserId, 'collapsedLists', BoardId, Lists[j][0] + ':' + Lanes[i][0]) or
        ProfileFold(Db, S.UserId, 'collapsedLists', BoardId, Lists[j][0]));
      Width := ListWidthOf(Db, S.UserId, BoardId, Lists[j][0], Lists[j][4], SharedWidth, AutoWidth);
      Canvas := Canvas + '<div class="list js-list' + IfThen(ListFolded, ' list-collapsed', '') + IfThen(BoardMobile, ' mobile-view', '') + IfThen(AutoWidth, ' list-auto-width', '') +
        '" id="js-list-' + HtmlAttr(Lists[j][0]) +
        '" data-list="' + HtmlAttr(Lists[j][0]) + '" data-swimlane="' + HtmlAttr(Lanes[i][0]) + '"' +
        IfThen((Width > 0) and not ListFolded, ' style="--list-width:' + IntToStr(Width) + 'px;"', '') + '><div class="list-header">' +
        IfThen(S.UserId <> '', '<a class="list-collapse-indicator js-collapse" href="#" data-collapse="' + HtmlAttr(Words.Text('collapse', 'Collapse')) +
          '" data-uncollapse="' + HtmlAttr(Words.Text('uncollapse', 'Uncollapse')) + '" title="' +
          HtmlAttr(IfThen(ListFolded, Words.Text('uncollapse', 'Uncollapse'), Words.Text('collapse', 'Collapse'))) + '" aria-label="' +
          HtmlAttr(IfThen(ListFolded, Words.Text('uncollapse', 'Uncollapse'), Words.Text('collapse', 'Collapse'))) + '"><i class="fa ' +
          IfThen(ListFolded, 'fa-caret-right', 'fa-caret-down') + '"></i></a>', '') +
        IfThen(Writable and (ViewAssignedOnly = ''), SelectionCheckbox(Words, 'list', Lists[j][0], Lists[j][1]), '') +
        NumericBadge + '<span class="list-header-name' + IfThen(WipExceeded, ' highlight wip-group-exceeded', '') + '">' +
        E(Lists[j][1]) + '</span>' + WipBadges + Composer + '</div>' +
        '<div class="list-body js-minicards" data-list="' + HtmlAttr(Lists[j][0]) + '" data-swimlane="' + HtmlAttr(Lanes[i][0]) + '">';
      Cards := Db.Query('SELECT c.id,c.title,c.sort,COALESCE(c.receivedAt,''''),COALESCE(c.startAt,''''),' +
        'COALESCE(c.dueAt,''''),COALESCE(c.endAt,''''),COALESCE(attachments.id,''''),COALESCE(c.dueComplete,0),COALESCE(c.color,''''),' +
        // The minicard's Card Settings sides (MinicardBadges' Extra).
        'COALESCE(c.requestedBy,''''),COALESCE(c.description,''''),COALESCE(c.dateLastActivity,''''),' +
        'COALESCE(NULLIF(c.locationName,''''),c.locationAddress,''''),' +
        'CASE WHEN json_valid(c.extra_json) AND json_type(c.extra_json,''$.locations'')=''array'' THEN ' +
        'json_extract(c.extra_json,''$.locations'') ELSE ''[]'' END,' +
        'CASE WHEN json_valid(c.extra_json) THEN CASE WHEN json_type(c.extra_json,''$.requesters'')=''array'' THEN ' +
        'json_extract(c.extra_json,''$.requesters'') ELSE ''[]'' END ELSE ''[]'' END,COALESCE(attachments.type,''''), ' +
        'CASE WHEN json_valid(c.extra_json) THEN COALESCE(json_extract(c.extra_json,''$.scrum''),''{}'') ELSE ''{}'' END,' +
        'CASE WHEN c.type=''cardType-linkedCard'' THEN COALESCE(c.linkedId,'''') ELSE '''' END,COALESCE(c.assignedBy,''''),' +
        'CASE WHEN json_valid(c.extra_json) AND json_type(c.extra_json,''$.assigners'')=''array'' THEN ' +
        'json_extract(c.extra_json,''$.assigners'') ELSE ''[]'' END,COALESCE(c.spentTime,''''),COALESCE(c.isOvertime,0),COALESCE(c.cardNumber,''''),json_array(c.userId),c.type,COALESCE(c.linkedId,''''),COALESCE(c.parentId,''''),COALESCE(c.showListOnMinicard,0),' +
        '(SELECT json_group_array(labelId) FROM card_labels WHERE cardId=c.id),' +
        '(SELECT json_group_array(userId) FROM card_members WHERE cardId=c.id),' +
        'COALESCE(CASE WHEN json_valid(c.extra_json) THEN json_extract(c.extra_json,''$.cardKind'') END,''''),' +
        'CASE WHEN json_valid(c.extra_json) THEN CASE WHEN json_extract(c.extra_json,''$.flowStartAt'') <> '''' ' +
        'THEN CAST(COALESCE(json_extract(c.extra_json,''$.flowInterruptions''),0) AS INTEGER) END END,' +
        'CASE WHEN json_valid(c.extra_json) THEN CASE WHEN json_extract(c.extra_json,''$.pomodoroStartAt'') <> '''' ' +
        'AND json_extract(c.extra_json,''$.pomodoroPhase'') <> '''' THEN CAST(COALESCE(json_extract(c.extra_json,''$.pomodoroCount''),0) AS INTEGER) END END ' +
        'FROM cards c LEFT JOIN attachments ON attachments.id=c.coverId AND attachments.cardId=c.id AND attachments.boardId=c.boardId AND ' +
        LiveAttachmentSQL(Db) + ' WHERE c.boardId=' + QuotedStr(BoardId) +
        ' AND c.swimlaneId=' + QuotedStr(Lanes[i][0]) + ' AND c.listId=' + QuotedStr(Lists[j][0]) +
        ' AND c.archived=0 AND c.deletedAt IS NULL' + FilterCond + ' ORDER BY ' + SortSql + 'c.sort,c.id;');
      for k := 0 to High(Cards) do
      begin
        ScrumValues:=ScrumCardValues(Words,Cards[k][17],ScrumVisibility,'minicard',SprintNames,ReleaseNames,ShowIssueBadge,IssueBadge);
        CardKey := '';
        if Shows.CardNumber then
          if Cards[k][18] = '' then CardKey := MinicardCardKey(B[0][5], Cards[k][23])
          else CardKey := LinkedMinicardKey(Db, S.UserId, BoardId, Cards[k][0]);
        MinicardFolded := Shows.Collapse and ProfileFold(Db, S.UserId, 'collapsedCards', BoardId, Cards[k][0]);
        MiniListTitle := '';
        if Shows.ShowLists or (Shows.AllowIndividualList and (Cards[k][18] = '') and (Cards[k][28] = '1')) then
          MiniListTitle := Lists[j][1]
        else if Shows.AllowIndividualList and (Cards[k][18] <> '') and
          ViewCardSource(Db, BoardId, Cards[k][0], FieldBoard, FieldCard) and
          (BoardCanRead(Db, S.UserId, FieldBoard) or
            (AssignedOnlyMember(Db, S.UserId, FieldBoard) and CardAssignedTo(Db, S.UserId, FieldBoard, FieldCard))) then
        begin
          R := Db.Query('SELECT showListOnMinicard FROM cards WHERE id=' + QuotedStr(FieldCard) + ';');
          if (Length(R) = 1) and (R[0][0] = '1') then MiniListTitle := Lists[j][1];
        end;
        ParentPath := '';
        if (Shows.ParentMode <> '') and (Cards[k][27] <> '') then
          ParentPath := MinicardParentPath(Db, S.UserId, Cards[k][0], Cards[k][27], EndsStr('-full-path', Shows.ParentMode));
        SourceLink := '';
        if Shows.LinkedCard then
          SourceLink := MinicardSourceLink(Db, Words, S.UserId, BoardId, Cards[k][0], Cards[k][25], Cards[k][26]);
        FieldMarkup := '';
        if Shows.CustomFields then
        begin
          FieldBoard := BoardId;
          FieldCard := Cards[k][0];
          if (Cards[k][18] = '') or
            (ViewCardSource(Db, BoardId, Cards[k][0], FieldBoard, FieldCard) and
              (BoardCanRead(Db, S.UserId, FieldBoard) or
                (AssignedOnlyMember(Db, S.UserId, FieldBoard) and CardAssignedTo(Db, S.UserId, FieldBoard, FieldCard)))) then
            FieldMarkup := MiniCardFieldsInSnapshot(Db, S, FieldBoard, FieldCard, Words);
        end;
        LabelMarkup := '';
        if Shows.Labels and (not Shows.LabelsAbove or not MinicardFolded) then
          LabelMarkup := MinicardLabels(Db, S.UserId, BoardId, Cards[k][0], Cards[k][18], Shows.LabelText);
        // A block that opens the card, as Weddy's and WeKan's minicard.
        Canvas := Canvas + '<div class="minicard-wrapper js-minicard" up-href="' +
          HtmlAttr(CardRoute(BoardId, B[0][2], Cards[k][0])) + '" up-follow up-clickable up-target=".board-wrapper" data-card="' +
          HtmlAttr(Cards[k][0]) + '" data-card-id="' + HtmlAttr(Cards[k][0]) + '" data-sort="' + HtmlAttr(Cards[k][2]) +
          '"' + IfThen(Writable, ' data-selection-labels="'+HtmlAttr(Cards[k][29])+'" data-selection-members="'+HtmlAttr(Cards[k][30])+'"', '') +
          '>' + IfThen(Writable, SelectionCheckbox(Words, 'card', Cards[k][0], Cards[k][1]), '') +
          // Card colour, Show on Minicard (WeKan's minicard-<color>).
          '<div class="minicard' + IfThen(not (Shows.Menu and Writable), ' minicard-no-menu', '') + IfThen(MinicardFolded, ' minicard-collapsed', '') + IfThen(Shows.CardColor and ColorName(Cards[k][9]), ' minicard-' + Cards[k][9], '') + '">' +
          IfThen(Writable, '<div class="minicard-move-buttons"><button type="button" class="js-card-move-up">' +
            E(Words.Text('move-card-up', 'Move card up')) + '</button><button type="button" class="js-card-move-down">' +
            E(Words.Text('move-card-down', 'Move card down')) + '</button></div>', '') +
          '<div class="minicard-controls">' +
          IfThen(Writable, '<span class="js-card-drag-handle nodragscroll" aria-hidden="true" data-desktop="' +
            IfThen(DesktopDragHandles, 'true', 'false') + '"><i class="fa fa-arrows"></i></span>', '') +
          IfThen(Shows.Menu and Writable, '<a class="minicard-details-menu-with-handle js-open-minicard-details-menu" href="' +
            HtmlAttr(CardRoute(BoardId, B[0][2], Cards[k][0])) + '" title="' +
            HtmlAttr(Words.Text('cardDetailsActionsPopup-title', 'Card Actions')) + '" aria-label="' +
            HtmlAttr(Words.Text('cardDetailsActionsPopup-title', 'Card Actions')) + '"><i class="fa fa-bars" aria-hidden="true"></i></a>', '') +
          '</div>' +
          IfThen(Shows.LabelsAbove, LabelMarkup, '') + '<div class="minicard-title">' +
          IfThen((ParentPath <> '') and StartsStr('prefix-', Shows.ParentMode),
            '<div class="parent-prefix">' + E(ParentPath) + '</div>', '') +
          IfThen(Shows.Collapse and (S.UserId <> ''), '<a href="#" role="button" class="minicard-collapse-toggle js-collapse-minicard" data-card="' +
            HtmlAttr(Cards[k][0]) + '" data-collapsed="' + IfThen(MinicardFolded, 'true', '') +
            '" aria-expanded="' + IfThen(MinicardFolded, 'false', 'true') + '" aria-label="' +
            HtmlAttr(IfThen(MinicardFolded, Words.Text('uncollapse', 'Uncollapse'), Words.Text('collapse', 'Collapse'))) +
            '"><i class="fa ' + IfThen(MinicardFolded, 'fa-caret-right', 'fa-caret-down') + '"></i></a>', '') +
          // WeKan's "Mark as complete" on the minicard, when Card Settings shows it there.
          IfThen(Shows.Complete, '<a class="minicard-complete-toggle js-toggle-card-complete" href="#" data-card="' + HtmlAttr(Cards[k][0]) +
            '" data-complete="' + IfThen(Cards[k][8] = '1', 'false', 'true') + '" title="' +
            HtmlAttr(IfThen(Cards[k][8] = '1', Words.Text('card-mark-incomplete', 'Mark as incomplete'), Words.Text('card-mark-complete', 'Mark as complete'))) +
            '"><div class="materialCheckBox' + IfThen(Cards[k][8] = '1', ' is-checked', '') + '"></div></a>', '') +
          SourceLink +
          '<span class="minicard-title-text">' +
          IfThen(CardKey <> '', '<span class="card-number">' + E(CardKey) + ' &nbsp;</span>', '') +
          MarkdownViewer(Cards[k][1], PlainLinks, PlainSource) + '</span></div>' +
          // WeKan's minicard cover: the card's cover image.
          IfThen(Shows.Cover and (Cards[k][7] <> '') and (RasterAttachment(Cards[k][16]) or SupportsAttachmentThumbnail(Cards[k][16]) or
            (Cards[k][16] = 'image/svg+xml')),
            '<div class="minicard-cover"><img src="/cdn/storage/attachments/' + HtmlAttr(HTTPEncode(Cards[k][7])) +
            IfThen(RasterAttachment(Cards[k][16]) or SupportsAttachmentThumbnail(Cards[k][16]), '/thumbnail', '') + '" alt="" loading="lazy"></div>', '') +
          MinicardBadges(Db, Words, S.UserId, BoardId, Cards[k][0], Writable, Shows, MiniRuleButtons,
          [Cards[k][3], Cards[k][4], Cards[k][5], Cards[k][6]],
          [Cards[k][10], Cards[k][11], Cards[k][12], Cards[k][13], Cards[k][14], Cards[k][15], Cards[k][19], Cards[k][20], Cards[k][21], Cards[k][22], Cards[k][24]], PlainLinks, PlainSource,ScrumValues,IssueBadge,Cards[k][18],Cards[k][2],Lanes[i][1],LabelMarkup,FieldMarkup,MiniListTitle,Cards[k][31],Cards[k][32],Cards[k][33]) +
          IfThen((ParentPath <> '') and StartsStr('subtext-', Shows.ParentMode),
            '<div class="parent-subtext">' + E(ParentPath) + '</div>', '') + '</div></div>';
      end;
      Canvas := Canvas + '</div>';
      if Writable then
        Canvas := Canvas + '<template class="js-card-composer-template">' +
          '<form class="js-inlined-form js-card-composer" method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
          '/cards" up-target=".board-wrapper">' +
          '<input type="hidden" name="listId" value="' + HtmlAttr(Lists[j][0]) + '">' +
          '<input type="hidden" name="swimlaneId" value="' + HtmlAttr(Lanes[i][0]) + '">' +
          '<input class="js-card-position" type="hidden" name="position" value="bottom">' +
          '<div class="minicard minicard-composer js-composer"><textarea class="minicard-composer-textarea js-card-title" name="title" dir="auto" aria-label="' +
          HtmlAttr(Words.Text('title', 'Title')) + '" required></textarea></div>' +
          '<fieldset class="multiline-title-choice"><legend>' + E(Words.Text('add-many-lines-as', 'Add many lines as')) + '</legend>' +
          '<label><input class="js-multiline-title-mode" type="radio" name="titleMode" value="one" checked> 1 ' + E(Words.Text('card', 'Card')) +
          '</label><label><input class="js-multiline-title-mode" type="radio" name="titleMode" value="separate"> ' +
          E(StringReplace(Words.Text('many-items', '__items__'), '__items__', Words.Text('cards', 'Cards'), [rfReplaceAll])) + '</label></fieldset>' +
          '<div class="add-controls clearfix"><button class="primary confirm" type="submit">' +
          E(Words.Text('add-card', 'Add Card')) + '</button><a class="js-close-inlined-form" href="#" aria-label="' +
          HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div></form></template>' +
          '<a class="open-minicard-composer js-card-composer js-open-inlined-form" href="#" title="' +
          HtmlAttr(Words.Text('add-card-to-bottom-of-list', 'Add card to bottom of list')) + '"><i class="fa fa-plus"></i> ' +
          E(Words.Text('add-card', 'Add Card')) + '</a>';
      if not (WidthLocked or AutoWidth or ListFolded or BoardMobile) and
        (Writable or ((SharedWidth = 0) and (PersonalWidth or FixedWidth))) then
        Canvas := Canvas + '<div class="list-resize-handle js-list-resize-handle nodragscroll"></div>';
      Canvas := Canvas + '</div>';
    end;
    if Writable then
      // board.pug: WeKan's addListInline, cloned after the list whose header +
      // was clicked (weddy.js, createListAfter), and the Add list composer
      // after the swimlane's lists.
      Canvas := Canvas + '<template class="js-add-list-inline-template"><div class="list list-composer js-list-composer js-add-list-inline">' +
        '<div class="list-header-add"><form class="js-add-list-inline-form"><textarea class="list-name-input full-line" rows="2" dir="auto" placeholder="' +
        HtmlAttr(Words.Text('add-list', 'Add list')) + '" aria-label="' + HtmlAttr(Words.Text('add-list', 'Add list')) +
        '" autocomplete="off" required></textarea><div class="edit-controls clearfix"><button class="primary confirm" type="submit">' +
        E(Words.Text('save', 'Save')) + '</button><a class="js-close-add-list-inline" href="#" title="' + HtmlAttr(Words.Text('close', 'Close')) +
        '" aria-label="' + HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div></form></div></div></template>' +
        '<div class="list js-list-composer"><form class="js-inlined-form js-list-form" method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
        '/lists" up-submit up-target=".board-wrapper"><input type="hidden" name="swimlaneId" value="' + HtmlAttr(Lanes[i][0]) + '">' +
        '<input class="list-name-input" type="text" name="title" aria-label="' + HtmlAttr(Words.Text('add-list', 'Add list')) +
        '" placeholder="' + HtmlAttr(Words.Text('add-list', 'Add list')) + '" required><button class="primary" type="submit">' +
        E(Words.Text('add-list', 'Add list')) + '</button></form></div>';
    Canvas := Canvas + '</div></div>';
  end;
  Details := '';
  // An assigned-only member opens only a card assigned to them; another is
  // not drawn, as if it were not there.
  if (CardId <> '') and ((ViewAssignedOnly = '') or CardAssignedTo(Db, ViewAssignedOnly, BoardId, CardId)) then
  begin
    Selector := TSelectionScope.Create(Db);
    try
      Card := Db.Query('SELECT title,description,COALESCE(requestedBy,''''),COALESCE(assignedBy,''''),COALESCE(receivedAt,''''),' +
        'COALESCE(startAt,''''),COALESCE(dueAt,''''),COALESCE(endAt,''''),swimlaneId,listId,COALESCE(color,''''),'+
        'CASE WHEN json_valid(extra_json) THEN COALESCE(json_extract(extra_json,''$.scrum''),''{}'') ELSE ''{}'' END, CASE WHEN json_valid(extra_json) THEN COALESCE(json_extract(extra_json,''$.scrumRevision''),0) ELSE 0 END, COALESCE(cardNumber,''''), type FROM cards WHERE id=' + QuotedStr(CardId) + ' AND boardId=' +
        QuotedStr(BoardId) + ' AND archived=0 AND deletedAt IS NULL AND ' + Selector.StringField('cards', 'id') +
        ' AND ' + Selector.StringField('cards', 'boardId') + ';');
    finally
      Selector.Free;
    end;
    if Length(Card) <> 1 then Exit;
    Maximized := ProfileFlag(Db, S.UserId, 'cardMaximized');
    // Card Settings' card sides: the caret folding the card's details (the
    // user's own fold), the header's colour, the description's badge.
    CardCollapse := BoardSettingFlag(Db, BoardId, 'allowsCardCollapse', True);
    CardCollapsed := CardCollapse and ProfileFlag(Db, S.UserId, 'cardCollapsed');
    CardKey := '';
    if BoardSettingFlag(Db, BoardId, 'allowsCardNumber', False) then
      if Card[0][14] = 'cardType-linkedCard' then CardKey := LinkedMinicardKey(Db, S.UserId, BoardId, CardId)
      else CardKey := MinicardCardKey(B[0][5], Card[0][13]);

    Details := '<div class="card-details js-card-details' + IfThen(Maximized, ' card-details-maximized', '') +
      IfThen(CardCollapsed, ' card-details-collapsed', '') + '" data-card="' + HtmlAttr(CardId) + '">' +
      '<div class="card-details-header' + IfThen(BoardSettingFlag(Db, BoardId, 'allowsCardColorOnCard', True) and ColorName(Card[0][10]),
        ' card-details-' + Card[0][10], '') +
      IfThen(Writable and DesktopDragHandles and not Maximized, ' card-window-handle-mode', '') + '">' +
      IfThen(Writable and DesktopDragHandles and not Maximized,
        '<span class="card-window-drag-handle js-card-drag-handle" aria-hidden="true"><i class="fa fa-arrows"></i></span>', '') +
      IfThen(CardCollapse and (S.UserId <> ''), '<a class="card-collapse-toggle js-card-collapse-toggle" href="#" data-collapsed="' +
        IfThen(CardCollapsed, 'true', '') + '" title="' + HtmlAttr(Words.Text('collapse', 'Collapse')) + '" aria-label="' +
        HtmlAttr(Words.Text('collapse', 'Collapse')) + '"><i class="fa ' + IfThen(CardCollapsed, 'fa-caret-right', 'fa-caret-down') +
        '"></i></a>', '') +
      IfThen(CardKey <> '', '<span class="card-number">' + E(CardKey) + '</span>', '') +
      '<h2 class="card-details-title js-card-title">' +
      '<span class="card-details-title-edit-zone js-open-inlined-form">' + MarkdownViewer(Card[0][0], PlainLinks, PlainSource) + '</span></h2>' +
      IfThen(BoardSettingFlag(Db, BoardId, 'allowsDescriptionBadgeOnCard', False) and (Trim(Card[0][1]) <> ''),
        '<i class="fa fa-file-text-o card-details-description-badge" title="' + HtmlAttr(Words.Text('description', 'Description')) + '"></i>', '');
    // board.pug: the title's editor, opened by its leading part (weddy.js).
    if Writable then
      Details := Details + '<form class="js-card-details-title js-inlined-form is-hidden" method="post" action="/b/' +
        HtmlAttr(HTTPEncode(BoardId)) + '/cards/' + HtmlAttr(HTTPEncode(CardId)) + '/title" up-submit up-target=".board-wrapper">' +
        // A title may be cleared, as in WeKan's card details (History keeps it).
        '<textarea class="js-edit-card-title" name="title" rows="2" dir="auto" aria-label="' + HtmlAttr(Words.Text('title', 'Title')) +
        '">' + E(Card[0][0]) + '</textarea><button class="primary" type="submit">' + E(Words.Text('save', 'Save')) +
        '</button></form>';
    // The user's own full-screen card (WeKan's toggleCardMaximized, /_methods/).
    if Maximized then
      Details := Details + '<a class="js-minimize-card-details" href="#" title="' +
        HtmlAttr(Words.Text('minimize-card', 'Minimize Card')) + '" aria-label="' +
        HtmlAttr(Words.Text('minimize-card', 'Minimize Card')) + '">&#128471;</a>'
    else
      Details := Details + '<a class="js-maximize-card-details" href="#" title="' +
        HtmlAttr(Words.Text('maximize-card', 'Maximize Card')) + '" aria-label="' +
        HtmlAttr(Words.Text('maximize-card', 'Maximize Card')) + '">&#128470;</a>';
    // cardDetails.jade's hamburger: cardDetailsActionsPopup.
    if Writable then
      Details := Details + '<a class="card-details-menu js-open-card-details-menu" href="#" title="' +
        HtmlAttr(Words.Text('cardDetailsActionsPopup-title', 'Card Actions')) + '" aria-label="' +
        HtmlAttr(Words.Text('cardDetailsActionsPopup-title', 'Card Actions')) + '">&#9776;</a>';
    Details := Details +
      '<a class="js-close-card-details" href="' + HtmlAttr(Route) + '" aria-label="' + HtmlAttr(Words.Text('close', 'Close')) +
      '" up-follow up-target=".board-wrapper">&times;</a></div>';
    Details := Details + CardWatchLink(Db, Words, S, BoardId, CardId);
    if BoardSettingFlag(Db, BoardId, 'allowsCoverAttachmentOnCard', True) and
       ViewCardSource(Db, BoardId, CardId, FieldBoard, FieldCard) and
       (BoardCanRead(Db, S.UserId, FieldBoard) or
         (AssignedOnlyMember(Db, S.UserId, FieldBoard) and CardAssignedTo(Db, S.UserId, FieldBoard, FieldCard))) then
    begin
      R := Db.Query('SELECT attachments.id,attachments.type FROM cards c JOIN attachments ON attachments.id=c.coverId AND attachments.cardId=c.id AND attachments.boardId=c.boardId ' +
        'WHERE c.id=' + QuotedStr(FieldCard) + ' AND c.boardId=' + QuotedStr(FieldBoard) + ' AND ' + LiveAttachmentSQL(Db) + ';');
      if (Length(R) = 1) and (RasterAttachment(R[0][1]) or SupportsAttachmentThumbnail(R[0][1]) or
          (R[0][1] = 'image/svg+xml')) then
      begin
        CoverPath := '/cdn/storage/attachments/' + HTTPEncode(R[0][0]);
        if RasterAttachment(R[0][1]) or SupportsAttachmentThumbnail(R[0][1]) then CoverPath := CoverPath + '/thumbnail';
        Details := Details + '<div class="card-details-cover"><img class="card-details-cover-image" src="' +
          HtmlAttr(CoverPath) + '" alt="" width="512" height="180" decoding="async"></div>';
      end;
    end;
    // WeKan's cardButtons: the board's card button rules.
    if Writable then Details := Details + RuleButtonsHtml(Db, BoardId, 'card', Words);
    // WeKan's one section model (cardDetails.jade): each section's content,
    // drawn in the Card pane's order (CardSectionsHtml).
    TextEditor := Writable and BoardCanEditCardText(Db, S.UserId, BoardId);
    CanCreateLabel := Writable and BoardCanCreateLabel(Db, S.UserId, BoardId);
    Sections := nil;
    PutSection(Sections, 'card', ListPickerSection(Db, Words, BoardId, CardId, Card[0][8], Card[0][9], Writable));
    // Swimlane, Show on Card: the swimlane the card is in.
    if BoardSettingFlag(Db, BoardId, 'allowsSwimlaneNameOnCard', False) then
    begin
      Lists := Db.Query('SELECT title FROM swimlanes WHERE id=' + QuotedStr(Card[0][8]) + ' AND boardId=' + QuotedStr(BoardId) + ';');
      if Length(Lists) = 1 then
        PutSection(Sections, 'card', '<div class="card-details-item card-details-swimlane-name"><h3 class="card-details-item-title">' +
          '<i class="fa fa-list-alt"></i> ' + E(Words.Text('swimlane', 'Swimlane')) + '</h3>' + E(Lists[0][0]) + '</div>');
    end;
    if BoardAllows(Db, BoardId, 'allowsLabels') then
      PutSection(Sections, 'labels', LabelsSection(Db, Words, BoardId, CardId, Writable));
    if BoardAllows(Db, BoardId, 'allowsMembers') then
      PutSection(Sections, 'members', MembersSection(Db, Words, CardId, Writable));
    PutSection(Sections, 'members', PeopleSection(Db, Words, S.UserId, BoardId, CardId, Card[0][2], Card[0][3], TextEditor));
    PutSection(Sections, 'date', DatesSection(Db, Words, BoardId, CardId, [Card[0][4], Card[0][5], Card[0][6], Card[0][7]], TextEditor,
      CardForecastRow(Db, Words, S.UserId, BoardId, CardId, Shows),
      CardRiskMarkup(Db, Words, S.UserId, BoardId, CardId, True)));
    PutSection(Sections, 'time', FlowtimeSection(Db, Words, BoardId, CardId, Writable) +
      PomodoroSection(Db, Words, BoardId, CardId, Writable));
    PutSection(Sections, 'description', DescriptionSection(Db, Words, BoardId, CardId, Card[0][1], TextEditor));
    PutSection(Sections, 'vote', VoteSection(Db, Words, S.UserId, BoardId, CardId));
    PutSection(Sections, 'poker', PokerSection(Db, Words, S.UserId, BoardId, CardId));
    PutSection(Sections,'scrum',ScrumCardValues(Words,Card[0][11],ScrumVisibility,'card',SprintNames,ReleaseNames,False,IssueBadge,
      BoardId,IfThen(TextEditor,CardId,''),Card[0][12]));
    if Card[0][14] = 'cardType-linkedCard' then
    begin
      if ViewCardSource(Db, BoardId, CardId, FieldBoard, FieldCard) and
         (BoardCanRead(Db, S.UserId, FieldBoard) or
           (AssignedOnlyMember(Db, S.UserId, FieldBoard) and CardAssignedTo(Db, S.UserId, FieldBoard, FieldCard))) then
        PutSection(Sections, 'customFields', CustomFieldsSection(Db, Words, S, FieldBoard, FieldCard, False, True));
    end
    else
      PutSection(Sections, 'customFields', CustomFieldsSection(Db, Words, S, BoardId, CardId, Writable));
    if BoardAllows(Db, BoardId, 'allowsAttachments') then
      PutSection(Sections, 'attachments', AttachmentsSection(Db, Words, BoardId, CardId, Writable,
        Writable and BoardCanAdmin(Db, S.UserId, BoardId)));
    if BoardAllows(Db, BoardId, 'allowsSubtasks') then
      PutSection(Sections, 'subtasks', SubtasksSection(Db, Words, S.UserId, BoardId, CardId, Writable));
    if BoardAllows(Db, BoardId, 'allowsChecklists') then
      PutSection(Sections, 'checklists', ChecklistsSection(Db, Words, BoardId, CardId, Writable, PlainLinks, PlainSource,
        ProfileFlag(Db, S.UserId, 'showDesktopDragHandles')));
    if BoardAllows(Db, BoardId, 'allowsComments') then
      PutSection(Sections, 'comments', CommentsSection(Db, Words, BoardId, CardId, S.UserId, Writable,
        (S.UserId <> '') and BoardCanComment(Db, S.UserId, BoardId), PlainLinks, PlainSource));
    Details := Details + CardSectionsHtml(Db, Words, BoardId, Sections);
    Details := Details +
      // The card's activities, opened by their heading.
      '<h3 class="card-details-item-title js-toggle-card-section" data-section="activities" role="button" tabindex="0">' +
      '<i class="fa fa-caret-right"></i> ' + E(Words.Text('activities', 'Activities')) + '</h3>' +
      '<div class="card-details-section js-card-section is-hidden" data-section="activities"><div class="activities js-card-activities">' +
      ActivityRows(Db, Words, BoardId, CardId, 100, PlainLinks, PlainSource) + '</div></div></div>';
    if Writable then Details := Details + ChecklistPopups(Db, Words, S.UserId, BoardId, CardId, Card[0][8], Card[0][9], CanExport) + ChecklistAssigneePopup(Db, Words, BoardId) + MembersPopup(Db, Words, BoardId, CardId) +
      LabelsPopups(Db, Words, BoardId, CardId, CanCreateLabel) + CustomFieldsPopup(Db, Words, S, BoardId, CardId, BoardTitle);
    Details := Details + AttachmentsPopups(Words, BoardId, CardId, Writable);
    if Writable then
      Details := Details + CardMenuPopups(Db, Words, S, BoardId, B[0][2], CardId, Card[0][0], Card[0][8], Card[0][9], CanExport) +
        IfThen(CanExport, BoardExportPopup(Words, BoardId, CardId, Card[0][9]), '');
  end;
  Details := Details + MemberPopups(Db, Words, S, BoardId);
  if CanExport then Details := Details + BoardExportPopup(Words, BoardId, '', '', True);
  if CanExport or Writable then
    Details := Details + '<template class="js-pop-over-template" data-pop="swimlane-menu" data-title="' +
      HtmlAttr(Words.Text('swimlane', 'Swimlane')) + '"><ul class="pop-over-list">' +
      IfThen(CanExport, '<li><a class="js-export-swimlane" href="#">' +
        E(Words.Text('export-swimlane', 'Export swimlane')) + '</a></li>', '') +
      IfThen(Writable, '<li><form class="js-swimlane-color-form" method="post" action="/b/' +
        HtmlAttr(HTTPEncode(BoardId)) + '/swimlanes/color" up-submit up-target=".board-wrapper">' +
        '<input type="hidden" name="lane"><label>' + E(Words.Text('setSwimlaneColorPopup-title','Choose a color')) +
        '<input type="color" name="color"></label><button type="submit">' + E(Words.Text('apply','Apply')) +
        '</button><button type="submit" name="clear" value="1">' +
        E(Words.Text('card-drawing-remove-color','Remove color')) + '</button></form></li>', '') +
      IfThen(Writable, '<li><form method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
        '/swimlanes/archive" up-submit up-target=".board-wrapper"><input type="hidden" name="lane">' +
        '<button type="submit" class="js-close-swimlane">' +
        E(Words.Text('archive-swimlane', 'Move Swimlane to Archive')) + '</button></form></li>', '') +
      '</ul></template>';
  // swimlaneAddPopup, drawn once: weddy.js sets the swimlane it was opened from.
  if Writable then
    Details := Details + '<template class="js-pop-over-template" data-pop="add-swimlane" data-title="' +
      HtmlAttr(Words.Text('swimlaneAddPopup-title', 'Add Swimlane')) + '"><form class="js-add-swimlane-form" method="post" action="/b/' +
      HtmlAttr(HTTPEncode(BoardId)) + '/swimlanes" up-submit up-target=".board-wrapper">' +
      '<input class="js-swimlane-after" type="hidden" name="after"><textarea class="swimlane-name-input full-line" name="title" rows="2" ' +
      'dir="auto" placeholder="' + HtmlAttr(Words.Text('add-swimlane', 'Add Swimlane')) + '" aria-label="' +
      HtmlAttr(Words.Text('add-swimlane', 'Add Swimlane')) + '" autocomplete="off" required></textarea>' +
      '<label class="swimlane-placement-option"><input class="js-swimlane-placement" type="radio" name="placement" value="below" checked>' +
      '<span dir="auto">' + E(Words.Text('below-selected-swimlane', 'Below selected swimlane')) + '</span></label>' +
      '<label class="swimlane-placement-option"><input class="js-swimlane-placement" type="radio" name="placement" value="above">' +
      '<span dir="auto">' + E(Words.Text('above-selected-swimlane', 'Above selected swimlane')) + '</span></label>' +
      '<div class="edit-controls clearfix"><button class="primary confirm" type="submit">' + E(Words.Text('add', 'Add')) +
      '</button></div></form></template>';
  // The date picker, drawn once: the opened card's dates and the minicards'
  // open it (weddy.js).
  if BoardDates then Details := Details + DatePopup(Words);
  // board.pug's list menu, drawn once; weddy.js opens it for the list whose
  // menu button was clicked.
  if Writable then
    Details := Details + '<template class="js-pop-over-template" data-pop="list-menu" data-title="' +
      HtmlAttr(Words.Text('listActionPopup-title', 'List Actions')) + '"><ul class="pop-over-list">' +
      '<li><a class="js-add-card list-header-plus-top" href="#">&uarr; ' +
      E(Words.Text('add-card-to-top-of-list', 'Add card to top of list')) + '</a></li>' +
      '<li><a class="js-add-card list-header-plus-bottom" href="#">&darr; ' +
      E(Words.Text('add-card-to-bottom-of-list', 'Add card to bottom of list')) + '</a></li>' +
      '<li><a class="js-select-cards" href="#">' + E(Words.Text('list-select-cards', 'Select all cards in this list')) + '</a></li>' +
      IfThen(CanExport, '<li><a class="js-export-list" href="#">' + E(Words.Text('export-list', 'Export list')) +
        '</a></li>', '') +
      IfThen(S.UserId<>'', '<li><a class="js-open-list-history" href="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
        '/history" data-close="' + HtmlAttr(Words.Text('close', 'Close')) + '"><i class="fa fa-history"></i> ' +
        E(Words.Text('history', 'History')) + '</a></li>', '') + '</ul></template>';
  WipPopup := '';
  if BoardCanAdmin(Db, S.UserId, BoardId) then WipPopup := WipGroupsPopup(Db, Words, BoardId);
  Result := '<div class="board-wrapper board-color-' + HtmlAttr(B[0][1]) + '"' + BackgroundStyle(Db, BoardId, B[0][3]) +
    ' data-board="' + HtmlAttr(BoardId) + '"' +
    ' data-submit-on-enter="' + IfThen((S.UserId <> '') and ProfileFlag(Db, S.UserId, 'submitOnEnter'), 'true', '') + '"' +
    IfThen(SharedWidth > 0, ' data-same-width="true"', '') +
    IfThen(FixedWidth, ' data-fixed-width="true"', '') +
    IfThen(PersonalWidth, ' data-personal-width="true"', '') +
    IfThen(AutoWidth, ' data-auto-width="true"', '') + ' data-live="/b/' + HtmlAttr(HTTPEncode(BoardId)) + '/live?v=1&amp;s=' +
    // The board as this page drew it: a change made before its live
    // connection opens is sent as soon as it does, not missed.
    Sha256Hex(BoardSignature(Db, BoardId)) + '&amp;l=' + Sha256Hex(LinkedContextSignature(Db, BoardId, S.UserId)) + '">' +
    '<div class="board-header"><h1 class="header-board-name js-board-title">' + E(BoardTitle) + '</h1>' +
    BoardStarButton(Db, Words, S, BoardId) + BoardWatchButton(Db, Words, S, BoardId) +
    // WeKan's boardButtons: the board's button rules, for whoever may change it.
    IfThen((S.UserId <> '') and BoardCanWrite(Db, S.UserId, BoardId), RuleButtonsHtml(Db, BoardId, 'board', Words), '') +
    '<a class="board-header-btn js-open-search-view" href="#" title="' + HtmlAttr(Words.Text('search', 'Search')) +
    '" aria-label="' + HtmlAttr(Words.Text('search', 'Search')) + '"><i class="fa fa-search"></i></a>' +
    FilterButton(Words, Filter) + SortButton(Words, CardSort) +
    // WeKan's visibility button and boardVisibilityList, for a board admin.
    IfThen((S.UserId <> '') and BoardCanAdmin(Db, S.UserId, BoardId), VisibilityButton(Words, BoardId, B[0][4]), '') +
    // WeKan's Multi-Selection: select cards, then act on all of them.
    IfThen(Writable, '<a class="board-header-btn js-multiselection-activate" href="#" title="' +
      HtmlAttr(Words.Text('multi-selection', 'Multi-Selection')) + '" aria-label="' + HtmlAttr(Words.Text('multi-selection', 'Multi-Selection')) +
      '">&#9745;</a>', '') +
    // WeKan's Board View button (boardChangeViewPopup).
    '<a class="board-header-btn js-toggle-board-view" href="#" title="' + HtmlAttr(Words.Text('swimlanes', 'Swimlanes')) +
      '"><i class="fa fa-th-large"></i><span class="board-header-btn-label">' + E(Words.Text('swimlanes', 'Swimlanes')) + '</span></a>' +
    '</div>' +
    ScrumCheckpointNotice(Db, Words, BoardId, S.UserId) +
    '<template class="js-pop-over-template" data-pop="board-view" data-title="' + HtmlAttr(Words.Text('board-view', 'Board View')) +
      '"><div class="header"><span class="header-title">' + E(Words.Text('board-view', 'Board View')) + '</span><a class="close-btn js-close-pop-over" ' +
      'href="#" aria-label="' + HtmlAttr(Words.Text('close', 'Close')) + '">&times;</a></div><div class="content"><ul class="pop-over-list"><li>' +
      '<a class="js-board-view-entry js-open-swimlanes-view" href="' + ViewLink('swimlanes') + '"><i class="fa fa-th-large"></i> ' +
      E(Words.Text('swimlanes', 'Swimlanes')) + IfThen(CalendarView or CalendarMode or MultiCalendar or TimeView or SprintReport or Velocity or ProductBacklog or SprintPlanning, '', ' <i class="fa fa-check"></i>') + '</a></li><li>' +
      '<a class="js-board-view-entry js-open-cal-view" href="' + ViewLink('calendar') + '"><i class="fa fa-calendar"></i> ' +
      E(Words.Text('board-view-cal', 'Calendar')) + IfThen(CalendarView, ' <i class="fa fa-check"></i>', '') + '</a></li><li>' +
      '<a class="js-board-view-entry js-open-calendar-mode-view" href="' + ViewLink('calendar-mode') +
      '"><i class="fa fa-calendar"></i> ' + E(Words.Text('board-view-calendar-mode', 'Calendar Mode')) +
      IfThen(CalendarMode, ' <i class="fa fa-check"></i>', '') + '</a></li>' +
      '<li><a class="js-board-view-entry js-open-time-view" href="' + ViewLink('time') + '"><i class="fa fa-clock-o"></i> ' +
      E(Words.Text('board-view-time', 'Time')) + IfThen(TimeView, ' <i class="fa fa-check"></i>', '') + '</a></li>' +
      '<li><a class="js-board-view-entry js-open-product-backlog-view" href="'+ViewLink('product-backlog')+
      '"><i class="fa fa-list-ol"></i> '+E(Words.Text('board-view-product-backlog','Product Backlog'))+
      IfThen(ProductBacklog,' <i class="fa fa-check"></i>','')+'</a></li>'+
      '<li><a class="js-board-view-entry js-open-sprints-view" href="'+ViewLink('sprints')+
      '"><i class="fa fa-repeat"></i> '+E(Words.Text('board-view-sprints','Sprints'))+
      IfThen(SprintPlanning,' <i class="fa fa-check"></i>','')+'</a></li>'+
      '<li><a class="js-board-view-entry js-open-sprint-report-view" href="'+ViewLink('sprint-report')+
      '"><i class="fa fa-bar-chart"></i> '+E(Words.Text('board-view-sprint-report','Sprint Report'))+
      IfThen(SprintReport,' <i class="fa fa-check"></i>','')+'</a></li>'+
      '<li><a class="js-board-view-entry js-open-velocity-view" href="'+ViewLink('velocity')+
      '"><i class="fa fa-line-chart"></i> '+E(Words.Text('board-view-velocity','Velocity'))+
      IfThen(Velocity,' <i class="fa fa-check"></i>','')+'</a></li>'+
      IfThen(S.UserId <> '', '<li><a class="js-board-view-entry js-open-multiboard-cal-view" href="' + ViewLink('multiboard-calendar') +
        '"><i class="fa fa-calendar"></i> ' + E(Words.Text('board-view-multiboard-cal', 'Multi Board Calendar')) +
        IfThen(MultiCalendar, ' <i class="fa fa-check"></i>', '') + '</a></li>', '') + '</ul></div></template>' +
    BoardSidebar(Db, Words, S, BoardId, Writable, FilterSidebar(Db, Words, BoardId, Filter), PlainLinks, PlainSource) +
    WipPopup +
    AnnouncementHtml(Db, Words, S, BoardId) +
    '<div class="board-canvas' + IfThen(SharedRow, ' shared-list-headers', '') + '" id="board-canvas" data-search-reveal="' + HtmlAttr(RevealId) + '">' + Canvas + '</div>' + Details + '</div>';
  Found := True;
end;

procedure SendPage(Response: TResponse; Code: Integer; const Html: string);
begin
  Response.Code := Code;
  Response.ContentType := 'text/html; charset=utf-8';
  Response.SetCustomHeader('Cache-Control', 'no-store');
  Response.Content := Html;
  Response.ContentLength := Length(Response.Content);
  SendResponse(Response);
end;

procedure SendJsonAnswer(Response: TResponse; Code: Integer; const Json: string);
begin
  Response.Code := Code;
  Response.ContentType := 'application/json; charset=utf-8';
  Response.SetCustomHeader('Cache-Control', 'no-store');
  Response.Content := Json;
  Response.ContentLength := Length(Response.Content);
  SendResponse(Response);
end;

// weddy.js's callAsync(name, ...args): POST /_methods/<name> with the
// arguments as a JSON array, answered {"result": ...} or, as Meteor answers a
// method error, {"error": code, "reason": text}. The methods are WeKan's
// Meteor methods of the same name, each with WeKan's own meaning.
// A key of a profile map (assertSafeMapKey): letters, digits, '-', '_', ':'.
function ProfileMapKey(const Key: string): Boolean;
var i: Integer;
begin
  Result := (Key <> '') and (Length(Key) <= 200) and (Key <> '__proto__') and (Key <> 'constructor') and (Key <> 'prototype');
  for i := 1 to Length(Key) do
    if not (Key[i] in ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', ':']) then Exit(False);
end;

// Board Settings / Card's writes (weddy.js): the board's fields through
// /boards/update, the user's own through /users/update, setShowLabelTextOverride
// and setCollapsedCardSection, a custom field's through /customFields/update.
// 200, or a Meteor error's code and reason.
function SetCustomFieldOrder(Db: TWLDb; const UserId: string; Args: TJSONArray; out Error: string): Integer;
var BoardId, Entries, Scope, Guard, Position: string; Order: TJSONArray; Index: Integer; Item: TJSONData;
begin
  Error := 'Match failed';
  if (Args.Count <> 2) or (Args.Items[0].JSONType <> jtString) or not (Args.Items[1] is TJSONArray) then Exit(400);
  BoardId := Args.Strings[0];
  Error := 'Access denied';
  if not BoardOwnAdmin(Db, UserId, BoardId) then Exit(403);
  Order := TJSONArray(Args.Items[1]);
  if Order.Count = 0 then Exit(400);
  for Index := 0 to Order.Count - 1 do
  begin
    Item := Order.Items[Index];
    if (Item.JSONType <> jtString) or (Item.AsString = '') or (Pos(#0, Item.AsString) > 0) then Exit(400);
  end;
  Entries := 'json_each(' + QuotedStr(Order.AsJSON) + ')';
  Scope := 'SELECT customFieldId FROM custom_field_boards WHERE boardId=' + QuotedStr(BoardId);
  Guard := '(SELECT count(*) FROM (' + Scope + ') WHERE customFieldId IN (SELECT value FROM ' + Entries + '))=' +
    IntToStr(Order.Count) + ' AND (SELECT count(*) FROM (' + Scope + '))=' + IntToStr(Order.Count) +
    ' AND NOT EXISTS(SELECT 1 FROM custom_field_boards b WHERE b.customFieldId IN (SELECT value FROM ' + Entries +
    ') AND NOT EXISTS(SELECT 1 FROM board_members m WHERE m.boardId=b.boardId AND m.userId=' + QuotedStr(UserId) +
    ' AND m.isActive=1 AND m.isAdmin=1))';
  if Length(Db.Query('SELECT 1 WHERE ' + Guard + ';')) <> 1 then Exit(403);
  Position := '(SELECT key FROM ' + Entries + ' WHERE value=custom_fields.id)';
  if not Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN ' + Guard + ' THEN 1 ELSE json(''Field order scope changed'') END; ' +
    'UPDATE custom_fields SET sort=' + Position + ' WHERE id IN (' + Scope + '); ' +
    'SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM custom_fields WHERE id IN (' + Scope + ') AND sort IS NOT ' + Position +
    ') THEN 1 ELSE json(''Field order write failed'') END; COMMIT;') then
  begin Db.Exec('ROLLBACK;'); Error := 'Could not save field order'; Exit(500); end;
  Error := '';
  Result := 200;
end;

function UpdateScrumCard(Db:TWLDb; const UserId:string; Args:TJSONArray; out Answer:string):Integer;
var CardId,BoardId,Original,Guard,Scope,Key,Id,OldSprint,NewSprint,FirstRelease,TableName,ColumnName,Constraint:string;
  Rows,Sprints,Releases:TWLRows; Doc,Changes,Before,Meta,Reply:TJSONObject; Data,Value:TJSONData;
  ReleaseIds,PastIds,Ids,OldReleases:TStringList; ScopeCheck:TSelectionScope;
  Expected,Revision:Int64; I,J,Limit:Integer; Rank:Double;

  function Fail(Status:Integer; const Error,Reason:string):Integer;
  var Payload:TJSONObject;
  begin
    Payload:=TJSONObject.Create(['error',Error,'reason',Reason]);
    try Answer:=Payload.AsJSON; finally Payload.Free; end;
    Result:=Status;
  end;

  function TextValue(Value:TJSONData; Limit:Integer):Boolean;
  begin
    Result:=(Value is TJSONString) and (Length(UTF8Decode(Value.AsString))<=Limit) and (Pos(#0,Value.AsString)=0);
  end;

  function ValidId(Value:TJSONData):Boolean;
  begin Result:=TextValue(Value,200) and (Value.AsString<>''); end;

  procedure Remember(List:TStringList; const Id:string);
  begin if (Id<>'') and (List.IndexOf(Id)<0) then List.Add(Id); end;

  function ReadIds(List:TStringList; Value:TJSONData; Limit:Integer):Boolean;
  var K:Integer;
  begin
    if not (Value is TJSONArray) or (Value.Count>Limit) then Exit(False);
    for K:=0 to Value.Count-1 do
    begin
      if not ValidId(Value.Items[K]) then Exit(False);
      Remember(List,Value.Items[K].AsString);
    end;
    Result:=True;
  end;

  function JsonIds(List:TStringList):TJSONArray;
  var Id:string;
  begin
    Result:=TJSONArray.Create;
    for Id in List do Result.Add(Id);
  end;

  function RecordState(const Id:string; const Records:TWLRows; out State:string):Boolean;
  var Row:TWLRow;
  begin
    for Row in Records do
      if Row[0]=Id then begin State:=Row[2]; Exit(True); end;
    State:='';
    Result:=False;
  end;

  procedure GuardReference(const Collection,NativeTable,Id:string; RequireOpen:Boolean);
  var TableName,ColumnName:string;
  begin
    TableName:=ScrumRecordTable(Db,Collection,NativeTable,ColumnName);
    if TableName='' then begin Guard:=Guard+' AND 0'; Exit; end;
    Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+TableName+' WHERE json_extract('+ColumnName+',''$._id'')='+
      QuotedStr(Id)+' AND json_extract('+ColumnName+',''$.boardId'')='+QuotedStr(BoardId);
    if RequireOpen then Guard:=Guard+' AND json_extract('+ColumnName+',''$.state'') IN (''planned'',''active'')';
    Guard:=Guard+')';
  end;

  procedure GuardReferences(const Collection,NativeTable:string; References:TStringList);
  var TableName,ColumnName,Id,SqlIds:string;
  begin
    if References.Count=0 then Exit;
    TableName:=ScrumRecordTable(Db,Collection,NativeTable,ColumnName);
    if TableName='' then begin Guard:=Guard+' AND 0'; Exit; end;
    SqlIds:='';
    for Id in References do
    begin
      if SqlIds<>'' then SqlIds:=SqlIds+',';
      SqlIds:=SqlIds+QuotedStr(Id);
    end;
    Guard:=Guard+' AND (SELECT count(DISTINCT json_extract('+ColumnName+',''$._id'')) FROM '+TableName+
      ' WHERE json_extract('+ColumnName+',''$.boardId'')='+QuotedStr(BoardId)+
      ' AND json_extract('+ColumnName+',''$._id'') IN ('+SqlIds+'))='+IntToStr(References.Count);
  end;

  function Invalid(const Reason:string):Integer;
  begin Result:=Fail(400,'invalid-scrum',Reason); end;

begin
  if (Args.Count<3) or (Args.Count>4) or not ValidId(Args.Items[0]) or not ValidId(Args.Items[1]) or
    not (Args.Items[2] is TJSONObject) then Exit(Fail(400,'Match.Error','Expected board, card and Scrum metadata'));
  Expected:=-1;
  if (Args.Count=4) and (Args.Items[3].JSONType<>jtNull) then
    if not (Args.Items[3] is TJSONNumber) or not TryStrToInt64(Args.Items[3].AsJSON,Expected) or (Expected<0) then
      Exit(Fail(400,'Match.Error','Expected a nonnegative revision'));
  BoardId:=Args.Strings[0]; CardId:=Args.Strings[1]; Changes:=Args.Objects[2];
  // Match the card-write role, including assigned-only writers on their own cards.
  Guard:='EXISTS(SELECT 1 FROM users u,boards b WHERE u.id='+QuotedStr(UserId)+
    ' AND u.loginDisabled=0 AND b.id='+QuotedStr(BoardId)+' AND b.archived=0 AND (u.isAdmin=1 OR '+
    ' EXISTS(SELECT 1 FROM board_members m WHERE m.boardId=b.id AND m.userId=u.id AND m.isActive=1 '+
    ' AND COALESCE(m.isReadOnly,0)=0 AND COALESCE(m.isCommentOnly,0)=0 AND COALESCE(m.isReadAssignedOnly,0)=0'+
    ' AND COALESCE(m.isCommentAssignedOnly,0)=0 AND COALESCE(m.isWorker,0)=0 AND (COALESCE(m.isNormalAssignedOnly,0)=0 OR '+
    ' EXISTS(SELECT 1 FROM card_assignees a WHERE a.cardId='+QuotedStr(CardId)+' AND a.userId=u.id)))))';
  ScopeCheck:=TSelectionScope.Create(Db);
  try
    Scope:='id='+QuotedStr(CardId)+' AND boardId='+QuotedStr(BoardId)+' AND archived=0 AND deletedAt IS NULL AND '+
      ScopeCheck.StringField('cards','id')+' AND '+ScopeCheck.StringField('cards','boardId');
  finally ScopeCheck.Free; end;
  Rows:=Db.Query('SELECT extra_json FROM cards WHERE '+Scope+' AND '+Guard);
  if Length(Rows)<>1 then Exit(Fail(403,'not-authorized','Card write access required'));
  Original:=Rows[0][0];
  for Key in ['scrumImportPending','scrumHistoryPending'] do
  begin
    TableName:=ScrumRecordTable(Db,Key,'',ColumnName);
    if TableName='' then Continue;
    Constraint:='NOT EXISTS(SELECT 1 FROM '+TableName+' WHERE json_extract('+ColumnName+',''$._id'')='+QuotedStr(BoardId)+')';
    if Length(Db.Query('SELECT 1 WHERE '+Constraint))<>1 then
      Exit(Fail(409,'scrum-pending','Finish the pending Scrum operation before editing'));
    Guard:=Guard+' AND '+Constraint;
  end;
  Doc:=nil; Before:=nil; Meta:=nil;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  PastIds:=TStringList.Create; PastIds.CaseSensitive:=True;
  Ids:=TStringList.Create; Ids.CaseSensitive:=True;
  OldReleases:=TStringList.Create; OldReleases.CaseSensitive:=True;
  try
    Doc:=ExactObject(Original);
    Revision:=0;
    Data:=Doc.Find('scrumRevision');
    if (Data<>nil) and (not (Data is TJSONNumber) or not TryStrToInt64(Data.AsJSON,Revision) or
      (Revision<0) or (Revision>=High(LongInt))) then Exit(Invalid('Invalid Scrum revision'));
    if (Expected>=0) and (Expected<>Revision) then Exit(Fail(409,'scrum-conflict','Scrum data changed'));
    Data:=Doc.Find('scrum');
    if Data is TJSONObject then Meta:=TJSONObject(Data.Clone) else Meta:=TJSONObject.Create;
    Before:=TJSONObject(Meta.Clone);
    OldSprint:=Meta.Get('sprintId','');
    Remember(OldReleases,Meta.Get('releaseId',''));
    Data:=Meta.Find('releaseIds');
    if (Data<>nil) and not ReadIds(OldReleases,Data,1000) then Exit(Invalid('Invalid release references'));
    Data:=Meta.Find('pastSprintIds');
    if (Data<>nil) and not ReadIds(PastIds,Data,1000) then Exit(Invalid('Invalid historical sprint membership'));
    for I:=0 to Changes.Count-1 do
    begin
      Key:=Changes.Names[I]; Value:=Changes.Items[I];
      case Key of
        'sprintId','releaseId':
          if (Value.JSONType<>jtNull) and not ValidId(Value) then Exit(Invalid('Invalid planning reference'));
        'releaseIds':
          begin
            if not ReadIds(ReleaseIds,Value,1000) or (ReleaseIds.Count>100) then Exit(Invalid('Invalid release references'));
            Continue;
          end;
        'pastSprintIds':
          begin
            if not ReadIds(Ids,Value,1000) or (Ids.Count<>PastIds.Count) then Exit(Invalid('Historical sprint membership is read-only'));
            for J:=0 to Ids.Count-1 do
              if Ids[J]<>PastIds[J] then Exit(Invalid('Historical sprint membership is read-only'));
            Continue;
          end;
        'issueType','acceptanceCriteria':
          begin
            if Key='issueType' then Limit:=100 else Limit:=10000;
            if not TextValue(Value,Limit) then Exit(Invalid('Invalid Scrum text'));
          end;
        'backlogRank':
          if Value.JSONType<>jtNull then
          begin
            if not (Value is TJSONNumber) then Exit(Invalid('Invalid backlog rank'));
            Rank:=Value.AsFloat;
            if IsNan(Rank) or IsInfinite(Rank) or (Rank<0) or (Rank>1e12) then Exit(Invalid('Invalid backlog rank'));
          end;
        else Exit(Invalid('Unknown Scrum card field'));
      end;
      Meta.Delete(Key); Meta.Add(Key,Value.Clone);
    end;
    Value:=Changes.Find('releaseId');
    if (Value<>nil) or (Changes.Find('releaseIds')<>nil) then
    begin
      if (Changes.Find('releaseIds')=nil) and (Value is TJSONString) then
      begin
        Remember(ReleaseIds,Value.AsString);
        for I:=1 to OldReleases.Count-1 do Remember(ReleaseIds,OldReleases[I]);
      end;
      FirstRelease:='';
      if ReleaseIds.Count>0 then FirstRelease:=ReleaseIds[0];
      if (Value<>nil) and (Changes.Find('releaseIds')<>nil) and
        (((Value.JSONType=jtNull) and (FirstRelease<>'')) or
         ((Value.JSONType<>jtNull) and (Value.AsString<>FirstRelease))) then Exit(Invalid('releaseId must be the first release'));
      Meta.Delete('releaseId'); Meta.Delete('releaseIds');
      if FirstRelease='' then Meta.Add('releaseId',TJSONNull.Create) else Meta.Add('releaseId',FirstRelease);
      Meta.Add('releaseIds',JsonIds(ReleaseIds));
    end
    else
    begin
      ReleaseIds.Assign(OldReleases);
    end;
    Sprints:=ScrumRecordNames(Db,BoardId,'scrumSprints','_wl_scrum_sprints');
    Releases:=ScrumRecordNames(Db,BoardId,'scrumReleases','_wl_scrum_releases');
    NewSprint:=Meta.Get('sprintId','');
    if NewSprint<>'' then
    begin
      if not RecordState(NewSprint,Sprints,Id) then Exit(Invalid('Select a sprint on this board'));
      if (OldSprint<>NewSprint) and (Id<>'planned') and (Id<>'active') then
        Exit(Invalid('Cannot assign work to a finished sprint'));
      GuardReference('scrumSprints','_wl_scrum_sprints',NewSprint,OldSprint<>NewSprint);
    end;
    if (OldSprint<>'') and (NewSprint<>OldSprint) then
    begin
      Remember(PastIds,OldSprint);
      Meta.Delete('pastSprintIds'); Meta.Add('pastSprintIds',JsonIds(PastIds));
    end;
    if PastIds.Count>1000 then Exit(Invalid('Too many historical sprint references'));
    for Id in PastIds do
    begin
      if not RecordState(Id,Sprints,Key) then Exit(Invalid('Select a sprint on this board'));

    end;
    for Id in ReleaseIds do
    begin
      if not RecordState(Id,Releases,Key) then Exit(Invalid('Select a release on this board'));

    end;

    GuardReferences('scrumSprints','_wl_scrum_sprints',PastIds);
    GuardReferences('scrumReleases','_wl_scrum_releases',ReleaseIds);
    Inc(Revision);
    Scope:=Scope+' AND extra_json='+QuotedStr(Original)+' AND '+Guard;
    if not Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN EXISTS(SELECT 1 FROM cards WHERE '+Scope+
      ') THEN 1 ELSE json(''Scrum data changed'') END; UPDATE cards SET extra_json=json_set(extra_json,'+
      '''$.scrum'',json('+QuotedStr(Meta.AsJSON)+'),''$.scrumRevision'','+IntToStr(Revision)+') WHERE '+Scope+'; COMMIT;') then
    begin Db.Exec('ROLLBACK;'); Exit(Fail(409,'scrum-conflict','Scrum data changed')); end;
    RecordScrumMetadataHistory(Db,UserId,BoardId,'card',CardId,Before,Meta);
    Reply:=TJSONObject.Create(['_id',CardId,'scrum',Meta.Clone,'scrumRevision',Revision]);
    try Answer:='{"result":'+Reply.AsJSON+'}'; finally Reply.Free; end;
    Result:=200;
  finally OldReleases.Free; Ids.Free; PastIds.Free; ReleaseIds.Free; Meta.Free; Before.Free; Doc.Free; end;
end;

procedure UseDateStrings(Doc:TJSONObject; const Keys:array of string);
var Key:string; Date:TJSONData; Millis:Int64;
begin
  for Key in Keys do
  begin
    Date:=Doc.Find(Key);
    if (Date is TJSONNumber) and TryStrToInt64(Date.AsJSON,Millis) then
    begin Doc.Delete(Key); Doc.Add(Key,JsonDate(Millis)); end;
  end;
end;

procedure FormatRecordDates(RecordDoc:TJSONObject);
var Field:string; Nested:TJSONData;
begin
  UseDateStrings(RecordDoc,['createdAt','updatedAt','plannedStart','plannedEnd','releasedAt','startsAt','startedAt','cancelledAt','completedAt']);
  for Field in ['startSnapshot','closeSnapshot'] do
  begin
    Nested:=RecordDoc.Find(Field);
    if Nested is TJSONObject then UseDateStrings(TJSONObject(Nested),['at']);
  end;
  Nested:=RecordDoc.Find('provenance');
  if Nested is TJSONObject then UseDateStrings(TJSONObject(Nested),['sourceTimestamp']);
end;

function SaveScrumRecord(Db:TWLDb; const UserId,Method:string; Args:TJSONArray; out Answer:string; IsDaily:Boolean=False):Integer;
const Hints='{"revision":"int","createdAt":"date","updatedAt":"date","plannedStart":"date",'+
  '"plannedEnd":"date","releasedAt":"date","startsAt":"date","startedAt":"date","cancelledAt":"date","completedAt":"date","startSnapshot":{"at":"date","rowCount":"int","chunks":"int"},"closeSnapshot":{"at":"date","rowCount":"int","chunks":"int"},"provenance":{"sourceTimestamp":"date"}}';
var BoardId,Id,Collection,NativeTable,TableName,ColumnName,Guard,Condition,Previous,Sql,Key,Text,Scope,SnapshotSql,Rollover,RolloverSql,Day,DailyId,DailyTable,DailyColumn,DailyScope,HistoryKind:string;
  Doc,Changes,Provenance,Reply,HistoryBefore,BeforeSide,AfterSide:TJSONObject; Data,Value:TJSONData; FollowUps,CloseBefore,CloseAfter:TJSONArray;
  Policy:TFieldPolicy; Rows:TWLRows; Seen:TStringList; I,J:Integer;
  Revision,Expected,NowMs,Ms,EndMs,DailyStart:Int64; NewRecord,Shared,IsEvent,IsSprint,IsStart,IsCancel,IsClose,RecordHistory,BackgroundClose:Boolean;

  function Fail(Status:Integer; const Error,Reason:string):Integer;
  var Payload:TJSONObject;
  begin
    Payload:=TJSONObject.Create(['error',Error,'reason',Reason]);
    try Answer:=Payload.AsJSON; finally Payload.Free; end;
    Result:=Status;
  end;

  function Invalid(const Reason:string):Integer;
  begin Result:=Fail(400,'invalid-scrum',Reason); end;

  function TextValue(Value:TJSONData; Limit:Integer):Boolean;
  begin
    Result:=(Value is TJSONString) and (Length(UTF8Decode(Value.AsString))<=Limit) and (Pos(#0,Value.AsString)=0);
  end;

  function ValidId(Value:TJSONData):Boolean;
  begin Result:=TextValue(Value,200) and (Value.AsString<>''); end;

  function DateValue(Value:TJSONData; out Millis:Int64):Boolean;
  var Stamp:TDateTime; DateText:string; Extended:Boolean;
  begin
    Extended:=Value is TJSONObject;
    if Extended then
    begin
      if Value.Count<>1 then Exit(False);
      Value:=TJSONObject(Value).Find('$date');
    end;
    if Extended and (Value is TJSONNumber) then
      Exit(TryStrToInt64(Value.AsJSON,Millis) and (Millis>=-8640000000000000) and (Millis<=8640000000000000));
    if not (Value is TJSONString) then Exit(False);
    DateText:=Value.AsString;
    if (Length(DateText)=10) and not Extended then DateText:=DateText+'T00:00:00Z';
    if not Extended and ((Length(DateText)<20) or (Length(DateText)>24) or (DateText[11]<>'T') or
      (DateText[Length(DateText)]<>'Z')) then Exit(False);
    try
      if not TryISO8601ToDate(DateText,Stamp,True) then Exit(False);
      Millis:=DateTimeToUnix(Stamp,True)*1000+MilliSecondOf(Stamp);
      Result:=True;
    except Result:=False; end;
  end;

  procedure Put(Doc:TJSONObject; const Key:string; Value:TJSONData);
  begin Doc.Delete(Key); Doc.Add(Key,Value.Clone); end;

  procedure PutDate(Doc:TJSONObject; const Key:string; Millis:Int64);
  begin Doc.Delete(Key); Doc.Add(Key,Millis); end;

  function FinishSavedRollover(Plan:TJSONArray; const ChunkScope,ChunkSql:string;
    Chunked:Boolean):Boolean;
  var Entry:TJSONObject; BeforeMeta,AfterMeta:TJSONData; CardRows:TWLRows;
    SeenCards:TStringList; CardId,CardScope,Statements,RevisionSql,Patch,CheckSql,HistoryUser:string;
    BeforeSide,AfterSide:TJSONObject;
    CardRevision,CurrentRevision:Int64; K:Integer; Applied:Boolean;
  begin
    Result:=False;
    Statements:='';
    BeforeSide:=TJSONObject.Create(['records',TJSONArray.Create]);
    AfterSide:=TJSONObject.Create(['records',TJSONArray.Create]);
    SeenCards:=TStringList.Create;
    SeenCards.CaseSensitive:=True;
    SeenCards.Sorted:=True;
    try
      CheckSql:=Guard+' AND EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Scope+')';
      if Rollover<>'' then
        CheckSql:=CheckSql+' AND EXISTS(SELECT 1 FROM '+TableName+' WHERE json_extract('+ColumnName+
          ',''$._id'')='+QuotedStr(Rollover)+' AND json_extract('+ColumnName+',''$.boardId'')='+
          QuotedStr(BoardId)+' AND json_extract('+ColumnName+',''$.state'')=''planned'')';
      for K:=0 to Plan.Count-1 do
      begin
        if not (Plan.Items[K] is TJSONObject) then Exit;
        Entry:=Plan.Objects[K];
        CardId:=Entry.Get('cardId','');
        BeforeMeta:=Entry.Find('before');
        AfterMeta:=Entry.Find('after');
        CardRevision:=Entry.Get('revision',Int64(-1));
        if (CardId='') or (Pos(#0,CardId)>0) or (SeenCards.IndexOf(CardId)>=0) or
          not (BeforeMeta is TJSONObject) or not (AfterMeta is TJSONObject) or
          (CardRevision<0) or (CardRevision>=High(LongInt)) then Exit;
        if (TJSONObject(BeforeMeta).Get('sprintId','')<>Id) or
          ((TJSONObject(AfterMeta).Get('sprintId','')<>'') and
           (TJSONObject(AfterMeta).Get('sprintId','')<>Rollover)) then Exit;
        SeenCards.Add(CardId);
        CardScope:='id='+QuotedStr(CardId)+' AND boardId='+QuotedStr(BoardId)+' AND deletedAt IS NULL';
        RevisionSql:='COALESCE(json_extract(extra_json,''$.scrumRevision''),0)';
        CardRows:=Db.Query('SELECT extra_json,'+RevisionSql+' FROM cards WHERE '+CardScope+';');
        if (Length(CardRows)<>1) or not TryStrToInt64(CardRows[0][1],CurrentRevision) then Exit;
        Reply:=ExactObject(CardRows[0][0]);
        try
          Applied:=(CurrentRevision=CardRevision+1) and
            (CanonicalHistoryValue(Reply.Find('scrum'))=CanonicalHistoryValue(AfterMeta));
          if not Applied and ((CurrentRevision<>CardRevision) or
            (CanonicalHistoryValue(Reply.Find('scrum'))<>CanonicalHistoryValue(BeforeMeta))) then Exit;
        finally FreeAndNil(Reply); end;
        CardScope:=CardScope+' AND extra_json='+QuotedStr(CardRows[0][0]);
        Statements:=Statements+'SELECT CASE WHEN EXISTS(SELECT 1 FROM cards WHERE '+CardScope+
          ') THEN 1 ELSE json(''Rollover card changed'') END; ';
        if not Applied then
        begin
          if Chunked then
          begin
            BeforeSide.Arrays['records'].Add(TJSONObject.Create(['type','card','id',CardId,'document',
              TJSONObject.Create(['_id',CardId,'boardId',BoardId,'scrum',BeforeMeta.Clone])]));
            AfterSide.Arrays['records'].Add(TJSONObject.Create(['type','card','id',CardId,'document',
              TJSONObject.Create(['_id',CardId,'boardId',BoardId,'scrum',AfterMeta.Clone])]));
          end;
          Statements:=Statements+'UPDATE cards SET extra_json=json_set(extra_json,''$.scrum'',json('+
            QuotedStr(AfterMeta.AsJSON)+'),''$.scrumRevision'','+IntToStr(CardRevision+1)+') WHERE '+CardScope+'; ';
        end;
      end;
      if Chunked then
      begin
        CheckSql:=CheckSql+' AND '+ChunkScope;
        if ChunkSql='' then
        begin
          for Patch in ['rolloverPending','rolloverDone','rolloverTotal','rolloverLease','rolloverError'] do
            Doc.Delete(Patch);
        end
        else
        begin
          CardRevision:=Doc.Get('rolloverDone',Int64(0))+Plan.Count;
          Doc.Delete('rolloverDone'); Doc.Add('rolloverDone',CardRevision);
        end;
      end
      else begin Doc.Delete('rolloverPending'); Doc.Add('rolloverPending',TJSONArray.Create); end;
      Patch:=QuotedStr(Doc.AsJSON);
      if Shared then
      begin
        Patch:=QuotedStr(TypedDocument(Doc.AsJSON,Previous,Hints));
        Patch:='CASE WHEN typeof('+ColumnName+')=''blob'' THEN jsonb('+Patch+') ELSE '+Patch+' END';
      end;
      Statements:=Statements+ChunkSql+'UPDATE '+TableName+' SET '+ColumnName+'='+Patch+' WHERE '+Scope+'; ';
      if BeforeSide.Arrays['records'].Count>0 then
      begin
        HistoryUser:=Doc.Get('updatedBy',UserId);
        Result:=RecordScrumTransferHistory(Db,HistoryUser,BoardId,CheckSql,Statements,BeforeSide,AfterSide,
          'scrum-close-'+Id+'-'+IntToStr(Expected));
      end
      else
      begin
        Result:=Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN '+CheckSql+
          ' THEN 1 ELSE json(''Sprint rollover changed'') END; '+Statements+'COMMIT;');
        if not Result then Db.Exec('ROLLBACK;');
      end;
    finally SeenCards.Free; AfterSide.Free; BeforeSide.Free; end;
  end;

  function FinishChunkedRollover:Boolean;
  var ChunkTable,ChunkColumn,ChunkScope,SprintScope,ChunkQuery:string;
    ChunkRows:TWLRows; Chunk:TJSONObject; Plan,Lease:TJSONData;
  begin
    Result:=False;
    ChunkTable:=ScrumRecordTable(Db,'scrumRolloverRows','',ChunkColumn);
    if ChunkTable='' then Exit;
    ChunkQuery:='SELECT json('+ChunkColumn+') FROM '+ChunkTable+' WHERE json_extract('+ChunkColumn+
      ',''$.sprintId'')='+QuotedStr(Id);
    SprintScope:='json_extract('+ColumnName+',''$._id'')='+QuotedStr(Id)+' AND json_extract('+ColumnName+
      ',''$.boardId'')='+QuotedStr(BoardId);
    repeat
      Lease:=Doc.Find('rolloverLease');
      if (Lease<>nil) and ((not (Lease is TJSONObject)) or
        (TJSONObject(Lease).Get('until',High(Int64))>DateTimeToUnix(Now,False)*1000)) then Exit;
      ChunkRows:=Db.Query(ChunkQuery+' ORDER BY json_extract('+ChunkColumn+',''$.chunk'') LIMIT 1');
      if Length(ChunkRows)=0 then
      begin
        Plan:=TJSONArray.Create;
        try Result:=FinishSavedRollover(TJSONArray(Plan),'NOT EXISTS('+ChunkQuery+')','',True);
        finally Plan.Free; end;
        Exit;
      end;
      Chunk:=ExactObject(PlainDocument(ChunkRows[0][0]));
      try
        Plan:=Chunk.Find('rows');
        if (Chunk.Get('boardId','')<>BoardId) or not (Plan is TJSONArray) or (Plan.Count=0) then Exit;
        ChunkScope:='json('+ChunkColumn+')='+QuotedStr(ChunkRows[0][0]);
        if not FinishSavedRollover(TJSONArray(Plan),'EXISTS(SELECT 1 FROM '+ChunkTable+' WHERE '+ChunkScope+')',
          'DELETE FROM '+ChunkTable+' WHERE '+ChunkScope+'; ',True) then
        begin
          Db.Exec('UPDATE '+TableName+' SET '+ColumnName+'=CASE WHEN typeof('+ColumnName+
            ')=''blob'' THEN jsonb_set('+ColumnName+',''$.rolloverError'',''The saved sprint rollover no longer matches the board'')'+
            ' ELSE json_set('+ColumnName+',''$.rolloverError'',''The saved sprint rollover no longer matches the board'') END'+
            ' WHERE '+Scope+' AND '+Guard+';');
          Exit;
        end;
      finally Chunk.Free; end;
      ChunkRows:=Db.Query('SELECT json('+ColumnName+') FROM '+TableName+' WHERE '+SprintScope);
      if Length(ChunkRows)<>1 then Exit;
      Previous:=ChunkRows[0][0];
      Scope:=SprintScope+' AND json('+ColumnName+')='+QuotedStr(Previous);
      Doc.Free;
      Doc:=ExactObject(PlainDocument(Previous));
      if not Doc.Get('rolloverPending',False) then Exit(True);
      if (Doc.Get('state','')<>'closed') or (Doc.Get('closedFromRevision',Int64(-1))<>Expected) or
        (Doc.Get('rolloverSprintId','')<>Rollover) then Exit;
    until False;
  end;

  function BuildSprintSnapshot(out Reason:string):Boolean;
  const ChunkSize=2000;
  var Setup,Settings,Snap,Chunk,Totals:TJSONObject; Cards,Parts,Days,Initial:TJSONArray;
    Input,Estimate,Field:TJSONData; R:TWLRows; Card:TJSONObject; Raw,Query,BoardQuery,Source,UnitName,
    Completion,FieldId,EstimateSql,Condition,MemberId,Kind,SnapshotKey,CardScope,DoneSql,ChunkTable,ChunkColumn,PreviousDate,PastSql,TargetSql:string;
    HistoryRows,HistoryRow:TJSONData; UpdateExtra:string; PlanBytes,PlanCost:Integer;
    Total,Number:Double; Missing,Index,Count,Chunks,J:Integer; Dot:TFormatSettings;

    function ActiveMember(Value:TJSONData):Boolean;
    begin
      if (Value=nil) or (Value.JSONType=jtNull) then Exit(True);
      if not ValidId(Value) then Exit(False);
      MemberId:=Value.AsString;
      Condition:='EXISTS(SELECT 1 FROM board_members WHERE boardId='+QuotedStr(BoardId)+
        ' AND userId='+QuotedStr(MemberId)+' AND isActive=1)';
      Guard:=Guard+' AND '+Condition;
      Result:=Length(Db.Query('SELECT 1 WHERE '+Condition))=1;
    end;

    function ReadEstimate(Value:TJSONData; out Number:Double):Boolean;
    var Text:string; Ch:Char; Dots:Integer;
    begin
      if Value is TJSONNumber then Number:=Value.AsFloat
      else
      begin
        if not (Value is TJSONString) then Exit(False);
        Text:=Value.AsString;
        if (Text='') or (Text[1]='.') or (Text[Length(Text)]='.') then Exit(False);
        Dots:=0;
        for Ch in Text do
          if Ch='.' then Inc(Dots) else if not (Ch in ['0'..'9']) then Exit(False);
        if (Dots>1) or not TryStrToFloat(Text,Number,Dot) then Exit(False);
      end;
      Result:=not IsNan(Number) and not IsInfinite(Number) and (Number>=0);
    end;

    procedure AddReportTotals(const Initial,Final:TJSONArray; const Totals:TJSONObject);
    const Labels:array[0..5] of string=('committed','completed','completedCommitment','added','removed','incomplete');
    type TTotal=record Count,Missing:Integer; Estimate:Double; end;
    var Counts:array[0..5] of TTotal; StartIds,FinalIds,DoneIds:TStringList; K:Integer; Id:string;
      Row:TJSONObject;
      procedure Add(Group:Integer; Card:TJSONObject);
      var Value:TJSONData;
      begin
        Inc(Counts[Group].Count);
        Value:=Card.Find('estimate');
        if Value is TJSONNumber then Counts[Group].Estimate:=Counts[Group].Estimate+Value.AsFloat
        else Inc(Counts[Group].Missing);
      end;
    begin
      FillChar(Counts,SizeOf(Counts),0);
      StartIds:=TStringList.Create; FinalIds:=TStringList.Create; DoneIds:=TStringList.Create;
      try
        StartIds.Sorted:=True; StartIds.CaseSensitive:=True;
        FinalIds.Sorted:=True; FinalIds.CaseSensitive:=True;
        DoneIds.Sorted:=True; DoneIds.CaseSensitive:=True;
        if Initial<>nil then
          for K:=0 to Initial.Count-1 do StartIds.Add(Initial.Objects[K].Get('cardId',''));
        if Final<>nil then
          for K:=0 to Final.Count-1 do
          begin
            Row:=Final.Objects[K]; Id:=Row.Get('cardId','');
            FinalIds.Add(Id);
            if Row.Get('done',False) then begin DoneIds.Add(Id); Add(1,Row); end else Add(5,Row);
            if StartIds.IndexOf(Id)<0 then Add(3,Row);
          end;
        if Initial<>nil then
          for K:=0 to Initial.Count-1 do
          begin
            Row:=Initial.Objects[K]; Id:=Row.Get('cardId','');
            Add(0,Row);
            if DoneIds.IndexOf(Id)>=0 then Add(2,Row);
            if FinalIds.IndexOf(Id)<0 then Add(4,Row);
          end;
        for K:=0 to High(Labels) do
          Totals.Add(Labels[K],TJSONObject.Create(['count',Counts[K].Count,
            'estimate',Counts[K].Estimate,'unknown',Counts[K].Missing]));
      finally DoneIds.Free; FinalIds.Free; StartIds.Free; end;
    end;

  begin
    Result:=False;
    Reason:='Valid planned start and end dates are required';
    if IsStart and (not (Doc.Find('plannedStart') is TJSONNumber) or not (Doc.Find('plannedEnd') is TJSONNumber) or
      (Doc.Find('plannedStart').AsInt64>Doc.Find('plannedEnd').AsInt64)) then Exit;
    BoardQuery:='SELECT settings_json FROM boards WHERE id='+QuotedStr(BoardId);
    R:=Db.Query(BoardQuery);
    Reason:='Could not read Scrum settings';
    if Length(R)<>1 then Exit;
    Raw:=R[0][0];
    Guard:=Guard+' AND ('+BoardQuery+')='+QuotedStr(Raw);
    Setup:=ExactObject(Raw);
    Cards:=nil; Snap:=nil; Input:=nil; Initial:=nil;
    if IsDaily then begin Kind:='daily'; SnapshotKey:='dailySnapshot'; end
    else if IsClose then begin Kind:='close'; SnapshotKey:='closeSnapshot'; end
    else begin Kind:='start'; SnapshotKey:='startSnapshot'; end;
    try
      Settings:=nil;
      if IsDaily then Field:=Doc.Find('startSnapshot') else Field:=Setup.Find('scrum');
      if Field is TJSONObject then Settings:=TJSONObject(Field);
      if IsDaily and (Settings=nil) then Exit;
      UnitName:='points'; Source:='poker'; Completion:='dueComplete'; FieldId:='';
      if Settings<>nil then
      begin
        UnitName:=Settings.Get(IfThen(IsDaily,'unit','estimateUnit'),UnitName);
        Source:=Settings.Get('estimateSource',Source);
        Completion:=Settings.Get('completionPolicy',Completion);
        FieldId:=Settings.Get('estimateCustomFieldId','');
        Reason:='Scrum accountabilities must reference active board members';
        if not IsDaily and (not ActiveMember(Settings.Find('productOwnerId')) or not ActiveMember(Settings.Find('scrumMasterId'))) then Exit;
        Field:=Settings.Find('developerIds');
        if not IsDaily and (Field is TJSONArray) then
          for J:=0 to Field.Count-1 do
            if not ActiveMember(Field.Items[J]) then Exit;
      end;
      Reason:='Capacity and estimates must use the same unit';
      Field:=Doc.Find('capacity');
      if IsStart and (Field is TJSONNumber) and (Doc.Get('capacityUnit','')<>UnitName) then Exit;
      EstimateSql:='CASE WHEN json_type(cards.extra_json,''$.poker.estimation'') IN (''integer'',''real'',''text'') '+
        'THEN json_extract(cards.extra_json,''$.poker.estimation'') END';
      if Source='customField' then
      begin
        Condition:='EXISTS(SELECT 1 FROM custom_fields f JOIN custom_field_boards b ON b.customFieldId=f.id '+
          'WHERE f.id='+QuotedStr(FieldId)+' AND b.boardId='+QuotedStr(BoardId)+' AND f.type=''number'')';
        Reason:='Select a numeric field on this board';
        if (FieldId='') or (Length(Db.Query('SELECT 1 WHERE '+Condition))<>1) then Exit;
        Guard:=Guard+' AND '+Condition;
        EstimateSql:='(SELECT value FROM card_custom_field_values WHERE cardId=cards.id AND customFieldId='+QuotedStr(FieldId)+')';
      end;
      CardScope:='cards.boardId='+QuotedStr(BoardId)+' AND cards.deletedAt IS NULL AND '+
        'json_extract(cards.extra_json,''$.scrum.sprintId'')='+QuotedStr(Id);
      if IsStart then CardScope:=CardScope+' AND cards.archived=0';
      DoneSql:=IfThen(Completion='doneLists','COALESCE(l.scrum_category=''done'',0)','COALESCE(cards.dueComplete,0)=1');
      Query:='SELECT json_group_array(json_object(''cardId'',cardId,''listId'',listId,''estimate'',estimate,'+
        '''done'',done,''archived'',archived,''original'',original)) '+
        'FROM (SELECT cards.id AS cardId,cards.listId,'+EstimateSql+' AS estimate,'+DoneSql+
        ' AS done,cards.archived,'+IfThen(IsClose,'cards.extra_json','NULL')+' AS original '+
        'FROM cards LEFT JOIN lists l ON l.id=cards.listId AND l.boardId=cards.boardId WHERE '+CardScope+' ORDER BY cards.id)';
      R:=Db.Query(Query);
      Reason:='Could not read sprint cards';
      if Length(R)<>1 then Exit;
      Input:=GetJSON(R[0][0]);
      if not (Input is TJSONArray) then Exit;
      Guard:=Guard+' AND ('+Query+')='+QuotedStr(R[0][0]);
      Dot:=DefaultFormatSettings; Dot.DecimalSeparator:='.';
      Total:=0; Missing:=0; Cards:=TJSONArray.Create;
      for Index:=0 to Input.Count-1 do
      begin
        Card:=TJSONObject(Input.Items[Index]);
        Estimate:=Card.Find('estimate');
        if ReadEstimate(Estimate,Number) then
        begin
          Total:=Total+Number;
          Card.Floats['estimate']:=Number;
        end
        else
        begin
          Inc(Missing); Card.Delete('estimate'); Card.Add('estimate',TJSONNull.Create);
        end;
        Number:=Card.Integers['done'];
        Card.Delete('done'); Card.Add('done',Number<>0);
        Number:=Card.Integers['archived'];
        Card.Delete('archived'); Card.Add('archived',Number<>0);
        Card.Delete('original');
        Cards.Add(Card.Clone);
      end;
      Count:=Cards.Count;
      Snap:=TJSONObject.Create(['at',NowMs,'unit',UnitName,'estimateSource',Source,
        'completionPolicy',Completion,'missingEstimates',Missing,'totalEstimate',Total]);
      if FieldId='' then Snap.Add('estimateCustomFieldId',TJSONNull.Create) else Snap.Add('estimateCustomFieldId',FieldId);
      Field:=nil;
      if Settings<>nil then Field:=Settings.Find('workingDays');
      if Field is TJSONArray then Days:=TJSONArray(Field.Clone) else Days:=TJSONArray.Create([1,2,3,4,5]);
      Snap.Add('workingDays',Days);

      if IsClose then
      begin
        Field:=Doc.Find('startSnapshot');
        Reason:='The sprint start snapshot is missing or incomplete';
        if not (Field is TJSONObject) then Exit;
        ChunkTable:=ScrumRecordTable(Db,'scrumSnapshotRows','',ChunkColumn);
        PreviousDate:='';
        if Shared then PreviousDate:='json_extract('+QuotedStr(Previous)+',''$.startSnapshot.at'')';
        try Initial:=ReadScrumSnapshotCards(Db,TJSONObject(Field),BoardId,Id,'start',ChunkTable,PreviousDate);
        except Exit; end;
        PastSql:='COALESCE(json_extract(cards.extra_json,''$.scrum.pastSprintIds''),''[]'')';
        TargetSql:='NULL';
        if Rollover<>'' then
        begin
          if Completion='doneLists' then DoneSql:='EXISTS(SELECT 1 FROM lists l WHERE l.id=cards.listId'+
            ' AND l.boardId=cards.boardId AND l.scrum_category=''done'')';
          TargetSql:='CASE WHEN cards.archived=0 AND NOT ('+DoneSql+') THEN '+QuotedStr(Rollover)+' ELSE NULL END';
        end;
        UpdateExtra:='json_set(cards.extra_json,''$.scrum.sprintId'','+TargetSql+
          ',''$.scrum.pastSprintIds'',json(CASE WHEN EXISTS(SELECT 1 FROM json_each('+PastSql+') WHERE value='+
          QuotedStr(Id)+') THEN '+PastSql+' ELSE json_insert('+PastSql+',''$[#]'','+QuotedStr(Id)+') END),'+
          '''$.scrumRevision'',COALESCE(json_extract(cards.extra_json,''$.scrumRevision''),0)+1)';
        RolloverSql:='UPDATE cards SET extra_json='+UpdateExtra+' WHERE '+CardScope+'; ';
        Query:='SELECT json_group_array(json_array(id,json(prior),json(next),revision)) FROM (SELECT cards.id,'+
          'COALESCE(json_extract(cards.extra_json,''$.scrumRevision''),0) AS revision,'+
          'json_extract(cards.extra_json,''$.scrum'') AS prior,json_extract('+UpdateExtra+
          ',''$.scrum'') AS next FROM cards WHERE '+CardScope+' ORDER BY cards.id)';
        R:=Db.Query(Query);
        if Length(R)<>1 then Exit;
        HistoryRows:=GetJSON(R[0][0]);
        try
          if not (HistoryRows is TJSONArray) or (HistoryRows.Count<>Count) then Exit;
          Guard:=Guard+' AND ('+Query+')='+QuotedStr(R[0][0]);
          CloseBefore:=TJSONArray.Create;
          CloseAfter:=TJSONArray.Create;
          BackgroundClose:=Shared and (Count>ChunkSize);
          if BackgroundClose then
          begin
            RolloverSql:='';
            Chunks:=0;
            J:=0;
            while J<Count do
            begin
              Parts:=TJSONArray.Create;
              Chunk:=TJSONObject.Create(['_id',Id+':rollover:'+IntToStr(Chunks),'boardId',BoardId,
                'sprintId',Id,'chunk',Chunks,'rows',Parts]);
              try
                PlanBytes:=0;
                while (J<Count) and (Parts.Count<ChunkSize) do
                begin
                  HistoryRow:=HistoryRows.Items[J];
                  PlanCost:=Length(HistoryRow.AsJSON);
                  if (Parts.Count>0) and (PlanBytes+PlanCost>2*1024*1024) then Break;
                  Parts.Add(TJSONObject.Create(['cardId',HistoryRow.Items[0].AsString,
                    'before',HistoryRow.Items[1].Clone,'after',HistoryRow.Items[2].Clone,
                    'revision',HistoryRow.Items[3].Clone]));
                  Inc(PlanBytes,PlanCost);
                  Inc(J);
                end;
                SnapshotSql:=SnapshotSql+InsertDocSql(Db,'scrumRolloverRows',Chunk,'{"chunk":"int","rows.*.revision":"int"}');
              finally Chunk.Free; end;
              Inc(Chunks);
            end;
            Doc.Add('rolloverPending',True);
            Doc.Add('rolloverTotal',Count);
            Doc.Add('rolloverDone',0);
          end
          else for J:=0 to HistoryRows.Count-1 do
          begin
            HistoryRow:=HistoryRows.Items[J];
            Raw:=HistoryRow.Items[0].AsString;
            CloseBefore.Add(TJSONObject.Create(['type','card','id',Raw,'document',
              TJSONObject.Create(['_id',Raw,'boardId',BoardId,'scrum',HistoryRow.Items[1].Clone])]));
            CloseAfter.Add(TJSONObject.Create(['type','card','id',Raw,'document',
              TJSONObject.Create(['_id',Raw,'boardId',BoardId,'scrum',HistoryRow.Items[2].Clone])]));
          end;
        finally HistoryRows.Free; end;
      end;
      if IsDaily then
      begin
        if Settings.Get('partial',False) then Snap.Add('partial',True);
      end
      else
      begin
        Totals:=TJSONObject.Create;
        Doc.Delete('reportTotals'); Doc.Add('reportTotals',Totals);
        if IsClose then AddReportTotals(Initial,Cards,Totals) else AddReportTotals(Cards,nil,Totals);
      end;
      if Shared then
      begin
        Chunks:=0;
        while Chunks*ChunkSize<Count do
        begin
          Chunk:=TJSONObject.Create(['_id',Id+':'+Kind+':'+IntToStr(NowMs)+':'+IntToStr(Chunks),
            'boardId',BoardId,'sprintId',Id,'kind',Kind,'at',NowMs,'chunk',Chunks]);
          Parts:=TJSONArray.Create; Chunk.Add('rows',Parts);
          try
            for J:=Chunks*ChunkSize to Min((Chunks+1)*ChunkSize,Count)-1 do Parts.Add(Cards.Items[J].Clone);
            SnapshotSql:=SnapshotSql+InsertDocSql(Db,'scrumSnapshotRows',Chunk,'{"at":"date","chunk":"int"}');
          finally Chunk.Free; end;
          Inc(Chunks);
        end;
        Snap.Add('stored','rows'); Snap.Add('rowCount',Count); Snap.Add('chunks',Chunks);
      end
      else begin Snap.Add('cards',Cards); Cards:=nil; end;
      Doc.Delete(SnapshotKey); Doc.Add(SnapshotKey,Snap); Snap:=nil;
      if IsDaily then Exit(True);
      Doc.Delete('state');
      if IsClose then
      begin
        PutDate(Doc,'completedAt',NowMs);
        Doc.Add('state','closed');
        Doc.Add('closedFromRevision',Expected);
        if Rollover='' then Doc.Add('rolloverSprintId',TJSONNull.Create) else Doc.Add('rolloverSprintId',Rollover);
      end
      else begin PutDate(Doc,'startedAt',NowMs); Doc.Add('state','active'); end;
      Result:=True;
    finally Initial.Free; Input.Free; Cards.Free; Snap.Free; Setup.Free; end;
  end;


begin
  BackgroundClose:=False;
  IsStart:=Method='scrum.startSprint';
  IsCancel:=Method='scrum.cancelSprint';
  IsClose:=Method='scrum.closeSprint';
  if (Args.Count<3) or (Args.Count>4) or not ValidId(Args.Items[0]) then
    Exit(Fail(400,'Match.Error','Expected board and planning record'));
  Expected:=-1;
  BoardId:=Args.Strings[0];
  Rollover:='';
  if IsStart or IsCancel or IsClose or IsDaily then
  begin
    if ((IsStart and (Args.Count<>3)) or (IsCancel and (Args.Count<>4))) or not ValidId(Args.Items[1]) or not (Args.Items[2] is TJSONNumber) or
      not TryStrToInt64(Args.Items[2].AsJSON,Expected) or (Expected<0) then
      Exit(Fail(400,'Match.Error','Expected sprint ID and a nonnegative revision'));
    if IsCancel then
    begin
      if not TextValue(Args.Items[3],10000) or (Trim(Args.Items[3].AsString)='') then
        Exit(Invalid('Cancellation reason is required'));
    end;
    if IsClose and (Args.Count=4) and (Args.Items[3].JSONType<>jtNull) then
    begin
      if not ValidId(Args.Items[3]) then Exit(Invalid('Rollover must target a planned sprint on this board'));
      Rollover:=Args.Strings[3];
    end;
    NewRecord:=False;
    Changes:=nil;
  end
  else
  begin
    if not (Args.Items[2] is TJSONObject) then Exit(Fail(400,'Match.Error','Expected changes'));
    NewRecord:=Args.Items[1].JSONType=jtNull;
    if not NewRecord and not ValidId(Args.Items[1]) then Exit(Fail(400,'Match.Error','Invalid record ID'));
    if (Args.Count=4) and (Args.Items[3].JSONType<>jtNull) then
      if not (Args.Items[3] is TJSONNumber) or not TryStrToInt64(Args.Items[3].AsJSON,Expected) or (Expected<0) then
        Exit(Fail(400,'Match.Error','Expected a nonnegative revision'));
    Changes:=Args.Objects[2];
  end;
  if NewRecord then Id:=NewId else Id:=Args.Strings[1];
  IsSprint:=IsStart or IsCancel or IsClose or IsDaily or (Method='scrum.saveSprint'); IsEvent:=Method='scrum.saveEvent';
  if IsSprint then begin Collection:='scrumSprints'; NativeTable:='_wl_scrum_sprints'; end
  else if IsEvent then begin Collection:='scrumEvents'; NativeTable:='_wl_scrum_events'; end
  else begin Collection:='scrumReleases'; NativeTable:='_wl_scrum_releases'; end;
  if IsDaily then Guard:='EXISTS(SELECT 1 FROM boards WHERE id='+QuotedStr(BoardId)+' AND archived=0)'
  else
  begin
    Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
    try Guard:=Policy.ScopeAdminExpression(False); finally Policy.Free; end;
    if Length(Db.Query('SELECT 1 WHERE '+Guard))<>1 then Exit(Fail(403,'not-authorized','Board administration required'));
  end;
  for Key in ['scrumImportPending','scrumHistoryPending'] do
  begin
    TableName:=ScrumRecordTable(Db,Key,'',ColumnName);
    if TableName='' then Continue;
    Condition:='NOT EXISTS(SELECT 1 FROM '+TableName+' WHERE json_extract('+ColumnName+',''$._id'')='+QuotedStr(BoardId)+')';
    if Length(Db.Query('SELECT 1 WHERE '+Condition))<>1 then
      if Key='scrumHistoryPending' then Exit(Fail(409,'scrum-history-pending','A Scrum History operation is pending'))
      else Exit(Fail(409,'scrum-import-pending','The Scrum import is incomplete.'));
    Guard:=Guard+' AND '+Condition;
  end;
  TableName:=ScrumRecordTable(Db,'scrumSprints','_wl_scrum_sprints',ColumnName);
  if TableName<>'' then
  begin
    Condition:='NOT EXISTS(SELECT 1 FROM '+TableName+' WHERE json_extract('+ColumnName+',''$.boardId'')='+
      QuotedStr(BoardId)+' AND (json_type('+ColumnName+',''$.scrumImportPending'')=''true'' OR '+
      '((json_type('+ColumnName+',''$.rolloverPending'')=''true'' OR json_array_length('+ColumnName+',''$.rolloverPending'')>0)'+
      IfThen(IsClose,' AND json_extract('+ColumnName+',''$._id'')<>'+QuotedStr(Id),'')+')))';
    if Length(Db.Query('SELECT 1 WHERE '+Condition))<>1 then
      Exit(Fail(409,'scrum-pending','Finish the pending Scrum operation before editing'));
    Guard:=Guard+' AND '+Condition;
  end;
  RecordHistory:=IsStart or IsCancel or IsClose or (Method='scrum.saveSprint') or
    (Method='scrum.saveRelease') or (Method='scrum.saveEvent');
  Doc:=nil; HistoryBefore:=nil; CloseBefore:=nil; CloseAfter:=nil;
  Shared:=IsShared(Db);
  Revision:=0;
  Scope:=''; SnapshotSql:=''; RolloverSql:='';
  try
    if NewRecord then Doc:=TJSONObject.Create(['_id',Id,'boardId',BoardId,'incarnation',NewId])
    else
    begin
      TableName:=ScrumRecordTable(Db,Collection,NativeTable,ColumnName);
      if TableName='' then Exit(Fail(404,'not-found','Scrum record not found'));
      Scope:='json_extract('+ColumnName+',''$._id'')='+QuotedStr(Id)+' AND json_extract('+ColumnName+
        ',''$.boardId'')='+QuotedStr(BoardId);
      Rows:=Db.Query('SELECT json('+ColumnName+') FROM '+TableName+' WHERE '+Scope);
      if Length(Rows)<>1 then Exit(Fail(404,'not-found','Scrum record not found'));
      Previous:=Rows[0][0];
      Scope:=Scope+' AND json('+ColumnName+')='+QuotedStr(Previous);
      if Shared then Doc:=ExactObject(PlainDocument(Previous)) else Doc:=ExactObject(Previous);
      if RecordHistory then HistoryBefore:=TJSONObject(Doc.Clone);
      Value:=Doc.Find('revision');
      if (Value<>nil) and (not (Value is TJSONNumber) or not TryStrToInt64(Value.AsJSON,Revision) or
        (Revision<0) or (Revision>=High(LongInt))) then Exit(Invalid('Invalid stored revision'));
      if IsClose and (Doc.Get('state','')='closed') and (Doc.Get('closedFromRevision',Int64(-1))=Expected) and
        (Doc.Get('rolloverSprintId','')=Rollover) then
      begin
        Value:=Doc.Find('rolloverPending');
        if (Value is TJSONArray) and (Value.Count>0) and not FinishSavedRollover(TJSONArray(Value),'','',False) then
          Exit(Fail(409,'scrum-conflict','The saved sprint rollover no longer matches the board'));
        if Doc.Get('rolloverPending',False) and not FinishChunkedRollover then
          Exit(Fail(409,'scrum-conflict','The saved sprint rollover no longer matches the board or is still running'));
        UseDateStrings(Doc,['createdAt','updatedAt','plannedStart','plannedEnd','startedAt','completedAt']);
        for Key in ['startSnapshot','closeSnapshot'] do
        begin
          Value:=Doc.Find(Key);
          if Value is TJSONObject then UseDateStrings(TJSONObject(Value),['at']);
        end;
        Answer:='{"result":'+Doc.AsJSON+'}';
        Exit(200);
      end;
      if IsDaily then
      begin
        if Doc.Get('state','')<>'active' then Exit(200);
        Value:=Doc.Find('startSnapshot');
        if not (Value is TJSONObject) then Exit(200);
        Data:=TJSONObject(Value).Find('at');
        if not (Data is TJSONNumber) or not TryStrToInt64(Data.AsJSON,DailyStart) then Exit(200);
        NowMs:=DateTimeToUnix(Now,False)*1000+MilliSecondOf(Now);
        if NowMs<DailyStart then Exit(200);
        Value:=JsonDate(NowMs);
        try Day:=Copy(Value.AsString,1,10); finally Value.Free; end;
        Value:=JsonDate(DailyStart);
        try DailyId:=Sha256Hex('["'+StringToJSONString(Id)+'","'+Value.AsString+'","'+Day+'"]');
        finally Value.Free; end;
        DailyTable:=ScrumRecordTable(Db,'scrumDailySnapshots','_wl_scrum_daily_snapshots',DailyColumn);
        if Shared and (DailyTable='') then
        begin
          if not EnsureSharedCollection(Db,'scrumDailySnapshots') then Exit(409);
          DailyTable:=ScrumRecordTable(Db,'scrumDailySnapshots','',DailyColumn);
          if DailyTable='' then Exit(409);
        end;
        DailyScope:='';
        if DailyTable<>'' then
        begin
          DailyScope:='NOT EXISTS(SELECT 1 FROM '+DailyTable+' WHERE json_extract('+DailyColumn+',''$.boardId'')='+
            QuotedStr(BoardId)+' AND json_extract('+DailyColumn+',''$.sprintId'')='+QuotedStr(Id)+
            ' AND json_extract('+DailyColumn+',''$.day'')='+QuotedStr(Day)+
            ' AND COALESCE(json_extract('+DailyColumn+',''$.startedAt.$d''),json_extract('+DailyColumn+
            ',''$.startedAt''))='+IntToStr(DailyStart)+')';
          if Length(Db.Query('SELECT 1 WHERE '+DailyScope))<>1 then Exit(200);
          Guard:=Guard+' AND '+DailyScope;
        end;
        Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Scope+')';
        if not BuildSprintSnapshot(Text) then Exit(409);
        Reply:=TJSONObject.Create(['_id',DailyId,'boardId',BoardId,'sprintId',Id,'startedAt',DailyStart,
          'day',Day,'capturedAt',NowMs,'consistency','observed']);
        try
          Reply.Add('snapshot',Doc.Extract('dailySnapshot'));
          if Shared then Sql:=InsertDocSql(Db,'scrumDailySnapshots',Reply,
            '{"startedAt":"date","capturedAt":"date","snapshot":{"at":"date","chunks":"int","rowCount":"int"}}')
          else Sql:='CREATE TABLE IF NOT EXISTS _wl_scrum_daily_snapshots(id TEXT PRIMARY KEY,'+
            'boardId TEXT NOT NULL,document TEXT NOT NULL CHECK(json_valid(document))); '+
            'INSERT INTO _wl_scrum_daily_snapshots(id,boardId,document) VALUES('+
            QuotedStr(DailyId)+','+QuotedStr(BoardId)+','+QuotedStr(Reply.AsJSON)+'); ';
        finally Reply.Free; end;
        if not Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN '+Guard+
          ' THEN 1 ELSE json(''Scrum observation changed'') END; '+SnapshotSql+Sql+'COMMIT;') then
        begin Db.Exec('ROLLBACK;'); Exit(409); end;
        Exit(200);
      end;
      if (Expected<0) or (Expected<>Revision) then Exit(Fail(409,'scrum-conflict','Scrum data changed'));
      if IsCancel then
      begin
        if (Doc.Get('state','')<>'planned') and (Doc.Get('state','')<>'active') then
          Exit(Invalid('Sprint is already finished'));
      end
      else if IsClose then
      begin
        if Doc.Get('state','')<>'active' then Exit(Invalid('Only an active sprint can close'));
        if Rollover<>'' then
        begin
          Condition:='EXISTS(SELECT 1 FROM '+TableName+' WHERE json_extract('+ColumnName+',''$._id'')='+QuotedStr(Rollover)+
            ' AND json_extract('+ColumnName+',''$.boardId'')='+QuotedStr(BoardId)+
            ' AND json_extract('+ColumnName+',''$.state'')=''planned'')';
          if (Rollover=Id) or (Length(Db.Query('SELECT 1 WHERE '+Condition))<>1) then
            Exit(Invalid('Rollover must target a planned sprint on this board'));
          Guard:=Guard+' AND '+Condition;
        end;
      end
      else if IsSprint and (Doc.Get('state','')<>'planned') then Exit(Invalid('Only planned sprints can be edited'));
    end;
    if Changes<>nil then
    for I:=0 to Changes.Count-1 do
    begin
      Key:=Changes.Names[I]; Value:=Changes.Items[I];
      case Key of
        'name':
          begin
            if not TextValue(Value,200) then Exit(Invalid('Invalid name'));
            Text:=Trim(Value.AsString);
            if Text='' then Exit(Invalid('Name is required'));
            Doc.Delete(Key); Doc.Add(Key,Text);
            Continue;
          end;
        'goal','notes','capacityUnit':
          begin
            if ((Key='goal') and IsEvent) or ((Key='notes') and IsSprint) or ((Key='capacityUnit') and not IsSprint) then
              Exit(Invalid('Unknown planning field'));
            if Key='capacityUnit' then J:=80 else J:=10000;
            if not TextValue(Value,J) then Exit(Invalid('Invalid planning text'));
          end;
        'plannedStart','plannedEnd','releasedAt','startsAt':
          begin
            if ((Key='startsAt')<>IsEvent) or ((Key='releasedAt') and IsSprint) then Exit(Invalid('Unknown planning date'));
            if Value.JSONType=jtNull then begin Put(Doc,Key,Value); Continue; end;
            if not DateValue(Value,Ms) then Exit(Invalid('Use an ISO UTC date'));
            PutDate(Doc,Key,Ms);
            Continue;
          end;
        'state':
          if IsSprint or IsEvent or not (Value is TJSONString) or
            ((Value.AsString<>'planned') and (Value.AsString<>'released') and (Value.AsString<>'cancelled')) then
            Exit(Invalid('Invalid release state'));
        'kind':
          if not IsEvent or not (Value is TJSONString) or
            ((Value.AsString<>'planning') and (Value.AsString<>'daily') and (Value.AsString<>'review') and
             (Value.AsString<>'retrospective')) then Exit(Invalid('Invalid event kind'));
        'capacity','timeboxMinutes':
          begin
            if ((Key='capacity') and not IsSprint) or ((Key='timeboxMinutes') and not IsEvent) then
              Exit(Invalid('Unknown planning field'));
            if (Key='capacity') and (Value.JSONType=jtNull) then begin Doc.Delete(Key); Continue; end;
            if Key='capacity' then Text:='1000000000000' else Text:='10080';
            if not (Value is TJSONNumber) or IsNan(Value.AsFloat) or IsInfinite(Value.AsFloat) or
              (Value.AsFloat<0) or (Value.AsFloat>StrToInt64(Text)) then Exit(Invalid('Invalid planning number'));
          end;
        'sprintId':
          if not IsEvent or not ValidId(Value) then Exit(Invalid('Invalid event sprint'));
        'followUpCardIds':
          begin
            if not IsEvent or not (Value is TJSONArray) or (Value.Count>1000) then Exit(Invalid('Invalid follow-up cards'));
            Seen:=TStringList.Create; Seen.CaseSensitive:=True;
            FollowUps:=TJSONArray.Create;
            Doc.Delete(Key); Doc.Add(Key,FollowUps);
            try
              for J:=0 to Value.Count-1 do
              begin
                Data:=Value.Items[J];
                if not ValidId(Data) then Exit(Invalid('Invalid follow-up card'));
                if Seen.IndexOf(Data.AsString)>=0 then Continue;
                Seen.Add(Data.AsString); FollowUps.Add(Data.Clone);
              end;
            finally Seen.Free; end;
            Continue;
          end;
        'provenance':
          begin
            if not (Value is TJSONObject) then Exit(Invalid('Invalid provenance'));
            Provenance:=TJSONObject.Create;
            Doc.Delete(Key); Doc.Add(Key,Provenance);
            for J:=0 to Value.Count-1 do
            begin
              Text:=TJSONObject(Value).Names[J]; Data:=Value.Items[J];
              case Text of
                'system': if not TextValue(Data,100) then Exit(Invalid('Invalid source system'));
                'projectId','recordId': if not TextValue(Data,500) then Exit(Invalid('Invalid source reference'));
                'unit': if not TextValue(Data,80) then Exit(Invalid('Invalid source unit'));
                'sourceTimestamp':
                  begin
                    if Data.JSONType=jtNull then Continue;
                    if not DateValue(Data,Ms) then Exit(Invalid('Invalid source timestamp'));
                    PutDate(Provenance,Text,Ms); Continue;
                  end;
                else Exit(Invalid('Unknown provenance field'));
              end;
              Put(Provenance,Text,Data);
            end;
            Continue;
          end;
        else Exit(Invalid('Unknown planning field'));
      end;
      Put(Doc,Key,Value);
    end;

    if not IsEvent and (Doc.Get('name','')='') then Exit(Invalid('Name is required'));
    Data:=Doc.Find('plannedStart'); Value:=Doc.Find('plannedEnd');
    if (Data is TJSONNumber) and (Value is TJSONNumber) and
      TryStrToInt64(Data.AsJSON,Ms) and TryStrToInt64(Value.AsJSON,EndMs) and (Ms>EndMs) then
      Exit(Invalid('Start must precede end'));
    if IsEvent then
    begin
      Text:=Doc.Get('sprintId','');
      if (Text='') or (Doc.Get('kind','')='') or not (Doc.Find('startsAt') is TJSONNumber) then
        Exit(Invalid('Sprint, event kind and date are required'));
      TableName:=ScrumRecordTable(Db,'scrumSprints','_wl_scrum_sprints',ColumnName);
      if TableName='' then Exit(Invalid('Select a sprint on this board'));
      Condition:='EXISTS(SELECT 1 FROM '+TableName+' WHERE json_extract('+ColumnName+',''$._id'')='+QuotedStr(Text)+
        ' AND json_extract('+ColumnName+',''$.boardId'')='+QuotedStr(BoardId)+')';
      if Length(Db.Query('SELECT 1 WHERE '+Condition))<>1 then Exit(Invalid('Select a sprint on this board'));
      Guard:=Guard+' AND '+Condition;
      Data:=Doc.Find('followUpCardIds');
      if (Data is TJSONArray) and (Data.Count>0) then
      begin
        Text:='';
        for I:=0 to Data.Count-1 do
        begin
          if not ValidId(Data.Items[I]) then Exit(Invalid('Invalid follow-up card'));
          if Text<>'' then Text:=Text+',';
          Text:=Text+QuotedStr(Data.Items[I].AsString);
        end;
        Condition:='(SELECT count(DISTINCT id) FROM cards WHERE boardId='+QuotedStr(BoardId)+
          ' AND deletedAt IS NULL AND id IN ('+Text+'))='+IntToStr(Data.Count);
        if Length(Db.Query('SELECT 1 WHERE '+Condition))<>1 then Exit(Invalid('Follow-up card does not belong to this board'));
        Guard:=Guard+' AND '+Condition;
      end;
    end;

    Inc(Revision); Doc.Delete('revision'); Doc.Add('revision',Revision);
    NowMs:=DateTimeToUnix(Now,False)*1000+MilliSecondOf(Now);
    if (IsStart or IsClose) and not BuildSprintSnapshot(Text) then Exit(Invalid(Text));
    if IsCancel then
    begin
      Doc.Delete('state'); Doc.Add('state','cancelled');
      PutDate(Doc,'cancelledAt',NowMs);
      Put(Doc,'cancellationReason',Args.Items[3]);
    end;
    PutDate(Doc,'updatedAt',NowMs); Doc.Delete('updatedBy'); Doc.Add('updatedBy',UserId);
    if NewRecord then
    begin
      Doc.Add('createdAt',NowMs); Doc.Add('createdBy',UserId);
      if not IsEvent and (Doc.Find('state')=nil) then Doc.Add('state','planned');
      if Shared then Sql:=InsertDocSql(Db,Collection,Doc,Hints)
      else Sql:='CREATE TABLE IF NOT EXISTS '+NativeTable+'(id TEXT PRIMARY KEY,boardId TEXT NOT NULL,'+
        'document TEXT NOT NULL CHECK(json_valid(document))); INSERT INTO '+NativeTable+'(id,boardId,document) VALUES('+
        QuotedStr(Id)+','+QuotedStr(BoardId)+','+QuotedStr(Doc.AsJSON)+'); ';
    end
    else
    begin
      TableName:=ScrumRecordTable(Db,Collection,NativeTable,ColumnName);
      Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Scope+')';
      if Shared then
      begin
        Text:=QuotedStr(TypedDocument(Doc.AsJSON,Previous,Hints));
        Text:='CASE WHEN typeof('+ColumnName+')=''blob'' THEN jsonb('+Text+') ELSE '+Text+' END';
      end
      else Text:=QuotedStr(Doc.AsJSON);
      Sql:='UPDATE '+TableName+' SET '+ColumnName+'='+Text+' WHERE '+Scope+'; ';
    end;
    if BackgroundClose then
    begin
      FormatRecordDates(HistoryBefore);
      StripScrumPlanningRuntime(HistoryBefore);
      Reply:=TJSONObject(Doc.Clone);
      FormatRecordDates(Reply);
      StripScrumPlanningRuntime(Reply);
      BeforeSide:=TJSONObject.Create(['records',TJSONArray.Create([
        TJSONObject.Create(['type','scrum-sprint','id',Id,'document',HistoryBefore.Clone])])]);
      AfterSide:=TJSONObject.Create(['records',TJSONArray.Create([
        TJSONObject.Create(['type','scrum-sprint','id',Id,'document',Reply])])]);
      try
        if not RecordScrumTransferHistory(Db,UserId,BoardId,Guard,SnapshotSql+Sql,BeforeSide,AfterSide,
          'scrum-close-'+Id+'-'+IntToStr(Expected)) then Exit(Fail(409,'scrum-conflict','Scrum data changed'));
      finally AfterSide.Free; BeforeSide.Free; end;
      RecordHistory:=False;
      WakeMaintenance;
    end
    else if not Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN '+Guard+
      ' THEN 1 ELSE json(''Scrum data changed'') END; '+SnapshotSql+RolloverSql+Sql+'COMMIT;') then
    begin Db.Exec('ROLLBACK;'); Exit(Fail(409,'scrum-conflict','Scrum data changed')); end;
    FormatRecordDates(Doc);
    if RecordHistory then
    begin
      if IsSprint then HistoryKind:='scrum-sprint'
      else if IsEvent then HistoryKind:='scrum-event'
      else HistoryKind:='scrum-release';
      if HistoryBefore<>nil then FormatRecordDates(HistoryBefore);
      if IsClose then
        RecordScrumCloseHistory(Db,UserId,BoardId,Id,NewId,HistoryBefore,Doc,CloseBefore,CloseAfter)
      else RecordScrumPlanningHistory(Db,UserId,BoardId,HistoryKind,Id,HistoryBefore,Doc);
    end;
    Reply:=TJSONObject.Create;
    Reply.Add('result',Doc); Doc:=nil;
    try Answer:=Reply.AsJSON; finally Reply.Free; end;
    Result:=200;
  finally CloseAfter.Free; CloseBefore.Free; HistoryBefore.Free; Doc.Free; end;
end;

procedure ResumeScrumRollovers(Db:TWLDb);
var TableName,ColumnName,Answer:string; Rows:TWLRows; Row:TWLRow; Args:TJSONArray;
begin
  TableName:=ScrumRecordTable(Db,'scrumSprints','',ColumnName);
  if TableName='' then Exit;
  Rows:=Db.Query('SELECT json_extract('+ColumnName+',''$.boardId''),json_extract('+ColumnName+
    ',''$._id''),json_extract(wl_plain(json('+ColumnName+')),''$.closedFromRevision''),json_extract(wl_plain(json('+ColumnName+
    ')),''$.rolloverSprintId''),json_extract('+ColumnName+',''$.updatedBy'') FROM '+TableName+
    ' WHERE json_type('+ColumnName+',''$.rolloverPending'')=''true'' AND json_extract('+ColumnName+
    ',''$.rolloverTotal'')>2000 AND COALESCE(length(json_extract('+ColumnName+',''$.rolloverError'')),0)=0');
  for Row in Rows do
  begin
    Args:=TJSONArray.Create([Row[0],Row[1],StrToInt64Def(Row[2],-1)]);
    if Row[3]='' then Args.Add(TJSONNull.Create) else Args.Add(Row[3]);
    try SaveScrumRecord(Db,Row[4],'scrum.closeSprint',Args,Answer);
    finally Args.Free; end;
  end;
end;

procedure CaptureScrumDaily(Db:TWLDb; const BoardId,SprintId:string);
var Args:TJSONArray; Answer:string;
begin
  Args:=TJSONArray.Create([BoardId,SprintId,0]);
  try
    try SaveScrumRecord(Db,'','',Args,Answer,True);
    except
      // A failed observation can be retried. Earlier observations are immutable.
    end;
  finally Args.Free; end;
end;

procedure CaptureActiveScrumDays(Db:TWLDb);
var TableName,ColumnName:string; Rows:TWLRows; Row:TWLRow;
begin
  TableName:=ScrumRecordTable(Db,'scrumSprints','_wl_scrum_sprints',ColumnName);
  if TableName='' then Exit;
  Rows:=Db.Query('SELECT json_extract('+ColumnName+',''$.boardId''),json_extract('+ColumnName+
    ',''$._id'') FROM '+TableName+' WHERE json_extract('+ColumnName+',''$.state'')=''active''');
  for Row in Rows do CaptureScrumDaily(Db,Row[0],Row[1]);
end;

const NativeScrumContainers='_wl_scrum_containers';

function CloneScrumContainerSql(Db:TWLDb; const Kind,BoardId,OldId,NewId,DestinationBoard:string; Metadata:TJSONObject):string;
var Tbl,Col,Patch,Source,Destination,Meta,TargetBoard:string;
begin
  Result:='';
  TargetBoard:=DestinationBoard;
  if TargetBoard='' then TargetBoard:=BoardId;
  Tbl:=ScrumRecordTable(Db,Kind+'s',NativeScrumContainers,Col);
  if IsShared(Db) then
  begin
    if Tbl='' then Exit;
    Source:='SELECT json_extract('+Col+',''$.scrum'') FROM '+Tbl+' WHERE json_extract('+
      Col+',''$._id'')='+QuotedStr(OldId)+' AND json_extract('+Col+',''$.boardId'')='+QuotedStr(BoardId)+
      ' AND json_type('+Col+',''$.scrum'')=''object''';
    Destination:='json_extract('+Col+',''$._id'')='+QuotedStr(NewId)+' AND json_extract('+Col+',''$.boardId'')='+QuotedStr(TargetBoard);
    Meta:='('+Source+')';
    if Metadata<>nil then Meta:=QuotedStr(Metadata.AsJSON);
    Patch:='wl_sjson(json_set(wl_plain(json('+Col+')),''$.scrum'',json('+Meta+'),''$.scrumRevision'',1),'+
      'json('+Col+'),''{"scrumRevision":"int"}'')';
    Result:='UPDATE '+Tbl+' SET '+Col+'=CASE WHEN typeof('+Col+')=''blob'' THEN jsonb('+Patch+') ELSE '+Patch+
      ' END WHERE '+Destination+' AND EXISTS('+Source+'); ';
    Exit;
  end;
  Meta:='NULL';
  if Kind='list' then Meta:='(SELECT json_object(''category'',scrum_category) FROM lists WHERE id='+
    QuotedStr(OldId)+' AND boardId='+QuotedStr(BoardId)+' AND scrum_category IS NOT NULL AND scrum_category<>'''')';
  if Tbl<>'' then Meta:='COALESCE((SELECT json_extract(document,''$.scrum'') FROM '+Tbl+' WHERE kind='+
    QuotedStr(Kind)+' AND id='+QuotedStr(OldId)+' AND boardId='+QuotedStr(BoardId)+'),'+Meta+')';
  if Metadata<>nil then Meta:=QuotedStr(Metadata.AsJSON);
  if Meta='NULL' then Exit;
  Result:='CREATE TABLE IF NOT EXISTS '+NativeScrumContainers+
    '(kind TEXT NOT NULL,id TEXT NOT NULL,boardId TEXT NOT NULL,document TEXT NOT NULL CHECK(json_valid(document)),PRIMARY KEY(kind,id,boardId)); '+
    'INSERT INTO '+NativeScrumContainers+'(kind,id,boardId,document) SELECT '+QuotedStr(Kind)+','+QuotedStr(NewId)+
    ','+QuotedStr(TargetBoard)+',json_object(''_id'','+QuotedStr(NewId)+',''boardId'','+QuotedStr(TargetBoard)+
    ',''scrumRevision'',1,''scrum'',json(metadata)) FROM (SELECT '+Meta+' AS metadata) WHERE metadata IS NOT NULL; ';
end;

function ReadScrumContainer(Db:TWLDb; const BoardId,Kind,Id:string; out TableName,ColumnName,Original:string):TJSONObject;
var Rows:TWLRows; Scope:string;
begin
  Result:=nil; Original:='';
  TableName:=ScrumRecordTable(Db,Kind+'s',NativeScrumContainers,ColumnName);
  if TableName='' then Exit;
  Scope:='json_extract('+ColumnName+',''$.boardId'')='+QuotedStr(BoardId)+' AND json_extract('+
    ColumnName+',''$._id'')='+QuotedStr(Id);
  if not IsShared(Db) then Scope:=Scope+' AND kind='+QuotedStr(Kind);
  Rows:=Db.Query('SELECT json('+ColumnName+') FROM '+TableName+' WHERE '+Scope);
  if Length(Rows)<>1 then Exit;
  Original:=Rows[0][0];
  if IsShared(Db) then Result:=ExactObject(PlainDocument(Original)) else Result:=ExactObject(Original);
end;

function ScrumContainerStorageSql(Db:TWLDb; const BoardId,Kind,Id,Tbl,Col,Original:string;
  Doc,Metadata:TJSONObject; Revision:Int64; var Guard:string):string;
var Literal,Condition:string;
begin
  Doc.Delete('scrum'); Doc.Add('scrum',Metadata.Clone);
  Doc.Delete('scrumRevision'); Doc.Add('scrumRevision',Revision);
  if IsShared(Db) then
  begin
    Literal:=QuotedStr(TypedDocument(Doc.AsJSON,Original,'{"scrumRevision":"int"}'));
    Condition:='json('+Col+')='+QuotedStr(Original)+' AND json_extract('+Col+',''$._id'')='+QuotedStr(Id);
    Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+Tbl+' WHERE '+Condition+')';
    Result:='UPDATE '+Tbl+' SET '+Col+'=CASE WHEN typeof('+Col+')=''blob'' THEN jsonb('+Literal+') ELSE '+Literal+
      ' END WHERE '+Condition+'; ';
  end
  else
  begin
    Condition:='kind='+QuotedStr(Kind)+' AND id='+QuotedStr(Id)+' AND boardId='+QuotedStr(BoardId);
    Result:='CREATE TABLE IF NOT EXISTS '+NativeScrumContainers+
      '(kind TEXT NOT NULL,id TEXT NOT NULL,boardId TEXT NOT NULL,document TEXT NOT NULL CHECK(json_valid(document)),PRIMARY KEY(kind,id,boardId)); ';
    if Original='' then
      Result:=Result+'INSERT INTO '+NativeScrumContainers+'(kind,id,boardId,document) VALUES('+QuotedStr(Kind)+','+
        QuotedStr(Id)+','+QuotedStr(BoardId)+','+QuotedStr(Doc.AsJSON)+'); '
    else
    begin
      Condition:=Condition+' AND json(document)='+QuotedStr(Original);
      Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+NativeScrumContainers+' WHERE '+Condition+')';
      Result:=Result+'UPDATE '+NativeScrumContainers+' SET document='+QuotedStr(Doc.AsJSON)+' WHERE '+Condition+'; ';
    end;
    if Kind='list' then Result:=Result+'UPDATE lists SET scrum_category='+
      IfThen(Metadata.Get('category','')='','NULL',QuotedStr(Metadata.Get('category','')))+
      ' WHERE id='+QuotedStr(Id)+' AND boardId='+QuotedStr(BoardId)+' AND deletedAt IS NULL; ';
  end;
end;

function UpdateScrumContainer(Db:TWLDb; const UserId,Kind:string; Args:TJSONArray; out Answer:string):Integer;
var BoardId,Id,Scope,Guard,Tbl,Col,Original,RefTbl,RefCol,Field,RefId,Condition,Sql,Category:string;
  Changes,Doc,Metadata,Before,Response:TJSONObject; V:TJSONData; Rows:TWLRows;
  Expected,Revision:Int64; I:Integer; Shared:Boolean; Policy:TFieldPolicy;

  function Fail(Code:Integer; const Error,Reason:string):Integer;
  var Body:TJSONObject;
  begin
    Body:=TJSONObject.Create(['error',Error,'reason',Reason]);
    try Answer:=Body.AsJSON; finally Body.Free; end;
    Result:=Code;
  end;

  function ValidId(Value:TJSONData):Boolean;
  begin
    Result:=(Value is TJSONString) and (Value.AsString<>'') and (Pos(#0,Value.AsString)=0) and
      (Length(UTF8Decode(Value.AsString))<=200);
  end;

  function RefExists(const Name,Collection,Native:string):Boolean;
  var Value:TJSONData;
  begin
    Value:=Metadata.Find(Name);
    if (Value=nil) or (Value.JSONType=jtNull) then Exit(True);
    if not ValidId(Value) then Exit(False);
    RefId:=Value.AsString;
    RefTbl:=ScrumRecordTable(Db,Collection,Native,RefCol);
    if RefTbl='' then Exit(False);
    Condition:='EXISTS(SELECT 1 FROM '+RefTbl+' WHERE json_extract('+RefCol+',''$._id'')='+QuotedStr(RefId)+
      ' AND json_extract('+RefCol+',''$.boardId'')='+QuotedStr(BoardId)+')';
    Guard:=Guard+' AND '+Condition;
    Result:=Length(Db.Query('SELECT 1 WHERE '+Condition))=1;
  end;

begin
  Answer:='';
  if (Args.Count<3) or (Args.Count>4) or not ValidId(Args.Items[0]) or
    not ValidId(Args.Items[1]) or not (Args.Items[2] is TJSONObject) then
    Exit(Fail(400,'Match.Error','Expected board, container and Scrum metadata'));
  Expected:=-1;
  if (Args.Count=4) and (Args.Items[3].JSONType<>jtNull) then
    if not (Args.Items[3] is TJSONNumber) or not TryStrToInt64(Args.Items[3].AsJSON,Expected) or (Expected<0) then
      Exit(Fail(400,'Match.Error','Expected a nonnegative revision'));
  BoardId:=Args.Strings[0]; Id:=Args.Strings[1]; Changes:=Args.Objects[2];
  Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
  try Guard:=Policy.ScopeBoardExpression(True); finally Policy.Free; end;
  if Length(Db.Query('SELECT 1 WHERE '+Guard))<>1 then Exit(Fail(403,'not-authorized','Access denied'));

  for Field in ['scrumImportPending','scrumHistoryPending'] do
  begin
    Tbl:=ScrumRecordTable(Db,Field,'',Col);
    if Tbl='' then Continue;
    Condition:='NOT EXISTS(SELECT 1 FROM '+Tbl+' WHERE json_extract('+Col+',''$._id'')='+QuotedStr(BoardId)+')';
    Guard:=Guard+' AND '+Condition;
    if Length(Db.Query('SELECT 1 WHERE '+Condition))<>1 then Exit(Fail(409,'scrum-pending','Finish the pending Scrum operation before editing'));
  end;
  Tbl:=ScrumRecordTable(Db,'scrumSprints','_wl_scrum_sprints',Col);
  if Tbl<>'' then
  begin
    Condition:='NOT EXISTS(SELECT 1 FROM '+Tbl+' WHERE json_extract('+Col+',''$.boardId'')='+QuotedStr(BoardId)+
      ' AND (json_type('+Col+',''$.scrumImportPending'')=''true'' OR json_type('+Col+',''$.rolloverPending'')=''true'''+
      ' OR json_array_length('+Col+',''$.rolloverPending'')>0))';
    Guard:=Guard+' AND '+Condition;
    if Length(Db.Query('SELECT 1 WHERE '+Condition))<>1 then Exit(Fail(409,'scrum-pending','Finish the pending Scrum operation before editing'));
  end;

  Scope:='id='+QuotedStr(Id)+' AND boardId='+QuotedStr(BoardId);
  if Kind='list' then Scope:=Scope+' AND deletedAt IS NULL';
  Rows:=Db.Query('SELECT 1 FROM '+Kind+'s WHERE '+Scope);
  if Length(Rows)<>1 then Exit(Fail(404,'not-found','Scrum container not found'));
  Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+Kind+'s WHERE '+Scope+')';
  Shared:=IsShared(Db);
  Doc:=ReadScrumContainer(Db,BoardId,Kind,Id,Tbl,Col,Original);
  if (Doc=nil) and Shared then Exit(Fail(404,'not-found','Scrum container not found'));
  if Doc=nil then Doc:=TJSONObject.Create(['_id',Id,'boardId',BoardId]);
  Metadata:=nil; Before:=nil;
  try
    Revision:=Doc.Get('scrumRevision',Int64(0));
    if ((Expected>=0) and (Expected<>Revision)) or (Revision<0) or (Revision>=High(LongInt)) then
      Exit(Fail(409,'scrum-conflict','Scrum data changed'));
    V:=Doc.Find('scrum');
    if V is TJSONObject then Metadata:=TJSONObject(V.Clone) else Metadata:=TJSONObject.Create;
    if (not Shared) and (Original='') and (Kind='list') then
    begin
      Rows:=Db.Query('SELECT scrum_category FROM lists WHERE '+Scope);
      if (Length(Rows)=1) and (Rows[0][0]<>'') then Metadata.Add('category',Rows[0][0]);
    end;
    Before:=TJSONObject(Metadata.Clone);
    for I:=0 to Changes.Count-1 do
    begin
      Field:=Changes.Names[I]; V:=Changes.Items[I];
      if Kind='list' then
      begin
        if (Field<>'category') or not (V is TJSONString) then Exit(Fail(400,'invalid-scrum','Invalid list category'));
        Category:=V.AsString;
        if (Category<>'backlog') and (Category<>'todo') and (Category<>'doing') and (Category<>'done') then
          Exit(Fail(400,'invalid-scrum','Invalid list category'));
      end
      else if (Field='sprintId') or (Field='releaseId') then
      begin
        if (V.JSONType<>jtNull) and not ValidId(V) then Exit(Fail(400,'invalid-scrum','Invalid planning reference'));
      end
      else if (Field<>'purpose') or not (V is TJSONString) or (Length(UTF8Decode(V.AsString))>1000) or
        (Pos(#0,V.AsString)>0) then Exit(Fail(400,'invalid-scrum','Invalid swimlane purpose'));
      Metadata.Delete(Field); Metadata.Add(Field,V.Clone);
    end;
    if (Kind='swimlane') and (not RefExists('sprintId','scrumSprints','_wl_scrum_sprints') or
      not RefExists('releaseId','scrumReleases','_wl_scrum_releases')) then
      Exit(Fail(400,'invalid-scrum','Planning record is on another board or missing'));

    Inc(Revision);
    Sql:=ScrumContainerStorageSql(Db,BoardId,Kind,Id,Tbl,Col,Original,Doc,Metadata,Revision,Guard);
    if not Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN '+Guard+' THEN 1 ELSE json(''Scrum data changed'') END; '+Sql+'COMMIT;') then
    begin Db.Exec('ROLLBACK;'); Exit(Fail(409,'scrum-conflict','Scrum data changed')); end;
    RecordScrumMetadataHistory(Db,UserId,BoardId,Kind,Id,Before,Metadata);
    Response:=TJSONObject.Create(['result',TJSONObject.Create(['_id',Id,'scrum',Metadata.Clone,'scrumRevision',Revision])]);
    try Answer:=Response.AsJSON; finally Response.Free; end;
    Result:=200;
  finally Before.Free; Metadata.Free; Doc.Free; end;
end;

function ScrumBoardData(Db:TWLDb; const UserId,BoardId:string; out Reply:TJSONObject):Integer;
const
  PlanningDates: array[0..8] of string = ('createdAt','updatedAt','plannedStart','plannedEnd','startedAt','completedAt','cancelledAt','releasedAt','startsAt');
  PartialSnapshotFields: array[0..4] of string = ('partial','totalEstimate','missingEstimates','rowCount','chunks');
  HistoryJobFields: array[0..4] of string = ('direction','done','total','state','error');
  ContainerKinds: array[0..1] of string = ('list','swimlane');
  InternalSprintFields: array[0..3] of string = ('report','reportTotals','rolloverLease','$storage');
  ReportSettings: array[0..3] of string = ('unit','estimateSource','estimateCustomFieldId','completionPolicy');
var Partial,Admin,Writable,Pending,Journal,Shared:Boolean; Rows:TWLRows; Row:TWLRow;
  Board,Settings,Doc,Sprint,Header,Report:TJSONObject; V,Days:TJSONData;
  Cards,Sprints,Events,Started,Finished,FollowUps,Containers:TJSONArray; Visible:TStringList;
  FieldVisibility,CardScope,CardWrite,TableName,ColumnName,ChunkTable,Key,Id,Kind,Raw:string;
  I,J,K:Integer; Totals:TScrumReportTotals; Policy:TFieldPolicy;

  function QueryDocs(const Sql:string):TJSONArray;
  var R:TWLRow;
  begin
    Result:=TJSONArray.Create;
    try
      for R in Db.Query(Sql) do Result.Add(ExactObject(R[0]));
    except Result.Free; raise; end;
  end;

  function ReadPlanning(const Collection,NativeName:string; RawRows:Boolean=False):TJSONArray;
  var Tbl,Col:string; R:TWLRow; Item:TJSONObject; Field:string; Date:TJSONData;
  begin
    Result:=TJSONArray.Create;
    try
      Tbl:=ScrumRecordTable(Db,Collection,NativeName,Col);
      if Tbl='' then Exit;
      for R in Db.Query('SELECT json('+Col+') FROM '+Tbl+' WHERE json_extract('+Col+
        ',''$.boardId'')='+QuotedStr(BoardId)+' ORDER BY json_extract('+Col+',''$._id'')') do
      begin
        if Shared then Item:=ExactObject(PlainDocument(R[0])) else Item:=ExactObject(R[0]);
        Result.Add(Item);
        if RawRows then Item.Add('$storage',R[0]);
        Item.Delete('incarnation');
        for Field in PlanningDates do
        begin
          Date:=Item.Find(Field);
          if Date is TJSONNumber then
          begin
            Date:=JsonDate(Date.AsInt64);
            Item.Delete(Field); Item.Add(Field,Date);
          end;
        end;
      end;
    except Result.Free; raise; end;
  end;

  function CanReadEstimate(Snapshot:TJSONObject):Boolean;
  var Field:string;
  begin
    if Snapshot.Get('estimateSource','')<>'customField' then Exit(True);
    Field:=Snapshot.Get('estimateCustomFieldId','');
    Result:=(Field<>'') and (Length(Db.Query('SELECT 1 FROM custom_fields f JOIN custom_field_boards b '+
      'ON b.customFieldId=f.id WHERE b.boardId='+QuotedStr(BoardId)+' AND f.id='+QuotedStr(Field)+FieldVisibility))=1);
  end;

  function ReadSnapshot(Sprint:TJSONObject; const Key,Kind:string):TJSONArray;
  var Snap:TJSONObject; Data,Estimate:TJSONData; Field:string; I,Unknown,Count:Integer; Sum:Double;
  begin
    Result:=nil;
    Data:=Sprint.Find(Key);
    if not (Data is TJSONObject) then Exit;
    Snap:=TJSONObject(Data);
    if not CanReadEstimate(Snap) then begin Sprint.Delete(Key); Exit; end;
    Result:=ReadScrumSnapshotCards(Db,Snap,BoardId,Sprint.Get('_id',''),Kind,ChunkTable,
      'json_extract('+QuotedStr(Sprint.Get('$storage',''))+','+QuotedStr('$.'+Key+'.at')+')');
    try
      if Partial then
      begin
        Unknown:=0; Count:=0; Sum:=0;
        for I:=Result.Count-1 downto 0 do
          if Visible.IndexOf(Result.Objects[I].Get('cardId',''))<0 then Result.Delete(I)
          else
          begin
            Inc(Count);
            Estimate:=Result.Objects[I].Find('estimate');
            if (Estimate is TJSONNumber) and (Estimate.AsFloat>=0) then Sum:=Sum+Estimate.AsFloat
            else Inc(Unknown);
          end;
        for Field in PartialSnapshotFields do Snap.Delete(Field);
        Snap.Add('partial',True); Snap.Add('totalEstimate',Sum); Snap.Add('missingEstimates',Unknown);
        Snap.Add('rowCount',Count);
      end
      else if Snap.Find('rowCount')=nil then Snap.Add('rowCount',Result.Count);
      Snap.Delete('cards');
      Data:=Snap.Find('at');
      if Data is TJSONNumber then
      begin
        Data:=JsonDate(Data.AsInt64);
        Snap.Delete('at'); Snap.Add('at',Data);
      end;
    except Result.Free; raise; end;
  end;

begin
  Reply:=nil;
  if (BoardId='') or (Pos(#0,BoardId)>0) or (Length(UTF8Decode(BoardId))>200) then Exit(400);
  if not Db.BeginRead then Exit(409);
  Board:=nil; Visible:=nil;
  try
    try
      Partial:=AssignedOnlyMember(Db,UserId,BoardId);
      if not Partial and not BoardCanRead(Db,UserId,BoardId) then Exit(403);
      Rows:=Db.Query('SELECT settings_json FROM boards WHERE id='+QuotedStr(BoardId)+' AND archived=0');
      if Length(Rows)<>1 then Exit(404);
      Board:=ExactObject(Rows[0][0]);
      Shared:=IsShared(Db);
      Admin:=BoardCanAdmin(Db,UserId,BoardId);
      Writable:=BoardCanWrite(Db,UserId,BoardId);
      FieldVisibility:=IfThen(Admin,'',' AND COALESCE(f.adminOnly,1)=0');
      Reply:=TJSONObject.Create(['boardId',BoardId,'partial',Partial,'settingsRevision',Board.Get('scrumRevision',0)]);
      Settings:=ExactObject(ScrumSettingsDefaults); Reply.Add('settings',Settings);
      V:=Board.Find('scrum');
      if V is TJSONObject then
        for I:=0 to V.Count-1 do
        begin
          Key:=TJSONObject(V).Names[I];
          Settings.Delete(Key); Settings.Add(Key,V.Items[I].Clone);
        end;
      if Admin and (Board.Find('scrumImportLosses') is TJSONArray) then
        Reply.Add('importLosses',Board.Find('scrumImportLosses').Clone)
      else Reply.Add('importLosses',TJSONArray.Create);

      Sprints:=ReadPlanning('scrumSprints','_wl_scrum_sprints',True); Reply.Add('sprints',Sprints);
      Reply.Add('releases',ReadPlanning('scrumReleases','_wl_scrum_releases'));
      Events:=ReadPlanning('scrumEvents','_wl_scrum_events'); Reply.Add('events',Events);
      TableName:=ScrumRecordTable(Db,'scrumImportPending','',ColumnName);
      Journal:=(TableName<>'') and (Length(Db.Query('SELECT 1 FROM '+TableName+
        ' WHERE json_extract('+ColumnName+',''$._id'')='+QuotedStr(BoardId)))>0);
      Pending:=Journal;
      for I:=0 to Sprints.Count-1 do Pending:=Pending or Sprints.Objects[I].Get('scrumImportPending',False);
      Reply.Add('importPending',Pending); Reply.Add('canAdmin',Admin and not Pending);
      Reply.Add('canRecoverImport',Admin and Journal); Reply.Add('canWrite',Writable and not Pending);
      TableName:=ScrumRecordTable(Db,'scrumBatchJobs','',ColumnName);
      Rows:=nil;
      if TableName<>'' then Rows:=Db.Query('SELECT json('+ColumnName+') FROM '+TableName+
        ' WHERE json_extract('+ColumnName+',''$._id'')='+QuotedStr(BoardId));
      if Length(Rows)=1 then
      begin
        Doc:=ExactObject(PlainDocument(Rows[0][0]));
        try
          Header:=TJSONObject.Create; Reply.Add('historyJob',Header);
          for Key in HistoryJobFields do
          begin
            V:=Doc.Find(Key);
            if V<>nil then Header.Add(Key,V.Clone);
          end;
        finally Doc.Free; end;
      end
      else Reply.Add('historyJob',TJSONNull.Create);

      CardScope:='c.boardId='+QuotedStr(BoardId)+' AND c.deletedAt IS NULL';
      if Partial then CardScope:=CardScope+' AND EXISTS(SELECT 1 FROM card_assignees a WHERE a.cardId=c.id AND a.userId='+QuotedStr(UserId)+')';
      Cards:=QueryDocs('SELECT json_object(''_id'',c.id,''title'',c.title,''boardId'',c.boardId,''listId'',c.listId,'+
        '''swimlaneId'',c.swimlaneId,''linkedId'',c.linkedId,''parentId'',c.parentId,''type'',c.type,''sort'',c.sort,'+
        '''archived'',json(CASE WHEN c.archived=1 THEN ''true'' ELSE ''false'' END),'+
        '''dueComplete'',json(CASE WHEN c.dueComplete=1 THEN ''true'' ELSE ''false'' END),'+
        '''scrum'',json(COALESCE(json_extract(c.extra_json,''$.scrum''),''{}'')),''scrumRevision'',COALESCE(json_extract(c.extra_json,''$.scrumRevision''),0),'+
        '''poker'',json_object(''estimation'',json_extract(c.extra_json,''$.poker.estimation'')),'+
        '''members'',json((SELECT json_group_array(userId) FROM card_members WHERE cardId=c.id)),'+
        '''assignees'',json((SELECT json_group_array(userId) FROM card_assignees WHERE cardId=c.id)),'+
        '''customFields'',json((SELECT json_group_array(json_object(''_id'',f.id,''value'',v.value)) '+
        'FROM card_custom_field_values v JOIN custom_fields f ON f.id=v.customFieldId JOIN custom_field_boards b '+
        'ON b.customFieldId=f.id AND b.boardId=c.boardId WHERE v.cardId=c.id'+FieldVisibility+'))) FROM cards c WHERE '+CardScope+' ORDER BY c.sort,c.id');
      Reply.Add('cards',Cards);
      Visible:=TStringList.Create; Visible.CaseSensitive:=True; Visible.Sorted:=True; Visible.Duplicates:=dupIgnore;
      for I:=0 to Cards.Count-1 do
      begin
        Doc:=Cards.Objects[I]; Id:=Doc.Get('_id',''); Visible.Add(Id);
        CardWrite:='';
        if not Pending then
        begin
          Policy:=TFieldPolicy.Create(Db,UserId,BoardId,Id);
          try CardWrite:=Policy.ScopeBoardExpression(True); finally Policy.Free; end;
        end;
        Doc.Add('canWrite',(CardWrite<>'') and (Length(Db.Query('SELECT 1 WHERE '+CardWrite))=1));
      end;
      Reply.Add('lists',QueryDocs('SELECT json_object(''_id'',id,''title'',title,''sort'',sort,'+
        '''archived'',json(CASE WHEN archived=1 THEN ''true'' ELSE ''false'' END),''scrum'',json_object(''category'',scrum_category))'+
        ' FROM lists WHERE boardId='+QuotedStr(BoardId)+' AND deletedAt IS NULL ORDER BY sort,id'));
      Reply.Add('swimlanes',QueryDocs('SELECT json_object(''_id'',id,''title'',title,''sort'',sort,'+
        '''archived'',json(CASE WHEN archived=1 THEN ''true'' ELSE ''false'' END)) FROM swimlanes WHERE boardId='+
        QuotedStr(BoardId)+' ORDER BY sort,id'));
      for Kind in ContainerKinds do
      begin
        Containers:=Reply.Arrays[Kind+'s'];
        for I:=0 to Containers.Count-1 do
        begin
          Doc:=Containers.Objects[I];
          Header:=ReadScrumContainer(Db,BoardId,Kind,Doc.Get('_id',''),TableName,ColumnName,Raw);
          if Header=nil then Continue;
          try
            V:=Header.Find('scrum');
            if V is TJSONObject then begin Doc.Delete('scrum'); Doc.Add('scrum',V.Clone); end;
            Doc.Add('scrumRevision',Header.Get('scrumRevision',0));
          finally Header.Free; end;
        end;
      end;
      Reply.Add('customFields',QueryDocs('SELECT json_object(''_id'',f.id,''name'',f.name,''type'',f.type) '+
        'FROM custom_fields f JOIN custom_field_boards b ON b.customFieldId=f.id WHERE b.boardId='+QuotedStr(BoardId)+
        ' AND f.type=''number'''+FieldVisibility+' ORDER BY f.id'));

      for I:=0 to Events.Count-1 do
      begin
        Doc:=Events.Objects[I]; V:=Doc.Find('followUpCardIds'); FollowUps:=TJSONArray.Create;
        if V is TJSONArray then
          for J:=0 to V.Count-1 do
            if (V.Items[J] is TJSONString) and (Visible.IndexOf(V.Items[J].AsString)>=0) then FollowUps.Add(V.Items[J].Clone);
        Doc.Delete('followUpCardIds'); Doc.Add('followUpCardIds',FollowUps);
      end;
      ChunkTable:=ScrumRecordTable(Db,'scrumSnapshotRows','',ColumnName);
      for I:=0 to Sprints.Count-1 do
      begin
        Sprint:=Sprints.Objects[I]; Started:=nil; Finished:=nil;
        try
          Started:=ReadSnapshot(Sprint,'startSnapshot','start');
          Finished:=ReadSnapshot(Sprint,'closeSnapshot','close');
          V:=Sprint.Find('rolloverPending');
          K:=0;
          if V is TJSONArray then
            for J:=0 to V.Count-1 do
              if not Partial or ((V.Items[J] is TJSONObject) and
                (Visible.IndexOf(TJSONObject(V.Items[J]).Get('cardId',''))>=0)) then Inc(K);
          if (V is TJSONBoolean) and V.AsBoolean and not Partial then K:=1;
          Sprint.Delete('rolloverPending'); Sprint.Add('rolloverPending',K>0);
          for Key in InternalSprintFields do Sprint.Delete(Key);
          if Partial then begin Sprint.Delete('rolloverTotal'); Sprint.Delete('rolloverDone'); end;
          if (Started=nil) and (Finished=nil) then begin Sprint.Add('report',TJSONNull.Create); Continue; end;
          Report:=TJSONObject.Create(['sprintId',Sprint.Get('_id',''),'name',Sprint.Get('name',''),
            'state',Sprint.Get('state',''),'hasStart',Started<>nil,'hasClose',Finished<>nil,'partial',Partial]);
          Sprint.Add('report',Report);
          Header:=nil;
          if Started<>nil then Header:=Sprint.Objects['startSnapshot'];
          if Finished<>nil then Header:=Sprint.Objects['closeSnapshot'];
          for Key in ReportSettings do
          begin
            V:=Header.Find(Key);
            if V<>nil then Report.Add(Key,V.Clone) else Report.Add(Key,'');
          end;
          Days:=ScrumWorkingDayCount(Sprint,Header);
          if Days=nil then Days:=TJSONNull.Create;
          Report.Add('plannedWorkingDays',Days);
          if Started=nil then Started:=TJSONArray.Create;
          if Finished=nil then Finished:=TJSONArray.Create;
          ScrumSnapshotTotals(Started,Finished,nil,Totals);
          for J:=0 to High(Totals) do Report.Add(ScrumReportGroups[J],TJSONObject.Create([
            'count',Totals[J].Count,'estimate',Totals[J].Estimate,'unknown',Totals[J].Unknown]));
        finally Finished.Free; Started.Free; end;
      end;
      Result:=200;
    except FreeAndNil(Reply); Result:=409; end;
  finally
    Visible.Free; Board.Free;
    if not Db.EndRead then begin FreeAndNil(Reply); Result:=409; end;
  end;
end;

function ConfigureScrum(Db:TWLDb; const UserId:string; Args:TJSONArray; out Answer:string; BoardFlags:TJSONObject = nil):Integer;
const
  VisibilityKeys='|cardSprint|cardPastSprints|cardRelease|cardIssueType|cardAcceptanceCriteria|cardBacklogRank|'+
    'minicardSprint|minicardPastSprints|minicardRelease|minicardIssueType|minicardAcceptanceCriteria|minicardBacklogRank|'+
    'listCategory|swimlaneSprint|swimlaneRelease|swimlanePurpose|';
var BoardId, Key, Scope, Guard, Constraint, Text, Original, TableName, ColumnName, Collection:string;
  Rows:TWLRows; Stored, Settings, Changes, Visibility, Before, Reply:TJSONObject;
  Value, Entry:TJSONData; Items:TJSONArray; Policy:TFieldPolicy;
  Revision, Expected, Day:Int64; I,J:Integer; Shared, PlanChanged:Boolean;

  function Fail(Status:Integer; const Error,Reason:string):Integer;
  var Payload:TJSONObject;
  begin
    Payload:=TJSONObject.Create(['error',Error,'reason',Reason]);
    try Answer:=Payload.AsJSON; finally Payload.Free; end;
    Result:=Status;
  end;

  function Invalid(const Reason:string):Integer;
  begin Result:=Fail(400,'invalid-scrum',Reason); end;

  function ValidId(Value:TJSONData):Boolean;
  begin
    Result:=(Value is TJSONString) and (Value.AsString<>'') and
      (Length(UTF8Decode(Value.AsString))<=200) and (Pos(#0,Value.AsString)=0);
  end;

  procedure ReplaceField(Doc:TJSONObject; const Name:string; Value:TJSONData);
  begin Doc.Delete(Name); Doc.Add(Name,Value.Clone); end;

  procedure Merge(Doc, Patch:TJSONObject);
  var K:Integer;
  begin
    for K:=0 to Patch.Count-1 do ReplaceField(Doc,Patch.Names[K],Patch.Items[K]);
  end;

  function Contains(Items:TJSONArray; Value:TJSONData):Boolean;
  var K:Integer;
  begin
    for K:=0 to Items.Count-1 do
      if Items.Items[K].AsString=Value.AsString then Exit(True);
    Result:=False;
  end;

  function TableFor(const Name:string):string;
  var Tables:TWLRows;
  begin
    Result:='';
    if not Shared then
    begin
      if (Name='scrumSprints') and (Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name=''_wl_scrum_sprints'''))=1) then
        Result:='_wl_scrum_sprints';
      Exit;
    end;
    Tables:=Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name='+QuotedStr(Name));
    if Length(Tables)=1 then Result:='"'+StringReplace(Tables[0][0],'"','""',[rfReplaceAll])+'"';
  end;

  procedure Require(const Condition:string);
  begin Guard:=Guard+' AND ('+Condition+')'; end;

  function MemberCondition(const Id:string):string;
  begin
    Result:='EXISTS(SELECT 1 FROM board_members WHERE boardId='+QuotedStr(BoardId)+
      ' AND userId='+QuotedStr(Id)+' AND isActive=1)';
  end;

begin
  if (Args.Count<2) or (Args.Count>3) or not ValidId(Args.Items[0]) or not (Args.Items[1] is TJSONObject) then
    Exit(Fail(400,'Match.Error','Expected board ID and settings'));
  Expected:=-1;
  if (Args.Count=3) and (Args.Items[2].JSONType<>jtNull) then
    if not (Args.Items[2] is TJSONNumber) or not TryStrToInt64(Args.Items[2].AsJSON,Expected) or (Expected<0) then
      Exit(Fail(400,'Match.Error','Expected a nonnegative revision'));
  BoardId:=Args.Strings[0];
  Changes:=Args.Objects[1];
  Scope:='id='+QuotedStr(BoardId)+' AND COALESCE(archived,0)=0';
  Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
  try Guard:=Policy.ScopeAdminExpression(False); finally Policy.Free; end;
  Rows:=Db.Query('SELECT settings_json FROM boards WHERE '+Scope+' AND '+Guard);
  if Length(Rows)<>1 then Exit(Fail(403,'not-authorized','Board administration required'));
  Original:=Rows[0][0];
  Stored:=nil; Settings:=nil; Before:=nil;
  try
    Stored:=ExactObject(Original);
    Revision:=0;
    Value:=Stored.Find('scrumRevision');
    if Value is TJSONNumber then
      if not TryStrToInt64(Value.AsJSON,Revision) or (Revision<0) or (Revision>=High(LongInt)) then
        Exit(Invalid('Invalid stored Scrum revision'));
    if (Expected>=0) and (Expected<>Revision) then Exit(Fail(409,'scrum-conflict','Scrum settings changed'));
    Settings:=ExactObject(ScrumSettingsDefaults);
    Value:=Stored.Find('scrum');
    if Value is TJSONObject then Merge(Settings,TJSONObject(Value));
    if not (Settings.Find('visibility') is TJSONObject) then
    begin Settings.Delete('visibility'); Settings.Add('visibility',TJSONObject.Create); end;
    Before:=TJSONObject(Settings.Clone);
    Visibility:=Settings.Objects['visibility'];

    for I:=0 to Changes.Count-1 do
    begin
      Key:=Changes.Names[I]; Value:=Changes.Items[I];
      case Key of
        'visibility':
          begin
            if not (Value is TJSONObject) then Exit(Invalid('Invalid visibility settings'));
            for J:=0 to Value.Count-1 do
            begin
              Text:=TJSONObject(Value).Names[J];
              if (Pos('|',Text)>0) or (Pos('|'+Text+'|',VisibilityKeys)=0) or
                not (Value.Items[J] is TJSONBoolean) then Exit(Invalid('Invalid visibility flag'));
              ReplaceField(Visibility,Text,Value.Items[J]);
            end;
            Continue;
          end;
        'enabled': if not (Value is TJSONBoolean) then Exit(Invalid('Invalid enabled flag'));
        'productGoal','definitionOfDone','definitionOfReady','estimateUnit':
          begin
            if not (Value is TJSONString) or (Pos(#0,Value.AsString)>0) or
              (Length(UTF8Decode(Value.AsString))>10000) then Exit(Invalid('Invalid text'));
            if Key='estimateUnit' then
            begin
              Text:=Trim(Value.AsString);
              if (Text='') or (Length(UTF8Decode(Text))>80) then Exit(Invalid('Invalid estimate unit'));
              Settings.Delete(Key); Settings.Add(Key,Text);
              Continue;
            end;
          end;
        'estimateSource':
          if not (Value is TJSONString) or ((Value.AsString<>'poker') and (Value.AsString<>'customField')) then
            Exit(Invalid('Invalid estimate source'));
        'completionPolicy':
          if not (Value is TJSONString) or ((Value.AsString<>'dueComplete') and (Value.AsString<>'doneLists')) then
            Exit(Invalid('Invalid completion policy'));
        'estimateCustomFieldId','productOwnerId','scrumMasterId':
          if (Value.JSONType<>jtNull) and not ValidId(Value) then Exit(Invalid('Invalid ID'));
        'workingDays','developerIds':
          begin
            if not (Value is TJSONArray) then Exit(Invalid('Expected an array'));
            if ((Key='workingDays') and ((Value.Count=0) or (Value.Count>7))) or (Value.Count>1000) then
              Exit(Invalid('Invalid array length'));
            Items:=TJSONArray.Create;
            Settings.Delete(Key); Settings.Add(Key,Items);
            for J:=0 to Value.Count-1 do
            begin
              Entry:=Value.Items[J];
              if Key='workingDays' then
              begin
                if not (Entry is TJSONNumber) or not TryStrToInt64(Entry.AsJSON,Day) or (Day<1) or (Day>7) then
                  Exit(Invalid('Invalid working day'));
                if not Contains(Items,Entry) then Items.Add(Day);
              end
              else
              begin
                if not ValidId(Entry) then Exit(Invalid('Invalid developer ID'));
                if not Contains(Items,Entry) then Items.Add(Entry.AsString);
              end;
            end;
            Continue;
          end;
        else Exit(Invalid('Unknown Scrum setting'));
      end;
      ReplaceField(Settings,Key,Value);
    end;

    if Settings.Get('estimateSource','')='customField' then
    begin
      Text:=Settings.Get('estimateCustomFieldId','');
      Constraint:='EXISTS(SELECT 1 FROM custom_fields f JOIN custom_field_boards b ON b.customFieldId=f.id '+
        'WHERE b.boardId='+QuotedStr(BoardId)+' AND f.type=''number'' AND f.id='+QuotedStr(Text)+')';
      if (Text='') or (Length(Db.Query('SELECT 1 WHERE '+Constraint))<>1) then Exit(Invalid('Select a numeric field on this board'));
      Require(Constraint);
    end;
    for Key in ['productOwnerId','scrumMasterId'] do
    begin
      Value:=Settings.Find(Key);
      if ValidId(Value) then Require(MemberCondition(Value.AsString));
    end;
    Value:=Settings.Find('developerIds');
    if Value is TJSONArray then
      for I:=0 to Value.Count-1 do
        if ValidId(Value.Items[I]) then Require(MemberCondition(Value.Items[I].AsString));
    if Length(Db.Query('SELECT 1 WHERE '+Guard))<>1 then Exit(Invalid('Scrum accountabilities must reference active board members'));

    Shared:=IsShared(Db);
    for Collection in ['scrumImportPending','scrumHistoryPending'] do
    begin
      TableName:=TableFor(Collection);
      if TableName<>'' then
      begin
        Constraint:='NOT EXISTS(SELECT 1 FROM '+TableName+' WHERE json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(BoardId)+')';
        if Length(Db.Query('SELECT 1 WHERE '+Constraint))<>1 then
        begin
          if Collection='scrumHistoryPending' then
            Exit(Fail(409,'scrum-history-pending','A Scrum History operation is pending'));
          Exit(Fail(409,'scrum-import-pending','The Scrum import is incomplete.'));
        end;
        Require(Constraint);
      end;
    end;
    PlanChanged:=False;
    for Key in ['estimateSource','estimateCustomFieldId','estimateUnit','completionPolicy'] do
      if Before.Find(Key).AsJSON<>Settings.Find(Key).AsJSON then PlanChanged:=True;
    TableName:=TableFor('scrumSprints');
    if PlanChanged and (TableName<>'') then
    begin
      if Shared then ColumnName:='_ferretdb_sjson' else ColumnName:='document';
      Constraint:='NOT EXISTS(SELECT 1 FROM '+TableName+' WHERE json_extract('+ColumnName+',''$.boardId'')='+
        QuotedStr(BoardId)+' AND json_extract('+ColumnName+',''$.state'')=''active'')';
      if Length(Db.Query('SELECT 1 WHERE '+Constraint))<>1 then
        Exit(Invalid('Cannot change estimate units or completion policy during an active sprint'));
      Require(Constraint);
    end;

    Inc(Revision);
    if BoardFlags <> nil then Merge(Stored, BoardFlags);
    ReplaceField(Stored, 'scrum', Settings);
    Stored.Delete('scrumRevision');
    Stored.Add('scrumRevision', Revision);
    Scope:=Scope+' AND settings_json='+QuotedStr(Original)+' AND '+Guard;
    if not Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN EXISTS(SELECT 1 FROM boards WHERE '+Scope+
      ') THEN 1 ELSE json(''Scrum settings changed'') END; UPDATE boards SET settings_json='+
      QuotedStr(Stored.AsJSON)+' WHERE '+Scope+
      '; COMMIT;') then
    begin Db.Exec('ROLLBACK;'); Exit(Fail(409,'scrum-conflict','Scrum settings changed')); end;
    RecordScrumMetadataHistory(Db,UserId,BoardId,'board',BoardId,Before,Settings);
    Reply:=TJSONObject.Create(['settings',Settings.Clone,'settingsRevision',Revision]);
    try Answer:='{"result":'+Reply.AsJSON+'}'; finally Reply.Free; end;
    Result:=200;
  finally Before.Free; Settings.Free; Stored.Free; end;
end;

function DropdownPickerSql(Db: TWLDb; const FieldId: string; Edit: TJSONData;
  out BeforeGuard, Mutation, AfterGuard: string): Boolean;
var Previous, Items, Added: TJSONArray; Settings: TJSONObject; Row: TJSONData;
  Existing: TWLRows; Used: TStringList; i, j: Integer; Id, Name, Scope, Bindings: string; Guid: TGUID;

  function OptionGuard(const OptionId, OptionName: string): string;
  begin
    Result := ' AND EXISTS(SELECT 1' + Scope + ' AND id=' + QuotedStr(OptionId) +
      ' AND name=' + QuotedStr(OptionName) + ')';
  end;

begin
  Result := False;
  BeforeGuard := ''; Mutation := ''; AfterGuard := '';
  if not (Edit is TJSONObject) then Exit;
  Row := TJSONObject(Edit).Find('previous');
  if not (Row is TJSONArray) then Exit;
  Previous := TJSONArray(Row);
  Row := TJSONObject(Edit).Find('items');
  if not (Row is TJSONArray) then Exit;
  Items := TJSONArray(Row);
  if Items.Count > 500 then Exit;
  Scope := ' FROM custom_field_dropdown_items WHERE customFieldId=' + QuotedStr(FieldId);
  Existing := Db.Query('SELECT id,name' + Scope + ' ORDER BY sort,id;');
  if Previous.Count <> Length(Existing) then Exit;
  BeforeGuard := ' AND (SELECT count(*)' + Scope + ')=' + IntToStr(Previous.Count);
  AfterGuard := '(SELECT count(*)' + Scope + ')=' + IntToStr(Items.Count);
  for i := 0 to High(Existing) do
  begin
    Row := Previous.Items[i];
    if not (Row is TJSONObject) or (TJSONObject(Row).Get('id', '') <> Existing[i][0]) or
      (TJSONObject(Row).Get('name', '') <> Existing[i][1]) then Exit;
    BeforeGuard := BeforeGuard + OptionGuard(Existing[i][0], Existing[i][1]);
  end;
  Settings := TJSONObject.Create;
  Used := TStringList.Create;
  try
    Used.CaseSensitive := True;
    Added := TJSONArray.Create;
    Settings.Add('dropdownItems', Added);
    for i := 0 to Items.Count - 1 do
    begin
      Row := Items.Items[i];
      if not (Row is TJSONObject) or not (TJSONObject(Row).Find('id') is TJSONString) or
        not (TJSONObject(Row).Find('name') is TJSONString) then Exit;
      Id := TJSONObject(Row).Get('id', '');
      Name := Trim(TJSONObject(Row).Get('name', ''));
      if (Name = '') or (Length(Name) > 1000) or (Pos(#0, Name) <> 0) then Exit;
      if Id = '' then
      begin
        if CreateGUID(Guid) <> 0 then Exit;
        Id := Copy(GuidToString(Guid), 2, 36);
        Added.Add(TJSONObject.Create(['_id', Id, 'name', Name]));
      end
      else
      begin
        j := 0;
        while (j < Length(Existing)) and (Existing[j][0] <> Id) do Inc(j);
        if (j = Length(Existing)) or (Used.IndexOf(Id) >= 0) then Exit;
        if Existing[j][1] <> Name then Mutation := Mutation + DropdownRenameScript(Db, FieldId, Id, Name);
      end;
      Used.Add(Id);
      AfterGuard := AfterGuard + OptionGuard(Id, Name);
    end;
    for i := 0 to High(Existing) do
      if Used.IndexOf(Existing[i][0]) < 0 then
        Mutation := Mutation + 'DELETE' + Scope + ' AND id=' + QuotedStr(Existing[i][0]) + '; ';
    if Added.Count > 0 then
    begin
      Mutation := Mutation + DropdownScript(Db, FieldId, Settings, Bindings, Length(Existing) > 0);
      Mutation := Bindings + Mutation;
    end;
    Result := True;
  finally Used.Free; Settings.Free; end;
end;

function CardSettingsMethod(const T: TWLTenant; const UserId, Name: string; Args: TJSONArray; out Error: string): Integer;
var Selector, Modifier, Clean, SetPart: TJSONObject; BoardId, Sql, Profile, Path, Id, Cols, Deposit, Field, KindsSql, Kind, TypeGuard, DropdownBefore, DropdownMutation, DropdownAfter: string; Fields: TStringArray; i, KindIndex: Integer; V, KindItem: TJSONData;
  R: TWLRows; Refused: Boolean;
  ScrumArgs: TJSONArray; BoardFlags, ScrumChanges, ScrumFlags: TJSONObject;
begin
  Error := 'Match failed';
  Result := 400;
  if Name = 'setCustomFieldOrder' then Exit(SetCustomFieldOrder(T.Db, UserId, Args, Error));
  if Name = '/boards/update' then
  begin
    if (Args.Count <> 2) or not (Args.Items[0] is TJSONObject) or not (Args.Items[1] is TJSONObject) then Exit;
    Selector := TJSONObject(Args.Items[0]); Modifier := TJSONObject(Args.Items[1]);
    BoardId := Selector.Get('_id', '');
    if (Selector.Count <> 1) or (BoardId = '') or (Modifier.Count <> 1) or not (Modifier.Find('$set') is TJSONObject) then Exit;
    SetPart := TJSONObject(Modifier.Find('$set'));
    if (SetPart.Count = 1) and (SetPart.Find('sameWidthForAllListsValue') <> nil) then
    begin
      V := SetPart.Items[0];
      if not BoardCanWrite(T.Db, UserId, BoardId) or BoardSettingFlag(T.Db, BoardId, 'listWidthResizeLocked', False) or
        not BoardSettingFlag(T.Db, BoardId, 'sameWidthForAllLists', False) or (V.JSONType <> jtNumber) or
        (V.AsFloat < 200) or (V.AsFloat > 1000) then
      begin Error := 'Access denied'; Exit(403); end;
      if not T.Db.Exec('UPDATE boards SET settings_json=json_set(settings_json,''$.sameWidthForAllListsValue'',' +
        V.AsJSON + ') WHERE id=' + QuotedStr(BoardId) + ';') then
      begin Error := 'Could not save'; Exit(500); end;
      Exit(200);
    end;
    if not BoardOwnAdmin(T.Db, UserId, BoardId) then
    begin
      if Length(T.Db.Query('SELECT 1 FROM boards WHERE id=' + QuotedStr(BoardId) + ';')) = 1 then
        try
          RecordSecurityEvent(T.Db, UserId, 'AuthBleed', 'method:/boards/update', 'authz', 'high', 'CWE-862', 'blocked',
            'Board settings change refused: not an admin of the board');
        except
          // logging must never break the guard
        end;
      Error := 'Access denied'; Exit(403);
    end;
    if not CardSettingsBoardWrite(TJSONObject(Modifier.Find('$set')), Clean) then
    begin Clean.Free; Error := 'Access denied'; Exit(403); end;
    try
      // Subtasks Settings' deposit: a board the caller may write, a landing
      // list on the subtasks board (SubtaskDepositBleed). A new board resets
      // the list and swimlane: they were the old board's.
      if Clean.Find('subtasksDefaultBoardId') <> nil then
      begin
        if Clean.Find('subtasksDefaultListId') = nil then Clean.Add('subtasksDefaultListId', TJSONNull.Create);
        if Clean.Find('subtasksDefaultSwimlaneId') = nil then Clean.Add('subtasksDefaultSwimlaneId', TJSONNull.Create);
        if Clean.Find('subtasksDefaultBoardId').JSONType = jtString then Deposit := Clean.Strings['subtasksDefaultBoardId'] else Deposit := '';
      end
      else
      begin
        R := T.Db.Query('SELECT COALESCE(subtasksDefaultBoardId,'''') FROM boards WHERE id=' + QuotedStr(BoardId) + ';');
        if Length(R) = 1 then Deposit := R[0][0] else Deposit := '';
      end;
      if Deposit = 'null' then Deposit := '';
      Refused := (Clean.Find('subtasksDefaultBoardId') <> nil) and (Deposit <> '') and (Deposit <> BoardId) and
        not BoardCanWrite(T.Db, UserId, Deposit);
      if Deposit = '' then Deposit := BoardId;
      if not Refused and (Clean.Find('subtasksDefaultListId') <> nil) and (Clean.Find('subtasksDefaultListId').JSONType = jtString) then
        Refused := Length(T.Db.Query('SELECT 1 FROM lists WHERE id=' + QuotedStr(Clean.Strings['subtasksDefaultListId']) +
          ' AND boardId=' + QuotedStr(Deposit) + ';')) = 0;
      if not Refused and (Clean.Find('subtasksDefaultSwimlaneId') <> nil) and (Clean.Find('subtasksDefaultSwimlaneId').JSONType = jtString) then
        Refused := Length(T.Db.Query('SELECT 1 FROM swimlanes WHERE id=' + QuotedStr(Clean.Strings['subtasksDefaultSwimlaneId']) +
          ' AND boardId=' + QuotedStr(Deposit) + ';')) = 0;
      if Refused then
      begin
        try
          RecordSecurityEvent(T.Db, UserId, 'SubtaskDepositBleed', 'method:/boards/update', 'authz', 'high', 'CWE-639', 'blocked',
            'Subtasks board or landing place the caller may not use refused');
        except
          // logging must never break the guard
        end;
        Error := 'Access denied'; Exit(403);
      end;
      Sql := 'CASE WHEN json_valid(settings_json) THEN settings_json ELSE ''{}'' END';
      Cols := '';
      for i := 0 to Clean.Count - 1 do
        // presentParentTask is a column of its own; the rest are the board's
        // fields kept in settings_json.
        if Clean.Names[i] = 'presentParentTask' then Cols := Cols + ',presentParentTask=' + QuotedStr(Clean.Items[i].AsString)
        else if (Clean.Names[i] = 'subtasksDefaultBoardId') or (Clean.Names[i] = 'subtasksDefaultListId') then
        begin
          if Clean.Items[i].JSONType = jtNull then Cols := Cols + ',' + Clean.Names[i] + '=NULL'
          else Cols := Cols + ',' + Clean.Names[i] + '=' + QuotedStr(Clean.Items[i].AsString);
        end
        else Sql := 'json_set(' + Sql + ',' + QuotedStr('$.' + Clean.Names[i]) + ',json(' + QuotedStr(Clean.Items[i].AsJSON) + '))';
      if not T.Db.Exec('UPDATE boards SET settings_json=' + Sql + Cols + ',modifiedAt=' +
        QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now))) + ' WHERE id=' + QuotedStr(BoardId) + ';') then
      begin Error := 'Could not save'; Exit(500); end;
    finally
      Clean.Free;
    end;
  end
  else if Name = '/users/update' then
  begin
    // The user's own Card Settings split and labels text override.
    if (Args.Count <> 2) or not (Args.Items[0] is TJSONObject) or not (Args.Items[1] is TJSONObject) then Exit;
    Selector := TJSONObject(Args.Items[0]); Modifier := TJSONObject(Args.Items[1]);
    if (Selector.Count <> 1) or (Selector.Get('_id', '') <> UserId) then begin Error := 'Access denied'; Exit(403); end;
    if Modifier.Count <> 1 then Exit;
    Profile := 'CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END';
    SetPart := nil;
    if Modifier.Find('$set') is TJSONObject then SetPart := TJSONObject(Modifier.Find('$set'))
    else if Modifier.Find('$unset') is TJSONObject then SetPart := TJSONObject(Modifier.Find('$unset'))
    else begin Error := 'Access denied'; Exit(403); end;
    for i := 0 to SetPart.Count - 1 do
    begin
      Path := SetPart.Names[i]; V := SetPart.Items[i];
      if Modifier.Find('$unset') <> nil then
      begin
        if Path <> 'profile.cardLabelTextOverride' then begin Error := 'Access denied'; Exit(403); end;
        Profile := 'json_remove(' + Profile + ',''$.cardLabelTextOverride'')';
      end
      else if (Path = 'profile.cardSettingsSplit') and (V.JSONType = jtNumber) and (V.AsFloat >= 0) and (V.AsFloat <= 1) then
        Profile := 'json_set(' + Profile + ',''$.cardSettingsSplit'',json(' + QuotedStr(V.AsJSON) + '))'
      else if (Path = 'profile.cardLabelTextOverride') and (V.JSONType = jtBoolean) then
        Profile := 'json_set(' + Profile + ',''$.cardLabelTextOverride'',json(''' + IfThen(V.AsBoolean, 'true', 'false') + '''))'
      else
      begin Error := 'Access denied'; Exit(403); end;
    end;
    if not T.Db.Exec('UPDATE users SET profile_json=' + Profile + ' WHERE id=' + QuotedStr(UserId) + ';') then
    begin Error := 'Could not save'; Exit(500); end;
  end
  else if Name = 'setShowLabelTextOverride' then
  begin
    // [on]: shown or hidden for this user; null follows the board again.
    if Args.Count <> 1 then Exit;
    if Args.Items[0].JSONType = jtNull then Sql := 'json_remove(' + 'CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END' +
      ',''$.showLabelTextOverride'')'
    else if Args.Items[0].JSONType = jtBoolean then
      Sql := 'json_set(CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END,''$.showLabelTextOverride'',json(''' +
        IfThen(Args.Booleans[0], 'true', 'false') + '''))'
    else Exit;
    if not T.Db.Exec('UPDATE users SET profile_json=' + Sql + ' WHERE id=' + QuotedStr(UserId) + ';') then
    begin Error := 'Could not save'; Exit(500); end;
  end
  else if Name = 'setCollapsedCardSection' then
  begin
    // [id, sectionKey, collapsed]: the user's own fold (models/users.js).
    if (Args.Count <> 3) or (Args.Items[0].JSONType <> jtString) or (Args.Items[1].JSONType <> jtString) then Exit;
    if not ProfileMapKey(Args.Strings[0]) or not ProfileMapKey(Args.Strings[1]) then begin Error := 'Invalid map key'; Exit; end;
    Profile := 'CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END';
    Path := '$.collapsedCardSections."' + Args.Strings[0] + '"';
    if not T.Db.Exec('UPDATE users SET profile_json=json_set(json_set(json_set(' + Profile + ',''$.collapsedCardSections'',' +
      'json(COALESCE(json_extract(' + Profile + ',''$.collapsedCardSections''),''{}''))),' + QuotedStr(Path) + ',json(COALESCE(json_extract(' +
      Profile + ',' + QuotedStr(Path) + '),''{}''))),' + QuotedStr(Path + '."' + Args.Strings[1] + '"') + ',json(''' +
      IfThen((Args.Items[2].JSONType = jtBoolean) and Args.Booleans[2], 'true', 'false') + ''')) WHERE id=' + QuotedStr(UserId) + ';') then
    begin Error := 'Could not save'; Exit(500); end;
  end
  else if Name = 'setBoardSettingsColumn' then
  begin
    if (Args.Count <> 4) or (Args.Items[0].JSONType <> jtString) or (Args.Items[1].JSONType <> jtString) or
      (Args.Items[2].JSONType <> jtString) or (Args.Items[3].JSONType <> jtBoolean) then Exit;
    BoardId := Args.Strings[0];
    if not (BoardOwnAdmin(T.Db, UserId, BoardId) or IsSiteAdmin(T.Db, UserId)) or
      (Length(T.Db.Query('SELECT 1 FROM boards WHERE id=' + QuotedStr(BoardId) + ';')) <> 1) then
    begin Error := 'not-authorized'; Exit(403); end;
    if (Args.Strings[1] = 'card') and ((Args.Strings[2] = 'card') or (Args.Strings[2] = 'minicard')) then
    begin
      BoardFlags := TJSONObject.Create;
      ScrumArgs := TJSONArray.Create;
      try
        ScrumArgs.Add(BoardId);
        ScrumChanges := TJSONObject.Create;
        ScrumArgs.Add(ScrumChanges);
        ScrumFlags := TJSONObject.Create;
        ScrumChanges.Add('visibility', ScrumFlags);
        CardVisibilityColumn(Args.Strings[2], Args.Booleans[3], BoardFlags, ScrumFlags);
        Result := ConfigureScrum(T.Db, UserId, ScrumArgs, Sql, BoardFlags);
        if Result <> 200 then
        begin
          V := GetJSON(Sql);
          try Error := TJSONObject(V).Get('error', 'invalid-setting'); finally V.Free; end;
        end;
        Exit;
      finally
        ScrumArgs.Free;
        BoardFlags.Free;
      end;
    end;
    Fields := nil;
    case Args.Strings[2] of
      'draggable':
        case Args.Strings[1] of
          'swimlane': Fields := TStringArray.Create('allowsSwimlaneDragging');
          'list': Fields := TStringArray.Create('allowsListDragging');
          'card': Fields := TStringArray.Create('allowsCardDragging', 'allowsChecklistDragging',
            'allowsChecklistItemDragging', 'allowsSubtaskDragging');
        end;
      'settings':
        case Args.Strings[1] of
          'swimlane': Fields := TStringArray.Create('swimlaneHeightResizeLocked');
          'list': Fields := TStringArray.Create('listWidthResizeLocked', 'sameWidthForAllLists');
        end;
    end;
    if Length(Fields) = 0 then begin Error := 'invalid-setting'; Exit(400); end;
    Sql := 'json_set(CASE WHEN json_valid(settings_json) THEN settings_json ELSE ''{}'' END';
    for Field in Fields do
      Sql := Sql + ',' + QuotedStr('$.' + Field) + ',json(''' + IfThen(Args.Booleans[3], 'true', 'false') + ''')';
    if not T.Db.Exec('UPDATE boards SET settings_json=' + Sql + '),modifiedAt=' +
      QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now))) +
      ' WHERE id=' + QuotedStr(BoardId) + ';') then
    begin Error := 'Could not save'; Exit(500); end;
  end
  else if Name = 'setBoardDragging' then
  begin
    // [boardId, kind, enabled] (server/moveBoardObjects.js): whether the board
    // lets that kind be dragged, a board admin's or the site admin's.
    if (Args.Count <> 3) or (Args.Items[0].JSONType <> jtString) or (Args.Items[1].JSONType <> jtString) or
      (Args.Items[2].JSONType <> jtBoolean) then Exit;
    case Args.Strings[1] of
      'swimlane': Path := 'allowsSwimlaneDragging';
      'list': Path := 'allowsListDragging';
      'card': Path := 'allowsCardDragging';
      'checklist': Path := 'allowsChecklistDragging';
      'item': Path := 'allowsChecklistItemDragging';
      'subtask': Path := 'allowsSubtaskDragging';
    else begin Error := 'invalid-setting'; Exit(400); end;
    end;
    BoardId := Args.Strings[0];
    if not (BoardOwnAdmin(T.Db, UserId, BoardId) or IsSiteAdmin(T.Db, UserId)) or
      (Length(T.Db.Query('SELECT 1 FROM boards WHERE id=' + QuotedStr(BoardId) + ';')) <> 1) then
    begin Error := 'not-authorized'; Exit(403); end;
    if not T.Db.Exec('UPDATE boards SET settings_json=json_set(CASE WHEN json_valid(settings_json) THEN settings_json ELSE ''{}'' END,' +
      QuotedStr('$.' + Path) + ',json(''' + IfThen(Args.Booleans[2], 'true', 'false') + ''')),modifiedAt=' +
      QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now))) + ' WHERE id=' + QuotedStr(BoardId) + ';') then
    begin Error := 'Could not save'; Exit(500); end;
  end
  else if Name = '/customFields/update' then
  begin
    // [{_id}, {$set}]: a field's name, display and access flags, for an
    // admin of every board it is on.
    if (Args.Count <> 2) or not (Args.Items[0] is TJSONObject) or not (Args.Items[1] is TJSONObject) then Exit;
    Id := TJSONObject(Args.Items[0]).Get('_id', '');
    Modifier := TJSONObject(Args.Items[1]);
    if (Id = '') or (Modifier.Count <> 1) or not (Modifier.Find('$set') is TJSONObject) then Exit;
    R := T.Db.Query('SELECT boardId FROM custom_field_boards WHERE customFieldId=' + QuotedStr(Id) + ';');
    if Length(R) = 0 then begin Error := 'Not found'; Exit(404); end;
    for i := 0 to High(R) do
      if not BoardOwnAdmin(T.Db, UserId, R[i][0]) then begin Error := 'Access denied'; Exit(403); end;
    SetPart := TJSONObject(Modifier.Find('$set'));
    Cols := '';
    KindsSql := '';
    TypeGuard := '';
    DropdownBefore := '';
    DropdownMutation := '';
    DropdownAfter := '1';
    for i := 0 to SetPart.Count - 1 do
    begin
      Path := SetPart.Names[i]; V := SetPart.Items[i];
      if (Path = 'name') and (V.JSONType = jtString) and (Trim(V.AsString) <> '') and (Length(V.AsString) <= 200) then
        Cols := Cols + ',name=' + QuotedStr(V.AsString)
      else if Path = 'settings.currencyCode' then
      begin
        TypeGuard := ' AND EXISTS(SELECT 1 FROM custom_fields WHERE id=' + QuotedStr(Id) + ' AND type=''currency'')';
        if (V.JSONType <> jtString) or not MatchStr(V.AsString, FieldCurrencyCodes) or
          (Length(T.Db.Query('SELECT 1 WHERE 1' + TypeGuard + ';')) <> 1) then Exit;
        Cols := Cols + ',currencyCode=' + QuotedStr(V.AsString);
      end
      else if (Path = 'settings.stringtemplateFormat') or (Path = 'settings.stringtemplateSeparator') then
      begin
        TypeGuard := ' AND EXISTS(SELECT 1 FROM custom_fields WHERE id=' + QuotedStr(Id) + ' AND type=''stringtemplate'')';
        if (V.JSONType <> jtString) or (Length(V.AsString) > 8192) or (Pos(#0, V.AsString) <> 0) or
          (Length(T.Db.Query('SELECT 1 WHERE 1' + TypeGuard + ';')) <> 1) then Exit;
        Cols := Cols + ',' + IfThen(Path = 'settings.stringtemplateFormat', 'stringtemplateFormat', 'stringtemplateSeparator') +
          '=' + QuotedStr(V.AsString);
      end
      else if Path = 'settings.dropdownItems' then
      begin
        TypeGuard := ' AND EXISTS(SELECT 1 FROM custom_fields WHERE id=' + QuotedStr(Id) +
          ' AND type IN (''dropdown'',''dropdownMultiSelect''))';
        if (Length(T.Db.Query('SELECT 1 WHERE 1' + TypeGuard + ';')) <> 1) or
          not DropdownPickerSql(T.Db, Id, V, DropdownBefore, DropdownMutation, DropdownAfter) then Exit;
      end
      else if (Path = 'cardKinds') and (V is TJSONArray) and (V.Count <= 2) then
      begin
        KindsSql := 'DELETE FROM custom_field_card_kinds WHERE customFieldId=' + QuotedStr(Id) + '; ';
        for KindIndex := 0 to V.Count - 1 do
        begin
          KindItem := V.Items[KindIndex];
          if KindItem.JSONType <> jtString then Exit;
          Kind := KindItem.AsString;
          if ((Kind <> 'story') and (Kind <> 'task')) or
            ((KindIndex > 0) and (Kind = V.Items[0].AsString)) then Exit;
          KindsSql := KindsSql + 'INSERT INTO custom_field_card_kinds(customFieldId,kind) VALUES(' +
            QuotedStr(Id) + ',' + QuotedStr(Kind) + '); ';
        end;
      end
      else if (Path = 'sort') and (V.JSONType = jtNumber) and
        (V.AsFloat >= 0) and (V.AsFloat <= High(Integer)) and (V.AsFloat = V.AsInteger) then
        Cols := Cols + ',sort=' + IntToStr(V.AsInteger)
      else if ((Path = 'showOnCard') or (Path = 'automaticallyOnCard') or (Path = 'alwaysOnCard') or (Path = 'showLabelOnMiniCard') or
        (Path = 'adminOnly') or (Path = 'readOnly') or (Path = 'showSumAtTopOfList')) and
        (V.JSONType = jtBoolean) then
        Cols := Cols + ',' + Path + '=' + IfThen(V.AsBoolean, '1', '0')
      else begin Error := 'Access denied'; Exit(403); end;
    end;
    if (Cols = '') and (KindsSql = '') and (DropdownMutation = '') then Exit;
    Sql := '';
    V := SetPart.Find('alwaysOnCard');
    if (V <> nil) and V.AsBoolean then
      Sql := 'INSERT INTO card_custom_field_values(cardId,customFieldId,value) SELECT c.id,' +
        QuotedStr(Id) + ',NULL FROM cards c JOIN custom_field_boards b ON b.boardId=c.boardId AND b.customFieldId=' +
        QuotedStr(Id) + ' WHERE NOT EXISTS(SELECT 1 FROM card_custom_field_values v WHERE v.cardId=c.id AND v.customFieldId=' +
        QuotedStr(Id) + '); ';
    if not T.Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN EXISTS(SELECT 1 FROM custom_field_boards WHERE customFieldId=' +
      QuotedStr(Id) + ') AND NOT EXISTS(SELECT 1 FROM custom_field_boards b WHERE b.customFieldId=' + QuotedStr(Id) +
      ' AND NOT EXISTS(SELECT 1 FROM board_members m WHERE m.boardId=b.boardId AND m.userId=' + QuotedStr(UserId) +
      ' AND m.isActive=1 AND m.isAdmin=1))' + TypeGuard + DropdownBefore + ' THEN 1 ELSE json(''Custom field permission changed'') END; ' +
      'UPDATE custom_fields SET modifiedAt=' + QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',
      LocalTimeToUniversal(Now))) + Cols + ' WHERE id=' + QuotedStr(Id) + '; ' + KindsSql + DropdownMutation + Sql +
      'SELECT CASE WHEN ' + DropdownAfter + ' THEN 1 ELSE json(''Dropdown options changed'') END; COMMIT;') then
    begin T.Db.Exec('ROLLBACK;'); Error := 'Could not save'; Exit(500); end;
  end
  else begin Error := 'Method not found'; Exit(404); end;
  Error := '';
  Result := 200;
end;

// Admin Panel / Attachments / Transfer limits: avatar uploads blocked (#4740),
// a shared store's attachmentStorageSettings document; False without one.
function AvatarUploadBlocked(Db: TWLDb): Boolean;
var Doc: TJSONData; Value: TJSONData;
begin
  Result := False;
  Doc := nil;
  try
    try
      Doc := GetJSON(SharedFirstDocument(Db, 'attachmentStorageSettings'));
    except
      Doc := nil;
    end;
    if not (Doc is TJSONObject) then Exit;
    Value := TJSONObject(Doc).FindPath('limitSettings.avatarsUploadBlocked');
    Result := (Value <> nil) and (Value.JSONType = jtBoolean) and Value.AsBoolean;
  finally
    Doc.Free;
  end;
end;

function TimeChartReport(Db:TWLDb; const BoardId,UserId:string; const Filter:string):TJSONObject;
const UserLabel='COALESCE(NULLIF(CASE WHEN json_valid(u.profile_json) THEN '+
  'json_extract(u.profile_json,''$.fullname'') END,''''),NULLIF(u.username,''''),u.id)';
var Scope, Timed, Id:string; Rows:TWLRows; Changes, Entries:TJSONArray;
  Row, Group, Authors:TJSONObject; I:Integer;
  function SqlJson(const Sql:string):TJSONData;
  var Data:TWLRows;
  begin
    Data:=Db.Query(Sql);
    if Length(Data)<>1 then raise Exception.Create('Invalid time report result');
    Result:=GetJSON(Data[0][0]);
  end;
begin
  Result:=TJSONObject.Create;
  if UserId='' then Changes:=TJSONArray.Create else Changes:=TimeAdjustmentRows(Db,UserId,BoardId);
  Authors:=TJSONObject.Create;
  try
    try
      Entries:=TJSONArray.Create;
      Result.Add('adjustments',TJSONObject.Create(['entries',Entries]));
      for I:=0 to Changes.Count-1 do
      begin
        Row:=Changes.Objects[I];
        Id:=Row.Strings['userId'];
        Group:=Authors.Find(Id) as TJSONObject;
        if Group=nil then
        begin
          Group:=TJSONObject.Create(['userId',Id,'label',Id,'hours',0,'count',0]);
          Authors.Add(Id,Group);
          Rows:=Db.Query('SELECT '+UserLabel+' FROM users u WHERE u.id='+QuotedStr(Id)+';');
          if Length(Rows)=1 then Group.Strings['label']:=Rows[0][0];
        end;
        Group.Floats['hours']:=Group.Floats['hours']+Row.Floats['delta'];
        Group.Integers['count']:=Group.Integers['count']+1;
        Entries.Add(TJSONObject.Create(['cardId',Row.Strings['cardId'],'title',Row.Strings['title'],
          'author',Group.Strings['label'],'hours',Row.Floats['delta'],'total',Row.Floats['value']]));
        if Row.Find('at')<>nil then Entries.Objects[Entries.Count-1].Add('at',Row.Find('at').Clone);
      end;
      Result.Objects['adjustments'].Add('groups',SqlJson('SELECT json_group_array(json(value)) FROM '+
        '(SELECT value FROM json_each('+QuotedStr(Authors.AsJSON)+') ORDER BY json_extract(value,''$.hours'') DESC);'));
      Scope:='c.boardId='+QuotedStr(BoardId)+' AND c.archived=0 AND c.deletedAt IS NULL'+Filter;
      Timed:='WITH timed AS (SELECT c.id,c.title,c.spentTime,c.isOvertime FROM cards c WHERE '+Scope+
        ' AND c.spentTime>0) ';
      Result.Add('byCard',SqlJson(Timed+
        'SELECT json_group_array(json_object(''key'',id,''title'',COALESCE(NULLIF(title,''''),id),'+
        '''hours'',round(spentTime,2),''isOvertime'',json(CASE WHEN isOvertime=1 THEN ''true'' ELSE ''false'' END))) '+
        'FROM (SELECT * FROM timed ORDER BY spentTime DESC,id);'));
      Result.Add('byAssignee',SqlJson(Timed+
        ', grouped AS (SELECT COALESCE(a.userId,''__no_assignee__'') AS id,sum(t.spentTime) AS hours,count(*) AS cards '+
        'FROM timed t LEFT JOIN (SELECT DISTINCT cardId,userId FROM card_assignees) a ON a.cardId=t.id '+
        'GROUP BY COALESCE(a.userId,''__no_assignee__'') ORDER BY hours DESC,id) '+
        'SELECT json_group_array(json_object(''key'',g.id,''label'',COALESCE('+UserLabel+',g.id),'+
        '''hours'',round(g.hours,2),''cards'',g.cards,''percent'',round(100*g.hours/(SELECT sum(spentTime) FROM timed),1))) '+
        'FROM grouped g LEFT JOIN users u ON u.id=g.id;'));
      Result.Add('remaining',SqlJson(
        'WITH duration AS (SELECT count(*) AS cards,COALESCE(sum((julianday(c.dueAt)-julianday(''now''))*24),0) '+
        'AS hours FROM cards c WHERE '+Scope+' AND julianday(c.dueAt) IS NOT NULL AND COALESCE(c.endAt,'''')='''' '+
        'AND COALESCE(c.archivedAt,'''')=''''), parts AS (SELECT *,CAST(round(hours) AS INTEGER) AS whole FROM duration) '+
        'SELECT json_object(''totalHours'',round(hours,2),''days'',whole/24,''hours'',whole%24,''cardCount'',cards) FROM parts;'));
    except
      Result.Free;
      raise;
    end;
  finally Authors.Free; Changes.Free; end;
end;

function StructuralMoveOptions(Db:TWLDb;const UserId:string;Args:TJSONData;out Answer:string):Integer;
var Target,Data:TJSONObject; Key,BoardId,LaneId,ListId,CardId,ChecklistId,Scope,CardScope,RawId:string;
  Boards:TWLRows; I:Integer; Options:TJSONArray;
  procedure AddOptions(const Key,TableName,Conditions:string);
  var Rows:TWLRows; J:Integer; Choices:TJSONArray;
  begin
    Choices:=TJSONArray.Create;
    Data.Add(Key,Choices);
    Rows:=Db.Query('SELECT id,title FROM '+TableName+' WHERE '+Conditions+' ORDER BY sort,id;');
    for J:=0 to High(Rows) do Choices.Add(TJSONObject.Create(['_id',Rows[J][0],'title',Rows[J][1]]));
  end;
begin
  Answer:='{"error":"Match.Error","reason":"Match failed"}';
  if not (Args is TJSONArray) or (Args.Count<>1) or not (Args.Items[0] is TJSONObject) then Exit(400);
  Target:=TJSONObject(Args.Items[0]);
  for I:=0 to Target.Count-1 do
  begin
    Key:=Target.Names[I];
    if (Target.Items[I].JSONType<>jtString) or (Pos(#0,Target.Items[I].AsString)>0) then Exit(400);
    case Key of
      'boardId','swimlaneId','listId','cardId','checklistId','itemId','position': ;
    else Exit(400);
    end;
  end;
  RawId:=Target.Get('boardId','');
  if RawId='' then Exit(400);
  BoardId:=QuotedStr(RawId);
  if Length(Db.Query('SELECT 1 FROM boards WHERE id='+BoardId+' AND archived=0 AND EXISTS(SELECT 1 FROM board_members '+
    'WHERE boardId=boards.id AND userId='+QuotedStr(UserId)+' AND isActive=1);'))<>1 then
  begin Answer:='{"error":"not-authorized","reason":"not-authorized"}'; Exit(403);end;
  Scope:='boardId='+BoardId+' AND archived=0';
  CardScope:=Scope+' AND deletedAt IS NULL';
  if AssignedOnlyMember(Db,UserId,RawId) then
    CardScope:=CardScope+' AND EXISTS(SELECT 1 FROM card_assignees WHERE cardId=cards.id AND userId='+QuotedStr(UserId)+')';
  LaneId:=Target.Get('swimlaneId','');
  ListId:=Target.Get('listId','');
  CardId:=Target.Get('cardId','');
  ChecklistId:=Target.Get('checklistId','');
  Data:=TJSONObject.Create;
  try
    Options:=TJSONArray.Create;
    Data.Add('boardId',Options);
    Boards:=Db.Query('SELECT id,title FROM boards WHERE archived=0 AND EXISTS(SELECT 1 FROM board_members '+
      'WHERE boardId=boards.id AND userId='+QuotedStr(UserId)+' AND isActive=1) ORDER BY sort,title,id;');
    for I:=0 to High(Boards) do
      if BoardCanWrite(Db,UserId,Boards[I][0]) then Options.Add(TJSONObject.Create(['_id',Boards[I][0],'title',Boards[I][1]]));
    AddOptions('swimlaneId','swimlanes',Scope);
    if (LaneId<>'') and (Length(Db.Query('SELECT 1 FROM swimlanes WHERE '+Scope+' AND id='+QuotedStr(LaneId)+';'))=1) then
    begin
      AddOptions('listId','lists',Scope+' AND deletedAt IS NULL AND (swimlaneId='+QuotedStr(LaneId)+' OR COALESCE(swimlaneId,'''')='''')');
      if ListId<>'' then AddOptions('cardId','cards',CardScope+' AND listId='+QuotedStr(ListId)+' AND swimlaneId='+QuotedStr(LaneId));
    end;
    if (CardId<>'') and (Length(Db.Query('SELECT 1 FROM cards WHERE '+CardScope+' AND id='+QuotedStr(CardId)+';'))=1) then
    begin
      Scope:='cardId='+QuotedStr(CardId)+' AND (boardId IS NULL OR boardId='+BoardId+')';
      AddOptions('checklistId','checklists',Scope);
      if (ChecklistId<>'') and (Length(Db.Query('SELECT 1 FROM checklists WHERE '+Scope+' AND id='+QuotedStr(ChecklistId)+';'))=1) then
        AddOptions('itemId','checklist_items',Scope+' AND checklistId='+QuotedStr(ChecklistId));
    end;
    Answer:='{"result":'+Data.AsJSON+'}';
  finally Data.Free;end;
  Result:=200;
end;

function PrepareChecklistMove(Db: TWLDb; const UserId, Source, Board, Lane, ListId, CardId,
  ChecklistId, ItemId, Position, CardIds, IncomingCardIds: string; Selected: TJSONArray; Drag: Boolean;
  out Sql, NewCard, Answer: string; out MovedCount: Integer): Integer;
var Seen, Entry: TJSONObject; Choice: TJSONData; I, Count: Integer; Rows: TWLRows;
  Kind, Id, Checks, Items, SourceCards, TargetCards, SourceChecks, SourceItems, DestCard, DestCheck,
  DestBoard, Stamp, Title, CardSql, ChecklistSql, ItemSort, CheckSort, Guard, TargetGuard, NewChecklist: string;
  function Fail(Code: Integer; const Reason: string): Integer;
  begin
    Answer := '{"error":"' + Reason + '","reason":"' + Reason + '"}';
    Result := Code;
  end;
  procedure AppendId(var Ids: string; const Value: string);
  begin
    if Ids <> '' then Ids := Ids + ',';
    Ids := Ids + QuotedStr(Value);
  end;
begin
  Sql := '';
  NewCard := '';
  MovedCount := 0;
  Checks := '';
  Items := '';
  Seen := TJSONObject.Create;
  try
    for I := 0 to Selected.Count - 1 do
    begin
      Choice := Selected.Items[I];
      if not (Choice is TJSONObject) then Exit(Fail(400, 'invalid-selection'));
      Entry := TJSONObject(Choice);
      if (Entry.Get('kind', '') = 'card') or (Entry.Get('kind', '') = 'list') or (Entry.Get('kind', '') = 'swimlane') then Continue;
      if not (Entry.Find('id') is TJSONString) then Exit(Fail(400, 'invalid-selection'));
      Id := Entry.Get('id', '');
      Kind := Entry.Get('kind', '');
      if (Id = '') or (Pos(#0, Id) > 0) or ((Kind <> 'checklist') and (Kind <> 'item')) then
        Exit(Fail(400, 'invalid-selection'));
      if Seen.Find(Kind + ':' + Id) <> nil then Continue;
      Seen.Add(Kind + ':' + Id, True);
      if Kind = 'checklist' then AppendId(Checks, Id) else AppendId(Items, Id);
    end;
    Count := Seen.Count;
  finally Seen.Free; end;
  if Count = 0 then Exit(200);
  if Checks = '' then Checks := 'NULL';
  if Items = '' then Items := 'NULL';
  if Drag and (((Checks <> 'NULL') and not BoardAllows(Db, Source, 'allowsChecklistDragging')) or
    ((Items <> 'NULL') and not BoardAllows(Db, Source, 'allowsChecklistItemDragging'))) then Exit(Fail(403, 'drag-disabled'));
  DestBoard := QuotedStr(Board);
  SourceCards := 'SELECT id FROM cards WHERE boardId=' + QuotedStr(Source) + ' AND archived=0 AND deletedAt IS NULL';
  TargetCards := 'SELECT id FROM cards WHERE boardId=' + DestBoard + ' AND archived=0 AND deletedAt IS NULL AND swimlaneId=' +
    QuotedStr(Lane) + ' AND listId=' + QuotedStr(ListId);
  SourceChecks := 'SELECT id,title,cardId FROM checklists WHERE id IN (' + Checks + ') AND cardId IN (' + SourceCards + ')';
  SourceItems := 'SELECT i.id,i.title,i.checklistId,i.cardId FROM checklist_items i JOIN checklists c ON c.id=i.checklistId AND c.cardId=i.cardId ' +
    'WHERE i.id IN (' + Items + ') AND i.cardId IN (' + SourceCards + ')';
  Guard := '(SELECT count(*) FROM (' + SourceChecks + '))+(SELECT count(*) FROM (' + SourceItems + '))=' + IntToStr(Count);
  if Length(Db.Query('SELECT 1 WHERE ' + Guard)) <> 1 then Exit(Fail(400, 'invalid-selection'));
  SourceChecks := SourceChecks + ' AND NOT COALESCE(cardId IN (' + CardIds + '),0)';
  SourceItems := SourceItems + ' AND NOT COALESCE(i.cardId IN (' + CardIds + '),0)';
  Rows := Db.Query('SELECT (SELECT count(*) FROM (' + SourceChecks + '))+(SELECT count(*) FROM (' + SourceItems +
    ') WHERE checklistId NOT IN (SELECT id FROM (' + SourceChecks + ')));');
  if Length(Rows) <> 1 then Exit(Fail(409, 'move-conflict'));
  MovedCount := StrToIntDef(Rows[0][0], 0);
  if MovedCount = 0 then Exit(200);
  if ((ChecklistId <> '') and (CardId = '')) or ((ItemId <> '') and (ChecklistId = '')) then Exit(Fail(400, 'invalid-destination'));
  TargetGuard := '1=1';
  if ChecklistId <> '' then
    TargetGuard := TargetGuard + ' AND EXISTS(SELECT 1 FROM checklists WHERE id=' + QuotedStr(ChecklistId) +
      ' AND cardId=' + QuotedStr(CardId) + ' AND NOT COALESCE(id IN (' + Checks + '),0))';
  if ItemId <> '' then
    TargetGuard := TargetGuard + ' AND EXISTS(SELECT 1 FROM checklist_items WHERE id=' + QuotedStr(ItemId) +
      ' AND checklistId=' + QuotedStr(ChecklistId) + ' AND cardId=' + QuotedStr(CardId) + ' AND NOT COALESCE(id IN (' + Items + '),0))';
  if Length(Db.Query('SELECT 1 WHERE ' + TargetGuard)) <> 1 then Exit(Fail(400, 'invalid-destination'));
  Guard := Guard + ' AND ' + TargetGuard;
  Stamp := QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now)));
  NewCard := CardId;
  CardSql := '';
  if CardId <> '' then
  begin
    Guard := Guard + ' AND EXISTS(' + TargetCards + ' AND id=' + QuotedStr(CardId) + ')';
    if Length(Db.Query('SELECT 1 WHERE ' + Guard)) <> 1 then Exit(Fail(400, 'invalid-destination'));
  end
  else
  begin
    NewCard := NewId;
    Guard := Guard + ' AND EXISTS(SELECT 1 FROM lists WHERE id=' + QuotedStr(ListId) + ' AND boardId=' + DestBoard +
      ' AND archived=0 AND deletedAt IS NULL AND (COALESCE(swimlaneId,'''')='''' OR swimlaneId=' + QuotedStr(Lane) +
      ') AND EXISTS(SELECT 1 FROM swimlanes WHERE id=' + QuotedStr(Lane) + ' AND boardId=' + DestBoard + ' AND archived=0))';
    if Length(Db.Query('SELECT 1 WHERE ' + Guard)) <> 1 then Exit(Fail(400, 'invalid-destination'));
    Guard := Guard + ' AND EXISTS(SELECT 1 FROM lists WHERE id=' + QuotedStr(ListId) +
      ' AND (COALESCE(wip_enabled,0)<>1 OR COALESCE(wip_soft,0)<>0 OR (SELECT count(*) FROM cards WHERE listId=' +
      QuotedStr(ListId) + ' AND archived=0 AND deletedAt IS NULL)+(SELECT count(*) FROM cards WHERE id IN (' + IncomingCardIds +
      ') AND listId<>' + QuotedStr(ListId) + ')<COALESCE(wip_value,1)))';
    if Length(Db.Query('SELECT 1 WHERE ' + Guard)) <> 1 then Exit(Fail(409, 'wip-limit'));
    Title := 'COALESCE((SELECT title FROM (' + SourceChecks + ') ORDER BY id LIMIT 1),(SELECT title FROM (' +
      SourceItems + ') ORDER BY id LIMIT 1),''Checklist'')';
    CardSql := 'INSERT INTO cards(id,boardId,swimlaneId,listId,title,userId,sort,cardNumber,createdAt,modifiedAt,dateLastActivity) VALUES(' +
      QuotedStr(NewCard) + ',' + DestBoard + ',' + QuotedStr(Lane) + ',' + QuotedStr(ListId) + ',' + Title + ',' + QuotedStr(UserId) +
      ',(SELECT COALESCE(max(sort),-1)+1 FROM cards WHERE listId=' + QuotedStr(ListId) + ' AND swimlaneId=' + QuotedStr(Lane) +
      '),(SELECT COALESCE(max(cardNumber),0)+1 FROM cards WHERE boardId=' + DestBoard + '),' + Stamp + ',' + Stamp + ',' + Stamp + '); ';
  end;
  DestCard := QuotedStr(NewCard);
  NewChecklist := ChecklistId;
  ChecklistSql := '';
  if ChecklistId = '' then
  begin
    NewChecklist := NewId;
    ChecklistSql := 'INSERT INTO checklists(id,cardId,boardId,title,sort,createdAt,modifiedAt) SELECT ' + QuotedStr(NewChecklist) +
      ',' + DestCard + ',' + DestBoard + ',title,(SELECT COALESCE(max(sort),-1)+1 FROM checklists WHERE cardId=' + DestCard +
      '),' + Stamp + ',' + Stamp + ' FROM checklist_items WHERE id IN (SELECT id FROM structural_loose_items) ORDER BY sort,id LIMIT 1; ';
  end;
  DestCheck := QuotedStr(NewChecklist);
  CheckSort := 'CASE WHEN id IN (SELECT id FROM structural_moving_checks) THEN 1 ELSE 0 END';
  if ChecklistId <> '' then
    CheckSort := 'CASE WHEN id IN (SELECT id FROM structural_moving_checks) THEN 1 WHEN (sort,id) ' +
      IfThen(Position = 'before', '<', '<=') + ' (SELECT sort,id FROM checklists WHERE id=' + DestCheck + ') THEN 0 ELSE 2 END';
  ItemSort := 'CASE WHEN id IN (SELECT id FROM structural_loose_items) THEN 1 ELSE 0 END';
  if ItemId <> '' then
    ItemSort := 'CASE WHEN id IN (SELECT id FROM structural_loose_items) THEN 1 WHEN (sort,id) ' +
      IfThen(Position = 'before', '<', '<=') + ' (SELECT sort,id FROM checklist_items WHERE id=' + QuotedStr(ItemId) + ') THEN 0 ELSE 2 END';
  Sql := 'SELECT CASE WHEN ' + Guard + ' THEN 1 ELSE json(''Move scope changed'') END; ' +
    'CREATE TEMP TABLE structural_moving_checks AS SELECT id FROM (' + SourceChecks + '); ' +
    'CREATE TEMP TABLE structural_loose_items AS SELECT id FROM (' + SourceItems + ') WHERE checklistId NOT IN (SELECT id FROM (' +
    SourceChecks + ')); ' + CardSql +
    'CREATE TEMP TABLE structural_check_order AS SELECT id,row_number() OVER (ORDER BY ' + CheckSort +
    ',sort,id)-1 AS position FROM checklists WHERE (cardId=' + DestCard + ' OR id IN (SELECT id FROM structural_moving_checks)) ' +
    'AND EXISTS(SELECT 1 FROM structural_moving_checks); ' +
    'UPDATE checklists SET cardId=' + DestCard + ',boardId=' + DestBoard + ',modifiedAt=' + Stamp +
    ',sort=(SELECT position FROM structural_check_order WHERE id=checklists.id) WHERE id IN (SELECT id FROM structural_check_order); ' +
    'UPDATE checklist_items SET cardId=' + DestCard + ',boardId=' + DestBoard + ',modifiedAt=' + Stamp +
    ' WHERE checklistId IN (SELECT id FROM structural_moving_checks); ' + ChecklistSql +
    'CREATE TEMP TABLE structural_item_order AS SELECT id,row_number() OVER (ORDER BY ' + ItemSort +
    ',sort,id)-1 AS position FROM checklist_items WHERE (checklistId=' + DestCheck +
    ' OR id IN (SELECT id FROM structural_loose_items)) AND EXISTS(SELECT 1 FROM structural_loose_items); ' +
    'UPDATE checklist_items SET checklistId=' + DestCheck + ',cardId=' + DestCard + ',boardId=' + DestBoard +
    ',modifiedAt=' + Stamp + ',sort=(SELECT position FROM structural_item_order WHERE id=checklist_items.id) ' +
    'WHERE id IN (SELECT id FROM structural_item_order); DROP TABLE structural_item_order; DROP TABLE structural_check_order; ' +
    'DROP TABLE structural_loose_items; DROP TABLE structural_moving_checks;';
  Result := 200;
end;

function ScrumCounterpartsSql(Db:TWLDb; const Source,Destination,Collection,NativeTable,TableName,Usable:string):string;
var SourceTable,ColumnName:string;
begin
  SourceTable:=ScrumRecordTable(Db,Collection,NativeTable,ColumnName);
  if SourceTable='' then Exit('CREATE TEMP TABLE '+TableName+'(oldId TEXT,newId TEXT); ');
  Result := 'CREATE TEMP TABLE ' + TableName + ' AS WITH planning AS (SELECT json_extract('+ColumnName+',''$._id'') AS id,' +
    'json_extract('+ColumnName+',''$.boardId'') AS board,trim(json_extract('+ColumnName+',''$.name''),char(9,10,13,32)) AS name,' +
    'json_extract('+ColumnName+',''$.state'') AS state FROM ' + SourceTable + ') ' +
    'SELECT s.id AS oldId,min(d.id) AS newId FROM planning s JOIN planning d ON d.name=s.name AND d.board=' + Destination +
    ' AND ' + Usable + ' WHERE s.board=' + Source + ' AND s.name<>'''' GROUP BY s.id HAVING count(*)=1; ';
end;

function CrossBoardCardScrumSql(Db:TWLDb; const Source,Destination,CardSelection:string):string;

begin
  Result := ScrumCounterpartsSql(Db,Source,Destination,'scrumSprints','_wl_scrum_sprints','structural_sprint_map','d.state IN (''planned'',''active'')') +
    ScrumCounterpartsSql(Db,Source,Destination,'scrumReleases','_wl_scrum_releases','structural_release_map','d.state IS NOT ''cancelled''') +
    'CREATE TEMP TABLE structural_scrum AS WITH scoped AS (SELECT c.id,json_extract(c.extra_json,''$.scrum'') AS old,' +
    'max(0,CAST(COALESCE(json_extract(c.extra_json,''$.scrumRevision''),0) AS INTEGER))+1 AS revision ' +
    'FROM cards c JOIN ('+CardSelection+') m ON m.id=c.id WHERE json_type(c.extra_json,''$.scrum'')=''object'' ' +
    'AND EXISTS(SELECT 1 FROM json_each(c.extra_json,''$.scrum'') WHERE key IN (''sprintId'',''pastSprintIds'',''releaseId'',''releaseIds'',''backlogRank''))), ' +
    'release_ids AS (SELECT s.id,r.newId,min(r.ordinal) AS ordinal FROM scoped s JOIN (' +
    'SELECT s.id,m.newId,-1 AS ordinal FROM scoped s JOIN structural_release_map m ON m.oldId=json_extract(s.old,''$.releaseId'') ' +
    'UNION ALL SELECT s.id,m.newId,j.key FROM scoped s JOIN json_each(s.old,''$.releaseIds'') j ' +
    'JOIN structural_release_map m ON m.oldId=j.value WHERE json_type(s.old,''$.releaseIds'')=''array'' AND j.type=''text'') r ' +
    'ON s.id=r.id GROUP BY s.id,r.newId), ' +
    'mapped AS (SELECT s.id,s.revision,json_type(s.old,''$.releaseIds'') AS releaseType,' +
    'json_remove(s.old,''$.sprintId'',''$.pastSprintIds'',''$.releaseId'',''$.releaseIds'',''$.backlogRank'') AS metadata,' +
    '(SELECT newId FROM structural_sprint_map WHERE oldId=json_extract(s.old,''$.sprintId'')) AS sprint,' +
    '(SELECT json_group_array(newId) FROM (SELECT newId FROM release_ids WHERE id=s.id ORDER BY ordinal)) AS releases FROM scoped s), ' +
    'with_sprint AS (SELECT id,revision,releaseType,releases,CASE WHEN sprint IS NULL THEN metadata ' +
    'ELSE json_set(metadata,''$.sprintId'',sprint) END AS metadata FROM mapped) ' +
    'SELECT id,revision,CASE WHEN releaseType=''array'' THEN json_set(metadata,''$.releaseIds'',json(releases),''$.releaseId'',json_extract(releases,''$[0]'')) ' +
    'WHEN json_array_length(releases)>0 THEN json_set(metadata,''$.releaseId'',json_extract(releases,''$[0]'')) ELSE metadata END AS metadata FROM with_sprint; ' +
    'UPDATE cards SET extra_json=json_set(extra_json,''$.scrum'',json((SELECT metadata FROM structural_scrum WHERE id=cards.id)),' +
    '''$.scrumRevision'',(SELECT revision FROM structural_scrum WHERE id=cards.id)) WHERE id IN (SELECT id FROM structural_scrum); ' +
    'DROP TABLE structural_scrum; DROP TABLE structural_release_map; DROP TABLE structural_sprint_map; ';
end;

function RemapSwimlaneScrumSql(Db:TWLDb; const Source,Destination,LaneSelection:string;
  CopyRevision:Boolean):string;
var Tbl,Col,Scope,Meta,Patch,ScopeBoard,Revision:string;
begin
  Result:='';
  Tbl:=ScrumRecordTable(Db,'swimlanes',NativeScrumContainers,Col);
  if Tbl='' then Exit;
  ScopeBoard:=Source;
  if CopyRevision then ScopeBoard:=Destination;
  Scope:='json_extract('+Col+',''$.boardId'')='+ScopeBoard+' AND json_extract('+Col+',''$._id'') IN ('+
    LaneSelection+') AND EXISTS(SELECT 1 FROM json_each('+Col+',''$.scrum'') WHERE key IN (''sprintId'',''releaseId''))';
  if not IsShared(Db) then Scope:=Scope+' AND kind=''swimlane''';
  Meta:='json_patch(json_extract('+Col+',''$.scrum''),json_object(''sprintId'',(SELECT newId FROM structural_sprint_map '+
    'WHERE oldId=json_extract('+Col+',''$.scrum.sprintId'')),''releaseId'',(SELECT newId FROM structural_release_map '+
    'WHERE oldId=json_extract('+Col+',''$.scrum.releaseId''))))';
  Revision:='max(0,CAST(COALESCE(json_extract('+Col+',''$.scrumRevision.$i''),json_extract('+
    Col+',''$.scrumRevision''),0) AS INTEGER))+1';
  if CopyRevision then Revision:='1';
  Patch:='json_set('+IfThen(IsShared(Db),'wl_plain(json('+Col+'))',Col)+',''$.scrum'',json('+Meta+
    '),''$.scrumRevision'','+Revision+')';
  if IsShared(Db) then
  begin
    Patch:='wl_sjson('+Patch+',json('+Col+'),''{"scrumRevision":"int"}'')';
    Patch:='CASE WHEN typeof('+Col+')=''blob'' THEN jsonb('+Patch+') ELSE '+Patch+' END';
  end;
  Result:=ScrumCounterpartsSql(Db,Source,Destination,'scrumSprints','_wl_scrum_sprints','structural_sprint_map',
    'd.state IN (''planned'',''active'')')+
    ScrumCounterpartsSql(Db,Source,Destination,'scrumReleases','_wl_scrum_releases','structural_release_map',
    'd.state IS NOT ''cancelled''')+
    'UPDATE '+Tbl+' SET '+Col+'='+Patch+' WHERE '+Scope+'; '+
    'DROP TABLE structural_release_map; DROP TABLE structural_sprint_map; ';
end;

function MoveSelectedBoardCards(Db: TWLDb; const UserId: string; Args: TJSONData; out Answer: string;
  const SwimlaneTitle:string=''; MoveReason:PAnsiString=nil; const StandaloneListTitle:string=''): Integer;
const OpenCard = 'archived=0 AND deletedAt IS NULL';
var Selection, Entry, Target, Options: TJSONObject; Selected: TJSONArray; Value: TJSONData;
  Source, Board, Lane, ListId, Anchor, Position, Id, CardScope, Destination, Ids, SortKey, ListScope, Capacity, Sql, Moved, CrossBoardSql, ChecklistSql, ChecklistCard, ListIds, ListSelection, ListSql, ListSort, ListDestination, ChildIds, RootIds, LaneIds, LaneSelection, LaneSql, LaneSort, LaneMapSql, LaneMoveSql, Stamp: string;
  ListStorage,ListColumn,ListPatch,ContainerMoveSql,ReasonValue,ActivitiesSql:string;
  RootListMap,RootListCardSql:string;
  Rows: TWLRows; I, Count, RootCount, ListCount, LaneCount, ChecklistCount, Code: Integer; Drag, CrossBoard: Boolean;
  function Failure(Status: Integer; const Reason: string): Integer;
  begin
    Answer := '{"error":"' + Reason + '","reason":"' + Reason + '"}';
    Result := Status;
  end;
begin
  ReasonValue := '';
  if MoveReason <> nil then ReasonValue := MoveReason^;
  Result := Failure(400, 'Match.Error');
  if not (Args is TJSONArray) or (Args.Count < 3) or (Args.Count > 4) or
    (Args.Items[0].JSONType <> jtString) or not (Args.Items[1] is TJSONArray) or not (Args.Items[2] is TJSONObject) then Exit;
  Source := Args.Items[0].AsString;
  Selected := TJSONArray(Args.Items[1]);
  Target := TJSONObject(Args.Items[2]);
  Drag := False;
  if Args.Count = 4 then
  begin
    if not (Args.Items[3] is TJSONObject) then Exit;
    Options := TJSONObject(Args.Items[3]);
    Value := Options.Find('drag');
    if (Value <> nil) and (Value.JSONType <> jtBoolean) then Exit;
    Drag := Options.Get('drag', False);
  end;
  for I := 0 to Target.Count - 1 do
    if (Target.Items[I].JSONType <> jtString) or (Pos(#0, Target.Items[I].AsString) > 0) then Exit;
  Board := Target.Get('boardId', '');
  Lane := Target.Get('swimlaneId', '');
  ListId := Target.Get('listId', '');
  Anchor := Target.Get('cardId', '');
  Position := Target.Get('position', '');
  if (Source = '') or (Pos(#0, Source) > 0) or (Board = '') or
    ((Position <> '') and (Position <> 'before') and (Position <> 'after')) then Exit;
  if not BoardCanWrite(Db, UserId, Source) or not BoardCanWrite(Db, UserId, Board) then Exit(Failure(403, 'not-authorized'));
  CrossBoard := Board <> Source;
  if (Selected.Count = 0) or (Selected.Count > 200) then Exit(Failure(400, 'invalid-selection'));
  Selection := TJSONObject.Create;
  try
    Ids := '';
    ListIds := '';
    LaneIds := '';
    LaneCount := 0;
    ListCount := 0;
    for I := 0 to Selected.Count - 1 do
    begin
      Value := Selected.Items[I];
      if not (Value is TJSONObject) then Exit(Failure(400, 'invalid-selection'));
      Entry := TJSONObject(Value);
      if (Entry.Get('kind', '') = 'checklist') or (Entry.Get('kind', '') = 'item') then Continue;
      if ((Entry.Get('kind', '') <> 'card') and (Entry.Get('kind', '') <> 'list') and (Entry.Get('kind', '') <> 'swimlane')) or not (Entry.Find('id') is TJSONString) then Exit(Failure(400, 'invalid-selection'));
      Id := Entry.Get('id', '');
      if (Id = '') or (Pos(#0, Id) > 0) then Exit(Failure(400, 'invalid-selection'));
      if Entry.Get('kind', '') = 'swimlane' then
      begin
        if Selection.Find('swimlane:' + Id) <> nil then Continue;
        Selection.Add('swimlane:' + Id, True);
        if LaneIds <> '' then LaneIds := LaneIds + ',';
        LaneIds := LaneIds + QuotedStr(Id);
        Inc(LaneCount);
        Continue;
      end;
      if Entry.Get('kind', '') = 'list' then
      begin
        if Selection.Find('list:' + Id) <> nil then Continue;
        Selection.Add('list:' + Id, True);
        if ListIds <> '' then ListIds := ListIds + ',';
        ListIds := ListIds + QuotedStr(Id);
        Inc(ListCount);
        Continue;
      end;
      if Selection.Find(Id) <> nil then Continue;
      Selection.Add(Id, True);
      if Ids <> '' then Ids := Ids + ',';
      Ids := Ids + QuotedStr(Id);
    end;
    if (Anchor <> '') and (Selection.Find(Anchor) <> nil) then Exit(Failure(400, 'invalid-destination'));
    if (ListId <> '') and (Selection.Find('list:' + ListId) <> nil) then Exit(Failure(400, 'invalid-destination'));
    if (Lane <> '') and (Selection.Find('swimlane:' + Lane) <> nil) then Exit(Failure(400, 'invalid-destination'));
    Count := Selection.Count - ListCount - LaneCount;
  finally Selection.Free; end;
  if Ids = '' then Ids := 'NULL';
  if (Count > 0) and Drag and not BoardAllows(Db, Source, 'allowsCardDragging') then Exit(Failure(403, 'drag-disabled'));
  if (ListCount > 0) and Drag and not BoardAllows(Db, Source, 'allowsListDragging') then Exit(Failure(403, 'drag-disabled'));
  if ListIds = '' then ListIds := 'NULL';
  if LaneIds = '' then LaneIds := 'NULL';
  if (LaneCount > 0) and Drag and not BoardAllows(Db, Source, 'allowsSwimlaneDragging') then Exit(Failure(403, 'drag-disabled'));
  LaneSelection := 'SELECT id FROM swimlanes WHERE boardId=' + QuotedStr(Source) + ' AND archived=0 AND id IN (' + LaneIds + ')';
  if Length(Db.Query(LaneSelection)) <> LaneCount then Exit(Failure(400, 'invalid-selection'));
  ListSelection := 'SELECT id FROM lists WHERE boardId=' + QuotedStr(Source) + ' AND ' + OpenCard + ' AND id IN (' + ListIds + ')';
  if Length(Db.Query(ListSelection)) <> ListCount then Exit(Failure(400, 'invalid-selection'));
  ListSelection := ListSelection + ' AND COALESCE(swimlaneId,'''') NOT IN (' + LaneSelection + ')';
  ListCount := Length(Db.Query(ListSelection));
  ChildIds := 'SELECT id FROM cards WHERE boardId=' + QuotedStr(Source) +
    ' AND (listId IN (' + ListSelection + ') OR swimlaneId IN (' + LaneSelection + '))';
  RootIds := 'SELECT id FROM cards WHERE id IN (' + Ids + ') AND id NOT IN (' + ChildIds + ')';
  RootCount := Length(Db.Query(RootIds));
  Code := PrepareChecklistMove(Db, UserId, Source, Board, Lane, ListId, Anchor, Target.Get('checklistId', ''),
    Target.Get('itemId', ''), Position, RootIds + ' UNION ' + ChildIds, RootIds, Selected, Drag, ChecklistSql, ChecklistCard, Answer, ChecklistCount);
  if Code <> 200 then Exit(Code);
  if (Count > 0) and (ChecklistSql = '') and ((Target.Get('checklistId', '') <> '') or
    (Target.Get('itemId', '') <> '')) then Exit(Failure(400, 'invalid-destination'));
  if (Lane = '') and ((ListCount > 0) or (LaneCount = 0) or (ListId <> '')) then Exit(Failure(400, 'invalid-destination'));
  if (ListId = '') and ((RootCount > 0) or (Anchor <> '') or (ChecklistCount > 0)) then Exit(Failure(400, 'invalid-destination'));
  Board := QuotedStr(Board);
  Lane := QuotedStr(Lane);
  ListId := QuotedStr(ListId);
  CardScope := 'boardId=' + QuotedStr(Source) + ' AND ' + OpenCard;
  Destination := 'boardId=' + Board + ' AND ' + OpenCard + ' AND swimlaneId=' + Lane + ' AND listId=' + ListId;
  if AssignedOnlyMember(Db, UserId, Source) then
    CardScope := CardScope + ' AND EXISTS(SELECT 1 FROM card_assignees WHERE cardId=cards.id AND userId=' + QuotedStr(UserId) + ')';
  Rows := Db.Query('SELECT 1 FROM cards WHERE ' + CardScope + ' AND id IN (' + Ids + ');');
  if Length(Rows) <> Count then Exit(Failure(400, 'invalid-selection'));
  ListScope := OpenCard + ' AND boardId=' + Board + ' AND id=' + ListId +
    ' AND (COALESCE(swimlaneId,'''')='''' OR swimlaneId=' + Lane + ') AND EXISTS(SELECT 1 FROM swimlanes WHERE id=' +
    Lane + ' AND boardId=' + Board + ' AND archived=0)';
  if ListId <> QuotedStr('') then
  begin
    if Length(Db.Query('SELECT 1 FROM lists WHERE ' + ListScope)) <> 1 then Exit(Failure(400, 'invalid-destination'));
  end;
  Capacity := '1=1';
  if Lane <> QuotedStr('') then
    Capacity := 'EXISTS(SELECT 1 FROM swimlanes WHERE id=' + Lane + ' AND boardId=' + Board + ' AND archived=0)';
  if RootCount > 0 then
    Capacity := Capacity + ' AND EXISTS(SELECT 1 FROM lists WHERE ' + ListScope + ' AND (COALESCE(wip_enabled,0)<>1 OR ' +
      'COALESCE(wip_soft,0)<>0 OR NOT EXISTS(SELECT 1 FROM cards WHERE id IN (' + RootIds + ') AND listId<>' + ListId +
      ') OR (SELECT count(*) FROM cards WHERE ' + OpenCard + ' AND (listId=' + ListId + ' OR id IN (' + RootIds +
      ')))<=COALESCE(wip_value,1)))';
  if Length(Db.Query('SELECT 1 WHERE ' + Capacity)) <> 1 then Exit(Failure(409, 'wip-limit'));
  if Anchor <> '' then
  begin
    Anchor := QuotedStr(Anchor);
    if Length(Db.Query('SELECT 1 FROM cards WHERE ' + Destination + ' AND id=' + Anchor)) <> 1 then Exit(Failure(400, 'invalid-destination'));
    SortKey := 'CASE WHEN id IN (SELECT id FROM structural_root_cards) THEN 1 WHEN (sort,id) ' +
      IfThen(Position = 'before', '<', '<=') + ' (SELECT sort,id FROM cards WHERE id=' + Anchor + ') THEN 0 ELSE 2 END';
  end
  else
    SortKey := 'CASE WHEN id IN (SELECT id FROM structural_root_cards) THEN 1 ELSE 0 END';
  ListSql := '';
  RootListMap:='';
  RootListCardSql:='';
  if (StandaloneListTitle<>'') and (ListCount=1) and CrossBoard then
  begin
    RootListMap:='CREATE TEMP TABLE structural_standalone_list AS SELECT id AS oldId,COALESCE((SELECT d.id FROM lists d '+
      'WHERE d.boardId='+Board+' AND d.title='+QuotedStr(StandaloneListTitle)+' AND d.archived=0 AND d.deletedAt IS NULL '+
      'ORDER BY d.sort,d.id LIMIT 1),id) AS destId FROM structural_root_lists; ';
    RootListCardSql:='UPDATE cards SET listId=(SELECT destId FROM structural_standalone_list),'+
      'swimlaneId=COALESCE((SELECT NULLIF(l.swimlaneId,'''') FROM lists l JOIN structural_standalone_list m ON l.id=m.destId),swimlaneId) '+
      'WHERE id IN (SELECT id FROM structural_child_cards); '+
      'UPDATE lists SET archived=1 WHERE id IN (SELECT oldId FROM structural_standalone_list WHERE oldId<>destId); '+
      'DROP TABLE structural_standalone_list; ';
  end;
  if ListCount > 0 then
  begin
    ListDestination := OpenCard + ' AND boardId=' + Board + ' AND (COALESCE(swimlaneId,'''')='''' OR swimlaneId=' + Lane + ')';
    ListSort := 'CASE WHEN id IN (' + 'SELECT id FROM structural_root_lists' + ') THEN 1 ELSE 0 END';
    if ListId <> QuotedStr('') then
      ListSort := 'CASE WHEN id IN (' + 'SELECT id FROM structural_root_lists' + ') THEN 1 WHEN (sort,id) ' +
        IfThen(Position = 'before', '<', '<=') + ' (SELECT sort,id FROM lists WHERE id=' + ListId + ') THEN 0 ELSE 2 END';
    ListSql := 'CREATE TEMP TABLE structural_list_order AS SELECT id,row_number() OVER (ORDER BY ' + ListSort +
      ',sort,id)-1 AS position FROM lists WHERE (' + ListDestination + ') OR id IN (' + 'SELECT id FROM structural_root_lists' + '); ' +
      'UPDATE lists SET sort=(SELECT position FROM structural_list_order WHERE id=lists.id) WHERE id IN (SELECT id FROM structural_list_order); ' +
      'UPDATE lists SET boardId=' + Board + ',swimlaneId=' + Lane +
      IfThen(StandaloneListTitle<>'',',title='+QuotedStr(StandaloneListTitle),'')+' WHERE id IN ('+
      IfThen(RootListMap<>'','SELECT oldId FROM structural_standalone_list WHERE oldId=destId','SELECT id FROM structural_root_lists')+
      '); DROP TABLE structural_list_order; ';
    if RootListMap<>'' then
    begin
      ListStorage:=ScrumRecordTable(Db,'lists',NativeScrumContainers,ListColumn);
      if ListStorage<>'' then
      begin
        ListPatch:='json_set('+IfThen(IsShared(Db),'wl_plain(json('+ListColumn+'))',ListColumn)+',''$.scrumRevision'',1)';
        if IsShared(Db) then
        begin
          ListPatch:='wl_sjson('+ListPatch+',json('+ListColumn+'),''{"scrumRevision":"int"}'')';
          ListPatch:='CASE WHEN typeof('+ListColumn+')=''blob'' THEN jsonb('+ListPatch+') ELSE '+ListPatch+' END';
        end;
        ListSql:=ListSql+'UPDATE '+ListStorage+' SET '+ListColumn+'='+ListPatch+' WHERE json_extract('+
          ListColumn+',''$._id'') IN (SELECT destId FROM structural_standalone_list WHERE oldId=destId) AND json_type('+
          ListColumn+',''$.scrum'')=''object''; ';
      end;
    end;
  end;
  LaneSql := '';
  LaneMapSql := '';
  LaneMoveSql := '';
  if LaneCount > 0 then
  begin
    Stamp := QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now)));
    LaneSort := 'CASE WHEN id IN (' + LaneIds + ') THEN 1 ELSE 0 END';
    if Lane <> QuotedStr('') then
      LaneSort := 'CASE WHEN id IN (' + LaneIds + ') THEN 1 WHEN (sort,id) ' +
        IfThen(Position = 'before', '<', '<=') + ' (SELECT sort,id FROM swimlanes WHERE id=' + Lane + ') THEN 0 ELSE 2 END';
    LaneSql := 'CREATE TEMP TABLE structural_lane_order AS SELECT id,row_number() OVER (ORDER BY ' + LaneSort +
      ',sort,id)-1 AS position FROM swimlanes WHERE (boardId=' + Board + ' AND archived=0) OR id IN (' + LaneIds + '); ' +
      'UPDATE swimlanes SET sort=(SELECT position FROM structural_lane_order WHERE id=swimlanes.id) ' +
      'WHERE id IN (SELECT id FROM structural_lane_order); DROP TABLE structural_lane_order; ';
    if (SwimlaneTitle<>'') and not CrossBoard then LaneSql:='';
    if SwimlaneTitle<>'' then LaneSql:=LaneSql+'UPDATE swimlanes SET title='+QuotedStr(SwimlaneTitle)+
      ' WHERE boardId='+QuotedStr(Source)+' AND id IN ('+LaneIds+'); ';
    if CrossBoard then
    begin
      LaneMapSql := 'CREATE TEMP TABLE structural_lane_lists AS SELECT l.id AS oldId,c.swimlaneId AS laneId,COALESCE(l.swimlaneId,'''')='''' AS sharedList,'+
        'NOT EXISTS(SELECT 1 FROM lists d WHERE COALESCE(l.swimlaneId,'''')<>'''' AND d.boardId='+Board+' AND d.title=l.title AND d.archived=0 AND d.deletedAt IS NULL) AS created,' +
        'COALESCE((SELECT d.id FROM lists d WHERE COALESCE(l.swimlaneId,'''')<>'''' AND d.boardId='+Board+' AND d.title=l.title AND d.archived=0 '+
        'AND d.deletedAt IS NULL ORDER BY d.sort,d.id LIMIT 1),lower(hex(randomblob(12)))) AS newId '+
        'FROM cards c JOIN lists l ON l.id=c.listId WHERE c.boardId=' + QuotedStr(Source) +
        ' AND c.swimlaneId IN (' + LaneIds + ') AND (COALESCE(l.swimlaneId,'''')<>c.swimlaneId OR EXISTS('+
        'SELECT 1 FROM lists d WHERE d.boardId='+Board+' AND d.title=l.title AND d.archived=0 AND d.deletedAt IS NULL)) '+
        'GROUP BY l.id,c.swimlaneId; ' +
        'INSERT INTO lists(id,boardId,swimlaneId,title,type,color,sort,width,starred,collapsed,wip_enabled,wip_value,wip_soft,archived,archivedAt,' +
        'deletedAt,deletedBy,deleteBatchId,createdAt,modifiedAt,updatedAt,scrum_category) SELECT m.newId,' + Board +
        ',m.laneId,l.title,l.type,l.color,l.sort,l.width,l.starred,l.collapsed,l.wip_enabled,l.wip_value,l.wip_soft,l.archived,l.archivedAt,' +
        'l.deletedAt,l.deletedBy,l.deleteBatchId,l.createdAt,l.modifiedAt,l.updatedAt,l.scrum_category FROM structural_lane_lists m JOIN lists l ON l.id=m.oldId '+
        'WHERE NOT EXISTS(SELECT 1 FROM lists d WHERE d.id=m.newId); ';
      ListStorage:=ScrumRecordTable(Db,'lists',NativeScrumContainers,ListColumn);
      if ListStorage<>'' then
        if IsShared(Db) then
        begin
          // The SQL view projects the category, so copy the full metadata from storage.
          ListPatch:='wl_sjson(json_patch(wl_plain(json(dst.'+ListColumn+')), src.patch),json(dst.'+
            ListColumn+'),''{"scrumRevision":"int"}'')';
          LaneMapSql:=LaneMapSql+'UPDATE '+ListStorage+' SET '+ListColumn+
            '=CASE WHEN typeof('+ListColumn+')=''blob'' THEN jsonb(wl_sjson(json_set(wl_plain(json('+ListColumn+
            ')),''$.scrumRevision'',1),json('+ListColumn+'),''{"scrumRevision":"int"}'')) ELSE wl_sjson(json_set(wl_plain(json('+
            ListColumn+')),''$.scrumRevision'',1),json('+ListColumn+'),''{"scrumRevision":"int"}'') END '+
            'WHERE json_extract('+ListColumn+',''$.boardId'')='+QuotedStr(Source)+' AND json_type('+ListColumn+
            ',''$.scrum'')=''object'' AND json_extract('+ListColumn+',''$._id'') IN (SELECT id FROM lists WHERE boardId='+
            QuotedStr(Source)+' AND swimlaneId IN ('+LaneIds+') AND id NOT IN (SELECT oldId FROM structural_lane_lists WHERE NOT created)); '+
            'UPDATE '+ListStorage+' AS dst SET '+ListColumn+
            '=CASE WHEN typeof(dst.'+ListColumn+')=''blob'' THEN jsonb('+ListPatch+') ELSE '+ListPatch+' END '+
            'FROM (SELECT m.newId,json_object(''scrum'',json_extract(s.'+ListColumn+',''$.scrum''),'+
            '''scrumRevision'',CASE WHEN m.sharedList THEN COALESCE(json_extract(s.'+ListColumn+',''$.scrumRevision''),0) ELSE 1 END) AS patch FROM '+
            'structural_lane_lists m JOIN '+ListStorage+' s ON json_extract(s.'+ListColumn+',''$._id'')=m.oldId '+
            'WHERE m.created AND json_type(s.'+ListColumn+',''$.scrum'')=''object'') src WHERE json_extract(dst.'+ListColumn+',''$._id'')=src.newId; ';
        end
        else LaneMapSql:=LaneMapSql+'INSERT INTO '+NativeScrumContainers+'(kind,id,boardId,document) SELECT ''list'',m.newId,'+
          Board+',json_set(s.document,''$._id'',m.newId,''$.boardId'','+Board+',''$.scrumRevision'',CASE WHEN m.sharedList THEN COALESCE(json_extract(s.document,''$.scrumRevision''),0) ELSE 1 END) FROM structural_lane_lists m JOIN '+
          NativeScrumContainers+' s ON s.id=m.oldId AND s.kind=''list'' AND s.boardId='+QuotedStr(Source)+' WHERE m.created; ';
      LaneMoveSql := 'UPDATE swimlanes SET boardId=' + Board + ' WHERE id IN (' + LaneIds + '); ' +
        'UPDATE lists SET archived=1 WHERE boardId='+QuotedStr(Source)+' AND id IN '+
        '(SELECT oldId FROM structural_lane_lists WHERE NOT created) AND swimlaneId IN ('+LaneIds+'); '+
        'UPDATE lists SET boardId=' + Board + ' WHERE boardId=' + QuotedStr(Source) + ' AND swimlaneId IN (' + LaneIds + ') '+
        'AND id NOT IN (SELECT oldId FROM structural_lane_lists WHERE NOT created); ' +
        'UPDATE cards SET boardId=' + Board + ',listId=COALESCE((SELECT newId FROM structural_lane_lists WHERE oldId=cards.listId ' +
        'AND laneId=cards.swimlaneId),listId),swimlaneId=COALESCE((SELECT d.swimlaneId FROM structural_lane_lists m '+
        'JOIN lists d ON d.id=m.newId WHERE m.oldId=cards.listId AND m.laneId=cards.swimlaneId AND NOT m.created '+
        'AND d.swimlaneId<>''''),swimlaneId) WHERE id IN (SELECT id FROM structural_lane_cards); ' +
        'INSERT INTO swimlanes(id,boardId,title,sort,createdAt) SELECT ' + QuotedStr(NewId) + ',' + QuotedStr(Source) +
        ',''Default'',0,' + Stamp + ' WHERE NOT EXISTS(SELECT 1 FROM swimlanes WHERE boardId=' + QuotedStr(Source) +
        ' AND archived=0); DROP TABLE structural_lane_lists; ';
    end;
  end;
  ContainerMoveSql:='';
  if CrossBoard and not IsShared(Db) and
    (ScrumRecordTable(Db,'lists',NativeScrumContainers,ListColumn)<>'') then
    ContainerMoveSql:='UPDATE '+NativeScrumContainers+' SET boardId='+Board+
      ',document=json_set(document,''$.boardId'','+Board+') WHERE boardId='+QuotedStr(Source)+
      ' AND ((kind=''swimlane'' AND id IN ('+LaneSelection+')) OR (kind=''list'' AND (id IN '+
      '(SELECT id FROM structural_root_lists) OR id IN (SELECT id FROM lists WHERE boardId='+QuotedStr(Source)+
      ' AND swimlaneId IN ('+LaneSelection+'))))); ';
  if CrossBoard and (LaneCount>0) then
    ContainerMoveSql:=RemapSwimlaneScrumSql(Db,QuotedStr(Source),Board,LaneSelection)+ContainerMoveSql;
  Moved := 'cardId IN (SELECT id FROM structural_moving_cards)';
  CrossBoardSql := '';
  if CrossBoard then
    CrossBoardSql := CrossBoardCardScrumSql(Db, QuotedStr(Source), Board) +
      'CREATE TEMP TABLE structural_card_numbers AS SELECT id, (SELECT COALESCE(max(cardNumber),0) FROM cards WHERE boardId=' +
      Board + ')+row_number() OVER (ORDER BY id) AS number FROM structural_moving_cards; ' +
      'UPDATE cards SET cardNumber=(SELECT number FROM structural_card_numbers WHERE structural_card_numbers.id=cards.id), ' +
      'extra_json=json_set(extra_json,''$.watchers'',json((SELECT json_group_array(w.value) ' +
      'FROM json_each(cards.extra_json,''$.watchers'') w JOIN board_members m ON m.userId=w.value AND m.isActive=1 AND m.boardId=' +
      Board + '))) WHERE id IN (SELECT id FROM structural_moving_cards); DROP TABLE structural_card_numbers; ' +
      'CREATE TEMP TABLE structural_source_labels AS SELECT l.cardId,s.name,s.color,s.id FROM card_labels l ' +
      'JOIN board_labels s ON s.id=l.labelId AND s.boardId=' + QuotedStr(Source) +
      ' WHERE l.' + Moved + ' AND COALESCE(s.name,'''')<>''''; ' +
      'INSERT INTO board_labels(boardId,id,name,color) SELECT ' + Board + ',lower(hex(randomblob(3))),name,color FROM (' +
      'SELECT name,color,row_number() OVER (PARTITION BY name ORDER BY id) AS choice FROM structural_source_labels s ' +
      'WHERE NOT EXISTS(SELECT 1 FROM board_labels d WHERE d.boardId=' + Board + ' AND d.name=s.name)) WHERE choice=1 ' +
      'AND (EXISTS(SELECT 1 FROM board_members WHERE boardId=' + Board + ' AND isActive=1 AND isAdmin=1 AND userId=' +
      QuotedStr(UserId) + ') OR EXISTS(SELECT 1 FROM users WHERE isAdmin=1 AND loginDisabled=0 AND id=' + QuotedStr(UserId) + ')); ' +
      'DELETE FROM card_labels WHERE ' + Moved + '; INSERT INTO card_labels(cardId,labelId) ' +
      'SELECT DISTINCT s.cardId,d.id FROM structural_source_labels s JOIN board_labels d ON d.boardId=' + Board +
      ' AND d.id=(SELECT id FROM board_labels WHERE boardId=' + Board + ' AND name=s.name ORDER BY id LIMIT 1); ' +
      'DROP TABLE structural_source_labels; ' +
      'DELETE FROM card_custom_field_values WHERE ' + Moved + ' AND NOT EXISTS(SELECT 1 FROM custom_field_boards ' +
      'WHERE customFieldId=card_custom_field_values.customFieldId AND boardId=' + Board + '); ' +
      'DELETE FROM card_members WHERE ' + Moved + ' AND userId NOT IN (SELECT userId FROM board_members WHERE isActive=1 AND boardId=' + Board + '); ' +
      'DELETE FROM card_assignees WHERE ' + Moved + ' AND userId NOT IN (SELECT userId FROM board_members WHERE isActive=1 AND boardId=' + Board + '); ' +
      'UPDATE card_comments SET boardId=' + Board + ' WHERE ' + Moved + '; ' +
      'UPDATE checklists SET boardId=' + Board + ' WHERE ' + Moved + '; ' +
      'UPDATE checklist_items SET boardId=' + Board + ' WHERE ' + Moved + '; ';
  ActivitiesSql := '';
  if RootCount > 0 then
  begin
    Rows := Db.Query(RootIds);
    for I := 0 to High(Rows) do
      ActivitiesSql := ActivitiesSql + SelectedCardMoveActivitySql(Db, UserId, Source, Target.Get('boardId', ''), Rows[I][0],
        Target.Get('listId', ''), Target.Get('swimlaneId', ''), ReasonValue);
  end;
  Sql := 'BEGIN IMMEDIATE; SELECT CASE WHEN (SELECT count(*) FROM cards WHERE ' + CardScope + ' AND id IN (' + Ids +
    '))=' + IntToStr(Count) + ' AND ' + Capacity +
    IfThen(Anchor <> '', ' AND EXISTS(SELECT 1 FROM cards WHERE ' + Destination + ' AND id=' + Anchor + ')', '') +
    ' AND (SELECT count(*) FROM (' + ListSelection + '))=' + IntToStr(ListCount) +
    ' AND (SELECT count(*) FROM (' + LaneSelection + '))=' + IntToStr(LaneCount) +
    ' AND (SELECT count(*) FROM (' + RootIds + '))=' + IntToStr(RootCount) +
    ' THEN 1 ELSE json(''Move scope changed'') END; ' +
    'CREATE TEMP TABLE structural_root_cards AS ' + RootIds + '; ' +
    'CREATE TEMP TABLE structural_root_lists AS ' + ListSelection + '; ' +
    'CREATE TEMP TABLE structural_lane_cards AS SELECT id FROM cards WHERE boardId=' + QuotedStr(Source) +
    ' AND swimlaneId IN (' + LaneSelection + '); ' +
    'CREATE TEMP TABLE structural_child_cards AS SELECT id FROM cards WHERE boardId=' + QuotedStr(Source) +
    ' AND listId IN (SELECT id FROM structural_root_lists) AND id NOT IN (SELECT id FROM structural_lane_cards); ' +
    'CREATE TEMP TABLE structural_moving_cards AS SELECT id FROM structural_root_cards UNION SELECT id FROM structural_child_cards' +
    IfThen(CrossBoard, ' UNION SELECT id FROM structural_lane_cards', '') + '; ' +
    ChecklistSql +
    'CREATE TEMP TABLE structural_card_order AS SELECT id,row_number() OVER (ORDER BY ' + SortKey + ',sort,id)-1 AS position ' +
    'FROM cards WHERE ((' + Destination + ') OR id IN (SELECT id FROM structural_root_cards)) ' +
    'AND EXISTS(SELECT 1 FROM structural_root_cards); ' +
    RootListMap + ActivitiesSql + CrossBoardSql + LaneMapSql + ContainerMoveSql + LaneSql + ListSql + LaneMoveSql +
    'UPDATE cards SET sort=(SELECT position FROM structural_card_order WHERE structural_card_order.id=cards.id), ' +
    'boardId=' + Board + ',swimlaneId=' + Lane + ',listId=' + ListId + ' WHERE id IN (SELECT id FROM structural_card_order); ' +
    'UPDATE cards SET boardId=' + Board + ',swimlaneId=' + Lane + ' WHERE id IN (SELECT id FROM structural_child_cards); ' + RootListCardSql +
    IfThen(MoveReason <> nil, 'UPDATE cards SET extra_json=json_set(extra_json,''$.lastMoveReason'',' +
      QuotedStr(ReasonValue) + ') WHERE id IN (SELECT id FROM structural_root_cards); ', '') +
    'UPDATE attachments SET boardId=' + Board + ',swimlaneId=(SELECT swimlaneId FROM cards WHERE id=attachments.cardId)' +
    ',listId=(SELECT listId FROM cards WHERE id=attachments.cardId) WHERE ' + Moved + '; ' +
    'DROP TABLE structural_lane_cards; DROP TABLE structural_root_lists; ' +
    'DROP TABLE structural_card_order; DROP TABLE structural_moving_cards; DROP TABLE structural_child_cards; DROP TABLE structural_root_cards; COMMIT;';
  if not Db.Exec(Sql) then
  begin
    Db.Exec('ROLLBACK;');
    Exit(Failure(409, 'move-conflict'));
  end;
  Answer := '{"result":{"moved":' + IntToStr(RootCount + ListCount + LaneCount + ChecklistCount) +
    IfThen(ChecklistCard <> '', ',"cardId":"' + StringToJSONString(ChecklistCard) + '"', '') + '}}';
  Result := 200;
end;


function MoveCardToAnotherBoard(Db: TWLDb; const UserId, Source, CardId, Destination, LaneId, ListId,
  Reason: string; out Error: string): Integer;
var Args: TJSONArray; Reply: TJSONData; MoveReason: string;
begin
  MoveReason := Trim(Reason);
  if (Pos(#0, MoveReason) > 0) or (Length(MoveReason) > 4096) then
  begin Error := 'Invalid move reason'; Exit(400); end;
  Args := TJSONArray.Create;
  try
    Args.Add(Source);
    Args.Add(TJSONArray.Create([TJSONObject.Create(['kind', 'card', 'id', CardId])]));
    Args.Add(TJSONObject.Create(['boardId', Destination, 'swimlaneId', LaneId, 'listId', ListId]));
    Result := MoveSelectedBoardCards(Db, UserId, Args, Error, '', @MoveReason);
    if Result <> 200 then
    begin
      Reply := GetJSON(Error);
      try Error := TJSONObject(Reply).Get('reason', 'Could not move card'); finally Reply.Free; end;
    end;
  finally Args.Free; end;
end;

function MoveStandaloneList(Db:TWLDb; const UserId:string; Args:TJSONData; out Answer:string):Integer;
var ListId,TargetBoard,SourceBoard,Lane,Neighbor,Position,Title:string; Rows:TWLRows;
  Selection:TJSONArray; I:Integer;
begin
  Answer:='{"error":"Match.Error","reason":"Invalid list move arguments"}';
  Result:=400;
  if not (Args is TJSONArray) or (Args.Count<3) or (Args.Count>6) then Exit;
  for I:=0 to Args.Count-1 do
  begin
    if (I>=3) and (Args.Items[I].JSONType=jtNull) then Continue;
    if not (Args.Items[I] is TJSONString) or (Pos(#0,Args.Items[I].AsString)>0) then Exit;
  end;
  ListId:=Args.Items[0].AsString;
  TargetBoard:=Args.Items[1].AsString;
  Lane:=Args.Items[2].AsString;
  Rows:=Db.Query('SELECT boardId,title,COALESCE(swimlaneId,'''') FROM lists WHERE archived=0 AND deletedAt IS NULL AND id='+QuotedStr(ListId));
  if Length(Rows)<>1 then begin Answer:='{"error":"list-not-found"}'; Exit(404); end;
  SourceBoard:=Rows[0][0];
  if not BoardCanWrite(Db,UserId,SourceBoard) or not BoardCanWrite(Db,UserId,TargetBoard) or
     AssignedOnlyMember(Db,UserId,SourceBoard) then
  begin Answer:='{"error":"not-authorized"}'; Exit(403); end;
  Title:=Rows[0][1];
  if (Args.Count>5) and (Args.Items[5] is TJSONString) and (Trim(Args.Items[5].AsString)<>'') then
    Title:=Trim(Args.Items[5].AsString);
  if (Title='') or (Length(Title)>1000) then Exit;
  if (Lane='') and (SourceBoard=TargetBoard) then Lane:=Rows[0][2];
  if Lane='' then
  begin
    Rows:=Db.Query('SELECT id FROM swimlanes WHERE boardId='+QuotedStr(TargetBoard)+' AND archived=0 ORDER BY sort,id LIMIT 1;');
    if Length(Rows)<>1 then Exit;
    Lane:=Rows[0][0];
  end;
  Neighbor:=''; Position:='';
  if (Args.Count>3) and (Args.Items[3] is TJSONString) then Neighbor:=Args.Items[3].AsString;
  if (Args.Count>4) and (Args.Items[4] is TJSONString) then
    if (Args.Items[4].AsString='left') or (Args.Items[4].AsString='before') then Position:='before' else Position:='after';
  Selection:=TJSONArray.Create([SourceBoard,TJSONArray.Create([TJSONObject.Create(['kind','list','id',ListId])]),
    TJSONObject.Create(['boardId',TargetBoard,'swimlaneId',Lane,'listId',Neighbor,'position',Position])]);
  try Result:=MoveSelectedBoardCards(Db,UserId,Selection,Answer,'',nil,Title);
  finally Selection.Free; end;
end;

function MoveStandaloneSwimlane(Db:TWLDb; const UserId:string; Args:TJSONData; out Answer:string):Integer;
var LaneId,TargetBoard,SourceBoard,Title:string; Rows:TWLRows; Selection:TJSONArray; Value:TJSONData;
begin
  Answer:='{"error":"Match.Error","reason":"Expected swimlane and destination board IDs"}';
  Result:=400;
  if not (Args is TJSONArray) or (Args.Count<2) or (Args.Count>5) or
    not (Args.Items[0] is TJSONString) or not (Args.Items[1] is TJSONString) then Exit;
  LaneId:=Args.Items[0].AsString;
  TargetBoard:=Args.Items[1].AsString;
  Title:='';
  if Args.Count=5 then
  begin
    Value:=Args.Items[4];
    if not (Value is TJSONString) and (Value.JSONType<>jtNull) then Exit;
    if Value is TJSONString then Title:=Trim(Value.AsString);
  end;
  if (LaneId='') or (TargetBoard='') or (Pos(#0,LaneId)>0) or (Pos(#0,TargetBoard)>0) or (Pos(#0,Title)>0) then Exit;
  Rows:=Db.Query('SELECT boardId FROM swimlanes WHERE archived=0 AND id='+QuotedStr(LaneId));
  if Length(Rows)<>1 then
  begin
    Answer:='{"error":"not-found","reason":"Swimlane not found"}';
    Exit(404);
  end;
  SourceBoard:=Rows[0][0];
  if AssignedOnlyMember(Db,UserId,SourceBoard) then
  begin
    Answer:='{"error":"not-authorized","reason":"Cannot move this swimlane"}';
    Exit(403);
  end;
  if (SourceBoard=TargetBoard) and (Title='') then
  begin
    if not BoardCanWrite(Db,UserId,SourceBoard) then
    begin
      Answer:='{"error":"not-authorized","reason":"Cannot move this swimlane"}';
      Exit(403);
    end;
    Answer:='{"result":true}';
    Exit(200);
  end;
  Selection:=TJSONArray.Create([SourceBoard,TJSONArray.Create([TJSONObject.Create(['kind','swimlane','id',LaneId])]),
    TJSONObject.Create(['boardId',TargetBoard])]);
  try
    Result:=MoveSelectedBoardCards(Db,UserId,Selection,Answer,Title);
    if Result=200 then Answer:='{"result":true}';
  finally Selection.Free; end;
end;

function ImportScrumTransfer(Db:TWLDb; const UserId:string; Args:TJSONArray; out Answer:string;
  NativeCards:TJSONObject; NativeLists:TJSONObject; NativeFields:TJSONObject; NativeSql:PAnsiString):Integer;
var BoardId,SourceBoard,FormatName,Tbl,Col,Kind,Key,Collection,NativeTable,WriteSql,Guard,RecordScope,ReadSql:string;
  FileData,Transfer,Options,Summary,Group,SprintMap,ReleaseMap,SprintStates,SprintActions,ReleaseActions,CardMap,HistoryBefore,HistoryAfter,SprintSkipReasons,StartSnapshots:TJSONObject;
  Incoming,Existing,Created,Matched,Skipped,NewSprints:TJSONArray;
  Data,Parsed:TJSONData; Rows:TWLRows; Row:TWLRow;
  Decisions:TScrumMergeDecisions; Decision:TScrumMergeDecision;
  Ids,ListGuards:TStringList; Item,RefMap:TJSONObject; TargetId,SkipReason,RolloverId:string; I:Integer; Shared,DryRun:Boolean; Policy:TFieldPolicy;

  function Fail(Code:Integer; const Error,Reason:string):Integer;
  var Body:TJSONObject;
  begin
    Body:=TJSONObject.Create(['error',Error,'reason',Reason]);
    try Answer:=Body.AsJSON; finally Body.Free; end;
    Result:=Code;
  end;

  function ReadTimestamp(V:TJSONData; out Stamp:TDateTime):Boolean;
  begin
    if V is TJSONObject then V:=TJSONObject(V).Find('$date');
    Result:=(V is TJSONString) and TryISO8601ToDate(V.AsString,Stamp,True);
  end;

  function CompatibleSnapshots(First,Second:TJSONObject):Boolean;
  var Field:string; Left,Right:TJSONData;
  begin
    for Field in ['unit','estimateSource','estimateCustomFieldId','completionPolicy'] do
    begin
      Left:=First.Find(Field);
      Right:=Second.Find(Field);
      if (Left<>nil) and (Left.JSONType=jtNull) then Left:=nil;
      if (Right<>nil) and (Right.JSONType=jtNull) then Right:=nil;
      if (Left=nil)<>(Right=nil) then Exit(False);
      if (Left<>nil) and (Left.AsJSON<>Right.AsJSON) then Exit(False);
    end;
    Result:=True;
  end;

  function ValidSprintLifecycle(Sprint:TJSONObject):Boolean;
  var StartSnap,CloseSnap,StartedValue,CompletedValue,CancelledValue:TJSONData;
    State,Reason:string; Started,Completed,Cancelled,Stamp:TDateTime;

    function ReadOptionalDate(Value:TJSONData; out Date:TDateTime):Boolean;
    begin
      Date:=0;
      Result:=(Value=nil) or ReadTimestamp(Value,Date);
    end;


  begin
    Result:=False;
    State:=Sprint.Get('state','');
    if (State<>'planned') and (State<>'active') and (State<>'closed') and (State<>'cancelled') then Exit;
    Reason:=Trim(Sprint.Get('cancellationReason',''));
    StartSnap:=Sprint.Find('startSnapshot');
    CloseSnap:=Sprint.Find('closeSnapshot');
    StartedValue:=Sprint.Find('startedAt');
    CompletedValue:=Sprint.Find('completedAt');
    CancelledValue:=Sprint.Find('cancelledAt');
    if not ReadOptionalDate(StartedValue,Started) or not ReadOptionalDate(CompletedValue,Completed) or
      not ReadOptionalDate(CancelledValue,Cancelled) then Exit;
    if ((StartSnap<>nil)<>(StartedValue<>nil)) or
      ((State='planned') and (StartedValue<>nil)) or
      (((State='active') or (State='closed')) and (StartedValue=nil)) or
      ((State='closed')<>((CloseSnap<>nil) and (CompletedValue<>nil))) or
      ((State<>'closed') and ((CloseSnap<>nil) or (CompletedValue<>nil))) or
      ((State='cancelled')<>((CancelledValue<>nil) and (Reason<>''))) or
      ((State<>'cancelled') and ((CancelledValue<>nil) or (Reason<>''))) then Exit;
    if StartSnap<>nil then
      if not (StartSnap is TJSONObject) or not ReadTimestamp(TJSONObject(StartSnap).Find('at'),Stamp) or
        (Abs(Stamp-Started)>0.5/MSecsPerDay) then Exit;
    if CloseSnap<>nil then
    begin
      if not (CloseSnap is TJSONObject) or not ReadTimestamp(TJSONObject(CloseSnap).Find('at'),Stamp) or
        (Abs(Stamp-Completed)>0.5/MSecsPerDay) or (Completed<Started) then Exit;
      if not CompatibleSnapshots(TJSONObject(StartSnap),TJSONObject(CloseSnap)) then Exit;
    end;
    if (StartedValue<>nil) and (CancelledValue<>nil) and (Cancelled<Started) then Exit;
    Result:=True;
  end;

  function ValidRolloverChains(Sprints:TJSONArray):Boolean;
  var ById:TStringList; State:array of Byte; Path:array of Integer;
    J,Current,Depth:Integer; Target:string; Ref:TJSONData;
  begin
    Result:=False;
    ById:=TStringList.Create;
    try
      ById.Sorted:=True;
      ById.CaseSensitive:=True;
      SetLength(State,Sprints.Count);
      SetLength(Path,Sprints.Count);
      for J:=0 to Sprints.Count-1 do
        ById.AddObject(Sprints.Objects[J].Get('_id',''),TObject(PtrInt(J)));
      for J:=0 to Sprints.Count-1 do
      begin
        Current:=J;
        Depth:=0;
        while State[Current]<>2 do
        begin
          if State[Current]=1 then Exit;
          State[Current]:=1;
          Path[Depth]:=Current;
          Inc(Depth);
          Ref:=Sprints.Objects[Current].Find('rolloverSprintId');
          if (Ref=nil) or (Ref.JSONType=jtNull) then Break;
          if not (Ref is TJSONString) then Exit;
          Target:=Ref.AsString;
          if (Sprints.Objects[Current].Get('state','')<>'closed') or not ById.Find(Target,Current) then Exit;
          Current:=PtrInt(ById.Objects[Current]);
        end;
        while Depth>0 do
        begin
          Dec(Depth);
          State[Path[Depth]]:=2;
        end;
      end;
      Result:=True;
    finally ById.Free; end;
  end;

  procedure AddHistory(const Kind,Id:string; Before,After:TJSONData);
  var Snapshot:TJSONData;
    procedure AddSide(Side:TJSONObject; Value:TJSONData);
    begin
      if Value=nil then Snapshot:=TJSONNull.Create else Snapshot:=Value.Clone;
      Side.Arrays['records'].Add(TJSONObject.Create(['type',Kind,'id',Id,'document',Snapshot]));
    end;
  begin
    AddSide(HistoryBefore,Before);
    AddSide(HistoryAfter,After);
  end;

  procedure StageRecord(Doc:TJSONObject; const Id,Hints:string);
  var Snapshot:TJSONObject; HistoryKind:string;
  begin
    HistoryKind:='';
    case Collection of
      'scrumSprints': HistoryKind:='scrum-sprint';
      'scrumReleases': HistoryKind:='scrum-release';
      'scrumEvents': HistoryKind:='scrum-event';
    end;
    if HistoryKind<>'' then
    begin
      Snapshot:=TJSONObject(Doc.Clone);
      try
        StripScrumPlanningRuntime(Snapshot);
        FormatRecordDates(Snapshot);
        AddHistory(HistoryKind,Id,nil,Snapshot);
      finally Snapshot.Free; end;
    end;
    if Collection='scrumDailySnapshots' then
    begin
      if HistoryAfter.Find('dailyObservations')=nil then HistoryAfter.Add('dailyObservations',TJSONArray.Create);
      HistoryAfter.Arrays['dailyObservations'].Add(Doc.Clone);
    end;
    if Shared then WriteSql:=WriteSql+InsertDocSql(Db,Collection,Doc,Hints)
    else WriteSql:=WriteSql+'CREATE TABLE IF NOT EXISTS '+NativeTable+
      '(id TEXT PRIMARY KEY,boardId TEXT NOT NULL,document TEXT NOT NULL CHECK(json_valid(document))); '+
      'INSERT INTO '+NativeTable+'(id,boardId,document) VALUES('+QuotedStr(Id)+','+
      QuotedStr(BoardId)+','+QuotedStr(Doc.AsJSON)+'); ';
  end;

  procedure AddLoss(const Path,Id,Why:string); forward;

  function DestinationEstimateField(const SourceId:string):string;
  var Fields:TJSONData; Field:TJSONObject; Matches:TWLRows; J,Count:Integer;
    Name,Scope,ById,ByName,Condition:string;
  begin
    Result:='';
    if SourceId='' then Exit;
    if NativeSql<>nil then Exit(NativeFields.Get(SourceId,''));
    Scope:=' FROM custom_fields f JOIN custom_field_boards b ON b.customFieldId=f.id WHERE b.boardId='+
      QuotedStr(BoardId)+' AND f.type=''number''';
    ById:=Scope+' AND f.id='+QuotedStr(SourceId);
    ByName:='';
    Matches:=Db.Query('SELECT f.id'+ById);
    if (Length(Matches)=0) and (FileData<>Transfer) then
    begin
      Fields:=FileData.Find('customFields');
      if not (Fields is TJSONArray) then Exit;
      Name:='';
      for J:=0 to Fields.Count-1 do
        if Fields.Items[J] is TJSONObject then
        begin
          Field:=TJSONObject(Fields.Items[J]);
          if (Field.Get('_id','')=SourceId) and (Field.Get('type','')='number') then
          begin
            Name:=Trim(Field.Get('name',''));
            Break;
          end;
        end;
      if Name='' then Exit;
      Count:=0;
      for J:=0 to Fields.Count-1 do
        if Fields.Items[J] is TJSONObject then
        begin
          Field:=TJSONObject(Fields.Items[J]);
          if (Field.Get('type','')='number') and (Trim(Field.Get('name',''))=Name) then Inc(Count);
        end;
      if Count<>1 then Exit;
      ByName:=Scope+' AND trim(f.name)='+QuotedStr(Name);
      Matches:=Db.Query('SELECT f.id'+ByName+' LIMIT 2');
    end;
    if Length(Matches)<>1 then Exit;
    Result:=Matches[0][0];
    if not DryRun then
    begin
      Condition:='EXISTS(SELECT 1'+ById+')';
      if ByName<>'' then Condition:='NOT EXISTS(SELECT 1'+ById+') AND (SELECT count(*)'+ByName+
        ')=1 AND EXISTS(SELECT 1'+ByName+' AND f.id='+QuotedStr(Result)+')';
      ListGuards.Add('SELECT CASE WHEN '+Condition+' THEN 1 ELSE json(''Scrum estimate field changed'') END;');
    end;
  end;

  function MissingSnapshotEstimateField(Sprint:TJSONObject):Boolean;
  var Field:string; Data:TJSONData; Snapshot:TJSONObject;
  begin
    for Field in ['startSnapshot','closeSnapshot'] do
    begin
      Data:=Sprint.Find(Field);
      if not (Data is TJSONObject) then Continue;
      Snapshot:=TJSONObject(Data);
      if (Snapshot.Get('estimateSource','')='customField') and
        (DestinationEstimateField(Snapshot.Get('estimateCustomFieldId',''))='') then Exit(True);
    end;
    Result:=False;
  end;

  function ImportSnapshot(Source:TJSONObject; const Path:string):TJSONObject;
  var Items,SourceLists:TJSONData; RowsForList:TWLRows; Entry,NewEntry,SourceList:TJSONObject;
    Cards:TJSONArray; CardId,ListId,TargetCard,TargetList,Title,Field,ListScope,IdLookup,ListLookup,ListGuard:string;
    Stamp:TDateTime; Estimate:TJSONData; J,K,N,NameCount,Missing:Integer; Total:Double;
  begin
    Items:=Source.Find('at');
    if Items is TJSONObject then Items:=TJSONObject(Items).Find('$date');
    if not (Items is TJSONString) or not TryISO8601ToDate(Items.AsString,Stamp,True) then
      raise EConvertError.Create('Invalid Scrum snapshot date');
    Items:=Source.Find('cards');
    if not (Items is TJSONArray) or (Items.Count>10000) then raise EConvertError.Create('Invalid Scrum snapshot cards');
    Result:=TJSONObject.Create(['at',DateTimeToUnix(Stamp,True)*1000+MilliSecondOf(Stamp)]);
    try
      for Field in ['unit','estimateSource','completionPolicy','workingDays','partial'] do
        if Source.Find(Field)<>nil then Result.Add(Field,Source.Find(Field).Clone);
      Field:=DestinationEstimateField(Source.Get('estimateCustomFieldId',''));
      if (Source.Get('estimateSource','')='customField') and (Field='') then
        raise EConvertError.Create('The snapshot estimate field is unavailable');
      if Field<>'' then Result.Add('estimateCustomFieldId',Field);
      Cards:=TJSONArray.Create;
      Result.Add('cards',Cards);
      Missing:=0; Total:=0;
      SourceLists:=FileData.Find('lists');
      ListScope:=' FROM lists WHERE deletedAt IS NULL AND boardId='+QuotedStr(BoardId);
      for J:=0 to Items.Count-1 do
      begin
        if not (Items.Items[J] is TJSONObject) then raise EConvertError.Create('Invalid Scrum snapshot card');
        Entry:=TJSONObject(Items.Items[J]);
        CardId:=Entry.Get('cardId','');
        ListId:=Entry.Get('listId','');
        TargetCard:=CardMap.Get(CardId,'');
        TargetList:='';
        if NativeSql<>nil then TargetList:=NativeLists.Get(ListId,'')
        else if TargetCard<>'' then
        begin
          IdLookup:=ListScope+' AND id='+QuotedStr(ListId);
          ListLookup:=IdLookup;
          RowsForList:=Db.Query('SELECT id'+ListLookup);
          if (Length(RowsForList)=0) and (FileData<>Transfer) and (SourceLists is TJSONArray) then
            for K:=0 to SourceLists.Count-1 do
              if SourceLists.Items[K] is TJSONObject then
              begin
                SourceList:=TJSONObject(SourceLists.Items[K]);
                if SourceList.Get('_id','')<>ListId then Continue;
                Title:=Trim(SourceList.Get('title',''));
                if Title<>'' then
                begin
                  NameCount:=0;
                  for N:=0 to SourceLists.Count-1 do
                    if (SourceLists.Items[N] is TJSONObject) and
                      (Trim(TJSONObject(SourceLists.Items[N]).Get('title',''))=Title) then Inc(NameCount);
                  if NameCount<>1 then Break;
                  ListLookup:=ListScope+' AND trim(title)='+QuotedStr(Title);
                  RowsForList:=Db.Query('SELECT id'+ListLookup+' LIMIT 2');
                end;
                Break;
              end;
          if Length(RowsForList)=1 then
          begin
            TargetList:=RowsForList[0][0];
            if not DryRun then
            begin
              ListGuard:='(SELECT count(*)'+ListLookup+')=1 AND EXISTS(SELECT 1'+
                ListLookup+' AND id='+QuotedStr(TargetList)+')';
              if ListLookup<>IdLookup then ListGuard:=ListGuard+' AND NOT EXISTS(SELECT 1'+IdLookup+')';
              ListGuards.Add('SELECT CASE WHEN '+ListGuard+' THEN 1 ELSE json(''Scrum snapshot list changed'') END;');
            end;
          end;
        end;
        if (TargetCard='') or (TargetList='') then
        begin
          Result.Booleans['partial']:=True;
          if TargetCard='' then AddLoss(Path+'.cards',CardId,'not-transferred')
          else AddLoss(Path,CardId,'card-not-matched');
          Continue;
        end;
        NewEntry:=TJSONObject.Create(['cardId',TargetCard,'listId',TargetList,
          'done',Entry.Get('done',False),'archived',Entry.Get('archived',False)]);
        Cards.Add(NewEntry);
        Estimate:=Entry.Find('estimate');
        if (Estimate=nil) or (Estimate.JSONType=jtNull) then
        begin
          Inc(Missing);
          NewEntry.Add('estimate',TJSONNull.Create);
        end
        else
        begin
          if not (Estimate is TJSONNumber) or IsNan(Estimate.AsFloat) or IsInfinite(Estimate.AsFloat) or
            (Estimate.AsFloat<0) then raise EConvertError.Create('Invalid Scrum snapshot estimate');
          Total:=Total+Estimate.AsFloat;
          NewEntry.Add('estimate',Estimate.Clone);
        end;
      end;
      Result.Add('totalEstimate',Total);
      Result.Add('missingEstimates',Missing);
    except Result.Free; raise; end;
  end;

  procedure StagePlanningRecord(Source:TJSONObject; const Id:string);
  const Hints='{"createdAt":"date","updatedAt":"date","plannedStart":"date","plannedEnd":"date","revision":"int","startedAt":"date","completedAt":"date","cancelledAt":"date","releasedAt":"date","startSnapshot":{"at":"date"},"closeSnapshot":{"at":"date"}}';
  var Doc:TJSONObject; V:TJSONData; Field,State,Ref:string; Stamp:TDateTime; NowMs,StartMs,EndMs,Millis:Int64;
  begin
    State:=Source.Get('state','');
    if (State<>'planned') and (State<>'active') and (State<>'closed') and
      (State<>'cancelled') and (State<>'released') then raise EConvertError.Create('Invalid planning state');
    NowMs:=DateTimeToUnix(Now,False)*1000;
    StartMs:=Low(Int64); EndMs:=High(Int64);
    Doc:=TJSONObject.Create(['_id',Id,'boardId',BoardId,'state',State,'name',Trim(Source.Get('name','')),
      'revision',1,'incarnation',NewId,'createdBy',UserId,'updatedBy',UserId,'createdAt',NowMs,'updatedAt',NowMs]);
    try
      for Field in ['goal','notes','capacity','capacityUnit','cancellationReason'] do
      begin
        V:=Source.Find(Field);
        if (V=nil) or (V.JSONType=jtNull) then Continue;
        if Field='capacity' then
        begin
          if not (V is TJSONNumber) or IsNan(V.AsFloat) or IsInfinite(V.AsFloat) or
            (V.AsFloat<0) or (V.AsFloat>1000000000000) then raise EConvertError.Create('Invalid sprint capacity');
        end
        else if not (V is TJSONString) or (Length(V.AsString)>10000) or (Pos(#0,V.AsString)>0) then
          raise EConvertError.Create('Invalid Scrum planning text');
        Doc.Add(Field,V.Clone);
      end;
      for Field in ['plannedStart','plannedEnd','startedAt','completedAt','cancelledAt','releasedAt'] do
      begin
        V:=Source.Find(Field);
        if (V=nil) or (V.JSONType=jtNull) then Continue;
        if V is TJSONObject then V:=TJSONObject(V).Find('$date');
        if not (V is TJSONString) or not TryISO8601ToDate(V.AsString,Stamp,True) then
          raise EConvertError.Create('Invalid Scrum planning date');
        Millis:=DateTimeToUnix(Stamp,True)*1000+MilliSecondOf(Stamp);
        if Field='plannedStart' then StartMs:=Millis;
        if Field='plannedEnd' then EndMs:=Millis;
        Doc.Add(Field,Millis);
      end;
      if StartMs>EndMs then raise EConvertError.Create('Scrum plan ends before it starts');
      for Field in ['startSnapshot','closeSnapshot'] do
      begin
        V:=Source.Find(Field);
        if V=nil then Continue;
        if not (V is TJSONObject) then raise EConvertError.Create('Invalid Scrum snapshot');
        Doc.Add(Field,ImportSnapshot(TJSONObject(V),'sprints.'+Source.Get('_id','')+'.'+Field));
      end;
      Ref:=SprintMap.Get(Source.Get('rolloverSprintId',''),'');
      if Ref<>'' then Doc.Add('rolloverSprintId',Ref);
      Doc.Add('provenance',ScrumRecordProvenance(Source,SourceBoard));
      StageRecord(Doc,Id,Hints);
    finally Doc.Free; end;
  end;

  procedure AddLoss(const Path,Id,Why:string);
  begin
    if Summary.Arrays['losses'].Count<10000 then
      Summary.Arrays['losses'].Add(TJSONObject.Create(['path',Path,'sourceId',Id,'reason',Why]))
    else Summary.Booleans['truncated']:=True;
  end;

  function ReadSourceLosses(Value:TJSONData):Boolean;
  var J:Integer; Loss:TJSONObject; Path,Id,Reason:string;
  begin
    if (Value=nil) or (Value.JSONType=jtNull) then Exit(True);
    if not (Value is TJSONArray) or (Value.Count>10000) then Exit(False);
    for J:=0 to Value.Count-1 do
    begin
      if not (Value.Items[J] is TJSONObject) then Exit(False);
      Loss:=TJSONObject(Value.Items[J]);
      if not (Loss.Find('path') is TJSONString) or not (Loss.Find('sourceId') is TJSONString) or
        not (Loss.Find('reason') is TJSONString) then Exit(False);
      Path:=Loss.Get('path',''); Id:=Loss.Get('sourceId',''); Reason:=Loss.Get('reason','');
      if (Path='') or (Length(Path)>1000) or (Pos(#0,Path)>0) or
        (Id='') or (Length(Id)>200) or (Pos(#0,Id)>0) then Exit(False);
      case Reason of
        'not-transferred','card-or-list-not-exported','card-not-exported','estimate-field-not-exported',
        'card-not-matched','card-ambiguous','card-on-another-board','record-ambiguous',
        'record-not-imported','sprint-finished': AddLoss(Path,Id,Reason);
        else Exit(False);
      end;
    end;
    Result:=True;
  end;

  function PlanEvent(Source:TJSONObject):Boolean;
  const Hints='{"createdAt":"date","updatedAt":"date","startsAt":"date","revision":"int"}';
  var Doc:TJSONObject; V:TJSONData; FollowUps:TJSONArray;
    Id,SourceId,SprintId,EventKind,CardId,TargetCard:string; Stamp:TDateTime; NowMs:Int64; J:Integer;
  begin
    SourceId:=Source.Get('_id','');
    SprintId:=SprintMap.Get(Source.Get('sprintId',''),'');
    Result:=SprintId<>'';
    if not Result then
    begin
      AddLoss('events.'+SourceId,SourceId,'record-not-imported');
      Exit;
    end;
    EventKind:=Source.Get('kind','');
    if (EventKind<>'planning') and (EventKind<>'daily') and
      (EventKind<>'review') and (EventKind<>'retrospective') then
      raise EConvertError.Create('Invalid Scrum event kind');
    V:=Source.Find('startsAt');
    if V is TJSONObject then V:=TJSONObject(V).Find('$date');
    if not (V is TJSONString) or not TryISO8601ToDate(V.AsString,Stamp,True) then
      raise EConvertError.Create('Invalid Scrum event date');
    NowMs:=DateTimeToUnix(Now,False)*1000;
    Id:=NewId;
    Doc:=TJSONObject.Create(['_id',Id,'boardId',BoardId,'sprintId',SprintId,'kind',EventKind,
      'startsAt',DateTimeToUnix(Stamp,True)*1000+MilliSecondOf(Stamp),'revision',1,'incarnation',NewId,
      'createdBy',UserId,'updatedBy',UserId,'createdAt',NowMs,'updatedAt',NowMs]);
    try
      V:=Source.Find('timeboxMinutes');
      if (V<>nil) and (V.JSONType<>jtNull) then
      begin
        if not (V is TJSONNumber) or IsNan(V.AsFloat) or (V.AsFloat<0) or (V.AsFloat>10080) then
          raise EConvertError.Create('Invalid Scrum event timebox');
        Doc.Add('timeboxMinutes',V.Clone);
      end;
      V:=Source.Find('notes');
      if (V<>nil) and (V.JSONType<>jtNull) then
      begin
        if not (V is TJSONString) or (Length(UTF8Decode(V.AsString))>10000) or (Pos(#0,V.AsString)>0) then
          raise EConvertError.Create('Invalid Scrum event notes');
        Doc.Add('notes',V.Clone);
      end;
      V:=Source.Find('followUpCardIds');
      if V is TJSONArray then
      begin
        FollowUps:=TJSONArray.Create;
        Doc.Add('followUpCardIds',FollowUps);
        for J:=0 to V.Count-1 do
        begin
          CardId:=V.Items[J].AsString;
          TargetCard:=CardMap.Get(CardId,'');
          if TargetCard='' then AddLoss('events.'+SourceId+'.followUpCardIds',CardId,'not-transferred')
          else FollowUps.Add(TargetCard);
        end;
      end;
      if not DryRun then
      begin
        Doc.Add('provenance',ScrumRecordProvenance(Source,SourceBoard));
        StageRecord(Doc,Id,Hints);
      end;
    finally Doc.Free; end;
  end;

  function ReferenceLoss(Actions:TJSONObject; const Id:string):string;
  begin
    if (Actions=SprintActions) and (SprintSkipReasons.Find(Id)<>nil) then
      Exit(SprintSkipReasons.Get(Id,'record-not-imported'));
    if Actions.Get(Id,-1)=Ord(smaSkip) then Result:='record-ambiguous'
    else Result:='record-not-imported';
  end;

  function PlanObservations(Entries:TJSONArray):string;
  const Hints='{"startedAt":"date","capturedAt":"date","snapshot":{"at":"date"}}';
  var Seen:TStringList; Entry,Snap,Doc,Remapped:TJSONObject; StartSnap:TJSONData; V:TJSONData; J,Count:Integer;
    StartMs,CaptureMs:Int64;
    SprintId,Day,ObservationKey,FieldId,Id,TargetSprint,Path:string; Started,Captured,SnapshotAt,SprintStart:TDateTime;


  begin
    Result:='Invalid daily observation';
    Seen:=TStringList.Create;
    try
      Seen.CaseSensitive:=True;
      Seen.Sorted:=True;
      Count:=0;
      if Entries<>nil then for J:=0 to Entries.Count-1 do
      begin
        if not (Entries.Items[J] is TJSONObject) then Exit;
        Entry:=Entries.Objects[J];
        SprintId:=Entry.Get('sprintId','');
        Day:=Entry.Get('day','');
        V:=Entry.Find('snapshot');
        if (SprintActions.Find(SprintId)=nil) or not (V is TJSONObject) or
          (Entry.Get('consistency','')<>'observed') or not ReadTimestamp(Entry.Find('startedAt'),Started) or
          not ReadTimestamp(Entry.Find('capturedAt'),Captured) then Exit;
        Snap:=TJSONObject(V);
        if not ReadTimestamp(Snap.Find('at'),SnapshotAt) or (Started>Captured) or
          (Abs(SnapshotAt-Captured)>0.5/MSecsPerDay) or (Day<>FormatDateTime('yyyy-mm-dd',Captured)) then Exit;
        StartSnap:=StartSnapshots.Find(SprintId);
        if (StartSnap is TJSONObject) and ReadTimestamp(TJSONObject(StartSnap).Find('at'),SprintStart) and
          (Abs(SprintStart-Started)<=0.5/MSecsPerDay) and
          not CompatibleSnapshots(TJSONObject(StartSnap),Snap) then Exit('Incompatible daily snapshot settings');
        ObservationKey:=SprintId+#0+DateToISO8601(Started,True)+#0+Day;
        if Seen.IndexOf(ObservationKey)>=0 then Exit('Duplicate daily observation');
        Seen.Add(ObservationKey);
        if SprintActions.Get(SprintId,-1)<>Ord(smaCreate) then Continue;
        FieldId:=Snap.Get('estimateCustomFieldId','');
        if (Snap.Get('estimateSource','')='customField') and (DestinationEstimateField(FieldId)='') then
        begin
          if Summary.Arrays['losses'].Count<10000 then
            Summary.Arrays['losses'].Add(TJSONObject.Create(['path','dailyObservations.'+SprintId+'.'+Day,
              'sourceId',SprintId,'reason','record-not-imported']))
          else Summary.Booleans['truncated']:=True;
          Continue;
        end;
        Path:='dailyObservations.'+SprintId+'.'+Day;
        Remapped:=ImportSnapshot(Snap,Path);
        try
          if not DryRun then
          begin
            TargetSprint:=SprintMap.Get(SprintId,'');
            StartMs:=DateTimeToUnix(Started,True)*1000+MilliSecondOf(Started);
            CaptureMs:=DateTimeToUnix(Captured,True)*1000+MilliSecondOf(Captured);
            V:=JsonDate(StartMs);
            try Id:=Sha256Hex('["'+StringToJSONString(TargetSprint)+'","'+V.AsString+'","'+Day+'"]');
            finally V.Free; end;
            Doc:=TJSONObject.Create(['_id',Id,'boardId',BoardId,'sprintId',TargetSprint,'day',Day,
              'startedAt',StartMs,'capturedAt',CaptureMs,'consistency','observed']);
            try
              Doc.Add('snapshot',Remapped.Clone);
              StageRecord(Doc,Id,Hints);
            finally Doc.Free; end;
          end;
        finally Remapped.Free; end;
        Inc(Count);
      end;
      Summary.Integers['dailyObservations']:=Count;
      Result:='';
    finally Seen.Free; end;
  end;

  procedure PlanCardChanges(Entries:TJSONArray);
  var CardIds,SourceCards,Targets:TJSONArray; TargetIndex:TJSONObject; Matches:TScrumCardMatches;
    Entry,Meta,Target,Before,After,OldHistory,NewHistory:TJSONObject; V,Old,SourceRows,EventRows,FollowUpIds,Observations:TJSONData;
    QueryRows:TWLRows; QueryRow:TWLRow; J,Updated,Unchanged,Unmatched:Integer;
    CardId,Field,Reason,Ref,Previous,CardReadSql:string; Changed:Boolean;
    Past,Releases,OldReleases,SourceReleases:TJSONArray; K,TextLimit:Integer;

    procedure AddUnique(Items:TJSONArray; const Id:string);
    var K:Integer;
    begin
      if Id='' then Exit;
      for K:=0 to Items.Count-1 do if Items.Strings[K]=Id then Exit;
      Items.Add(Id);
    end;

    procedure AddReferences(Items:TJSONArray; Source:TJSONData; Map:TJSONObject);
    var K:Integer; Id:string;
    begin
      if not (Source is TJSONArray) then Exit;
      for K:=0 to Source.Count-1 do
      begin
        if not (Source.Items[K] is TJSONString) then Continue;
        Id:=Source.Items[K].AsString;
        if Map<>nil then Id:=Map.Get(Id,'');
        AddUnique(Items,Id);
      end;
    end;

    procedure RememberSnapshotCards(Snapshot:TJSONData);
    var SnapshotRows:TJSONData; Index:Integer; Id:string;
    begin
      if not (Snapshot is TJSONObject) then Exit;
      SnapshotRows:=TJSONObject(Snapshot).Find('cards');
      if not (SnapshotRows is TJSONArray) then Exit;
      for Index:=0 to SnapshotRows.Count-1 do
        if SnapshotRows.Items[Index] is TJSONObject then
        begin
          Id:=TJSONObject(SnapshotRows.Items[Index]).Get('cardId','');
          if (Id='') or (Ids.IndexOf(Id)>=0) then Continue;
          Ids.Add(Id);
          CardIds.Add(Id);
        end;
    end;

  begin
    CardIds:=TJSONArray.Create; SourceCards:=TJSONArray.Create; Targets:=TJSONArray.Create;
    TargetIndex:=TJSONObject.Create;
    try
      Ids.Clear;
      for J:=0 to Entries.Count-1 do
      begin
        if not (Entries.Items[J] is TJSONObject) then raise EConvertError.Create('Invalid Scrum card');
        Entry:=Entries.Objects[J];
        CardId:=Entry.Get('_id','');
        if (CardId='') or (Length(CardId)>200) or (Pos(#0,CardId)>0) or (Ids.IndexOf(CardId)>=0) or
          not (Entry.Find('scrum') is TJSONObject) then raise EConvertError.Create('Invalid Scrum card');
        Ids.Add(CardId);
        CardIds.Add(CardId);
      end;
      EventRows:=Transfer.Find('events');
      if EventRows is TJSONArray then
        for J:=0 to EventRows.Count-1 do
          if EventRows.Items[J] is TJSONObject then
          begin
            FollowUpIds:=TJSONObject(EventRows.Items[J]).Find('followUpCardIds');
            if FollowUpIds=nil then Continue;
            if not (FollowUpIds is TJSONArray) or (FollowUpIds.Count>1000) then
              raise EConvertError.Create('Invalid Scrum event follow-up cards');
            for K:=0 to FollowUpIds.Count-1 do
            begin
              if not (FollowUpIds.Items[K] is TJSONString) then
                raise EConvertError.Create('Invalid Scrum event follow-up card');
              CardId:=FollowUpIds.Items[K].AsString;
              if (CardId='') or (Length(CardId)>200) or (Pos(#0,CardId)>0) then
                raise EConvertError.Create('Invalid Scrum event follow-up card');
              if Ids.IndexOf(CardId)>=0 then Continue;
              Ids.Add(CardId);
              CardIds.Add(CardId);
            end;
          end;
      for K:=0 to NewSprints.Count-1 do
        for Field in ['startSnapshot','closeSnapshot'] do RememberSnapshotCards(NewSprints.Objects[K].Find(Field));
      Observations:=Transfer.Find('dailyObservations');
      if Observations is TJSONArray then
        for K:=0 to Observations.Count-1 do
          if Observations.Items[K] is TJSONObject then
          begin
            Entry:=TJSONObject(Observations.Items[K]);
            if SprintActions.Get(Entry.Get('sprintId',''),-1)=Ord(smaCreate) then
              RememberSnapshotCards(Entry.Find('snapshot'));
          end;
      if CardIds.Count=0 then Exit;
      SourceRows:=FileData.Find('cards');
      if (FileData<>Transfer) and (SourceRows is TJSONArray) then
        for J:=0 to SourceRows.Count-1 do
          if (SourceRows.Items[J] is TJSONObject) and
            (Ids.IndexOf(TJSONObject(SourceRows.Items[J]).Get('_id',''))>=0) then
            SourceCards.Add(SourceRows.Items[J].Clone);
      CardReadSql:='SELECT json_object(''_id'',id,''title'',title,''cardNumber'',cardNumber,''type'',type,'+
        '''scrum'',json_extract(extra_json,''$.scrum''),''revision'',json_extract(extra_json,''$.scrumRevision'')) AS doc '+
        'FROM cards WHERE deletedAt IS NULL AND boardId='+QuotedStr(BoardId)+' ORDER BY id';
      QueryRows:=Db.Query(CardReadSql);
      if not DryRun then
      begin
        Past:=TJSONArray.Create;
        try
          for QueryRow in QueryRows do Past.Add(QueryRow[0]);
          Guard:=Guard+' AND (SELECT json_group_array(doc) FROM ('+CardReadSql+'))=json('+QuotedStr(Past.AsJSON)+')';
        finally Past.Free; end;
      end;
      for QueryRow in QueryRows do
      begin
        Target:=ExactObject(QueryRow[0]);
        Targets.Add(Target);
        TargetIndex.Add(Target.Get('_id',''),Targets.Count-1);
      end;
      if NativeSql<>nil then
      begin
        SetLength(Matches,CardIds.Count);
        for J:=0 to CardIds.Count-1 do
        begin
          CardId:=CardIds.Strings[J];
          Field:=NativeCards.Get(CardId,'');
          if Field='' then raise EConvertError.Create('Invalid Scrum card reference');
          Matches[J].TargetId:=Field;
          TargetIndex.Add(Field,Targets.Count);
          Targets.Add(TJSONObject.Create(['_id',Field]));
        end;
      end
      else Matches:=ResolveScrumCards(CardIds,SourceCards,Targets);
      for J:=0 to High(Matches) do
        if Matches[J].TargetId<>'' then CardMap.Add(CardIds.Strings[J],Matches[J].TargetId);
      Updated:=0; Unchanged:=0; Unmatched:=0;
      if Entries<>nil then for J:=0 to Entries.Count-1 do
      begin
        CardId:=CardIds.Strings[J];
        if Matches[J].TargetId='' then
        begin
          Reason:=Matches[J].Reason;
          if (Reason='card-not-matched') and (Length(Db.Query('SELECT 1 FROM cards WHERE id='+QuotedStr(CardId)+
            ' AND deletedAt IS NULL AND boardId<>'+QuotedStr(BoardId)))>0) then Reason:='card-on-another-board';
          AddLoss('cards.'+CardId,CardId,Reason);
          Inc(Unmatched);
          Continue;
        end;
        Target:=Targets.Objects[TargetIndex.Get(Matches[J].TargetId,-1)];
        V:=Target.Find('scrum');
        if V is TJSONObject then Before:=TJSONObject(V) else Before:=TJSONObject.Create;
        Meta:=Entries.Objects[J].Objects['scrum'];
        Past:=TJSONArray.Create; Releases:=TJSONArray.Create; OldReleases:=TJSONArray.Create;
        SourceReleases:=TJSONArray.Create; After:=TJSONObject(Before.Clone);
        try
          Changed:=False;
          for Field in ['issueType','acceptanceCriteria','backlogRank'] do
          begin
            V:=Meta.Find(Field); Old:=Before.Find(Field);
            if V=nil then Continue;
            if V.JSONType<>jtNull then
              if Field='backlogRank' then
              begin
                if not (V is TJSONNumber) or IsNan(V.AsFloat) or IsInfinite(V.AsFloat) or
                  (V.AsFloat<0) or (V.AsFloat>1000000000000) then raise EConvertError.Create('Invalid backlog rank');
              end
              else
              begin
                TextLimit:=10000;
                if Field='issueType' then TextLimit:=100;
                if not (V is TJSONString) or (Length(UTF8Decode(V.AsString))>TextLimit) or
                  (Pos(#0,V.AsString)>0) then raise EConvertError.Create('Invalid Scrum card text');
              end;
            if (Old=nil) or (Old.AsJSON<>V.AsJSON) then
            begin
              Changed:=True;
              After.Delete(Field);
              After.Add(Field,V.Clone);
            end;
          end;
          Old:=Before.Find('pastSprintIds');
          AddReferences(Past,Old,nil);
          AddReferences(Past,Meta.Find('pastSprintIds'),SprintMap);
          V:=Meta.Find('sprintId');
          if V<>nil then
          begin
            Previous:=Before.Get('sprintId','');
            Ref:='';
            if V is TJSONString then
            begin
              Ref:=SprintMap.Get(V.AsString,'');
              if (Ref='') and (V.AsString<>'') then
              begin
                if NativeSql<>nil then raise EConvertError.Create('Invalid Scrum sprint reference');
                AddLoss('cards.'+CardId+'.scrum.sprintId',V.AsString,ReferenceLoss(SprintActions,V.AsString));
              end;
            end;
            if (Ref<>Previous) and ((Ref<>'') or (V.JSONType=jtNull)) then
              if (Ref<>'') and (SprintStates.Get(Ref,'')<>'planned') and (SprintStates.Get(Ref,'')<>'active') then
                AddLoss('cards.'+CardId+'.scrum.sprintId',Ref,'sprint-finished')
              else
              begin
                Changed:=True;
                AddUnique(Past,Previous);
                After.Delete('sprintId');
                if Ref='' then After.Add('sprintId',TJSONNull.Create) else After.Add('sprintId',Ref);
              end;
          end;
          if (Past.Count>0) and ((Old=nil) or (Past.AsJSON<>Old.AsJSON)) then
          begin
            Changed:=True;
            After.Delete('pastSprintIds');
            After.Add('pastSprintIds',Past.Clone);
          end;
          if (Meta.Find('releaseId')<>nil) or (Meta.Find('releaseIds')<>nil) then
          begin
            AddUnique(OldReleases,Before.Get('releaseId',''));
            AddReferences(OldReleases,Before.Find('releaseIds'),nil);
            AddUnique(SourceReleases,Meta.Get('releaseId',''));
            AddReferences(SourceReleases,Meta.Find('releaseIds'),nil);
            for K:=0 to SourceReleases.Count-1 do
            begin
              Ref:=SourceReleases.Strings[K];
              Reason:=ReleaseMap.Get(Ref,'');
              if Reason='' then AddLoss('cards.'+CardId+'.scrum.releaseIds',Ref,ReferenceLoss(ReleaseActions,Ref))
              else AddUnique(Releases,Reason);
            end;
            if ((Releases.Count>0) or (SourceReleases.Count=0)) and
              (Releases.AsJSON<>OldReleases.AsJSON) then
            begin
              Changed:=True;
              After.Delete('releaseId'); After.Delete('releaseIds');
              if Releases.Count=0 then After.Add('releaseId',TJSONNull.Create)
              else
              begin
                After.Add('releaseId',Releases.Strings[0]);
                After.Add('releaseIds',Releases.Clone);
              end;
            end;
          end;
          if Changed then
          begin
            Inc(Updated);
            if not DryRun then
            begin
              OldHistory:=TJSONObject.Create(['_id',Matches[J].TargetId,'boardId',BoardId,'scrum',Before.Clone]);
              NewHistory:=TJSONObject.Create(['_id',Matches[J].TargetId,'boardId',BoardId,'scrum',After.Clone]);
              try AddHistory('card',Matches[J].TargetId,OldHistory,NewHistory);
              finally NewHistory.Free; OldHistory.Free; end;
              WriteSql:=WriteSql+'UPDATE cards SET extra_json=json_set(extra_json,''$.scrum'',json('+
              QuotedStr(After.AsJSON)+'),''$.scrumRevision'',COALESCE(json_extract(extra_json,''$.scrumRevision''),0)+1) '+
              'WHERE id='+QuotedStr(Matches[J].TargetId)+' AND boardId='+QuotedStr(BoardId)+' AND deletedAt IS NULL; ';
            end;
          end
          else Inc(Unchanged);
        finally
          After.Free; SourceReleases.Free; OldReleases.Free; Releases.Free; Past.Free;
          if Before<>Target.Find('scrum') then Before.Free;
        end;
      end;
      Summary.Objects['cards'].Integers['updated']:=Updated;
      Summary.Objects['cards'].Integers['unchanged']:=Unchanged;
      Summary.Objects['cards'].Integers['unmatched']:=Unmatched;
    finally TargetIndex.Free; Targets.Free; SourceCards.Free; CardIds.Free; end;
  end;

begin
  if (Args.Count<>3) or not (Args.Items[0] is TJSONString) or
    not (Args.Items[1] is TJSONObject) or not (Args.Items[2] is TJSONObject) then
    Exit(Fail(400,'Match.Error','Expected board, Scrum transfer and options'));
  BoardId:=Args.Strings[0];
  if (NativeSql=nil) and not BoardCanAdmin(Db,UserId,BoardId) then
    Exit(Fail(403,'not-authorized','Board administration required'));
  Options:=Args.Objects[2];
  Data:=Options.Find('dryRun');
  if (Data<>nil) and not (Data is TJSONBoolean) then
    Exit(Fail(400,'Match.Error','Expected a boolean dryRun option'));
  DryRun:=(Data<>nil) and Data.AsBoolean;
  FileData:=Args.Objects[1];
  Transfer:=FileData;
  SourceBoard:='';
  if not (FileData.Find('format') is TJSONString) then
  begin
    Data:=FileData.Find('scrumTransfer');
    if not (Data is TJSONObject) then Exit(Fail(400,'invalid-scrum-transfer','Expected Scrum planning'));
    Transfer:=TJSONObject(Data);
    SourceBoard:=FileData.Get('_id','');
  end;
  FormatName:=Transfer.Get('format','');
  if (FormatName<>'wekan-scrum-1') and (FormatName<>'wekan-scrum-2') then
    Exit(Fail(400,'invalid-scrum-transfer','Unsupported Scrum transfer version'));
  for Key in ['cards','lists','swimlanes','dailyObservations','events'] do
  begin
    Data:=Transfer.Find(Key);
    if Data=nil then Continue;
    if not (Data is TJSONArray) then Exit(Fail(400,'invalid-scrum-transfer','Expected a record array'));
    if Data.Count>10000 then Exit(Fail(400,'invalid-scrum-transfer','Too many transfer records'));
    if (Key='dailyObservations') and (FormatName='wekan-scrum-1') then
      Exit(Fail(400,'invalid-scrum-transfer','Daily observations require version 2'));
  end;
  Shared:=IsShared(Db);
  WriteSql:='';
  Guard:='1';
  if not DryRun and (NativeSql=nil) then
  begin
    Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
    try Guard:=Policy.ScopeAdminExpression(True); finally Policy.Free; end;
  end;
  Summary:=TJSONObject.Create(['dryRun',DryRun,'changed',False,'dailyObservations',0,'truncated',False]);
  ListGuards:=TStringList.Create;
  ListGuards.CaseSensitive:=True;
  ListGuards.Sorted:=True;
  ListGuards.Duplicates:=dupIgnore;
  Ids:=TStringList.Create;
  SprintMap:=TJSONObject.Create; ReleaseMap:=TJSONObject.Create; SprintStates:=TJSONObject.Create;
  SprintActions:=TJSONObject.Create; ReleaseActions:=TJSONObject.Create; CardMap:=TJSONObject.Create; NewSprints:=TJSONArray.Create;
  SprintSkipReasons:=TJSONObject.Create; StartSnapshots:=TJSONObject.Create;
  HistoryBefore:=TJSONObject.Create(['records',TJSONArray.Create]);
  HistoryAfter:=TJSONObject.Create(['records',TJSONArray.Create]);
  try
    Ids.Sorted:=True;
    Ids.CaseSensitive:=True;
    if SourceBoard='' then Summary.Add('sourceBoardId',TJSONNull.Create)
    else Summary.Add('sourceBoardId',SourceBoard);
    Summary.Add('cards',TJSONObject.Create(['updated',0,'unchanged',0,'unmatched',0]));
    Summary.Add('losses',TJSONArray.Create);
    if not ReadSourceLosses(FileData.Find('scrumTransferLosses')) then
      Exit(Fail(400,'invalid-scrum-transfer','Invalid Scrum transfer loss report'));
    for Kind in ['sprints','releases','events'] do
    begin
      if Kind='events' then
      begin
        Data:=Transfer.Find('cards');
        try
          PlanCardChanges(TJSONArray(Data));
          Collection:='scrumSprints'; NativeTable:='_wl_scrum_sprints';
          for I:=0 to NewSprints.Count-1 do
          begin
            Item:=NewSprints.Objects[I];
            RolloverId:=Item.Get('rolloverSprintId','');
            if (RolloverId<>'') and (SprintMap.Find(RolloverId)=nil) then
              AddLoss('sprints.'+Item.Get('_id','')+'.rolloverSprintId',RolloverId,
                ReferenceLoss(SprintActions,RolloverId));
            if not DryRun then StagePlanningRecord(Item,SprintMap.Get(Item.Get('_id',''),''))
            else
              for Key in ['startSnapshot','closeSnapshot'] do
              begin
                Parsed:=Item.Find(Key);
                if Parsed is TJSONObject then
                  ImportSnapshot(TJSONObject(Parsed),'sprints.'+Item.Get('_id','')+'.'+Key).Free;
              end;
          end;
        except on E:EConvertError do Exit(Fail(400,'invalid-scrum-transfer',E.Message)); end;
      end;
      Data:=Transfer.Find(Kind);
      Incoming:=TJSONArray.Create;
      Existing:=TJSONArray.Create;
      try
        if Data<>nil then
        begin
          if not (Data is TJSONArray) or (Data.Count>10000) then
            Exit(Fail(400,'invalid-scrum-transfer','Invalid planning record array'));
          Ids.Clear;
          for I:=0 to Data.Count-1 do
          begin
            if not (Data.Items[I] is TJSONObject) then
              Exit(Fail(400,'invalid-scrum-transfer','Invalid planning record'));
            Item:=TJSONObject(Data.Items[I]);
            Key:=Item.Get('_id','');
            if (Key='') or (Length(Key)>200) or (Pos(#0,Key)>0) or (Ids.IndexOf(Key)>=0) or
              ((Kind<>'events') and (Trim(Item.Get('name',''))='')) then
              Exit(Fail(400,'invalid-scrum-transfer','Invalid planning record identifier or name'));
            if Kind='sprints' then
            begin
              if (Item.Find('startSnapshot') is TJSONObject) and (Item.Find('closeSnapshot') is TJSONObject) and
                 not CompatibleSnapshots(Item.Objects['startSnapshot'],Item.Objects['closeSnapshot']) then
                Exit(Fail(400,'invalid-scrum-transfer','incompatible sprint snapshot settings'));
              if not ValidSprintLifecycle(Item) then
                Exit(Fail(400,'invalid-scrum-transfer','Inconsistent sprint lifecycle or snapshot timestamp'));
            end;
            Ids.Add(Key);
            Incoming.Add(Item.Clone);
          end;
        end;
        if (Kind='sprints') and not ValidRolloverChains(Incoming) then
          Exit(Fail(400,'invalid-scrum-transfer','Invalid or cyclic sprint rollover'));
        case Kind of
          'sprints': begin Collection:='scrumSprints'; NativeTable:='_wl_scrum_sprints'; end;
          'releases': begin Collection:='scrumReleases'; NativeTable:='_wl_scrum_releases'; end;
          else begin Collection:='scrumEvents'; NativeTable:='_wl_scrum_events'; end;
        end;
        if not DryRun and Shared and (Incoming.Count>0) and not EnsureSharedCollection(Db,Collection) then
          Exit(Fail(500,'scrum-transfer-unavailable','Could not open Scrum planning storage'));
        Tbl:=ScrumRecordTable(Db,Collection,NativeTable,Col);
        Rows:=nil;
        if Tbl<>'' then
        begin
          RecordScope:=Tbl+' WHERE json_extract('+Col+',''$.boardId'')='+QuotedStr(BoardId);
          ReadSql:='SELECT json('+Col+') AS doc FROM '+RecordScope+' ORDER BY json_extract('+Col+',''$._id'')';
          Rows:=Db.Query(ReadSql+' LIMIT 10001');
          if Length(Rows)>10000 then Exit(Fail(409,'scrum-transfer-limit','Too many destination planning records'));
          for Row in Rows do
          begin
            if Shared then Parsed:=ExactObject(PlainDocument(Row[0])) else Parsed:=ExactObject(Row[0]);
            Existing.Add(Parsed);
          end;
        end;
        if not DryRun and (Incoming.Count>0) then
        begin
          if Tbl='' then
            Guard:=Guard+' AND NOT EXISTS(SELECT 1 FROM sqlite_master WHERE name='+QuotedStr(NativeTable)+')'
          else
          begin
            Group:=TJSONObject.Create;
            try
              Created:=TJSONArray.Create; Group.Add('rows',Created);
              for Row in Rows do Created.Add(Row[0]);
              Guard:=Guard+' AND (SELECT json_group_array(doc) FROM ('+ReadSql+'))=json('+QuotedStr(Created.AsJSON)+')';
            finally Group.Free; end;
          end;
        end;
        Decisions:=ResolveScrumRecords(Incoming,Existing,SourceBoard,Kind<>'events');
        if Kind<>'events' then
        begin
          if Kind='sprints' then RefMap:=SprintMap else RefMap:=ReleaseMap;
          for I:=0 to High(Decisions) do
          begin
            Decision:=Decisions[I];
            Key:=Incoming.Objects[I].Get('_id','');
            SkipReason:='record-ambiguous';
            if (Kind='sprints') and (Decision.Action=smaCreate) and MissingSnapshotEstimateField(Incoming.Objects[I]) then
            begin
              if NativeSql<>nil then Exit(Fail(400,'invalid-scrum-transfer','The snapshot estimate field is unavailable'));
              SkipReason:='record-not-imported';
              Decision.Action:=smaSkip;
              Decisions[I]:=Decision;
              SprintSkipReasons.Add(Key,SkipReason);
            end;
            if Kind='sprints' then
            begin
              SprintActions.Add(Key,Ord(Decision.Action));
              Parsed:=Incoming.Objects[I].Find('startSnapshot');
              if Parsed is TJSONObject then StartSnapshots.Add(Key,Parsed.Clone);
            end
            else ReleaseActions.Add(Key,Ord(Decision.Action));
            if Decision.Action=smaSkip then AddLoss(Kind+'.'+Key,Key,SkipReason);
            if Decision.Action=smaSkip then Continue;
            TargetId:=Decision.TargetId;
            if TargetId='' then TargetId:=NewId;
            if Decision.Action=smaCreate then
            begin
              Item:=Incoming.Objects[I];
              if Kind='sprints' then NewSprints.Add(Item.Clone)
              else if not DryRun then
                try StagePlanningRecord(Item,TargetId);
                except on E:EConvertError do Exit(Fail(400,'invalid-scrum-transfer',E.Message)); end;
            end;
            RefMap.Add(Incoming.Objects[I].Get('_id',''),TargetId);
            if (Kind='sprints') and (SprintStates.Find(TargetId)=nil) then SprintStates.Add(TargetId,Decision.State);
          end;
        end;
        Group:=TJSONObject.Create;
        Summary.Add(Kind,Group);
        Created:=TJSONArray.Create; Group.Add('created',Created);
        Matched:=TJSONArray.Create; Group.Add('matched',Matched);
        Skipped:=TJSONArray.Create; Group.Add('skipped',Skipped);
        for I:=0 to High(Decisions) do
        begin
          Decision:=Decisions[I];
          if (Kind='events') and (Decision.Action=smaCreate) then
            try
              if not PlanEvent(Incoming.Objects[I]) then Decision.Action:=smaSkip;
            except on E:EConvertError do Exit(Fail(400,'invalid-scrum-transfer',E.Message)); end;
          case Decision.Action of
            smaCreate: Created.Add(Decision.Name);
            smaMatch: Matched.Add(Decision.Name);
            smaSkip: Skipped.Add(Decision.Name);
          end;
        end;
        if Kind='events' then
        begin
          I:=Created.Count;
          Group.Delete('created');
          Group.Add('created',I);
          I:=Matched.Count;
          Group.Delete('matched');
          Group.Add('matched',I);
          Group.Delete('skipped');
        end;
      finally Existing.Free; Incoming.Free; end;
    end;
    Data:=Transfer.Find('dailyObservations');
    if Data is TJSONArray then
    begin
      Collection:='scrumDailySnapshots'; NativeTable:='_wl_scrum_daily_snapshots';
      try Key:=PlanObservations(TJSONArray(Data));
      except on E:EConvertError do Exit(Fail(400,'invalid-scrum-transfer',E.Message)); end;
      if Key<>'' then Exit(Fail(400,'invalid-scrum-transfer',Key));
    end;
    if NativeSql<>nil then
    begin
      Data:=Transfer.Find('settings');
      if Data is TJSONObject then
      begin
        Item:=TJSONObject(Data.Clone);
        try
          if Item.Get('estimateSource','')='customField' then
          begin
            Key:=DestinationEstimateField(Item.Get('estimateCustomFieldId',''));
            if Key='' then Exit(Fail(400,'invalid-scrum-transfer','The Scrum estimate field is unavailable'));
            Item.Strings['estimateCustomFieldId']:=Key;
          end;
          WriteSql:=WriteSql+'UPDATE boards SET settings_json=json_set(settings_json,''$.scrum'',json('+
            QuotedStr(Item.AsJSON)+')) WHERE id='+QuotedStr(BoardId)+'; ';
        finally Item.Free; end;
      end;
      NativeSql^:=WriteSql+'UPDATE boards SET settings_json=json_set(settings_json,''$.scrumRevision'',1,'+
        '''$.scrumImportLosses'',json('+QuotedStr(Summary.Arrays['losses'].AsJSON)+')) WHERE id='+QuotedStr(BoardId)+'; ';
      Exit(200);
    end;
    if not DryRun and (WriteSql<>'') then
    begin
      WriteSql:=WriteSql+'UPDATE boards SET settings_json=json_set(settings_json,''$.scrumImportLosses'',json('+
        QuotedStr(Summary.Arrays['losses'].AsJSON)+'),''$.scrumRevision'',COALESCE(json_extract(settings_json,'+
        '''$.scrumRevision''),0)+1) WHERE id='+QuotedStr(BoardId)+'; ';
      if not RecordScrumTransferHistory(Db,UserId,BoardId,Guard,ListGuards.Text+WriteSql,HistoryBefore,HistoryAfter) then
        Exit(Fail(409,'scrum-conflict','Scrum transfer destination or History changed'));
      Summary.Booleans['changed']:=True;
    end;
    Summary.Add('canApply',True);
    Answer:='{"result":'+Summary.AsJSON+'}';
    Result:=200;
  finally StartSnapshots.Free; SprintSkipReasons.Free; ListGuards.Free; HistoryAfter.Free; HistoryBefore.Free; NewSprints.Free; CardMap.Free; ReleaseActions.Free; SprintActions.Free; SprintStates.Free; ReleaseMap.Free; SprintMap.Free; Ids.Free; Summary.Free; end;
end;

function ResumeScrumImport(Db:TWLDb; const UserId,BoardId:string; out Answer:string):Integer;
const MetadataHints='{"scrumRevision":"int"}';
var PendingTable,StepTable,LockTable,Col,WhereDoc,Operation,State,Sql,Guard,Scope,Kind,Collection,
    TargetTable,TargetColumn,TargetId,Raw,Patch,Key,LeaseSql,StepScope:string;
  Checkpoint,Current,Entry,Plan:TJSONObject;
  Step,Before,After,Value:TJSONData;
  PendingRows,Rows,TargetRows:TWLRows;
  Seen:TStringList;
  Policy:TFieldPolicy;
  Total,Next,I,J,Revision,Previous:Int64;
  Lease:TDateTime;
  Metadata,WasApplied:Boolean;

  procedure Require(Valid:Boolean);
  begin
    if not Valid then raise EConvertError.Create('The Scrum import checkpoint or a planned target changed.');
  end;

  function DocumentMatches(Actual,Expected,Fields:TJSONObject):Boolean;
  var K:Integer; Name:string; A,B:TJSONData;
  begin
    for K:=0 to Fields.Count-1 do
    begin
      Name:=Fields.Names[K];
      A:=Actual.Find(Name); B:=Expected.Find(Name);
      if (A=nil)<>(B=nil) then Exit(False);
      if (A<>nil) and (CanonicalHistoryValue(A)<>CanonicalHistoryValue(B)) then Exit(False);
    end;
    Result:=True;
  end;

begin
  Result:=409;
  Answer:='{"error":"scrum-import-recovery","reason":"The Scrum import checkpoint or a planned target changed."}';
  if not IsShared(Db) then Exit;
  Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
  try Guard:=Policy.ScopeAdminExpression(True); finally Policy.Free; end;
  if Length(Db.Query('SELECT 1 WHERE '+Guard))<>1 then
  begin Answer:='{"error":"not-authorized","reason":"Board administration required"}'; Exit(403); end;
  PendingTable:=ScrumRecordTable(Db,'scrumImportPending','',Col);
  if PendingTable='' then Exit;
  LockTable:=ScrumRecordTable(Db,'scrumImportRecoveryLocks','',Col);
  if LockTable<>'' then
    Guard:=Guard+' AND NOT EXISTS(SELECT 1 FROM '+LockTable+' WHERE json_extract('+Col+',''$._id'')='+QuotedStr(BoardId)+')';
  WhereDoc:=' WHERE json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(BoardId);
  PendingRows:=Db.Query('SELECT json(_ferretdb_sjson) FROM '+PendingTable+WhereDoc);
  if Length(PendingRows)<>1 then Exit;
  Checkpoint:=ExactObject(PlainDocument(PendingRows[0][0]));
  Seen:=TStringList.Create;
  Seen.CaseSensitive:=True;
  Seen.Sorted:=True;
  try
    try
      State:=Checkpoint.Get('state','');
      Operation:=Checkpoint.Get('operationId','');
      Total:=Checkpoint.Get('total',Int64(-1)); Next:=Checkpoint.Get('next',Int64(-1));
      Require((Operation<>'') and (Pos(#0,Operation)=0) and (Total>=1) and (Total<=70001) and
        (Next>=0) and (Next<=Total) and ((State='applying') or (State='applied') or (State='preparing')) and
        ((State<>'applied') or (Next=Total)) and ((State<>'preparing') or (Next=0)));
      Value:=Checkpoint.Find('leaseUntil');
      if Value<>nil then
      begin
        if Value is TJSONNumber then
          Require(Value.AsInt64<DateTimeToUnix(Now,False)*1000)
        else Require((Value is TJSONString) and TryISO8601ToDate(Value.AsString,Lease,True) and (Lease<LocalTimeToUniversal(Now)));
      end;
      LeaseSql:='json(_ferretdb_sjson)='+QuotedStr(PendingRows[0][0]);
      Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+PendingTable+WhereDoc+' AND '+LeaseSql+')';
      StepTable:=ScrumRecordTable(Db,'scrumImportSteps','',Col);
      Require(StepTable<>'');
      StepScope:=' WHERE json_extract(_ferretdb_sjson,''$.boardId'')='+QuotedStr(BoardId)+
        ' AND json_extract(_ferretdb_sjson,''$.operationId'')='+QuotedStr(Operation);
      Rows:=Db.Query('SELECT json(_ferretdb_sjson) FROM '+StepTable+StepScope+
        ' ORDER BY CAST(COALESCE(json_extract(_ferretdb_sjson,''$.index.$i''),json_extract(_ferretdb_sjson,''$.index'')) AS INTEGER) LIMIT 70002');
      Require(Length(Rows)=Total);
      Guard:=Guard+' AND (SELECT count(*) FROM '+StepTable+StepScope+')='+IntToStr(Total);
      Sql:='';
      for I:=0 to High(Rows) do
      begin
        Entry:=ExactObject(PlainDocument(Rows[I][0]));
        try
          Require((Entry.Get('_id','')=Operation+':'+IntToStr(I)) and (Entry.Get('index',Int64(-1))=I));
          Sql:=Sql+'SELECT CASE WHEN EXISTS(SELECT 1 FROM '+StepTable+StepScope+' AND json(_ferretdb_sjson)='+
            QuotedStr(Rows[I][0])+') THEN 1 ELSE json(''Recovery plan changed'') END; ';
          Step:=Entry.Find('step');
          Require(Step is TJSONObject);
          Plan:=TJSONObject(Step);
          After:=Plan.Find('after');
          Require(After is TJSONObject);
          Kind:=Plan.Get('collection','');
          Metadata:=(Kind='boards') or (Kind='cards') or (Kind='lists') or (Kind='swimlanes');
          if Metadata then
          begin
            Collection:=Kind; TargetId:=Plan.Get('id',''); Before:=Plan.Find('before');
            Require((Plan.Get('kind','')='update') and (Plan.Get('boardId','')=BoardId) and
              (Before is TJSONObject) and ((Kind='boards')=(I=Total-1)));
            if Kind='boards' then Require((TargetId=BoardId) and (After.Count=3) and
              (TJSONObject(After).Find('scrumImportLosses') is TJSONArray))
            else Require(After.Count=2);
            Require((TJSONObject(After).Find('scrum') is TJSONObject) and
              (TJSONObject(After).Find('scrumRevision') is TJSONNumber));
            Revision:=TJSONObject(After).Get('scrumRevision',Int64(0));
            Previous:=TJSONObject(Before).Get('scrumRevision',Int64(-1));
            Require((Revision=1) or ((Revision>1) and (Previous=Revision-1)));
            for J:=0 to Before.Count-1 do Require(TJSONObject(After).Find(TJSONObject(Before).Names[J])<>nil);
          end
          else
          begin
            case Kind of
              'sprints': Collection:='scrumSprints';
              'releases': Collection:='scrumReleases';
              'events': Collection:='scrumEvents';
              'dailyObservations': Collection:='scrumDailySnapshots';
              'snapshotRows': Collection:='scrumSnapshotRows';
              else Require(False);
            end;
            Require((I<Total-1) and (Plan.Get('kind','')='insert') and (TJSONObject(After).Get('boardId','')=BoardId));
            if Kind='sprints' then Require(TJSONObject(After).Get('scrumImportPending',False));
            TargetId:=TJSONObject(After).Get('_id','');
          end;
          Require((TargetId<>'') and (Pos(#0,TargetId)=0) and (Seen.IndexOf(Collection+':'+TargetId)<0));
          Seen.Add(Collection+':'+TargetId);
          if not Metadata then Require(EnsureSharedCollection(Db,Collection));
          TargetTable:=ScrumRecordTable(Db,Collection,'',TargetColumn);
          Require(TargetTable<>'');
          Scope:=' WHERE json_extract('+TargetColumn+',''$._id'')='+QuotedStr(TargetId);
          TargetRows:=Db.Query('SELECT json('+TargetColumn+') FROM '+TargetTable+Scope);
          Require(Length(TargetRows)<=1);
          Raw:='';
          if Length(TargetRows)=1 then Raw:=TargetRows[0][0];
          if Raw='' then
          begin
            Require(not Metadata and (I>=Next));
            Sql:=Sql+'SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM '+TargetTable+Scope+
              ') THEN 1 ELSE json(''Recovery target appeared'') END; '+
              InsertDocSql(Db,Collection,TJSONObject(After),
                '{"createdAt":"date","updatedAt":"date","startedAt":"date","completedAt":"date","releasedAt":"date",'+
                '"cancelledAt":"date","plannedStart":"date","plannedEnd":"date","startsAt":"date","capturedAt":"date",'+
                '"at":"date","startSnapshot":{"at":"date"},"closeSnapshot":{"at":"date"},"snapshot":{"at":"date"},'+
                '"revision":"int","chunk":"int"}');
          end
          else
          begin
            Current:=ExactObject(PlainDocument(Raw));
            try
              Require((Kind='boards') or (Current.Get('boardId','')=BoardId));
              if Metadata then
              begin
                WasApplied:=DocumentMatches(Current,TJSONObject(After),TJSONObject(After));
                Require(WasApplied or ((I>=Next) and DocumentMatches(Current,TJSONObject(Before),TJSONObject(After))));
                for J:=0 to After.Count-1 do
                begin
                  Key:=TJSONObject(After).Names[J];
                  Current.Delete(Key); Current.Add(Key,After.Items[J].Clone);
                end;
              end
              else
              begin
                if (State='applied') and (Kind='sprints') and (Current.Find('scrumImportPending')=nil) then
                  TJSONObject(After).Delete('scrumImportPending');
                Require(CanonicalHistoryValue(Current)=CanonicalHistoryValue(After));
              end;
              Sql:=Sql+'SELECT CASE WHEN EXISTS(SELECT 1 FROM '+TargetTable+Scope+' AND json('+TargetColumn+')='+
                QuotedStr(Raw)+') THEN 1 ELSE json(''Recovery target changed'') END; ';
              if Metadata then
              begin
                Patch:=QuotedStr(TypedDocument(Current.AsJSON,Raw,MetadataHints));
                Sql:=Sql+'UPDATE '+TargetTable+' SET '+TargetColumn+'=CASE WHEN typeof('+TargetColumn+
                  ')=''blob'' THEN jsonb('+Patch+') ELSE '+Patch+' END'+Scope+'; ';
              end;
            finally Current.Free; end;
          end;
          if Kind='sprints' then
          begin
            Patch:='wl_sjson(json_remove(wl_plain(json('+TargetColumn+')),''$.scrumImportPending''),json('+
              TargetColumn+'),''{}'')';
            Sql:=Sql+'UPDATE '+TargetTable+' SET '+TargetColumn+'=CASE WHEN typeof('+TargetColumn+
              ')=''blob'' THEN jsonb('+Patch+') ELSE '+Patch+' END'+Scope+'; ';
          end;
        finally Entry.Free; end;
      end;
      if not Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN '+Guard+
        ' THEN 1 ELSE json(''Recovery checkpoint changed'') END; '+Sql+
        'DELETE FROM '+StepTable+StepScope+'; DELETE FROM '+PendingTable+WhereDoc+'; COMMIT;') then
      begin Db.Exec('ROLLBACK;'); Exit; end;
      Answer:='{"result":{"changed":true,"scope":"scrum","state":"completed"}}';
      Result:=200;
    except on E:Exception do Db.Exec('ROLLBACK;'); end;
  finally Seen.Free; Checkpoint.Free; end;
end;

procedure ServeMethod(Request: TRequest; Response: TResponse; const Name: string);
var OutDoc,CheckpointReply: TJSONObject;
    CheckpointRows:TWLRows; CheckpointBoard,CheckpointSql:string;
    CheckpointApplied,CheckpointTotal:Integer; CheckpointCanRollback,CheckpointCanDiscard:Boolean;
    RulesWords: TWLTranslator; FieldValues: TStringList; T: TWLTenant; S: TWLSession; Args, CopyScrum: TJSONData; Selector: TJSONObject; Id, Error: string; R: TWLRows; Code, n: Integer; Lang: TWLLanguage; Ids: array of string; Enforce: Boolean;
  Limit: Double;
  WipListId, WipBoardId, WipLiteral: string;
  BeforeWip, AfterWip: TJSONObject;
  CardTitle, NewBoard: string; Enabled_: Boolean;
  Chart: TJSONObject;
  // The values of a copy that its copier may not read: not kept.
  procedure RedactCopiedFields(const CardId, BoardId: string);
  var Policy: TFieldPolicy; V: TWLRows; k: Integer; Sql: string;
  begin
    V := T.Db.Query('SELECT customFieldId FROM card_custom_field_values WHERE cardId=' + QuotedStr(CardId) + ';');
    Sql := '';
    Policy := TFieldPolicy.Create(T.Db, S.UserId, BoardId, CardId);
    try
      for k := 0 to High(V) do
        try
          if not Policy.Allowed(V[k][0], False) then
            Sql := Sql + 'DELETE FROM card_custom_field_values WHERE cardId=' + QuotedStr(CardId) + ' AND customFieldId=' + QuotedStr(V[k][0]) + '; ';
        except
          Sql := Sql + 'DELETE FROM card_custom_field_values WHERE cardId=' + QuotedStr(CardId) + ' AND customFieldId=' + QuotedStr(V[k][0]) + '; ';
        end;
    finally
      Policy.Free;
    end;
    if (Sql <> '') and not T.Db.Exec('BEGIN IMMEDIATE; ' + Sql + 'COMMIT;') then T.Db.Exec('ROLLBACK;');
  end;

  function CardFieldsUpdate(const CardId: string; Modifier: TJSONObject; out Why: string): Integer;
  var Card: TJSONObject; Fields, V: TJSONData; Board, Key, FieldId: string; R: TWLRows; Index: Integer; Values: TStringList;
    // One field, or one field's entry, checked as a list of it.
    function ForgedOne(Item: TJSONData): Boolean;
    var One: TJSONArray;
    begin
      One := TJSONArray.Create([Item.Clone]);
      try
        Result := AdminFieldForgery(T.Db, S.UserId, Board, CardId, One, 'method:/cards/update');
      finally
        One.Free;
      end;
    end;
  begin
    Why := 'Access denied';
    R := T.Db.Query('SELECT boardId FROM cards WHERE id=' + QuotedStr(CardId) + ' AND deletedAt IS NULL;');
    if Length(R) <> 1 then Exit(404);
    Board := R[0][0];
    if not BoardCanWrite(T.Db, S.UserId, Board) then Exit(403);
    Card := nil;
    try
      try
        V := GetJSON(SharedDocument(T.Db, 'cards', CardId));
        if V is TJSONObject then Card := TJSONObject(V) else V.Free;
      except
        Card := nil;
      end;
      if Card <> nil then Fields := Card.Find('customFields') else Fields := nil;
      // Only $set of one or more customFields.N.value.
      if (Modifier.Count <> 1) or not (Modifier.Find('$set') is TJSONObject) then
      begin
        // A replace, a $push or an $unset of the array: an attempt when the
        // card holds, or the change names, a field the user may not write.
        if AdminFieldForgery(T.Db, S.UserId, Board, CardId, Fields, 'method:/cards/update') then Exit(403);
        for Index := 0 to Modifier.Count - 1 do
        begin
          V := Modifier.Items[Index];
          if (V is TJSONObject) and (TJSONObject(V).Find('customFields') <> nil) then
          begin
            if AdminFieldForgery(T.Db, S.UserId, Board, CardId, TJSONObject(V).Find('customFields'), 'method:/cards/update') then Exit(403);
            if (TJSONObject(V).Find('customFields') is TJSONObject) and ForgedOne(TJSONObject(V).Find('customFields')) then Exit(403);
          end;
        end;
        Exit(403);
      end;
      V := Modifier.Find('$set');
      for Index := 0 to V.Count - 1 do
      begin
        Key := TJSONObject(V).Names[Index];
        if Key = 'customFields' then
        begin
          if AdminFieldForgery(T.Db, S.UserId, Board, CardId, Fields, 'method:/cards/update') or
            AdminFieldForgery(T.Db, S.UserId, Board, CardId, V.Items[Index], 'method:/cards/update') then Exit(403);
          Exit(403);
        end;
        if (Copy(Key, 1, 13) <> 'customFields.') or (Copy(Key, Length(Key) - 5, 6) <> '.value') then Exit(403);
      end;
      for Index := 0 to V.Count - 1 do
      begin
        Key := TJSONObject(V).Names[Index];
        n := StrToIntDef(Copy(Key, 14, Length(Key) - 19), -1);
        if not (Fields is TJSONArray) or (n < 0) or (n >= Fields.Count) or not (Fields.Items[n] is TJSONObject) then Exit(403);
        FieldId := TJSONObject(Fields.Items[n]).Get('_id', '');
        Card.Add('_wl_field', TJSONObject.Create(['_id', FieldId]));
        if ForgedOne(Card.Objects['_wl_field']) then Exit(403);
        Card.Delete('_wl_field');
        Values := TStringList.Create;
        try
          if V.Items[Index].JSONType = jtString then Values.Values['value'] := V.Items[Index].AsString
          else Values.Values['value'] := V.Items[Index].AsJSON;
          Result := SetViewCardField(T, S.UserId, Board, CardId, FieldId, Values, False, Why);
        finally
          Values.Free;
        end;
        if Result <> 200 then Exit;
      end;
      Result := 200;
    finally
      Card.Free;
    end;
  end;
begin
  if not (ResolveTenant(Request, T) and TenantOpen(T)) then
  begin SendJsonAnswer(Response, 404, '{"error":404,"reason":"Unknown domain"}'); Exit; end;
  // server/lib/passwordPolicy.js's getPasswordPolicy answers without a
  // login: the sign-up form checks against it before anybody signed in.
  if Name = 'getPasswordPolicy' then
  begin
    PasswordPolicy(T.Db, n, Enforce);
    SendJsonAnswer(Response, 200, '{"result":{"minLength":' + IntToStr(n) + ',"enforce":' + IfThen(Enforce, 'true', 'false') + '}}');
    Exit;
  end;
  if not Html5User(T.Db, Request, S) then
  begin SendJsonAnswer(Response, 401, '{"error":401,"reason":"Must be logged in"}'); Exit; end;
  if Name='importReportForBoard' then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) or (Args.Count<>1) or (Args.Items[0].JSONType<>jtString) or
        (Pos(#0,Args.Items[0].AsString)>0) then
        SendJsonAnswer(Response,400,'{"error":"Match.Error","reason":"Expected a board ID"}')
      else
      begin
        Chart:=TJSONObject.Create;
        try
          Chart.Add('result',ImportRecoveryRows(T.Db,S.UserId,Args.Items[0].AsString));
          SendJsonAnswer(Response,200,Chart.AsJSON);
        finally Chart.Free; end;
      end;
    finally Args.Free; end;
    Exit;
  end;
  if (Name='csvImportPreview') or (Name='excelImportPreview') then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) or (Args.Count<>1) or not (Args.Items[0] is TJSONString) then
      begin SendJsonAnswer(Response,400,'{"error":"invalid-import-format"}'); Exit; end;
      try
        if Name='excelImportPreview' then Chart:=ExcelImportPreview(Args.Items[0].AsString)
        else Chart:=CsvImportPreview(Args.Items[0].AsString);
      except on Error:Exception do
      begin SendJsonAnswer(Response,400,'{"error":"invalid-import-format"}'); Exit; end; end;
      try SendJsonAnswer(Response,200,'{"result":'+Chart.AsJSON+'}'); finally Chart.Free; end;
    finally Args.Free; end;
    Exit;
  end;
  if Name='importBoard' then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      ImportBoardMethod(Request,Response,T,S.UserId,Args);
    finally Args.Free; end;
    Exit;
  end;
  if Name='copyBoard' then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) or (Args.Count<>2) or
        not (Args.Items[0] is TJSONString) or not (Args.Items[1] is TJSONObject) then
      begin SendJsonAnswer(Response,400,'{"error":"Match.Error"}'); Exit; end;
      CopyScrum:=TJSONObject(Args.Items[1]).FindPath('copyOptions.scrum');
      if (CopyScrum<>nil) and (CopyScrum.JSONType<>jtBoolean) then
      begin SendJsonAnswer(Response,400,'{"error":"invalid-copy-options"}'); Exit; end;
      Code:=CopyViewBoard(T,S.UserId,Args.Items[0].AsString,TJSONObject(Args.Items[1]).Get('title',''),
        not TJSONObject(Args.Items[1]).Get('withoutCards',False),
        (CopyScrum=nil) or CopyScrum.AsBoolean,
        Id,Error);
      if Code=200 then SendJsonAnswer(Response,200,'{"result":"'+StringToJSONString(Id)+'"}')
      else SendJsonAnswer(Response,Code,'{"error":"copy-failed","reason":"'+StringToJSONString(Error)+'"}');
    finally Args.Free; end;
    Exit;
  end;
  if Name='copySwimlane' then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) or (Args.Count<2) or (Args.Count>5) then
      begin SendJsonAnswer(Response,400,'{"error":"Match.Error","reason":"Expected swimlane copy arguments"}'); Exit; end;
      SetLength(Ids,5);
      for n:=0 to Args.Count-1 do
      begin
        if (n>=2) and (Args.Items[n].JSONType=jtNull) then Continue;
        if not (Args.Items[n] is TJSONString) or (Pos(#0,Args.Items[n].AsString)>0) then
        begin SendJsonAnswer(Response,400,'{"error":"Match.Error","reason":"Invalid swimlane copy arguments"}'); Exit; end;
        Ids[n]:=Args.Items[n].AsString;
      end;
      if (Ids[3]<>'') and (Ids[3]<>'above') and (Ids[3]<>'below') then
      begin SendJsonAnswer(Response,400,'{"error":"Match.Error","reason":"Invalid swimlane position"}'); Exit; end;
      Enabled_:=False;
      try Enabled_:=CopyStandaloneContainer(T,S.UserId,'swimlane',Ids[0],Ids[1],'',Ids[4],Ids[2],Ids[3],Id);
      except Enabled_:=False; end;
      if Enabled_ then SendJsonAnswer(Response,200,'{"result":true}')
      else SendJsonAnswer(Response,409,'{"error":"copy-failed","reason":"Could not copy swimlane"}');
    finally Args.Free; end;
    Exit;
  end;
  if Name='copyList' then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) or (Args.Count<4) or (Args.Count>6) then
      begin SendJsonAnswer(Response,400,'{"error":"Match.Error","reason":"Expected list copy arguments"}'); Exit; end;
      SetLength(Ids,6);
      for n:=0 to Args.Count-1 do
      begin
        if (n>=4) and (Args.Items[n].JSONType=jtNull) then Continue;
        if not (Args.Items[n] is TJSONString) or (Pos(#0,Args.Items[n].AsString)>0) then
        begin SendJsonAnswer(Response,400,'{"error":"Match.Error","reason":"Invalid list copy arguments"}'); Exit; end;
        Ids[n]:=Args.Items[n].AsString;
      end;
      try
        if not CopyStandaloneContainer(T,S.UserId,'list',Ids[0],Ids[1],Ids[2],Ids[3],Ids[4],Ids[5],Id) then Id:='';
      except Id:=''; end;
      if Id='' then SendJsonAnswer(Response,409,'{"error":"copy-failed","reason":"Could not copy list"}')
      else SendJsonAnswer(Response,200,'{"result":"'+StringToJSONString(Id)+'"}');
    finally Args.Free; end;
    Exit;
  end;
  if (Name='structuralMoveOptions') or (Name='moveBoardObjects') or (Name='moveSwimlane') or (Name='moveList') then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content);except end;
      if Name='structuralMoveOptions' then Code:=StructuralMoveOptions(T.Db,S.UserId,Args,Error)
      else if Name='moveSwimlane' then Code:=MoveStandaloneSwimlane(T.Db,S.UserId,Args,Error)
      else if Name='moveList' then Code:=MoveStandaloneList(T.Db,S.UserId,Args,Error)
      else Code:=MoveSelectedBoardCards(T.Db,S.UserId,Args,Error);
      SendJsonAnswer(Response,Code,Error);
    finally Args.Free;end;
    Exit;
  end;
  if Name = 'boardChartData' then
  begin
    Args := nil;
    try
      try Args := GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) or (Args.Count < 2) or (Args.Count > 3) or
        (Args.Items[0].JSONType <> jtString) or (Args.Items[1].JSONType <> jtString) or
        ((Args.Count = 3) and (Args.Items[2].JSONType <> jtObject)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Id := Args.Items[0].AsString;
      if (Id = '') or (Pos(#0, Id) > 0) or not BoardCanRead(T.Db, S.UserId, Id) or
        AssignedOnlyMember(T.Db, S.UserId, Id) then
      begin SendJsonAnswer(Response, 403, '{"error":"not-authorized","reason":"not-authorized"}'); Exit; end;
      if Args.Items[1].AsString <> 'time' then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"unknown chartKey"}'); Exit; end;
      Chart := TimeChartReport(T.Db, Id, S.UserId);
      try SendJsonAnswer(Response, 200, '{"result":'+Chart.AsJSON+'}'); finally Chart.Free; end;
    finally Args.Free; end;
    Exit;
  end;
  if Name = 'checklists.editItemsAsText' then
  begin
    Args := nil;
    try
      try Args := GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) or (Args.Count < 2) or (Args.Count > 3) or
        (Args.Items[0].JSONType <> jtString) or (Args.Items[1].JSONType <> jtString) or
        ((Args.Count = 3) and (Args.Items[2].JSONType <> jtString)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Id := Args.Items[0].AsString;
      if (Id = '') or (Pos(#0, Id) > 0) then begin SendJsonAnswer(Response, 403, '{"error":"error-notAllowed"}'); Exit; end;
      R := T.Db.Query('SELECT l.cardId,c.boardId FROM checklists l JOIN cards c ON c.id=l.cardId WHERE l.id=' + QuotedStr(Id) + ';');
      if Length(R) <> 1 then begin SendJsonAnswer(Response, 403, '{"error":"error-notAllowed"}'); Exit; end;
      Error := '';
      if Args.Count = 3 then Error := Args.Items[2].AsString;
      Code := EditViewChecklistText(T, S.UserId, R[0][1], R[0][0], Id, Args.Items[1].AsString, Error, False, OutDoc);
      try
        if (Code = 403) or (Code = 404) then SendJsonAnswer(Response, 403, '{"error":"error-notAllowed"}')
        else if Code <> 200 then SendJsonAnswer(Response, Code, '{"error":"checklist-text-edit"}')
        else
        begin
          if OutDoc.Get('applied', False) then AnnounceToAll;
          SendJsonAnswer(Response, 200, '{"result":' + OutDoc.AsJSON + '}');
        end;
      finally
        OutDoc.Free;
      end;
    finally
      Args.Free;
    end;
    Exit;
  end;
  // WeKan's changeHistory.page, undoLast, redoLast and restore (wlrules).
  if Copy(Name, 1, 14) = 'changeHistory.' then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not (Args is TJSONArray) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Code := HistoryMethod(T, S.UserId, Name, TJSONArray(Args), Error);
    finally
      Args.Free;
    end;
    if Code <> 0 then
    begin SendJsonAnswer(Response, Code, Error); Exit; end;
  end;
  // WeKan's rules.* methods (wlrules).
  if Copy(Name, 1, 6) = 'rules.' then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not (Args is TJSONArray) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      RulesWords := TWLTranslator.Create(ViewerLanguage(T.Db, S, Request));
      try
        Code := RulesMethod(T, S.UserId, Name, TJSONArray(Args), Error, RulesWords);
      finally
        RulesWords.Free;
      end;
    finally
      Args.Free;
    end;
    if Code <> 0 then
    begin SendJsonAnswer(Response, Code, Error); Exit; end;
  end;
  // WeKan's createCardWithDueDate(boardId, listId, title, dueDate, swimlaneId):
  // the Calendar view's card on a clicked day. A refusal is recorded as
  // AuthBleed: the view offers it only to who may change the board.
  // WeKan's setCardCustomFieldCheckbox, setCardCustomFieldCurrency and
  // setCardCustomFieldAssigned (server/models/cards.js): [cardId, fieldId,
  // value] - a field already on the card for the first two, the field onto
  // the card or off it for the third - written as the card's custom fields are.
  if (Name = 'setCardCustomFieldCheckbox') or (Name = 'setCardCustomFieldCurrency') or (Name = 'setCardCustomFieldAssigned') then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 3) and (TJSONArray(Args).Items[0].JSONType = jtString) and
        (TJSONArray(Args).Items[1].JSONType = jtString) and
        (((Name = 'setCardCustomFieldCurrency') and (TJSONArray(Args).Items[2].JSONType = jtNumber)) or
         ((Name <> 'setCardCustomFieldCurrency') and (TJSONArray(Args).Items[2].JSONType = jtBoolean)))) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      R := T.Db.Query('SELECT boardId FROM cards WHERE id=' + QuotedStr(TJSONArray(Args).Strings[0]) + ' AND deletedAt IS NULL;');
      if Length(R) <> 1 then begin SendJsonAnswer(Response, 404, '{"error":"not-found","reason":"Card not found"}'); Exit; end;
      Id := 'cardId=' + QuotedStr(TJSONArray(Args).Strings[0]) + ' AND customFieldId=' + QuotedStr(TJSONArray(Args).Strings[1]);
      n := Length(T.Db.Query('SELECT 1 FROM card_custom_field_values WHERE ' + Id + ';'));
      Ids := nil;
      if Name = 'setCardCustomFieldAssigned' then
      begin
        // On the card already, or off it already: nothing to change.
        if (n = 1) = TJSONArray(Args).Booleans[2] then
        begin SendJsonAnswer(Response, 200, '{"result":' + IfThen(n = 1, 'true', 'false') + '}'); Exit; end;
        Code := SetViewCardField(T, S.UserId, R[0][0], TJSONArray(Args).Strings[0], TJSONArray(Args).Strings[1], nil, True, Error);
      end
      else if n <> 1 then
      begin SendJsonAnswer(Response, 400, '{"error":"custom-field-not-on-card","reason":"custom-field-not-on-card"}'); Exit; end
      else
      begin
        FieldValues := TStringList.Create;
        try
          if Name = 'setCardCustomFieldCheckbox' then FieldValues.Values['value'] := IfThen(TJSONArray(Args).Booleans[2], 'true', 'false')
          else FieldValues.Values['value'] := FloatToStr(TJSONArray(Args).Floats[2], DefaultFormatSettings);
          Code := SetViewCardField(T, S.UserId, R[0][0], TJSONArray(Args).Strings[0], TJSONArray(Args).Strings[1], FieldValues, False, Error);
        finally
          FieldValues.Free;
        end;
      end;
      if Code <> 200 then
      begin SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
      SendJsonAnswer(Response, 200, '{"result":' + TJSONArray(Args).Items[2].AsJSON + '}');
    finally
      Args.Free;
    end;
    Exit;
  end;
  // Meteor's client update of a card, as WeKan's allow rules let a card
  // editor make it: (id or {_id}, {$set: {title | description}}) - the title
  // and description of a card of a board one may change, with WeKan's text
  // activities. Anything else is Meteor's 403 "Access denied".
  if Name = '/cards/update' then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      Id := '';
      if (Args is TJSONArray) and (TJSONArray(Args).Count >= 2) then
      begin
        if TJSONArray(Args).Items[0].JSONType = jtString then Id := TJSONArray(Args).Strings[0]
        else if (TJSONArray(Args).Items[0] is TJSONObject) and (TJSONArray(Args).Items[0].Count = 1) and
          (TJSONObject(TJSONArray(Args).Items[0]).Find('_id') is TJSONString) then
          Id := TJSONObject(TJSONArray(Args).Items[0]).Strings['_id'];
      end;
      Selector := nil;
      // A card's custom fields, as WeKan's allow rules take them: the one
      // change its card details make - $set customFields.N.value - of a
      // field the user may write. Every other change of the array, and a
      // value of a field they may not write, is refused, and an attempt on
      // an admin-only field recorded (AdminFieldBleed).
      if (Id <> '') and (TJSONArray(Args).Items[1] is TJSONObject) and (Pos('customFields', TJSONArray(Args).Items[1].AsJSON) > 0) then
      begin
        Code := CardFieldsUpdate(Id, TJSONObject(TJSONArray(Args).Items[1]), Error);
        if Code <> 200 then
        begin SendJsonAnswer(Response, Code, '{"error":' + IntToStr(Code) + ',"reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
        SendJsonAnswer(Response, 200, '{"result":1}');
        Exit;
      end;
      Enforce := False;
      if (Id <> '') and (TJSONArray(Args).Items[1] is TJSONObject) and (TJSONObject(TJSONArray(Args).Items[1]).Count = 1) then
      begin
        if TJSONObject(TJSONArray(Args).Items[1]).Find('$set') is TJSONObject then
          Selector := TJSONObject(TJSONObject(TJSONArray(Args).Items[1]).Find('$set'))
        else if TJSONObject(TJSONArray(Args).Items[1]).Find('$unset') is TJSONObject then
        begin
          Selector := TJSONObject(TJSONObject(TJSONArray(Args).Items[1]).Find('$unset'));
          Enforce := True;
        end;
      end;
      Code := 403; Error := 'Access denied';
      if (Selector <> nil) and (Selector.Count >= 1) then
      begin
        R := T.Db.Query('SELECT boardId FROM cards WHERE id=' + QuotedStr(Id) + ' AND deletedAt IS NULL;');
        if Length(R) <> 1 then begin SendJsonAnswer(Response, 200, '{"result":0}'); Exit; end;
        if Enforce then
        begin
          if (Selector.Count = 1) and (Selector.Names[0] = 'description') then
            Code := SetViewCardDescription(T, S.UserId, R[0][0], Id, '', Error);
        end
        else if (Selector.Count = 1) and (Selector.Names[0] = 'archived') and
          (Selector.Items[0].JSONType = jtBoolean) then
          Code := SetViewCardArchived(T, S.UserId, R[0][0], Id, Selector.Items[0].AsBoolean, Error)
        else if (Selector.Count = 1) and (Selector.Names[0] = 'showListOnMinicard') and
          (Selector.Items[0].JSONType = jtBoolean) then
        begin
          Code := SetViewCardMinicardList(T, S.UserId, R[0][0], Id, Selector.Items[0].AsBoolean, Error);
          if Code = 200 then SendJsonAnswer(Response, 200, '{"result":1}')
          else SendJsonAnswer(Response, Code, '{"error":' + IntToStr(Code) + ',"reason":"' + StringToJSONString(Error) + '"}');
          Exit;
        end
        else
        begin
          Code := 200;
          for n := 0 to Selector.Count - 1 do
            if (Code = 200) and not (((Selector.Names[n] = 'title') or (Selector.Names[n] = 'description')) and
              (Selector.Items[n].JSONType = jtString)) then begin Code := 403; Error := 'Access denied'; end;
          for n := 0 to Selector.Count - 1 do
            if Code = 200 then
              if Selector.Names[n] = 'title' then
                Code := RenameViewCard(T, S.UserId, R[0][0], Id, Selector.Items[n].AsString, Error)
              else
                Code := SetViewCardDescription(T, S.UserId, R[0][0], Id, Selector.Items[n].AsString, Error);
        end;
        if Code = 403 then Error := 'Access denied';
      end;
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":' + IntToStr(Code) + ',"reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    AnnounceToAll;
    SendJsonAnswer(Response, 200, '{"result":1}');
    Exit;
  end;
  // AdminFieldBleed on WeKan's other ways to write a custom field: a card
  // inserted, or copied, with values; a field defined or changed as
  // admin-only - each refused and recorded when it names what the user may
  // not write. What they do otherwise is not a method of this view.
  if (Name = '/cards/insert') or (Name = 'copyCard') or (Name = '/customFields/insert') or (Name = '/customFields/update') then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      Code := 0;
      if Args is TJSONArray then
      begin
        Selector := nil;
        if (Name = '/cards/insert') and (TJSONArray(Args).Count >= 1) and (TJSONArray(Args).Items[0] is TJSONObject) then
        begin
          Selector := TJSONObject(TJSONArray(Args).Items[0]);
          if AdminFieldForgery(T.Db, S.UserId, Selector.Get('boardId', ''), '', Selector.Find('customFields'), 'method:/cards/insert') then Code := 403;
        end
        else if (Name = 'copyCard') and (TJSONArray(Args).Count >= 6) and (TJSONArray(Args).Items[5] is TJSONObject) and
          (TJSONArray(Args).Items[1].JSONType = jtString) then
        begin
          if AdminFieldForgery(T.Db, S.UserId, TJSONArray(Args).Strings[1], '', TJSONObject(TJSONArray(Args).Items[5]).Find('customFields'),
            'method:copyCard') then Code := 403;
        end
        else if (Name = '/customFields/insert') and (TJSONArray(Args).Count >= 1) and (TJSONArray(Args).Items[0] is TJSONObject) then
        begin
          Selector := TJSONObject(TJSONArray(Args).Items[0]);
          if (Selector.Find('adminOnly') <> nil) and (Selector.Find('boardIds') is TJSONArray) then
            for n := 0 to Selector.Arrays['boardIds'].Count - 1 do
              if (Selector.Arrays['boardIds'].Items[n].JSONType = jtString) and
                not BoardCanAdmin(T.Db, S.UserId, Selector.Arrays['boardIds'].Strings[n]) then Code := 403;
          if Code = 403 then RecordAdminFieldAttempt(T.Db, S.UserId, 'method:/customFields/insert', 'An admin-only field defined by a non-admin.');
        end
        else if (Name = '/customFields/update') and (TJSONArray(Args).Count >= 2) and (Pos('adminOnly', TJSONArray(Args).Items[1].AsJSON) > 0) then
        begin
          Id := '';
          if TJSONArray(Args).Items[0].JSONType = jtString then Id := TJSONArray(Args).Strings[0]
          else if TJSONArray(Args).Items[0] is TJSONObject then Id := TJSONObject(TJSONArray(Args).Items[0]).Get('_id', '');
          R := T.Db.Query('SELECT boardId FROM custom_field_boards WHERE customFieldId=' + QuotedStr(Id) + ';');
          for n := 0 to High(R) do
            if not BoardCanAdmin(T.Db, S.UserId, R[n][0]) then Code := 403;
          if Code = 403 then RecordAdminFieldAttempt(T.Db, S.UserId, 'method:/customFields/update', 'A field''s admin-only flag changed by a non-admin.');
        end;
      end;
    finally
      Args.Free;
    end;
    if Code = 403 then
    begin SendJsonAnswer(Response, 403, '{"error":403,"reason":"Access denied"}'); Exit; end;
  end;
  // WeKan's copyCard(cardId, boardId, swimlaneId, listId, insertAtTop,
  // mergeCardValues): the card copied as the card menu copies it; a value of
  // a custom field the copier may not read is not copied with it.
  if Name = 'copyCard' then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count >= 4) and (TJSONArray(Args).Items[0].JSONType = jtString) and
        (TJSONArray(Args).Items[1].JSONType = jtString) and (TJSONArray(Args).Items[2].JSONType = jtString) and
        (TJSONArray(Args).Items[3].JSONType = jtString)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      R := T.Db.Query('SELECT boardId FROM cards WHERE id=' + QuotedStr(TJSONArray(Args).Strings[0]) + ' AND deletedAt IS NULL;');
      if Length(R) <> 1 then begin SendJsonAnswer(Response, 404, '{"error":"not-found","reason":"Card not found"}'); Exit; end;
      Code := CopyViewCard(T, S.UserId, R[0][0], TJSONArray(Args).Strings[0], TJSONArray(Args).Strings[1], TJSONArray(Args).Strings[2],
        TJSONArray(Args).Strings[3], '', Id, Error);
      if Code = 200 then
        RedactCopiedFields(Id, TJSONArray(Args).Strings[1]);
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":"' + StringToJSONString(Id) + '"}');
    Exit;
  end;
  // WeKan's isAvatarUploadBlocked (#4740): Admin Panel / Attachments'
  // limitSettings.avatarsUploadBlocked; avatars stay enabled without it.
  if Name='scrum.importIntoBoard' then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) then
      begin SendJsonAnswer(Response,400,'{"error":"Match.Error","reason":"Expected an argument array"}'); Exit; end;
      Code:=ImportScrumTransfer(T.Db,S.UserId,TJSONArray(Args),Error);
      SendJsonAnswer(Response,Code,Error);
    finally Args.Free; end;
    Exit;
  end;
  if Name='scrum.resumeImport' then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) or (Args.Count<>1) or not (Args.Items[0] is TJSONString) or
        (Args.Items[0].AsString='') or (Pos(#0,Args.Items[0].AsString)>0) then
      begin SendJsonAnswer(Response,400,'{"error":"Match.Error"}'); Exit; end;
      Code:=ResumeScrumImport(T.Db,S.UserId,Args.Items[0].AsString,Error);
      if Code=200 then AnnounceToAll;
      SendJsonAnswer(Response,Code,Error);
    finally Args.Free; end;
    Exit;
  end;
  if Name='scrum.getBoardData' then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) or (Args.Count<>1) or (Args.Items[0].JSONType<>jtString) then
      begin SendJsonAnswer(Response,400,'{"error":"Match.Error","reason":"Expected board ID"}'); Exit; end;
      Code:=ScrumBoardData(T.Db,S.UserId,TJSONArray(Args).Strings[0],Chart);
      if Code=200 then
      begin
        try SendJsonAnswer(Response,200,'{"result":'+Chart.AsJSON+'}'); finally Chart.Free; end;
      end
      else
      begin
        case Code of
          400: Error:='invalid-scrum';
          403: Error:='not-authorized';
          404: Error:='not-found';
          else Error:='scrum-pending';
        end;
        SendJsonAnswer(Response,Code,'{"error":"'+Error+'","reason":"Could not read Scrum board data"}');
      end;
    finally Args.Free; end;
    Exit;
  end;
  if (Name='scrum.getDailyHistory') or (Name='scrum.getScopeHistory') then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) or (Args.Count<>2) or (Args.Items[0].JSONType<>jtString) or
        (Args.Items[1].JSONType<>jtString) then
      begin SendJsonAnswer(Response,400,'{"error":"Match.Error","reason":"Expected board and sprint IDs"}'); Exit; end;
      if Name='scrum.getScopeHistory' then
        Code:=ReadScrumScopeHistory(T.Db,S.UserId,TJSONArray(Args).Strings[0],TJSONArray(Args).Strings[1],Chart)
      else
        Code:=ReadScrumDailyHistory(T.Db,S.UserId,TJSONArray(Args).Strings[0],TJSONArray(Args).Strings[1],Chart);
      if Code=200 then
      begin
        try SendJsonAnswer(Response,200,'{"result":'+Chart.AsJSON+'}'); finally Chart.Free; end;
      end
      else
      begin
        case Code of
          400: Error:='invalid-scrum';
          403: Error:='not-authorized';
          404: Error:='not-found';
          else Error:='scrum-pending';
        end;
        if Name='scrum.getScopeHistory' then
          SendJsonAnswer(Response,Code,'{"error":"'+Error+'","reason":"Could not read Scrum scope history"}')
        else if Code=409 then
          SendJsonAnswer(Response,Code,'{"error":"'+Error+'","reason":"The Scrum import is incomplete or observations are unavailable."}')
        else SendJsonAnswer(Response,Code,'{"error":"'+Error+'","reason":"Could not read Scrum daily observations"}');
      end;
    finally Args.Free; end;
    Exit;
  end;
  if (Name='scrum.inspectHistoryCheckpoint') or (Name='scrum.resolveHistoryCheckpoint') then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) or (Args.Count=0) or not (Args.Items[0] is TJSONString) then
      begin SendJsonAnswer(Response,400,'{"error":"Match.Error"}'); Exit; end;
      CheckpointBoard:=Args.Items[0].AsString;
      if not BoardCanWrite(T.Db,S.UserId,CheckpointBoard) or
        ((Name='scrum.resolveHistoryCheckpoint') and not BoardCanAdmin(T.Db,S.UserId,CheckpointBoard)) then
      begin SendJsonAnswer(Response,403,'{"error":"not-authorized"}'); Exit; end;
      if Name='scrum.resolveHistoryCheckpoint' then
      begin
        if (Args.Count<>3) or not (Args.Items[1] is TJSONString) or
          not (Args.Items[2] is TJSONString) then
        begin SendJsonAnswer(Response,400,'{"error":"Match.Error"}'); Exit; end;
        if (Args.Items[2].AsString<>'discard') and (Args.Items[2].AsString<>'rollback') then
        begin SendJsonAnswer(Response,409,'{"error":"scrum-history-recovery"}'); Exit; end;
        Code:=ResolveScrumCheckpoint(T.Db,CheckpointBoard,S.UserId,Args.Items[1].AsString,Args.Items[2].AsString,Error);
        if Code=200 then AnnounceToAll;
        SendJsonAnswer(Response,Code,Error);
        Exit;
      end;
      if Name='scrum.inspectHistoryCheckpoint' then
      begin
        CheckpointRows:=StoppedScrumCheckpoint(T.Db,CheckpointBoard);
        if Length(CheckpointRows)=0 then SendJsonAnswer(Response,200,'{"result":null}')
        else
        begin
          CheckpointReply:=TJSONObject.Create(['present',True,'stuck',True,
            'key',CheckpointRows[0][0],'direction',CheckpointRows[0][1],
            'own',CheckpointRows[0][2]=S.UserId,'canResolve',False]);
          try
            if BoardCanAdmin(T.Db,S.UserId,CheckpointBoard) then
            begin
              CheckpointReply.Booleans['canResolve']:=True;
              CheckpointCanDiscard:=IsShared(T.Db) and (CheckpointRows[0][0]<>'') and (CheckpointRows[0][4]='1');
              CheckpointCanRollback:=CheckpointCanDiscard and
                PrepareCheckpointMetadataRollback(T.Db,CheckpointBoard,CheckpointRows[0][3],
                  CheckpointSql,CheckpointApplied,CheckpointTotal);
              CheckpointReply.Add('canRollback',CheckpointCanRollback);
              CheckpointReply.Add('canDiscard',CheckpointCanDiscard);
              if CheckpointCanRollback then
              begin
                CheckpointReply.Add('total',CheckpointTotal);
                CheckpointReply.Add('applied',CheckpointApplied);
                CheckpointReply.Add('pending',CheckpointTotal-CheckpointApplied);
                CheckpointReply.Add('conflicted',0);
              end;
            end;
            SendJsonAnswer(Response,200,'{"result":'+CheckpointReply.AsJSON+'}');
          finally CheckpointReply.Free; end;
        end;
        Exit;
      end;
    finally Args.Free; end;
  end;
  if (Name='scrum.configure') or (Name='scrum.updateCard') or (Name='scrum.updateList') or (Name='scrum.updateSwimlane') or (Name='scrum.saveSprint') or
    (Name='scrum.saveRelease') or (Name='scrum.saveEvent') or (Name='scrum.startSprint') or
    (Name='scrum.cancelSprint') or (Name='scrum.closeSprint') then
  begin
    Args:=nil;
    try
      try Args:=GetJSON(Request.Content); except end;
      if not (Args is TJSONArray) then
      begin SendJsonAnswer(Response,400,'{"error":"Match.Error","reason":"Expected an argument array"}'); Exit; end;
      if (Args.Count>0) and (Args.Items[0] is TJSONString) and
         BoardCanRead(T.Db,S.UserId,Args.Items[0].AsString) and ScrumImportIncomplete(T.Db,Args.Items[0].AsString) then
      begin
        SendJsonAnswer(Response,409,'{"error":"scrum-import-pending","reason":"The Scrum import is incomplete."}');
        Exit;
      end;
      if Name='scrum.configure' then Code:=ConfigureScrum(T.Db,S.UserId,TJSONArray(Args),Error)
      else if Name='scrum.updateCard' then Code:=UpdateScrumCard(T.Db,S.UserId,TJSONArray(Args),Error)
      else if Name='scrum.updateList' then Code:=UpdateScrumContainer(T.Db,S.UserId,'list',TJSONArray(Args),Error)
      else if Name='scrum.updateSwimlane' then Code:=UpdateScrumContainer(T.Db,S.UserId,'swimlane',TJSONArray(Args),Error)
      else Code:=SaveScrumRecord(T.Db,S.UserId,Name,TJSONArray(Args),Error);
      if Code=200 then AnnounceToAll;
      SendJsonAnswer(Response,Code,Error);
    finally Args.Free; end;
    Exit;
  end;
  // Board Settings / Card's writes (wlcardst).
  if (Name = '/boards/update') or (Name = 'setShowLabelTextOverride') or (Name = 'setBoardDragging') or
    (Name = 'setBoardSettingsColumn') or (Name = 'setCollapsedCardSection') or (Name = '/customFields/update') or (Name = 'setCustomFieldOrder') then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not (Args is TJSONArray) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Code := CardSettingsMethod(T, S.UserId, Name, TJSONArray(Args), Error);
    finally
      Args.Free;
    end;
    // A collection write refused is Meteor's 403 "Access denied".
    if (Code = 403) and (Error = 'Access denied') then
      SendJsonAnswer(Response, 403, '{"error":403,"reason":"Access denied"}')
    else if Code <> 200 then
      SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}')
    else
    begin
      // The board's pages draw again, the writer's too: its cards change.
      if (Name = '/boards/update') or (Name = '/customFields/update') or (Name = 'setBoardDragging') or
        (Name = 'setCustomFieldOrder') or (Name = 'setBoardSettingsColumn') then AnnounceToAll;
      SendJsonAnswer(Response, 200, '{"result":1}');
    end;
    Exit;
  end;
  // server/attachmentApi.js api.attachment.delete [attachmentId]: the REST
  // delete's checks - board write access, and an assigned-only writer's own
  // card (UnassignedAttachBleed) - then the same soft delete.
  if Name = 'api.attachment.delete' then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 1) and (TJSONArray(Args).Items[0].JSONType = jtString)) then
      begin SendJsonAnswer(Response, 400, '{"error":"Match.Error","reason":"Match failed"}'); Exit; end;
      Id := TJSONArray(Args).Strings[0];
    finally
      Args.Free;
    end;
    R := T.Db.Query('SELECT boardId,COALESCE(cardId,''''),COALESCE(name,'''') FROM attachments WHERE id=' + QuotedStr(Id) + ';');
    if Length(R) <> 1 then begin SendJsonAnswer(Response, 404, '{"error":"attachment-not-found","reason":"Attachment not found"}'); Exit; end;
    if AttachmentWriteAllowed(T.Db, S.UserId, R[0][0], R[0][1], 'attachment-method:delete') <> 200 then
    begin SendJsonAnswer(Response, 403, '{"error":"not-authorized","reason":"You do not have permission to delete this attachment"}'); Exit; end;
    if not DeleteStoredAttachment(T, S.UserId, R[0][0], Id, IfThen(AssignedOnlyMember(T.Db, S.UserId, R[0][0]), R[0][1], '')) then
    begin SendJsonAnswer(Response, 500, '{"error":500,"reason":"Could not delete attachment"}'); Exit; end;
    AnnounceToAll;
    SendJsonAnswer(Response, 200, '{"result":{"success":true,"attachmentId":"' + StringToJSONString(Id) + '","fileName":"' +
      StringToJSONString(R[0][2]) + '","message":"Attachment deleted successfully"}}');
    Exit;
  end;
  // models/users.js dismissBoardAnnouncement [boardId]: the version this member
  // has seen, on a board they can see; null when it has none.
  if Name = 'dismissBoardAnnouncement' then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 1) and (TJSONArray(Args).Items[0].JSONType = jtString)) then
      begin SendJsonAnswer(Response, 400, '{"error":"Match.Error","reason":"Match failed"}'); Exit; end;
      Id := TJSONArray(Args).Strings[0];
    finally
      Args.Free;
    end;
    if (Pos(#0, Id) > 0) or not (BoardCanRead(T.Db, S.UserId, Id) or AssignedOnlyMember(T.Db, S.UserId, Id)) then
    begin SendJsonAnswer(Response, 404, '{"error":"not-found","reason":"Board not found"}'); Exit; end;
    Enabled_ := False;
    ReadBoardAnnouncement(T.Db, Id, Enabled_, CardTitle, NewBoard);
    if NewBoard = '' then begin SendJsonAnswer(Response, 200, '{"result":null}'); Exit; end;
    Code := SetViewProfileValue(T, S.UserId, 'dismissedBoardAnnouncements', Id, '', '"' + StringToJSONString(NewBoard) + '"', Error);
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    // A member's own dismissal changes nothing on the board: the next change,
    // somebody else's, is announced to this page too.
    AnnounceToAll;
    SendJsonAnswer(Response, 200, '{"result":"' + StringToJSONString(NewBoard) + '"}');
    Exit;
  end;
  // server/routes/universalFileServer.js searchAttachmentDocumentText
  // [boardId, query]: the board's documents whose text has it - of an
  // assigned-only member's own cards only (AssignedBleed, GHSA-3cgr-47wm-9cc9).
  if Name = 'searchAttachmentDocumentText' then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 2) and (TJSONArray(Args).Items[0].JSONType = jtString) and
        (TJSONArray(Args).Items[1].JSONType = jtString)) then
      begin SendJsonAnswer(Response, 400, '{"error":"Match.Error","reason":"Match failed"}'); Exit; end;
      Id := TJSONArray(Args).Strings[0];
      CardTitle := '';
      // Runs of white space are one space, trimmed, at most 200 characters.
      for n := 1 to Length(TJSONArray(Args).Strings[1]) do
        if TJSONArray(Args).Strings[1][n] in [#9, #10, #13, ' '] then
        begin
          if (CardTitle <> '') and (CardTitle[Length(CardTitle)] <> ' ') then CardTitle := CardTitle + ' ';
        end
        else CardTitle := CardTitle + TJSONArray(Args).Strings[1][n];
      CardTitle := Copy(Trim(CardTitle), 1, 200);
    finally
      Args.Free;
    end;
    if Length(CardTitle) < 2 then begin SendJsonAnswer(Response, 200, '{"result":[]}'); Exit; end;
    if (Pos(#0, Id) > 0) or not (BoardCanRead(T.Db, S.UserId, Id) or AssignedOnlyMember(T.Db, S.UserId, Id)) then
    begin SendJsonAnswer(Response, 403, '{"error":"not-authorized","reason":"not-authorized"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":' + SearchDocumentText(T.Db, S.UserId, Id, CardTitle,
      not BoardCanRead(T.Db, S.UserId, Id)) + '}');
    Exit;
  end;
  // server/models/lists.js's WIP limit methods, a board admin's: applyWipLimit
  // [listId, limit] sets the value - 1 when it is no number of at least one -
  // enableWipLimit [listId] turns the limit on or off (a value of 0 becoming
  // 1), and enableSoftLimit [listId] between hard and soft.
  if (Name = 'applyWipLimit') or (Name = 'enableWipLimit') or (Name = 'enableSoftLimit') then
  begin
    Args := nil;
    Limit := 0;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (((Name = 'applyWipLimit') and (TJSONArray(Args).Count = 2)) or ((Name <> 'applyWipLimit') and (TJSONArray(Args).Count = 1))) and
        (TJSONArray(Args).Items[0].JSONType = jtString) and
        ((Name <> 'applyWipLimit') or (TJSONArray(Args).Items[1].JSONType = jtNumber))) then
      begin SendJsonAnswer(Response, 400, '{"error":"Match.Error","reason":"Match failed"}'); Exit; end;
      Id := TJSONArray(Args).Strings[0];
      if Name = 'applyWipLimit' then Limit := TJSONArray(Args).Floats[1];
    finally
      Args.Free;
    end;
    R := T.Db.Query('SELECT boardId,COALESCE(wip_value,0),COALESCE(wip_enabled,0),COALESCE(wip_soft,0) FROM lists WHERE id=' +
      QuotedStr(Id) + ' AND deletedAt IS NULL;');
    if Length(R) <> 1 then begin SendJsonAnswer(Response, 404, '{"error":"list-not-found","reason":"List not found"}'); Exit; end;
    if not BoardOwnAdmin(T.Db, S.UserId, R[0][0]) then
    begin SendJsonAnswer(Response, 403, '{"error":"not-authorized","reason":"You must be a board admin to modify WIP limits."}'); Exit; end;
    WipListId := Id; WipBoardId := R[0][0];
    if Name = 'applyWipLimit' then
    begin
      // NaN and Infinity fail both comparisons: they become 1, as in WeKan.
      if not ((Limit >= 1) and (Limit <= 1.7e308)) then Limit := 1;
      Str(Limit, WipLiteral);
      Id := 'wip_value=' + Trim(WipLiteral) + ' WHERE id=' + QuotedStr(Id);
    end
    else if Name = 'enableWipLimit' then
      Id := 'wip_enabled=' + IfThen(R[0][2] = '1', '0', '1') + IfThen(R[0][1] = '0', ',wip_value=1', '') + ' WHERE id=' + QuotedStr(Id)
    else
      Id := 'wip_soft=' + IfThen(R[0][3] = '1', '0', '1') + ' WHERE id=' + QuotedStr(Id);
    BeforeWip := ListWipHistorySnapshot(T.Db, WipBoardId, WipListId);
    try
      if not T.Db.Exec('UPDATE lists SET modifiedAt=' + QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now))) +
        ',' + Id + ';') then
      begin SendJsonAnswer(Response, 500, '{"error":500,"reason":"Could not save"}'); Exit; end;
      AfterWip := ListWipHistorySnapshot(T.Db, WipBoardId, WipListId);
      try
        if (BeforeWip <> nil) and (AfterWip <> nil) and (BeforeWip.AsJSON <> AfterWip.AsJSON) then
          try
            RecordHistoryRow(T.Db, S.UserId, WipBoardId, 'list', WipListId, 'title', 'edited', BeforeWip, AfterWip);
          except
            // History never fails the edit it records.
          end;
      finally AfterWip.Free; end;
    finally BeforeWip.Free; end;
    // The board's pages draw the list's limit again.
    AnnounceToAll;
    SendJsonAnswer(Response, 200, '{"result":null}');
    Exit;
  end;
  // server/models/lists.js lists.softRemove(listId): the list and its cards
  // soft-deleted, for whoever may change the board.
  if Name = 'lists.softRemove' then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 1) and (TJSONArray(Args).Items[0].JSONType = jtString)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Id := TJSONArray(Args).Strings[0];
    finally
      Args.Free;
    end;
    R := T.Db.Query('SELECT boardId,COALESCE(deleteBatchId,'''') FROM lists WHERE id=' + QuotedStr(Id) + ';');
    if Length(R) <> 1 then begin SendJsonAnswer(Response, 404, '{"error":"not-found","reason":"List not found"}'); Exit; end;
    if not BoardCanWrite(T.Db, S.UserId, R[0][0]) then
    begin SendJsonAnswer(Response, 403, '{"error":"not-authorized","reason":"You cannot modify this board."}'); Exit; end;
    Code := SoftRemoveViewList(T, S.UserId, R[0][0], Id, Error);
    if Code <> 200 then begin SendJsonAnswer(Response, Code, '{"error":' + IntToStr(Code) + ',"reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    R := T.Db.Query('SELECT COALESCE(deleteBatchId,'''') FROM lists WHERE id=' + QuotedStr(Id) + ';');
    AnnounceToAll;
    SendJsonAnswer(Response, 200, '{"result":{"deleted":true,"batchId":"' + StringToJSONString(R[0][0]) + '"}}');
    Exit;
  end;
  if Name = '/settings/update' then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not (Args is TJSONArray) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Code := SettingsUpdate(T.Db, S.UserId, TJSONArray(Args), Error);
    finally
      Args.Free;
    end;
    if Code <> 200 then
      SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}')
    else
      SendJsonAnswer(Response, 200, '{"result":1}');
    Exit;
  end;
  if IsPreferenceMethod(Name) then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not (Args is TJSONArray) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Code := PreferenceMethod(T, S.UserId, Name, TJSONArray(Args), Error);
    finally
      Args.Free;
    end;
    if Code <> 200 then
      SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}')
    else
    begin
      // The board's other pages draw again: a board's format is theirs too.
      if Name = 'setBoardDateFormat' then AnnounceToAll;
      SendJsonAnswer(Response, 200, '{"result":true}');
    end;
    Exit;
  end;
  if Name = 'isAvatarUploadBlocked' then
  begin
    SendJsonAnswer(Response, 200, '{"result":' + IfThen(AvatarUploadBlocked(T.Db), 'true', 'false') + '}');
    Exit;
  end;
  if (Name = 'addWipLimitGroup') or (Name = 'updateWipLimitGroup') or (Name = 'removeWipLimitGroup') then
  begin
    Args := nil;
    Code := 400;
    Error := 'match-error';
    try
      try Args := GetJSON(Request.Content); except Args := nil; end;
      if Args is TJSONArray then Code := ChangeWipLimitGroup(T.Db, S.UserId, Name, TJSONArray(Args), Error);
    finally Args.Free; end;
    if Code = 200 then
    begin AnnounceToAll; SendJsonAnswer(Response, 200, '{"result":true}'); end
    else SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '"}');
    Exit;
  end;
  if Name = 'setSubtaskDone' then
  begin
    Args := nil;
    Code := 400;
    Error := 'Match failed';
    try
      try Args := GetJSON(Request.Content); except Args := nil; end;
      if (Args is TJSONArray) and (TJSONArray(Args).Count = 3) and
         (TJSONArray(Args).Items[0].JSONType = jtString) and (TJSONArray(Args).Items[1].JSONType = jtString) and
         (TJSONArray(Args).Items[2].JSONType = jtBoolean) then
        Code := SetViewSubtaskDone(T, S.UserId, TJSONArray(Args).Strings[0], TJSONArray(Args).Strings[1],
          TJSONArray(Args).Booleans[2], Error);
      if Code = 200 then
      begin
        AnnounceToAll;
        SendJsonAnswer(Response, 200, '{"result":' + IfThen(TJSONArray(Args).Booleans[2], 'true', 'false') + '}');
      end
      else SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '"}');
    finally Args.Free; end;
    Exit;
  end;
  if Name = 'createCardWithDueDate' then
  begin
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 5) and (TJSONArray(Args).Items[0].JSONType = jtString) and
        (TJSONArray(Args).Items[1].JSONType = jtString) and (TJSONArray(Args).Items[2].JSONType = jtString) and
        (TJSONArray(Args).Items[3].JSONType = jtString) and (TJSONArray(Args).Items[4].JSONType = jtString) and
        (Length(TJSONArray(Args).Strings[3]) = 24) and (TJSONArray(Args).Strings[3][11] = 'T') and
        (TJSONArray(Args).Strings[3][24] = 'Z')) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      if not BoardCanWrite(T.Db, S.UserId, TJSONArray(Args).Strings[0]) then
      begin
        if Length(T.Db.Query('SELECT 1 FROM boards WHERE id=' + QuotedStr(TJSONArray(Args).Strings[0]) + ';')) = 1 then
        begin
          try
            RecordSecurityEvent(T.Db, S.UserId, 'AuthBleed', 'method:createCardWithDueDate', 'authz', 'high', 'CWE-862', 'blocked',
              'Card insert refused: no write access to the board');
          except
            // logging must never break the guard
          end;
          SendJsonAnswer(Response, 403, '{"error":"not-authorized","reason":"not-authorized"}');
        end
        else SendJsonAnswer(Response, 404, '{"error":"not-found","reason":"not-found"}');
        Exit;
      end;
      Code := CreateViewCard(T, S.UserId, TJSONArray(Args).Strings[0], TJSONArray(Args).Strings[1], TJSONArray(Args).Strings[4],
        TJSONArray(Args).Strings[2], 'top', Id, Error, TJSONArray(Args).Strings[3]);
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":"' + StringToJSONString(Id) + '"}');
    Exit;
  end;
  if Name = 'toggleCardMaximized' then
  begin
    // models/users.js: profile.cardMaximized becomes the opposite of what it was.
    if not T.Db.Exec('UPDATE users SET profile_json=json_set(CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END,' +
      '''$.cardMaximized'',json(CASE WHEN json_valid(profile_json) AND json_extract(profile_json,''$.cardMaximized'')=1 ' +
      'THEN ''false'' ELSE ''true'' END)) WHERE id=' + QuotedStr(S.UserId) + ';') then
    begin SendJsonAnswer(Response, 500, '{"error":500,"reason":"Could not save"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":1}');
    Exit;
  end;
  if Name = 'toggleBoardStar' then
  begin
    // models/users.js: [boardId], the board in the user's starredBoards or out of it.
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 1) and (TJSONArray(Args).Items[0].JSONType = jtString)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Code := ToggleViewBoardStar(T.Db, S.UserId, TJSONArray(Args).Items[0].AsString, Error);
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":' + IntToStr(Code) + ',"reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":1}');
    Exit;
  end;
  if Name = 'setCreateUser' then
  begin
    // WeKan's setCreateUser: [fullname, username, initials, password, isAdmin,
    // isActive (the form's inverted select: loginDisabled), email, orgs,
    // teams, boards], by a site admin; it answers nothing.
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      Code := 400;
      if (Args is TJSONArray) and (TJSONArray(Args).Count = 10) then
      begin
        Code := 200;
        for n := 0 to 6 do if TJSONArray(Args).Items[n].JSONType <> jtString then Code := 400;
        for n := 7 to 9 do if TJSONArray(Args).Items[n].JSONType <> jtArray then Code := 400;
      end;
      if Code <> 200 then begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Code := AdminCreateViewUser(T, S.UserId, TJSONArray(Args).Items[0].AsString, TJSONArray(Args).Items[1].AsString,
        TJSONArray(Args).Items[2].AsString, TJSONArray(Args).Items[3].AsString, TJSONArray(Args).Items[4].AsString,
        TJSONArray(Args).Items[5].AsString, TJSONArray(Args).Items[6].AsString, Id, Error);
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":"' + StringToJSONString(Id) + '"}');
    Exit;
  end;
  if (Name = 'applySwimlaneHeight') or (Name = 'applySwimlaneHeightToStorage') then
  begin
    Args := nil;
    try
      try Args := GetJSON(Request.Content); except end;
      Code := 400;
      Error := 'Match failed';
      if (Args is TJSONArray) and (Args.Count = 3) and (Args.Items[0].JSONType = jtString) and
        (Args.Items[1].JSONType = jtString) and (Args.Items[2].JSONType = jtNumber) then
      begin
        Id := Args.Items[0].AsString;
        if not ProfileMapKey(Id) or not ProfileMapKey(Args.Items[1].AsString) then Error := 'invalid-map-key'
        else if (Args.Items[2].AsFloat < 100) or (Args.Items[2].AsFloat > 2000) then Error := 'invalid-height'
        else if BoardSettingFlag(T.Db, Id, 'swimlaneHeightResizeLocked', False) or
          (Length(T.Db.Query('SELECT 1 FROM swimlanes WHERE boardId=' + QuotedStr(Id) +
            ' AND id=' + QuotedStr(Args.Items[1].AsString) + ' AND archived=0;')) <> 1) then
        begin Code := 403; Error := 'error-notAuthorized'; end
        else Code := SetViewProfileValue(T, S.UserId, 'swimlaneHeights', Id, Args.Items[1].AsString, Args.Items[2].AsJSON, Error);
      end;
    finally Args.Free; end;
    if Code = 200 then SendJsonAnswer(Response, 200, '{"result":null}')
    else SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}');
    Exit;
  end;
  if Name = 'applyListWidth' then
  begin
    Args := nil;
    try
      try Args := GetJSON(Request.Content); except end;
      Code := 400;
      Error := 'Match failed';
      if (Args is TJSONArray) and (Args.Count = 4) and
        (Args.Items[0].JSONType = jtString) and (Args.Items[1].JSONType = jtString) and
        (Args.Items[2].JSONType = jtNumber) and (Args.Items[3].JSONType = jtNumber) then
      begin
        Id := Args.Items[0].AsString;
        if not BoardCanWrite(T.Db, S.UserId, Id) or BoardSettingFlag(T.Db, Id, 'listWidthResizeLocked', False) then
        begin Code := 403; Error := 'error-notAuthorized'; end
        else if (Args.Items[2].AsFloat >= 200) and (Args.Items[2].AsFloat <= 1000) then
        begin
          R := T.Db.Query('SELECT id FROM lists WHERE id=' + QuotedStr(Args.Items[1].AsString) +
            ' AND boardId=' + QuotedStr(Id) + ' AND deletedAt IS NULL;');
          if Length(R) <> 1 then begin Code := 403; Error := 'error-notAuthorized'; end
          else if T.Db.Exec('UPDATE lists SET width=' + Args.Items[2].AsJSON +
            ',modifiedAt=' + QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now))) +
            ' WHERE id=' + QuotedStr(R[0][0]) + ' AND boardId=' + QuotedStr(Id) + ' AND deletedAt IS NULL;') then Code := 200
          else begin Code := 500; Error := 'Could not save'; end;
        end
        else Error := 'invalid-width';
      end;
    finally Args.Free; end;
    if Code = 200 then SendJsonAnswer(Response, 200, '{"result":true}')
    else SendJsonAnswer(Response, Code, '{"error":"' + E(Error) + '","reason":"' + E(Error) + '"}');
    Exit;
  end;
  if (Name = 'setFixedListWidthEnabled') or (Name = 'setFixedListWidth') or (Name = 'applyListWidthToStorage') then
  begin
    // server/models/users.js (#5729, #6465): the user's own same width for
    // every list of a board - on or off, and its width - and a list's own
    // personal width with its constraint; a width is 200 to 1000.
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      Code := 400;
      if Args is TJSONArray then
        if Name = 'setFixedListWidthEnabled' then
        begin
          if (TJSONArray(Args).Count = 2) and (TJSONArray(Args).Items[0].JSONType = jtString) and
            (TJSONArray(Args).Items[1].JSONType = jtBoolean) then
            Code := SetViewProfileValue(T, S.UserId, 'fixedListWidthBoards', TJSONArray(Args).Items[0].AsString, '',
              TJSONArray(Args).Items[1].AsJSON, Error);
        end
        else if Name = 'setFixedListWidth' then
        begin
          if (TJSONArray(Args).Count = 2) and (TJSONArray(Args).Items[0].JSONType = jtString) and
            (TJSONArray(Args).Items[1].JSONType = jtNumber) then
          begin
            if (TJSONArray(Args).Items[1].AsFloat < 200) or (TJSONArray(Args).Items[1].AsFloat > 1000) then
            begin SendJsonAnswer(Response, 400, '{"error":"invalid-width","reason":"Width must be >= 200"}'); Exit; end;
            Code := SetViewProfileValue(T, S.UserId, 'fixedListWidths', TJSONArray(Args).Items[0].AsString, '',
              TJSONArray(Args).Items[1].AsJSON, Error);
          end;
        end
        else if (TJSONArray(Args).Count = 4) and (TJSONArray(Args).Items[0].JSONType = jtString) and
          (TJSONArray(Args).Items[1].JSONType = jtString) and (TJSONArray(Args).Items[2].JSONType = jtNumber) and
          (TJSONArray(Args).Items[3].JSONType = jtNumber) then
        begin
          if (TJSONArray(Args).Items[2].AsFloat < 200) or (TJSONArray(Args).Items[2].AsFloat > 1000) then
          begin SendJsonAnswer(Response, 400, '{"error":"invalid-width","reason":"Width must be >= 200"}'); Exit; end;
          Code := SetViewProfileValue(T, S.UserId, 'listWidths', TJSONArray(Args).Items[0].AsString,
            TJSONArray(Args).Items[1].AsString, TJSONArray(Args).Items[2].AsJSON, Error);
          if Code = 200 then
            Code := SetViewProfileValue(T, S.UserId, 'listConstraints', TJSONArray(Args).Items[0].AsString,
              TJSONArray(Args).Items[1].AsString, TJSONArray(Args).Items[3].AsJSON, Error);
        end;
      if (Code = 400) and (Error = '') then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":' + IntToStr(Code) + ',"reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":true}');
    Exit;
  end;
  if (Name = 'setUsername') or (Name = 'setEmail') then
  begin
    // server/models/users.js: [value, userId].
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 2) and (TJSONArray(Args).Items[0].JSONType = jtString) and
        (TJSONArray(Args).Items[1].JSONType = jtString)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      if Name = 'setUsername' then
        Code := ViewSetUsername(T, S.UserId, TJSONArray(Args).Items[1].AsString, TJSONArray(Args).Items[0].AsString, Error)
      else
        Code := ViewSetEmail(T, S.UserId, TJSONArray(Args).Items[1].AsString, TJSONArray(Args).Items[0].AsString, Error);
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":null}');
    Exit;
  end;
  if Name = 'archiveSelectedCards' then
  begin
    // server/models/cards.js: [boardId, [cardId, ...]].
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 2) and (TJSONArray(Args).Items[0].JSONType = jtString) and
        (TJSONArray(Args).Items[1].JSONType = jtArray)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      SetLength(Ids, TJSONArray(TJSONArray(Args).Items[1]).Count);
      for n := 0 to High(Ids) do
      begin
        if TJSONArray(TJSONArray(Args).Items[1]).Items[n].JSONType <> jtString then
        begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
        Ids[n] := TJSONArray(TJSONArray(Args).Items[1]).Items[n].AsString;
      end;
      Code := ArchiveViewCards(T, S.UserId, TJSONArray(Args).Items[0].AsString, Ids, Error);
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    // WeKan's answer: how many were archived.
    AnnounceToAll;
    // Each card once, as the selection was taken.
    n := 0;
    for Code := 0 to High(Ids) do
      if not AnsiMatchStr(Ids[Code], Copy(Ids, 0, Code)) then Inc(n);
    SendJsonAnswer(Response, 200, '{"result":{"archived":' + IntToStr(n) + '}}');
    Exit;
  end;
  if Name = 'createBoardFromCard' then
  begin
    // server/models/cards.js: [cardId, title?].
    Args := nil;
    CardTitle := '';
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count >= 1) and (TJSONArray(Args).Count <= 2) and
        (TJSONArray(Args).Items[0].JSONType = jtString) and ((TJSONArray(Args).Count = 1) or
        (TJSONArray(Args).Items[1].JSONType in [jtString, jtNull]))) then
      begin SendJsonAnswer(Response, 400, '{"error":"Match.Error","reason":"Match failed"}'); Exit; end;
      Id := TJSONArray(Args).Strings[0];
      if (TJSONArray(Args).Count = 2) and (TJSONArray(Args).Items[1].JSONType = jtString) then CardTitle := TJSONArray(Args).Strings[1];
    finally
      Args.Free;
    end;
    RulesWords := TWLTranslator.Create(ViewerLanguage(T.Db, S, Request));
    try
      Code := CreateBoardFromViewCard(T, S.UserId, Id, CardTitle, RulesWords.Text('default', 'Default'), NewBoard, Error);
    finally
      RulesWords.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    AnnounceToAll;
    SendJsonAnswer(Response, 200, '{"result":"' + StringToJSONString(NewBoard) + '"}');
    Exit;
  end;
  if (Name = 'updateListSort') or (Name = '/lists/update') then
  begin
    // server/models/lists.js updateListSort: [listId, boardId, {sort, swimlaneId,
    // updatedAt, modifiedAt}], by whoever may change the board (#5462, #5997);
    // and the collection's own update, [{_id}, {$set: {sort / swimlaneId}}], as
    // WeKan's allow rule answers it: 403 "Access denied" without write access.
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count >= 2)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Selector := nil;
      if Name = 'updateListSort' then
      begin
        if not ((TJSONArray(Args).Count = 3) and (TJSONArray(Args).Items[0].JSONType = jtString) and
          (TJSONArray(Args).Items[1].JSONType = jtString) and (TJSONArray(Args).Items[2].JSONType = jtObject)) then
        begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
        Id := TJSONArray(Args).Items[0].AsString;
        Code := SetViewListSort(T, S.UserId, TJSONArray(Args).Items[1].AsString, Id, TJSONObject(TJSONArray(Args).Items[2]), Error);
      end
      else
      begin
        if not ((TJSONArray(Args).Items[0].JSONType = jtObject) and (TJSONArray(Args).Items[1].JSONType = jtObject) and
          (TJSONObject(TJSONArray(Args).Items[0]).Find('_id') is TJSONString) and
          (TJSONObject(TJSONArray(Args).Items[1]).Find('$set') is TJSONObject)) then
        begin SendJsonAnswer(Response, 403, '{"error":403,"reason":"Access denied"}'); Exit; end;
        Id := TJSONObject(TJSONArray(Args).Items[0]).Get('_id', '');
        R := T.Db.Query('SELECT boardId FROM lists WHERE id=' + QuotedStr(Id) + ';');
        if Length(R) <> 1 then begin SendJsonAnswer(Response, 403, '{"error":403,"reason":"Access denied"}'); Exit; end;
        Code := SetViewListSort(T, S.UserId, R[0][0], Id, TJSONObject(TJSONObject(TJSONArray(Args).Items[1]).Find('$set')), Error);
        if Code <> 200 then begin SendJsonAnswer(Response, 403, '{"error":403,"reason":"Access denied"}'); Exit; end;
        SendJsonAnswer(Response, 200, '{"result":1}');
        Exit;
      end;
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":null}');
    Exit;
  end;
  if (Name = 'acceptInvite') or (Name = 'quitBoard') then
  begin
    // server/models/boards.js: [boardId]. acceptInvite answers false without an
    // invitation (#4730); quitBoard leaves the board and clears the invitation.
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 1) and (TJSONArray(Args).Items[0].JSONType = jtString)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Id := TJSONArray(Args).Items[0].AsString;
    finally
      Args.Free;
    end;
    if Name = 'acceptInvite' then Code := AcceptViewInvite(T, S.UserId, Id, Error)
    else Code := QuitViewBoard(T, S.UserId, Id, Error);
    if Code = 204 then begin SendJsonAnswer(Response, 200, '{"result":false}'); Exit; end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":true}');
    Exit;
  end;
  // The users collection's own update: the tray's read marks and removals
  // of the user's own notifications, and nothing else - WeKan's allow and
  // deny rules refuse a client writing an account, its invitations
  // (InviteProfileBleed) and its notification list (TrayBleed) included.
  if Name = '/users/update' then
  begin
    Code := ViewUsersUpdate(T.Db, S.UserId, Request.Content);
    // Else Card Settings' own: the user's split and labels text override
    // (wlcardst). Each refuses without writing what is not its own.
    if Code <> 200 then
    begin
      Args := nil;
      try
        try
          Args := GetJSON(Request.Content);
        except
          Args := nil;
        end;
        if (Args is TJSONArray) and (CardSettingsMethod(T, S.UserId, Name, TJSONArray(Args), Error) = 200) then Code := 200;
      finally
        Args.Free;
      end;
    end;
    if Code = 200 then SendJsonAnswer(Response, 200, '{"result":1}')
    else SendJsonAnswer(Response, Code, '{"error":' + IntToStr(Code) + ',"reason":"Access denied"}');
    Exit;
  end;
  if Name = 'setMobileMode' then
  begin
    // server/models/users.js: [enabled], a boolean, as profile.mobileMode.
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 1) and (TJSONArray(Args).Items[0].JSONType = jtBoolean)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Id := IfThen(TJSONArray(Args).Items[0].AsBoolean, 'true', 'false');
    finally
      Args.Free;
    end;
    if not T.Db.Exec('UPDATE users SET profile_json=json_set(CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END,' +
      '''$.mobileMode'',json(' + QuotedStr(Id) + ')) WHERE id=' + QuotedStr(S.UserId) + ';') then
    begin SendJsonAnswer(Response, 500, '{"error":500,"reason":"Could not save"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":null}');
    Exit;
  end;
  if Name = 'setPassword' then
  begin
    // WeKan's setPassword (server/models/users.js): [newPassword, userId], a
    // site admin's; every session of that user is signed out.
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 2) and (TJSONArray(Args).Items[0].JSONType = jtString) and
        (TJSONArray(Args).Items[1].JSONType = jtString)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      if not IsSiteAdmin(T.Db, S.UserId) then begin SendJsonAnswer(Response, 403, '{"error":"not-authorized","reason":"Access denied"}'); Exit; end;
      Code := ViewSetPassword(T, S.UserId, TJSONArray(Args).Items[1].AsString, TJSONArray(Args).Items[0].AsString, Error);
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":null}');
    Exit;
  end;
  if Name = 'setLanguage' then
  begin
    // server/models/users.js: [language], a supported one, as profile.language.
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 1) and (TJSONArray(Args).Items[0].JSONType = jtString)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      if not FindLanguage(TJSONArray(Args).Items[0].AsString, Lang) then
      begin SendJsonAnswer(Response, 400, '{"error":"invalid-language","reason":"Language is not supported"}'); Exit; end;
    finally
      Args.Free;
    end;
    if not T.Db.Exec('UPDATE users SET profile_json=json_set(CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END,' +
      '''$.language'',' + QuotedStr(Lang.Tag) + ') WHERE id=' + QuotedStr(S.UserId) + ';') then
    begin SendJsonAnswer(Response, 500, '{"error":500,"reason":"Could not save"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":null}');
    Exit;
  end;
  if Name = 'toggleCustomFieldsGrid' then
  begin
    // models/users.js toggleFieldsGrid: profile.customFieldsGrid becomes the opposite.
    if not T.Db.Exec('UPDATE users SET profile_json=json_set(CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END,' +
      '''$.customFieldsGrid'',json(CASE WHEN json_valid(profile_json) AND json_extract(profile_json,''$.customFieldsGrid'')=1 ' +
      'THEN ''false'' ELSE ''true'' END)) WHERE id=' + QuotedStr(S.UserId) + ';') then
    begin SendJsonAnswer(Response, 500, '{"error":500,"reason":"Could not save"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":1}');
    Exit;
  end;
  if Name = 'setListCollapsedState' then
  begin
    // server/models/users.js: [boardId, "listId:swimlaneId" or listId,
    // collapsed], the user's own profile.collapsedLists[boardId][key] (#6712).
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 3) and (TJSONArray(Args).Items[0].JSONType = jtString) and
        (TJSONArray(Args).Items[1].JSONType = jtString) and (TJSONArray(Args).Items[2].JSONType = jtBoolean)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Code := SetViewProfileFold(T, S.UserId, 'collapsedLists', TJSONArray(Args).Items[0].AsString,
        TJSONArray(Args).Items[1].AsString, TJSONArray(Args).Items[2].AsBoolean, Error);
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":' + IntToStr(Code) + ',"reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":null}');
    Exit;
  end;
  if (Name = 'setSwimlaneCollapsedState') or (Name = 'setCardCollapsedState') then
  begin
    // server/models/users.js: [boardId, swimlaneId, collapsed], the user's own
    // profile.collapsedSwimlanes[boardId][swimlaneId]; keys are ids only
    // (assertSafeMapKey), and of a board the user may read.
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count = 3) and (TJSONArray(Args).Items[0].JSONType = jtString) and
        (TJSONArray(Args).Items[1].JSONType = jtString) and (TJSONArray(Args).Items[2].JSONType = jtBoolean)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Code := SetViewProfileFold(T, S.UserId, IfThen(Name = 'setCardCollapsedState', 'collapsedCards', 'collapsedSwimlanes'), TJSONArray(Args).Items[0].AsString,
        TJSONArray(Args).Items[1].AsString, TJSONArray(Args).Items[2].AsBoolean, Error);
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":' + IntToStr(Code) + ',"reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":null}');
    Exit;
  end;
  if Name = 'createListAfter' then
  begin
    // server/models/lists.js: {title, boardId, swimlaneId, afterListId, type};
    // it answers the new list's id.
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if not ((Args is TJSONArray) and (TJSONArray(Args).Count >= 1) and (TJSONArray(Args).Items[0] is TJSONObject)) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Selector := TJSONObject(TJSONArray(Args).Items[0]);
      if (Selector.Find('title') = nil) or (Selector.Find('title').JSONType <> jtString) or
        (Selector.Find('boardId') = nil) or (Selector.Find('boardId').JSONType <> jtString) then
      begin SendJsonAnswer(Response, 400, '{"error":400,"reason":"Match failed"}'); Exit; end;
      Code := CreateViewList(T, S.UserId, Selector.Get('boardId', ''),
        Selector.Get('swimlaneId', ''), Selector.Get('afterListId', ''), Selector.Get('title', ''), Id, Error);
    finally
      Args.Free;
    end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":' + IntToStr(Code) + ',"reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":"' + StringToJSONString(Id) + '"}');
    Exit;
  end;
  if Name = '/checklists/remove' then
  begin
    // The collection's own method (server/permissions/checklists.js): a
    // checklist by its id only, removed by whoever may change its card, with
    // its items and nobody else's (#6816); it answers how many it removed.
    Id := '';
    Args := nil;
    try
      try
        Args := GetJSON(Request.Content);
      except
        Args := nil;
      end;
      if (Args is TJSONArray) and (TJSONArray(Args).Count >= 1) and (TJSONArray(Args).Items[0] is TJSONObject) then
      begin
        Selector := TJSONObject(TJSONArray(Args).Items[0]);
        if (Selector.Count = 1) and (Selector.Names[0] = '_id') and (Selector.Items[0].JSONType = jtString) then
          Id := Selector.Items[0].AsString;
      end;
    finally
      Args.Free;
    end;
    if (Id = '') or (Pos(#0, Id) > 0) then
    begin
      SendJsonAnswer(Response, 403, '{"error":403,"reason":"Not permitted. Untrusted code may only remove documents by ID."}');
      Exit;
    end;
    R := T.Db.Query('SELECT l.cardId,c.boardId FROM checklists l JOIN cards c ON c.id=l.cardId WHERE l.id=' + QuotedStr(Id) + ' LIMIT 1;');
    if Length(R) <> 1 then begin SendJsonAnswer(Response, 200, '{"result":0}'); Exit; end;
    Code := DeleteViewChecklist(T, S.UserId, R[0][1], R[0][0], Id, Error);
    if Code = 403 then
    begin SendJsonAnswer(Response, 403, '{"error":403,"reason":"Access denied"}'); Exit; end;
    if Code <> 200 then
    begin SendJsonAnswer(Response, Code, '{"error":' + IntToStr(Code) + ',"reason":"' + StringToJSONString(Error) + '"}'); Exit; end;
    SendJsonAnswer(Response, 200, '{"result":1}');
    Exit;
  end;
  SendJsonAnswer(Response, 404, '{"error":404,"reason":"Method ''' + StringToJSONString(Name) + ''' not found"}');
end;

// The parts of a path, each decoded: /b/x/cards/y -> b, x, cards, y.
function PathParts(const Path: string): TStringArray;
var Rest: string; At: Integer;
begin
  Result := nil;
  Rest := Path;
  if (Rest <> '') and (Rest[1] = '/') then Delete(Rest, 1, 1);
  while Rest <> '' do
  begin
    At := Pos('/', Rest);
    if At = 0 then At := Length(Rest) + 1;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := HTTPDecode(Copy(Rest, 1, At - 1));
    Delete(Rest, 1, At);
  end;
end;

// The signed-in user as WeKan's client knows it: _id, username, profile.
function UserJson(Db: TWLDb; const UserId: string): string;
var R: TWLRows; Profile: string;
begin
  R := Db.Query('SELECT id,username,CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END FROM users WHERE id=' +
    QuotedStr(UserId) + ' LIMIT 1;');
  if Length(R) <> 1 then Exit('{}');
  Profile := R[0][2];
  if (Profile = '') or (Profile[1] <> '{') then Profile := '{}';
  // isAdmin as Meteor.user() has it: the site admin's Admin Panel.
  Result := '{"_id":"' + StringToJSONString(R[0][0]) + '","username":"' + StringToJSONString(R[0][1]) + '","profile":' + Profile +
    ',"isAdmin":' + IfThen(IsSiteAdmin(Db, R[0][0]), 'true', 'false') + '}';
end;

// cardAttachmentsPopup's upload: one file, onto a live card of a board the
// user may change, stored as the HTML4 view's upload stores it.
function AddViewAttachment(const T: TWLTenant; const UserId, BoardId, CardId: string; Request: TRequest;
  out Error: string): Integer;
var Rows: TWLRows; Upload: TUploadedFile; FileType, Id, Raw, Clean, Removed: string; Changed: Boolean;
  Body: TStream;
begin
  Error := '';
  if (BoardId = '') or (CardId = '') or (Pos(#0, BoardId + CardId) > 0) then begin Error := 'Card not found'; Exit(404); end;
  if not BoardCanWrite(T.Db, UserId, BoardId) then begin Error := 'Board access forbidden'; Exit(403); end;
  Rows := T.Db.Query('SELECT swimlaneId,listId FROM cards WHERE id=' + QuotedStr(CardId) + ' AND boardId=' + QuotedStr(BoardId) +
    ' AND archived=0 AND deletedAt IS NULL;');
  if Length(Rows) <> 1 then begin Error := 'Card not found'; Exit(404); end;
  if Request.Files.Count <> 1 then begin Error := 'Upload failed'; Exit(400); end;
  Upload := Request.Files[0];
  if (Upload.FieldName <> 'file') or (Upload.FileName = '') or (Pos(#0, Upload.FileName + Upload.ContentType) > 0) or
    (Pos(#13, Upload.ContentType) > 0) or (Pos(#10, Upload.ContentType) > 0) then
  begin Error := 'Upload failed'; Exit(400); end;
  FileType := Upload.ContentType;
  if FileType = '' then FileType := 'application/octet-stream';
  // An SVG is stored sanitized (models/lib/sanitizeUploadedFile.js); active
  // markup taken out of it is a stored-XSS attempt defused, and is recorded.
  // One that is not well-formed is kept as it came, and only downloaded.
  Body := Upload.Stream;
  Clean := '';
  if IsSvg(FileType, Upload.FileName) and (Upload.Stream.Size <= MAX_SVG_BYTES) then
  begin
    SetLength(Raw, Upload.Stream.Size);
    Upload.Stream.Position := 0;
    if Length(Raw) > 0 then Upload.Stream.ReadBuffer(Raw[1], Length(Raw));
    Upload.Stream.Position := 0;
    if SanitizeSvg(Raw, Clean, Changed, Removed) then
    begin
      FileType := 'image/svg+xml';
      Body := TStringStream.Create(Clean);
      if Changed then
      try
        RecordSecurityEvent(T.Db, UserId, 'FileBleed', 'fileUpload', 'file', 'medium', 'CWE-79', 'sanitized',
          'removed active content (JavaScript / XML) from file content "' + ExtractFileName(Upload.FileName) + '": ' + Removed);
      except { logging must never break the upload } end;
    end
    else FileType := 'application/octet-stream';
  end
  // One too large to read is no image either.
  else if IsSvg(FileType, Upload.FileName) then FileType := 'application/octet-stream';
  try
    if not StoreAttachment(T, UserId, BoardId, Rows[0][0], Rows[0][1], CardId, ExtractFileName(Upload.FileName), FileType,
      Body, Id, True) then
    begin Error := 'Upload failed'; Exit(500); end;
  finally
    if Body <> Upload.Stream then Body.Free;
  end;
  Result := 200;
end;

// The attachment's delete, by whoever may change the board, of that card only.
function DeleteViewAttachment(const T: TWLTenant; const UserId, BoardId, CardId, AttachmentId: string; out Error: string): Integer;
begin
  Error := '';
  if (AttachmentId = '') or (Pos(#0, BoardId + CardId + AttachmentId) > 0) then begin Error := 'Attachment not found'; Exit(404); end;
  if not BoardCanWrite(T.Db, UserId, BoardId) then begin Error := 'Board access forbidden'; Exit(403); end;
  if Length(T.Db.Query('SELECT 1 FROM attachments WHERE id=' + QuotedStr(AttachmentId) + ' AND boardId=' + QuotedStr(BoardId) +
    ' AND cardId=' + QuotedStr(CardId) + ';')) <> 1 then begin Error := 'Attachment not found'; Exit(404); end;
  if not DeleteStoredAttachment(T, UserId, BoardId, AttachmentId, CardId) then begin Error := 'Could not delete attachment'; Exit(500); end;
  Result := 200;
end;

const
  // WeKan's avatarServer.js: an uploaded avatar is at most 72 KB.
  MAX_AVATAR_BYTES = 72000;

// The picture a file's first bytes are, by their magic (PNG, JPEG, GIF,
// WebP); '' for anything else - an SVG or a page among them.
function AvatarImageType(const Head: RawByteString): string;
begin
  Result := '';
  if Copy(Head, 1, 8) = #$89'PNG'#13#10#26#10 then Result := 'image/png'
  else if Copy(Head, 1, 3) = #$FF#$D8#$FF then Result := 'image/jpeg'
  else if (Copy(Head, 1, 6) = 'GIF87a') or (Copy(Head, 1, 6) = 'GIF89a') then Result := 'image/gif'
  else if (Copy(Head, 1, 4) = 'RIFF') and (Copy(Head, 9, 4) = 'WEBP') then Result := 'image/webp';
end;

procedure EnsureAvatarTable(Db: TWLDb);
begin
  Db.Exec('CREATE TABLE IF NOT EXISTS _wl_avatars(id TEXT PRIMARY KEY, userId TEXT NOT NULL, type TEXT NOT NULL, name TEXT NOT NULL, createdAt TEXT NOT NULL);');
end;

// POST /profile/avatar: the user's own new avatar (Member Settings / Edit
// Profile, Weddy's uploadAvatar): one raster image, by its content, of at
// most 72 KB, unless Admin Panel blocks avatar uploads. Stored in the file
// store, recorded for serving, in a shared store as WeKan's avatars row too,
// and made the profile's avatarUrl. 200, or a code and the reason.
function UploadAvatar(const T: TWLTenant; const UserId: string; Request: TRequest; out Error: string): Integer;
var Upload: TUploadedFile; Data: RawByteString; Typ, Id, Path, Name, Ext: string; F: TFileStream; Doc: TJSONObject; i: Integer;
begin
  Error := '';
  if AvatarUploadBlocked(T.Db) then begin Error := 'avatars-upload-blocked-description'; Exit(403); end;
  if (Request.Files.Count <> 1) or (Request.Files[0].FieldName <> 'avatar') then begin Error := 'avatar-too-big'; Exit(400); end;
  Upload := Request.Files[0];
  if (Upload.Size > MAX_AVATAR_BYTES) or (Upload.Size <= 0) then begin Error := 'avatar-too-big'; Exit(400); end;
  SetLength(Data, Upload.Size);
  Upload.Stream.Position := 0;
  Upload.Stream.ReadBuffer(Data[1], Upload.Size);
  Typ := AvatarImageType(Data);
  if Typ = '' then begin Error := 'avatar-too-big'; Exit(400); end;
  Id := NewId;
  Path := StoreFilePath(T.FilesDir, 'avatars', Id);
  ForceDirectories(ExtractFilePath(Path));
  F := TFileStream.Create(Path, fmCreate);
  try
    F.WriteBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
  // The name kept only for the download's filename, safe characters only.
  Name := '';
  for i := 1 to Length(Upload.FileName) do
    if Upload.FileName[i] in ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.'] then Name := Name + Upload.FileName[i];
  if Name = '' then Name := 'avatar';
  Ext := Copy(Typ, 7, MaxInt);
  EnsureAvatarTable(T.Db);
  if not T.Db.Exec('INSERT INTO _wl_avatars(id,userId,type,name,createdAt) VALUES(' + QuotedStr(Id) + ',' + QuotedStr(UserId) + ',' +
    QuotedStr(Typ) + ',' + QuotedStr(Name) + ',' + QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now))) + ');') then
  begin DeleteFile(Path); Error := 'Could not save'; Exit(500); end;
  if IsShared(T.Db) then
  begin
    Doc := TJSONObject.Create(['_id', Id, 'name', Name, 'extension', Ext, 'ext', Ext, 'extensionWithDot', '.' + Ext, 'type', Typ,
      'mime', Typ, 'mime-type', Typ, 'size', Length(Data), 'userId', UserId, 'isImage', True, 'path', Path, '_collectionName', 'avatars',
      '_downloadRoute', '/cdn/storage', 'public', False, 'meta', TJSONObject.Create,
      'versions', TJSONObject.Create(['original', TJSONObject.Create(['path', Path, 'size', Length(Data), 'type', Typ, 'extension', Ext,
        'storage', 'fs'])])]);
    try
      try
        T.Db.Exec(InsertDocSql(T.Db, 'avatars', Doc, ''));
      except
        // WeLite serves it from _wl_avatars either way.
      end;
    finally
      Doc.Free;
    end;
  end;
  if not SetProfileField(T.Db, UserId, 'avatarUrl', '"/cdn/storage/avatars/' + Id + '"') then begin Error := 'Could not save'; Exit(500); end;
  Result := 200;
end;

// WeKan's changeAvatarPopup (userAvatar.jade): the user's uploaded avatars,
// each to choose or delete, the initials, and the upload unless Admin Panel
// blocks it. Error: a refused upload's reason, shown with the pop-over
// opened at once.
function ChangeAvatarPopup(Db: TWLDb; Words: TWLTranslator; const UserId, Error: string): string;
var R: TWLRows; Current, Item, Msg: string; i: Integer;
begin
  EnsureAvatarTable(Db);
  Current := ProfileField(Db, UserId, 'avatarUrl');
  R := Db.Query('SELECT id,name FROM _wl_avatars WHERE userId=' + QuotedStr(UserId) + ' ORDER BY createdAt,id;');
  Result := '<template class="js-pop-over-template" data-pop="change-avatar" data-popup="changeAvatarPopup" data-title="' +
    HtmlAttr(Words.Text('changeAvatarPopup-title', 'Change Avatar')) + '"><div class="content">';
  if Error <> '' then
  begin
    Msg := StringReplace(Words.Text(Error, Error), '__size__', '72 KB', [rfReplaceAll]);
    Result := Result + '<div class="warning">' + E(Msg) + '</div>';
  end;
  Result := Result + '<ul class="pop-over-list avatar-list">';
  for i := 0 to High(R) do
  begin
    Item := '/cdn/storage/avatars/' + R[i][0];
    Result := Result + '<li class="avatar-list-item' + IfThen(Item = Current, ' selected', '') + '">' +
      '<form method="post" action="/profile/avatar/select" class="js-avatar-select-form"><input type="hidden" name="avatarId" value="' +
      HtmlAttr(R[i][0]) + '"><button type="submit" class="js-select-avatar avatar-list-select" title="' + HtmlAttr(R[i][1]) +
      '"><span class="member"><img class="avatar avatar-image" src="' + HtmlAttr(Item) + '" alt=""></span><span class="avatar-list-info">' +
      '<span class="avatar-list-name">' + E(R[i][1]) + '</span></span>' + IfThen(Item = Current, '<i class="fa fa-check avatar-list-check"></i>', '') +
      '</button></form><form method="post" action="/profile/avatar/delete" class="js-avatar-delete-form"><input type="hidden" name="avatarId" value="' +
      HtmlAttr(R[i][0]) + '"><button type="submit" class="js-delete-avatar avatar-list-delete" data-avatar-id="' + HtmlAttr(R[i][0]) +
      '" title="' + HtmlAttr(Words.Text('delete', 'Delete')) + '" data-confirm="' + HtmlAttr(Words.Text('delete-avatar-confirm',
      'Are you sure you want to delete this avatar?')) + '"><i class="fa fa-trash"></i></button></form></li>';
  end;
  Result := Result + '<li class="avatar-list-item' + IfThen(Current = '', ' selected', '') + '"><form method="post" action="/profile/avatar/select" ' +
    'class="js-avatar-select-form"><input type="hidden" name="avatarId" value=""><button type="submit" class="js-select-initials avatar-list-select">' +
    '<span class="avatar-list-info"><span class="avatar-list-name">' + E(Words.Text('initials', 'Initials')) + '</span> <span class="sub-name">' +
    E(Words.Text('default-avatar', 'Default avatar')) + '</span></span>' + IfThen(Current = '', '<i class="fa fa-check avatar-list-check"></i>', '') +
    '</button></form></li></ul>';
  if not AvatarUploadBlocked(Db) then
    Result := Result + '<form method="post" action="/profile/avatar" enctype="multipart/form-data" class="js-avatar-upload-form">' +
      '<input class="js-upload-avatar-input" type="file" name="avatar" accept="image/png,image/jpeg,image/gif,image/webp" required>' +
      '<p class="avatar-upload-hints">' + E(Words.Text('max-avatar-filesize', 'Max avatar filesize in bytes:')) + ' ' + IntToStr(MAX_AVATAR_BYTES) +
      '<br>' + E(Words.Text('allowed-avatar-filetypes', 'Allowed avatar filetypes:')) + ' PNG, JPEG, GIF, WebP</p>' +
      '<button type="submit" class="full primary js-upload-avatar"><i class="fa fa-upload"></i> ' + E(Words.Text('upload-avatar', 'Upload an avatar')) +
      '</button></form>';
  Result := Result + '</div></template>';
  if Error <> '' then Result := Result + '<span class="js-open-pop-on-load" data-pop="change-avatar" hidden></span>';
end;

// changeAvatarPopup's choice: one of the user's own avatars, or '' for the
// initials (WeKan's setAvatarUrl / setAvatarUrl('')).
function SelectAvatar(Db: TWLDb; const UserId, AvatarId: string): Boolean;
begin
  EnsureAvatarTable(Db);
  if AvatarId = '' then Exit(SetProfileField(Db, UserId, 'avatarUrl', ''));
  if (Pos(#0, AvatarId) > 0) or (Length(Db.Query('SELECT 1 FROM _wl_avatars WHERE id=' + QuotedStr(AvatarId) + ' AND userId=' +
    QuotedStr(UserId) + ';')) <> 1) then Exit(False);
  Result := SetProfileField(Db, UserId, 'avatarUrl', '"/cdn/storage/avatars/' + AvatarId + '"');
end;

// deleteAvatarPopup's Delete: one of the user's own avatars, its file and its
// row; the profile back to the initials when it was the one shown.
function DeleteAvatar(const T: TWLTenant; const UserId, AvatarId: string): Boolean;
var Raw, Tbl: string;
begin
  EnsureAvatarTable(T.Db);
  if (AvatarId = '') or (Pos(#0, AvatarId) > 0) or (Length(T.Db.Query('SELECT 1 FROM _wl_avatars WHERE id=' + QuotedStr(AvatarId) +
    ' AND userId=' + QuotedStr(UserId) + ';')) <> 1) then Exit(False);
  if not T.Db.Exec('DELETE FROM _wl_avatars WHERE id=' + QuotedStr(AvatarId) + ';') then Exit(False);
  DeleteFile(StoreFilePath(T.FilesDir, 'avatars', AvatarId));
  if IsShared(T.Db) then
  try
    T.Db.Exec('DELETE FROM avatars WHERE id=' + QuotedStr(AvatarId) + ';');
  except
  end;
  if ProfileField(T.Db, UserId, 'avatarUrl') = '/cdn/storage/avatars/' + AvatarId then SetProfileField(T.Db, UserId, 'avatarUrl', '');
  Result := True;
end;

// /cdn/storage/avatars/:id[/original/:name]: an uploaded avatar, for a
// signed-in user - or for anybody when its owner is on a public board
// (WeKan's Avatars.protected; refused otherwise, as PortraitBleed). Only the picture it is, never
// a page (nosniff, sandboxed). An anonymous request for an avatar there is
// none of is refused and recorded (RelicAvatarBleed).
function ServeAvatarFile(Request: TRequest; Response: TResponse; const Path: string): Boolean;
var T: TWLTenant; S: TWLSession; P: TStringArray; Id: string; R: TWLRows; Signed: Boolean; i: Integer;
begin
  Result := False;
  P := PathParts(Path);
  if (Length(P) < 4) or (P[0] <> 'cdn') or (P[1] <> 'storage') or (P[2] <> 'avatars') then Exit;
  if not ((Length(P) = 4) or ((Length(P) = 6) and (P[4] = 'original'))) then Exit;
  if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
  Result := True;
  Id := P[3];
  i := Pos('-original-', Id);
  if i > 0 then Id := Copy(Id, 1, i - 1);
  for i := 1 to Length(Id) do
    if not (Id[i] in ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) then begin SendJsonAnswer(Response, 404, '{"error":"Avatar not found"}'); Exit; end;
  Signed := Html5User(T.Db, Request, S);
  EnsureAvatarTable(T.Db);
  R := T.Db.Query('SELECT userId,type,name FROM _wl_avatars WHERE id=' + QuotedStr(Id) + ';');
  if Length(R) <> 1 then
  begin
    if not Signed then
    begin
      try
        RecordSecurityEvent(T.Db, '', 'RelicAvatarBleed', '/cdn/storage/avatars/:fileName', 'authz', 'high', 'CWE-862', 'blocked',
          'refused an unauthenticated request for an avatar that is not there');
      except
        // logging must never break the guard
      end;
      SendJsonAnswer(Response, 401, '{"error":"Authentication required"}');
    end
    else SendJsonAnswer(Response, 404, '{"error":"Avatar not found"}');
    Exit;
  end;
  // Avatars.protected: anybody, when the owner is on a public board.
  if not Signed and (Length(T.Db.Query('SELECT 1 FROM boards b JOIN board_members m ON m.boardId=b.id WHERE b.permission=''public'' AND ' +
    'm.userId=' + QuotedStr(R[0][0]) + ' AND m.isActive=1 LIMIT 1;')) = 0) then
  begin
    try
      RecordSecurityEvent(T.Db, '', 'PortraitBleed', 'Avatars.protected', 'authz', 'high', 'CWE-862', 'blocked',
        'refused an anonymous download of a non-public avatar');
    except
      // logging must never break the guard
    end;
    SendJsonAnswer(Response, 401, '{"error":"Authentication required"}');
    Exit;
  end;
  Response.SetCustomHeader('Content-Security-Policy', 'default-src ''none''; style-src ''unsafe-inline''; sandbox');
  if not SendStoredDownload(Response, StoreFilePath(T.FilesDir, 'avatars', Id), R[0][2], R[0][1]) then
    SendJsonAnswer(Response, 404, '{"error":"Avatar file not found in storage"}');
end;

// WeKan's file route, /cdn/storage/attachments/:id[/original/:name or
// /thumbnail]: an attachment of a live card on a board the signed-in user may
// read. Only a raster image is shown inline (SendStoredDownload); ?download=
// and every other file come as a download, with nosniff.
function ServeAttachmentFile(Request: TRequest; Response: TResponse; const Path: string): Boolean;
var T: TWLTenant; S: TWLSession; P: TStringArray; Rows: TWLRows; Preview, Removed, Token: string; Changed, Signed: Boolean;
begin
  Result := False;
  P := PathParts(Path);
  if (Length(P) < 4) or not (((P[0] = 'cdn') and (P[1] = 'storage')) or ((P[0] = 'cfs') and (P[1] = 'files'))) or
    (P[2] <> 'attachments') or (P[3] = '') then Exit;
  if not ((Length(P) = 4) or ((Length(P) = 5) and (P[4] = 'thumbnail')) or ((Length(P) = 6) and (P[4] = 'original'))) then Exit;
  if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
  Result := True;
  Rows := nil;
  // The page's cookie, or an API client's Bearer token.
  Signed := Html5User(T.Db, Request, S);
  if not Signed then
  begin
    Token := Request.Authorization;
    if Token = '' then Token := Request.CustomHeaders.Values['Authorization'];
    S := Default(TWLSession);
    Signed := (Copy(Token, 1, 7) = 'Bearer ') and ValidateLoginToken(T.Db, Request, Trim(Copy(Token, 8, MaxInt)), S.UserId);
  end;
  if Signed and (Pos(#0, P[3]) = 0) then
  begin
    // Unaliased: LiveAttachmentSQL names attachments itself.
    Rows := T.Db.Query('SELECT attachments.boardId,COALESCE(attachments.name,''''),COALESCE(attachments.type,''''),attachments.cardId FROM attachments ' +
      'JOIN cards c ON c.id=attachments.cardId AND c.boardId=attachments.boardId AND c.archived=0 AND c.deletedAt IS NULL ' +
      'WHERE attachments.id=' + QuotedStr(P[3]) + ' AND ' +
      LiveAttachmentSQL(T.Db) + ';');
    if (Length(Rows) = 1) and not BoardCanRead(T.Db, S.UserId, Rows[0][0]) then
    begin
      // An assigned-only member: their own cards' files (GHSA-3cgr-47wm-9cc9);
      // another card's is refused and recorded (AssignedBleed).
      if AssignedOnlyMember(T.Db, S.UserId, Rows[0][0]) then
      begin
        if not CardAssignedTo(T.Db, S.UserId, Rows[0][0], Rows[0][3]) then
        begin
          try
            RecordSecurityEvent(T.Db, S.UserId, 'AssignedBleed', 'file-server:cdn', 'authz', 'medium', 'CWE-863', 'blocked',
              'Assigned-only member asked for an attachment of a card not assigned to them.');
          except
            // logging must never break the guard
          end;
          SendJsonAnswer(Response, 403, '{"error":"Forbidden"}');
          Exit;
        end;
      end
      else Rows := nil;
    end;
  end;
  if (Length(P) = 5) then
  begin
    if (Length(Rows) <> 1) or (not RasterAttachment(Rows[0][2]) and not SupportsAttachmentThumbnail(Rows[0][2])) then
      SendJsonAnswer(Response, 404, '{"error":"No thumbnail for this attachment"}')
    else if not SendAttachmentThumbnail(Response, StoreFilePath(T.FilesDir, 'attachme', P[3]), Rows[0][2]) then
    begin
      Response.Code := 302;
      Response.SetCustomHeader('Cache-Control', 'private, no-store');
      Response.SetCustomHeader('Location', '/cdn/storage/attachments/' + HTTPEncode(P[3]));
      SendResponse(Response);
    end;
    Exit;
  end;
  // An SVG: sanitized again on its way out, whatever is stored
  // (server/lib/svgResponse.js); one stored with active content is recorded.
  if (Length(Rows) = 1) and IsSvg(Rows[0][2], Rows[0][1]) and
    SendSvgImage(Response, StoreFilePath(T.FilesDir, 'attachme', P[3]), Rows[0][1], Request.QueryFields.Values['download'] <> '',
      Changed, Removed) then
  begin
    if Changed then
    try
      RecordSecurityEvent(T.Db, S.UserId, 'FileBleed', 'fileView', 'file', 'medium', 'CWE-79', 'sanitized',
        'removed active content (JavaScript / XML) from file content "' + Rows[0][1] + '": ' + Removed);
    except { logging must never break serving } end;
    Exit;
  end;
  Preview := '';
  if (Length(Rows) = 1) and (Request.QueryFields.Values['download'] = '') and not IsSvg(Rows[0][2], Rows[0][1]) then Preview := Rows[0][2];
  if (Length(Rows) = 1) and SendStoredDownload(Response, StoreFilePath(T.FilesDir, 'attachme', P[3]), Rows[0][1], Preview) then Exit;
  SendJsonAnswer(Response, 404, '{"error":"Attachment not found"}');
end;

type
  // The server's own response, whose connection a live board writes to.
  TLiveResponse = class(TFPHTTPConnectionResponse);

// What the board is now, as a short text that changes when the board does:
// its cards, lists, swimlanes, activities and rules.
function LinkedContextSignature(Db: TWLDb; const BoardId, UserId: string): string;
var R: TWLRows; B, SourceBoard, SourceCard: string; Link, Source, Field: TWLRow;
begin
  Result := '';
  B := QuotedStr(BoardId);
  // The viewing board also displays context from readable linked cards.
  R := Db.Query('SELECT id FROM cards WHERE boardId=' + B +
    ' AND type=''cardType-linkedCard'' AND archived=0 AND deletedAt IS NULL ORDER BY id;');
  for Link in R do
    if ViewCardSource(Db, BoardId, Link[0], SourceBoard, SourceCard) and
       (BoardCanRead(Db, UserId, SourceBoard) or
        (AssignedOnlyMember(Db, UserId, SourceBoard) and CardAssignedTo(Db, UserId, SourceBoard, SourceCard))) then
    begin
      for Source in Db.Query('SELECT json_array(c.id,c.title,b.title,l.title,s.title) FROM cards c ' +
        'JOIN boards b ON b.id=c.boardId LEFT JOIN lists l ON l.id=c.listId AND l.boardId=b.id ' +
        'LEFT JOIN swimlanes s ON s.id=c.swimlaneId AND s.boardId=b.id WHERE c.id=' +
        QuotedStr(SourceCard) + ' AND b.id=' + QuotedStr(SourceBoard) + ';') do
        Result := Result + '|' + Source[0];
      for Field in Db.Query('SELECT f.id,json_array(f.id,f.name,f.stringtemplateFormat,f.stringtemplateSeparator,v.value) ' +
        'FROM card_custom_field_values v JOIN custom_fields f ON f.id=v.customFieldId ' +
        'JOIN custom_field_boards b ON b.customFieldId=f.id WHERE v.cardId=' + QuotedStr(SourceCard) +
        ' AND b.boardId=' + QuotedStr(SourceBoard) + ' AND f.type=''stringtemplate'' ORDER BY f.id;') do
        if ViewFieldAllowed(Db, UserId, SourceBoard, SourceCard, Field[0], False) then
          Result := Result + '|template:' + Field[1];
    end;
end;

function BoardSignature(Db: TWLDb; const BoardId: string): string;
var R: TWLRows; B, AnnBody, AnnVersion, SiteRaw, Column: string; AnnOn: Boolean; Site, Fields: TJSONData;
begin
  B := QuotedStr(BoardId);
  // A soft delete and its undo change neither modifiedAt nor archived: the
  // live rows are counted too.
  R := Db.Query('SELECT (SELECT count(*)||max(COALESCE(modifiedAt,''''))||sum(archived)||''/''||sum(deletedAt IS NULL) FROM cards WHERE boardId=' + B + '),' +
    '(SELECT count(*)||max(COALESCE(modifiedAt,''''))||sum(archived)||''/''||sum(deletedAt IS NULL) FROM lists WHERE boardId=' + B + '),' +
    '(SELECT count(*)||max(COALESCE(modifiedAt,''''))||sum(archived) FROM swimlanes WHERE boardId=' + B + '),' +
    '(SELECT count(*)||max(createdAt) FROM activities WHERE boardId=' + B + '),' +
    // The board's fields kept in settings_json too: Card Settings' sides,
    // written by a database tool or another server without modifiedAt.
    '(SELECT COALESCE(modifiedAt,'''')||length(settings_json)||settings_json FROM boards WHERE id=' + B + '),' +
    '(SELECT json_group_array(json_array(id,name,color)) FROM (SELECT id,name,color FROM board_labels WHERE boardId=' + B + ' ORDER BY id)),' +
    '(SELECT json_group_array(json_array(cardId,labelId)) FROM (SELECT cl.cardId,cl.labelId FROM card_labels cl ' +
    'JOIN cards c ON c.id=cl.cardId WHERE c.boardId=' + B + ' AND c.deletedAt IS NULL ORDER BY cl.cardId,cl.labelId)),' +
    // Direct database edits need not update modifiedAt.
    '(SELECT json_group_array(json_array(id,title,listId,swimlaneId)) FROM ' +
    '(SELECT id,title,listId,swimlaneId FROM cards WHERE boardId=' + B + ' AND deletedAt IS NULL ORDER BY id)),' +
    '(SELECT json_group_array(json_array(id,title)) FROM (SELECT id,title FROM lists WHERE boardId=' + B + ' ORDER BY id)),' +
    '(SELECT json_group_array(json_array(id,title)) FROM (SELECT id,title FROM swimlanes WHERE boardId=' + B + ' ORDER BY id)),' +
    '(SELECT json_group_array(json_array(id,title)) FROM boards WHERE id=' + B + '),' +
    '(SELECT json_group_array(json_array(id,stringtemplateFormat,stringtemplateSeparator)) FROM ' +
    '(SELECT f.id,f.stringtemplateFormat,f.stringtemplateSeparator FROM custom_fields f ' +
    'JOIN custom_field_boards b ON b.customFieldId=f.id WHERE b.boardId=' + B +
    ' AND f.type=''stringtemplate'' ORDER BY f.id));');
  Result := '';
  if Length(R) = 1 then
    for Column in R[0] do Result := Result + '|' + Column;
  // The announcement, read where it is kept (a shared store's board document).
  ReadBoardAnnouncement(Db, BoardId, AnnOn, AnnBody, AnnVersion);
  Result := Result + '|' + IfThen(AnnOn, '1', '0') + AnnVersion + ':' + AnnBody;
  Result := Result + '|' + RulesSignature(Db, BoardId) +
    // Admin Panel's date format draws every board's dates (wldatef).
    '|' + SharedSettingText(Db, 'globalDateFormat') + IfThen(SharedSettingOn(Db, 'hideDateFormat'), '+', '-');
  SiteRaw := SharedFirstDocument(Db, 'settings');
  if SiteRaw <> '' then
  begin
    Site := GetJSON(SiteRaw);
    try
      Fields := Site.FindPath('cardFieldStates');
      if Fields <> nil then Result := Result + '|' + Fields.AsJSON;
    finally Site.Free; end;
  end;
end;

// weddy.js' live board: GET /b/:id/live?p=<page>, an event stream that says
// "board-changed <page that changed it>" whenever the board changes, so every
// open page of the board draws it again - another user's change, or a rule's.
// The stream ends after five minutes; EventSource opens it again.
procedure ServeLiveBoard(const T: TWLTenant; Response: TResponse; const BoardId, UserId: string; const Drawn, DrawnLinked: string);
var Last, Now_, LastLinked, NowLinked: string; i: Integer; Line: string; Socket: TSocketStream; Waits: Boolean; B: Byte;
begin
  Response.Code := 200;
  Response.ContentType := 'text/event-stream';
  Response.SetCustomHeader('Cache-Control', 'no-store');
  Response.SetCustomHeader('Connection', 'close');
  Response.SetCustomHeader('X-Accel-Buffering', 'no');
  Response.SendHeaders;
  if not (Response is TFPHTTPConnectionResponse) then begin Response.Content := ''; Response.SendContent; Exit; end;
  Socket := TLiveResponse(Response).Connection.Socket;
  Last := BoardSignature(T.Db, BoardId);
  LastLinked := LinkedContextSignature(T.Db, BoardId, UserId);
  // The second between two looks is a read with a one-second timeout: an
  // EventSource sends nothing after its request, so the read ends at the
  // timeout, or at once with 0 when the page has closed the stream - which
  // then ends here, not at the next ping up to 15 seconds later (a stopping
  // server waited for it). Without a read timeout, a plain wait.
  try
    Socket.IOTimeout := 1000;
    Waits := True;
  except
    Waits := False;
  end;
  try
    Line := 'retry: 2000'#10': live'#10#10;
    // The page drew another board than this: it changed between the page
    // and its connection - a REST write right after the page loaded - and
    // the page draws it again now.
    if (Length(DrawnLinked) = 64) and (Sha256Hex(LastLinked) <> LowerCase(DrawnLinked)) then
      Line := Line + 'event: board-changed'#10'data: board-changed'#10#10
    else if (Length(Drawn) = 64) and (Sha256Hex(Last) <> LowerCase(Drawn)) then
      Line := Line + 'event: board-changed'#10'data: board-changed ' + RecentWriterPage + #10#10;
    Socket.WriteBuffer(Line[1], Length(Line));
    for i := 1 to 300 do
    begin
      if not Waits then Sleep(1000)
      else if Socket.Read(B, 1) = 0 then Break;
      Now_ := BoardSignature(T.Db, BoardId);
      NowLinked := LinkedContextSignature(T.Db, BoardId, UserId);
      if NowLinked <> LastLinked then
      begin
        LastLinked := NowLinked;
        Last := Now_;
        Line := 'event: board-changed'#10'data: board-changed'#10#10;
        Socket.WriteBuffer(Line[1], Length(Line));
      end
      else if Now_ <> Last then
      begin
        Last := Now_;
        Line := 'event: board-changed'#10'data: board-changed ' + RecentWriterPage + #10#10;
        Socket.WriteBuffer(Line[1], Length(Line));
      end
      else if i mod 15 = 0 then
      begin
        Line := ': ping'#10#10;
        Socket.WriteBuffer(Line[1], Length(Line));
      end;
    end;
  except
    // The page went away: the stream ends with it.
  end;
  Response.Content := '';
  Response.ContentLength := 0;
  Response.SendContent;
end;

function BoardFieldTextMatchSql(Db: TWLDb; const UserId, BoardId, Text: string; AllowArchivedBoard: Boolean): string;
var Policy: TFieldPolicy; Decimal, Match: string; i, Digits: Integer; Dot: Boolean;
begin
  Result := '';
  if UserId = '' then Exit;
  Match := '(definition.type IN (''text'',''stringtemplate'') AND typeof(v.value)=''text'' AND ' +
    'instr(lower(v.value),lower(' + QuotedStr(Text) + '))>0)';
  Decimal := StringReplace(Text, ',', '.', []);
  i := 1;
  if (Decimal <> '') and (Decimal[1] in ['+', '-']) then Inc(i);
  Digits := 0;
  Dot := False;
  while i <= Length(Decimal) do
  begin
    if Decimal[i] in ['0'..'9'] then Inc(Digits)
    else if (Decimal[i] = '.') and not Dot and (i < Length(Decimal)) then Dot := True
    else Break;
    Inc(i);
  end;
  if (i > Length(Decimal)) and (Digits > 0) then
    Match := Match + ' OR (definition.type IN (''number'',''currency'') AND ' +
      'CASE WHEN json_valid(v.value) THEN json_type(v.value) IN (''integer'',''real'') ELSE 0 END ' +
      'AND CAST(v.value AS NUMERIC)=CAST(' + QuotedStr(Decimal) + ' AS NUMERIC))';
  Policy := TFieldPolicy.Create(Db, UserId, BoardId, '');
  try
    Result := 'EXISTS(SELECT 1 FROM card_custom_field_values v JOIN custom_fields definition ON definition.id=v.customFieldId ' +
      'WHERE v.cardId=c.id AND (' + Match + ') AND ' + Policy.ValueReadExpression(AllowArchivedBoard) + ')';
  finally Policy.Free; end;
end;

function SearchTerm(const Term: string): string;
begin
  Result := UTF8Encode(Copy(UTF8Decode(Trim(Term)), 1, MAX_FILTER_TEXT));
  if Pos(#0, Result) > 0 then Result := '';
end;

type TSearchOperator = (soTitle, soBoard, soList, soSwimlane, soDue, soHas, soComment, soLabel,
  soUser, soMember, soAssignee, soCreator, soCreated, soModified, soArchiveState, soEndState, soBoardVisibility, soNumber, soOrg, soTeam, soDescription, soFieldText, soAttachmentName, soChecklistText);

const SearchArchivedCard = '(c.archived=1 OR EXISTS(SELECT 1 FROM boards archivedBoard WHERE archivedBoard.id=c.boardId ' +
  'AND archivedBoard.archived=1) OR EXISTS(SELECT 1 FROM lists archivedList WHERE archivedList.id=c.listId ' +
  'AND archivedList.boardId=c.boardId AND archivedList.archived=1) OR EXISTS(SELECT 1 FROM swimlanes archivedLane ' +
  'WHERE archivedLane.id=c.swimlaneId AND archivedLane.boardId=c.boardId AND archivedLane.archived=1))';

function GlobalSearchOperatorSql(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, Text: string; AllowArchivedBoard: Boolean; out Kind: TSearchOperator): string;
var Op, Value, Column, Parent, Abbrev: string; Colon: Integer; Absent: Boolean; Days, CardNumber: Int64; Digit: Char;
  function IsOperator(const Key, Fallback: string): Boolean;
  begin
    Result := SameText(Op, Fallback) or SameText(Op, Words.Text(Key, Fallback));
  end;
  function Contains(const Field: string): string;
  begin
    Result := 'instr(lower(COALESCE(' + Field + ','''')),lower(' + QuotedStr(Value) + '))>0';
  end;
  function IsField(const Field: string): Boolean;
  begin
    Result := SameText(Value, Field) or SameText(Value, Words.Text('predicate-' + Field, Field));
  end;
  function PeriodEnd: string;
  begin
    Result := '';
    if IsField('week') then
      Result := 'julianday(''now'',''localtime'',''start of day'',''+1 day'',''weekday 1'')'
    else if IsField('month') then
      Result := 'julianday(''now'',''localtime'',''start of month'',''+1 month'')'
    else if IsField('quarter') then
      Result := 'julianday(''now'',''localtime'',''start of month'',printf(''+%d months'',3-' +
        '(CAST(strftime(''%m'',''now'',''localtime'') AS INTEGER)-1)%3))'
    else if IsField('year') then
      Result := 'julianday(''now'',''localtime'',''start of year'',''+1 year'')';
  end;
  function PersonMatches(const ColumnName: string): string;
  begin
    if SameText(Value, 'me') then Exit(ColumnName + '=' + QuotedStr(UserId));
    Result := 'EXISTS(SELECT 1 FROM users person WHERE person.id=' + ColumnName +
      ' AND lower(person.username)=lower(' + QuotedStr(Value) + '))';
  end;
  function RoleMatches(const Relation: string): string;
  begin
    Result := 'EXISTS(SELECT 1 FROM ' + Relation + ' role WHERE role.cardId=c.id AND ' + PersonMatches('role.userId') + ')';
  end;
begin
  Result := '';
  Abbrev := Words.Text('operator-label-abbrev', '#');
  if not StartsStr(Abbrev, Text) then Abbrev := '#';
  if StartsStr(Abbrev, Text) then
  begin
    Op := 'label';
    Value := Copy(Text, Length(Abbrev) + 1, MaxInt);
  end
  else
  begin
    Abbrev := Words.Text('operator-user-abbrev', '@');
    if not StartsStr(Abbrev, Text) then Abbrev := '@';
    if StartsStr(Abbrev, Text) then
    begin
      Op := 'user';
      Value := Copy(Text, Length(Abbrev) + 1, MaxInt);
    end
    else
    begin
      Colon := Pos(':', Text);
      if Colon <= 1 then Exit;
      Op := Copy(Text, 1, Colon - 1);
      Value := Trim(Copy(Text, Colon + 1, MaxInt));
    end;
  end;
  if (Length(Value) >= 2) and (Value[1] = '"') and (Value[Length(Value)] = '"') then
    Value := Copy(Value, 2, Length(Value) - 2);
  if Value = '' then Exit;
  if IsOperator('operator-status', 'status') then
  begin
    Kind := soArchiveState;
    if IsField('archived') then Exit(SearchArchivedCard);
    if IsField('all') then Exit('1=1');
    if IsField('open') or IsField('ended') then
    begin
      Kind := soEndState;
      if IsField('ended') then Exit('COALESCE(c.endAt,'''')<>''''');
      Exit('COALESCE(c.endAt,'''')=''''');
    end;
    Kind := soBoardVisibility;
    if IsField('public') then Exit('EXISTS(SELECT 1 FROM boards visible WHERE visible.id=c.boardId AND visible.permission=''public'')');
    if IsField('private') then Exit('EXISTS(SELECT 1 FROM boards visible WHERE visible.id=c.boardId AND ' +
      'COALESCE(visible.permission,''private'')=''private'')');
    Exit;
  end;
  if IsOperator('operator-description', 'description') then
  begin Kind := soDescription; Exit(Contains('c.description')); end;
  if IsOperator('operator-customfield', 'customfield') then
  begin
    Kind := soFieldText;
    if BoardId = '' then Exit('0');
    Exit(BoardFieldTextMatchSql(Db, UserId, BoardId, Value, AllowArchivedBoard));
  end;
  if IsOperator('operator-attachment-text', 'attachment') or SameText(Op, 'attachment-text') then
  begin
    Kind := soAttachmentName;
    Exit('EXISTS(SELECT 1 FROM attachments WHERE attachments.cardId=c.id AND attachments.boardId=c.boardId AND ' +
      Contains('attachments.name') + ' AND ' + LiveAttachmentSQL(Db) + ')');
  end;
  if IsOperator('operator-checklist-text', 'checklist') or SameText(Op, 'checklist-text') then
  begin Kind := soChecklistText; Exit(ChecklistTextMatchSql(Value)); end;
  if IsOperator('operator-number', 'number') then
  begin
    Kind := soNumber;
    for Digit in Value do if not (Digit in ['0'..'9']) then Exit;
    if TryStrToInt64(Value, CardNumber) and (CardNumber > 0) then Exit('c.cardNumber=' + IntToStr(CardNumber));
    Exit;
  end;
  if IsOperator('operator-org', 'org') or IsOperator('operator-team', 'team') then
  begin
    if IsOperator('operator-org', 'org') then
    begin Kind := soOrg; Column := 'org'; Parent := 'board_orgs'; end
    else
    begin Kind := soTeam; Column := 'team'; Parent := 'board_teams'; end;
    Exit('EXISTS(SELECT 1 FROM ' + Parent + ' groupLink WHERE groupLink.boardId=c.boardId AND groupLink.isActive=1 AND ' +
      '(lower(groupLink.' + Column + 'DisplayName)=lower(' + QuotedStr(Value) + ') OR groupLink.' +
      Column + 'Id=' + QuotedStr(Value) + SharedGroupNameSQL(Db, Column, 'groupLink.' + Column + 'Id', Value) + '))');
  end;
  if IsOperator('operator-user', 'user') then
  begin Kind := soUser; Exit('(' + RoleMatches('card_members') + ' OR ' + RoleMatches('card_assignees') + ')'); end;
  if IsOperator('operator-member', 'member') then
  begin Kind := soMember; Exit(RoleMatches('card_members')); end;
  if IsOperator('operator-assignee', 'assignee') then
  begin Kind := soAssignee; Exit(RoleMatches('card_assignees')); end;
  if IsOperator('operator-creator', 'creator') then
  begin Kind := soCreator; Exit(PersonMatches('c.userId')); end;
  if IsOperator('operator-comment', 'comment') then
  begin
    Kind := soComment;
    Exit('EXISTS(SELECT 1 FROM card_comments m WHERE m.cardId=c.id AND (m.boardId IS NULL OR m.boardId=c.boardId) AND ' +
      Contains('m.text') + ')');
  end;
  if IsOperator('operator-label', 'label') then
  begin
    Kind := soLabel;
    Exit('EXISTS(SELECT 1 FROM card_labels x JOIN board_labels named ON named.id=x.labelId AND named.boardId=c.boardId ' +
      'WHERE x.cardId=c.id AND (' + Contains('named.name') + ' OR ' + Contains('named.color') + '))');
  end;
  if IsOperator('operator-has', 'has') then
  begin
    Kind := soHas;
    Absent := Value[1] = '-';
    if Absent then Delete(Value, 1, 1);
    if IsField('description') then Result := 'trim(COALESCE(c.description,''''))<>'''''
    else if IsField('start') then Result := 'julianday(c.startAt) IS NOT NULL'
    else if IsField('due') then Result := 'julianday(c.dueAt) IS NOT NULL'
    else if IsField('end') then Result := 'julianday(c.endAt) IS NOT NULL'
    else if IsField('attachment') then Result := 'EXISTS(SELECT 1 FROM attachments WHERE attachments.cardId=c.id ' +
      'AND attachments.boardId=c.boardId AND ' + LiveAttachmentSQL(Db) + ')'
    else if IsField('checklist') then Result := 'EXISTS(SELECT 1 FROM checklists x WHERE x.cardId=c.id AND (x.boardId IS NULL OR x.boardId=c.boardId))'
    else if IsField('assignee') then Result := 'EXISTS(SELECT 1 FROM card_assignees x WHERE x.cardId=c.id)'
    else if IsField('member') then Result := 'EXISTS(SELECT 1 FROM card_members x WHERE x.cardId=c.id)';
    if Absent and (Result <> '') then Result := 'NOT (' + Result + ')';
    Exit;
  end;
  if IsOperator('operator-due', 'due') or IsOperator('operator-created', 'created') or
     IsOperator('operator-modified', 'modified') then
  begin
    if IsOperator('operator-due', 'due') then
    begin Kind := soDue; Column := 'c.dueAt'; end
    else if IsOperator('operator-created', 'created') then
    begin Kind := soCreated; Column := 'c.createdAt'; end
    else
    begin Kind := soModified; Column := 'c.modifiedAt'; end;
    if (Kind = soDue) and IsField('overdue') then
      Exit('julianday(c.dueAt)<julianday(''now'')');
    Parent := PeriodEnd;
    if Parent <> '' then
      Exit('julianday(' + Column + ')<' + Parent);
    if TryStrToInt64(Value, Days) then
    begin
      if Kind = soDue then
        Result := 'julianday(c.dueAt)<julianday(''now'',''localtime'',''start of day'')+' + IntToStr(Days) + '+2'
      else
        Result := 'julianday(' + Column + ')>=julianday(''now'',''localtime'',''start of day'')-(' + IntToStr(Days) + ')';
    end;
    Exit;
  end;
  if IsOperator('operator-title', 'title') then
  begin Kind := soTitle; Exit(Contains('c.title')); end;
  if IsOperator('operator-board', 'board') then
  begin
    Kind := soBoard;
    Exit('EXISTS(SELECT 1 FROM boards named WHERE named.id=c.boardId AND ' + Contains('named.title') + ')');
  end;
  if IsOperator('operator-list', 'list') then
  begin Kind := soList; Parent := 'lists'; Column := 'c.listId'; end
  else if IsOperator('operator-swimlane', 'swimlane') then
  begin Kind := soSwimlane; Parent := 'swimlanes'; Column := 'c.swimlaneId'; end
  else Exit;
  Result := 'EXISTS(SELECT 1 FROM ' + Parent + ' named WHERE named.id=' + Column +
    ' AND named.boardId=c.boardId AND ' + Contains('named.title') + ')';
end;

procedure ParseGlobalSearch(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, Query: string; AllowArchivedBoard: Boolean; out Plain, Predicate, SortField: string; out Descending, SearchArchive, BoardScoped: Boolean; out PageSize: Integer; out DebugMode: string; Diagnostics: TJSONArray = nil);
var Groups: array[TSearchOperator] of string; Kind: TSearchOperator;
  i, Start: Integer; InQuotes, HasPageOption: Boolean; Token, Sql: string;
  function ReadPageOption(const Arg: string): Boolean;
  var Colon, Size: Integer; Op, Value, Field: string; Reverse: Boolean; Digit: Char;
    function IsValue(const Name: string): Boolean;
    begin
      Result := SameText(Value, Name) or SameText(Value, Words.Text('predicate-' + Name, Name));
    end;
  begin
    Result := False;
    Colon := Pos(':', Arg);
    if Colon = 0 then Exit;
    Op := Copy(Arg, 1, Colon - 1);
    Value := Copy(Arg, Colon + 1, MaxInt);
    if SameText(Op, 'limit') or SameText(Op, Words.Text('operator-limit', 'limit')) then
    begin
      if Value = '' then Exit;
      for Digit in Value do if not (Digit in ['0'..'9']) then Exit;
      if not TryStrToInt(Value, Size) then Exit;
      if Size > 0 then PageSize := Size;
      Exit(True);
    end;
    if SameText(Op, 'debug') or SameText(Op, Words.Text('operator-debug', 'debug')) then
    begin
      if IsValue('all') then DebugMode := 'all'
      else if IsValue('selector') then DebugMode := 'selector'
      else if IsValue('projection') then DebugMode := 'projection'
      else Exit;
      Exit(True);
    end;
    if not SameText(Op, 'sort') and not SameText(Op, Words.Text('operator-sort', 'sort')) then Exit;
    Reverse := StartsStr('-', Value);
    if Reverse then Delete(Value, 1, 1);
    if IsValue('due') then Field := 'c.dueAt'
    else if IsValue('created') then Field := 'c.createdAt'
    else if IsValue('modified') then Field := 'c.modifiedAt'
    else Exit;
    SortField := Field;
    Descending := Reverse;
    Result := True;
  end;
begin
  Plain := '';
  Predicate := ''; DebugMode := '';
  SortField := ''; Descending := False; PageSize := 25; HasPageOption := False;
  for Kind := Low(Kind) to High(Kind) do Groups[Kind] := '';
  i := 1;
  while i <= Length(Query) do
  begin
    while (i <= Length(Query)) and (Query[i] in [#9, #10, #13, ' ']) do Inc(i);
    Start := i;
    InQuotes := False;
    while i <= Length(Query) do
    begin
      if Query[i] = '"' then InQuotes := not InQuotes;
      if not InQuotes and (Query[i] in [#9, #10, #13, ' ']) then Break;
      Inc(i);
    end;
    if i = Start then Break;
    Token := Copy(Query, Start, i - Start);
    Sql := '';
    if not InQuotes and ReadPageOption(Token) then
    begin HasPageOption := True; Continue; end;
    if not InQuotes then Sql := GlobalSearchOperatorSql(Db, Words, UserId, BoardId, Token, AllowArchivedBoard, Kind);
    if Sql = '' then
    begin
      if Plain <> '' then Plain := Plain + ' ';
      Plain := Plain + Token;
    end
    else
    begin
      if Groups[Kind] <> '' then Groups[Kind] := Groups[Kind] + ' OR ';
      Groups[Kind] := Groups[Kind] + Sql;
      if Diagnostics <> nil then Diagnostics.Add(Token);
    end;
  end;
  for Kind := Low(Kind) to High(Kind) do
    if Groups[Kind] <> '' then
    begin
      if Predicate <> '' then Predicate := Predicate + ' AND ';
      Predicate := Predicate + '(' + Groups[Kind] + ')';
    end;
  if (Predicate = '') and not HasPageOption then Plain := Query;
  BoardScoped := Groups[soFieldText] <> '';
  SearchArchive := Groups[soArchiveState] <> '';
  if (Query <> '') and not SearchArchive then
  begin
    if Predicate <> '' then Predicate := Predicate + ' AND ';
    Predicate := Predicate + 'NOT ' + SearchArchivedCard;
  end;
end;

function ArchivedSearchAccess(const UserId: string): string;
begin
  Result := 'EXISTS(SELECT 1 FROM board_members m JOIN users u ON u.id=m.userId AND u.loginDisabled=0 ' +
    'WHERE m.boardId=c.boardId AND m.userId=' + QuotedStr(UserId) + ' AND m.isActive=1 AND ' +
    '((COALESCE(m.isReadAssignedOnly,0)=0 AND COALESCE(m.isCommentAssignedOnly,0)=0 AND ' +
    'COALESCE(m.isNormalAssignedOnly,0)=0) OR EXISTS(SELECT 1 FROM card_assignees a WHERE a.cardId=c.id AND a.userId=m.userId)))';
end;

function ArchivedSearchCardContent(Db: TWLDb; Words: TWLTranslator; const UserId, BoardId, CardId, Term: string;
  PageNumber: Integer; out Title: string): string;
var Rows: TWLRows;
begin
  Result := '';
  if (BoardId = '') or (CardId = '') or (Pos(#0, BoardId + CardId) > 0) then Exit;
  Rows := Db.Query('SELECT c.title,c.description,b.title FROM cards c JOIN boards b ON b.id=c.boardId WHERE c.id=' +
    QuotedStr(CardId) + ' AND c.boardId=' + QuotedStr(BoardId) + ' AND c.deletedAt IS NULL AND ' +
    SearchArchivedCard + ' AND ' + ArchivedSearchAccess(UserId) + ' LIMIT 1;');
  if Length(Rows) <> 1 then Exit;
  Title := Rows[0][0];
  Result := '<section class="global-search-page"><p><a href="/global-search?q=' + HtmlAttr(HTTPEncode(Term)) +
    '&amp;page=' + IntToStr(PageNumber) + '">' + E(Words.Text('back', 'Back')) + '</a></p><article class="js-card-details">' +
    '<p>' + E(Words.Text('archived-items', 'Archive')) + ' · ' + E(Rows[0][2]) +
    '</p><h1>' + E(Title) + '</h1>' + MarkdownViewer(Rows[0][1], True) + '</article></section>';
end;

function SearchBoardCards(Db: TWLDb; const UserId, BoardId, Text: string; Limit: Int64 = 0;
  const OperatorSql: string = ''; const SortField: string = ''; Descending: Boolean = False; SearchArchive: Boolean = False): TWLRows;
var Scope, Tail, Match, FieldMatch, SortValue, OrderBy: string;
begin
  Result := nil;
  if (Text = '') and (OperatorSql = '') and (SortField = '') then Exit;
  Scope := '';
  if SearchArchive then Scope := ' AND ' + ArchivedSearchAccess(UserId)
  else if not BoardCanRead(Db, UserId, BoardId) then
  begin
    if not AssignedOnlyMember(Db, UserId, BoardId) then Exit;
    Scope := ' AND EXISTS(SELECT 1 FROM card_assignees a WHERE a.cardId=c.id AND a.userId=' + QuotedStr(UserId) + ')';
  end;
  Tail := '';
  if Limit > 0 then Tail := ' LIMIT ' + IntToStr(Limit);
  Match := OperatorSql;
  if Text <> '' then
  begin
    if Match <> '' then Match := Match + ' AND ';
    FieldMatch := BoardFieldTextMatchSql(Db, UserId, BoardId, Text, SearchArchive);
    if FieldMatch <> '' then FieldMatch := ' OR ' + FieldMatch;
    Match := Match + '(' + BoardTextMatchSql(Text) + FieldMatch +
      IndexedAttachmentMatchSql(Db, Text) + ')';
  end;
  if Match = '' then Match := '1=1';
  SortValue := '';
  OrderBy := 'c.createdAt DESC';
  if SortField <> '' then
  begin
    SortValue := ',CAST(round(julianday(' + SortField + ')*86400000) AS INTEGER) AS searchDate';
    OrderBy := 'searchDate' + IfThen(Descending, ' DESC', ' ASC');
  end;
  Result := Db.Query('SELECT c.id,c.title,c.swimlaneId,c.listId,' + SearchArchivedCard + SortValue + ' FROM cards c WHERE c.boardId=' + QuotedStr(BoardId) +
    IfThen(SearchArchive, '', ' AND c.archived=0') + ' AND c.deletedAt IS NULL' + Scope + ' AND (' + Match + ')' +
    ' ORDER BY ' + OrderBy + ',c.id' + Tail + ';');
end;

procedure ServeBoardSearch(Db: TWLDb; Response: TResponse; const UserId, BoardId, Term: string);
var Boards, Cards: TWLRows; Matches: TJSONArray; Card: TJSONObject; i: Integer;
begin
  if not BoardCanRead(Db, UserId, BoardId) and not AssignedOnlyMember(Db, UserId, BoardId) then
  begin SendJsonAnswer(Response, 404, '{"error":"not found"}'); Exit; end;
  Boards := Db.Query('SELECT slug FROM boards WHERE id=' + QuotedStr(BoardId) + ' AND archived=0;');
  if Length(Boards) <> 1 then
  begin SendJsonAnswer(Response, 404, '{"error":"not found"}'); Exit; end;
  Matches := TJSONArray.Create;
  try
    Cards := SearchBoardCards(Db, UserId, BoardId, SearchTerm(Term));
    for i := 0 to High(Cards) do
    begin
      Card := TJSONObject.Create;
      Matches.Add(Card);
      Card.Add('id', Cards[i][0]);
      Card.Add('title', Cards[i][1]);
      Card.Add('url', CardRoute(BoardId, Boards[0][0], Cards[i][0]));
    end;
    SendJsonAnswer(Response, 200, Matches.AsJSON);
  finally Matches.Free; end;
end;

function GlobalSearchHelp(Words: TWLTranslator): string;
const
  Operators: array[0..21] of string = ('title', 'board', 'list', 'swimlane', 'due', 'has', 'comment', 'label', 'label-abbrev',
    'user', 'user-abbrev', 'member', 'assignee', 'creator', 'created', 'modified', 'sort', 'status', 'limit', 'number', 'org', 'team');
  Fields: array[0..20] of string = ('overdue', 'attachment', 'checklist', 'description', 'start', 'due', 'end',
    'assignee', 'member', 'week', 'month', 'quarter', 'year', 'created', 'modified', 'archived', 'all', 'open', 'ended', 'public', 'private');
  Described: array[0..20] of string = ('board', 'list', 'swimlane', 'has', 'comment', 'label', 'hash',
    'user', 'at', 'member', 'assignee', 'creator', 'due', 'created', 'modified', 'sort', 'limit', 'number', 'org', 'team', 'status');
  TextFields: array[0..3] of string = ('description', 'customfield', 'attachment-text', 'checklist-text');
  Statuses: array[0..4] of string = ('archived', 'all', 'ended', 'public', 'private');
  function Instruction(const Key, Fallback: string): string;
  var Name: string;
  begin
    Result := Words.Text('globalSearch-instructions-' + Key, Fallback);
    for Name in Operators do
      Result := StringReplace(Result, '__operator_' + StringReplace(Name, '-', '_', [rfReplaceAll]) + '__',
        Words.Text('operator-' + Name, IfThen(Name = 'label-abbrev', '#', IfThen(Name = 'user-abbrev', '@', Name))), [rfReplaceAll]);
    for Name in Fields do
      Result := StringReplace(Result, '__predicate_' + Name + '__', Words.Text('predicate-' + Name, Name), [rfReplaceAll]);
    Result := StringReplace(Result, '*<', '`<', [rfReplaceAll]);
    Result := StringReplace(Result, '>*', '>`', [rfReplaceAll]);
    Result := MarkdownViewer(Result, True);
  end;
var Name: string;
begin
  Result := '<details class="global-search-instructions"><summary>' +
    E(Words.Text('globalSearch-instructions-heading', 'Search Instructions')) + '</summary><p>' +
    Instruction('description', 'Use a colon between the operator and its value. Quote values containing spaces.') + '</p><h2>' +
    E(Words.Text('globalSearch-instructions-operators', 'Available operators')) + '</h2><ul>';
  for Name in Described do
    Result := Result + '<li>' + Instruction('operator-' + Name, '') + '</li>';
  for Name in TextFields do
    Result := Result + '<li><code>' + E(Words.Text('operator-' + Name, StringReplace(Name, '-text', '', []))) +
      ':&quot;' + E(Words.Text('search', 'Search')) + '&quot;</code></li>';
  Result := Result + '<li><ul>';
  for Name in Statuses do
    Result := Result + '<li>' + Instruction('status-' + Name, '') + '</li>';
  Result := Result + '<li><code>' + E(Words.Text('predicate-open', 'open')) + '</code></li></ul></li>';
  Result := Result + '<li><code>' + E(Words.Text('operator-debug', 'debug')) + ':' +
    E(Words.Text('predicate-all', 'all')) + '</code>, <code>' + E(Words.Text('operator-debug', 'debug')) + ':' +
    E(Words.Text('predicate-selector', 'selector')) + '</code>, <code>' + E(Words.Text('operator-debug', 'debug')) + ':' +
    E(Words.Text('predicate-projection', 'projection')) + '</code></li>';
  Result := Result + '<li><code>' + E(Words.Text('operator-title', 'title')) + ':&quot;Alpha Card&quot;</code></li>' +
    '</ul><h2>' + E(Words.Text('heading-notes', 'Notes')) + '</h2><p>' +
    Instruction('notes-1', 'Multiple operators may be specified.') + '</p><p>' +
    Instruction('notes-2', 'Repeated operators match any of their values.') + '</p><p>' +
    Instruction('notes-3', 'Different operators must all match.') + '</p><p>' +
    Instruction('notes-3-2', 'Use a signed number of days or a named calendar period.') + '</p><p>' +
    Instruction('notes-4', 'Text searches are case insensitive.') + '</p><p>' +
    Instruction('notes-5', 'By default archived cards are not searched.') + '</p></details>';
end;

function GlobalSearchContent(Db: TWLDb; Words: TWLTranslator; const UserId, Term: string; PageNumber: Integer): string;
var Text, Plain, Results, NextUrl, OperatorSql, SortField: string; Boards, Cards: TWLRows;
  BoardCards: array of TWLRows; Positions: array of Integer;
  i, j, Shown, NextBoard, PageSize: Integer; Skip: Int64;
  HasNext, Descending, SearchArchive, BoardScoped: Boolean;
  DebugMode: string; Filters: TJSONArray;
  function PageUrl(Number: Integer): string;
  begin
    Result := '/global-search?q=' + HTTPEncode(Text) + '&page=' + IntToStr(Number);
  end;
  function ListControl(const BoardId: string; const Card: TWLRow): string;
  var Lanes, Lists: TWLRows; k: Integer;
  begin
    Result := '';
    BoardPlaces(Db, BoardId, Card[2], Lanes, Lists);
    if Length(Lists) < 2 then Exit;
    Result := '<form class="js-search-move-card" method="post" action="/b/' + HtmlAttr(HTTPEncode(BoardId)) +
      '/cards/' + HtmlAttr(HTTPEncode(Card[0])) + '/move-to"><input type="hidden" name="returnSearch" value="1">' +
      '<input type="hidden" name="q" value="' + HtmlAttr(Text) + '"><input type="hidden" name="page" value="' +
      IntToStr(PageNumber) + '"><label>' + E(Words.Text('list', 'List')) + ' <select name="listId">';
    for k := 0 to High(Lists) do
      Result := Result + '<option value="' + HtmlAttr(Lists[k][0]) + '"' + IfThen(Lists[k][0] = Card[3], ' selected', '') +
        '>' + E(Lists[k][1]) + '</option>';
    Result := Result + '</select></label> <button type="submit">' + E(Words.Text('move', 'Move')) + '</button></form>';
  end;
  function CardsForBoard(BoardIndex: Integer; Limit: Int64): TWLRows;
  var BoardId, BoardPlain, BoardPredicate, BoardSort, BoardDebug: string; Reverse, Archive, Scoped: Boolean; Size: Integer;
  begin
    BoardId := Boards[BoardIndex][0];
    if not BoardScoped then
      Exit(SearchBoardCards(Db, UserId, BoardId, Plain, Limit, OperatorSql, SortField, Descending, SearchArchive));
    ParseGlobalSearch(Db, Words, UserId, BoardId, Text, SearchArchive, BoardPlain, BoardPredicate, BoardSort, Reverse, Archive, Scoped, Size, BoardDebug);
    Result := SearchBoardCards(Db, UserId, BoardId, BoardPlain, Limit, BoardPredicate, BoardSort, Reverse, Archive);
  end;
  procedure AppendCard(BoardIndex: Integer; const Card: TWLRow);
  var Link: string;
  begin
    if Card[4] = '1' then
      Link := PageUrl(PageNumber) + '&archiveBoard=' + HTTPEncode(Boards[BoardIndex][0]) + '&archiveCard=' + HTTPEncode(Card[0])
    else Link := CardRoute(Boards[BoardIndex][0], Boards[BoardIndex][2], Card[0]);
    Results := Results + '<div class="result-card-wrapper"><a class="minicard-wrapper js-minicard js-board-search-card card-title" href="' +
      HtmlAttr(Link) + '"><span class="minicard-title">' +
      E(Card[1]) + '</span></a><span class="quiet">' + E(Boards[BoardIndex][1]) + '</span>';
    if (Card[4] <> '1') and BoardCanWrite(Db, UserId, Boards[BoardIndex][0]) then Results := Results + ListControl(Boards[BoardIndex][0], Card);
    Results := Results + '</div>';
    Inc(Shown);
  end;
  function ComesFirst(const A, B: TWLRow): Boolean;
  var ADate, BDate: Int64;
  begin
    ADate := StrToInt64Def(A[5], Low(Int64));
    BDate := StrToInt64Def(B[5], Low(Int64));
    if ADate = BDate then Exit(CompareStr(A[0], B[0]) < 0);
    if Descending then Result := ADate > BDate else Result := ADate < BDate;
  end;
  function DebugContent(const ParsedFilters: string): string;
  var Data: TJSONObject;
  begin
    Result := '';
    if DebugMode = '' then Exit;
    Data := TJSONObject.Create;
    try
      if DebugMode <> 'projection' then
      begin
        Data.Add('text', Plain);
        Data.Add('filters', GetJSON(ParsedFilters));
        Data.Add('includeArchive', SearchArchive);
        Data.Add('sort', IfThen(SortField = '', 'board, createdAt descending', Copy(SortField, 3, MaxInt) +
          IfThen(Descending, ' descending', ' ascending')));
      end;
      if DebugMode <> 'selector' then
      begin
        Data.Add('fields', GetJSON('["id","title","boardId","swimlaneId","listId","archived"]'));
        Data.Add('page', PageNumber);
        Data.Add('limit', PageSize);
      end;
      Result := '<details class="global-search-debug" open><summary>' + E(Words.Text('operator-debug', 'Debug')) +
        '</summary><pre>' + E(Data.FormatJSON) + '</pre></details>';
    finally Data.Free; end;
  end;
var Debug: string;
begin
  Text := SearchTerm(Term);
  Filters := TJSONArray.Create;
  try
    ParseGlobalSearch(Db, Words, UserId, '', Text, False, Plain, OperatorSql, SortField, Descending,
      SearchArchive, BoardScoped, PageSize, DebugMode, Filters);
    Debug := DebugContent(Filters.AsJSON);
  finally Filters.Free; end;
  Result := '<section class="global-search-page"><h1>' + E(Words.Text('globalSearch-title', 'Search All Boards')) + '</h1>' +
    '<form class="js-search-query-form" action="/global-search" method="get"><input class="global-search-query-input" type="search" name="q" ' +
    'maxlength="' + IntToStr(MAX_FILTER_TEXT) + '" value="' + HtmlAttr(Text) + '" aria-label="' + HtmlAttr(Words.Text('search', 'Search')) +
    '"><button type="submit">' + E(Words.Text('search', 'Search')) + '</button></form>' + GlobalSearchHelp(Words) + Debug;
  Results := '';
  HasNext := False;
  if Text <> '' then
  begin
    // Global Search covers active memberships, even when another board is public.
    Boards := Db.Query('SELECT b.id,b.title,b.slug FROM boards b JOIN board_members m ON m.boardId=b.id ' +
      'WHERE m.userId=' + QuotedStr(UserId) + ' AND m.isActive=1' + IfThen(SearchArchive, '', ' AND b.archived=0') + ' ORDER BY b.title,b.id;');
    Skip := Int64(PageNumber - 1) * PageSize;
    Shown := 0;
    if SortField = '' then
    begin
      for i := 0 to High(Boards) do
      begin
        Cards := CardsForBoard(i, Skip + PageSize + 1 - Shown);
        for j := 0 to High(Cards) do
        begin
          if Skip > 0 then begin Dec(Skip); Continue; end;
          if Shown = PageSize then begin HasNext := True; Break; end;
          AppendCard(i, Cards[j]);
        end;
        if HasNext then Break;
      end;
    end
    else
    begin
      // Merge each board's sorted prefix before applying the global page offset.
      SetLength(BoardCards, Length(Boards));
      SetLength(Positions, Length(Boards));
      for i := 0 to High(Boards) do
        BoardCards[i] := CardsForBoard(i, Skip + PageSize + 1);
      while True do
      begin
        NextBoard := -1;
        for i := 0 to High(Boards) do
          if Positions[i] < Length(BoardCards[i]) then
            if (NextBoard < 0) or ComesFirst(BoardCards[i][Positions[i]], BoardCards[NextBoard][Positions[NextBoard]]) then
              NextBoard := i;
        if NextBoard < 0 then Break;
        if Shown = PageSize then begin HasNext := True; Break; end;
        if Skip > 0 then Dec(Skip)
        else AppendCard(NextBoard, BoardCards[NextBoard][Positions[NextBoard]]);
        Inc(Positions[NextBoard]);
      end;
    end;
  end;
  if Results <> '' then Result := Result + '<div class="global-search-results-list-wrapper">' + Results + '</div>'
  else if Text <> '' then Result := Result + '<p class="global-search-help">' + E(Words.Text('no-results', 'No results')) + '</p>';
  if PageNumber > 1 then
    Result := Result + '<a href="' + HtmlAttr(PageUrl(PageNumber - 1)) + '">' + E(Words.Text('previous', 'Previous')) + '</a> ';
  if HasNext then
  begin
    NextUrl := PageUrl(PageNumber + 1);
    Result := Result + '<a href="' + HtmlAttr(NextUrl) + '">' + E(Words.Text('next', 'Next')) + '</a>';
  end;
  Result := Result + '</section>';
end;

procedure RestoreHistoryForm(const T: TWLTenant; const S: TWLSession; Request: TRequest;
  Response: TResponse; const BoardId: string);
var Args, Ids: TJSONArray; I, Code: Integer; Field, CardId, ListId, LaneId, Answer, Back: string;
begin
  Args := TJSONArray.Create;
  try
    Ids := TJSONArray.Create;
    Args.Add(Ids);
    CardId := Request.ContentFields.Values['card'];
    ListId := Request.ContentFields.Values['list'];
    LaneId := Request.ContentFields.Values['swimlane'];
    for I := 0 to Request.ContentFields.Count - 1 do
      if Request.ContentFields.Names[I] = 'id' then
      begin
        Field := Request.ContentFields.ValueFromIndex[I];
        if (Field <> '') and (Pos(#0, Field) = 0) then Ids.Add(Field);
      end;
    if (Pos(#0, CardId + ListId + LaneId) > 0) or (Ids.Count > 200) then
    begin SendJsonAnswer(Response, 400, '{"error":"Invalid history selection"}'); Exit; end;
    Code := HistoryMethod(T, S.UserId, 'changeHistory.restore', Args, Answer, BoardId, CardId, ListId, LaneId, BoardId = '');
  finally Args.Free; end;
  if Code <> 200 then begin SendJsonAnswer(Response, Code, Answer); Exit; end;
  Back := '/b/' + HTTPEncode(BoardId) + '/history?card=' + HTTPEncode(CardId) +
    '&list=' + HTTPEncode(ListId) + '&swimlane=' + HTTPEncode(LaneId) +
    '&user=' + HTTPEncode(Request.ContentFields.Values['user']) +
    '&q=' + HTTPEncode(Request.ContentFields.Values['q']) +
    '&group=' + HTTPEncode(Request.ContentFields.Values['group']) +
    '&page=' + IntToStr(StrToIntDef(Request.ContentFields.Values['page'], 1));
  if BoardId = '' then
    Back := '/profile/history?q=' + HTTPEncode(Request.ContentFields.Values['q']) +
      '&group=' + HTTPEncode(Request.ContentFields.Values['group']) +
      '&page=' + IntToStr(StrToIntDef(Request.ContentFields.Values['page'], 1));
  Response.Code := 303;
  Response.SetCustomHeader('Location', Back);
  SendResponse(Response);
end;

function ServeChecklistTextPage(Request: TRequest; Response: TResponse): Boolean;
var P: TStringArray; T: TWLTenant; S: TWLSession; Words: TWLTranslator; Language: TWLLanguage;
    Data, Preview, Removed: TJSONData; Output: TJSONObject; Row: TWLRows;
    Path, EditText, Token, Title, Body, Back: string; Code, i: Integer; Editing: Boolean;
begin
  Result := False;
  if (Request.Method <> 'GET') and (Request.Method <> 'POST') then Exit;
  Path := Request.PathInfo;
  if Copy(Path, 1, 3) <> '/b/' then Exit;
  P := PathParts(Path);
  if (Length(P) <> 8) or (P[2] <> 'cards') or (P[4] <> 'checklists') or (P[6] <> 'items') or (P[7] <> 'text') then Exit;
  if not (ResolveTenant(Request, T) and TenantOpen(T) and Html5User(T.Db, Request, S)) then Exit;
  Result := True;
  Output := nil;
  try
    Code := EditViewChecklistText(T, S.UserId, P[1], P[3], P[5], '', '', True, Output);
    if Code <> 200 then
    begin
      SendJsonAnswer(Response, Code, '{"error":"error-notAllowed"}'); Exit;
    end;
    Title := Output.Get('title', '');
    EditText := Output.Get('text', '');
    FreeAndNil(Output);
    Row := T.Db.Query('SELECT slug FROM boards WHERE id=' + QuotedStr(P[1]) + ';');
    if Length(Row) <> 1 then begin SendJsonAnswer(Response, 404, '{"error":"not found"}'); Exit; end;
    Back := BoardRoute(P[1], Row[0][0]) + '/' + HTTPEncode(P[3]);
    Editing := True;
    Token := '';
    Preview := nil;
    if Request.Method = 'POST' then
    begin
      EditText := StringReplace(Request.ContentFields.Values['text'], #13#10, #10, [rfReplaceAll]);
      if Request.ContentFields.Values['step'] <> 'back' then
      begin
        Token := Request.ContentFields.Values['token'];
        Code := EditViewChecklistText(T, S.UserId, P[1], P[3], P[5], EditText, Token, False, Output);
        if Code <> 200 then
        begin
          SendJsonAnswer(Response, Code, '{"error":"checklist-text-edit"}'); Exit;
        end;
        if Output.Get('applied', False) then
        begin
          AnnounceToAll;
          Response.Code := 303;
          Response.Location := Back;
          SendResponse(Response);
          Exit;
        end;
        Preview := Output.Find('preview');
        Editing := False;
      end;
    end;
    Language := ViewerLanguage(T.Db, S, Request);
    Words := TWLTranslator.Create(Language);
    try
      Body := '<div class="setting-content"><h1>' + E(Words.Text('editChecklistItemsAsTextPopup-title',
        'Edit checklist items as text')) + ' · ' + E(Title) + '</h1><form class="js-edit-checklist-items-as-text-form" method="post" action="' +
        HtmlAttr(Path) + '">';
      if Editing then
        Body := Body + '<textarea name="text" class="js-checklist-items-as-text" rows="10" autofocus maxlength="256000" aria-label="' +
          HtmlAttr(Words.Text('editChecklistItemsAsTextPopup-title', 'Edit checklist items as text')) + '">' + #10 +
          E(EditText) + '</textarea><button class="primary confirm" type="submit">' + E(Words.Text('preview', 'Preview')) + '</button>'
      else
      begin
        if Token <> '' then Body := Body + '<p class="warning" role="alert">' +
          E(Words.Text('legal-acceptance-changed', 'This page has changed meanwhile. Please read the new version.')) + '</p>';
        Removed := TJSONObject(Preview).Find('removed');
        Body := Body + '<input type="hidden" name="token" value="' + HtmlAttr(TJSONObject(Preview).Get('token', '')) +
          '"><textarea name="text" hidden>' + #10 + E(EditText) + '</textarea><dl><dt>' +
          E(Words.Text('interrupted-import-keep', 'Keep')) + '</dt><dd>' + IntToStr(TJSONObject(Preview).Get('kept', 0)) +
          '</dd><dt>' + E(Words.Text('added', 'Added')) + '</dt><dd>' + IntToStr(TJSONObject(Preview).Get('added', 0)) +
          '</dd><dt>' + E(Words.Text('history-change-removed', 'Removed')) + '</dt><dd>' + IntToStr(Removed.Count) + '</dd></dl>';
        if Removed.Count > 0 then
        begin
          Body := Body + '<ul>';
          for i := 0 to Removed.Count - 1 do
          begin
            Data := Removed.Items[i];
            Body := Body + '<li>' + E(TJSONObject(Data).Get('title', ''));
            if TJSONObject(Data).Get('hasDue', False) then Body := Body + '<span class="checklist-text-preview-detail">' +
              E(Words.Text('card-due', 'Due')) + '</span>';
            if TJSONObject(Data).Get('hasAssignee', False) then Body := Body + '<span class="checklist-text-preview-detail">' +
              E(Words.Text('assignee', 'Assignee')) + '</span>';
            Body := Body + '</li>';
          end;
          Body := Body + '</ul>';
        end;
        Body := Body + '<button class="primary confirm" type="submit">' + E(Words.Text('confirm-btn', 'Confirm')) +
          '</button><button type="submit" class="js-back-to-checklist-text" name="step" value="back">' +
          E(Words.Text('back', 'Back')) + '</button>';
      end;
      Body := Body + '<a class="js-cancel-checklist-items-as-text" href="' + HtmlAttr(Back) + '">' +
        E(Words.Text('cancel', 'Cancel')) + '</a></form></div>';
      Response.Code := 200;
      Response.ContentType := 'text/html; charset=utf-8';
      Response.SetCustomHeader('Cache-Control', 'no-store');
      Response.Content := Page(Request, Language, Words, S, Title, '', Body);
      SendResponse(Response);
    finally
      Words.Free;
    end;
  finally
    Output.Free;
  end;
end;

function ServeHtml5Action(Request: TRequest; Response: TResponse): Boolean;
var T: TWLTenant; S: TWLSession; Language: TWLLanguage; Words: TWLTranslator; Lines: TStringList;
  Path, BoardId, CardId, ChecklistId, ItemId, NewId, Action, Error, Content, BoardTitle, Title, Back, Columns, Values, Sets, DestinationBoard: string;
  P: TStringArray; Code, n: Integer; Found: Boolean; Proof: TWLLoginProof;
begin
  ReadBoardView(Request);
  if ServeChecklistTextPage(Request, Response) then Exit(True);
  Result := False;
  if (Request.Method = 'GET') and (Copy(Request.PathInfo, 1, 3) = '/b/') then
  begin
    P := PathParts(Request.PathInfo);
    if (Length(P) = 4) and (P[2] = 'search') and (P[3] = 'matches') and
      (P[1] <> '') and (Pos(#0, P[1]) = 0) and ResolveTenant(Request, T) and TenantOpen(T) then
    begin
      Result := True;
      S := Default(TWLSession);
      if (Request.CookieFields.Values[LOGIN_COOKIE] <> '') and not Html5User(T.Db, Request, S) then
        SendJsonAnswer(Response, 404, '{"error":"not found"}')
      else ServeBoardSearch(T.Db, Response, S.UserId, P[1], Request.QueryFields.Values['q']);
      Exit;
    end;
  end;
  // weddy.js's GET /b/:id/places (the move and copy pop-overs' other board),
  // before WeKan's routes take /b/:id/:slug: the board's swimlanes and lists.
  // The date pop-overs as they stand now (welite.js asks when one opens): a
  // page's templates are drawn with it, and Admin Panel's or the board's
  // format may have changed since.
  if (Request.Method = 'GET') and (Request.PathInfo = '/date-settings') and ResolveTenant(Request, T) and TenantOpen(T) and
    Html5User(T.Db, Request, S) then
  begin
    Result := True;
    BoardId := Request.QueryFields.Values['board'];
    if (BoardId <> '') and not BoardCanRead(T.Db, S.UserId, BoardId) then
    begin SendJsonAnswer(Response, 404, '{"error":"not found"}'); Exit; end;
    Language := ViewerLanguage(T.Db, S, Request);
    Words := TWLTranslator.Create(Language);
    try
      if Request.QueryFields.Values['scope'] = 'board' then
      begin
        if BoardId = '' then begin SendJsonAnswer(Response, 404, '{"error":"not found"}'); Exit; end;
        Content := DateFormatEditor(T.Db, Words, S.UserId, BoardId, False);
      end
      else Content := DateFormatEditor(T.Db, Words, S.UserId, BoardId, True);
    finally
      Words.Free;
    end;
    Response.Code := 200;
    Response.ContentType := 'text/html; charset=utf-8';
    Response.SetCustomHeader('Cache-Control', 'no-store');
    Response.Content := Content;
    SendResponse(Response);
    Exit;
  end;
  // A guest's page of a public board follows it live too (#3249).
  if (Request.Method = 'GET') and (Copy(Request.PathInfo, 1, 3) = '/b/') and (Request.CookieFields.Values[LOGIN_COOKIE] = '') then
  begin
    P := PathParts(Request.PathInfo);
    if (Length(P) = 3) and (P[2] = 'live') and ResolveTenant(Request, T) and TenantOpen(T) and BoardCanRead(T.Db, '', P[1]) then
    begin
      Result := True;
      ServeLiveBoard(T, Response, P[1], '', Request.QueryFields.Values['s'], Request.QueryFields.Values['l']);
      Exit;
    end;
  end;
  if (Request.Method = 'GET') and (Copy(Request.PathInfo, 1, 3) = '/b/') and (Request.CookieFields.Values[LOGIN_COOKIE] <> '') then
  begin
    P := PathParts(Request.PathInfo);
    // The live board (weddy.js' EventSource).
    if (Length(P) = 3) and (P[2] = 'live') and ResolveTenant(Request, T) and TenantOpen(T) and Html5User(T.Db, Request, S) then
    begin
      Result := True;
      if BoardCanRead(T.Db, S.UserId, P[1]) then ServeLiveBoard(T, Response, P[1], S.UserId, Request.QueryFields.Values['s'], Request.QueryFields.Values['l'])
      else SendJsonAnswer(Response, 404, '{"error":"not found"}');
      Exit;
    end;
    if (Length(P) = 3) and (P[2] = 'places') and ResolveTenant(Request, T) and TenantOpen(T) and Html5User(T.Db, Request, S) then
    begin
      Result := True;
      if PlacesJson(T.Db, S.UserId, P[1], Request.QueryFields.Values['cards'] = '1', Content) then SendJsonAnswer(Response, 200, Content)
      else SendJsonAnswer(Response, 403, '{"error":"Board access forbidden"}');
    end;
    // addMemberPopup's search: GET /b/:id/members/search?q=, for a board admin.
    if (Length(P) = 4) and (P[2] = 'members') and (P[3] = 'search') and ResolveTenant(Request, T) and TenantOpen(T) and
      Html5User(T.Db, Request, S) then
    begin
      Result := True;
      if MemberSearchJson(T.Db, S.UserId, P[1], Request.QueryFields.Values['q'], Content) then SendJsonAnswer(Response, 200, Content)
      else SendJsonAnswer(Response, 404, '{"error":"not found"}');
    end;
    Exit;
  end;
  if Request.Method <> 'POST' then Exit;
  if (Request.ContentFields.Values['sessionId'] <> '') or (Request.QueryFields.Values['sessionId'] <> '') then Exit;
  Path := Request.PathInfo;
  if Path = '/profile/history/restore' then
  begin
    if not (ResolveTenant(Request, T) and TenantOpen(T) and Html5User(T.Db, Request, S)) then Exit;
    Result := True;
    RestoreHistoryForm(T, S, Request, Response, '');
    Exit;
  end;
  if (Request.Method = 'POST') and (Copy(Path, 1, 3) = '/b/') then
  begin
    P := PathParts(Path);
    if (Length(P) = 4) and (P[2] = 'history') and (P[3] = 'restore') and
      (P[1] <> '') and (Pos(#0, P[1]) = 0) then
    begin
      if not (ResolveTenant(Request, T) and TenantOpen(T) and Html5User(T.Db, Request, S)) then Exit;
      Result := True;
      RestoreHistoryForm(T, S, Request, Response, P[1]);
      Exit;
    end;
  end;

  // Member Settings' Change Password: the password now, then the new one
  // twice. Every session ends with it, this one too (WeKan's
  // passwordChangeRequired.js), so the viewer goes to sign in again.
  // Admin Panel / Problems / Password length's Save (wlprob): the minimum
  // and its enforcement, a site admin's; back to the page.
  if Path = '/admin/problems/password-length' then
  begin
    if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
    if not Html5User(T.Db, Request, S) then Exit;
    Result := True;
    Response.Code := 303;
    if not IsSiteAdmin(T.Db, S.UserId) then begin SendJsonAnswer(Response, 404, '{"error":"not found"}'); Exit; end;
    if SavePasswordLength(T.Db, Request.ContentFields.Values['minLength'], Request.ContentFields.Values['enforce']) then
      Response.SetCustomHeader('Location', '/admin/problems/password-length?saved=1')
    else
      Response.SetCustomHeader('Location', '/admin/problems/password-length?error=minLength');
    Response.SetCustomHeader('Cache-Control', 'no-store');
    SendResponse(Response);
    Exit;
  end;
  if Path = '/profile/password' then
  begin
    if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
    if not Html5User(T.Db, Request, S) then Exit;
    Result := True;
    Error := ''; Proof := nil;
    if Request.ContentFields.Values['newPassword'] <> Request.ContentFields.Values['newPassword2'] then Error := 'password-mismatch'
    // The password now is checked as a sign-in is, within the same limit,
    // so this form is no way round it to guess the password.
    else if not ReserveLoginAttempt(T.Db, S.Username, Request.RemoteAddress, DateTimeToUnix(Now, False)) then Error := 'login-refused-braked'
    else if not AuthenticateAccount(T.Db, S.Username, Request.ContentFields.Values['oldPassword'], '', Proof) then Error := 'login-refused-bad-password';
    Proof.Free;
    if Error = '' then
    begin
      Code := ViewSetPassword(T, S.UserId, S.UserId, Request.ContentFields.Values['newPassword'], Error);
      if (Code <> 200) and (Error <> 'error-password-policy') then Error := 'error-undefined';
      // Changed: no more required, and its short-password report fixed (wlprob).
      if Error = '' then EndPasswordChangeRequirement(T.Db, S.UserId);
    end;
    Response.Code := 303;
    if Error <> '' then Response.SetCustomHeader('Location', '/profile/password?error=' + HTTPEncode(Error))
    else
    begin
      Html5ClearLoginCookie(Response);
      Response.SetCustomHeader('Location', '/sign-in');
    end;
    Response.SetCustomHeader('Cache-Control', 'no-store');
    SendResponse(Response);
    Exit;
  end;
  // The notifications drawer's menu, from weddy.js: every notification of
  // the signed-in user read, or deleted.
  if (Path = '/notifications/read-all') or (Path = '/notifications/delete-all') then
  begin
    if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
    if not Html5User(T.Db, Request, S) then Exit;
    Result := True;
    if Path = '/notifications/read-all' then Found := MarkAllNotificationsRead(T.Db, S.UserId)
    else Found := DeleteAllNotifications(T.Db, S.UserId);
    if Found then SendJsonAnswer(Response, 200, '{"ok":true}')
    else SendJsonAnswer(Response, 500, '{"error":"Internal Server Error"}');
    Exit;
  end;
  // header.jade's Create Board pop-over (createBoardForm): one board, or -
  // "Many" chosen - one a line, in order; the page goes to the last made.
  if (Path = '/boards') and (Request.Method = 'POST') then
  begin
    if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
    if not Html5User(T.Db, Request, S) then Exit;
    Result := True;
    Language := ViewerLanguage(T.Db, S, Request);
    Words := TWLTranslator.Create(Language);
    try
      Title := StringReplace(StringReplace(Request.ContentFields.Values['title'], #13#10, #10, [rfReplaceAll]), #13, #10, [rfReplaceAll]);
      Lines := TStringList.Create;
      try
        if Request.ContentFields.Values['titleMode'] = 'separate' then
        begin
          Lines.Text := Title;
          for n := Lines.Count - 1 downto 0 do
            if Trim(Lines[n]) = '' then Lines.Delete(n) else Lines[n] := Trim(Lines[n]);
        end
        else if Trim(Title) <> '' then Lines.Add(Trim(Title));
        if Lines.Count = 0 then
        begin SendPage(Response, 400, Page(Request, Language, Words, S, 'a board needs a title', '', '')); Exit; end;
        Code := 200; BoardId := '';
        for n := 0 to Lines.Count - 1 do
        begin
          Code := CreateViewBoard(T, S.UserId, Lines[n], Words.Text('default', 'Default'), BoardId, Error);
          if Code <> 200 then Break;
        end;
      finally
        Lines.Free;
      end;
      if Code <> 200 then
      begin SendPage(Response, Code, Page(Request, Language, Words, S, Error, '', '<div class="big-message quiet"><h1>' + E(Error) + '</h1></div>')); Exit; end;
      AnnounceToAll;
      Response.Code := 303;
      Response.SetCustomHeader('Location', BoardRoute(BoardId, BoardSlug(T.Db, BoardId)));
      SendResponse(Response);
    finally
      Words.Free;
    end;
    Exit;
  end;
  // changeAvatarPopup's forms: an upload, a choice, a delete; back where
  // they were sent from, a refused upload with its reason.
  if (Path = '/profile/avatar') or (Path = '/profile/avatar/select') or (Path = '/profile/avatar/delete') then
  begin
    if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
    if not Html5User(T.Db, Request, S) then Exit;
    Result := True;
    Error := '';
    if Path = '/profile/avatar' then
    begin
      UploadAvatar(T, S.UserId, Request, Error);
    end
    else if Path = '/profile/avatar/select' then
    begin
      if not SelectAvatar(T.Db, S.UserId, Request.ContentFields.Values['avatarId']) then Error := 'error-undefined';
    end
    else if not DeleteAvatar(T, S.UserId, Request.ContentFields.Values['avatarId']) then Error := 'error-undefined';
    Back := SafeReturnPath(Request.Referer);
    if Back = '' then Back := '/';
    if Pos('avatarError=', Back) > 0 then Back := Copy(Back, 1, Pos('avatarError=', Back) - 2);
    if Back = '' then Back := '/';
    if Error <> '' then
    begin
      if Pos('?', Back) > 0 then Back := Back + '&' else Back := Back + '?';
      Back := Back + 'avatarError=' + HTTPEncode(Error);
    end;
    Response.Code := 303;
    Response.SetCustomHeader('Location', Back);
    Response.SetCustomHeader('Cache-Control', 'no-store');
    SendResponse(Response);
    Exit;
  end;
  // editProfilePopup's form: the user's own name and initials, and the
  // username and address where they may be changed; back where it was sent from.
  if Path = '/profile' then
  begin
    if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
    if not Html5User(T.Db, Request, S) then Exit;
    Result := True;
    Code := ViewSetOwnProfile(T, S.UserId, Request.ContentFields.Values['fullname'], Request.ContentFields.Values['initials'], Error);
    Title := Trim(Request.ContentFields.Values['username']);
    if (Code = 200) and (Request.ContentFields.IndexOfName('username') >= 0) and (Title <> '') and (Title <> S.Username) then
      Code := ViewSetUsername(T, S.UserId, S.UserId, Title, Error);
    Title := LowerCase(Trim(Request.ContentFields.Values['email']));
    if (Code = 200) and (Request.ContentFields.IndexOfName('email') >= 0) and (Title <> '') and
      (Length(T.Db.Query('SELECT 1 FROM user_emails WHERE userId=' + QuotedStr(S.UserId) + ' AND lower(address)=' + QuotedStr(Title) + ';')) = 0) then
      Code := ViewSetEmail(T, S.UserId, S.UserId, Title, Error);
    Back := SafeReturnPath(Request.Referer);
    if Back = '' then Back := '/';
    if Code <> 200 then Back := '/?error=' + HTTPEncode(Error);
    Response.Code := 303;
    Response.SetCustomHeader('Location', Back);
    SendResponse(Response);
    Exit;
  end;
  // Admin Panel / People's forms: /admin/people/:id/edit (editUserPopup) and
  // /admin/people/:id (the table's Admin and Active), back to People.
  if Copy(Path, 1, 14) = '/admin/people/' then
  begin
    P := PathParts(Path);
    n := Length(P);
    if not (((n = 3) or ((n = 4) and (P[3] = 'edit'))) and (P[2] <> '')) then Exit;
    if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
    if not Html5User(T.Db, Request, S) then Exit;
    Result := True;
    Code := AdminUpdateViewUser(T, S.UserId, P[2], Request.ContentFields, n = 3, Error);
    if Code = 404 then
    begin
      Language := ViewerLanguage(T.Db, S, Request);
      Words := TWLTranslator.Create(Language);
      try
        Title := Words.Text('page-not-found', 'Page not found.');
        SendPage(Response, 404, Page(Request, Language, Words, S, Title, '',
          '<div class="big-message quiet"><h1>' + E(Title) + '</h1></div>'));
      finally
        Words.Free;
      end;
      Exit;
    end;
    Response.Code := 303;
    if Code = 200 then Response.SetCustomHeader('Location', '/admin/people')
    else Response.SetCustomHeader('Location', '/admin/people?error=' + HTTPEncode(Error));
    SendResponse(Response);
    Exit;
  end;
  if Copy(Path, 1, 10) = '/_methods/' then
  begin
    Result := True;
    // weddy.js encodes the name (encodeURIComponent): a collection's own
    // method such as /checklists/remove arrives as %2Fchecklists%2Fremove.
    ServeMethod(Request, Response, HTTPDecode(Copy(Path, 11, MaxInt)));
    Exit;
  end;
  if Request.Method = 'POST' then
  begin
    P := PathParts(Path);
    if (Length(P) = 4) and (P[0] = 'b') and (P[2] = 'selection') and ((P[3] = 'labels') or (P[3] = 'members')) then
    begin
      if not (ResolveTenant(Request,T) and TenantOpen(T)) then Exit;
      if not Html5User(T.Db,Request,S) then Exit;
      if not SameText(Trim(Copy(Request.ContentType, 1, Pos(';', Request.ContentType + ';') - 1)), 'application/json') then
        SendJsonAnswer(Response, 415, '{"error":"Expected application/json"}')
      else
        BulkCardSelectionForUser(T,Request,Response,S.UserId,P[1],True,P[3]='members');
      Exit(True);
    end;
  end;
  // The HTML5 view's forms (board.pug, _cardsec_*.pug), all under /b/:id/cards:
  //   /b/:id/cards                                    add a card
  //   /b/:id/cards/:card/title                        rename it
  //   /b/:id/cards/:card/checklists                   add a checklist
  //   /b/:id/cards/:card/checklists/:cl/items         add an item to it
  //   /b/:id/cards/:card/checklists/:cl/items/:it/toggle   check or uncheck the item
  //   /b/:id/cards/:card/checklists/:cl/due           set or clear the deadline
  //   /b/:id/cards/:card/checklists/:cl/delete        delete the checklist and its items
  //   /b/:id/cards/:card/comments                     comment on the card
  //   /b/:id/cards/:card/people                       its Requested By or Assigned By
  //   /b/:id/cards/:card/description                  its description
  //   /b/:id/cards/:card/members/:user                a board member on or off it
  //   /b/:id/cards/:card/labels/:label                one of the board's labels on or off it
  //   /b/:id/labels                                   a new board label (card= to return to)
  //   /b/:id/swimlanes                                a swimlane below (or above) after=
  //   /b/:id/custom-fields                            a new custom field of the board (card= to return to)
  //   /b/:id/title                                    the board renamed, by its admin (a page form: answered 303)
  //   /b/:id/archive/restore                          an archived card, list or swimlane back (kind=, id=, toList=)
  //   /b/:id/archive/restore-all-cards                every archived card whose list has room back
  //   /b/:id/cards/:card/dates/:kind                  its received, start, due or end date (delete=1 clears)
  //   /b/:id/cards/:card/custom-fields/:field         a custom field's value
  //   /b/:id/cards/:card/custom-fields/:field/toggle  the field onto the card or off it
  //   /b/:id/cards/:card/attachments                  a file onto the card (multipart, "file")
  //   /b/:id/cards/:card/move-to                      another list, swimlane or board
  //   /b/:id/cards/:card/copy-to                      a copy, here or on another board
  //   /b/:id/cards/:card/archive                      archived
  //   /b/:id/cards/:card/attachments/:att/delete      the attachment off it
  //   /b/:id/cards/:card/vote                         vote=positive|negative (cards.vote)
  //   /b/:id/cards/:card/poker                        state=one|two|...|unsure (cards.pokerVote)
  //   /b/:id/cards/:card/watch                        the user watching the card, or not (watch)
  //   /b/:id/watch?level=watching|tracking|muted      the user's level on the board (watch)
  // Each is also the shape of a WeKan route (/b/:id/:slug/...), so only a
  // POST of this view, signed in by the cookie, is taken as one of these.
  P := PathParts(Path);
  n := Length(P);
  if (n < 3) or (P[0] <> 'b') or (P[1] = '') or
    not ((P[2] = 'cards') or ((n = 4) and (P[2] = 'swimlanes') and ((P[3] = 'archive') or (P[3] = 'color') or (P[3] = 'title'))) or ((P[2] = 'archive') and (n = 4) and ((P[3] = 'restore') or (P[3] = 'restore-all-cards'))) or (((P[2] = 'announcement') or (P[2] = 'auto-archive')) and (n = 3)) or ((P[2] = 'title') and (n = 3)) or ((P[2] = 'watch') and (n = 3)) or ((P[2] = 'visibility') and (n = 3)) or ((P[2] = 'members') and ((n = 3) or ((n = 5) and (P[4] = 'remove')))) or (((P[2] = 'lists') or (P[2] = 'labels') or (P[2] = 'swimlanes') or (P[2] = 'custom-fields')) and (n = 3))) then Exit;
  BoardId := P[1]; CardId := ''; ChecklistId := ''; ItemId := '';
  Title := Request.ContentFields.Values['title'];
  if (n = 3) and (P[2] = 'lists') then Action := 'add-list'
  else if (n = 3) and (P[2] = 'labels') then Action := 'add-label'
  else if (n = 3) and (P[2] = 'title') then Action := 'rename-board'
  else if (n = 3) and (P[2] = 'auto-archive') then Action := 'auto-archive'
  else if (n = 3) and (P[2] = 'announcement') then Action := 'announcement'
  else if (n = 4) and (P[2] = 'archive') and (P[3] = 'restore-all-cards') then Action := 'restore-all'
  else if (n = 4) and (P[2] = 'archive') then Action := 'restore'
  else if (n = 4) and (P[2] = 'swimlanes') then
    Action := P[3] + '-swimlane'
  else if (n = 3) and (P[2] = 'swimlanes') then Action := 'add-swimlane'
  else if (n = 3) and (P[2] = 'custom-fields') then Action := 'add-custom-field'
  else if (n = 3) and (P[2] = 'watch') then Action := 'watch-board'
  else if (n = 3) and (P[2] = 'visibility') then Action := 'visibility'
  else if (n = 3) and (P[2] = 'members') then Action := 'add-member'
  else if (n = 5) and (P[2] = 'members') then Action := 'remove-member'
  else if n = 3 then Action := 'add-card'
  else if (n = 5) and (P[4] = 'title') then Action := 'rename-card'
  else if (n = 5) and (P[4] = 'kind') then Action := 'set-card-kind'
  else if (n = 6) and (P[4] = 'flowtime') then Action := 'set-flowtime'
  else if (n = 6) and (P[4] = 'pomodoro') then Action := 'set-pomodoro'
  else if (n = 5) and (P[4] = 'subtasks') then Action := 'add-subtask'
  else if (n = 5) and (P[4] = 'checklists') then Action := 'add-checklist'
  else if (n = 7) and (P[4] = 'comments') and (P[6] = 'edit') then Action := 'edit-comment'
  else if (n = 7) and (P[4] = 'comments') and (P[6] = 'delete') then Action := 'delete-comment'
  else if (n = 5) and (P[4] = 'comments') then Action := 'add-comment'
  else if (n = 5) and (P[4] = 'people') then Action := 'set-person'
  else if (n = 5) and (P[4] = 'description') then Action := 'set-description'
  else if (n = 6) and (P[4] = 'members') then Action := 'toggle-member'
  else if (n = 6) and (P[4] = 'labels') then Action := 'toggle-label'
  else if (n = 6) and (P[4] = 'dates') then Action := 'set-date'
  else if (n = 6) and (P[4] = 'custom-fields') then Action := 'set-field'
  else if (n = 5) and (P[4] = 'attachments') then Action := 'add-attachment'
  else if (n = 5) and (P[4] = 'move-to') then Action := 'move-card'
  else if (n = 5) and (P[4] = 'copy-to') then Action := 'copy-card'
  else if (n = 5) and (P[4] = 'archive') then Action := 'archive-card'
  else if (n = 5) and (P[4] = 'vote') then Action := 'vote'
  else if (n = 5) and (P[4] = 'complete') then Action := 'complete'
  else if (n = 5) and (P[4] = 'poker') then Action := 'poker'
  else if (n = 5) and (P[4] = 'watch') then Action := 'watch-card'
  else if (n = 7) and (P[4] = 'attachments') and (P[6] = 'rename') then Action := 'rename-attachment'
  else if (n = 7) and (P[4] = 'attachments') and (P[6] = 'delete') then Action := 'delete-attachment'
  else if (n = 7) and (P[4] = 'attachments') and (P[6] = 'cover') then Action := 'attachment-cover'
  else if (n = 7) and (P[4] = 'attachments') and (P[6] = 'background') then Action := 'attachment-background'
  else if (n = 7) and (P[4] = 'custom-fields') and (P[6] = 'toggle') then Action := 'toggle-field'
  else if (n = 7) and (P[4] = 'custom-fields') and (P[6] = 'delete') then Action := 'delete-field-definition'
  else if (n = 7) and (P[4] = 'checklists') and (P[6] = 'items') then Action := 'add-item'
  else if (n = 7) and (P[4] = 'checklists') and ((P[6] = 'move-to') or (P[6] = 'copy-to')) then Action := 'transfer-checklist'
  else if (n = 7) and (P[4] = 'checklists') and (P[6] = 'visibility') then Action := 'checklist-visibility'
  else if (n = 7) and (P[4] = 'checklists') and (P[6] = 'title') then Action := 'checklist-title'
  else if (n = 7) and (P[4] = 'checklists') and (P[6] = 'due') then Action := 'checklist-due'
  else if (n = 7) and (P[4] = 'checklists') and (P[6] = 'delete') then Action := 'delete-checklist'
  else if (n = 8) and (P[4] = 'checklists') and (P[6] = 'items') and (P[7] = 'sort') then Action := 'sort-items'
  else if (n = 9) and (P[4] = 'checklists') and (P[6] = 'items') and (P[8] = 'assignee') then Action := 'assign-item'
  else if (n = 9) and (P[4] = 'checklists') and (P[6] = 'items') and (P[8] = 'delete') then Action := 'delete-item'
  else if (n = 9) and (P[4] = 'checklists') and (P[6] = 'items') and (P[8] = 'title') then Action := 'checklist-title'
  else if (n = 9) and (P[4] = 'checklists') and (P[6] = 'items') and (P[8] = 'due') then Action := 'checklist-due'
  else if (n = 9) and (P[4] = 'checklists') and (P[6] = 'items') and (P[8] = 'toggle') then Action := 'toggle-item'
  else Exit;
  if (n >= 4) and (P[2] = 'cards') then CardId := P[3];
  if n >= 6 then ChecklistId := P[5];
  if n >= 8 then ItemId := P[7];
  if (CardId = '') and (n >= 4) and (P[2] = 'cards') then Exit;
  if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
  if not Html5User(T.Db, Request, S) then Exit;
  Result := True;
  if Action = 'delete-field-definition' then
  begin
    Code := DeleteCustomFieldDefinition(T, S.UserId, BoardId, P[5], CardId, Error);
    if Code = 200 then AnnounceToAll;
    Response.Code := Code;
    Response.ContentType := 'text/plain; charset=utf-8';
    Response.Content := Error;
    SendResponse(Response);
    Exit;
  end;
  if Action = 'add-list' then
    Code := CreateViewList(T, S.UserId, BoardId, Request.ContentFields.Values['swimlaneId'], '', Title, NewId, Error)
  else if Action = 'add-card' then
    Code := CreateViewCards(T, S.UserId, BoardId, Request.ContentFields.Values['listId'],
      Request.ContentFields.Values['swimlaneId'], Title, Request.ContentFields.Values['position'],
      Request.ContentFields.Values['titleMode'] = 'separate', ProfileFlag(T.Db, S.UserId, 'titleBracketLabel'), NewId, Error)
  else if Action = 'add-subtask' then
    Code := CreateViewSubtask(T, S.UserId, BoardId, CardId, Title,
      Request.ContentFields.Values['inheritLabels'] = 'on', Error)
  else if Action = 'rename-card' then
    Code := RenameViewCard(T, S.UserId, BoardId, CardId, Title, Error)
  else if Action = 'set-pomodoro' then
  begin
    Code := SetViewPomodoro(T, S.UserId, BoardId, CardId, P[5], Request.ContentFields.Values['minutes'],
      Request.ContentFields.Values['started'], Request.ContentFields.Values['phase'], Error);
    if Code in [200, 204] then AnnounceToAll;
    if Code = 204 then
    begin
      Response.Code := 204;
      SendResponse(Response);
      Exit;
    end;
  end
  else if Action = 'set-flowtime' then
  begin
    Code := SetViewFlowtime(T, S.UserId, BoardId, CardId, P[5], Error);
    if Code = 200 then AnnounceToAll;
  end
  else if Action = 'set-card-kind' then
  begin
    Code := SetViewCardKind(T, S.UserId, BoardId, CardId, Request.ContentFields.Values['kind'], Error);
    if Code = 200 then AnnounceToAll;
  end
  else if Action = 'set-person' then
    Code := SetViewCardPerson(T, S.UserId, BoardId, CardId, Request.ContentFields.Values['field'],
      Request.ContentFields.Values['value'], Error)
  else if Action = 'set-description' then
    Code := SetViewCardDescription(T, S.UserId, BoardId, CardId, Request.ContentFields.Values['description'], Error)
  else if Action = 'rename-board' then
    Code := RenameBoard(T, S.UserId, BoardId, Title, Error)
  else if Action = 'restore' then
  begin
    Code := RestoreViewItem(T, S.UserId, BoardId, Request.ContentFields.Values['kind'], Request.ContentFields.Values['id'],
      Request.ContentFields.Values['toList'], Error);
    // Its list filled up since the page was drawn: the board again, with
    // the card's "restore it to another list" open.
    if (Code = 409) and (Error = 'restore-blocked') then
    begin ViewRestoreBlocked := Request.ContentFields.Values['id']; Code := 200; end;
  end
  else if Action = 'auto-archive' then
  begin
    Code:=SetBoardAutoArchiveDays(T.Db,S.UserId,BoardId,Request.ContentFields.Values['days']);
    Error:='Could not save';
    if Code=400 then Error:='Expected a whole number of days from 1 to 3650 or an empty value';
    if Code=403 then Error:='Only a board admin may change inactivity archiving';
    if Code=200 then AnnounceToAll;
  end
  else if Action = 'announcement' then
  begin
    // A board admin's, as WeKan's board.setAnnouncement under its allow rule:
    // at most 2000 characters, enabled only with text.
    if not BoardCanAdmin(T.Db, S.UserId, BoardId) then begin Code := 403; Error := 'Only a board admin may change the announcement'; end
    else if Length(UTF8Decode(Trim(Request.ContentFields.Values['body']))) > 2000 then
    begin Code := 400; Error := 'The announcement is longer than 2000 characters'; end
    else if WriteBoardAnnouncement(T.Db, BoardId, Request.ContentFields.Values['enabled'] = 'true', Request.ContentFields.Values['body']) then
    begin Code := 200; AnnounceToAll; end
    else begin Code := 500; Error := 'Could not save'; end;
  end
  else if Action = 'title-swimlane' then
    Code := SetViewSwimlaneTitle(T, S.UserId, BoardId, Request.ContentFields.Values['lane'], Title, Error)
  else if Action = 'color-swimlane' then
    Code:=SetViewSwimlaneColor(T,S.UserId,BoardId,Request.ContentFields.Values['lane'],
      Request.ContentFields.Values['color'],Request.ContentFields.Values['clear']='1',Error)
  else if Action = 'archive-swimlane' then
    Code:=SetViewSwimlaneArchived(T,S.UserId,BoardId,Request.ContentFields.Values['lane'],True,Error)
  else if Action = 'restore-all' then
    Code := RestoreAllViewCards(T, S.UserId, BoardId, ViewRestoreSkipped, Error)
  else if Action = 'add-custom-field' then
  begin
    Code := CreateViewCustomField(T, S.UserId, BoardId, Request.ContentFields.Values['name'],
      Request.ContentFields.Values['type'], NewId, Error);
    // Opened from a card: back to it, open.
    CardId := Request.ContentFields.Values['card'];
    if (CardId <> '') and (Length(T.Db.Query('SELECT 1 FROM cards WHERE id=' + QuotedStr(CardId) + ' AND boardId=' +
      QuotedStr(BoardId) + ' AND deletedAt IS NULL;')) <> 1) then CardId := '';
  end
  else if Action = 'add-swimlane' then
    Code := CreateViewSwimlane(T, S.UserId, BoardId, Request.ContentFields.Values['after'],
      Request.ContentFields.Values['placement'] = 'above', Title, NewId, Error)
  else if Action = 'add-label' then
  begin
    Code := CreateViewLabel(T, S.UserId, BoardId, Request.ContentFields.Values['name'],
      Request.ContentFields.Values['color'], NewId, Error);
    // createLabelPopup was opened from a card: back to it, open.
    CardId := Request.ContentFields.Values['card'];
    if (CardId <> '') and (Length(T.Db.Query('SELECT 1 FROM cards WHERE id=' + QuotedStr(CardId) + ' AND boardId=' +
      QuotedStr(BoardId) + ' AND deletedAt IS NULL;')) <> 1) then CardId := '';
  end
  else if Action = 'move-card' then
  begin
    DestinationBoard := Request.ContentFields.Values['boardId'];
    if (DestinationBoard <> '') and (DestinationBoard <> BoardId) then
      Code := MoveCardToAnotherBoard(T.Db, S.UserId, BoardId, CardId, DestinationBoard,
        Request.ContentFields.Values['swimlaneId'], Request.ContentFields.Values['listId'],
        Request.ContentFields.Values['reason'], Error)
    else
      Code := MoveViewCard(T, S.UserId, BoardId, CardId, DestinationBoard, Request.ContentFields.Values['swimlaneId'],
        Request.ContentFields.Values['listId'], Error, Request.ContentFields.Values['reason']);
  end
  else if Action = 'copy-card' then
    Code := CopyViewCard(T, S.UserId, BoardId, CardId, Request.ContentFields.Values['boardId'],
      Request.ContentFields.Values['swimlaneId'], Request.ContentFields.Values['listId'], Title, NewId, Error)
  else if Action = 'archive-card' then
  begin
    Code := ArchiveViewCard(T, S.UserId, BoardId, CardId, Error);
    // The archived card is no longer on the board: the board without it.
    if Code = 200 then CardId := '';
  end
  else if (Action = 'add-member') or (Action = 'remove-member') then
  begin
    PlainMemberFlags(Columns, Values, Sets);
    if Action = 'add-member' then
      Code := ChangeBoardMembership(T, S.UserId, BoardId, Request.ContentFields.Values['userId'], True, Columns, Values, Sets, Error)
    else
      Code := ChangeBoardMembership(T, S.UserId, BoardId, P[3], False, Columns, Values, Sets, Error);
    // Only a board admin changes members; to anybody else the board's
    // membership is not there to change.
    if Code = 403 then Code := 404;
  end
  else if Action = 'visibility' then
    Code := SetViewBoardVisibility(T, S.UserId, BoardId, Request.ContentFields.Values['visibility'], Error)
  else if Action = 'watch-card' then
    Code := WatchViewCard(T, S.UserId, BoardId, CardId, Error)
  else if Action = 'watch-board' then
    Code := WatchViewBoard(T, S.UserId, BoardId, Request.QueryFields.Values['level'], Error)
  else if Action = 'poker' then
    Code := PokerViewCard(T, S.UserId, BoardId, CardId, Request.ContentFields.Values['state'], Error)
  else if Action = 'complete' then
  begin
    Code := SetViewCardComplete(T, S.UserId, BoardId, CardId, Request.ContentFields.Values['complete'] = 'true', Error);
    // weddy.js redraws the board itself: no page for it.
    if Code = 200 then
    begin
      Response.Code := 204;
      SendResponse(Response);
      Exit;
    end;
  end
  else if Action = 'vote' then
    Code := VoteViewCard(T, S.UserId, BoardId, CardId, Request.ContentFields.Values['vote'], Error)
  else if Action = 'add-attachment' then
    Code := AddViewAttachment(T, S.UserId, BoardId, CardId, Request, Error)
  else if Action = 'attachment-cover' then
    Code := SetViewCardCover(T, S.UserId, BoardId, CardId, P[5], Error)
  else if Action = 'attachment-background' then
    Code := SetViewBoardBackground(T, S.UserId, BoardId, CardId, P[5], Error)
  else if Action = 'rename-attachment' then
  begin
    Code := RenameCardAttachment(T.Db, S.UserId, BoardId, CardId, P[5], Request.ContentFields.Values['name']);
    Error := IfThen(Code = 400, 'invalid-file', 'error');
  end
  else if Action = 'delete-attachment' then
    Code := DeleteViewAttachment(T, S.UserId, BoardId, CardId, P[5], Error)
  else if (Action = 'set-field') or (Action = 'toggle-field') then
    Code := SetViewCardField(T, S.UserId, BoardId, CardId, P[5], Request.ContentFields, Action = 'toggle-field', Error)
  else if Action = 'set-date' then
    Code := SetViewCardDate(T, S.UserId, BoardId, CardId, P[5], Request.ContentFields.Values['at'],
      Request.ContentFields.Values['delete'] = '1', Error)
  else if Action = 'toggle-label' then
    Code := ToggleViewCardLabel(T, S.UserId, BoardId, CardId, P[5], Error)
  else if Action = 'toggle-member' then
    Code := ToggleViewCardMember(T, S.UserId, BoardId, CardId, P[5], Error)
  else if Action = 'edit-comment' then
    Code := EditViewComment(T,S.UserId,BoardId,CardId,P[5],Request.ContentFields.Values['comment'],Error)
  else if Action = 'delete-comment' then
    Code := DeleteViewComment(T,S.UserId,BoardId,CardId,P[5],Error,True)
  else if Action = 'add-comment' then
    Code := AddViewComment(T, S.UserId, BoardId, CardId, Request.ContentFields.Values['comment'], NewId, Error)
  else if Action = 'transfer-checklist' then
    Code := TransferViewChecklist(T, S.UserId, BoardId, CardId, P[5], Request.ContentFields.Values['boardId'],
      Request.ContentFields.Values['cardId'], P[6] = 'copy-to', Error)
  else if Action = 'checklist-visibility' then
  begin
    if Request.ContentFields.IndexOfName('hideCheckedChecklistItems') >= 0 then
    begin
      if Request.ContentFields.IndexOfName('hideAllChecklistItems') >= 0 then
      begin Error := 'Invalid checklist visibility'; Code := 400; end
      else Code := SetViewChecklistVisibility(T, S.UserId, BoardId, CardId, ChecklistId,
        'hideCheckedChecklistItems', Request.ContentFields.Values['hideCheckedChecklistItems'], Error);
    end
    else Code := SetViewChecklistVisibility(T, S.UserId, BoardId, CardId, ChecklistId,
      'hideAllChecklistItems', Request.ContentFields.Values['hideAllChecklistItems'], Error);
  end
  else if Action = 'checklist-title' then
    Code := RenameViewChecklist(T, S.UserId, BoardId, CardId, ChecklistId, ItemId, Title, Error)
  else if Action = 'checklist-due' then
    Code := SetViewChecklistDue(T, S.UserId, BoardId, CardId, ChecklistId, ItemId, Request.ContentFields.Values['at'],
      Request.ContentFields.Values['delete'] = '1', Error)
  else if Action = 'add-checklist' then
    Code := CreateViewChecklist(T, S.UserId, BoardId, CardId, Title, NewId, Error)
  else if Action = 'add-item' then
    Code := AddViewChecklistItem(T, S.UserId, BoardId, CardId, ChecklistId, Title, NewId, Error)
  else if Action = 'sort-items' then
  begin
    Code := SortViewChecklistItems(T, S.UserId, BoardId, CardId, ChecklistId, Request.ContentFields, Error);
    if Code = 200 then
    begin
      Response.Code := 204;
      SendResponse(Response);
      Exit;
    end;
  end
  else if Action = 'assign-item' then
    Code := AssignViewChecklistItem(T, S.UserId, BoardId, CardId, ChecklistId, ItemId, Request.ContentFields.Values['userId'], Error)
  else if Action = 'delete-item' then
    Code := DeleteViewChecklistItem(T, S.UserId, BoardId, CardId, ChecklistId, ItemId, Error)
  else if Action = 'toggle-item' then
    Code := ToggleViewChecklistItem(T, S.UserId, BoardId, CardId, ChecklistId, ItemId, Error)
  else
    Code := DeleteViewChecklist(T, S.UserId, BoardId, CardId, ChecklistId, Error);
  Language := ViewerLanguage(T.Db, S, Request);
  Words := TWLTranslator.Create(Language);
  try
    if Code <> 200 then
    begin
      if Action = 'rename-attachment' then
        if Code = 400 then Error := Words.Text('invalid-file', 'If filename is invalid, upload or rename is cancelled.')
        else Error := Words.Text('error', 'Error');
      SendPage(Response, Code, Page(Request, Language, Words, S, Error, '',
        '<div class="big-message quiet"><h1>' + E(Error) + '</h1></div>'));
      Exit;
    end;
    if (Action = 'move-card') and (Request.ContentFields.Values['returnSearch'] = '1') then
    begin
      Response.Code := 303;
      Response.SetCustomHeader('Location', '/global-search?q=' + HTTPEncode(SearchTerm(Request.ContentFields.Values['q'])) +
        '&page=' + IntToStr(Max(1, StrToIntDef(Request.ContentFields.Values['page'], 1))));
      SendResponse(Response);
      Exit;
    end;
    if (Action = 'move-card') and (DestinationBoard <> '') and (DestinationBoard <> BoardId) then
    begin
      Response.Code := 303;
      Response.SetCustomHeader('Location', BoardRoute(BoardId, BoardSlug(T.Db, BoardId)));
      SendResponse(Response);
      Exit;
    end;
    // boardChangeTitlePopup is a plain form: back to the board, renamed.
    if (Action = 'rename-board') or (Action = 'visibility') or
      ((Action = 'toggle-item') and (Request.ContentFields.Values['returnBoard'] = '1')) then
    begin
      Response.Code := 303;
      Response.SetCustomHeader('Location', BoardRoute(BoardId, BoardSlug(T.Db, BoardId)));
      SendResponse(Response);
      Exit;
    end;
    // The board again - with the card open when the action was on a card -
    // for Unpoly to take its .board-wrapper.
    Content := '';
    Found := False;
    if T.Db.BeginRead then
    try
      Content := BoardContent(T.Db, S, Words, BoardId, CardId, BoardTitle, Found);
    finally
      T.Db.EndRead;
    end;
    if CardId <> '' then Back := CardRoute(BoardId, BoardSlug(T.Db, BoardId), CardId)
    else Back := BoardRoute(BoardId, BoardSlug(T.Db, BoardId));
    Response.SetCustomHeader('X-Up-Location', Back);
    SendPage(Response, 200, Page(Request, Language, Words, S, BoardTitle, BoardTitle, Content,
      BoardQuickAccess(T.Db, Words, S, BoardId, BoardTitle)));
  finally
    Words.Free;
  end;
end;

// Meteor's Accounts.verifyEmail (#1426): the link's token, of an account that
// has it, not older than 30 days (emailVerificationTokenExpirationInDays),
// marks its address verified and is used up; the account is then signed in
// as WeKan does it - unless it needs a second factor, which a link cannot
// give (IssueLoginToken refuses it). False for any other token.
function VerifyEmailToken(Db: TWLDb; const Token: string; out UserId, LoginToken: string): Boolean;
var R: TWLRows; Address, Ref, Cutoff: string;
begin
  Result := False; UserId := ''; LoginToken := '';
  if (Token = '') or (Length(Token) > 200) or (Pos(#0, Token) > 0) then Exit;
  Cutoff := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now) - 30);
  R := Db.Query('SELECT u.id,json_extract(t.value,''$.address''),COALESCE(json_extract(u.services_json,''$.password''),'''') FROM users u,' +
    'json_each(CASE WHEN json_valid(u.services_json) THEN u.services_json ELSE ''{}'' END,''$.email.verificationTokens'') t ' +
    'WHERE json_extract(t.value,''$.token'')=' + QuotedStr(Token) + ' AND COALESCE(u.loginDisabled,0)=0 AND (CASE json_type(t.value,''$.when'') ' +
    'WHEN ''text'' THEN json_extract(t.value,''$.when'')>=' + QuotedStr(Cutoff) + ' ELSE 1 END) LIMIT 2;');
  if Length(R) <> 1 then Exit;
  UserId := R[0][0]; Address := R[0][1];
  if not Db.Exec('BEGIN IMMEDIATE; UPDATE user_emails SET verified=1 WHERE userId=' + QuotedStr(UserId) + ' AND lower(address)=lower(' +
    QuotedStr(Address) + '); UPDATE users SET services_json=json_set(services_json,''$.email.verificationTokens'',json((SELECT json_group_array(json(value)) ' +
    'FROM json_each(services_json,''$.email.verificationTokens'') WHERE json_extract(value,''$.token'') IS NOT ' + QuotedStr(Token) + '))) WHERE id=' +
    QuotedStr(UserId) + '; COMMIT;') then
  begin Db.Exec('ROLLBACK;'); Exit; end;
  Result := True;
  // Signed in with WeKan's own login token - a resume token, as a REST or
  // Meteor login gives one, which the login cookie carries.
  Ref := CredentialFingerprint(R[0][2]);
  LoginToken := NewAuthToken;
  if (Ref = '') or not IssueLoginToken(Db, UserId, LoginToken, Ref, 'api', ApiTokenLifetime(Db)) then LoginToken := '';
end;

const HistoryGroups:array[0..15] of string=('assignees','attachments','checklists','comments','customFields',
  'dates','dependencies','description','labels','lifecycle','members','position','rules','scrum','subtasks',
  'title');

function HistoryGroupLabel(Words: TWLTranslator; const Group: string): string;
begin
  case Group of
    'rules': Result := Words.Text('r-board-rules', 'Rules');
    'scrum': Result := Words.Text('scrum-settings', 'Scrum');
    'dates': Result := Words.Text('date', 'Date');
    'lifecycle': Result := Words.Text('archives', 'Archive');
    'position': Result := Words.Text('sort', 'Sort');
    'customFields': Result := Words.Text('custom-fields', 'Custom Fields');
    'dependencies': Result := Words.Text('card-dependencies', 'Dependencies');
    'title', 'description', 'labels', 'members', 'assignees', 'checklists', 'subtasks', 'attachments', 'comments':
      Result := Words.Text(Group, Group);
  else Result := '';
  end;
end;

function HistoryDate(Value: TJSONData; const DateFormat: string): string;
var Millis: Int64; Date: TJSONData;
begin
  Result := '';
  if Value = nil then Exit;
  if Value.JSONType = jtString then Exit(FormatShownDate(Value.AsString, DateFormat));
  if not HistoryDateMillis(Value, Millis) then Exit;
  Date := JsonDate(Millis);
  try
    Result := FormatShownDate(Date.AsString, DateFormat);
  finally Date.Free; end;
end;

function HistoryRuleSummary(Row: TJSONObject; Words: TWLTranslator): string;
var Current, State, Rule, Part: TJSONObject;
  function ObjectField(Parent: TJSONObject; const Key: string): TJSONObject;
  var Value: TJSONData;
  begin
    Result := nil;
    if Parent = nil then Exit;
    Value := Parent.Find(Key);
    if Value is TJSONObject then Result := TJSONObject(Value);
  end;
  procedure Append(const Item: string);
  begin
    if Item = '' then Exit;
    if Result <> '' then Result := Result + ' '#$E2#$80#$94' ';
    Result := Result + Item;
  end;
  procedure AppendDescription(Item: TJSONObject; const TypeKey: string);
  var Description: string;
  begin
    if Item = nil then Exit;
    Description := Item.Get('desc', '');
    if Description = '' then Description := Item.Get(TypeKey, '');
    Append(Description);
  end;
  procedure AppendExtras(const Key,TypeKey:string);
  var Items:TJSONData; I:Integer;
  begin
    if State=nil then Exit;
    Items:=State.Find(Key);
    if not (Items is TJSONArray) then Exit;
    for I:=0 to Items.Count-1 do
      if Items.Items[I] is TJSONObject then AppendDescription(TJSONObject(Items.Items[I]),TypeKey);
  end;
begin
  Result := '';
  Current := ObjectField(Row, 'newContent');
  Rule := ObjectField(Current, 'rule');
  State := Current;
  if Rule = nil then State := ObjectField(Row, 'previousContent');
  Part := ObjectField(State, 'rule');
  if Part <> nil then Append(Part.Get('title', ''));
  AppendDescription(ObjectField(State, 'trigger'), 'activityType');
  AppendExtras('extraTriggers','activityType');
  AppendDescription(ObjectField(State, 'action'), 'actionType');
  AppendExtras('extraActions','actionType');
  if Rule = nil then Append(Words.Text('history-change-removed', 'Removed'))
  else if Rule.Get('enabled', True) then Append(Words.Text('r-rule-enabled', 'Enabled'))
  else Append(Words.Text('r-rule-disabled', 'Disabled'));
end;

function HistoryScrumSummary(Row, Values: TJSONObject; Words: TWLTranslator): string;
var Data, Entry, Detail: TJSONData; Records: TJSONArray; Document: TJSONObject;
  I: Integer; Item, Name: string;
  function PreviousName(const Removed:TJSONObject):string;
  var Previous, History, Candidate, Snapshot:TJSONData; J:Integer; EntryId,EntryType:string;
  begin
    EntryId:=Removed.Get('id','');
    EntryType:=Removed.Get('type','');
    Result:=EntryId;
    if (EntryId='') or (EntryType='') then Exit;
    Previous:=Row.Find('previousContent');
    if not (Previous is TJSONObject) then Exit;
    History:=TJSONObject(Previous).Find('records');
    if not (History is TJSONArray) then Exit;
    for J:=0 to History.Count-1 do
    begin
      Candidate:=History.Items[J];
      if not (Candidate is TJSONObject) or (TJSONObject(Candidate).Get('id','')<>EntryId) or
        (TJSONObject(Candidate).Get('type','')<>EntryType) then Continue;
      Snapshot:=TJSONObject(Candidate).Find('document');
      if Snapshot is TJSONObject then Result:=TJSONObject(Snapshot).Get('name',EntryId);
      Exit;
    end;
  end;
  procedure AddDetail(const Text: string);
  begin
    if Text = '' then Exit;
    if Item <> '' then Item := Item + ' '#$E2#$80#$94' ';
    Item := Item + Text;
  end;
begin
  Result := '';
  if Values = nil then Exit;
  Data := Values.Find('records');
  if not (Data is TJSONArray) then Exit;
  Records := TJSONArray(Data);
  for I := 0 to Records.Count - 1 do
  begin
    Entry := Records.Items[I];
    Data := nil;
    if Entry is TJSONObject then Data := TJSONObject(Entry).Find('document');
    Item := '';
    if Data is TJSONObject then
    begin
      Document := TJSONObject(Data);
      Name := Document.Get('name', '');
      if Name = '' then Name := Document.Get('_id', '');
      AddDetail(Name);
      AddDetail(Document.Get('state', ''));
      Detail := Document.Find('scrum');
      if (Detail <> nil) and (Detail.JSONType <> jtNull) then AddDetail(Detail.AsJSON);
    end
    else if (Data<>nil) and (Data.JSONType=jtNull) and (Entry is TJSONObject) then
    begin
      AddDetail(PreviousName(TJSONObject(Entry)));
      AddDetail(Words.Text('history-change-removed', 'Removed'));
    end;
    if Item = '' then Continue;
    if Result <> '' then Result := Result + '; ';
    Result := Result + Item;
  end;
end;

function HistoryChecklistTextSummary(Entries: TJSONArray; Words: TWLTranslator): string;
var Entry, Value: TJSONData; Item: TJSONObject; I: Integer; Title, Prefix: string;
begin
  Result := '';
  for I := 0 to Entries.Count - 1 do
  begin
    Entry := Entries.Items[I];
    if not (Entry is TJSONObject) then Continue;
    Item := TJSONObject(Entry);
    Title := Item.Get('title', '');
    if Title = '' then Continue;
    Value := Item.Find('value');
    Prefix := '[ ]';
    if Item.Get('lifecycle', False) then
    begin
      if Value is TJSONObject then Prefix := Words.Text('added', 'Added')
      else Prefix := Words.Text('history-change-removed', 'Removed');
    end
    else if (Value is TJSONObject) and TJSONObject(Value).Get('isFinished', False) then Prefix := '[x]';
    if Result <> '' then Result := Result + ', ';
    Result := Result + Prefix + ' ' + Title;
  end;
end;

function HistoryDependencySummary(Db: TWLDb; Entries: TJSONArray; Words: TWLTranslator;
  const UserId, BoardId: string): string;
var Entry: TJSONData; Dependency: TJSONObject; Rows: TWLRows;
  I: Integer; CardId, Relation, Title: string; ReadBoard, ReadAssigned: Boolean;
begin
  if Entries.Count = 0 then Exit('—');
  Result := '';
  ReadBoard := BoardCanRead(Db, UserId, BoardId);
  ReadAssigned := not ReadBoard and AssignedOnlyMember(Db, UserId, BoardId);
  for I := 0 to Entries.Count - 1 do
  begin
    Entry := Entries.Items[I];
    Relation := '';
    if Entry is TJSONString then CardId := Entry.AsString
    else if Entry is TJSONObject then
    begin
      Dependency := TJSONObject(Entry);
      CardId := Dependency.Get('cardId', '');
      Relation := Dependency.Get('type', '');
    end
    else Continue;
    if CardId = '' then Continue;
    Title := CardId;
    if (Pos(#0, CardId + BoardId) = 0) and
      (ReadBoard or (ReadAssigned and CardAssignedTo(Db, UserId, BoardId, CardId))) then
    begin
      Rows := Db.Query('SELECT title FROM cards WHERE id=' + QuotedStr(CardId) +
        ' AND boardId=' + QuotedStr(BoardId) + ' AND deletedAt IS NULL;');
      if (Length(Rows) = 1) and (Rows[0][0] <> '') then Title := Rows[0][0];
    end;
    if Result <> '' then Result := Result + '; ';
    if Relation <> '' then Result := Result + Words.Text('dependency-type-' + Relation, Relation) + ': ';
    Result := Result + Title;
  end;
end;

function HistoryContentSummary(Db: TWLDb; Row, Values: TJSONObject; Words: TWLTranslator;
  const DateFormat, UserId: string): string;
var Value, Document, Item: TJSONData; NumberFormat: TFormatSettings; I: Integer; Lists: TWLRows; ListId, Reason, SourceBoard: string;
  function ArrayItemText(Entry:TJSONData;const Field,BoardId:string):string;
  var Id,Scope:string; Names:TWLRows;
  begin
    if Entry.JSONType<>jtString then Exit(Entry.AsJSON);
    Id:=Entry.AsString;
    Result:=Id;
    if (Id='') or (BoardId='') or (Pos(#0,Id+BoardId)>0) then Exit;
    Scope:='boardId='+QuotedStr(BoardId);
    case Field of
      'labelIds':
        Names:=Db.Query('SELECT COALESCE(NULLIF(name,''''),color) FROM board_labels WHERE '+Scope+' AND id='+QuotedStr(Id)+';');
      'members','assignees','requesters','assigners':
        Names:=Db.Query('SELECT u.username FROM users u WHERE u.id='+QuotedStr(Id)+
          ' AND EXISTS(SELECT 1 FROM board_members WHERE '+Scope+' AND userId=u.id AND isActive=1);');
    else Exit;
    end;
    if (Length(Names)=1) and (Names[0][0]<>'') then Result:=Names[0][0];
  end;
  procedure AppendWipFlag(const Field, Key, Fallback: string);
  var Flag: TJSONData;
  begin
    Flag := TJSONObject(Value).Find(Field);
    if (Flag = nil) or (Flag.JSONType <> jtBoolean) then Exit;
    if Result <> '' then Result := Result + ' '#$C2#$B7' ';
    Result := Result + Words.Text(Key, Fallback) + ': ';
    if Flag.AsBoolean then Result := Result + Words.Text('yes', 'Yes')
    else Result := Result + Words.Text('no', 'No');
  end;
begin
  Result := '';
  if Values = nil then Exit;
  Value := Values.Find('value');
  if Row.Get('entityType', '') = 'card' then
    case Values.Get('field', '') of
      'vote':
        begin
          if Value is TJSONObject then
          begin
            Item := TJSONObject(Value).Find('question');
            if (Item is TJSONString) and (Item.AsString <> '') then Exit(Item.AsString);
          end;
          Exit('—');
        end;
      'poker':
        begin
          if Value is TJSONObject then
          begin
            Item := TJSONObject(Value).Find('estimation');
            if (Item <> nil) and (Item.JSONType = jtNumber) then
            begin
              NumberFormat := DefaultFormatSettings;
              NumberFormat.DecimalSeparator := '.';
              Exit(FloatToStr(Item.AsFloat, NumberFormat));
            end;
          end;
          Exit('—');
        end;
    end;
  if Value <> nil then
  begin
    if Value.JSONType = jtNull then Exit('—');
    if Values.Get('isDate', False) then
    begin
      if Value.JSONType = jtNumber then Exit(HistoryDate(Value, DateFormat));
      Exit('');
    end;
    if Value.JSONType = jtBoolean then
      case Values.Get('field', '') of
        'dueComplete', 'isOvertime', 'isFinished', 'hideCheckedChecklistItems', 'hideAllChecklistItems', 'archived':
          begin
            if Value.AsBoolean then Exit(Words.Text('yes', 'Yes'));
            Exit(Words.Text('no', 'No'));
          end;
      end;
    if (Values.Get('field', '') = 'spentTime') and (Value.JSONType = jtNumber) then
    begin
      NumberFormat := DefaultFormatSettings;
      NumberFormat.DecimalSeparator := '.';
      Exit(FloatToStr(Value.AsFloat, NumberFormat));
    end;
    if (Values.Get('field', '') = 'wipLimit') and (Value is TJSONObject) then
    begin
      Document := TJSONObject(Value).Find('value');
      if (Document <> nil) and (Document.JSONType = jtNumber) then
      begin
        NumberFormat := DefaultFormatSettings;
        NumberFormat.DecimalSeparator := '.';
        Result := FloatToStr(Document.AsFloat, NumberFormat);
      end;
      AppendWipFlag('enabled', 'enable-wip-limit', 'Enable WIP Limit');
      AppendWipFlag('soft', 'soft-wip-limit', 'Soft WIP Limit');
      Exit;
    end;
    if Value.JSONType = jtString then
    begin
      if Values.Get('field', '') = 'color' then
        Exit(Words.Text('color-' + Value.AsString, Value.AsString));
      Exit(Value.AsString);
    end;
    if Value is TJSONArray then
    begin
      if Values.Get('field', '') = 'checklistItemsAsText' then
        Exit(HistoryChecklistTextSummary(TJSONArray(Value), Words));
      if Values.Get('field', '') = 'cardDependencies' then
        Exit(HistoryDependencySummary(Db, TJSONArray(Value), Words, UserId, Row.Get('boardId', '')));
      for I := 0 to TJSONArray(Value).Count - 1 do
      begin
        if I > 0 then Result := Result + ', ';
        Item := TJSONArray(Value).Items[I];
        Result := Result + ArrayItemText(Item,Values.Get('field',''),Row.Get('boardId',''));
      end;
      Exit;
    end;
    Exit(Value.AsJSON);
  end;
  if Row.Get('group', '') = 'position' then
  begin
    Reason := Values.Get('lastMoveReason', '');
    ListId := Values.Get('listId', '');
    SourceBoard := Row.Get('boardId', '');
    if (ListId <> '') and (SourceBoard <> '') and (Values.Get('boardId', SourceBoard) = SourceBoard) and (Pos(#0, ListId + SourceBoard) = 0) then
    begin
      Lists := Db.Query('SELECT title FROM lists WHERE id=' + QuotedStr(ListId) +
        ' AND boardId=' + QuotedStr(SourceBoard) + ';');
      if Length(Lists) = 1 then Result := Lists[0][0];
    end;
    if Result = '' then Result := ListId;
    if Reason <> '' then
    begin
      if Result <> '' then Result := Result + ' '#$E2#$80#$94' ';
      Result := Result + Reason;
    end;
    Exit;
  end;
  Document := Values.Find('document');
  if Document is TJSONObject then
  begin
    Result := TJSONObject(Document).Get('title', '');
    if Result = '' then Result := TJSONObject(Document).Get('text', '');
    if Result = '' then Result := TJSONObject(Document).Get('name', '');
    if Result = '' then Result := TJSONObject(Document).Get('description', '');
    if Result <> '' then Exit;
  end;
  Result := Values.Get('title', '');
  if Result = '' then Result := Values.Get('description', '');
  if Result = '' then Result := Values.Get('text', '');
  if Result = '' then Result := Values.Get('name', '');
  if Result <> '' then Exit;
  if Row.Get('group', '') = 'lifecycle' then
  begin
    Value := Values.Find('deleted');
    if (Value <> nil) and (Value.JSONType = jtBoolean) then
    begin
      if Value.AsBoolean then Exit(Words.Text('history-change-removed', 'Removed'));
      Exit(Words.Text('history-change-restored', 'Restored'));
    end;
  end;
end;

function BoardHistoryContent(const T: TWLTenant; const S: TWLSession; Words: TWLTranslator;
  const BoardId: string; MemberView: Boolean; Query: TStrings; out Content: string): Integer;
var Board: TWLRows; Args, Rows, Contributors: TJSONArray; Options, Data, Row, Values: TJSONObject;
  ChecklistEntries: TChecklistTextEntries;
  Reply: TJSONData; Answer, Route, CardId, ListId, LaneId, ScopeKind, ScopeId, ScopeFields, Who, Search, Group, Label_, Summary, When_, Back, Name, DateFormat, GroupLabel, GroupOption, RowField, RowGroup, BackTitle: string;
  I, PageNumber, PageCount, Size: Integer;
  CanRestoreCard, CanRestoreRule, CanRestoreList, ShowRestore: Boolean;
  RowBoard: string;
  procedure RestorePermissions(const Id: string);
  begin
    CanRestoreList := BoardCanWrite(T.Db, S.UserId, Id);
    CanRestoreCard := CanRestoreList or
      (Length(T.Db.Query('SELECT 1 FROM board_members WHERE boardId=' + QuotedStr(Id) +
        ' AND userId=' + QuotedStr(S.UserId) + ' AND isActive=1 AND isNormalAssignedOnly=1;')) = 1);
    CanRestoreRule := BoardCanAdmin(T.Db, S.UserId, Id);
  end;
  function LinkTo(const Contributor: string; Number: Integer): string;
  begin
    if MemberView then Exit(HtmlAttr(Route + '?q=' + HTTPEncode(Search) + '&group=' + HTTPEncode(Group) + '&page=' + IntToStr(Number)));
    Result := HtmlAttr(Route + '?card=' + HTTPEncode(CardId) + '&list=' + HTTPEncode(ListId) +
      '&swimlane=' + HTTPEncode(LaneId) + '&user=' + HTTPEncode(Contributor) +
      '&q=' + HTTPEncode(Search) + '&group=' + HTTPEncode(Group) + '&page=' + IntToStr(Number));
  end;
begin
  Content := '';
  Search := Query.Values['q'];
  Group := Query.Values['group'];
  if MemberView then
  begin
    Route := '/profile/history';
    Back := '/';
    BackTitle := Words.Text('all-boards', 'All Boards');
    Who := S.UserId;
  end
  else
  begin
    if (BoardId = '') or (Pos(#0, BoardId) > 0) then Exit(404);
    Board := T.Db.Query('SELECT title,slug FROM boards WHERE id=' + QuotedStr(BoardId) + ' AND archived=0;');
    if Length(Board) <> 1 then Exit(404);
    CardId := Query.Values['card'];
    ListId := Query.Values['list'];
    LaneId := Query.Values['swimlane'];
    if Pos(#0, CardId + ListId + LaneId) > 0 then Exit(404);
    if Ord(CardId <> '') + Ord(ListId <> '') + Ord(LaneId <> '') > 1 then Exit(400);
    ScopeKind := 'board'; ScopeId := BoardId;
    if ListId <> '' then
    begin
      ScopeKind := 'list'; ScopeId := ListId;
      if Length(T.Db.Query('SELECT 1 FROM lists WHERE id=' + QuotedStr(ListId) +
        ' AND boardId=' + QuotedStr(BoardId) + ';')) <> 1 then Exit(404);
    end
    else if LaneId <> '' then
    begin
      ScopeKind := 'swimlane'; ScopeId := LaneId;
      if Length(T.Db.Query('SELECT 1 FROM swimlanes WHERE id=' + QuotedStr(LaneId) +
        ' AND boardId=' + QuotedStr(BoardId) + ';')) <> 1 then Exit(404);
    end;
    if CardId <> '' then
    begin
      ScopeKind := 'card'; ScopeId := CardId;
      if Length(T.Db.Query('SELECT 1 FROM cards WHERE id=' + QuotedStr(CardId) +
        ' AND boardId=' + QuotedStr(BoardId) + ' AND deletedAt IS NULL' +
        IfThen(AssignedOnlyMember(T.Db, S.UserId, BoardId),
          ' AND EXISTS(SELECT 1 FROM card_assignees WHERE cardId=cards.id AND userId=' + QuotedStr(S.UserId) + ')') + ';')) <> 1 then Exit(404);
    end;
    Who := Query.Values['user'];
    Route := '/b/' + HTTPEncode(BoardId) + '/history';
    Back := BoardRoute(BoardId, Board[0][1]);
    if Board[0][1] = 'history' then Back := '/b/' + HTTPEncode(BoardId);
    BackTitle := Board[0][0];
  end;
  Args := TJSONArray.Create;
  try
    Options := TJSONObject.Create(['scope', ScopeKind, 'scopeId', ScopeId, 'userId', Who, 'search', Search, 'group', Group,
      'page', StrToIntDef(Query.Values['page'], 1)]);
    Args.Add(Options);
    Result := HistoryMethod(T, S.UserId, 'changeHistory.page', Args, Answer);
  finally Args.Free; end;
  if Result <> 200 then Exit;
  if CardId <> '' then Back := CardRoute(BoardId, Board[0][1], CardId);
  Reply := GetJSON(Answer);
  try
    Data := TJSONObject(Reply).Objects['result'];
    Rows := Data.Arrays['rows'];
    Contributors := Data.Arrays['contributors'];
    PageNumber := Data.Integers['page'];
    Size := Data.Integers['pageSize'];
    PageCount := Max(1, (Data.Integers['total'] + Size - 1) div Size);
    DateFormat := ViewDateFor(T.Db, S.UserId, BoardId);
    if not MemberView then RestorePermissions(BoardId);
    ShowRestore := MemberView or CanRestoreCard or CanRestoreRule;
    Label_ := Words.Text('history', 'History');
    Content := '<div class="history-table" data-error="' + HtmlAttr(Words.Text('error', 'Error')) +
      '"><div class="history-header"><a class="js-history-back" href="' +
      HtmlAttr(Back) + '">&larr; ' + E(BackTitle) + '</a><h2>' + E(Label_) + '</h2></div>';
    if not MemberView then
    begin
      Content := Content + '<nav class="history-nav"><a class="history-nav-item js-history-all' +
        IfThen(Who = '', ' is-active') + '" href="' + LinkTo('', 1) + '">' + E(Label_) + '</a>';
      for I := 0 to Contributors.Count - 1 do
      begin
        Row := Contributors.Objects[I];
        Name := Row.Get('userId', '');
        if Name = '' then Continue;
        Content := Content + '<a class="history-nav-item js-history-contributor' + IfThen(Name = Who, ' is-active') +
          '" data-user-id="' + HtmlAttr(Name) + '" href="' + LinkTo(Name, 1) + '">' + E(UserName(T.Db, Name)) +
          ' <span class="history-nav-count">' + IntToStr(Row.Integers['count']) + '</span></a>';
      end;
      Content := Content + '</nav>';
    end;
    Label_ := Words.Text('search', 'Search');
    ScopeFields := '';
    if not MemberView then
      ScopeFields := '<input type="hidden" name="card" value="' + HtmlAttr(CardId) +
        '"><input type="hidden" name="list" value="' + HtmlAttr(ListId) +
        '"><input type="hidden" name="swimlane" value="' + HtmlAttr(LaneId) +
        '"><input type="hidden" name="user" value="' + HtmlAttr(Who) +
        '">';
    Content := Content + '<div class="history-main"><form class="history-controls" method="get" action="' +
      HtmlAttr(Route) + '">' + ScopeFields + '<input class="js-history-search" type="search" name="q" value="' + HtmlAttr(Search) + '" aria-label="' +
      HtmlAttr(Label_) + '"><select class="js-history-group" name="group" aria-label="' +
      HtmlAttr(Words.Text('filter','Filter')) + '"><option value="">' + E(Words.Text('filter','Filter')) + '</option>';
    for GroupOption in HistoryGroups do
      Content := Content + '<option value="' + HtmlAttr(GroupOption) + '"' + IfThen(Group=GroupOption,' selected') +
        '>' + E(HistoryGroupLabel(Words,GroupOption)) + '</option>';
    Content := Content + '</select><button type="submit">' + E(Words.Text('apply','Apply')) +
      '</button></form><div class="history-pagination">';
    if PageNumber > 1 then Content := Content + '<a class="js-history-prev" href="' + LinkTo(Who, PageNumber - 1) + '">&lt;</a> ';
    Content := Content + '<span class="history-page">' + IntToStr(PageNumber) + ' / ' + IntToStr(PageCount) + '</span>';
    if PageNumber < PageCount then Content := Content + ' <a class="js-history-next" href="' + LinkTo(Who, PageNumber + 1) + '">&gt;</a>';
    Content := Content + '</div>';
    if Rows.Count = 0 then
      Content := Content + '<p class="quiet js-history-empty">' + E(Words.Text('no-results', 'No results')) + '</p>'
    else
    begin
      if ShowRestore then
        Content := Content + '<form class="js-history-restore-form" method="post" action="' + HtmlAttr(Route + '/restore') +
          '">' + ScopeFields + '<input type="hidden" name="group" value="' + HtmlAttr(Group) +
          '"><input type="hidden" name="q" value="' + HtmlAttr(Search) +
          '"><input type="hidden" name="page" value="' + IntToStr(PageNumber) + '">';
      Content := Content + '<div class="history-scroll"><table class="history-rows"><thead><tr>' +
        IfThen(ShowRestore, '<th class="history-select"></th>') + '<th>' +
        E(Words.Text('action', 'Action')) + '</th><th>' + E(Words.Text('details', 'Details')) + '</th><th>' +
        E(Words.Text('date', 'Date')) + '</th></tr></thead><tbody>';
      for I := 0 to Rows.Count - 1 do
      begin
        Row := Rows.Objects[I];
        Label_ := Row.Get('changeType', '');
        if Label_ = 'added' then Label_ := Words.Text('added', 'Added')
        else Label_ := Words.Text('history-change-' + Label_, Label_);
        Values := nil;
        if Row.Find('newContent') is TJSONObject then Values := Row.Objects['newContent']
        else if Row.Find('previousContent') is TJSONObject then Values := Row.Objects['previousContent'];
        case Row.Get('entityType', '') of
          'rule': Summary := HistoryRuleSummary(Row, Words);
          'scrum': Summary := HistoryScrumSummary(Row, Values, Words);
        else Summary := HistoryContentSummary(T.Db, Row, Values, Words, DateFormat, S.UserId);
        end;
        RowGroup := Row.Get('group', '');
        RowField := '';
        if Values <> nil then RowField := Values.Get('field', '');
        if (RowGroup = 'dates') and (Row.Get('changeType', '') = 'removed') and
          not (Row.Find('newContent') is TJSONObject) then
          case RowField of
            'receivedAt', 'startAt', 'dueAt', 'endAt': Summary := #$E2#$80#$94;
          end;
        GroupLabel := HistoryGroupLabel(Words, RowGroup);
        if Values <> nil then
          case RowField of
            'color':
              case Row.Get('entityType', '') of
                'card': GroupLabel := Words.Text('card-settings-card-color', 'Card color');
                'list': GroupLabel := Words.Text('list', 'List');
                'swimlane': GroupLabel := Words.Text('swimlane', 'Swimlane');
              end;
            'receivedAt', 'startAt', 'dueAt', 'endAt':
              if Row.Get('entityType', '') = 'card' then
                case Values.Get('field', '') of
                  'receivedAt': GroupLabel := Words.Text('card-received', 'Received');
                  'startAt': GroupLabel := Words.Text('card-start', 'Start');
                  'dueAt': GroupLabel := Words.Text('card-due', 'Due');
                  'endAt': GroupLabel := Words.Text('card-end', 'End');
                end;
            'archived':
              if Row.Get('group', '') = 'lifecycle' then
                GroupLabel := Words.Text('archived', 'Archived');
            'requesters':
              if Row.Get('entityType', '') = 'card' then
                GroupLabel := Words.Text('requested-by', 'Requested By');
            'assigners':
              if Row.Get('entityType', '') = 'card' then
                GroupLabel := Words.Text('assigned-by', 'Assigned By');
            'vote':
              if Row.Get('entityType', '') = 'card' then
                GroupLabel := Words.Text('voting', 'Voting');
            'poker':
              if Row.Get('entityType', '') = 'card' then
                GroupLabel := Words.Text('poker-question', 'Planning Poker');
            'wipLimit':
              if Row.Get('entityType', '') = 'list' then
                GroupLabel := Words.Text('edit-wip-limit', 'Edit WIP Limit');
            'spentTime':
              if Row.Get('entityType', '') = 'card' then
                GroupLabel := Words.Text('spent-time-hours', 'Spent time (hours)');
            'isOvertime':
              if Row.Get('entityType', '') = 'card' then
                GroupLabel := Words.Text('overtime', 'Overtime');
            'isFinished':
              if Row.Get('entityType', '') = 'checklistItem' then
                GroupLabel := Words.Text('completed', 'Completed');
            'hideCheckedChecklistItems', 'hideAllChecklistItems':
              if Row.Get('entityType', '') = 'checklist' then
                GroupLabel := Words.Text(Values.Get('field', ''), GroupLabel);
            'dueComplete':
              if Row.Get('entityType', '') = 'card' then
                GroupLabel := Words.Text('due-complete', 'Due complete');
          end;
        When_ := HistoryDate(Row.Find('createdAt'), DateFormat);
        Content := Content + '<tr class="js-history-row" data-id="' + HtmlAttr(Row.Get('_id', '')) +
          '">';
        if ShowRestore then
        begin
          if MemberView then
          begin
            RowBoard := Row.Get('boardId', '');
            RestorePermissions(RowBoard);
          end;
          Content := Content + '<td class="history-select">';
          if (CanRestoreCard and (Row.Get('entityType','')='attachment') and
            (((RowGroup='lifecycle') and (Row.Get('changeType','')='removed')) or
             ((RowGroup='attachments') and (RowField='name')))) or
            (CanRestoreList and (Row.Get('entityType', '') = 'comment') and
            (RowGroup = 'comments') and
            (((RowField = 'text') and
              (CanRestoreRule or (Length(T.Db.Query('SELECT 1 FROM card_comments WHERE id=' +
                QuotedStr(Row.Get('entityId','')) + ' AND boardId=' + QuotedStr(Row.Get('boardId','')) +
                ' AND userId=' + QuotedStr(S.UserId) + ';')) = 1))) or
              ((Row.Get('changeType','')='removed') and (Values<>nil) and (Values.Find('document') is TJSONObject) and
                (CanRestoreRule or (Values.Objects['document'].Get('userId','')=S.UserId))))) or
            (CanRestoreList and (Row.Get('entityType', '') = 'checklist') and
            (RowGroup = 'checklists') and
            ((RowField = 'title') or (RowField = 'hideCheckedChecklistItems') or (RowField = 'hideAllChecklistItems') or
             ((RowField = ChecklistTextHistoryField) and ReadChecklistTextEntries(Values, Row.Get('boardId', ''),
               Row.Get('cardId', ''), Row.Get('entityId', ''), ChecklistEntries)))) or
            (CanRestoreList and (Row.Get('entityType', '') = 'checklistItem') and
            (RowGroup = 'checklists') and ((RowField = 'title') or (RowField = 'isFinished'))) or
            (CanRestoreRule and (Row.Get('entityType', '') = 'scrum') and (RowGroup = 'scrum')) or
            (CanRestoreRule and (Row.Get('entityType', '') = 'rule')) or
            (CanRestoreList and ((Row.Get('entityType','')='list') or (Row.Get('entityType','')='swimlane')) and
              (RowGroup='lifecycle') and (RowField='archived')) or
            (CanRestoreList and (Row.Get('entityType', '') = 'swimlane') and
              (RowGroup = 'title') and ((RowField = 'title') or (RowField = 'color'))) or
            (CanRestoreList and (Row.Get('entityType', '') = 'list') and
              (((RowGroup = 'title') and ((RowField = 'title') or (RowField = 'color') or
                ((RowField = 'wipLimit') and CanRestoreRule))) or
                ((RowGroup = 'lifecycle') and (Row.Get('changeType', '') = 'removed')))) or
            (CanRestoreList and (Row.Get('entityType', '') = 'card') and
              (((RowField = RowGroup) and ((RowGroup = 'members') or (RowGroup = 'assignees'))) or
                ((RowField = 'requesters') and (RowGroup = 'members') and
                  BoardCanEditCardText(T.Db, S.UserId, Row.Get('boardId', '')) and BoardAllows(T.Db, Row.Get('boardId', ''), 'allowsRequestedBy')) or
                ((RowField = 'assigners') and (RowGroup = 'assignees') and
                  BoardCanEditCardText(T.Db, S.UserId, Row.Get('boardId', '')) and BoardAllows(T.Db, Row.Get('boardId', ''), 'allowsAssignedBy')))) or
            (CanRestoreList and (Row.Get('entityType', '') = 'card') and
              (RowGroup = 'dependencies') and (RowField = 'cardDependencies')) or
            (CanRestoreCard and CanRestoreRule and (Row.Get('entityType', '') = 'card') and
              (RowGroup = 'customFields') and (RowField = 'customFields')) or
            (CanRestoreCard and (Row.Get('entityType', '') = 'card') and
              ((RowField = 'title') or (RowField = 'description') or
                ((RowGroup = 'title') and (RowField = 'color')) or
                ((RowGroup = 'lifecycle') and (RowField = 'archived')) or
                ((RowGroup = 'labels') and (RowField = 'labelIds')) or
                ((RowGroup = 'dates') and CardHistoryDateField(RowField)))) then
            Content := Content + '<input class="js-history-select" type="checkbox" name="id" value="' +
              HtmlAttr(Row.Get('_id', '')) + '" data-id="' + HtmlAttr(Row.Get('_id', '')) +
              '" aria-label="' + HtmlAttr(Label_) + '">';
          Content := Content + '</td>';
        end;
        Content := Content + '<td class="history-change-type">' + E(Label_) +
          IfThen(GroupLabel <> '', ' <span class="history-group quiet">' + E(GroupLabel) + '</span>') +
          '</td><td class="history-content">' + E(Summary) + '</td><td class="history-when">' + E(When_) +
          '</td></tr>';
      end;
      Content := Content + '</tbody></table></div>';
      if ShowRestore then
        Content := Content + '<button class="js-history-restore primary" type="submit">' +
          E(Words.Text('restore', 'Restore')) + '</button></form>';
    end;
    Content := Content + '</div></div>';
  finally Reply.Free; end;
end;

function ServeHtml5(Request: TRequest; Response: TResponse): Boolean;
var T: TWLTenant; S: TWLSession; Language: TWLLanguage; Words: TWLTranslator;
  Path, Title, BoardTitle, Content, Section, Verified, LoginToken, HistoryBoard: string; Found, SignedIn, AnonymizeRules: Boolean;
  RulesPayload, RulesWorkflow:TJSONObject;
  Parts: TStringArray; Code: Integer;
  procedure Send(Code: Integer; const Html: string);
  begin
    Response.Code := Code;
    Response.ContentType := 'text/html; charset=utf-8';
    Response.SetCustomHeader('Cache-Control', 'no-store');
    Response.Content := Html;
    Response.ContentLength := Length(Response.Content);
    SendResponse(Response);
  end;
begin
  ReadBoardView(Request);
  Result := False;
  if Request.Method <> 'GET' then Exit;
  Path := Request.PathInfo;
  // weddy.js's refreshUser: GET /api/user, same-origin, with the login cookie
  // and no bearer token - the signed-in user, read only. Every other /api/
  // route keeps the REST API's bearer token.
  // weddy.js's look at its session every few seconds: 401 once it is gone.
  if Path = '/_session' then
  begin
    if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
    Result := True;
    if Html5User(T.Db, Request, S) then SendJsonAnswer(Response, 200, '{}')
    else SendJsonAnswer(Response, 401, '{"error":"Unauthorized"}');
    Exit;
  end;
  if (Path = '/api/user') and (Request.Authorization = '') and (Request.CookieFields.Values[LOGIN_COOKIE] <> '') then
  begin
    if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
    Result := True;
    if not Html5User(T.Db, Request, S) then
    begin SendJsonAnswer(Response, 401, '{"error":"Unauthorized"}'); Exit; end;
    SendJsonAnswer(Response, 200, UserJson(T.Db, S.UserId));
    Exit;
  end;
  // /cfs/files/attachments/:id is WeKan's older address of the same file.
  if (Copy(Path, 1, 25) = '/cdn/storage/attachments/') or (Copy(Path, 1, 23) = '/cfs/files/attachments/') then
  begin
    Result := ServeAttachmentFile(Request, Response, Path);
    Exit;
  end;
  if Copy(Path, 1, 21) = '/cdn/storage/avatars/' then
  begin
    Result := ServeAvatarFile(Request, Response, Path);
    Exit;
  end;
  // An address's verification link: verified and signed in, or to sign-in.
  if Copy(Path, 1, 14) = '/verify-email/' then
  begin
    if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
    Result := True;
    if VerifyEmailToken(T.Db, Copy(Path, 15, MaxInt), Verified, LoginToken) and (LoginToken <> '') then
      Html5SignedIn(Response, LoginToken)
    else
    begin
      Response.Code := 302;
      Response.SetCustomHeader('Location', '/sign-in');
      SendResponse(Response);
    end;
    Exit;
  end;
  // The root arrives as an empty PathInfo.
  if Path = '' then Path := '/';
  HistoryBoard := '';
  Parts := PathParts(Path);
  if (Length(Parts) = 3) and (Parts[0] = 'b') and (Parts[2] = 'history') then HistoryBoard := Parts[1];
  if not ((HistoryBoard <> '') or (Path = '/profile/history') or (Path = '/') or (Path = '/sign-in') or (Path = '/register') or (Path = '/board') or (Path = '/board/card') or
    (Path = '/allboards') or (Copy(Path, 1, 11) = '/allboards/') or (Path = '/global-search') or (Path = '/people') or (Path = '/admin/people') or
    (Path = '/board/rules') or (Path = '/board/rules/export') or (Path = '/admin/problems/security-report') or (Path = '/admin/problems/recovery') or
    (Path = '/admin/problems/password-length') or (Path = '/admin/settings/appearance') or (Path = '/admin/settings/visibility') or (Path = '/admin/settings/security') or
    (Path = '/profile/password') or (Path = '/language/popup')) then Exit;
  // A session in the URL is the HTML4 view's: that page keeps its own view.
  if Request.QueryFields.Values['sessionId'] <> '' then Exit;
  if not (ResolveTenant(Request, T) and TenantOpen(T)) then Exit;
  Result := True;
  SignedIn := Html5User(T.Db, Request, S);
  Language := ViewerLanguage(T.Db, S, Request);
  Words := TWLTranslator.Create(Language);
  try
    if Path = '/sign-in' then
    begin
      Send(200, Page(Request, Language, Words, Default(TWLSession), Words.Text('log-in', 'Log In'), '',
        SignInContent(Words, '', '', SiteLogo(T.Db, 'customLoginLogoImageUrl'))));
      Exit;
    end;
    if Path = '/register' then
    begin
      Words.Free;
      Words := nil;
      Html5SignUpPage(Request, Response, 200, '', '', '', '');
      Exit;
    end;
    // A public board is anybody's to read (#3249, WeKan's
    // readableWithoutMembership); every other page wants a sign-in.
    if not SignedIn and not (((Path = '/board') or (Path = '/board/card')) and
      BoardCanRead(T.Db, '', Request.QueryFields.Values['id'])) then
    begin
      Response.Code := 302;
      Response.SetCustomHeader('Location', '/sign-in');
      SendResponse(Response);
      Exit;
    end;
    if Path = '/language/popup' then
    begin
      Send(200, LanguagePopup(Words, Language));
      Exit;
    end;
    // A password shorter than an enforced minimum is changed first: every
    // other page is that request (WeKan's passwordChangeRequired).
    if (Path <> '/profile/password') and PasswordChangeRequired(T.Db, S.UserId) then
    begin
      Send(200, Page(Request, Language, Words, S, Words.Text('password-change-required-title', 'Change your password'), '',
        PasswordChangeRequiredContent(T.Db, Words)));
      Exit;
    end;
    if Path = '/global-search' then
    begin
      if Request.QueryFields.Values['archiveCard'] <> '' then
      begin
        Content := ArchivedSearchCardContent(T.Db, Words, S.UserId, Request.QueryFields.Values['archiveBoard'],
          Request.QueryFields.Values['archiveCard'], SearchTerm(Request.QueryFields.Values['q']),
          Min(Max(StrToIntDef(Request.QueryFields.Values['page'], 1), 1), 100000), Title);
        if Content = '' then
        begin
          Title := Words.Text('card-not-found', 'Card not found');
          Send(404, Page(Request, Language, Words, S, Title, '', '<h1>' + E(Title) + '</h1>'));
        end
        else Send(200, Page(Request, Language, Words, S, Title, '', Content));
        Exit;
      end;
      Title := Words.Text('globalSearch-title', 'Search All Boards');
      Content := GlobalSearchContent(T.Db, Words, S.UserId, Request.QueryFields.Values['q'],
        Min(Max(StrToIntDef(Request.QueryFields.Values['page'], 1), 1), 100000));
      Send(200, Page(Request, Language, Words, S, Title, '', Content));
      Exit;
    end;
    // Admin Panel / Problems / Password length (wlprob), a site admin's.
    if Path = '/admin/problems/password-length' then
    begin
      if not IsSiteAdmin(T.Db, S.UserId) then
        Send(404, Page(Request, Language, Words, S, Words.Text('error-notAuthorized', 'You are not authorized to view this page.'), '',
          '<div class="big-message quiet"><h1>' + E(Words.Text('error-notAuthorized', 'You are not authorized to view this page.')) + '</h1></div>'))
      else
        Send(200, Page(Request, Language, Words, S, Words.Text('password-length-report-title', 'Password length'), '',
          PasswordLengthContent(T.Db, Words, Language.Tag, Request.QueryFields),
          AdminQuickAccess(Words, Words.Text('problems', 'Problems'), Words.Text('password-length-report-title', 'Password length'))));
      Exit;
    end;
    if Path='/admin/settings/security' then
    begin
      if not IsSiteAdmin(T.Db,S.UserId) then Send(404,Page(Request,Language,Words,S,'','',''))
      else Send(200, Page(Request, Language, Words, S, Words.Text('disable-all-import', 'Disable all import'), '',
        ImportSecurityContent(T.Db, Words), AdminQuickAccess(Words, Words.Text('settings', 'Settings'),
          Words.Text('features-security', 'Security'))));
      Exit;
    end;
    // Admin Panel / Settings / Appearance, a site admin's.
    if (Path = '/admin/settings/appearance') or (Path = '/admin/settings/visibility') then
    begin
      if not IsSiteAdmin(T.Db, S.UserId) then
        Send(404, Page(Request, Language, Words, S, Words.Text('error-notAuthorized', 'You are not authorized to view this page.'), '',
          '<div class="big-message quiet"><h1>' + E(Words.Text('error-notAuthorized', 'You are not authorized to view this page.')) + '</h1></div>'))
      else
        Send(200, Page(Request, Language, Words, S, Words.Text('layout', 'Layout'), '', AppearanceContent(T.Db, Words),
          AdminQuickAccess(Words, Words.Text('settings', 'Settings'), Words.Text('appearance', 'Appearance'))));
      Exit;
    end;
    if Path = '/profile/password' then
    begin
      Send(200, Page(Request, Language, Words, S, Words.Text('changePasswordPopup-title', 'Change Password'), '',
        ChangePasswordContent(T.Db, Words, Request.QueryFields.Values['error'])));
      Exit;
    end;
    // Admin Panel / Problems / Security Report (wlprob), a site admin's.
    if Path = '/admin/problems/recovery' then
    begin
      if not IsSiteAdmin(T.Db,S.UserId) then Send(404,Page(Request,Language,Words,S,'', '', ''))
      else Send(200, Page(Request, Language, Words, S, Words.Text('recoveryReportTitle', 'Recovery'), '',
        ImportRecoveryContent(T.Db, Words), AdminQuickAccess(Words, Words.Text('problems', 'Problems'), Words.Text('recoveryReportTitle', 'Recovery'))));
      Exit;
    end;
    if Path = '/admin/problems/security-report' then
    begin
      if not IsSiteAdmin(T.Db, S.UserId) then
        Send(404, Page(Request, Language, Words, S, Words.Text('error-notAuthorized', 'You are not authorized to view this page.'), '',
          '<div class="big-message quiet"><h1>' + E(Words.Text('error-notAuthorized', 'You are not authorized to view this page.')) + '</h1></div>'))
      else
        Send(200, Page(Request, Language, Words, S, Words.Text('securityReportTitle', 'Security Report'), '',
          SecurityReportContent(T.Db, Words, Language.Tag, Request.QueryFields.Values['q'],
            StrToIntDef(Request.QueryFields.Values['page'], 1)),
          AdminQuickAccess(Words, Words.Text('problems', 'Problems'), Words.Text('securityReportTitle', 'Security Report'))));
      Exit;
    end;
    if (Path = '/people') or (Path = '/admin/people') then
    begin
      if not IsSiteAdmin(T.Db, S.UserId) then
        Send(404, Page(Request, Language, Words, S, Words.Text('error-notAuthorized', 'You are not authorized to view this page.'), '',
          '<div class="big-message quiet"><h1>' + E(Words.Text('error-notAuthorized', 'You are not authorized to view this page.')) + '</h1></div>'))
      else
        Send(200, Page(Request, Language, Words, S, Words.Text('people', 'People'), '',
          PeopleContent(T.Db, S, Words, Request.QueryFields.Values['error'])));
      Exit;
    end;
    if (Path = '/') or (Path = '/allboards') or (Copy(Path, 1, 11) = '/allboards/') then
    begin
      Section := Copy(Path, 12, MaxInt);
      if Pos('/', Section) > 0 then Section := Copy(Section, 1, Pos('/', Section) - 1);
      Send(200, Page(Request, Language, Words, S, Words.Text('all-boards', 'All Boards'), '',
        BoardsContent(T.Db, S, Words, Section)));
      Exit;
    end;
    // The Rules page's downloads: the rules as JSON or CSV, the board as a
    // Wrike workflow (wlrules).
    if Path = '/board/rules/export' then
    begin
      if not NativeExportPolicy(T.Db,Response,AnonymizeRules) then Exit;
      if RulesExport(T.Db, S.UserId, Request.QueryFields.Values['id'], Request.QueryFields.Values['format'],
        Request.QueryFields.Values['ids'], Content, Section, Title, AnonymizeRules) then
      begin
        if AnonymizeRules and (Request.QueryFields.Values['format']='wrike') then
        begin
          RulesPayload:=ReadRestBoardExport(T,S.UserId,Request.QueryFields.Values['id'],False);
          if RulesPayload=nil then begin Send(403,'Board export forbidden'); Exit; end;
          try
            RulesWorkflow:=TJSONObject(GetJSON(Content));
            try
              AnonymizeBoardUsers(RulesPayload,RulesWorkflow);
              Content:=RulesWorkflow.FormatJSON([],2);
            finally RulesWorkflow.Free; end;
          finally RulesPayload.Free; end;
        end;
        Response.Code := 200;
        Response.ContentType := Section;
        Response.SetCustomHeader('Content-Disposition', 'attachment; filename="' + Title + '"');
        Response.SetCustomHeader('Cache-Control', 'no-store');
        Response.ContentStream := TStringStream.Create(Content);
        try
          Response.ContentLength := Response.ContentStream.Size;
          SendResponse(Response);
        finally
          Response.ContentStream.Free;
          Response.ContentStream := nil;
        end;
      end
      else
        Send(404, Page(Request, Language, Words, S, Words.Text('board-not-found', 'Board not found'), '', NotFoundContent(Words)));
      Exit;
    end;
    if (HistoryBoard <> '') or (Path = '/profile/history') then
    begin
      Code := 500;
      if T.Db.BeginRead then
      try
        Code := BoardHistoryContent(T, S, Words, HistoryBoard, Path = '/profile/history', Request.QueryFields, Content);
      finally T.Db.EndRead; end;
      if Code <> 200 then Content := NotFoundContent(Words);
      Send(Code, Page(Request, Language, Words, S, Words.Text('history', 'History'), '', Content));
      Exit;
    end;
    // WeKan's rulesMain: the board's Rules page (wlrules).
    if Path = '/board/rules' then
    begin
      Content := '';
      if T.Db.BeginRead then
      try
        Content := RulesPageContent(T.Db, S.UserId, Request.QueryFields.Values['id'], Request.QueryFields.Values['view'], Words,
          Language.Tag, BoardTitle);
      finally
        T.Db.EndRead;
      end;
      if Content = '' then
        Send(404, Page(Request, Language, Words, S, Words.Text('board-not-found', 'Board not found'), '', NotFoundContent(Words)))
      else
        Send(200, Page(Request, Language, Words, S, Words.Text('rules', 'Rules'), '', Content));
      Exit;
    end;
    Content := '';
    Found := False;
    if T.Db.BeginRead then
    try
      Content := BoardContent(T.Db, S, Words, Request.QueryFields.Values['id'],
        IfThen(Path = '/board/card', Request.QueryFields.Values['card'], ''), BoardTitle, Found, Request.QueryFields);
    finally
      T.Db.EndRead;
    end;
    if not Found then
    begin
      Send(404, Page(Request, Language, Words, S, Words.Text('board-not-found', 'Board not found'), '', NotFoundContent(Words)));
      Exit;
    end;
    Title := BoardTitle;
    Send(200, Page(Request, Language, Words, S, Title, BoardTitle, Content,
      BoardQuickAccess(T.Db, Words, S, Request.QueryFields.Values['id'], BoardTitle)));
  finally
    Words.Free;
  end;
end;

procedure Html5SignInFailed(Request: TRequest; Response: TResponse; const Username: string);
var Language: TWLLanguage; Words: TWLTranslator; T: TWLTenant; Logo: string;
begin
  Language := ViewerLanguage(nil, Default(TWLSession), Request);
  Logo := '';
  if ResolveTenant(Request, T) and TenantOpen(T) then Logo := SiteLogo(T.Db, 'customLoginLogoImageUrl');
  Words := TWLTranslator.Create(Language);
  try
    SendPage(Response, 403, Page(Request, Language, Words, Default(TWLSession), Words.Text('log-in', 'Log In'), '',
      SignInContent(Words, Words.Text('error-ldap-login', 'An error occurred while trying to login'), Username, Logo)));
  finally
    Words.Free;
  end;
end;

procedure Html5ExternalImport(Request: TRequest; Response: TResponse);
var T: TWLTenant; S: TWLSession; Language: TWLLanguage; Words: TWLTranslator; Title, Source, FormatName, Instruction: string;

  function CsvMappingForm:string;
  const Fields:array[0..19] of string=('title','description','list','swimlane','owner','members','assignees','labels',
    'receivedAt','startAt','dueAt','endAt','createdAt','modifiedAt','requestedBy','assignedBy','parentCard','spentTime','isOvertime','archived');
    Keys:array[0..19] of string=('title','description','list','swimlane','owner','members','assignee','labels',
    'card-received','card-start','card-due','card-end','createdAt','last-modified-at','requested-by','assigned-by','parent-card','spent-time-hours','overtime-hours','archived');
  var K:Integer;
  begin
    Result:='<form class="js-csv-mapping" hidden><h2>'+E(Words.Text('csv-mapping-title','Which column is which?'))+'</h2><p>'+
      E(Words.Text('csv-mapping-description','Choose the column for each card field.'))+'</p>'+
      '<p class="js-csv-mapping-boards" hidden>'+E(Words.Text('csv-mapping-boards','Each sheet becomes its own board:'))+
      ' <span></span></p><p class="js-csv-mapping-skipped" hidden>'+
      E(Words.Text('csv-mapping-skipped-sheets','Sheets that are not imported:'))+' <span></span></p>';
    for K:=Low(Fields) to High(Fields) do
      Result:=Result+'<p><label for="csv-map-'+Fields[K]+'">'+E(Words.Text(Keys[K],Fields[K]))+'</label>'+
        '<select id="csv-map-'+Fields[K]+'" data-field="'+Fields[K]+'"><option value="">'+
        E(Words.Text('csv-mapping-not-in-file','(not in the file)'))+'</option></select></p>';
    Result:=Result+'<div class="js-csv-mapping-list-missing"><p>'+
      E(Words.Text('csv-mapping-list-missing','Choose a list or type its name.'))+'</p><label>'+
      E(Words.Text('csv-mapping-list-name','List for every card'))+'<input class="js-csv-map-list-name" maxlength="255" value="'+
      HtmlAttr(Words.Text('scrum-category-todo','To Do'))+'"></label></div>'+
      '<fieldset class="js-csv-extra-fields"><legend>'+E(Words.Text('csv-mapping-custom-fields','Other columns to import as text custom fields'))+'</legend></fieldset>'+
      IfThen((Source='csv') or (Source='excel'),'<fieldset><select class="js-csv-people-mode" aria-label="'+
        HtmlAttr(Words.Text('members','Members'))+'"><option value=""></option>'+
        '<option value="map">'+E(Words.Text('import-members-mode-map','Choose an existing user for each of them'))+'</option>'+
        '<option value="me">'+E(Words.Text('import-members-mode-me','Make them all me'))+'</option>'+
        '<option value="placeholder">'+E(Words.Text('import-members-mode-placeholder','Keep them as placeholder users'))+
        '</option></select><div class="js-csv-people-fields"></div></fieldset>','')+
      '<p class="js-csv-mapping-error warning" role="alert" data-title-required="'+
      HtmlAttr(Words.Text('csv-mapping-title-required','Choose the title column.'))+'" data-list-required="'+
      HtmlAttr(Words.Text('csv-mapping-list-required','Type the name of the list every card goes into, or choose the column that holds the list.'))+
      '" data-import-failed="'+HtmlAttr(Words.Text('import-scoped-failed','Import failed'))+'" hidden></p>'+
      '<button type="submit" class="primary js-csv-mapping-import">'+E(Words.Text('import','Import'))+'</button></form>';
  end;
begin
  if not ResolveTenant(Request,T) or not TenantOpen(T) then begin SendPage(Response,404,''); Exit; end;
  if not Html5User(T.Db,Request,S) then begin SendPage(Response,401,''); Exit; end;
  Language:=ViewerLanguage(T.Db,S,Request);
  Words:=TWLTranslator.Create(Language);
  try
    Source:=Copy(Request.PathInfo,Length('/import/')+1,MaxInt);
    case Source of
      'deck': FormatName:='Nextcloud Deck';
      'github': FormatName:='GitHub';
      'gitlab': FormatName:='GitLab';
      'gitea': FormatName:='Gitea';
      'forgejo': FormatName:='Forgejo';
      'kanboard': FormatName:='Kanboard';
      'asana': FormatName:='Asana';
      'openproject': FormatName:='OpenProject';
      'zenkit': FormatName:='Zenkit';
      'jira': FormatName:='Jira';
      'kanri': FormatName:='Kanri';
      'markdown': FormatName:='Markdown';
      'wekan': FormatName:='WeKan';
      'trello': FormatName:='Trello';
      'pivotal': FormatName:='Pivotal Tracker';
      'redmine': FormatName:='Redmine';
      'tasksorg': FormatName:='Tasks.org';
      'superproductivity': FormatName:='Super Productivity';
      'clickup': FormatName:='ClickUp';
      'ticktick': FormatName:='TickTick';
      'linear': FormatName:='Linear';
      'quire': FormatName:='Quire';
      'obsidian': FormatName:='Obsidian Kanban';
      'meistertask': FormatName:='MeisterTask';
      'nullboard': FormatName:='Nullboard';
      'monday': FormatName:='monday.com';
      'wrike': FormatName:='Wrike';
      'teamwork': FormatName:='Teamwork.com';
      'businessmap': FormatName:='Businessmap';
      'opml': FormatName:='OPML';
      'leo': FormatName:='Leo';
      'todotxt': FormatName:='todo.txt';
      'taskwarrior': FormatName:='Taskwarrior';
      'orgmode': FormatName:='Org mode';
      'focalboard': FormatName:='Focalboard';
      'todoist': FormatName:='Todoist';
      'csv': FormatName:='CSV';
      'excel': FormatName:='Excel';
      'planner': FormatName:='Microsoft Planner';
      'vikunja': FormatName:='Vikunja';
      'notion': FormatName:='Notion';
      'azuredevops': FormatName:='Azure DevOps Boards';
      'mslists': FormatName:='Microsoft Lists';
      'plane': FormatName:='Plane';
      'taiga': FormatName:='Taiga';
      else FormatName:='Kanboard';
    end;
    Title:=Words.Text('import-board-c','Import board')+' ('+FormatName+')';
    Instruction:=Words.Text('import-board-instruction-'+Source, FormatName + IfThen((Source='pivotal') or (Source='redmine') or (Source='clickup') or (Source='ticktick') or (Source='linear') or (Source='quire') or (Source='meistertask') or (Source='todoist') or (Source='mslists'),' CSV',IfThen((Source='markdown') or (Source='obsidian'),' Markdown',IfThen((Source='opml') or (Source='leo') or (Source='todotxt') or (Source='orgmode') or (Source='csv') or (Source='excel'),'',' JSON'))));
    if Source='azuredevops' then Instruction:=Words.Text('import-board-instruction-csv',FormatName+' CSV');
    SendPage(Response,200,Page(Request,Language,Words,S,Title,'',
      '<main><h1>'+E(Title)+'</h1><form class="js-external-board-import" data-source="'+Source+'"'+IfThen(Source='trello',' data-trello-mapping="raw"','')+
      ' method="post" action="/api/boards/import?source='+Source+'">' +
      '<label for="import-textarea">' + E(Instruction) + '</label><textarea id="import-textarea"></textarea>' +
      IfThen(MatchStr(Source,['trello','clickup','linear','meistertask','focalboard','todoist','mslists','azuredevops','planner','monday','teamwork','wrike','businessmap','vikunja','notion','pivotal','redmine','quire','zenkit','kanboard','gitlab','github','gitea','forgejo','asana','openproject','deck','jira','plane','taiga']),'<div class="import-members-mode">'+
        '<input type="hidden" class="js-import-members-mode-value" name="membersMode" value="">'+
        '<a href="#" class="js-import-members-mode" data-mode="map"><span class="materialCheckBox"></span> '+
        E(Words.Text('import-members-mode-map','Choose an existing user for each of them'))+'</a>'+
        '<a href="#" class="js-import-members-mode" data-mode="me"><span class="materialCheckBox"></span> '+
        E(Words.Text('import-members-mode-me','Make them all me'))+'</a>'+
        '<a href="#" class="js-import-members-mode" data-mode="placeholder"><span class="materialCheckBox"></span> '+
        E(Words.Text('import-members-mode-placeholder','Keep them as placeholder users with their own names, to map to real users later'))+
        '</a></div>','')+
      IfThen((Source='gitlab') or (Source='jira'),'<label><input type="checkbox" class="js-import-part-toggle" data-field="scrum" checked> '+
        E(Words.Text('scrum-settings','Scrum settings'))+'</label>','')+
      IfThen((Source='monday') or (Source='wrike') or (Source='teamwork') or (Source='businessmap') or (Source='planner'),'<label>'+E(FormatName)+' XLSX<input type="file" class="js-import-file" accept=".xlsx"></label>','')+
      IfThen(Source='excel','<label>'+E(Words.Text('import-file-label','Choose a file'))+
        '<input type="file" class="js-import-file" accept=".xlsx"></label>','')+
      IfThen(Source='csv','<label>'+E(Words.Text('import-file-label','Choose a file'))+
        '<input type="file" class="js-import-file js-csv-import-file" accept=".csv,.tsv,text/csv,text/tab-separated-values"></label>','')+
      IfThen(Source='plane','<label>'+E(Words.Text('import-file-label','Choose a file'))+
        '<input type="file" class="js-import-file" accept=".zip,.json,.csv,.xlsx"></label>','')+
      IfThen((Source='mslists') or (Source='azuredevops'),'<label>'+E(Words.Text('import-file-label','Choose a file'))+
        '<input type="file" class="js-import-file" accept=".csv,text/csv"></label>','')+
      IfThen(Source='notion','<label>'+E(Words.Text('import-file-label','Choose a file'))+
        '<input type="file" class="js-import-file" accept=".zip,.csv,application/zip,text/csv"></label>','')+
      IfThen(Source='vikunja','<label>'+E(Words.Text('import-file-label','Choose a file'))+
        '<input type="file" class="js-import-file" accept=".zip,.json,application/zip,application/json"></label>','')+
      IfThen(Source='trello','<label>Trello ZIP<input type="file" class="js-import-zip-file" accept=".zip,application/zip"></label>','')+
      IfThen(Source='trello','<button type="button" class="js-trello-people">'+
        E(Words.Text('import-map-members','Map members'))+'</button>'+
        '<div class="js-trello-mapping-fields" hidden data-username="'+HtmlAttr(Words.Text('username','Username'))+'"></div>'+
        '<p class="warning js-trello-mapping-error" hidden role="alert">'+
        E(Words.Text('import-scoped-failed','Import failed'))+'</p>','')+
      IfThen(Source='markdown','<label>'+E(Words.Text('import-board-c','Import board'))+
        '<input type="file" class="js-import-many-files" accept=".md,.markdown,.zip" multiple></label>','')+
      IfThen(Source='kanri','<button type="button" class="js-import-split-toggle"><span class="materialCheckBox"></span> '+
        E(Words.Text('import-one-board-per-project','One board per project'))+
        '</button><input type="hidden" class="js-import-split-value">','')+
      '<p class="warning" role="alert" hidden>'+E(Words.Text('import-scoped-failed','Import failed'))+'</p>' +
      IfThen((Source='excel') or (Source='clickup'),'<input type="submit" class="primary js-import-without-mapping" value="'+
        HtmlAttr(Words.Text('import','Import'))+'">','<button class="primary js-import-without-mapping" type="submit">'+
        E(Words.Text('import','Import'))+'</button>')+'</form>'+IfThen(MatchStr(Source,['clickup','linear','meistertask','focalboard','todoist','mslists','azuredevops','planner','monday','teamwork','wrike','businessmap','vikunja','notion','pivotal','redmine','quire','zenkit','kanboard','gitlab','github','gitea','forgejo','asana','openproject','deck','jira','plane','taiga']),'<section class="map-members" hidden><form><div class="js-import-people-fields"></div>'+
        '<input type="submit" value="'+HtmlAttr(Words.Text('import','Import'))+'"></form></section>','')+IfThen((Source='csv') or (Source='excel'),CsvMappingForm,'')+'<section class="js-import-report" hidden><h2>'+
      E(Words.Text('import-report-heading','Import report'))+'</h2><p>'+
      E(Words.Text('import-report-description','The board was created, but some parts of the file could not be brought over. The same report is kept in Admin Panel → Problems → Recovery.'))+
      '</p><ul></ul><a class="js-open-imported-board">'+
      E(Words.Text('import-report-open-board','Open imported board'))+'</a></section><section class="js-import-many-results" hidden><ul></ul><a class="js-import-many-all-boards" href="/">'+E(Words.Text('all-boards','All Boards'))+'</a></section></main>'));
  finally Words.Free; end;
end;

procedure Html5SignUpPage(Request: TRequest; Response: TResponse; Code: Integer; const ErrorKey, Fallback, Username, Email: string);
var Language: TWLLanguage; Words: TWLTranslator; Error: string; T: TWLTenant; MinLength: Integer; Enforce: Boolean;
begin
  MinLength := 0; Enforce := False;
  if ResolveTenant(Request, T) and TenantOpen(T) then PasswordPolicy(T.Db, MinLength, Enforce);
  // Not enforced, the form keeps WeKan's own minimum (config/accounts.js).
  if not Enforce then MinLength := 6;
  Language := ViewerLanguage(nil, Default(TWLSession), Request);
  Words := TWLTranslator.Create(Language);
  try
    Error := '';
    if ErrorKey <> '' then Error := Words.Text(ErrorKey, Fallback);
    SendPage(Response, Code, Page(Request, Language, Words, Default(TWLSession), Words.Text('register', 'Register'), '',
      SignUpContent(Words, Error, Username, Email, MinLength)));
  finally
    Words.Free;
  end;
end;

procedure ResetViewState;
begin
  ViewDateFormat := '';
  ViewWeekOfYear := False;
  ViewBoardId := '';
  ViewMinicardPieces := nil;
  ViewCardDates := nil;
  ViewRestoreBlocked := '';
  ViewRestoreSkipped := 0;
  ViewAssignedOnly := '';
end;

end.
