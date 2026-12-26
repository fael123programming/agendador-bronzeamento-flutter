# Execute na raiz do projeto, em um emulador de teste dedicado.
param([string]$Device = 'emulator-5574', [string]$Adb = 'adb')
$ErrorActionPreference = 'Stop'
if ($Device -notmatch '^emulator-[0-9]+$') { throw 'Use um emulador de teste.' }
$package = 'com.example.agendador_bronzeamento'
function Invoke-TestDevice {
    & $Adb -s $Device @args
    if ($LASTEXITCODE -ne 0) { throw "Falha no adb ($args)" }
}
function Wait-DeviceDeadline([long]$Deadline) {
    # O relógio do AVD pode avançar mais devagar que o do host durante o Doze.
    $timeout = [Diagnostics.Stopwatch]::StartNew()
    do {
        $remaining = $Deadline - [long](Invoke-TestDevice shell date '+%s%3N')
        if ($remaining -le 0) { return }
        if ($timeout.Elapsed.TotalSeconds -gt 60) { throw 'Relógio do emulador não avançou.' }
        Start-Sleep -Milliseconds ([Math]::Min(1000, [int]$remaining))
    } while ($true)
}
$avd = Invoke-TestDevice emu avd name
if ($avd -notcontains 'FabiBronzeTest') { throw 'Use um AVD dedicado chamado FabiBronzeTest.' }
flutter --no-version-check build apk --debug --target-platform android-x64 -t integration_test/alarms_test.dart
if ($LASTEXITCODE -ne 0) { throw 'Falha ao compilar o teste.' }
Invoke-TestDevice install -r build/app/outputs/flutter-apk/app-debug.apk
Invoke-TestDevice shell pm grant $package android.permission.POST_NOTIFICATIONS
Invoke-TestDevice shell appops set $package SCHEDULE_EXACT_ALARM allow
Invoke-TestDevice shell input keyevent KEYCODE_WAKEUP
Invoke-TestDevice shell wm dismiss-keyguard
function Wait-TestMessage([string]$Pattern) {
    $timeout = [Diagnostics.Stopwatch]::StartNew()
    do {
        $lines = Invoke-TestDevice shell logcat -d --pid=$appPid -v raw 'flutter:I' '*:S'
        foreach ($line in $lines) {
            if ($line -match $Pattern) { return $Matches[1] }
            if ($line -match 'FABIBRONZE_DONE false') { break }
        }
        if ($timeout.Elapsed.TotalSeconds -gt 90 -or ($lines -match 'FABIBRONZE_DONE false')) {
            $lines | Select-Object -Last 35 | Out-Host
            throw "Teste interrompido ou com falha, aguardando $Pattern"
        }
        Start-Sleep -Milliseconds 350
    } while ($true)
}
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
    # Em Doze a conexão do depurador pode cair e desinstalar o app antes do disparo.
    # Execute os mesmos testes no próprio AVD e valide o resultado do binding.
    Invoke-TestDevice shell am start -W -S -n "$package/.MainActivity"
    $appPid = Invoke-TestDevice shell pidof $package
    if (-not $appPid) { throw 'O APK de teste não iniciou.' }
    $start = [long](Wait-TestMessage 'FABIBRONZE_ARMED (\d+)')
    Invoke-TestDevice shell dumpsys battery unplug
    Invoke-TestDevice shell input keyevent KEYCODE_SLEEP
    Start-Sleep -Seconds 1
    Invoke-TestDevice shell dumpsys deviceidle force-idle
    Start-Sleep -Seconds 4
    $state = Invoke-TestDevice shell dumpsys deviceidle get deep
    Write-Output "Doze: $state"
    if ($state -ne 'IDLE') { throw 'O emulador não entrou em Doze.' }
    Wait-DeviceDeadline ($start + 26000)
    Write-Output "Primeira verificação em $([long](Invoke-TestDevice shell date '+%s%3N') - $start) ms"
    $first = @((Invoke-TestDevice shell dumpsys notification) -match "NotificationRecord\(.*pkg=$package ")
    $first | Select-Object -First 3
    $onTime = ($first -match 'id=300007 ') -and -not ($first -match 'id=300013 ')
    Wait-DeviceDeadline ($start + 31000)
    $power = Invoke-TestDevice shell dumpsys power
    if (-not ($power -match 'mWakefulness=Asleep|mWakefulness=Dozing')) { throw 'A tela não está em suspensão.' }
    $records = @((Invoke-TestDevice shell dumpsys notification) -match "NotificationRecord\(.*pkg=$package ")
    $records | Select-Object -First 4
    foreach ($id in 300007,300013) {
        if (-not ($records -match "id=$id ")) { throw "Alerta $id ausente com a tela apagada." }
    }
    if ($records -match 'id=300019 ') { throw 'O alarme cancelado disparou.' }
    Wait-DeviceDeadline ($start + 48000)
    $power = Invoke-TestDevice shell dumpsys power
    if (-not ($power -match 'mWakefulness=Asleep|mWakefulness=Dozing')) { throw 'A tela foi acordada pelo alarme.' }
    $service = Invoke-TestDevice shell dumpsys activity services "$package/.BedAlarmService"
    if (-not ($service -match 'isForeground=true')) { throw 'O serviço de alarme não permaneceu ativo.' }
    $audio = (Invoke-TestDevice shell dumpsys audio) -match "u/pid:\d+/$appPid state:started .*USAGE_ALARM"
    $audio | Select-Object -First 2
    if (-not $audio) { throw 'Não há reprodução de áudio de alarme com a tela apagada.' }
    if (-not $onTime) { throw 'O primeiro alarme chegou fora de hora.' }
    Invoke-TestDevice shell dumpsys deviceidle unforce
    Invoke-TestDevice shell input keyevent KEYCODE_WAKEUP
    Invoke-TestDevice shell wm dismiss-keyguard
    $result = Wait-TestMessage 'FABIBRONZE_DONE (\w+ \d+)'
    if ($result -ne 'true 2') { throw "Falha na integração: $result" }
    Write-Output 'Os dois testes de integração passaram.'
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
