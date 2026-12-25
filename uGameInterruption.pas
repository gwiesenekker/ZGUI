unit uGameInterruption;
{$mode objfpc}{$H+}
interface
type
  TInterruptionKind=(ikNone,ikLaunchFailure,ikCrash,ikRefereeStop,ikTimeout);
  TGameInterruption=record
    Kind:TInterruptionKind;
    Side,EngineKey,Registration,ExitStatus,Diagnostics:string;
  end;
const
  InterruptionNames:array[TInterruptionKind] of string=
    ('','launch_failure','crash','referee_stop','timeout');
implementation
end.
