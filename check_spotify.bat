@echo off
chcp 65001 >nul
setlocal EnableExtensions EnableDelayedExpansion
title Spotify IP

set "DIR=%~dp0"
set "SPOTIFY_BAT=%~f0"
set "IPS=%DIR%ips.txt"
set "HOSTS=%SystemRoot%\System32\drivers\etc\hosts"
set "WORK=%TEMP%\spotify_ip_%RANDOM%%RANDOM%"
set "HOSTSNEW=%TEMP%\spotify_ip_hosts_new.txt"
set "UPDTMP=%TEMP%\spotify_ip_update"
set "VERFILE=%DIR%version.txt"
set "LOG=%DIR%autocheck.log"
set "MODE=%~1"
set "REPO=mreclick/zapret-spotify-ipfinder"
set "TASKNAME=SpotifyIPAutoCheck"
set "TASKNAME_OLD=SpotifyIPFinder"
set "TASKMON=SpotifyIPMonitor"
set "PENDING_UPDATE=0"
set "UPDATE_ERROR=0"
if not defined MODE set "MODE=menu"

rem ---- фоновая автопроверка пишет вывод в лог ----
if /i "%MODE%"=="autostart" if not defined SPOTIFY_BG_CHILD (
    set "SPOTIFY_BG_CHILD=1"
    >>"%LOG%" echo [%DATE% %TIME%] === Запуск автопроверки ===
    call "%~f0" autostart >>"%LOG%" 2>&1
    exit /b
)
if /i "%MODE%"=="monitor" if not defined SPOTIFY_BG_CHILD (
    set "SPOTIFY_BG_CHILD=1"
    >>"%LOG%" echo [%DATE% %TIME%] === Проверка активного IP ===
    call "%~f0" monitor >>"%LOG%" 2>&1
    exit /b
)

where curl.exe >nul 2>&1 || (
    echo Не найден curl.exe. Нужна Windows 10 или 11.
    if /i not "%MODE%"=="autostart" if /i not "%MODE%"=="monitor" pause
    exit /b 1
)

rem ---- быстрые служебные режимы ----
if /i "%MODE%"=="update" (
    call :check_update
    if "!PENDING_UPDATE!"=="1" (
        call :schedule_update_apply
        echo Обновление загружено. Оно применится автоматически.
    ) else (
        if "!UPDATE_ERROR!"=="1" (
            echo Не удалось проверить обновления.
        ) else (
            echo Установлена последняя версия.
        )
    )
    exit /b
)
if /i "%MODE%"=="apply_hosts" goto :mode_apply_hosts
if /i "%MODE%"=="install" goto :mode_install
if /i "%MODE%"=="uninstall" goto :mode_uninstall
if /i "%MODE%"=="sync_autostart" goto :mode_sync_autostart
if /i "%MODE%"=="monitor" goto :mode_monitor

rem ---- автопроверка в фоне уже идёт от SYSTEM; если запуск вручную без прав ----
if /i "%MODE%"=="autostart" (
    net session >nul 2>&1
    if errorlevel 1 (
        call :run_elevated autostart
        exit /b
    )
)

rem ---- в фоне при старте системы ждём появления сети ----
if /i not "%MODE%"=="autostart" goto :network_ready
set /a NET_TRY=0
:wait_net
curl.exe -sS -o NUL --max-time 5 -H "User-Agent: SpotifyIPFinder" "https://raw.githubusercontent.com/%REPO%/main/ips.txt" >nul 2>&1
if not errorlevel 1 goto :network_ready
set /a NET_TRY+=1
if !NET_TRY! GEQ 12 goto :network_ready
ping -n 16 127.0.0.1 >nul
goto :wait_net
:network_ready

rem ---- главное меню ----
if /i not "%MODE%"=="menu" goto :main_flow
:menu
cls
set "AUTO_STATUS=выключена"
if exist "%DIR%spotify_autocheck.vbs" set "AUTO_STATUS=включена"
if exist "%DIR%spotify_autostart.vbs" set "AUTO_STATUS=включена"
echo ============================================
echo    Spotify IP - поиск и обновление hosts
echo ============================================
echo.
if /i "!AUTO_STATUS!"=="включена" (
    echo   Автопроверка: включена
    echo   Внимание: перед ручным использованием выключите автопроверку пунктом 3.
) else (
    echo   Автопроверка: выключена
)
echo.
echo   1. Проверить IP и обновить hosts
echo   2. Включить/обновить автопроверку (при запуске системы и каждый час)
echo   3. Выключить автопроверку
echo   4. Проверить обновления на GitHub
echo   0. Выход
echo.
set "MENU_CHOICE="
set /p "MENU_CHOICE=Ваш выбор [1]: "
if not defined MENU_CHOICE set "MENU_CHOICE=1"
if "%MENU_CHOICE%"=="1" goto :menu_run
if "%MENU_CHOICE%"=="2" goto :menu_enable
if "%MENU_CHOICE%"=="3" goto :menu_disable
if "%MENU_CHOICE%"=="4" goto :menu_update
if "%MENU_CHOICE%"=="0" exit /b
goto :menu

