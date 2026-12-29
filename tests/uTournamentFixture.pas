unit uTournamentFixture;
{$mode objfpc}{$H+}
interface
function TournamentText(const Name:string):string;
procedure WriteTournamentFixture(const Name,Contents:string);
implementation
uses Classes,SysUtils,FPJSON,JSONParser,uTournamentDatabase;
function TournamentText(const Name:string):string;
var Data:TJSONObject;
begin
  Data:=LoadTournamentDatabase(Name);
  try Result:=Data.AsJSON;finally Data.Free;end;
end;
procedure WriteTournamentFixture(const Name,Contents:string);
var Data,Ballot,Game:TJSONObject;Games,Events:TJSONArray;I:Integer;
begin
  Data:=TJSONObject(GetJSON(Contents));
  Games:=TJSONArray(Data.Extract('games'));
  Events:=TJSONArray(Data.Extract('event_log'));
  Ballot:=TJSONObject(Data.Extract('opening_ballot'));
  if Events=nil then Events:=TJSONArray.Create;
  try
    if Games<>nil then for I:=0 to Games.Count-1 do begin
      Game:=Games.Objects[I];
      Game.Integers['_position']:=I+1;
      if Game.Find('_state')=nil then Game.Add('_state','pending');
    end;
    CommitTournament(Name,Data.Get('tournament_id',''),Data,Ballot,Games,Events,0,True);
  finally Events.Free;Games.Free;Ballot.Free;Data.Free;end;
end;
end.
