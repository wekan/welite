#!/usr/bin/env python3
"""
Generate the FPC resource script + index unit that embed the static asset trees into the
wekan-lite binary, for the single-binary (-dWLEMBED) build. See docs/static.md.

The public and translation trees are embedded by default (run from the repo root):
    public   -> served at '/'      (key prefix '')        e.g. js/interact.js
    i18n     -> served at '/i18n'   (key prefix 'i18n/')   e.g. i18n/data/en.jsn
The default bundle also includes the pinned WeKan Office viewer at /static/office.
The embedded lookup is keyed by the full URL-relative path (prefix + path within the tree),
matching wlstatic.ServeStatic. Two private bootstrap SQL resources (schema.sql and
designer.sql from src/) use wlseed.EmbeddedSeedLookup and never enter that URL index.

Usage:
    python3 releases/genasset.py [out_pas] [out_rc] [root[:url_prefix] ...]
        out_pas     default: src/wlassets.pas
        out_rc      default: src/wlpublic.rc
        root specs  default: public  i18n:i18n
                    each is DIR or DIR:URL_PREFIX (prefix '' means served at the root)

RCDATA paths in the .rc are written relative to the .rc file's directory, so the embed build
runs from src/ regardless of where genasset.py is invoked:
    python3 releases/genasset.py                       # writes src/wlassets.pas + src/wlpublic.rc
    cd src && fpcres wlpublic.rc -o wlpublic.res -of res
    fpc -dWLEMBED -O3 -Xs -o ../welite wlhttp.lpr

The generated wlassets unit reads each file back via TResourceStream and registers
wlstatic.EmbeddedLookup and wlseed.EmbeddedSeedLookup. Static files and fresh
database/Designer defaults can therefore load without source directories on disk.
"""
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

DEFAULT_ROOTS = ["public", "i18n:i18n"]
OFFICE_REF = "14fd0a6f639ed31ebb3c7a55f05431d03b31c1ff"
OFFICE_PACKAGE = "npm-packages/office-open-xml-viewer"
OFFICE_CLIENT = "client/lib"


