param(
  [Parameter(Mandatory=$true)][string]$Expression,
  [string]$Port = "9222",
  # 多窗口（窗口栈）场景下按 URL 子串选择目标；未命中则回退到第一个 page
  [string]$UrlMatch = ""
)

# 通过 adb forward 的 CDP 通道，在真机 WebView 中执行 JS 并回传结果
$targets = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/json" -TimeoutSec 10
$pages = @($targets | Where-Object { $_.type -eq 'page' })
$page = if ($UrlMatch) { $pages | Where-Object { $_.url -like "*$UrlMatch*" } | Select-Object -First 1 } else { $null }
if (-not $page) { $page = $pages | Select-Object -First 1 }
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
# 目标窗口已被 popWindow 关闭时远端会直接断开，关闭握手失败可忽略
try { $sock.CloseAsync([System.Net.WebSockets.WebSocketCloseStatus]::NormalClosure, "bye", [Threading.CancellationToken]::None).Wait() } catch { }

$text = [Text.Encoding]::UTF8.GetString($ms.ToArray())
$obj = $text | ConvertFrom-Json
if ($obj.result.exceptionDetails) { Write-Output ("EXCEPTION: " + $obj.result.exceptionDetails.text + " " + ($obj.result.exceptionDetails.exception | ConvertTo-Json -Compress -Depth 5)) }
else { Write-Output ($obj.result.result.value | ConvertTo-Json -Compress -Depth 8) }
