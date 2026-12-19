param([string]$Context = 'kind-kind', [switch]$RotateTls, [switch]$TlsOnly)
$ErrorActionPreference = 'Stop'
if ($Context -notmatch '^kind-') { throw 'Expected a local Kind context' }
function Invoke-Cluster {
    & kubectl --context $Context -n default @args
    if ($LASTEXITCODE) { throw "kubectl failed: $($args[0])" }
}
$secret = Invoke-Cluster get secret sentence-analyzer-tls --ignore-not-found -o name
if (!$secret -or $RotateTls) {
    $openssl = (Get-Command openssl.exe -ErrorAction SilentlyContinue).Source
    if (!$openssl) { $openssl = "$env:ProgramFiles\Git\usr\bin\openssl.exe" }
    $dir = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ([guid]::NewGuid()))
    try {
        $crt = Join-Path $dir.FullName 'localhost.crt'
        $key = Join-Path $dir.FullName 'localhost.key'
        & $openssl req -x509 -newkey rsa:2048 -nodes -days 365 -subj '/CN=localhost' -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1' -keyout $key -out $crt
        if ($LASTEXITCODE) { throw 'OpenSSL failed' }
        $manifest = Invoke-Cluster create secret tls sentence-analyzer-tls "--cert=$crt" "--key=$key" --dry-run=client -o json
        $manifest | kubectl --context $Context -n default apply -f -
        if ($LASTEXITCODE) { throw 'TLS secret update failed' }
    } finally {
        Remove-Item -LiteralPath $key,$crt -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $dir.FullName
    }
}
if ($TlsOnly) { return }
Invoke-Cluster apply -f "$PSScriptRoot/submission"
foreach ($workload in 'deployment/frontend','deployment/api-gateway','deployment/logic-api','statefulset/feedback-api','daemonset/haproxy-kubernetes-ingress','deployment/prometheus') {
    Invoke-Cluster rollout status $workload --timeout=300s
}
