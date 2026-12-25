unit uGameSetupTypes;

{$mode objfpc}{$H+}

interface

uses SysUtils, uEngineLaunchLease, uTimeForfeit, uEngineRegistry, uGameOrchestrator, uGamePosition;

type
  TPlayerKind = (pkHuman, pkRegistered);

  TGameSetup = record
    LaunchPlan:IEngineLaunchPlan; // Ephemeral runtime binding; never saved in history.
    Variant:TGameVariant; // Application-owned, outlives this setup and its runner.
    TournamentGameDescription:string; // Runtime reservation display only
    TournamentLabel:array[TGameSide] of string;
    ForcePonderOff: Boolean;
    DepthTimeoutSeconds: Integer;
    FixedDepth: Integer; // Zero selects ordinary clock play.
    StartingFEN: string;
    WhitePlayer: TPlayerKind;
    BlackPlayer: TPlayerKind;
    WhiteEngine: TExternalEngineDefinition;
    BlackEngine: TExternalEngineDefinition;
    TimeControl: TTimeControl;
    TimeForfeit:TTimeForfeitSettings;
    TimeForfeitEngine:TExternalEngineDefinition; // Borrowed, like player definitions.
  end;

  TGameSetupAcceptedEvent = procedure(Sender: TObject; const ASetup: TGameSetup) of object;

function GameSetupVariant(const Setup:TGameSetup):TGameVariant;
procedure ValidateGameSetup(const Setup: TGameSetup; Variant: TGameVariant; Allowed: TExternalEngineKinds);
const
  RegistrationConflictText='Resolve conflicting engine registrations in Engines before starting';
  FixedDepthEnginesText='Fixed depth requires two UCI or two Hub engines';
  TimeoutNeedsDepthText='Fixed-depth timeout requires fixed depth';
type
  EEngineMismatch=class(EConvertError);
function ParseDepthSetting(const Text:string;IsTimeout:Boolean):Integer;
procedure ValidateDepthSettings(Depth,Timeout:Integer;HasTimeSettings:Boolean);
procedure ValidateEnginePair(A,B:TExternalEngineDefinition;Depth:Integer);
procedure ValidateBallotSettings(HasBallot,Shuffle,DoubleRoundRobin:Boolean);
implementation
uses Math;

const DepthRangeText='Fixed depth must be a whole number of 1 or more';

function TimeoutRangeText:string;
begin
  Result:=Format('Fixed-depth timeout must be a whole number from 0 to %d seconds',[MaxDepthTimeoutSeconds]);
end;

procedure CheckDepthRange(Value:Int64;IsTimeout:Boolean);
begin
  if IsTimeout then begin
    if (Value<0) or (Value>MaxDepthTimeoutSeconds) then raise EConvertError.Create(TimeoutRangeText);
  end else if (Value<1) or (Value>High(Integer)) then raise EConvertError.Create(DepthRangeText);
end;

function ParseDepthSetting(const Text:string;IsTimeout:Boolean):Integer;
var C:Char;Value:Int64;
begin
  if not TryStrToInt64(Text,Value) then Value:=-1;
  for C in Text do if not (C in ['0'..'9']) then begin Value:=-1;Break;end;
  CheckDepthRange(Value,IsTimeout);
  Result:=Value;
end;

procedure ValidateDepthSettings(Depth,Timeout:Integer;HasTimeSettings:Boolean);
begin
  if Depth<>0 then CheckDepthRange(Depth,False);
  CheckDepthRange(Timeout,True);
  if (Depth=0) and (Timeout<>0) then raise EConvertError.Create(TimeoutNeedsDepthText);
  if (Depth>0) and HasTimeSettings then
    raise EConvertError.Create('Fixed depth cannot be combined with time controls or time-forfeit settings');
end;

procedure ValidateEnginePair(A,B:TExternalEngineDefinition;Depth:Integer);
begin
  if EngineIdentityKey(A)=EngineIdentityKey(B) then raise EConvertError.Create('Choose distinct engine registrations');
  if (A.Kind=eekUci)<>(B.Kind=eekUci) then raise EEngineMismatch.Create('Engines belong to different games');
  if (Depth>0) and ((A.Kind=eekDxp) or (B.Kind=eekDxp)) then raise EEngineMismatch.Create(FixedDepthEnginesText);
end;

procedure ValidateBallotSettings(HasBallot,Shuffle,DoubleRoundRobin:Boolean);
begin
  if HasBallot and not DoubleRoundRobin then raise EConvertError.Create('Opening ballots require double round-robin');
  if Shuffle and not HasBallot then raise EConvertError.Create('Shuffle opening pairs requires an opening ballot');
end;

function GameSetupVariant(const Setup:TGameSetup):TGameVariant;
begin
  Result:=Setup.Variant;
  if Result=nil then raise EGamePositionError.Create('Missing game setup variant');
end;
procedure ValidateGameSetup(const Setup: TGameSetup; Variant: TGameVariant; Allowed: TExternalEngineKinds);
var P: TGamePosition;
  procedure Player(Kind: TPlayerKind; Engine: TExternalEngineDefinition);
  begin
    if Kind<>pkRegistered then Exit;
    if (Engine=nil) or not (Engine.Kind in Allowed) then raise EConvertError.Create('Select a supported engine for this game');
    if EngineExecutableProblem(Engine)<>'' then raise EConvertError.Create(EngineExecutableProblem(Engine));
  end;
begin
  if GameSetupVariant(Setup)<>Variant then raise EConvertError.Create('Game setup variant mismatch');
  ValidateDepthSettings(Setup.FixedDepth,Setup.DepthTimeoutSeconds,Setup.TimeForfeit.EngineKey<>'');
  if (Setup.FixedDepth>0) and ((Setup.WhitePlayer<>pkRegistered) or (Setup.BlackPlayer<>pkRegistered)) then
    raise EConvertError.Create(FixedDepthEnginesText);
  if (Setup.TimeControl.MovesPerPeriod<0) or IsNan(Setup.TimeControl.MinutesPerPeriod) or
    IsInfinite(Setup.TimeControl.MinutesPerPeriod) or (Setup.TimeControl.MinutesPerPeriod<=0) or
    (Setup.TimeControl.MinutesPerPeriod>MaxDouble/60) or IsNan(Setup.TimeControl.IncrementSeconds) or
    IsInfinite(Setup.TimeControl.IncrementSeconds) or (Setup.TimeControl.IncrementSeconds<0) then
    raise EConvertError.Create('Time control requires nonnegative moves/increment and positive finite minutes');
  if Setup.TimeForfeit.EngineKey<>'' then begin
    ValidateTimeForfeit(Setup.TimeForfeit);
    Player(pkRegistered,Setup.TimeForfeitEngine);
    if (Setup.TimeForfeitEngine.Kind=eekDxp) or (EngineIdentityKey(Setup.TimeForfeitEngine)<>Setup.TimeForfeit.EngineKey) then
      raise EConvertError.Create('Select a matching Hub/UCI time-forfeit adjudicator');
  end;
  Player(Setup.WhitePlayer,Setup.WhiteEngine); Player(Setup.BlackPlayer,Setup.BlackEngine);
  if (Setup.WhitePlayer=pkRegistered) and (Setup.BlackPlayer=pkRegistered) then
    ValidateEnginePair(Setup.WhiteEngine,Setup.BlackEngine,Setup.FixedDepth);
  P:=Variant.CreatePosition; try P.LoadFromFEN(Setup.StartingFEN); finally P.Free; end;
end;

end.
