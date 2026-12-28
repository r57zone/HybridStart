object WeatherForm: TWeatherForm
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Weather'
  ClientHeight = 442
  ClientWidth = 460
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  ShowInTaskbar = False
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnShow = FormShow
  TextHeight = 15
  object lblCity: TLabel
    Left = 16
    Top = 16
    Width = 33
    Height = 15
    Caption = 'City:'
  end
  object lblCoordinates: TLabel
    Left = 16
    Top = 74
    Width = 211
    Height = 15
    Caption = 'Coordinates (latitude, longitude):'
  end
  object lblAttribution: TLabel
    Left = 16
    Top = 356
    Width = 285
    Height = 15
    Caption = 'Weather data by Open-Meteo.com (CC BY 4.0)'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clGrayText
    Font.Height = -12
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
  end
  object lblTemp: TLabel
    Left = 128
    Top = 238
    Width = 40
    Height = 41
    Caption = '--'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -30
    Font.Name = 'Segoe UI'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object lblKind: TLabel
    Left = 128
    Top = 292
    Width = 19
    Height = 15
    Caption = '--'
  end
  object lblUpdated: TLabel
    Left = 128
    Top = 316
    Width = 19
    Height = 15
    Caption = '--'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clGrayText
    Font.Height = -12
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
  end
  object edCity: TEdit
    Left = 16
    Top = 36
    Width = 300
    Height = 27
    TabOrder = 0
  end
  object btnSearch: TButton
    Left = 324
    Top = 35
    Width = 112
    Height = 29
    Caption = 'Search'
    Default = True
    TabOrder = 1
    OnClick = btnSearchClick
  end
  object edLat: TEdit
    Left = 16
    Top = 94
    Width = 150
    Height = 27
    TabOrder = 2
  end
  object edLon: TEdit
    Left = 174
    Top = 94
    Width = 150
    Height = 27
    TabOrder = 3
  end
  object chkFahrenheit: TCheckBox
    Left = 336
    Top = 101
    Width = 108
    Height = 19
    Caption = 'Fahrenheit'
    TabOrder = 4
    OnClick = chkFahrenheitClick
  end
  object lbResults: TListBox
    Left = 16
    Top = 132
    Width = 420
    Height = 100
    ItemHeight = 15
    TabOrder = 5
    OnClick = lbResultsClick
    OnDblClick = lbResultsDblClick
  end
  object pbIcon: TPaintBox
    Left = 16
    Top = 244
    Width = 96
    Height = 96
    OnPaint = pbIconPaint
  end
  object btnApply: TButton
    Left = 16
    Top = 396
    Width = 120
    Height = 30
    Caption = 'Apply'
    TabOrder = 6
    OnClick = btnApplyClick
  end
  object btnClose: TButton
    Left = 336
    Top = 396
    Width = 100
    Height = 30
    Cancel = True
    Caption = 'Close'
    TabOrder = 7
    OnClick = btnCloseClick
  end
  object tmrUpdate: TTimer
    Interval = 500
    OnTimer = tmrUpdateTimer
  end
end
