unit uTournamentConcurrency;

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}

interface

const
  LaunchCooldownSeconds = 30;

type
  TConcurrencyChange = (ccNone, ccReduced, ccRecovered, ccTimedRecovery, ccStepBack, ccCooldown);
  TTournamentConcurrency = record
  private
    FMaximum, FLimit, FFailures, FTrouble, FFactor: Integer;
    FSuccesses: Int64;
    FConfirmed, FHadFailure: Boolean;
    FChangedAt, FFadeAt: QWord;
    FAdaptive: Boolean;
    FWindow: array[0..4] of string;
    FReadyKeys: array of string;
    FResumeAt: QWord;
    function HasStarted(const Key: string): Boolean;
    procedure RememberStart(const Key: string);
    procedure EnterLevel(Level: Integer; Confirmed: Boolean; NowTick: QWord);
    procedure ForgetTrouble;
    procedure Fade(NowTick: QWord);
    function ProbingTrouble: Boolean;
  public
    procedure Configure(Maximum: Integer; Adaptive: Boolean);
    function Observe(Ready: Boolean; NowTick: QWord; const EngineKey, OpponentKey: string): TConcurrencyChange;
    function Tick(NowTick: QWord): TConcurrencyChange;
    function Needed: Int64;
    property TroubleLevel: Integer read FTrouble;
    function CooldownSeconds(NowTick: QWord): Integer;
    property Maximum: Integer read FMaximum;
    property Limit: Integer read FLimit;
    property Failures: Integer read FFailures;
  end;

implementation

uses Math;

const RecoveryIntervalMs = 10 * 60 * 1000;

procedure TTournamentConcurrency.EnterLevel(Level: Integer; Confirmed: Boolean; NowTick: QWord);
var I: Integer;
begin
  FLimit := Level;
  FConfirmed := Confirmed;
  FChangedAt := NowTick;
  FHadFailure := False;
  FResumeAt := 0;
  for I:=Low(FWindow) to High(FWindow) do FWindow[I]:='';
  FSuccesses := 0;
end;

procedure TTournamentConcurrency.ForgetTrouble;
begin
  FTrouble := 0;
  FFactor := 2;
  FFadeAt := 0;
end;

procedure TTournamentConcurrency.Fade(NowTick: QWord);
begin
  while (FTrouble > 0) and (NowTick >= FFadeAt) do begin
    FFactor := FFactor div 2;
    if FFactor = 1 then ForgetTrouble
    else Inc(FFadeAt, RecoveryIntervalMs);
  end;
end;

function TTournamentConcurrency.ProbingTrouble: Boolean;
begin
  Result := (FTrouble > 0) and (FLimit >= FTrouble - 1);
end;

function TTournamentConcurrency.Needed: Int64;
begin
  Result := Max(3, FLimit);
  if ProbingTrouble then Result := Result * FFactor;
end;

function TTournamentConcurrency.Tick(NowTick: QWord): TConcurrencyChange;
begin
  Result := ccNone;
  if not FAdaptive then Exit;
  Fade(NowTick);
  if (FLimit >= FMaximum) or FHadFailure or (FSuccesses = 0) or
     ProbingTrouble or (NowTick < FResumeAt) or (NowTick < FChangedAt) or
     (NowTick - FChangedAt < RecoveryIntervalMs) then Exit;
  EnterLevel(FLimit + 1, False, NowTick);
  Result := ccTimedRecovery;
end;

procedure TTournamentConcurrency.Configure(Maximum: Integer; Adaptive: Boolean);
begin
  if (Maximum = FMaximum) and (Adaptive = FAdaptive) then Exit;
  FMaximum := Maximum;
  FAdaptive := Adaptive;
  ForgetTrouble;
  EnterLevel(Maximum, True, 0);
end;

function TTournamentConcurrency.HasStarted(const Key: string): Boolean;
var S: string;
begin
  for S in FReadyKeys do if S=Key then Exit(True);
  Result:=False;
end;

procedure TTournamentConcurrency.RememberStart(const Key: string);
begin
  if (Key='') or HasStarted(Key) then Exit;
  SetLength(FReadyKeys,Length(FReadyKeys)+1);
  FReadyKeys[High(FReadyKeys)]:=Key;
end;

// A ready game supplies both logical registrations. A failed launch supplies
// only the registration identified by the runner, never its private copy.
function TTournamentConcurrency.Observe(Ready: Boolean; NowTick: QWord;
  const EngineKey, OpponentKey: string): TConcurrencyChange;
var I, FailureCount: Integer; MultipleEngines: Boolean;
begin
  Result := ccNone;
  if Ready then begin
    RememberStart(EngineKey);
    RememberStart(OpponentKey);
  end else Inc(FFailures);
  if not FAdaptive then Exit;

  Fade(NowTick);
  for I:=High(FWindow) downto 1 do FWindow[I]:=FWindow[I-1];
  FWindow[0]:='';
  if Ready then begin
    if (FLimit = FMaximum) and FConfirmed then Exit;
    // The first qualifying failure ends a trial, so its streak also counts
    // all successes since entering the level.
    Inc(FSuccesses);
    if not FConfirmed and (FSuccesses >= Max(3, FLimit)) then begin
      FConfirmed := True;
      if (FTrouble > 0) and (FLimit > FTrouble) then ForgetTrouble;
    end;
    if (FLimit < FMaximum) and (FSuccesses >= Needed) then begin
      EnterLevel(FLimit + 1, False, NowTick);
      Result := ccRecovered;
    end;
  end else begin
    if EngineKey='' then Exit;
    FWindow[0]:=EngineKey;
    FailureCount:=0;
    MultipleEngines:=False;
    for I:=Low(FWindow) to High(FWindow) do
      if FWindow[I]<>'' then begin
        Inc(FailureCount);
        if FWindow[I]<>EngineKey then MultipleEngines:=True;
      end;
    // Isolated failures of an unproven registration should neither throttle
    // healthy pairings nor interrupt their recovery streak.
    if not MultipleEngines and not HasStarted(EngineKey) then Exit;
    if not FConfirmed then begin
      FTrouble := FLimit;
      FFactor := Min(16, 2 * FFactor);
      FFadeAt := NowTick + RecoveryIntervalMs;
      EnterLevel(FLimit - 1, True, NowTick);
      Exit(ccStepBack);
    end;
    FHadFailure := True;
    FSuccesses := 0;
    if FTrouble > 0 then FFadeAt := NowTick + RecoveryIntervalMs;
    if FailureCount < 3 then Exit;
    if FLimit > 1 then begin
      ForgetTrouble;
      EnterLevel(FLimit div 2, True, NowTick);
      Result := ccReduced;
    end else begin
      EnterLevel(1, True, NowTick);
      FResumeAt := NowTick + LaunchCooldownSeconds * 1000;
      Result := ccCooldown;
    end;
  end;
end;

function TTournamentConcurrency.CooldownSeconds(NowTick: QWord): Integer;
begin
  if NowTick >= FResumeAt then Exit(0);
  Result := (FResumeAt - NowTick + 999) div 1000;
end;

end.
