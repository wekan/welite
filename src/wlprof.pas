unit wlprof;
{$mode objfpc}{$H+}
interface

type TPublicProfileField = (pfFullname, pfInitials, pfAvatarUrl);

// Alias is a fixed SQL table alias from the caller.
function PublicProfileText(Field: TPublicProfileField; const Alias: string = 'u'): string;

implementation

function PublicProfileText(Field: TPublicProfileField; const Alias: string): string;
const Paths: array[TPublicProfileField] of string = ('$.fullname', '$.initials', '$.avatarUrl');
var Args: string;
begin
  // Never stringify a nested document as a display name or avatar URL.
  Args := 'profile_json';
  if Alias <> '' then Args := Alias + '.' + Args;
  Args := 'CASE WHEN json_valid(' + Args + ') THEN ' + Args + ' END,''' + Paths[Field] + '''';
  Result := 'CASE WHEN json_type(' + Args + ')=''text'' THEN json_extract(' + Args + ') END';
end;
end.
