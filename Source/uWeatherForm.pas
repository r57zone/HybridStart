unit uWeatherForm;

// Weather form: current weather, city search and manual coordinates.
// Форма погоды: текущая погода, поиск города и ручной ввод координат.
// The selected location is stored in weather.ini; requests use the shared cache
// from uWeather, so the tile and the form show the same data.
// Выбранное место хранится в weather.ini; запросы используют общий кэш из
// uWeather, поэтому плитка и форма показывают одни и те же данные.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Types, Vcl.Controls,
  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics, uLang, uWeather;

type
  TWeatherForm = class(TForm)
    lblCity: TLabel;
    edCity: TEdit;
    btnSearch: TButton;
    lblCoordinates: TLabel;
    edLat: TEdit;
    edLon: TEdit;
    chkFahrenheit: TCheckBox;
    btnApply: TButton;
    lbResults: TListBox;
    pbIcon: TPaintBox;
    lblTemp: TLabel;
    lblKind: TLabel;
    lblUpdated: TLabel;
    lblAttribution: TLabel;
    btnClose: TButton;
    tmrUpdate: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnSearchClick(Sender: TObject);
    procedure btnApplyClick(Sender: TObject);
    procedure btnCloseClick(Sender: TObject);
    procedure lbResultsDblClick(Sender: TObject);
    procedure lbResultsClick(Sender: TObject);
    procedure chkFahrenheitClick(Sender: TObject);
    procedure pbIconPaint(Sender: TObject);
    procedure tmrUpdateTimer(Sender: TObject);
  private
    FResults: TCityResults;
    FShownVersion: Integer;
    procedure LoadConfig;
    procedure UpdateDisplay(AForce: Boolean);
    procedure ApplyCoords(const ALat, ALon: Double; const ACity,
      ACityShort: string);
    function SelectedCity(out AResult: TCityResult): Boolean;
  public
    class procedure ShowWeather;
  end;

implementation

{$R *.dfm}

function CityCaption(const C: TCityResult): string;
begin
  Result := C.Name;
  if C.Region <> '' then Result := Result + ', ' + C.Region;
  if C.Country <> '' then Result := Result + ', ' + C.Country;
end;

function CoordText(const AValue: Double): string;
begin
  Result := Format('%.5f', [AValue], TFormatSettings.Invariant);
end;

function TryParseCoord(const AText: string; out AValue: Double): Boolean;
var
  T: string;
begin
  T := Trim(AText);
  T := StringReplace(T, ',', '.', [rfReplaceAll]);
  Result := TryStrToFloat(T, AValue, TFormatSettings.Invariant);
end;

procedure TWeatherForm.FormCreate(Sender: TObject);
begin
  TranslateComponent(Self);
  FShownVersion := -1;
  LoadConfig;
  UpdateDisplay(True);
end;

procedure TWeatherForm.FormShow(Sender: TObject);
begin
  SetForegroundWindow(Handle);
  RefreshWeatherAsync(False);
  UpdateDisplay(True);
  tmrUpdate.Enabled := True;
end;

procedure TWeatherForm.FormDestroy(Sender: TObject);
begin
  tmrUpdate.Enabled := False;
end;

procedure TWeatherForm.LoadConfig;
begin
  edCity.Text := WeatherConfig.City;
  chkFahrenheit.Checked := WeatherConfig.Fahrenheit;
  if WeatherConfig.Configured then
  begin
    edLat.Text := CoordText(WeatherConfig.Lat);
    edLon.Text := CoordText(WeatherConfig.Lon);
  end;
end;

procedure TWeatherForm.UpdateDisplay(AForce: Boolean);
var
  Info: TWeatherInfo;
begin
  if not AForce and (WeatherVersion = FShownVersion) then Exit;
  FShownVersion := WeatherVersion;
  Info := GetCachedWeather;

  if not WeatherConfig.Configured then
  begin
    lblTemp.Caption := '--';
    lblKind.Caption := Tr('WeatherNotConfigured');
    lblUpdated.Caption := '';
  end
  else if Info.Valid then
  begin
    lblTemp.Caption := WeatherTempText(Info.Temperature);
    lblKind.Caption := WeatherKindText(Info.Kind);
    lblUpdated.Caption := Tr('WeatherUpdated') + ' ' + TimeToStr(Info.Updated);
  end
  else
  begin
    lblTemp.Caption := '--';
    if WeatherLastError <> '' then
    begin
      lblKind.Caption := Tr('WeatherFetchFailed');
      lblUpdated.Caption := WeatherLastError;
    end
    else
    begin
      lblKind.Caption := Tr('WeatherLoading');
      lblUpdated.Caption := '';
    end;
  end;
  pbIcon.Invalidate;
