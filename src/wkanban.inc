// The native viewer uses the same authenticated API as any other client.
// No token is written to disk or shared with the external browser.
function TDashboard.Api(const Path,Body:string):TJSONData;
var Client:TFPHTTPClient;Input:TStringStream;Reply:string;
begin
  if not Server.Connected then raise Exception.Create(DeskServer);
  Client:=TFPHTTPClient.Create(nil);Input:=nil;
  try
    Client.AllowRedirect:=False;
    Client.IOTimeout:=5000;
    if Token<>'' then Client.AddHeader('Authorization','Bearer '+Token);
    if Body='' then Reply:=Client.Get(Server.URL+Path)
    else
    begin
      Input:=TStringStream.Create(Body);
      Client.RequestBody:=Input;
      Client.AddHeader('Content-Type','application/json');
      Reply:=Client.Post(Server.URL+Path);
    end;
    Result:=GetJSON(Reply);
  finally Client.Free;Input.Free end;
end;

procedure TDashboard.ClearBoard;
begin
  while Columns.ControlCount>0 do Columns.Controls[0].Free;
end;

procedure TDashboard.SignOut;
begin
  if Token<>'' then
    try Api('/users/logout','{}').Free except on E:Exception do BoardStatus.Caption:=DeskError end;
  Token:='';Account:='';Password.Text:='';SecondFactor.Text:='';
  BoardNames.Clear;BoardIds.Clear;ClearBoard;
  UserName.Enabled:=True;Password.Enabled:=True;SecondFactor.Enabled:=True;
  Login.Caption:=DeskLogin;
end;

procedure TDashboard.ShowBoard(Sender:TObject);
var Lists,Cards:TJSONData;List,Card:TJSONEnum;Col:TGroupBox;Stack:TScrollBox;Title:TLabel;Path:string;
begin
  ClearBoard;
  if BoardNames.ItemIndex<0 then Exit;
  Path:='/api/boards/'+HTTPEncode(BoardIds[BoardNames.ItemIndex])+'/lists';
  try
    Lists:=Api(Path,'');
    try
      for List in TJSONArray(Lists) do
      begin
        Cards:=Api(Path+'/'+HTTPEncode(TJSONObject(List.Value).Get('_id',''))+'/cards','');
        try
          Col:=TGroupBox.Create(Columns);
          Col.Parent:=Columns;
          Col.Caption:=TJSONObject(List.Value).Get('title','');
          Col.SetBounds((Columns.ControlCount-1)*252,0,244,Columns.ClientHeight-24);
          Col.Anchors:=[akLeft,akTop,akBottom];
          Stack:=TScrollBox.Create(Col);Stack.Parent:=Col;Stack.Align:=alClient;
          Stack.BorderStyle:=bsNone;
          Stack.HorzScrollBar.Visible:=False;
          for Card in TJSONArray(Cards) do
          begin
            Title:=TLabel.Create(Stack);Title.Parent:=Stack;
            Title.Top:=Stack.ControlCount*64;Title.Align:=alTop;
            Title.WordWrap:=True;Title.ShowAccelChar:=False;
            Title.Transparent:=False;Title.Color:=clWindow;Title.Font.Color:=clWindowText;
            Title.BorderSpacing.Around:=5;
            Title.Layout:=tlCenter;
            Title.Constraints.MinHeight:=38;
            Title.Caption:=TJSONObject(Card.Value).Get('title','');
          end;
        finally Cards.Free end;
      end;
      BoardStatus.Caption:='';
    finally Lists.Free end;
  except
    on E:Exception do begin ClearBoard;BoardStatus.Caption:=DeskError end;
  end;
end;

procedure TDashboard.LoadBoards(Sender:TObject);
var Cred:TJSONObject;Reply:TJSONData;Board:TJSONEnum;LastBoard:string;I:Integer;
begin
  BoardStatus.Caption:='';
  if (Sender=Login) and (Token<>'') then begin SignOut;Exit end;
  try
    if Token='' then
    begin
      if Sender<>Login then Exit;
      Cred:=TJSONObject.Create(['username',UserName.Text,'password',Password.Text]);
      if SecondFactor.Text<>'' then Cred.Add('code',SecondFactor.Text);
      Password.Text:='';SecondFactor.Text:='';
      try Reply:=Api('/users/login',Cred.AsJSON) finally Cred.Free end;
      try
        Account:=TJSONObject(Reply).Get('id','');
        Token:=TJSONObject(Reply).Get('token','');
        if (Token='') or (Account='') then raise Exception.Create(DeskLogin);
      finally Reply.Free end;
      Login.Caption:=DeskLogout;
      UserName.Enabled:=False;Password.Enabled:=False;SecondFactor.Enabled:=False;
    end;
    LastBoard:='';
    if BoardNames.ItemIndex>=0 then LastBoard:=BoardIds[BoardNames.ItemIndex];
    BoardNames.Clear;BoardIds.Clear;ClearBoard;
    Reply:=Api('/api/users/'+HTTPEncode(Account)+'/boards','');
    try
      for Board in TJSONArray(Reply) do
      begin
        BoardIds.Add(TJSONObject(Board.Value).Get('_id',''));
        BoardNames.Items.Add(TJSONObject(Board.Value).Get('title',''));
      end;
    finally Reply.Free end;
    I:=BoardIds.IndexOf(LastBoard);
    if (I<0) and (BoardIds.Count>0) then I:=0;
    BoardNames.ItemIndex:=I;
    ShowBoard(Self);
  except
    on E:Exception do begin SignOut;BoardStatus.Caption:=DeskError end;
  end;
