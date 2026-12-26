program tournament_concurrency_check;
{$mode objfpc}{$H+}
uses SysUtils, uTournamentConcurrency;
const TenMinutes=600000;
var C: TTournamentConcurrency; N: Integer;
procedure Check(B: Boolean; const Msg: string);
begin
  if not B then raise Exception.Create(Msg);
end;
procedure Launches(Ready: Boolean; Count: Integer);
var I: Integer;
begin
  for I:=1 to Count do C.Observe(Ready,1000,'A','B');
end;
procedure ReduceToFour;
begin
  C:=Default(TTournamentConcurrency);
  C.Configure(8,True);
  Launches(True,1);
  Launches(False,3);
  Check(C.Limit=4,'Start recovery at four');
end;
procedure FailAtFive;
begin
  ReduceToFour;
  Launches(True,4);
  Check(C.Observe(False,1000,'A','')=ccStepBack,'First failure reverses increase');
  Check((C.Limit=4) and (C.TroubleLevel=5) and (C.Needed=16),'Guard next attempt at five');
end;
procedure CheckRecovery;
begin
  ReduceToFour;
  Launches(False,6);
  Check(C.Limit=1,'Three reductions reach one');
  Launches(True,30);Check(C.Limit=7,'Thirty launches still leave one slot to recover');
  Launches(True,1);Check(C.Limit=8,'Thirty-one launches recover all eight slots');
  ReduceToFour;
  Launches(False,3);Launches(True,2);
  Check(C.Limit=2,'Two successes insufficient at two');
  Launches(True,1);Check(C.Limit=3,'Three successes at two');
  Launches(True,7);Check(C.Limit=5,'Three at three and four at four');
  Launches(True,4);Check(C.Limit=5,'Four insufficient at five');
  Launches(True,1);Check(C.Limit=6,'Five at five');
  Launches(True,13);Check(C.Limit=8,'Return to configured maximum');
  Launches(True,8);Launches(False,1);
  Check(C.Limit=8,'Maximum becomes confirmed too');

  FailAtFive;
  Launches(True,15);Check(C.Limit=4,'Wait for all sixteen');
  Launches(True,1);C.Observe(False,1000,'broken','');
  Check(C.Limit=5,'An isolated broken engine does not undo a trial');
  Launches(False,1);Check((C.Limit=4) and (C.Needed=32),'Second unsuccessful trial doubles target');
  Launches(True,32);Launches(False,1);
  Launches(True,64);Launches(False,1);
  Check(C.Needed=64,'Multiplier capped at sixteen');
  Launches(False,3);
  Check((C.Limit=2) and (C.TroubleLevel=0),'Halving clears trouble');

  FailAtFive;
  Launches(True,16);Launches(True,5);
  Check((C.Limit=5) and (C.Needed=20),'Confirmation alone cannot advance past trouble');
  Launches(True,15);Launches(True,6);
  Check((C.TroubleLevel=0) and (C.Limit=7),'Confirming above trouble clears it');
  FailAtFive;
  N:=C.Failures;C.Configure(6,True);
  Check((C.TroubleLevel=0) and (C.Limit=6) and (C.Failures=N),'Manual maximum resets recovery');
  FailAtFive;
  N:=C.Failures;C.Configure(8,False);C.Configure(8,True);
  Check((C.TroubleLevel=0) and (C.Limit=8) and (C.Failures=N),'Toggle resets recovery');
