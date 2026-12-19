[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.IRandomAccessStreamWithContentType, Windows.Storage.Streams, ContentType = WindowsRuntime]

Add-Type @"
using System.Runtime.InteropServices;
public static class IslandFs {
  [DllImport("shell32.dll")] static extern int SHQueryUserNotificationState(out int s);
  public static int State() { int s; SHQueryUserNotificationState(out s); return s; }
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
  try {
    if ($null -eq $p.Thumbnail) { return $null }
    $stream = Await ($p.Thumbnail.OpenReadAsync()) $streamType
    $size = [int]$stream.Size
    if ($size -le 0 -or $size -gt 4000000) { return $null }
    $net = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($stream)
    $ms = New-Object System.IO.MemoryStream
    $net.CopyTo($ms)
    $res = @{ data = [Convert]::ToBase64String($ms.ToArray()); type = $stream.ContentType }
    $stream.Dispose()
    return $res
  } catch { return $null }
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
      $fs = ($fsState -eq 2 -or $fsState -eq 3 -or $fsState -eq 4)
      $s = $mgr.GetCurrentSession()
      if ($s) {
        $p = Await ($s.TryGetMediaPropertiesAsync()) $propType
        $status = $s.GetPlaybackInfo().PlaybackStatus.ToString()
        $tl = $s.GetTimelineProperties()
        $pos = $tl.Position.TotalMilliseconds
        $dur = ($tl.EndTime - $tl.StartTime).TotalMilliseconds
        if ($status -eq 'Playing' -and $dur -gt 0) {
          $adj = $pos + ([DateTimeOffset]::Now - $tl.LastUpdatedTime).TotalMilliseconds
          if ($adj -ge $pos -and $adj -le ($dur + 2000)) { $pos = $adj }
        }
        if ($dur -gt 0 -and $pos -gt $dur) { $pos = $dur }
        if ($pos -lt 0) { $pos = 0 }
        $o = @{ title = $p.Title; artist = $p.Artist; status = $status; pos = [int64]$pos; dur = [int64]$dur; fs = $fs }

        # Albüm kapağı: sadece şarkı değişince (kapak geç gelirse birkaç kez dener)
        $key = $p.Title + '|' + $p.Artist
        if ($key -ne $lastKey) { $lastKey = $key; $thumbTries = 0; $thumbDone = $false }
        if (-not $thumbDone -and $thumbTries -lt 6) {
          $thumbTries++
          $th = Get-Thumb $p
          if ($th) { $o.thumb = $th.data; $o.thumbType = $th.type; $thumbDone = $true }
        }
      } else {
        $o = @{ title = ''; artist = ''; status = 'None'; pos = 0; dur = 0; fs = $fs }
        $lastKey = ''
      }
      [Console]::Out.WriteLine(($o | ConvertTo-Json -Compress))
      [Console]::Out.Flush()
    } catch {}
  }
  $tick++
  Start-Sleep -Milliseconds 100
}
