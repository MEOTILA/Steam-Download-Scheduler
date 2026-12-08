# ============================================================
# Steam Download Scheduler
#
# 1. Steam Download Scheduler
#
# 2. Steam Download Scheduler + Shut Down Windows
#
# 3. Steam Installation Path
#
# ============================================================


# ============================================================
# CONFIGURATION
# ============================================================

$script:steamPath = "C:\Program Files (x86)\Steam\steam.exe"

# ============================================================
# HEADER
# ============================================================

function Write-Header {

    param(
        [string]$Title
    )

    # Clearing the display is optional; a host error must not hide input prompts.
    try {
        Clear-Host
    }
    catch {
        # Continue drawing the menu in consoles that cannot clear the display.
    }

    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host " $Title" -ForegroundColor White
    Write-Host " Developed by MEOTILA" -ForegroundColor Magenta
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""
}


# ============================================================
# START STEAM
# ============================================================

function Start-Steam {
    param(
        [Parameter(Mandatory = $true)]
        [datetime]$EndDateTime
    )

    Write-Host "Starting Steam..." -ForegroundColor Cyan
    if (-not (Test-Path -LiteralPath $script:steamPath -PathType Leaf)) {
        Write-Host "Steam executable was not found: $script:steamPath" -ForegroundColor Red
        return "Failed"
    }

    if (Get-Process steam -ErrorAction SilentlyContinue) {
        Write-Host "Steam is already running." -ForegroundColor Yellow
        return "Started"
    }

    # Recheck after preflight checks in case the schedule expired meanwhile.
    if ((Get-Date) -ge $EndDateTime) {
        Write-Host "The schedule window has ended. Steam will not be started." -ForegroundColor Yellow
        return "Failed"
    }

    try {
        Start-Process -FilePath $script:steamPath -ErrorAction Stop
    }
    catch {
        Write-Host "Failed to launch Steam: $($_.Exception.Message)" -ForegroundColor Red
        return "Failed"
    }

    $startupDeadline = (Get-Date).AddSeconds(60)
    while ((Get-Date) -lt $startupDeadline -and (Get-Date) -lt $EndDateTime) {
        if (Get-Process steam -ErrorAction SilentlyContinue) {
            Write-Host "Steam started successfully." -ForegroundColor Green
            return "Started"
        }
        Start-Sleep -Seconds 1
    }

    Write-Host "Steam startup was not confirmed. The scheduled end action remains active." -ForegroundColor Yellow
    return "Unconfirmed"
}

# ============================================================
# STOP STEAM GRACEFULLY
# ============================================================

function Stop-SteamGracefully {
    param(
        [switch]$AllowForceClose
    )

    if (-not (Get-Process steam -ErrorAction SilentlyContinue)) {
        Write-Host "Steam is not running." -ForegroundColor Yellow
        return $true
    }

    Write-Host "Requesting Steam shutdown..." -ForegroundColor Cyan
    try {
        Start-Process -FilePath $script:steamPath -ArgumentList "-shutdown" -ErrorAction Stop
    }
    catch {
        Write-Host "Unable to request Steam shutdown: $($_.Exception.Message)" -ForegroundColor Red
    }

    # Poll instead of assuming the shutdown request succeeded.
    $deadline = (Get-Date).AddSeconds(30)
    do {
        $remainingProcesses = @(Get-Process steam -ErrorAction SilentlyContinue)
        if ($remainingProcesses.Count -eq 0) {
            Write-Host "Steam closed normally." -ForegroundColor Green
            return $true
        }
        Start-Sleep -Seconds 1
    } while ((Get-Date) -lt $deadline)

    if (-not $AllowForceClose) {
        Write-Host "Steam is still running. Force closing was not enabled; downloads may continue." -ForegroundColor Yellow
        return $false
    }

    Write-Host "Force closing Steam (enabled for this schedule)..." -ForegroundColor Yellow
    try {
        $remainingProcesses | Stop-Process -Force -ErrorAction Stop
    }
    catch {
        Write-Host "Unable to force close Steam: $($_.Exception.Message)" -ForegroundColor Red
    }

    $deadline = (Get-Date).AddSeconds(5)
    do {
        if (-not (Get-Process steam -ErrorAction SilentlyContinue)) {
            Write-Host "Steam force closed." -ForegroundColor Green
            return $true
        }
        Start-Sleep -Seconds 1
    } while ((Get-Date) -lt $deadline)

    Write-Host "Steam is still running. Downloads may continue; close Steam manually." -ForegroundColor Red
    return $false
}

