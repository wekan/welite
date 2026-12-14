unit wldxfthumb;
{$mode objfpc}{$H+}

interface

uses Classes;

function RenderDxfThumbnail(Output:TStream; const Path:string):Boolean;

implementation

uses SysUtils, StrUtils, Math, FPImage, FPWritePNG;

type
  TPoint3 = record X,Y,Bulge:Double; end;
  TPoints = array of TPoint3;
  TPaths = array of TPoints;

function Point3(X,Y:Double; Bulge:Double=0):TPoint3;
begin
  Result.X:=X; Result.Y:=Y; Result.Bulge:=Bulge;
end;

function RenderDxfThumbnail(Output:TStream; const Path:string):Boolean;
const Edge=512; Turn=2*Pi; MaxBytes=2*1024*1024; MaxPoints=50000;
var Input:TFileStream; Lines,Fields:TStringList; Raw,Entity,Code,Value:string;
  Points,Total,I,J,K,Steps,X,Y:Integer;
  Paths:TPaths; Vertices,Fits,Legacy:TPoints;
  Inside,Ended,Valid,InPolyline,Closed,Paper,InPaper:Boolean;
  Flags:Integer; P,Q:TPoint3; Ux,Uy,Ratio,StartAngle,EndAngle,Delta,Sweep:Double;
  XMin,XMax,YMin,YMax,Scale,T:Double;
  Image:TFPMemoryImage; Writer:TFPWriterPNG; Decimal:TFormatSettings;
  Ink:TFPColor;

  function Number(const S:string):Double;
  begin
    if not TryStrToFloat(S,Result,Decimal) then Result:=NaN;
  end;

  function N(const Key:string; Fallback:Double):Double;
  var Index:Integer;
  begin
    Index:=Fields.IndexOfName(Key);
    if Index<0 then Exit(Fallback);
    Result:=Number(Fields.ValueFromIndex[Index]);
  end;

  procedure Push(var V:TPoints; const Item:TPoint3);
  begin
    if Length(V)>=MaxPoints then
    begin Valid:=False; Exit; end;
    SetLength(V,Length(V)+1);
    V[High(V)]:=Item;
  end;

  procedure Add(const Track:TPoints);
  var Item:TPoint3;
  begin
    if (Length(Track)<2) or not Valid then Exit;
    Inc(Total,Length(Track));
    if Total>MaxPoints then begin Valid:=False; Exit; end;
    for Item in Track do
      if IsNan(Item.X) or IsNan(Item.Y) or (Abs(Item.X)>1e15) or (Abs(Item.Y)>1e15) then
      begin Valid:=False; Exit; end;
    SetLength(Paths,Length(Paths)+1);
    Paths[High(Paths)]:=Copy(Track);
  end;

  procedure Segment(const A,B:TPoint3);
  var Track:TPoints;
  begin
    SetLength(Track,2); Track[0]:=A; Track[1]:=B; Add(Track);
  end;

  procedure Arc(Cx,Cy,Ax,Ay,Bx,By,Angle,Width:Double);
  var Track:TPoints; Step,Count:Integer; At:Double;
  begin
    Count:=Max(2,Ceil(Abs(Width)*64/Turn));
    SetLength(Track,Count+1);
    for Step:=0 to Count do
    begin
      At:=Angle+Width*Step/Count;
      Track[Step]:=Point3(Cx+Ax*Cos(At)+Bx*Sin(At),Cy+Ay*Cos(At)+By*Sin(At));
    end;
    Add(Track);
  end;

  procedure DrawPolyline(const V:TPoints; ClosePath:Boolean);
  var A,B:TPoint3; Index,Count:Integer; Offset,Cx,Cy:Double;
  begin
    if Length(V)<2 then Exit;
    Count:=Length(V)-1+Ord(ClosePath);
    for Index:=0 to Count-1 do
    begin
      if not Valid then Exit;
      A:=V[Index]; B:=V[(Index+1) mod Length(V)];
      if IsNan(A.Bulge) or IsInfinite(A.Bulge) then begin Valid:=False; Exit; end;
      if (Abs(A.Bulge)<1e-8) or ((A.X=B.X) and (A.Y=B.Y)) then Segment(A,B)
      else
      begin
        Offset:=(1/A.Bulge-A.Bulge)/4;
        Cx:=(A.X+B.X)/2-(B.Y-A.Y)*Offset;
        Cy:=(A.Y+B.Y)/2+(B.X-A.X)*Offset;
        Arc(Cx,Cy,A.X-Cx,A.Y-Cy,Cy-A.Y,A.X-Cx,0,4*ArcTan(A.Bulge));
      end;
    end;
  end;

