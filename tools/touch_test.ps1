# Testa o jogo como um celular com tela de toque (Chrome headless + DevTools Protocol).
# Pre-requisitos: build em build/web (tools/export_web.ps1) e servidor rodando
# (tools/serve_local.ps1 em outro terminal). Saida: PNGs em build/touch_test/ e o
# console do navegador (prints do Godot) em build/touch_test/console.txt.
#
# Uso:  powershell -File tools/touch_test.ps1 [-Url http://localhost:8000/] [-Steps steps.json]
# Sem -Steps, roda o roteiro padrao (abre Casa, arrasta, toca na geladeira).
# Coordenadas sao em pixels CSS de um celular 390x844.
# Roteiro: hold usa x/y/ms e name opcional para capturar o anel antes de soltar;
# tap aceita ms opcional (padrao 60) para builds Web mais lentos.

param(
    [string]$Url = "http://localhost:8000/",
    [string]$Steps = ""
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$Out = Join-Path $Root "build\touch_test"
New-Item -ItemType Directory -Force $Out | Out-Null
Get-ChildItem $Out -Filter *.png | Remove-Item

$Chrome = "C:\Program Files\Google\Chrome\Application\chrome.exe"
if (-not (Test-Path $Chrome)) { $Chrome = "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" }
$Profile = Join-Path $env:TEMP ("touch_test_" + [guid]::NewGuid().ToString("N").Substring(0, 6))
$Port = 9333
$Proc = Start-Process $Chrome -WindowStyle Hidden -ArgumentList "--headless=new", "--remote-debugging-port=$Port", "--user-data-dir=$Profile", "--no-first-run", "--window-size=390,844", "about:blank" -PassThru

try {
    $Target = $null
    for ($i = 0; $i -lt 40 -and -not $Target; $i++) {
        Start-Sleep -Milliseconds 250
        try { $Target = (Invoke-RestMethod "http://127.0.0.1:$Port/json/list") | Where-Object { $_.type -eq "page" } | Select-Object -First 1 } catch {}
    }
    if (-not $Target) { throw "Chrome nao respondeu na porta $Port" }

    $Ws = New-Object System.Net.WebSockets.ClientWebSocket
    $Ws.ConnectAsync([Uri]$Target.webSocketDebuggerUrl, [Threading.CancellationToken]::None).Wait()
    $script:Id = 0
    $script:Console = New-Object System.Collections.Generic.List[string]

    function Receive-Cdp {
        $buffer = New-Object byte[] 65536
        $ms = New-Object System.IO.MemoryStream
        do {
            $seg = New-Object ArraySegment[byte] -ArgumentList (, $buffer)
            $r = $Ws.ReceiveAsync($seg, [Threading.CancellationToken]::None).Result
            $ms.Write($buffer, 0, $r.Count)
        } while (-not $r.EndOfMessage)
        $msg = [Text.Encoding]::UTF8.GetString($ms.ToArray()) | ConvertFrom-Json
        if ($msg.method -eq "Runtime.consoleAPICalled") {
            $script:Console.Add((($msg.params.args | ForEach-Object { $_.value }) -join " "))
        }
        return $msg
    }

    function Send-Cdp([string]$Method, $Params = @{}) {
        $script:Id++
        $json = @{ id = $script:Id; method = $Method; params = $Params } | ConvertTo-Json -Depth 10 -Compress
        $bytes = [Text.Encoding]::UTF8.GetBytes($json)
        $Ws.SendAsync((New-Object ArraySegment[byte] -ArgumentList (, $bytes)), "Text", $true, [Threading.CancellationToken]::None).Wait()
        do { $resp = Receive-Cdp } until ($resp.id -eq $script:Id)
        if ($resp.error) { throw "$Method falhou: $($resp.error.message)" }
        return $resp.result
    }

    function Touch([string]$Type, $Points) {
        $tp = @($Points | ForEach-Object { @{ x = $_[0]; y = $_[1]; id = $_[2] } })
        Send-Cdp "Input.dispatchTouchEvent" @{ type = $Type; touchPoints = $tp } | Out-Null
    }

    function Invoke-Step($s) {
        switch ($s.do) {
            "wait" { Start-Sleep -Milliseconds $s.ms }
            "tap" {
                Touch "touchStart" @(, @($s.x, $s.y, 0))
                Start-Sleep -Milliseconds $(if ($s.ms) { $s.ms } else { 60 })
                Touch "touchEnd" @()
            }
            "hold" {
                Touch "touchStart" @(, @($s.x, $s.y, 0))
                Start-Sleep -Milliseconds $s.ms
                if ($s.name) {
                    $png = (Send-Cdp "Page.captureScreenshot" @{ format = "png" }).data
                    [IO.File]::WriteAllBytes((Join-Path $Out "$($s.name).png"), [Convert]::FromBase64String($png))
                }
                Touch "touchEnd" @()
            }
            "drag" {
                $n = 12
                Touch "touchStart" @(, @($s.x1, $s.y1, 0))
                for ($k = 1; $k -le $n; $k++) {
                    $x = $s.x1 + ($s.x2 - $s.x1) * $k / $n; $y = $s.y1 + ($s.y2 - $s.y1) * $k / $n
                    Touch "touchMove" @(, @($x, $y, 0)); Start-Sleep -Milliseconds 16
                }
                Touch "touchEnd" @()
            }
            "ghost_drag" {
                # Simula navegador que avisa o mesmo dedo duas vezes (ids 0 e 7 no mesmo lugar).
                $n = 12
                Touch "touchStart" @(@($s.x1, $s.y1, 0), @($s.x1, $s.y1, 7))
                for ($k = 1; $k -le $n; $k++) {
                    $x = $s.x1 + ($s.x2 - $s.x1) * $k / $n; $y = $s.y1 + ($s.y2 - $s.y1) * $k / $n
                    Touch "touchMove" @(@($x, $y, 0), @($x, $y, 7)); Start-Sleep -Milliseconds 16
                }
                Touch "touchEnd" @()
            }
            "path" {
                # Um dedo por uma lista de pontos ("points": [[x, y], ...]); 6 passos entre cada par. Arrastar da bandeja pelos canteiros.
                $pts = @($s.points)
                Touch "touchStart" @(, @($pts[0][0], $pts[0][1], 0))
                for ($p = 1; $p -lt $pts.Count; $p++) {
                    for ($k = 1; $k -le 6; $k++) {
                        $x = $pts[$p-1][0] + ($pts[$p][0] - $pts[$p-1][0]) * $k / 6; $y = $pts[$p-1][1] + ($pts[$p][1] - $pts[$p-1][1]) * $k / 6
                        Touch "touchMove" @(, @($x, $y, 0)); Start-Sleep -Milliseconds 16
                    }
                }
                Touch "touchEnd" @()
            }
            "pinch" {
                # Dois dedos se afastando (zoom in) ou aproximando (factor < 1) em volta de (x, y).
                $n = 12; $d0 = 40; $d1 = 40 * $s.factor
                Touch "touchStart" @(@(($s.x - $d0), $s.y, 0), @(($s.x + $d0), $s.y, 1))
                for ($k = 1; $k -le $n; $k++) {
                    $d = $d0 + ($d1 - $d0) * $k / $n
                    Touch "touchMove" @(@(($s.x - $d), $s.y, 0), @(($s.x + $d), $s.y, 1)); Start-Sleep -Milliseconds 16
                }
                Touch "touchEnd" @()
            }
            "shot" {
                $png = (Send-Cdp "Page.captureScreenshot" @{ format = "png" }).data
                [IO.File]::WriteAllBytes((Join-Path $Out "$($s.name).png"), [Convert]::FromBase64String($png))
            }
            "cpu" { Send-Cdp "Emulation.setCPUThrottlingRate" @{ rate = $s.rate } | Out-Null }  # rate 4 = processador 4x mais lento
            "perf_start" {
                # Registra o intervalo entre quadros (requestAnimationFrame) até o próximo perf_stop.
                Send-Cdp "Runtime.evaluate" @{ expression = "window.__t=[];window.__p=performance.now();window.__run=true;(function f(n){if(!window.__run)return;window.__t.push(n-window.__p);window.__p=n;requestAnimationFrame(f)})(performance.now());1" } | Out-Null
            }
            "perf_stop" {
                $r = Send-Cdp "Runtime.evaluate" @{ expression = "window.__run=false;(()=>{const a=window.__t.slice(2).sort((x,y)=>x-y);if(!a.length)return null;const s=a.reduce((x,y)=>x+y,0);return {n:a.length,avg:s/a.length,p95:a[Math.floor(a.length*.95)],max:a[a.length-1],over33:a.filter(v=>v>33.4).length}})()"; returnByValue = $true }
                $line = "PERF " + $s.name + ": " + ($r.result.value | ConvertTo-Json -Compress)
                Write-Host $line
                Add-Content (Join-Path $Out "perf.txt") $line -Encoding UTF8
            }
            "save" {
                # Lê só o save do perfil descartável deste teste, após a gravação no IndexedDB.
                Start-Sleep -Milliseconds 1600
                $expression = @'
(async () => {
  for (const info of await indexedDB.databases()) {
    const db = await new Promise((resolve, reject) => {
      const request = indexedDB.open(info.name);
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
    for (const name of db.objectStoreNames) {
      const entries = await new Promise((resolve, reject) => {
        const store = db.transaction(name, 'readonly').objectStore(name);
        const values = store.getAll(), keys = store.getAllKeys();
        let a, b;
        const done = () => { if (a && b) resolve(a.map((value, i) => [b[i], value])); };
        values.onsuccess = () => { a = values.result; done(); };
        keys.onsuccess = () => { b = keys.result; done(); };
        values.onerror = keys.onerror = () => reject('IndexedDB read');
      });
      for (const [key, value] of entries) {
        if (/\/save(?:_dev)?\.json$/.test(String(key)) && value.contents) {
          db.close();
          return JSON.parse(new TextDecoder().decode(value.contents));
        }
      }
    }
    db.close();
  }
  throw new Error('Save do perfil de teste ainda não apareceu no IndexedDB');
})()
'@
                $result = Send-Cdp "Runtime.evaluate" @{ expression = $expression; awaitPromise = $true; returnByValue = $true }
                if ($result.exceptionDetails) { throw "Nao foi possivel capturar o save de teste: $($result.exceptionDetails.text)" }
                $result.result.value | ConvertTo-Json -Depth 100 | Set-Content (Join-Path $Out "$($s.name).json") -Encoding UTF8
            }
            default { throw "Passo de toque desconhecido: '$($s.do)'" }
        }
    }

    Send-Cdp "Runtime.enable" | Out-Null
    Send-Cdp "Page.enable" | Out-Null
    Send-Cdp "Emulation.setDeviceMetricsOverride" @{ width = 390; height = 844; deviceScaleFactor = 2; mobile = $true } | Out-Null
    Send-Cdp "Emulation.setTouchEmulationEnabled" @{ enabled = $true; maxTouchPoints = 5 } | Out-Null
    Send-Cdp "Page.navigate" @{ url = $Url } | Out-Null
    Start-Sleep -Seconds 12

    if ($Steps) {
        $plan = Get-Content $Steps -Raw -Encoding UTF8 | ConvertFrom-Json
    } else {
        $plan = @(
            @{ do = "shot"; name = "01_pet" },
            @{ do = "tap"; x = 292; y = 809 }, @{ do = "wait"; ms = 800 },
            @{ do = "shot"; name = "02_casa" },
            @{ do = "drag"; x1 = 250; y1 = 450; x2 = 120; y2 = 450 }, @{ do = "wait"; ms = 500 },
            @{ do = "shot"; name = "03_depois_arrastar" }
        ) | ForEach-Object { [pscustomobject]$_ }
    }
    foreach ($s in $plan) { Invoke-Step $s }

    # Coleta mensagens de console pendentes.
    Send-Cdp "Runtime.evaluate" @{ expression = "1" } | Out-Null
    $script:Console | Set-Content (Join-Path $Out "console.txt") -Encoding UTF8
    Write-Host "Prints em $Out"
} finally {
    if ($Proc -and -not $Proc.HasExited) { Stop-Process -Id $Proc.Id -Force }
    $ResolvedProfile = [IO.Path]::GetFullPath($Profile)
    $TempRoot = [IO.Path]::GetFullPath($env:TEMP).TrimEnd('\') + '\'
    if (!$ResolvedProfile.StartsWith($TempRoot, [StringComparison]::OrdinalIgnoreCase) -or !(Split-Path $ResolvedProfile -Leaf).StartsWith("touch_test_")) { throw "Perfil fora da pasta temporaria" }
    Remove-Item -LiteralPath $ResolvedProfile -Recurse -Force -ErrorAction SilentlyContinue
}