def stage_office(destination: Path):
    checkout = os.environ.get("WELITE_WEKAN_REPO")
    repo = Path(checkout) if checkout else (Path(__file__).resolve().parents[1] / "../../..").resolve()
    with tempfile.TemporaryDirectory(prefix="welite-office-", dir=destination.parent) as temp:
        workspace = Path(temp)
        if not checkout and subprocess.run(
            ["git", "-C", repo, "cat-file", "-e", OFFICE_REF + "^{commit}"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        ).returncode:
            repo = workspace / "wekan"
            subprocess.run(["git", "init", "-q", repo], check=True)
            subprocess.run(["git", "-C", repo, "fetch", "-q", "--depth=1",
                            "https://github.com/wekan/wekan.git", OFFICE_REF], check=True)
        archive = workspace / "office.tar"
        with archive.open("wb") as stream:
            subprocess.run([
                "git", "-C", repo, "archive", OFFICE_REF, OFFICE_PACKAGE,
                f"{OFFICE_CLIENT}/officeAttachmentViewer.js",
                f"{OFFICE_CLIENT}/attachmentPreviewSource.js",
            ], stdout=stream, check=True)
        shutil.unpack_archive(archive, workspace)
        package = workspace / OFFICE_PACKAGE
        staged = workspace / "office"
        shutil.copytree(package / "dist", staged)
        for notice in ("LICENSE", "THIRD_PARTY_NOTICES.md"):
            shutil.copyfile(package / notice, staged / notice)
        client = workspace / OFFICE_CLIENT
        shutil.copyfile(client / "attachmentPreviewSource.js", staged / "attachmentPreviewSource.js")
        adapter = (client / "officeAttachmentViewer.js").read_text(encoding="utf-8")
        for extension in ("docx", "xlsx", "pptx"):
            for name in (f"{extension}.mjs", f"{extension}_parser_bg.wasm"):
                if not (staged / name).stat().st_size:
                    raise ValueError(f"Empty Office viewer asset: {name}")
            adapter = adapter.replace(f"@wekan/office-open-xml-viewer/{extension}", f"./{extension}.mjs")
        (staged / "officeAttachmentViewer.js").write_text(adapter, encoding="utf-8")
        if destination.exists():
            shutil.rmtree(destination)
        staged.rename(destination)


def pas_str(s: str) -> str:
    return "'" + s.replace("'", "''") + "'"


def parse_root(spec: str):
    # DIR or DIR:URL_PREFIX  (prefix defaults to the dir's basename-less '' for served-at-root)
    drive, spec = os.path.splitdrive(spec)
    if ":" in spec:
        d, prefix = spec.split(":", 1)
    else:
        d, prefix = spec, ""
    key_prefix = (prefix.strip("/") + "/") if prefix.strip("/") else ""
    return drive + d, key_prefix


def main() -> int:
    args = sys.argv[1:]
    out_pas = args[0] if len(args) > 0 else os.path.join("src", "wlassets.pas")
    out_rc = args[1] if len(args) > 1 else os.path.join("src", "wlpublic.rc")
    roots = args[2:] or DEFAULT_ROOTS.copy()

    rc_dir = os.path.dirname(os.path.abspath(out_rc)) or "."
    if not args[2:]:
        office = Path(rc_dir) / (Path(out_rc).stem + "-office")
        stage_office(office)
        roots.append(f"{office}:static/office")

    # (url_key, rcdata_path) for every file across every root
    entries = []
    for spec in roots:
        d, key_prefix = parse_root(spec)
        if not os.path.isdir(d):
            print(f"genasset: no such directory: {d}", file=sys.stderr)
            return 1
        for root, _, names in os.walk(d):
            for n in names:
                full = os.path.join(root, n)
                # Match disk serving: dangling aliases and non-files have no bytes
                # to bundle. Existing file aliases remain valid asset URLs.
                if not os.path.isfile(full):
                    continue
                rel = os.path.relpath(full, d).replace(os.sep, "/")
                url_key = key_prefix + rel
                rc_path = os.path.relpath(os.path.abspath(full), rc_dir).replace(os.sep, "/")
                entries.append((url_key, rc_path))
    entries.sort()
    n = len(entries)
    # Bootstrap SQL has a separate lookup and never enters the public URL index.
    source = Path(__file__).resolve().parents[1] / 'src'
    seeds = []
    for name in ['schema.sql', 'designer.sql']:
        full = source / name
        if not full.is_file():
            print(f'genasset: no bootstrap SQL: {full}', file=sys.stderr)
            return 1
        seeds.append((name, os.path.relpath(full, rc_dir).replace(os.sep, '/')))

    fonts = {'WL_UNIFONT': 'unifont.ttf.gz', 'WL_UNIFONT_UPPER': 'unifont-upper.gz', 'WL_UNIFONT_LICENSE': 'UNIFONT-LICENSE.txt'}

    # resource script: numeric id -> file path (relative to where fpcres runs, i.e. rc_dir)
    with open(out_rc, "w", encoding="utf-8") as f:
        for i, (_url, rc_path) in enumerate(entries + seeds, start=1):
            f.write(f'{i} RCDATA "{rc_path}"\n')
        for resource, filename in fonts.items():
            font_path = os.path.relpath(source / 'fonts' / filename, rc_dir).replace(os.sep, '/')
            f.write(f'{resource} RCDATA "{font_path}"\n')

    # index unit: url key (full URL-relative path) -> resource id; reads via TResourceStream
    with open(out_pas, "w", encoding="utf-8") as f:
        f.write("unit wlassets;\n")
        f.write("{ GENERATED by releases/genasset.py - do not edit. Embeds the asset trees via FPC resources. }\n")
        f.write("{$mode objfpc}{$H+}\n{$CODEPAGE UTF8}\n\ninterface\n\nimplementation\n\n")
        f.write("uses SysUtils, Classes, wlstatic, wlseed {$IFDEF MSWINDOWS}, Windows {$ENDIF};\n\n")
        f.write("{$R wlpublic.res}\n\n")
        f.write(f"const AC = {n};\n")
        if n:
            f.write("  Urls: array[0..AC-1] of string = (\n")
            f.write(",\n".join("    " + pas_str(url) for url, _ in entries))
            f.write(");\n")
            f.write("  Ids: array[0..AC-1] of Integer = (\n")
            f.write(",\n".join("    " + str(i) for i in range(1, n + 1)))
            f.write(");\n")
        if n:
            f.write("""
function Lookup(const Rel: string; out Data: TBytes; out Mime: string): Boolean;
var i: Integer; rs: TResourceStream;
begin
  Result := False; Mime := ''; SetLength(Data, 0);
  for i := 0 to AC - 1 do
    if Urls[i] = Rel then
    begin
      rs := TResourceStream.CreateFromID(HINSTANCE, Ids[i], RT_RCDATA);
      try
        SetLength(Data, rs.Size);
        if rs.Size > 0 then rs.ReadBuffer(Data[0], rs.Size);
      finally
        rs.Free;
      end;
      Exit(True);
    end;
end;
""")
        else:
            f.write("""
function Lookup(const Rel:string;out Data:TBytes;out Mime:string):Boolean;
begin Result:=False;Mime:='';SetLength(Data,0);end;
""")
        f.write("\nfunction LookupSeed(const Name:string;out SQL:string):Boolean;\n")
        f.write("var Id:Integer;rs:TResourceStream;\nbegin\n  Result:=False;SQL:='';\n  case Name of\n")
        for i, (name, _path) in enumerate(seeds, start=n+1):
            f.write('    '+pas_str(name)+': Id:='+str(i)+';\n')
        f.write("""  else Exit;end;
  rs:=TResourceStream.CreateFromID(HINSTANCE,Id,RT_RCDATA);
  try
    if (rs.Size<=0) or (rs.Size>wlseed.MaxSeedBytes) then Exit;
    SetLength(SQL,SizeInt(rs.Size));
    rs.ReadBuffer(SQL[1],Length(SQL));
    Result:=True;
  finally rs.Free;end;
end;

initialization
  wlstatic.EmbeddedLookup:=@Lookup;
  wlseed.EmbeddedSeedLookup:=@LookupSeed;
end.
""")
    print(f"genasset: wrote {out_pas} and {out_rc} ({n} public assets, {len(seeds)} private SQL resources from {', '.join(roots)})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
