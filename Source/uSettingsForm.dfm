object SettingsForm: TSettingsForm
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Settings'
  ClientHeight = 405
  ClientWidth = 480
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  ShowInTaskbar = False
  TextHeight = 15
  object gbAppearance: TGroupBox
    Left = 12
    Top = 10
    Width = 456
    Height = 137
    Caption = 'Appearance'
    TabOrder = 0
    object lblTheme: TLabel
      Left = 16
      Top = 25
      Width = 40
      Height = 15
      Caption = 'Theme:'
    end
    object cbTheme: TComboBox
      Left = 96
      Top = 21
      Width = 344
      Height = 23
      Style = csDropDownList
      TabOrder = 0
    end
    object chkRoundTiles: TCheckBox
      Left = 16
      Top = 54
      Width = 212
      Height = 19
      Caption = 'Round tiles'
      TabOrder = 1
    end
    object chkRoundWindow: TCheckBox
      Left = 236
      Top = 54
      Width = 204
      Height = 19
      Caption = 'Round Start window'
      TabOrder = 2
    end
    object chkRoundList: TCheckBox
      Left = 16
      Top = 79
      Width = 212
      Height = 19
      Caption = 'Round app list'
      TabOrder = 3
    end
    object chkRoundSearch: TCheckBox
      Left = 236
      Top = 79
      Width = 204
      Height = 19
      Caption = 'Round search'
      TabOrder = 4
    end
    object chkRoundButtons: TCheckBox
      Left = 16
      Top = 104
      Width = 424
      Height = 19
      Caption = 'Round buttons'
      TabOrder = 5
    end
  end
  object gbWindow: TGroupBox
    Left = 12
    Top = 155
    Width = 456
    Height = 108
    Caption = 'Window'
    TabOrder = 1
    object chkCenter: TCheckBox
      Left = 16
      Top = 25
      Width = 212
      Height = 19
      Caption = 'Center on screen'
      TabOrder = 0
    end
    object chkSmooth: TCheckBox
      Left = 236
      Top = 25
      Width = 204
      Height = 19
      Caption = 'Smooth scrolling'
      TabOrder = 1
    end
    object chkTaskbarGap: TCheckBox
      Left = 16
      Top = 50
      Width = 424
      Height = 19
      Caption = 'Gap from taskbar'
      TabOrder = 2
    end
    object lblOpacity: TLabel
      Left = 16
      Top = 81
      Width = 140
      Height = 15
      Caption = 'Window opacity:'
    end
    object trOpacity: TTrackBar
      Left = 164
      Top = 68
      Width = 236
      Height = 32
      Max = 100
      Min = 10
      Frequency = 10
      Position = 100
      LineSize = 5
      PageSize = 10
      TabOrder = 3
      TickStyle = tsNone
      OnChange = trOpacityChange
    end
    object lblOpacityValue: TLabel
      Left = 408
      Top = 81
      Width = 32
      Height = 15
      Alignment = taRightJustify
      Caption = '100%'
    end
  end
  object gbSystem: TGroupBox
    Left = 12
    Top = 271
    Width = 456
    Height = 84
    Caption = 'System'
    TabOrder = 2
    object chkAutoStart: TCheckBox
      Left = 16
      Top = 24
      Width = 424
      Height = 19
      Caption = 'Run at Windows startup'
      TabOrder = 0
    end
    object btnRescan: TButton
      Left = 16
      Top = 46
      Width = 212
      Height = 27
      Caption = 'Refresh list'
      TabOrder = 1
      OnClick = btnRescanClick
    end
    object btnReset: TButton
      Left = 236
      Top = 46
      Width = 204
      Height = 27
      Caption = 'Reset tiles'
      TabOrder = 2
      OnClick = btnResetClick
    end
  end
  object btnApply: TButton
    Left = 292
    Top = 366
    Width = 84
    Height = 27
    Caption = 'Apply'
    TabOrder = 3
    OnClick = btnApplyClick
  end
  object btnCancel: TButton
    Left = 384
    Top = 366
    Width = 84
    Height = 27
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 4
  end
end