:menu_run
set "MODE=run"
goto :main_flow

:menu_enable
call :run_elevated install
if errorlevel 1 (
    echo Не удалось включить автопроверку или запрос прав администратора отменён.
) else (
    echo Автопроверка включена: проверка при запуске системы и каждый час от имени SYSTEM.
    echo Перед ручным использованием выключите автопроверку пунктом 3.
)
echo.
pause
goto :menu

:menu_disable
call :run_elevated uninstall
if errorlevel 1 (
    echo Не удалось выключить автопроверку или запрос прав администратора отменён.
) else (
    echo Автопроверка выключена.
)
echo.
pause
goto :menu

:menu_update
call :check_update
if "!PENDING_UPDATE!"=="1" (
    call :schedule_update_apply
    echo Обновление загружено. Скрипт закроется и применит его автоматически.
    ping -n 3 127.0.0.1 >nul
    exit /b
)
if "!UPDATE_ERROR!"=="1" (
    echo Не удалось проверить обновления.
) else (
    echo Установлена последняя версия.
)
echo.
pause
goto :menu

:main_flow
if /i "%MODE%"=="run" (
    if exist "%DIR%spotify_autocheck.vbs" (
        echo Внимание: автопроверка включена. Перед ручным использованием выключите её пунктом 3.
        echo.
    )
    if exist "%DIR%spotify_autostart.vbs" (
        echo Внимание: автопроверка включена. Перед ручным использованием выключите её пунктом 3.
        echo.
    )
)
if exist "%WORK%" rd /s /q "%WORK%" >nul 2>&1
mkdir "%WORK%" >nul 2>&1
if not exist "%IPS%" type nul > "%IPS%"

rem ---- автообновление с GitHub ----
call :check_update

rem ---- в автопроверке ждём процесс запрета (winws/zapret), без него IP не проверятся ----
if /i "%MODE%"=="autostart" call :wait_for_zapret

echo ============================================
echo    Spotify IP - поиск и обновление hosts
echo ============================================
echo.

rem ---------- домены и ожидаемые ответы ----------
> "%WORK%\domains.txt" echo spotify.com;/;301,302,303,307,308
>>"%WORK%\domains.txt" echo www.spotify.com;/;301,302,303,307,308
>>"%WORK%\domains.txt" echo api.spotify.com;/v1/me;401
>>"%WORK%\domains.txt" echo login5.spotify.com;/;404
>>"%WORK%\domains.txt" echo encore.scdn.co;/;200,403
>>"%WORK%\domains.txt" echo gew1-spclient.spotify.com;/metadata/4/track/3n3Ppam7vgaVa1iaRUc9Lp;401
>>"%WORK%\domains.txt" echo spclient.wg.spotify.com;/metadata/4/track/3n3Ppam7vgaVa1iaRUc9Lp;401
>>"%WORK%\domains.txt" echo api-partner.spotify.com;/pathfinder/v1/query;401
>>"%WORK%\domains.txt" echo aet.spotify.com;/;404
>>"%WORK%\domains.txt" echo accounts.spotify.com;/login;200,307
>>"%WORK%\domains.txt" echo open.spotify.com;/;200
>>"%WORK%\domains.txt" echo accounts.scdn.co;/;200,403
>>"%WORK%\domains.txt" echo gew1-dealer.spotify.com;/;401
>>"%WORK%\domains.txt" echo www-growth.scdn.co;/;200,403
>>"%WORK%\domains.txt" echo scdn.co;/;200,403
>>"%WORK%\domains.txt" echo www.scdn.co;/;200,403
>>"%WORK%\domains.txt" echo i.scdn.co;/image/ab67616d00001e02ff9ca10b55ce82ae553c8228;200

rem ---------- резерв из ips.txt ----------
type nul > "%WORK%\raw.txt"
for /f "usebackq tokens=1 delims= " %%A in ("%IPS%") do >>"%WORK%\raw.txt" echo %%A

