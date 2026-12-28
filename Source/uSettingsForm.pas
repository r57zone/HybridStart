unit uSettingsForm;

// Settings form (uSettingsForm.dfm): theme, autostart, rescan, Apply (restart).
// Форма настроек (uSettingsForm.dfm): тема, автозапуск, пересканирование,
// «Применить» (перезапуск).
//
// The Win key and the Start button always open this menu, so there are no
// switches for them.
// Клавиша Win и кнопка «Пуск» всегда открывают это меню, переключателей нет.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, Vcl.Controls,
  Vcl.Forms, Vcl.StdCtrls, Vcl.ComCtrls, uSettings, uLang, uTheme;

type
  TSettingsForm = class(TForm)
    gbAppearance: TGroupBox;
    lblTheme: TLabel;
    cbTheme: TComboBox;
    chkRoundTiles: TCheckBox;
    chkRoundWindow: TCheckBox;
    chkRoundList: TCheckBox;
    chkRoundSearch: TCheckBox;
    chkRoundButtons: TCheckBox;
    gbWindow: TGroupBox;
    chkCenter: TCheckBox;
    chkSmooth: TCheckBox;
    chkTaskbarGap: TCheckBox;
    lblOpacity: TLabel;
    trOpacity: TTrackBar;
    lblOpacityValue: TLabel;
    gbSystem: TGroupBox;
    chkAutoStart: TCheckBox;
    btnRescan: TButton;
    btnReset: TButton;
    btnApply: TButton;
    btnCancel: TButton;
    procedure btnApplyClick(Sender: TObject);
    procedure btnRescanClick(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
    procedure trOpacityChange(Sender: TObject);
  private
    FThemeFolders: TArray<string>;
    // "Apply" was pressed: the program restarts after the dialog closes.
    // Нажато «Применить»: после закрытия диалога программа перезапускается.
    FRestartRequested: Boolean;
    procedure LoadValues;
    procedure SaveValues;
  public
    constructor Create(AOwner: TComponent); override;
    class function Execute: Boolean;
  end;

implementation

{$R *.dfm}

uses
  Vcl.Dialogs, uStartMenuForm, uRestart;

constructor TSettingsForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TranslateComponent(Self);
  LoadValues;
end;

procedure TSettingsForm.LoadValues;
var
  I: Integer;
  Themes: TArray<TThemeInfo>;
begin
  Themes := AvailableThemes;
  SetLength(FThemeFolders, Length(Themes));
  cbTheme.Items.Clear;
  for I := 0 to High(Themes) do
  begin
    FThemeFolders[I] := Themes[I].Folder;
    cbTheme.Items.Add(Themes[I].Name);
    if SameText(Themes[I].Folder, AppSettings.Theme) then cbTheme.ItemIndex := I;
  end;
  if (cbTheme.ItemIndex < 0) and (cbTheme.Items.Count > 0) then cbTheme.ItemIndex := 0;
  chkAutoStart.Checked := GetAutoStart;
  chkSmooth.Checked := AppSettings.SmoothScroll;
  chkRoundTiles.Checked := AppSettings.RoundTiles;
  chkRoundList.Checked := AppSettings.RoundList;
  chkRoundWindow.Checked := AppSettings.RoundWindow;
  chkRoundSearch.Checked := AppSettings.RoundSearch;
  chkRoundButtons.Checked := AppSettings.RoundButtons;
  chkCenter.Checked := AppSettings.CenterMenu;
  chkTaskbarGap.Checked := AppSettings.GapFromTaskbar;
  if AppSettings.Opacity < OPACITY_MIN then
    trOpacity.Position := OPACITY_MIN
  else if AppSettings.Opacity > OPACITY_MAX then
    trOpacity.Position := OPACITY_MAX
  else
    trOpacity.Position := AppSettings.Opacity;
  trOpacityChange(nil);
end;

procedure TSettingsForm.SaveValues;
begin
  if cbTheme.ItemIndex >= 0 then AppSettings.Theme := FThemeFolders[cbTheme.ItemIndex];
  AppSettings.SmoothScroll := chkSmooth.Checked;
  AppSettings.RoundTiles := chkRoundTiles.Checked;
  AppSettings.RoundList := chkRoundList.Checked;
  AppSettings.RoundWindow := chkRoundWindow.Checked;
  AppSettings.RoundSearch := chkRoundSearch.Checked;
  AppSettings.RoundButtons := chkRoundButtons.Checked;
  AppSettings.CenterMenu := chkCenter.Checked;
  AppSettings.GapFromTaskbar := chkTaskbarGap.Checked;
  AppSettings.Opacity := trOpacity.Position;
  AppSettings.Save;
  // Autostart applies immediately; the theme after a restart.
  // Автозапуск действует сразу; тема — после перезапуска.
  SetAutoStart(chkAutoStart.Checked);
end;

procedure TSettingsForm.trOpacityChange(Sender: TObject);
begin
  lblOpacityValue.Caption := IntToStr(trOpacity.Position) + '%';
end;

procedure TSettingsForm.btnApplyClick(Sender: TObject);
begin
  SaveValues;
  FRestartRequested := True;
  ModalResult := mrOk;
end;

procedure TSettingsForm.btnRescanClick(Sender: TObject);
begin
  StartMenuForm.RescanPrograms;
end;

procedure TSettingsForm.btnResetClick(Sender: TObject);
begin
  // MessageBox instead of MessageDlg: the title and Yes/No buttons come from Windows
  // and are therefore correct in every system language (MessageDlg showed "Confirm").
  // MessageBox вместо MessageDlg: заголовок и кнопки Да/Нет берутся из Windows
  // и потому корректны на любом языке системы (MessageDlg показывал "Confirm").
  if MessageBox(Handle, PChar(Tr('SettingsResetConfirm')), 'StartMenuXE',
    MB_YESNO or MB_ICONQUESTION or MB_DEFBUTTON2) = IDYES then
    StartMenuForm.ResetTiles;
end;

class function TSettingsForm.Execute: Boolean;
var
  F: TSettingsForm;
  Restart: Boolean;
begin
  F := TSettingsForm.Create(nil);
  try
    Result := F.ShowModal = mrOk;
    Restart := Result and F.FRestartRequested;
  finally
    F.Free;
  end;
  if Restart then RestartProgram;
end;

end.