# ============================================================
# READ DATE
# ============================================================

function Read-DateChoice {
    param(
        [string]$Title,
        [scriptblock]$RedrawContext
    )

    :dateMenu while ($true) {
        Write-Host ""
        Write-Host $Title -ForegroundColor Cyan
        Write-Host "  [1] Today"
        Write-Host "  [2] Tomorrow"
        Write-Host "  [3] Enter manually"
        Write-Host "  [B] Back"
        Write-Host ""

        $choice = (Read-Host "Select an option").Trim().ToUpper()
        switch ($choice) {
            "1" { return (Get-Date).Date }
            "2" { return (Get-Date).Date.AddDays(1) }
            "3" {
                Write-Host ""
                Write-Host "ENTER DATE MANUALLY" -ForegroundColor Cyan
                Write-Host "Format: YYYY-MM-DD"
                Write-Host "[B] Back"
                while ($true) {
                    $inputDate = (Read-Host "Enter date").Trim()
                    if ($inputDate.ToUpper() -eq "B") {
                        # Back removes the manual sub-step and restores its parent.
                        if ($RedrawContext) { & $RedrawContext }
                        else { Write-Header $Title }
                        continue dateMenu
                    }
                    try {
                        return [datetime]::ParseExact(
                            $inputDate, "yyyy-MM-dd",
                            [System.Globalization.CultureInfo]::InvariantCulture
                        ).Date
                    }
                    catch {
                        Write-Host "Invalid date. Example: 2026-11-12" -ForegroundColor Red
                    }
                }
            }
            "B" { return $null }
            default {
                Write-Host "Invalid option." -ForegroundColor Red
            }
        }
    }
}

# ============================================================
# READ TIME
# ============================================================

