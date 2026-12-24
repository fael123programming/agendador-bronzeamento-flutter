# Execute na raiz do projeto, em um emulador de teste dedicado.
param([string]$Device = 'emulator-5574', [string]$Adb = 'adb')
$ErrorActionPreference = 'Stop'
if ($Device -notmatch '^emulator-[0-9]+$') { throw 'Use um emulador de teste.' }
$package = 'com.example.agendador_bronzeamento'
function Invoke-TestDevice {
    & $Adb -s $Device @args
    if ($LASTEXITCODE -ne 0) { throw "Falha no adb ($args)" }
}
$avd = Invoke-TestDevice emu avd name
if ($avd -notcontains 'FabiBronzeTest') { throw 'Use um AVD dedicado chamado FabiBronzeTest.' }
if (-not (Invoke-TestDevice shell pm list packages $package)) {
    flutter --no-version-check build apk --debug --no-pub --target-platform android-x64 -t integration_test/alarms_test.dart
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao compilar o teste.' }
    Invoke-TestDevice install -r build/app/outputs/flutter-apk/app-debug.apk
}
Invoke-TestDevice shell pm grant $package android.permission.POST_NOTIFICATIONS
Invoke-TestDevice shell appops set $package SCHEDULE_EXACT_ALARM allow
Invoke-TestDevice shell input keyevent KEYCODE_WAKEUP
Invoke-TestDevice shell wm dismiss-keyguard
$verified = $false
$deep = Invoke-TestDevice shell dumpsys deviceidle enabled deep
$light = Invoke-TestDevice shell dumpsys deviceidle enabled light
$minimum = Invoke-TestDevice shell device_config get device_idle min_time_to_alarm
$fuzz = @{}
foreach ($key in 'min_device_idle_fuzz','max_device_idle_fuzz') {
    $fuzz[$key] = Invoke-TestDevice shell device_config get alarm_manager $key
}
try {
    Invoke-TestDevice shell dumpsys deviceidle enable all
    # O Android 15 evita o repouso profundo se o próximo alarme estiver a menos de uma hora.
    Invoke-TestDevice shell device_config put device_idle min_time_to_alarm 0
    # Antecipe a saída do Doze em 1 a 2 segundos em vez de 2 a 15 minutos.
    Invoke-TestDevice shell device_config put alarm_manager min_device_idle_fuzz 1000
    Invoke-TestDevice shell device_config put alarm_manager max_device_idle_fuzz 2000
    flutter --no-version-check test integration_test/alarms_test.dart -d $Device --no-pub -r expanded | ForEach-Object {
        Write-Output $_
        if ($_ -match 'FABIBRONZE_ARMED') {
            $clock = [Diagnostics.Stopwatch]::StartNew()
            Invoke-TestDevice shell dumpsys battery unplug
            Invoke-TestDevice shell input keyevent KEYCODE_SLEEP
            Start-Sleep -Seconds 1
            Invoke-TestDevice shell dumpsys deviceidle force-idle
            Start-Sleep -Seconds 4
            $state = Invoke-TestDevice shell dumpsys deviceidle get deep
            Write-Output "Doze: $state"
            if ($state -ne 'IDLE') { throw 'O emulador não entrou em Doze.' }
            Start-Sleep -Milliseconds ([Math]::Max(0, 16000 - [int]$clock.ElapsedMilliseconds))
            $first = (Invoke-TestDevice shell dumpsys notification) -match "NotificationRecord\(.*pkg=$package "
            if (-not ($first -match 'id=200005 ') -or ($first -match 'id=200009 ')) { throw 'O primeiro alarme chegou fora de hora.' }
            Start-Sleep -Milliseconds ([Math]::Max(0, 21000 - [int]$clock.ElapsedMilliseconds))
            $power = Invoke-TestDevice shell dumpsys power
            if (-not ($power -match 'mWakefulness=Asleep|mWakefulness=Dozing')) { throw 'A tela não está em suspensão.' }
            $records = (Invoke-TestDevice shell dumpsys notification) -match "NotificationRecord\(.*pkg=$package "
            $records | Select-Object -First 4
            foreach ($id in 200005,200009) {
                if (-not ($records -match "id=$id ")) { throw "Alerta $id ausente com a tela apagada." }
            }
            if ($records -match 'id=200013 ') { throw 'O alarme cancelado disparou.' }
            $verified = $true
            Invoke-TestDevice shell dumpsys deviceidle unforce
            Invoke-TestDevice shell input keyevent KEYCODE_WAKEUP
            Invoke-TestDevice shell wm dismiss-keyguard
        }
    }
    if ($LASTEXITCODE -ne 0 -or -not $verified) { throw 'O teste de suspensão não passou.' }
} finally {
    Invoke-TestDevice shell dumpsys deviceidle unforce
    if ($deep -eq '0') { Invoke-TestDevice shell dumpsys deviceidle disable deep }
    if ($light -eq '0') { Invoke-TestDevice shell dumpsys deviceidle disable light }
    foreach ($key in 'max_device_idle_fuzz','min_device_idle_fuzz') {
        if ($fuzz[$key] -eq 'null') {
            Invoke-TestDevice shell device_config delete alarm_manager $key
        } else {
            Invoke-TestDevice shell device_config put alarm_manager $key $fuzz[$key]
        }
    }
    if ($minimum -eq 'null') {
        Invoke-TestDevice shell device_config delete device_idle min_time_to_alarm
    } else {
        Invoke-TestDevice shell device_config put device_idle min_time_to_alarm $minimum
    }
    Invoke-TestDevice shell dumpsys battery reset
    Invoke-TestDevice shell input keyevent KEYCODE_WAKEUP
    Invoke-TestDevice shell wm dismiss-keyguard
}