rem ---------- IP из интернет-списков ----------
echo Загрузка списков...
> "%WORK%\online.txt" (
    for %%U in (
        "https://raw.githubusercontent.com/ImMALWARE/dns.malw.link/master/hosts"
        "https://raw.githubusercontent.com/Internet-Helper/GeoHideDNS/main/hosts/hosts"
        "https://raw.githubusercontent.com/Internet-Helper/GeoHideDNS/main/hosts/eu/hosts"
        "https://raw.githubusercontent.com/Internet-Helper/GeoHideDNS/main/hosts/us/hosts"
        "https://raw.githubusercontent.com/StressOzz/Zapret-Manager/main/files/GeoHide_hosts_EU"
        "https://raw.githubusercontent.com/StressOzz/Zapret-Manager/main/files/GeoHide_hosts_RU"
        "https://raw.githubusercontent.com/StressOzz/Zapret-Manager/main/files/GeoHide_hosts_US"
    ) do (
        for /f "usebackq tokens=1 delims= " %%A in (`curl.exe -sS -L --max-time 10 "%%~U" 2^>nul ^| findstr /i /c:"spotify.com" /c:"scdn.co" /c:"spotifycdn"`) do (
            echo %%A
        )
    )
)
type "%WORK%\online.txt" >> "%WORK%\raw.txt"

