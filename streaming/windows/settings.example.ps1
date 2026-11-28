# Copy to settings.ps1 and edit. All addresses below are placeholders.
$Ffmpeg = 'C:\ffmpeg\bin\ffmpeg.exe'     # download ffmpeg separately
$Screen = @{ Width = 1366; Height = 768 }
$Fps    = 10
$Bitrate = '1500k'

# One entry per stream. Crop = 'width:height:x:y' in screen pixels, or '' for the whole screen.
# Ip = an address of the Linux VM. The two ports must match that stream's settings on the VM.
$Streams = @(
  @{ Ip = '192.0.2.150'; RtspPort = 5004; HlsPort = 5006; Crop = '' }                  # whole screen
  @{ Ip = '192.0.2.151'; RtspPort = 5014; HlsPort = 5016; Crop = '450:252:458:514' }   # bottom-middle tile
  @{ Ip = '192.0.2.152'; RtspPort = 5024; HlsPort = 5026; Crop = '450:250:914:260' }   # middle-right tile
  @{ Ip = '192.0.2.153'; RtspPort = 5034; HlsPort = 5036; Crop = '906:506:2:2' }       # large tile
)
