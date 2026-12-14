unit wlpptthumb;
{$mode objfpc}{$H+}

interface

uses Classes;

function RenderPowerPointThumbnail(Output:TStream; const Path:string):Boolean;

implementation

uses SysUtils, Math, wlcompound, wlwordthumb;

type
  TPptRecord = record
    Kind, Instance: Word;
    Container: Boolean;
    Start, Stop: Integer;
  end;

procedure Require(Valid:Boolean);
begin
  if not Valid then raise EReadError.Create('Unsupported or damaged legacy PowerPoint presentation');
end;

function ReadRecord(const Data:TBytes; Offset:Cardinal; Limit:Integer):TPptRecord;
var Header:Word; LengthBytes:Cardinal;
begin
  Require((Limit<=Length(Data)) and (Limit>=8) and (Offset<=Cardinal(Limit-8)));
  Header:=CompoundUInt16(Data,Offset);
  Result.Kind:=CompoundUInt16(Data,Offset+2);
  Result.Instance:=Header shr 4;
  Result.Container:=Header and 15=15;
  Result.Start:=Integer(Offset)+8;
  LengthBytes:=CompoundUInt32(Data,Offset+4);
  Require(LengthBytes<=Cardinal(Limit-Result.Start));
  Result.Stop:=Result.Start+Integer(LengthBytes);
end;

function PowerPointText(Compound:TThumbnailCompound):UnicodeString;
const TextLimit=2400; Missing=Cardinal($FFFFFFFF);
var Current, Data:TBytes; Lookup:TCompoundWords;
  User, Edit, Directory, Document, Slide, List, RecordItem:TPptRecord;
  EditOffset, Previous, DocumentId, SlideId, Header, First, Count, Index:Cardinal;
  Edits, Position, InnerPosition, Visited, Records, Remaining:Integer;
  Found:Boolean;

  procedure Collect(const Item:TPptRecord);
  var I, Size, Width, Offset:Integer; Text:UnicodeString;
  begin
    if (Item.Kind<>4000) and (Item.Kind<>4008) then Exit;
    Width:=1;
    if Item.Kind=4000 then Width:=2;
    Size:=Min((Item.Stop-Item.Start) div Width,Remaining);
    SetLength(Text,Size);
    for I:=1 to Size do
    begin
      Offset:=Item.Start+(I-1)*Width;
      if Width=2 then Text[I]:=WideChar(CompoundUInt16(Data,Offset))
      else Text[I]:=WideChar(Data[Offset]);
    end;
    Result:=Result+Text+#13;
    Dec(Remaining,Max(1,Size));
  end;

  procedure CollectShapes(const Parent:TPptRecord; Depth:Integer);
  var Child:TPptRecord; At:Integer;
  begin
    Require(Depth<32);
    At:=Parent.Start;
    while (At<Parent.Stop) and (Remaining>0) do
    begin
      Inc(Records);
      Require(Records<=250000);
      Child:=ReadRecord(Data,At,Parent.Stop);
      At:=Child.Stop;
      if Child.Container or (Child.Kind=$F00D) then CollectShapes(Child,Depth+1)
      else Collect(Child);
    end;
  end;

begin
  Result:='';
  Current:=Compound.ReadStream('Current User');
  Data:=Compound.ReadStream('PowerPoint Document');
  User:=ReadRecord(Current,0,Length(Current));
  Require((User.Kind=4086) and (User.Stop-User.Start>=12) and
    (CompoundUInt32(Current,User.Start+4)=$E391C05F));
  EditOffset:=CompoundUInt32(Current,User.Start+8);
  SetLength(Lookup,1 shl 20);
  FillDWord(Lookup[0],Length(Lookup),Missing);
  Edits:=0; Visited:=0; DocumentId:=Missing;
  while EditOffset<>0 do
  begin
    Edit:=ReadRecord(Data,EditOffset,Length(Data));
    Require((Edits<256) and (Edit.Kind=4085) and (Edit.Stop-Edit.Start>=28));
    if Edits=0 then DocumentId:=CompoundUInt32(Data,Edit.Start+16);
    Inc(Edits);
    Directory:=ReadRecord(Data,CompoundUInt32(Data,Edit.Start+12),Length(Data));
    Require(Directory.Kind=6002);
    Position:=Directory.Start;
    while Position<Directory.Stop do
    begin
      Require(Position<=Directory.Stop-4);
      Header:=CompoundUInt32(Data,Position); Inc(Position,4);
      Count:=Header shr 20; First:=Header and $FFFFF;
      Require((Count>0) and (Count<=Cardinal((Directory.Stop-Position) div 4)) and
        (First+Count<=Cardinal(Length(Lookup))) and (Visited+Integer(Count)<=100000));
      Inc(Visited,Count);
      for Index:=First to First+Count-1 do
      begin
        if Lookup[Index]=Missing then Lookup[Index]:=CompoundUInt32(Data,Position);
        Inc(Position,4);
      end;
    end;
    Previous:=CompoundUInt32(Data,Edit.Start+8);
    Require(Previous<EditOffset);
    EditOffset:=Previous;
  end;
  Require(DocumentId<Cardinal(Length(Lookup)));
  Require(Lookup[DocumentId]<>Missing);
  Document:=ReadRecord(Data,Lookup[DocumentId],Length(Data));
  Require((Document.Kind=1000) and Document.Container);
  SlideId:=Missing; Found:=False; Remaining:=TextLimit;
  Position:=Document.Start;
  while Position<Document.Stop do
  begin
    List:=ReadRecord(Data,Position,Document.Stop);
    Position:=List.Stop;
    if (List.Kind<>4080) or (List.Instance<>0) then Continue;
    InnerPosition:=List.Start;
    while InnerPosition<List.Stop do
    begin
      RecordItem:=ReadRecord(Data,InnerPosition,List.Stop);
      InnerPosition:=RecordItem.Stop;
      if RecordItem.Kind=1011 then
      begin
        if Found then Break;
        Require(RecordItem.Stop-RecordItem.Start>=4);
        SlideId:=CompoundUInt32(Data,RecordItem.Start); Found:=True;
      end
      else if Found and (Remaining>0) then Collect(RecordItem);
    end;
    Break;
  end;
  Require(Found and (SlideId<Cardinal(Length(Lookup))));
  Require(Lookup[SlideId]<>Missing);
  Slide:=ReadRecord(Data,Lookup[SlideId],Length(Data));
  Require((Slide.Kind=1006) and Slide.Container);
  Records:=0;
  if Remaining>0 then CollectShapes(Slide,0);
end;

function RenderPowerPointThumbnail(Output:TStream; const Path:string):Boolean;
var Input:TFileStream; Compound:TThumbnailCompound; Text:UnicodeString;
begin
  Input:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
  try
    Compound:=TThumbnailCompound.Create(Input);
    try Text:=PowerPointText(Compound); finally Compound.Free; end;
  finally Input.Free; end;
  Result:=RenderOfficeTextThumbnail(Output,Text);
end;

end.