rem ---------- убираем мусор и повторы ----------
type nul > "%WORK%\candidates.txt"
set /a COUNT=0
for /f "usebackq delims=" %%A in ("%WORK%\raw.txt") do (
    echo(%%A|findstr /r "^[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*$" >nul 2>&1
    if not errorlevel 1 (
        echo(%%A|findstr /r "^0\. ^10\. ^127\. ^169\.254\. ^192\.168\." >nul 2>&1
        if errorlevel 1 (
            findstr /x /c:"%%A" "%WORK%\candidates.txt" >nul 2>&1 || (
                >>"%WORK%\candidates.txt" echo %%A
                set /a COUNT+=1
            )
        )
    )
)

if !COUNT!==0 (
    echo.
    echo Не удалось получить IP.
    echo Проверьте интернет или добавьте IP в ips.txt
    goto :done
)
echo Найдено адресов: !COUNT!
echo.

rem ---------- шаг 1: open.spotify.com ----------
echo Проверяю open.spotify.com...
type nul > "%WORK%\alive.txt"
set /a ALIVE=0
for /f "usebackq delims=" %%I in ("%WORK%\candidates.txt") do (
    set "CODE=000"
    for /f "usebackq delims=" %%C in (`curl.exe -sS -o NUL --connect-timeout 4 --max-time 8 --resolve "open.spotify.com:443:%%I" -w "%%{http_code}" "https://open.spotify.com/" 2^>nul`) do set "CODE=%%C"
    if "!CODE!"=="200" (
        >>"%WORK%\alive.txt" echo %%I
        set /a ALIVE+=1
        echo   [+] %%I
    ) else (
        echo   [-] %%I  !CODE!
    )
)

if !ALIVE!==0 (
    echo.
    echo Ни один IP не открыл open.spotify.com.
    echo Проверьте интернет или добавьте рабочие IP в ips.txt
    goto :done
)
echo.

rem ---------- шаг 2: полная проверка всех живых IP ----------
echo Полная проверка всех найденных IP...
type nul > "%WORK%\all_results.txt"
type nul > "%WORK%\working_raw.txt"
for /f "usebackq delims=" %%I in ("%WORK%\alive.txt") do (
    echo.
    echo Проверяю %%I
    call :full_test "%%I"
)

rem ---------- сортировка рабочих: больше доменов, меньше пинг ----------
set "HAS_WORKING=0"
for %%A in ("%WORK%\working_raw.txt") do if not %%~zA==0 set "HAS_WORKING=1"

if "!HAS_WORKING!"=="1" (
    type nul > "%WORK%\working_key.txt"
    for /f "usebackq tokens=1-3 delims=;" %%a in ("%WORK%\working_raw.txt") do (
        set /a K=100-%%b
        if !K! LSS 100 set "K=0!K!"
        set "P=00000%%c"
        set "P=!P:~-5!"
        >>"%WORK%\working_key.txt" echo !K!;!P!;%%a;%%b;%%c
    )
    sort "%WORK%\working_key.txt" > "%WORK%\working.txt"
)

rem ---------- results.txt: все проверенные IP ----------
> "%DIR%results.txt" (
    echo Spotify IP - %DATE% %TIME%
    echo.
    echo Все проверенные IP:
    for /f "usebackq tokens=1-3 delims=;" %%a in ("%WORK%\all_results.txt") do (
        if %%b GEQ 9 (
            echo %%a - %%b/17 - пинг %%c мс - РАБОТАЕТ
        ) else (
            echo %%a - %%b/17 - пинг %%c мс - не подходит
        )
    )
    echo.
    if "!HAS_WORKING!"=="1" (
        echo Рабочие IP:
        for /f "usebackq tokens=3-5 delims=;" %%a in ("%WORK%\working.txt") do echo %%a - %%b/17 - пинг %%c мс
    ) else (
        echo Рабочие IP не найдены.
    )
)

if "!HAS_WORKING!"=="0" (
    echo.
    echo Подходящий IP не найден.
    echo Проверьте интернет или добавьте рабочие IP в ips.txt
    goto :done
)

rem ---------- меню выбора ----------
set /a N=0
set "W_FIRST="
> "%WORK%\menu.txt" (
    for /f "usebackq tokens=3-5 delims=;" %%a in ("%WORK%\working.txt") do (
        set /a N+=1
        if !N!==1 set "W_FIRST=%%a"
        echo !N!;%%a;%%b;%%c
    )
)

echo.
echo ============================================
echo  Рабочие IP:
for /f "usebackq tokens=1-4 delims=;" %%a in ("%WORK%\menu.txt") do echo   %%a. %%b - %%c/17 доменов - пинг %%d мс
echo ============================================
echo.

if /i "%MODE%"=="check" (
    echo Режим проверки: hosts не изменён.
    goto :done
)

rem ---------- все рабочие IP дописываем в ips.txt ----------
rem пересобираем файл, чтобы у каждой строки был перевод строки
type nul > "%WORK%\ips_new.txt"
for /f "usebackq delims=" %%L in ("%IPS%") do >>"%WORK%\ips_new.txt" echo %%L
type nul > "%WORK%\existing.txt"
for /f "usebackq tokens=1 delims= " %%A in ("%WORK%\ips_new.txt") do >>"%WORK%\existing.txt" echo %%A
for /f "usebackq tokens=1-3 delims=;" %%a in ("%WORK%\working_raw.txt") do (
    findstr /x /c:"%%a" "%WORK%\existing.txt" >nul 2>&1 || (
        >>"%WORK%\ips_new.txt" echo %%a
        >>"%WORK%\existing.txt" echo %%a
    )
)
attrib -r "%IPS%" >nul 2>&1
copy /y "%WORK%\ips_new.txt" "%IPS%" >nul
echo.
echo ips.txt: все рабочие IP добавлены.

if /i not "%MODE%"=="autostart" goto :ask_choice
set "CHOICE=1"
echo Автопроверка: автоматически выбран лучший IP.
goto :apply_choice

:ask_choice
set "CHOICE="
set /p "CHOICE=Выберите номер IP для hosts [1]: "
if "!CHOICE!"=="" set "CHOICE=1"
echo !CHOICE!|findstr /r "^[1-9][0-9]*$" >nul 2>&1 || set "CHOICE=1"
if !CHOICE! GTR !N! set "CHOICE=1"

:apply_choice
set "SEL_IP="
for /f "usebackq tokens=1-4 delims=;" %%a in ("%WORK%\menu.txt") do (
    if "%%a"=="!CHOICE!" (
        set "SEL_IP=%%b"
        set "SEL_PASS=%%c"
        set "SEL_PING=%%d"
    )
)
if "!SEL_IP!"=="" set "SEL_IP=!W_FIRST!"

set "SAFE=!SEL_IP:.=_!"
set "PASSFILE=%WORK%\pass_!SAFE!.txt"

echo.
echo Выбран IP: !SEL_IP! - !SEL_PASS!/17 доменов - пинг !SEL_PING! мс

rem ---------- обновляем hosts (сам скрипт остаётся в обычном cmd, права нужны только для записи) ----------
findstr /i /v /c:"spotify.com" /c:"scdn.co" /c:"spotifycdn" "%HOSTS%" > "%HOSTSNEW%" 2>nul
if not exist "%HOSTSNEW%" type nul > "%HOSTSNEW%"
for /f "usebackq delims=" %%D in ("!PASSFILE!") do >>"%HOSTSNEW%" echo !SEL_IP! %%D

call :run_elevated apply_hosts
if errorlevel 1 (
    echo hosts: ошибка записи или запрос прав администратора отменён.
) else (
    > "%DIR%active_ip.txt" echo !SEL_IP!
    echo hosts: обновлён.
    echo DNS кэш сброшен.
)
echo.
echo Готово. Перезапустите Spotify, если он открыт.
goto :done

rem ============================================================
rem  Полная проверка одного IP
rem ============================================================
:full_test
set "TEST_IP=%~1"
set "SAFE=!TEST_IP:.=_!"
type nul > "%WORK%\pass_!SAFE!.txt"
set /a PASS=0
for /f "usebackq delims=" %%L in ("%WORK%\domains.txt") do (
    for /f "tokens=1-3 delims=;" %%a in ("%%L") do (
        set "CODE=000"
        for /f "usebackq delims=" %%C in (`curl.exe -sS -o NUL --connect-timeout 4 --max-time 8 --resolve "%%a:443:!TEST_IP!" -w "%%{http_code}" "https://%%a%%b" 2^>nul`) do set "CODE=%%C"
        echo ,%%c,|findstr /c:",!CODE!," >nul 2>&1
        if not errorlevel 1 (
            >>"%WORK%\pass_!SAFE!.txt" echo %%a
            set /a PASS+=1
            echo   [+] %%a
        ) else (
            echo   [-] %%a  !CODE!
        )
    )
)
call :get_ping "!TEST_IP!"
>>"%WORK%\all_results.txt" echo !TEST_IP!;!PASS!;!PING!
if !PASS! GEQ 9 (
    >>"%WORK%\working_raw.txt" echo !TEST_IP!;!PASS!;!PING!
)
exit /b

rem ============================================================
rem  Пинг через TCP-подключение, в миллисекундах
rem ============================================================
:get_ping
set "PING=0"
set "TT="
for /f "usebackq delims=" %%C in (`curl.exe -sS -o NUL --connect-timeout 4 --max-time 8 --resolve "open.spotify.com:443:%~1" -w "%%{time_connect}" "https://open.spotify.com/" 2^>nul`) do set "TT=%%C"
if not "!TT!"=="" (
    for /f "tokens=1,2 delims=." %%x in ("!TT!") do (
        set "SEC=%%x"
        set "MS=%%y000"
        set "MS=!MS:~0,3!"
        set /a PING=SEC*1000 + 1!MS! - 1000
    )
)
exit /b

rem ============================================================
rem  Завершение
rem ============================================================
:done
rd /s /q "%WORK%" >nul 2>&1
if exist "%HOSTSNEW%" del /q "%HOSTSNEW%" >nul 2>&1
echo.
if /i "%MODE%"=="autostart" (
    if "!PENDING_UPDATE!"=="1" call :schedule_update_apply
    exit /b
)
pause
if "!PENDING_UPDATE!"=="1" call :schedule_update_apply
exit /b

rem ============================================================
rem  Служебные режимы, которым нужны права администратора
rem  (запускаются отдельным скрытым процессом, обычный cmd не меняется)
rem ============================================================
:run_elevated
set "SPOTIFY_ARG=%~1"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$q=[char]34; $a=$q+$q+$env:SPOTIFY_BAT+$q+' '+$env:SPOTIFY_ARG+$q; $p=Start-Process -FilePath 'cmd.exe' -ArgumentList '/c',$a -Verb RunAs -WindowStyle Hidden -Wait -PassThru; exit $p.ExitCode" >nul 2>&1
exit /b %errorlevel%

:mode_apply_hosts
net session >nul 2>&1
if errorlevel 1 exit /b 2
if not exist "%HOSTSNEW%" exit /b 2
copy /y "%HOSTS%" "%DIR%hosts.backup" >nul 2>&1
attrib -r "%HOSTS%" >nul 2>&1
copy /y "%HOSTSNEW%" "%HOSTS%" >nul
if errorlevel 1 exit /b 1
ipconfig /flushdns >nul 2>&1
exit /b 0

:mode_install
net session >nul 2>&1
if not errorlevel 1 goto :mode_install_admin
call :run_elevated install
exit /b %errorlevel%
:mode_install_admin
call :install_autostart
if errorlevel 1 exit /b 1
echo Автопроверка включена.
exit /b 0

:mode_uninstall
net session >nul 2>&1
if not errorlevel 1 goto :mode_uninstall_admin
call :run_elevated uninstall
exit /b %errorlevel%
:mode_uninstall_admin
call :remove_autostart
echo Автопроверка выключена.
exit /b 0

:mode_sync_autostart
net session >nul 2>&1
if not errorlevel 1 goto :mode_sync_admin
call :run_elevated sync_autostart
exit /b %errorlevel%
:mode_sync_admin
call :sync_autostart
exit /b 0

rem ============================================================
rem  Автопроверка (плановые задачи от SYSTEM, скрыто в фоне)
rem ============================================================
:write_autostart_vbs
set "VBS=%DIR%spotify_autocheck.vbs"
> "%VBS%" echo Set sh = CreateObject^("WScript.Shell"^)
>>"%VBS%" echo If WScript.Arguments.Count ^>= 1 Then
>>"%VBS%" echo   cmd = "cmd.exe /c " ^& Chr^(34^) ^& Chr^(34^) ^& WScript.Arguments^(0^) ^& Chr^(34^)
>>"%VBS%" echo   If WScript.Arguments.Count ^>= 2 Then cmd = cmd ^& " " ^& WScript.Arguments^(1^)
>>"%VBS%" echo   cmd = cmd ^& Chr^(34^)
>>"%VBS%" echo   sh.Run cmd, 0, False
>>"%VBS%" echo End If
exit /b 0

:install_autostart
net session >nul 2>&1
if errorlevel 1 exit /b 1
call :write_autostart_vbs
set "SPOTIFY_VBS=%DIR%spotify_autocheck.vbs"
set "SPOTIFY_BAT=%DIR%check_spotify.bat"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; try { $q=[char]34; $bat=$env:SPOTIFY_BAT; $vbs=$env:SPOTIFY_VBS; $p=New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest; $s=New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 24); $a1=New-ScheduledTaskAction -Execute 'wscript.exe' -Argument ($q+$vbs+$q+' '+$q+$bat+$q+' autostart'); Register-ScheduledTask -TaskName 'SpotifyIPAutoCheck' -Action $a1 -Trigger (New-ScheduledTaskTrigger -AtStartup) -Principal $p -Settings $s -Force | Out-Null; $a2=New-ScheduledTaskAction -Execute 'wscript.exe' -Argument ($q+$vbs+$q+' '+$q+$bat+$q+' monitor'); Register-ScheduledTask -TaskName 'SpotifyIPMonitor' -Action $a2 -Trigger (New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Hours 1) -RepetitionDuration (New-TimeSpan -Days 3650)) -Principal $p -Settings $s -Force | Out-Null } catch { exit 1 }" >nul 2>&1
if errorlevel 1 exit /b 1
schtasks /Delete /TN "%TASKNAME_OLD%" /F >nul 2>&1
if exist "%DIR%spotify_autostart.vbs" del /q "%DIR%spotify_autostart.vbs" >nul 2>&1
exit /b 0

