unit uTournamentTypes;

{$mode objfpc}{$H+}

interface

type
  TTournamentGameState=(tgsPending,tgsPreparing,tgsWaiting,tgsRunning,tgsStopping,
    tgsFinished,tgsInterrupted,tgsClosed,tgsBye,tgsInstanceFailure);
const
  TournamentStateNames:array[TTournamentGameState] of string=('pending','preparing','waiting',
    'running','stopping','finished','interrupted','closed','bye','instance_failure');

  TournamentTypeSingleRoundRobin = 'single-round-robin';
  TournamentTypeDoubleRoundRobin = 'double-round-robin';
  TournamentTypeSwiss = 'swiss';

  TournamentPairingIndexSingleRoundRobin = 0;
  TournamentPairingIndexDoubleRoundRobin = 1;
  TournamentPairingIndexSwiss = 2;

function TournamentTypeForRoundRobinIndex(AIndex: Integer): string;
function TournamentRoundRobinIndexIsDouble(AIndex: Integer): Boolean;
function TournamentRoundRobinIndexIsSwiss(AIndex: Integer): Boolean;

function ParseTournamentGameState(const Name:string):TTournamentGameState;

implementation
uses SysUtils;

function ParseTournamentGameState(const Name:string):TTournamentGameState;
var Value:TTournamentGameState;
begin
  for Value in TTournamentGameState do
    if Name=TournamentStateNames[Value] then Exit(Value);
  raise EConvertError.Create('Unknown tournament game state: '+Name);
end;

function TournamentTypeForRoundRobinIndex(AIndex: Integer): string;
begin
  case AIndex of
    TournamentPairingIndexSwiss:
      Result := TournamentTypeSwiss;
    TournamentPairingIndexDoubleRoundRobin:
      Result := TournamentTypeDoubleRoundRobin;
  else
    Result := TournamentTypeSingleRoundRobin;
  end;
end;

function TournamentRoundRobinIndexIsDouble(AIndex: Integer): Boolean;
begin
  Result := AIndex = TournamentPairingIndexDoubleRoundRobin;
end;

function TournamentRoundRobinIndexIsSwiss(AIndex: Integer): Boolean;
begin
  Result := AIndex = TournamentPairingIndexSwiss;
end;

end.
