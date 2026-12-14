unit wlcompound;
{$mode objfpc}{$H+}

interface

uses Classes, SysUtils;

type
  TCompoundWords = array of Cardinal;
  TCompoundEntry = record
    Name: UnicodeString;
    Kind: Byte;
    Left, Right, Child, Start: Cardinal;
    Size: QWord;
  end;

  TThumbnailCompound = class
  private
    Data, Mini: TBytes;
    SectorSize, SectorCount: Integer;
    Fat, MiniFat: TCompoundWords;
    Entries: array of TCompoundEntry;
    procedure AppendSectorWords(Id: Cardinal; var Words: TCompoundWords);
    function ReadChain(Id: Cardinal; const Table: TCompoundWords; Size: Integer; Small: Boolean): TBytes;
  public
    constructor Create(Input: TStream);
    function ReadStream(const Name: UnicodeString): TBytes;
  end;

function CompoundUInt16(const Data: TBytes; Offset: Integer): Word;
function CompoundUInt32(const Data: TBytes; Offset: Integer): Cardinal;

implementation

const
  MaxBytes = 16 * 1024 * 1024;
  EndChain = Cardinal($FFFFFFFE);
  FreeSector = Cardinal($FFFFFFFF);
  Signature: array[0..7] of Byte = ($D0,$CF,$11,$E0,$A1,$B1,$1A,$E1);

procedure Require(Valid: Boolean);
begin
  if not Valid then raise EReadError.Create('Invalid Office compound file');
end;

function CompoundUInt16(const Data: TBytes; Offset: Integer): Word;
begin
  Require((Offset>=0) and (Offset<=Length(Data)-2));
  Result:=Word(Data[Offset]) or (Word(Data[Offset+1]) shl 8);
end;

function CompoundUInt32(const Data: TBytes; Offset: Integer): Cardinal;
begin
  Require((Offset>=0) and (Offset<=Length(Data)-4));
  Result:=Cardinal(Data[Offset]) or (Cardinal(Data[Offset+1]) shl 8) or
    (Cardinal(Data[Offset+2]) shl 16) or (Cardinal(Data[Offset+3]) shl 24);
end;

procedure TThumbnailCompound.AppendSectorWords(Id: Cardinal; var Words: TCompoundWords);
var Offset, Count, Start, I: Integer;
begin
  Require(Id<Cardinal(SectorCount));
  Offset:=(Integer(Id)+1)*SectorSize;
  Count:=SectorSize div 4;
  Start:=Length(Words);
  SetLength(Words,Start+Count);
  for I:=0 to Count-1 do Words[Start+I]:=CompoundUInt32(Data,Offset+I*4);
end;

function TThumbnailCompound.ReadChain(Id: Cardinal; const Table: TCompoundWords;
  Size: Integer; Small: Boolean): TBytes;
var Seen: array of Boolean; UnitSize, Count, Used, Offset, Take: Integer;
begin
  Result:=nil;
  if Size=0 then Exit;
  if Small then begin UnitSize:=64; Count:=Length(Mini) div 64; end
  else begin UnitSize:=SectorSize; Count:=SectorCount; end;
  SetLength(Seen,Count);
  if Size<0 then SetLength(Result,Count*UnitSize)
  else
  begin
    Require((Size<=MaxBytes) and (Size<=Count*UnitSize));
    SetLength(Result,Size);
  end;
  Used:=0;
  while Id<>EndChain do
  begin
    Require((Id<Cardinal(Count)) and (Id<Cardinal(Length(Table))));
    Require(not Seen[Id] and (Used<Length(Result)));
    Seen[Id]:=True;
    Take:=UnitSize;
    if Take>Length(Result)-Used then Take:=Length(Result)-Used;
    if Small then Move(Mini[Integer(Id)*UnitSize],Result[Used],Take)
    else
    begin
      Offset:=(Integer(Id)+1)*UnitSize;
      Move(Data[Offset],Result[Used],Take);
    end;
    Inc(Used,Take);
    Id:=Table[Id];
  end;
  Require((Size<0) or (Used=Size));
  SetLength(Result,Used);
end;

constructor TThumbnailCompound.Create(Input: TStream);
var FatIds: TCompoundWords; Seen: array of Boolean; Directories, MiniTable: TBytes;
  Version, Shift, I, J, Offset, NameBytes, UnitCount: Integer;
  FatCount, DifatCount, Difat, MiniCount: Cardinal;
  Entry: ^TCompoundEntry;

  procedure AddFat(Id: Cardinal);
  begin
    if Id=FreeSector then Exit;
    Require((Id<Cardinal(SectorCount)) and (Cardinal(Length(FatIds))<FatCount));
    Require(not Seen[Id]);
    Seen[Id]:=True;
    SetLength(FatIds,Length(FatIds)+1);
    FatIds[High(FatIds)]:=Id;
  end;

