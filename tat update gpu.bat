@echo off
title Chan Update Driver GPU - Windows Update Blocker

:: Tu dong xin quyen Administrator
fltmc >nul 2>&1
if %errorlevel% equ 0 goto :ADMIN_OK
powershell -NoProfile -Command "Start-Process -FilePath \"%~f0\" -Verb RunAs"
exit /b

:ADMIN_OK
set "PS_FILE=%TEMP%\BlockGPUDriver_%RANDOM%.ps1"
for /f "delims=:" %%A in ('findstr /n "^:PS_SCRIPT_START$" "%~f0"') do set "START_LINE=%%A"
more +%START_LINE% "%~f0" > "%PS_FILE%"
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS_FILE%"
del "%PS_FILE%" >nul 2>&1
exit /b

:PS_SCRIPT_START
$BaseKey = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceInstall\Restrictions"
$ListKey = "$BaseKey\DenyDeviceIDs"

function Get-DisplayAdapters {
    $devices = Get-PnpDevice -Class Display -ErrorAction SilentlyContinue | Where-Object { $_.Present -eq $true }
    if (-not $devices) {
        $devices = Get-PnpDevice -Class Display -ErrorAction SilentlyContinue
    }
    $result = @()
    foreach ($dev in $devices) {
        $prop = Get-PnpDeviceProperty -InstanceId $dev.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction SilentlyContinue
        $hwId = if ($prop -and $prop.Data) { @($prop.Data)[0] } else { $dev.InstanceId }
        $isAmd = ($hwId -match 'VEN_1002') -or ($dev.FriendlyName -match 'AMD|Radeon')
        $result += [PSCustomObject]@{
            Name       = $dev.FriendlyName
            InstanceId = $dev.InstanceId
            HardwareId = $hwId
            IsAMD      = $isAmd
        }
    }
    return $result
}

function Show-Status {
    Clear-Host
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "   QUAN LY CHAN UPDATE DRIVER GPU (Windows Update)" -ForegroundColor Cyan
    Write-Host "==========================================================" -ForegroundColor Cyan

    if (Test-Path $BaseKey) {
        $reg = Get-ItemProperty -Path $BaseKey -ErrorAction SilentlyContinue
        if ($reg.DenyDeviceIDs -eq 1) {
            Write-Host " Trang thai : [DANG BAT] - Da chan Windows Update GPU" -ForegroundColor Green
        } elseif ($reg.DenyDeviceIDs -eq 0) {
            Write-Host " Trang thai : [DANG TAT] - Cho phep cai/update driver" -ForegroundColor Yellow
        } else {
            Write-Host " Trang thai : [CHUA CAU HINH]" -ForegroundColor Gray
        }
    } else {
        Write-Host " Trang thai : [CHUA CAU HINH]" -ForegroundColor Gray
    }

    if (Test-Path $ListKey) {
        $keyObj = Get-Item -Path $ListKey
        $names = $keyObj.Property
        if ($names.Count -gt 0) {
            Write-Host " Hardware ID dang luu:" -ForegroundColor White
            foreach ($n in $names) {
                Write-Host "   [$n] $($keyObj.GetValue($n))" -ForegroundColor Gray
            }
        } else {
            Write-Host " Hardware ID dang luu: (Trong)" -ForegroundColor Gray
        }
    } else {
        Write-Host " Hardware ID dang luu: (Trong)" -ForegroundColor Gray
    }
    Write-Host "----------------------------------------------------------" -ForegroundColor DarkGray
}

