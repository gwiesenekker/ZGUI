unit uTournamentGameRecord;
{$mode objfpc}{$H+}
interface
uses FPJSON,uGameTreePdn,uGameInterruption;
type
  TPlayEvent=(peNone,peLaunchFailed,peRetryPending,peRecovered,peRetryFailed,
    peRefereeStop,pePlayError);
  TLaunchRetry = (lrNone,lrScheduled,lrSucceeded,lrFailed);
  TTournamentGameRecord = class
  private
    FInterruption:TGameInterruption;
    FAttempt: Integer;
    FCrashed,FStoppedByReferee:Boolean;
    FLaunchRetry:TLaunchRetry;
    FWhiteEngineKey, FBlackEngineKey: string;
    FPdn: string;
    FCaptureError, FLaunchDiagnostics: string;
    FPlayedResult: string;
    FStartDate: string;
    FStartingFEN: string;
    FManualResult: string;
    FHistory: TJSONArray;
    function CurrentJson: TJSONObject;
  public
    WhiteOptions,BlackOptions:string;
    LaunchOrder:Int64;
    WhiteOriginalId,BlackOriginalId:string;
    PlayEvent:TPlayEvent; // Current play session only.
    constructor Create;
    destructor Destroy; override;
    procedure LoadFromJson(AGame: TJSONObject);
    function ToJson: TJSONObject;
    procedure RecordCaptureFailure(const AResult, AError: string);
    procedure RecordPlayedGame(const APdn, AResult: string);
    procedure OverrideResult(const AResult: string);
    procedure Reschedule;
    function HasRecord: Boolean;
    function EffectiveResult: string;
    function RenderPdn(const ATournamentId, AEvent, ARound, AGameNo,
      AWhite, ABlack, AFen: string): string;
    function RenderGame(AFormat:TGameFileFormat;const ATournamentId,AEvent,ARound,AGameNo,
      AWhite,ABlack,AFen:string):string;
    property StartDate:string read FStartDate write FStartDate;
    property StartingFEN:string read FStartingFEN write FStartingFEN;
    property WhiteEngineKey: string read FWhiteEngineKey write FWhiteEngineKey;
    property BlackEngineKey: string read FBlackEngineKey write FBlackEngineKey;
    property LaunchDiagnostics:string read FLaunchDiagnostics write FLaunchDiagnostics;
    property CaptureError: string read FCaptureError;
    procedure RecordInterruption(const Value:TGameInterruption);
    function Diagnostics:string;
    property Interruption:TGameInterruption read FInterruption;
    property Crashed:Boolean read FCrashed;
    property StoppedByReferee:Boolean read FStoppedByReferee;
    property LaunchRetry:TLaunchRetry read FLaunchRetry write FLaunchRetry;
    property Attempt: Integer read FAttempt;
    property ManualResult: string read FManualResult;
    property PlayedResult: string read FPlayedResult;
  end;
implementation
uses JSONParser,Classes, SysUtils, StrUtils, uDraughtsPdn, uPdnText, uTournamentStorage, uChessTournamentNotation;

constructor TTournamentGameRecord.Create;
begin
  inherited Create;
  FAttempt := 1;
  FHistory := TJSONArray.Create;
end;

destructor TTournamentGameRecord.Destroy;
begin
  FHistory.Free;
  inherited Destroy;
end;

procedure TTournamentGameRecord.RecordInterruption(const Value:TGameInterruption);
begin
  FInterruption:=Value;
  if Value.Kind=ikCrash then FCrashed:=True;
  if Value.Kind=ikRefereeStop then FStoppedByReferee:=True;
end;

function TTournamentGameRecord.Diagnostics:string;
begin
  if FInterruption.Kind=ikCrash then Result:=FInterruption.Diagnostics
  else Result:=FLaunchDiagnostics;
end;

function TTournamentGameRecord.CurrentJson: TJSONObject;
var Info:TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('attempt', FAttempt);
  Result.Add('white_original_id',WhiteOriginalId);
  Result.Add('black_original_id',BlackOriginalId);
  if LaunchOrder>0 then Result.Add('launch_order',LaunchOrder);
  if WhiteOptions<>'' then Result.Add('white_option_hashes',GetJSON(WhiteOptions));
  if BlackOptions<>'' then Result.Add('black_option_hashes',GetJSON(BlackOptions));
  if FInterruption.Kind<>ikNone then begin
    Info:=TJSONObject.Create;
    Result.Add('interruption',Info);
    Info.Add('kind',InterruptionNames[FInterruption.Kind]);
    if FInterruption.Side<>'' then Info.Add('side',FInterruption.Side);
    if FInterruption.EngineKey<>'' then Info.Add('engine_key',FInterruption.EngineKey);
    if FInterruption.Registration<>'' then Info.Add('registration',FInterruption.Registration);
    if FInterruption.ExitStatus<>'' then Info.Add('exit_status',FInterruption.ExitStatus);
    if FInterruption.Diagnostics<>'' then Info.Add('diagnostics',FInterruption.Diagnostics);
  end;
  case FLaunchRetry of
    lrScheduled: Result.Add('launch_retry','scheduled');
    lrSucceeded: Result.Add('launch_retry','succeeded');
    lrFailed: Result.Add('launch_retry','failed');
  end;
  Result.Add('white_engine_key', FWhiteEngineKey);
  Result.Add('black_engine_key', FBlackEngineKey);
  Result.Add('pdn', FPdn);
  if FStartingFEN<>'' then Result.Add('starting_fen',FStartingFEN);
  if FStartDate<>'' then Result.Add('start_date',FStartDate);
  if FLaunchDiagnostics<>'' then Result.Add('launch_diagnostics',FLaunchDiagnostics);
  if FCaptureError <> '' then Result.Add('capture_error', FCaptureError);
  Result.Add('played_result', FPlayedResult);
  Result.Add('manual_result', FManualResult);