:remove_autostart
schtasks /Delete /TN "%TASKNAME%" /F >nul 2>&1
schtasks /Delete /TN "%TASKMON%" /F >nul 2>&1
schtasks /Delete /TN "%TASKNAME_OLD%" /F >nul 2>&1
if exist "%DIR%spotify_autocheck.vbs" del /q "%DIR%spotify_autocheck.vbs" >nul 2>&1
if exist "%DIR%spotify_autostart.vbs" del /q "%DIR%spotify_autostart.vbs" >nul 2>&1
exit /b 0

:sync_autostart
call :install_autostart
exit /b 0

rem ============================================================
rem  Ежечасная проверка IP из hosts; если не отвечает — новая проверка
rem ============================================================
:get_active_ip
set "ACTIVE_IP="
if exist "%DIR%active_ip.txt" set /p ACTIVE_IP=<"%DIR%active_ip.txt"
if defined ACTIVE_IP set "ACTIVE_IP=!ACTIVE_IP: =!"
if defined ACTIVE_IP exit /b 0
for /f "usebackq tokens=1" %%A in (`findstr /i /r /c:"^[0-9][0-9.]* .*spotify.com" /c:"^[0-9][0-9.]* .*scdn.co" /c:"^[0-9][0-9.]* .*spotifycdn" "%HOSTS%" 2^>nul`) do if not defined ACTIVE_IP set "ACTIVE_IP=%%A"
exit /b 0