end;
procedure CheckTiming;
begin
  ReduceToFour;Launches(False,3);Launches(False,3);
  Check(C.Tick(1000+TenMinutes)=ccNone,'A success is required');
  C.Observe(True,1000+TenMinutes,'A','B');
  Check((C.Tick(1000+TenMinutes)=ccTimedRecovery) and (C.Limit=2),'Long game recovers one slot');
  Check(C.Tick(1000+3*TenMinutes)=ccNone,'No further increase without a new launch');
  ReduceToFour;Launches(True,1);
  C.Observe(False,1001,'broken','');
  Check(C.Tick(999+TenMinutes)=ccNone,'No early timer increase');
  Check((C.Tick(1000+TenMinutes)=ccTimedRecovery) and (C.Limit=5),'Timed increase despite isolated broken engine');
  Check(C.Observe(False,1001+TenMinutes,'A','')=ccStepBack,'Timed increase is a trial');
  C.Observe(True,1002+TenMinutes,'A','B');
  Check((C.Tick(1001+2*TenMinutes)=ccNone) and (C.Needed=8),'Fade once without probing trouble');
  Check((C.Tick(1001+3*TenMinutes)=ccTimedRecovery) and (C.TroubleLevel=0),'Resume after forgetting');
  FailAtFive;
  C.Observe(False,999+TenMinutes,'A','');
  C.Observe(True,1000+TenMinutes,'A','B');
  Check((C.Tick(1000+TenMinutes)=ccNone) and (C.Needed=16),'Failure restarts fade timer');
  Check((C.Tick(1000+3*TenMinutes)=ccNone) and (C.TroubleLevel=0),'Timer remains blocked after failure even after both fades');
end;
begin
  C:=Default(TTournamentConcurrency);
  C.Configure(8,True);
  Launches(False,2); Launches(True,3); Launches(False,1);
  Check(C.Limit=8,'Failures expire after five outcomes');
  Launches(True,1); Launches(False,1); Launches(True,1);
  Check(C.Observe(False,1000,'A','')=ccReduced,'Three failures spread across five attempts');
  Check((C.Limit=4) and (C.Maximum=8),'Reduction leaves configured limit alone');
  Launches(True,3); Launches(False,1); Launches(True,3);
  Check(C.Limit=4,'Failure interrupts recovery streak');
  Check((C.Observe(True,1000,'A','B')=ccRecovered) and (C.Limit=5),'Recover one slot');
  Launches(True,40);
  Check(C.Limit=8,'Recovery respects maximum');
  for N:=1 to 3 do begin
    Launches(False,2); C.Configure(8,True);
    Check(C.Observe(False,1000,'A','')=ccReduced,'Each reduction needs three new failures');
    Check(C.Limit=8 shr N,'Halve repeatedly');
  end;
  Launches(False,2);
  Check(C.Observe(False,1000,'A','')=ccCooldown,'Cooldown at minimum');
  Check((C.Limit=1) and (C.CooldownSeconds(1000)=30) and
    (C.CooldownSeconds(30999)=1) and (C.CooldownSeconds(31000)=0),'Cooldown deadline');
  C.Configure(7,True);
  Check((C.CooldownSeconds(1001)=0) and (C.Limit=7),'Manual change resets cooldown');
  Launches(False,3);
  Check(C.Limit=3,'Odd limit rounds down');
  C.Configure(7,False);
  N:=C.Failures; Launches(False,10);
  Check((C.Limit=7) and (C.Failures=N+10),'Fixed mode counts failures without throttling');
  C:=Default(TTournamentConcurrency);
  C.Configure(8,True);
  for N:=1 to 100 do begin
    C.Observe(False,1000,'broken','');
    Launches(True,1);
    C.Observe(False,1000,'broken','');
    Check(C.Limit=8,'A single broken registration cannot throttle healthy pairs');
  end;
  Check((C.Failures=200) and (C.CooldownSeconds(1000)=0),'All failures are still reported');
  Launches(True,5);
  C.Observe(False,1000,'B','');
  C.Observe(False,1000,'B','');
  Check(C.Observe(False,1000,'B','')=ccReduced,'Previously ready black registration can trigger reduction');
  for N:=1 to 4 do begin
    C.Observe(False,1000,'broken','');
    Launches(True,1);
  end;
  Check(C.Limit=5,'Isolated broken registration does not prevent recovery');
  Launches(True,5+6+7+8); // reach and confirm the maximum
  C.Observe(False,1000,'A','');
  C.Observe(False,1000,'B','');
  Check(C.Observe(False,1000,'A','')=ccReduced,'Multiple previously ready engines under load');
  C:=Default(TTournamentConcurrency);
  C.Configure(8,True);
  Launches(False,2);
  Check(C.Observe(False,1000,'B','')=ccReduced,'Distinct registrations failing at cold start');
  CheckRecovery;CheckTiming;
  WriteLn('Adaptive tournament concurrency checks passed');
end.