end;

procedure TDashboard.SwitchView(Sender:TObject);
begin
  BoardPanel.Visible:=Sender=KanbanItem;
  SettingsPanel.Visible:=not BoardPanel.Visible;
  SettingsItem.Checked:=SettingsPanel.Visible;
  KanbanItem.Checked:=BoardPanel.Visible;
  if BoardPanel.Visible and (Token<>'') then LoadBoards(Self);
end;

procedure TDashboard.BuildViews;
var Root:TMenuItem;Head:TPanel;RefreshButton:TButton;PortLabel:TLabel;
  function Field(X,W:Integer;const HintText:string):TEdit;
  begin
    Result:=TEdit.Create(Head);Result.Parent:=Head;Result.SetBounds(X,4,W,30);
    Result.TextHint:=HintText;
  end;
begin
  BoardIds:=TStringList.Create;
  Menu:=TMainMenu.Create(Self);
  Root:=TMenuItem.Create(Menu);Root.Caption:=DeskView;Menu.Items.Add(Root);
  KanbanItem:=TMenuItem.Create(Menu);KanbanItem.Caption:='Kanban';
  KanbanItem.OnClick:=@SwitchView;Root.Add(KanbanItem);
  SettingsItem:=TMenuItem.Create(Menu);SettingsItem.Caption:='WeKan Desktop · '+DeskSettings;
  SettingsItem.OnClick:=@SwitchView;Root.Add(SettingsItem);
  SettingsPanel:=TPanel.Create(Self);SettingsPanel.Parent:=Self;
  SettingsPanel.Align:=alClient;SettingsPanel.BevelOuter:=bvNone;
  Head:=TPanel.Create(SettingsPanel);Head.Parent:=SettingsPanel;
  Head.Top:=75;Head.Height:=38;Head.Align:=alTop;Head.BevelOuter:=bvNone;
  PortLabel:=TLabel.Create(Head);PortLabel.Parent:=Head;
  PortLabel.Caption:='http://127.0.0.1:';PortLabel.SetBounds(0,9,142,24);
  PortEdit:=Field(146,90,'1–65535');PortEdit.Text:=Server.PortNumber;PortEdit.MaxLength:=5;
  PortLabel.FocusControl:=PortEdit;
  PortEdit.Hint:=ActionTitles[2]+' → HTTP (1–65535) → '+ActionTitles[1];
  PortEdit.ShowHint:=True;
  BoardPanel:=TPanel.Create(Self);BoardPanel.Parent:=Self;
  BoardPanel.Align:=alClient;BoardPanel.BevelOuter:=bvNone;
  Head:=TPanel.Create(BoardPanel);Head.Parent:=BoardPanel;
  Head.Align:=alTop;Head.Height:=82;Head.BevelOuter:=bvNone;
  UserName:=Field(0,204,DeskUsername);
  Password:=Field(212,204,DeskPassword);Password.PasswordChar:='*';
  SecondFactor:=Field(424,105,'2FA');SecondFactor.PasswordChar:='*';
  Login:=TButton.Create(Head);Login.Parent:=Head;
  Login.SetBounds(538,2,130,34);Login.Caption:=DeskLogin;Login.OnClick:=@LoadBoards;
  BoardNames:=TComboBox.Create(Head);BoardNames.Parent:=Head;
  BoardNames.TextHint:=DeskBoards;BoardNames.Style:=csDropDownList;BoardNames.SetBounds(0,43,415,30);
  BoardNames.OnChange:=@ShowBoard;
  RefreshButton:=TButton.Create(Head);RefreshButton.Parent:=Head;
  RefreshButton.SetBounds(424,40,130,34);RefreshButton.Caption:=DeskRefresh;RefreshButton.OnClick:=@LoadBoards;
  BoardStatus:=TLabel.Create(Head);BoardStatus.Parent:=Head;BoardStatus.SetBounds(564,49,185,24);
  Columns:=TScrollBox.Create(BoardPanel);Columns.Parent:=BoardPanel;Columns.Align:=alClient;
  SwitchView(SettingsItem);
end;
