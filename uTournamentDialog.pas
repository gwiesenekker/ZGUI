unit uTournamentDialog;

{$mode objfpc}{$H+}

interface

uses
  SHA1, uTournamentDatabase, uTournamentWriter, uTournamentConcurrency, uTournamentEvents, uGameInterruption, uLogMenu, uPreferences, FPJSON,uEngineInstances,uTimeForfeit, uTournamentFileLocks,uSprt,uSprtPanel,uTournamentPairResults,
  CheckLst, uGuiLayout, Classes, Contnrs, Controls, ExtCtrls, Forms, Grids, StdCtrls, SysUtils,
  Menus, Types, uEngineRegistry, uGameSetupTypes, uTournamentGameRecord,
  uGameGuiProfile,uGamePosition,uGameOrchestrator;

const RefereeStopText='Referee stopped tournament';
      LogLabels:array[TLogSeverity] of string=('INFO','WARNING','ERROR');
type
  TTournamentRunningGame = class
  public
    Active,RefereeStop,LaunchObserved:Boolean;
    PendingCapture: Boolean;
    CaptureError: string;
    GameId: Integer;
    Row: Integer;
  end;

  TTournamentContextEvent=procedure(Sender:TObject;Variant:TGameVariant;const FileName:string) of object;
  TTournamentTargetsEvent=procedure(Sender:TObject;const JsonFile,Publication,Identity:string) of object;
  TTournamentMatchSettings=record
    Engine1Key,Engine2Key,Name,Ballot:string;
    HasTime,HasMoves,HasIncrement,HasConcurrency:Boolean;
    ShuffleOpeningPairs,DisableAdaptiveConcurrency:Boolean;
    Seconds,Increment:Double;
    Moves,Concurrency,FixedDepth,DepthTimeoutSeconds:Integer;
    TimeForfeit:TTimeForfeitSettings;
    HasTimeForfeit:Boolean;
  end;
  TTournamentRecordView=record
    Variant:TGameVariant;
    Key,Title,GameText,StartingFEN,ResultText,Reason:string;
    TimeControl:TTimeControl;
    FixedDepth:Integer;
  end;
  TTournamentOpenRecordEvent=procedure(Sender:TObject;const View:TTournamentRecordView) of object;
  TTournamentStartResult = (tsrStarted, tsrAlreadyRunning, tsrNothingEligible, tsrCancelled, tsrFailed);

  TTournamentStartGameEvent = procedure(Sender: TObject; const ASetup: TGameSetup;
    const ATitlePrefix: string; out AGame: TObject) of object;
  TTournamentSelectGameEvent = procedure(Sender: TObject; AGame: TObject) of object;

  TTournamentDialog = class(TGuiLayoutForm)
  private
    FInstances:TEngineInstancePreparation;
    FLastEngineWait:string;
    FInstanceGenerations,FInstanceError:string;
    FInstanceEvidenceAmended:Boolean;
    function PrepareInstances:Boolean;
    procedure ReleaseIdleInstances;
  private
    FSprt:TSprtPanel;
    FSprtKey,FSprtError:string;
    FSprtReport:TSprtReport;
    FSprtAmended,FMixedOptions:Boolean;
    function ComparisonRows:TComparisonRows;
    procedure RefreshSprt;
    procedure SprtChanged(Sender:TObject);
    procedure NoteSprtStarted;
    function HasStartedPlay:Boolean;
  private
    FOnContextRequested:TTournamentContextEvent;
    FOnTargets:TTournamentTargetsEvent;
    FOnTitleChanged:TNotifyEvent;
    FCloseStopped:Boolean;
    FGameCombo:TComboBox;
    FTimeForfeitCombo:TComboBox;
    FAdjudicationTime,FAdjudicationThreshold:TEdit;
    function ReadForfeit(ForStorage:Boolean=False):TTimeForfeitSettings;
    procedure SetForfeit(const S:TTimeForfeitSettings);
    function ForfeitEngine:TExternalEngineDefinition;
    procedure ForfeitChanged(Sender:TObject);
    procedure NameChanged(Sender:TObject);
    function GetTournamentName:string;
    function LogFileName:string;
    procedure SetTournamentName(const Value:string);
    procedure GameContextChanged(Sender:TObject);
    procedure StartingFENChanged(Sender:TObject);
  private
    FVariant:TGameVariant;
    FProfile:TGameGuiProfile;
    FAcceptedTournamentSignature: string;
    FLoadedForfeit:TTimeForfeitSettings;
    FInitialSettingsSignature, FSavedSettingsSignature: string;
    FBlackEngines: TStringList;
    FClosing, FShutdownFinalized: Boolean;
    FCrossTableGrid: TStringGrid;
    FCrossTableWidthsInitialized:Boolean;
    FEngineCheckList: TCheckListBox;
    FReservedInstallations: TStringList;
    FRegistry: IEngineRegistryView;
    FEngines: TExternalEngineList;
    FFileName: string;
    FChangedRows,FCompletedRows:array of Integer;
    FSavedEvents:Integer;
    FPublicationContext:TSHA1Context;
    FPublicationSize:Int64;
    FPublicationStamp:LongInt;
    FPublicationPath,FPlannedText,FPreviousHash:string;
    FPlannedAppend,FPlannedReplace:Boolean;
    FPdnFileName: string;
    FPdnFileOwned: Boolean;
    FPdnPublishedHash: string;
    FVerifiedPdnFingerprint: string;
    FStorageNotice: string;
    FTournamentId: string;
    FStorageError, FLastSaveFailure: string;
    FGrid: TStringGrid;
    FConcurrentGamesEdit: TEdit;
    FAdaptive: TCheckBox;
    FEffective: TLabel;
    FConcurrency: TTournamentConcurrency;
    FIncrementEdit: TEdit;
    FIncrementModeCombo: TComboBox;
    FEventLog:TFilteredLog;
    FOnEditEngines: TNotifyEvent;
    FLogEntries:TLogEvents;
    FSaveTimer:TTimer;
    FLogDirty,FLaunchPending:Boolean;
    FLogSaveError:string;
    FRetryPass:Boolean;
    FLogSplitter:TSplitter;
    FLogPanel:TGuiCompositePanel;
    FInvalidationPanel: TPanel;
    FLoadingTournament: Boolean;
    FReadOnly:Boolean;
    FFileLocks: TTournamentFileLocks;
    FNextLaunchTick: QWord;
    FStaggerPublished: Boolean;
    FMinutesEdit: TEdit; // Quantity in the selected display unit.
    FTimeUnitCombo: TComboBox;
    FStopButton: TButton;
    FRefereeStopPending: Boolean;
    FMovesEdit: TEdit;
    FDepthEdit,FDepthTimeoutEdit: TEdit;
    FOnSelectGame: TTournamentSelectGameEvent;
    FOnOpenRecord:TTournamentOpenRecordEvent;
    procedure PairingGridDblClick(Sender:TObject);
    function HistoryKey(Row:Integer):string;
  private
    FOnStartGame: TTournamentStartGameEvent;
    FWriter: TTournamentWriter;
    FWriterTimer: TTimer;
    FDeferredResult, FDeferredLaunch, FDeferredLog, FWritingLog: Boolean;
    FBeforeWriteHash:string;
    FBeforeWriteOwned:Boolean;
    function WritePending:Boolean;
    procedure FinishWrite(Wait:Boolean);
    procedure WriterTick(Sender:TObject);
    procedure StorageFailed(const Problem:string);
    procedure LogSaveFailed(const Problem:string);
    procedure SubmitWrite(Job:TTournamentWrite;Async:Boolean);
  private
    FRoundRobinGroup: TRadioGroup;
    {$IFDEF GWDGUI_NONINTERACTIVE_TEST}FTestSnapshotWrites,FTestPublicationWrites:Integer;{$ENDIF}
    FRunning: Boolean;
    FRunningGames: TList;
    FGameRecords: TObjectList;
    FLegacyPdnFileName: string;
    FDiagnosticsItem:TMenuItem;
    FStartStopButton: TButton;
    FStartingFENEdit: TEdit;
    FBallotPositions:TStringList;
    FBallotFileName:string;
    FShuffleOpeningPairs:TCheckBox;
    FBallotPathEdit:TEdit;
    FBallotCountLabel:TLabel;
    FBallotBrowseButton,FBallotClearButton:TButton;
    FTimer: TTimer;
    FTournamentNameEdit: TEdit;
    FWhiteEngines: TStringList;
    procedure BrowseBallotClick(Sender:TObject);
    procedure ClearBallotClick(Sender:TObject);
    procedure UpdateBallotControls;
    function StartingFENForRow(ARow:Integer):string;
    function DepthSelected:Boolean;
    function ReadDepth:Integer;
    function ReadDepthTimeout:Integer;
    procedure DepthChanged(Sender:TObject);
    procedure UpdateDepthControls;
    function ReadSettings(CheckForfeit:Boolean=True):TTimeControl;
    function GameFileExtension:string;
    procedure AddLabelledEdit(AParent: TWinControl; const ACaption: string;
      AEdit: TEdit; var ATop: Integer);
    procedure AdjustPairingGridColumnWidths;
    procedure ApplyInvalidatingChange(Sender: TObject);
    function GameRecord(ARow: Integer): TTournamentGameRecord;
    procedure CaptureGameOptions(Row:Integer; AGame:TObject);
    procedure CaptureTournamentGame(ARunningGame: TTournamentRunningGame;
      AGame: TObject);
    procedure MarkChanged(Row:Integer;Completed:Boolean=False);
    function RenderRow(Row:Integer):string;
    function AppendResults:Boolean;
    function ReserveTournamentPath(const Base:string):string;
    procedure WriteCurrentGames(Output:TStringStream);
    procedure PlanPublication;
    procedure SaveWithPublication(LaunchOnly,Delta,Async:Boolean);
    procedure ExportClick(Sender:TObject);
    procedure ClearPairingsClick(Sender: TObject);
    procedure ClearStaleRunningReasons;
    procedure AutoSaveTournament(LaunchOnly:Boolean=False;Delta:Boolean=False;Async:Boolean=False);
    procedure NoteSuccessfulSave;
    procedure SaveTournamentSnapshot(const AFileName: string;Delta,Async:Boolean);
    procedure EnsureStoragePaths;
    function StartNewTournamentStorage: Boolean;
    procedure ClearTournamentGameRefs;
    procedure CollectPairingRows(AWhiteEngines, ABlackEngines,
      AResults: TStrings);
    procedure CollectRoundRows(ARounds: TStrings);
    procedure CollectSelectedEngines(AEngines: TStrings);
    procedure ConfigurePairingGridColumns;
    procedure CreatePairingClick(Sender: TObject);
    function DisplayNameForEngine(AEngine: TExternalEngineDefinition): string;
    function EngineByDisplayName(const AName: string): TExternalEngineDefinition;
    function EngineKeyForName(const AName: string): string;
    function EngineForRow(ARow: Integer; White: Boolean): TExternalEngineDefinition;
    function ActiveRunningGameCount: Integer;
    function FindNextUnplayedRow: Integer;
    function FindTournamentGameByRow(ARow: Integer): TTournamentRunningGame;
    function HasNonByeResults: Boolean;
    function MaxConcurrentGames: Integer;
    procedure ConcurrencyChanged(Sender: TObject);
    procedure ResetConcurrency;
    procedure UpdateEffectiveLimit;
    procedure ReportConcurrencyChange(Change: TConcurrencyChange; PriorLimit: Integer);
    procedure ObserveLaunch(Running: TTournamentRunningGame; Game: TObject);
    procedure HighlightRow(ARow: Integer);
    procedure InvalidateTournamentResults(Sender: TObject);
    function IsRowRunning(ARow: Integer): Boolean;
    function IsRowStartable(ARow: Integer; ABusyEngineKeys: TStrings): Boolean;
    procedure LoadClick(Sender: TObject);
    function PendingInvalidatingChange: Boolean;
    procedure PairingGridDrawCell(Sender: TObject; ACol, ARow: Integer;
      Rect: TRect; State: TGridDrawState);
    procedure PairingGridMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure PopulateEngines(const View: IEngineRegistryView);
    procedure RefreshParticipantLabels;
    procedure RefreshRegistrations;
    procedure RevertInvalidatingChange(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure SetSelectedResultClick(Sender: TObject);
    procedure StartStopClick(Sender: TObject);
    procedure PairingPopupOpen(Sender:TObject);
    procedure ShowLaunchDiagnostics(Sender:TObject);
    procedure RefereeStopClick(Sender: TObject);
    procedure StartPendingGames;
    procedure LeaveEngineQueue;
    procedure ClearPendingSave;
    procedure FlushPendingSave(Async:Boolean=False);
    procedure SaveTimerTick(Sender:TObject);
    procedure FinishRefereeStop;
    procedure EditEnginesClick(Sender: TObject);
    procedure ToggleLogFilter(Sender:TObject);
    procedure AppendVisibleEvent(const Entry:TLogEvent);
    procedure RefreshLog;
    procedure LogEvent(const AText:string;Severity:TLogSeverity=lsNormal);
    procedure LogResult(Row:Integer;ClosedByUser:Boolean=False);
    procedure RescheduleRow(Row:Integer);
    function LaunchRetryPending(Row:Integer):Boolean;
    function ScheduleLaunchRetries(LatestRound:Integer):Boolean;
    procedure SummarizePlay;
    procedure SizeLog;
    procedure StartFailure(ARow: Integer; const AReason: string);
    procedure StopRunningGames(ByReferee:Boolean=False);
    procedure TimerTick(Sender: TObject);
    function TournamentSignature: string;
    function SettingsSignature: string;
    function PersistenceError(IncludeLog:Boolean):string;
    function PlayIdle:Boolean;
    function Finalized(const SaveError:string):Boolean;
    procedure UpdateButtons;
    procedure UpdateCrossTable;
  protected
    function CaptureGamePdn(AGame: TObject): string; virtual;
  public
    function ConfirmSharedExecutables(CommandMode:Boolean=False;AllowShared:Boolean=False):Boolean;
    procedure ConfigureNewTournament(const Settings:TTournamentMatchSettings);
    function CreatePairing(out AMessage:string;CommandMode:Boolean=False):Boolean;
    function MatchSnapshot(const Engine1Key,Engine2Key:string;IncludePairs:Boolean=False):TJSONObject;
    function PrepareCliShutdown(out Problem:string):Boolean;
    function AbandonUnpublished:Boolean;
    procedure StopTournament;
    function SprtSnapshot:TJSONObject;
    function EventLogSnapshot:TJSONArray;
    function StartTournament(out AMessage:string;CommandMode:Boolean=False;
      AllowShared:Boolean=False):TTournamentStartResult;
    {$IFDEF MSWINDOWS}
    procedure RefreshLayout; override;
    {$ENDIF}
    procedure MeasureLayout; override;
    procedure LoadBallotFromFile(const FileName:string);
    procedure ClearOpeningBallot;
    procedure ResetForVariant(AVariant:TGameVariant);
    procedure LoadTournamentFromFile(const AFileName: string);
    procedure SaveTournamentToFile(const AFileName: string);
    procedure ExportTournament(const Path,Kind:string);
    procedure SetSelectedResult(const AResultText: string);
    function GameSetupForRow(ARow: Integer; out ASetup: TGameSetup): Boolean;
    procedure RescheduleSelectedGame(Sender: TObject);
    function PdnFileName: string;
    property SaveFileName: string read FFileName;
    property StorageError: string read FStorageError;
    property ReadOnly:Boolean read FReadOnly;
    procedure ReloadLogAppearance;
    procedure BeginShutdown;
    constructor Create(AOwner:TComponent;AVariant:TGameVariant); reintroduce;
    procedure RefreshUnpairedEngines;
    procedure AddEditEnginesAction(Handler: TNotifyEvent);
    property Variant:TGameVariant read FVariant;
    destructor Destroy; override;
    {$IFDEF GWDGUI_NONINTERACTIVE_TEST}property TestSnapshotWrites:Integer read FTestSnapshotWrites;
    property TestPublicationWrites:Integer read FTestPublicationWrites;
    var TestBeforeAppend: TNotifyEvent;
    TestFirstTimestamp:string;
    procedure TestDrainWrites;
    property TestWritePending:Boolean read WritePending;
    {$ENDIF}
    procedure GameStopped(AGame: TObject;SaveNow:Boolean=True);
    procedure GameRemoved(AGame: TObject);
    procedure RegisterRunningGame(ARow: Integer; AGame: TObject);
    procedure AcceptInitialSettings;
    function HasTournamentData: Boolean;
    function IsRunning: Boolean;
    function UsesEngineInstallation(Engine:TExternalEngineDefinition):Boolean;
    function SaveTournamentWithDialog: Boolean;
    function ChooseSaveFileName(out FileName:string):Boolean;
    procedure StopForClose;
    function DrainClose:Boolean;
    property TournamentName:string read GetTournamentName write SetTournamentName;
    property TournamentIdentity:string read FTournamentId;
    property PublicationFileName:string read FPdnFileName;
    property OnTargets:TTournamentTargetsEvent read FOnTargets write FOnTargets;
    property OnTitleChanged:TNotifyEvent read FOnTitleChanged write FOnTitleChanged;
    property OnContextRequested:TTournamentContextEvent read FOnContextRequested write FOnContextRequested;
    property OnOpenRecord:TTournamentOpenRecordEvent read FOnOpenRecord write FOnOpenRecord;
    property OnSelectGame: TTournamentSelectGameEvent read FOnSelectGame write FOnSelectGame;
    property OnStartGame: TTournamentStartGameEvent read FOnStartGame write FOnStartGame;
  end;

implementation

uses uEngineInstallation,
  uGameDocumentContext, Dialogs, Graphics, JSONParser, Math, LazFileUtils,
  uGuiDialogs, uMainForm, uRunningGame, uTournamentGridModel, uTournamentModel,
  uTournamentPairing, uTournamentResults, uTournamentTypes, uTournamentStorage,
  uAtomicFile, uTournamentBallot, uGameTreePdn, uDraughtsPdn, LazLoggerBase, uTournamentEngineQueue;

procedure DrawGridText(AGrid: TStringGrid; ACol, ARow: Integer;
  const ARect: TRect);
var
  TextRect: TRect;
begin
  AGrid.Canvas.FillRect(ARect);
  TextRect := ARect;
  InflateRect(TextRect, -4, -2);
  AGrid.Canvas.TextRect(TextRect, TextRect.Left,
    TextRect.Top + Max(0, (TextRect.Height -
    AGrid.Canvas.TextHeight(AGrid.Cells[ACol, ARow])) div 2),
    AGrid.Cells[ACol, ARow]);
end;

type TTournamentRowState=(rsOther,rsRunning,rsStopping,rsWaiting,rsPreparing,rsClosed);
const RunningText='Running';
      StoppingText='Stopping';
      WaitingPrefix='Waiting for engine ';
      AllocationText=WaitingPrefix+'allocation';
      PreparingPrefix='Preparing engine instances';
      ClosedText='Stopped: tournament closed';
      InstanceFailurePrefix='Instance preparation failed: ';

function IsPreparingInstances(const Reason:string):Boolean;
begin Result:=Pos(PreparingPrefix,Reason)=1;end;

// The grid and saved tournaments share the same Reason column.
function TournamentRowState(const Reason:string):TTournamentRowState;
begin
  if SameText(Trim(Reason),RunningText) then Exit(rsRunning);
  if SameText(Trim(Reason),StoppingText) then Exit(rsStopping);
  if SameText(Trim(Reason),ClosedText) then Exit(rsClosed);
  if IsPreparingInstances(Reason) then Exit(rsPreparing);
  if (Pos(WaitingPrefix,Reason)=1) or SameText(Trim(Reason),'Waiting for a free engine') then Exit(rsWaiting);
  Result:=rsOther;
end;

function TournamentReasonIsTransient(const AReason: string): Boolean;
begin
  Result:=TournamentRowState(AReason)<>rsOther;
end;

const
  TournamentLaunchStaggerMs = 1000;
  LogSaveDelayMs = 750;
  LaunchSaveDelayMs = 3000;

function TournamentEngineEndText(AGame:TRunningGame):string;
var Reason,Actor,Code:string;
begin
  Reason:=AGame.EngineEndReasonText;Actor:=AGame.EngineEndActorText;
  Code:=AGame.EngineEndCodeText;
  if Reason='' then Reason:=AGame.GameEndReasonText;
  if Reason='' then Reason:='Engine ended game';
  Reason:=UpperCase(Copy(Reason,1,1))+Copy(Reason,2,MaxInt);Result:=Reason;
  if Actor<>'' then begin
    if SameText(Reason,'Draw claimed') then Result:=Actor+' claimed draw'
    else if SameText(Reason,'Win claimed') then Result:=Actor+' claimed win'
    else if SameText(Reason,'Resigned') then Result:=Actor+' resigned'
    else if Copy(Reason,1,Length('Engine ended game'))='Engine ended game' then
      Result:=Actor+' ended game'+Copy(Reason,Length('Engine ended game')+1,MaxInt)
    else Result:=Actor+': '+Reason;
  end;
  if (Code<>'') and (Pos(Code,Result)=0) then Result+=' ('+Code+')';
end;

function TournamentRuleEndText(const AReason:string):string;
var Reason:string;
begin
  Reason:=Trim(AReason);
  if (Pos(AdjudicatorPrefix,Reason)=1) or (Pos('Annotator ',Reason)=1) or
    (Pos(AdjudicationFailureText,Reason)=1) then
    Result:=Reason
  else if Copy(LowerCase(Reason),1,8)='draw by ' then
    Result:='Orchestrator declared '+LowerCase(Copy(Reason,1,1))+Copy(Reason,2,MaxInt)
  else if SameText(Reason,'stalemate') then Result:='Orchestrator declared draw by stalemate'
  else if SameText(Reason,'checkmate') then Result:='Orchestrator declared checkmate'
  else Result:='Orchestrator: '+UpperCase(Copy(Reason,1,1))+Copy(Reason,2,MaxInt);
end;

const RefereePrefix='Referee declared ';
      // Also recognise older saved descriptions when editing a result.
      RefereePrefixes:array[0..2] of string=(RefereePrefix,'Referee set result to ','Operator set result to ');
function TournamentPlayedReason(const AReason:string):string;
var P:Integer;Prefix:string;
begin
  Result:=Trim(AReason);
  if SameText(Result,'Manual result') then Exit('');
  for Prefix in RefereePrefixes do begin
    if Pos(Prefix,Result)=1 then Exit('');
    P:=Pos('. '+Prefix,Result);
    if P>0 then Exit(Copy(Result,1,P-1));
  end;
end;

function TournamentRefereeReason(const AReason,AResult:string;AFormat:TGameFileFormat):string;
begin
  Result:=TournamentPlayedReason(AReason);
  if Result<>'' then Result+='. ';
  case ParseTournamentResult(AResult,AFormat) of
    trWhiteWin:Result+=RefereePrefix+'win for White';
    trBlackWin:Result+=RefereePrefix+'win for Black';
    trDraw:Result+=RefereePrefix+'draw';
  else Result+=RefereePrefix+'unfinished game';end;
end;

procedure ApplyTournamentGameResultToRow(AGrid: TStringGrid; ARow: Integer;
  AGame: TRunningGame; AFormat:TGameFileFormat);
var
  ResultText: string;
begin
  if (AGrid = nil) or (AGame = nil) or (ARow <= 0) or
    (ARow >= AGrid.RowCount) then
    Exit;

  ResultText := AGame.ResultText;
  AGrid.Cells[TournamentColResult, ARow] := ResultText;
  if AGame.Interruption.Kind=ikCrash then
    AGrid.Cells[TournamentColReason,ARow]:=AGame.Interruption.Registration+' ('+
      AGame.Interruption.Side+') process exited: '+AGame.Interruption.ExitStatus
  else if AGame.State = gosError then
    AGrid.Cells[TournamentColReason, ARow] := AGame.LastErrorText
  else if (AGame.EngineEndReasonText <> '') or (AGame.EngineEndActorText<>'') or
    (AGame.EngineEndCodeText<>'') then
    AGrid.Cells[TournamentColReason, ARow] := TournamentEngineEndText(AGame)
  else if AGame.GameEndReasonText<>'' then
    AGrid.Cells[TournamentColReason, ARow] := TournamentRuleEndText(AGame.GameEndReasonText)
  else if ResultText = '*' then
    AGrid.Cells[TournamentColReason, ARow] := 'Unknown result'
  else if ParseTournamentResult(ResultText,AFormat)=trDraw then
    AGrid.Cells[TournamentColReason, ARow] := 'Draw'
  else
    AGrid.Cells[TournamentColReason, ARow] := 'Game finished';
end;

function TournamentRunningGameFor(AOwner: TComponent;
  ARunningGame: TTournamentRunningGame): TRunningGame;
begin
  Result := nil;
  if (ARunningGame = nil) or not (AOwner is TMainForm) then
    Exit;
  Result := TMainForm(AOwner).FindGameById(ARunningGame.GameId);
end;

function SafeFileNameText(const AText: string): string;
var
  I: Integer;
begin
  Result := Trim(AText);
  if Result = '' then
    Result := 'Tournament';
  for I := 1 to Length(Result) do
    if Result[I] in ['/', '\', ':', '*', '?', '"', '<', '>', '|'] then
      Result[I] := '_';
end;

function TournamentLabel(AOwner:TComponent;const Text:string):TLabel;
begin Result:=TLabel.Create(AOwner);Result.Caption:=Text;end;

constructor TTournamentDialog.Create(AOwner:TComponent;AVariant:TGameVariant);
var
  ButtonPanel: TPanel;
  ContentPanel: TPanel;
  CreateButton: TButton;
  ClearButton: TButton;
  CrossTablePanel: TPanel;
  EnginePanel: TPanel;
  GridPanel: TPanel;
  LabelControl: TLabel;
  LoadButton: TButton;
  PairingPanel: TPanel;
  PairingPopup: TPopupMenu;
  PanelButton: TButton;
  PanelLabel: TLabel;
  PopupItem: TMenuItem;
  SaveButton: TButton;
  Splitter: TSplitter;
  TopPos: Integer;
  Id: TGUID;
  GameIndex:Integer;
  NameLabel,FenLabel,MovesLabel,MinutesLabel,IncrementLabel,ConcurrentLabel,TimeLabel:TLabel;
  SettingsColumn,FenRow,PairingActions:TPanel;
begin
  inherited Create(AOwner);
  DisableAlign;
  try
  if AVariant=nil then raise EGamePositionError.Create('Missing dialog game variant');
  FVariant:=AVariant;
  FProfile:=GameGuiProfileFor(FVariant);
  if CreateGUID(Id) <> 0 then
    raise EInOutError.Create('Could not create a tournament identity');
  FTournamentId := GUIDToString(Id);

  Caption := 'Tournament';
  Position := poDesigned;
  Width := 980;
  Height := 720;
  Constraints.MinWidth := 760;
  Constraints.MinHeight := 520;

  FWhiteEngines := TStringList.Create;
  FBlackEngines := TStringList.Create;
  FRunningGames := TList.Create;
  FGameRecords := TObjectList.Create(True);
  FBallotPositions:=TStringList.Create;


  ButtonPanel := TGuiLayoutPanel.Create(Self);
  ButtonPanel.Parent := Self;
  ButtonPanel.Align := alTop;
  ButtonPanel.Height := 180;
  ButtonPanel.BevelOuter := bvNone;
  ButtonPanel.BorderSpacing.Around := 8;

  TopPos := 4;
  FTournamentNameEdit := TEdit.Create(Self);
  FTournamentNameEdit.Name := 'TournamentName';
  FTournamentNameEdit.OnChange:=@NameChanged;
  FTournamentNameEdit.Text := 'Tournament';
  AddLabelledEdit(ButtonPanel, 'Tournament name', FTournamentNameEdit, TopPos);

  FStartingFENEdit := TEdit.Create(Self);
  FStartingFENEdit.Name := 'TournamentStartingFEN';
  FStartingFENEdit.Text := FVariant.DefaultStartingFEN;
  FStartingFENEdit.OnChange := @StartingFENChanged;
  AddLabelledEdit(ButtonPanel, 'Starting FEN', FStartingFENEdit, TopPos);

  FMovesEdit := TGuiNumberEdit.Create(Self);
  TGuiNumberEdit(FMovesEdit).WidthSample:='999';
  FMovesEdit.Name:='TournamentMoves';FMovesEdit.Text := IntToStr(FProfile.DefaultClock.MovesPerPeriod);
  FMovesEdit.OnChange := @InvalidateTournamentResults;
  FMovesEdit.SetBounds(0, 132, 86, 24);
  FMovesEdit.Parent := ButtonPanel;
  LabelControl := TLabel.Create(Self);
  LabelControl.Parent := ButtonPanel;
  LabelControl.SetBounds(0, 114, 86, 18);
  LabelControl.Caption := 'moves in';MovesLabel:=LabelControl;

  FMinutesEdit := TGuiNumberEdit.Create(Self);
  TGuiNumberEdit(FMinutesEdit).WidthSample:='999.99';
  FMinutesEdit.Name:='TournamentMinutes';FMinutesEdit.Text := FloatToStr(FProfile.DefaultClock.MinutesPerPeriod);
  FMinutesEdit.OnChange := @InvalidateTournamentResults;
  FMinutesEdit.SetBounds(96, 132, 86, 24);
  FMinutesEdit.Parent := ButtonPanel;
  LabelControl := TLabel.Create(Self);
  LabelControl.Parent := ButtonPanel;
  LabelControl.SetBounds(96, 114, 86, 18);
  LabelControl.Caption := 'with';MinutesLabel:=LabelControl;

  FIncrementEdit := TGuiNumberEdit.Create(Self);
  TGuiNumberEdit(FIncrementEdit).WidthSample:='999.99';
  FIncrementEdit.Name:='TournamentIncrement';FIncrementEdit.Text := FloatToStr(FProfile.DefaultClock.IncrementSeconds);
  FIncrementEdit.OnChange := @InvalidateTournamentResults;
  FIncrementEdit.SetBounds(192, 132, 86, 24);
  FIncrementEdit.Parent := ButtonPanel;
  LabelControl := TLabel.Create(Self);
  LabelControl.Parent := ButtonPanel;
  LabelControl.SetBounds(192, 114, 86, 18);
  LabelControl.Caption := 'second increment';IncrementLabel:=LabelControl;

  FDepthEdit:=TGuiNumberEdit.Create(Self);
  FDepthEdit.Name:='TournamentFixedDepth';
  FDepthEdit.Text:='';
  TGuiNumberEdit(FDepthEdit).WidthSample:='999';
  FDepthEdit.Parent:=ButtonPanel;
  FDepthEdit.OnChange:=@DepthChanged;
  FDepthTimeoutEdit:=TGuiNumberEdit.Create(Self);
  FDepthTimeoutEdit.Name:='TournamentFixedDepthTimeout';
  FDepthTimeoutEdit.Text:='0';
  TGuiNumberEdit(FDepthTimeoutEdit).WidthSample:='9999';
  FDepthTimeoutEdit.Parent:=ButtonPanel;
  FDepthTimeoutEdit.Hint:='Maximum seconds per fixed-depth search. Zero means no timeout.';
  FDepthTimeoutEdit.ShowHint:=True;
  FDepthTimeoutEdit.OnChange:=@DepthChanged;
  TimeLabel:=TLabel.Create(Self);TimeLabel.Caption:='Time control:';
  TimeLabel.Name:='TournamentTimeControlLabel';TimeLabel.Parent:=ButtonPanel;
  FTimeUnitCombo:=TComboBox.Create(Self);FTimeUnitCombo.Parent:=ButtonPanel;
  FTimeUnitCombo.Name:='TournamentTimeUnit';FTimeUnitCombo.Style:=csDropDownList;
  FTimeUnitCombo.Items.Add('minutes');FTimeUnitCombo.Items.Add('seconds');
  FTimeUnitCombo.ItemIndex:=0;FTimeUnitCombo.OnChange:=@InvalidateTournamentResults;

  FIncrementModeCombo := TComboBox.Create(Self);
  FIncrementModeCombo.Name:='TournamentIncrementMode';
  FIncrementModeCombo.Parent := ButtonPanel;
  FIncrementModeCombo.SetBounds(288, 132, 140, 24);
  FIncrementModeCombo.Style := csDropDownList;
  FIncrementModeCombo.Items.Add('From start');
  FIncrementModeCombo.Items.Add('After move limit');
  FIncrementModeCombo.ItemIndex := 0;
  FIncrementModeCombo.OnChange := @InvalidateTournamentResults;

  FConcurrentGamesEdit := TGuiNumberEdit.Create(Self);
  TGuiNumberEdit(FConcurrentGamesEdit).WidthSample:='999';
  FConcurrentGamesEdit.Name:='TournamentConcurrentGames';FConcurrentGamesEdit.Text := '1';
  FConcurrentGamesEdit.SetBounds(640, 98, 120, 24);
  FConcurrentGamesEdit.Parent := ButtonPanel;
  FAdaptive:=TCheckBox.Create(Self);
  FAdaptive.Name:='TournamentAdaptiveConcurrency';
  FAdaptive.Caption:='Adaptive';
  FAdaptive.Checked:=True;
  FAdaptive.ShowHint:=True;
  FAdaptive.Hint:='Reduce concurrency after repeated launch failures and increase it again after successful launches.';
  FEffective:=TournamentLabel(Self,'Effective: 1');
  FEffective.Name:='TournamentEffectiveConcurrency';
  FConcurrentGamesEdit.OnChange:=@ConcurrencyChanged;
  FAdaptive.OnChange:=@ConcurrencyChanged;
  ResetConcurrency;
  LabelControl := TLabel.Create(Self);
  LabelControl.Parent := ButtonPanel;
  LabelControl.SetBounds(640, 82, 120, 18);
  LabelControl.Caption := 'Concurrent games';ConcurrentLabel:=LabelControl;

  FRoundRobinGroup := TRadioGroup.Create(Self);
  FRoundRobinGroup.Parent := ButtonPanel;
  FRoundRobinGroup.SetBounds(442, 10, 180, 92);
  FRoundRobinGroup.Caption := 'Pairing';
  FRoundRobinGroup.Items.Add('Single round-robin');
  FRoundRobinGroup.Items.Add('Double round-robin');
  FRoundRobinGroup.Items.Add('Swiss');
  FRoundRobinGroup.ItemIndex := TournamentPairingIndexSingleRoundRobin;
  FRoundRobinGroup.OnClick := @InvalidateTournamentResults;

  CreateButton := TButton.Create(Self);
  CreateButton.Name := 'CreatePairing';
  CreateButton.Parent := ButtonPanel;
  CreateButton.SetBounds(640, 16, 120, 28);
  CreateButton.Caption := 'Create pairing';
  CreateButton.OnClick := @CreatePairingClick;

  FStartStopButton := TButton.Create(Self);
  FStartStopButton.Parent := ButtonPanel;
  FStartStopButton.SetBounds(640, 52, 120, 28);
  FStartStopButton.Name:='TournamentPlay';
  FStartStopButton.Caption := 'Play';
  FStartStopButton.OnClick := @StartStopClick;

  FStopButton:=TButton.Create(Self);FStopButton.Parent:=ButtonPanel;
  FStopButton.Name:='TournamentStop';FStopButton.Caption:='Stop';
  FStopButton.OnClick:=@RefereeStopClick;

  ClearButton := TButton.Create(Self);
  ClearButton.Name := 'ClearPairing';
  ClearButton.Parent := ButtonPanel;
  ClearButton.SetBounds(770, 16, 120, 28);
  ClearButton.Caption := 'Clear pairing';
  ClearButton.OnClick := @ClearPairingsClick;

  SaveButton := TButton.Create(Self);
  SaveButton.Name:='SaveTournament';
  SaveButton.Parent := ButtonPanel;
  SaveButton.SetBounds(770, 52, 56, 28);
  SaveButton.Caption := 'Save...';
  SaveButton.OnClick := @SaveClick;

  LoadButton := TButton.Create(Self);
  LoadButton.Name := 'LoadTournament';
  LoadButton.Parent := ButtonPanel;
  LoadButton.SetBounds(834, 52, 56, 28);
  LoadButton.Caption := 'Load...';
  LoadButton.OnClick := @LoadClick;
  if RegisteredGameCount>1 then begin
    FGameCombo:=TComboBox.Create(Self);FGameCombo.Parent:=ButtonPanel;FGameCombo.Name:='TournamentVariant';
    FGameCombo.SetBounds(640,110,250,28);FGameCombo.Style:=csDropDownList;
    for GameIndex:=0 to RegisteredGameCount-1 do begin
      FGameCombo.Items.AddObject(RegisteredGame(GameIndex).Name,RegisteredGame(GameIndex));
      if RegisteredGame(GameIndex)=FVariant then FGameCombo.ItemIndex:=GameIndex;
    end;
    FGameCombo.OnChange:=@GameContextChanged;
  end;


  FInvalidationPanel := TGuiLayoutPanel.Create(Self);
  FInvalidationPanel.Name := 'TournamentSettingsChanged';
  FInvalidationPanel.Parent := Self;
  FInvalidationPanel.Align := alTop;
  FInvalidationPanel.Height := 40;
  FInvalidationPanel.BevelOuter := bvNone;
  FInvalidationPanel.BorderSpacing.Around := 6;
  FInvalidationPanel.Visible := False;

  PanelLabel := TLabel.Create(Self);
  PanelLabel.Parent := FInvalidationPanel;
  PanelLabel.Align := alClient;
  PanelLabel.Layout := tlCenter;
  PanelLabel.Caption := 'Tournament settings changed. Apply to clear current results, or revert.';

  PanelButton := TButton.Create(Self);
  PanelButton.Parent := FInvalidationPanel;
  PanelButton.Align := alRight;
  PanelButton.Width := 110;
  PanelButton.Caption := 'Revert';
  PanelButton.OnClick := @RevertInvalidatingChange;

  PanelButton := TButton.Create(Self);
  PanelButton.Parent := FInvalidationPanel;
  PanelButton.Align := alRight;
  PanelButton.Width := 110;
  PanelButton.BorderSpacing.Right := 8;
  PanelButton.Name := 'ApplyTournamentChanges';
  PanelButton.Caption := 'Apply change';
  PanelButton.OnClick := @ApplyInvalidatingChange;

  ContentPanel := TGuiLayoutPanel.Create(Self);
  ContentPanel.Parent := Self;
  ContentPanel.Align := alClient;
  ContentPanel.BevelOuter := bvNone;

  FLogSplitter:=TSplitter.Create(Self);
  FLogSplitter.Name:='TournamentLogSplitter';
  FLogSplitter.Parent:=ContentPanel;
  FLogSplitter.Align:=alBottom;
  FLogSplitter.ResizeAnchor:=akBottom;
  FLogSplitter.Height:=6;
  FLogPanel:=TGuiCompositePanel.Create(Self);
  FLogPanel.ReserveCurrentHeight:=True;
  FLogPanel.Parent:=ContentPanel;
  FLogPanel.Top:=ContentPanel.ClientHeight;
  FLogPanel.Align:=alBottom;
  FLogPanel.BevelOuter:=bvNone;
  EnginePanel := TGuiLayoutPanel.Create(Self);
  EnginePanel.Parent := ContentPanel;
  EnginePanel.Align := alLeft;
  EnginePanel.Width := 270;
  EnginePanel.BevelOuter := bvNone;
  EnginePanel.BorderSpacing.Around := 8;

  FEventLog:=TFilteredLog.Create(Self);
  FEventLog.Name:='TournamentEventLog';
  FEventLog.Parent:=FLogPanel;
  FEventLog.Configure('',@LogFileName,lcInfo,lcError,@ToggleLogFilter);
  ReloadLogAppearance;

  FEngineCheckList := TCheckListBox.Create(Self);
  FEngineCheckList.Name := 'TournamentEngines';
  FEngineCheckList.Parent := EnginePanel;
  FEngineCheckList.Align := alClient;

  GridPanel := TGuiLayoutPanel.Create(Self);
  GridPanel.Parent := ContentPanel;
  GridPanel.Align := alClient;
  GridPanel.BevelOuter := bvNone;
  GridPanel.BorderSpacing.Around := 8;

  Splitter := TSplitter.Create(Self);
  Splitter.Parent := GridPanel;
  Splitter.Align := alTop;
  Splitter.Height := 8;
  Splitter.ResizeAnchor := akTop;

  CrossTablePanel := TGuiLayoutPanel.Create(Self);
  CrossTablePanel.Parent := GridPanel;
  CrossTablePanel.Align := alTop;
  CrossTablePanel.Height := 100;
  CrossTablePanel.BevelOuter := bvNone;

  FCrossTableGrid := TStringGrid.Create(Self);
  FCrossTableGrid.Name:='TournamentCrossTable';
  FCrossTableGrid.MouseWheelOption := mwGrid;
  FCrossTableGrid.Options := FCrossTableGrid.Options + [goThumbTracking];
  FCrossTableGrid.Parent := CrossTablePanel;
  FCrossTableGrid.Align := alClient;
  FCrossTableGrid.ColCount := 4;
  FCrossTableGrid.RowCount := 2;
  FCrossTableGrid.FixedRows := 1;
  FCrossTableGrid.Options := FCrossTableGrid.Options - [goEditing] +
    [goColSizing, goFixedColSizing, goRowSelect];

  PairingPanel := TGuiLayoutPanel.Create(Self);
  PairingPanel.Parent := GridPanel;
  PairingPanel.Align := alClient;
  PairingPanel.BevelOuter := bvNone;

  FGrid := TStringGrid.Create(Self);
  FGrid.MouseWheelOption := mwGrid;
  FGrid.Options := FGrid.Options + [goThumbTracking];
  FGrid.Name := 'TournamentPairings';
  FGrid.Parent := PairingPanel;
  FGrid.Align := alClient;
  FGrid.ColCount := 6;
  FGrid.RowCount := 2;
  FGrid.FixedCols := 0;
  FGrid.FixedRows := 1;
  FGrid.Options := FGrid.Options + [goColSizing] - [goEditing, goRowSelect];
  FGrid.OnDrawCell := @PairingGridDrawCell;
  FGrid.OnMouseDown := @PairingGridMouseDown;
  FGrid.OnDblClick:=@PairingGridDblClick;
  PairingPopup := TPopupMenu.Create(Self);
  PopupItem := TMenuItem.Create(Self);
  PopupItem.Caption := '*';
  PopupItem.OnClick := @SetSelectedResultClick;
  PairingPopup.Items.Add(PopupItem);
  PopupItem := TMenuItem.Create(Self);
  PopupItem.Caption := TournamentResultText(trWhiteWin,FProfile.FileFormat);
  PopupItem.OnClick := @SetSelectedResultClick;
  PairingPopup.Items.Add(PopupItem);
  PopupItem := TMenuItem.Create(Self);
  PopupItem.Caption := TournamentResultText(trDraw,FProfile.FileFormat);
  PopupItem.OnClick := @SetSelectedResultClick;
  PairingPopup.Items.Add(PopupItem);
  PopupItem := TMenuItem.Create(Self);
  PopupItem.Caption := TournamentResultText(trBlackWin,FProfile.FileFormat);
  PopupItem.OnClick := @SetSelectedResultClick;
  PairingPopup.Items.Add(PopupItem);
  PopupItem := TMenuItem.Create(Self);
  PopupItem.Caption := '-';
  PairingPopup.Items.Add(PopupItem);
  PopupItem := TMenuItem.Create(Self);
  PopupItem.Caption := 'Reschedule selected game';
  PopupItem.OnClick := @RescheduleSelectedGame;
  PairingPopup.Items.Add(PopupItem);
  FDiagnosticsItem:=TMenuItem.Create(Self);
  FDiagnosticsItem.Caption:='Show diagnostics...';
  FDiagnosticsItem.OnClick:=@ShowLaunchDiagnostics;
  PairingPopup.Items.Add(FDiagnosticsItem);
  PairingPopup.OnPopup:=@PairingPopupOpen;
  PairingPopup.Items.Add(NewLine);
  PairingPopup.Items.Add(NewItem('Export tournament...',0,False,True,@ExportClick,0,''));
  FGrid.PopupMenu := PairingPopup;
  Splitter:=TSplitter.Create(Self);Splitter.Parent:=PairingPanel;Splitter.Align:=alBottom;Splitter.Height:=6;
  Splitter.ResizeAnchor:=akBottom;
  FSprt:=TSprtPanel.Create(Self);FSprt.Parent:=PairingPanel;FSprt.Align:=alBottom;
  FSprt.OnChanged:=@SprtChanged;
  FGrid.Cells[TournamentColGame, 0] := 'Game';
  FGrid.Cells[TournamentColRound, 0] := 'Round';
  FGrid.Cells[TournamentColWhite, 0] := 'White';
  FGrid.Cells[TournamentColBlack, 0] := 'Black';
  FGrid.Cells[TournamentColResult, 0] := 'Result';
  FGrid.Cells[TournamentColReason, 0] := 'Reason';
  FGrid.ColWidths[TournamentColGame] := 54;
  FGrid.ColWidths[TournamentColRound] := 54;
  FGrid.ColWidths[TournamentColWhite] := 260;
  FGrid.ColWidths[TournamentColBlack] := 260;
  FGrid.ColWidths[TournamentColResult] := 80;
  FGrid.ColWidths[TournamentColReason] := 180;
  ConfigurePairingGridColumns;
  AdjustPairingGridColumnWidths;

  FTimeForfeitCombo:=TComboBox.Create(Self);FTimeForfeitCombo.Parent:=ButtonPanel;
  FTimeForfeitCombo.Name:='TournamentTimeForfeit';FTimeForfeitCombo.Style:=csDropDownList;
  FTimeForfeitCombo.OnChange:=@ForfeitChanged;FTimeForfeitCombo.Width:=260;
  FAdjudicationTime:=TGuiNumberEdit.Create(Self);FAdjudicationTime.Parent:=ButtonPanel;
  FAdjudicationTime.Name:='TournamentAdjudicationTime';TGuiNumberEdit(FAdjudicationTime).WidthSample:='999.999';
  FAdjudicationTime.Text:=FormatFloat('0.0',1.0);FAdjudicationTime.OnChange:=@ForfeitChanged;
  FAdjudicationThreshold:=TGuiNumberEdit.Create(Self);FAdjudicationThreshold.Parent:=ButtonPanel;
  FAdjudicationThreshold.Name:='TournamentAdjudicationThreshold';TGuiNumberEdit(FAdjudicationThreshold).WidthSample:='99999';
  FAdjudicationThreshold.Text:='200';FAdjudicationThreshold.OnChange:=@ForfeitChanged;
  FShuffleOpeningPairs:=TCheckBox.Create(Self);FShuffleOpeningPairs.Name:='TournamentShuffleOpeningPairs';
  FShuffleOpeningPairs.Caption:='Shuffle opening pairs';
  FShuffleOpeningPairs.OnChange:=@InvalidateTournamentResults;
  ClearTournamentPairingGrid(FGrid);
  PopulateEngines(CurrentEngineRegistry);
  AdjustPairingGridColumnWidths;

  FWriterTimer:=TTimer.Create(FGrid);
  FWriterTimer.Enabled:=False;
  FWriterTimer.Interval:=25;
  FWriterTimer.OnTimer:=@WriterTick;
  FSaveTimer:=TTimer.Create(FEventLog);
  FSaveTimer.Enabled:=False;
  FSaveTimer.Interval:=LogSaveDelayMs;
  FSaveTimer.OnTimer:=@SaveTimerTick;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 250;
  FTimer.Enabled := False;
  FTimer.OnTimer := @TimerTick;
  FAcceptedTournamentSignature := TournamentSignature;
  AcceptInitialSettings;
  NameLabel:=TLabel(ButtonPanel.Controls[0]);FenLabel:=TLabel(ButtonPanel.Controls[2]);
  FenLabel.Name:='TournamentStartingFENLabel';
  SettingsColumn:=TGuiLayoutPanel.Create(Self);SettingsColumn.Parent:=ButtonPanel;
  SettingsColumn.BevelOuter:=bvNone;SettingsColumn.Align:=alTop;
  SettingsColumn.AutoSize:=True;SettingsColumn.Top:=0;
  NameLabel.Name:='TournamentNameLabel';
  if FGameCombo<>nil then
    with LayoutRow(SettingsColumn,[FGameCombo,NameLabel,FTournamentNameEdit],2) do Top:=0
  else with LayoutFields(SettingsColumn,[NameLabel,FTournamentNameEdit]) do Top:=0;
  FBallotPathEdit:=TEdit.Create(Self);FBallotPathEdit.Name:='TournamentBallotFile';
  FBallotPathEdit.ReadOnly:=True;FBallotPathEdit.ShowHint:=True;
  FBallotCountLabel:=TLabel.Create(Self);FBallotCountLabel.Name:='TournamentBallotCount';
  FBallotBrowseButton:=TButton.Create(Self);FBallotBrowseButton.Name:='LoadOpeningBallot';
  FBallotBrowseButton.Caption:='Ballot file...';FBallotBrowseButton.OnClick:=@BrowseBallotClick;
  FBallotClearButton:=TButton.Create(Self);FBallotClearButton.Name:='ClearOpeningBallot';
  FBallotClearButton.Caption:='Clear ballot';FBallotClearButton.OnClick:=@ClearBallotClick;
  FenRow:=LayoutRow(SettingsColumn,[FenLabel,FStartingFENEdit,FBallotBrowseButton,
    FBallotPathEdit,FBallotClearButton,FBallotCountLabel],[1,3]);FenRow.Top:=1;
  PairingActions:=LayoutStack(ButtonPanel);
  with LayoutRow(PairingActions,[CreateButton]) do Top:=0;
  with LayoutRow(PairingActions,[ClearButton]) do Top:=1;
  CreateButton.BorderSpacing.Top:=Scale96ToForm(8);
  ClearButton.BorderSpacing.Top:=Scale96ToForm(8);
  FRoundRobinGroup.Name:='TournamentPairingOptions';FRoundRobinGroup.AutoSize:=True;
  with LayoutRow(ButtonPanel,[FRoundRobinGroup,PairingActions,FShuffleOpeningPairs]) do Top:=4;
  with LayoutRow(ButtonPanel,[TimeLabel,FMovesEdit,MovesLabel,FMinutesEdit,FTimeUnitCombo,
    MinutesLabel,FIncrementEdit,IncrementLabel,FIncrementModeCombo,TournamentLabel(Self,'Fixed depth:'),FDepthEdit,
    TournamentLabel(Self,'Timeout (s):'),FDepthTimeoutEdit]) do Top:=2;
  with LayoutRow(ButtonPanel,[TournamentLabel(Self,'Time forfeit:'),FTimeForfeitCombo,
    TournamentLabel(Self,'Adjudication time:'),FAdjudicationTime,TournamentLabel(Self,'seconds; threshold:'),
    FAdjudicationThreshold,TournamentLabel(Self,'cp')]) do Top:=3;
  with LayoutRow(ButtonPanel,[FStartStopButton,ConcurrentLabel,FConcurrentGamesEdit,FAdaptive,FEffective,
    FStopButton,SaveButton,LoadButton]) do Top:=5;
  ButtonPanel.AutoSize:=True;
  UpdateButtons;RefreshSprt;
  EnableAutoLayout;
  finally EnableAlign;end;
end;

procedure TTournamentDialog.StartingFENChanged(Sender:TObject);
begin
  InvalidateTournamentResults(Sender);
  InvalidateLayout;
end;

procedure TTournamentDialog.UpdateBallotControls;
var Editable:Boolean;
begin
  if FBallotPathEdit=nil then Exit;
  Editable:=not FReadOnly and not IsRunning and TournamentPairingGridIsEmpty(FGrid) and (FStorageError='');
  FBallotBrowseButton.Enabled:=Editable;
  FShuffleOpeningPairs.Enabled:=Editable and (FBallotPositions.Count>0);
  FBallotClearButton.Enabled:=Editable and (FBallotPositions.Count>0);
  FBallotPathEdit.Text:=FBallotFileName;FBallotPathEdit.Hint:=FBallotFileName;
  if FBallotPositions.Count=0 then FBallotCountLabel.Caption:=''
  else FBallotCountLabel.Caption:=IntToStr(FBallotPositions.Count)+' positions';
  FStartingFENEdit.Enabled:=FBallotPositions.Count=0;
  FRoundRobinGroup.Enabled:=(not FReadOnly) and (FBallotPositions.Count=0);
end;

procedure TTournamentDialog.LoadBallotFromFile(const FileName:string);
begin
  if FReadOnly then raise EInvalidOperation.Create('Tournament is read-only');
  if IsRunning or not TournamentPairingGridIsEmpty(FGrid) then
    raise EInvalidOperation.Create('Clear pairing before changing the opening ballot');
  LoadOpeningBallot(FileName,FVariant,FBallotPositions);
  FBallotFileName:=ExpandFileName(FileName);
  FStartingFENEdit.Text:=FBallotPositions[0];
  FRoundRobinGroup.ItemIndex:=TournamentPairingIndexDoubleRoundRobin;
  FAcceptedTournamentSignature:=TournamentSignature;
  UpdateButtons;InvalidateLayout;
end;

procedure TTournamentDialog.ClearOpeningBallot;
begin
  if FReadOnly then raise EInvalidOperation.Create('Tournament is read-only');
  if IsRunning or not TournamentPairingGridIsEmpty(FGrid) then
    raise EInvalidOperation.Create('Clear pairing before changing the opening ballot');
  FBallotPositions.Clear;FBallotFileName:='';FShuffleOpeningPairs.Checked:=False;
  UpdateButtons;InvalidateLayout;
end;

procedure TTournamentDialog.BrowseBallotClick(Sender:TObject);
var D:TOpenDialog;
begin
  D:=TOpenDialog.Create(Self);
  try
    D.Title:='Select opening ballot (one FEN per line)';
    if FProfile.FileFormat=gffPgn then D.Filter:='Opening positions (*.fen;*.epd)|*.fen;*.epd|FEN files (*.fen)|*.fen|EPD files (*.epd)|*.epd|All files (*)|*'
    else D.Filter:='FEN files (*.fen)|*.fen|All files (*)|*';
    D.Options:=D.Options+[ofFileMustExist];
    if ExecuteGuiFileDialog(D) then
      try LoadBallotFromFile(D.FileName);
      except on E:Exception do ShowGuiOkDialog(Self,'Opening ballot',E.Message);end;
  finally D.Free;end;
end;

procedure TTournamentDialog.ClearBallotClick(Sender:TObject);
begin
  try ClearOpeningBallot;
  except on E:Exception do ShowGuiOkDialog(Self,'Opening ballot',E.Message);end;
end;

function TTournamentDialog.StartingFENForRow(ARow:Integer):string;
begin
  Result:=GameRecord(ARow).StartingFEN;
  if Result='' then Result:=Trim(FStartingFENEdit.Text);
  if Result='' then Result:=FVariant.DefaultStartingFEN;
end;

{$IFDEF MSWINDOWS}
procedure TTournamentDialog.RefreshLayout;
begin
  // The generic row widths are provisional until MeasureLayout has fitted
  // the FEN, ballot count and engine choices. Apply them together.
  DisableAlign;
  try
    inherited RefreshLayout;
  finally
    EnableAlign;
  end;
end;
{$ENDIF}

procedure TTournamentDialog.MeasureLayout;
const ChessFenSample='rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq e3 99 999';
var FieldWidth,CountWidth:Integer;Fields:TWinControl;
 function RowMinimum(Row:TWinControl):Integer;
 var J:Integer;C:TControl;
 begin
  Result:=Max(0,Row.ControlCount-1)*Row.ChildSizing.HorizontalSpacing;
  for J:=0 to Row.ControlCount-1 do begin
   C:=Row.Controls[J];Inc(Result,C.Constraints.MinWidth+C.BorderSpacing.Left+C.BorderSpacing.Right+2*C.BorderSpacing.Around);
  end;
 end;
 procedure FitChoice(Choice:TComboBox);
 var I,W:Integer;
 begin
  if Choice=nil then Exit;W:=0;
  for I:=0 to Choice.Items.Count-1 do W:=Max(W,MeasureGuiText(Choice.Items[I],Choice.Font).cx);
  Inc(W,MeasureGuiText('Ag',Choice.Font).cy+MeasureGuiText('MM',Choice.Font).cx);
  Choice.Constraints.MaxWidth:=0;Choice.Constraints.MinWidth:=W;Choice.Constraints.MaxWidth:=W;
  if Choice.Parent<>nil then Choice.Parent.Constraints.MinWidth:=RowMinimum(Choice.Parent);
 end;
begin
  inherited MeasureLayout;
  if FStartingFENEdit=nil then Exit;
  if (FBallotCountLabel<>nil) and (FBallotCountLabel.Parent<>nil) then begin
    CountWidth:=Max(MeasureGuiText('9999 positions',FBallotCountLabel.Font).cx,
      MeasureGuiText(FBallotCountLabel.Caption,FBallotCountLabel.Font).cx)+
      MeasureGuiText('MM',FBallotCountLabel.Font).cx;
    FBallotCountLabel.Constraints.MaxWidth:=0;
    FBallotCountLabel.Constraints.MinWidth:=CountWidth;
    FBallotCountLabel.Constraints.MaxWidth:=CountWidth;
  end;
  FieldWidth:=MeasureGuiText(FStartingFENEdit.Text,FStartingFENEdit.Font).cx;
  if GameVariantId(FVariant)='chess' then
    FieldWidth:=Max(FieldWidth,MeasureGuiText(ChessFenSample,FStartingFENEdit.Font).cx);
  Inc(FieldWidth,MeasureGuiText('MM',FStartingFENEdit.Font).cx);
  FStartingFENEdit.Constraints.MinWidth:=FieldWidth;
  FitChoice(FGameCombo);FitChoice(FTimeForfeitCombo);
  Fields:=FStartingFENEdit.Parent;
  Fields.Constraints.MinWidth:=RowMinimum(Fields);
  FTournamentNameEdit.Parent.Constraints.MinWidth:=RowMinimum(FTournamentNameEdit.Parent);
  Fields.Parent.Constraints.MinWidth:=Max(Fields.Constraints.MinWidth,FTournamentNameEdit.Parent.Constraints.MinWidth);
  if FSprt<>nil then FSprt.RefreshMeasurements;
  if FEventLog<>nil then SizeLog;
end;

procedure TTournamentDialog.ResetForVariant(AVariant:TGameVariant);
var Profile:TGameGuiProfile;Id:TGUID;
begin
  if AVariant=nil then raise EGamePositionError.Create('Missing dialog game variant');
  if IsRunning then raise EInvalidOperation.Create('Stop tournament before changing game');
  FlushPendingSave;
  Profile:=GameGuiProfileFor(AVariant);
  if CreateGUID(Id)<>0 then raise EInOutError.Create('Could not create a tournament identity');
  LeaveEngineQueue;
  DisableAlign;FGrid.BeginUpdate;FCrossTableGrid.BeginUpdate;
  FLoadingTournament:=True;
  try
    FTimer.Enabled:=False;FRunning:=False;FClosing:=False;
    FCloseStopped:=False;FRefereeStopPending:=False;FNextLaunchTick:=0;
    FSprt.SetConfig(DefaultSprtConfig);FSprtKey:='';
    ClearTournamentGameRefs;FWhiteEngines.Clear;FBlackEngines.Clear;
    FreeAndNil(FFileLocks);FReadOnly:=False;
    FFileName:='';FPdnFileName:='';FPdnFileOwned:=False;
    FPdnPublishedHash:='';FVerifiedPdnFingerprint:='';FLegacyPdnFileName:='';
    FStorageNotice:='';FStorageError:='';FTournamentId:=GUIDToString(Id);
    FVariant:=AVariant;FProfile:=Profile;
    ReloadLogAppearance;
    FDepthEdit.Clear;FDepthTimeoutEdit.Text:='0';
    FBallotPositions.Clear;FBallotFileName:='';FShuffleOpeningPairs.Checked:=False;
    FStartingFENEdit.Text:=FVariant.DefaultStartingFEN;
    FMovesEdit.Text:=IntToStr(FProfile.DefaultClock.MovesPerPeriod);
    FMinutesEdit.Text:=FloatToStr(FProfile.DefaultClock.MinutesPerPeriod);
    FTimeUnitCombo.ItemIndex:=0;
    FIncrementEdit.Text:=FloatToStr(FProfile.DefaultClock.IncrementSeconds);
    if FProfile.DefaultClock.IncrementMode=cimAfterMoveLimit then FIncrementModeCombo.ItemIndex:=1
    else FIncrementModeCombo.ItemIndex:=0;
    FConcurrentGamesEdit.Text:='1';FAdaptive.Checked:=True;FRoundRobinGroup.ItemIndex:=0;
    if FGameCombo<>nil then FGameCombo.ItemIndex:=FGameCombo.Items.IndexOfObject(FVariant);
    ClearTournamentPairingGrid(FGrid);PopulateEngines(CurrentEngineRegistry);SetForfeit(DefaultTimeForfeit);
    FGrid.PopupMenu.Items[1].Caption:=TournamentResultText(trWhiteWin,FProfile.FileFormat);
    FGrid.PopupMenu.Items[2].Caption:=TournamentResultText(trDraw,FProfile.FileFormat);
    FGrid.PopupMenu.Items[3].Caption:=TournamentResultText(trBlackWin,FProfile.FileFormat);
    FAcceptedTournamentSignature:=TournamentSignature;
    FInvalidationPanel.Visible:=False;AcceptInitialSettings;
    AdjustPairingGridColumnWidths;UpdateCrossTable;
  finally
    FLoadingTournament:=False;
    FCrossTableGrid.EndUpdate;FGrid.EndUpdate;EnableAlign;
  end;
  RefreshSprt;RefreshLayout;UpdateButtons;
  if Assigned(FOnTitleChanged) then FOnTitleChanged(Self);
end;

function TTournamentDialog.LogFileName:string;
begin Result:=SafeFileNameText(TournamentName)+'.txt';end;

function TTournamentDialog.GetTournamentName:string;
begin Result:=FTournamentNameEdit.Text;end;
procedure TTournamentDialog.SetTournamentName(const Value:string);
begin
  if FReadOnly then raise EInvalidOperation.Create('Tournament is read-only');
  FTournamentNameEdit.Text:=Value;
end;
procedure TTournamentDialog.NameChanged(Sender:TObject);
begin if Assigned(FOnTitleChanged) then FOnTitleChanged(Self);end;

procedure TTournamentDialog.StopForClose;
begin
  FCloseStopped:=True;FRunning:=False;
  StopRunningGames;FTimer.Enabled:=ActiveRunningGameCount>0;UpdateButtons;
end;

function TTournamentDialog.DrainClose:Boolean;
var I:Integer;
begin
  while ActiveRunningGameCount>0 do begin
    if not (Owner is TMainForm) then Exit(False);
    TMainForm(Owner).DrainTournamentClose;
    TimerTick(nil);
  end;
  // Do not drop an unrecorded final game on a Save-and-close operation.
  for I:=0 to FRunningGames.Count-1 do
    if TTournamentRunningGame(FRunningGames[I]).PendingCapture then Exit(False);
  Result:=True;
end;

procedure TTournamentDialog.LeaveEngineQueue;
begin
  FStaggerPublished := False;
  if (Owner is TMainForm) and (TMainForm(Owner).TournamentEngineQueue <> nil) then
    TMainForm(Owner).TournamentEngineQueue.RemoveOwner(Self);
end;

procedure TTournamentDialog.BeginShutdown;
var Row:Integer;
begin
  if FInstances<>nil then FInstances.Cancel;
  if FGrid<>nil then for Row:=1 to FGrid.RowCount-1 do
   if IsPreparingInstances(FGrid.Cells[TournamentColReason,Row]) then FGrid.Cells[TournamentColReason,Row]:='';
  LeaveEngineQueue;
  SaveTimerTick(nil);
  // Snapshot before clearing FRunning. Destroy may call BeginShutdown again
  // after the main form has removed the games and drained their runners.
  if not FClosing and (FFileName<>'') and not FLoadingTournament then
    FShutdownFinalized:=Finalized(PersistenceError(True)) and
      (SettingsSignature=FSavedSettingsSignature);
  FClosing := True;
  FRunning := False;
  if FTimer <> nil then
    FTimer.Enabled := False;
end;

function TTournamentDialog.SettingsSignature: string;
var Selected: TStringList;
begin
  Selected := TStringList.Create;
  try
    CollectSelectedEngines(Selected);
    Result := TournamentSignature + '|' + FTournamentNameEdit.Text + '|' +
      FConcurrentGamesEdit.Text + '|' + BoolToStr(FAdaptive.Checked,True)+'|'+Selected.Text+'|'+FBallotFileName+'|'+FBallotPositions.Text;
  finally Selected.Free; end;
end;

procedure TTournamentDialog.AcceptInitialSettings;
begin
  FInitialSettingsSignature := SettingsSignature;
end;

function TTournamentDialog.HasTournamentData: Boolean;
begin
  Result := (Trim(FFileName) <> '') or
    (not TournamentPairingGridIsEmpty(FGrid)) or
    HasNonByeResults or (SettingsSignature <> FInitialSettingsSignature) or FSprt.Config.Stored;
end;

function TTournamentDialog.IsRunning: Boolean;
begin
  Result := FRunning or (ActiveRunningGameCount > 0);
end;

function TTournamentDialog.SaveTournamentWithDialog: Boolean;
var SaveName:string;
begin
  Result:=ChooseSaveFileName(SaveName);
  if Result then SaveTournamentToFile(SaveName);
end;

function TTournamentDialog.ChooseSaveFileName(out FileName:string):Boolean;
var
  Dialog: TSaveDialog;
begin
  Result := False;
  if FReadOnly then Exit;
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Title := 'Save tournament';
    Dialog.Filter := 'ZGUI tournaments (*.zgt)|*.zgt';
    Dialog.DefaultExt := 'zgt';
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    if FFileName <> '' then
      Dialog.FileName := FFileName
    else
      Dialog.FileName := SafeFileNameText(FTournamentNameEdit.Text) + TournamentExtension;
    if not ExecuteGuiFileDialog(Dialog) then Exit;
    FileName:=ExpandFileName(Dialog.FileName);
    if Assigned(FOnTargets) then FOnTargets(Self,FileName,FPdnFileName,FTournamentId);
    Result := True;
  finally
    Dialog.Free;
  end;
end;

destructor TTournamentDialog.Destroy;
begin
  BeginShutdown;
  if FInstances<>nil then FInstances.Cancel;
  FreeAndNil(FInstances);
  if not FShutdownFinalized then StopRunningGames;
  while FRunningGames.Count > 0 do
  begin
    TTournamentRunningGame(FRunningGames.Last).Free;
    FRunningGames.Delete(FRunningGames.Count-1);
  end;
  FReservedInstallations.Free;
  FRunningGames.Free;
  FGameRecords.Free;
  FBallotPositions.Free;
  FreeAndNil(FWriter);
  FBlackEngines.Free;
  FWhiteEngines.Free;
  FFileLocks.Free;
  inherited Destroy;
end;

procedure TTournamentDialog.ClearTournamentGameRefs;
begin
  ResetConcurrency;
  FreeAndNil(FInstances);FInstanceGenerations:='';FInstanceError:='';FInstanceEvidenceAmended:=False;
  FGameRecords.Clear;
  FSavedEvents:=0;FPublicationPath:='';
  FPreviousHash:='';
  ClearPendingSave;
  FLastSaveFailure:='';
  FLogEntries:=nil;
  FEventLog.ResetLines;
  if FRunningGames = nil then
    Exit;
  while FRunningGames.Count > 0 do
  begin
    TTournamentRunningGame(FRunningGames[0]).Free;
    FRunningGames.Delete(0);
  end;
end;

function TTournamentDialog.GameFileExtension:string;
begin Result:='.'+FProfile.FileExtension;end;

function TTournamentDialog.DepthSelected:Boolean;
begin
  Result:=Trim(FDepthEdit.Text)<>'';
end;

function TTournamentDialog.ReadDepth:Integer;
begin
  if not DepthSelected then Exit(0);
  Result:=ParseDepthSetting(Trim(FDepthEdit.Text),False);
end;

function TTournamentDialog.ReadDepthTimeout:Integer;
begin
  if not DepthSelected then Exit(0);
  Result:=ParseDepthSetting(Trim(FDepthTimeoutEdit.Text),True);
end;

procedure TTournamentDialog.DepthChanged(Sender:TObject);
begin
  if FLoadingTournament then Exit;
  InvalidateTournamentResults(Sender);
  UpdateButtons;
  UpdateCrossTable;
  RefreshSprt;
end;

procedure TTournamentDialog.UpdateDepthControls;
var I:Integer; Timed,Mutable:Boolean;
begin
  Timed:=not DepthSelected;
  Mutable:=not FReadOnly and not IsRunning;
  FDepthEdit.Enabled:=Mutable;
  FDepthTimeoutEdit.Enabled:=Mutable and not Timed;
  FMovesEdit.Enabled:=Timed;
  FMinutesEdit.Enabled:=Timed;
  FIncrementEdit.Enabled:=Timed;
  FTimeUnitCombo.Enabled:=Timed and not FReadOnly;
  FIncrementModeCombo.Enabled:=Timed and not FReadOnly;
  FTimeForfeitCombo.Enabled:=Timed and Mutable;
  for I:=0 to FEngineCheckList.Items.Count-1 do
    if (FEngineCheckList.Items.Objects[I] is TExternalEngineDefinition) and
       (TExternalEngineDefinition(FEngineCheckList.Items.Objects[I]).Kind=eekDxp) then begin
      if not Timed and FEngineCheckList.Checked[I] then FEngineCheckList.Checked[I]:=False;
      if FEngineCheckList.ItemEnabled[I]<>Timed then FEngineCheckList.ItemEnabled[I]:=Timed;
    end;
end;

function TTournamentDialog.ForfeitEngine:TExternalEngineDefinition;
begin
 Result:=nil;
 if DepthSelected then Exit;
 if FTimeForfeitCombo.ItemIndex>0 then Result:=TExternalEngineDefinition(FTimeForfeitCombo.Items.Objects[FTimeForfeitCombo.ItemIndex]);
end;
function TTournamentDialog.ReadForfeit(ForStorage:Boolean):TTimeForfeitSettings;
var E:TExternalEngineDefinition;
begin
 Result:=DefaultTimeForfeit;
 if DepthSelected then Exit;
 E:=ForfeitEngine;
 if FTimeForfeitCombo.ItemIndex=0 then Exit;
 if FTimeForfeitCombo.ItemIndex>0 then begin
  if (E=nil) and ForStorage then Exit(FLoadedForfeit);
  if E=nil then raise EConvertError.Create(MissingAdjudicatorText);
  Result.EngineKey:=EngineIdentityKey(E);Result.EngineName:=E.IdText;
 end;
 if not TryStrToFloat(FAdjudicationTime.Text,Result.Seconds) or
    not TryStrToFloat(FAdjudicationThreshold.Text,Result.ThresholdCp) then
   raise EConvertError.Create('Enter valid adjudication time and threshold');
 ValidateTimeForfeit(Result);
end;
procedure TTournamentDialog.SetForfeit(const S:TTimeForfeitSettings);
var I:Integer;E:TExternalEngineDefinition;
begin
 FLoadedForfeit:=S;
 for I:=FTimeForfeitCombo.Items.Count-1 downto 1 do
  if FTimeForfeitCombo.Items.Objects[I]=nil then FTimeForfeitCombo.Items.Delete(I);
 FTimeForfeitCombo.ItemIndex:=0;
 if S.EngineKey<>'' then begin
  for I:=1 to FTimeForfeitCombo.Items.Count-1 do begin
   E:=TExternalEngineDefinition(FTimeForfeitCombo.Items.Objects[I]);
   if (E<>nil) and (E=TournamentRegistration(FEngines,S.EngineKey,S.EngineName)) then begin FTimeForfeitCombo.ItemIndex:=I;Break;end;
  end;
  if FTimeForfeitCombo.ItemIndex=0 then begin
   FTimeForfeitCombo.Items.AddObject('Missing engine: '+S.EngineName,nil);
   FTimeForfeitCombo.ItemIndex:=FTimeForfeitCombo.Items.Count-1;
  end;
 end;
 FAdjudicationTime.Text:=FloatToStr(S.Seconds);FAdjudicationThreshold.Text:=FloatToStr(S.ThresholdCp);
end;
procedure TTournamentDialog.ForfeitChanged(Sender:TObject);
begin
 if FLoadingTournament then Exit;
 InvalidateTournamentResults(Sender);UpdateButtons;
end;

function TTournamentDialog.ReadSettings(CheckForfeit:Boolean):TTimeControl;
var Setup:TGameSetup;
begin
  ValidateBallotSettings(FBallotPositions.Count>0,FShuffleOpeningPairs.Checked,
    TournamentRoundRobinIndexIsDouble(FRoundRobinGroup.ItemIndex));
  Result:=FProfile.DefaultClock;
  if ReadDepth=0 then begin
    if not TryStrToInt(Trim(FMovesEdit.Text),Result.MovesPerPeriod) then
      raise EConvertError.Create('Moves must be a nonnegative integer');
    if not TryStrToFloat(Trim(FMinutesEdit.Text),Result.MinutesPerPeriod) then
      raise EConvertError.Create('Time must be a positive finite number');
    if FTimeUnitCombo.ItemIndex=1 then Result.MinutesPerPeriod:=Result.MinutesPerPeriod/60;
    if not TryStrToFloat(Trim(FIncrementEdit.Text),Result.IncrementSeconds) then
      raise EConvertError.Create('Increment must be a nonnegative finite number');
    if FIncrementModeCombo.ItemIndex=1 then Result.IncrementMode:=cimAfterMoveLimit
    else Result.IncrementMode:=cimFromStart;
  end else ReadDepthTimeout;
  Setup:=Default(TGameSetup);Setup.Variant:=FVariant;Setup.WhitePlayer:=pkHuman;Setup.BlackPlayer:=pkHuman;
  Setup.TimeControl:=Result;Setup.StartingFEN:=Trim(FStartingFENEdit.Text);
  if Setup.StartingFEN='' then Setup.StartingFEN:=FVariant.DefaultStartingFEN;
  ValidateGameSetup(Setup,FVariant,FProfile.EngineKinds);if CheckForfeit then ReadForfeit;
end;

function TTournamentDialog.ConfirmSharedExecutables(CommandMode:Boolean;AllowShared:Boolean):Boolean;
var I:Integer;
 function Allowed(Engine:TExternalEngineDefinition):Boolean;
 begin
  Result:=(Engine=nil) or (Engine.RegistrationProblem='');
  if not Result and not CommandMode then
    ShowGuiOkDialog(Self,'Engine registration conflict',Engine.RegistrationProblem);
 end;
begin
 // Legacy API/flag retained for compatibility; it never bypasses uniqueness.
 Result:=False;
 for I:=1 to FGrid.RowCount-1 do if TournamentGridHasPairingAtRow(FGrid,I) then
  if not Allowed(EngineForRow(I,True)) or not Allowed(EngineForRow(I,False)) then Exit;
 for I:=0 to FEngineCheckList.Items.Count-1 do if FEngineCheckList.Checked[I] then
  if not Allowed(TExternalEngineDefinition(FEngineCheckList.Items.Objects[I])) then Exit;
 Result:=True;
end;

procedure TTournamentDialog.AddLabelledEdit(AParent: TWinControl;
  const ACaption: string; AEdit: TEdit; var ATop: Integer);
var
  LLabel: TLabel;
begin
  LLabel := TLabel.Create(Self);
  LLabel.Parent := AParent;
  LLabel.SetBounds(0, ATop, 420, 20);
  LLabel.Caption := ACaption;
  Inc(ATop, 20);
  AEdit.Parent := AParent;
  AEdit.SetBounds(0, ATop, 420, 24);
  Inc(ATop, 34);
end;

procedure TTournamentDialog.AdjustPairingGridColumnWidths;
var
  EngineTextWidth: Integer;
  I: Integer;
  Row: Integer;

  function TextWidth(const AText: string; AMinWidth: Integer): Integer;
  begin
    Result := Max(AMinWidth, FGrid.Canvas.TextWidth(AText) + 28);
  end;

begin
  if FGrid = nil then
    Exit;

  FGrid.Canvas.Font.Assign(FGrid.Font);
  EngineTextWidth := TextWidth('Widest player name', 260);
  if FEngineCheckList <> nil then
    for I := 0 to FEngineCheckList.Items.Count - 1 do
      EngineTextWidth := Max(EngineTextWidth,
        TextWidth(FEngineCheckList.Items[I], 260));
  for Row := 1 to FGrid.RowCount - 1 do
  begin
    EngineTextWidth := Max(EngineTextWidth,
      TextWidth(FGrid.Cells[TournamentColWhite, Row], 260));
    EngineTextWidth := Max(EngineTextWidth,
      TextWidth(FGrid.Cells[TournamentColBlack, Row], 260));
  end;

  FGrid.ColWidths[TournamentColGame] := TextWidth('Game 9999', 70);
  FGrid.ColWidths[TournamentColRound] := TextWidth('Round 999', 76);
  FGrid.ColWidths[TournamentColWhite] := EngineTextWidth;
  FGrid.ColWidths[TournamentColBlack] := EngineTextWidth;
  FGrid.ColWidths[TournamentColResult] := TextWidth('Result 0-2', 92);
  FGrid.ColWidths[TournamentColReason] := TextWidth('Unknown result', 180);

  if FGrid.Columns.Count >= FGrid.ColCount then
    for I := 0 to FGrid.ColCount - 1 do
      FGrid.Columns[I].Width := FGrid.ColWidths[I];

  // The grid scrolls horizontally when necessary; long engine names must not
  // force the whole tournament window beyond the monitor's available width.

end;

function TTournamentDialog.DisplayNameForEngine(
  AEngine: TExternalEngineDefinition): string;
begin
  Result := EngineSelectionName(AEngine, FEngines);
end;

function TTournamentDialog.StartNewTournamentStorage: Boolean;
var
  Id: TGUID;
  NewId, NewFileName, BaseName: string;
  I: Integer;
  HasRecords: Boolean;
begin
  Result := False;
  // Results may exist only in memory after a failed save. Keep them until the
  // current tournament has been saved successfully instead of discarding them.
  if IsRunning or (FStorageError <> '') then Exit;
  try
    FlushPendingSave;
  except
    on E:Exception do begin
      ShowGuiOkDialog(Self,'Could not save tournament log',E.Message);
      Exit;
    end;
  end;
  HasRecords := False;
  for I := 0 to FGameRecords.Count - 1 do
    if TTournamentGameRecord(FGameRecords[I]).HasRecord or
      (TTournamentGameRecord(FGameRecords[I]).Attempt > 1) then
    begin HasRecords := True; Break; end;
  if not HasRecords then Exit(True);
  repeat
    if CreateGUID(Id) <> 0 then
      raise EInOutError.Create('Could not create a tournament identity');
    NewId := GUIDToString(Id);
    NewFileName := '';
    if FFileName <> '' then
    begin
      BaseName := ExtractFilePath(ExpandFileName(FFileName)) +
        SafeFileNameText(FTournamentNameEdit.Text);
      NewFileName := ReserveTournamentPath(BaseName);
    end;
  until (NewFileName = '') or
    (not FileExists(NewFileName) and not DirectoryExists(NewFileName) and
     not FileExists(ChangeFileExt(NewFileName, GameFileExtension)) and
     not DirectoryExists(ChangeFileExt(NewFileName, GameFileExtension)));
  FTournamentId := NewId;
  FFileName := NewFileName;
  FPdnFileName := '';
  FPdnFileOwned := False;
  FPdnPublishedHash := '';
  FVerifiedPdnFingerprint := '';
  FStorageNotice := '';
  FLegacyPdnFileName := '';
  Result := True;
end;

function TTournamentDialog.ReserveTournamentPath(const Base:string):string;
var Attempt:Integer;
begin
  if FFileLocks=nil then FFileLocks:=TTournamentFileLocks.Create;
  for Attempt:=0 to 99 do begin
    if Attempt>0 then Sleep(1);
    {$IFDEF GWDGUI_NONINTERACTIVE_TEST}
    if (Attempt=0) and (TestFirstTimestamp<>'') then
      Result:=Base+'.'+TestFirstTimestamp+TournamentExtension
    else
    {$ENDIF}
      Result:=Base+'.'+TournamentTimestamp+TournamentExtension;
    if FileExists(Result+'.lock') then Continue;
    try FFileLocks.Acquire(Result);
    except on E:EInvalidOperation do begin
      if FileExists(Result+'.lock') then Continue;
      raise;
    end;end;
    if not FileExists(Result) and not DirectoryExists(Result) and
       not FileExists(ChangeFileExt(Result,GameFileExtension)) and
       not DirectoryExists(ChangeFileExt(Result,GameFileExtension)) then Exit;
  end;
  raise EInOutError.Create('Could not reserve a unique tournament filename');
end;

procedure TTournamentDialog.EnsureStoragePaths;
var
  DirectoryName: string;
begin
  if FFileName = '' then
  begin
    DirectoryName := IncludeTrailingPathDelimiter(GetAppConfigDir(False)) + 'tournaments';
    if not ForceDirectories(DirectoryName) then
      raise EInOutError.Create('Could not create tournament recovery directory');
    FFileName := ReserveTournamentPath(IncludeTrailingPathDelimiter(DirectoryName)+
      SafeFileNameText(FTournamentNameEdit.Text));
  end;
  if FPdnFileName = '' then
    FPdnFileName := ChangeFileExt(ExpandFileName(FFileName), GameFileExtension);
  if not FPdnFileOwned then
    FPdnFileName := UnusedTournamentPdnPath(FPdnFileName,FProfile.FileFormat);
  if Assigned(FOnTargets) then FOnTargets(Self,FFileName,FPdnFileName,FTournamentId);
  if FFileLocks=nil then FFileLocks:=TTournamentFileLocks.Create;
  FFileLocks.Acquire(FFileName);FFileLocks.Acquire(FPdnFileName);
end;

function TTournamentDialog.PdnFileName: string;
begin
  if not FReadOnly then EnsureStoragePaths;
  Result := FPdnFileName;
end;

procedure TTournamentDialog.NoteSuccessfulSave;
begin
  FStorageError:='';
  if FLastSaveFailure='' then Exit;
  FLastSaveFailure:='';
  LogEvent('Tournament saved again after an earlier failure');
  // Persist the recovery notice before a reset can detach the saved file.
  SaveTimerTick(nil);
end;

function TTournamentDialog.WritePending:Boolean;
begin
  Result:=(FWriter<>nil) and FWriter.Pending;
end;

procedure TTournamentDialog.StorageFailed(const Problem:string);
begin
  FStorageError:=Problem;
  if FLastSaveFailure<>Problem then begin
    FLastSaveFailure:=Problem;
    LogEvent('Save failed: '+Problem,lsError);
  end;
  FSaveTimer.Enabled:=False;
  FRunning:=False;
  LeaveEngineQueue;
  if FTimer<>nil then FTimer.Enabled:=ActiveRunningGameCount>0;
end;

procedure TTournamentDialog.LogSaveFailed(const Problem:string);
begin
  if (FLastSaveFailure='') and (FLogSaveError<>Problem) then begin
    FLogSaveError:=Problem;
    LogEvent('Could not save tournament log: '+Problem,lsError);
    FSaveTimer.Enabled:=False;
  end;
end;

procedure TTournamentDialog.SubmitWrite(Job:TTournamentWrite;Async:Boolean);
begin
  try
    if FWriter=nil then FWriter:=TTournamentWriter.Create;
    FWritingLog:=Job.Header=nil;
    FWriter.Submit(Job);
  except
    Job.Free;
    raise;
  end;
  ClearPendingSave;
  if Async then FWriterTimer.Enabled:=True
  else FinishWrite(True);
end;

procedure TTournamentDialog.FinishWrite(Wait:Boolean);
var Job:TTournamentWrite;WasAsync:Boolean;
begin
  if not WritePending then Exit;
  Job:=FWriter.Collect(Wait);
  if Job=nil then Exit;
  WasAsync:=FWriterTimer.Enabled;
  FWriterTimer.Enabled:=False;
  try
    if Job.Error<>'' then begin
      FLogDirty:=True;
      if Job.Header<>nil then begin
        FPublicationPath:='';
        FPdnPublishedHash:=FBeforeWriteHash;
        FPdnFileOwned:=FBeforeWriteOwned;
        FPreviousHash:=FBeforeWriteHash;
      end;
      // A barrier (load, export or shutdown) may observe the failure before
      // the completion timer does. In either case keep it visible to the CLI.
      if WasAsync and Wait then begin
        if FWritingLog then LogSaveFailed(Job.Error) else StorageFailed(Job.Error);
      end;
      raise EInOutError.Create(Job.Error);
    end;
    FSavedEvents:=Job.FirstEvent+Job.Events.Count;
    if Job.Text<>'' then begin
      FPublicationStamp:=Job.Stamp;
      {$IFDEF GWDGUI_NONINTERACTIVE_TEST}Inc(FTestPublicationWrites);{$ENDIF}
    end;
  finally Job.Free;end;
end;

procedure TTournamentDialog.WriterTick(Sender:TObject);
var LogOnly:Boolean;
begin
  if not WritePending then Exit;
  LogOnly:=FWritingLog;
  try
    FinishWrite(False);
    if WritePending then Exit;
    if FDeferredResult or FDeferredLaunch then
      AutoSaveTournament(not FDeferredResult,True,True)
    else if FDeferredLog then SaveTimerTick(Sender);
  except
    on E:Exception do begin
      if LogOnly then begin
        LogSaveFailed(E.Message);
        if FDeferredResult or FDeferredLaunch then
          AutoSaveTournament(not FDeferredResult,True,True);
      end else StorageFailed(E.Message);
      UpdateButtons;
    end;
  end;
end;

procedure TTournamentDialog.AutoSaveTournament(LaunchOnly,Delta,Async:Boolean);
begin
  if FLoadingTournament or FReadOnly then Exit;
  Async:=Async and not FClosing;
  if Async and WritePending then begin
    // Keep only dirty row numbers. Their current values and all intervening
    // events go into the next snapshot, in the same order as the game log.
    if LaunchOnly then FDeferredLaunch:=True else FDeferredResult:=True;
    Exit;
  end;
  try
    FinishWrite(True);
    if FDeferredResult then LaunchOnly:=False;
    ReadSettings(False);ReadForfeit(True);MaxConcurrentGames;
    EnsureStoragePaths;
    Delta:=(Delta or LaunchOnly) and FileExists(FFileName) and (FStorageError='');
    SaveWithPublication(LaunchOnly,Delta,Async and Delta and (FStorageError=''));
    FFileLocks.KeepOnly(FFileName,FPdnFileName);
    if not WritePending then NoteSuccessfulSave;
  except
    on E:Exception do StorageFailed(E.Message);
  end;
  if not FClosing then UpdateButtons;
end;

function TTournamentDialog.GameRecord(ARow: Integer): TTournamentGameRecord;
begin
  if (ARow < 1) or (ARow >= FGrid.RowCount) then
    raise ERangeError.Create('Tournament row is outside the pairing grid');
  while FGameRecords.Count < ARow do
    FGameRecords.Add(TTournamentGameRecord.Create);
  Result := TTournamentGameRecord(FGameRecords[ARow - 1]);
end;

function TTournamentDialog.CaptureGamePdn(AGame: TObject): string;
var Options:TGameTreePdnRenderOptions;
begin
  Options:=DefaultGameTreePdnRenderOptions;Options.FileFormat:=FProfile.FileFormat;
  Options.LosslessPgn:=FProfile.FileFormat=gffPgn;
  Result := GameTreeToPdnTextEx(TRunningGame(AGame).GameTree,Options);
end;

procedure TTournamentDialog.PairingPopupOpen(Sender:TObject);
begin
  FDiagnosticsItem.Enabled:=(FGrid.Row>0) and (FGrid.Row<=FGameRecords.Count) and
    (GameRecord(FGrid.Row).Diagnostics<>'');
end;

procedure TTournamentDialog.ShowLaunchDiagnostics(Sender:TObject);
begin
  PairingPopupOpen(Sender);
  if FDiagnosticsItem.Enabled then
    ShowGuiTextDialog(Self,'Engine diagnostics - game '+IntToStr(FGrid.Row),
      GameRecord(FGrid.Row).Diagnostics);
end;

procedure TTournamentDialog.CaptureGameOptions(Row:Integer; AGame:TObject);
var R:TTournamentGameRecord; Game:TRunningGame; I:Integer;
  procedure CompareLast(const Key,Name:string;const Current:TRecordedOptions);
  var Previous:TRecordedOptions;Changed:string; Last,J:Integer; Other:TTournamentGameRecord; Latest:Int64;
  begin
    Last:=0;Latest:=0;
    for J:=1 to FGameRecords.Count do begin
      Other:=GameRecord(J);
      if (J=Row) or (Other.LaunchOrder<=Latest) or (Other.LaunchOrder>=R.LaunchOrder) then Continue;
      if Other.WhiteEngineKey=Key then Previous:=Other.WhiteOptions
      else if Other.BlackEngineKey=Key then Previous:=Other.BlackOptions
      else Continue;
      Last:=J;Latest:=Other.LaunchOrder;
    end;
    if Last=0 then Exit;
    Changed:=ChangedOptions(Previous,Current);
    if Changed<>'' then LogEvent(Format('%s options changed since game %d: %s (game %d)',
      [Name,Last,Changed,Row]),lsWarning);
  end;
begin
  R:=GameRecord(Row);
  Game:=TRunningGame(AGame);
  if (R.LaunchOrder<>0) or (Game.GameOptions(gsWhite)='') or (Game.GameOptions(gsBlack)='') then Exit;
  // Reschedules and concurrent games need not initialize in grid order.
  for I:=1 to FGameRecords.Count do R.LaunchOrder:=Max(R.LaunchOrder,GameRecord(I).LaunchOrder);
  Inc(R.LaunchOrder);
  MarkChanged(Row);
  R.WhiteOptions:=RecordOptions(Game.GameOptions(gsWhite));
  R.BlackOptions:=RecordOptions(Game.GameOptions(gsBlack));
  CompareLast(R.WhiteEngineKey,FGrid.Cells[TournamentColWhite,Row],R.WhiteOptions);
  CompareLast(R.BlackEngineKey,FGrid.Cells[TournamentColBlack,Row],R.BlackOptions);
end;

procedure TTournamentDialog.CaptureTournamentGame(
  ARunningGame: TTournamentRunningGame; AGame: TObject);
var R:TTournamentGameRecord;Info:TGameInterruption;
begin
  if (ARunningGame = nil) or not (AGame is TRunningGame) then Exit;
  try
    R:=GameRecord(ARunningGame.Row);
    MarkChanged(ARunningGame.Row,True);
    CaptureGameOptions(ARunningGame.Row,AGame);
    R.LaunchDiagnostics:=TRunningGame(AGame).LaunchDiagnostics;
    Info:=TRunningGame(AGame).Interruption;
    if ARunningGame.RefereeStop and not (TRunningGame(AGame).State in [gosGameOver,gosError]) then begin
      Info:=Default(TGameInterruption);
      Info.Kind:=ikRefereeStop;
    end;
    R.RecordInterruption(Info);
    if R.LaunchRetry=lrScheduled then begin
      if TRunningGame(AGame).EnginesReady then R.LaunchRetry:=lrSucceeded
      else if R.LaunchDiagnostics<>'' then R.LaunchRetry:=lrFailed
      else R.LaunchRetry:=lrNone;
    end;
    if FProfile.FileFormat=gffPgn then GameRecord(ARunningGame.Row).StartDate:=FormatDateTime('yyyy.mm.dd',TRunningGame(AGame).StartedAt);
    GameRecord(ARunningGame.Row).RecordPlayedGame(CaptureGamePdn(AGame),
      TRunningGame(AGame).ResultText);
    ARunningGame.PendingCapture := False;
    ARunningGame.CaptureError := '';
  except
    on E: Exception do
    begin
      ARunningGame.Active := False;
      ARunningGame.PendingCapture := True;
      ARunningGame.CaptureError := 'Could not capture finished game: ' + E.Message;
      GameRecord(ARunningGame.Row).RecordCaptureFailure(TRunningGame(AGame).ResultText,
        ARunningGame.CaptureError);
      FGrid.Cells[TournamentColReason, ARunningGame.Row] := 'Capture failed: ' + ARunningGame.CaptureError;
      FRunning := False;
    end;
  end;
end;

procedure TTournamentDialog.MarkChanged(Row:Integer;Completed:Boolean);
var I:Integer;
begin
  if Completed then begin
    for I in FCompletedRows do if I=Row then Exit;
    SetLength(FCompletedRows,Length(FCompletedRows)+1);
    FCompletedRows[High(FCompletedRows)]:=Row;
  end;
  for I in FChangedRows do if I=Row then Exit;
  SetLength(FChangedRows,Length(FChangedRows)+1);
  FChangedRows[High(FChangedRows)]:=Row;
end;

function TTournamentDialog.RenderRow(Row:Integer):string;
begin
  Result:=GameRecord(Row).RenderGame(FProfile.FileFormat,FTournamentId,
    FTournamentNameEdit.Text,FGrid.Cells[TournamentColRound,Row],
    FGrid.Cells[TournamentColGame,Row],FGrid.Cells[TournamentColWhite,Row],
    FGrid.Cells[TournamentColBlack,Row],StartingFENForRow(Row));
end;

function TTournamentDialog.AppendResults:Boolean;
var I,Row:Integer;BatchText,Part:string;Info:TSearchRec;Ctx:TSHA1Context;Digest:TSHA1Digest;
begin
  Result:=False;
  if (Length(FCompletedRows)=0) or not FPdnFileOwned or
     (FPublicationPath<>FPdnFileName) or (FPublicationSize=0) then Exit;
  if FindFirst(FPdnFileName,faAnyFile,Info)<>0 then Exit;
  try
    if (Info.Size<>FPublicationSize) or (Info.Time<>FPublicationStamp) then Exit;
  finally FindClose(Info);end;
  BatchText:='';
  for I:=High(FCompletedRows) downto 0 do begin
    Row:=FCompletedRows[I];
    Part:=Trim(RenderRow(Row));
    if Part<>'' then BatchText+=LineEnding+Part+LineEnding;
  end;
  if BatchText='' then Exit;
  FPlannedText:=Trim(BatchText);FPlannedAppend:=True;
  SHA1Update(FPublicationContext,BatchText[1],Length(BatchText));
  Inc(FPublicationSize,Length(BatchText));
  Ctx:=FPublicationContext;
  SHA1Final(Ctx,Digest);
  FPdnPublishedHash:=SHA1Print(Digest);
  FVerifiedPdnFingerprint:=FPdnFileName+'|'+FPdnPublishedHash;
  Result:=True;
end;

// Commit row(s), events and the intended publication fingerprint together.
// A crash before publication leaves the previous fingerprint for repair.
procedure TTournamentDialog.SaveWithPublication(LaunchOnly,Delta,Async:Boolean);
var PriorHash:string;PriorOwned:Boolean;
begin
  PriorHash:=FPdnPublishedHash;
  PriorOwned:=FPdnFileOwned;
  FBeforeWriteHash:=PriorHash;FBeforeWriteOwned:=PriorOwned;
  FPlannedText:='';FPlannedAppend:=False;
  try
    try
      if not LaunchOnly then begin
        if FPreviousHash='' then FPreviousHash:=PriorHash;
        if not Delta or not AppendResults then PlanPublication;
      end;
    except
      // Even if planning the notation file failed, preserve the game records.
      FPlannedText:='';
      SaveTournamentSnapshot(FFileName,Delta,False);
      raise;
    end;
    SaveTournamentSnapshot(FFileName,Delta,Async);
    FPreviousHash:='';FPlannedText:='';
  except
    FPublicationPath:='';
    FPdnPublishedHash:=PriorHash;FPdnFileOwned:=PriorOwned;
    raise;
  end;
end;

procedure TTournamentDialog.WriteCurrentGames(Output:TStringStream);
var Row:Integer;
begin
  for Row:=1 to FGrid.RowCount-1 do
    if TournamentGridHasPairingAtRow(FGrid,Row) and GameRecord(Row).HasRecord and
      not SameText(FGrid.Cells[TournamentColReason,Row],'Bye') then
      Output.WriteString(Trim(RenderRow(Row))+LineEnding+LineEnding);
end;

procedure TTournamentDialog.PlanPublication;
var
  PdnText, PublishedText, ActualHash, PublishedHash, Fingerprint: string;
  Output: TStringStream;
  OwnedContent: Boolean;
begin
  Output := TStringStream.Create('');
  try
    WriteCurrentGames(Output);
    PdnText := Output.DataString;
  finally
    Output.Free;
  end;
  if (Trim(PdnText) = '') and
    (not FPdnFileOwned or not FileExists(FPdnFileName)) then
    Exit;
  PublishedText := Trim(PdnText) + LineEnding;
  PublishedHash := SHA1Print(SHA1String(PublishedText));
  ActualHash := '';
  if FPdnFileOwned then
  begin
    OwnedContent := False;
    if FileExists(FPdnFileName) then
    begin
      ActualHash := SHA1Print(SHA1File(FPdnFileName));
      Fingerprint := FPdnFileName + '|' + ActualHash;
      if FPdnPublishedHash = '' then
      begin
        // Older snapshots had no fingerprint. Exact projection equality plus
        // the tournament identity safely establishes the first fingerprint.
        OwnedContent := (ActualHash = PublishedHash) and
          TournamentPdnMatchesId(FPdnFileName, FTournamentId,FProfile.FileFormat);
      end
      else
        OwnedContent := ((ActualHash = FPdnPublishedHash) or (ActualHash=FPreviousHash)) and
          ((FVerifiedPdnFingerprint = Fingerprint) or
           TournamentPdnMatchesId(FPdnFileName, FTournamentId,FProfile.FileFormat));
    end;
    if not OwnedContent then
    begin
      if FPdnPublishedHash = '' then
        FStorageNotice := 'Preserved unverified prior '+FProfile.FormatName+': ' + ExtractFileName(FPdnFileName)
      else
        FStorageNotice := 'Preserved changed '+FProfile.FormatName+': ' + ExtractFileName(FPdnFileName);
      FLegacyPdnFileName := FPdnFileName;
      FPdnFileOwned := False;
      FPdnPublishedHash := '';
      FPdnFileName := UnusedTournamentPdnPath(FPdnFileName,FProfile.FileFormat);
    end;
  end;
  FFileLocks.Acquire(FPdnFileName);
  // Check ownership and the actual file before skipping a replacement.
  if not FPdnFileOwned or (ActualHash <> PublishedHash) then
  begin
    FPlannedText:=PublishedText;FPlannedReplace:=FPdnFileOwned;
  end;
  FPublicationPath:=FPdnFileName;
  FPublicationSize:=Length(PublishedText);
  FPublicationStamp:=FileAge(FPdnFileName);
  SHA1Init(FPublicationContext);
  SHA1Update(FPublicationContext,PublishedText[1],Length(PublishedText));
  FPdnPublishedHash := PublishedHash;
  FPdnFileOwned := True;
  FVerifiedPdnFingerprint := FPdnFileName + '|' + FPdnPublishedHash;
end;

procedure TTournamentDialog.PopulateEngines(const View: IEngineRegistryView);
var
  I: Integer;
begin
  FEngineCheckList.Items.BeginUpdate;
  try
  FEngineCheckList.Clear;FTimeForfeitCombo.Clear;FTimeForfeitCombo.Items.Add('Orchestrator');FTimeForfeitCombo.ItemIndex:=0;
  FRegistry := View;
  FEngines := FRegistry.Engines;
  for I := 0 to FEngines.Count - 1 do
  begin
    if not (FEngines[I].Kind in FProfile.EngineKinds) then Continue;
    FEngineCheckList.Items.AddObject(DisplayNameForEngine(FEngines[I]),
      FEngines[I]);
    FEngineCheckList.Checked[FEngineCheckList.Items.Count-1] := True;
    if FEngines[I].Kind<>eekDxp then FTimeForfeitCombo.Items.AddObject(DisplayNameForEngine(FEngines[I]),FEngines[I]);
  end;
  finally FEngineCheckList.Items.EndUpdate;end;
end;

procedure TTournamentDialog.RefreshUnpairedEngines;
begin
  if FClosing or FLoadingTournament or FReadOnly or IsRunning then Exit;
  if TournamentPairingGridIsEmpty(FGrid) then RefreshRegistrations;
end;

procedure TTournamentDialog.RefreshParticipantLabels;
var Row:Integer; Notices:TStringList;
  procedure UpdateLabel(Col:Integer; Engine:TExternalEngineDefinition);
  var OldName,NewName,Notice:string;
  begin
    if Engine=nil then Exit;
    OldName:=FGrid.Cells[Col,Row];
    NewName:=DisplayNameForEngine(Engine);
    if OldName=NewName then Exit;
    FGrid.Cells[Col,Row]:=NewName;
    Notice:=OldName+' is now called '+NewName;
    if Notices.IndexOf(Notice)<0 then begin
      Notices.Add(Notice);
      LogEvent(Notice);
    end;
  end;
begin
  Notices:=TStringList.Create;
  try
    for Row:=1 to FGrid.RowCount-1 do if TournamentGridHasPairingAtRow(FGrid,Row) then begin
      UpdateLabel(TournamentColWhite,EngineForRow(Row,True));
      UpdateLabel(TournamentColBlack,EngineForRow(Row,False));
    end;
  finally Notices.Free;end;
end;

procedure TTournamentDialog.RefreshRegistrations;
var
  View: IEngineRegistryView;
  Selected: TStringList;
  Judge,Replacement: TExternalEngineDefinition;
  JudgeKey, JudgeLabel, Key: string;
  I, Row: Integer;
  Paired, MissingJudge: Boolean;
  procedure RequireRegistration(const Identity, OriginalId, Name: string);
  begin
    if (Identity <> '') and (TournamentRegistration(View.Engines, Identity, OriginalId) = nil) then
      raise EConvertError.Create('Engine "' + Name + '" was removed or its identity changed. ' +
        'Restore its original registration or create a new pairing. Existing results are preserved.');
  end;
begin
  View := CurrentEngineRegistry;
  if (View = FRegistry) and TournamentPairingGridIsEmpty(FGrid) then Exit;
  Paired := not TournamentPairingGridIsEmpty(FGrid);
  JudgeLabel := FTimeForfeitCombo.Text;
  Judge := nil;
  if FTimeForfeitCombo.ItemIndex > 0 then
    Judge := TExternalEngineDefinition(FTimeForfeitCombo.Items.Objects[FTimeForfeitCombo.ItemIndex]);
  MissingJudge := (FTimeForfeitCombo.ItemIndex > 0) and (Judge = nil);
  JudgeKey := EngineIdentityKey(Judge);
  // Validate against the stored identities before changing any controls. Neither
  // a matching caption nor the same registry slot proves it is the same player.
  if Paired then begin
    if Judge<>nil then RequireRegistration(JudgeKey,Judge.IdText,JudgeLabel);
    for Row := 1 to FGrid.RowCount - 1 do
      if TournamentGridHasPairingAtRow(FGrid, Row) then begin
        RequireRegistration(GameRecord(Row).WhiteEngineKey, GameRecord(Row).WhiteOriginalId, FGrid.Cells[TournamentColWhite, Row]);
        RequireRegistration(GameRecord(Row).BlackEngineKey, GameRecord(Row).BlackOriginalId, FGrid.Cells[TournamentColBlack, Row]);
      end;
  end;
  if View=FRegistry then Exit;
  if Judge<>nil then Judge:=TournamentRegistration(View.Engines,JudgeKey,Judge.IdText);
  Selected := TStringList.Create;
  try
    for I := 0 to FEngineCheckList.Items.Count - 1 do
      if FEngineCheckList.Checked[I] then begin
        Replacement:=TExternalEngineDefinition(FEngineCheckList.Items.Objects[I]);
        Replacement:=TournamentRegistration(View.Engines,EngineIdentityKey(Replacement),Replacement.IdText);
        if Replacement<>nil then Selected.Add(EngineIdentityKey(Replacement));
      end;
    FLoadingTournament := True;
    try
      PopulateEngines(View);
      for I := 0 to FEngineCheckList.Items.Count - 1 do begin
        Key := EngineIdentityKey(TExternalEngineDefinition(FEngineCheckList.Items.Objects[I]));
        FEngineCheckList.Checked[I] := Selected.IndexOf(Key) >= 0;
      end;
      if MissingJudge then
        FTimeForfeitCombo.ItemIndex := FTimeForfeitCombo.Items.AddObject(JudgeLabel,nil)
      else if JudgeKey <> '' then begin
        I := FTimeForfeitCombo.Items.IndexOfObject(Judge);
        if I <= 0 then I := FTimeForfeitCombo.Items.AddObject('Missing engine: '+JudgeLabel,nil);
        FTimeForfeitCombo.ItemIndex := I;
      end;
      if Paired then RefreshParticipantLabels;
      UpdateDepthControls;
      FAcceptedTournamentSignature := TournamentSignature;
    finally FLoadingTournament := False; end;
  finally Selected.Free; end;
  UpdateButtons;
  UpdateCrossTable;
end;

function TTournamentDialog.EngineByDisplayName(
  const AName: string): TExternalEngineDefinition;
var
  I: Integer;
begin
  I := FEngineCheckList.Items.IndexOf(AName);
  if I >= 0 then Exit(TExternalEngineDefinition(FEngineCheckList.Items.Objects[I]));
  // Legacy tournament files without identity keys used the full picker label.
  Result := nil;
  for I := 0 to FEngines.Count - 1 do
    if SameText(LegacyTournamentEngineLabel(FEngines[I], I + 1), AName) then
      Exit(FEngines[I]);
end;

function TTournamentDialog.EngineForRow(ARow: Integer; White: Boolean): TExternalEngineDefinition;
var Key,OriginalId: string; Col: Integer; RecordData: TTournamentGameRecord;
begin
  Result := nil;
  RecordData := GameRecord(ARow);
  if White then begin Key := RecordData.WhiteEngineKey; Col := TournamentColWhite; end
  else begin Key := RecordData.BlackEngineKey; Col := TournamentColBlack; end;
  if Key = '' then
  begin
    Result := EngineByDisplayName(FGrid.Cells[Col, ARow]);
  end else begin
    if White then OriginalId:=RecordData.WhiteOriginalId else OriginalId:=RecordData.BlackOriginalId;
    Result:=TournamentRegistration(FEngines,Key,OriginalId);
    // Keep the pairing key stable for SPRT and live CLI bindings, even after a rename.
    if Pos('|cfg2:',Key)>0 then Exit;
  end;
  if Result=nil then Exit;
  if White then begin
    RecordData.WhiteEngineKey:=EngineIdentityKey(Result);
    RecordData.WhiteOriginalId:=Result.IdText;
  end else begin
    RecordData.BlackEngineKey:=EngineIdentityKey(Result);
    RecordData.BlackOriginalId:=Result.IdText;
  end;
end;

function TTournamentDialog.EngineKeyForName(const AName: string): string;
var
  Engine: TExternalEngineDefinition;
begin
  Result := '';
  Engine := EngineByDisplayName(AName);
  if Engine <> nil then
    Result := EngineIdentityKey(Engine);
end;

procedure TTournamentDialog.CollectSelectedEngines(AEngines: TStrings);
begin
  CollectSelectedTournamentEngineNames(FEngineCheckList, AEngines);
end;

procedure TTournamentDialog.ConfigurePairingGridColumns;
  function AddColumn(const ATitle: string; AWidth: Integer;
    AReadOnly: Boolean): TGridColumn;
  begin
    Result := FGrid.Columns.Add;
    Result.Title.Caption := ATitle;
    Result.Width := AWidth;
    Result.ReadOnly := AReadOnly;
  end;

begin
  FGrid.Columns.Clear;
  AddColumn('Game', FGrid.ColWidths[TournamentColGame], True);
  AddColumn('Round', FGrid.ColWidths[TournamentColRound], True);
  AddColumn('White', FGrid.ColWidths[TournamentColWhite], True);
  AddColumn('Black', FGrid.ColWidths[TournamentColBlack], True);
  AddColumn('Result', FGrid.ColWidths[TournamentColResult], True);
  AddColumn('Reason', FGrid.ColWidths[TournamentColReason], True);

  FGrid.Cells[TournamentColGame, 0] := 'Game';
  FGrid.Cells[TournamentColRound, 0] := 'Round';
  FGrid.Cells[TournamentColWhite, 0] := 'White';
  FGrid.Cells[TournamentColBlack, 0] := 'Black';
  FGrid.Cells[TournamentColResult, 0] := 'Result';
  FGrid.Cells[TournamentColReason, 0] := 'Reason';
end;

procedure TTournamentDialog.CollectPairingRows(AWhiteEngines, ABlackEngines,
  AResults: TStrings);
begin
  CollectTournamentPairingRows(FGrid, AWhiteEngines, ABlackEngines, AResults);
end;

procedure TTournamentDialog.CollectRoundRows(ARounds: TStrings);
begin
  CollectTournamentRoundRows(FGrid, ARounds);
end;

function TTournamentDialog.CreatePairing(out AMessage:string;CommandMode:Boolean):Boolean;
var
  C:TSprtConfig;
  BlackEngines: TStringList;
  PairingPositions:TStringList;
  Engines: TStringList;
  PairingRound: TTournamentPairingRound;
  Results: TStringList;
  Rounds: TStringList;
  WhiteEngines: TStringList;
  I:Integer;
begin
  Result:=False;AMessage:='';
  if FReadOnly or IsRunning or (FStorageError <> '') then
    Exit;
  if PendingInvalidatingChange then
    Exit;
  try RefreshRegistrations;ReadSettings;MaxConcurrentGames;
  except on E:Exception do begin AMessage:=E.Message;Exit;end;end;
  Engines := TStringList.Create;
  WhiteEngines := TStringList.Create;
  BlackEngines := TStringList.Create;
  Results := TStringList.Create;
  Rounds := TStringList.Create;PairingPositions:=TStringList.Create;
  try
    CollectSelectedEngines(Engines);
    if Engines.Count < 2 then
    begin
      AMessage:='Select at least two engines.';
      Exit;
    end;
    CollectPairingRows(WhiteEngines, BlackEngines, Results);
    CollectRoundRows(Rounds);
    if TournamentRoundRobinIndexIsSwiss(FRoundRobinGroup.ItemIndex) and
      not TournamentAllResultsKnown(WhiteEngines, BlackEngines, Results,FProfile.FileFormat) then
    begin
      AMessage:='Finish the current Swiss round first.';
      Exit;
    end;

    if FBallotPositions.Count>0 then begin
      PairingPositions.Assign(FBallotPositions);
      if FShuffleOpeningPairs.Checked then ShuffleOpeningPairs(PairingPositions);
      PairingRound:=BuildBallotPairingRound(Engines,PairingPositions);
    end else PairingRound := BuildTournamentPairingRound(
      TournamentRoundRobinIndexIsSwiss(FRoundRobinGroup.ItemIndex),
      TournamentRoundRobinIndexIsDouble(FRoundRobinGroup.ItemIndex), Engines,
      WhiteEngines, BlackEngines, Results, Rounds,FProfile.FileFormat);
    if PairingRound.HasRepeat then begin
      if CommandMode then begin AMessage:='Repeated Swiss pairing requires GUI confirmation';Exit;end;
      if ShowGuiConfirmationDialog(Self,'Tournament',
        'The proposed Swiss round includes repeated opponents.'+LineEnding+
        'Continue with repeated pairing?','Continue','',mrCancel)<>mrYes then Exit;
    end;
    if not TournamentRoundRobinIndexIsSwiss(FRoundRobinGroup.ItemIndex) then
    begin
      if not StartNewTournamentStorage then Exit;
      if HasStartedPlay then begin
       C:=FSprt.Config;C.BeforePlay:=False;C.HasStarted:=True;FSprt.SetConfig(C);
      end;
      ClearTournamentGameRefs;
      ClearTournamentPairingGrid(FGrid);
    end;
    if PairingPositions.Count>0 then begin
      FBallotPositions.Assign(PairingPositions);
      FStartingFENEdit.Text:=FBallotPositions[0];
    end;
    ApplyTournamentPairingRoundToGrid(FGrid, PairingRound,FProfile.FileFormat);
    if FBallotPositions.Count>0 then
      for I:=0 to High(PairingRound.Pairings) do
        GameRecord(I+1).StartingFEN:=PairingRound.Pairings[I].StartingFEN;
    FAcceptedTournamentSignature := TournamentSignature;
    if FInvalidationPanel <> nil then
      FInvalidationPanel.Visible := False;
    AdjustPairingGridColumnWidths;
    UpdateCrossTable;
  finally
    PairingPositions.Free;Rounds.Free;
    Results.Free;
    BlackEngines.Free;
    WhiteEngines.Free;
    Engines.Free;
  end;
  LogEvent('Pairing created. Games scheduled: '+IntToStr(FGrid.RowCount-1));
  AutoSaveTournament;
  AMessage:=FStorageError;Result:=FStorageError='';
end;

procedure TTournamentDialog.ConfigureNewTournament(const Settings:TTournamentMatchSettings);
var I:Integer;A,B:TExternalEngineDefinition;C:TSprtConfig;
begin
  if FReadOnly or IsRunning or (FFileName<>'') or not TournamentPairingGridIsEmpty(FGrid) then
    raise EInvalidOperation.Create('Configure requires a fresh unpublished tournament');
  A:=FindEngineByIdentityKey(FEngines,Settings.Engine1Key);
  B:=FindEngineByIdentityKey(FEngines,Settings.Engine2Key);
  if (A=nil) or (B=nil) or not (A.Kind in FProfile.EngineKinds) or
    not (B.Kind in FProfile.EngineKinds) then raise EConvertError.Create('Choose two distinct engines for this game');
  ValidateEnginePair(A,B,Settings.FixedDepth);
  ValidateDepthSettings(Settings.FixedDepth,Settings.DepthTimeoutSeconds,
    Settings.HasTime or Settings.HasMoves or Settings.HasIncrement or Settings.HasTimeForfeit);
  if (EngineIdentityKey(A)<>Settings.Engine1Key) or (EngineIdentityKey(B)<>Settings.Engine2Key) then
    raise EConvertError.Create('Engine registration changed while configuring');
  if A.RegistrationProblem<>'' then raise EConvertError.Create(A.RegistrationProblem);
  if B.RegistrationProblem<>'' then raise EConvertError.Create(B.RegistrationProblem);
  DisableAlign;FLoadingTournament:=True;
  try
    if Settings.Name<>'' then FTournamentNameEdit.Text:=Settings.Name;
    for I:=0 to FEngineCheckList.Items.Count-1 do
      FEngineCheckList.Checked[I]:=(FEngineCheckList.Items.Objects[I]=A) or (FEngineCheckList.Items.Objects[I]=B);
    FRoundRobinGroup.ItemIndex:=TournamentPairingIndexDoubleRoundRobin;
    if Settings.FixedDepth>0 then FDepthEdit.Text:=IntToStr(Settings.FixedDepth) else FDepthEdit.Clear;
    FDepthTimeoutEdit.Text:=IntToStr(Settings.DepthTimeoutSeconds);
    if Settings.HasTime then begin FTimeUnitCombo.ItemIndex:=1;FMinutesEdit.Text:=FloatToStr(Settings.Seconds);end;
    if Settings.HasMoves then FMovesEdit.Text:=IntToStr(Settings.Moves);
    if Settings.HasIncrement then FIncrementEdit.Text:=FloatToStr(Settings.Increment);
    FAdaptive.Checked:=not Settings.DisableAdaptiveConcurrency;
    if Settings.HasConcurrency then FConcurrentGamesEdit.Text:=IntToStr(Settings.Concurrency);
    if Settings.HasTimeForfeit then SetForfeit(Settings.TimeForfeit);
    ReadSettings;MaxConcurrentGames;
    if Settings.Ballot<>'' then LoadBallotFromFile(Settings.Ballot);
    FShuffleOpeningPairs.Checked:=Settings.ShuffleOpeningPairs;ReadSettings;
    FAcceptedTournamentSignature:=TournamentSignature;
    C:=FSprt.Config;C.CandidateKey:=Settings.Engine1Key;C.BaselineKey:=Settings.Engine2Key;FSprt.SetConfig(C);
  finally FLoadingTournament:=False;EnableAlign;end;
  UpdateButtons;RefreshSprt;RefreshLayout;
end;

function TTournamentDialog.AbandonUnpublished:Boolean;
begin
  Result:=(not IsRunning) and (FFileName='') and TournamentPairingGridIsEmpty(FGrid) and (FGameRecords.Count=0);
  if Result then FLoadingTournament:=True; // destructor must not autosave an abandoned setup
end;

function TTournamentDialog.HasStartedPlay:Boolean;
var I:Integer;R:TTournamentGameRecord;Reason:string;
begin
 Result:=FSprt.Config.HasStarted or (FRunningGames.Count>0);
 if Result then Exit;
 for I:=0 to FGameRecords.Count-1 do begin
  R:=TTournamentGameRecord(FGameRecords[I]);
  if R.HasRecord or (R.Attempt>1) or (R.StartDate<>'') then Exit(True);
 end;
 for I:=1 to FGrid.RowCount-1 do begin
  Reason:=FGrid.Cells[TournamentColReason,I];
  if (TournamentRowState(Reason) in [rsRunning,rsStopping]) or
    ((Reason<>'') and not TournamentReasonIsTransient(Reason)) then Exit(True);
 end;
end;
procedure TTournamentDialog.NoteSprtStarted;
var C:TSprtConfig;
begin C:=FSprt.Config;C.HasStarted:=True;FSprt.SetConfig(C);end;
procedure TTournamentDialog.SprtChanged(Sender:TObject);
var C:TSprtConfig;
begin
 if FLoadingTournament then Exit;
 C:=FSprt.Config;C.HasStarted:=HasStartedPlay;C.Stored:=True;
 C.BeforePlay:=not C.HasStarted and (C.CandidateKey<>'') and (C.BaselineKey<>'');
 FSprt.SetConfig(C);FSprtKey:='';RefreshSprt;
 if (FFileName<>'') or not TournamentPairingGridIsEmpty(FGrid) then AutoSaveTournament;
end;
procedure TTournamentDialog.RefreshSprt;
var Names,Keys:TStringList;Rows:TComparisonRows;Pairs:TSprtPairs;C:TSprtConfig;I:Integer;Key:string;
 Data:TJSONArray;Settings:TJSONObject;CandidateOptions,BaselineOptions:string; R:TTournamentGameRecord;
 procedure CompareOptions(var Reference:string;const Current:string);
 begin
   if Current='' then Exit;
   if Reference='' then Reference:=Current
   else if Reference<>Current then FMixedOptions:=True;
 end;
 procedure Participant(const Identity,Name:string);
 begin if (Identity<>'') and (Keys.IndexOf(Identity)<0) then begin Keys.Add(Identity);Names.Add(Name);end;end;
begin
 if (FSprt=nil) or FLoadingTournament or FClosing then Exit;
 Names:=TStringList.Create;Keys:=TStringList.Create;
 try
  Rows:=ComparisonRows;
  for I:=0 to High(Rows) do begin
   Participant(Rows[I].WhiteKey,FGrid.Cells[TournamentColWhite,I+1]);
   Participant(Rows[I].BlackKey,FGrid.Cells[TournamentColBlack,I+1]);
  end;
  if Length(Rows)=0 then for I:=0 to FEngineCheckList.Items.Count-1 do
   if FEngineCheckList.Checked[I] then Participant(EngineIdentityKey(TExternalEngineDefinition(FEngineCheckList.Items.Objects[I])),FEngineCheckList.Items[I]);
  FSprt.SetParticipants(Names,Keys);C:=FSprt.Config;
  if HasStartedPlay and not C.HasStarted then begin C.HasStarted:=True;FSprt.SetConfig(C);end;
  FSprtAmended:=FInstanceEvidenceAmended;
  FMixedOptions:=False;CandidateOptions:='';BaselineOptions:='';
  for I:=0 to High(Rows) do if
    (((Rows[I].WhiteKey=C.CandidateKey) and (Rows[I].BlackKey=C.BaselineKey)) or
     ((Rows[I].WhiteKey=C.BaselineKey) and (Rows[I].BlackKey=C.CandidateKey))) then
    begin
      FSprtAmended:=FSprtAmended or Rows[I].Amended;
      if (I>=FGameRecords.Count) or not TournamentResultIsKnown(Rows[I].Outcome) then Continue;
      R:=GameRecord(I+1);
      if Rows[I].WhiteKey=C.CandidateKey then begin
        CompareOptions(CandidateOptions,R.WhiteOptions.Signature);
        CompareOptions(BaselineOptions,R.BlackOptions.Signature);
      end else begin
        CompareOptions(CandidateOptions,R.BlackOptions.Signature);
        CompareOptions(BaselineOptions,R.WhiteOptions.Signature);
      end;
    end;
  FSprtAmended:=FSprtAmended or FMixedOptions;
  try
   if TournamentRoundRobinIndexIsSwiss(FRoundRobinGroup.ItemIndex) then
     raise EConvertError.Create('SPRT requires fixed colour-reversed pairs; Swiss is not supported');
   ValidateSprtConfig(C,True);
   Pairs:=CollectComparisonPairs(Rows,C.CandidateKey,C.BaselineKey,FBallotPositions,False);
   Data:=PairResultsJson(Pairs);Settings:=SprtConfigJson(C);
   try Key:=Data.AsJSON+Settings.AsJSON+BoolToStr(FSprtAmended,True);finally Data.Free;Settings.Free;end;
   if Key<>FSprtKey then begin FSprtReport:=EvaluateSprt(C,Pairs);FSprtKey:=Key;end;
   FSprtError:='';
  except on E:Exception do begin FSprtError:=E.Message;FSprtReport:=Default(TSprtReport);FSprtKey:='';end;end;
  FSprt.ShowReport(FSprtReport,FSprtError,IsRunning,FMixedOptions);
 finally Keys.Free;Names.Free;end;
end;
function TTournamentDialog.SprtSnapshot:TJSONObject;
begin
 RefreshSprt;
 if FSprtError<>'' then begin
  Result:=TJSONObject.Create;Result.Add('available',False);Result.Add('reason',FSprtError);Result.Add('model',SprtModel);
 end else Result:=SprtReportJson(FSprt.Config,FSprtReport,FSprtAmended);
 Result.Add('mixed_options',FMixedOptions);
end;

function TTournamentDialog.ComparisonRows:TComparisonRows;
var Row,N:Integer;R:TTournamentGameRecord;
begin
 Result:=nil;SetLength(Result,Max(0,FGrid.RowCount-1));N:=0;
 for Row:=1 to FGrid.RowCount-1 do if TournamentGridHasPairingAtRow(FGrid,Row) then begin
  Result[N].Number:=StrToIntDef(FGrid.Cells[TournamentColGame,Row],Row);
  Result[N].Opening:=StrToIntDef(FGrid.Cells[TournamentColRound,Row],0);
  Result[N].Fen:=Trim(FStartingFENEdit.Text);if Result[N].Fen='' then Result[N].Fen:=FVariant.DefaultStartingFEN;
  R:=nil;if Row<=FGameRecords.Count then R:=TTournamentGameRecord(FGameRecords[Row-1]);
  if R<>nil then begin
   if R.StartingFEN<>'' then Result[N].Fen:=R.StartingFEN;
   Result[N].WhiteKey:=R.WhiteEngineKey;Result[N].BlackKey:=R.BlackEngineKey;
   Result[N].Outcome:=ParseTournamentResult(R.EffectiveResult,FProfile.FileFormat);
   Result[N].Amended:=(R.ManualResult<>'') or (R.Attempt>1);
  end else Result[N].Outcome:=ParseTournamentResult(FGrid.Cells[TournamentColResult,Row],FProfile.FileFormat);
  if Result[N].WhiteKey='' then Result[N].WhiteKey:=EngineKeyForName(FGrid.Cells[TournamentColWhite,Row]);
  if Result[N].BlackKey='' then Result[N].BlackKey:=EngineKeyForName(FGrid.Cells[TournamentColBlack,Row]);
  Inc(N);
 end;
 SetLength(Result,N);
end;
function TTournamentDialog.PersistenceError(IncludeLog:Boolean):string;
var I:Integer;
begin
  Result:=FStorageError;
  if IncludeLog and (Result='') then Result:=FLogSaveError;
  for I:=0 to FGameRecords.Count-1 do begin
    if Result<>'' then Exit;
    Result:=TTournamentGameRecord(FGameRecords[I]).CaptureError;
  end;
end;

function TTournamentDialog.PlayIdle:Boolean;
begin
  // The last score can arrive before the scheduler emits its summary.
  Result:=not IsRunning and not FRefereeStopPending and (FInstances=nil);
end;

function TTournamentDialog.Finalized(const SaveError:string):Boolean;
begin
  Result:=PlayIdle and not WritePending and not FLogDirty and (SaveError='') and (FFileName<>'');
end;

function TTournamentDialog.PrepareCliShutdown(out Problem:string):Boolean;
begin
  Problem:='';
  Result:=PlayIdle;
  if not Result then Exit;
  SaveTimerTick(nil);
  Problem:=PersistenceError(True);
  if (Problem='') and (FLogDirty or (FFileName='')) then
    Problem:='Tournament has unsaved data';
  if Problem='' then Result:=SettingsSignature=FSavedSettingsSignature;
end;

function TTournamentDialog.MatchSnapshot(const Engine1Key,Engine2Key:string;IncludePairs:Boolean):TJSONObject;
var Row,Total,Done,ActiveCount,Pending,Unresolved,Retries,Recovered,Failed,Crashed,Stopped,Wins,Draws,Losses,Manual,Pairs,I,N:Integer;
 R:TTournamentGameRecord;FirstReason,AttentionReason,Reason,State,Err:string;
 Rows:TComparisonRows;OpeningPairs:TSprtPairs;Score:Double;Known:Boolean;
begin
 Total:=FGrid.RowCount-1;N:=FBallotPositions.Count;if N=0 then N:=1;
 if (Engine1Key=Engine2Key) or (Total<>2*N) or (FGameRecords.Count<Total) then raise EInvalidOperation.Create('MATCH_CHANGED');
 Rows:=ComparisonRows;
 OpeningPairs:=CollectComparisonPairs(Rows,Engine1Key,Engine2Key,FBallotPositions,True);
 Done:=0;ActiveCount:=0;Pending:=0;Unresolved:=0;Crashed:=0;Stopped:=0;Retries:=0;Recovered:=0;Failed:=0;Wins:=0;Draws:=0;Losses:=0;Manual:=0;Pairs:=0;
 FirstReason:='';AttentionReason:='';Err:=PersistenceError(False);
 for Row:=1 to Total do begin
  R:=TTournamentGameRecord(FGameRecords[Row-1]);
  if R.Crashed then Inc(Crashed);
  if R.StoppedByReferee then Inc(Stopped);
  if LaunchRetryPending(Row) then Inc(Retries);
  case R.LaunchRetry of
    lrSucceeded: Inc(Recovered);
    lrFailed: Inc(Failed);
  end;
  Score:=CandidateScore(Rows[Row-1].Outcome,Rows[Row-1].WhiteKey=Engine1Key);Known:=Score>=0;
  Reason:=Trim(FGrid.Cells[TournamentColReason,Row]);
  if (FirstReason='') and (Reason<>'') then FirstReason:=Reason;
  if Known then begin
   Inc(Done);if R.ManualResult<>'' then Inc(Manual);
   if Score=0.5 then Inc(Draws) else if Score=1 then Inc(Wins) else Inc(Losses);
  end;
  if IsRowRunning(Row) then Inc(ActiveCount)
  else if not Known then
   if (Reason<>'') and not TournamentReasonIsTransient(Reason) then begin
    Inc(Unresolved);if AttentionReason='' then AttentionReason:=Reason;
   end else Inc(Pending);
 end;
 for I:=0 to High(OpeningPairs) do if (OpeningPairs[I].Scores[0]>=0) and (OpeningPairs[I].Scores[1]>=0) then Inc(Pairs);
 if Err<>'' then begin State:='error';Reason:=Err;end else begin
  Reason:=FirstReason;
  if FRefereeStopPending then State:='stopping' else if Done=Total then State:='completed'
  else if FRunning then begin if ActiveCount>0 then State:='running' else State:='waiting';end
  else if Unresolved>0 then begin State:='attention';Reason:=AttentionReason;end else State:='stopped';
 end;
 Result:=TJSONObject.Create;Result.Add('state',State);Result.Add('reason',Reason);Result.Add('games_total',Total);
 // Preserve the established game state on a log-only failure.
 if Err='' then Err:=FLogSaveError;
 Result.Add('storage_pending',FLogDirty or WritePending);
 Result.Add('storage_error',Err);
 Result.Add('finalized',(ActiveCount=0) and Finalized(Err));
 Result.Add('games_completed',Done);Result.Add('games_active',ActiveCount);Result.Add('games_pending',Pending);
 Result.Add('concurrency',FConcurrency.Maximum);
 Result.Add('adaptive_concurrency',FAdaptive.Checked);
 Result.Add('effective_concurrency',FConcurrency.Limit);
 Result.Add('trouble_level',FConcurrency.TroubleLevel);
 Result.Add('launch_failures',FConcurrency.Failures);
 Result.Add('cooldown_seconds',0);
 if FRunning then Result.Integers['cooldown_seconds']:=FConcurrency.CooldownSeconds(TournamentQueueTick);
 Result.Add('launch_retries_pending',Retries);
 Result.Add('launch_retries_succeeded',Recovered);
 Result.Add('launch_retries_failed',Failed);
 Result.Add('games_crashed',Crashed);
 Result.Add('games_stopped_by_referee',Stopped);
 Result.Add('unresolved_games',Unresolved);Result.Add('wins',Wins);Result.Add('draws',Draws);Result.Add('losses',Losses);
 Result.Add('referee_results',Manual);Result.Add('pairs_total',N);Result.Add('pairs_completed',Pairs);
 if FInstances<>nil then Result.Add('instance_preparation',FInstances.Status);
 if FInstanceError<>'' then begin Result.Strings['state']:='error';Result.Strings['reason']:=FInstanceError;end
 else if FRunning and (FInstances<>nil) and not FInstances.Ready then Result.Strings['state']:='preparing';
 if IncludePairs then Result.Add('pairs',PairResultsJson(OpeningPairs));
end;

procedure TTournamentDialog.CreatePairingClick(Sender:TObject);
var MessageText:string;
begin
  CreatePairing(MessageText);
  if MessageText<>'' then ShowGuiOkDialog(Self,'Tournament',MessageText);
end;

procedure TTournamentDialog.ClearPairingsClick(Sender: TObject);
begin
  if FReadOnly then Exit;
  if IsRunning or (FStorageError <> '') then
    Exit;
  if FRunning then
    Exit;
  if HasNonByeResults and
    (ShowGuiConfirmationDialog(Self, 'Clear pairing',
    'Start a new tournament without these pairings? Saved tournament files will be kept.', 'Yes',
    'No', mrNo) <> mrYes) then
    Exit;
  if not StartNewTournamentStorage then Exit;
  ClearTournamentGameRefs;
  ClearTournamentPairingGrid(FGrid);
  RefreshUnpairedEngines;
  FAcceptedTournamentSignature := TournamentSignature;
  if FInvalidationPanel <> nil then
    FInvalidationPanel.Visible := False;
  UpdateCrossTable;
  AutoSaveTournament;
end;

procedure TTournamentDialog.ClearStaleRunningReasons;
var
  Row: Integer;
begin
  for Row := 1 to FGrid.RowCount - 1 do
    if TournamentReasonIsTransient(FGrid.Cells[TournamentColReason, Row]) and
      (not IsRowRunning(Row)) then
      FGrid.Cells[TournamentColReason, Row] := '';
end;

function TTournamentDialog.HasNonByeResults: Boolean;
var
  Row: Integer;
begin
  Result := False;
  for Row := 1 to FGrid.RowCount - 1 do
  begin
    if not TournamentGridHasPairingAtRow(FGrid, Row) then
      Continue;
    if TournamentReasonIsTransient(FGrid.Cells[TournamentColReason, Row]) and
      (not IsRowRunning(Row)) then
      FGrid.Cells[TournamentColReason, Row] := '';
    if SameText(Trim(FGrid.Cells[TournamentColReason, Row]), 'Bye') then
      Continue;
    if TournamentResultIsKnown(ParseTournamentResult(
      FGrid.Cells[TournamentColResult, Row],FProfile.FileFormat)) then
      Exit(True);
  end;
end;

function TTournamentDialog.FindNextUnplayedRow: Integer;
var
  BlackEngines: TStringList;
  I: Integer;
  LatestRound: Integer;
  Results: TStringList;
  Rounds: TStringList;
  WhiteEngines: TStringList;
begin
  Result := 0;
  WhiteEngines := TStringList.Create;
  BlackEngines := TStringList.Create;
  Results := TStringList.Create;
  Rounds := TStringList.Create;
  try
    CollectPairingRows(WhiteEngines, BlackEngines, Results);
    CollectRoundRows(Rounds);
    LatestRound := 0;
    if TournamentRoundRobinIndexIsSwiss(FRoundRobinGroup.ItemIndex) then
      for I := 0 to Rounds.Count - 1 do
        if StrToIntDef(Rounds[I], 0) > LatestRound then
          LatestRound := StrToIntDef(Rounds[I], 0);

    for I := 0 to Results.Count - 1 do
    begin
      if TournamentRoundRobinIndexIsSwiss(FRoundRobinGroup.ItemIndex) and
        (StrToIntDef(Rounds[I], 0) <> LatestRound) then
        Continue;
      if IsRowRunning(I + 1) then
        Continue;
      if (Trim(FGrid.Cells[TournamentColReason, I + 1]) <> '') and
        not TournamentReasonIsTransient(FGrid.Cells[TournamentColReason,I+1]) then
        Continue;
      if not TournamentResultIsKnown(ParseTournamentResult(Results[I],FProfile.FileFormat)) then
        Exit(I + 1);
    end;
  finally
    Rounds.Free;
    Results.Free;
    BlackEngines.Free;
    WhiteEngines.Free;
  end;
end;

function TTournamentDialog.ActiveRunningGameCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  if FRunningGames = nil then
    Exit;
  for I := 0 to FRunningGames.Count - 1 do
    if TTournamentRunningGame(FRunningGames[I]).Active then
      Inc(Result);
end;

function TTournamentDialog.FindTournamentGameByRow(
  ARow: Integer): TTournamentRunningGame;
var
  I: Integer;
begin
  Result := nil;
  if FRunningGames = nil then
    Exit;
  for I := FRunningGames.Count - 1 downto 0 do
    if TTournamentRunningGame(FRunningGames[I]).Row = ARow then
      Exit(TTournamentRunningGame(FRunningGames[I]));
end;

function TTournamentDialog.IsRowRunning(ARow: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to FRunningGames.Count - 1 do
    if TTournamentRunningGame(FRunningGames[I]).Active and
      (TTournamentRunningGame(FRunningGames[I]).Row = ARow) then
      Exit(True);
end;

function TTournamentDialog.IsRowStartable(ARow: Integer;
  ABusyEngineKeys: TStrings): Boolean;
var
  BlackKey: string;
  BlackEngine: TExternalEngineDefinition;
  CandidateKeys: TStringList;
  I,SideIndex: Integer;
  Candidate:TExternalEngineDefinition;
  Description:string;
  WhiteKey: string;
  WhiteEngine: TExternalEngineDefinition;
begin
  Result := False;
  if (ARow <= 0) or (ARow >= FGrid.RowCount) then
    Exit;
  if IsRowRunning(ARow) then
    Exit;
  if not TournamentGridHasPairingAtRow(FGrid, ARow) then
    Exit;
  if TournamentReasonIsTransient(FGrid.Cells[TournamentColReason, ARow]) and
    (not IsRowRunning(ARow)) then
    FGrid.Cells[TournamentColReason, ARow] := '';
  if TournamentResultIsKnown(ParseTournamentResult(
    FGrid.Cells[TournamentColResult, ARow],FProfile.FileFormat)) then
    Exit;
  if Trim(FGrid.Cells[TournamentColReason, ARow]) <> '' then
    Exit;

  WhiteEngine := EngineForRow(ARow, True);
  BlackEngine := EngineForRow(ARow, False);
  WhiteKey := EngineIdentityKey(WhiteEngine);
  BlackKey := EngineIdentityKey(BlackEngine);
  if (WhiteKey = '') or (BlackKey = '') then
  begin StartFailure(ARow,'Missing engine'); Exit; end;
  if EngineExecutableProblem(WhiteEngine)<>'' then
  begin StartFailure(ARow,EngineExecutableProblem(WhiteEngine)); Exit; end;
  if EngineExecutableProblem(BlackEngine)<>'' then
  begin StartFailure(ARow,EngineExecutableProblem(BlackEngine)); Exit; end;
  if (FInstances<>nil) and FInstances.Ready and (FInstances.Error='') then begin
    if ABusyEngineKeys<>nil then begin
     CandidateKeys:=TStringList.Create;
     try for SideIndex:=0 to 1 do begin
      if SideIndex=0 then Candidate:=WhiteEngine else Candidate:=BlackEngine;
      if Candidate.Kind<>eekDxp then Continue;
      CandidateKeys.Clear;AddEngineReservationKeys(Candidate,CandidateKeys);
      for I:=0 to CandidateKeys.Count-1 do if ABusyEngineKeys.IndexOf(CandidateKeys[I])>=0 then begin
       FGrid.Cells[TournamentColReason,ARow]:=WaitingPrefix+DisplayNameForEngine(Candidate);Exit;
      end;
     end;finally CandidateKeys.Free;end;
    end;
    if not FInstances.Data.Available(WhiteEngine,BlackEngine,ForfeitEngine) then begin
      FGrid.Cells[TournamentColReason,ARow]:=WaitingPrefix+'instance';Exit;
    end;
  end
  else if ABusyEngineKeys <> nil then
  begin
    CandidateKeys := TStringList.Create;
    try
      for SideIndex:=0 to 2 do begin
        if SideIndex=0 then Candidate:=WhiteEngine else if SideIndex=1 then Candidate:=BlackEngine else Candidate:=ForfeitEngine;
        CandidateKeys.Clear;AddEngineReservationKeys(Candidate,CandidateKeys);
        for I:=0 to CandidateKeys.Count-1 do
          if ABusyEngineKeys.IndexOf(CandidateKeys[I])>=0 then begin
            Description:='';
            if Owner is TMainForm then Description:=TMainForm(Owner).EngineReservationDescription(CandidateKeys[I]);
            FGrid.Cells[TournamentColReason,ARow]:=WaitingPrefix+DisplayNameForEngine(Candidate);
            if Description<>'' then FGrid.Cells[TournamentColReason,ARow]:=FGrid.Cells[TournamentColReason,ARow]+', in use by '+Description;
            Exit;
          end;
      end;
    finally
      CandidateKeys.Free;
    end;
  end;
  try ReadForfeit;except on E:Exception do begin StartFailure(ARow,E.Message);Exit;end;end;
  Result := True;
end;

procedure TTournamentDialog.PairingGridDrawCell(Sender: TObject; ACol,
  ARow: Integer; Rect: TRect; State: TGridDrawState);
begin
  if ARow = 0 then
  begin
    FGrid.Canvas.Brush.Color := clBtnFace;
    FGrid.Canvas.Font.Color := clWindowText;
  end
  else if IsRowRunning(ARow) then
  begin
    FGrid.Canvas.Brush.Color := TColor($00CCFFFF);
    FGrid.Canvas.Font.Color := clBlack;
  end
  else
  begin
    FGrid.Canvas.Brush.Color := clWindow;
    FGrid.Canvas.Font.Color := clWindowText;
  end;
  DrawGridText(FGrid, ACol, ARow, Rect);
end;

procedure TTournamentDialog.PairingGridMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Col: Integer;
  Game: TRunningGame;
  Row: Integer;
  RunningGame: TTournamentRunningGame;
begin
  if FGrid = nil then
    Exit;

  FGrid.MouseToCell(X, Y, Col, Row);
  if (Col >= 0) and (Col < FGrid.ColCount) and (Row > 0) and
    (Row < FGrid.RowCount) then
  begin
    FGrid.Col := Col;
    FGrid.Row := Row;
    if Button = mbLeft then
    begin
      RunningGame := FindTournamentGameByRow(Row);
      Game := TournamentRunningGameFor(Owner, RunningGame);
      if (Game <> nil) and Assigned(FOnSelectGame) then
        FOnSelectGame(Self, Game);
    end;
  end;
end;

function TTournamentDialog.HistoryKey(Row:Integer):string;
begin
 Result:=GameVariantId(FVariant)+':'+FTournamentId+':'+FGrid.Cells[TournamentColGame,Row]+':'+IntToStr(GameRecord(Row).Attempt);
end;
procedure TTournamentDialog.PairingGridDblClick(Sender:TObject);
var Row:Integer;Game:TRunningGame;RecordData:TTournamentGameRecord;View:TTournamentRecordView;
begin
 Row:=FGrid.Row;
 if not TournamentGridHasPairingAtRow(FGrid,Row) then Exit;
 Game:=TournamentRunningGameFor(Owner,FindTournamentGameByRow(Row));
 if (Game<>nil) and IsRowRunning(Row) then begin
  if Assigned(FOnSelectGame) then FOnSelectGame(Self,Game);Exit;
 end;
 if not Assigned(FOnOpenRecord) then Exit;
 RecordData:=GameRecord(Row);
 // Unplayed rows have no saved game yet. Live games keep their existing path.
 if not RecordData.HasRecord and (RecordData.EffectiveResult='*') then begin
  if (Game<>nil) and Assigned(FOnSelectGame) then FOnSelectGame(Self,Game);Exit;
 end;
 View:=Default(TTournamentRecordView);View.Variant:=FVariant;View.Key:=HistoryKey(Row);
 View.Title:=FTournamentNameEdit.Text+' #'+FGrid.Cells[TournamentColGame,Row];
 View.StartingFEN:=StartingFENForRow(Row);View.ResultText:=RecordData.EffectiveResult;
 View.Reason:=FGrid.Cells[TournamentColReason,Row];
 try
  View.TimeControl:=ReadSettings(False);
  View.FixedDepth:=ReadDepth;
  View.GameText:=RecordData.RenderGame(FProfile.FileFormat,FTournamentId,FTournamentNameEdit.Text,
    FGrid.Cells[TournamentColRound,Row],FGrid.Cells[TournamentColGame,Row],
    FGrid.Cells[TournamentColWhite,Row],FGrid.Cells[TournamentColBlack,Row],View.StartingFEN);
  FOnOpenRecord(Self,View);
 except on E:Exception do ShowGuiOkDialog(Self,'Open tournament game',E.Message);end;
end;

procedure TTournamentDialog.SetSelectedResult(const AResultText: string);
begin
  if FReadOnly then Exit;
  if (FGrid = nil) or (FGrid.Row <= 0) or
    (FGrid.Row >= FGrid.RowCount) or IsRowRunning(FGrid.Row) or
    (not TournamentGridHasPairingAtRow(FGrid, FGrid.Row)) then
    Exit;

  if (AResultText <> '*') and
    not TournamentResultIsKnown(ParseTournamentResult(AResultText,FProfile.FileFormat)) then
    raise EConvertError.Create('Invalid manual tournament result');
  FPublicationPath:=''; // A referee edit requires a full publication even with queued finishes.
  MarkChanged(FGrid.Row);
  GameRecord(FGrid.Row).OverrideResult(AResultText);
  FGrid.Cells[TournamentColResult, FGrid.Row] := GameRecord(FGrid.Row).EffectiveResult;
  if GameRecord(FGrid.Row).ManualResult <> '' then
    FGrid.Cells[TournamentColReason, FGrid.Row] := TournamentRefereeReason(
      FGrid.Cells[TournamentColReason,FGrid.Row],GameRecord(FGrid.Row).EffectiveResult,FProfile.FileFormat)
  else begin
    FGrid.Cells[TournamentColReason,FGrid.Row]:=TournamentPlayedReason(FGrid.Cells[TournamentColReason,FGrid.Row]);
    if (FGrid.Cells[TournamentColReason,FGrid.Row]='') and (GameRecord(FGrid.Row).PlayedResult<>'') then
      FGrid.Cells[TournamentColReason,FGrid.Row]:='Played result';
  end;
  if AResultText='*' then LogEvent('Referee cleared override for game '+IntToStr(FGrid.Row))
  else LogEvent('Referee set game '+IntToStr(FGrid.Row)+' result to '+AResultText);
  UpdateCrossTable;
  AutoSaveTournament(False,True);
end;

procedure TTournamentDialog.SetSelectedResultClick(Sender: TObject);
begin
  if Sender is TMenuItem then
    SetSelectedResult(TMenuItem(Sender).Caption);
end;

procedure TTournamentDialog.RescheduleRow(Row:Integer);
var I:Integer;Running:TTournamentRunningGame;
begin
  for I := 0 to FRunningGames.Count - 1 do
  begin
    Running := TTournamentRunningGame(FRunningGames[I]);
    if Running.Row = Row then
    begin Running.PendingCapture := False; Running.Active := False; Running.GameId := 0; end;
  end;
  FPublicationPath:='';
  MarkChanged(Row);
  GameRecord(Row).Reschedule;
  FGrid.Cells[TournamentColResult, Row] := '*';
  FGrid.Cells[TournamentColReason, Row] := '';
end;

procedure TTournamentDialog.RescheduleSelectedGame(Sender: TObject);
var
  Row: Integer;
begin
  if FReadOnly or (FStorageError <> '') then Exit;
  Row := FGrid.Row;
  if (Row <= 0) or (Row >= FGrid.RowCount) then
    Exit;
  if IsRowRunning(Row) then
    Exit;
  if not TournamentGridHasPairingAtRow(FGrid, Row) then
    Exit;

  RescheduleRow(Row);
  LogEvent('Referee rescheduled game '+IntToStr(Row));
  FGrid.Invalidate;
  UpdateCrossTable;
  UpdateButtons;
  AutoSaveTournament(False,True);
end;

procedure TTournamentDialog.ExportTournament(const Path,Kind:string);
var Doc:TJSONObject;I:Integer;Output:TStringStream;
begin
  if (Kind<>'json') and ('.'+Kind<>GameFileExtension) then
    raise EConvertError.Create('Expected json or '+Copy(GameFileExtension,2,3));
  if not SameText(ExtractFileExt(Path),'.'+Kind) then
    raise EConvertError.Create('Export filename must end in .'+Kind);
  if FileExists(Path) or DirectoryExists(Path) or SameFileName(Path,FPdnFileName) then
    raise EInOutError.Create('Choose a new export filename');
  if FFileName='' then raise EInvalidOperation.Create('No tournament to export');
  FlushPendingSave;
  if FStorageError<>'' then raise EInOutError.Create(FStorageError);
  if Kind='json' then begin
    Doc:=ReadTournamentDocument(FFileName,FProfile.FileFormat);
    try
      Doc.Booleans['pdn_owned']:=False;
      Doc.Strings['pdn_file_name']:=ExtractFileName(ChangeFileExt(Path,GameFileExtension));
      Doc.Strings['pdn_published_hash']:='';
      if Doc.Find('pdn_previous_hash')<>nil then Doc.Delete('pdn_previous_hash');
      for I:=0 to Doc.Arrays['games'].Count-1 do
        if Doc.Arrays['games'].Objects[I].Find('_state')<>nil then
          Doc.Arrays['games'].Objects[I].Delete('_state');
      WriteTextFileAtomically(Path,TournamentDocumentText(Doc),False);
    finally Doc.Free;end;
  end else begin
    Output:=TStringStream.Create('');
    try
      WriteCurrentGames(Output);
      WriteTextFileAtomically(Path,Output.DataString,False);
    finally Output.Free;end;
  end;
end;

procedure TTournamentDialog.ExportClick(Sender:TObject);
var D:TSaveDialog;Kind:string;
begin
  D:=TSaveDialog.Create(Self);
  try
    Kind:=Copy(GameFileExtension,2,3);
    D.Title:='Export tournament';
    D.Filter:='Games (*.'+Kind+')|*.'+Kind+'|Tournament JSON (*.json)|*.json';
    D.FileName:=SafeFileNameText(FTournamentNameEdit.Text);
    if not ExecuteGuiFileDialog(D) then Exit;
    if D.FilterIndex=2 then Kind:='json';
    if ExtractFileExt(D.FileName)='' then D.FileName:=D.FileName+'.'+Kind;
    try ExportTournament(ExpandFileName(D.FileName),Kind);
    except on E:Exception do ShowGuiOkDialog(Self,D.Title,E.Message);end;
  finally D.Free;end;
end;

procedure TTournamentDialog.SaveClick(Sender: TObject);
begin
  if IsRunning then Exit;
  SaveTournamentWithDialog;
end;

procedure TTournamentDialog.GameContextChanged(Sender:TObject);
var TargetVariant:TGameVariant;I:Integer;
begin
  if (FGameCombo=nil) or (FGameCombo.ItemIndex<0) then Exit;
  TargetVariant:=TGameVariant(FGameCombo.Items.Objects[FGameCombo.ItemIndex]);
  for I:=0 to FGameCombo.Items.Count-1 do if FGameCombo.Items.Objects[I]=FVariant then FGameCombo.ItemIndex:=I;
  if (TargetVariant<>FVariant) and Assigned(FOnContextRequested) then FOnContextRequested(Self,TargetVariant,'');
end;

procedure TTournamentDialog.LoadClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  TargetVariant:TGameVariant;
begin
  if IsRunning then Exit;
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Title := 'Load tournament';
    if FFileName <> '' then
      Dialog.InitialDir := ExtractFilePath(FFileName)
    else if DirectoryExists(IncludeTrailingPathDelimiter(GetAppConfigDir(False)) + 'tournaments') then
      Dialog.InitialDir := IncludeTrailingPathDelimiter(GetAppConfigDir(False)) + 'tournaments';
    Dialog.Filter := 'Tournaments (*.zgt, *.json)|*.zgt;*.json|All files (*.*)|*.*';
    Dialog.Options := Dialog.Options + [ofFileMustExist];
    if ExecuteGuiFileDialog(Dialog) then
    try
      TargetVariant:=TournamentFileVariant(Dialog.FileName,FVariant);
      if Assigned(FOnContextRequested) then FOnContextRequested(Self,TargetVariant,Dialog.FileName)
      else LoadTournamentFromFile(Dialog.FileName);
    except on E:Exception do ShowGuiOkDialog(Self,'Load tournament',E.Message);end;
  finally
    Dialog.Free;
  end;
end;

procedure TTournamentDialog.SaveTournamentToFile(const AFileName: string);
var
  OldDatabase, OldPdn, OldHash, OldVerified, RecoveryDirectory: string;
  OldOwned, Relocate: Boolean;
  I: Integer;
  Running: TTournamentRunningGame;
  Game: TRunningGame;
begin
  if FReadOnly then raise EInvalidOperation.Create('Tournament is read-only');
  FinishWrite(True);
  if not IsTournamentDatabase(AFileName) then raise EInOutError.Create('Save tournaments with the .zgt extension');
  ReadSettings(False);MaxConcurrentGames;
  if Assigned(FOnTargets) then FOnTargets(Self,AFileName,FPdnFileName,FTournamentId);
  for I := 0 to FRunningGames.Count - 1 do
  begin
    Running := TTournamentRunningGame(FRunningGames[I]);
    if not Running.PendingCapture then Continue;
    Game := TournamentRunningGameFor(Owner, Running);
    if Game <> nil then CaptureTournamentGame(Running, Game);
  end;
  OldDatabase := FFileName;
  OldPdn := FPdnFileName;
  OldOwned := FPdnFileOwned;
  OldHash := FPdnPublishedHash;
  OldVerified := FVerifiedPdnFingerprint;
  RecoveryDirectory := IncludeTrailingPathDelimiter(ExpandFileName(
    IncludeTrailingPathDelimiter(GetAppConfigDir(False)) + 'tournaments'));
  Relocate := (OldDatabase <> '') and
    (ExtractFilePath(ExpandFileName(OldDatabase)) = RecoveryDirectory) and
    (ExtractFilePath(ExpandFileName(AFileName)) <> RecoveryDirectory);
  try
    if (OldDatabase<>'') and not SameFileName(OldDatabase,ExpandFileName(AFileName)) then
    begin
      FPdnFileName := UnusedTournamentPdnPath(ChangeFileExt(
        ExpandFileName(AFileName), GameFileExtension),FProfile.FileFormat);
      FPdnFileOwned := False;FPdnPublishedHash:='';FPreviousHash:='';
    end;
    FFileName := ExpandFileName(AFileName);
    EnsureStoragePaths;
    SaveWithPublication(False,False,False);
  except
    // A failed Save As must leave the recoverable source and its identity intact.
    FFileName := OldDatabase;
    FPdnFileName := OldPdn;
    FPdnFileOwned := OldOwned;
    FPdnPublishedHash := OldHash;
    FVerifiedPdnFingerprint := OldVerified;
    FPublicationPath:='';FPreviousHash:='';
    if FFileLocks<>nil then FFileLocks.KeepOnly(OldDatabase,OldPdn);
    raise;
  end;
  if Relocate then
  begin
    // Only remove the source once both new files have been published successfully.
    if OldOwned and (OldPdn <> FPdnFileName) and
      (ExtractFilePath(ExpandFileName(OldPdn)) = RecoveryDirectory) and
      FileExists(OldPdn) and (SHA1Print(SHA1File(OldPdn))=OldHash) and not DeleteFile(OldPdn) then
      raise EInOutError.Create('Tournament saved, but could not remove recovery PDN');
    if FileExists(OldDatabase) and not DeleteFile(OldDatabase) then
      raise EInOutError.Create('Tournament saved, but could not remove recovery database');
  end;
  FFileLocks.KeepOnly(FFileName,FPdnFileName);
  NoteSuccessfulSave;
  UpdateButtons;
end;

procedure TTournamentDialog.SaveTournamentSnapshot(const AFileName: string;Delta,Async:Boolean);
var
  Job:TTournamentWrite;
  Data: TJSONObject;
  EngineArray, EngineKeys: TJSONArray;
  Game: TJSONObject;
  Games,Positions:TJSONArray;
  Ballot:TJSONObject;
  I,First: Integer;
  Events:TJSONArray;
  State:string;
  NextPdnFileName: string;
  Clock:TTimeControl;
  procedure AddRow(I:Integer);
  begin
      if TournamentGridHasPairingAtRow(FGrid, I) then
      begin
        // Byes award points without a running game producing a record.
        if SameText(FGrid.Cells[TournamentColReason, I], 'Bye') and
          not GameRecord(I).HasRecord then
          GameRecord(I).RecordPlayedGame('', FGrid.Cells[TournamentColResult, I]);
        EngineForRow(I, True);
        EngineForRow(I, False);
        Game := TJSONObject.Create;
        Game.Add('game', StrToIntDef(FGrid.Cells[TournamentColGame, I], I));
        Game.Add('round', StrToIntDef(FGrid.Cells[TournamentColRound, I], 1));
        Game.Add('white', FGrid.Cells[TournamentColWhite, I]);
        Game.Add('black', FGrid.Cells[TournamentColBlack, I]);
        Game.Add('result', GameRecord(I).EffectiveResult);
        Game.Add('record', GameRecord(I).ToJson);
        Game.Add('reason', FGrid.Cells[TournamentColReason, I]);
        if SameText(FGrid.Cells[TournamentColReason,I],'Bye') then State:='bye'
        else if GameRecord(I).ManualResult<>'' then State:='referee'
        else if GameRecord(I).EffectiveResult<>'*' then State:='finished'
        else if IsRowRunning(I) then State:='running'
        else if (FGrid.Cells[TournamentColReason,I]='') or
          (TournamentRowState(FGrid.Cells[TournamentColReason,I]) in [rsWaiting,rsPreparing]) then State:='pending'
        else State:='interrupted';
        Game.Add('_state',State);
        Game.Add('_position',I);
        Games.Add(Game);
      end;

  end;
begin
  {$IFDEF GWDGUI_NONINTERACTIVE_TEST}Inc(FTestSnapshotWrites);{$ENDIF}
  Clock:=ReadSettings(False);
  NextPdnFileName := FPdnFileName;
  if NextPdnFileName = '' then
    NextPdnFileName := ChangeFileExt(ExpandFileName(AFileName), GameFileExtension);
  if not FPdnFileOwned then
    NextPdnFileName := UnusedTournamentPdnPath(NextPdnFileName,FProfile.FileFormat);
  if FFileLocks=nil then FFileLocks:=TTournamentFileLocks.Create;
  FFileLocks.Acquire(AFileName);FFileLocks.Acquire(NextPdnFileName);
  Ballot:=nil;Events:=nil;Games:=nil;
  Data := TJSONObject.Create;
  try
    if FBallotPositions.Count>0 then begin
      Data.Add('storage_version',4);Data.Add('game_variant',GameVariantId(FVariant));
      Data.Add('notation_format',FProfile.FileExtension);Data.Add('force_ponder_off',FProfile.TournamentForcePonderOff);
      if not Delta then begin
      Ballot:=TJSONObject.Create;Ballot.Add('file_name',FBallotFileName);
      Ballot.Add('shuffle_opening_pairs',FShuffleOpeningPairs.Checked);
      Positions:=TJSONArray.Create;Ballot.Add('positions',Positions);
      for I:=0 to FBallotPositions.Count-1 do Positions.Add(FBallotPositions[I]);
      end;
    end else if FProfile.FileFormat=gffPgn then begin
      Data.Add('storage_version',3);Data.Add('game_variant','chess');
      Data.Add('notation_format','pgn');Data.Add('force_ponder_off',FProfile.TournamentForcePonderOff);
    end else Data.Add('storage_version', 2);
    if FSprt.Config.Stored then Data.Add('sprt_view',SprtConfigJson(FSprt.Config));
    if not DepthSelected and (FTimeForfeitCombo.ItemIndex>0) then begin
      Data.Integers['storage_version']:=5;Data.Add('time_forfeit',TimeForfeitJson(ReadForfeit(True)));
      if Data.Find('game_variant')=nil then begin
        Data.Add('game_variant',GameVariantId(FVariant));Data.Add('notation_format',FProfile.FileExtension);
        Data.Add('force_ponder_off',FProfile.TournamentForcePonderOff);
      end;
    end;
    if FInstanceGenerations<>'' then begin
      Data.Integers['storage_version']:=6;Data.Add('instance_generations',GetJSON(FInstanceGenerations));
      if Data.Find('game_variant')=nil then begin
        Data.Add('game_variant',GameVariantId(FVariant));Data.Add('notation_format',FProfile.FileExtension);
        Data.Add('force_ponder_off',FProfile.TournamentForcePonderOff);
      end;
      Data.Add('instance_evidence_amended',FInstanceEvidenceAmended);
    end;
    if DepthSelected then begin
      Data.Integers['storage_version']:=7;
      Data.Add('fixed_depth',ReadDepth);
      if ReadDepthTimeout>0 then begin
        Data.Integers['storage_version']:=8;
        Data.Add('fixed_depth_timeout',ReadDepthTimeout);
      end;
      if Data.Find('game_variant')=nil then begin
        Data.Add('game_variant',GameVariantId(FVariant));
        Data.Add('notation_format',FProfile.FileExtension);
        Data.Add('force_ponder_off',FProfile.TournamentForcePonderOff);
      end;
    end;
    Data.Add('legacy_pdn_file_name', FLegacyPdnFileName);
    Data.Add('tournament_id', FTournamentId);
    Data.Add('pdn_file_name', ExtractRelativePath(ExpandFileName(AFileName),
      NextPdnFileName));
    Data.Add('pdn_owned', FPdnFileOwned);
    Data.Add('pdn_published_hash', FPdnPublishedHash);
    if (FPlannedText<>'') and (FPlannedAppend or FPlannedReplace) and (FPreviousHash<>'') then Data.Add('pdn_previous_hash',FPreviousHash);
    Data.Add('tournament_name', FTournamentNameEdit.Text);
    if Trim(FStartingFENEdit.Text)='' then Data.Add('starting_fen',FVariant.DefaultStartingFEN)
    else Data.Add('starting_fen', Trim(FStartingFENEdit.Text));
    Data.Add('moves_per_period', Clock.MovesPerPeriod);
    Data.Add('minutes_per_period', Clock.MinutesPerPeriod);
    if FTimeUnitCombo.ItemIndex=1 then Data.Add('time_unit','seconds')
    else Data.Add('time_unit','minutes');
    Data.Add('increment_seconds', Clock.IncrementSeconds);
    Data.Add('concurrent_games', MaxConcurrentGames);
    Data.Add('adaptive_concurrency',FAdaptive.Checked);
    if FIncrementModeCombo.ItemIndex = 1 then
      Data.Add('increment_mode', 'after-move-limit')
    else
      Data.Add('increment_mode', 'from-start');
    Data.Add('pairing_type',
      TournamentTypeForRoundRobinIndex(FRoundRobinGroup.ItemIndex));

    EngineArray := TJSONArray.Create;
    Data.Add('selected_engines', EngineArray);
    EngineKeys := TJSONArray.Create;
    Data.Add('selected_engine_keys', EngineKeys);
    for I := 0 to FEngineCheckList.Items.Count - 1 do
      if FEngineCheckList.Checked[I] then
      begin
        EngineArray.Add(FEngineCheckList.Items[I]);
        EngineKeys.Add(EngineIdentityKey(TExternalEngineDefinition(FEngineCheckList.Items.Objects[I])));
      end;

    if Delta then First:=FSavedEvents else First:=0;
    Events:=TournamentEventsJson(FLogEntries,First);
    Games := TJSONArray.Create;

    if Delta then begin
      for I in FChangedRows do AddRow(I);
    end else
      for I:=1 to FGrid.RowCount-1 do AddRow(I);
    Job:=TTournamentWrite.Create;
    Job.Path:=AFileName;Job.Identity:=FTournamentId;
    Job.FirstEvent:=First;Job.ReplaceAll:=not Delta;
    Job.Header:=Data;Data:=nil;
    Job.Ballot:=Ballot;Ballot:=nil;
    Job.Games:=Games;Games:=nil;
    Job.Events:=Events;Events:=nil;
    Job.Publication:=NextPdnFileName;
    Job.Text:=FPlannedText;Job.Append:=FPlannedAppend;Job.Replace:=FPlannedReplace;
    {$IFDEF GWDGUI_NONINTERACTIVE_TEST}Job.BeforeAppend:=TestBeforeAppend;{$ENDIF}
    SubmitWrite(Job,Async);
    FFileName := ExpandFileName(AFileName);
    FPdnFileName := NextPdnFileName;
    FSavedSettingsSignature:=SettingsSignature;
  finally
    Games.Free;Events.Free;Ballot.Free;Data.Free;
  end;
end;

procedure TTournamentDialog.LoadTournamentFromFile(const AFileName: string);
var
  View: IEngineRegistryView;
  Data: TJSONObject;
  EngineName: string;
  Engines, SelectedKeys: TJSONData;
  Engine: TExternalEngineDefinition;
  KeyIndex: Integer;
  Game: TJSONObject;
  Games: TJSONData;
  I: Integer;
  Row: Integer;
  PairingType,TimeUnit: string;
  Id: TGUID;
  Setup:TGameSetup;
  Ballot:TJSONObject;Positions:TJSONArray;RecordData:TJSONObject;
  SavedEvents:TLogEvents;
  LoadLocks,OldLocks:TTournamentFileLocks;Publication:string;LoadReadOnly,NeedsSave:Boolean;
begin
  if IsRunning then
    Exit;
  View := CurrentEngineRegistry;
  FlushPendingSave;
  LoadLocks:=TTournamentFileLocks.Create;LoadReadOnly:=False;
  try
    try LoadLocks.Acquire(AFileName);
    except on E:ETournamentReadOnly do LoadReadOnly:=True;end;
    Data := ReadTournamentDocument(AFileName,FProfile.FileFormat);
  except LoadLocks.Free;raise;end;
  try
    Setup:=Default(TGameSetup);Setup.Variant:=FVariant;Setup.WhitePlayer:=pkHuman;Setup.BlackPlayer:=pkHuman;
    SavedEvents:=ReadTournamentEvents(Data.Find('event_log'));
    Setup.StartingFEN:=Data.Get('starting_fen',FVariant.DefaultStartingFEN);
    Setup.TimeControl:=FProfile.DefaultClock;
    Setup.TimeControl.MovesPerPeriod:=Data.Get('moves_per_period',Setup.TimeControl.MovesPerPeriod);
    Setup.TimeControl.MinutesPerPeriod:=Data.Get('minutes_per_period',Setup.TimeControl.MinutesPerPeriod);
    Setup.TimeControl.IncrementSeconds:=Data.Get('increment_seconds',Setup.TimeControl.IncrementSeconds);
    if Setup.StartingFEN='' then Setup.StartingFEN:=FVariant.DefaultStartingFEN;
    ValidateGameSetup(Setup,FVariant,FProfile.EngineKinds);
    ReadSprtConfig(Data.Find('sprt_view'));ReadTimeForfeit(Data.Find('time_forfeit'));
    TimeUnit:=Data.Get('time_unit','minutes');
    Ballot:=TJSONObject(Data.Find('opening_ballot'));
    if Ballot<>nil then begin
      Positions:=TJSONArray(Ballot.Find('positions'));
      for I:=0 to Positions.Count-1 do NormalizeBallotFEN(FVariant,Positions.Strings[I],False);
    end;
    Games:=Data.Find('games');
    if Games<>nil then for I:=0 to Games.Count-1 do begin
      RecordData:=TJSONObject(TJSONObject(Games.Items[I]).Find('record'));
      if (RecordData<>nil) and (RecordData.Get('starting_fen','')<>'') then
        NormalizeBallotFEN(FVariant,RecordData.Get('starting_fen',''),False);
    end;
    Publication:=Data.Get('pdn_file_name','');
    if (Publication<>'') and not LoadReadOnly then begin
      if not FilenameIsAbsolute(Publication) then
        Publication:=ExpandFileName(ExtractFilePath(ExpandFileName(AFileName))+Publication);
      if DirectoryExists(ExtractFilePath(Publication)) then
        try LoadLocks.Acquire(Publication);
        except on E:ETournamentReadOnly do LoadReadOnly:=True;end;
    end;
  except Data.Free;LoadLocks.Free;raise;end;
  if LoadReadOnly then begin LoadLocks.Free;LoadLocks:=TTournamentFileLocks.Create;end;
  OldLocks:=FFileLocks;FFileLocks:=LoadLocks;FReadOnly:=LoadReadOnly;
  FLoadingTournament := True;
  try
    if View <> FRegistry then PopulateEngines(View);
    FBallotPositions.Clear;FBallotFileName:='';FShuffleOpeningPairs.Checked:=False;
    if Ballot<>nil then begin
      Positions:=TJSONArray(Ballot.Find('positions'));
      for I:=0 to Positions.Count-1 do FBallotPositions.Add(NormalizeBallotFEN(FVariant,Positions.Strings[I],False));
      FBallotFileName:=Ballot.Get('file_name','');
      FShuffleOpeningPairs.Checked:=Ballot.Get('shuffle_opening_pairs',False);
    end;
    FTournamentNameEdit.Text := TJSONObject(Data).Get('tournament_name',
      'Tournament');
    FStartingFENEdit.Text := TJSONObject(Data).Get('starting_fen',
      FVariant.DefaultStartingFEN);
    if Data.Find('fixed_depth')=nil then FDepthEdit.Clear
    else FDepthEdit.Text:=IntToStr(Data.Get('fixed_depth',0));
    FDepthTimeoutEdit.Text:=IntToStr(Data.Get('fixed_depth_timeout',0));
    FMovesEdit.Text := IntToStr(TJSONObject(Data).Get('moves_per_period', FProfile.DefaultClock.MovesPerPeriod));
    if TimeUnit='seconds' then begin
      FTimeUnitCombo.ItemIndex:=1;FMinutesEdit.Text:=FloatToStr(Setup.TimeControl.MinutesPerPeriod*60);
    end else begin
      FTimeUnitCombo.ItemIndex:=0;FMinutesEdit.Text:=FloatToStr(Setup.TimeControl.MinutesPerPeriod);
    end;
    SetForfeit(ReadTimeForfeit(Data.Find('time_forfeit')));
    FIncrementEdit.Text := FloatToStr(TJSONObject(Data).Get('increment_seconds', FProfile.DefaultClock.IncrementSeconds));
    FConcurrentGamesEdit.Text := IntToStr(TJSONObject(Data).Get('concurrent_games', 1));
    FAdaptive.Checked:=Data.Get('adaptive_concurrency',True);
    if SameText(TJSONObject(Data).Get('increment_mode', 'from-start'),
      'after-move-limit') then
      FIncrementModeCombo.ItemIndex := 1
    else
      FIncrementModeCombo.ItemIndex := 0;

    PairingType := TJSONObject(Data).Get('pairing_type',
      TournamentTypeSingleRoundRobin);
    if SameText(PairingType, TournamentTypeSwiss) then
      FRoundRobinGroup.ItemIndex := TournamentPairingIndexSwiss
    else if SameText(PairingType, TournamentTypeDoubleRoundRobin) then
      FRoundRobinGroup.ItemIndex := TournamentPairingIndexDoubleRoundRobin
    else
      FRoundRobinGroup.ItemIndex := TournamentPairingIndexSingleRoundRobin;

    for I := 0 to FEngineCheckList.Items.Count - 1 do
      FEngineCheckList.Checked[I] := False;
    Engines := TJSONObject(Data).Find('selected_engines');
    SelectedKeys := Data.Find('selected_engine_keys');
    if (SelectedKeys <> nil) and (SelectedKeys.JSONType = jtArray) then
    begin
      for KeyIndex := 0 to SelectedKeys.Count - 1 do
      begin
        EngineName:='';
        if (Engines<>nil) and (Engines.JSONType=jtArray) and (KeyIndex<Engines.Count) then
          EngineName:=TJSONArray(Engines).Strings[KeyIndex];
        Engine:=TournamentRegistration(FEngines,TJSONArray(SelectedKeys).Strings[KeyIndex],EngineName);
        if Engine <> nil then
          for I := 0 to FEngineCheckList.Items.Count - 1 do
            if FEngineCheckList.Items.Objects[I] = Engine then FEngineCheckList.Checked[I] := True;
      end;
    end
    else if (Engines <> nil) and (Engines.JSONType = jtArray) then
      for I := 0 to TJSONArray(Engines).Count - 1 do
      begin
        EngineName := TJSONArray(Engines).Strings[I];
        Row := FEngineCheckList.Items.IndexOfObject(EngineByDisplayName(EngineName));
        if Row >= 0 then FEngineCheckList.Checked[Row] := True;
      end;

    ClearTournamentGameRefs;
    NeedsSave:=not IsTournamentDatabase(AFileName) or (Data.Get('tournament_id','')='');
    FLogEntries:=SavedEvents;FSavedEvents:=Length(FLogEntries);
    RefreshLog;
    FInstanceGenerations:='';FInstanceEvidenceAmended:=Data.Get('instance_evidence_amended',False);
    if Data.Find('instance_generations')<>nil then begin
      if Data.Find('instance_generations').JSONType<>jtObject then raise EConvertError.Create('Invalid instance generation metadata');
      FInstanceGenerations:=Data.Find('instance_generations').AsJSON;
    end;
    FSprt.SetConfig(ReadSprtConfig(Data.Find('sprt_view')));FSprtKey:='';
    ClearTournamentPairingGrid(FGrid);
    Games := TJSONObject(Data).Find('games');
    if (Games <> nil) and (Games.JSONType = jtArray) then
      for I := 0 to TJSONArray(Games).Count - 1 do
        if TJSONArray(Games).Items[I].JSONType = jtObject then
        begin
          Game := TJSONObject(TJSONArray(Games).Items[I]);
          Row := AddTournamentPairingRow(FGrid, Game.Get('white', ''),
            Game.Get('black', ''), Game.Get('round', 1));
          FGrid.Cells[TournamentColGame, Row] := IntToStr(Game.Get('game', Row));
          GameRecord(Row).LoadFromJson(Game);
          if GameRecord(Row).HasRecord and not Data.Get('pdn_owned',False) and
             not SameText(Game.Get('reason',''),'Bye') then NeedsSave:=True;

          FGrid.Cells[TournamentColResult, Row] := GameRecord(Row).EffectiveResult;
          if GameRecord(Row).ManualResult <> '' then
            FGrid.Cells[TournamentColReason, Row] := TournamentRefereeReason(
              Game.Get('reason',''),GameRecord(Row).EffectiveResult,FProfile.FileFormat)
          else
            FGrid.Cells[TournamentColReason, Row] := Game.Get('reason', '');
          if IsTournamentDatabase(AFileName) and (Game.Get('_state','')='running') then begin
            FGrid.Cells[TournamentColReason,Row]:='Interrupted before a result was saved';
            NeedsSave:=True;
          end;
          if IsTournamentDatabase(AFileName) and (Game.Get('_state','')='interrupted') and
            (FGrid.Cells[TournamentColReason,Row]='') then
            FGrid.Cells[TournamentColReason,Row]:='Interrupted before a result was saved';
          if GameRecord(Row).CaptureError <> '' then
            FGrid.Cells[TournamentColReason, Row] := 'Capture failed: ' + GameRecord(Row).CaptureError;
        end;
    RefreshParticipantLabels;
    FTournamentId := Data.Get('tournament_id', '');
    if FTournamentId = '' then
    begin
      if CreateGUID(Id) <> 0 then raise EInOutError.Create('Could not create a tournament identity');
      FTournamentId := GUIDToString(Id);
    end;
    FPdnPublishedHash := Data.Get('pdn_published_hash', '');
    FPreviousHash:=Data.Get('pdn_previous_hash','');
    FVerifiedPdnFingerprint := '';
    FStorageNotice := '';
    FPdnFileName := Data.Get('pdn_file_name', ChangeFileExt(ExpandFileName(AFileName), GameFileExtension));
    if (FPdnFileName <> '') and not FilenameIsAbsolute(FPdnFileName) then
      FPdnFileName := ExpandFileName(ExtractFilePath(ExpandFileName(AFileName)) + FPdnFileName);
    FLegacyPdnFileName := Data.Get('legacy_pdn_file_name', '');
    FPdnFileOwned := (Data.Get('storage_version', 0) >= 2) and
      Data.Get('pdn_owned', False);
    if (FPdnFileName = '') or not DirectoryExists(ExtractFilePath(FPdnFileName)) then
    begin
      NeedsSave:=True;
      // Rebuild from the saved games at the new location. A pre-existing
      // sibling PDN has not been claimed by this snapshot and must be preserved.
      FPdnFileName := ChangeFileExt(ExpandFileName(AFileName), GameFileExtension);
      FPdnFileOwned := False;
    end;
    if (Data.Get('storage_version', 0) >= 2) and
      (Data.Find('pdn_owned') = nil) and FileExists(FPdnFileName) and
      (FLegacyPdnFileName = '') then
      FLegacyPdnFileName := FPdnFileName;
    if (Data.Get('storage_version', 0) < 2) and FileExists(FPdnFileName) then
    begin
      // Never overwrite an older, unlinked archive while migrating standings.
      FLegacyPdnFileName := FPdnFileName;
      FPdnFileName := ChangeFileExt(FPdnFileName, '') + '.' + FTournamentId + GameFileExtension;
    end;
    FStorageError := '';
    FFileName := ExpandFileName(AFileName);
    if not IsTournamentDatabase(FFileName) and not FReadOnly then begin
      // The import and any published games linked to it stay intact.
      FFileName:=ChangeFileExt(FFileName,TournamentExtension);
      if FileExists(FFileName) or DirectoryExists(FFileName) then
        FFileName:=ReserveTournamentPath(ChangeFileExt(FFileName,''));
      FPdnFileOwned:=False;FPdnPublishedHash:='';
    end;
    FAcceptedTournamentSignature := TournamentSignature;
    if FInvalidationPanel <> nil then
      FInvalidationPanel.Visible := False;
    AdjustPairingGridColumnWidths;
    UpdateCrossTable;
  finally
    FLoadingTournament := False;
    Data.Free;OldLocks.Free;
  end;
  // Opening a tournament for inspection must leave its history unchanged.
  RefreshSprt;
  if not FReadOnly and (NeedsSave or (FPdnFileOwned and
      (not FileExists(FPdnFileName) or (SHA1Print(SHA1File(FPdnFileName))<>FPdnPublishedHash)))) then
    AutoSaveTournament
  else begin
    FPreviousHash:='';
    FSavedSettingsSignature:=SettingsSignature;
  end;
  UpdateButtons;
  if Assigned(FOnTitleChanged) then FOnTitleChanged(Self);
end;

procedure TTournamentDialog.InvalidateTournamentResults(Sender: TObject);
begin
  if FLoadingTournament then
    Exit;
  if FGrid = nil then
    Exit;
  if TournamentPairingGridIsEmpty(FGrid) then
  begin
    FAcceptedTournamentSignature := TournamentSignature;
    Exit;
  end;
  if TournamentSignature = FAcceptedTournamentSignature then
  begin
    if FInvalidationPanel <> nil then
      FInvalidationPanel.Visible := False;
    Exit;
  end;

  if (FInvalidationPanel <> nil) and not FInvalidationPanel.Visible then begin
    FInvalidationPanel.Visible := True;
    {$IFDEF LCLGTK2}
    MatchTabBackground(FInvalidationPanel);
    {$ENDIF}
  end;
  UpdateButtons;
end;

function TTournamentDialog.PendingInvalidatingChange: Boolean;
begin
  Result := (FInvalidationPanel <> nil) and FInvalidationPanel.Visible;
end;

function TTournamentDialog.TournamentSignature: string;
begin
  Result := Trim(FStartingFENEdit.Text) + '|' + Trim(FMovesEdit.Text) + '|' +
    Trim(FMinutesEdit.Text) + '|' + Trim(FIncrementEdit.Text) + '|' +
    IntToStr(FIncrementModeCombo.ItemIndex) + '|' +
    IntToStr(FRoundRobinGroup.ItemIndex)+'|'+IntToStr(FTimeUnitCombo.ItemIndex)+'|'+
    IntToStr(FTimeForfeitCombo.ItemIndex)+'|'+FAdjudicationTime.Text+'|'+FAdjudicationThreshold.Text+'|'+
    BoolToStr(FShuffleOpeningPairs.Checked,True)+'|'+Trim(FDepthEdit.Text)+'|'+Trim(FDepthTimeoutEdit.Text);
end;

procedure TTournamentDialog.ApplyInvalidatingChange(Sender: TObject);
begin
  if FReadOnly then Exit;
  try ReadSettings;MaxConcurrentGames;
  except on E:Exception do begin ShowGuiOkDialog(Self,'Tournament',E.Message);Exit;end;end;
  if not StartNewTournamentStorage then Exit;
  if FInvalidationPanel <> nil then
    FInvalidationPanel.Visible := False;

  if FRunning then
  begin
    FRunning := False;
    StopRunningGames;
    FTimer.Enabled := ActiveRunningGameCount > 0;
    UpdateButtons;
  end;

  ClearTournamentGameRefs;
  if FTimer <> nil then
    FTimer.Enabled := False;
  ClearTournamentPairingGrid(FGrid);
  FAcceptedTournamentSignature := TournamentSignature;
  UpdateCrossTable;
  UpdateButtons;
  AutoSaveTournament;
end;

procedure TTournamentDialog.RevertInvalidatingChange(Sender: TObject);
var
  Parts: TStringList;
begin
  if FInvalidationPanel <> nil then
    FInvalidationPanel.Visible := False;

  Parts := TStringList.Create;
  try
    Parts.Delimiter := '|';
    Parts.StrictDelimiter := True;
    Parts.DelimitedText := FAcceptedTournamentSignature;
    if Parts.Count >= 6 then
    begin
      FLoadingTournament := True;
      try
        FStartingFENEdit.Text := Parts[0];
        FMovesEdit.Text := Parts[1];
        FMinutesEdit.Text := Parts[2];
        FIncrementEdit.Text := Parts[3];
        FIncrementModeCombo.ItemIndex := StrToIntDef(Parts[4], 0);
        FRoundRobinGroup.ItemIndex := StrToIntDef(Parts[5], 0);
        if Parts.Count>=7 then FTimeUnitCombo.ItemIndex:=StrToIntDef(Parts[6],0)
        else FTimeUnitCombo.ItemIndex:=0;
        if Parts.Count>=12 then FDepthEdit.Text:=Parts[11] else FDepthEdit.Clear;
        if Parts.Count>=13 then FDepthTimeoutEdit.Text:=Parts[12] else FDepthTimeoutEdit.Text:='0';
        if Parts.Count>=10 then begin
          FTimeForfeitCombo.ItemIndex:=StrToIntDef(Parts[7],0);FAdjudicationTime.Text:=Parts[8];FAdjudicationThreshold.Text:=Parts[9];
        end;
      finally
        FLoadingTournament := False;
      end;
    end;
  finally
    Parts.Free;
  end;
  UpdateButtons;
end;

function TTournamentDialog.GameSetupForRow(ARow: Integer;
  out ASetup: TGameSetup): Boolean;
begin
  Result := False;
  ASetup:=Default(TGameSetup);ASetup.Variant:=FVariant;
  ASetup.WhitePlayer:=pkRegistered;ASetup.BlackPlayer:=pkRegistered;
  if not TournamentGridHasPairingAtRow(FGrid,ARow) then Exit;
  ASetup.WhiteEngine:=EngineForRow(ARow,True);ASetup.BlackEngine:=EngineForRow(ARow,False);
  if (ASetup.WhiteEngine=nil) or (ASetup.BlackEngine=nil) then
  begin FGrid.Cells[TournamentColReason,ARow]:='Missing engine';Exit;end;
  ASetup.TournamentGameDescription:=TournamentName+', game '+IntToStr(ARow);
  ASetup.TournamentLabel[gsWhite]:=FGrid.Cells[TournamentColWhite,ARow];
  ASetup.TournamentLabel[gsBlack]:=FGrid.Cells[TournamentColBlack,ARow];
  ASetup.StartingFEN:=StartingFENForRow(ARow);
  if ASetup.StartingFEN='' then ASetup.StartingFEN:=FVariant.DefaultStartingFEN;
  try
    ASetup.TimeForfeit:=ReadForfeit;ASetup.TimeForfeitEngine:=ForfeitEngine;
    ASetup.TimeControl:=ReadSettings;
    ASetup.FixedDepth:=ReadDepth;
    ASetup.DepthTimeoutSeconds:=ReadDepthTimeout;
    ASetup.ForcePonderOff:=FProfile.TournamentForcePonderOff;
    ValidateGameSetup(ASetup,FVariant,FProfile.EngineKinds);
  except on E:Exception do begin StartFailure(ARow,E.Message);Exit;end;end;
  Result := True;
end;

procedure TTournamentDialog.ResetConcurrency;
begin
  FConcurrency:=Default(TTournamentConcurrency);
  ConcurrencyChanged(nil);
end;

procedure TTournamentDialog.ConcurrencyChanged(Sender: TObject);
var Limit: Integer;
begin
  if not TryStrToInt(Trim(FConcurrentGamesEdit.Text),Limit) or (Limit<1) then Exit;
  FConcurrency.Configure(Limit,FAdaptive.Checked);
  UpdateEffectiveLimit;
end;

procedure TTournamentDialog.UpdateEffectiveLimit;
var S: string; Remaining: Integer;
begin
  S:='Effective: '+IntToStr(FConcurrency.Limit);
  Remaining:=FConcurrency.CooldownSeconds(TournamentQueueTick);
  if FRunning and (Remaining>0) then S:=S+Format(' (%d s)',[Remaining]);
  if FEffective.Caption=S then Exit;
  FEffective.Caption:=S;
  if FEffective.Parent<>nil then InvalidateLayout;
end;

procedure TTournamentDialog.ObserveLaunch(Running: TTournamentRunningGame; Game: TObject);
var PriorLimit: Integer; G: TRunningGame;
    Change: TConcurrencyChange;
begin
  if Running.LaunchObserved or not Running.Active or Running.RefereeStop or
    FCloseStopped or not (Game is TRunningGame) then Exit;
  G:=TRunningGame(Game);
  if not G.EnginesReady and ((G.Lifecycle<>rglFinished) or (G.LaunchDiagnostics='')) then Exit;
  Running.LaunchObserved:=True;
  PriorLimit:=FConcurrency.Limit;
  if G.EnginesReady then begin
    // Pairing keys may retain a pre-rename ID. Use current logical keys,
    // just as the runner does when reporting a failed launch.
    Change:=FConcurrency.Observe(True,TournamentQueueTick,
      EngineIdentityKey(EngineForRow(Running.Row,True)),
      EngineIdentityKey(EngineForRow(Running.Row,False)));
  end else
    Change:=FConcurrency.Observe(False,TournamentQueueTick,G.Interruption.EngineKey,'');
  ReportConcurrencyChange(Change,PriorLimit);
end;

procedure TTournamentDialog.ReportConcurrencyChange(Change: TConcurrencyChange; PriorLimit: Integer);
begin
  case Change of
    ccReduced: LogEvent(Format('Three launch failures in the last five attempts. Concurrent games reduced from %d to %d.',
      [PriorLimit,FConcurrency.Limit]),lsWarning);
    ccRecovered: LogEvent(Format('Successful launches. Concurrent games increased from %d to %d.',
      [PriorLimit,FConcurrency.Limit]));
    ccTimedRecovery: LogEvent(Format('Ten minutes without launch failures at %d concurrent games. Trying %d.',
      [PriorLimit,FConcurrency.Limit]));
    ccStepBack: LogEvent(Format('Launch failed after raising to %d. Concurrent games back to %d. Current target for the next attempt is %d successful launches.',
      [PriorLimit,FConcurrency.Limit,FConcurrency.Needed]),lsWarning);
    ccCooldown: LogEvent(Format('Repeated launch failures at one concurrent game. Delaying further launches for %d seconds.',
      [LaunchCooldownSeconds]),lsWarning);
    else Exit;
  end;
  UpdateEffectiveLimit;
end;

function TTournamentDialog.MaxConcurrentGames: Integer;
begin
  if not TryStrToInt(Trim(FConcurrentGamesEdit.Text),Result) or (Result<1) then
    raise EConvertError.Create('Concurrent games must be a positive integer');
end;

procedure TTournamentDialog.HighlightRow(ARow: Integer);
var
  Bounds: TRect;
  FixedBottom: Integer;
begin
  if (ARow > 0) and (ARow < FGrid.RowCount) then
  begin
    // Native row selection scrolls only as far as needed to reveal the row.
    FGrid.Row := ARow;
    // Selecting the same row is a no-op in LCL, even after manual scrolling.
    Bounds := FGrid.CellRect(FGrid.Col, ARow);
    FixedBottom := 0;
    if FGrid.FixedRows > 0 then
      FixedBottom := FGrid.CellRect(FGrid.Col, FGrid.FixedRows - 1).Bottom;
    if (Bounds.Top < FixedBottom) or (Bounds.Bottom > FGrid.ClientHeight) then
      FGrid.TopRow := ARow;
  end;
end;

function TTournamentDialog.StartTournament(out AMessage:string;CommandMode:Boolean;AllowShared:Boolean):TTournamentStartResult;
var Row:Integer;Eligible:Boolean;
begin
  AMessage:='';
  if FReadOnly then begin AMessage:='Tournament is read-only';Exit(tsrFailed);end;
  if FRunning then begin AMessage:='Tournament is already running';Exit(tsrAlreadyRunning);end;
  if FRefereeStopPending then begin AMessage:='Tournament is still stopping';Exit(tsrFailed);end;
  if TournamentPairingGridIsEmpty(FGrid) then begin
    AMessage:='Create a pairing before playing';Exit(tsrNothingEligible);end;
  if PendingInvalidatingChange then begin
    AMessage:='Apply or discard the pending tournament changes first';Exit(tsrCancelled);end;
  try
    RefreshRegistrations;
    ReadSettings;MaxConcurrentGames;
    for Row:=1 to FGrid.RowCount-1 do
      if Copy(FGrid.Cells[TournamentColReason,Row],1,Length(InstanceFailurePrefix))=InstanceFailurePrefix then
        FGrid.Cells[TournamentColReason,Row]:='';
    Eligible:=False;
    for Row:=1 to FGrid.RowCount-1 do
      if IsRowStartable(Row,nil) then Eligible:=True;
    if not Eligible then begin
      AMessage:='No eligible games. Finished results are preserved; use Reschedule for stopped or failed games.';
      UpdateButtons;Exit(tsrNothingEligible);
    end;
    if not ConfirmSharedExecutables(CommandMode,AllowShared) then begin
      if CommandMode then AMessage:=RegistrationConflictText
      else AMessage:='Tournament start cancelled';Exit(tsrCancelled);end;
    AutoSaveTournament;
    if FStorageError<>'' then begin AMessage:=FStorageError;Exit(tsrFailed);end;
    FInstanceError:='';FreeAndNil(FInstances);
    for Row:=1 to FGameRecords.Count do GameRecord(Row).PlayEvent:=peNone;
    ResetConcurrency;
    FRetryPass:=False;
    FreeAndNil(FReservedInstallations);
    FCloseStopped:=False;FRunning:=True;FNextLaunchTick:=0;
    LogEvent('Play started - '+TournamentName);
    StartPendingGames;
    FTimer.Enabled:=FRunning or (ActiveRunningGameCount>0);UpdateButtons;
    if FInstanceError<>'' then begin AMessage:=FInstanceError;Exit(tsrFailed);end;
    if FStorageError<>'' then begin AMessage:=FStorageError;Exit(tsrFailed);end;
    if (not FRunning) and (ActiveRunningGameCount=0) then begin
      AMessage:='No game could be started. See the tournament Reason column.';Exit(tsrFailed);
    end;
    Result:=tsrStarted;
  except on E:Exception do begin AMessage:=E.Message;LogEvent(AMessage,lsError);Result:=tsrFailed;end;end;
end;

procedure TTournamentDialog.StartStopClick(Sender:TObject);
var MessageText:string;
begin
  if (Sender=FStartStopButton) and not FStartStopButton.Enabled then Exit;
  if StartTournament(MessageText)<>tsrStarted then
    if MessageText<>'' then ShowGuiConfirmationDialog(Self,'Tournament',MessageText,'OK','',mrCancel,False,True);
end;

procedure TTournamentDialog.RefereeStopClick(Sender:TObject);
begin
  StopTournament;
end;

procedure TTournamentDialog.StopTournament;
var Row:Integer;
begin
  if FRefereeStopPending or ((not FRunning) and (ActiveRunningGameCount=0)) then Exit;
  if FInstances<>nil then FInstances.Cancel;
  for Row:=1 to FGrid.RowCount-1 do if IsPreparingInstances(FGrid.Cells[TournamentColReason,Row]) then FGrid.Cells[TournamentColReason,Row]:='';
  FRunning:=False;FCloseStopped:=False;FRefereeStopPending:=True;
  LogEvent(RefereeStopText,lsWarning);
  StopRunningGames(True);
  FTimer.Enabled:=ActiveRunningGameCount>0;
  ReleaseIdleInstances;
  UpdateButtons;
end;

procedure TTournamentDialog.FinishRefereeStop;
begin
  if FRefereeStopPending and (ActiveRunningGameCount=0) then begin
    FRefereeStopPending:=False;
    SummarizePlay;
  end;
end;

procedure TTournamentDialog.StopRunningGames(ByReferee:Boolean);
var
  AReason:string;
  Game: TRunningGame;
  I: Integer;
  RunningGame: TTournamentRunningGame;
begin
  if ByReferee then AReason:=RefereeStopText else AReason:='Tournament stopped';
  LeaveEngineQueue;
  for I := FRunningGames.Count - 1 downto 0 do
  begin
    RunningGame := TTournamentRunningGame(FRunningGames[I]);
    if not RunningGame.Active then
      Continue;
    Game := TournamentRunningGameFor(Owner, RunningGame);
    if Game <> nil then
    begin
      if Game.Lifecycle = rglFinished then
      begin
        CaptureTournamentGame(RunningGame, Game);
        ApplyTournamentGameResultToRow(FGrid, RunningGame.Row, Game,FProfile.FileFormat);
        LogResult(RunningGame.Row);
        ObserveLaunch(RunningGame,Game);
        RunningGame.Active := False;
      end
      else
      begin
        if ByReferee then RunningGame.RefereeStop:=True;
        if Owner is TMainForm then
          if FCloseStopped then TMainForm(Owner).MarkGameStopped(Game,ClosedText)
          else TMainForm(Owner).MarkGameStopped(Game, AReason)
        else if ByReferee then Game.RequestStop(AReason)
        else Game.Runner.PostStop;
        if (RunningGame.Row > 0) and (RunningGame.Row < FGrid.RowCount) then
        begin
          FGrid.Cells[TournamentColResult, RunningGame.Row] := '*';
          if ByReferee then
            FGrid.Cells[TournamentColReason,RunningGame.Row]:=AReason
          else FGrid.Cells[TournamentColReason, RunningGame.Row] := StoppingText;
        end;
        Continue;
      end;
    end;
    RunningGame.Active := False;
  end;
  if (not FClosing) and (FGrid <> nil) then
    FGrid.Invalidate;
  if not FClosing then
    UpdateCrossTable;
  FinishRefereeStop;
  AutoSaveTournament;
end;

procedure TTournamentDialog.GameRemoved(AGame: TObject);
var I: Integer; Running: TTournamentRunningGame;
begin
  if not (AGame is TRunningGame) then Exit;
  // Once finalized, the dialog owns only history references (game IDs).
  // Destroy releases them together without revisiting every finished game.
  if FShutdownFinalized then Exit;
  GameStopped(AGame,False);
  for I := FRunningGames.Count - 1 downto 0 do
  begin
    Running := TTournamentRunningGame(FRunningGames[I]);
    if Running.GameId = TRunningGame(AGame).Id then
    begin Running.Free; FRunningGames.Delete(I); end;
  end;
  // Ordinary removals save immediately. During application shutdown the
  // destructor saves the drained results once, after all captures finish.
  if not FClosing then AutoSaveTournament(False,True,FRunning);
end;

procedure TTournamentDialog.GameStopped(AGame: TObject;SaveNow:Boolean);
var
  I: Integer;
  WasActive:Boolean;
  RunningGame: TTournamentRunningGame;
begin
  for I := FRunningGames.Count - 1 downto 0 do
  begin
    RunningGame := TTournamentRunningGame(FRunningGames[I]);
    if not RunningGame.Active and not RunningGame.PendingCapture then
      Continue;
    if not (AGame is TRunningGame) then
      Continue;
    if RunningGame.GameId <> TRunningGame(AGame).Id then
      Continue;

    WasActive:=RunningGame.Active;
    MarkChanged(RunningGame.Row);
    if TRunningGame(AGame).Lifecycle = rglFinished then
      CaptureTournamentGame(RunningGame, AGame);
    if (RunningGame.Row > 0) and (RunningGame.Row < FGrid.RowCount) then
    begin
      if (AGame is TRunningGame) and
        (TRunningGame(AGame).Lifecycle = rglFinished) and
        (TRunningGame(AGame).State in [gosGameOver, gosError]) then
      begin
        ApplyTournamentGameResultToRow(FGrid, RunningGame.Row,
          TRunningGame(AGame),FProfile.FileFormat);
        if GameRecord(RunningGame.Row).ManualResult <> '' then
        begin
          FGrid.Cells[TournamentColResult, RunningGame.Row] := GameRecord(RunningGame.Row).EffectiveResult;
          FGrid.Cells[TournamentColReason, RunningGame.Row] := TournamentRefereeReason(
            FGrid.Cells[TournamentColReason,RunningGame.Row],GameRecord(RunningGame.Row).EffectiveResult,FProfile.FileFormat);
        end;
        if GameRecord(RunningGame.Row).CaptureError <> '' then
          FGrid.Cells[TournamentColReason, RunningGame.Row] := 'Capture failed: ' + GameRecord(RunningGame.Row).CaptureError;
      end
      else
      begin
        FGrid.Cells[TournamentColResult, RunningGame.Row] := '*';
        if (AGame is TRunningGame) and
          (TRunningGame(AGame).Lifecycle <> rglFinished) then
          FGrid.Cells[TournamentColReason, RunningGame.Row] := StoppingText
        else
          if FCloseStopped then FGrid.Cells[TournamentColReason, RunningGame.Row]:=ClosedText
          else if RunningGame.RefereeStop then
            FGrid.Cells[TournamentColReason,RunningGame.Row]:=RefereeStopText
          else FGrid.Cells[TournamentColReason, RunningGame.Row] := 'Stopped';
      end;
    end;
    if (not (AGame is TRunningGame)) or
      (TRunningGame(AGame).Lifecycle = rglFinished) then
    begin
      if WasActive then begin
        LogResult(RunningGame.Row,FCloseStopped and
          (AGame is TRunningGame) and not (TRunningGame(AGame).State in [gosGameOver,gosError]));
        ObserveLaunch(RunningGame,AGame);
      end;
      RunningGame.Active := False;
    end
    else if (AGame is TRunningGame) and
      (TRunningGame(AGame).Lifecycle = rglRemoveRequested) then
    begin
      RunningGame.Free;
      FRunningGames.Delete(I);
    end;
    Break;
  end;

  if (not FClosing) and (FGrid <> nil) then
    FGrid.Invalidate;
  if not FClosing then
  begin
    UpdateCrossTable;
    UpdateButtons;
  end;
  FinishRefereeStop;
  if SaveNow then AutoSaveTournament(False,True,FRunning or (ActiveRunningGameCount>0));
  ReleaseIdleInstances;
end;

procedure TTournamentDialog.RegisterRunningGame(ARow: Integer; AGame: TObject);
var
  RunningGame: TTournamentRunningGame;
begin
  if not (AGame is TRunningGame) or
    (not TournamentGridHasPairingAtRow(FGrid, ARow)) or IsRowRunning(ARow) then
    raise EInvalidOperation.Create('Cannot register a game for this tournament row');
  MarkChanged(ARow);
  NoteSprtStarted;
  RunningGame := TTournamentRunningGame.Create;
  RunningGame.Active := True;
  RunningGame.Row := ARow;
  RunningGame.GameId := TRunningGame(AGame).Id;
  TRunningGame(AGame).TournamentOwner := Self;
  TRunningGame(AGame).TournamentRecordKey:=HistoryKey(ARow);
  if FProfile.FileFormat=gffPgn then GameRecord(ARow).StartDate:=FormatDateTime('yyyy.mm.dd',TRunningGame(AGame).StartedAt);
  FRunningGames.Add(RunningGame);
  if (GameRecord(ARow).LaunchRetry=lrScheduled) then
    GameRecord(ARow).PlayEvent:=peRetryPending;
  FGrid.Cells[TournamentColReason, ARow] := RunningText;
  LogEvent('Game '+IntToStr(ARow)+' started: '+FGrid.Cells[TournamentColWhite,ARow]+
    ' vs '+FGrid.Cells[TournamentColBlack,ARow]);
  UpdateButtons;
  // LogEvent has marked storage pending and armed the timer. Bound the
  // delay from the first launch, even when other games start meanwhile.
  if not FLaunchPending then begin
    FLaunchPending:=True;
    FSaveTimer.Interval:=LaunchSaveDelayMs;
  end;
end;

procedure TTournamentDialog.SizeLog;
var H:Integer;
begin
  FEventLog.SyncUiSize;
  H:=MeasureGuiText('Ag',FEventLog.Font).cy;
  if FLogPanel.Constraints.MinHeight=0 then FLogPanel.Height:=4*H;
  FLogPanel.Constraints.MinHeight:=3*H;
end;

procedure TTournamentDialog.ReloadLogAppearance;
var Prefs:TGuiPreferences;
begin
  LoadGuiPreferences(Prefs,GameVariantId(FVariant));
  FEventLog.ApplyAppearance(Prefs,lkTournament);
  SizeLog;
end;

procedure TTournamentDialog.ClearPendingSave;
begin
  FSaveTimer.Enabled:=False;
  FSaveTimer.Interval:=LogSaveDelayMs;
  FChangedRows:=nil;FCompletedRows:=nil;
  FDeferredResult:=False;FDeferredLaunch:=False;FDeferredLog:=False;
  FLaunchPending:=False;
  FLogDirty:=False;
  FLogSaveError:='';
end;

procedure TTournamentDialog.FlushPendingSave(Async:Boolean);
var Job:TTournamentWrite;
begin
  if FReadOnly then Exit;
  // A failed result transaction must be retried as a complete snapshot.
  // Never publish just its log entries ahead of the missing results.
  if FStorageError<>'' then Exit;
  if Async and WritePending then begin
    if FLaunchPending then FDeferredLaunch:=True else FDeferredLog:=True;
    Exit;
  end;
  FinishWrite(True);
  if FLaunchPending or FDeferredResult or FDeferredLaunch then begin
    FSaveTimer.Enabled:=False;
    AutoSaveTournament(not FDeferredResult,True,Async);
    if FStorageError<>'' then raise EInOutError.Create(FStorageError);
    Exit;
  end;
  if not FLogDirty or (FFileName='') then Exit;
  FSaveTimer.Enabled:=False;
  if FFileLocks=nil then raise EInOutError.Create('Missing tournament file lock');
  FFileLocks.Acquire(FFileName);
  Job:=TTournamentWrite.Create;
  try
    Job.Path:=FFileName;Job.Identity:=FTournamentId;
    Job.Events:=TournamentEventsJson(FLogEntries,FSavedEvents);
    Job.FirstEvent:=FSavedEvents;
  except Job.Free;raise;end;
  SubmitWrite(Job,Async);
end;

procedure TTournamentDialog.SaveTimerTick(Sender:TObject);
begin
  if FSaveTimer=nil then Exit;
  FSaveTimer.Enabled:=False;
  try
    FlushPendingSave(Sender<>nil);
  except
    on E:Exception do
      if not FWritingLog then StorageFailed(E.Message)
      else LogSaveFailed(E.Message);
  end;
end;

{$IFDEF GWDGUI_NONINTERACTIVE_TEST}
procedure TTournamentDialog.TestDrainWrites;
begin
  FinishWrite(True);
  if FDeferredResult or FDeferredLaunch then AutoSaveTournament(not FDeferredResult,True);
end;
{$ENDIF}

procedure TTournamentDialog.AddEditEnginesAction(Handler: TNotifyEvent);
begin
  if not Assigned(Handler) then Exit;
  FOnEditEngines := Handler;
  FEventLog.PopupMenu.Items.Add(NewLine);
  FEventLog.PopupMenu.Items.Add(NewItem('Edit engines...', 0, False, True,
    @EditEnginesClick, 0, ''));
end;

procedure TTournamentDialog.EditEnginesClick(Sender: TObject);
begin
  FOnEditEngines(Self);
end;

procedure TTournamentDialog.ToggleLogFilter(Sender:TObject);
begin
  RefreshLog;
end;

procedure TTournamentDialog.AppendVisibleEvent(const Entry:TLogEvent);
const Roles:array[TLogSeverity] of TLogColor=(lcInfo,lcWarning,lcError);
begin
  FEventLog.AppendEvent(Roles[Entry.Severity],
    Entry.Timestamp+' ['+LogLabels[Entry.Severity]+'] '+Entry.MessageText);
end;

procedure TTournamentDialog.RefreshLog;
var Entry:TLogEvent;
begin
  FEventLog.Lines.BeginUpdate;
  try
    FEventLog.ResetLines;
    for Entry in FLogEntries do AppendVisibleEvent(Entry);
  finally FEventLog.Lines.EndUpdate;end;
  FEventLog.FollowTail;
end;

procedure TTournamentDialog.LogEvent(const AText:string;Severity:TLogSeverity);
var N:Integer;
begin
  if (FEventLog=nil) or (csDestroying in ComponentState) then Exit;
  N:=Length(FLogEntries);
  SetLength(FLogEntries,N+1);
  FLogEntries[N].Timestamp:=FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz',Now);
  FLogEntries[N].MessageText:=StringReplace(StringReplace(AText,#13,' ',[rfReplaceAll]),#10,' ',[rfReplaceAll]);
  FLogEntries[N].Severity:=Severity;
  if not FReadOnly then begin
    FLogDirty:=True;
    if not FClosing then FSaveTimer.Enabled:=True;
  end;
  AppendVisibleEvent(FLogEntries[N]);
  FEventLog.FollowTail;
end;

function TTournamentDialog.EventLogSnapshot:TJSONArray;
var Entry:TLogEvent;
begin
  Result:=TJSONArray.Create;
  try
    for Entry in FLogEntries do Result.Add(LogLine(Entry));
  except Result.Free;raise;end;
end;

procedure TTournamentDialog.LogResult(Row:Integer;ClosedByUser:Boolean);
var Detail,Reason:string;Event:TPlayEvent;R:TTournamentGameRecord;
begin
  R:=GameRecord(Row);
  Detail:='Game '+IntToStr(Row)+' result '+R.EffectiveResult;
  Reason:=FGrid.Cells[TournamentColReason,Row];
  if Reason<>'' then Detail+=' - '+Reason;
  Event:=peNone;
  if R.CaptureError<>'' then Event:=pePlayError
  else if R.EffectiveResult='*' then begin
    { Only a runner launch diagnostic qualifies for automatic replay. }
    if R.Interruption.Kind=ikRefereeStop then Event:=peRefereeStop
    else if R.LaunchDiagnostics<>'' then begin
      if R.PlayEvent=peRetryPending then Event:=peRetryFailed
      else Event:=peLaunchFailed;
    end else if ClosedByUser and (R.Interruption.Kind=ikNone) then begin
      // Closing a tab is neither a failed attempt nor a referee Stop command.
      R.PlayEvent:=peNone;
      LogEvent(Detail,lsWarning);
      Exit;
    end else Event:=pePlayError;
  end else if R.PlayEvent=peRetryPending then
    Event:=peRecovered;
  R.PlayEvent:=Event;
  case Event of
    peRefereeStop: LogEvent(Detail,lsWarning);
    pePlayError,peLaunchFailed,peRetryFailed: LogEvent(Detail,lsError);
    else LogEvent(Detail);
  end;
end;

procedure TTournamentDialog.StartFailure(ARow: Integer; const AReason: string);
begin
  FGrid.Cells[TournamentColResult,ARow]:='*';
  MarkChanged(ARow);
  FGrid.Cells[TournamentColReason,ARow]:='Could not start: '+AReason;
  LogResult(ARow);
  DebugLn(['Tournament row ',ARow,': ',FGrid.Cells[TournamentColReason,ARow]]);
  AutoSaveTournament(False,True,True);
end;

procedure TTournamentDialog.ReleaseIdleInstances;
begin
 if (not FRunning) and (ActiveRunningGameCount=0) then FreeAndNil(FInstances);
end;

function TTournamentDialog.PrepareInstances:Boolean;
var Engines:TExternalEngineList;Demands:array of Integer;Keys,PlayerKeys:TStringList;
 I,Capacity:Integer;CopyDef:TExternalEngineDefinition;Progress:TInstanceProgress;NewGenerations,Reason,JudgeKey:string;JudgeSharesPlayer,HasDxp:Boolean;
 procedure Add(Definition:TExternalEngineDefinition);
 var Index:Integer;
 begin
  if Definition=nil then Exit;
  Index:=Keys.IndexOf(EngineIdentityKey(Definition));
  if Index<0 then begin
   Index:=Keys.Add(EngineIdentityKey(Definition));CopyDef:=TExternalEngineDefinition.Create;CopyDef.Assign(Definition);Engines.Add(CopyDef);
   SetLength(Demands,Index+1);Demands[Index]:=0;
  end;
  Inc(Demands[Index]);
 end;
begin
 Result:=False;
 try
 Capacity:=MaxConcurrentGames;
 if (Capacity=1) and (FInstances=nil) and (FInstanceGenerations='') then Exit(True);
 if FInstances=nil then begin
  Engines:=TExternalEngineList.Create;Keys:=TStringList.Create;PlayerKeys:=TStringList.Create;
  PlayerKeys.Sorted:=True;PlayerKeys.Duplicates:=dupIgnore;HasDxp:=False;Demands:=nil;
  JudgeKey:=EngineIdentityKey(ForfeitEngine);JudgeSharesPlayer:=False;
  try
   for I:=1 to FGrid.RowCount-1 do if IsRowStartable(I,nil) then begin
    PlayerKeys.Add(EngineIdentityKey(EngineForRow(I,True)));PlayerKeys.Add(EngineIdentityKey(EngineForRow(I,False)));
    HasDxp:=HasDxp or (EngineForRow(I,True).Kind=eekDxp) or (EngineForRow(I,False).Kind=eekDxp);
    if (JudgeKey<>'') and ((EngineIdentityKey(EngineForRow(I,True))=JudgeKey) or
      (EngineIdentityKey(EngineForRow(I,False))=JudgeKey)) then JudgeSharesPlayer:=True;
    Add(EngineForRow(I,True));Add(EngineForRow(I,False));Add(ForfeitEngine);
   end;
   if Engines.Count=0 then Exit(True);
   if HasDxp and (PlayerKeys.Count=2) and (Capacity>1) then
    raise EInvalidOperation.Create('Automatic DXP instances require isolated endpoint rebinding, which is not supported yet. Use concurrent games = 1 for this two-engine match.');
   FInstanceError:='';
   FLastEngineWait:='';
   FInstances:=TEngineInstancePreparation.Create(Engines,Demands,JudgeKey,JudgeSharesPlayer);
  finally PlayerKeys.Free;Keys.Free;Engines.Free;end;
 end;
 FInstances.Grow(Capacity);
 if not FInstances.Ready then begin
  Progress:=FInstances.Data.Progress;
  Reason:=PreparingPrefix+': '+Progress.Detail;
  if Progress.WaitingForEngine then begin
   if FLastEngineWait<>Reason then begin
    FLastEngineWait:=Reason;
    LogEvent(Reason,lsWarning);
   end;
  end else begin
   FLastEngineWait:='';
   if Progress.Total>0 then
    Reason+=' ('+IntToStr(Progress.Done)+'/'+IntToStr(Progress.Total)+' bytes)';
  end;
  LeaveEngineQueue;
  for I:=1 to FGrid.RowCount-1 do if not IsRowRunning(I) and
    not TournamentResultIsKnown(ParseTournamentResult(FGrid.Cells[TournamentColResult,I],FProfile.FileFormat)) and
    ((FGrid.Cells[TournamentColReason,I]='') or TournamentReasonIsTransient(FGrid.Cells[TournamentColReason,I])) then FGrid.Cells[TournamentColReason,I]:=Reason;
  Exit;
 end;
 repeat
  Reason:=FInstances.Data.TakeCopyReport;
  if Reason<>'' then LogEvent(Reason);
 until Reason='';
 if FInstances.Error<>'' then raise EInOutError.Create(FInstances.Error);
 NewGenerations:=FInstances.Data.Generations;
 if (FInstanceGenerations<>NewGenerations) and HasStartedPlay then FInstanceEvidenceAmended:=True;
 FInstanceGenerations:=NewGenerations;
 for I:=1 to FGrid.RowCount-1 do if IsPreparingInstances(FGrid.Cells[TournamentColReason,I]) then FGrid.Cells[TournamentColReason,I]:='';
 Result:=True;
 except on E:Exception do begin
  FInstanceError:=E.Message;FRunning:=False;LeaveEngineQueue;
  LogEvent('Engine instance preparation failed: '+FInstanceError,lsError);
  for I:=1 to FGrid.RowCount-1 do
   if TournamentGridHasPairingAtRow(FGrid,I) and not IsRowRunning(I) and
      not TournamentResultIsKnown(ParseTournamentResult(FGrid.Cells[TournamentColResult,I],FProfile.FileFormat)) and
      ((FGrid.Cells[TournamentColReason,I]='') or TournamentReasonIsTransient(FGrid.Cells[TournamentColReason,I])) then
     FGrid.Cells[TournamentColReason,I]:=InstanceFailurePrefix+FInstanceError;
  ReleaseIdleInstances;Result:=False;
 end;end;
end;

function TTournamentDialog.LaunchRetryPending(Row:Integer):Boolean;
var R:TTournamentGameRecord;
begin
  Result:=False;
  if FRetryPass or not FRunning or FClosing or FReadOnly or FRefereeStopPending or
     (FStorageError<>'') or (FInstanceError<>'') or (Row>FGameRecords.Count) or
     (GameRecord(Row).PlayEvent<>peLaunchFailed) then Exit;
  R:=GameRecord(Row);
  Result:=(R.Attempt=1) and (R.LaunchDiagnostics<>'') and (R.CaptureError='') and
    (R.ManualResult='') and (R.EffectiveResult='*');
end;

function TTournamentDialog.ScheduleLaunchRetries(LatestRound:Integer):Boolean;
var Row:Integer;
begin
  Result:=False;
  if FRetryPass then Exit;
  for Row:=1 to FGameRecords.Count do if GameRecord(Row).PlayEvent=peLaunchFailed then begin
    if not LaunchRetryPending(Row) or
       ((LatestRound>0) and (StrToIntDef(FGrid.Cells[TournamentColRound,Row],0)<>LatestRound)) then begin
      GameRecord(Row).PlayEvent:=peNone;
      Continue;
    end;
    RescheduleRow(Row);
    GameRecord(Row).LaunchRetry:=lrScheduled;
    GameRecord(Row).PlayEvent:=peRetryPending;
    LogEvent('Rescheduled game '+IntToStr(Row)+' after engine launch failure',lsWarning);
    Result:=True;
  end;
  FRetryPass:=True;
  if Result then begin
    FGrid.Invalidate;
    UpdateCrossTable;
    AutoSaveTournament(False,True,True);
  end;
end;

procedure TTournamentDialog.SummarizePlay;
var Row:Integer;Recovered,Failed,Stopped,Unretried,Crashes,Timeouts,OtherErrors:string;
  procedure AppendNumber(var List:string);
  begin
    if List<>'' then List:=List+', ';
    List:=List+IntToStr(Row);
  end;
  procedure Report(Severity:TLogSeverity;const List,MessageText:string);
  begin
    if List='' then Exit;
    if Pos(',',List)>0 then LogEvent('Games '+List+MessageText,Severity)
    else LogEvent('Game '+List+MessageText,Severity);
  end;
begin
  Recovered:='';Failed:='';Stopped:='';Unretried:='';
  Crashes:='';Timeouts:='';OtherErrors:='';
  for Row:=1 to FGameRecords.Count do begin
    if (GameRecord(Row).PlayEvent in [peRefereeStop,pePlayError]) and
       (GameRecord(Row).Attempt=2) and (GameRecord(Row).LaunchRetry=lrSucceeded) then
      AppendNumber(Recovered);
    case GameRecord(Row).PlayEvent of
      peLaunchFailed: AppendNumber(Unretried);
      peRecovered: AppendNumber(Recovered);
      peRetryFailed: AppendNumber(Failed);
      peRefereeStop: AppendNumber(Stopped);
      pePlayError:
        case GameRecord(Row).Interruption.Kind of
          ikCrash: AppendNumber(Crashes);
          ikTimeout: AppendNumber(Timeouts);
          else AppendNumber(OtherErrors);
        end;
    end;
  end;
  Report(lsError,Crashes,' interrupted by an engine crash');
  Report(lsError,Timeouts,' interrupted by a search timeout');
  Report(lsError,OtherErrors,' had other play or recording errors');
  Report(lsWarning,Recovered,' launched after rescheduling');
  Report(lsWarning,Stopped,' stopped by the referee');
  Report(lsError,Unretried,' failed to launch');
  Report(lsError,Failed,' failed to launch after rescheduling');
  for Row:=1 to FGameRecords.Count do GameRecord(Row).PlayEvent:=peNone;
end;

procedure TTournamentDialog.StartPendingGames;
var
  BusyEngineKeys, RequestKeys: TStringList;
  Queue: TTournamentEngineQueue;
  Blocker: TObject;
  GameObject: TObject;
  LatestRound, MaxGames, Row: Integer;
  Setup: TGameSetup;
  StartedAny: Boolean;

  function Eligible(ARow: Integer): Boolean;
  begin
    Result := (not TournamentRoundRobinIndexIsSwiss(FRoundRobinGroup.ItemIndex) or
      (StrToIntDef(FGrid.Cells[TournamentColRound, ARow], 0) = LatestRound)) and
      IsRowStartable(ARow, nil);
  end;

  procedure PublishTurn;
  var Candidate: Integer;
  begin
    // Publish this turn's candidates before checking precedence. Busy engines
    // still enter the queue; their wait survives subsequent timer ticks.
    if Queue <> nil then begin
      Queue.BeginUpdate(Self);
      try
        for Candidate := 1 to FGrid.RowCount - 1 do begin
          if not Eligible(Candidate) or not GameSetupForRow(Candidate, Setup) then Continue;
          RequestKeys.Clear;
          AddEngineReservationKeys(Setup.WhiteEngine, RequestKeys);
          AddEngineReservationKeys(Setup.BlackEngine, RequestKeys);
          AddEngineReservationKeys(Setup.TimeForfeitEngine,RequestKeys);
          Queue.Request(Self, Candidate, RequestKeys, FNextLaunchTick);
        end;
      finally Queue.EndUpdate(Self); end;
    end;
    FStaggerPublished := True;
  end;
begin
  if not FRunning or not Assigned(FOnStartGame) then begin
    LeaveEngineQueue;
    Exit;
  end;
  ClearStaleRunningReasons;
  StartedAny := False;
  try
    FConcurrency.Configure(MaxConcurrentGames,FAdaptive.Checked);
    if not PrepareInstances then Exit;
    MaxGames := FConcurrency.Limit;
    ReportConcurrencyChange(FConcurrency.Tick(TournamentQueueTick),MaxGames);
    MaxGames := FConcurrency.Limit;
  except on E: Exception do begin
    FStorageError := E.Message; FRunning := False;
    LogEvent('Scheduling failed: '+FStorageError,lsError);
    LeaveEngineQueue; UpdateButtons; Exit;
  end; end;
  if ActiveRunningGameCount >= MaxGames then begin LeaveEngineQueue; Exit; end;
  // Back off without holding a turn or delaying the final summary.
  if (FConcurrency.CooldownSeconds(TournamentQueueTick)>0) and
     (FindNextUnplayedRow<>0) then begin LeaveEngineQueue; Exit; end;
  // Avoid rescanning every pairing on each timer tick during the same delay.
  if FStaggerPublished and (TournamentQueueTick < FNextLaunchTick) then Exit;

  Queue := nil;
  if Owner is TMainForm then Queue := TMainForm(Owner).TournamentEngineQueue;
  BusyEngineKeys := TStringList.Create;
  RequestKeys := TStringList.Create;
  try
    BusyEngineKeys.Sorted := True;
    BusyEngineKeys.Duplicates := dupIgnore;
    LatestRound := 0;
    if TournamentRoundRobinIndexIsSwiss(FRoundRobinGroup.ItemIndex) then
      for Row := 1 to FGrid.RowCount - 1 do
        if StrToIntDef(FGrid.Cells[TournamentColRound, Row], 0) > LatestRound then
          LatestRound := StrToIntDef(FGrid.Cells[TournamentColRound, Row], 0);

    // Make the next turn visible before the stagger expires. Other tabs
    // may get their timer callbacks first after a delayed GUI update.
    PublishTurn;
    if TournamentQueueTick < FNextLaunchTick then Exit;
    if Owner is TMainForm then
      TMainForm(Owner).CollectBusyEngineKeys(BusyEngineKeys);

    for Row := 1 to FGrid.RowCount - 1 do begin
      if not FRunning then Break;
      if not Eligible(Row) or not IsRowStartable(Row, BusyEngineKeys) then Continue;
      Blocker := nil;
      if Queue <> nil then Blocker := Queue.BlockingOwner(Self, Row, BusyEngineKeys);
      if Blocker <> nil then begin
        FGrid.Cells[TournamentColReason, Row] := AllocationText;
        if Blocker is TTournamentDialog then
          FGrid.Cells[TournamentColReason, Row] := AllocationText+': '+
            TTournamentDialog(Blocker).TournamentName+' has waited longer';
        Continue;
      end;
      if not GameSetupForRow(Row, Setup) then Continue;
      GameObject := nil;
      try
        if FInstances<>nil then Setup.LaunchPlan:=FInstances.Data.AcquirePlan(Setup.WhiteEngine,Setup.BlackEngine,Setup.TimeForfeitEngine);
        try FOnStartGame(Self, Setup, 'Tournament game', GameObject);finally Setup.LaunchPlan:=nil;end;
      except on E: Exception do begin StartFailure(Row, E.Message); Continue; end; end;
      if not (GameObject is TRunningGame) then begin
        StartFailure(Row, 'Game start was rejected'); Continue;
      end;
      if Queue<>nil then Queue.GameStarted(Self,Row,BusyEngineKeys);
      RegisterRunningGame(Row, GameObject);
      FGrid.Invalidate;
      HighlightRow(Row);
      StartedAny := True;
      FNextLaunchTick := TournamentQueueTick + TournamentLaunchStaggerMs;
      // Both engines are now reserved by the existing game infrastructure.
      // Rejoin at the back for this tournament's next game.
      LeaveEngineQueue;
      if FRunning and (ActiveRunningGameCount < MaxGames) then PublishTurn;
      Break;
    end;
  finally
    RequestKeys.Free;
    BusyEngineKeys.Free;
  end;
  if FRunning and (not StartedAny) and (ActiveRunningGameCount = 0) and
    (FindNextUnplayedRow = 0) then begin
    if ScheduleLaunchRetries(LatestRound) then Exit;
    SummarizePlay;
    FRunning := False;
    LeaveEngineQueue;
    FTimer.Enabled := False;
    HighlightRow(0);
    LogEvent('Play ended - no more eligible games');
  end;
end;

procedure TTournamentDialog.TimerTick(Sender: TObject);
var
  SaveResults: Boolean;
  Game: TRunningGame;
  I: Integer;
  RunningGame: TTournamentRunningGame;
begin
  WriterTick(Self);
  if (not FRunning) and (ActiveRunningGameCount = 0) then begin
    ReleaseIdleInstances;
    FTimer.Enabled:=False;
    Exit;
  end;

  SaveResults := False;
  for I := FRunningGames.Count - 1 downto 0 do
  begin
    RunningGame := TTournamentRunningGame(FRunningGames[I]);
    if not RunningGame.Active then
      Continue;
    Game := TournamentRunningGameFor(Owner, RunningGame);
    if Game = nil then
    begin
      RunningGame.Active := False;
      Continue;
    end;
    CaptureGameOptions(RunningGame.Row,Game);
    if Game.Lifecycle <> rglFinished then begin
      ObserveLaunch(RunningGame,Game);
      if (GameRecord(RunningGame.Row).LaunchRetry=lrScheduled) and Game.EnginesReady then begin
        MarkChanged(RunningGame.Row);
        GameRecord(RunningGame.Row).LaunchRetry:=lrSucceeded;
        SaveResults := True;
      end;
      Continue;
    end;

    CaptureTournamentGame(RunningGame, Game);
    if Game.State in [gosGameOver, gosError] then
    begin
      ApplyTournamentGameResultToRow(FGrid, RunningGame.Row, Game,FProfile.FileFormat);
      if GameRecord(RunningGame.Row).ManualResult <> '' then
      begin
        FGrid.Cells[TournamentColResult, RunningGame.Row] := GameRecord(RunningGame.Row).EffectiveResult;
        FGrid.Cells[TournamentColReason, RunningGame.Row] := TournamentRefereeReason(
            FGrid.Cells[TournamentColReason,RunningGame.Row],GameRecord(RunningGame.Row).EffectiveResult,FProfile.FileFormat);
      end;
      if GameRecord(RunningGame.Row).CaptureError <> '' then
        FGrid.Cells[TournamentColReason, RunningGame.Row] := 'Capture failed: ' + GameRecord(RunningGame.Row).CaptureError;
    end
    else if (RunningGame.Row > 0) and (RunningGame.Row < FGrid.RowCount) then
    begin
      FGrid.Cells[TournamentColResult, RunningGame.Row] := '*';
      if FCloseStopped then FGrid.Cells[TournamentColReason, RunningGame.Row]:=ClosedText
      else if RunningGame.RefereeStop then
        FGrid.Cells[TournamentColReason,RunningGame.Row]:=RefereeStopText
      else if TournamentRowState(FGrid.Cells[TournamentColReason,RunningGame.Row])=rsStopping then
        FGrid.Cells[TournamentColReason, RunningGame.Row] := 'Stopped'
      else
        FGrid.Cells[TournamentColReason, RunningGame.Row] := 'Unknown result';
    end;
    LogResult(RunningGame.Row,FCloseStopped and not (Game.State in [gosGameOver,gosError]));
    ObserveLaunch(RunningGame,Game);
    RunningGame.Active := False;
    FNextLaunchTick := TournamentQueueTick + TournamentLaunchStaggerMs;
    FStaggerPublished := False;
    FGrid.Invalidate;
    SaveResults := True;
  end;

  FinishRefereeStop;
  // Hand off this poll's completed games without waiting for disk sync.
  if SaveResults then AutoSaveTournament(False,True,True);
  UpdateCrossTable;
  if FRunning then
    StartPendingGames
  else if ActiveRunningGameCount = 0 then
    FTimer.Enabled := False;
  ReleaseIdleInstances;
  UpdateButtons;
end;

procedure TTournamentDialog.UpdateButtons;
var
  I, FailedCaptures: Integer;
  Button: TComponent;
const
  PairingActions: array[0..4] of string = ('CreatePairing', 'ClearPairing',
    'LoadTournament', 'SaveTournament', 'ApplyTournamentChanges');
begin
  if FClosing then
    Exit;
  UpdateBallotControls;
  for I := Low(PairingActions) to High(PairingActions) do
  begin
    Button := FindComponent(PairingActions[I]);
    if Button is TButton then
      TButton(Button).Enabled := (not IsRunning) and
        ((not FReadOnly) or (PairingActions[I]='LoadTournament')) and
        ((PairingActions[I]='LoadTournament') or (PairingActions[I]='SaveTournament') or (FStorageError=''));
  end;
  FTournamentNameEdit.ReadOnly:=FReadOnly;FStartingFENEdit.ReadOnly:=FReadOnly;
  FMovesEdit.ReadOnly:=FReadOnly;FMinutesEdit.ReadOnly:=FReadOnly;
  FIncrementEdit.ReadOnly:=FReadOnly;FConcurrentGamesEdit.ReadOnly:=FReadOnly;
  FAdaptive.Enabled:=not FReadOnly;
  UpdateEffectiveLimit;
  FEngineCheckList.Enabled:=not FReadOnly;
  UpdateDepthControls;
  FAdjudicationTime.Enabled:=FTimeForfeitCombo.Enabled and (FTimeForfeitCombo.ItemIndex>0);
  FAdjudicationThreshold.Enabled:=FAdjudicationTime.Enabled;
  if FGameCombo<>nil then FGameCombo.Enabled:=not FReadOnly;
  FGrid.PopupMenu.AutoPopup:=not FReadOnly;
  Caption := 'Tournament';
  if FReadOnly then Caption:=Caption+' (read-only)';
  if RegisteredGameCount>1 then Caption:=Caption+' - '+FVariant.Name;
  FailedCaptures := 0;
  for I := 0 to FGameRecords.Count - 1 do
    if TTournamentGameRecord(FGameRecords[I]).CaptureError <> '' then Inc(FailedCaptures);
  if FailedCaptures > 0 then Caption := Caption + ' - ' + IntToStr(FailedCaptures) + ' game capture(s) failed; see rows';
  if FStorageNotice <> '' then Caption := Caption + ' - ' + FStorageNotice;
  if FStorageError <> '' then
    Caption := Caption + ' - save failed: ' + FStorageError;
  if FRunning then
    Caption := Caption + ' - running'
  else if PendingInvalidatingChange then
    Caption := Caption + ' - settings changed';
  if FStartStopButton <> nil then
  begin
    FStartStopButton.Enabled := (not FReadOnly) and (not FRunning) and (not FRefereeStopPending) and
      (not PendingInvalidatingChange) and (not TournamentPairingGridIsEmpty(FGrid));
    FStopButton.Enabled := (FRunning or (ActiveRunningGameCount>0)) and
      (not FRefereeStopPending);
  end;
end;

function TTournamentDialog.UsesEngineInstallation(Engine:TExternalEngineDefinition):Boolean;
var I:Integer;
 procedure Reserve(Definition:TExternalEngineDefinition);
 begin
   if Definition<>nil then FReservedInstallations.Add(InstallationPathKey(Definition.ExePath));
 end;
begin
 if (Engine=nil) or not IsRunning then Exit(False);
 // Pairings and the adjudicator are fixed during Play. Avoid traversing the
 // whole schedule for every row on each refresh of the Engines window.
 if FReservedInstallations=nil then begin
   FReservedInstallations:=TStringList.Create;
   FReservedInstallations.CaseSensitive:=True;
   FReservedInstallations.Sorted:=True;
   FReservedInstallations.Duplicates:=dupIgnore;
   Reserve(ForfeitEngine);
   for I:=1 to FGrid.RowCount-1 do if TournamentGridHasPairingAtRow(FGrid,I) then begin
     Reserve(EngineForRow(I,True));
     Reserve(EngineForRow(I,False));
   end;
 end;
 Result:=FReservedInstallations.IndexOf(InstallationPathKey(Engine.ExePath))>=0;
end;

procedure TTournamentDialog.UpdateCrossTable;
var
  BlackEngines: TStringList;
  Col: Integer;
  Engines: TStringList;
  I: Integer;
  J: Integer;
  Results: TStringList;
  Table: TTournamentCrossTable;
  WhiteEngines: TStringList;
  Widths:array of record Key:string;Width:Integer;end;
  procedure Remember(const Key:string;Index:Integer);
  var N:Integer;
  begin
    N:=Length(Widths);SetLength(Widths,N+1);
    Widths[N].Key:=Key;Widths[N].Width:=FCrossTableGrid.ColWidths[Index];
  end;
  function SavedWidth(const Key:string;Default:Integer):Integer;
  var Index:Integer;
  begin
    for Index:=0 to High(Widths) do if Widths[Index].Key=Key then Exit(Widths[Index].Width);
    Result:=Default;
  end;
begin
  if FClosing then
    Exit;
  if FCrossTableGrid = nil then
    Exit;

  Widths:=nil;
  if FCrossTableWidthsInitialized then begin
    Remember('engine',0);
    for I:=1 to FCrossTableGrid.ColCount-4 do Remember('opponent:'+FCrossTableGrid.Cells[0,I],I);
    Remember('points',FCrossTableGrid.ColCount-3);
    Remember('wins',FCrossTableGrid.ColCount-2);
    Remember('sb',FCrossTableGrid.ColCount-1);
  end;
  Engines := TStringList.Create;
  WhiteEngines := TStringList.Create;
  BlackEngines := TStringList.Create;
  Results := TStringList.Create;
  try
    CollectSelectedEngines(Engines);
    CollectPairingRows(WhiteEngines, BlackEngines, Results);
    BuildTournamentCrossTable(Engines, WhiteEngines, BlackEngines, Results, Table,FProfile.FileFormat);

    FCrossTableGrid.ColCount := Max(4, Length(Table.EngineNames) + 4);
    FCrossTableGrid.RowCount := Max(2, Length(Table.EngineNames) + 1);
    for I := 0 to FCrossTableGrid.ColCount - 1 do
      for J := 0 to FCrossTableGrid.RowCount - 1 do
        FCrossTableGrid.Cells[I, J] := '';

    FCrossTableGrid.Cells[0, 0] := 'Engine';
    for I := 0 to High(Table.Order) do
    begin
      FCrossTableGrid.Cells[I + 1, 0] :=
        CompactTournamentEngineHeader(Table.EngineNames[Table.Order[I]]);
      FCrossTableGrid.Cells[0, I + 1] := Table.EngineNames[Table.Order[I]];
    end;

    Col := Length(Table.EngineNames) + 1;
    FCrossTableGrid.Cells[Col, 0] := 'Points';
    FCrossTableGrid.Cells[Col + 1, 0] := '#Wins';
    FCrossTableGrid.Cells[Col + 2, 0] := 'SB';

    if Length(Table.EngineNames) = 0 then
    begin
      FCrossTableGrid.Cells[0, 1] := '';
      FCrossTableGrid.Cells[1, 1] := '0';
    end
    else
      for I := 0 to High(Table.Order) do
      begin
        for J := 0 to High(Table.Order) do
          FCrossTableGrid.Cells[J + 1, I + 1] :=
            Table.Matrix[Table.Order[I], Table.Order[J]];
        FCrossTableGrid.Cells[Col, I + 1] :=
          FormatTournamentSB(Table.Points[Table.Order[I]],FProfile.FileFormat);
        FCrossTableGrid.Cells[Col + 1, I + 1] :=
          IntToStr(Table.Wins[Table.Order[I]]);
        FCrossTableGrid.Cells[Col + 2, I + 1] :=
          FormatTournamentSB(Table.SB[Table.Order[I]],FProfile.FileFormat);
      end;

    FCrossTableGrid.ColWidths[0]:=SavedWidth('engine',260);
    for I:=0 to High(Table.Order) do
      FCrossTableGrid.ColWidths[I+1]:=SavedWidth('opponent:'+Table.EngineNames[Table.Order[I]],72);
    FCrossTableGrid.ColWidths[Col]:=SavedWidth('points',72);
    FCrossTableGrid.ColWidths[Col+1]:=SavedWidth('wins',72);
    FCrossTableGrid.ColWidths[Col+2]:=SavedWidth('sb',72);
    FCrossTableWidthsInitialized:=True;
  finally
    Results.Free;
    BlackEngines.Free;
    WhiteEngines.Free;
    Engines.Free;
  end;
  RefreshSprt;
end;

end.