function Read-Time {

    param(
        [string]$Prompt,
        [string]$DefaultTime
    )


    # Derive the friendly clock label from the configured default.
    $defaultLabel = $DefaultTime
    try {
        $culture = [System.Globalization.CultureInfo]::InvariantCulture
        $defaultClock = [datetime]::ParseExact($DefaultTime, "H:mm", $culture)
        $clockFormat = "h:mm tt"
        if ($defaultClock.Minute -eq 0) { $clockFormat = "h tt" }
        $defaultLabel = $defaultClock.ToString($clockFormat, $culture)
    }
    catch {
        # Preserve the existing input/default validation behavior.
    }

    while ($true) {

        Write-Host ""
        Write-Host "Press Enter without typing a time to use $DefaultTime ($defaultLabel)." -ForegroundColor DarkGray
        Write-Host "[B] Back"
        Write-Host ""


        $inputTime =
            Read-Host `
                "$Prompt [$DefaultTime]"


        if (
            $inputTime -eq "B" -or
            $inputTime -eq "b"
        ) {

            return $null
        }


        if (
            [string]::IsNullOrWhiteSpace($inputTime)
        ) {

            try {

                $defaultParts =
                    $DefaultTime.Split(":")

                $defaultHour = 0
                $defaultMinute = 0

                [int]::TryParse(
                    $defaultParts[0],
                    [ref]$defaultHour
                ) | Out-Null

                [int]::TryParse(
                    $defaultParts[1],
                    [ref]$defaultMinute
                ) | Out-Null


                return New-TimeSpan `
                    -Hours $defaultHour `
                    -Minutes $defaultMinute
            }
            catch {

                Write-Host ""

                Write-Host `
                    "Invalid default time configuration." `
                    -ForegroundColor Red

                return $null
            }
        }


        if (
            $inputTime -notmatch '^\d{1,2}:\d{2}$'
        ) {

            Write-Host ""

            Write-Host `
                "Invalid time." `
                -ForegroundColor Red

            Write-Host `
                "Examples: 3:00, 03:00, 7:30 or 07:30" `
                -ForegroundColor Yellow

            continue
        }


        $parts =
            $inputTime.Split(":")


        $hour = 0
        $minute = 0


        $hourParsed =
            [int]::TryParse(
                $parts[0],
                [ref]$hour
            )


        $minuteParsed =
            [int]::TryParse(
                $parts[1],
                [ref]$minute
            )


        if (
            -not $hourParsed -or
            -not $minuteParsed
        ) {

            Write-Host ""

            Write-Host `
                "Invalid time." `
                -ForegroundColor Red

            Write-Host `
                "Examples: 3:00, 03:00, 7:30 or 07:30" `
                -ForegroundColor Yellow

            continue
        }


        if (
            $hour -lt 0 -or
            $hour -gt 23 -or
            $minute -lt 0 -or
            $minute -gt 59
        ) {

            Write-Host ""

            Write-Host `
                "Invalid time." `
                -ForegroundColor Red

            Write-Host `
                "Hour must be 00-23 and minute must be 00-59." `
                -ForegroundColor Yellow

            continue
        }


        return New-TimeSpan `
            -Hours $hour `
            -Minutes $minute
    }
}


# ============================================================
# STEAM DOWNLOAD SCHEDULER
# ============================================================

function Start-SteamScheduler {
    param(
        [switch]$ShutdownSystem
    )

    # Keep unexpected errors visible instead of continuing into another cleared screen.
    $ErrorActionPreference = 'Stop'
    $scheduleMutex = $null
    $ownsScheduleMutex = $false
    try {
        try {
            # Global namespace coordinates this user across Windows sessions.
            $userSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            $mutexName = "Global\SteamClientUtil.Schedule.$userSid"
            $scheduleMutex = [System.Threading.Mutex]::new($false, $mutexName)
            try {
                $ownsScheduleMutex = $scheduleMutex.WaitOne(0)
            }
            catch [System.Threading.AbandonedMutexException] {
                # WaitOne grants ownership when the previous owner terminated.
                $ownsScheduleMutex = $true
            }
        }
        catch {
            Write-Host "Unable to acquire the schedule lock: $($_.Exception.Message)" -ForegroundColor Red
            Read-Host "Press Enter to return to menu" | Out-Null
            return
        }

        if (-not $ownsScheduleMutex) {
            Write-Host "Another schedule is already being configured or running." -ForegroundColor Yellow
            Read-Host "Press Enter to return to menu" | Out-Null
            return
        }

        try {
            Invoke-SteamSchedulerCore -ShutdownSystem:$ShutdownSystem
        }
        catch {
            Write-Host "Scheduler stopped: $($_.Exception.Message)" -ForegroundColor Red
            Write-Host $_.InvocationInfo.PositionMessage -ForegroundColor DarkGray
            Read-Host "Press Enter to return to menu" | Out-Null
        }
    }
    finally {
        if ($null -ne $scheduleMutex) {
            try {
                if ($ownsScheduleMutex) {
                    $scheduleMutex.ReleaseMutex()
                }
            }
            finally {
                $scheduleMutex.Dispose()
            }
        }
    }
}

# Restore completed selections when navigating back through setup.
function Write-ScheduleContext {
    param($PageTitle, [int]$Step, $StartDate, $StartTime, $EndDate)

    Write-Header $PageTitle
    Write-Host "Configure Steam download schedule."
    if ($Step -ge 1 -and $null -ne $StartDate) {
        Write-Host ("Start date : {0:yyyy-MM-dd}" -f $StartDate)
    }
    if ($Step -ge 2 -and $null -ne $StartTime) {
        Write-Host ("Start time : {0:00}:{1:00}" -f $StartTime.Hours, $StartTime.Minutes)
    }
    if ($Step -ge 3 -and $null -ne $EndDate) {
        Write-Host ("End date   : {0:yyyy-MM-dd}" -f $EndDate)
    }
}

# Called only after Start-SteamScheduler acquires the per-user lock.
function Invoke-SteamSchedulerCore {
    param(
        [switch]$ShutdownSystem
    )

    $schedulerTitle = "STEAM DOWNLOAD SCHEDULER"
    if ($ShutdownSystem) {
        $schedulerTitle = "Steam Download Scheduler + Shut Down Windows"
    }
    $step = 0
    $startDate = $null
    $startTime = $null
    $endDate = $null
    $endTime = $null
    $redrawContext = {
        Write-ScheduleContext -PageTitle $schedulerTitle -Step $step -StartDate $startDate -StartTime $startTime -EndDate $endDate
    }
    & $redrawContext

    :configure while ($true) {
        switch ($step) {
            0 {
                $startDate = Read-DateChoice "Select START date:" -RedrawContext $redrawContext
                if ($null -eq $startDate) { return }
                $step = 1
                continue configure
            }
            1 {
                Write-Host ""
                Write-Host "START TIME" -ForegroundColor Cyan
                $startTime = Read-Time -Prompt "Enter start time" -DefaultTime "02:00"
                if ($null -eq $startTime) {
                    $startDate = $null
                    $step = 0
                    & $redrawContext
                    continue configure
                }
                $startDateTime = $startDate.Add($startTime)
                if ($startDateTime -le (Get-Date)) {
                    Write-Host "Start date/time must be in the future. Enter another start time, or B to change the date." -ForegroundColor Red
                    continue configure
                }
                $step = 2
                continue configure
            }
            2 {
                $endDate = Read-DateChoice "Select END date:" -RedrawContext $redrawContext
                if ($null -eq $endDate) {
                    $startTime = $null
                    $step = 1
                    & $redrawContext
                    continue configure
                }
                $step = 3
                continue configure
            }
            3 {
                Write-Host ""
                Write-Host "END TIME" -ForegroundColor Cyan
                $endTime = Read-Time -Prompt "Enter end time" -DefaultTime "07:00"
                if ($null -eq $endTime) {
                    $endDate = $null
                    $step = 2
                    & $redrawContext
                    continue configure
                }
                $endDateTime = $endDate.Add($endTime)
                if ($endDateTime -le $startDateTime) {
                    Write-Host "End date/time must be after start date/time. Enter another end time, or B to change the date." -ForegroundColor Red
                    continue configure
                }
                if ($endDateTime -le (Get-Date)) {
                    Write-Host "End date/time must be in the future. Enter another end time, or B to change the date." -ForegroundColor Red
                    continue configure
                }
                $step = 4
                continue configure
            }
            4 {
                if ($endDateTime -le (Get-Date)) {
                    Write-Host "The end time has passed. Enter another end time, or B to change the date." -ForegroundColor Red
                    $step = 3
                    continue configure
                }
                if ($startDateTime -le (Get-Date)) {
                    Write-Host "The start time passed during configuration. Enter another start time, or B to change the date." -ForegroundColor Red
                    $step = 1
                    continue configure
                }
                Write-Host ""
                Write-Host "SCHEDULER CONFIGURATION" -ForegroundColor Cyan
                Write-Host ("Start : {0:yyyy-MM-dd HH:mm}" -f $startDateTime) -ForegroundColor Green
                Write-Host ("End   : {0:yyyy-MM-dd HH:mm}" -f $endDateTime) -ForegroundColor Yellow
                Write-Host "At the end, Steam will be asked to exit, including if it was already running." -ForegroundColor Yellow
                Write-Host "Graceful shutdown waits up to 30 seconds. Steam will be force closed if it fails." -ForegroundColor Yellow
                if ($ShutdownSystem) {
                    Write-Host "Windows will shut down after Steam exits. Save your work first." -ForegroundColor Yellow
                    Write-Host "If Steam cannot be stopped, Windows shutdown will be skipped." -ForegroundColor Yellow
                }
                $confirm = Read-Host "Start scheduler? [Y/N]"
                if ($confirm.Trim().ToUpper() -ne "Y") {
                    Write-Host "Scheduler cancelled." -ForegroundColor Yellow
                    Start-Sleep -Seconds 2
                    return
                }
                if ($startDateTime -le (Get-Date)) {
                    Write-Host "The start time passed before confirmation completed. Enter another start time, or B to change the date." -ForegroundColor Red
                    $step = 1
                    continue configure
                }
                break configure
            }
        }
    }

    # ========================================================
    # WAIT FOR START TIME
    #
    # Remaining is updated every second on the same line.
    # ========================================================

    Write-Host ""

    Write-Host `
        "Waiting for scheduler start..." `
        -ForegroundColor Yellow

    Write-Host `
        "Start time : " `
        -NoNewline

    Write-Host `
        $startDateTime.ToString(
            "yyyy-MM-dd HH:mm:ss"
        ) `
        -ForegroundColor Green


    # Print the initial line and remember its console row.
    Write-Host `
        "Remaining  : " `
        -NoNewline

    $startCountdownEnabled = $true
    try {
        $startCountdownLine = [Console]::CursorTop
    }
    catch {
        $startCountdownEnabled = $false
    }


    while ($true) {

        $now = Get-Date


        $remaining =
            $startDateTime - $now


        if (
            $remaining.TotalSeconds -le 0
        ) {

            break
        }


        $remainingText =
            "{0}h {1}m {2}s" -f `
                [math]::Floor($remaining.TotalHours), `
                $remaining.Minutes, `
                $remaining.Seconds


        # Move directly to the beginning of the
        # countdown line and overwrite it.
        if ($startCountdownEnabled) {
            try {
                [Console]::SetCursorPosition(0, $startCountdownLine)
                Write-Host ("Remaining  : {0,-20}" -f $remainingText) -NoNewline -ForegroundColor Cyan -ErrorAction Stop
            }
            catch {
                # Rendering is optional; timing and scheduled actions must continue.
                $startCountdownEnabled = $false
            }
        }


        Start-Sleep -Seconds 1
    }


    # Show zero when the start time is reached.
    if ($startCountdownEnabled) {
        try {
            [Console]::SetCursorPosition(0, $startCountdownLine)
            Write-Host ("Remaining  : {0,-20}" -f "0h 0m 0s") -NoNewline -ForegroundColor Green -ErrorAction Stop
        }
        catch {
            # Rendering is optional; timing and scheduled actions must continue.
            $startCountdownEnabled = $false
        }
    }


    Write-Host ""


    # ========================================================
    # START STEAM
    # ========================================================

    # Confirmation delays or sleep/resume can consume the entire window.
    if ((Get-Date) -ge $endDateTime) {
        Write-Host "The schedule window has ended. Steam will not be started." -ForegroundColor Yellow
        Read-Host "Press Enter to return to menu" | Out-Null
        return
    }

    $steamStartStatus = Start-Steam -EndDateTime $endDateTime


    if ($steamStartStatus -eq "Failed") {

        Write-Host ""

        Write-Host `
            "Scheduler cannot continue because Steam could not be started." `
            -ForegroundColor Red

        Write-Host ""

        Read-Host `
            "Press Enter to return to menu"

        return
    }


    # ========================================================
    # WAIT FOR END TIME
    #
    # Remaining is updated every second on the same line.
    # ========================================================

    Write-Host ""

    Write-Host `
        "Steam scheduler is active." `
        -ForegroundColor Cyan

    Write-Host `
        "End time   : " `
        -NoNewline

    Write-Host `
        $endDateTime.ToString(
            "yyyy-MM-dd HH:mm:ss"
        ) `
        -ForegroundColor Yellow


    Write-Host `
        "Remaining  : " `
        -NoNewline

    $endCountdownEnabled = $true
    try {
        $endCountdownLine = [Console]::CursorTop
    }
    catch {
        $endCountdownEnabled = $false
    }


    while ($true) {

        $now = Get-Date


        $remaining =
            $endDateTime - $now


        if (
            $remaining.TotalSeconds -le 0
        ) {

            break
        }


        $remainingText =
            "{0}h {1}m {2}s" -f `
                [math]::Floor($remaining.TotalHours), `
                $remaining.Minutes, `
                $remaining.Seconds


        # Move directly to the beginning of the
        # countdown line and overwrite it.
        if ($endCountdownEnabled) {
            try {
                [Console]::SetCursorPosition(0, $endCountdownLine)
                Write-Host ("Remaining  : {0,-20}" -f $remainingText) -NoNewline -ForegroundColor Cyan -ErrorAction Stop
            }
            catch {
                # Rendering is optional; timing and scheduled actions must continue.
                $endCountdownEnabled = $false
            }
        }


        Start-Sleep -Seconds 1
    }


    # Show zero when the end time is reached.
    if ($endCountdownEnabled) {
        try {
            [Console]::SetCursorPosition(0, $endCountdownLine)
            Write-Host ("Remaining  : {0,-20}" -f "0h 0m 0s") -NoNewline -ForegroundColor Green -ErrorAction Stop
        }
        catch {
            # Rendering is optional; timing and scheduled actions must continue.
            $endCountdownEnabled = $false
        }
    }


    Write-Host ""


    # ========================================================
    # END SCHEDULE
    # ========================================================

    Write-Host ""

    Write-Host `
        "Steam download schedule has ended." `
        -ForegroundColor Cyan


    $steamStopped = Stop-SteamGracefully -AllowForceClose
    if (-not $steamStopped) {
        Write-Host "Schedule finished, but Steam shutdown was not confirmed." -ForegroundColor Red
        if ($ShutdownSystem) {
            Write-Host "Windows shutdown skipped because Steam is still running." -ForegroundColor Yellow
        }
    }
    elseif ($ShutdownSystem) {
        # Check again immediately before requesting Windows shutdown.
        if (Get-Process steam -ErrorAction SilentlyContinue) {
            Write-Host "Steam is running again. Windows shutdown skipped." -ForegroundColor Yellow
        }
        else {
            Write-Host "Steam has exited. Requesting Windows shutdown..." -ForegroundColor Cyan
            try {
                # No /f: do not forcibly close other applications with unsaved work.
                $shutdownExe = Join-Path $env:SystemRoot "System32\shutdown.exe"
                & $shutdownExe /s /t 0
                if ($LASTEXITCODE -eq 0) {
                    Write-Host "Windows accepted the shutdown request." -ForegroundColor Green
                }
                else {
                    Write-Host "Windows shutdown request failed (exit code $LASTEXITCODE)." -ForegroundColor Red
                }
            }
            catch {
                Write-Host "Unable to request Windows shutdown: $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    }


    Write-Host ""

    Read-Host `
        "Press Enter to return to menu"
}


# ============================================================
# STEAM INSTALLATION PATH
# ============================================================

function Set-SteamInstallationPath {

    while ($true) {

        Write-Header `
            "STEAM INSTALLATION PATH"


        Write-Host `
            "Current Steam path:" `
            -ForegroundColor Cyan

        Write-Host ""

        Write-Host `
            "  $steamPath" `
            -ForegroundColor White

        Write-Host ""


        # ----------------------------------------------------
        # CURRENT PATH STATUS
        # ----------------------------------------------------

        if (
            Test-Path `
                -LiteralPath $steamPath `
                -PathType Leaf
        ) {

            Write-Host `
                "Status: Steam executable found." `
                -ForegroundColor Green
        }
        else {

            Write-Host `
                "Status: Steam executable not found." `
                -ForegroundColor Red
        }


        Write-Host ""

        Write-Host `
            "Enter the full path to steam.exe."

        Write-Host `
            "Example: C:\Program Files (x86)\Steam\steam.exe"

        Write-Host ""

        Write-Host `
            "[D] Restore default path"

        Write-Host `
            "[B] Back"

        Write-Host ""


        # ----------------------------------------------------
        # USER INPUT
        # ----------------------------------------------------

        $inputPath =
            Read-Host `
                "Enter Steam path"


        # ----------------------------------------------------
        # BACK
        # ----------------------------------------------------

        if (
            $inputPath.Trim().ToUpper() -eq "B"
        ) {

            return
        }


        # ----------------------------------------------------
        # RESTORE DEFAULT
        # ----------------------------------------------------

        if (
            $inputPath.Trim().ToUpper() -eq "D"
        ) {

            $script:steamPath =
                "C:\Program Files (x86)\Steam\steam.exe"


            Write-Host ""

            if (
                Test-Path `
                    -LiteralPath $steamPath `
                    -PathType Leaf
            ) {

                Write-Host `
                    "Default Steam path restored." `
                    -ForegroundColor Green
            }
            else {

                Write-Host `
                    "Default path restored, but steam.exe was not found there." `
                    -ForegroundColor Yellow
            }

            Start-Sleep -Seconds 2

            continue
        }


        # ----------------------------------------------------
        # EMPTY INPUT
        # ----------------------------------------------------

        if (
            [string]::IsNullOrWhiteSpace($inputPath)
        ) {

            Write-Host ""

            Write-Host `
                "Path cannot be empty." `
                -ForegroundColor Red

            Start-Sleep -Seconds 1

            continue
        }


        # ----------------------------------------------------
        # REMOVE QUOTES
        # ----------------------------------------------------

        $inputPath =
            $inputPath.Trim()


        if (
            $inputPath.Length -ge 2 -and (
            (
                $inputPath.StartsWith('"') -and
                $inputPath.EndsWith('"')
            ) -or
            (
                $inputPath.StartsWith("'") -and
                $inputPath.EndsWith("'")
            )
            )
        ) {

            $inputPath =
                $inputPath.Substring(
                    1,
                    $inputPath.Length - 2
                )
        }


        if ([string]::IsNullOrWhiteSpace($inputPath) -or $inputPath -eq '"' -or $inputPath -eq "'") {
            Write-Host "Path cannot be empty or contain only quotes. Enter the full path to steam.exe." -ForegroundColor Red
            Start-Sleep -Seconds 1
            continue
        }

        # ----------------------------------------------------
        # VALIDATE FILE
        # ----------------------------------------------------

        if (
            -not (
                Test-Path `
                    -LiteralPath $inputPath `
                    -PathType Leaf
            )
        ) {

            Write-Host ""

            Write-Host `
                "steam.exe was not found at this path." `
                -ForegroundColor Red

            Write-Host ""

            Write-Host `
                "Please enter the full path to steam.exe." `
                -ForegroundColor Yellow

            Start-Sleep -Seconds 2

            continue
        }


        # ----------------------------------------------------
        # VALIDATE FILE NAME
        # ----------------------------------------------------

        $fileName =
            [System.IO.Path]::GetFileName($inputPath)


        if (
            $fileName -ne "steam.exe"
        ) {

            Write-Host ""

            Write-Host `
                "The selected file is not steam.exe." `
                -ForegroundColor Red

            Write-Host ""

            Write-Host `
                "Please select the Steam executable." `
                -ForegroundColor Yellow

            Start-Sleep -Seconds 2

            continue
        }


        # ----------------------------------------------------
        # SAVE PATH
        # ----------------------------------------------------

        $script:steamPath =
            [System.IO.Path]::GetFullPath($inputPath)


        Write-Host ""

        Write-Host `
            "Steam path updated successfully." `
            -ForegroundColor Green

        Write-Host ""

        Write-Host `
            "New path:" `
            -ForegroundColor Cyan

        Write-Host `
            "  $steamPath" `
            -ForegroundColor White

        Write-Host ""

        Read-Host `
            "Press Enter to return to menu"

        return
    }
}


# ============================================================
# MAIN MENU
# ============================================================

function Show-MainMenu {

    while ($true) {

        Write-Header `
            "STEAM DOWNLOAD SCHEDULER"


        Write-Host `
            "  [1] Steam Download Scheduler"

        Write-Host `
            "  [2] Steam Download Scheduler + Shut Down Windows"

        Write-Host `
            "  [3] Steam Installation Path"

        Write-Host `
            "  [Q] Exit"

        Write-Host ""


        $choice =
            Read-Host `
                "Select an option"


        switch ($choice.ToUpper()) {

            "1" {

                Start-SteamScheduler
            }

            "2" {

                Start-SteamScheduler -ShutdownSystem
            }

            "3" {

                Set-SteamInstallationPath
            }

            "Q" {

                Write-Host ""

                Write-Host `
                    "Goodbye." `
                    -ForegroundColor Cyan

                return
            }

            default {

                Write-Host ""

                Write-Host `
                    "Invalid option." `
                    -ForegroundColor Red

                Start-Sleep -Seconds 1
            }
        }
    }
}


# ============================================================
# START
# ============================================================

Show-MainMenu