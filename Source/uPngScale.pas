unit uPngScale;

// High-quality PNG downscaling. TPngImage.Draw resets the DC to COLORONCOLOR
// (nearest neighbor), so 128 px icons look pixelated when drawn at 32-48 px.
// Here the image is averaged with a box filter (alpha-aware, premultiplied)
// and the result is drawn 1:1.
// Качественное уменьшение PNG. TPngImage.Draw принудительно ставит режим
// COLORONCOLOR (ближайший сосед), поэтому значки 128 px при отрисовке в 32-48 px
// выглядят пиксельными. Здесь изображение усредняется box-фильтром (с учётом
// альфы, с предумножением), а результат рисуется 1:1.

interface

uses
  Vcl.Imaging.pngimage;

// Returns a new image of AWidth x AHeight; the caller owns it.
// Возвращает новое изображение AWidth x AHeight; владелец — вызывающий код.
function ScalePng(AImage: TPngImage; AWidth, AHeight: Integer): TPngImage;

implementation

uses
  Winapi.Windows, System.SysUtils, Vcl.Graphics;

function ScalePng(AImage: TPngImage; AWidth, AHeight: Integer): TPngImage;
var
  X, Y, SX, SY, X0, X1, Y0, Y1, N, A: Integer;
  Col: TColor;
  SrcAlpha: Pointer;
  SumR, SumG, SumB, SumA: Int64;
  R, G, B, DA: Integer;
begin
  if AWidth < 1 then AWidth := 1;
  if AHeight < 1 then AHeight := 1;
  Result := TPngImage.CreateBlank(COLOR_RGBALPHA, 8, AWidth, AHeight);
  if (AImage.Width < 1) or (AImage.Height < 1) then Exit;

  for Y := 0 to AHeight - 1 do
  begin
    // Source rows covered by this destination row / исходные строки для строки
    Y0 := (Y * AImage.Height) div AHeight;
    Y1 := ((Y + 1) * AImage.Height) div AHeight;
    if Y1 <= Y0 then Y1 := Y0 + 1;
    if Y1 > AImage.Height then Y1 := AImage.Height;
    for X := 0 to AWidth - 1 do
    begin
      X0 := (X * AImage.Width) div AWidth;
      X1 := ((X + 1) * AImage.Width) div AWidth;
      if X1 <= X0 then X1 := X0 + 1;
      if X1 > AImage.Width then X1 := AImage.Width;

      SumR := 0;
      SumG := 0;
      SumB := 0;
      SumA := 0;
      N := 0;
      for SY := Y0 to Y1 - 1 do
      begin
        SrcAlpha := AImage.AlphaScanline[SY];
        for SX := X0 to X1 - 1 do
        begin
          if SrcAlpha <> nil then A := PByte(SrcAlpha)[SX] else A := 255;
          Col := AImage.Pixels[SX, SY];
          Inc(SumR, Int64(GetRValue(Col)) * A);
          Inc(SumG, Int64(GetGValue(Col)) * A);
          Inc(SumB, Int64(GetBValue(Col)) * A);
          Inc(SumA, A);
          Inc(N);
        end;
      end;

      // Premultiplied average: colored edges do not blend with black
      // Среднее с предумножением: цветные края не смешиваются с чёрным
      if (N > 0) and (SumA > 0) then
      begin
        R := (SumR + SumA div 2) div SumA;
        G := (SumG + SumA div 2) div SumA;
        B := (SumB + SumA div 2) div SumA;
        DA := (SumA + N div 2) div N;
      end
      else
      begin
        R := 0;
        G := 0;
        B := 0;
        DA := 0;
      end;
      Result.Pixels[X, Y] := RGB(R, G, B);
      Result.AlphaScanline[Y]^[X] := Byte(DA);
    end;
  end;
end;

end.
