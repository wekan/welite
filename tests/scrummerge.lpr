program scrummerge;
{$mode objfpc}{$H+}
{$ASSERTIONS ON}

uses fpjson, jsonparser, wlscrummerge;

var Source, Destination, SourceIds: TJSONArray;
  Cards: TScrumCardMatches;
  Decisions: TScrumMergeDecisions;
begin
  Source := TJSONArray(GetJSON('['+
    '{"_id":"by-name","name":"Reserved"},'+
    '{"_id":"same","name":"Old name"},'+
    '{"_id":"original","name":"Renamed elsewhere"},'+
    '{"_id":"unique","name":" Unique "},'+
    '{"_id":"ambiguous","name":"Duplicate"},'+
    '{"_id":"new","name":"New sprint"}]'));
  Destination := TJSONArray(GetJSON('['+
    '{"_id":"same","name":"Reserved","state":"closed"},'+
    '{"_id":"imported","name":"Imported","provenance":{"system":"wekan","recordId":"original","projectId":"source"}},'+
    '{"_id":"other-project","name":"Other","provenance":{"system":"wekan","recordId":"original","projectId":"elsewhere"}},'+
    '{"_id":"unique-target","name":"Unique"},'+
    '{"_id":"d1","name":"Duplicate"},{"_id":"d2","name":"Duplicate"}]'));
  try
    Decisions := ResolveScrumRecords(Source, Destination, 'source', True);
    Assert(Decisions[0].Action = smaSkip);
    Assert((Decisions[1].Action = smaMatch) and (Decisions[1].TargetId = 'same') and
      (Decisions[1].State = 'closed'));
    Assert((Decisions[2].Action = smaMatch) and (Decisions[2].TargetId = 'imported'));
    Assert((Decisions[3].Action = smaMatch) and (Decisions[3].TargetId = 'unique-target'));
    Assert(Decisions[4].Action = smaSkip);
    Assert(Decisions[5].Action = smaCreate);

    Decisions := ResolveScrumRecords(Source, Destination, 'elsewhere', False);
    Assert(Decisions[0].Action = smaCreate);
    Assert((Decisions[2].Action = smaMatch) and (Decisions[2].TargetId = 'other-project'));
    Assert(Decisions[3].Action = smaCreate);
  finally
    Destination.Free;
    Source.Free;
  end;
  SourceIds := TJSONArray.Create(['exact', 'conflict', 'foreign', 'duplicate', 'linked', 'other-title']);
  Source := TJSONArray(GetJSON('['+
    '{"_id":"conflict","cardNumber":1,"title":"Exact"},'+
    '{"_id":"foreign","cardNumber":2,"title":" Unique "},'+
    '{"_id":"duplicate","cardNumber":3,"title":"Duplicate"},'+
    '{"_id":"other-title","cardNumber":2,"title":"Different"}]'));
  Destination := TJSONArray(GetJSON('['+
    '{"_id":"exact","cardNumber":1,"title":"Exact"},'+
    '{"_id":"different-id","cardNumber":2,"title":"Unique"},'+
    '{"_id":"d1","cardNumber":3,"title":"Duplicate"},'+
    '{"_id":"d2","cardNumber":3,"title":"Duplicate"},'+
    '{"_id":"linked","type":"cardType-linkedCard"}]'));
  try
    Cards := ResolveScrumCards(SourceIds, Source, Destination);
    Assert(Cards[0].TargetId = 'exact');
    Assert(Cards[1].Reason = 'card-ambiguous');
    Assert(Cards[2].TargetId = 'different-id');
    Assert(Cards[3].Reason = 'card-ambiguous');
    Assert(Cards[4].Reason = 'card-not-matched');
    Assert(Cards[5].Reason = 'card-not-matched');
  finally
    Destination.Free;
    Source.Free;
    SourceIds.Free;
  end;

end.
