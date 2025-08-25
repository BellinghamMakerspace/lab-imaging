# ===================================================================
# Advanced System Information Report Script (v4 - Timed Execution)
# Gathers detailed system info, provides interactive feedback,
# reports total execution time, and opens the report automatically.
# ===================================================================

# --- 0. Start Timer ---
$startTime = Get-Date

# --- 1. Set up the output file path and name ---
Write-Host "Initializing script and preparing report file..." -ForegroundColor Cyan
$fileName = "$(Get-Date -Format "yyyy-MM-dd")-$($env:USERNAME)'s pc (Advanced).txt"
$filePath = Join-Path -Path $PSScriptRoot -ChildPath $fileName

# --- 2. Create the report file and add a header ---
$header = "Advanced System Report for $($env:COMPUTERNAME) on $(Get-Date)"
$header | Out-File -FilePath $filePath
"======================================================================" | Out-File -FilePath $filePath -Append

# --- 3. Gather Motherboard Information ---
Write-Host "Gathering Motherboard and CPU info..." -ForegroundColor Cyan
Write-Output "`n[+] MOTHERBOARD / BASEBOARD" | Out-File -FilePath $filePath -Append
Get-CimInstance -ClassName Win32_BaseBoard | Select-Object Manufacturer, Product, SerialNumber, Version | Format-List | Out-File -FilePath $filePath -Append

# --- 4. Gather CPU Information ---
Write-Output "`n[+] CPU INFORMATION" | Out-File -FilePath $filePath -Append
$cpuInfo = Get-CimInstance -ClassName Win32_Processor
$cpuInfo | Select-Object Name, Manufacturer, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed | Format-List | Out-File -FilePath $filePath -Append

# --- 5. Gather Detailed RAM Information ---
Write-Host "Analyzing memory modules..." -ForegroundColor Cyan
Write-Output "`n[+] MEMORY (RAM) DETAILS" | Out-File -FilePath $filePath -Append
$memoryModules = Get-CimInstance -ClassName Win32_PhysicalMemory
$totalRAM = ($memoryModules | Measure-Object -Property Capacity -Sum).Sum / 1GB
"Total Installed RAM: $('{0:N2}' -f $totalRAM) GB" | Out-File -FilePath $filePath -Append
"--- Memory Modules ---" | Out-File -FilePath $filePath -Append
$memoryModules | ForEach-Object {
    $memType = switch ($_.SMBIOSMemoryType) {
        20 { "DDR" }
        21 { "DDR2" }
        22 { "DDR2 FB-DIMM" }
        24 { "DDR3" }
        26 { "DDR4" }
        30 { "DDR5" }
        default { "Unknown ($($_.SMBIOSMemoryType))" }
    }
    [PSCustomObject]@{
        Socket   = $_.DeviceLocator
        Capacity = "$($_.Capacity / 1GB) GB"
        Speed    = "$($_.Speed) MHz"
        Type     = $memType
        PartNumber = $_.PartNumber.Trim()
    }
} | Format-Table -AutoSize | Out-File -FilePath $filePath -Append

# --- 6. Windows 11 Readiness Check ---
Write-Host "Checking Windows 11 compatibility..." -ForegroundColor Cyan
Write-Output "`n[+] WINDOWS 11 READINESS CHECK" | Out-File -FilePath $filePath -Append
try {
    $tpm = Get-Tpm
    if ($tpm.TpmPresent) {
        "TPM Status: Present and Enabled (Specification Version: $($tpm.SpecificationVersion))" | Out-File -FilePath $filePath -Append
    } else {
        "TPM Status: A TPM is detected but not ready or enabled in BIOS/UEFI." | Out-File -FilePath $filePath -Append
    }
} catch {
    "TPM Status: Not Found. A Trusted Platform Module was not detected on this system." | Out-File -FilePath $filePath -Append
}
$cpuName = $cpuInfo.Name
$isCompatible = $false
if ($cpuName -match 'Intel.*Core.*i[3579]-([8-9]\d{3}|1\d{4})' -or $cpuName -match 'AMD.*Ryzen.*[3-9].*[2-9]\d{3}') {
    $isCompatible = $true
}
"CPU Compatibility: $($cpuName)" | Out-File -FilePath $filePath -Append
if ($isCompatible) {
    "-> This CPU model appears to meet the general requirements for Windows 11. ✅" | Out-File -FilePath $filePath -Append
} else {
    "-> This CPU model does NOT appear to meet the general requirements for Windows 11. ❌" | Out-File -FilePath $filePath -Append
}
"NOTE: This is a guideline. Use the official Microsoft PC Health Check app for a definitive answer." | Out-File -FilePath $filePath -Append
"`nFor more info, see the official lists:`n  Intel: https://learn.microsoft.com/en-us/windows-hardware/design/minimum/supported/windows-11-supported-intel-processors`n  AMD: https://learn.microsoft.com/en-us/windows-hardware/design/minimum/supported/windows-11-supported-amd-processors" | Out-File -FilePath $filePath -Append

# --- 7. Gather Installed Programs List ---
Write-Host "Querying installed programs (this may take a moment)..." -ForegroundColor Yellow
Write-Output "`n[+] INSTALLED PROGRAMS" | Out-File -FilePath $filePath -Append
Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*, HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\* |
    Where-Object { $_.DisplayName -ne $null -and $_.DisplayName -notlike "Update for*" -and $_.SystemComponent -ne 1 } |
    Select-Object DisplayName, DisplayVersion, Publisher | Sort-Object DisplayName | Format-Table -AutoSize | Out-File -FilePath $filePath -Append

# --- 8. Gather Detailed Device and Driver List ---
Write-Host "Enumerating devices and drivers..." -ForegroundColor Yellow
Write-Output "`n[+] DEVICE & DRIVER INFORMATION (like Device Manager)" | Out-File -FilePath $filePath -Append
Get-PnpDevice -PresentOnly | Where-Object { $_.Class -ne 'System' -and $_.Class -ne 'PrintQueue' } |
    Select-Object FriendlyName, Class, Manufacturer, @{Name="DriverVersion"; Expression={(Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName 'DEVPKEY_Device_DriverVersion').Data}} |
    Sort-Object Class, FriendlyName |
    Format-Table -AutoSize -Wrap |
    Out-File -FilePath $filePath -Append

# --- 9. Finalize, Calculate Time, and Notify User ---
$endTime = Get-Date
$duration = $endTime - $startTime

$stats = @"

======================================================================
[+] SCRIPT EXECUTION STATISTICS
Start Time:     $($startTime.ToString("yyyy-MM-dd HH:mm:ss.fff"))
End Time:       $($endTime.ToString("yyyy-MM-dd HH:mm:ss.fff"))
Total Duration: $($duration.Minutes) minutes, $($duration.Seconds) seconds, $($duration.Milliseconds) milliseconds
======================================================================
"@
$stats | Out-File -FilePath $filePath -Append

Write-Host "✅ Success! Report saved to `"$filePath`"" -ForegroundColor Green
Write-Host "-> Total execution time: $($duration.TotalSeconds.ToString("F2")) seconds." -ForegroundColor Green
Write-Host "Opening report in Notepad..." -ForegroundColor Green

# --- 10. Open the final report for the user ---
Invoke-Item -Path $filePath