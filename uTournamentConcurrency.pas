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
    FWindow: Byte;
    FResumeAt: QWord;
    procedure ClearWindow;
  public
    procedure Configure(Maximum: Integer; Adaptive: Boolean);
    function Observe(Ready: Boolean; NowTick: QWord): TConcurrencyChange;
    function CooldownSeconds(NowTick: QWord): Integer;
    property Maximum: Integer read FMaximum;
    property Limit: Integer read FLimit;
    property Failures: Integer read FFailures;
  end;

implementation

procedure TTournamentConcurrency.ClearWindow;
begin
  FWindow := 0;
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

function TTournamentConcurrency.Observe(Ready: Boolean; NowTick: QWord): TConcurrencyChange;
begin
  Result := ccNone;
  if not Ready then Inc(FFailures);
  if not FAdaptive then Exit;

  // One bit per confirmed game launch, newest outcome in the low bit.
  FWindow := ((FWindow shl 1) or Ord(not Ready)) and 31;
  if Ready then begin
    if FLimit = FMaximum then Exit;
    Inc(FSuccesses);
    if FSuccesses = 10 then begin
      Inc(FLimit);
      ClearWindow;
      Result := ccRecovered;
    end;
  end else begin
    FSuccesses := 0;
    if PopCnt(FWindow) < 3 then Exit;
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
