unit uStartupCommand;
{$mode objfpc}{$H+}
interface
uses Classes,uCliErrors;
type
  EHelpUsage=class(ECliError);
  TStartupCommandKind=(sckNone,sckHelp,sckTournamentHelp,sckRunTournament,sckInteractive,sckVersion);
  TStartupCommand=record
    Kind:TStartupCommandKind;
    FileName:string;
  end;
function ParseStartupCommand(Arguments:TStrings):TStartupCommand;
function StartupCommandHelp(Kind:TStartupCommandKind):string;
implementation
uses SysUtils,uCliBinder,uCliCommand,uCliDefinitions;
function StartupCommandHelp(Kind:TStartupCommandKind):string;
begin
  if Kind=sckTournamentHelp then
    Result:='ZGUI - run_tournament'+LineEnding+LineEnding+
      'Start or resume a saved chess or draughts tournament in the GUI:'+LineEnding+
      '  zgui run_tournament file="tournament.zgt"'+LineEnding+
      '  zgui run_tournament --file "tournament.zgt"'+LineEnding+
      '  zgui run_tournament "tournament.zgt"'+LineEnding+LineEnding+
      'Relative paths use the launch directory. Play starts automatically.'+LineEnding+
      'Completed results are preserved. Use Reschedule to replay a game.'+LineEnding+
      'The GUI stays open after completion.'+LineEnding+LineEnding+
      'To create a new match, start zgui --cli and enter, for example:'+LineEnding+
      '  list_engines'+LineEnding+
      '  run_tournament engine1_id=1 engine2_id=2 time=300 moves=0'+LineEnding+
      'Use two engine IDs for the same game. Time is in seconds.'+LineEnding+
      'Use concurrent=8 for up to eight games. Adaptive concurrency defaults to true. Disable with adaptive_concurrency=false.'+LineEnding+
      'Use the returned tournament ID to check progress or stop play:'+LineEnding+
      '  query_tournament id=1 log=true'+LineEnding+
      '  stop_tournament id=1'+LineEnding+
      '  export_tournament id=1 format=json file=results.json'+LineEnding+
      'Wait for finalized=true on all tournaments, then enter shutdown to exit.'
  else
    Result:='ZGUI command-line help'+LineEnding+LineEnding+
      '  zgui                           Open the chess and draughts GUI'+LineEnding+
      '  zgui run_tournament FILE       Open and play a saved tournament'+LineEnding+
      '  zgui --cli                     Open the GUI with terminal or pipe input'+LineEnding+
      '  zgui --version                 Print the version and exit'+LineEnding+
      '  zgui help, zgui --help         Print this help and exit'+LineEnding+
      '  zgui help run_tournament       Print tournament usage and exit'+LineEnding+LineEnding+
      'Commands in --cli mode (one JSON reply per command):'+LineEnding+
      '  list_engines, configure_engine, run_tournament, query_tournament,'+LineEnding+
      '  stop_tournament, export_tournament, shutdown';
end;
function ToolkitOption(const Token:string;out NeedsValue:Boolean):Boolean;
var Key:string;P:Integer;
begin
  P:=Pos('=',Token);Key:=Token;if P>0 then Key:=Copy(Token,1,P-1);
  { Only documented LCL/GTK options. Leave original argv untouched for LCL.
    A -- separator disables filtering so filenames stay literal. }
  NeedsValue:=(P=0) and ((Key='--debug-log') or (Key='--debug-enabled') or
    (Key='--display') or (Key='--gtk-module') or (Key='--name') or (Key='--class'));
  Result:=NeedsValue or (Key='--disableaccurateframe') or (Key='--sync') or
    (Key='--g-fatal-warnings') or (Key='--debug-log') or (Key='--debug-enabled') or
    (Key='--display') or (Key='--gtk-module') or (Key='--name') or (Key='--class');
  {$IFDEF DARWIN}Result:=Result or (Copy(Token,1,5)='-psn_');{$ENDIF}
end;
function ParseStartupCommand(Arguments:TStrings):TStartupCommand;
var Tokens:TStringList;I,Slot:Integer;NeedsValue,Literal,FilePending:Boolean;
  Spec:TCommandDefinition;Binder:TCommandBinder;Command:TCliCommand;Token:string;
begin
  Result:=Default(TStartupCommand);Tokens:=TStringList.Create;
  try
    I:=0;Literal:=False;FilePending:=False;
    while I<Arguments.Count do begin
      Token:=Arguments[I];
      if not Literal and not FilePending and ToolkitOption(Token,NeedsValue) then begin
        if NeedsValue then begin
          Inc(I);if I>=Arguments.Count then raise ECliError.Create('Missing value for '+Token);
        end;
      end else begin
        Tokens.Add(Token);
        if Token='--' then Literal:=True;
        if FilePending then FilePending:=False
        else FilePending:=not Literal and SameText(Token,'--file');
      end;
      Inc(I);
    end;
    if Tokens.Count=0 then Exit;
    Token:=LowerCase(Tokens[0]);
    if Token='--version' then begin
      if Tokens.Count<>1 then raise ECliError.Create('Use --version alone');
      Result.Kind:=sckVersion;Exit;
    end;
    if Token='--cli' then begin
      if Tokens.Count<>1 then raise ECliError.Create('Use --cli alone, without a startup command or extra arguments');
      Result.Kind:=sckInteractive;Exit;
    end;
    if (Copy(Token,1,1)='-') and (Token<>'--help') and
      (Tokens.IndexOf('run_tournament')<0) and (Tokens.IndexOf('help')<0) and (Tokens.IndexOf('--cli')<0) then Exit;
    if (Token='--help') or (Token='help') then begin
      if (Tokens.Count>2) or ((Token='--help') and (Tokens.Count<>1)) or
        ((Tokens.Count=2) and not SameText(Tokens[1],'run_tournament')) then
        raise EHelpUsage.Create('Use zgui help run_tournament or zgui --help');
      if Tokens.Count=2 then Result.Kind:=sckTournamentHelp else Result.Kind:=sckHelp;
      Exit;
    end;
    if Token<>'run_tournament' then raise ECliError.Create('Unknown command '+Tokens[0]+'. Use zgui --help');
    Spec:=TCommandDefinition.Create('run_tournament');
    try
      Spec.Arguments.Add(TParameterDefinition.Create('file',True));
      Binder:=TCommandBinder.Create(Spec,bmExecution);
      try
        for I:=1 to Tokens.Count-1 do Binder.Feed(Tokens[I]);
        Binder.FinishTokens;
        { SCU ParseCommand's non-interactive finalization, not just the binder. }
        for Slot:=0 to Binder.Count-1 do if not Binder.Supplied[Slot] then
          if Binder.ParameterAt(Slot).HasDefault then
            Binder.Bind(Slot,Binder.ParameterAt(Slot).DefaultValue,False)
          else if Binder.ParameterAt(Slot).Required then
            raise ECliError.Create(MissingArgumentText(Binder.ParameterAt(Slot).Name,Spec.Name));
        Command:=Binder.CreateCommand;
        try
          if Trim(Command['file'])='' then raise ECliError.Create('Tournament file must not be empty');
          Result.Kind:=sckRunTournament;Result.FileName:=ExpandFileName(Command['file']);
        finally Command.Free;end;
      finally Binder.Free;end;
    finally Spec.Free;end;
  finally Tokens.Free;end;
end;
end.