begin
  inherited Create;
  Require((Input.Size>=512) and (Input.Size<=MaxBytes));
  SetLength(Data,Input.Size);
  Input.ReadBuffer(Data[0],Length(Data));
  Require(CompareMem(@Data[0],@Signature[0],SizeOf(Signature)));
  Require((CompoundUInt16(Data,28)=$FFFE) and (CompoundUInt16(Data,32)=6) and
    (CompoundUInt32(Data,56)=4096));
  Version:=CompoundUInt16(Data,26); Shift:=CompoundUInt16(Data,30);
  Require(((Version=3) and (Shift=9)) or ((Version=4) and (Shift=12)));
  SectorSize:=1 shl Shift;
  Require((Length(Data) mod SectorSize=0) and (Length(Data)>SectorSize));
  SectorCount:=Length(Data) div SectorSize-1;
  FatCount:=CompoundUInt32(Data,44); DifatCount:=CompoundUInt32(Data,72);
  Require((FatCount>0) and (FatCount<=Cardinal(SectorCount)) and (DifatCount<=Cardinal(SectorCount)));
  SetLength(Seen,SectorCount);
  for I:=0 to 108 do AddFat(CompoundUInt32(Data,76+I*4));
  Difat:=CompoundUInt32(Data,68);
  UnitCount:=SectorSize div 4-1;
  for I:=1 to Integer(DifatCount) do
  begin
    Require(Difat<Cardinal(SectorCount));
    Require(not Seen[Difat]);
    Seen[Difat]:=True;
    Offset:=(Integer(Difat)+1)*SectorSize;
    for J:=0 to UnitCount-1 do AddFat(CompoundUInt32(Data,Offset+J*4));
    Difat:=CompoundUInt32(Data,Offset+UnitCount*4);
  end;
  Require((Cardinal(Length(FatIds))=FatCount) and
    ((Difat=EndChain) or ((DifatCount=0) and (Difat=FreeSector))));
  for I:=0 to High(FatIds) do AppendSectorWords(FatIds[I],Fat);
  Directories:=ReadChain(CompoundUInt32(Data,48),Fat,-1,False);
  Require(Length(Directories)>=128);
  SetLength(Entries,Length(Directories) div 128);
  for I:=0 to High(Entries) do
  begin
    Offset:=I*128; Entry:=@Entries[I];
    Entry^.Kind:=Directories[Offset+66];
    if Entry^.Kind=0 then Continue;
    NameBytes:=CompoundUInt16(Directories,Offset+64);
    Require((NameBytes>=2) and (NameBytes<=64) and not Odd(NameBytes));
    Require(CompoundUInt16(Directories,Offset+NameBytes-2)=0);
    SetLength(Entry^.Name,NameBytes div 2-1);
    for J:=1 to Length(Entry^.Name) do
      Entry^.Name[J]:=WideChar(CompoundUInt16(Directories,Offset+(J-1)*2));
    Entry^.Left:=CompoundUInt32(Directories,Offset+68);
    Entry^.Right:=CompoundUInt32(Directories,Offset+72);
    Entry^.Child:=CompoundUInt32(Directories,Offset+76);
    Entry^.Start:=CompoundUInt32(Directories,Offset+116);
    Entry^.Size:=CompoundUInt32(Directories,Offset+120);
    if Version=4 then Entry^.Size:=Entry^.Size or (QWord(CompoundUInt32(Directories,Offset+124)) shl 32);
  end;
  Require((Entries[0].Kind=5) and (Entries[0].Size<=MaxBytes));
  MiniCount:=CompoundUInt32(Data,64);
  Require(MiniCount<=Cardinal(SectorCount));
  if MiniCount>0 then
  begin
    MiniTable:=ReadChain(CompoundUInt32(Data,60),Fat,Integer(MiniCount)*SectorSize,False);
    SetLength(MiniFat,Length(MiniTable) div 4);
    for I:=0 to High(MiniFat) do MiniFat[I]:=CompoundUInt32(MiniTable,I*4);
  end;
  Mini:=ReadChain(Entries[0].Start,Fat,Integer(Entries[0].Size),False);
end;

function SameStreamName(const Left, Right: UnicodeString): Boolean;
var I: Integer; A, B: WideChar;
begin
  if Length(Left)<>Length(Right) then Exit(False);
  for I:=1 to Length(Left) do
  begin
    A:=Left[I]; B:=Right[I];
    if (A>='a') and (A<='z') then A:=WideChar(Ord(A)-32);
    if (B>='a') and (B<='z') then B:=WideChar(Ord(B)-32);
    if A<>B then Exit(False);
  end;
  Result:=True;
end;

function TThumbnailCompound.ReadStream(const Name: UnicodeString): TBytes;
var Pending: TCompoundWords; Seen: array of Boolean; Id: Cardinal; Entry: TCompoundEntry;
begin
  SetLength(Pending,1); Pending[0]:=Entries[0].Child;
  SetLength(Seen,Length(Entries));
  while Length(Pending)>0 do
  begin
    Id:=Pending[High(Pending)];
    SetLength(Pending,Length(Pending)-1);
    if Id=FreeSector then Continue;
    Require((Id>0) and (Id<Cardinal(Length(Entries))));
    Require(not Seen[Id]);
    Seen[Id]:=True;
    Entry:=Entries[Id];
    if (Entry.Kind=2) and SameStreamName(Entry.Name,Name) then
    begin
      Require(Entry.Size<=MaxBytes);
      if Entry.Size<4096 then Exit(ReadChain(Entry.Start,MiniFat,Integer(Entry.Size),True));
      Exit(ReadChain(Entry.Start,Fat,Integer(Entry.Size),False));
    end;
    SetLength(Pending,Length(Pending)+2);
    Pending[High(Pending)-1]:=Entry.Left;
    Pending[High(Pending)]:=Entry.Right;
  end;
  raise EReadError.Create('Missing Office compound stream');
end;

end.
