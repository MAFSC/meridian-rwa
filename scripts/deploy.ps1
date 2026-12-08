# MERIDIAN RWA - деплой на Robinhood Chain testnet (Windows / PowerShell).
#requires -Version 5.1
$ErrorActionPreference = "Stop"

if (-not (Test-Path ".env")) {
    throw "Нет .env. Скопируй .env.example в .env и заполни."
}

Get-Content ".env" | ForEach-Object {
    $line = $_.Trim()
    if ($line -eq "" -or $line.StartsWith("#")) { return }
    $idx = $line.IndexOf("=")
    if ($idx -lt 1) { return }
    $name = $line.Substring(0, $idx).Trim()
    $value = $line.Substring($idx + 1).Trim()
    [Environment]::SetEnvironmentVariable($name, $value, "Process")
}

if (-not $env:RH_RPC -or $env:RH_RPC -like "*CHANGE_ME*") { throw "RH_RPC не задан" }
if (-not $env:PRIVATE_KEY -or $env:PRIVATE_KEY -like "*CHANGE_ME*") { throw "PRIVATE_KEY не задан" }

Write-Host "== 1/2 Solidity: контракты и настройка ==" -ForegroundColor Cyan
forge script script/Deploy.s.sol:Deploy `
    --rpc-url $env:RH_RPC `
    --private-key $env:PRIVATE_KEY `
    --broadcast
if ($LASTEXITCODE -ne 0) { throw "forge script завершился с ошибкой" }

Write-Host "== 2/2 Stylus: движок цены ==" -ForegroundColor Cyan
Push-Location "stylus/pricing-engine"
try {
    cargo stylus check --endpoint $env:RH_RPC
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "cargo stylus check не прошёл. Возможно, Stylus не активирован на сети."
        Write-Warning "Underwriting продолжит считать премию локально через PremiumMath."
        return
    }
    cargo stylus deploy --endpoint $env:RH_RPC --private-key $env:PRIVATE_KEY
    if ($LASTEXITCODE -ne 0) { throw "cargo stylus deploy завершился с ошибкой" }
}
finally {
    Pop-Location
}

Write-Host "Готово. Подключи движок:" -ForegroundColor Green
Write-Host 'cast send <UNDERWRITING> "setPricingEngine(address)" <STYLUS_ADDR> --rpc-url $env:RH_RPC --private-key $env:PRIVATE_KEY'
