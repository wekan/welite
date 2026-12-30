program wdesk;
{$mode objfpc}{$H+}{$codepage utf8}
{$IFDEF DARWIN}{$linkframework UserNotifications}{$ENDIF}
{$IFDEF WINDOWS}{$APPTYPE GUI}{$ENDIF}
uses {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, Controls, Graphics, StdCtrls, ExtCtrls, Menus,
  Classes, SysUtils, LCLIntf, wldctrl, fpjson, jsonparser, fphttpclient, HTTPDefs;
{$I tray.inc}

// Adapted from WeKan Desktop. Buttons and tray actions share one handler.
type
  TActionId = (acOpen,acStart,acStop,acRestart,acData,acQuit);
  TDashboard = class(TForm)
  private
    SettingsPanel,BoardPanel:TPanel;
    KanbanItem,SettingsItem:TMenuItem;
    PortEdit,UserName,Password,SecondFactor:TEdit;
    Login:TButton;
    BoardNames:TComboBox;
    BoardIds:TStringList;
    BoardStatus:TLabel;
    Columns:TScrollBox;
    Account,Token:string;
    function Api(const Path,Body:string):TJSONData;
    procedure ClearBoard;
    procedure SignOut;
    procedure ShowBoard(Sender:TObject);
    procedure LoadBoards(Sender:TObject);
    procedure SwitchView(Sender:TObject);
    procedure BuildViews;
  private
    Tray: TTrayIcon;
    MenuItems: TPopupMenu;
    Buttons: array[TActionId] of TButton;
    Items: array[TActionId] of TMenuItem;
    Status: TLabel;
    Logs: TMemo;
    Timer: TTimer;
    Server: TLocalServer;
    Quitting: Boolean;
    Smoke: Integer;
    procedure RunAction(Sender:TObject);
    procedure RestoreWindow(Sender:TObject);
    procedure HideWindow(Sender:TObject; var CanClose:Boolean);
    procedure Tick(Sender:TObject);
  public
    constructor Create(AOwner:TComponent);override;
    destructor Destroy;override;
  end;

{$I wkanban.inc}

constructor TDashboard.Create(AOwner:TComponent);
var A:TActionId; Picture:TPicture; Stream:TMemoryStream; Item:TMenuItem;
    Info:TEdit; Bar:TPanel;
begin
  inherited CreateNew(AOwner);
  Server:=TLocalServer.Create;
  Caption:='WeLite Desktop';
  Position:=poScreenCenter;
  SetBounds(0,0,792,390);
  Constraints.MinWidth:=790;
  Constraints.MinHeight:=280;
  BorderWidth:=14;
  BuildViews;
  Status:=TLabel.Create(Self);
  Status.Parent:=SettingsPanel;
  Status.Align:=alTop;
  Status.Font.Size:=15;
  Status.Font.Style:=[fsBold];
  Status.BorderSpacing.Bottom:=10;
  Info:=TEdit.Create(Self);
  Info.Parent:=SettingsPanel;
  Info.ReadOnly:=True;
  Info.Text:=Server.Directory;
  Info.Top:=60;
  Info.Align:=alTop;
  Bar:=TPanel.Create(Self);
  Bar.Parent:=SettingsPanel;
  Bar.BevelOuter:=bvNone;
  Bar.Top:=100;
  Bar.Height:=52;
  Bar.Align:=alTop;
  MenuItems:=TPopupMenu.Create(Self);
  Item:=TMenuItem.Create(MenuItems);
  Item.Caption:=DashboardTitle;
  Item.OnClick:=@RestoreWindow;
  MenuItems.Items.Add(Item);
  for A in TActionId do
  begin
    Buttons[A]:=TButton.Create(Self);
    with Buttons[A] do
    begin
      Parent:=Bar;
      SetBounds(Ord(A)*124,9,121,34);
      Caption:=ActionTitles[Ord(A)];
      Tag:=Ord(A);
      OnClick:=@RunAction;
    end;
    Items[A]:=TMenuItem.Create(MenuItems);
    Items[A].Caption:=Buttons[A].Caption;
    Items[A].Tag:=Ord(A);
    Items[A].OnClick:=@RunAction;
    MenuItems.Items.Add(Items[A]);
  end;
  Logs:=TMemo.Create(Self);
  Logs.Parent:=SettingsPanel;
  Logs.Align:=alClient;
  Logs.ReadOnly:=True;
  Logs.ScrollBars:=ssAutoBoth;
  Tray:=TTrayIcon.Create(Self);
  Tray.PopupMenu:=MenuItems;
  Tray.OnClick:=@RestoreWindow;
  Picture:=TPicture.Create;
  Stream:=TMemoryStream.Create;
  try
    Stream.WriteBuffer(TrayImage,SizeOf(TrayImage));
    Stream.Position:=0;
    Picture.LoadFromStream(Stream);
    Tray.Icon.Assign(Picture.Bitmap);
    Icon.Assign(Tray.Icon);
  finally Picture.Free;Stream.Free end;
  Tray.Visible:=True;
  OnCloseQuery:=@HideWindow;
  Timer:=TTimer.Create(Self);
  Timer.Interval:=200;
  Timer.OnTimer:=@Tick;
  if ParamStr(1)='--smoke-stack' then
  begin
    Smoke:=1;
    PortEdit.Text:=GetEnvironmentVariable('WELITE_SMOKE_PORT');
    if PortEdit.Text='' then PortEdit.Text:=Server.PortNumber;
    RunAction(Buttons[acStart]);
  end
  else Server.Start;
  Tick(Self);
end;

procedure TDashboard.RunAction(Sender:TObject);
begin
  if Quitting then Exit;
  if TActionId(TComponent(Sender).Tag) in [acStop,acRestart,acQuit] then SignOut;
  case TActionId(TComponent(Sender).Tag) of
    acOpen: if Server.State=ssReady then OpenURL(Server.URL);
    acStart: if Server.SetPort(PortEdit.Text) then Server.Start
      else begin SwitchView(SettingsItem);RestoreWindow(Self);PortEdit.SetFocus;PortEdit.SelectAll end;
    acStop: Server.Stop;
    acRestart: Server.Restart;
    acData: OpenDocument(Server.Directory);
    acQuit: begin Quitting:=True;Server.Stop end;
  end;
end;

procedure TDashboard.Tick(Sender:TObject);
var A:TActionId; Allowed:Boolean;
begin
  Server.Poll;
  if (Server.State<>ssReady) and (Token<>'') then SignOut;
  Login.Enabled:=Server.State=ssReady;
  if not Login.Enabled then BoardStatus.Caption:=DeskServer+' · '+StateTitles[Ord(Server.State)]
  else if Pos(DeskServer+' · ',BoardStatus.Caption)=1 then BoardStatus.Caption:='';
  PortEdit.Enabled:=Server.State in [ssStopped,ssFailed];
  Status.Caption:='WeLite   '+StateTitles[Ord(Server.State)]+'    '+Server.URL;
  Tray.Hint:=Status.Caption;
  if Logs.Text<>Server.Log then
  begin Logs.Text:=Server.Log;Logs.SelStart:=Length(Logs.Text) end;
  for A in TActionId do
  begin
    case A of
      acStart: Allowed:=Server.State in [ssStopped,ssFailed];
      acStop,acRestart: Allowed:=Server.State in [ssStarting,ssReady];
      acOpen: Allowed:=Server.State=ssReady;
      else Allowed:=True;
    end;
    Buttons[A].Enabled:=Allowed and not Quitting;
    Items[A].Enabled:=Buttons[A].Enabled;
  end;
  if Smoke>0 then
    if Server.State=ssFailed then begin ExitCode:=1;Quitting:=True end
    else if Server.State=ssReady then
      case Smoke of
        1: begin
          if (Server.PortNumber<>PortEdit.Text) or PortEdit.Enabled then Halt(10);
          KanbanItem.Click;
          if not BoardPanel.Visible or SettingsPanel.Visible then Halt(7);
          if GetEnvironmentVariable('WELITE_SMOKE_BOARD')='1' then
          begin
            UserName.Text:='viewer';Password.Text:='desktop-test';
            Login.Click;
            if (BoardNames.Text<>'Test board') or (Columns.ControlCount<>1) or
              (TGroupBox(Columns.Controls[0]).Caption<>'Test list') or
              (TLabel(TScrollBox(TGroupBox(Columns.Controls[0]).Controls[0]).Controls[0]).Caption<>'Test card') then Halt(8);
          end;
          SettingsItem.Click;
          if BoardPanel.Visible or not SettingsPanel.Visible then Halt(9);
          RunAction(Items[acRestart]);Smoke:=2
        end;
        2: begin RunAction(Buttons[acQuit]);Smoke:=3 end;
      end;
  if Quitting and (Server.State in [ssStopped,ssFailed]) then
  begin
    Timer.Enabled:=False;
    {$IFNDEF WINDOWS}if Smoke>0 then Write(Server.Log);{$ENDIF}
    Application.Terminate;
  end;
end;

procedure TDashboard.RestoreWindow(Sender:TObject);
begin WindowState:=wsNormal;Show;BringToFront end;

procedure TDashboard.HideWindow(Sender:TObject;var CanClose:Boolean);
begin
  CanClose:=False;
  // Some Linux panels do not display legacy tray icons.
  {$IFDEF gtk2}WindowState:=wsMinimized;{$ELSE}Hide;{$ENDIF}
end;

destructor TDashboard.Destroy;
begin
  if Assigned(Timer) then Timer.Enabled:=False;
  BoardIds.Free;
  Server.Free;
  inherited Destroy;
end;

var Dashboard:TDashboard;
begin
  if (ParamStr(1)='--smoke-stack') and (GetEnvironmentVariable('WELITE_DATA')='') then Halt(2);
  Application.Initialize;
  Application.CreateForm(TDashboard,Dashboard);
  Application.Run;
end.