end;

function TTournamentGameRecord.ToJson: TJSONObject;
begin
  Result := CurrentJson;
  { These flags belong to the scheduled game across all attempts. }
  if FCrashed then Result.Add('crashed',True);
  if FStoppedByReferee then Result.Add('stopped_by_referee',True);
  Result.Add('history', FHistory.Clone);
end;

procedure TTournamentGameRecord.LoadFromJson(AGame: TJSONObject);
var
  Data,Info: TJSONObject;
  Kind:TInterruptionKind;
  History: TJSONData;
begin
  FWhiteEngineKey := AGame.Get('white_engine_key', '');
  FBlackEngineKey := AGame.Get('black_engine_key', '');
  FStartingFEN := AGame.Get('starting_fen', '');
  Data := TJSONObject(AGame.Find('record'));
  if Data = nil then
  begin
    FPlayedResult := AGame.Get('result', '*');
    if FPlayedResult = '*' then
      FPlayedResult := '';
    if SameText(AGame.Get('reason', ''), 'Manual result') then
    begin
      FManualResult := AGame.Get('result', '*');
      FPlayedResult := '';
    end;
    Exit;
  end;
  WhiteOriginalId:=Data.Get('white_original_id',AGame.Get('white',''));
  BlackOriginalId:=Data.Get('black_original_id',AGame.Get('black',''));
  LaunchOrder:=Data.Get('launch_order',Int64(0));
  if Data.Find('white_option_hashes',Info) then WhiteOptions:=Info.AsJSON;
  if Data.Find('black_option_hashes',Info) then BlackOptions:=Info.AsJSON;
  FWhiteEngineKey := Data.Get('white_engine_key', FWhiteEngineKey);
  FBlackEngineKey := Data.Get('black_engine_key', FBlackEngineKey);
  FCrashed:=Data.Get('crashed',False);
  FStoppedByReferee:=Data.Get('stopped_by_referee',False);
  FInterruption:=Default(TGameInterruption);
  if Data.Find('interruption',Info) then begin
    for Kind in TInterruptionKind do
      if InterruptionNames[Kind]=Info.Get('kind','') then FInterruption.Kind:=Kind;
    FInterruption.Side:=Info.Get('side','');
    FInterruption.EngineKey:=Info.Get('engine_key','');
    FInterruption.Registration:=Info.Get('registration','');
    FInterruption.ExitStatus:=Info.Get('exit_status','');
    FInterruption.Diagnostics:=Info.Get('diagnostics','');
  end;
  FAttempt := Data.Get('attempt', 1);
  case Data.Get('launch_retry','') of
    'scheduled': FLaunchRetry:=lrScheduled;
    'succeeded': FLaunchRetry:=lrSucceeded;
    'failed': FLaunchRetry:=lrFailed;
    else FLaunchRetry:=lrNone;
  end;
  FPdn := Data.Get('pdn', '');FStartDate:=Data.Get('start_date','');
  FStartingFEN:=Data.Get('starting_fen',FStartingFEN);
  FLaunchDiagnostics:=Data.Get('launch_diagnostics','');
  FCaptureError := Data.Get('capture_error', '');
  FPlayedResult := Data.Get('played_result', '');
  FManualResult := Data.Get('manual_result', '');
  History := Data.Find('history');
  if History <> nil then
  begin
    FHistory.Free;
    FHistory := TJSONArray(History.Clone);
  end;
end;

procedure TTournamentGameRecord.RecordPlayedGame(const APdn, AResult: string);
begin
  FPdn := APdn;
  FPlayedResult := AResult;
  if FCaptureError = '' then FManualResult := '';
  FCaptureError := '';
end;

procedure TTournamentGameRecord.RecordCaptureFailure(const AResult, AError: string);
begin
  FPlayedResult := AResult;
  FCaptureError := AError;
end;

