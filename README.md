# Steam Download Scheduler

**English** | [فارسی](README.fa.md)

A Windows PowerShell utility for scheduling when the Steam desktop client runs. Set a one-time start/end window, with optional Windows shutdown after Steam has stopped.

Developed by **MEOTILA**.

The interactive menus are in English. This guide and the [Persian guide](README.fa.md) describe the same current features. The script is designed for Windows; it does not provide a Linux or macOS scheduler.

## Features

- **Steam download scheduler:** choose a start and end date/time, launch Steam at the start, and request shutdown at the end.
- **Steam Download Scheduler + Shut Down Windows:** run the same schedule, then shut down Windows only after Steam has exited.
- **Steam installation path:** select a custom `steam.exe` location for the current utility session.

The scheduler controls the Steam client. It does not select games, queue downloads, unpause downloads, log in, or verify download progress. Prepare your downloads in Steam first.

## Requirements

- Windows with Windows PowerShell 5.1 (the launcher uses `powershell.exe`).
- Steam installed, with an account already signed in and downloads prepared.
- An internet connection for downloads.
- A running, awake Windows session for scheduling. Keep the utility window open.

Start as a normal user. Administrator privileges are not normally required. Steam running with different privileges may prevent the utility from closing it.

## Download and launch

1. Download this repository using **Code → Download ZIP**, or clone it:

   ```sh
   git clone https://github.com/MEOTILA/Steam-Download-Scheduler.git
   ```

2. Extract the ZIP if applicable.
3. Open the `SteamDownloadScheduler` folder.
4. Double-click **Start Steam Download Scheduler.bat**.

Keep the batch file and `steam_download_scheduler.ps1` in the same folder. The launcher finds the script relative to its own location, including paths containing spaces.

