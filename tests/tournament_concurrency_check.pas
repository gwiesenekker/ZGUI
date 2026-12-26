program tournament_concurrency_check;
{$mode objfpc}{$H+}
uses SysUtils, uTournamentConcurrency;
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
begin
  C:=Default(TTournamentConcurrency);
  C.Configure(8,True);
  Launches(False,2); Launches(True,3); Launches(False,1);
  Check(C.Limit=8,'Failures expire after five outcomes');
  Launches(True,1); Launches(False,1); Launches(True,1);
  Check(C.Observe(False,1000,'A','')=ccReduced,'Three failures spread across five attempts');
  Check((C.Limit=4) and (C.Maximum=8),'Reduction leaves configured limit alone');
  Launches(True,9); Launches(False,1); Launches(True,9);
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
  for N:=1 to 10 do begin
    C.Observe(False,1000,'broken','');
    Launches(True,1);
  end;
  Check(C.Limit=5,'Isolated broken registration does not prevent recovery');
  Launches(True,5);
  C.Observe(False,1000,'A','');
  C.Observe(False,1000,'B','');
  Check(C.Observe(False,1000,'A','')=ccReduced,'Multiple previously ready engines under load');
  C:=Default(TTournamentConcurrency);
  C.Configure(8,True);
  Launches(False,2);
  Check(C.Observe(False,1000,'B','')=ccReduced,'Distinct registrations failing at cold start');
  WriteLn('Adaptive tournament concurrency checks passed');
end.
