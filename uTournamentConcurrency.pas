unit uTournamentConcurrency;

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}

interface

const
  LaunchCooldownSeconds = 30;

type
  TConcurrencyChange = (ccNone, ccReduced, ccRecovered, ccCooldown);
  TTournamentConcurrency = record
  private
    FMaximum, FLimit, FSuccesses, FFailures: Integer;
    FAdaptive: Boolean;
    FWindow: array[0..4] of string;
    FReadyKeys: array of string;
    FResumeAt: QWord;
    function HasStarted(const Key: string): Boolean;
    procedure RememberStart(const Key: string);
    procedure ClearWindow;
  public
    procedure Configure(Maximum: Integer; Adaptive: Boolean);
    function Observe(Ready: Boolean; NowTick: QWord; const EngineKey, OpponentKey: string): TConcurrencyChange;
    function CooldownSeconds(NowTick: QWord): Integer;
    property Maximum: Integer read FMaximum;
    property Limit: Integer read FLimit;
    property Failures: Integer read FFailures;
  end;

implementation

procedure TTournamentConcurrency.ClearWindow;
var I: Integer;
begin
  for I:=Low(FWindow) to High(FWindow) do FWindow[I]:='';
  FSuccesses := 0;
end;

procedure TTournamentConcurrency.Configure(Maximum: Integer; Adaptive: Boolean);
begin
  if (Maximum = FMaximum) and (Adaptive = FAdaptive) then Exit;
  FMaximum := Maximum;
  FLimit := Maximum;
  FAdaptive := Adaptive;
  FResumeAt := 0;
  ClearWindow;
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

  for I:=High(FWindow) downto 1 do FWindow[I]:=FWindow[I-1];
  FWindow[0]:='';
  if Ready then begin
    if FLimit = FMaximum then Exit;
    Inc(FSuccesses);
    if FSuccesses = 10 then begin
      Inc(FLimit);
      ClearWindow;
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
    FSuccesses := 0;
    if FailureCount < 3 then Exit;
    ClearWindow;
    if FLimit > 1 then begin
      FLimit := FLimit div 2;
      Result := ccReduced;
    end else begin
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