procedure TTournamentGameRecord.OverrideResult(const AResult: string);
begin
  if Trim(AResult) = '*' then FManualResult := ''
  else FManualResult := AResult;
end;

procedure TTournamentGameRecord.Reschedule;
begin
  if HasRecord then
    FHistory.Add(CurrentJson);
  WhiteOptions:='';BlackOptions:='';LaunchOrder:=0;
  Inc(FAttempt);
  { A manual replay must neither count as a retry nor erase a past outcome. }
  if FLaunchRetry=lrScheduled then FLaunchRetry:=lrNone;
  PlayEvent:=peNone;
  FInterruption:=Default(TGameInterruption);
  FLaunchDiagnostics:='';
  FCaptureError := '';FStartDate:='';
  FPdn := '';
  FPlayedResult := '';
  FManualResult := '';
end;

function TTournamentGameRecord.HasRecord: Boolean;
begin
  Result := (FPdn <> '') or (FPlayedResult <> '') or (FManualResult <> '') or (FCaptureError <> '');
end;

function TTournamentGameRecord.EffectiveResult: string;
begin
  Result := FManualResult;
  if Result = '' then
    Result := FPlayedResult;
  if Result = '' then
    Result := '*';
end;

function TTournamentGameRecord.RenderGame(AFormat:TGameFileFormat;const ATournamentId,AEvent,ARound,AGameNo,
  AWhite,ABlack,AFen:string):string;
begin
 if AFormat=gffPdn then Exit(RenderPdn(ATournamentId,AEvent,ARound,AGameNo,AWhite,ABlack,AFen));
 Result:='';if not HasRecord then Exit;
 Result:=RenderChessTournamentGame(FPdn,FPlayedResult,EffectiveResult,FManualResult,FCaptureError,
  FStartDate,ATournamentId,AEvent,ARound,AGameNo,IntToStr(FAttempt),AWhite,ABlack,AFen);
end;
function TTournamentGameRecord.RenderPdn(const ATournamentId, AEvent, ARound,
  AGameNo, AWhite, ABlack, AFen: string): string;
var
  Lines, Headers: TStringList;
  Output: TStringStream;
  I, FirstMoveLine: Integer;
  MovesText, OldResult, NewResult: string;

  procedure SetTag(const AName, AValue: string);
  var
    J: Integer;
  begin
    for J := Headers.Count - 1 downto 0 do
      if StartsText('[' + AName + ' ', Trim(Headers[J])) then
        Headers.Delete(J);
    Headers.Add(TournamentPdnTag(AName, AValue));
  end;
begin
  Result := '';
  if not HasRecord then
    Exit;
  Lines := TStringList.Create;
  Headers := TStringList.Create;
  Output := TStringStream.Create('');
  try
    Lines.Text := FPdn;
    FirstMoveLine := 0;
    while (FirstMoveLine < Lines.Count) and
      StartsText('[', Trim(Lines[FirstMoveLine])) do
    begin
      Headers.Add(Lines[FirstMoveLine]);
      Inc(FirstMoveLine);
    end;
    if FPdn = '' then
    begin
      SetTag('White', AWhite);
      SetTag('Black', ABlack);
      SetTag('FEN', AFen);
      SetTag('RecordSource', 'standings');
    end;
    if FCaptureError <> '' then
    begin SetTag('RecordSource', 'capture-failed'); SetTag('CaptureError', FCaptureError); end;
    SetTag('Event', AEvent);
    SetTag('TournamentId', ATournamentId);
    SetTag('Round', ARound);
    SetTag('GameNo', AGameNo);
    SetTag('Attempt', IntToStr(FAttempt));
    NewResult := PdnExportResult(EffectiveResult);
    SetTag('Result', NewResult);
    if FManualResult <> '' then
    begin
      SetTag('ResultSource', 'manual');
      if FPlayedResult <> '' then
        SetTag('PlayedResult', FPlayedResult);
    end
    else if FPdn = '' then
      SetTag('ResultSource', 'standings')
    else
      SetTag('ResultSource', 'played');
    for I := FirstMoveLine to Lines.Count - 1 do
      Output.WriteString(Lines[I] + LineEnding);
    MovesText := Trim(Output.DataString);
    OldResult := PdnExportResult(FPlayedResult);
    // The generated tree export ends with its result token when it is known.
    if (FPlayedResult <> '') and EndsText(OldResult, MovesText) and
      ((Length(MovesText) = Length(OldResult)) or
       (MovesText[Length(MovesText) - Length(OldResult)] in [' ', #9, #10, #13])) then
      MovesText := TrimRight(Copy(MovesText, 1, Length(MovesText) - Length(OldResult)));
    if MovesText <> '' then
      MovesText += ' ';
    MovesText += NewResult;
    Result := Headers.Text + LineEnding + MovesText + LineEnding;
  finally
    Output.Free;
    Headers.Free;
    Lines.Free;
  end;
end;
end.
