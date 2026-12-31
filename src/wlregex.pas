unit wlregex;
{$mode objfpc}{$H+}
interface
function TemplateRegexReplace(const Value,Pattern,Flags,Replacement:string;out Output:string):Boolean;
implementation
uses SysUtils,StrUtils,wldynlib,Math,Character;

type
  TOffsets=array[0..199] of SizeUInt;
  POffsets=^TOffsets;

const ReplacementLimit=8192;

function ReplaceFrom(const Value,Pattern,Flags,Replacement:string;out Output:string; SearchByte:SizeInt; OuterNames:TStringArray=nil; OuterCaptureInBranch:Boolean=False;
  InternalMarkerBytes:SizeInt=0):Boolean;
const
  Caseless=$00000008; DollarEndOnly=$00000010; DotAll=$00000020; Multiline=$00000400; Utf=$00080000;
  NoMatch=-1; OutputLimit=1024*1024;
  InfoNameCount=17; InfoNameEntrySize=18; InfoNameTable=19;
  InfoNewline=20; NewlineCRLF=3; NewlineAny=4; NewlineAnyCRLF=5;
var
  Lib:TLibHandle;
  Compile:function(P:PChar; L:SizeUInt; Options:Cardinal; var Error:LongInt;
    var Offset:SizeUInt; Context:Pointer):Pointer;cdecl;
  CreateData:function(Code,Context:Pointer):Pointer;cdecl;
  CreateContext:function(Context:Pointer):Pointer;cdecl;
  SetLimit,SetDepth:function(Context:Pointer; Limit:Cardinal):LongInt;cdecl;
  Match:function(Code:Pointer; Subject:PChar; L,Start:SizeUInt; Options:Cardinal;
    Data,Context:Pointer):LongInt;cdecl;
  Vector:function(Data:Pointer):POffsets;cdecl;
  PatternInfo:function(Code:Pointer; What:Cardinal; Where:Pointer):LongInt;cdecl;
  FreeCode,FreeData,FreeContext:procedure(P:Pointer);cdecl;
  Code,Data,Context:Pointer;
  Options,CaptureCount,NewlineConvention:Cardinal; Error,Count,I,Group,Width,Two:LongInt;
  ErrorAt,Start,Last,A,B:SizeUInt; Offsets:POffsets;
  Flag,Next:Char; Global:Boolean;
  NameCount,NameEntrySize,NameIndex:Cardinal;
  NameTable,NameEntry:PByte;
  Closing:SizeInt;
  ReplacementName:string;

  type
    TCaptureSpan=record PrefixSize,SuffixSize:SizeInt; end;
    TCaptureSpans=array of TCaptureSpan;
    TBranchSpans=array of TCaptureSpans;
    TClassRange=record First,Last:Integer; end;
    TClassRanges=array of TClassRange;
    TClassBytes=set of AnsiChar;
  const NoCaptures:array of TCaptureSpan=();

  const LiteralEscapeBytes=[#9..#13,' '..'/',':'..'@','['..#96,'{'..'~'];

  function ReadHexEscape(const Pattern:string; var Position:SizeInt; Last:SizeInt; out Number:Integer):Boolean;
  var First,Finish,Index:SizeInt; Digit:Integer;
  begin
    Result:=False;
    First:=Position;
    Finish:=First+1;
    if (First<=Last) and (Pattern[First]='{') then
    begin
      Inc(First);
      if (Position>1) and (Pattern[Position-1]='N') then
      begin
        if Copy(Pattern,First,2)<>'U+' then Exit;
        Inc(First,2);
      end;
      Finish:=PosEx('}',Pattern,First)-1;
      if Finish>=Last then Exit;
      Position:=Finish+2;
    end
    else
    begin
      Finish:=First-1;
      while (Finish<Last) and (Finish<First+1) and
        (Pattern[Finish+1] in ['0'..'9','a'..'f','A'..'F']) do Inc(Finish);
      Position:=Finish+1;
    end;
    if (Finish<First) or (Finish>Last) then Exit;
    Number:=0;
    for Index:=First to Finish do
    begin
      case Pattern[Index] of
        '0'..'9': Digit:=Ord(Pattern[Index])-Ord('0');
        'a'..'f': Digit:=Ord(Pattern[Index])-Ord('a')+10;
        'A'..'F': Digit:=Ord(Pattern[Index])-Ord('A')+10;
        else Exit;
      end;
      Number:=Number*16+Digit;
      if Number>$10FFFF then Exit;
    end;
    Result:=(Number<$D800) or (Number>$DFFF);
  end;

  function ReadNumericEscape(const Pattern:string; var Position:SizeInt;
    Last:SizeInt; out Number:Integer):Boolean;
  var Digit:Integer;
  begin
    if Pattern[Position-1]='x' then Exit(ReadHexEscape(Pattern,Position,Last,Number));
    if Pattern[Position-1]='N' then
      Exit((Copy(Pattern,Position,3)='{U+') and ReadHexEscape(Pattern,Position,Last,Number));
    Result:=False;
    if Pattern[Position-1] in ['0'..'7'] then
    begin
      Number:=Ord(Pattern[Position-1])-Ord('0');
      for Digit:=1 to 2 do
      begin
        if (Position>Last) or not (Pattern[Position] in ['0'..'7']) then Break;
        Number:=Number*8+Ord(Pattern[Position])-Ord('0');
        Inc(Position);
      end;
      Exit(True);
    end;
    if (Position>=Last) or (Pattern[Position]<>'{') then Exit;
    Inc(Position);
    if not (Pattern[Position] in ['0'..'7']) then Exit;
    Number:=0;
    while (Position<=Last) and (Pattern[Position] in ['0'..'7']) do
    begin
      Number:=Number*8+Ord(Pattern[Position])-Ord('0');
      if Number>$10FFFF then Exit;
      Inc(Position);
    end;
    if (Position>Last) or (Pattern[Position]<>'}') or
       ((Number>=$D800) and (Number<=$DFFF)) then Exit;
    Inc(Position);
    Result:=True;
  end;

  function ReadControlEscape(const Pattern:string; var Position:SizeInt;
    Last:SizeInt; out Value:Char):Boolean;
  begin
    if (Position>Last) or not (Pattern[Position] in [' '..'~']) then Exit(False);
    Value:=Chr(Ord(UpCase(Pattern[Position])) xor $40);
    Inc(Position);
    Result:=True;
  end;

  function ReadScalar(const Input:string; var Position:SizeInt; Last:SizeInt):Integer;
  var Lead,Next,Remaining,Minimum:Integer;
  begin
    Result:=-1;
    if Position>Last then Exit;
    Lead:=Ord(Input[Position]);
    Inc(Position);
    if Lead<128 then Exit(Lead);
    case Lead of
      $C2..$DF: begin Lead:=Lead and $1F; Remaining:=1; Minimum:=$80; end;
      $E0..$EF: begin Lead:=Lead and $0F; Remaining:=2; Minimum:=$800; end;
      $F0..$F4: begin Lead:=Lead and $07; Remaining:=3; Minimum:=$10000; end;
      else Exit;
    end;
    while Remaining>0 do
    begin
      if Position>Last then Exit;
      Next:=Ord(Input[Position]);
      if (Next and $C0)<>$80 then Exit;
      Lead:=(Lead shl 6) or (Next and $3F);
      Inc(Position);
      Dec(Remaining);
    end;
    if (Lead>=Minimum) and (Lead<=$10FFFF) and ((Lead<$D800) or (Lead>$DFFF)) then Result:=Lead;
  end;

  function ScalarCategory(Scalar:SizeInt):TUnicodeCategory;
  begin
    if Scalar<=$FFFF then Exit(TCharacter.GetUnicodeCategory(WideChar(Scalar)));
    {$IF FPC_FULLVERSION >= 30300}
    Result:=TCharacter.GetUnicodeCategory(UCS4Char(Scalar));
    {$ELSE}
    Result:=TCharacter.GetUnicodeCategory(WideChar($FFFD));
    {$ENDIF}
  end;

  function MatchesSpecialProperty(Kind:Char; Scalar:Integer):Boolean;
  var Member:Boolean;
  begin
    if Scalar<0 then Exit(False);
    case Kind of
      'h','H': Result:=((Scalar=9) or (Scalar=32) or (Scalar=$A0) or
        (Scalar=$1680) or (Scalar=$180E) or ((Scalar>=$2000) and (Scalar<=$200A)) or
        (Scalar=$202F) or (Scalar=$205F) or (Scalar=$3000))=(Kind='h');
      'v','V': Result:=(((Scalar>=10) and (Scalar<=13)) or
        (Scalar=$85) or (Scalar=$2028) or (Scalar=$2029))=(Kind='v');
      's','S': Result:=(MatchesSpecialProperty('h',Scalar) or MatchesSpecialProperty('v',Scalar))=(Kind='s');
      'a','A': Result:=(Scalar>=0) and ((Scalar<128)=(Kind='a'));
      'u','U': Result:=(Scalar>=0) and (((Scalar>=$A0) or (Scalar=Ord('$')) or
        (Scalar=Ord('@')) or (Scalar=96))=(Kind='u'));
      'g','G','p','P':
        begin
          Member:=not (ScalarCategory(Scalar) in
            [TUnicodeCategory.ucControl,TUnicodeCategory.ucSurrogate,
             TUnicodeCategory.ucPrivateUse,TUnicodeCategory.ucUnassigned,
             TUnicodeCategory.ucLineSeparator,TUnicodeCategory.ucParagraphSeparator]);
          Member:=Member and (Scalar<>$61C) and ((Scalar<$2066) or (Scalar>$2069));
          if UpCase(Kind)='G' then
            Member:=Member and (Scalar<>$180E) and
              (ScalarCategory(Scalar)<>TUnicodeCategory.ucSpaceSeparator);
          Result:=Member=(Kind in ['g','p']);
        end;
      'q','Q': Result:=((ScalarCategory(Scalar) in
        [TUnicodeCategory.ucConnectPunctuation..TUnicodeCategory.ucOtherPunctuation]) or
        ((Scalar<128) and (ScalarCategory(Scalar) in
         [TUnicodeCategory.ucMathSymbol..TUnicodeCategory.ucOtherSymbol])))=(Kind='q');
      'x','X': Result:=(((Scalar>=48) and (Scalar<=57)) or
        ((Scalar>=65) and (Scalar<=70)) or ((Scalar>=97) and (Scalar<=102)) or
        ((Scalar>=$FF10) and (Scalar<=$FF19)) or ((Scalar>=$FF21) and (Scalar<=$FF26)) or
        ((Scalar>=$FF41) and (Scalar<=$FF46)))=(Kind='x');
      else Result:=False;
    end;
  end;

  function MatchesSpecialPropertyClass(const Kinds:TClassBytes; Scalar:Integer):Boolean;
  var Kind:Char;
  begin
    for Kind in ['h','H','v','V','s','S','u','U','a','A','g','G','p','P','q','Q','x','X'] do
      if (Kind in Kinds) and MatchesSpecialProperty(Kind,Scalar) then Exit(True);
    Result:=False;
  end;


  const
    LetterCategories=[TUnicodeCategory.ucUppercaseLetter..TUnicodeCategory.ucOtherLetter];
    NumberCategories=[TUnicodeCategory.ucDecimalNumber..TUnicodeCategory.ucOtherNumber];
    WordCategories=LetterCategories+NumberCategories+
      [TUnicodeCategory.ucNonSpacingMark,TUnicodeCategory.ucConnectPunctuation];
    AllCategories=[Low(TUnicodeCategory)..High(TUnicodeCategory)];

  function ReadCategory(const Pattern:string; var At:SizeInt; Last:SizeInt; out Categories:TUnicodeCategorySet; out PropertyKind:Char):Boolean;
  const Names:array[TUnicodeCategory] of string[2]=(
    'Lu','Ll','Lt','Lm','Lo','Mn','Mc','Me','Nd','Nl','No',
    'Pc','Pd','Ps','Pe','Pi','Pf','Po','Sm','Sc','Sk','So',
    'Zs','Zl','Zp','Cc','Cf','Cs','Co','Cn');
  var Name:string; Category:TUnicodeCategory; Finish:SizeInt; Negated:Boolean; ByteValue:Char; Normalized:string;
  begin
    Categories:=[];
    PropertyKind:=#0;
    if At>Last then Exit(False);
    if Pattern[At]='{' then
    begin
      Finish:=PosEx('}',Pattern,At+1);
      if (Finish=0) or (Finish>Last) then Exit(False);
      Name:=Copy(Pattern,At+1,Finish-At-1);
      At:=Finish+1;
    end
    else
    begin
      Name:=Pattern[At];
      Inc(At);
    end;
    Negated:=Copy(Name,1,1)='^';
    if Negated then Delete(Name,1,1);
    Normalized:='';
    for ByteValue in Name do
      if not (ByteValue in [#9..#13,' ','-','_']) then
        Normalized:=Normalized+UpCase(ByteValue);
    Name:=Normalized;
    if (Name='XPS') or (Name='XSP') then
    begin
      if Negated then PropertyKind:='S' else PropertyKind:='s';
      Exit(True);
    end;
    if Name='ASCII' then
    begin
      if Negated then PropertyKind:='A' else PropertyKind:='a';
      Exit(True);
    end;
    if Name='XUC' then
    begin
      if Negated then PropertyKind:='U' else PropertyKind:='u';
      Exit(True);
    end;
    for Category:=Low(TUnicodeCategory) to High(TUnicodeCategory) do
      if (Name=UpperCase(Names[Category])) or (Name=Copy(Names[Category],1,1)) then
        Include(Categories,Category);
    if (Name='L&') or (Name='LC') then
      Categories:=[TUnicodeCategory.ucUppercaseLetter,TUnicodeCategory.ucLowercaseLetter,TUnicodeCategory.ucTitlecaseLetter];
    if Name='XAN' then Categories:=LetterCategories+NumberCategories;
    if Name='XWD' then Categories:=WordCategories;
    if Name='ANY' then Categories:=[Low(TUnicodeCategory)..High(TUnicodeCategory)];
    Result:=Categories<>[];
    if Result and Negated then
      Categories:=[Low(TUnicodeCategory)..High(TUnicodeCategory)]-Categories;
  end;

  function ParseBracketClass(const Pattern:string; PatternAt,AtomEnd:SizeInt; UnicodeProperties:Boolean;
    out ClassBytes,PropertyKinds:TClassBytes; out ClassRanges:TClassRanges; out ClassCategories:TUnicodeCategorySet; out Negated:Boolean):Boolean;
  const
    DigitBytes=['0'..'9'];
    SpaceBytes=[#9,#10,#12,#13,' '];
    WordBytes=['0'..'9','a'..'z','A'..'Z','_'];
    AllBytes=[#0..#255];
  var Index,FirstMember,Endpoint:SizeInt; LowCode,HighCode:Integer; Member:AnsiChar;
    IsSingle,HighSingle:Boolean;
    Members:set of AnsiChar;

    procedure AddClassRange(First,Last:Integer);
    begin
      Endpoint:=Length(ClassRanges);
      SetLength(ClassRanges,Endpoint+1);
      ClassRanges[Endpoint].First:=First;
      ClassRanges[Endpoint].Last:=Last;
    end;

    function ReadPosixClass:Boolean;
    const Letters=['a'..'z','A'..'Z'];
    var Finish:SizeInt; Name:string; Bytes:TClassBytes; Invert:Boolean;
      Categories:TUnicodeCategorySet; PropertyKind:Char;
    begin
      Finish:=PosEx(':]',Pattern,Index+2);
      if (Finish=0) or (Finish+1>=AtomEnd) then Exit(False);
      Name:=Copy(Pattern,Index+2,Finish-Index-2);
      Invert:=Copy(Name,1,1)='^';
      if Invert then Delete(Name,1,1);
      if UnicodeProperties then
      begin
        Categories:=[];
        PropertyKind:=#0;
        case Name of
          'alnum': Categories:=LetterCategories+NumberCategories;
          'alpha': Categories:=LetterCategories;
          'ascii': PropertyKind:='a';
          'blank': PropertyKind:='h';
          'cntrl': Categories:=[TUnicodeCategory.ucControl];
          'digit': Categories:=[TUnicodeCategory.ucDecimalNumber];
          'lower': Categories:=[TUnicodeCategory.ucLowercaseLetter];
          'space': PropertyKind:='s';
          'upper': Categories:=[TUnicodeCategory.ucUppercaseLetter];
          'word': Categories:=WordCategories;
          'graph': PropertyKind:='g';
          'print': PropertyKind:='p';
          'punct': PropertyKind:='q';
          'xdigit': PropertyKind:='x';
          else Exit(False);
        end;
        if ((Options and Caseless)<>0) and ((Name='lower') or (Name='upper')) then
          Categories:=[TUnicodeCategory.ucLowercaseLetter,TUnicodeCategory.ucUppercaseLetter,
            TUnicodeCategory.ucTitlecaseLetter];
        if PropertyKind<>#0 then
        begin
          if Invert then PropertyKind:=UpCase(PropertyKind);
          Include(PropertyKinds,PropertyKind);
        end
        else
        begin
          if Invert then Categories:=AllCategories-Categories;
          ClassCategories:=ClassCategories+Categories;
        end;
        Index:=Finish+2;
        Exit(True);
      end;
      case Name of
        'alnum': Bytes:=Letters+DigitBytes;
        'alpha': Bytes:=Letters;
        'ascii': Bytes:=[#0..#127];
        'blank': Bytes:=[#9,' '];
        'cntrl': Bytes:=[#0..#31,#127];
        'digit': Bytes:=DigitBytes;
        'graph': Bytes:=['!'..'~'];
        'lower': Bytes:=['a'..'z'];
        'print': Bytes:=[' '..'~'];
        'punct': Bytes:=['!'..'~']-Letters-DigitBytes;
        'space': Bytes:=SpaceBytes+[#11];
        'upper': Bytes:=['A'..'Z'];
        'word': Bytes:=WordBytes;
        'xdigit': Bytes:=DigitBytes+['a'..'f','A'..'F'];
        else Exit(False);
      end;
      if ((Options and Caseless)<>0) and ((Name='lower') or (Name='upper')) then
        Bytes:=Letters;
      if Invert then Bytes:=AllBytes-Bytes;
      Members:=Members+Bytes;
      Index:=Finish+2;
      Result:=True;
    end;

    function ReadMember(out Number:Integer; out SingleByte:Boolean):Boolean;
    var ByteValue,PropertyKind:AnsiChar; Categories:TUnicodeCategorySet;
    begin
      Result:=False;
      if Index>=AtomEnd then Exit;
      SingleByte:=True;
      if Copy(Pattern,Index,2)='[:' then
      begin
        SingleByte:=False;
        Number:=0;
        Exit(ReadPosixClass);
      end;
      if Ord(Pattern[Index])>127 then
      begin
        Number:=ReadScalar(Pattern,Index,AtomEnd-1);
        Exit(Number>=0);
      end;
      ByteValue:=Pattern[Index];
      Inc(Index);
      if ByteValue=#92 then
      begin
        if Index>=AtomEnd then Exit;
        ByteValue:=Pattern[Index];
        Inc(Index);
        SingleByte:=not (ByteValue in ['d','D','s','S','w','W','h','H','v','V','p','P']);
        Number:=0;
        if UnicodeProperties then
          case ByteValue of
            'd': begin ClassCategories:=ClassCategories+[TUnicodeCategory.ucDecimalNumber]; Exit(True); end;
            'D': begin ClassCategories:=ClassCategories+(AllCategories-[TUnicodeCategory.ucDecimalNumber]); Exit(True); end;
            'w': begin ClassCategories:=ClassCategories+WordCategories; Exit(True); end;
            'W': begin ClassCategories:=ClassCategories+(AllCategories-WordCategories); Exit(True); end;
            's','S': begin Include(PropertyKinds,ByteValue); Exit(True); end;
          end;
        case ByteValue of
          'd': Members:=Members+DigitBytes;
          'D': Members:=Members+(AllBytes-DigitBytes);
          's': Members:=Members+SpaceBytes;
          'S': Members:=Members+(AllBytes-SpaceBytes);
          'w': Members:=Members+WordBytes;
          'W': Members:=Members+(AllBytes-WordBytes);
          'p','P':
            begin
              if not ReadCategory(Pattern,Index,AtomEnd-1,Categories,PropertyKind) then Exit;
              if PropertyKind<>#0 then
              begin
                if ByteValue='P' then PropertyKind:=Chr(Ord(PropertyKind) xor $20);
                Include(PropertyKinds,PropertyKind);
                Number:=0;
                Exit(True);
              end;
              if ByteValue='P' then
                Categories:=[Low(TUnicodeCategory)..High(TUnicodeCategory)]-Categories;
              ClassCategories:=ClassCategories+Categories;
            end;
          'N':
            begin
              if Copy(Pattern,Index,3)<>'{U+' then Exit;
              Exit(ReadHexEscape(Pattern,Index,AtomEnd-1,Number));
            end;
          'x','o','0'..'7':
            begin
              Exit(ReadNumericEscape(Pattern,Index,AtomEnd-1,Number));
            end;
          'c': if not ReadControlEscape(Pattern,Index,AtomEnd-1,ByteValue) then Exit;
          'b': ByteValue:=#8;
          'a': ByteValue:=#7;
          'e': ByteValue:=#27;
          't': ByteValue:=#9;
          'n': ByteValue:=#10;
          'h','H','v','V': Include(PropertyKinds,ByteValue);
          'f': ByteValue:=#12;
          'r': ByteValue:=#13;
          else
            if Ord(ByteValue)>127 then
            begin
              Dec(Index);
              Number:=ReadScalar(Pattern,Index,AtomEnd-1);
              Exit(Number>=0);
            end
            else if not (ByteValue in LiteralEscapeBytes) then Exit;
        end;
      end
      else if (ByteValue=']') and (Index-1<>FirstMember) then Exit;
      Number:=Ord(ByteValue);
      Result:=True;
    end;

  begin
    Result:=False;
    if (AtomEnd-PatternAt<2) or (Pattern[PatternAt]<>'[') or (Pattern[AtomEnd]<>']') then Exit;
    Index:=PatternAt+1;
    Negated:=Pattern[Index]='^';
    if Negated then Inc(Index);
    FirstMember:=Index;
    if Index>=AtomEnd then Exit;
    Members:=[];
    SetLength(ClassRanges,0);
    PropertyKinds:=[];
    ClassCategories:=[];
    while Index<AtomEnd do
    begin
      if not ReadMember(LowCode,IsSingle) then Exit;
      HighCode:=LowCode;
      if (Index+1<AtomEnd) and (Pattern[Index]='-') then
      begin
        Inc(Index);
        if not IsSingle or not ReadMember(HighCode,HighSingle) or
          not HighSingle or (HighCode<LowCode) then Exit;
      end;
      if not IsSingle then Continue;
      if (Options and Caseless)<>0 then
      begin
        if LowCode=HighCode then
          case LowCode of
            $212A: begin LowCode:=Ord('K'); HighCode:=LowCode; end;
            $017F: begin LowCode:=Ord('S'); HighCode:=LowCode; end;
          end;
        if HighCode>127 then Exit;
        if ((LowCode<=Ord('K')) and (HighCode>=Ord('K'))) or
           ((LowCode<=Ord('k')) and (HighCode>=Ord('k'))) then AddClassRange($212A,$212A);
        if ((LowCode<=Ord('S')) and (HighCode>=Ord('S'))) or
           ((LowCode<=Ord('s')) and (HighCode>=Ord('s'))) then AddClassRange($017F,$017F);
      end;
      for Endpoint:=LowCode to Min(HighCode,127) do Include(Members,AnsiChar(Endpoint));
      if HighCode>127 then AddClassRange(Max(LowCode,128),HighCode);
    end;
    ClassBytes:=Members;
    if (Options and Caseless)<>0 then
      for Member:='a' to 'z' do
        if (Member in Members) or (UpCase(Member) in Members) then
        begin
          Include(ClassBytes,Member);
          Include(ClassBytes,UpCase(Member));
        end;
    Result:=True;
  end;

  function FoldScalar(CodePoint:Integer):Integer;
  begin
    case CodePoint of
      0..127: Result:=Ord(UpCase(Char(CodePoint)));
      $212A: Result:=Ord('K');
      $017F: Result:=Ord('S');
      else Result:=CodePoint;
    end;
  end;

  function ReplaceLiteralPattern(const Pattern:string; const Captures:array of TCaptureSpan; BranchSpans:TBranchSpans=nil;
    CaptureNames:TStringArray=nil; UnicodeBoundaries:Boolean=False):Boolean;
  type TAlternative=record
      Text:string;
      StartAnchor,EndAnchor,AbsoluteStart,AbsoluteEnd:Boolean;
      StartWord,EndWord:Char;
      NextMatch,MatchEnd:SizeInt;
    end;
  var Cursor,SearchAt,Found,PatternAt,MatchSize,AtomSize,AtomEnd,LiteralStart:SizeInt; Code,Digit,QuoteEnd:Integer; LimitStart,Separator,MinCount,MaxCount,MatchedCount:Integer; Scalar:UnicodeString; Text,Subject,Needle,Literal:string; Ch,CharacterClass,Quantifier,ClassEndAnchor,RepeatedLiteral:Char; StartAnchor,EndAnchor,LineMode,AbsoluteStart,AbsoluteEnd,AnyCharacter,Lazy:Boolean; StartWord,EndWord:Char; ClassBytes,PropertyKinds:TClassBytes; ClassRanges:TClassRanges; ClassCategories:TUnicodeCategorySet; Alternatives:array of TAlternative;
    AlternativeIndex,Candidate,WinningBranch:SizeInt; Negated,ScalarAlternatives:Boolean;

    function IsWordAt(Position:SizeInt):Boolean;
    var CodePoint:Integer;
    begin
      if (Position<1) or (Position>Length(Value)) then Exit(False);
      if UnicodeBoundaries then
      begin
        while (Position>1) and ((Ord(Value[Position]) and $C0)=$80) do Dec(Position);
        CodePoint:=ReadScalar(Value,Position,Length(Value));
        Exit((CodePoint>=0) and (ScalarCategory(CodePoint) in WordCategories));
      end;
      Result:=Value[Position] in ['a'..'z','A'..'Z','0'..'9','_'];
    end;

    procedure SaveAlternative;
    begin
      SetLength(Alternatives,Length(Alternatives)+1);
      Alternatives[High(Alternatives)].Text:=Literal;
      Alternatives[High(Alternatives)].NextMatch:=-1;
      Alternatives[High(Alternatives)].StartAnchor:=StartAnchor;
      Alternatives[High(Alternatives)].EndAnchor:=EndAnchor;
      Alternatives[High(Alternatives)].AbsoluteStart:=AbsoluteStart;
      Alternatives[High(Alternatives)].AbsoluteEnd:=AbsoluteEnd;
      Alternatives[High(Alternatives)].StartWord:=StartWord;
      Alternatives[High(Alternatives)].EndWord:=EndWord;
      Literal:='';
      StartAnchor:=False; EndAnchor:=False;
      AbsoluteStart:=False; AbsoluteEnd:=False;
      StartWord:=#0; EndWord:=#0;
    end;

    function MatchLiteral(const Text:string; Position:SizeInt):SizeInt;
    var At:SizeInt; Expected,Actual:Integer;
    begin
      At:=1;
      while At<=Length(Text) do
      begin
        Expected:=ReadScalar(Text,At,Length(Text));
        Actual:=ReadScalar(Value,Position,Length(Value));
        if (Actual<0) or (FoldScalar(Expected)<>FoldScalar(Actual)) then Exit(0);
      end;
      Result:=Position;
    end;

    function FindAlternative(var Branch:TAlternative):SizeInt;
    var Finish:SizeInt;
    begin
      if ScalarAlternatives or (Branch.Text='') then Result:=SearchAt
      else Result:=PosEx(Branch.Text,Subject,SearchAt);
      while (Result>0) and (Result<=Length(Subject)+1) do
      begin
        Finish:=Result+Length(Branch.Text);
        if ScalarAlternatives then Finish:=MatchLiteral(Branch.Text,Result);
        if (Finish>0) and (not Branch.StartAnchor or (Result=1) or
            (LineMode and not Branch.AbsoluteStart and (Subject[Result-1]=#10))) and
           (not Branch.EndAnchor or (Finish>Length(Subject)) or
            (LineMode and not Branch.AbsoluteEnd and (Subject[Finish]=#10))) and
           ((Branch.StartWord=#0) or ((IsWordAt(Result-1)<>IsWordAt(Result))=(Branch.StartWord='b'))) and
           ((Branch.EndWord=#0) or ((IsWordAt(Finish-1)<>IsWordAt(Finish))=(Branch.EndWord='b'))) then
        begin
          Branch.MatchEnd:=Finish;
          Exit;
        end;
        if Branch.AbsoluteStart or (Branch.StartAnchor and not LineMode) then Break;
        if ScalarAlternatives or (Branch.Text='') then
        begin
          Inc(Result);
          while (Result<=Length(Subject)) and ((Ord(Subject[Result]) and $C0)=$80) do Inc(Result);
        end
        else Result:=PosEx(Branch.Text,Subject,Result+1);
      end;
      Result:=0;
    end;

    function FoldAscii(const Input:string):string;
    var Index:SizeInt;
    begin
      Result:=Input;
      for Index:=1 to Length(Input) do
        if Result[Index] in ['A'..'Z'] then Result[Index]:=Chr(Ord(Result[Index])+32);
    end;

    function MatchesClass(Position:SizeInt):Boolean;
    var ByteValue:Char; Number:Integer; Range:TClassRange; InClass:Boolean;
    begin
      ByteValue:=Value[Position];
      case CharacterClass of
        'L': Result:=(ByteValue=RepeatedLiteral) or
          (((Options and Caseless)<>0) and (UpCase(ByteValue)=UpCase(RepeatedLiteral)));
        '[':
          begin
            InClass:=ByteValue in ClassBytes;
            if not InClass and ((ClassCategories<>[]) or (PropertyKinds<>[]) or ((Ord(ByteValue)>127) and (Length(ClassRanges)>0))) then
            begin
              Number:=ReadScalar(Value,Position,Length(Value));
              InClass:=MatchesSpecialPropertyClass(PropertyKinds,Number) or
                ((ClassCategories<>[]) and (Number>=0) and (ScalarCategory(Number) in ClassCategories));
              for Range in ClassRanges do
                if (Number>=Range.First) and (Number<=Range.Last) then
                begin InClass:=True; Break; end;
            end;
            Result:=InClass<>Negated;
          end;
        '.': Result:=((Options and DotAll)<>0) or (ByteValue<>#10);
        'd','D': Result:=(ByteValue in ['0'..'9'])=(CharacterClass='d');
        's','S': Result:=(ByteValue in [#9,#10,#12,#13,' '])=(CharacterClass='s');
        'w','W': Result:=IsWordAt(Position)=(CharacterClass='w');
        else Result:=False;
      end;
    end;

    function ExpandReplacement(Position,MatchLength:SizeInt):string;
    var J,Closing:SizeInt; Number,TwoDigits,Width:Integer; Name:string;

      function Captured(Index:Integer):string;
      var Span:TCaptureSpan; At,StartAt,EndAt,SubjectAt:SizeInt; BranchText:string;
      begin
        if BranchSpans=nil then Span:=Captures[Index]
        else Span:=BranchSpans[WinningBranch][Index];
        if Span.PrefixSize<0 then Exit('');
        if ScalarAlternatives then
        begin
          BranchText:=Alternatives[WinningBranch].Text;
          At:=1; SubjectAt:=Position;
          while At<=Span.PrefixSize do
          begin
            ReadScalar(BranchText,At,Length(BranchText));
            ReadScalar(Value,SubjectAt,Length(Value));
          end;
          StartAt:=SubjectAt;
          EndAt:=Length(BranchText)-Span.SuffixSize;
          while At<=EndAt do
          begin
            ReadScalar(BranchText,At,Length(BranchText));
            ReadScalar(Value,SubjectAt,Length(Value));
          end;
          Exit(Copy(Value,StartAt,SubjectAt-StartAt));
        end;
        Result:=Copy(Value,Position+Span.PrefixSize,MatchLength-Span.PrefixSize-Span.SuffixSize);
      end;
    begin
      Result:=''; J:=1;
      while (J<=Length(Replacement)) and (Length(Result)<=OutputLimit) do
      begin
        if (Replacement[J]='$') and (J<Length(Replacement)) then
          case Replacement[J+1] of
            '$': begin Result:=Result+'$'; Inc(J,2); Continue; end;
            '&': begin Result:=Result+Copy(Value,Position,MatchLength); Inc(J,2); Continue; end;
            '0'..'9':
              begin
                Number:=Ord(Replacement[J+1])-Ord('0');
                Width:=1;
                if (J+2<=Length(Replacement)) and (Replacement[J+2] in ['0'..'9']) then
                begin
                  TwoDigits:=Number*10+Ord(Replacement[J+2])-Ord('0');
                  if (TwoDigits>0) and (TwoDigits<=Length(Captures)) then
                  begin Number:=TwoDigits; Width:=2; end;
                end;
                if (Number>0) and (Number<=Length(Captures)) then
                begin
                  Result:=Result+Captured(Number-1);
                  Inc(J,Width+1); Continue;
                end;
              end;
            '<':
              if CaptureNames<>nil then
              begin
                Closing:=PosEx('>',Replacement,J+2);
                if Closing>0 then
                begin
                  Name:=Copy(Replacement,J+2,Closing-J-2);
                  for Number:=0 to High(CaptureNames) do
                    if (Name<>'') and (CaptureNames[Number]=Name) then
                    begin
                      Result:=Result+Captured(Number);
                      Break;
                    end;
                  J:=Closing+1;
                  Continue;
                end;
              end;
            #96: begin Result:=Result+Copy(Value,1,Position-1); Inc(J,2); Continue; end;
            #39: begin Result:=Result+Copy(Value,Position+MatchLength,MaxInt); Inc(J,2); Continue; end;
          end;
        Result:=Result+Replacement[J];
        Inc(J);
      end;
    end;
  begin
    Result:=False;
    LineMode:=(Options and Multiline)<>0;
    StartAnchor:=(Pattern<>'') and (Pattern[1]='^');
    EndAnchor:=False; AbsoluteStart:=False; AbsoluteEnd:=False;
    StartWord:=#0; EndWord:=#0;
    Literal:=''; PatternAt:=1;
    if StartAnchor then Inc(PatternAt);
    LiteralStart:=PatternAt;
    if not StartAnchor and (Copy(Pattern,1,2)=#92+'A') then Inc(PatternAt,2);
    CharacterClass:=#0;
    ClassEndAnchor:=#0;
    AtomEnd:=Length(Pattern);
    if (AtomEnd>PatternAt) and (Pattern[AtomEnd] in ['$','z']) then
    begin
      LimitStart:=AtomEnd-1;
      while (LimitStart>=PatternAt) and (Pattern[LimitStart]=#92) do Dec(LimitStart);
      if (Pattern[AtomEnd]='$') and not Odd(AtomEnd-1-LimitStart) then
      begin
        ClassEndAnchor:='$';
        Dec(AtomEnd);
      end
      else if (Pattern[AtomEnd]='z') and Odd(AtomEnd-1-LimitStart) then
      begin
        ClassEndAnchor:='z';
        Dec(AtomEnd,2);
      end;
    end;
    Lazy:=(AtomEnd-PatternAt>=2) and (Pattern[AtomEnd]='?') and (Pattern[AtomEnd-1] in ['+','*','?','}']);
    if Lazy then Dec(AtomEnd);
    Quantifier:=#0;
    if (AtomEnd>PatternAt) and (Pattern[AtomEnd] in ['+','*','?']) then
    begin
      Quantifier:=Pattern[AtomEnd];
      Dec(AtomEnd);
    end;
    MinCount:=1; MaxCount:=1;
    case Quantifier of
      '+': MaxCount:=MaxInt;
      '*': begin MinCount:=0; MaxCount:=MaxInt; end;
      '?': MinCount:=0;
    end;
    if (Quantifier=#0) and (AtomEnd>PatternAt) and (Pattern[AtomEnd]='}') then
    begin
      LimitStart:=RPos('{',Pattern);
      if (LimitStart>PatternAt) and ((LimitStart=PatternAt+1) or (Pattern[PatternAt] in ['.', '[', #92])) and
        (Copy(Pattern,PatternAt,2)<>#92+'x') then
      begin
        Separator:=PosEx(',',Pattern,LimitStart+1);
        if (Separator=0) or (Separator>=AtomEnd) then Separator:=AtomEnd;
        if not TryStrToInt(Copy(Pattern,LimitStart+1,Separator-LimitStart-1),MinCount) or
          (MinCount<0) or (MinCount>1000) then Exit;
        if Separator=AtomEnd then MaxCount:=MinCount
        else if Separator=AtomEnd-1 then MaxCount:=MaxInt
        else if not TryStrToInt(Copy(Pattern,Separator+1,AtomEnd-Separator-1),MaxCount) or
          (MaxCount<MinCount) or (MaxCount>1000) then Exit;
        for Digit:=LimitStart+1 to AtomEnd-1 do
          if (Digit<>Separator) and not (Pattern[Digit] in ['0'..'9']) then Exit;
        AtomEnd:=LimitStart-1;
      end;
    end;
    if (AtomEnd=PatternAt) and (Pattern[PatternAt]='.') then CharacterClass:='.'
    else if (AtomEnd=PatternAt+1) and (Pattern[PatternAt]=#92) and
      (Pattern[PatternAt+1] in ['d','D','s','S','w','W']) then CharacterClass:=Pattern[PatternAt+1]
    else if ParseBracketClass(Pattern,PatternAt,AtomEnd,False,ClassBytes,PropertyKinds,ClassRanges,ClassCategories,Negated) then
      CharacterClass:='[';
    if (CharacterClass=#0) and (AtomEnd=PatternAt) and
      (Pattern[PatternAt] in [' '..'~']) and
      not (Pattern[PatternAt] in [#92,'.','^','$','*','+','?','(',')','[',']','{','}','|']) and
      ((Quantifier<>#0) or (MinCount<>1) or (MaxCount<>1) or Lazy) then
    begin
      RepeatedLiteral:=Pattern[PatternAt];
      // Unicode equivalents of ASCII K and S require Unicode case folding.
      if ((Options and Caseless)<>0) and
        (((UpCase(RepeatedLiteral)='K') and (Pos(#$E2#$84#$AA,Value)>0)) or
         ((UpCase(RepeatedLiteral)='S') and (Pos(#$C5#$BF,Value)>0))) then Exit;
      CharacterClass:='L';
    end;
    AnyCharacter:=CharacterClass<>#0;
    if AnyCharacter then
    begin
      AbsoluteStart:=PatternAt<>LiteralStart;
      StartAnchor:=StartAnchor or AbsoluteStart;
      EndAnchor:=ClassEndAnchor<>#0;
      AbsoluteEnd:=ClassEndAnchor='z';
      if Lazy and not EndAnchor then MaxCount:=MinCount;
      PatternAt:=Length(Pattern)+1;
    end
    else PatternAt:=LiteralStart;
    while PatternAt<=Length(Pattern) do
    begin
      Ch:=Pattern[PatternAt];
      if Ch=#92 then
      begin
        Inc(PatternAt);
        if PatternAt>Length(Pattern) then Exit;
        Ch:=Pattern[PatternAt];
        if (Ch='A') and (Literal='') and (not StartAnchor) and (StartWord=#0) then
        begin
          StartAnchor:=True;
          AbsoluteStart:=True;
          Inc(PatternAt);
          Continue;
        end;
        if (Ch='z') and ((PatternAt=Length(Pattern)) or (Pattern[PatternAt+1]='|')) then
        begin
          EndAnchor:=True;
          AbsoluteEnd:=True;
          Inc(PatternAt);
          Continue;
        end;
        if Ch='Q' then
        begin
          Inc(PatternAt);
          QuoteEnd:=PosEx(#92+'E',Pattern,PatternAt);
          if QuoteEnd=0 then
          begin
            Literal:=Literal+Copy(Pattern,PatternAt,MaxInt);
            Break;
          end;
          Literal:=Literal+Copy(Pattern,PatternAt,QuoteEnd-PatternAt);
          PatternAt:=QuoteEnd+2;
          Continue;
        end;
        if Ch in ['b','B'] then
        begin
          if (Literal='') and (StartWord=#0) then StartWord:=Ch
          else if (PatternAt=Length(Pattern)) or
            ((PatternAt<Length(Pattern)) and (Pattern[PatternAt+1]='|')) or
            ((Copy(Pattern,PatternAt+1,1)='$') and
              ((PatternAt+1=Length(Pattern)) or (Copy(Pattern,PatternAt+2,1)='|'))) or
            ((Copy(Pattern,PatternAt+1,2)=#92+'z') and
              ((PatternAt+2=Length(Pattern)) or (Copy(Pattern,PatternAt+3,1)='|'))) then EndWord:=Ch
          else Exit;
          Inc(PatternAt);
          Continue;
        end;
        case Ch of
          'c':
          begin
            Inc(PatternAt);
            if not ReadControlEscape(Pattern,PatternAt,Length(Pattern),Ch) then Exit;
            Literal:=Literal+Ch;
            Continue;
          end;
          'a': Ch:=#7;
          'e': Ch:=#27;
          't': Ch:=#9;
          'n': Ch:=#10;
          'f': Ch:=#12;
          'r': Ch:=#13;
          'x','o','0','N':
          begin
            Inc(PatternAt);
            if not ReadNumericEscape(Pattern,PatternAt,Length(Pattern),Code) then Exit;
            if Code<=$FFFF then Scalar:=WideChar(Code)
            else
            begin
              Dec(Code,$10000);
              Scalar:=WideChar($D800+(Code shr 10))+WideChar($DC00+(Code and $3FF));
            end;
            Literal:=Literal+UTF8Encode(Scalar);
            Continue;
          end;
          else if not (Ch in LiteralEscapeBytes) then Exit;
        end;
      end
      else if Ch='|' then
      begin
        SaveAlternative;
        Inc(PatternAt);
        Continue;
      end
      else if (Ch='^') and (Literal='') and (Length(Alternatives)>0) and not StartAnchor then
      begin StartAnchor:=True; Inc(PatternAt); Continue; end
      else if (Ch='$') and ((PatternAt=Length(Pattern)) or (Pattern[PatternAt+1]='|')) then
      begin EndAnchor:=True; Inc(PatternAt); Continue; end
      else if Ch in ['.','^','$','*','+','?','(',')','[',']','{','}','|'] then Exit;
      Inc(PatternAt);
      if (PatternAt<=Length(Pattern)) and (Pattern[PatternAt]='{') then
      begin
        if Ord(Ch)>127 then Exit;
        LimitStart:=PatternAt+1;
        Separator:=PosEx('}',Pattern,LimitStart);
        if Separator<=LimitStart then Exit;
        for Digit:=LimitStart to Separator-1 do
          if not (Pattern[Digit] in ['0'..'9']) then Exit;
        if not TryStrToInt(Copy(Pattern,LimitStart,Separator-LimitStart),MinCount) or
          (MinCount>10000) or (Length(Literal)+MinCount>10000) then Exit;
        Literal:=Literal+StringOfChar(Ch,MinCount);
        PatternAt:=Separator+1;
        if (PatternAt<=Length(Pattern)) and (Pattern[PatternAt]='?') then Inc(PatternAt);
      end
      else Literal:=Literal+Ch;
    end;
    if Length(Alternatives)>0 then SaveAlternative;
    if (BranchSpans<>nil) and (Length(BranchSpans)<>Length(Alternatives)) then Exit;
    Subject:=Value;
    Needle:=Literal;
    ScalarAlternatives:=False;
    if (BranchSpans<>nil) and ((Options and Caseless)<>0) then
    begin
      ScalarAlternatives:=(Pos(#$E2#$84#$AA,Value)>0) or (Pos(#$C5#$BF,Value)>0);
      for AlternativeIndex:=0 to High(Alternatives) do
      begin
        Text:=Alternatives[AlternativeIndex].Text;
        PatternAt:=1;
        while PatternAt<=Length(Text) do
        begin
          Code:=ReadScalar(Text,PatternAt,Length(Text));
          if (Code<0) or ((Code>127) and (Code<>$212A) and (Code<>$017F)) then Exit;
          if Code>127 then ScalarAlternatives:=True;
        end;
      end;
    end;
    if not ScalarAlternatives and ((Literal<>'') or (Length(Alternatives)>0)) and ((Options and Caseless)<>0) then
    begin
      // Kelvin sign and long s can match ASCII under Unicode case folding.
      // Delegate those values and non-ASCII patterns to PCRE2.
      if (Pos(#$E2#$84#$AA,Value)>0) or (Pos(#$C5#$BF,Value)>0) then Exit;
      for Ch in Literal do if Ord(Ch)>127 then Exit;
      Subject:=FoldAscii(Value);
      Needle:=FoldAscii(Literal);
      for AlternativeIndex:=0 to High(Alternatives) do
      begin
        for Ch in Alternatives[AlternativeIndex].Text do if Ord(Ch)>127 then Exit;
        Alternatives[AlternativeIndex].Text:=FoldAscii(Alternatives[AlternativeIndex].Text);
      end;
    end;
    Cursor:=1; SearchAt:=SearchByte;
    while True do
    begin
      MatchSize:=Length(Literal);
      if AnyCharacter then
      begin
        while SearchAt<=Length(Subject) do
        begin
          if StartAnchor and (SearchAt<>1) and
            (AbsoluteStart or not LineMode or (Subject[SearchAt-1]<>#10)) then
          begin
            if AbsoluteStart or not LineMode then
              SearchAt:=Length(Subject)+2
            else
            begin
              Found:=PosEx(#10,Subject,SearchAt);
              if Found=0 then SearchAt:=Length(Subject)+2
              else SearchAt:=Found+1;
            end;
            Continue;
          end;
          if (MinCount=0) or MatchesClass(SearchAt) then Break;
          Inc(SearchAt);
          while (SearchAt<=Length(Subject)) and ((Ord(Subject[SearchAt]) and $C0)=$80) do Inc(SearchAt);
        end;
        if SearchAt>Length(Subject)+1 then Break;
        if (SearchAt>Length(Subject)) and (MinCount>0) then Break;
        Found:=SearchAt;
        MatchSize:=0; MatchedCount:=0;
        while not (Lazy and EndAnchor and (MatchedCount>=MinCount) and
          ((Found+MatchSize>Length(Subject)) or (LineMode and not AbsoluteEnd and (Subject[Found+MatchSize]=#10)))) and
          (MatchedCount<MaxCount) and (Found+MatchSize<=Length(Subject)) and MatchesClass(Found+MatchSize) do
        begin
          AtomSize:=1;
          while (Found+MatchSize+AtomSize<=Length(Subject)) and
            ((Ord(Subject[Found+MatchSize+AtomSize]) and $C0)=$80) do Inc(AtomSize);
          Inc(MatchSize,AtomSize);
          Inc(MatchedCount);
        end;
        if EndAnchor and LineMode and not AbsoluteEnd then
          while (MatchedCount>MinCount) and (Found+MatchSize<=Length(Subject)) and
            (Subject[Found+MatchSize]<>#10) do
          begin
            Dec(MatchSize);
            while (Ord(Subject[Found+MatchSize]) and $C0)=$80 do Dec(MatchSize);
            Dec(MatchedCount);
          end;
        if MatchedCount<MinCount then
        begin
          // The entire run is too short, so none of its suffixes can match.
          SearchAt:=Found+MatchSize;
          Continue;
        end;
      end
      else if Length(Alternatives)>0 then
      begin
        Found:=0;
        for AlternativeIndex:=0 to High(Alternatives) do
        begin
          // A branch's pending match stays valid until another match passes it.
          with Alternatives[AlternativeIndex] do
          begin
            if (NextMatch<0) or ((NextMatch>0) and (NextMatch<SearchAt)) then
              NextMatch:=FindAlternative(Alternatives[AlternativeIndex]);
            Candidate:=NextMatch;
          end;
          if (Candidate<>0) and ((Found=0) or (Candidate<Found)) then
          begin
            Found:=Candidate;
            MatchSize:=Alternatives[AlternativeIndex].MatchEnd-Found;
            WinningBranch:=AlternativeIndex;
            if Found=SearchAt then Break;
          end;
        end;
      end
      else if Needle='' then
      begin
        if SearchAt>Length(Subject)+1 then Break;
        Found:=SearchAt;
      end
      else Found:=PosEx(Needle,Subject,SearchAt);
      if Found=0 then Break;
      if (StartAnchor and (Found<>1) and (AbsoluteStart or not LineMode or (Subject[Found-1]<>#10))) or
        (EndAnchor and (Found+MatchSize<=Length(Subject)) and
          (AbsoluteEnd or not LineMode or (Subject[Found+MatchSize]<>#10))) or
        ((StartWord<>#0) and ((IsWordAt(Found-1)<>IsWordAt(Found))<>(StartWord='b'))) or
        ((EndWord<>#0) and
          ((IsWordAt(Found+MatchSize-1)<>IsWordAt(Found+MatchSize))<>(EndWord='b'))) then
      begin
        SearchAt:=Found+1;
        while (SearchAt<=Length(Subject)) and ((Ord(Subject[SearchAt]) and $C0)=$80) do Inc(SearchAt);
        Continue;
      end;
      if AnyCharacter and (MatchSize=0) and (Found=Cursor) and (Cursor>1) then
      begin
        SearchAt:=Found+1;
        while (SearchAt<=Length(Subject)) and ((Ord(Subject[SearchAt]) and $C0)=$80) do Inc(SearchAt);
        Continue;
      end;
      Text:=ExpandReplacement(Found,MatchSize);
      if (Found-Cursor)+Length(Text)>OutputLimit-Length(Output) then Exit;
      Output:=Output+Copy(Value,Cursor,Found-Cursor)+Text;
      Cursor:=Found+MatchSize;
      SearchAt:=Cursor;
      if MatchSize=0 then
      begin
        Inc(SearchAt);
        while (SearchAt<=Length(Subject)) and ((Ord(Subject[SearchAt]) and $C0)=$80) do Inc(SearchAt);
      end;
      if not Global then Break;
    end;
    if Length(Value)-Cursor+1>OutputLimit-Length(Output) then Exit;
    Output:=Output+Copy(Value,Cursor,MaxInt);
    Result:=True;
  end;

  function ReplaceLiteralGroup:Boolean;
  var Inner,Prefix,Suffix,Expanded,LeadingAnchor,TrailingAnchor,LeftText,RightText,Name,BranchText,ExpandedValue:string;
    OpenAt,CloseAt,First,Index,Depth,CaptureIndex,Branches,NameEnd,J,MatchEnd,BranchStart,BranchDepth:SizeInt;
    Captures:array of TCaptureSpan;
    Names:TStringArray;
    HasNames,Escaped,VariableLineBreak:Boolean;

    function ExpandedBranch(const Branch:string):string;
    var N,PrefixSize,SuffixSize:SizeInt;
    begin
      Result:=Branch;
      PrefixSize:=Length(Prefix);
      SuffixSize:=Length(Suffix);
      for N:=High(Captures) downto 0 do
      begin
        Result:='('+Copy(Prefix,Captures[N].PrefixSize+1,PrefixSize-Captures[N].PrefixSize)+
          Result+Copy(Suffix,Length(Suffix)-SuffixSize+1,SuffixSize-Captures[N].SuffixSize)+')';
        PrefixSize:=Captures[N].PrefixSize;
        SuffixSize:=Captures[N].SuffixSize;
      end;
      Result:=LeadingAnchor+Copy(Prefix,1,PrefixSize)+Result+
        Copy(Suffix,Length(Suffix)-SuffixSize+1,MaxInt)+TrailingAnchor;
    end;

    function IsFixedBranch(const Segment:string; out Normalized:string):Boolean;
    var Position,Closing,CountStart,Comma:SizeInt; Lower,Upper:Integer;
    begin
      Normalized:='';
      Position:=1;
      while Position<=Length(Segment) do
      begin
        if Segment[Position]='{' then
        begin
          if Position=1 then Exit(False);
          Closing:=PosEx('}',Segment,Position+1);
          if Closing<=Position+1 then Exit(False);
          CountStart:=Position+1;
          Comma:=CountStart;
          while (Comma<Closing) and (Segment[Comma] in ['0'..'9']) do Inc(Comma);
          if not TryStrToInt(Copy(Segment,CountStart,Comma-CountStart),Lower) then Exit(False);
          if Comma<Closing then
          begin
            if Segment[Comma]<>',' then Exit(False);
            for Position:=Comma+1 to Closing-1 do
              if not (Segment[Position] in ['0'..'9']) then Exit(False);
            if not TryStrToInt(Copy(Segment,Comma+1,Closing-Comma-1),Upper) or
              (Upper<>Lower) then Exit(False);
          end;
          Normalized:=Normalized+'{'+IntToStr(Lower)+'}';
          Position:=Closing;
          if Copy(Segment,Position+1,1)='?' then Inc(Position);
        end
        else
        begin
          if Segment[Position] in [#92,'.','^','$','*','+','?','(',')','[',']','}','|'] then Exit(False);
          Normalized:=Normalized+Segment[Position];
        end;
        Inc(Position);
      end;
      Result:=True;
    end;

    function DecodeLineBreaks(const Segment:string):string;
    begin
      Result:=StringReplace(Segment,#92+'r',#13,[rfReplaceAll]);
      Result:=StringReplace(Result,#92+'n',#10,[rfReplaceAll]);
    end;

    function IsLiteral(const Segment:string):Boolean;
    var I:SizeInt;
    begin
      I:=1;
      while I<=Length(Segment) do
      begin
        if Copy(Segment,I,2)=#92+'R' then
        begin
          VariableLineBreak:=True;
          Inc(I,2);
          Continue;
        end;
        if Segment[I] in [#92,'.','^','$','*','+','?','(',')','[',']','{','}','|'] then Exit(False);
        Inc(I);
      end;
      Result:=True;
    end;
  begin
    Result:=False;
    Inner:=Pattern;
    HasNames:=False;
    VariableLineBreak:=False;
    Prefix:=''; Suffix:=''; LeadingAnchor:=''; TrailingAnchor:='';
    if Copy(Inner,1,1)='^' then LeadingAnchor:='^'
    else if Copy(Inner,1,2)=#92+'A' then LeadingAnchor:=#92+'A';
    if Copy(Inner,Length(Inner),1)='$' then TrailingAnchor:='$'
    else if Copy(Inner,Length(Inner)-1,2)=#92+'z' then TrailingAnchor:=#92+'z';
    Delete(Inner,1,Length(LeadingAnchor));
    SetLength(Inner,Length(Inner)-Length(TrailingAnchor));
    OpenAt:=Pos('(',Inner);
    if OpenAt=0 then Exit;
    repeat
      LeftText:=DecodeLineBreaks(Copy(Inner,1,OpenAt-1));
      if not IsLiteral(LeftText) then Exit;
      Depth:=1; CloseAt:=OpenAt+1;
      while (CloseAt<=Length(Inner)) and (Depth>0) do
      begin
        case Inner[CloseAt] of
          #92: Inc(CloseAt);
          '(': Inc(Depth);
          ')': Dec(Depth);
        end;
        Inc(CloseAt);
      end;
      if Depth<>0 then Exit;
      RightText:=DecodeLineBreaks(Copy(Inner,CloseAt,MaxInt));
      if not IsLiteral(RightText) then Exit;
      Prefix:=Prefix+LeftText;
      Suffix:=RightText+Suffix;
      First:=OpenAt+1;
      if Copy(Inner,OpenAt,3)='(?:' then Inc(First,2)
      else
      begin
        Name:='';
        if Copy(Inner,OpenAt,2)='(?' then
        begin
          if Copy(Inner,OpenAt,3)<>'(?<' then Exit;
          NameEnd:=PosEx('>',Inner,OpenAt+3);
          if (NameEnd<=OpenAt+3) or (NameEnd>=CloseAt-1) then Exit;
          Name:=Copy(Inner,OpenAt+3,NameEnd-OpenAt-3);
          if (Length(Name)>32) or not (Name[1] in ['a'..'z','A'..'Z','_']) then Exit;
          for Index:=1 to Length(Name) do
            if not (Name[Index] in ['a'..'z','A'..'Z','0'..'9','_']) then Exit;
          for Index:=0 to High(Names) do if Names[Index]=Name then Exit;
          First:=NameEnd+1;
          HasNames:=True;
        end;
        CaptureIndex:=Length(Captures);
        SetLength(Names,CaptureIndex+1);
        Names[CaptureIndex]:=Name;
        SetLength(Captures,CaptureIndex+1);
        Captures[CaptureIndex].PrefixSize:=Length(Prefix);
        Captures[CaptureIndex].SuffixSize:=Length(Suffix);
      end;
      if (Prefix='') and (Suffix='') and (Length(Captures)=0) and
        (LeadingAnchor='') and (TrailingAnchor='') then
        Exit(ReplaceFrom(Value,Copy(Inner,First,CloseAt-First-1),Flags,Replacement,Output,SearchByte));
      if (Prefix<>'') or (Suffix<>'') or (LeadingAnchor<>'') or (TrailingAnchor<>'') then
      begin
        BranchText:=Copy(Inner,First,CloseAt-First-1);
        if (Pos('[',BranchText)>0) or (Pos(#92+'Q',BranchText)>0) or
          (Pos(#92+'c',BranchText)>0) then Exit;
        Expanded:='';
        BranchStart:=1;
        BranchDepth:=0;
        Escaped:=False;
        for Index:=1 to Length(BranchText) do
        begin
          if Escaped then Escaped:=False
          else if BranchText[Index]=#92 then Escaped:=True
          else
            case BranchText[Index] of
              '(': Inc(BranchDepth);
              ')': Dec(BranchDepth);
              '|': if BranchDepth=0 then
                begin
                  Expanded:=Expanded+ExpandedBranch(Copy(BranchText,BranchStart,Index-BranchStart))+'|';
                  BranchStart:=Index+1;
                end;
            end;
        end;
        if Expanded<>'' then
          Exit(ReplaceFrom(Value,Expanded+ExpandedBranch(Copy(BranchText,BranchStart,MaxInt)),
            Flags,Replacement,Output,SearchByte,Names,Length(Captures)>0));
      end;
      if VariableLineBreak then Exit;
      Inner:=Copy(Inner,First,CloseAt-First-1);
      if (Prefix='') and (Suffix='') and (Pos('|',Inner)>0) and
        (Pos('[',Inner)=0) and (Pos(#92+'Q',Inner)=0) and (Pos(#92+'c',Inner)=0) then
      begin
        BranchDepth:=0;
        Escaped:=False;
        for Index:=1 to Length(Inner) do
          if Escaped then Escaped:=False
          else
            case Inner[Index] of
              #92: Escaped:=True;
              '(': Inc(BranchDepth);
              ')': Dec(BranchDepth);
              '|': if BranchDepth=0 then Break;
            end;
        if (Index<=Length(Inner)) and (Inner[Index]='|') and (BranchDepth=0) then Break;
      end;
      OpenAt:=Pos('(',Inner);
    until OpenAt=0;
    if Inner='' then Exit;
    if (Prefix='') and (Suffix='') and (Length(Captures)>0) and
      (LeadingAnchor='') and (TrailingAnchor='') and (Pos('|',Inner)>0) and (Pos('(',Inner)>0) then
      if ReplaceFrom(Value,Inner,Flags,Replacement,Output,SearchByte,Names) then Exit(True);
    if not HasNames then Names:=nil;
    if (Prefix='') and (Suffix='') and (Length(Captures)>0) and
      (LeadingAnchor='') and (TrailingAnchor='') and (Pos('|',Inner)>0) and (Pos('(',Inner)=0) then
    begin
      ExpandedValue:='';
      J:=1;
      while J<=Length(Replacement) do
      begin
        if (Replacement[J]='$') and (J<Length(Replacement)) then
        begin
          if Replacement[J+1] in ['0'..'9'] then
          begin
            CaptureIndex:=Ord(Replacement[J+1])-Ord('0');
            MatchEnd:=J+1;
            if (J+2<=Length(Replacement)) and (Replacement[J+2] in ['0'..'9']) then
            begin
              NameEnd:=CaptureIndex*10+Ord(Replacement[J+2])-Ord('0');
              if (NameEnd>0) and (NameEnd<=Length(Captures)) then
              begin
                CaptureIndex:=NameEnd;
                Inc(MatchEnd);
              end;
            end;
            if (CaptureIndex>0) and (CaptureIndex<=Length(Captures)) then
            begin
              ExpandedValue:=ExpandedValue+'$&';
              J:=MatchEnd+1;
              Continue;
            end;
          end
          else if HasNames and (Replacement[J+1]='<') then
          begin
            NameEnd:=PosEx('>',Replacement,J+2);
            if NameEnd>0 then
            begin
              Name:=Copy(Replacement,J+2,NameEnd-J-2);
              for BranchText in Names do
                if (BranchText<>'') and (BranchText=Name) then
                begin
                  ExpandedValue:=ExpandedValue+'$&';
                  Break;
                end;
              J:=NameEnd+1;
              Continue;
            end;
          end;
          ExpandedValue:=ExpandedValue+Copy(Replacement,J,2);
          Inc(J,2);
          Continue;
        end;
        ExpandedValue:=ExpandedValue+Replacement[J];
        Inc(J);
      end;
      Exit(ReplaceFrom(Value,Inner,Flags,ExpandedValue,Output,SearchByte));
    end;
    if (Prefix='') and (Suffix='') then
    begin
      if (LeadingAnchor='') and (TrailingAnchor='') then
        Exit(ReplaceLiteralPattern(Inner,Captures,nil,Names));
      // Outer anchors apply to the entire group. A top-level alternative
      // needs the per-branch expansion below.
      if Pos('|',Inner)=0 then
        Exit(ReplaceLiteralPattern(LeadingAnchor+Inner+TrailingAnchor,Captures,nil,Names));
    end;
    Expanded:=''; First:=1; Branches:=0;
    for Index:=1 to Length(Inner)+1 do
      if (Index>Length(Inner)) or (Inner[Index]='|') then
      begin
        if not IsFixedBranch(Copy(Inner,First,Index-First),BranchText) then Exit;
        if Branches>0 then Expanded:=Expanded+'|';
        Inc(Branches);
        Expanded:=Expanded+LeadingAnchor+Prefix+BranchText+Suffix+TrailingAnchor;
        First:=Index+1;
      end;
    Result:=ReplaceLiteralPattern(Expanded,Captures,nil,Names);
  end;

  function ReplaceAlternatives(const SourcePattern:string):Boolean;
  const GlobalAlternativeSearchLimit=16*1024*1024;
    NewlineScalars:array[0..7] of Integer=(0,10,11,12,13,$85,$2028,$2029);
  var I,Start,Depth,Total,Branch,Offset,J,Number,Digits,Closing,ClassStart,ClassFirstMember,SkipThrough,CountAt,MatchAt,FirstAt,FirstBranch,FirstOffset,LineStart,LineEnd,AfterLine,Cursor,MatchEnd,SearchBytes,BranchCaptureShift:Integer;
    Pattern,Directive,Separator,BSRDirective:string;
    Parts,Names:TStringArray; Counts:array of Integer;
    Candidate,BranchReplacement,Name,LinePattern,EmptyEndPattern,LineFlags,Line,EmptyResult,MatchedText:string;
    Marker,ControlValue,PropertyKind,LineBreak:Char;
    EscapeAt,DecodedEnd:SizeInt;
    CodePoint,NewlineScalar:Integer;
    ClassBytes,PropertyKinds:TClassBytes;
    ClassRanges:TClassRanges;
    ClassCategories:TUnicodeCategorySet;
    Range:TClassRange;
    Negated,ContainsLineBreak,ConsumingMatch:Boolean;
    SeparateReplacement,Escaped,InClass,HasNames,AllStartAnchored,LineStartAnchored,LineEndAnchored,MixedLineEnds,BranchLineSafe,BranchEndAnchored,BranchCanBeEmpty,BranchHasAtom,AbsoluteEnd,BeforeFinalLF,MultilineLines,AnyCRLFMode,AnyNewlineMode:Boolean;
    AbsoluteEnds,BeforeFinalLFEnds:array of Boolean;
    function IsSeparator(Scalar:Integer):Boolean;
    begin
      Result:=(Scalar=Ord(LineBreak)) or ((Length(Separator)>1) and (Scalar=10)) or
        (AnyNewlineMode and MatchesSpecialProperty('v',Scalar));
    end;

  begin
    Result:=False;
    Pattern:=SourcePattern;
    Directive:='';
    BSRDirective:='';
    LineBreak:=#10;
    Separator:=#10;
    AnyCRLFMode:=False;
    AnyNewlineMode:=False;
    while True do
      if Copy(Pattern,1,6)='(*NUL)' then
      begin
        LineBreak:=#0;
        Separator:=#0;
        AnyCRLFMode:=False;
        AnyNewlineMode:=False;
        Delete(Pattern,1,6);
      end
      else if Copy(Pattern,1,6)='(*ANY)' then
      begin
        LineBreak:=#13;
        Separator:=#13#10;
        AnyCRLFMode:=True;
        AnyNewlineMode:=True;
        Delete(Pattern,1,6);
      end
      else if Copy(Pattern,1,10)='(*ANYCRLF)' then
      begin
        LineBreak:=#13;
        Separator:=#13#10;
        AnyCRLFMode:=True;
        AnyNewlineMode:=False;
        Delete(Pattern,1,10);
      end
      else if Copy(Pattern,1,7)='(*CRLF)' then
      begin
        LineBreak:=#13;
        Separator:=#13#10;
        AnyCRLFMode:=False;
        AnyNewlineMode:=False;
        Delete(Pattern,1,7);
      end
      else if Copy(Pattern,1,5)='(*LF)' then
      begin
        LineBreak:=#10;
        Separator:=#10;
        AnyCRLFMode:=False;
        AnyNewlineMode:=False;
        Delete(Pattern,1,5);
      end
      else if Copy(Pattern,1,5)='(*CR)' then
      begin
        LineBreak:=#13;
        Separator:=#13;
        AnyCRLFMode:=False;
        AnyNewlineMode:=False;
        Delete(Pattern,1,5);
      end
      else if (Copy(Pattern,1,14)='(*BSR_ANYCRLF)') or
        (Copy(Pattern,1,14)='(*BSR_UNICODE)') then
      begin
        BSRDirective:=Copy(Pattern,1,14);
        Delete(Pattern,1,14);
      end
      else if Copy(Pattern,1,6)='(*UCP)' then
      begin
        Directive:='(*UCP)';
        Delete(Pattern,1,6);
      end
      else Break;
    if Pos('|',Pattern)=0 then Exit;
    Directive:=BSRDirective+Directive;
    if LineBreak=#0 then Directive:='(*NUL)'+Directive
    else if AnyNewlineMode then Directive:='(*ANY)'+Directive
    else if AnyCRLFMode then Directive:='(*ANYCRLF)'+Directive
    else if Separator=#13#10 then Directive:='(*CRLF)'+Directive
    else if LineBreak=#13 then Directive:='(*CR)'+Directive;
    Escaped:=False;
    InClass:=False;
    SkipThrough:=0;
    Marker:=#1;
    while (Marker<#31) and ((Pos(Marker,Value)>0) or (Pos(Marker,Replacement)>0)) do Inc(Marker);
    if (Pos(Marker,Value)>0) or (Pos(Marker,Replacement)>0) then
    begin
      // ASCII uppercase letters are literal after a dollar in a replacement.
      Marker:='A';
      while (Marker<'Z') and ((Pos(Marker,Value)>0) or (Pos(Marker,Replacement)>0)) do Inc(Marker);
      if (Pos(Marker,Value)>0) or (Pos(Marker,Replacement)>0) then Exit;
    end;
    AllStartAnchored:=True;
    LineStartAnchored:=True;
    MultilineLines:=Pos('m',Flags)>0;
    LineEndAnchored:=True;
    MixedLineEnds:=True;
    BranchEndAnchored:=False;
    AbsoluteEnd:=False;
    BeforeFinalLF:=False;
    BranchCanBeEmpty:=False;
    BranchHasAtom:=False;
    BranchLineSafe:=True;
    Start:=1;
    Depth:=0;
    BranchCaptureShift:=0;
    if OuterCaptureInBranch then BranchCaptureShift:=Length(OuterNames);
    Names:=Copy(OuterNames);
    Total:=Length(OuterNames);
    HasNames:=False;
    for Name in OuterNames do if Name<>'' then HasNames:=True;
    for I:=1 to Length(Pattern)+1 do
    begin
      if I<=Length(Pattern) then
      begin
        if I<=SkipThrough then Continue;
        if Escaped then
        begin
          Escaped:=False;
          Continue;
        end;
        if Pattern[I]=#92 then
        begin
          if I<Length(Pattern) then
          begin
            if not InClass and (Pattern[I+1]='Q') then
            begin
              SkipThrough:=PosEx(#92+'E',Pattern,I+2);
              if SkipThrough=0 then Exit;
              BranchHasAtom:=BranchHasAtom or (SkipThrough>I+2);
              Inc(SkipThrough);
              Continue;
            end;
            if not InClass and (Pattern[I+1]='c') then
            begin
              EscapeAt:=I+2;
              if not ReadControlEscape(Pattern,EscapeAt,Length(Pattern),ControlValue) then Exit;
              SkipThrough:=EscapeAt-1;
              BranchHasAtom:=True;
              BranchLineSafe:=BranchLineSafe and (Pos(ControlValue,Separator)=0) and
                (not AnyNewlineMode or not MatchesSpecialProperty('v',Ord(ControlValue)));
              Continue;
            end;
            if not InClass and (Pattern[I+1] in ['p','P']) then
            begin
              EscapeAt:=I+2;
              if not ReadCategory(Pattern,EscapeAt,Length(Pattern),ClassCategories,PropertyKind) then Exit;
              SkipThrough:=EscapeAt-1;
              BranchHasAtom:=True;
              for NewlineScalar in NewlineScalars do
                if IsSeparator(NewlineScalar) then
                begin
                  ContainsLineBreak:=MatchesSpecialProperty(PropertyKind,NewlineScalar) or
                    (ScalarCategory(NewlineScalar) in ClassCategories);
                  BranchLineSafe:=BranchLineSafe and (ContainsLineBreak=(Pattern[I+1]='P'));
                end;
              Continue;
            end;
            if not InClass and (Pattern[I+1] in ['x','o','0','N']) then
            begin
              EscapeAt:=I+2;
              if not ReadNumericEscape(Pattern,EscapeAt,Length(Pattern),CodePoint) then Exit;
              SkipThrough:=EscapeAt-1;
              BranchHasAtom:=True;
              BranchLineSafe:=BranchLineSafe and (CodePoint<>Ord(LineBreak)) and
                ((Length(Separator)=1) or (CodePoint<>10)) and
                (not AnyNewlineMode or not MatchesSpecialProperty('v',CodePoint));
              Continue;
            end;
            if not InClass and
              not (Pattern[I+1] in (LiteralEscapeBytes+['A','G','Z','z','b','B','d','D','w','W','s','S','n','r','t','h','H','v','V','R'])) then Exit;
            if not InClass and (Depth=0) and (Pattern[I+1] in ['z','Z']) and
              ((I+1=Length(Pattern)) or (Copy(Pattern,I+2,1)='|')) then
            begin
              AbsoluteEnd:=True;
              BeforeFinalLF:=Pattern[I+1]='Z';
              BranchEndAnchored:=True;
            end;
            if not InClass and not (Pattern[I+1] in ['A','G','Z','z','b','B']) then BranchHasAtom:=True;
            if not InClass then
              BranchLineSafe:=BranchLineSafe and
                ((Pattern[I+1] in ((LiteralEscapeBytes-[LineBreak,#10])+['b','B','d','w','S','t','h','V'])) or
                 ((Pattern[I+1]='r') and not IsSeparator(13)) or
                 ((Pattern[I+1]='n') and not IsSeparator(10)) or
                 ((I=Start) and (Pattern[I+1]='A')) or AbsoluteEnd) and
                (not AnyNewlineMode or not (Pattern[I+1] in [#11,#12]));
          end;
          Escaped:=True;
          Continue;
        end;
        if InClass then
        begin
          if Copy(Pattern,I,2)='[:' then
          begin
            SkipThrough:=PosEx(':]',Pattern,I+2);
            if SkipThrough=0 then Exit;
            Inc(SkipThrough);
            Continue;
          end;
          if (Pattern[I]=']') and (I>ClassFirstMember) then
          begin
            InClass:=False;
            BranchHasAtom:=True;
            if not ParseBracketClass(Pattern,ClassStart,I,Pos('(*UCP)',Directive)>0,ClassBytes,PropertyKinds,
              ClassRanges,ClassCategories,Negated) then Exit;
            // Keep the line split only when the class excludes the separator.
            for NewlineScalar in NewlineScalars do
              if IsSeparator(NewlineScalar) then
              begin
                ContainsLineBreak:=((NewlineScalar<=255) and (Char(NewlineScalar) in ClassBytes)) or
                  MatchesSpecialPropertyClass(PropertyKinds,NewlineScalar) or
                  (ScalarCategory(NewlineScalar) in ClassCategories);
                for Range in ClassRanges do
                  if (Range.First<=NewlineScalar) and (Range.Last>=NewlineScalar) then ContainsLineBreak:=True;
                BranchLineSafe:=BranchLineSafe and (ContainsLineBreak=Negated);
              end;
          end;
          Continue;
        end;
        if Pattern[I]='[' then
        begin
          ClassStart:=I;
          ClassFirstMember:=I+1;
          if Copy(Pattern,ClassFirstMember,1)='^' then Inc(ClassFirstMember);
          if ClassFirstMember>Length(Pattern) then Exit;
          InClass:=True;
          Continue;
        end;
        case Pattern[I] of
          '$': BranchEndAnchored:=(Depth=0) and ((I=Length(Pattern)) or (Pattern[I+1]='|'));
          '.':
            begin
              BranchHasAtom:=True;
              BranchLineSafe:=BranchLineSafe and ((Options and DotAll)=0);
            end;
          '*','+','?':
            begin
              if Pattern[I]<>'+' then BranchCanBeEmpty:=True;
              if Copy(Pattern,I+1,1)='?' then SkipThrough:=I+1;
            end;
          '{':
            begin
              SkipThrough:=PosEx('}',Pattern,I+1);
              if SkipThrough=0 then Exit;
              for CountAt:=I+1 to SkipThrough-1 do
                if not (Pattern[CountAt] in ['0'..'9',',']) then Exit;
              CountAt:=I+1;
              while (CountAt<=Length(Pattern)) and (Pattern[CountAt]='0') do Inc(CountAt);
              if (CountAt>Length(Pattern)) or not (Pattern[CountAt] in ['1'..'9']) then
                BranchCanBeEmpty:=True;
              if Copy(Pattern,SkipThrough+1,1)='?' then Inc(SkipThrough);
            end;
          '(':
            begin
              if Copy(Pattern,I,2)='(*' then Exit;
              Inc(Depth);
              if Copy(Pattern,I,3)='(?:' then SkipThrough:=I+2
              else
              begin
                if not (OuterCaptureInBranch and (Depth<=BranchCaptureShift)) then
                begin
                  Inc(Total);
                  SetLength(Names,Total);
                end;
                if Copy(Pattern,I,2)='(?' then
                begin
                  if Copy(Pattern,I,3)<>'(?<' then Exit;
                  Closing:=PosEx('>',Pattern,I+3);
                  if Closing<=I+3 then Exit;
                  Name:=Copy(Pattern,I+3,Closing-I-3);
                  if not (Name[1] in ['a'..'z','A'..'Z','_']) or (Length(Name)>32) then Exit;
                  for J:=1 to Length(Name) do
                    if not (Name[J] in ['a'..'z','A'..'Z','0'..'9','_']) then Exit;
                  for J:=0 to Total-2 do if Names[J]=Name then Exit;
                  Names[Total-1]:=Name;
                  HasNames:=True;
                  SkipThrough:=Closing;
                end;
              end;
            end;
          ')': Dec(Depth);
          '^','}',',','|': ;
          else BranchHasAtom:=True;
        end;
        // Nested alternatives belong to the branch that ReplaceFrom validates below.
        if (Pattern[I]<>'|') or (Depth<>0) then Continue;
      end;
      if (Depth<>0) or InClass or Escaped then Exit;
      Candidate:=Copy(Pattern,Start,I-Start);
      if Candidate='' then Exit;
      AllStartAnchored:=AllStartAnchored and
        (((Candidate[1]='^') and (Pos('m',Flags)=0)) or (Copy(Candidate,1,2)=#92+'A'));
      // Only split patterns whose branches cannot consume a line break.
      if AnyNewlineMode then
      begin
        EscapeAt:=1;
        while EscapeAt<=Length(Candidate) do
          if MatchesSpecialProperty('v',ReadScalar(Candidate,EscapeAt,Length(Candidate))) then
            BranchLineSafe:=False;
      end;
      BranchLineSafe:=BranchLineSafe and (Pos(LineBreak,Candidate)=0) and
        ((Length(Separator)=1) or (Pos(#10,Candidate)=0));
      LineStartAnchored:=LineStartAnchored and BranchLineSafe and
        ((Candidate[1]='^') or (Copy(Candidate,1,2)=#92+'A'));
      // An empty suffix can match again at the end of a consuming match.
      // Restrict this single-match-per-line path to consuming suffixes.
      LineEndAnchored:=LineEndAnchored and (BranchLineSafe or not MultilineLines) and BranchEndAnchored and
        BranchHasAtom and not BranchCanBeEmpty;
      MixedLineEnds:=MixedLineEnds and (BranchLineSafe or not MultilineLines) and BranchEndAnchored;
      SetLength(Parts,Length(Parts)+1);
      SetLength(Counts,Length(Parts));
      SetLength(AbsoluteEnds,Length(Parts));
      AbsoluteEnds[High(AbsoluteEnds)]:=AbsoluteEnd;
      SetLength(BeforeFinalLFEnds,Length(Parts));
      BeforeFinalLFEnds[High(BeforeFinalLFEnds)]:=BeforeFinalLF;
      Parts[High(Parts)]:=Directive+Candidate;
      Counts[High(Counts)]:=Total;
      Start:=I+1;
      BeforeFinalLF:=False;
      AbsoluteEnd:=False;
      BranchEndAnchored:=False;
      BranchCanBeEmpty:=False;
      BranchHasAtom:=False;
      BranchLineSafe:=True;
    end;
    if (Length(Parts)<2) or (Total>99) then Exit;
    if Global and ((SearchByte>1) or not AllStartAnchored) then
    begin
      if (OuterNames<>nil) or (SearchByte>1) or not (LineEndAnchored or MixedLineEnds or (MultilineLines and LineStartAnchored)) then
      begin
        LineFlags:=StringReplace(Flags,'g','',[rfReplaceAll]);
        LinePattern:=Directive+Pattern;
        Output:='';
        Cursor:=1;
        SearchBytes:=0;
        Start:=SearchByte;
        // Leave room for the markers and match token in the internal template.
        SeparateReplacement:=Length(Replacement)>ReplacementLimit-5;
        BranchReplacement:=Marker+'$&'+Marker;
        if not SeparateReplacement then BranchReplacement:=BranchReplacement+Replacement+Marker;
        repeat
          Inc(SearchBytes,Length(Value)*(1+Ord(SeparateReplacement)));
          if SearchBytes>GlobalAlternativeSearchLimit then Exit;
          if not ReplaceFrom(Value,LinePattern,LineFlags,BranchReplacement,
            Candidate,Start,OuterNames,OuterCaptureInBranch) then Exit;
          MatchAt:=Pos(Marker,Candidate);
          if MatchAt=0 then
          begin
            if Candidate<>Value then Exit;
            Break;
          end;
          J:=PosEx(Marker,Candidate,MatchAt+1);
          if J=0 then Exit;
          MatchEnd:=J-1;
          if SeparateReplacement then
          begin
            if not ReplaceFrom(Value,LinePattern,LineFlags,Marker+Replacement+Marker,
              Candidate,Start,OuterNames,OuterCaptureInBranch,2) then Exit;
            J:=Pos(Marker,Candidate);
            if J=0 then Exit;
          end;
          Closing:=PosEx(Marker,Candidate,J+1);
          if Closing=0 then Exit;
          MatchedText:=Copy(Candidate,J+1,Closing-J-1);
          if (MatchAt-Cursor)+Length(MatchedText)>OutputLimit-Length(Output) then Exit;
          Output:=Output+Copy(Value,Cursor,MatchAt-Cursor)+MatchedText;
          Cursor:=MatchEnd;
          Start:=Cursor;
          if MatchAt=MatchEnd then
          begin
            if (Length(Separator)=2) and (Copy(Value,Start,2)=#13#10) then Inc(Start,2)
            else Inc(Start);
            while (Start<=Length(Value)) and ((Ord(Value[Start]) and $C0)=$80) do Inc(Start);
          end;
        until Start>Length(Value)+1;
        if Length(Value)-Cursor+1>OutputLimit-Length(Output) then Exit;
        Output:=Output+Copy(Value,Cursor,MaxInt);
        Exit(True);
      end;
      LineFlags:=StringReplace(StringReplace(Flags,'g','',[rfReplaceAll]),'m','',[rfReplaceAll]);
      Output:='';
      LineStart:=1;
      repeat
        LineEnd:=0;
        if MultilineLines then
          if AnyNewlineMode then
          begin
            DecodedEnd:=LineStart;
            repeat
              LineEnd:=DecodedEnd;
              if LineEnd>Length(Value) then Break;
              CodePoint:=ReadScalar(Value,DecodedEnd,Length(Value));
              if MatchesSpecialProperty('v',CodePoint) then
              begin
                Separator:=Copy(Value,LineEnd,DecodedEnd-LineEnd);
                if (CodePoint=13) and (Copy(Value,DecodedEnd,1)=#10) then Separator:=#13#10;
                Break;
              end;
            until False;
          end
          else if AnyCRLFMode then
          begin
            LineEnd:=LineStart;
            while (LineEnd<=Length(Value)) and not (Value[LineEnd] in [#10,#13]) do Inc(LineEnd);
            if LineEnd<=Length(Value) then
            begin
              Separator:=Value[LineEnd];
              if (Separator=#13) and (Copy(Value,LineEnd+1,1)=#10) then Separator:=#13#10;
            end;
          end
          else LineEnd:=PosEx(Separator,Value,LineStart);
        if LineEnd=0 then LineEnd:=Length(Value)+1;
        AfterLine:=Min(LineEnd+Length(Separator),Length(Value)+1);
        LinePattern:=Directive;
        EmptyEndPattern:=Directive;
        for Branch:=0 to High(Parts) do
        begin
          if Branch>0 then
          begin
            LinePattern:=LinePattern+'|';
            EmptyEndPattern:=EmptyEndPattern+'|';
          end;
          Candidate:=Copy(Parts[Branch],Length(Directive)+1,MaxInt);
          // Disable absolute anchors on other lines without removing their captures.
          if (LineStart>1) and (Copy(Candidate,1,2)=#92+'A') then
            Candidate:=#92+'A'+'[^'+#92+'d'+#92+'D]'+Copy(Candidate,3,MaxInt);
          if AbsoluteEnds[Branch] then
          begin
            Candidate:=Copy(Candidate,1,Length(Candidate)-2);
            if (AfterLine<=Length(Value)) or
              ((LineEnd<=Length(Value)) and not BeforeFinalLFEnds[Branch]) then
              Candidate:=Candidate+'[^'+#92+'d'+#92+'D]';
            Candidate:=Candidate+#92+'z';
          end;
          LinePattern:=LinePattern+Candidate;
          if MixedLineEnds and not LineEndAnchored and not (MultilineLines and LineStartAnchored) then
          begin
            EmptyEndPattern:=EmptyEndPattern+#92+'z'+Candidate;
          end;
        end;
        Line:=Copy(Value,LineStart,LineEnd-LineStart);
        if not TemplateRegexReplace(Line,LinePattern,LineFlags,Marker,Candidate) then Exit;
        MatchAt:=Pos(Marker,Candidate);
        if MatchAt>0 then
        begin
          ConsumingMatch:=MatchAt<=Length(Line);
          BranchReplacement:='';
          J:=1;
          while J<=Length(Replacement) do
          begin
            if (Replacement[J]='$') and (J<Length(Replacement)) then
            begin
              case Replacement[J+1] of
                #96: BranchReplacement:=BranchReplacement+
                  StringReplace(Copy(Value,1,LineStart-1),'$','$$',[rfReplaceAll])+'$'+#96;
                #39: BranchReplacement:=BranchReplacement+'$'+#39+
                  StringReplace(Copy(Value,LineEnd,MaxInt),'$','$$',[rfReplaceAll]);
                else BranchReplacement:=BranchReplacement+Copy(Replacement,J,2);
              end;
              Inc(J,2);
            end else
            begin
              BranchReplacement:=BranchReplacement+Replacement[J];
              Inc(J);
            end;
            if Length(BranchReplacement)>8192 then Exit;
          end;
          if not TemplateRegexReplace(Line,LinePattern,LineFlags,BranchReplacement,Candidate) then Exit;
          if ConsumingMatch and MixedLineEnds and not LineEndAnchored and not (MultilineLines and LineStartAnchored) then
          begin
            if not TemplateRegexReplace(Line,EmptyEndPattern,LineFlags,BranchReplacement,EmptyResult) then Exit;
            Candidate:=Candidate+Copy(EmptyResult,Length(Line)+1,MaxInt);
          end;
        end;
        if Length(Output)+Length(Candidate)+(AfterLine-LineEnd)>OutputLimit then Exit;
        Output:=Output+Candidate;
        if LineEnd>Length(Value) then Break;
        Output:=Output+Separator;
        LineStart:=AfterLine;
      until False;
      Exit(True);
    end;
    Offset:=Length(OuterNames);
    FirstAt:=MaxInt;
    FirstBranch:=-1;
    FirstOffset:=Length(OuterNames);
    for Branch:=0 to High(Parts) do
    begin
      // Find and validate each branch before expanding the winning replacement.
      if not ReplaceFrom(Value,Parts[Branch],Flags,Marker,Candidate,SearchByte) then Exit;
      MatchAt:=Pos(Marker,Candidate);
      if (MatchAt>0) and (MatchAt<FirstAt) then
      begin
        FirstAt:=MatchAt;
        FirstBranch:=Branch;
        FirstOffset:=Offset;
      end;
      Offset:=Counts[Branch];
    end;
    if FirstBranch<0 then
    begin
      Output:=Value;
      Exit(True);
    end;
    Branch:=FirstBranch;
    Offset:=FirstOffset;
    BranchReplacement:='';
    J:=1;
    while J<=Length(Replacement) do
    begin
      if (Replacement[J]='$') and (J<Length(Replacement)) then
      begin
        if (Replacement[J+1]='<') and HasNames then
        begin
          Closing:=PosEx('>',Replacement,J+2);
          if Closing>0 then
          begin
            Name:=Copy(Replacement,J+2,Closing-J-2);
            for Number:=0 to High(Names) do
              if Names[Number]<>'' then
              begin
                if Names[Number]=Name then
                begin
                  if Number<Length(OuterNames) then
                  begin
                    if OuterCaptureInBranch then
                      BranchReplacement:=BranchReplacement+'$'+Format('%.2d',[Number+1])
                    else BranchReplacement:=BranchReplacement+'$&';
                  end
                  else if (Number>=Offset) and (Number<Counts[Branch]) then
                    BranchReplacement:=BranchReplacement+'$'+Format('%.2d',[Number-Offset+1+BranchCaptureShift]);
                end;
              end;
            J:=Closing+1;
            Continue;
          end;
        end;
        if Replacement[J+1] in ['0'..'9'] then
        begin
          Number:=Ord(Replacement[J+1])-Ord('0');
          Digits:=1;
          if (J+2<=Length(Replacement)) and (Replacement[J+2] in ['0'..'9']) and
            (Number*10+Ord(Replacement[J+2])-Ord('0') in [1..99]) and
            (Number*10+Ord(Replacement[J+2])-Ord('0')<=Total) then
          begin
            Number:=Number*10+Ord(Replacement[J+2])-Ord('0');
            Digits:=2;
          end;
          if (Number>0) and (Number<=Total) then
          begin
            if Number<=Length(OuterNames) then
            begin
              if OuterCaptureInBranch then
                BranchReplacement:=BranchReplacement+'$'+Format('%.2d',[Number])
              else BranchReplacement:=BranchReplacement+'$&';
            end
            else if (Number>Offset) and (Number<=Counts[Branch]) then
              BranchReplacement:=BranchReplacement+'$'+Format('%.2d',[Number-Offset+BranchCaptureShift]);
            Inc(J,Digits+1);
            Continue;
          end;
        end;
        BranchReplacement:=BranchReplacement+Copy(Replacement,J,2);
        Inc(J,2);
      end else
      begin
        BranchReplacement:=BranchReplacement+Replacement[J];
        Inc(J);
      end;
    end;
    Result:=ReplaceFrom(Value,Parts[Branch],Flags,BranchReplacement,Output,SearchByte,
      nil,False,InternalMarkerBytes);
  end;

  function ParseFixedCaptureSequence(const Pattern:string; out Encoded:string;
    out Captures:TCaptureSpans; out Names:TStringArray):Boolean;
  var LeadingAnchor,TrailingAnchor,Name,EncodedAtom,LeadingBoundary,TrailingBoundary:string;
    Index,GroupIndex,Depth,CaptureIndex,Last,BackslashAt,LiteralLength,EscapeStart,Closing,N,AtomStart,AtomWidth,CountEnd:SizeInt; Code,UpperCount:Integer; ControlValue:Char;
    OpenGroups:array of SizeInt;
  begin
    Result:=False;
    if Pattern='' then Exit;
    LeadingAnchor:=''; TrailingAnchor:='';
    if Copy(Pattern,1,1)='^' then LeadingAnchor:='^'
    else if Copy(Pattern,1,2)=#92+'A' then LeadingAnchor:=#92+'A';
    Last:=Length(Pattern);
    BackslashAt:=Last-1;
    while (BackslashAt>=1) and (Pattern[BackslashAt]=#92) do Dec(BackslashAt);
    if (Pattern[Last]='$') and not Odd(Last-1-BackslashAt) then TrailingAnchor:='$'
    else if (Pattern[Last]='z') and Odd(Last-1-BackslashAt) then TrailingAnchor:=#92+'z';
    Dec(Last,Length(TrailingAnchor));
    Index:=Length(LeadingAnchor)+1;
    LeadingBoundary:=''; TrailingBoundary:='';
    if (Index<Last) and (Pattern[Index]=#92) and (Pattern[Index+1] in ['b','B']) then
    begin
      LeadingBoundary:=Copy(Pattern,Index,2);
      Inc(Index,2);
    end;
    if (Last>Index) and (Pattern[Last] in ['b','B']) then
    begin
      BackslashAt:=Last-1;
      while (BackslashAt>=Index) and (Pattern[BackslashAt]=#92) do Dec(BackslashAt);
      if Odd(Last-1-BackslashAt) then
      begin
        TrailingBoundary:=Copy(Pattern,Last-1,2);
        Dec(Last,2);
      end;
    end;
    LiteralLength:=0; Encoded:=''; Depth:=0; AtomStart:=0; AtomWidth:=0;
    while Index<=Last do
    begin
      if Copy(Pattern,Index,4)=#92+'Q'+#92+'E' then
      begin
        Inc(Index,4);
        Continue;
      end;
      if Pattern[Index]<>'{' then
      begin
        AtomStart:=0;
        AtomWidth:=0;
      end;
      case Pattern[Index] of
        '(':
          begin
            SetLength(OpenGroups,Depth+1);
            OpenGroups[Depth]:=-1;
            if Copy(Pattern,Index,3)='(?:' then Inc(Index,2)
            else
            begin
              CaptureIndex:=Length(Captures);
              SetLength(Captures,CaptureIndex+1);
              SetLength(Names,CaptureIndex+1);
              if Copy(Pattern,Index,2)='(?' then
              begin
                if Copy(Pattern,Index,3)<>'(?<' then Exit;
                Closing:=PosEx('>',Pattern,Index+3);
                if Closing<=Index+3 then Exit;
                Name:=Copy(Pattern,Index+3,Closing-Index-3);
                if not (Name[1] in ['a'..'z','A'..'Z','_']) or (Length(Name)>32) then Exit;
                for N:=1 to Length(Name) do
                  if not (Name[N] in ['a'..'z','A'..'Z','0'..'9','_']) then Exit;
                for N:=0 to CaptureIndex-1 do if Names[N]=Name then Exit;
                Names[CaptureIndex]:=Name;
                Index:=Closing;
              end;
              Captures[CaptureIndex].PrefixSize:=LiteralLength;
              OpenGroups[Depth]:=CaptureIndex;
            end;
            Inc(Depth);
          end;
        ')':
          begin
            if Depth=0 then Exit;
            Dec(Depth);
            GroupIndex:=OpenGroups[Depth];
            if GroupIndex>=0 then Captures[GroupIndex].SuffixSize:=LiteralLength;
          end;
        #92:
          begin
            Inc(Index);
            if Index>Last then Exit;
            if Pattern[Index]='Q' then
            begin
              Closing:=PosEx(#92+'E',Pattern,Index+1);
              if (Closing=0) or (Closing+1>Last) then Exit;
              Inc(LiteralLength,Closing-Index-1);
              if (Copy(Pattern,Closing+2,1)='{') or
                (Copy(Pattern,Closing+2,4)=#92+'Q'+#92+'E') then
              begin
                EscapeStart:=Closing-1;
                while (EscapeStart>Index+1) and ((Ord(Pattern[EscapeStart]) and $C0)=$80) do Dec(EscapeStart);
                N:=EscapeStart;
                Code:=ReadScalar(Pattern,N,Closing-1);
                if (Code<0) or (N<>Closing) then Exit;
                if EscapeStart>Index+1 then
                  Encoded:=Encoded+#92+'Q'+Copy(Pattern,Index+1,EscapeStart-Index-1)+#92+'E';
                AtomStart:=Length(Encoded)+1;
                AtomWidth:=Closing-EscapeStart;
                Encoded:=Encoded+#92+'x{'+IntToHex(Code,1)+'}';
              end
              else Encoded:=Encoded+Copy(Pattern,Index-1,Closing-Index+3);
              Index:=Closing+2;
              Continue;
            end;
            AtomStart:=Length(Encoded)+1;
            AtomWidth:=1;
            if Pattern[Index] in ['x','o','0','N'] then
            begin
              EscapeStart:=Index-1;
              Inc(Index);
              if not ReadNumericEscape(Pattern,Index,Last,Code) then Exit;
              if Code>=$10000 then AtomWidth:=4
              else if Code>=$800 then AtomWidth:=3
              else if Code>=$80 then AtomWidth:=2;
              Inc(LiteralLength,AtomWidth);
              Encoded:=Encoded+Copy(Pattern,EscapeStart,Index-EscapeStart);
              Continue;
            end;
            if Pattern[Index]='c' then
            begin
              EscapeStart:=Index-1;
              Inc(Index);
              if not ReadControlEscape(Pattern,Index,Last,ControlValue) then Exit;
              Inc(LiteralLength);
              Encoded:=Encoded+Copy(Pattern,EscapeStart,Index-EscapeStart);
              Continue;
            end;
            if not (Pattern[Index] in (LiteralEscapeBytes+['a','e','t','n','f','r'])) then Exit;
            Inc(LiteralLength);
            Encoded:=Encoded+#92+Pattern[Index];
          end;
        '{':
          begin
            if AtomStart=0 then Exit;
            Closing:=PosEx('}',Pattern,Index+1);
            if (Closing<=Index+1) or (Closing>Last) then Exit;
            CountEnd:=Index+1;
            while (CountEnd<Closing) and (Pattern[CountEnd] in ['0'..'9']) do Inc(CountEnd);
            if not TryStrToInt(Copy(Pattern,Index+1,CountEnd-Index-1),Code) or
              (Code<0) or (Code>10000) or (LiteralLength+AtomWidth*(Code-1)>10000) then Exit;
            if CountEnd<Closing then
            begin
              if Pattern[CountEnd]<>',' then Exit;
              for N:=CountEnd+1 to Closing-1 do
                if not (Pattern[N] in ['0'..'9']) then Exit;
              if not TryStrToInt(Copy(Pattern,CountEnd+1,Closing-CountEnd-1),UpperCount) or
                (UpperCount<>Code) then Exit;
            end;
            Inc(LiteralLength,AtomWidth*(Code-1));
            if (Encoded[AtomStart]=#92) or (AtomWidth>1) then
            begin
              EncodedAtom:=Copy(Encoded,AtomStart,MaxInt);
              SetLength(Encoded,AtomStart-1);
              Encoded:=Encoded+DupeString(EncodedAtom,Code);
            end
            else Encoded:=Encoded+'{'+IntToStr(Code)+'}';
            AtomStart:=0;
            Index:=Closing;
            // Exact counts have no greedy or lazy choice.
            if (Index<Last) and (Pattern[Index+1]='?') then Inc(Index);
          end;
        '.','^','$','*','+','?','[',']','}','|': Exit;
        else
        begin
          if Ord(Pattern[Index])>127 then
          begin
            EscapeStart:=Index;
            if ReadScalar(Pattern,Index,Last)<0 then Exit;
            AtomStart:=Length(Encoded)+1;
            AtomWidth:=Index-EscapeStart;
            Inc(LiteralLength,AtomWidth);
            Encoded:=Encoded+Copy(Pattern,EscapeStart,AtomWidth);
            Continue;
          end;
          AtomStart:=Length(Encoded)+1;
          AtomWidth:=1;
          Inc(LiteralLength);
          Encoded:=Encoded+Pattern[Index];
        end;
      end;
      Inc(Index);
    end;
    if Depth<>0 then Exit;
    for CaptureIndex:=0 to High(Captures) do
      Captures[CaptureIndex].SuffixSize:=LiteralLength-Captures[CaptureIndex].SuffixSize;
    if (LiteralLength=0) and (TrailingBoundary<>'') then Exit;
    Encoded:=LeadingAnchor+LeadingBoundary+Encoded+TrailingBoundary+TrailingAnchor;
    Result:=True;
  end;

  function ReplaceCapturedLiteralAlternatives(const Pattern:string; UnicodeBoundaries:Boolean=False):Boolean;
  var I,Start,Branch,Index,Total,N,LiteralEnd:Integer; BranchPattern,Candidate,Encoded:string;
    Spans:TCaptureSpans; BranchSpans:TBranchSpans; Names,BranchNames:TStringArray;
    HasNames,Escaped:Boolean;
  begin
    Result:=False;
    if (Pos('|',Pattern)=0) or (Pos('(',Pattern)=0) then Exit;
    Start:=1;
    Total:=0;
    Encoded:='';
    HasNames:=False;
    Escaped:=False;
    LiteralEnd:=0;
    for I:=1 to Length(Pattern)+1 do
    begin
      if I<=Length(Pattern) then
      begin
        if I<=LiteralEnd then Continue;
        if Escaped then
        begin
          Escaped:=False;
          Continue;
        end;
        if Pattern[I]=#92 then
        begin
          if Copy(Pattern,I,2)=#92+'Q' then
          begin
            LiteralEnd:=PosEx(#92+'E',Pattern,I+2);
            if LiteralEnd=0 then Exit;
            Inc(LiteralEnd);
            Continue;
          end;
          if (Copy(Pattern,I,2)=#92+'c') and (I+2<=Length(Pattern)) then
          begin
            LiteralEnd:=I+2;
            Continue;
          end;
          Escaped:=True;
          Continue;
        end;
        if Pattern[I]<>'|' then Continue;
      end;
      if Escaped then Exit;
      BranchPattern:=Copy(Pattern,Start,I-Start);
      if BranchPattern='' then
      begin
        Candidate:='';
        Spans:=nil;
        BranchNames:=nil;
      end
      else if not ParseFixedCaptureSequence(BranchPattern,Candidate,Spans,BranchNames) then Exit;
      if Total+Length(Spans)>99 then Exit;
      Branch:=Length(BranchSpans);
      SetLength(BranchSpans,Branch+1);
      SetLength(BranchSpans[Branch],Total+Length(Spans));
      for Index:=0 to Total-1 do BranchSpans[Branch][Index].PrefixSize:=-1;
      for Index:=0 to High(Spans) do
      begin
        if BranchNames[Index]<>'' then
        begin
          for N:=0 to High(Names) do if Names[N]=BranchNames[Index] then Exit;
          HasNames:=True;
        end;
        BranchSpans[Branch][Total+Index]:=Spans[Index];
        SetLength(Names,Length(Names)+1);
        Names[High(Names)]:=BranchNames[Index];
      end;
      Inc(Total,Length(Spans));
      if Branch>0 then Encoded:=Encoded+'|';
      Encoded:=Encoded+Candidate;
      Start:=I+1;
    end;
    SetLength(Spans,Total);
    for Branch:=0 to High(BranchSpans) do
    begin
      Index:=Length(BranchSpans[Branch]);
      SetLength(BranchSpans[Branch],Total);
      while Index<Total do
      begin
        BranchSpans[Branch][Index].PrefixSize:=-1;
        Inc(Index);
      end;
    end;
    if not HasNames then Names:=nil;
    Result:=ReplaceLiteralPattern(Encoded,Spans,BranchSpans,Names,UnicodeBoundaries);
  end;

  function ReplaceFixedCaptureSequence:Boolean;
  var Encoded,Name:string; Captures:TCaptureSpans; Names:TStringArray; HasNames:Boolean;
  begin
    if (Pos('(',Pattern)=0) or not ParseFixedCaptureSequence(Pattern,Encoded,Captures,Names) then Exit(False);
    HasNames:=False;
    for Name in Names do
      if Name<>'' then
      begin
        HasNames:=True;
        Break;
      end;
    if not HasNames then Names:=nil;
    Result:=ReplaceLiteralPattern(Encoded,Captures,nil,Names);
  end;

  function ReplaceAtomSequence(ExpandExactCounts:Boolean):Boolean;
  const DefaultMaxAtoms=200;
    MaxExpandedAtoms=1000;
    MaxExpandedCells=1000000;
    MaxExpandedCaptureRecords=8192;
  type
    TLiteralBranches=array of array of SizeInt;
    TAtom=record
      Alternatives:TLiteralBranches;
      Literal:Integer;
      Kind:Char;
      ClassBytes,PropertyKinds:TClassBytes;
      ClassRanges:TClassRanges;
      Categories,ClassCategories:TUnicodeCategorySet;
      Negated,Quantified,Assertion:Boolean;
      Minimum,Maximum,GroupWidth:SizeInt;
      Lazy:Boolean;
      OptionalWidth,FirstCapture,AfterLastCapture,RequiredSlots:SizeInt;
    end;
    TLiteralRun=record
      Matcher:TAtom;
      Minimum,Maximum,BodyWidth,DelimiterPrefix,ChoiceSource:SizeInt;
      Lazy:Boolean;
      Branches:TLiteralBranches;
    end;
    TLiteralRuns=array of TLiteralRun;
    TPositions=array of SizeInt;
    TCapture=record
      FirstAtom,AfterLastAtom:SizeInt;
      RepeatedAt,BranchNumber,BranchStart,BranchEnd:SizeInt;
      ChoiceStarts,ChoiceEnds:TPositions;
      Skipped, SkipEmptyIteration, RequiredNullableIteration, ResetInIteration:Boolean;
      IterationStart,IterationEnd,IterationOption:SizeInt;
      Earlier:SizeInt;
    end;
  var
    InnerRun,OuterRun,BlockRepeat:TAtom;
    BlockSize,BlockBase:SizeInt;
    BlockNext,BlockLast:TPositions;
    AmbiguousBlock:Boolean;
    BlockTerms:TLiteralBranches;
    FoldedRun,BareRun,OverlapRun:Boolean;
    Atoms:array of TAtom;
    Atom:TAtom;
    Captures:array of TCapture;
    CaptureNames:array of string;
    EarlierCaptures:array of TCapture;
    Capture:TCapture;
    TakenOptions:TPositions;
    OpenGroups,GroupStarts,GroupCaptures,Boundaries,LastIterations:TPositions;
    Choices,FinalStarts:array of array of Word;
    SelectedBranches:array of TPositions;
    OptionalSuffixes:array of TPositions;
    Repeats:TPositions;
    Depth,CaptureIndex,Position,StartPosition,GroupStart,GroupWidth,MemberIndex,ExtraAtoms,CopyOffset,Iteration,BodyStart,BodyIndex,RepeatMin,RepeatMax:SizeInt;
    MaxAtoms,ExpansionLimit:SizeInt;
    MinWidth, OptionalMinWidth, CaptureRecords:Int64;
    Ends,FollowingEnds,Nearest,Swap,Offsets,Scalars:TPositions;
    At,Index,AtomIndex,LastPosition,SpecialCount,LowFinish,HighFinish,
      Finish,Cursor,SearchAt,Found,ByteAt,MatchEnd,SuffixIndex,QuoteEnd:SizeInt;
    NewlineScalar:Integer;
    Text:string;
    LiteralRuns:TLiteralRuns;
    SuffixSteps:array of TPositions;
    LiteralSuffix,LiteralMatches:TPositions;
    BranchMatches:array of TPositions;
    RunWindows,RunCosts,AdvancingCosts,RunEndsByIndex,RunBoundaries:array of TPositions;
    NextCosts,RunSequence,CandidateSteps,BestSequence:TPositions;
    PreferCandidate:Boolean;
    TermIndex,RunId:SizeInt;
    RunHeads,RunTails:TPositions;
    RunSearch:Boolean;
    BranchNumbers:array of TPositions;
    BranchOffsets:array of array of TPositions;
    SingleBranch:TLiteralBranches;
    BranchIndex,Slots,NextPosition:SizeInt;
    MatchingStarts:SizeInt;
    OptionalSequence:Boolean;
    LiteralWork:Int64;
    CaselessMode,StartAnchor,EndAnchor,AbsoluteStart,AbsoluteEnd,MultilineMode,FixedWidth,UnicodeProperties,AnyCRLF,SearchAnchor,GroupSearchAnchor:Boolean;

    function LiteralBranchWidth(const Branches:TLiteralBranches):Int64;
    var Branch:TPositions;
      RunIndex:SizeInt;
      Width:Int64;
    begin
      Result:=LastPosition;
      for Branch in Branches do
      begin
        Width:=0;
        for RunIndex in Branch do
          Inc(Width,Int64(LiteralRuns[RunIndex].Minimum)*LiteralRuns[RunIndex].BodyWidth);
        Result:=Min(Result,Width);
      end;
    end;

    function FixedBranchWidth(const Branches:TLiteralBranches):SizeInt;
    var Branch:TPositions; RunIndex,Width,Part:SizeInt;
    begin
      Result:=0;
      for Branch in Branches do
      begin
        Width:=0;
        for RunIndex in Branch do
          with LiteralRuns[RunIndex] do
          begin
            if Minimum<>Maximum then Exit(0);
            Part:=1;
            if Branches<>nil then Part:=FixedBranchWidth(Branches);
            // Even a branch longer than the subject has a fixed width.
            // A lazy optional group can skip every such branch.
            if (Part=0) or (Minimum>(High(SizeInt)-Width) div Part) then Exit(0);
            Inc(Width,Minimum*Part);
          end;
        if (Width=0) or ((Result<>0) and (Result<>Width)) then Exit(0);
        Result:=Width;
      end;
    end;

    function MatchesAtom(const Atom:TAtom; Position:SizeInt):Boolean; forward;

    // The following literal must not be consumable by the preceding
    // run. Check the actual subject so classes use the same case folding
    // and Unicode rules as the matcher.
    function IsRunDelimiter(const Member,Delimiter:TAtom):Boolean;
    var P:SizeInt;
    begin
      if Delimiter.Kind<>'L' then Exit(False);
      if Member.Kind='L' then Exit(Member.Literal<>Delimiter.Literal);
      if LiteralWork<LastPosition then Exit(False);
      Dec(LiteralWork,LastPosition);
      for P:=1 to LastPosition-1 do
        if MatchesAtom(Delimiter,P) and MatchesAtom(Member,P) then Exit(False);
      Result:=True;
    end;

    // A literal outside the run fixes the delimiter's position.
    // Count preceding delimiter scalars that the run can also consume.
    function FindRunDelimiter(const Branch:TPositions; K:SizeInt; const AllBranches:TLiteralBranches):Boolean;
    var I,Prefix:SizeInt; Member,Delimiter:TAtom; Other:TPositions;
    begin
      Member:=LiteralRuns[Branch[K]].Matcher;
      Prefix:=0;
      for I:=K+1 to High(Branch) do
      begin
        Delimiter:=LiteralRuns[Branch[I]].Matcher;
        if Delimiter.Kind<>'L' then Exit(False);
        if IsRunDelimiter(Member,Delimiter) then
        begin
          LiteralRuns[Branch[K]].DelimiterPrefix:=Prefix;
          Exit(True);
        end;
        // Case variants may differ in class membership. A variable
        // prefix would also prevent recovering the capture boundary.
        if CaselessMode or (LiteralRuns[Branch[I]].Minimum<>LiteralRuns[Branch[I]].Maximum) or
           (LiteralWork<LastPosition) then Exit(False);
        Inc(Prefix,LiteralRuns[Branch[I]].Minimum);
      end;
      // The entire delimiter belongs to the class. Only accept it when
      // neither another branch nor the mandatory suffix can extend it.
      if (Prefix=0) or (At>Length(Pattern)) or not (Pattern[At] in ['!',',',':',';','-']) or
         ((At<Length(Pattern)) and (Pattern[At+1] in ['?','*','{'])) then Exit(False);
      Delimiter.Kind:='L';
      Delimiter.Literal:=Ord(Pattern[At]);
      if not IsRunDelimiter(Member,Delimiter) then Exit(False);
      for Other in AllBranches do
        if (Length(Other)=0) or (LiteralRuns[Other[0]].Branches<>nil) or
           not IsRunDelimiter(Member,LiteralRuns[Other[0]].Matcher) then Exit(False);
      // An earlier occurrence inside the run cannot start a successor
      // or the suffix. Only the last occurrence can finish this block.
      LiteralRuns[Branch[K]].Lazy:=False;
      LiteralRuns[Branch[K]].DelimiterPrefix:=Prefix;
      Result:=True;
    end;

    // Compare mandatory runs at the same scalar offset. Different
    // literals anywhere in the shared span rule out a common match.
    function DistinctBranches(const Branches:TLiteralBranches):Boolean;
    var Branch:TPositions; RunIndex,I,J,K:SizeInt;

      function CompatibleEnds(const A,B:TPositions):Boolean;
      var X,Y,EndA,EndB,NextEnd:SizeInt;
      begin
        X:=0; Y:=0;
        EndA:=LiteralRuns[A[0]].Minimum;
        EndB:=LiteralRuns[B[0]].Minimum;
        repeat
          if (LiteralRuns[A[X]].Matcher.Kind='L') and
             (LiteralRuns[B[Y]].Matcher.Kind='L') and
             (LiteralRuns[A[X]].Matcher.Literal<>LiteralRuns[B[Y]].Matcher.Literal) then Exit(True);
          if (LiteralRuns[A[X]].Minimum<>LiteralRuns[A[X]].Maximum) or
             (LiteralRuns[B[Y]].Minimum<>LiteralRuns[B[Y]].Maximum) then Exit(False);
          NextEnd:=Min(EndA,EndB);
          if EndA=NextEnd then
          begin
            Inc(X);
            if X=Length(A) then Exit((EndA=EndB) and (Y=High(B)));
            Inc(EndA,LiteralRuns[A[X]].Minimum);
          end;
          if EndB=NextEnd then
          begin
            Inc(Y);
            if Y=Length(B) then Exit(False);
            Inc(EndB,LiteralRuns[B[Y]].Minimum);
          end;
        until False;
      end;

    begin
      for I:=0 to High(Branches) do
      begin
        Branch:=Branches[I];
        if Length(Branch)=0 then Exit(False);
        for K:=0 to High(Branch) do
        begin
          RunIndex:=Branch[K];
          with LiteralRuns[RunIndex] do
          begin
            if (Minimum=0) or (Branches<>nil) then Exit(False);
            if (Minimum<>Maximum) and not FindRunDelimiter(Branch,K,Branches) then Exit(False);
          end;
        end;
        for J:=0 to I-1 do
          if not CompatibleEnds(Branch,Branches[J]) then Exit(False);
      end;
      Result:=True;
    end;

    function RunSequences(const Branches:TLiteralBranches):Boolean;
    var Branch:TPositions; R:SizeInt;
    begin
      for Branch in Branches do
      begin
        if Length(Branch)=0 then Exit(False);
        for R in Branch do
          if LiteralRuns[R].Branches<>nil then Exit(False);
      end;
      Result:=True;
    end;

    function ScalarRanges(const Branches:TLiteralBranches):Boolean;
    var Branch:TPositions; RunIndex:SizeInt;
    begin
      for Branch in Branches do
      begin
        if Length(Branch)=0 then Exit(False);
        for RunIndex in Branch do
          with LiteralRuns[RunIndex] do
            if (Maximum=MaxInt) or (Branches<>nil) then Exit(False);
      end;
      Result:=True;
    end;

    function FixedAlternatives(const Branches:TLiteralBranches):Boolean;
    var One:TLiteralBranches; Branch:TPositions;
    begin
      SetLength(One,1);
      for Branch in Branches do
      begin
        One[0]:=Branch;
        if FixedBranchWidth(One)=0 then Exit(False);
      end;
      Result:=True;
    end;

    function AtomMinimumWidth(const Member:TAtom):Int64;
    begin
      if Member.Kind='E' then Exit(LiteralBranchWidth(Member.Alternatives));
      Result:=Int64(Member.Minimum)*Member.GroupWidth;
    end;

    function MatchLiteralBranches(const Branches:TLiteralBranches; const Suffix:TPositions; out Matches:TPositions; Winners:TPositions=nil; SaveSteps:Boolean=False; RequireProgress:Boolean=False):Boolean;
    var Branch:TPositions; BranchNumber:SizeInt;
      Term:TLiteralRun;
      BranchEnds,RunEnds,Temp,NearestEnd,Positive,PositiveRow:TPositions;
      RunIndex, Index, Finish, RunLength, LowFinish, HighFinish,
        RepeatIndex, RepeatLimit, EmptyStart, SavedEnd:SizeInt;
      IterationEnds, RepeatedEnds, ConsumingEnds:TPositions;
    begin
      if LiteralWork<LastPosition then Exit(False);
      Dec(LiteralWork,LastPosition);
      Matches:=nil;
      SetLength(Matches,LastPosition+1);
      SetLength(BranchEnds,LastPosition+1);
      SetLength(NearestEnd,LastPosition+1);
      if RequireProgress then
      begin
        SetLength(Positive,LastPosition+1);
        SetLength(PositiveRow,LastPosition+1);
      end;
      BranchNumber:=0;
      for Branch in Branches do
      begin
        Inc(BranchNumber);
        Move(Suffix[0],BranchEnds[0],Length(Suffix)*SizeOf(SizeInt));
        for RunIndex:=High(Branch) downto 0 do
        begin
          Term:=LiteralRuns[Branch[RunIndex]];
          if Term.Branches<>nil then
          begin
            RepeatLimit:=Term.Maximum;
            if Term.BodyWidth>0 then RepeatLimit:=Min(RepeatLimit,(LastPosition-1) div Term.BodyWidth)
            else RepeatLimit:=Min(RepeatLimit,Term.Minimum+LastPosition-1);
            if RepeatLimit<Term.Minimum then
            begin
              RunEnds:=nil;
              SetLength(RunEnds,LastPosition+1);
            end
            else
            begin
              RepeatedEnds:=Copy(BranchEnds);
              // Represent viable continuations by their start while
              // matching the group. This retains the exact capture split
              // even if several choices lead to the same final endpoint.
              if SaveSteps then
                for Index:=1 to LastPosition do
                  if RepeatedEnds[Index]<>0 then RepeatedEnds[Index]:=Index;
              for RepeatIndex:=RepeatLimit downto 1 do
              begin
                if not MatchLiteralBranches(Term.Branches,RepeatedEnds,IterationEnds) then Exit(False);
                if RepeatIndex>Term.Minimum then
                begin
                  if Term.BodyWidth=0 then
                    for EmptyStart:=1 to LastPosition do
                      if (RepeatedEnds[EmptyStart]<>0) and
                         (IterationEnds[EmptyStart]=RepeatedEnds[EmptyStart]) and
                         (not Term.Lazy or (BranchEnds[EmptyStart]=0)) then
                      begin
                        // Exclude the zero-width exit at this start while
                        // preserving all later exits and branch priority.
                        SavedEnd:=RepeatedEnds[EmptyStart];
                        RepeatedEnds[EmptyStart]:=0;
                        if not MatchLiteralBranches(Term.Branches,RepeatedEnds,ConsumingEnds) then Exit(False);
                        RepeatedEnds[EmptyStart]:=SavedEnd;
                        IterationEnds[EmptyStart]:=ConsumingEnds[EmptyStart];
                      end;
                  for Index:=1 to LastPosition do
                    if (IterationEnds[Index]=0) or (Term.Lazy and (BranchEnds[Index]<>0)) then
                      IterationEnds[Index]:=BranchEnds[Index];
                end;
                RepeatedEnds:=IterationEnds;
                IterationEnds:=nil;
              end;
              RunEnds:=RepeatedEnds;
              RepeatedEnds:=nil;
            end;
            if SaveSteps then
            begin
              SuffixSteps[Branch[RunIndex]]:=Copy(RunEnds);
              for Index:=1 to LastPosition do
                if RunEnds[Index]<>0 then RunEnds[Index]:=BranchEnds[RunEnds[Index]];
            end;
          end
          else
          begin
            if LiteralWork<LastPosition then Exit(False);
            Dec(LiteralWork,LastPosition);
            SetLength(RunEnds,LastPosition+1);
            // The final endpoint alone cannot recover a greedy or lazy
            // split between adjacent variable-width suffix terms.
            if SaveSteps then SetLength(SuffixSteps[Branch[RunIndex]],LastPosition+1);
            Finish:=0;
            if Term.Lazy then
              for Index:=LastPosition downto 1 do
              begin
                if BranchEnds[Index]<>0 then Finish:=Index;
                NearestEnd[Index]:=Finish;
              end
            else
              for Index:=1 to LastPosition do
              begin
                if BranchEnds[Index]<>0 then Finish:=Index;
                NearestEnd[Index]:=Finish;
              end;
            RunLength:=0;
            FillChar(RunEnds[0],Length(RunEnds)*SizeOf(SizeInt),0);
            for Index:=LastPosition downto 1 do
            begin
              if Index<LastPosition then
              begin
                if MatchesAtom(Term.Matcher,Index) then Inc(RunLength)
                else RunLength:=0;
              end;
              if RequireProgress then PositiveRow[Index]:=0;
              if RunLength<Term.Minimum then Continue;
              LowFinish:=Index+Term.Minimum;
              HighFinish:=Index+Min(RunLength,Term.Maximum);
              if Term.Lazy then Finish:=NearestEnd[LowFinish]
              else Finish:=NearestEnd[HighFinish];
              if (Finish>=LowFinish) and (Finish<=HighFinish) then
              begin
                RunEnds[Index]:=BranchEnds[Finish];
                // Optional nullable iterations must advance. Prefer a
                // consuming continuation before growing a lazy term.
                if RequireProgress then
                begin
                  PositiveRow[Index]:=RunEnds[Index];
                  if RunEnds[Index]=Index then
                  begin
                    PositiveRow[Index]:=Positive[Index];
                    if (Positive[Index]=0) and Term.Lazy and (HighFinish>Index) then
                    begin
                      Finish:=NearestEnd[Index+1];
                      if (Finish>Index) and (Finish<=HighFinish) then
                        PositiveRow[Index]:=BranchEnds[Finish];
                    end;
                  end;
                end;
                if SaveSteps then SuffixSteps[Branch[RunIndex]][Index]:=Finish;
              end;
            end;
          end;
          if RequireProgress then
          begin
            Temp:=Positive;
            Positive:=PositiveRow;
            PositiveRow:=Temp;
          end;
          Temp:=BranchEnds;
          BranchEnds:=RunEnds;
          RunEnds:=Temp;
          Temp:=nil;
        end;
        if RequireProgress then BranchEnds:=Positive;
        for Index:=1 to LastPosition do
          if (Matches[Index]=0) and (BranchEnds[Index]<>0) then
          begin
            Matches[Index]:=BranchEnds[Index];
            if Winners<>nil then Winners[Index]:=BranchNumber;
          end;
      end;
      Result:=True;
    end;

    function MinimumPositiveWidth(First, Limit:SizeInt):Int64;
    var I, AfterOption:SizeInt;
      RequiredWidth, OptionalWidth, Width:Int64;
    begin
      RequiredWidth:=0;
      OptionalWidth:=LastPosition;
      I:=First;
      while I<Limit do
      begin
        if Atoms[I].OptionalWidth>0 then
        begin
          AfterOption:=I+1+Atoms[I].OptionalWidth;
          OptionalWidth:=Min(OptionalWidth,MinimumPositiveWidth(I+1,AfterOption));
          I:=AfterOption;
          Continue;
        end;
        if not Atoms[I].Assertion then
        begin
          Width:=Atoms[I].GroupWidth;
          if Atoms[I].Minimum>0 then
            Inc(RequiredWidth,AtomMinimumWidth(Atoms[I]))
          else if Atoms[I].Maximum>0 then
            OptionalWidth:=Min(OptionalWidth,Width);
        end;
        Inc(I,Atoms[I].GroupWidth);
      end;
      if RequiredWidth>0 then Result:=RequiredWidth
      else Result:=OptionalWidth;
    end;

    function CopyCaptureHistory(const Original,Latest:TCapture; Width:SizeInt):TCapture;
    var Previous,PreviousLatest,CopyIndex:SizeInt;

      procedure Shift(var Entry:TCapture);
      begin
        Inc(Entry.FirstAtom,Width);
        Inc(Entry.AfterLastAtom,Width);
        if Entry.ResetInIteration then
        begin
          Inc(Entry.IterationStart,Width);
          Inc(Entry.IterationEnd,Width);
          if Entry.IterationOption>=0 then Inc(Entry.IterationOption,Width);
        end;
        if Entry.RepeatedAt>=0 then Inc(Entry.RepeatedAt,Width);
      end;

    begin
      PreviousLatest:=Length(EarlierCaptures);
      SetLength(EarlierCaptures,PreviousLatest+1);
      EarlierCaptures[PreviousLatest]:=Latest;
      Result:=Original;
      Shift(Result);
      Previous:=Original.Earlier;
      // Copy the original inner iterations, then link to the previous outer copy.
      Result.Earlier:=Length(EarlierCaptures);
      while Previous>=0 do
      begin
        CopyIndex:=Length(EarlierCaptures);
        SetLength(EarlierCaptures,CopyIndex+1);
        EarlierCaptures[CopyIndex]:=EarlierCaptures[Previous];
        Shift(EarlierCaptures[CopyIndex]);
        Previous:=EarlierCaptures[Previous].Earlier;
        EarlierCaptures[CopyIndex].Earlier:=CopyIndex+1;
      end;
      if Length(EarlierCaptures)=Result.Earlier then Result.Earlier:=PreviousLatest
      else EarlierCaptures[High(EarlierCaptures)].Earlier:=PreviousLatest;
    end;

    function ReadCaptureName:Boolean;
    var Closing:Char; First,Index:SizeInt; Name:string;
    begin
      if Copy(Pattern,At,2)<>'(?' then
      begin
        Inc(At);
        Exit(True);
      end;
      Closing:='>';
      if Copy(Pattern,At,3)='(?<' then Inc(At,3)
      else if Copy(Pattern,At,4)='(?P<' then Inc(At,4)
      else if Copy(Pattern,At,3)='(?' + #39 then
      begin
        Inc(At,3);
        Closing:=#39;
      end
      else Exit(False);
      First:=At;
      if (At>Length(Pattern)) or not (Pattern[At] in ['a'..'z','A'..'Z','_']) then Exit(False);
      while (At<=Length(Pattern)) and (Pattern[At] in ['a'..'z','A'..'Z','0'..'9','_']) do Inc(At);
      if (At>Length(Pattern)) or (Pattern[At]<>Closing) or (At-First>32) then Exit(False);
      Name:=Copy(Pattern,First,At-First);
      for Index:=0 to High(CaptureNames) do
        if CaptureNames[Index]=Name then Exit(False);
      SetLength(CaptureNames,Length(Captures)+1);
      CaptureNames[High(CaptureNames)]:=Name;
      Inc(At);
      Inc(SpecialCount);
      Result:=True;
    end;

    function ReadCount(out Number:SizeInt; CountLimit:SizeInt):Boolean;
    begin
      Result:=False;
      if (At>Length(Pattern)) or not (Pattern[At] in ['0'..'9']) then Exit;
      Number:=0;
      while (At<=Length(Pattern)) and (Pattern[At] in ['0'..'9']) do
      begin
        Number:=Number*10+Ord(Pattern[At])-Ord('0');
        if Number>CountLimit then Exit;
        Inc(At);
      end;
      Result:=True;
    end;

    procedure SkipEmptyQuotes;
    begin
      while Copy(Pattern,At,4)=#92+'Q'+#92+'E' do Inc(At,4);
    end;

    function ReadQuantifier(CountLimit:SizeInt=10000):Boolean;
    begin
      SkipEmptyQuotes;
      if (At<=Length(Pattern)) and (Pattern[At] in ['?','*','+','{']) then
      begin
        if Atom.Quantified or Atom.Assertion then Exit(False);
        Atom.Quantified:=True;
        case Pattern[At] of
          '?': begin Atom.Minimum:=0; Inc(At); end;
          '*': begin Atom.Minimum:=0; Atom.Maximum:=MaxInt; Inc(At); end;
          '+': begin Atom.Maximum:=MaxInt; Inc(At); end;
          '{':
            begin
              Inc(At);
              if not ReadCount(Atom.Minimum,CountLimit) then Exit(False);
              Atom.Maximum:=Atom.Minimum;
              if (At<=Length(Pattern)) and (Pattern[At]=',') then
              begin
                Inc(At);
                if (At<=Length(Pattern)) and (Pattern[At]='}') then Atom.Maximum:=MaxInt
                else if not ReadCount(Atom.Maximum,CountLimit) then Exit(False);
              end;
              if (At>Length(Pattern)) or (Pattern[At]<>'}') or
                 (Atom.Maximum<Atom.Minimum) then Exit(False);
              Inc(At);
            end;
        end;
        SkipEmptyQuotes;
        Atom.Lazy:=(At<=Length(Pattern)) and (Pattern[At]='?');
        if Atom.Lazy then Inc(At);
        Inc(SpecialCount);
      end;
      Result:=True;
    end;

    // A mandatory delimiter fixes the block boundary if none of the
    // terms since the last boundary can consume it. Inside that span
    // the terms may overlap and must retain their quantifier order.
    function ReadableBlock:Boolean;
    var I,J,K,First:SizeInt; Separate:Boolean;
    begin
      Result:=False;
      First:=-1;
      for I:=0 to High(Atoms) do
      begin
        if not (Atoms[I].Kind in ['L','[','.','d','D','s','S','w','W']) or
           (Atoms[I].GroupWidth<>1) or (Atoms[I].OptionalWidth<>0) then Exit;
        if (First>=0) and (Atoms[I].Minimum>0) then
        begin
          Separate:=True;
          for K:=First to I-1 do
          begin
            if LiteralWork<LastPosition then Exit;
            Dec(LiteralWork,LastPosition);
            for J:=1 to LastPosition-1 do
              if MatchesAtom(Atoms[K],J) and MatchesAtom(Atoms[I],J) then
              begin
                Separate:=False;
                Break;
              end;
            if not Separate then Break;
          end;
          if Separate then First:=-1;
        end;
        if (First<0) and (Atoms[I].Minimum<>Atoms[I].Maximum) then First:=I;
      end;
      AmbiguousBlock:=First>=0;
      Result:=True;
    end;

    // At depth N, an iteration may end only where the remaining
    // iterations and suffix succeed. Keep the final block's start and
    // end, so the chosen captures can be reconstructed without storing
    // every layer of the search.
    function MatchBlockLayers:Boolean;
    var N,I,J,Limit,Width:SizeInt; Stable,Bounded:Boolean;
        NextLast,NextEnd,ThisLast,ThisEnd,Allowed:TPositions;

      // Choose each term in quantifier order while leaving a feasible
      // number of complete blocks after the rest of the current block.
      function MixedBlockWidth(Count,Maximum:SizeInt):SizeInt;
      var Start,Lo,Hi,Low,HighWidth,K,Cap,Least,Most,Take:SizeInt;
      begin
        Lo:=BlockRepeat.Minimum;
        Hi:=Limit;
        while Count>0 do
        begin
          Start:=Count;
          Lo:=Max(0,Lo-1);
          Dec(Hi);
          Low:=Width;
          HighWidth:=Maximum;
          for K:=0 to BlockSize-1 do
          begin
            Cap:=Min(LastPosition,Atoms[K].Maximum);
            Dec(Low,Atoms[K].Minimum);
            Dec(HighWidth,Cap);
            Least:=Max(Lo,(Count-HighWidth-Cap+Maximum-1) div Maximum);
            Most:=Min(Hi,(Count-Low-Atoms[K].Minimum) div Width);
            if Atoms[K].Lazy then Take:=Max(Atoms[K].Minimum,Int64(Count)-HighWidth-Int64(Most)*Maximum)
            else Take:=Min(Cap,Count-Low-Least*Width);
            Dec(Count,Take);
          end;
          if Count=0 then Exit(Start);
        end;
        Result:=0;
      end;

      // A single viable suffix fixes the run length. When all terms
      // accept the same input scalars, every intermediate block width
      // is possible, so the count interval gives the final capture.
      function UniformBlocks:Boolean;
      var P,K,Last,First,Maximum,Count,Least,Most,FinalWidth,FinishAt:SizeInt;
          Variable,Lazy,Accepts,Mixed:Boolean;
      begin
        Result:=False;
        Last:=0;
        for P:=1 to LastPosition do
          if FollowingEnds[P]<>0 then
          begin
            if Last<>0 then Exit;
            Last:=P;
          end;
        if Last=0 then Exit(True);
        Maximum:=0;
        Variable:=False;
        Mixed:=False;
        Lazy:=False;
        for K:=0 to BlockSize-1 do
        begin
          Inc(Maximum,Min(LastPosition,Atoms[K].Maximum));
          if Atoms[K].Minimum=Atoms[K].Maximum then Continue;
          if Variable and (Lazy<>Atoms[K].Lazy) then Mixed:=True;
          Lazy:=Atoms[K].Lazy;
          Variable:=True;
        end;
        if not Variable or (Last>LiteralWork div BlockSize) then Exit;
        First:=Last;
        while First>1 do
        begin
          Accepts:=MatchesAtom(Atoms[0],First-1);
          for K:=1 to BlockSize-1 do
            if MatchesAtom(Atoms[K],First-1)<>Accepts then Exit;
          if not Accepts then Break;
          Dec(First);
        end;
        Dec(LiteralWork,(Last-First)*BlockSize);
        FinishAt:=FollowingEnds[Last];
        FollowingEnds[Last]:=0;
        for P:=First to Last do
        begin
          if Offsets[P]<SearchByte then Continue;
          Count:=Last-P;
          Least:=Max(BlockRepeat.Minimum,(Count+Maximum-1) div Maximum);
          Most:=Min(Limit,Count div Width);
          if Least>Most then Continue;
          FinalWidth:=0;
          if Count>0 then
          begin
            if Mixed then FinalWidth:=MixedBlockWidth(Count,Maximum)
            else if Lazy then FinalWidth:=Min(Maximum,Count-(Most-1)*Width)
            else FinalWidth:=Max(Width,Count-(Least-1)*Maximum);
          end;
          BlockLast[P]:=Last-FinalWidth;
          Nearest[P]:=Last;
          FollowingEnds[P]:=FinishAt;
          // All matches share one suffix. Only a final empty match
          // can follow the earliest feasible start.
          if Mixed then
          begin
            if (P<Last) and (BlockRepeat.Minimum=0) then
            begin
              BlockLast[Last]:=Last;
              Nearest[Last]:=Last;
              FollowingEnds[Last]:=FinishAt;
            end;
            Break;
          end;
        end;
        Result:=True;
      end;

      // Preserve gaps between reachable counts. Each published set is
      // sorted and immutable so adjacent terms can share its storage.
      function CountIntervals:Boolean;
      type TSpan=record Low,High:SizeInt; end;
           TSpans=array of TSpan;
      var Rows:array of array of TSpans;
          Runs:TPositions;
          P,K,C,Start,Posn,Chosen,Used,Remaining,Previous,Budget:SizeInt;
          Span,R,More:TSpans;
          CanStop:Boolean;

        function Viable(const Values:TSpans; MinCount,MaxCount:SizeInt):Boolean;
        var Item:TSpan;
        begin
          for Item in Values do
          begin
            if Item.Low>MaxCount then Break;
            if Item.High>=MinCount then Exit(True);
          end;
          Result:=False;
        end;

        function Merge(const A,B:TSpans):TSpans;
        var X,Y,N:SizeInt; Item:TSpan;
        begin
          if A=nil then Exit(B);
          if B=nil then Exit(A);
          Dec(Budget,Length(A)+Length(B));
          Result:=nil;
          SetLength(Result,Length(A)+Length(B));
          X:=0;
          Y:=0;
          N:=0;
          while (X<Length(A)) or (Y<Length(B)) do
          begin
            if (Y=Length(B)) or ((X<Length(A)) and (A[X].Low<=B[Y].Low)) then
            begin
              Item:=A[X];
              Inc(X);
            end
            else
            begin
              Item:=B[Y];
              Inc(Y);
            end;
            if (N>0) and (Item.Low<=Result[N-1].High+1) then
              Result[N-1].High:=Max(Result[N-1].High,Item.High)
            else
            begin
              Result[N]:=Item;
              Inc(N);
            end;
          end;
          SetLength(Result,N);
        end;
      begin
        Result:=False;
        Budget:=LiteralWork;
        if LastPosition>Budget div (BlockSize+1) then Exit;
        SetLength(Rows,BlockSize+1,LastPosition+1);
        SetLength(Runs,BlockSize);
        for P:=LastPosition downto 1 do
        begin
          for K:=BlockSize-1 downto 0 do
          begin
            if (P<LastPosition) and MatchesAtom(Atoms[K],P) then Inc(Runs[K])
            else Runs[K]:=0;
            Span:=nil;
            for C:=P+Atoms[K].Minimum to P+Min(Runs[K],Atoms[K].Maximum) do
            begin
              Dec(Budget);
              if Budget<0 then Exit;
              Span:=Merge(Span,Rows[K+1][C]);
            end;
            Rows[K][P]:=Span;
          end;
          if FollowingEnds[P]<>0 then SetLength(Rows[BlockSize][P],1);
          More:=nil;
          SetLength(More,Length(Span));
          C:=0;
          while (C<Length(Span)) and (Span[C].Low<Limit) do
          begin
            More[C].Low:=Span[C].Low+1;
            More[C].High:=Min(Limit,Span[C].High+1);
            Inc(C);
          end;
          SetLength(More,C);
          Rows[BlockSize][P]:=Merge(Rows[BlockSize][P],More);
          // Earlier starts may finish at P by skipping optional terms.
          for K:=BlockSize-1 downto 0 do
          begin
            if Atoms[K].Minimum>0 then Break;
            Rows[K][P]:=Merge(Rows[K][P],Rows[BlockSize][P]);
          end;
          if Budget<0 then Exit;
        end;
        Start:=1;
        while Start<=LastPosition do
        begin
          R:=Rows[BlockSize][Start];
          if (Offsets[Start]<SearchByte) or not Viable(R,BlockRepeat.Minimum,Limit) then
          begin
            Inc(Start);
            Continue;
          end;
          Posn:=Start;
          Previous:=Start;
          Used:=0;
          while True do
          begin
            CanStop:=(Used>=BlockRepeat.Minimum) and (FollowingEnds[Posn]<>0);
            R:=Rows[0][Posn];
            Remaining:=Limit-Used;
            if CanStop and (BlockRepeat.Lazy or (Remaining=0) or not Viable(R,0,Remaining-1)) then Break;
            if Remaining<=0 then Exit;
            Previous:=Posn;
            for K:=0 to BlockSize-1 do
            begin
              Chosen:=0;
              for C:=Posn to Min(LastPosition,Posn+Atoms[K].Maximum) do
              begin
                Dec(Budget);
                if Budget<0 then Exit;
                if (C>Posn) and not MatchesAtom(Atoms[K],C-1) then Break;
                R:=Rows[K+1][C];
                if (C-Posn>=Atoms[K].Minimum) and
                   Viable(R,BlockRepeat.Minimum-Used-1,Remaining-1) then
                begin
                  Chosen:=C;
                  if Atoms[K].Lazy then Break;
                end;
              end;
              if Chosen=0 then Exit;
              Posn:=Chosen;
            end;
            Inc(Used);
          end;
          NextLast[Start]:=Previous;
          NextEnd[Start]:=Posn;
          Start:=Max(Start+1,FollowingEnds[Posn]);
        end;
        LiteralWork:=Budget;
        Result:=True;
      end;

      // Leave Steps[BlockSize][P] unset until a consuming iteration
      // or the suffix succeeds. This excludes empty optional iterations.
      function OptionalBlocks:Boolean;
      var Steps:array of TPositions;
          Consumed:array of Boolean;
          Runs:TPositions;
          P,K,Low,HighPos,Candidate,AfterBlock:SizeInt;
      begin
        Result:=False;
        if LastPosition>LiteralWork div BlockSize then Exit;
        SetLength(Steps,BlockSize+1,LastPosition+1);
        SetLength(Runs,BlockSize);
        SetLength(Consumed,BlockSize);
        for P:=LastPosition downto 1 do
        begin
          for K:=BlockSize-1 downto 0 do
          begin
            if (P<LastPosition) and MatchesAtom(Atoms[K],P) then Inc(Runs[K])
            else Runs[K]:=0;
            Consumed[K]:=False;
            Low:=P+Atoms[K].Minimum;
            HighPos:=P+Min(Runs[K],Atoms[K].Maximum);
            while Low<=HighPos do
            begin
              if LiteralWork<=0 then Exit;
              Dec(LiteralWork);
              if Atoms[K].Lazy then
              begin
                Candidate:=Low;
                Inc(Low);
              end
              else
              begin
                Candidate:=HighPos;
                Dec(HighPos);
              end;
              if Steps[K+1][Candidate]<>0 then
              begin
                Steps[K][P]:=Steps[K+1][Candidate];
                Consumed[K]:=Candidate>P;
                Break;
              end;
            end;
          end;
          AfterBlock:=Steps[0][P];
          if (FollowingEnds[P]<>0) and (BlockRepeat.Lazy or (AfterBlock=0)) then NextEnd[P]:=P
          else if AfterBlock<>0 then
          begin
            NextEnd[P]:=NextEnd[AfterBlock];
            NextLast[P]:=NextLast[AfterBlock];
            if NextLast[P]=0 then NextLast[P]:=P;
          end;
          if NextEnd[P]<>0 then
          begin
            Steps[BlockSize][P]:=P;
            Allowed[P]:=P;
            // Earlier starts can reach P after consuming text and
            // finish here by skipping the trailing optional terms.
            for K:=BlockSize-1 downto 0 do
            begin
              if Atoms[K].Minimum>0 then Break;
              if Atoms[K].Lazy or not Consumed[K] then
                Steps[K][P]:=Steps[K+1][P];
            end;
          end;
        end;
        Result:=True;
      end;

    begin
      Result:=False;
      Width:=0;
      Bounded:=True;
      for I:=0 to BlockSize-1 do
      begin
        Inc(Width,Atoms[I].Minimum);
        if Atoms[I].Maximum=MaxInt then Bounded:=False;
      end;
      if Width=0 then
      begin
        // At most one consuming slot per scalar, plus a final empty
        // required slot to preserve the last capture.
        Limit:=Min(BlockRepeat.Maximum,BlockRepeat.Minimum+LastPosition-1);
        if BlockRepeat.Minimum>LastPosition then
        begin
          Dec(Limit,BlockRepeat.Minimum-LastPosition);
          BlockRepeat.Minimum:=LastPosition;
        end;
      end
      else Limit:=Min(BlockRepeat.Maximum,(LastPosition-1) div Width);
      if Limit<BlockRepeat.Minimum then
      begin
        FillChar(FollowingEnds[0],Length(FollowingEnds)*SizeOf(SizeInt),0);
        Exit(True);
      end;
      if (Width>0) and (Limit>LiteralWork div LastPosition div (BlockSize+1)) and
         UniformBlocks then Exit(True);
      SetLength(NextLast,LastPosition+1);
      SetLength(NextEnd,LastPosition+1);
      SetLength(ThisLast,LastPosition+1);
      SetLength(ThisEnd,LastPosition+1);
      SetLength(Allowed,LastPosition+1);
      N:=Limit;
      if Bounded and (Width>0) and
         (Limit>LiteralWork div LastPosition div (BlockSize+1)) then
      begin
        if CountIntervals then N:=-1
        else
        begin
          FillChar(NextLast[0],Length(NextLast)*SizeOf(SizeInt),0);
          FillChar(NextEnd[0],Length(NextEnd)*SizeOf(SizeInt),0);
        end;
      end;
      if (N>=0) and Bounded and (Limit>BlockRepeat.Minimum) and
         (((Width>0) and (Limit=(LastPosition-1) div Width)) or
          ((Width=0) and (Limit-BlockRepeat.Minimum>=LastPosition-1))) and
         (Limit>LiteralWork div LastPosition div (BlockSize+1)) then
      begin
        if not OptionalBlocks then Exit;
        N:=BlockRepeat.Minimum-1;
      end;
      while N>=0 do
      begin
        Stable:=N<Limit;
        if N<Limit then
          if not MatchLiteralBranches(BlockTerms,Allowed,BlockNext,nil,False,
            (Width=0) and (N>=BlockRepeat.Minimum)) then Exit;
        for I:=1 to LastPosition do
        begin
          J:=0;
          if N<Limit then J:=BlockNext[I];
          ThisLast[I]:=0;
          ThisEnd[I]:=0;
          if (N>=BlockRepeat.Minimum) and (FollowingEnds[I]<>0) and
             (BlockRepeat.Lazy or (J=0)) then ThisEnd[I]:=I
          else if J<>0 then
          begin
            ThisEnd[I]:=NextEnd[J];
            ThisLast[I]:=NextLast[J];
            if ThisLast[I]=0 then ThisLast[I]:=I;
          end;
          if (ThisEnd[I]<>NextEnd[I]) or (ThisLast[I]<>NextLast[I]) then Stable:=False;
          if ThisEnd[I]<>0 then Allowed[I]:=I else Allowed[I]:=0;
        end;
        Swap:=NextEnd; NextEnd:=ThisEnd; ThisEnd:=Swap;
        Swap:=NextLast; NextLast:=ThisLast; ThisLast:=Swap;
        Swap:=nil;
        // An identical row, including capture starts, repeats until
        // the minimum count changes the transition.
        if Stable then
        begin
          if N<BlockRepeat.Minimum then Break;
          N:=BlockRepeat.Minimum;
        end;
        Dec(N);
      end;
      for I:=1 to LastPosition do
      begin
        Nearest[I]:=NextEnd[I];
        BlockLast[I]:=NextLast[I];
        if BlockLast[I]=0 then BlockLast[I]:=I;
        FollowingEnds[I]:=FollowingEnds[Nearest[I]];
      end;
      Result:=True;
    end;

    // Solve the terms backwards once for all starts. Store their
    // selected endpoints to reconstruct the final iteration's captures.
    function MatchBlocks:Boolean;
    var I,J,K,N,Previous:SizeInt;
    begin
      Result:=False;
      SetLength(BlockLast,LastPosition+1);
      BlockBase:=Length(LiteralRuns);
      SetLength(LiteralRuns,BlockBase+BlockSize);
      SetLength(SuffixSteps,Length(LiteralRuns));
      SetLength(BlockTerms,1,BlockSize);
      for K:=0 to BlockSize-1 do
      begin
        BlockTerms[0][K]:=BlockBase+K;
        with LiteralRuns[BlockBase+K] do
        begin
          Matcher:=Atoms[K];
          Minimum:=Matcher.Minimum;
          Maximum:=Matcher.Maximum;
          Lazy:=Matcher.Lazy;
          BodyWidth:=1;
        end;
      end;
      if AmbiguousBlock then Exit(MatchBlockLayers);
      for I:=1 to LastPosition do Repeats[I]:=I;
      if not MatchLiteralBranches(BlockTerms,Repeats,BlockNext,nil,True) then Exit;
      for I:=1 to LastPosition do
      begin
        J:=I;
        Previous:=I;
        N:=0;
        while (J>0) and (N<=BlockRepeat.Maximum) do
        begin
          if LiteralWork<=0 then Exit;
          Dec(LiteralWork);
          if (N>=BlockRepeat.Minimum) and (FollowingEnds[J]<>0) then
          begin
            BlockLast[I]:=Previous;
            Nearest[I]:=J;
            if BlockRepeat.Lazy then Break;
          end;
          Previous:=J;
          J:=BlockNext[J];
          Inc(N);
        end;
        if StartAnchor then Break;
      end;
      for I:=1 to LastPosition do
        if BlockLast[I]=0 then FollowingEnds[I]:=0
        else FollowingEnds[I]:=FollowingEnds[Nearest[I]];
      Result:=True;
    end;

    function FoldRepeatedRun:Boolean;
    begin
      Result:=False;
      if Atom.Maximum=MaxInt then Exit;
      // Suffix groups retain their own ordinary capture boundaries.
      BareRun:=At>Length(Pattern);
      OverlapRun:=not BareRun and (Copy(Pattern,At,MaxInt)<>'$');
      // Check gaps between feasible counts after matching the scalar run.
      InnerRun:=Atoms[0];
      OuterRun:=Atom;
      if OverlapRun then Atoms[0].Lazy:=True;
      Atoms[0].Minimum:=Min(Int64(Atom.Minimum)*InnerRun.Minimum,LastPosition);
      Atoms[0].Maximum:=Min(Int64(Atom.Maximum)*InnerRun.Maximum,LastPosition);
      Result:=True;
    end;

    // Without a suffix, required iterations reserve their minimum.
    // Optional iterations never backtrack to absorb a short tail.
    function BareRunLength(Available:SizeInt):SizeInt;
    var P,Q,Tail:SizeInt;
    begin
      P:=InnerRun.Minimum;
      Q:=InnerRun.Maximum;
      if InnerRun.Lazy then
      begin
        if OuterRun.Lazy then Exit(Atoms[0].Minimum);
        Exit((Available div P)*P);
      end;
      Result:=Min(Available,Int64(OuterRun.Minimum)*Q);
      if OuterRun.Lazy then Exit;
      Tail:=(Available-Result) mod Q;
      Result:=Available;
      if Tail<P then Dec(Result,Tail);
    end;

    // Compare the preferred partitions in regex order. Skip equal
    // stretches of minimum or maximum widths in a single step.
    function PreferRunLength(A,B:SizeInt):Boolean;
    var P,Q,X,Y,U,V,K:SizeInt;
    begin
      P:=InnerRun.Minimum;
      Q:=InnerRun.Maximum;
      if InnerRun.Lazy then
      begin
        X:=Min(OuterRun.Maximum,A div P);
        Y:=Min(OuterRun.Maximum,B div P);
      end
      else
      begin
        X:=Max(OuterRun.Minimum,(A+Q-1) div Q);
        Y:=Max(OuterRun.Minimum,(B+Q-1) div Q);
      end;
      while (X>0) and (Y>0) do
      begin
        if InnerRun.Lazy then
        begin
          U:=Max(P,A-(X-1)*Q);
          V:=Max(P,B-(Y-1)*Q);
        end
        else
        begin
          U:=Min(Q,A-(X-1)*P);
          V:=Min(Q,B-(Y-1)*P);
        end;
        if U<>V then Exit((U<V)=InnerRun.Lazy);
        K:=1;
        if U=P then K:=Min((X*Q-A) div (Q-P),(Y*Q-B) div (Q-P))
        else if U=Q then K:=Min((A-X*P) div (Q-P),(B-Y*P) div (Q-P));
        Dec(A,K*U);
        Dec(B,K*V);
        Dec(X,K);
        Dec(Y,K);
      end;
      Result:=(X<Y)=OuterRun.Lazy;
    end;

    function LastRunWidth(N:SizeInt):SizeInt;
    var Lo,Hi:SizeInt;
    begin
      Lo:=Max(OuterRun.Minimum,(N+InnerRun.Maximum-1) div InnerRun.Maximum);
      Hi:=Min(OuterRun.Maximum,N div InnerRun.Minimum);
      if Lo>Hi then Exit(-1);
      if N=0 then Exit(0);
      if InnerRun.Lazy then Result:=Min(InnerRun.Maximum,N-(Hi-1)*InnerRun.Minimum)
      else Result:=Max(InnerRun.Minimum,N-(Lo-1)*InnerRun.Maximum);
    end;

    function ReadAtom:Boolean;
    var ByteValue,PropertyKind:Char; StartAt:SizeInt; HexScalar:Integer;
    begin
      Result:=False;
      Atom.Alternatives:=nil;
      Atom.Kind:='L';
      HexScalar:=-1;
      Atom.ClassRanges:=nil;
      if QuoteEnd>0 then
      begin
        HexScalar:=ReadScalar(Pattern,At,QuoteEnd-1);
        if HexScalar<0 then Exit;
        if At=QuoteEnd then
        begin
          Inc(At,2);
          QuoteEnd:=0;
        end;
        ByteValue:=#0;
      end
      else
      begin
        StartAt:=At;
        ByteValue:=Pattern[At];
        Inc(At);
        case ByteValue of
          '[':
            begin
              if (At<=Length(Pattern)) and (Pattern[At]='^') then Inc(At);
              if (At<=Length(Pattern)) and (Pattern[At]=']') then Inc(At);
              while (At<=Length(Pattern)) and (Pattern[At]<>']') do
              begin
                if Copy(Pattern,At,2)='[:' then
                begin
                  At:=PosEx(':]',Pattern,At+2);
                  if At=0 then Exit;
                  Inc(At,2);
                  Continue;
                end;
                if Pattern[At]=#92 then
                begin
                  Inc(At);
                  if (At<=Length(Pattern)) and (Pattern[At]='c') then Inc(At);
                end;
                Inc(At);
              end;
              if (At>Length(Pattern)) or
                 not ParseBracketClass(Pattern,StartAt,At,UnicodeProperties,Atom.ClassBytes,Atom.PropertyKinds,Atom.ClassRanges,Atom.ClassCategories,Atom.Negated) then Exit;
              Inc(At);
              Atom.Kind:='[';
            end;
          '.': Atom.Kind:='.';
          #92:
            begin
              if At>Length(Pattern) then Exit;
              ByteValue:=Pattern[At];
              Inc(At);
              case ByteValue of
                'd','D','s','S','w','W','b','B','A','Z','z','h','H','v','V','R': Atom.Kind:=ByteValue;
                'p','P':
                  begin
                    if not ReadCategory(Pattern,At,Length(Pattern),Atom.Categories,PropertyKind) then Exit;
                    Atom.Kind:=ByteValue;
                    if PropertyKind<>#0 then
                    begin
                      Atom.Kind:='[';
                      Atom.ClassBytes:=[];
                      Atom.ClassCategories:=[];
                      Atom.Negated:=False;
                      if ByteValue='P' then PropertyKind:=Chr(Ord(PropertyKind) xor $20);
                      Atom.PropertyKinds:=[PropertyKind];
                    end;
                  end;
                'G':
                  begin
                    if Length(Atoms)<>0 then Exit;
                    Atom.Kind:='G';
                  end;
                'N':
                  if Copy(Pattern,At,3)='{U+' then
                  begin
                    if not ReadHexEscape(Pattern,At,Length(Pattern),HexScalar) then Exit;
                    Inc(SpecialCount);
                  end
                  else Atom.Kind:='N';
                'x','o','0': if not ReadNumericEscape(Pattern,At,Length(Pattern),HexScalar) then Exit;
                '1'..'7':
                  begin
                    // A nonzero escape needs three octal digits to be
                    // unambiguous in the portable matcher.
                    if (At+1>Length(Pattern)) or not (Pattern[At] in ['0'..'7']) or
                      not (Pattern[At+1] in ['0'..'7']) or
                      not ReadNumericEscape(Pattern,At,Length(Pattern),HexScalar) then Exit;
                  end;
                'c': if not ReadControlEscape(Pattern,At,Length(Pattern),ByteValue) then Exit;
                'a': ByteValue:=#7;
                'e': ByteValue:=#27;
                't': ByteValue:=#9;
                'n': ByteValue:=#10;
                'f': ByteValue:=#12;
                'r': ByteValue:=#13;
                else
                  if Ord(ByteValue)>127 then
                  begin
                    Dec(At);
                    HexScalar:=ReadScalar(Pattern,At,Length(Pattern));
                    if HexScalar<0 then Exit;
                    Inc(SpecialCount);
                  end
                  else if not (ByteValue in LiteralEscapeBytes) then Exit;
              end;
            end;
          '^','$': Atom.Kind:=ByteValue;
          '*','+','?','(',')',']','{','}','|': Exit;
        end;
      end;
      Atom.Literal:=Ord(ByteValue);
      if HexScalar>=0 then Atom.Literal:=HexScalar
      else if Atom.Literal>127 then
      begin
        At:=StartAt;
        Atom.Literal:=ReadScalar(Pattern,At,Length(Pattern));
        if Atom.Literal<0 then Exit;
      end;
      if CaselessMode and (Atom.Kind='L') then
      begin
        Atom.Literal:=FoldScalar(Atom.Literal);
        if Atom.Literal>127 then Exit;
        Inc(SpecialCount);
      end;
      if Atom.Kind<>'L' then Inc(SpecialCount);
      Atom.Minimum:=1;
      Atom.Maximum:=1;
      Atom.Lazy:=False;
      Atom.Quantified:=False;
      Atom.Assertion:=Atom.Kind in ['b','B','^','$','A','Z','z','G'];
      Atom.GroupWidth:=1;
      Atom.OptionalWidth:=0;
      if QuoteEnd>0 then Exit(True);
      Result:=ReadQuantifier;
      if Result and (Atom.Minimum=1) and (Atom.Maximum=1) then
        Atom.Quantified:=False;
    end;

    // A group of scalar sequences is one variable-width atom. This
    // preserves branch order without expanding each run into scalar atoms.
    procedure ReadLiteralRunAlternatives;
    var BeginAt, SavedSpecialCount, SavedQuoteEnd, FirstRun, SavedCaptures,SavedNames:SizeInt;
      Branches:TLiteralBranches;

      // Store capture boundaries as run indices. The final block
      // determines the scalar offsets for delimited variable runs.
      // A repeated branch may contain several alternatives of different
      // widths. Distribute scalar runs in source order. Negative entries
      // mark capture boundaries and consume no input.
      function ReadChoicePaths(out Paths:TLiteralBranches; Level:SizeInt; var Budget:SizeInt):Boolean;
      var Prefixes,Parts,Joined:TLiteralBranches;
        Prefix,Part,Path:TPositions;
        N,K,RunId,Cost:SizeInt;
      begin
        Result:=False;
        Paths:=nil;
        if Level>16 then Exit;
        repeat
          Prefixes:=nil;
          SetLength(Prefixes,1);
          while (At<=Length(Pattern)) and not (Pattern[At] in [')','|']) do
          begin
            Parts:=nil;
            if Pattern[At]='(' then
            begin
              N:=-1;
              if Copy(Pattern,At,3)='(?:' then Inc(At,3)
              else
              begin
                N:=Length(Captures);
                if (N>=99) or not ReadCaptureName then Exit;
                SetLength(Captures,N+1);
              end;
              if not ReadChoicePaths(Parts,Level+1,Budget) then Exit;
              Inc(At);
              if (At<=Length(Pattern)) and (Pattern[At] in ['?','*','+','{']) then Exit;
              if N>=0 then
                for K:=0 to High(Parts) do
                  Parts[K]:=Concat(TPositions.Create(-2*N-1),Parts[K],TPositions.Create(-2*N-2));
            end
            else
            begin
              if (Copy(Pattern,At,2)=#92+'Q') or not ReadAtom or
                 not (Atom.Kind in ['L','[','.','N','p','P','h','H','v','V','d','D','s','S','w','W']) then Exit;
              if Atom.Maximum=0 then Continue;
              RunId:=Length(LiteralRuns);
              SetLength(LiteralRuns,RunId+1);
              with LiteralRuns[RunId] do
              begin
                Matcher:=Atom;
                Minimum:=Atom.Minimum;
                Maximum:=Atom.Maximum;
                Lazy:=Atom.Lazy;
                BodyWidth:=1;
                ChoiceSource:=RunId+1;
              end;
              SetLength(Parts,1,1);
              Parts[0][0]:=RunId;
            end;
            if Length(Prefixes)>MaxExpandedAtoms div Length(Parts) then Exit;
            SetLength(Joined,Length(Prefixes)*Length(Parts));
            K:=0;
            for Prefix in Prefixes do
              for Part in Parts do
              begin
                Cost:=1+Length(Prefix)+Length(Part);
                if Cost>Budget then Exit;
                Dec(Budget,Cost);
                Joined[K]:=Concat(Prefix,Part);
                Inc(K);
              end;
            Prefixes:=Joined;
            Joined:=nil;
          end;
          if (At>Length(Pattern)) or (Length(Paths)+Length(Prefixes)>MaxExpandedAtoms) then Exit;
          for Path in Prefixes do
            if Length(Path)=0 then Exit;
          Paths:=Concat(Paths,Prefixes);
          if Pattern[At]=')' then Exit(True);
          Inc(At);
        until False;
      end;

      function ReadMixedChoices:Boolean;
      var Paths:TLiteralBranches; Budget,I,J,N,RunId,Count:SizeInt;
      begin
        Result:=False;
        if (Depth<>2) or (OpenGroups[1]>=0) or (OpenGroups[0]>=0) then Exit;
        Budget:=MaxExpandedCaptureRecords;
        if not ReadChoicePaths(Paths,0,Budget) or (Length(Paths)<2) or
           (Copy(Pattern,At,5)<>')??){') or (Length(Captures)=SavedCaptures) or
           (Length(Captures)-SavedCaptures>MaxExpandedCaptureRecords div Length(Paths)) then Exit;
        for N:=SavedCaptures to High(Captures) do
          with Captures[N] do
          begin
            FirstAtom:=Length(Atoms);
            AfterLastAtom:=FirstAtom+1;
            RepeatedAt:=-1;
            Earlier:=-1;
            BranchNumber:=1;
            SetLength(ChoiceStarts,Length(Paths));
            SetLength(ChoiceEnds,Length(Paths));
          end;
        SetLength(Branches,Length(Paths));
        Count:=0;
        for I:=0 to High(Paths) do
        begin
          J:=0;
          SetLength(Branches[I],Length(Paths[I]));
          for RunId in Paths[I] do
            if RunId<0 then
            begin
              N:=(-RunId-1) div 2;
              if Odd(RunId) then Captures[N].ChoiceStarts[I]:=J+1
              else Captures[N].ChoiceEnds[I]:=J;
            end
            else
            begin
              // Each continuation needs its own suffix cost table.
              Inc(Count);
              if Count>MaxExpandedCells div LastPosition then Exit;
              N:=Length(LiteralRuns);
              SetLength(LiteralRuns,N+1);
              LiteralRuns[N]:=LiteralRuns[RunId];
              Branches[I][J]:=N;
              Inc(J);
            end;
          if J=0 then Exit;
          SetLength(Branches[I],J);
        end;
        Result:=True;
      end;

      function ReadBranches(out Parsed:TLiteralBranches; Nesting:Integer):Boolean; forward;

      function ReadCapturedBranches:Boolean;
      var Branch:TPositions;

        function ReadSequence(Nesting:SizeInt):Boolean;
        var N,RunIndex:SizeInt; Term:TLiteralRun;
        begin
          Result:=False;
          if Nesting>16 then Exit;
          while (At<=Length(Pattern)) and not (Pattern[At] in [')','|']) do
          begin
            Term:=Default(TLiteralRun);
            // Repeated branch captures use fixed offsets. Suffix
            // captures can instead follow the selected run endpoints.
            if Copy(Pattern,At,3)='(?:' then
            begin
              Inc(At,3);
              if not ReadBranches(Term.Branches,Nesting+1) then Exit;
              Inc(At);
              if FoldedRun and (Depth=1) then
                Term.BodyWidth:=LiteralBranchWidth(Term.Branches)
              else Term.BodyWidth:=FixedBranchWidth(Term.Branches);
              if (Term.BodyWidth=0) or (Term.BodyWidth>LastPosition) then Exit;
              Atom.Minimum:=1;
              Atom.Maximum:=1;
              Atom.Lazy:=False;
              Atom.Quantified:=False;
              Atom.Assertion:=False;
              if not ReadQuantifier or (Atom.Minimum<>Atom.Maximum) or
                 (Atom.Minimum>LastPosition div Term.BodyWidth) then Exit;
              if Atom.Minimum=0 then Continue;
              Term.Minimum:=Atom.Minimum;
              Term.Maximum:=Atom.Maximum;
              Term.Lazy:=False;
              RunIndex:=Length(LiteralRuns);
              SetLength(LiteralRuns,RunIndex+1);
              LiteralRuns[RunIndex]:=Term;
              SetLength(Branch,Length(Branch)+1);
              Branch[High(Branch)]:=RunIndex;
              Continue;
            end;
            if Pattern[At]='(' then
            begin
              N:=Length(Captures);
              if (N>=99) or not ReadCaptureName then Exit;
              SetLength(Captures,N+1);
              Captures[N].FirstAtom:=Length(Atoms);
              Captures[N].AfterLastAtom:=Length(Atoms)+1;
              Captures[N].RepeatedAt:=-1;
              Captures[N].Earlier:=-1;
              Captures[N].BranchNumber:=Length(Branches)+1;
              Captures[N].BranchStart:=Length(Branch);
              if not ReadSequence(Nesting+1) or (At>Length(Pattern)) or (Pattern[At]<>')') then Exit;
              Captures[N].BranchEnd:=Length(Branch);
              Inc(At);
              if (At<=Length(Pattern)) and (Pattern[At] in ['?','*','+','{']) then Exit;
              Continue;
            end;
            if (Copy(Pattern,At,2)=#92+'Q') or not ReadAtom or
               not (Atom.Kind in ['L','[','.','N','p','P','h','H','v','V','d','D','s','S','w','W']) then Exit;
            // Keep the surrounding capture's run indices identical for
            // an empty group and for a term explicitly repeated zero times.
            if Atom.Maximum=0 then Continue;
            Term.Matcher:=Atom;
            Term.Minimum:=Atom.Minimum;
            Term.Maximum:=Atom.Maximum;
            Term.Lazy:=Atom.Lazy;
            Term.BodyWidth:=1;
            RunIndex:=Length(LiteralRuns);
            SetLength(LiteralRuns,RunIndex+1);
            LiteralRuns[RunIndex]:=Term;
            SetLength(Branch,Length(Branch)+1);
            Branch[High(Branch)]:=RunIndex;
          end;
          Result:=True;
        end;

      begin
        Result:=False;
        if not (FoldedRun and (Depth=1)) and
           ((Depth<>2) or (OpenGroups[1]>=0) or (OpenGroups[0]>=0)) then Exit;
        repeat
          Branch:=nil;
          if not ReadSequence(0) or (Branch=nil) or (At>Length(Pattern)) then Exit;
          SetLength(Branches,Length(Branches)+1);
          Branches[High(Branches)]:=Branch;
          if Pattern[At]=')' then Break;
          Inc(At);
        until False;
        if FoldedRun and (Depth=1) then
        begin
          Exit((Length(Captures)>SavedCaptures) and (Length(Branches)>1) and
            ((At=Length(Pattern)) or not (Pattern[At+1] in ['?','*','+','{'])));
        end;
        Result:=(Length(Captures)>SavedCaptures) and (Length(Branches)>1) and
          ((LiteralBranchWidth(Branches)>0) or ScalarRanges(Branches) or RunSequences(Branches)) and
          (Copy(Pattern,At,5)=')??){');
      end;

      function ReadBranches(out Parsed:TLiteralBranches; Nesting:Integer):Boolean;
      var Branch:TPositions;
        Term:TLiteralRun;
        RunIndex:SizeInt;
      begin
        Parsed:=nil;
        Branch:=nil;
        if Nesting>16 then Exit(False);
        while At<=Length(Pattern) do
        begin
          Term:=Default(TLiteralRun);
          if Copy(Pattern,At,3)='(?:' then
          begin
            Inc(At,3);
            if not ReadBranches(Term.Branches,Nesting+1) then Exit(False);
            Inc(At);
            Term.BodyWidth:=LiteralBranchWidth(Term.Branches);
            Atom.Minimum:=1;
            Atom.Maximum:=1;
            Atom.Lazy:=False;
            Atom.Quantified:=False;
            Atom.Assertion:=False;
            if not ReadQuantifier then Exit(False);
          end
          else
          begin
            if (Copy(Pattern,At,2)=#92+'Q') or not ReadAtom or
               not (Atom.Kind in ['L','[','.','N','p','P','h','H','v','V','d','D','s','S','w','W']) then Exit(False);
            Term.Matcher:=Atom;
            Term.BodyWidth:=1;
          end;
          Term.Minimum:=Atom.Minimum;
          Term.Maximum:=Atom.Maximum;
          Term.Lazy:=Atom.Lazy;
          RunIndex:=Length(LiteralRuns);
          SetLength(LiteralRuns,RunIndex+1);
          LiteralRuns[RunIndex]:=Term;
          SetLength(Branch,Length(Branch)+1);
          Branch[High(Branch)]:=RunIndex;
          if (At<=Length(Pattern)) and (Pattern[At] in ['|',')']) then
          begin
            SetLength(Parsed,Length(Parsed)+1);
            Parsed[High(Parsed)]:=Branch;
            Branch:=nil;
            if Pattern[At]=')' then Exit(True);
            Inc(At);
          end;
        end;
        Result:=False;
      end;

    begin
      if (At>Length(Pattern)) or (PosEx('|',Pattern,At)=0) or (Length(Atoms)>=MaxAtoms) then Exit;
      BeginAt:=At;
      SavedSpecialCount:=SpecialCount;
      SavedQuoteEnd:=QuoteEnd;
      FirstRun:=Length(LiteralRuns);
      SavedCaptures:=Length(Captures);
      SavedNames:=Length(CaptureNames);
      if not ReadCapturedBranches then
      begin
        SetLength(Captures,SavedCaptures);
        SetLength(CaptureNames,SavedNames);
        At:=BeginAt;
        SpecialCount:=SavedSpecialCount;
        QuoteEnd:=SavedQuoteEnd;
        SetLength(LiteralRuns,FirstRun);
        Branches:=nil;
      end;
      if (Branches=nil) and not ReadMixedChoices then
      begin
        SetLength(Captures,SavedCaptures);
        SetLength(CaptureNames,SavedNames);
        At:=BeginAt;
        SpecialCount:=SavedSpecialCount;
        QuoteEnd:=SavedQuoteEnd;
        SetLength(LiteralRuns,FirstRun);
        Branches:=nil;
      end;
      if (Branches=nil) and (not ReadBranches(Branches,0) or (Length(Branches)<2)) then
      begin
        At:=BeginAt;
        SpecialCount:=SavedSpecialCount;
        QuoteEnd:=SavedQuoteEnd;
        SetLength(LiteralRuns,FirstRun);
        Exit;
      end;
      if FoldedRun and (Depth=1) then
        while SavedCaptures<Length(Captures) do
        begin
          Captures[SavedCaptures].RepeatedAt:=Length(Atoms);
          Inc(SavedCaptures);
        end;
      Atom.Kind:='E';
      Atom.Alternatives:=Branches;
      Atom.Minimum:=1;
      Atom.Maximum:=1;
      Atom.Lazy:=False;
      Atom.Quantified:=True;
      Inc(SpecialCount);
      SetLength(Atoms,Length(Atoms)+1);
      Atoms[High(Atoms)]:=Atom;
    end;

    // Visit widths in quantifier order, retaining the run boundaries
    // of each candidate so a later capture never has to guess a split.
    function BuildBranchMatches:Boolean;
    var B,Count,Run:SizeInt;
      Ranges,Possible:Boolean;

      function Visit(K:SizeInt):Boolean;
      var RunIndex,Width,Step,J:SizeInt;
        Saved:TLiteralRun;
      begin
        Result:=False;
        if Ranges and (K<Length(SingleBranch[0])) then
        begin
          RunIndex:=SingleBranch[0][K];
          Saved:=LiteralRuns[RunIndex];
          Width:=Saved.Minimum;
          Step:=1;
          // Delimiter detection can force a greedy scan. Enumerated
          // widths follow the original quantifier instead.
          if not Saved.Matcher.Lazy then
          begin
            Width:=Min(Saved.Maximum,LastPosition);
            Step:=-1;
          end;
          while (Width>=Saved.Minimum) and (Width<=Saved.Maximum) and (Width<=LastPosition) do
          begin
            LiteralRuns[RunIndex].Minimum:=Width;
            LiteralRuns[RunIndex].Maximum:=Width;
            if not Visit(K+1) then Exit;
            Inc(Width,Step);
          end;
          LiteralRuns[RunIndex]:=Saved;
          Exit(True);
        end;
        // The lazy optional wrapper already supplies the empty choice.
        // Every successor stored here must advance the input position.
        if Ranges and (LiteralBranchWidth(SingleBranch)=0) then Exit(True);
        SetLength(BranchMatches,Count+1);
        if not MatchLiteralBranches(SingleBranch,LiteralSuffix,BranchMatches[Count]) then Exit;
        SetLength(BranchNumbers[AtomIndex],Count+1);
        BranchNumbers[AtomIndex][Count]:=B+1;
        SetLength(BranchOffsets[AtomIndex],Count+1);
        if Ranges then
        begin
          SetLength(BranchOffsets[AtomIndex][Count],K+1);
          for J:=0 to K-1 do
            BranchOffsets[AtomIndex][Count][J+1]:=BranchOffsets[AtomIndex][Count][J]+
              LiteralRuns[SingleBranch[0][J]].Minimum;
        end;
        Inc(Count);
        Result:=True;
      end;

    begin
      Result:=False;
      Ranges:=ScalarRanges(Atom.Alternatives);
      SetLength(SingleBranch,1);
      Count:=0;
      for B:=0 to High(Atom.Alternatives) do
      begin
        SingleBranch[0]:=Atom.Alternatives[B];
        // Reject impossible terms before visiting any earlier widths.
        // Every remaining path must reach the work-budget check.
        Possible:=True;
        for Run in SingleBranch[0] do
          if LiteralRuns[Run].Minimum>LastPosition then Possible:=False;
        if Possible and not Visit(0) then Exit;
      end;
      if Count=0 then
      begin
        SetLength(BranchMatches,1);
        SetLength(BranchMatches[0],LastPosition+1);
      end;
      Result:=True;
    end;

    function IsWordAt(Position:SizeInt):Boolean;
    var Scalar:SizeInt;
    begin
      if (Position<1) or (Position>=LastPosition) then Exit(False);
      Scalar:=Scalars[Position];
      if UnicodeProperties then
        Exit(ScalarCategory(Scalar) in WordCategories);
      Result:=(Scalar<=127) and (Char(Scalar) in ['a'..'z','A'..'Z','0'..'9','_']);
    end;

    function NewlineWidth(Position:SizeInt):SizeInt;
    begin
      if (Position<1) or (Position>=LastPosition) then Exit(0);
      if NewlineScalar>=0 then Exit(Ord(Scalars[Position]=NewlineScalar));
      if (Scalars[Position]=13) and (Scalars[Position+1]=10) then Exit(2);
      if NewlineScalar=-1 then Exit(0);
      if (Scalars[Position]=10) and (Position>1) and (Scalars[Position-1]=13) then Exit(0);
      if NewlineScalar=-2 then Exit(Ord((Scalars[Position]=10) or (Scalars[Position]=13)));
      Result:=Ord(MatchesSpecialProperty('v',Scalars[Position]));
    end;

    function AfterNewline(Position:SizeInt):Boolean;
    begin
      Result:=(NewlineWidth(Position-1)=1) or (NewlineWidth(Position-2)=2);
    end;

    function MatchesAssertion(Kind:Char; Position:SizeInt):Boolean;
    begin
      case Kind of
        'b','B': Result:=(IsWordAt(Position-1)<>IsWordAt(Position))=(Kind='b');
        '^': Result:=(Position=1) or (MultilineMode and AfterNewline(Position));
        '$': Result:=(Position=LastPosition) or (MultilineMode and (NewlineWidth(Position)>0));
        'A': Result:=Position=1;
        'G': Result:=True; // The search loop restricts the match start.
        '!': Result:=False; // A consuming search-start group cannot repeat.
        'Z': Result:=(Position=LastPosition) or
          ((NewlineWidth(Position)>0) and (Position+NewlineWidth(Position)=LastPosition));
        'z': Result:=Position=LastPosition;
        else Result:=False;
      end;
    end;

    function MatchesAtom(const Atom:TAtom; Position:SizeInt):Boolean;
    var InClass:Boolean; Range:TClassRange; Scalar:SizeInt;
    begin
      Scalar:=Scalars[Position];
      case Atom.Kind of
        'L':
          begin
            if CaselessMode then Scalar:=FoldScalar(Scalar);
            Result:=Scalar=Atom.Literal;
          end;
        '[':
          begin
            InClass:=(Value[Offsets[Position]] in Atom.ClassBytes) or
              MatchesSpecialPropertyClass(Atom.PropertyKinds,Scalar) or
              ((Atom.ClassCategories<>[]) and (ScalarCategory(Scalar) in Atom.ClassCategories));
            if not InClass then
              for Range in Atom.ClassRanges do
                if (Scalar>=Range.First) and (Scalar<=Range.Last) then
                begin
                  InClass:=True;
                  Break;
                end;
            Result:=InClass<>Atom.Negated;
          end;
        '.': Result:=((Options and DotAll)<>0) or ((NewlineWidth(Position)=0) and (NewlineWidth(Position-1)<>2));
        'N': Result:=(NewlineWidth(Position)=0) and (NewlineWidth(Position-1)<>2);
        'p','P': Result:=(ScalarCategory(Scalar) in
          Atom.Categories)=(Atom.Kind='p');
        'h','H','v','V': Result:=MatchesSpecialProperty(Atom.Kind,Scalar);
        'd','D':
          if UnicodeProperties then
            Result:=(ScalarCategory(Scalar)=TUnicodeCategory.ucDecimalNumber)=(Atom.Kind='d')
          else Result:=((Scalar>=48) and (Scalar<=57))=(Atom.Kind='d');
        's','S':
          if UnicodeProperties then Result:=MatchesSpecialProperty(Atom.Kind,Scalar)
          else Result:=((Scalar<=127) and (Char(Scalar) in [#9,#10,#12,#13,' ']))=(Atom.Kind='s');
        'w','W': Result:=IsWordAt(Position)=(Atom.Kind='w');
        else Result:=False;
      end;
    end;

    // No single match can cross an unmatchable scalar, even in global mode.
    function ScalarBudget(First,Limit:SizeInt):SizeInt;
    var I,J,Run:SizeInt;
    begin
      Result:=LastPosition-1;
      if (Limit-First)*Result>MaxExpandedCells then Exit;
      for J:=First to Limit-1 do
        if (Atoms[J].OptionalWidth=0) and not Atoms[J].Assertion and
           not (Atoms[J].Kind in ['L','[','.','N','p','P','h','H','v','V','d','D','s','S','w','W']) then Exit;
      Result:=0;
      Run:=0;
      for I:=1 to LastPosition-1 do
      begin
        J:=First;
        while J<Limit do
        begin
          if (Atoms[J].OptionalWidth=0) and not Atoms[J].Assertion and
             MatchesAtom(Atoms[J],I) then Break;
          Inc(J);
        end;
        if J=Limit then Run:=0
        else
        begin
          Inc(Run);
          Result:=Max(Result,Run);
        end;
      end;
    end;

    function BranchOffset(const Branch:TPositions; StartAt,Limit:SizeInt):SizeInt;
    var K,RunStart:SizeInt;
    begin
      Result:=StartAt;
      for K:=0 to Limit-1 do
        with LiteralRuns[Branch[K]] do
        begin
          RunStart:=Result;
          Inc(Result,Minimum*BodyWidth);
          if Minimum<>Maximum then
          begin
            while (Result<LastPosition) and MatchesAtom(Matcher,Result) do Inc(Result);
            Result:=Min(Result-DelimiterPrefix,Int64(RunStart)+Maximum);
          end;
        end;
    end;

    function ReplacementText(StartAt,EndAt:SizeInt):string;
    var J,Number,Digits,TwoDigits,Closing:SizeInt; Name:string;

      function CaptureText(Number:SizeInt):string;
      var First,AfterLast,Position,OptionIndex,VariantIndex:SizeInt;
      begin
      Capture:=Captures[Number-1];
      First:=1;
      AfterLast:=1;
      while not Capture.Skipped do
      begin
        OptionIndex:=Capture.FirstAtom-1;
        while OptionIndex>=0 do
        begin
          if (Atoms[OptionIndex].OptionalWidth>0) and
             (OptionIndex+1+Atoms[OptionIndex].OptionalWidth>=Capture.AfterLastAtom) and
             (Number-1>=Atoms[OptionIndex].FirstCapture) and
             (Number-1<Atoms[OptionIndex].AfterLastCapture) and
             (TakenOptions[OptionIndex]=0) then Break;
          Dec(OptionIndex);
        end;
        Position:=Capture.RepeatedAt;
        if (OptionIndex<0) and ((Position<0) or (LastIterations[Position]>0)) then
        begin
          if Position<0 then
          begin
            First:=Boundaries[Capture.FirstAtom];
            AfterLast:=Boundaries[Capture.AfterLastAtom];
            if FoldedRun and (Number=1) then
            begin
              Position:=Choices[0][Found];
              First:=Offsets[Position-LastRunWidth(Position-Found)];
            end;
          end
          else
          begin
            if Atoms[Position].Kind in ['J','E'] then
            begin
              if Capture.BranchNumber<>0 then
              begin
                VariantIndex:=SelectedBranches[Position][LastIterations[Position]]-1;
                if VariantIndex<0 then Exit('');
                if Capture.ChoiceStarts<>nil then
                begin
                  Capture.BranchNumber:=VariantIndex+1;
                  if BranchNumbers[Position]<>nil then
                    Capture.BranchNumber:=BranchNumbers[Position][VariantIndex];
                  Capture.BranchStart:=Capture.ChoiceStarts[Capture.BranchNumber-1]-1;
                  if Capture.BranchStart<0 then Exit('');
                  Capture.BranchEnd:=Capture.ChoiceEnds[Capture.BranchNumber-1];
                end;
                if Atoms[Position].Kind='E' then
                begin
                  if VariantIndex+1<>Capture.BranchNumber then Exit('');
                  AfterLast:=LastIterations[Position];
                  First:=AfterLast;
                  for OptionIndex:=0 to Capture.BranchEnd-1 do
                  begin
                    AfterLast:=SuffixSteps[Atoms[Position].Alternatives[VariantIndex][OptionIndex]][AfterLast];
                    if OptionIndex<Capture.BranchStart then First:=AfterLast;
                  end;
                  First:=Offsets[First];
                  AfterLast:=Offsets[AfterLast];
                  Break;
                end;
                if BranchNumbers[Position]<>nil then
                begin
                  if BranchNumbers[Position][VariantIndex]<>Capture.BranchNumber then Exit('');
                  if BranchOffsets[Position][VariantIndex]<>nil then
                  begin
                    First:=Offsets[LastIterations[Position]+BranchOffsets[Position][VariantIndex][Capture.BranchStart]];
                    AfterLast:=Offsets[LastIterations[Position]+BranchOffsets[Position][VariantIndex][Capture.BranchEnd]];
                    Break;
                  end;
                end
                else if VariantIndex+1<>Capture.BranchNumber then Exit('');
                if (Position=0) and (RunBoundaries<>nil) then
                begin
                  First:=Offsets[RunBoundaries[LastIterations[Position]][Capture.BranchStart]];
                  AfterLast:=Offsets[RunBoundaries[LastIterations[Position]][Capture.BranchEnd]];
                  Break;
                end;
                if Length(Atoms[Position].Alternatives[Capture.BranchNumber-1])=1 then
                begin
                  if Capture.BranchStart=Capture.BranchEnd then Exit('');
                  First:=Offsets[LastIterations[Position]];
                  AfterLast:=Boundaries[Position+1];
                  Break;
                end;
                First:=Offsets[BranchOffset(Atoms[Position].Alternatives[Capture.BranchNumber-1],LastIterations[Position],Capture.BranchStart)];
                AfterLast:=Offsets[BranchOffset(Atoms[Position].Alternatives[Capture.BranchNumber-1],LastIterations[Position],Capture.BranchEnd)];
                Break;
              end;
              AfterLast:=Boundaries[Position+1];
              First:=Offsets[LastIterations[Position]];
              Break;
            end;
            First:=Offsets[LastIterations[Position]+Capture.FirstAtom-Position];
            AfterLast:=Offsets[LastIterations[Position]+Capture.AfterLastAtom-Position];
          end;
          if not Capture.SkipEmptyIteration or (First<>AfterLast) then Break;
        end;
        if Capture.ResetInIteration and
           ((Capture.IterationOption<0) or (TakenOptions[Max(0,Capture.IterationOption)]<>0)) and
           (Boundaries[Capture.IterationStart]<>Boundaries[Capture.IterationEnd]) then Exit('');
        if Capture.RequiredNullableIteration then Exit('');
        if Capture.Earlier<0 then Break;
        Capture:=EarlierCaptures[Capture.Earlier];
      end;
      Result:=Copy(Value,First,AfterLast-First);
      end;
    begin
      Result:=''; J:=1;
      while (J<=Length(Replacement)) and (Length(Result)<=OutputLimit) do
      begin
        if (Replacement[J]='$') and (J<Length(Replacement)) then
          case Replacement[J+1] of
            '$': begin Result:=Result+'$'; Inc(J,2); Continue; end;
            '&': begin Result:=Result+Copy(Value,StartAt,EndAt-StartAt); Inc(J,2); Continue; end;
            #96: begin Result:=Result+Copy(Value,1,StartAt-1); Inc(J,2); Continue; end;
            #39: begin Result:=Result+Copy(Value,EndAt,MaxInt); Inc(J,2); Continue; end;
            '<':
              if Length(CaptureNames)>0 then
              begin
                Closing:=PosEx('>',Replacement,J+2);
                if Closing>0 then
                begin
                  Name:=Copy(Replacement,J+2,Closing-J-2);
                  if Name<>'' then
                    for Number:=0 to High(CaptureNames) do
                      if CaptureNames[Number]=Name then
                      begin
                        Result:=Result+CaptureText(Number+1);
                        Break;
                      end;
                  J:=Closing+1;
                  Continue;
                end;
              end;
            '0'..'9':
              begin
                Number:=Ord(Replacement[J+1])-Ord('0');
                Digits:=1;
                if (J+2<=Length(Replacement)) and (Replacement[J+2] in ['0'..'9']) then
                begin
                  TwoDigits:=Number*10+Ord(Replacement[J+2])-Ord('0');
                  if (TwoDigits>0) and (TwoDigits<=Length(Captures)) then
                  begin
                    Number:=TwoDigits;
                    Digits:=2;
                  end;
                end;
                if (Number>0) and (Number<=Length(Captures)) then
                begin
                  Result:=Result+CaptureText(Number);
                  Inc(J,Digits+1);
                  Continue;
                end;
              end;
          end;
        Result:=Result+Replacement[J];
        Inc(J);
      end;
    end;

  begin
    Result:=False;
    UnicodeProperties:=False;
    AnyCRLF:=False;
    NewlineScalar:=10;
    At:=1;
    repeat
      if (Copy(Pattern,At,5)='(*LF)') or (Copy(Pattern,At,5)='(*CR)') then
      begin
        if Pattern[At+2]='C' then NewlineScalar:=13 else NewlineScalar:=10;
        Inc(At,5);
      end
      else if Copy(Pattern,At,7)='(*CRLF)' then
      begin
        NewlineScalar:=-1;
        Inc(At,7);
      end
      else if Copy(Pattern,At,10)='(*ANYCRLF)' then
      begin
        NewlineScalar:=-2;
        Inc(At,10);
      end
      else if Copy(Pattern,At,6)='(*ANY)' then
      begin
        NewlineScalar:=-3;
        Inc(At,6);
      end
      else if Copy(Pattern,At,6)='(*NUL)' then
      begin
        NewlineScalar:=0;
        Inc(At,6);
      end
      else if Copy(Pattern,At,18)='(*NO_AUTO_POSSESS)' then Inc(At,18)
      else if Copy(Pattern,At,15)='(*NO_START_OPT)' then Inc(At,15)
      else if Copy(Pattern,At,9)='(*NO_JIT)' then Inc(At,9)
      else if Copy(Pattern,At,6)='(*UTF)' then Inc(At,6)
      else if Copy(Pattern,At,6)='(*UCP)' then
      begin
        UnicodeProperties:=True;
        Inc(At,6);
      end
      else if Copy(Pattern,At,14)='(*BSR_ANYCRLF)' then
      begin
        AnyCRLF:=True;
        Inc(At,14);
      end
      else if Copy(Pattern,At,14)='(*BSR_UNICODE)' then
      begin
        AnyCRLF:=False;
        Inc(At,14);
      end
      else Break;
    until False;
    SetLength(Offsets,Length(Value)+2);
    SetLength(Scalars,Length(Value)+2);
    LastPosition:=1;
    ByteAt:=1;
    LiteralWork:=MaxExpandedCells;
    MaxAtoms:=DefaultMaxAtoms;
    while ByteAt<=Length(Value) do
    begin
      Offsets[LastPosition]:=ByteAt;
      Scalars[LastPosition]:=ReadScalar(Value,ByteAt,Length(Value));
      if Scalars[LastPosition]<0 then Exit;
      Inc(LastPosition);
    end;
    Offsets[LastPosition]:=ByteAt;
    SpecialCount:=Ord(At>1);
    SearchAnchor:=Copy(Pattern,At,2)=#92+'G';
    if SearchAnchor then
    begin
      Inc(At,2);
      Inc(SpecialCount);
    end;
    AbsoluteStart:=Copy(Pattern,At,2)=#92+'A';
    BlockSize:=0;
    FoldedRun:=False;
    BareRun:=False;
    StartAnchor:=AbsoluteStart or (Copy(Pattern,At,1)='^');
    Inc(At,Ord(StartAnchor)+Ord(AbsoluteStart));
    EndAnchor:=False;
    AbsoluteEnd:=False;
    MultilineMode:=(Options and Multiline)<>0;
    CaselessMode:=(Options and Caseless)<>0;
    Depth:=0;
    QuoteEnd:=0;
    while At<=Length(Pattern) do
    begin
      if (QuoteEnd=0) and (Copy(Pattern,At,2)=#92+'Q') then
      begin
        Inc(At,2);
        QuoteEnd:=PosEx(#92+'E',Pattern,At);
        if QuoteEnd=0 then QuoteEnd:=Length(Pattern)+1;
        if At=QuoteEnd then
        begin
          Inc(At,2);
          QuoteEnd:=0;
        end;
        Continue;
      end;
      AbsoluteEnd:=(QuoteEnd=0) and (Copy(Pattern,At,MaxInt)=#92+'z');
      EndAnchor:=AbsoluteEnd or ((QuoteEnd=0) and (At=Length(Pattern)) and (Pattern[At]='$'));
      if EndAnchor then Break;
      if (QuoteEnd=0) and (Pattern[At]='(') then
      begin
        SetLength(OpenGroups,Depth+1);
        SetLength(GroupStarts,Depth+1);
        SetLength(GroupCaptures,Depth+1);
        GroupStarts[Depth]:=Length(Atoms);
        GroupCaptures[Depth]:=Length(Captures);
        OpenGroups[Depth]:=-1;
        if Copy(Pattern,At,3)='(?:' then Inc(At,3)
        else
        begin
          CaptureIndex:=Length(Captures);
          if (CaptureIndex>=99) or not ReadCaptureName then Exit;
          SetLength(Captures,CaptureIndex+1);
          Captures[CaptureIndex].FirstAtom:=Length(Atoms);
          Captures[CaptureIndex].RepeatedAt:=-1;
          Captures[CaptureIndex].Earlier:=-1;
          OpenGroups[Depth]:=CaptureIndex;
        end;
        Inc(Depth);
        ReadLiteralRunAlternatives;
        Continue;
      end;
      if (QuoteEnd=0) and (Pattern[At]=')') then
      begin
        if Depth=0 then Exit;
        Dec(Depth);
        CaptureIndex:=OpenGroups[Depth];
        if CaptureIndex>=0 then Captures[CaptureIndex].AfterLastAtom:=Length(Atoms);
        Inc(At);
        SkipEmptyQuotes;
        if (At<=Length(Pattern)) and (Pattern[At] in ['?','*','+','{']) then
        begin
          GroupStart:=GroupStarts[Depth];
          GroupWidth:=Length(Atoms)-GroupStart;
          FixedWidth:=GroupWidth>0;
          GroupSearchAnchor:=False;
          for MemberIndex:=GroupStart to High(Atoms) do
            if Atoms[MemberIndex].Kind='G' then GroupSearchAnchor:=True;
          for MemberIndex:=GroupStart to High(Atoms) do
            if Atoms[MemberIndex].Quantified or Atoms[MemberIndex].Assertion or
               (Atoms[MemberIndex].Kind='R') then
              FixedWidth:=False;
          if GroupWidth>0 then Atom:=Atoms[GroupStart];
          Atom.Quantified:=False;
          Atom.Assertion:=False;
          Atom.Minimum:=1;
          Atom.Maximum:=1;
          // Fixed groups use the run table directly. The subject bounds
          // their iteration count, so large limits require no expansion.
          if FixedWidth and (Depth=0) then
          begin
            if not ReadQuantifier(99999) then Exit;
          end
          else if not MultilineMode and (Depth=0) and (GroupStart=0) and
             (GroupWidth>1) and (CaptureIndex=0) and (Pattern[At]='{') and ReadableBlock then
          begin
            if not ReadQuantifier(99999) then Exit;
            if (Atom.Maximum>1000) and (Atom.Maximum<MaxInt) then
            begin
              BlockSize:=GroupWidth;
              BlockRepeat:=Atom;
              Continue;
            end;
          end
          else if not MultilineMode and (Depth=0) and
             (GroupStart=0) and (GroupWidth=1) and (CaptureIndex=0) and
             (Length(Captures)=1) and (Atoms[0].Kind in ['L','[','.','d','D','s','S','w','W']) and
             (Atoms[0].Minimum>0) and (Atoms[0].Maximum>Atoms[0].Minimum) and
             (Atoms[0].Maximum<MaxInt) and (Atoms[0].OptionalWidth=0) then
          begin
            if not ReadQuantifier(99999) then Exit;
            FoldedRun:=FoldRepeatedRun;
            if FoldedRun then Continue;
            if (Atom.Maximum>10000) and (Atom.Maximum<MaxInt) then Exit;
          end
          else if (Depth=0) and (CaptureIndex<0) and (GroupStart=0) and
             (GroupWidth=2) and Atoms[GroupStart].Lazy and
             (Atoms[GroupStart].OptionalWidth=1) and (Atoms[GroupStart+1].Kind='E') and
             RunSequences(Atoms[GroupStart+1].Alternatives) then
          begin
            if not ReadQuantifier(99999) then Exit;
            if (Atom.Maximum>10000) and (Atom.Maximum<MaxInt) then
            begin
              if not Atom.Lazy then Exit;
              // Required empty slots skip first. Keep the spare slots
              // while limiting consuming iterations to the input bound.
              Atom.Minimum:=Max(0,10000-(Atom.Maximum-Atom.Minimum));
              Atom.Maximum:=10000;
            end
            else if Atom.Minimum>10000 then Exit;
          end
          else if not ReadQuantifier then Exit;
          // Lazy optional fixed blocks skip empty slots first. Match the
          // consuming blocks directly and retain only their last captures.
          if (Depth=0) and (CaptureIndex<0) and Atom.Lazy and (GroupWidth>0) and
             (Atoms[GroupStart].GroupWidth=GroupWidth) and
             (Atoms[GroupStart].OptionalWidth=0) and Atoms[GroupStart].Lazy and
             (Atoms[GroupStart].Minimum=0) and (Atoms[GroupStart].Maximum=1) and
             not Atoms[GroupStart].Assertion and not (Atoms[GroupStart].Kind in ['R','E']) then
          begin
            // A capture around the option itself may include empty text.
            // Only reuse offsets already relative to the consumed block.
            MemberIndex:=GroupCaptures[Depth];
            while (MemberIndex<Length(Captures)) and
                  (Captures[MemberIndex].RepeatedAt=GroupStart) do Inc(MemberIndex);
            if MemberIndex=Length(Captures) then
            begin
              Atoms[GroupStart].Maximum:=Atom.Maximum;
              Continue;
            end;
          end;
          if ExpandExactCounts and (Depth>0) and
             (Atom.Minimum=Atom.Maximum) and (Atom.Minimum>1) and
             (Int64(GroupWidth)*Atom.Minimum<=Max(MaxAtoms,Min(MaxExpandedAtoms,MaxExpandedCells div LastPosition))-GroupStart) then
            FixedWidth:=False;
          if not FixedWidth then
          begin
            // Exact counts can remove the group or expand it into copies.
            // Captures retain their original numbers in either case.
            if Atom.Maximum=0 then
            begin
              SetLength(Atoms,GroupStart);
              for CaptureIndex:=GroupCaptures[Depth] to High(Captures) do
                Captures[CaptureIndex].Skipped:=True;
              Continue;
            end;
            // Every iteration of an empty body has the same position and
            // contributes only empty capture text.
            if GroupWidth=0 then Continue;
            RepeatMin:=Atom.Minimum;
            RepeatMax:=Atom.Maximum;
            if (RepeatMin=1) and (RepeatMax=1) then Continue;
            // Exact counts inherit the inner atom's matching order.
            // For a greedy range, the first two width intervals must
            // touch or overlap. Later intervals only widen. A lazy
            // range can add one character at a time when both
            // quantifiers are lazy and the inner minimum is zero or one.
            if (GroupWidth=1) and (Length(Captures)=GroupCaptures[Depth]) and
               not Atoms[GroupStart].Assertion and
               (Atoms[GroupStart].OptionalWidth=0) and (not (Atoms[GroupStart].Kind in ['R','E'])) and
               ((RepeatMin=RepeatMax) or
                (Atom.Lazy and Atoms[GroupStart].Lazy and (Atoms[GroupStart].Minimum<=1)) or
                (Atom.Lazy and (RepeatMin=1) and not Atoms[GroupStart].Lazy and
                 (Atoms[GroupStart].Maximum=MaxInt)) or
                (not Atom.Lazy and not Atoms[GroupStart].Lazy and
                 (Int64(RepeatMin)*(Atoms[GroupStart].Maximum-Atoms[GroupStart].Minimum)+1>=
                  Atoms[GroupStart].Minimum))) and
               (Atoms[GroupStart].Minimum<=MaxInt div Max(1,RepeatMin)) then
            begin
              Atoms[GroupStart].Minimum:=Atoms[GroupStart].Minimum*RepeatMin;
              if Atoms[GroupStart].Maximum>MaxInt div RepeatMax then
                Atoms[GroupStart].Maximum:=MaxInt
              else
                Atoms[GroupStart].Maximum:=Atoms[GroupStart].Maximum*RepeatMax;
              Continue;
            end;
            // A single greedy iteration can supply the entire capture.
            // A lazy outer quantifier tries that required iteration first.
            if (RepeatMin<=1) and ((RepeatMax>1) or Atom.Lazy) and
               (GroupWidth=1) and (Length(Captures)=GroupCaptures[Depth]+Ord(CaptureIndex>=0)) and
               (Atoms[GroupStart].Minimum=1) and (Atoms[GroupStart].Maximum=MaxInt) and
               not Atoms[GroupStart].Lazy and not Atoms[GroupStart].Assertion and
               (Atoms[GroupStart].OptionalWidth=0) and (not (Atoms[GroupStart].Kind in ['R','E'])) then
            begin
              // Keep a skippable capture distinct from an empty match so
              // enclosing repeats can retain its last participating value.
              if (RepeatMin=0) and (Atom.Lazy or (CaptureIndex>=0)) then
                RepeatMax:=1
              else
              begin
                Atoms[GroupStart].Minimum:=RepeatMin;
                Continue;
              end;
            end;
            // A body made of assertions and zero-count atoms cannot
            // advance. Every iteration tests the same subject position.
            BodyIndex:=GroupStart;
            while BodyIndex<Length(Atoms) do
            begin
              // Visit optional bodies too. The wrapper itself consumes nothing.
              if (Atoms[BodyIndex].OptionalWidth=0) and
                 not Atoms[BodyIndex].Assertion and (Atoms[BodyIndex].Maximum<>0) then Break;
              Inc(BodyIndex,Atoms[BodyIndex].GroupWidth);
            end;
            if BodyIndex=Length(Atoms) then
            begin
              if RepeatMin>0 then Continue;
              RepeatMax:=0;
            end;
            if (RepeatMin=0) and (RepeatMax=1) then
            begin
              if GroupSearchAnchor then Exit;
              if Length(Atoms)>=MaxAtoms then Exit;
              SetLength(Atoms,Length(Atoms)+1);
              for MemberIndex:=High(Atoms) downto GroupStart+1 do
                Atoms[MemberIndex]:=Atoms[MemberIndex-1];
              Atom.OptionalWidth:=GroupWidth;
              Atom.GroupWidth:=1;
              Atom.FirstCapture:=GroupCaptures[Depth];
              Atom.AfterLastCapture:=Length(Captures);
              Atoms[GroupStart]:=Atom;
              for CaptureIndex:=GroupCaptures[Depth] to High(Captures) do
              begin
                CopyOffset:=Captures[CaptureIndex].Earlier;
                while CopyOffset>=0 do
                begin
                  Inc(EarlierCaptures[CopyOffset].FirstAtom);
                  Inc(EarlierCaptures[CopyOffset].AfterLastAtom);
                  if EarlierCaptures[CopyOffset].RepeatedAt>=0 then
                    Inc(EarlierCaptures[CopyOffset].RepeatedAt);
                  CopyOffset:=EarlierCaptures[CopyOffset].Earlier;
                end;
                Inc(Captures[CaptureIndex].FirstAtom);
                Inc(Captures[CaptureIndex].AfterLastAtom);
                if Captures[CaptureIndex].RepeatedAt>=0 then
                  Inc(Captures[CaptureIndex].RepeatedAt);
              end;
              Continue;
            end;
            OptionalSequence:=False;
            OptionalMinWidth:=0;
            if not GroupSearchAnchor and
               (GroupWidth>1) and (Atoms[GroupStart].OptionalWidth=GroupWidth-1) and
               ((RepeatMax<MaxInt) or not Atoms[GroupStart].Lazy or (Atom.Lazy and (CaptureIndex<0))) then
            begin
              // The optional wrapper covers the entire iteration. Use
              // the minimum width of its required consuming atoms.
              BodyIndex:=GroupStart+1;
              while BodyIndex<Length(Atoms) do
              begin
                if Atoms[BodyIndex].OptionalWidth>0 then
                  Inc(BodyIndex,1+Atoms[BodyIndex].OptionalWidth)
                else
                begin
                  if not Atoms[BodyIndex].Assertion then
                    Inc(OptionalMinWidth,AtomMinimumWidth(Atoms[BodyIndex]));
                  Inc(BodyIndex,Atoms[BodyIndex].GroupWidth);
                end;
              end;
            end;
            // The range table skips zero-width candidates. One scalar
            // is therefore a lower bound for each consuming iteration.
            if (OptionalMinWidth=0) and (Depth=0) and (CaptureIndex<0) and
               Atom.Lazy and (GroupWidth=2) and Atoms[GroupStart].Lazy and
               (Atoms[GroupStart].OptionalWidth=1) and
               (Atoms[GroupStart+1].Kind='E') and
               (Length(Captures)>GroupCaptures[Depth]) and
               ((Length(Captures)=GroupCaptures[Depth]+1) or
                (Captures[GroupCaptures[Depth]].BranchNumber<>0)) and
               (ScalarRanges(Atoms[GroupStart+1].Alternatives) or
                ((GroupStart=0) and RunSequences(Atoms[GroupStart+1].Alternatives))) then OptionalMinWidth:=1;
            if (RepeatMax>0) and ((RepeatMin<>RepeatMax) or GroupSearchAnchor) then
            begin
              // Look for a required consuming atom. Other bodies need
              // the nullable-repeat check below before expansion.
              BodyIndex:=GroupStart;
              while BodyIndex<Length(Atoms) do
              begin
                if Atoms[BodyIndex].OptionalWidth>0 then
                  Inc(BodyIndex,1+Atoms[BodyIndex].OptionalWidth)
                else if not Atoms[BodyIndex].Assertion and (Atoms[BodyIndex].Minimum>0) then Break
                else Inc(BodyIndex,Atoms[BodyIndex].GroupWidth);
              end;
              // A single greedy matcher tries consuming widths before
              // empty. It may span several atoms for a fixed-width group.
              if (BodyIndex=Length(Atoms)) and (GroupSearchAnchor or
                 (GroupWidth<>Atoms[GroupStart].GroupWidth) or Atoms[GroupStart].Lazy or Atoms[GroupStart].Assertion or
                 (Atoms[GroupStart].Kind='R') or (Atoms[GroupStart].OptionalWidth<>0)) and
                 (OptionalMinWidth=0) and
                 not (Atom.Lazy and not GroupSearchAnchor) then Exit;
              // A consuming iteration cannot return to the search start.
              if GroupSearchAnchor then
              begin
                if RepeatMin=0 then Exit;
                if RepeatMin=1 then Continue;
                RepeatMax:=0;
              end;
            end;
            // Bound expansion by the number of consuming iterations
            // possible on this subject, measured in Unicode scalars.
            MinWidth:=0;
            BodyIndex:=GroupStart;
            while BodyIndex<Length(Atoms) do
            begin
              if Atoms[BodyIndex].OptionalWidth>0 then
                Inc(BodyIndex,1+Atoms[BodyIndex].OptionalWidth)
              else
              begin
                if not Atoms[BodyIndex].Assertion then
                  Inc(MinWidth,AtomMinimumWidth(Atoms[BodyIndex]));
                Inc(BodyIndex,Atoms[BodyIndex].GroupWidth);
              end;
            end;
            if MinWidth>0 then
              RepeatMax:=Min(RepeatMax,(LastPosition-1) div MinWidth)
            else if OptionalMinWidth>0 then
            begin
              // For a leading group we can select leftmost matches
              // directly after computing the minimum slot counts.
              if (Depth=0) and (CaptureIndex<0) and Atom.Lazy and
                 (GroupWidth=2) and Atoms[GroupStart].Lazy and
                 (Atoms[GroupStart+1].Kind='E') and
                 (Length(Captures)>GroupCaptures[Depth]) and
                 ((Length(Captures)=GroupCaptures[Depth]+1) or
                  (Captures[GroupCaptures[Depth]].BranchNumber<>0)) and
                 (Captures[High(Captures)].FirstAtom=GroupStart+1) and
                 (Captures[High(Captures)].AfterLastAtom=GroupStart+2) and
                 ((FixedBranchWidth(Atoms[GroupStart+1].Alternatives)=OptionalMinWidth) or
                  DistinctBranches(Atoms[GroupStart+1].Alternatives) or
                  ((GroupStart=0) and RunSequences(Atoms[GroupStart+1].Alternatives)) or
                  (((RepeatMax>=(LastPosition-1) div OptionalMinWidth) or
                    (GroupStart=0)) and
                   (FixedAlternatives(Atoms[GroupStart+1].Alternatives) or
                    ScalarRanges(Atoms[GroupStart+1].Alternatives)))) then
              begin
                Atom:=Atoms[GroupStart+1];
                Atom.Kind:='J';
                Atom.RequiredSlots:=RepeatMin;
                Atom.Minimum:=OptionalMinWidth;
                Atom.Maximum:=RepeatMax;
                Atoms[GroupStart]:=Atom;
                SetLength(Atoms,GroupStart+1);
                for MemberIndex:=GroupCaptures[Depth] to High(Captures) do
                begin
                  Dec(Captures[MemberIndex].FirstAtom);
                  Dec(Captures[MemberIndex].AfterLastAtom);
                  Captures[MemberIndex].RepeatedAt:=GroupStart;
                end;
                Continue;
              end;
              // A consuming iteration starts at a distinct position.
              // Count viable starts for a single literal-alternative atom
              // when the width bound would create a large expansion.
              MatchingStarts:=(LastPosition-1) div OptionalMinWidth;
              if (GroupWidth=2) and (Atoms[GroupStart+1].Kind='E') and
                 (Min(RepeatMax,MatchingStarts)>DefaultMaxAtoms div GroupWidth) then
              begin
                SetLength(LiteralSuffix,LastPosition+1);
                for Index:=1 to LastPosition do LiteralSuffix[Index]:=Index;
                if not MatchLiteralBranches(Atoms[GroupStart+1].Alternatives,LiteralSuffix,LiteralMatches) then Exit;
                MatchingStarts:=0;
                for Index:=1 to LastPosition-1 do
                  if LiteralMatches[Index]<>0 then Inc(MatchingStarts);
              end;
              // Keep an empty slot before or after the consuming matches,
              // according to the optional wrapper's own preference.
              if Atom.Lazy and (CaptureIndex<0) and
                 (MatchingStarts<RepeatMin) then
                RepeatMin:=Min(RepeatMin,MatchingStarts+1);
              RepeatMax:=Min(RepeatMax,Max(RepeatMin,MatchingStarts+Ord(CaptureIndex>=0)));
            end
            else if Atom.Lazy and not GroupSearchAnchor then
            begin
              // A nullable sequence may consume through any of its optional
              // terms. A positive lower bound avoids expanding once per scalar
              // when each consuming term is itself a long fixed-width group.
              OptionalMinWidth:=MinimumPositiveWidth(GroupStart,Length(Atoms));
              // Keep one empty slot beyond the consuming bound. Retain
              // each term's order and laziness for the final captures.
              OptionalSequence:=(OpenGroups[Depth]<0) and (GroupWidth>1);
              BodyIndex:=GroupStart;
              while OptionalSequence and (BodyIndex<Length(Atoms)) do
              begin
                if Atoms[BodyIndex].OptionalWidth=0 then
                begin
                  // Assertions stay in the pattern but do not consume a scalar.
                  OptionalSequence:=Atoms[BodyIndex].Assertion or
                    ((Atoms[BodyIndex].Minimum=0) and (Atoms[BodyIndex].Maximum=1));
                  Inc(BodyIndex,Atoms[BodyIndex].GroupWidth);
                  Continue;
                end;
                // MinimumPositiveWidth already visits nested options.
                // The first atom inside a wrapper can itself be optional.
                Inc(BodyIndex,1+Atoms[BodyIndex].OptionalWidth);
              end;
              MatchingStarts:=(LastPosition-1) div OptionalMinWidth;
              if OptionalSequence then
              begin
                if MatchingStarts>16 then
                  MatchingStarts:=ScalarBudget(GroupStart,Length(Atoms)) div OptionalMinWidth;
                RepeatMin:=Min(RepeatMin,MatchingStarts+1);
              end;
              RepeatMax:=Min(RepeatMax,MatchingStarts+RepeatMin);
              OptionalMinWidth:=0;
            end
            else if RepeatMax=MaxInt then Exit;
            if RepeatMax<RepeatMin then
            begin
              SetLength(Atoms,GroupStart+1);
              Atom.Kind:='!';
              Atom.Assertion:=True;
              Atom.GroupWidth:=1;
              Atom.OptionalWidth:=0;
              Atom.Minimum:=1;
              Atom.Maximum:=1;
              Atoms[GroupStart]:=Atom;
              for CaptureIndex:=GroupCaptures[Depth] to High(Captures) do
                Captures[CaptureIndex].Skipped:=True;
              Continue;
            end;
            if RepeatMax=0 then
            begin
              SetLength(Atoms,GroupStart);
              for CaptureIndex:=GroupCaptures[Depth] to High(Captures) do
                Captures[CaptureIndex].Skipped:=True;
              Continue;
            end;
            ExpansionLimit:=MaxAtoms;
            if (Atom.Maximum<>MaxInt) or (MinWidth>0) or (OptionalMinWidth>0) or Atom.Lazy then
              ExpansionLimit:=Max(MaxAtoms,Min(MaxExpandedAtoms,MaxExpandedCells div LastPosition));
            if RepeatMax>ExpansionLimit then Exit;
            ExtraAtoms:=(RepeatMax-1)*GroupWidth+RepeatMax-RepeatMin;
            if Length(Atoms)+ExtraAtoms>ExpansionLimit then Exit;
            // Each copied iteration duplicates the previous capture chain.
            // Count those records before allocating the expanded atoms.
            CaptureRecords:=0;
            if RepeatMax>1 then
              for CaptureIndex:=GroupCaptures[Depth] to High(Captures) do
              begin
                if Captures[CaptureIndex].Skipped then Continue;
                Inc(CaptureRecords);
                CopyOffset:=Captures[CaptureIndex].Earlier;
                while CopyOffset>=0 do
                begin
                  Inc(CaptureRecords);
                  CopyOffset:=EarlierCaptures[CopyOffset].Earlier;
                end;
              end;
            if Length(EarlierCaptures)+CaptureRecords*(RepeatMax-1)>MaxExpandedCaptureRecords then Exit;
            MaxAtoms:=ExpansionLimit;
            SetLength(Atoms,Length(Atoms)+ExtraAtoms);
            // Work backwards so the source body remains intact until copied.
            BodyStart:=Length(Atoms);
            for Iteration:=RepeatMax downto 1 do
            begin
              Dec(BodyStart,GroupWidth);
              for MemberIndex:=GroupWidth-1 downto 0 do
                Atoms[BodyStart+MemberIndex]:=Atoms[GroupStart+MemberIndex];
              if Iteration>RepeatMin then
              begin
                Dec(BodyStart);
                Atom.OptionalWidth:=Length(Atoms)-BodyStart-1;
                Atom.GroupWidth:=1;
                Atom.FirstCapture:=GroupCaptures[Depth];
                Atom.AfterLastCapture:=Length(Captures);
                Atoms[BodyStart]:=Atom;
              end;
            end;
            for CaptureIndex:=GroupCaptures[Depth] to High(Captures) do
            begin
              Capture:=Captures[CaptureIndex];
              if Capture.Skipped then Continue;
              if RepeatMin=0 then
              begin
                Inc(Capture.FirstAtom);
                Inc(Capture.AfterLastAtom);
                if Capture.RepeatedAt>=0 then Inc(Capture.RepeatedAt);
                CopyOffset:=Capture.Earlier;
                while CopyOffset>=0 do
                begin
                  Inc(EarlierCaptures[CopyOffset].FirstAtom);
                  Inc(EarlierCaptures[CopyOffset].AfterLastAtom);
                  if EarlierCaptures[CopyOffset].RepeatedAt>=0 then Inc(EarlierCaptures[CopyOffset].RepeatedAt);
                  CopyOffset:=EarlierCaptures[CopyOffset].Earlier;
                end;
                Captures[CaptureIndex]:=Capture;
              end;
              // Build each copy from the original capture history.
              for Iteration:=2 to RepeatMax do
              begin
                CopyOffset:=(Iteration-1)*GroupWidth+
                  Max(0,Iteration-RepeatMin)-Ord(RepeatMin=0);
                Capture:=CopyCaptureHistory(Captures[CaptureIndex],Capture,CopyOffset);
                if (OptionalSequence or (Atom.Lazy and (OptionalMinWidth=0) and (Atom.Maximum=MaxInt)) or
                    (OptionalMinWidth>0)) and
                   (Length(Captures)-GroupCaptures[Depth]>1) and (Captures[CaptureIndex].Earlier<0) then
                begin
                  Capture.ResetInIteration:=True;
                  Capture.IterationStart:=GroupStart+CopyOffset+Ord(RepeatMin=0);
                  Capture.IterationEnd:=Capture.IterationStart+GroupWidth;
                  Capture.IterationOption:=-1;
                  if Iteration>RepeatMin then Capture.IterationOption:=Capture.IterationStart-1;
                end;
                // Optional empty iterations of an open repeat do not
                // replace the previous consuming capture.
                Capture.SkipEmptyIteration:=(Atom.Maximum=MaxInt) and
                  (OptionalMinWidth>0) and (Iteration>RepeatMin);
                Capture.RequiredNullableIteration:=(OptionalSequence or (OptionalMinWidth>0)) and (Iteration=RepeatMin) and
                  (CaptureIndex<>OpenGroups[Depth]) and (Captures[CaptureIndex].Earlier<0);
              end;
              Captures[CaptureIndex]:=Capture;
            end;
            Continue;
          end;
          if (Atom.Minimum=1) and (Atom.Maximum=1) then Continue;
          if Atom.Maximum=0 then
          begin
            SetLength(Atoms,GroupStart);
            for CaptureIndex:=GroupCaptures[Depth] to High(Captures) do
              Captures[CaptureIndex].Skipped:=True;
            Continue;
          end;
          Atom.GroupWidth:=GroupWidth;
          Atoms[GroupStart]:=Atom;
          for MemberIndex:=GroupStart+1 to High(Atoms) do
            Atoms[MemberIndex].GroupWidth:=0;
          for CaptureIndex:=GroupCaptures[Depth] to High(Captures) do
            Captures[CaptureIndex].RepeatedAt:=GroupStart;
        end;
        Continue;
      end;
      if (Length(Atoms)>=MaxAtoms) or not ReadAtom then Exit;
      if Atom.Maximum=0 then Continue;
      // Expand exact counts inside groups so outer quantifiers can use the
      // fixed-width matcher. Keep the compact atom if expansion would exceed
      // the atom budget.
      BodyStart:=Length(Atoms);
      ExpansionLimit:=Max(MaxAtoms,Min(MaxExpandedAtoms,MaxExpandedCells div LastPosition));
      if ExpandExactCounts and (Depth>0) and not Atom.Assertion and (not (Atom.Kind in ['R','E'])) and
         (Atom.Minimum=Atom.Maximum) and (Atom.Minimum>1) and
         (BodyStart+Atom.Minimum<=ExpansionLimit) then
      begin
        MaxAtoms:=ExpansionLimit;
        SetLength(Atoms,BodyStart+Atom.Minimum);
        Atom.Minimum:=1;
        Atom.Maximum:=1;
        Atom.Quantified:=False;
        for MemberIndex:=BodyStart to High(Atoms) do Atoms[MemberIndex]:=Atom;
      end
      else
      begin
        SetLength(Atoms,BodyStart+1);
        Atoms[BodyStart]:=Atom;
      end;
    end;
    if (Depth<>0) or (SpecialCount=0) then Exit;
    for Capture in Captures do
      if (Capture.BranchNumber<>0) and (Capture.RepeatedAt<0) then Exit;
    for AtomIndex:=0 to High(Atoms) do
      if Atoms[AtomIndex].Kind='G' then SearchAnchor:=True;

    SetLength(Ends,LastPosition+1);
    SetLength(FollowingEnds,LastPosition+1);
    SetLength(Nearest,LastPosition+1);
    SetLength(Repeats,LastPosition+1);
    if Length(Captures)>0 then
    begin
      SetLength(Choices,Length(Atoms));
      SetLength(FinalStarts,Length(Atoms));
      SetLength(SelectedBranches,Length(Atoms));
      SetLength(BranchNumbers,Length(Atoms));
      SetLength(BranchOffsets,Length(Atoms));
      SetLength(Boundaries,Length(Atoms)+1);
      SetLength(LastIterations,Length(Atoms));
      SetLength(TakenOptions,Length(Atoms));
    end;
    for Index:=1 to LastPosition do
      if not EndAnchor or (Index=LastPosition) or
         (MultilineMode and not AbsoluteEnd and (NewlineWidth(Index)>0)) then
        FollowingEnds[Index]:=Index;

    // Each row records where the remaining sequence ends from each position.
    // Nearest marks the next viable suffix position in the quantifier's order.
    SetLength(OptionalSuffixes,Length(Atoms)+1);
    for AtomIndex:=0 to High(Atoms) do
      if Atoms[AtomIndex].OptionalWidth>0 then
        SetLength(OptionalSuffixes[AtomIndex+1+Atoms[AtomIndex].OptionalWidth],LastPosition+1);
    for SuffixIndex:=Length(Atoms) downto 1 do
    begin
      if Length(OptionalSuffixes[SuffixIndex])>0 then
        Move(FollowingEnds[0],OptionalSuffixes[SuffixIndex][0],Length(FollowingEnds)*SizeOf(SizeInt));
      AtomIndex:=SuffixIndex-1;
      if SuffixIndex=BlockSize then
      begin
        if not MatchBlocks then Exit;
        Break;
      end;
      Atom:=Atoms[AtomIndex];
      GroupWidth:=Atom.GroupWidth;
      if GroupWidth=0 then Continue;
      if Length(Choices)>0 then SetLength(Choices[AtomIndex],LastPosition+1);
      if Atom.OptionalWidth>0 then
      begin
        for Index:=1 to LastPosition do
        begin
          Finish:=OptionalSuffixes[AtomIndex+1+Atom.OptionalWidth][Index];
          if (FollowingEnds[Index]<>0) and ((Finish=0) or not Atom.Lazy) then
          begin
            Ends[Index]:=FollowingEnds[Index];
            if Length(Choices)>0 then Choices[AtomIndex][Index]:=1;
          end
          else Ends[Index]:=Finish;
        end;
        Swap:=FollowingEnds;
        FollowingEnds:=Ends;
        Ends:=Swap;
        Swap:=nil;
        Continue;
      end;
      if Atom.Kind='J' then
      begin
        SetLength(LiteralSuffix,LastPosition+1);
        for Index:=1 to LastPosition do LiteralSuffix[Index]:=Index;
        SetLength(SelectedBranches[AtomIndex],LastPosition+1);
        BranchMatches:=nil;
        RunSearch:=(AtomIndex=0) and RunSequences(Atom.Alternatives);
        if RunSearch then
        begin
          // At most one consuming iteration per input scalar. Leave
          // room for the unreachable sentinel on 32-bit platforms.
          if Atom.Maximum=MaxInt then
          begin
            Atom.Maximum:=LastPosition;
            Atom.RequiredSlots:=0;
          end;
          SetLength(BranchMatches,Length(Atom.Alternatives));
          SetLength(RunWindows,Length(LiteralRuns));
          SetLength(RunCosts,Length(LiteralRuns));
          SetLength(AdvancingCosts,Length(LiteralRuns));
          SetLength(RunEndsByIndex,Length(LiteralRuns));
          SetLength(RunHeads,Length(LiteralRuns));
          SetLength(RunTails,Length(LiteralRuns));
          SetLength(RunBoundaries,LastPosition+1);
          for RunSequence in Atom.Alternatives do
            for RunId in RunSequence do
            begin
              if LiteralWork<LastPosition then Exit;
              Dec(LiteralWork,LastPosition);
              SetLength(RunEndsByIndex[RunId],LastPosition+1);
              SetLength(RunWindows[RunId],LastPosition+1);
              SetLength(RunCosts[RunId],LastPosition+1);
              SetLength(AdvancingCosts[RunId],LastPosition+1);
              RunEndsByIndex[RunId][LastPosition]:=LastPosition;
              with LiteralRuns[RunId] do
              begin
                for Index:=LastPosition-1 downto 1 do
                  if MatchesAtom(Matcher,Index) then
                    RunEndsByIndex[RunId][Index]:=RunEndsByIndex[RunId][Index+1]
                  else RunEndsByIndex[RunId][Index]:=Index;
                if Maximum<LastPosition then
                  for Index:=1 to LastPosition do
                    RunEndsByIndex[RunId][Index]:=Min(RunEndsByIndex[RunId][Index],Index+Maximum);
              end;
            end;
        end
        else if ((Atom.Maximum>=(LastPosition-1) div Atom.Minimum) or
            (AtomIndex=0)) and
           (FixedBranchWidth(Atom.Alternatives)=0) and
           (FixedAlternatives(Atom.Alternatives) or ScalarRanges(Atom.Alternatives)) then
        begin
          if not BuildBranchMatches then Exit;
        end
        else if not MatchLiteralBranches(Atom.Alternatives,LiteralSuffix,LiteralMatches,SelectedBranches[AtomIndex]) then Exit;
        // Remember the number of blocks and the final capture start.
        // Width alone cannot recover either for mixed-length branches.
        SetLength(FinalStarts[AtomIndex],LastPosition+1);
        if (BranchMatches<>nil) and (Atom.Maximum<MaxInt) and
           (AtomIndex=0) then
        begin
          // Required lazy slots skip first. The remaining consuming
          // slots must suffice for at least one path to the suffix.
          for Index:=LastPosition downto 1 do
          begin
            Repeats[Index]:=0;
            if FollowingEnds[Index]=0 then Repeats[Index]:=Int64(Atom.Maximum)+1
            else if not RunSearch then Continue;
            for BranchIndex:=0 to High(BranchMatches) do
            begin
              if not RunSearch then
              begin
                Finish:=BranchMatches[BranchIndex][Index];
                if Finish<>0 then Repeats[Index]:=Min(Repeats[Index],1+Repeats[Finish]);
                Continue;
              end;
              // Work backwards through the branch. Each window keeps
              // the cheapest reachable continuation at its head.
              RunSequence:=Atom.Alternatives[BranchIndex];
              NextCosts:=Repeats;
              for TermIndex:=High(RunSequence) downto 0 do
              begin
                RunId:=RunSequence[TermIndex];
                Finish:=RunEndsByIndex[RunId][Index];
                LowFinish:=Index+Max(1,LiteralRuns[RunId].Minimum);
                while (RunHeads[RunId]<RunTails[RunId]) and
                      (RunWindows[RunId][RunHeads[RunId]]>Finish) do Inc(RunHeads[RunId]);
                RunCosts[RunId][Index]:=Atom.Maximum+1;
                if LowFinish<=Finish then
                begin
                  while (RunHeads[RunId]<RunTails[RunId]) and
                        (NextCosts[RunWindows[RunId][RunTails[RunId]-1]]>=NextCosts[LowFinish]) do
                    Dec(RunTails[RunId]);
                  RunWindows[RunId][RunTails[RunId]]:=LowFinish;
                  Inc(RunTails[RunId]);
                  RunCosts[RunId][Index]:=NextCosts[RunWindows[RunId][RunHeads[RunId]]];
                end;
                // Until a term consumes input, the remainder of this
                // branch must advance before another iteration can start.
                if (TermIndex<High(RunSequence)) and (LiteralRuns[RunId].Minimum=0) then
                  RunCosts[RunId][Index]:=Min(RunCosts[RunId][Index],NextCosts[Index]);
                AdvancingCosts[RunId][Index]:=RunCosts[RunId][Index];
                NextCosts:=RunCosts[RunId];
              end;
              Repeats[Index]:=Min(Repeats[Index],1+NextCosts[Index]);
            end;
            // Publish the cost of skipping the optional tail only after
            // every branch has contributed its cost at this position.
            if RunSearch then
              for RunSequence in Atom.Alternatives do
                for TermIndex:=High(RunSequence) downto 0 do
                begin
                  RunId:=RunSequence[TermIndex];
                  if (Length(RunSequence)=1) or (LiteralRuns[RunId].Minimum>0) then Break;
                  RunCosts[RunId][Index]:=Min(RunCosts[RunId][Index],Repeats[Index]);
                end;
          end;
          FillChar(Ends[0],Length(Ends)*SizeOf(SizeInt),0);
          // Only reconstruct disjoint matches. Replaying a long run
          // from every possible start would make global searches quadratic.
          Index:=1;
          while Index<=LastPosition do
          begin
            if (Offsets[Index]<SearchByte) or (Repeats[Index]>Atom.Maximum) or
               (StartAnchor and (Index<>1) and not
                (MultilineMode and not AbsoluteStart and AfterNewline(Index))) then
            begin
              Inc(Index);
              Continue;
            end;
            Slots:=Max(Repeats[Index],Atom.Maximum-Atom.RequiredSlots);
            Finish:=Index;
            while FollowingEnds[Finish]=0 do
            begin
              NextPosition:=0;
              BestSequence:=nil;
              for BranchIndex:=0 to High(BranchMatches) do
              begin
                if not RunSearch then NextPosition:=BranchMatches[BranchIndex][Finish]
                else
                begin
                  RunSequence:=Atom.Alternatives[BranchIndex];
                  if (BestSequence<>nil) and (LiteralRuns[RunSequence[0]].ChoiceSource<>
                     LiteralRuns[BestSequence[0]].ChoiceSource) then Break;
                  if AdvancingCosts[RunSequence[0]][Finish]>=Slots then Continue;
                  SetLength(CandidateSteps,Length(RunSequence)+1);
                  CandidateSteps[0]:=Finish;
                  NextPosition:=Finish;
                  for TermIndex:=0 to High(RunSequence) do
                  begin
                    RunId:=RunSequence[TermIndex];
                    NextCosts:=Repeats;
                    if TermIndex<High(RunSequence) then NextCosts:=RunCosts[RunSequence[TermIndex+1]];
                    LowFinish:=NextPosition+LiteralRuns[RunId].Minimum;
                    if Length(RunSequence)=1 then LowFinish:=Max(NextPosition+1,LowFinish);
                    HighFinish:=RunEndsByIndex[RunId][NextPosition];
                    while LowFinish<=HighFinish do
                    begin
                      Dec(LiteralWork);
                      if LiteralWork<0 then Exit;
                      if LiteralRuns[RunId].Matcher.Lazy then NextPosition:=LowFinish else NextPosition:=HighFinish;
                      if NextPosition=Finish then
                      begin
                        if (TermIndex<High(RunSequence)) and
                           (AdvancingCosts[RunSequence[TermIndex+1]][Finish]<Slots) then Break;
                      end
                      else if NextCosts[NextPosition]<Slots then Break;
                      if LiteralRuns[RunId].Matcher.Lazy then Inc(LowFinish) else Dec(HighFinish);
                    end;
                    if LowFinish>HighFinish then Exit;
                    CandidateSteps[TermIndex+1]:=NextPosition;
                  end;
                end;
                if (NextPosition<>0) and (Repeats[NextPosition]<Slots) then
                begin
                  if not RunSearch then
                  begin
                    SelectedBranches[AtomIndex][Finish]:=BranchIndex+1;
                    Break;
                  end;
                  // A shared prefix chooses its greedy or lazy width
                  // before any later alternatives are considered.
                  PreferCandidate:=BestSequence=nil;
                  for TermIndex:=0 to Min(High(BestSequence),High(RunSequence)) do
                  begin
                    RunId:=RunSequence[TermIndex];
                    if LiteralRuns[RunId].ChoiceSource<>LiteralRuns[BestSequence[TermIndex]].ChoiceSource then Break;
                    if CandidateSteps[TermIndex+1]<>RunBoundaries[Finish][TermIndex+1] then
                    begin
                      PreferCandidate:=(CandidateSteps[TermIndex+1]<RunBoundaries[Finish][TermIndex+1])=LiteralRuns[RunId].Lazy;
                      Break;
                    end;
                  end;
                  if PreferCandidate then
                  begin
                    SelectedBranches[AtomIndex][Finish]:=BranchIndex+1;
                    BestSequence:=RunSequence;
                    RunBoundaries[Finish]:=Copy(CandidateSteps);
                  end;
                  if LiteralRuns[RunSequence[0]].ChoiceSource=0 then Break;
                end;
                NextPosition:=0;
              end;
              if BestSequence<>nil then NextPosition:=RunBoundaries[Finish][Length(BestSequence)];
              if NextPosition=0 then Exit;
              FinalStarts[AtomIndex][Index]:=Finish;
              Finish:=NextPosition;
              Dec(Slots);
            end;
            Choices[AtomIndex][Index]:=Finish;
            Ends[Index]:=FollowingEnds[Finish];
            if not Global then Break;
            if Ends[Index]>Index then Index:=Ends[Index]
            else if NewlineWidth(Index)=2 then Inc(Index,2)
            else Inc(Index);
          end;
        end
        else for Index:=LastPosition downto 1 do
        begin
          Finish:=Index;
          Repeats[Index]:=0;
          if FollowingEnds[Index]=0 then
          begin
            if BranchMatches=nil then Finish:=LiteralMatches[Index]
            else
            begin
              Finish:=0;
              // Each branch advances, so the successor's result is known.
              for BranchIndex:=0 to High(BranchMatches) do
              begin
                Finish:=BranchMatches[BranchIndex][Index];
                if (Finish<>0) and (Choices[AtomIndex][Finish]<>0) then
                begin
                  SelectedBranches[AtomIndex][Index]:=BranchIndex+1;
                  Break;
                end;
                Finish:=0;
              end;
            end;
            if Finish<>0 then
            begin
              Repeats[Index]:=Repeats[Finish]+1;
              if Repeats[Index]=1 then FinalStarts[AtomIndex][Index]:=Index
              else FinalStarts[AtomIndex][Index]:=FinalStarts[AtomIndex][Finish];
              if Repeats[Index]>Atom.Maximum then Finish:=0
              else Finish:=Choices[AtomIndex][Finish];
            end;
          end;
          Choices[AtomIndex][Index]:=Finish;
          Ends[Index]:=FollowingEnds[Finish];
        end;
        Swap:=FollowingEnds;
        FollowingEnds:=Ends;
        Ends:=Swap;
        Swap:=nil;
        Continue;
      end;
      if Atom.Kind='E' then
      begin
        SetLength(LiteralSuffix,LastPosition+1);
        for Index:=1 to LastPosition do
          if FollowingEnds[Index]<>0 then LiteralSuffix[Index]:=Index
          else LiteralSuffix[Index]:=0;
        if FoldedRun then
        begin
          SetLength(SelectedBranches[AtomIndex],LastPosition+1);
          SetLength(SuffixSteps,Length(LiteralRuns));
          if not MatchLiteralBranches(Atom.Alternatives,LiteralSuffix,LiteralMatches,
            SelectedBranches[AtomIndex],True) then Exit;
        end
        else if not MatchLiteralBranches(Atom.Alternatives,LiteralSuffix,LiteralMatches) then Exit;
        for Index:=1 to LastPosition do
        begin
          Finish:=LiteralMatches[Index];
          Ends[Index]:=FollowingEnds[Finish];
          if Length(Choices)>0 then Choices[AtomIndex][Index]:=Finish;
        end;
        Swap:=FollowingEnds;
        FollowingEnds:=Ends;
        Ends:=Swap;
        Swap:=nil;
        Continue;
      end;
      if Atom.Kind='R' then
      begin
        // Every newline has one successor. Work backwards so an unbounded
        // repeat can reuse the best suffix found at that successor.
        Nearest[0]:=0;
        for Index:=LastPosition downto 1 do
        begin
          Repeats[Index]:=0;
          if (Index<LastPosition) and
             ((Scalars[Index]=10) or (Scalars[Index]=13) or
              (not AnyCRLF and MatchesSpecialProperty('v',Scalars[Index]))) then
          begin
            Repeats[Index]:=Index+1;
            if (Scalars[Index]=13) and (Scalars[Index+1]=10) then Inc(Repeats[Index]);
          end;
          if FollowingEnds[Index]<>0 then Nearest[Index]:=Index else Nearest[Index]:=0;
          if (Repeats[Index]<>0) and (Nearest[Repeats[Index]]<>0) and
             ((Nearest[Index]=0) or not Atom.Lazy) then Nearest[Index]:=Nearest[Repeats[Index]];
        end;
        for Index:=1 to LastPosition do
        begin
          Finish:=Index;
          for MemberIndex:=1 to Atom.Minimum do
          begin
            Finish:=Repeats[Finish];
            if Finish=0 then Break;
          end;
          LowFinish:=0;
          if Finish<>0 then
          begin
            if Atom.Maximum=MaxInt then LowFinish:=Nearest[Finish]
            else
              for MemberIndex:=Atom.Minimum to Atom.Maximum do
              begin
                if FollowingEnds[Finish]<>0 then
                begin
                  LowFinish:=Finish;
                  if Atom.Lazy then Break;
                end;
                Finish:=Repeats[Finish];
                if Finish=0 then Break;
              end;
          end;
          Ends[Index]:=FollowingEnds[LowFinish];
          if Length(Choices)>0 then Choices[AtomIndex][Index]:=LowFinish;
        end;
        Swap:=FollowingEnds;
        FollowingEnds:=Ends;
        Ends:=Swap;
        Swap:=nil;
        Continue;
      end;
      if Atom.Assertion then
      begin
        for Index:=1 to LastPosition do
        begin
          Ends[Index]:=0;
          if MatchesAssertion(Atom.Kind,Index) then
            Ends[Index]:=FollowingEnds[Index];
          if Length(Choices)>0 then Choices[AtomIndex][Index]:=Index;
        end;
        Swap:=FollowingEnds;
        FollowingEnds:=Ends;
        Ends:=Swap;
        Swap:=nil;
        Continue;
      end;
      if Atom.Minimum<>Atom.Maximum then
      begin
        Finish:=0;
        if Atom.Lazy then
          for Index:=LastPosition downto 1 do
          begin
            Finish:=Index;
            if FollowingEnds[Index]=0 then
            begin
              Finish:=0;
              if Index+GroupWidth<=LastPosition then Finish:=Nearest[Index+GroupWidth];
            end;
            Nearest[Index]:=Finish;
          end
        else
          for Index:=1 to LastPosition do
          begin
            Finish:=Index;
            if FollowingEnds[Index]=0 then
            begin
              Finish:=0;
              if Index>GroupWidth then Finish:=Nearest[Index-GroupWidth];
            end;
            Nearest[Index]:=Finish;
          end;
      end;
      for Index:=LastPosition downto 1 do
      begin
        Repeats[Index]:=0;
        if Index+GroupWidth<=LastPosition then
        begin
          MemberIndex:=0;
          while (MemberIndex<GroupWidth) and
                MatchesAtom(Atoms[AtomIndex+MemberIndex],Index+MemberIndex) do Inc(MemberIndex);
          if MemberIndex=GroupWidth then Repeats[Index]:=1+Repeats[Index+GroupWidth];
        end;
        Ends[Index]:=0;
        if Atom.Minimum>Repeats[Index] then Continue;
        LowFinish:=Index+Atom.Minimum*GroupWidth;
        if FoldedRun and BareRun and (AtomIndex=0) then
          Finish:=Index+BareRunLength(Min(Repeats[Index],Atom.Maximum))
        else if Atom.Minimum=Atom.Maximum then
          Finish:=LowFinish
        else
        begin
          HighFinish:=Index+Min(Repeats[Index],Atom.Maximum)*GroupWidth;
          if FoldedRun and OverlapRun and (AtomIndex=0) then
          begin
            Finish:=0;
            MemberIndex:=Nearest[LowFinish];
            while (MemberIndex>0) and (MemberIndex<=HighFinish) do
            begin
              if LiteralWork<=0 then Exit;
              Dec(LiteralWork);
              if (LastRunWidth(MemberIndex-Index)>=0) and
                 ((Finish=0) or PreferRunLength(MemberIndex-Index,Finish-Index)) then
                Finish:=MemberIndex;
              if MemberIndex=LastPosition then Break;
              MemberIndex:=Nearest[MemberIndex+1];
            end;
          end
          else if Atom.Lazy then Finish:=Nearest[LowFinish]
          else Finish:=Nearest[HighFinish];
          if (Finish<LowFinish) or (Finish>HighFinish) then Continue;
        end;
        if FoldedRun and (AtomIndex=0) and (LastRunWidth(Finish-Index)<0) then Continue;
        Ends[Index]:=FollowingEnds[Finish];
        // The subject limit keeps every character position within a Word.
        if Length(Choices)>0 then Choices[AtomIndex][Index]:=Finish;
      end;
      Swap:=FollowingEnds;
      FollowingEnds:=Ends;
      Ends:=Swap;
      Swap:=nil;
    end;

    Output:='';
    Cursor:=1;
    SearchAt:=1;
    while (SearchAt<LastPosition) and (Offsets[SearchAt]<SearchByte) do Inc(SearchAt);
    while SearchAt<=LastPosition do
    begin
      Found:=SearchAt;
      Finish:=FollowingEnds[Found];
      if (Finish<>0) and (not StartAnchor or (Found=1) or
         (MultilineMode and not AbsoluteStart and AfterNewline(Found))) then
      begin
        ByteAt:=Offsets[Found];
        MatchEnd:=Offsets[Finish];
        if Length(Captures)>0 then
        begin
          if Length(TakenOptions)>0 then
            begin
              FillChar(TakenOptions[0],Length(TakenOptions)*SizeOf(SizeInt),0);
              FillChar(LastIterations[0],Length(LastIterations)*SizeOf(SizeInt),0);
            end;
          Position:=Found;
          Boundaries[0]:=ByteAt;
          AtomIndex:=0;
          if BlockSize>0 then
          begin
            Position:=BlockLast[Found];
            if AmbiguousBlock and (Position<Nearest[Found]) then
            begin
              FillChar(Repeats[0],Length(Repeats)*SizeOf(SizeInt),0);
              Repeats[Nearest[Found]]:=Nearest[Found];
              if not MatchLiteralBranches(BlockTerms,Repeats,BlockNext,nil,True) then Exit;
            end;
            while AtomIndex<BlockSize do
            begin
              Boundaries[AtomIndex]:=Offsets[Position];
              if Position<Nearest[Found] then
                Position:=SuffixSteps[BlockBase+AtomIndex][Position];
              Inc(AtomIndex);
            end;
            Boundaries[BlockSize]:=Offsets[Position];
          end;
          while AtomIndex<Length(Atoms) do
          begin
            Atom:=Atoms[AtomIndex];
            if Atom.OptionalWidth>0 then
            begin
              Inc(AtomIndex);
              Boundaries[AtomIndex]:=Offsets[Position];
              TakenOptions[AtomIndex-1]:=Choices[AtomIndex-1][Position];
              if TakenOptions[AtomIndex-1]=0 then
              begin
                Inc(AtomIndex,Atom.OptionalWidth);
                Boundaries[AtomIndex]:=Offsets[Position];
              end;
              Continue;
            end;
            GroupWidth:=Atom.GroupWidth;
            StartPosition:=Position;
            Position:=Choices[AtomIndex][Position];
            LastIterations[AtomIndex]:=0;
            if Atom.Kind='J' then LastIterations[AtomIndex]:=FinalStarts[AtomIndex][StartPosition]
            else if Atom.Kind='E' then LastIterations[AtomIndex]:=StartPosition
            else if Position>StartPosition then LastIterations[AtomIndex]:=Position-GroupWidth;
            // Captures inside repeated groups use the last iteration.
            // Captures outside use the boundaries of the entire repetition.
            Inc(AtomIndex,GroupWidth);
            Boundaries[AtomIndex]:=Offsets[Position];
          end;
        end;
        Text:=ReplacementText(ByteAt,MatchEnd);
        if (ByteAt-Cursor)+Length(Text)>OutputLimit-Length(Output) then Exit;
        Output:=Output+Copy(Value,Cursor,ByteAt-Cursor)+Text;
        Cursor:=MatchEnd;
        if not Global then Break;
        SearchAt:=Finish;
        if Finish>Found then Continue;
        if NewlineWidth(Found)=2 then
        begin
          Inc(SearchAt,2);
          Continue;
        end;
      end
      else if SearchAnchor then Break;
      Inc(SearchAt);
    end;
    if Length(Value)-Cursor+1>OutputLimit-Length(Output) then Exit;
    Output:=Output+Copy(Value,Cursor,MaxInt);
    Result:=True;
  end;

  procedure Append(const Text:string);
  begin
    if Length(Text)>OutputLimit-Length(Output) then raise ERangeError.Create('String Template output limit');
    Output:=Output+Text;
  end;

  function ReplaceSingleLetterAlternatives:Boolean;
  var I:SizeInt;
    Simplified:string;
  begin
    Result:=False;
    if (Pos(#92,Pattern)>0) or (Pos('[',Pattern)>0) or (Pos('(?',Pattern)=0) then Exit;
    Simplified:='';
    I:=1;
    while I<=Length(Pattern) do
      if (I+6<=Length(Pattern)) and (Copy(Pattern,I,3)='(?:') and
         (Pattern[I+3] in ['a'..'z','A'..'Z']) and (Pattern[I+4]='|') and
         (Pattern[I+5] in ['a'..'z','A'..'Z']) and (Pattern[I+6]=')') then
      begin
        Simplified:=Simplified+'['+Pattern[I+3]+Pattern[I+5]+']';
        Inc(I,7);
      end
      else
      begin
        Simplified:=Simplified+Pattern[I];
        Inc(I);
      end;
    if Simplified<>Pattern then
      Result:=ReplaceFrom(Value,Simplified,Flags,Replacement,Output,SearchByte);
  end;

begin
  Result:=False; Output:='';
  if (Length(Pattern)>800) or (Length(UTF8Decode(Pattern))>200) or
    (Length(Value)>40000) or (Length(UTF8Decode(Value))>10000) or (Length(Replacement)>ReplacementLimit+InternalMarkerBytes) then Exit;
  Options:=Utf or DollarEndOnly; Global:=False;
  for Flag in Flags do
    case Flag of
      'g': Global:=True;
      'i': Options:=Options or Caseless;
      'm': Options:=Options or Multiline;
      's': Options:=Options or DotAll;
      'u': ;
      else Exit;
    end;
  if OuterNames<>nil then Exit(ReplaceAlternatives(Pattern));
  if ReplaceLiteralPattern(Pattern,NoCaptures) or ReplaceLiteralGroup or ReplaceFixedCaptureSequence or
    ReplaceAtomSequence(False) or ReplaceAtomSequence(True) or ReplaceCapturedLiteralAlternatives(Pattern) or
    ((Copy(Pattern,1,6)='(*UCP)') and ReplaceCapturedLiteralAlternatives(Copy(Pattern,7,MaxInt),True)) or
    ReplaceAlternatives(Pattern) or ReplaceSingleLetterAlternatives then Exit(True);
  Output:='';
  {$IFDEF DARWIN}
  Lib:=LoadLibrary('libpcre2-8.0.dylib');
  if Lib=NilHandle then Lib:=LoadLibrary('/opt/homebrew/opt/pcre2/lib/libpcre2-8.0.dylib');
  if Lib=NilHandle then Lib:=LoadLibrary('/usr/local/opt/pcre2/lib/libpcre2-8.0.dylib');
  {$ELSE}
  {$IFDEF WINDOWS}
  Lib:=LoadLibrary('pcre2-8.dll');
  {$ELSE}
  Lib:=LoadLibrary('libpcre2-8.so.0');
  if Lib=NilHandle then Lib:=LoadLibrary('libpcre2-8.so');
  {$ENDIF}
  {$ENDIF}
  if Lib=NilHandle then Exit;
  try
    Pointer(Compile):=GetProcedureAddress(Lib,'pcre2_compile_8');
    Pointer(CreateData):=GetProcedureAddress(Lib,'pcre2_match_data_create_from_pattern_8');
    Pointer(CreateContext):=GetProcedureAddress(Lib,'pcre2_match_context_create_8');
    Pointer(SetLimit):=GetProcedureAddress(Lib,'pcre2_set_match_limit_8');
    Pointer(SetDepth):=GetProcedureAddress(Lib,'pcre2_set_depth_limit_8');
    Pointer(Match):=GetProcedureAddress(Lib,'pcre2_match_8');
    Pointer(Vector):=GetProcedureAddress(Lib,'pcre2_get_ovector_pointer_8');
    Pointer(PatternInfo):=GetProcedureAddress(Lib,'pcre2_pattern_info_8');
    Pointer(FreeCode):=GetProcedureAddress(Lib,'pcre2_code_free_8');
    Pointer(FreeData):=GetProcedureAddress(Lib,'pcre2_match_data_free_8');
    Pointer(FreeContext):=GetProcedureAddress(Lib,'pcre2_match_context_free_8');
    if not (Assigned(Compile) and Assigned(CreateData) and Assigned(CreateContext) and
      Assigned(SetLimit) and Assigned(SetDepth) and Assigned(Match) and Assigned(Vector) and
      Assigned(PatternInfo) and Assigned(FreeCode) and Assigned(FreeData) and Assigned(FreeContext)) then Exit;
    Code:=Compile(PChar(Pattern),Length(Pattern),Options,Error,ErrorAt,nil);
    if Code=nil then Exit;
    Data:=nil; Context:=nil;
    try
      if (PatternInfo(Code,4,@CaptureCount)<>0) or (CaptureCount>99) then Exit;
      if PatternInfo(Code,InfoNewline,@NewlineConvention)<>0 then Exit;
      if PatternInfo(Code,InfoNameCount,@NameCount)<>0 then Exit;
      if NameCount>0 then
        if (PatternInfo(Code,InfoNameEntrySize,@NameEntrySize)<>0) or
           (PatternInfo(Code,InfoNameTable,@NameTable)<>0) then Exit;
      Data:=CreateData(Code,nil);
      Context:=CreateContext(nil);
      if (Data=nil) or (Context=nil) or (SetLimit(Context,10000)<>0) or (SetDepth(Context,100)<>0) then Exit;
      Last:=0; Start:=SearchByte-1;
      try
        while Start<=SizeUInt(Length(Value)) do
        begin
          Count:=Match(Code,PChar(Value),Length(Value),Start,0,Data,Context);
          if Count=NoMatch then Break;
          if Count<=0 then Exit;
          Offsets:=Vector(Data);
          A:=Offsets^[0]; B:=Offsets^[1];
          Append(Copy(Value,Last+1,A-Last));
          I:=1;
          while I<=Length(Replacement) do
          begin
            if (Replacement[I]='$') and (I<Length(Replacement)) then
            begin
              Next:=Replacement[I+1];
              if Next='$' then begin Append('$'); Inc(I,2); Continue; end;
              if Next='&' then begin Append(Copy(Value,A+1,B-A)); Inc(I,2); Continue; end;
              if Next=#96 then begin Append(Copy(Value,1,A)); Inc(I,2); Continue; end;
              if Next=#39 then begin Append(Copy(Value,B+1,MaxInt)); Inc(I,2); Continue; end;
              if (Next='<') and (NameCount>0) then
              begin
                Closing:=PosEx('>',Replacement,I+2);
                if Closing>0 then
                begin
                  ReplacementName:=Copy(Replacement,I+2,Closing-I-2);
                  NameEntry:=NameTable;
                  for NameIndex:=1 to NameCount do
                  begin
                    if ReplacementName=PChar(NameEntry+2) then
                    begin
                      Group:=NameEntry[0]*256+NameEntry[1];
                      if (Group<Count) and (Offsets^[Group*2]<>High(SizeUInt)) then
                      begin
                        Append(Copy(Value,Offsets^[Group*2]+1,Offsets^[Group*2+1]-Offsets^[Group*2]));
                        Break;
                      end;
                    end;
                    Inc(NameEntry,NameEntrySize);
                  end;
                  I:=Closing+1;
                  Continue;
                end;
              end;
              if Next in ['0'..'9'] then
              begin
                Group:=Ord(Next)-Ord('0'); Width:=1;
                if (I+2<=Length(Replacement)) and (Replacement[I+2] in ['0'..'9']) then
                begin
                  Two:=Group*10+Ord(Replacement[I+2])-Ord('0');
                  if (Two>0) and (Cardinal(Two)<=CaptureCount) then begin Group:=Two; Width:=2; end;
                end;
                if (Group>0) and (Cardinal(Group)<=CaptureCount) then
                begin
                  if (Group<Count) and (Offsets^[Group*2]<>High(SizeUInt)) then
                    Append(Copy(Value,Offsets^[Group*2]+1,Offsets^[Group*2+1]-Offsets^[Group*2]));
                  Inc(I,Width+1);
                  Continue;
                end;
              end;
            end;
            Append(Replacement[I]);
            Inc(I);
          end;
          Last:=B;
          if not Global then Break;
          Start:=B;
          if A=B then
          begin
            if (NewlineConvention in [NewlineCRLF,NewlineAny,NewlineAnyCRLF]) and
               (Start+1<SizeUInt(Length(Value))) and (Value[Start+1]=#13) and
               (Value[Start+2]=#10) then Inc(Start,2)
            else Inc(Start);
            while (Start<SizeUInt(Length(Value))) and ((Ord(Value[Start+1]) and $C0)=$80) do Inc(Start);
          end;
        end;
        Append(Copy(Value,Last+1,MaxInt));
        Result:=True;
      except on ERangeError do Exit; end;
    finally
      if Data<>nil then FreeData(Data);
      if Context<>nil then FreeContext(Context);
      FreeCode(Code);
    end;
  finally UnloadLibrary(Lib); end;
end;
function TemplateRegexReplace(const Value,Pattern,Flags,Replacement:string;out Output:string):Boolean;
begin
  Result:=ReplaceFrom(Value,Pattern,Flags,Replacement,Output,1);
end;
end.
