unit uTournamentDatabase;
{$mode objfpc}{$H+}
interface
uses SysUtils, FPJSON;

const TournamentExtension = '.zgt';
function TournamentTimestamp:string;
function TournamentDatabaseAvailable(out Problem:string):Boolean;
function IsTournamentDatabase(const Path:string):Boolean;
function LoadTournamentDatabase(const Path:string):TJSONObject;
// Header and ballot are independent of game rows. A nil header appends events only.
procedure CommitTournament(const Path,Identity:string; Header,Ballot:TJSONObject;
  Games,Events:TJSONArray; FirstEvent:Integer; ReplaceAll:Boolean);

implementation
uses SQLite3Dyn, JSONParser, DateUtils, {$IFDEF UNIX}Unix, BaseUnix{$ELSE}Windows{$ENDIF};

function TournamentTimestamp:string;
var Seconds:Int64;Micros:LongWord;
  {$IFDEF UNIX}TV:TTimeVal;{$ELSE}FT:TFileTime;Ticks:QWord;{$ENDIF}
begin
  {$IFDEF UNIX}
  if fpGetTimeOfDay(@TV,nil)<>0 then RaiseLastOSError;
  Seconds:=TV.tv_sec;Micros:=TV.tv_usec;
  {$ELSE}
  GetSystemTimeAsFileTime(FT);
  Ticks:=(QWord(FT.dwHighDateTime) shl 32) or FT.dwLowDateTime;
  Seconds:=Int64(Ticks div 10000000)-11644473600;
  Micros:=(Ticks div 10) mod 1000000;
  {$ENDIF}
  Result:=FormatDateTime('yyyy-mm-dd_hh-nn-ss',UnixToDateTime(Seconds,False))+
    '.'+Format('%.6d',[Micros]);
end;

const ApplicationId = 1514624050; // ZGUI tournament file signature
      SchemaVersion = 1;
var Loaded:Boolean;

function TournamentDatabaseAvailable(out Problem:string):Boolean;
begin
  Problem:='';
  if not Loaded then
    try
      InitializeSQLite;
      // Each tournament writer uses its own connection. Both multithread
      // and serialized builds support this, single-thread builds do not.
      if not Assigned(sqlite3_threadsafe) or (sqlite3_threadsafe()=0) then begin
        ReleaseSQLite;
        Problem:='Tournament storage requires a thread-safe SQLite library. Install '+
          {$IFDEF MSWINDOWS}'a thread-safe 64-bit sqlite3.dll beside zgui.exe'{$ELSE}'a thread-safe libsqlite3.so'{$ENDIF}+
          ' built with SQLITE_THREADSAFE=1 or 2.';
        Exit(False);
      end;
      Loaded:=True;
    except on E:Exception do
      Problem:='Tournament storage requires SQLite. Install '+
        {$IFDEF MSWINDOWS}'64-bit sqlite3.dll beside zgui.exe'{$ELSE}'libsqlite3.so'{$ENDIF}+
        '. '+E.Message;
    end;
  Result:=Loaded;
end;

function IsTournamentDatabase(const Path:string):Boolean;
begin
  Result:=SameText(ExtractFileExt(Path),TournamentExtension);
end;

type
  TStore=class
    DB:psqlite3;
    procedure Check(Code:Integer);
    function Prepare(const SQL:string;const Args:array of string):psqlite3_stmt;
    function Exec(const SQL:string;const Args:array of string):string;
    constructor Create(const Path:string;Writing,AllowNew:Boolean);
    destructor Destroy;override;
  end;

procedure TStore.Check(Code:Integer);
begin
  if Code=SQLITE_OK then Exit;
  if DB=nil then raise EInOutError.Create('Cannot open tournament database');
  raise EInOutError.Create('Tournament database: '+string(sqlite3_errmsg(DB)));
end;

function TStore.Prepare(const SQL:string;const Args:array of string):psqlite3_stmt;
var I:Integer;
begin
  Result:=nil;
  Check(sqlite3_prepare_v2(DB,PChar(SQL),-1,@Result,nil));
  try
    for I:=0 to High(Args) do
      Check(sqlite3_bind_text(Result,I+1,PChar(Args[I]),Length(Args[I]),
        sqlite3_destructor_type(SQLITE_TRANSIENT)));
  except sqlite3_finalize(Result);raise;end;
end;

function TStore.Exec(const SQL:string;const Args:array of string):string;
var S:psqlite3_stmt;Code:Integer;
begin
  Result:='';
  S:=Prepare(SQL,Args);
  try
    Code:=sqlite3_step(S);
    if Code=SQLITE_ROW then Result:=string(sqlite3_column_text(S,0))
    else if Code<>SQLITE_DONE then Check(Code);
  finally sqlite3_finalize(S);end;
end;