begin
  Result:=False;
  Input:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
  try
    if (Input.Size=0) or (Input.Size>MaxBytes) then Exit;
    SetLength(Raw,Input.Size);
    Input.ReadBuffer(Raw[1],Length(Raw));
  finally Input.Free; end;
  if Pos(#0,Raw)>0 then Exit;
  if Copy(Raw,1,3)=#$EF#$BB#$BF then Delete(Raw,1,3);
  Lines:=TStringList.Create; Fields:=TStringList.Create;
  try
    Lines.Text:=Trim(Raw);
    if Odd(Lines.Count) then Exit;
    Inside:=False; Ended:=False; Valid:=True; InPolyline:=False;
    Total:=0; I:=0;
    Decimal:=DefaultFormatSettings; Decimal.DecimalSeparator:='.';
    while (I<Lines.Count) and Valid do
    begin
      Code:=Trim(Lines[I]); Entity:=Trim(Lines[I+1]); Inc(I,2);
      if Code='999' then Continue;
      if Code<>'0' then Exit;
      Fields.Clear; Vertices:=nil; Fits:=nil;
      while (I<Lines.Count) and (Trim(Lines[I])<>'0') do
      begin
        Code:=Trim(Lines[I]); Value:=Trim(Lines[I+1]); Inc(I,2);
        if not TryStrToInt(Code,Points) or (Points<0) then Exit;
        if Fields.IndexOfName(Code)<0 then Fields.Add(Code+'='+Value);
        if not Inside or not MatchStr(Entity,['LWPOLYLINE','SPLINE']) then Continue;
        case Code of
          '10': Push(Vertices,Point3(Number(Value),NaN));
          '20': if Length(Vertices)>0 then Vertices[High(Vertices)].Y:=Number(Value);
          '42': if Length(Vertices)>0 then Vertices[High(Vertices)].Bulge:=Number(Value);
          '11': Push(Fits,Point3(Number(Value),NaN));
          '21': if Length(Fits)>0 then Fits[High(Fits)].Y:=Number(Value);
        end;
      end;
      if Entity='EOF' then begin Ended:=True; Break; end;
      if InPolyline and not MatchStr(Entity,['VERTEX','SEQEND']) then Exit;
      if Entity='SECTION' then Inside:=Fields.Values['2']='ENTITIES'
      else if Entity='ENDSEC' then Inside:=False;
      if not Inside then Continue;
      Flags:=0; TryStrToInt(Fields.Values['70'],Flags);
      InPaper:=(N('67',0)<>0) or ((Fields.Values['410']<>'') and not SameText(Fields.Values['410'],'MODEL'));
      P:=Point3(N('10',NaN),N('20',NaN),N('42',0));
      case Entity of
        'POLYLINE': begin Legacy:=nil; InPolyline:=True; Closed:=Odd(Flags); Paper:=InPaper or ((Flags and 120)<>0); end;
        'VERTEX': if InPolyline then Push(Legacy,P);
        'SEQEND': begin if InPolyline and not Paper then DrawPolyline(Legacy,Closed); InPolyline:=False; end;
      end;
      if InPaper then Continue;
      case Entity of
        'LINE': Segment(P,Point3(N('11',NaN),N('21',NaN)));
        'LWPOLYLINE': DrawPolyline(Vertices,Odd(Flags));
        'SPLINE': if Length(Fits)>=2 then Add(Fits) else Add(Vertices);
        'ARC','CIRCLE','ELLIPSE':
          begin
            Ux:=N('40',NaN); Uy:=0; Ratio:=1; StartAngle:=0; EndAngle:=Turn;
            if Entity='ARC' then
            begin StartAngle:=N('50',NaN)*Pi/180; EndAngle:=N('51',NaN)*Pi/180; end
            else if Entity='ELLIPSE' then
            begin
              Ux:=N('11',NaN); Uy:=N('21',NaN); Ratio:=N('40',NaN);
              StartAngle:=N('41',0); EndAngle:=N('42',Turn);
            end;
            Delta:=EndAngle-StartAngle;
            if IsNan(Delta) or IsInfinite(Delta) or (Ratio<=0) or ((Entity<>'ELLIPSE') and (Ux<=0)) then Exit;
            Sweep:=FMod(FMod(Delta,Turn)+Turn,Turn);
            if Sweep=0 then Sweep:=Turn;
            Arc(P.X,P.Y,Ux,Uy,-Uy*Ratio,Ux*Ratio,StartAngle,Sweep);
          end;
      end;
    end;
  finally Fields.Free; Lines.Free; end;
  if not Ended or Inside or InPolyline or not Valid or (Length(Paths)=0) then Exit;
  XMin:=Infinity; XMax:=-Infinity; YMin:=Infinity; YMax:=-Infinity;
  for I:=0 to High(Paths) do
    for P in Paths[I] do
    begin
      XMin:=Min(XMin,P.X); XMax:=Max(XMax,P.X);
      YMin:=Min(YMin,P.Y); YMax:=Max(YMax,P.Y);
    end;
  Scale:=(Edge-32)/Max(1e-12,Max(XMax-XMin,YMax-YMin));
  Image:=TFPMemoryImage.Create(Edge,Edge);
  Writer:=TFPWriterPNG.Create;
  try
    Ink:=FPColor($2222,$3131,$3f3f,$ffff);
    for Y:=0 to Edge-1 do for X:=0 to Edge-1 do Image.Colors[X,Y]:=colWhite;
    for I:=0 to High(Paths) do
      for J:=1 to High(Paths[I]) do
      begin
        P:=Paths[I][J-1]; Q:=Paths[I][J];
        Steps:=Max(1,Ceil(Scale*Max(Abs(Q.X-P.X),Abs(Q.Y-P.Y))));
        for K:=0 to Steps do
        begin
          T:=K/Steps;
          X:=Edge div 2+Round((P.X-(XMin+XMax)/2+(Q.X-P.X)*T)*Scale);
          Y:=Edge div 2-Round((P.Y-(YMin+YMax)/2+(Q.Y-P.Y)*T)*Scale);
          Image.Colors[X,Y]:=Ink;
        end;
      end;
    Image.SaveToStream(Output,Writer);
    Result:=True;
  finally Writer.Free; Image.Free; end;
end;

end.
