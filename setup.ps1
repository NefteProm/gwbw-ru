# setup.ps1 — установка русификатора Gods Will Be Watching двойным щелчком.
# Запускается из INSTALL.bat / UNINSTALL.bat. Писать под Windows PowerShell 5.1
# (есть в каждой Windows 10/11): без тернарных ?:, ?? и && из PowerShell 7.
#
# Что делает: ищет Python 3.8+ на компьютере. Нашёл — запускает им install.py
# и ничего не скачивает. Не нашёл — скачивает с python.org переносной Python
# (embeddable zip: ничего не ставит в систему, не трогает реестр и PATH),
# сверяет SHA256 с зашитой суммой, запускает им install.py и удаляет
# временную папку. Поиск игры и вопросы к человеку — в самом install.py.
#
# Суммы — из подписей Sigstore на python.org (подписант hugo@python.org),
# сверены 25.11.2026.
param(
    [string]$Action = 'install',
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest
)

$PyVersion = '3.14.10'
$PyHash = @{
    'amd64' = '90905e64a840557d8c1bc4f5b74db3d7ee85e3ffb217611cac1c7813acea4159'
    'win32' = '11a28e8c00a6d8f56b0a6164d52546133a9ed015a5b33e04536917e4fd6e306c'
}
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path

function Test-Python([string]$Exe, [string[]]$Pre) {
    # заглушка Microsoft Store (python.exe в WindowsApps) тоже находится по
    # имени, но не работает — поэтому проверяем запуском, а не наличием
    try {
        $out = & $Exe @Pre -c 'import sys; print(sys.version_info >= (3, 8))' 2>$null
        return ($LASTEXITCODE -eq 0 -and "$out".Trim() -eq 'True')
    } catch {
        return $false
    }
}

Write-Host ''
Write-Host 'Русификатор Gods Will Be Watching' -ForegroundColor Cyan
Write-Host ''

$tmp = $null
$code = 1
try {
    $py = $null
    $pre = @()
    if ((Get-Command py -ErrorAction SilentlyContinue) -and (Test-Python 'py' @('-3'))) {
        $py = 'py'
        $pre = @('-3')
    }
    if (-not $py) {
        foreach ($name in @('python', 'python3')) {
            if ((Get-Command $name -ErrorAction SilentlyContinue) -and (Test-Python $name @())) {
                $py = $name
                break
            }
        }
    }

    if ($py) {
        Write-Host 'Python уже есть на компьютере — использую его, ничего не скачиваю.'
    } else {
        $arch = 'win32'
        if ([Environment]::Is64BitOperatingSystem) { $arch = 'amd64' }
        $url = "https://www.python.org/ftp/python/$PyVersion/python-$PyVersion-embed-$arch.zip"
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ('gwbw-ru-python-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        New-Item -ItemType Directory -Path $tmp -ErrorAction Stop | Out-Null
        $zip = Join-Path $tmp 'python.zip'
        Write-Host 'Python не найден. Скачиваю временный с python.org (около 12 МБ)...'
        Write-Host 'В систему он не устанавливается и будет удалён после установки.'
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $ProgressPreference = 'SilentlyContinue'
        try {
            Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing -ErrorAction Stop
        } catch {
            throw ('не удалось скачать Python: ' + $_.Exception.Message +
                   "`nПроверьте интернет или поставьте Python с python.org и запустите снова.")
        }
        $got = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLowerInvariant()
        if ($got -ne $PyHash[$arch]) {
            throw ('скачанный Python не совпал по контрольной сумме — файл не запущен.' +
                   "`n  ожидалась $($PyHash[$arch])`n  получена  $got")
        }
        Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $tmp 'python') -Force -ErrorAction Stop
        $py = Join-Path $tmp 'python\python.exe'
        $pre = @()
    }

    $argv = @($pre) + @((Join-Path $Here 'install.py'))
    if ($Action -eq 'uninstall') { $argv += '--uninstall' }
    if ($Rest) { $argv += $Rest }
    Write-Host ''
    & $py @argv
    $code = $LASTEXITCODE
} catch {
    Write-Host ''
    Write-Host ('ОШИБКА: ' + $_.Exception.Message) -ForegroundColor Red
    $code = 1
} finally {
    if ($tmp -and (Test-Path -LiteralPath $tmp)) {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host ''
        Write-Host 'Временный Python удалён.'
    }
    Write-Host ''
    Read-Host 'Нажмите Enter, чтобы закрыть окно' | Out-Null
}
exit $code