constructor TStore.Create(const Path:string;Writing,AllowNew:Boolean);
var Flags:Integer;Problem:string;Fresh:Boolean;
begin
  inherited Create;
  if not TournamentDatabaseAvailable(Problem) then raise EInOutError.Create(Problem);
  // Let SQLite recover a hot rollback journal before the first read.
  // READWRITE without CREATE also allows SQLite's read-only fallback.
  Flags:=SQLITE_OPEN_READWRITE;
  if AllowNew then Flags:=Flags or SQLITE_OPEN_CREATE;
  Check(sqlite3_open_v2(PChar(Path),@DB,Flags,nil));
  Check(sqlite3_busy_timeout(DB,1500));
  Exec('PRAGMA trusted_schema=OFF',[]);
  Fresh:=AllowNew and (Exec('PRAGMA application_id',[])='0') and
    (Exec('PRAGMA user_version',[])='0') and (Exec('SELECT count(*) FROM sqlite_master',[])='0');
  if not Fresh then begin
    if Exec('PRAGMA application_id',[])<>IntToStr(ApplicationId) then
      raise EConvertError.Create('Not a ZGUI tournament database');
    if Exec('PRAGMA user_version',[])<>IntToStr(SchemaVersion) then
      raise EConvertError.Create('Unsupported tournament database version');
  end;
  if Writing then begin
    if Exec('PRAGMA journal_mode=DELETE',[])<>'delete' then
      raise EInOutError.Create('Cannot enable tournament rollback journal');
    Exec('PRAGMA synchronous=FULL',[]);
    Exec('BEGIN IMMEDIATE',[]);
  end else begin Exec('PRAGMA query_only=ON',[]);Exec('BEGIN',[]);end;
  if Fresh then begin
    Exec('PRAGMA application_id='+IntToStr(ApplicationId),[]);
    Exec('PRAGMA user_version='+IntToStr(SchemaVersion),[]);
    Exec('CREATE TABLE tournament(id INTEGER PRIMARY KEY CHECK(id=1), uuid TEXT NOT NULL, settings TEXT NOT NULL)',[]);
    Exec('CREATE TABLE ballot(id INTEGER PRIMARY KEY CHECK(id=1), data TEXT NOT NULL)',[]);
    Exec('CREATE TABLE games(position INTEGER PRIMARY KEY, state TEXT NOT NULL CHECK(state IN '+
      '(''pending'',''running'',''finished'',''interrupted'',''referee'',''bye'')), data TEXT NOT NULL)',[]);
    Exec('CREATE TABLE events(seq INTEGER PRIMARY KEY, data TEXT NOT NULL)',[]);
  end;
end;

destructor TStore.Destroy;
begin
  // Closing an uncommitted connection rolls back all rows together.
  if DB<>nil then sqlite3_close(DB);
  inherited Destroy;
end;

procedure CommitTournament(const Path,Identity:string; Header,Ballot:TJSONObject;
  Games,Events:TJSONArray; FirstEvent:Integer; ReplaceAll:Boolean);
var Store:TStore;I:Integer;Game:TJSONObject;State,Position:string;
begin
  Store:=TStore.Create(Path,True,ReplaceAll);
  try
    if ReplaceAll then begin
      Store.Exec('DELETE FROM games',[]);
      Store.Exec('DELETE FROM events',[]);
      Store.Exec('DELETE FROM ballot',[]);
      if Ballot<>nil then Store.Exec('INSERT INTO ballot VALUES(1,?)',[Ballot.AsJSON]);
    end else begin
      if Store.Exec('SELECT uuid FROM tournament WHERE id=1',[])<>Identity then
        raise EInOutError.Create('Tournament identity changed while saving');
      if Store.Exec('SELECT coalesce(max(seq),0) FROM events',[])<>IntToStr(FirstEvent) then
        raise EInOutError.Create('Tournament log changed while saving');
    end;
    if Header<>nil then
      Store.Exec('INSERT OR REPLACE INTO tournament VALUES(1,?,?)',[Identity,Header.AsJSON]);
    if Games<>nil then for I:=0 to Games.Count-1 do begin
      Game:=Games.Objects[I];
      Position:=IntToStr(Game.Integers['_position']);
      State:=Game.Strings['_state'];
      Game.Delete('_position');Game.Delete('_state');
      Store.Exec('INSERT OR REPLACE INTO games VALUES(?,?,?)',[Position,State,Game.AsJSON]);
    end;
    for I:=0 to Events.Count-1 do
      Store.Exec('INSERT INTO events VALUES(?,?)',[IntToStr(FirstEvent+I+1),Events[I].AsJSON]);
    Store.Exec('COMMIT',[]);
  finally Store.Free;end;
end;

function LoadTournamentDatabase(const Path:string):TJSONObject;
var Store:TStore;Text:string;
  procedure ReadRows(const Key,SQL:string);
  var S:psqlite3_stmt;Code:Integer;Rows:TJSONArray;Item:TJSONData;
  begin
    Rows:=TJSONArray.Create;Result.Add(Key,Rows);
    S:=Store.Prepare(SQL,[]);
    try
      repeat
        Code:=sqlite3_step(S);
        if Code=SQLITE_DONE then Break;
        if Code<>SQLITE_ROW then Store.Check(Code);
        Item:=GetJSON(string(sqlite3_column_text(S,0)));
        Rows.Add(Item);
        if Item.JSONType<>jtObject then raise EConvertError.Create('Invalid tournament row');
        if Key='games' then
          TJSONObject(Item).Strings['_state']:=string(sqlite3_column_text(S,1));
      until False;
    finally sqlite3_finalize(S);end;
  end;
var Value:TJSONData;
begin
  Store:=TStore.Create(Path,False,False);
  try
    Value:=GetJSON(Store.Exec('SELECT settings FROM tournament WHERE id=1',[]));
    try
      if Value.JSONType<>jtObject then raise EConvertError.Create('Invalid tournament settings');
      Result:=TJSONObject(Value);
      if Result.Get('tournament_id','')<>Store.Exec('SELECT uuid FROM tournament WHERE id=1',[]) then
        raise EConvertError.Create('Inconsistent tournament identity');
      Text:=Store.Exec('SELECT data FROM ballot WHERE id=1',[]);
      if Text<>'' then Result.Add('opening_ballot',GetJSON(Text));
      ReadRows('games','SELECT data,state FROM games ORDER BY position');
      ReadRows('event_log','SELECT data FROM events ORDER BY seq');
    except Value.Free;raise;end;
  finally Store.Free;end;
end;

finalization
  if Loaded then ReleaseSQLite;
end.