:mode_monitor
curl.exe -sS -o NUL --max-time 5 -H "User-Agent: SpotifyIPFinder" "https://raw.githubusercontent.com/%REPO%/main/ips.txt" >nul 2>&1
if errorlevel 1 (
    echo [%DATE% %TIME%] Нет сети, проверка активного IP пропущена.
    exit /b 0
)
tasklist /FO CSV /NH 2>nul | findstr /i /r /c:"winws" /c:"zapret" >nul 2>&1
if errorlevel 1 (
    echo [%DATE% %TIME%] Процесс запрета не запущен, проверка активного IP пропущена.
    exit /b 0
)
call :get_active_ip
if not defined ACTIVE_IP (
    echo [%DATE% %TIME%] Активный IP не найден, запускаю новую проверку...
    call "%~f0" autostart
    exit /b 0
)
echo [%DATE% %TIME%] Проверяю активный IP !ACTIVE_IP!...
set "CODE=000"
for /f "usebackq delims=" %%C in (`curl.exe -sS -o NUL --connect-timeout 4 --max-time 8 --resolve "open.spotify.com:443:!ACTIVE_IP!" -w "%%{http_code}" "https://open.spotify.com/" 2^>nul`) do set "CODE=%%C"
if "!CODE!"=="200" (
    echo Активный IP !ACTIVE_IP! отвечает.
    exit /b 0
)
echo Активный IP !ACTIVE_IP! не отвечает, код !CODE!. Запускаю новую проверку в фоне...
call "%~f0" autostart
exit /b 0