Alternatively, open PowerShell in the repository folder and run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\SteamDownloadScheduler\steam_download_scheduler.ps1"
```

The launcher uses an execution-policy override for that PowerShell process; it does not permanently change your execution policy. Review downloaded scripts before running them. Organization-managed policies can still block execution.

## Main menu

| Option | Action |
| --- | --- |
| `1` | Steam Download Scheduler — exit Steam at the end; leave Windows running |
| `2` | Steam Download Scheduler + Shut Down Windows |
| `3` | Steam Installation Path — change the path to `steam.exe` |
| `Q` | Exit |

Type the indicated letter or number and press Enter. Letter choices are case-insensitive. Use `B` where offered to return.

## Set your Steam installation path

The default is:

```text
C:\Program Files (x86)\Steam\steam.exe
```

If Steam is installed elsewhere:

1. Select **3 — Steam Installation Path**.
2. Enter the full path to `steam.exe`, for example `D:\Steam\steam.exe`. Surrounding single or double quotes are accepted. Paths containing spaces, parentheses, and square brackets (for example `D:\Games [SSD]\Steam\steam.exe`) are treated literally.
3. The utility checks that the file exists and is named `steam.exe`.
4. Press Enter to return to the menu.

The scheduler immediately uses the updated path. Enter `D` to restore the default or `B` to return without changing it.

**Path changes last only for the current utility session.** Set the path again after restarting the utility. To change the startup default, edit `$script:steamPath` near the top of `steam_download_scheduler.ps1`.

## Schedule downloads

Only one schedule may be configured or run at a time per Windows user, across utility windows and Windows sessions. Both scheduler options share this restriction. Other windows can still use the main menu and path settings. If a schedule is already open, a second attempt displays a message and returns to the menu after Enter.

The lock is released when scheduling returns to the menu, including cancellation and errors. If its process is terminated, a later attempt can recover the abandoned lock. If the lock cannot be acquired because of a system error, scheduling does not proceed.

### Prepare Steam

1. Open Steam, sign in, and complete any login or update prompts.
2. Queue the games or updates you want to download. Make sure they are eligible to download when Steam opens; manually paused downloads may need intervention.
3. Check that Steam's own download settings will allow downloading during your chosen window.
4. Exit Steam if you want it closed until the scheduled start. The utility does not stop an already-running client while waiting for the start time.
5. Check the Steam path using menu option `3` if necessary.

### Configure the schedule

1. Select **1 — Steam Download Scheduler** to exit Steam at the end and leave Windows running, or **2 — Steam Download Scheduler + Shut Down Windows** to also shut down the computer after Steam exits.
2. Choose the start date: **Today**, **Tomorrow**, or **Enter manually**.
3. For a manual date, use Gregorian `YYYY-MM-DD`, such as `2030-01-15` (an example only; choose a date that is still in the future on your computer). Press `B` in manual entry to remove that sub-step and return to its date choices, keeping earlier selections visible. Invalid input shows an error, then immediately prompts for the date again without an extra Enter acknowledgment.
4. Enter the start time in 24-hour `H:mm` or `HH:mm` format. Press Enter without typing a time to use **02:00 (2 AM)**.
5. Choose the end date and time. Press Enter without typing a time to use **07:00 (7 AM)**.
6. Review the displayed dates and times.
7. Review the notice that Steam will be force closed if graceful shutdown fails. This is automatic for both scheduler options; there is no separate confirmation.
8. If you selected option `2`, review the Windows shutdown notice and save your work. Answer `Y` to **Start scheduler?** to confirm the entire schedule, including Windows shutdown for option `2`. Any other answer cancels.
9. Leave the window open and keep Windows awake.

The defaults are convenience values, not exceptions to validation: selecting Today and accepting 02:00 after 02:00 has passed will ask for another start time. Choose a future time, or use `B` to select Tomorrow. For manual dates and times, use digits such as `0`–`9`.

Setup stays on one continuous page: start date, start time, end date, end time, and confirmation are displayed in order without clearing earlier steps. This applies to Today, Tomorrow, and manual dates in both scheduler modes.

During setup, `B` returns one level. The previous prompt and earlier completed selections are restored; discarded later steps are removed from the view.

| Current prompt | Back returns to |
| --- | --- |
| Manual start/end date | That date's Today/Tomorrow/manual choices |
| Start date | Main menu |
| Start time | Start-date choices |
| End date | Start time |
| End time | End-date choices |

For invalid manual dates, date-menu choices, and time errors, no extra Enter acknowledgment is required and earlier information stays visible. Only `B` navigates backward. If a selected date is already in the past, use `B` to change it, since no time on that date can be valid.

Input errors immediately accept a correction. Separate **Press Enter to return to menu** prompts remain after saving the Steam path, after a schedule finishes, or when scheduling cannot continue (for example a lock error, launch failure, unexpected error, or expired window). These prompts acknowledge a result; they are not required before correcting a date or time.

Only Back at the first start-date step leaves setup. The final `Start scheduler? [Y/N]` prompt still uses `Y` to start and any other answer to cancel.

Dates and times use the computer's local clock and time zone. An overnight schedule needs the correct end date: for **23:00 today → 07:00 tomorrow**, select Tomorrow for the end date.

### Timing rules

- The end must be later than the start.
- The end must also be in the future. An invalid end time (including one at or before the start) shows an error and immediately asks for the end time again, preserving the start information and selected end date.
- The start must be strictly in the future. Invalid formats and past start times show an error and immediately ask for the same time again, preserving the selected date. If the start passes during configuration or confirmation, the utility asks for a new start time without launching Steam or shutting down Windows.
- Immediately before launch, the utility checks the end time again. Once the schedule is confirmed, if the whole window expires while waiting for the start (for example during computer sleep), it skips launching Steam and does not request Windows shutdown.
- After launching Steam, the utility checks for its process every second for up to 60 seconds, bounded by the scheduled end time. If startup is still unconfirmed, it warns and keeps the end action active, including Windows shutdown for option `2` once Steam is confirmed stopped. A missing executable or launch error cancels the schedule.
- Schedule checks and countdowns run approximately once per second. They use the computer's local clock, so clock/time-zone changes can affect timing. Launching Steam at the start does not guarantee that a download begins at that exact moment.
- Schedules are one-time and are not saved across utility restarts.

### Startup and shutdown timing

| Operation | Behavior |
| --- | --- |
| Wait for start/end | Recheck the local clock approximately every second |
| Confirm Steam startup | Poll every second for up to 60 seconds, stopping at the scheduled end |
| Graceful Steam exit | Request `steam.exe -shutdown`, then poll for up to 30 seconds |
| Force-close verification | If needed, force close Steam, then poll for up to another 5 seconds |
| Windows shutdown request | Option `2` only, after confirming Steam is absent; no additional countdown |

Detecting a Steam process does not confirm that login, client updates, or downloads have completed. The scheduled end begins the exit procedure; it is not an exact network-traffic cutoff.

### What happens at the end

The utility requests Steam shutdown using `steam.exe -shutdown` and checks for the Steam process for up to **30 seconds**.

- If Steam exits, the utility reports normal shutdown.
- If Steam remains running after 30 seconds, the utility automatically attempts to force close it, then checks for exit for up to **5 seconds**. Both scheduler options enable this behavior without a separate prompt.
- Shutdown failures are reported; the utility does not claim success while Steam is still detected.

**This applies even if Steam was already running before the schedule.** Save your work and finish gaming before the end time. Force closing can interrupt Steam activity. The end time initiates shutdown; it is not a guarantee that network traffic stops at that exact second.

### Shut down Windows after downloads (option 2)

Here, **Steam shutdown** means exiting the Steam client. **Windows shutdown** means turning off the computer. Menu option `1` only exits Steam; option `2` adds Windows shutdown.

Option `2` uses the same dates, times, validation, and automatic force-close behavior as option `1`. At the end:

1. The utility asks Steam to exit and checks that its process has stopped.
2. If Steam remains running after the force-close attempt, Windows shutdown is skipped.
3. If Steam has exited, the utility checks once more that Steam is not running and requests Windows shutdown with `shutdown.exe /s /t 0`.

Windows shutdown is based on the scheduled end, not download completion. It can be requested even if no download occurred or Steam was already closed, provided the schedule remained active. A missing executable or failed launch cancels scheduling instead.

**There is no extra confirmation or countdown at the end.** Selecting option `2` and confirming the schedule authorizes this shutdown. Save your work before leaving the computer unattended.

The utility does not force other applications to close. Applications with unsaved work or Windows policy may block shutdown. A successful command means Windows accepted the request; it does not prove that the computer powered off. Command failures are displayed in the console.

If the schedule is cancelled, interrupted, or expires before Steam is launched, this option does not request Windows shutdown. Closing the utility window stops its pending actions. If the entire window has already passed before launch, the utility skips both Steam launch and Windows shutdown.

### Sleep, restarts, and cancellation

This utility does not create Windows Task Scheduler tasks, wake the computer, prevent sleep, or resume after a restart. Adjust Windows power settings yourself if needed.

Closing the utility window or pressing Ctrl+C interrupts scheduling. **It does not guarantee Steam shutdown.** If interrupted after Steam starts, close Steam manually when needed. If Windows sleeps during an active schedule, shutdown cannot run until the computer resumes and the utility continues.

## Configuration

Edit the configuration section near the top of `SteamDownloadScheduler/steam_download_scheduler.ps1` before launching:

| Setting | Default | Purpose |
| --- | --- | --- |
| `$script:steamPath` | `C:\Program Files (x86)\Steam\steam.exe` | Initial Steam executable path |

## Troubleshooting

| Problem | What to check |
| --- | --- |
| Steam executable not found | Set the full path using menu option `3`; repeat after restarting the utility. |
| Steam starts but nothing downloads | Check login prompts, paused items, the queue, disk space, and Steam download settings. The utility does not verify downloads. |
| Steam process not detected after launch | The script checks every second for up to 60 seconds, stopping at the scheduled end time. If startup remains unconfirmed after launch, the end action stays active. Inspect Steam for update or login prompts. |
| Start time is rejected | Choose a future start date and time. If the start passes while you configure or confirm the schedule, the utility asks you to choose it again. |
| End time is rejected | Enter a future end time later than the start. The date stays selected; use `B` if you need a different date. |
| Launch skipped after waiting | The entire window expired, for example during computer sleep. Configure a future window. |
| Windows does not shut down with option `2` | Check whether Steam failed to exit, another application blocked shutdown, Windows policy prevented it, or the console reported an error. |
| Steam remains open at the end | Read the shutdown warning; exit Steam manually. Automatic force closing was attempted but may have failed; check the console error. |
| Countdown display fails | Run the batch launcher in a normal interactive Windows console. Redirected output and some embedded consoles may not support cursor positioning. |
| PowerShell execution is blocked | Check Windows or organization policy; the launcher's process-level override cannot bypass every policy. |

The launcher skips PowerShell profiles to keep startup consistent. Screen-clearing failures fall back to drawing without clearing. Unexpected scheduler errors remain visible with their source location until Enter is pressed; include that message when reporting a problem.

## Repository files

```text
README.md
README.fa.md
SteamDownloadScheduler/
  Start Steam Download Scheduler.bat  # Windows launcher
  steam_download_scheduler.ps1      # Interactive utility
```