function Enable-Block {
    $gpus = Get-DisplayAdapters
    if (-not $gpus -or $gpus.Count -eq 0) {
        Write-Host "[!] Khong tim thay card man hinh nao trong Display adapters." -ForegroundColor Red
        Pause
        return
    }

    Write-Host "`nDanh sach Display adapters tim thay:" -ForegroundColor White
    for ($i = 0; $i -lt $gpus.Count; $i++) {
        $tag = if ($gpus[$i].IsAMD) { " [AMD]" } else { "" }
        $color = if ($gpus[$i].IsAMD) { "Green" } else { "White" }
        Write-Host "  [$($i + 1)] $($gpus[$i].Name)$tag" -ForegroundColor $color
        Write-Host "       Hardware ID: $($gpus[$i].HardwareId)" -ForegroundColor DarkGray
    }
    Write-Host "  [0] Quay lai menu" -ForegroundColor Gray

    if ($gpus.Count -eq 1) {
        $choice = Read-Host "`nNhan Enter de chon [1] hoac nhap 0 de huy"
        if ([string]::IsNullOrWhiteSpace($choice)) { $choice = "1" }
    } else {
        $choice = Read-Host "`nNhap so thu tu card muon chan (VD: 1)"
    }

    if ($choice -eq "0") { return }

    $idx = 0
    if (-not [int]::TryParse($choice, [ref]$idx) -or $idx -lt 1 -or $idx -gt $gpus.Count) {
        Write-Host "[!] Lua chon khong hop le." -ForegroundColor Red
        Pause
        return
    }

    $selectedHwId = $gpus[$idx - 1].HardwareId

    if (-not (Test-Path $BaseKey)) { New-Item -Path $BaseKey -Force | Out-Null }
    Set-ItemProperty -Path $BaseKey -Name "DenyDeviceIDs" -Value 1 -Type DWord
    Set-ItemProperty -Path $BaseKey -Name "DenyDeviceIDsRetroactive" -Value 0 -Type DWord

    if (-not (Test-Path $ListKey)) { New-Item -Path $ListKey -Force | Out-Null }

    $keyObj = Get-Item -Path $ListKey
    $existingValues = @()
    $maxNum = 0
    foreach ($p in $keyObj.Property) {
        $existingValues += $keyObj.GetValue($p)
        $num = 0
        if ([int]::TryParse($p, [ref]$num) -and $num -gt $maxNum) {
            $maxNum = $num
        }
    }

    if ($existingValues -notcontains $selectedHwId) {
        $nextName = ($maxNum + 1).ToString()
        Set-ItemProperty -Path $ListKey -Name $nextName -Value $selectedHwId -Type String
    }

    Write-Host "`n[OK] Da BAT chan update cho: $selectedHwId" -ForegroundColor Green
    Write-Host "Luu y: Neu dang co cua so Windows Update mo, hay khoi dong lai may cho chac chan." -ForegroundColor DarkGray
    Pause
}

function Disable-Block {
    if (Test-Path $BaseKey) {
        Set-ItemProperty -Path $BaseKey -Name "DenyDeviceIDs" -Value 0 -Type DWord
        Write-Host "`n[OK] Da TAM TAT chan update (giu nguyen Hardware ID)." -ForegroundColor Yellow
        Write-Host "Bay gio ban co the cai driver AMD moi. Cai xong chay lai script va chon [1]!" -ForegroundColor White
    } else {
        Write-Host "`n[!] Hien tai chua co cau hinh chan nao." -ForegroundColor Gray
    }
    Pause
}

function Reset-Block {
    if (Test-Path $ListKey) { Remove-Item -Path $ListKey -Recurse -Force }
    if (Test-Path $BaseKey) {
        Remove-ItemProperty -Path $BaseKey -Name "DenyDeviceIDs" -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path $BaseKey -Name "DenyDeviceIDsRetroactive" -ErrorAction SilentlyContinue
        $remaining = Get-Item -Path $BaseKey
        if ($remaining.Property.Count -eq 0 -and $remaining.SubKeyCount -eq 0) {
            Remove-Item -Path $BaseKey -Force -ErrorAction SilentlyContinue
        }
    }
    Write-Host "`n[OK] Da xoa hoan toan cau hinh chan ve mac dinh." -ForegroundColor Green
    Pause
}

while ($true) {
    Show-Status
    Write-Host "  [1] BAT chan update driver GPU (Enable)" -ForegroundColor Green
    Write-Host "  [2] TAM TAT chan de cai driver moi (Disable)" -ForegroundColor Yellow
    Write-Host "  [3] Xoa hoan toan cau hinh ve mac dinh (Reset)" -ForegroundColor Red
    Write-Host "  [0] Thoat" -ForegroundColor Gray
    Write-Host ""
    $opt = Read-Host "Chon chuc nang (0-3)"
    switch ($opt) {
        "1" { Enable-Block }
        "2" { Disable-Block }
        "3" { Reset-Block }
        "0" { exit }
        default { Write-Host "Lua chon khong hop le." -ForegroundColor Red; Start-Sleep -Seconds 1 }
    }
}