rem ============================================================
rem  Ожидание процесса запрета (winws.exe / zapret)
rem ============================================================
:wait_for_zapret
echo Ожидание процесса запрета (winws.exe)...
set /a ZAP_TRY=0
:wait_zapret_loop
tasklist /FO CSV /NH 2>nul | findstr /i /r /c:"winws" /c:"zapret" >nul 2>&1
if not errorlevel 1 goto :zapret_ready
set /a ZAP_TRY+=1
if !ZAP_TRY! EQU 1 echo Процесс запрета не найден. Жду...
if !ZAP_TRY! GEQ 6 (
    set /a ZAP_TRY=0
    echo [%TIME%] Всё ещё жду процесс запрета...
)
ping -n 11 127.0.0.1 >nul
goto :wait_zapret_loop
:zapret_ready
ping -n 6 127.0.0.1 >nul
echo Процесс запрета найден.
exit /b 0

rem ============================================================
rem  Автообновление с GitHub (по последнему коммиту main)
rem ============================================================
:check_update
set "UPDATE_ERROR=0"
if "%SPOTIFY_SKIP_UPDATE%"=="1" exit /b 0
if exist "%UPDTMP%" rd /s /q "%UPDTMP%" >nul 2>&1
mkdir "%UPDTMP%" >nul 2>&1
set "COMMIT_JSON=%UPDTMP%\commit.json"
curl.exe -fsSL --max-time 15 -H "User-Agent: SpotifyIPFinder" -o "%UPDTMP%\commit.json" "https://api.github.com/repos/%REPO%/commits/main" >nul 2>&1
if errorlevel 1 (
    set "UPDATE_ERROR=1"
    exit /b 0
)
set "REMOTE_SHA="
for /f "usebackq delims=" %%S in (`powershell -NoProfile -Command "try { (ConvertFrom-Json -InputObject (Get-Content -Raw -LiteralPath $env:COMMIT_JSON)).sha } catch { }"`) do set "REMOTE_SHA=%%S"
if defined REMOTE_SHA set "REMOTE_SHA=!REMOTE_SHA: =!"
if not defined REMOTE_SHA (
    set "UPDATE_ERROR=1"
    exit /b 0
)
set "LOCAL_SHA="
if exist "%VERFILE%" set /p LOCAL_SHA=<"%VERFILE%"
if defined LOCAL_SHA set "LOCAL_SHA=!LOCAL_SHA: =!"
if /i "!LOCAL_SHA!"=="!REMOTE_SHA!" exit /b 0

curl.exe -fsSL --max-time 30 -H "User-Agent: SpotifyIPFinder" -o "%UPDTMP%\check_spotify.bat" "https://raw.githubusercontent.com/%REPO%/!REMOTE_SHA!/check_spotify.bat" >nul 2>&1
if errorlevel 1 (
    set "UPDATE_ERROR=1"
    exit /b 0
)
if not exist "%UPDTMP%\check_spotify.bat" (
    set "UPDATE_ERROR=1"
    exit /b 0
)
findstr /b /c:"@echo off" "%UPDTMP%\check_spotify.bat" >nul 2>&1
if errorlevel 1 (
    set "UPDATE_ERROR=1"
    exit /b 0
)
for %%A in ("%UPDTMP%\check_spotify.bat") do if %%~zA LSS 500 (
    set "UPDATE_ERROR=1"
    exit /b 0
)