end;

procedure TWeatherForm.pbIconPaint(Sender: TObject);
begin
  DrawWeatherIcon(pbIcon.Canvas, pbIcon.ClientRect, CurrentWeatherKind);
end;

procedure TWeatherForm.tmrUpdateTimer(Sender: TObject);
begin
  UpdateDisplay(False);
end;

procedure TWeatherForm.btnSearchClick(Sender: TObject);
var
  Name, Error: string;
  R: TCityResults;
  I: Integer;
begin
  Name := Trim(edCity.Text);
  if Name = '' then Exit;
  btnSearch.Enabled := False;
  Screen.Cursor := crHourGlass;
  try
    R := SearchCities(Name, Error);
  finally
    Screen.Cursor := crDefault;
    btnSearch.Enabled := True;
  end;

  FResults := R;
  lbResults.Items.BeginUpdate;
  try
    lbResults.Items.Clear;
    for I := 0 to High(R) do
      lbResults.Items.Add(CityCaption(R[I]));
  finally
    lbResults.Items.EndUpdate;
  end;

  if Length(R) = 0 then
  begin
    if Error <> '' then
      MessageBox(Handle, PChar(Tr('WeatherNoResults') + sLineBreak + Error),
        'StartMenuXE', MB_OK or MB_ICONINFORMATION)
    else
      MessageBox(Handle, PChar(Tr('WeatherNoResults')),
        'StartMenuXE', MB_OK or MB_ICONINFORMATION);
  end;
end;

function TWeatherForm.SelectedCity(out AResult: TCityResult): Boolean;
var
  I: Integer;
begin
  I := lbResults.ItemIndex;
  Result := (I >= 0) and (I < Length(FResults));
  if Result then AResult := FResults[I];
end;

procedure TWeatherForm.lbResultsDblClick(Sender: TObject);
var
  C: TCityResult;
  Cap: string;
begin
  if not SelectedCity(C) then Exit;
  Cap := CityCaption(C);
  ApplyCoords(C.Lat, C.Lon, Cap, C.Name);
end;

procedure TWeatherForm.lbResultsClick(Sender: TObject);
var
  C: TCityResult;
begin
  if not SelectedCity(C) then Exit;
  edCity.Text := CityCaption(C);
  edLat.Text := CoordText(C.Lat);
  edLon.Text := CoordText(C.Lon);
end;

// Celsius/Fahrenheit switch applies immediately: the tile and the form use the
// same configuration, the value is stored in weather.ini.
// Переключатель Цельсий/Фаренгейт действует сразу: плитка и форма используют
// одну конфигурацию, значение сохраняется в weather.ini.
procedure TWeatherForm.chkFahrenheitClick(Sender: TObject);
begin
  WeatherConfig.Fahrenheit := chkFahrenheit.Checked;
  WeatherConfig.Save;
  FShownVersion := -1;
  UpdateDisplay(True);
end;

procedure TWeatherForm.ApplyCoords(const ALat, ALon: Double; const ACity,
  ACityShort: string);
begin
  WeatherConfig.Lat := ALat;
  WeatherConfig.Lon := ALon;
  WeatherConfig.City := ACity;
  WeatherConfig.CityShort := ACityShort;
  WeatherConfig.Save;
  edCity.Text := ACity;
  edLat.Text := CoordText(ALat);
  edLon.Text := CoordText(ALon);
  FShownVersion := -1;
  RefreshWeatherAsync(True);
  UpdateDisplay(True);
end;

procedure TWeatherForm.btnApplyClick(Sender: TObject);
var
  Lat, Lon: Double;
  City: string;
begin
  if not TryParseCoord(edLat.Text, Lat) or not TryParseCoord(edLon.Text, Lon) or
     (Lat < -90) or (Lat > 90) or (Lon < -180) or (Lon > 180) then
  begin
    MessageBox(Handle, PChar(Tr('WeatherInvalidCoords')), 'StartMenuXE',
      MB_OK or MB_ICONWARNING);
    Exit;
  end;
  City := Trim(edCity.Text);
  if City = '' then
    City := Format('%.4f, %.4f', [Lat, Lon], TFormatSettings.Invariant);
  ApplyCoords(Lat, Lon, City, ShortCityName(City));
end;

procedure TWeatherForm.btnCloseClick(Sender: TObject);
begin
  ModalResult := mrOk;
end;

class procedure TWeatherForm.ShowWeather;
var
  F: TWeatherForm;
begin
  F := TWeatherForm.Create(nil);
  try
    F.ShowModal;
  finally
    F.Free;
  end;
end;

end.
