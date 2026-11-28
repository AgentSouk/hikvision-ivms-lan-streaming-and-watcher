# ivms-view-keeper.ps1  v6 (2026-11-28)  1366x768
# v6: leaves full screen by clicking the grey tile THEN Esc (Esc alone does nothing) and never drags unless the title bar shows;
#     drags with real mouse movement; also reloads EMPTY tiles; treats any iVMS-4200 process as iVMS in front;
#     minimize+restore if the expand click fails; back-off 3, 3, 10, 10, 10 then every 60 min until all tiles are good for 10 min.
# Keeps iVMS-4200 expanded (full screen) and visible. Every 20 s, only when the user has been idle >= 45 s:
#  - iVMS window minimized      -> restore it (no click)
#  - iVMS open but not in front -> bring it to front (no click)
#  - iVMS in front with title bar (windowed) -> click the expand icon (1286,676), verify after 12 s
# Expand clicks need iVMS in front with its title bar visible (reloading also clicks a grey tile in full screen). 3 failed tries = 10 min wait.
# v5: closes the red 'Failed to get stream' alarm popup before clicking (it covers the expand icon); reloads grey/hung tiles
#     (flat grey for 60 s): leaves full screen, drags the tile's camera from the resource tree onto it, then re-expands.
#     TILE MAP below must match the layout/cameras if the user rearranges iVMS.
# Pause: create ivms-keeper.disable next to this script.   Log (state changes only): ivms-view.log in the same folder
param([switch]$Once)
$dir=$PSScriptRoot; $log="$dir\ivms-view.log"; $refPath="$dir\ivms-windowed-ref.png"
$RX=12;$RY=6;$RW=110;$RH=28; $CX=1286;$CY=676; $THRESH=12; $IDLE_MIN=45; $PROC='iVMS-4200.Framework.C'
function Log($m){ try{ Add-Content $log ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss')+' '+$m) }catch{} }
$created=$false; $mutex=New-Object System.Threading.Mutex($true,'Global\ivms-view-keeper',[ref]$created)
if(-not $created -and -not $Once){ exit }
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public class K4 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  public static void Move(int x,int y){ mouse_event(0x8001,(uint)Math.Round(x*65535.0/1365),(uint)Math.Round(y*65535.0/767),0,UIntPtr.Zero); }
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint dx,uint dy,uint d,UIntPtr e);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [StructLayout(LayoutKind.Sequential)] public struct LII { public uint cb; public uint t; }
  [DllImport("user32.dll")] public static extern bool GetLastInputInfo(ref LII p);
  public static void Drag(int x1,int y1,int x2,int y2){ Move(x1,y1); System.Threading.Thread.Sleep(500); mouse_event(2,0,0,0,UIntPtr.Zero); System.Threading.Thread.Sleep(300); for(int i=1;i<=30;i++){ Move(x1+(x2-x1)*i/30,y1+(y2-y1)*i/30); System.Threading.Thread.Sleep(50);} for(int j=0;j<6;j++){ Move(x2+(j%2)*6,y2); System.Threading.Thread.Sleep(150);} mouse_event(4,0,0,0,UIntPtr.Zero); System.Threading.Thread.Sleep(200); Move(x2+10,y2+4); }
  public static double Idle(){ LII i=new LII(); i.cb=(uint)Marshal.SizeOf(i); GetLastInputInfo(ref i); return (Environment.TickCount-(int)i.t)/1000.0; }
  public static uint FgPid(){ uint p; GetWindowThreadProcessId(GetForegroundWindow(), out p); return p; }
}
"@
[void][K4]::SetProcessDPIAware()
$ref=[System.Drawing.Bitmap]::FromFile($refPath)
function Grab{ $b=New-Object System.Drawing.Bitmap $RW,$RH; $g=[System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen($RX,$RY,0,0,$b.Size); $g.Dispose(); $b }
function ImgDist($a,$b){ $s=0;$n=0; for($y=0;$y -lt $a.Height;$y+=2){ for($x=0;$x -lt $a.Width;$x+=2){ $p=$a.GetPixel($x,$y);$q=$b.GetPixel($x,$y); $s+=[Math]::Abs($p.R-$q.R)+[Math]::Abs($p.G-$q.G)+[Math]::Abs($p.B-$q.B);$n+=3 } }; [Math]::Round($s/$n,1) }
function TitleBarShown{ $c=Grab; $d=ImgDist $c $ref; $c.Dispose(); $d -lt $THRESH }
function Click{ [void][K4]::SetCursorPos($CX,$CY); Start-Sleep -Milliseconds 400; [K4]::mouse_event(2,0,0,0,[UIntPtr]::Zero); Start-Sleep -Milliseconds 80; [K4]::mouse_event(4,0,0,0,[UIntPtr]::Zero) }

# ---- v5 additions ----
# tile i: fullscreen rect (x1,y1,x2,y2) for detection; windowed drop point (wx,wy) and resource-tree row y of its camera
$TILES=@(
 @{n='big';        r=@(0,0,910,512);     wx=650;  wy=260; row=425},
 @{n='top-right';  r=@(910,0,1366,256);  wx=1185; wy=165; row=457},
 @{n='mid-right';  r=@(910,256,1366,512);wx=1185; wy=360; row=489},
 @{n='bot-left';   r=@(0,512,455,768);   wx=470;  wy=555; row=297},
 @{n='bot-mid';    r=@(455,512,910,768); wx=827;  wy=555; row=329},
 @{n='bot-right';  r=@(910,512,1366,768);wx=1185; wy=555; row=521})
$BAD_R=75;$BAD_G=77;$BAD_B=82   # colour of an iVMS "Reconnecting / device offline" tile
$EMPTY_R=96;$EMPTY_G=97;$EMPTY_B=102   # colour of an empty tile in full screen
function Near($p,$r,$g,$b){ [Math]::Abs($p.R-$r) -le 5 -and [Math]::Abs($p.G-$g) -le 5 -and [Math]::Abs($p.B-$b) -le 5 }
$badCount=@(0,0,0,0,0,0); $nextReload=Get-Date; $reloadStreak=0
function PopupShown{ $b=New-Object System.Drawing.Bitmap 1,1; $g=[System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen(1100,690,0,0,$b.Size); $g.Dispose(); $c=$b.GetPixel(0,0); $b.Dispose(); ([Math]::Abs($c.R-25) -le 8) -and ([Math]::Abs($c.G-28) -le 8) -and ([Math]::Abs($c.B-31) -le 8) }
function ClosePopup{ if(PopupShown){ Log 'closing alarm popup'; [void][K4]::SetCursorPos(1346,562); Start-Sleep -Milliseconds 400; [K4]::mouse_event(2,0,0,0,[UIntPtr]::Zero); Start-Sleep -Milliseconds 80; [K4]::mouse_event(4,0,0,0,[UIntPtr]::Zero); Start-Sleep 1 } }
function BadTiles{
  $bmp=New-Object System.Drawing.Bitmap 1366,768; $g=[System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen(0,0,0,0,$bmp.Size); $g.Dispose()
  $res=@()
  for($i=0;$i -lt $TILES.Count;$i++){ $r=$TILES[$i].r; $m=0;$n=0
    for($y=$r[1]+20;$y -lt $r[3]-20;$y+=24){ for($x=$r[0]+20;$x -lt $r[2]-20;$x+=24){ $p=$bmp.GetPixel($x,$y); $n++
      if((Near $p $BAD_R $BAD_G $BAD_B) -or (Near $p $EMPTY_R $EMPTY_G $EMPTY_B)){$m++} } }
    if($n -gt 0 -and ($m/$n) -gt 0.5){ $res+=$i } }
  $bmp.Dispose(); ,$res }
function Press($x,$y){ [K4]::Move($x,$y); Start-Sleep -Milliseconds 400; [K4]::mouse_event(2,0,0,0,[UIntPtr]::Zero); Start-Sleep -Milliseconds 80; [K4]::mouse_event(4,0,0,0,[UIntPtr]::Zero) }
function IvmsFront{ $q=Get-Process -Id ([K4]::FgPid()) -ErrorAction SilentlyContinue; $q -and $q.Name -like 'iVMS-4200*' }
function Redraw($h){ [void][K4]::ShowWindow($h,6); Start-Sleep 3; [void][K4]::ShowWindow($h,9); Start-Sleep 5; [void][K4]::SetForegroundWindow($h); Start-Sleep 2 }
function Park{ [K4]::Move(455,767) }   # on a tile border, so no tile toolbar ends up in the streams
function Expand($h){
  for($try=1;$try -le 2;$try++){
    if(-not (TitleBarShown)){ return $true }
    ClosePopup; Press $CX $CY; Start-Sleep 8; Park; Start-Sleep 4
    if(-not (TitleBarShown)){ return $true }
    Log "expand click $try failed, minimize+restore"; Redraw $h
  }
  return $false
}
function ReloadTiles($bad,$h){
  Log ('reloading grey tiles: '+(($bad|%{$TILES[$_].n}) -join ', '))
  $r=$TILES[$bad[0]].r
  Press ($r[0]+200) ($r[3]-48); Start-Sleep 2
  [System.Windows.Forms.SendKeys]::SendWait('{ESC}'); Start-Sleep 4
  if(-not (TitleBarShown)){ Log 'could not leave full screen, nothing dragged'; Park; return }
  ClosePopup
  foreach($i in $bad){ if(-not (IvmsFront)){ Log 'iVMS lost focus, drag stopped'; break }; $t=$TILES[$i]; [K4]::Drag(150,$t.row,$t.wx,$t.wy); Start-Sleep 5 }
  if(Expand $h){ Log 'reload done, expanded' } else { Log 'reload done, could NOT expand' }
  Start-Sleep 20
  $still=BadTiles
  if($still.Count){ Log ('still grey after reload: '+(($still|%{$TILES[$_].n}) -join ', ')) } else { Log 'all tiles have a picture' }
  $script:last=''
}
$last=''; $fails=0; $goodSince=$null
function State($s){ if($s -ne $script:last){ Log "state: $s"; $script:last=$s } }
Log 'keeper v6 started'
do {
  if(-not (Test-Path "$dir\ivms-keeper.disable")){
    $p = Get-Process $PROC -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    if(-not $p){ State 'iVMS not running / no window' }
    else {
      $h=$p.MainWindowHandle; $idle=[K4]::Idle()
      if([K4]::IsIconic($h)){
        State 'iVMS minimized'
        if($idle -ge $IDLE_MIN){ [void][K4]::ShowWindow($h,9); Start-Sleep 2; [void][K4]::SetForegroundWindow($h); Log 'restored minimized iVMS' }
      }
      elseif(-not (IvmsFront)){
        State 'iVMS not in front'
        if($idle -ge $IDLE_MIN){ [void][K4]::SetForegroundWindow($h); Log 'brought iVMS to front' }
      }
      elseif(TitleBarShown){
        State 'iVMS windowed (title bar visible)'
        if($idle -ge $IDLE_MIN){
          Log 'clicking expand icon'
          if(Expand $h){ $fails=0; Log 'expanded - OK'; $script:last='iVMS expanded' }
          else { $fails++; Log "still windowed, try $fails"; if($fails -ge 3){ Log 'giving up for 10 min'; Start-Sleep 600; $fails=0 } }
        }
      }
      else {
        State 'iVMS expanded'; $fails=0
        $bad=BadTiles
        for($i=0;$i -lt $TILES.Count;$i++){ if($bad -contains $i){$badCount[$i]++}else{$badCount[$i]=0} }
        $due=@(0..($TILES.Count-1)|?{ $badCount[$_] -ge 3 })
        if($due.Count -gt 0 -and $idle -ge $IDLE_MIN -and (Get-Date) -ge $nextReload -and ((Get-Date)-$p.StartTime).TotalMinutes -ge 3){
          ReloadTiles $due $h
          $reloadStreak++; $wait=$(if($reloadStreak -ge 6){60}elseif($reloadStreak -ge 3){10}else{3}); $nextReload=(Get-Date).AddMinutes($wait)
          Log "reload number $reloadStreak, next one not before $wait min"
          for($i=0;$i -lt $TILES.Count;$i++){ $badCount[$i]=0 }
        }
        # the count is cleared only after every tile has had a picture for 10 minutes
        if($bad.Count -gt 0){ $goodSince=$null } elseif(-not $goodSince){ $goodSince=Get-Date } elseif(((Get-Date)-$goodSince).TotalMinutes -ge 10){ $reloadStreak=0 }
      }
    }
  }
  if(-not $Once){ Start-Sleep 20 }
} while(-not $Once)
