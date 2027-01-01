unit wlcrypt;
{$mode objfpc}{$H+}
interface
uses SysUtils,Classes;
function Sha256Hex(const Value:RawByteString):string;
function Sha256StreamHex(Stream:TStream):string;
function TenantTokenHash(const DatabasePath,Token:string):string;
function Hmac256Hex(const Key,Value:RawByteString):string;
function ConstantEqual(const A,B:string):Boolean;
implementation
type TWord=Cardinal;
     TShaDigest=array[0..31] of Byte;
const ShaK:array[0..63] of TWord=
  ($428a2f98,$71374491,$b5c0fbcf,$e9b5dba5,$3956c25b,$59f111f1,$923f82a4,$ab1c5ed5,
   $d807aa98,$12835b01,$243185be,$550c7dc3,$72be5d74,$80deb1fe,$9bdc06a7,$c19bf174,
   $e49b69c1,$efbe4786,$0fc19dc6,$240ca1cc,$2de92c6f,$4a7484aa,$5cb0a9dc,$76f988da,
   $983e5152,$a831c66d,$b00327c8,$bf597fc7,$c6e00bf3,$d5a79147,$06ca6351,$14292967,
   $27b70a85,$2e1b2138,$4d2c6dfc,$53380d13,$650a7354,$766a0abb,$81c2c92e,$92722c85,
   $a2bfe8a1,$a81a664b,$c24b8b70,$c76c51a3,$d192e819,$d6990624,$f40e3585,$106aa070,
   $19a4c116,$1e376c08,$2748774c,$34b0bcb5,$391c0cb3,$4ed8aa4a,$5b9cca4f,$682e6ff3,
   $748f82ee,$78a5636f,$84c87814,$8cc70208,$90befffa,$a4506ceb,$bef9a3f7,$c67178f2);
function Ror(const X:TWord;Count:Byte):TWord; inline;
begin
  Result:=((X shr Count) or (X shl (32-Count)));
end;
function Sha256Bytes(const Value:RawByteString):TShaDigest;
var Padded:array of Byte; PaddedLength,N:SizeInt; BitLength:Int64;
  Blocks,I,J:SizeInt; W:array[0..63] of TWord; A,B,C,D,E,F,G,H,T1,T2:TWord;
  State:array[0..7] of TWord;
begin
  N:=Length(Value);
  PaddedLength:=(N+9+63) div 64*64;
  SetLength(Padded,PaddedLength);
  FillChar(Padded[0],PaddedLength,0);
  if N>0 then Move(Pointer(Value)^,Padded[0],N);
  Padded[N]:=$80;
  BitLength:=Int64(N)*8;
  for I:=0 to 7 do
    Padded[PaddedLength-1-I]:=Byte((BitLength shr (I*8)) and $ff);
  State[0]:=$6a09e667; State[1]:=$bb67ae85; State[2]:=$3c6ef372; State[3]:=$a54ff53a;
  State[4]:=$510e527f; State[5]:=$9b05688c; State[6]:=$1f83d9ab; State[7]:=$5be0cd19;
  Blocks:=PaddedLength div 64;
  for I:=0 to Blocks-1 do
  begin
    J:=I*64;
    for N:=0 to 15 do
      W[N]:=(TWord(Padded[J+N*4]) shl 24) or
            (TWord(Padded[J+N*4+1]) shl 16) or
            (TWord(Padded[J+N*4+2]) shl 8) or
             TWord(Padded[J+N*4+3]);
    for N:=16 to 63 do
      W[N]:=(Ror(W[N-2],17) xor Ror(W[N-2],19) xor (W[N-2] shr 10))+
            W[N-7]+(Ror(W[N-15],7) xor Ror(W[N-15],18) xor (W[N-15] shr 3))+W[N-16];
    A:=State[0]; B:=State[1]; C:=State[2]; D:=State[3];
    E:=State[4]; F:=State[5]; G:=State[6]; H:=State[7];
    for N:=0 to 63 do
    begin
      T1:=H+(Ror(E,6) xor Ror(E,11) xor Ror(E,25))+((E and F) xor (not E and G))+ShaK[N]+W[N];
      T2:=(Ror(A,2) xor Ror(A,13) xor Ror(A,22))+((A and B) xor (A and C) xor (B and C));
      H:=G; G:=F; F:=E; E:=D+T1; D:=C; C:=B; B:=A; A:=T1+T2;
    end;
    State[0]:=State[0]+A; State[1]:=State[1]+B; State[2]:=State[2]+C; State[3]:=State[3]+D;
    State[4]:=State[4]+E; State[5]:=State[5]+F; State[6]:=State[6]+G; State[7]:=State[7]+H;
  end;
  for I:=0 to 7 do
  begin
    J:=I*4;
    Result[J]:=Byte(State[I] shr 24); Result[J+1]:=Byte(State[I] shr 16);
    Result[J+2]:=Byte(State[I] shr 8); Result[J+3]:=Byte(State[I]);
  end;
end;
function Sha256Hex(const Value:RawByteString):string;
var Digest:TShaDigest; I:Integer;
begin
  Digest:=Sha256Bytes(Value);
  Result:='';
  for I:=0 to High(Digest) do Result:=Result+LowerCase(IntToHex(Digest[I],2));
end;
function Sha256StreamHex(Stream:TStream):string;
var Size,ReadNow:Int64; Value:RawByteString;
begin
  Result:='';
  if Stream=nil then Exit;
  Size:=Stream.Size-Stream.Position;
  SetLength(Value,Size);
  if Size>0 then
  begin
    ReadNow:=Stream.Read(Pointer(Value)^,Size);
    if ReadNow<>Size then Exit;
  end;
  Result:=Sha256Hex(Value);
end;
function TenantTokenHash(const DatabasePath,Token:string):string;
begin
  Result:=Sha256Hex('welite-token-v2'+#0+ExpandFileName(DatabasePath)+#0+Token);
end;
function Hmac256Hex(const Key,Value:RawByteString):string;
var K,Inner,Outer:RawByteString; Digest:TShaDigest;
  I:Integer;
begin
  SetLength(K,64); FillChar(Pointer(K)^,64,0);
  if Length(Key)>64 then
  begin
    Digest:=Sha256Bytes(Key);
    Move(Digest[0],Pointer(K)^,32);
  end
  else if Length(Key)>0 then Move(Pointer(Key)^,Pointer(K)^,Length(Key));
  SetLength(Inner,64+Length(Value)); SetLength(Outer,64+32);
  for I:=0 to 63 do
  begin
    Inner[I+1]:=Char(Byte(K[I+1]) xor $36);
    Outer[I+1]:=Char(Byte(K[I+1]) xor $5c);
  end;
  if Length(Value)>0 then Move(Pointer(Value)^,(PByte(Pointer(Inner))+64)^,Length(Value));
  Digest:=Sha256Bytes(Inner);
  Move(Digest[0],(PByte(Pointer(Outer))+64)^,32);
  Result:=Sha256Hex(Outer);
end;
function ConstantEqual(const A,B:string):Boolean;
var i,Diff:Integer;
begin
  if Length(A)<>Length(B) then Exit(False);
  Diff:=0;
  for i:=1 to Length(A) do Diff:=Diff or (Ord(A[i]) xor Ord(B[i]));
  Result:=Diff=0;
end;
end.
