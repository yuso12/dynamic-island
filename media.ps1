[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.IRandomAccessStreamWithContentType, Windows.Storage.Streams, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.DataReader, Windows.Storage.Streams, ContentType = WindowsRuntime]

Add-Type @"
using System.Runtime.InteropServices;
public static class IslandFs {
  [DllImport("shell32.dll")] static extern int SHQueryUserNotificationState(out int s);
  public static int State() { int s; SHQueryUserNotificationState(out s); return s; }
  [DllImport("user32.dll")] static extern System.IntPtr GetForegroundWindow();
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(System.IntPtr h, System.Text.StringBuilder sb, int n);
  public static string FgClass() {
    var sb = new System.Text.StringBuilder(256);
    GetClassName(GetForegroundWindow(), sb, 256);
    return sb.ToString();
  }
}
"@

$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
  $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
})[0]
function Await($op, $type) {
  $t = $asTask.MakeGenericMethod($type).Invoke($null, @($op))
  $t.Wait(-1) | Out-Null
  $t.Result
}
$mgrType = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]
$propType = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties]
$streamType = [Windows.Storage.Streams.IRandomAccessStreamWithContentType]
$mgr = Await ($mgrType::RequestAsync()) $mgrType

function Get-Thumb($p) {
  $r = @{ data = $null; type = ''; info = '' }
  try {
    if ($null -eq $p.Thumbnail) { $r.info = 'thumbnail yok (uygulama kapak vermiyor)'; return $r }
    $stream = Await ($p.Thumbnail.OpenReadAsync()) $streamType
    $size = [int]$stream.Size
    if ($size -le 0) { $r.info = 'thumbnail bos'; return $r }
    if ($size -gt 6000000) { $r.info = 'thumbnail cok buyuk'; return $r }
    $bytes = $null
    try {
      $net = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($stream)
      $ms = New-Object System.IO.MemoryStream
      $net.CopyTo($ms)
      $bytes = $ms.ToArray()
    } catch { $r.info = 'yontem1 hata: ' + $_.Exception.Message }
    if ($null -eq $bytes -or $bytes.Length -eq 0) {
      try {
        $stream.Seek(0)
        $dr = [Windows.Storage.Streams.DataReader]::new($stream)
        $null = Await ($dr.LoadAsync([uint32]$size)) ([uint32])
        $bytes = New-Object byte[] $size
        $dr.ReadBytes($bytes)
      } catch { $r.info = $r.info + ' yontem2 hata: ' + $_.Exception.Message }
    }
    $r.type = $stream.ContentType
    $stream.Dispose()
    if ($bytes -and $bytes.Length -gt 0) { $r.data = [Convert]::ToBase64String($bytes); $r.info = 'ok ' + $bytes.Length + ' bayt ' + $r.type }
    return $r
  } catch { $r.info = 'genel hata: ' + $_.Exception.Message; return $r }
}

$reader = New-Object System.IO.StreamReader([Console]::OpenStandardInput())
$readTask = $reader.ReadLineAsync()
$tick = 0
$lastKey = ''
$thumbTries = 0
$thumbDone = $false

while ($true) {
  # Komutlar: prev / next / toggle / seek <ms>
  if ($readTask.IsCompleted) {
    $cmd = $readTask.Result
    if ($null -eq $cmd) { break }
    try {
      $s = $mgr.GetCurrentSession()
      if ($s) {
        $parts = $cmd.Trim().Split(' ')
        switch ($parts[0]) {
          'next'   { $null = Await ($s.TrySkipNextAsync()) ([bool]) }
          'prev'   { $null = Await ($s.TrySkipPreviousAsync()) ([bool]) }
          'toggle' { $null = Await ($s.TryTogglePlayPauseAsync()) ([bool]) }
          'seek'   { $ticks = [int64]([double]$parts[1] * 10000); $null = Await ($s.TryChangePlaybackPositionAsync($ticks)) ([bool]) }
        }
      }
    } catch {}
    $readTask = $reader.ReadLineAsync()
    $tick = 0
  }

  # Medya bilgisi (yarim saniyede bir)
  if ($tick % 5 -eq 0) {
    try {
      $fsState = [IslandFs]::State()
      $cls = [IslandFs]::FgClass()
      $isShell = @('Progman', 'WorkerW', 'Shell_TrayWnd', 'Shell_SecondaryTrayWnd') -contains $cls
      $fs = (($fsState -eq 2 -or $fsState -eq 3 -or $fsState -eq 4) -and -not $isShell)
      $s = $mgr.GetCurrentSession()
      if ($s) {
        $p = Await ($s.TryGetMediaPropertiesAsync()) $propType
        $pb = $s.GetPlaybackInfo()
        $status = $pb.PlaybackStatus.ToString()
        $canSeek = $false
        try { $canSeek = [bool]$pb.Controls.IsPlaybackPositionEnabled } catch {}
        $tl = $s.GetTimelineProperties()
        $pos = $tl.Position.TotalMilliseconds
        $dur = ($tl.EndTime - $tl.StartTime).TotalMilliseconds
        if ($status -eq 'Playing' -and $dur -gt 0) {
          $adj = $pos + ([DateTimeOffset]::Now - $tl.LastUpdatedTime).TotalMilliseconds
          if ($adj -ge $pos -and $adj -le ($dur + 2000)) { $pos = $adj }
        }
        if ($dur -gt 0 -and $pos -gt $dur) { $pos = $dur }
        if ($pos -lt 0) { $pos = 0 }
        $o = @{ title = $p.Title; artist = $p.Artist; status = $status; pos = [int64]$pos; dur = [int64]$dur; fs = $fs; seek = $canSeek }

        # Albüm kapağı: sadece şarkı değişince (kapak geç gelirse birkaç kez dener)
        $key = $p.Title + '|' + $p.Artist
        if ($key -ne $lastKey) { $lastKey = $key; $thumbTries = 0; $thumbDone = $false }
        if (-not $thumbDone -and $thumbTries -lt 10) {
          $thumbTries++
          $th = Get-Thumb $p
          $o.thumbInfo = $th.info
          if ($th.data) { $o.thumb = $th.data; $o.thumbType = $th.type; $thumbDone = $true }
        }
      } else {
        $o = @{ title = ''; artist = ''; status = 'None'; pos = 0; dur = 0; fs = $fs }
        $lastKey = ''
      }
      $o.fsInfo = "durum=$fsState pencere=$cls"
      [Console]::Out.WriteLine(($o | ConvertTo-Json -Compress))
      [Console]::Out.Flush()
    } catch {}
  }
  $tick++
  Start-Sleep -Milliseconds 100
}
