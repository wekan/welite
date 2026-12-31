unit wldynlib;
{ Dynlibs, or a stand-in on targets without shared libraries (Amiga, MorphOS,
  AROS, DOS), where nothing loads and callers skip the optional libraries
  (libcurl, PCRE2, libwebp and so on). }
{$mode objfpc}{$H+}
interface
{$IF DEFINED(AMIGA) OR DEFINED(MORPHOS) OR DEFINED(AROS) OR DEFINED(GO32V2)}
  {$DEFINE WL_NO_DYNLIBS}
{$IFEND}
{$IFDEF WL_NO_DYNLIBS}
type TLibHandle=PtrInt;
const NilHandle=TLibHandle(0);
{$ELSE}
uses Dynlibs;
type TLibHandle=Dynlibs.TLibHandle;
const NilHandle=Dynlibs.NilHandle;
{$ENDIF}
function LoadLibrary(const Name:AnsiString):TLibHandle;
function GetProcedureAddress(Lib:TLibHandle; const ProcName:AnsiString):Pointer;
function UnloadLibrary(Lib:TLibHandle):Boolean;
implementation

function LoadLibrary(const Name:AnsiString):TLibHandle;
begin
  {$IFDEF WL_NO_DYNLIBS}Result:=NilHandle;{$ELSE}Result:=Dynlibs.LoadLibrary(Name);{$ENDIF}
end;

function GetProcedureAddress(Lib:TLibHandle; const ProcName:AnsiString):Pointer;
begin
  {$IFDEF WL_NO_DYNLIBS}Result:=nil;{$ELSE}Result:=Dynlibs.GetProcedureAddress(Lib,ProcName);{$ENDIF}
end;

function UnloadLibrary(Lib:TLibHandle):Boolean;
begin
  {$IFDEF WL_NO_DYNLIBS}Result:=True;{$ELSE}Result:=Dynlibs.UnloadLibrary(Lib);{$ENDIF}
end;

end.
