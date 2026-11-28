param(
  [Parameter(Mandatory=$true)][string]$Expression,
  [string]$Port = "9222"
)

# 通过 adb forward 的 CDP 通道，在真机 WebView 中执行 JS 并回传结果
$targets = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/json" -TimeoutSec 10
$page = $targets | Where-Object { $_.type -eq 'page' } | Select-Object -First 1
if (-not $page) { Write-Error "no page target"; exit 1 }

$sock = New-Object System.Net.WebSockets.ClientWebSocket
$sock.ConnectAsync([Uri]$page.webSocketDebuggerUrl, [Threading.CancellationToken]::None).Wait()

$payload = @{
  id = 1
  method = "Runtime.evaluate"
  params = @{ expression = $Expression; returnByValue = $true; awaitPromise = $true }
} | ConvertTo-Json -Depth 6 -Compress

$bytes = [Text.Encoding]::UTF8.GetBytes($payload)
$seg = New-Object System.ArraySegment[byte] -ArgumentList @(,$bytes)
$sock.SendAsync($seg, [System.Net.WebSockets.WebSocketMessageType]::Text, $true, [Threading.CancellationToken]::None).Wait()

$buf = New-Object byte[] 262144
$ms = New-Object System.IO.MemoryStream
do {
  $res = $sock.ReceiveAsync((New-Object System.ArraySegment[byte] -ArgumentList @(,$buf)), [Threading.CancellationToken]::None).Result
  $ms.Write($buf, 0, $res.Count)
} while (-not $res.EndOfMessage)
$sock.CloseAsync([System.Net.WebSockets.WebSocketCloseStatus]::NormalClosure, "bye", [Threading.CancellationToken]::None).Wait()

$text = [Text.Encoding]::UTF8.GetString($ms.ToArray())
$obj = $text | ConvertFrom-Json
if ($obj.result.exceptionDetails) { Write-Output ("EXCEPTION: " + $obj.result.exceptionDetails.text + " " + ($obj.result.exceptionDetails.exception | ConvertTo-Json -Compress -Depth 5)) }
else { Write-Output ($obj.result.result.value | ConvertTo-Json -Compress -Depth 8) }
