# Captures the screen once and sends one or more H.264 streams to the relay VM.
# Run in the logged-in desktop session. Close the window to stop.
param([switch]$DryRun)
. (Join-Path $PSScriptRoot 'settings.ps1')
if (-not $Streams) { Write-Host 'No streams. Copy settings.example.ps1 to settings.ps1 and edit it.'; exit 1 }

$n = $Streams.Count
$graph = "[0:v]split=$n" + ((0..($n-1) | ForEach-Object { "[s$_]" }) -join '')
for ($i = 0; $i -lt $n; $i++) {
  $crop = if ($Streams[$i].Crop) { "crop=$($Streams[$i].Crop)," } else { '' }
  $graph += ";[s$i]${crop}scale=1024:600:force_original_aspect_ratio=decrease:flags=bilinear,pad=1024:600:(ow-iw)/2:(oh-ih)/2,format=yuv420p[v$i]"
}

$a = @('-hide_banner','-loglevel','warning','-stats',
  '-f','gdigrab','-framerate',"$Fps",'-draw_mouse','0','-offset_x','0','-offset_y','0',
  '-video_size',"$($Screen.Width)x$($Screen.Height)",'-i','desktop','-filter_complex',$graph)
for ($i = 0; $i -lt $n; $i++) {
  $s = $Streams[$i]
  $a += @('-map',"[v$i]",'-c:v','libx264','-preset','ultrafast','-tune','zerolatency',
    '-profile:v','baseline','-level','3.1','-b:v',$Bitrate,'-maxrate',$Bitrate,'-bufsize',$Bitrate,'-g','20',
    '-f','tee',"[f=mpegts]udp://$($s.Ip):$($s.RtspPort)?pkt_size=1316|[f=mpegts]udp://$($s.Ip):$($s.HlsPort)?pkt_size=1316")
}

if ($DryRun) { $a; return }

$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'Global\ivms-restream', [ref]$created)
if (-not $created) { Write-Host 'Already running.'; exit }
while ($true) {
  & $Ffmpeg @a
  Write-Host 'ffmpeg stopped, restarting in 5 seconds...'
  Start-Sleep 5
}