set "DIFF_BAT=0"
fc /b "%UPDTMP%\check_spotify.bat" "%DIR%check_spotify.bat" >nul 2>&1
if errorlevel 1 set "DIFF_BAT=1"
if "!DIFF_BAT!"=="0" del /q "%UPDTMP%\check_spotify.bat" >nul 2>&1

set "HAVE_NEW_IPS=0"
curl.exe -fsSL --max-time 30 -H "User-Agent: SpotifyIPFinder" -o "%UPDTMP%\ips.txt" "https://raw.githubusercontent.com/%REPO%/!REMOTE_SHA!/ips.txt" >nul 2>&1
if not errorlevel 1 if exist "%UPDTMP%\ips.txt" (
    fc /b "%UPDTMP%\ips.txt" "%DIR%ips.txt" >nul 2>&1
    if errorlevel 1 set "HAVE_NEW_IPS=1"
)
if "!HAVE_NEW_IPS!"=="0" if exist "%UPDTMP%\ips.txt" del /q "%UPDTMP%\ips.txt" >nul 2>&1

> "%UPDTMP%\version.txt" echo !REMOTE_SHA!
del /q "%UPDTMP%\commit.json" >nul 2>&1
set "PENDING_UPDATE=1"
echo Найдено обновление на GitHub: !REMOTE_SHA!
if "!DIFF_BAT!"=="0" if "!HAVE_NEW_IPS!"=="0" echo Файлы уже актуальны, обновляю версию и автопроверку.
exit /b 0

:schedule_update_apply
if not exist "%UPDTMP%" exit /b 0
set "APPLYCMD=%TEMP%\spotify_ip_apply.cmd"
set "APPLYVBS=%TEMP%\spotify_ip_apply.vbs"
> "%APPLYCMD%" echo @echo off
>>"%APPLYCMD%" echo ping -n 6 127.0.0.1 ^>nul
>>"%APPLYCMD%" echo set /a T=0
>>"%APPLYCMD%" echo :try_bat
>>"%APPLYCMD%" echo if not exist "%UPDTMP%\check_spotify.bat" goto :skip_bat
>>"%APPLYCMD%" echo move /y "%UPDTMP%\check_spotify.bat" "%DIR%check_spotify.bat" ^>nul 2^>^&1
>>"%APPLYCMD%" echo if not errorlevel 1 goto :skip_bat
>>"%APPLYCMD%" echo set /a T+=1
>>"%APPLYCMD%" echo if %%T%% GEQ 15 goto :skip_bat
>>"%APPLYCMD%" echo ping -n 2 127.0.0.1 ^>nul
>>"%APPLYCMD%" echo goto :try_bat
>>"%APPLYCMD%" echo :skip_bat
>>"%APPLYCMD%" echo if exist "%UPDTMP%\ips.txt" move /y "%UPDTMP%\ips.txt" "%DIR%ips.txt" ^>nul 2^>^&1
>>"%APPLYCMD%" echo if exist "%UPDTMP%\version.txt" move /y "%UPDTMP%\version.txt" "%DIR%version.txt" ^>nul 2^>^&1
>>"%APPLYCMD%" echo if exist "%DIR%spotify_autocheck.vbs" start "" /b wscript.exe "%DIR%spotify_autocheck.vbs" "%DIR%check_spotify.bat" sync_autostart
>>"%APPLYCMD%" echo if not exist "%DIR%spotify_autocheck.vbs" if exist "%DIR%spotify_autostart.vbs" start "" /b wscript.exe "%DIR%spotify_autostart.vbs" "%DIR%check_spotify.bat" sync_autostart
>>"%APPLYCMD%" echo rd /s /q "%UPDTMP%" ^>nul 2^>^&1
>>"%APPLYCMD%" echo del /q "%APPLYVBS%" ^>nul 2^>^&1
>>"%APPLYCMD%" echo del /q "%APPLYCMD%" ^>nul 2^>^&1
> "%APPLYVBS%" echo Set sh = CreateObject^("WScript.Shell"^)
>>"%APPLYVBS%" echo sh.Run "cmd.exe /c ""%APPLYCMD%""", 0, False
start "" /b wscript.exe "%APPLYVBS%"
exit /b 0
