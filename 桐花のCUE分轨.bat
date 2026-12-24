@echo off
setlocal EnableExtensions
for /f "tokens=2 delims=:" %%a in ('chcp') do set "OLDCP=%%a"
set "OLDCP=%OLDCP: =%"
set "OLDCP=%OLDCP:.=%"
chcp 65001 >nul
title 桐花のCUE分轨

rem ===============
rem  CUE分轨工具，内嵌PowerShell
rem  用法：
rem    双击：处理 bat 所在文件夹（递归查找 .cue）
rem    拖文件夹到 bat 上：处理拖入的文件夹
rem    命令行：split_cue.bat "D:\music\专辑" -DryRun
rem            split_cue.bat "D:\music\专辑" -CueEncoding 1251
rem  依赖：PowerShell 5.1、ffmpeg、ffprobe
rem  支持外置 .cue；没有 .cue 时也会读音频内嵌的 CUESHEET 标签（FLAC 的 Vorbis comment 等）
rem ================

if "%~1"=="" cd /d "%~dp0"

set "PSEXE=powershell"
if exist "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" set "PSEXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"

set "SELF=%~f0"
set "CMDLINE=%cmdcmdline%"
set "CMDLINE=%CMDLINE:"=%"
call set "CMDLINE_NOSELF=%%CMDLINE:%SELF%=%%"
if /i "%CMDLINE_NOSELF%"=="%CMDLINE%" (set "PAUSE_AT_END=0") else (set "PAUSE_AT_END=1")
set "PSFILE=%TEMP%\cue_split_%RANDOM%_%RANDOM%.ps1"
set "TOUKA_SELF=%SELF%"
set "TOUKA_PSFILE=%PSFILE%"

"%PSEXE%" -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:TOUKA_SELF);$i=$t.LastIndexOf('#__PS_START__');if($i -lt 0){exit 9};[IO.File]::WriteAllText($env:TOUKA_PSFILE,$t.Substring($i),[Text.Encoding]::UTF8)"
if errorlevel 1 (
    echo 错误：无法提取内嵌的 PowerShell 脚本。
    if "%PAUSE_AT_END%"=="1" pause
    if defined OLDCP chcp %OLDCP% >nul
    exit /b 1
)

"%PSEXE%" -NoProfile -ExecutionPolicy Bypass -File "%PSFILE%" %*
set "RC=%errorlevel%"
del "%PSFILE%" >nul 2>nul

echo.
if "%RC%"=="0" (
    echo === 全部完成 ===
) else (
    echo === 有失败项，请查看上面的信息 ===
)
if "%PAUSE_AT_END%"=="1" pause
if defined OLDCP chcp %OLDCP% >nul
exit /b %RC%


#__PS_START__
param(
    [Parameter(Position = 0)]
    [string]$Path = ".",
    [switch]$DryRun,
    [string]$CueEncoding = ""
)

$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

function Fail([string]$msg) {
    Write-Host "错误：$msg" -ForegroundColor Red
    exit 1
}

$script:LastCueEncoding = ""
$script:CommonHanSet = @{}
foreach ($ch in '的一是不了在人有我他这个们中来上大为和国地到以说时要就出会可也你对生能而子那得于着下自之年过发后作里用道行所然家种事成方多经么去法学如都同现当没动面起看定天分还进好小部其些主样理心她本前开但因只从想实与体关的一是不了在人有我他這個們中來上大為和國地到以說時要就出會可也你對生能而子那得於著下自之年過發後作裡用道行所然家種事成方多經麼去法學如都同現當沒動面起看定天分還進好小部其些主樣理心她本前開但因只從想實與體關音樂乐専專专輯辑队隊声聲版盘盤集词詞编編演奏唱谱譜目初回限定收录收錄精选精選日本語曲名歌手音楽声収録盤歌詞作詞作曲編曲曲目時間年月日人大学生先校会社東京大阪京都愛梦夢花月風雨雪星空海山川森光影心情恋戀詩歌舞夜朝春夏秋冬紅白青黒金銀色世界永遠約束希望奇跡魔法少女少年物語童話幻想楽園天国地獄天使悪魔神王姫騎士英雄伝説記憶忘却季節風景旋律音色交響曲'.ToCharArray()) { $script:CommonHanSet[$ch] = $true }
$script:CommonHangulSet = @{}
foreach ($ch in '이다는의에를하고가지서은아그한로도며니자라어나들게만있것수보않같때마요우위유일정제조주중진차창최친카타파편평포표프피학함합해행향허현형호혹혼홍화환활황회후훈휘휴흐흔흥희히기리미비시디키티사랑네습세면과와부터까지보다처럼에게한테'.ToCharArray()) { $script:CommonHangulSet[$ch] = $true }

function Get-StrictEncoding([int]$cp) {
    try {
        return [System.Text.Encoding]::GetEncoding($cp, (New-Object System.Text.EncoderExceptionFallback), (New-Object System.Text.DecoderExceptionFallback))
    } catch { return $null }
}

function Get-CueTextScore([string]$text) {
    $cyr = 0; $lat = 0; $kana = 0; $han = 0; $hangul = 0; $hw = 0; $bad = 0; $other = 0
    $commonHanCount = 0; $commonHangulCount = 0
    $counts = @{}
    foreach ($ch in $text.ToCharArray()) {
        $c = [int]$ch
        if ($c -eq 9 -or $c -eq 10 -or $c -eq 13) { continue }
        if ($c -lt 32 -or ($c -ge 127 -and $c -lt 160) -or $c -eq 0xFFFD) { $bad++; continue }
        if ($c -ge 0x0400 -and $c -le 0x04FF) {
            $cyr++
            $lc = [char]::ToLowerInvariant($ch)
            if ($lc -eq [char]0x0451) { $lc = [char]0x0435 }
            $key = [string]$lc
            if ($counts.ContainsKey($key)) { $counts[$key]++ } else { $counts[$key] = 1 }
        }
        elseif ($c -ge 0xFF61 -and $c -le 0xFF9F) { $hw++ }
        elseif ($c -ge 0x3040 -and $c -le 0x30FF) { $kana++ }
        elseif ($c -ge 0x4E00 -and $c -le 0x9FFF) { $han++; if ($script:CommonHanSet.ContainsKey($ch)) { $commonHanCount++ } }
        elseif (($c -ge 0xAC00 -and $c -le 0xD7A3) -or ($c -ge 0x1100 -and $c -le 0x11FF) -or ($c -ge 0x3130 -and $c -le 0x318F)) { $hangul++; if ($script:CommonHangulSet.ContainsKey($ch)) { $commonHangulCount++ } }
        elseif (($c -ge 0x41 -and $c -le 0x5A) -or ($c -ge 0x61 -and $c -le 0x7A) -or ($c -ge 0xC0 -and $c -le 0x24F)) { $lat++ }
        else { $other++ }
    }
    if ($bad -gt 0) { return (-1000.0 - $bad) }
    $total = $cyr + $lat + $kana + $han + $hangul + $hw + $other
    if ($total -le 0) { return -1.0 }
    $raw = $cyr + $lat + ($kana * 1.2) + $han + $hangul - ($hw * 3)
    $base = $raw / $total
    if ($kana -gt 0) { $base += 0.03 }
    if ($hw -gt 0) { $base -= 0.3 }
    if ($han -gt 0) { $base += 0.3 * ($commonHanCount / $han) }
    if ($hangul -gt 0) { $base += 0.3 * ($commonHangulCount / $hangul) }
    # 用俄语字母频率区分 CP1251 / KOI8-R / CP866 等西里尔编码
    if ($cyr -ge 8 -and $cyr -ge ($kana + $han + $hangul)) {
        $freq = @{
            'о' = 109.7; 'е' = 84.5; 'а' = 80.1; 'и' = 73.5; 'н' = 67.0; 'т' = 62.6;
            'с' = 54.7; 'р' = 47.3; 'в' = 45.4; 'л' = 44.0; 'к' = 34.9; 'м' = 32.1;
            'д' = 29.8; 'п' = 28.1; 'у' = 26.2; 'я' = 20.1; 'ы' = 19.0; 'ь' = 17.4;
            'г' = 17.0; 'з' = 16.5; 'б' = 15.9; 'ч' = 14.4; 'й' = 12.1; 'х' = 9.7;
            'ж' = 9.4; 'ш' = 7.3; 'ю' = 6.4; 'ц' = 4.8; 'щ' = 3.6; 'э' = 3.2;
            'ф' = 2.6; 'ъ' = 0.04
        }
        $sum = 0.0
        foreach ($v in $counts.Values) { $sum += $v }
        if ($sum -gt 0) {
            $freqSum = 0.0
            foreach ($v in $freq.Values) { $freqSum += $v }
            $dot = 0.0; $nObs = 0.0; $nExp = 0.0
            foreach ($k in $freq.Keys) {
                $o = 0.0
                if ($counts.ContainsKey($k)) { $o = $counts[$k] / $sum }
                $e = $freq[$k] / $freqSum
                $dot += $o * $e
                $nObs += $o * $o
                $nExp += $e * $e
            }
            if ($nObs -gt 0 -and $nExp -gt 0) {
                $cos = $dot / ([math]::Sqrt($nObs) * [math]::Sqrt($nExp))
                if ($cos -gt 0.5) { $base += 0.15 * $cos }
            }
        }
    }
    return $base
}

function Read-CueText([string]$file, [string]$forceEncoding) {
    $bytes = [System.IO.File]::ReadAllBytes($file)
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        $script:LastCueEncoding = "UTF-8 (BOM)"
        return [System.Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
    }
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
        $script:LastCueEncoding = "UTF-16LE (BOM)"
        return [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
    }
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
        $script:LastCueEncoding = "UTF-16BE (BOM)"
        return [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2)
    }

    # 无 BOM 的 UTF-16：奇数/偶数位大量 0 字节
    $n = [math]::Min($bytes.Length, 4096)
    if ($n -ge 32) {
        $zerosOdd = 0; $zerosEven = 0
        for ($i = 0; $i -lt $n; $i++) {
            if ($bytes[$i] -eq 0) {
                if ($i % 2 -eq 0) { $zerosEven++ } else { $zerosOdd++ }
            }
        }
        if ($zerosOdd -gt ($n * 0.2) -and $zerosEven -lt ($n * 0.05)) {
            $script:LastCueEncoding = "UTF-16LE"
            return [System.Text.Encoding]::Unicode.GetString($bytes)
        }
        if ($zerosEven -gt ($n * 0.2) -and $zerosOdd -lt ($n * 0.05)) {
            $script:LastCueEncoding = "UTF-16BE"
            return [System.Text.Encoding]::BigEndianUnicode.GetString($bytes)
        }
    }

    if ($forceEncoding) {
        try {
            if ($forceEncoding -match '^\d+$') {
                $enc = [System.Text.Encoding]::GetEncoding([int]$forceEncoding)
            } else {
                $enc = [System.Text.Encoding]::GetEncoding($forceEncoding)
            }
        } catch { Fail "无法识别 CUE 编码: $forceEncoding（例如 -CueEncoding 1251）" }
        $script:LastCueEncoding = "手动指定: $forceEncoding"
        return $enc.GetString($bytes)
    }

    try {
        $strict = New-Object -TypeName System.Text.UTF8Encoding -ArgumentList @($false, $true)
        $utf8Text = $strict.GetString($bytes)
        $script:LastCueEncoding = "UTF-8"
        return $utf8Text
    } catch {}

    # 常见编码逐个解码打分：Windows-1251 / CP866 / KOI8-R / KOI8-U / CP855 / CP1252 / Shift-JIS / GBK / GB18030
    $cps = 1251, 866, 20866, 21866, 855, 1252, 1250, 932, 936, 51932, 949, 950, 54936
    $bestText = $null
    $bestScore = -1e9
    $bestName = ""
    foreach ($cp in $cps) {
        $enc = Get-StrictEncoding $cp
        if ($null -eq $enc) { continue }
        try { $t = $enc.GetString($bytes) } catch { continue }
        $sc = Get-CueTextScore $t
        if ($sc -gt $bestScore) {
            $bestScore = $sc
            $bestText = $t
            $bestName = "CP$cp"
        }
    }
    if ($null -eq $bestText) {
        $bestText = [System.Text.Encoding]::Default.GetString($bytes)
        $bestName = "系统默认"
    }
    $script:LastCueEncoding = $bestName
    return $bestText
}

$script:EncodingChoices = @(
    @{ Display = '自动识别'; Code = ''; Keywords = @('auto', 'automatic', '自动', '自动识别', '自动匹配', '默认') },
    @{ Display = 'UTF-8 (65001)'; Code = '65001'; Keywords = @('utf-8', 'utf8', '65001') },
    @{ Display = 'UTF-16 LE (1200)'; Code = '1200'; Keywords = @('utf-16le', 'utf16le', 'utf-16', 'utf16', 'unicode', '1200') },
    @{ Display = 'UTF-16 BE (1201)'; Code = '1201'; Keywords = @('utf-16be', 'utf16be', 'unicode-big-endian', '1201') },
    @{ Display = 'GBK / GB2312 (936)'; Code = '936'; Keywords = @('gbk', 'gb2312', 'cp936', '936', '简体', '简体中文') },
    @{ Display = 'GB18030 (54936)'; Code = '54936'; Keywords = @('gb18030', 'cp54936', '54936') },
    @{ Display = 'Big5 (950)'; Code = '950'; Keywords = @('big5', 'big-5', 'cp950', '950', '繁体', '繁体中文') },
    @{ Display = 'Shift-JIS (932)'; Code = '932'; Keywords = @('shift-jis', 'shift_jis', 'sjis', 'cp932', '932', 'windows-31j', '日文', '日语') },
    @{ Display = 'EUC-JP (51932)'; Code = '51932'; Keywords = @('euc-jp', 'eucjp', 'cp51932', '51932') },
    @{ Display = 'EUC-KR / CP949 (949)'; Code = '949'; Keywords = @('euc-kr', 'euckr', 'cp949', '949', 'uhc', '韩文', '韩语') },
    @{ Display = 'Windows-1251 (1251)'; Code = '1251'; Keywords = @('windows-1251', 'win1251', 'cp1251', '1251', '西里尔', '俄文') },
    @{ Display = 'Windows-1252 (1252)'; Code = '1252'; Keywords = @('windows-1252', 'win1252', 'cp1252', '1252', 'latin1', 'latin-1', '西欧') },
    @{ Display = 'Windows-1250 (1250)'; Code = '1250'; Keywords = @('windows-1250', 'win1250', 'cp1250', '1250', '中欧') },
    @{ Display = 'CP866 (866)'; Code = '866'; Keywords = @('cp866', '866', 'ibm866', 'dos-866', '俄文dos') },
    @{ Display = 'KOI8-R (20866)'; Code = '20866'; Keywords = @('koi8-r', 'koi8r', '20866') },
    @{ Display = 'KOI8-U (21866)'; Code = '21866'; Keywords = @('koi8-u', 'koi8u', '21866') },
    @{ Display = 'CP855 (855)'; Code = '855'; Keywords = @('cp855', '855', 'ibm855') }
)
function Get-EncodingMatches([string]$query) {
    $q = $query.Trim()
    if (-not $q) { return @() }
    $ql = $q.ToLowerInvariant()
    $qn = $ql -replace '[\s_\-\.]+', ''
    $exact = @()
    $prefix = @()
    $partial = @()
    foreach ($e in $script:EncodingChoices) {
        $rank = 0
        foreach ($kw in $e['Keywords']) {
            $k = ([string]$kw).ToLowerInvariant()
            $kn = $k -replace '[\s_\-\.]+', ''
            if (($e['Code'] -ne '' -and $e['Code'] -eq $q) -or $k -eq $ql -or $kn -eq $qn) { $rank = 3; break }
            if ($k.StartsWith($ql) -or $kn.StartsWith($qn)) {
                if ($rank -lt 2) { $rank = 2 }
            }
            elseif ($k.Contains($ql) -or $kn.Contains($qn) -or $ql.Contains($k)) {
                if ($rank -lt 1) { $rank = 1 }
            }
        }
        if ($rank -eq 3) { $exact += $e }
        elseif ($rank -eq 2) { $prefix += $e }
        elseif ($rank -eq 1) { $partial += $e }
    }
    return $exact + $prefix + $partial
}
function Read-CueEncodingInteractive {
    while ($true) {
        Write-Host ""
        $answer = Read-Host "CUE 的编码是？（回车=自动识别，不过如果知道的话还是推荐在这里输入，但是请注意本次任务中所有 CUE 都会用你指定的编码，在不确定的情况下请用自动识别）"
        if ([string]::IsNullOrWhiteSpace($answer)) { return '' }
        $hits = @(Get-EncodingMatches $answer)
        if ($hits.Count -eq 0) {
            Write-Host ("没有找到匹配项，可能不支持或者你写错了：{0}" -f $answer)
            continue
        }
        while ($true) {
            Write-Host "你指的是？"
            for ($i = 0; $i -lt $hits.Count; $i++) {
                Write-Host ("  {0}、{1}" -f ($i + 1), $hits[$i]['Display'])
            }
            $sel = Read-Host "输入编号（回车默认第1项）"
            if ([string]::IsNullOrWhiteSpace($sel)) { return $hits[0]['Code'] }
            $num = 0
            if ([int]::TryParse($sel.Trim(), [ref]$num)) {
                if ($num -ge 1 -and $num -le $hits.Count) { return $hits[$num - 1]['Code'] }
                Write-Host ("编号超出范围：1-{0}" -f $hits.Count)
                continue
            }
            $hits = @(Get-EncodingMatches $sel)
            if ($hits.Count -eq 0) {
                Write-Host ("没有找到匹配项，可能不支持或者你写错了：{0}" -f $sel)
                break
            }
        }
    }
}

function Sanitize-Name([string]$name) {
    if ($null -eq $name) { return "" }
    $map = @{
        "/" = "／"; "\" = "＼"; ":" = "："; "*" = "＊"; "?" = "？";
        '"' = "＂"; "<" = "＜"; ">" = "＞"; "|" = "｜"
    }
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $name.ToCharArray()) {
        $s = [string]$ch
        if ($map.ContainsKey($s)) { [void]$sb.Append($map[$s]) }
        elseif ([int]$ch -ne 0) { [void]$sb.Append($ch) }
    }
    $r = ($sb.ToString() -replace "\s+", " ").Trim()
    return $r.TrimEnd(".")
}

function Parse-CueText([string]$text) {
    $lines = $text -split "\r?\n"
    $albumPerf = $null
    $albumTitle = $null
    $genre = $null
    $date = $null
    $curFile = $null
    $tracks = New-Object System.Collections.ArrayList
    $cur = $null

    foreach ($line in $lines) {
        $s = $line.Trim()
        if ($s -match '^REM\s+(\w+)\s+(.+)$') {
            $k = $Matches[1].ToUpper()
            $v = $Matches[2].Trim().Trim('"')
            if ($k -eq "GENRE") { $genre = $v }
            elseif ($k -eq "DATE") { $date = $v }
            continue
        }
        if ($s -match '^PERFORMER\s+"(.*)"$') {
            if ($null -eq $cur) { $albumPerf = $Matches[1] }
            else { $cur.Performer = $Matches[1] }
            continue
        }
        if ($s -match '^TITLE\s+"(.*)"$') {
            if ($null -eq $cur) { $albumTitle = $Matches[1] }
            else { $cur.Title = $Matches[1] }
            continue
        }
        if ($s -match '^TRACK\s+(\d+)\s+AUDIO') {
            $cur = New-Object PSObject -Property @{
                Num = [int]$Matches[1]; Title = $null; Performer = $null; Index = $null; File = $curFile
            }
            [void]$tracks.Add($cur)
            continue
        }
        if ($s -match '^INDEX\s+01\s+(\d+):(\d+):(\d+)') {
            if ($null -ne $cur) {
                $cur.Index = (([int]$Matches[1] * 60) + [int]$Matches[2]) * 75 + [int]$Matches[3]
            }
            continue
        }
        if ($s -match '^FILE\s+"(.*)"\s+\w+') {
            $curFile = $Matches[1]
            continue
        }
    }

    return New-Object PSObject -Property @{
        AlbumTitle = $albumTitle; Performer = $albumPerf; Genre = $genre;
        Date = $date; Audio = $curFile; Tracks = $tracks
    }
}

function Parse-Cue([string]$file, [string]$forceEncoding) {
    $text = Read-CueText $file $forceEncoding
    return Parse-CueText $text
}

function Get-FolderMeta([string]$dir) {
    $folder = Split-Path -Leaf $dir
    $album = $folder -replace '^\s*\[[^\]]*\]\s*', ''
    $event = $null
    if ($album -match '^(.*?)\s*\[([^\]]+)\]\s*$') {
        $base = $Matches[1]
        $ev = $Matches[2]
        if ($ev -match 'C\d+|例大祭|M3|紅楼夢|红梦') {
            $event = $ev
            $album = $base.Trim()
        }
    }
    if (-not $album) { $album = $folder }
    return @($album, $event)
}

function Find-Audio([string]$dir, [string]$fromCue, [string]$cueBase, [bool]$allowFallback) {
    if ($fromCue) {
        $p = Join-Path $dir $fromCue
        if (Test-Path -LiteralPath $p) { return $p }
    }
    $auds = @(Get-ChildItem -LiteralPath $dir -File | Where-Object {
        $_.Extension -match '^\.(flac|wav|ape|wv|tta|m4a|alac|aiff|aif|dsf|dff|mp3|ogg|oga|opus|mpc)$'
    })
    if ($fromCue) {
        $refBase = [System.IO.Path]::GetFileNameWithoutExtension($fromCue)
        if ($refBase) {
            $hit = @($auds | Where-Object { $_.BaseName -eq $refBase })
            if ($hit.Count -ge 1) { return $hit[0].FullName }
        }
    }
    if (-not $allowFallback) { return $null }
    if ($cueBase) {
        $hit = @($auds | Where-Object { $_.BaseName -eq $cueBase })
        if ($hit.Count -ge 1) { return $hit[0].FullName }
    }
    if ($auds.Count -eq 1) { return $auds[0].FullName }
    return $null
}

function Get-Duration([string]$file) {
    $old = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $o = & ffprobe -v error -show_entries format=duration -of csv=p=0 $file 2>$null
        if ($LASTEXITCODE -ne 0 -or -not $o) { return $null }
        $s = [string]($o | Select-Object -First 1)
        return [double]::Parse($s.Trim(), [System.Globalization.CultureInfo]::InvariantCulture)
    } catch { return $null }
    finally { $ErrorActionPreference = $old }
}

function Add-Meta([System.Collections.ArrayList]$list, [string]$key, $value) {
    if ($null -eq $value) { return }
    if (([string]$value).Trim() -eq "") { return }
    [void]$list.Add("-metadata")
    [void]$list.Add($key + "=" + [string]$value)
}


# ---------- 读取音频内嵌的 CUESHEET（FLAC Vorbis comment / 其它格式用 ffprobe） ----------
function Read-EmbeddedCue([string]$audioFile) {
    try {
        $oldEA = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        $json = & ffprobe -v error -show_entries format_tags -of json $audioFile 2>$null
        $rc = $LASTEXITCODE
        $ErrorActionPreference = $oldEA
        if ($rc -ne 0 -or -not $json) { return $null }
        $obj = ($json -join "`n") | ConvertFrom-Json
        if (-not $obj.format.tags) { return $null }
        $tags = @{}
        foreach ($p in $obj.format.tags.PSObject.Properties) { $tags[$p.Name.ToUpperInvariant()] = [string]$p.Value }
        $cue = $tags['CUESHEET']
        if ([string]::IsNullOrWhiteSpace([string]$cue)) { return $null }
        $disc = 1
        $dtotal = 1
        $dn = [string]$tags['DISCNUMBER']
        if (-not $dn) { $dn = [string]$tags['DISC'] }
        $dt = [string]$tags['DISCTOTAL']
        if (-not $dt) { $dt = [string]$tags['TOTALDISCS'] }
        if ($dn -match '^\s*(\d+)') { $disc = [int]$Matches[1] }
        if ($dt -match '^\s*(\d+)') { $dtotal = [int]$Matches[1] }
        return New-Object PSObject -Property @{ Text = [string]$cue; Disc = $disc; DiscTotal = $dtotal }
    } catch { return $null }
}

if ($CueEncoding) {
    if ($CueEncoding -match '^(auto|automatic|自动.*|默认)$') { $CueEncoding = "" }
} else {
    $canPrompt = $false
    try { $canPrompt = -not [Console]::IsInputRedirected } catch { $canPrompt = $false }
    if ($canPrompt) { $CueEncoding = Read-CueEncodingInteractive }
}

# ---------- 参数与依赖检查 ----------
try { $root = (Resolve-Path -LiteralPath $Path).Path } catch { Fail "找不到目录: $Path" }
if (-not (Test-Path -LiteralPath $root -PathType Container)) { Fail "不是文件夹: $root" }

foreach ($tool in "ffmpeg", "ffprobe") {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        Fail "找不到 $tool。可在 cmd 里输入 winget install Gyan.FFmpeg，安装后重开窗口。"
    }
}

$cues = @(Get-ChildItem -LiteralPath $root -Recurse -File -Filter "*.cue")

$groups = @{}
foreach ($c in $cues) {
    $d = Split-Path -Parent $c.FullName
    if (-not $groups.ContainsKey($d)) { $groups[$d] = New-Object System.Collections.ArrayList }
    [void]$groups[$d].Add($c)
}

# ---------- 扫描内嵌 cuesheet 的整轨音频（没有外置 .cue 的情况） ----------
$audioExtRegex = '^\.(flac|wav|ape|wv|tta|m4a|alac|aiff|aif|dsf|dff|mp3|ogg|oga|opus|mpc)$'
$audioFiles = @(Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object { $_.Extension -match $audioExtRegex })
$embedded = @{}
foreach ($af in $audioFiles) {
    $dir = $af.DirectoryName
    # 已有外置 CUE 指向的音频，不再从内嵌 cuesheet 重复切一遍
    $covered = $false
    if ($groups.ContainsKey($dir)) {
        foreach ($cueFile in $groups[$dir]) {
            $ct = Read-CueText $cueFile.FullName $CueEncoding
            if ($ct -match '(?im)^\s*FILE\s+"([^"]+)"') {
                $refBase = [System.IO.Path]::GetFileNameWithoutExtension($Matches[1])
                if ($refBase -ieq $af.BaseName -or [System.IO.Path]::GetFileNameWithoutExtension($cueFile.Name) -ieq $af.BaseName) { $covered = $true; break }
            }
        }
    }
    if ($covered) { continue }
    $ec = Read-EmbeddedCue $af.FullName
    if ($null -eq $ec) { continue }
    if (-not $embedded.ContainsKey($dir)) { $embedded[$dir] = New-Object System.Collections.ArrayList }
    [void]$embedded[$dir].Add((New-Object PSObject -Property @{
        Audio = $af.FullName; Text = $ec.Text; Disc = $ec.Disc; DiscTotal = $ec.DiscTotal; Name = $af.Name
    }))
}

if ($cues.Count -eq 0 -and $embedded.Count -eq 0) {
    Fail "没有找到 .cue 文件，音频里也没有内嵌的 CUESHEET 标签: $root"
}

# ---------- 任务清单：外置 CUE + 内嵌 CUE ----------
$jobs = New-Object System.Collections.ArrayList
foreach ($dir in ($groups.Keys | Sort-Object)) {
    $list = @($groups[$dir] | Sort-Object Name)
    for ($di = 0; $di -lt $list.Count; $di++) {
        [void]$jobs.Add((New-Object PSObject -Property @{
            Kind = 'file'; Dir = $dir; CueFile = $list[$di].FullName; Disc = ($di + 1); DiscTotal = $list.Count
        }))
    }
}
foreach ($dir in ($embedded.Keys | Sort-Object)) {
    $elist = @($embedded[$dir] | Sort-Object Name)
    for ($ei = 0; $ei -lt $elist.Count; $ei++) {
        $e = $elist[$ei]
        $dt = [int]$e.DiscTotal
        if ($dt -le 1 -and $elist.Count -gt 1) { $dt = $elist.Count }
        [void]$jobs.Add((New-Object PSObject -Property @{
            Kind = 'embedded'; Dir = $dir; Audio = $e.Audio; Text = $e.Text; Disc = [int]$e.Disc; DiscTotal = $dt; Name = $e.Name
        }))
    }
}

# ---------- 生成任务 ----------
$tasks = New-Object System.Collections.ArrayList
$cueCount = 0

foreach ($job in $jobs) {
    $dir = $job.Dir
    $album, $event = Get-FolderMeta $dir
    $cfg = $null
    $cueBase = $null
    $displayName = $null
    $audioMap = @{}
    $infoMap = @{}
    $missing = @()

    if ($job.Kind -eq 'file') {
        $cue = Get-Item -LiteralPath $job.CueFile
        $cfg = Parse-Cue $cue.FullName $CueEncoding
        $cueBase = [System.IO.Path]::GetFileNameWithoutExtension($cue.Name)
        $displayName = $cue.FullName
        if ($cfg.Tracks.Count -eq 0) {
            Write-Host "跳过（CUE 里没有曲目）: $($cue.Name)"
            continue
        }
        # 一个 CUE 可能引用多个音频文件（分轨 CUE），逐个探测
        $fileNames = @()
        foreach ($tr in $cfg.Tracks) {
            $fnm = [string]$tr.File
            if ($fileNames -notcontains $fnm) { $fileNames += $fnm }
        }
        $allowFallback = ($fileNames.Count -le 1)
        foreach ($fnm in $fileNames) {
            $a = Find-Audio $dir $fnm $cueBase $allowFallback
            if (-not $a) { $missing += $fnm; continue }
            $info = Get-Duration $a
            if ($null -eq $info) { $missing += $fnm; continue }
            $audioMap[$fnm] = $a
            $infoMap[$fnm] = $info
        }
        if ($audioMap.Count -eq 0) {
            Write-Host "跳过（找不到音频文件，或格式无法用 ffmpeg 解码）: $($cue.Name)"
            if ($missing.Count -gt 0) { Write-Host ("   未找到/无法读取: {0}" -f ($missing -join ", ")) }
            continue
        }
        if ($missing.Count -gt 0) {
            Write-Host "警告（部分音频缺失或无法读取，将跳过对应曲目）: $($cue.Name)"
            Write-Host ("   未找到/无法读取: {0}" -f ($missing -join ", "))
        }
    }
    else {
        # 内嵌 cuesheet：音频就是这个文件本身，忽略 CUE 文本里写的 FILE 名
        $cfg = Parse-CueText $job.Text
        $cueBase = [System.IO.Path]::GetFileNameWithoutExtension($job.Name)
        $displayName = ("{0}  (内嵌 cuesheet)" -f $job.Audio)
        if ($cfg.Tracks.Count -eq 0) {
            Write-Host "跳过（内嵌 cuesheet 里没有曲目）: $($job.Name)"
            continue
        }
        $fileNames = @()
        foreach ($tr in $cfg.Tracks) {
            $fnm = [string]$tr.File
            if ($fileNames -notcontains $fnm) { $fileNames += $fnm }
        }
        $info = Get-Duration $job.Audio
        if ($null -eq $info) {
            Write-Host "跳过（音频无法用 ffmpeg 解码）: $($job.Name)"
            continue
        }
        foreach ($fnm in $fileNames) { $audioMap[$fnm] = $job.Audio; $infoMap[$fnm] = $info }
    }

    $cueAlbumTitle = $cfg.AlbumTitle
    if (-not $cueAlbumTitle) { $cueAlbumTitle = $cueBase }
    $outdir = Join-Path $dir (Sanitize-Name $cueAlbumTitle)
    $cover = $null
    foreach ($cf in "folder.jpg", "cover.jpg", "front.jpg") {
        $p = Join-Path $dir $cf
        if (Test-Path -LiteralPath $p) { $cover = $p; break }
    }

    $n = $cfg.Tracks.Count
    Write-Host ("== {0}" -f $displayName)
    if ($job.Kind -eq 'file') { Write-Host ("   CUE 编码: {0}" -f $script:LastCueEncoding) }
    foreach ($a in ($audioMap.Values | Sort-Object -Unique)) {
        Write-Host ("   音频: {0}" -f (Split-Path -Leaf $a))
    }
    Write-Host ("   输出: {0}  ({1} 首)" -f $outdir, $n)
    $cueCount++

    for ($i = 0; $i -lt $n; $i++) {
        $t = $cfg.Tracks[$i]
        if ($null -eq $t.Index) { continue }
        $fnm = [string]$t.File
        if (-not $audioMap.ContainsKey($fnm)) { continue }
        $info = [double]$infoMap[$fnm]
        $start = [double]$t.Index / 75.0

        $sameFileNext = $false
        if ($i + 1 -lt $n) {
            $nt = $cfg.Tracks[$i + 1]
            if (([string]$nt.File) -eq $fnm -and $null -ne $nt.Index) { $sameFileNext = $true }
        }
        if ($sameFileNext) {
            $end = [double]$cfg.Tracks[$i + 1].Index / 75.0
        } else {
            $end = $info
        }
        if ($end -le $start) { continue }

        $artist = $t.Performer
        if (-not $artist) { $artist = $cfg.Performer }
        $title = $t.Title
        if (-not $title) { $title = ("Track {0:D2}" -f $t.Num) }
        if ($job.DiscTotal -gt 1) {
            $outName = ("({0}-{1:D2}) [{2}] {3}.flac" -f $job.Disc, $t.Num, (Sanitize-Name $artist), (Sanitize-Name $title))
        } else {
            $outName = ("({0:D2}) [{1}] {2}.flac" -f $t.Num, (Sanitize-Name $artist), (Sanitize-Name $title))
        }

        $task = New-Object PSObject -Property @{
            Audio = $audioMap[$fnm]; Start = $start; Dur = ($end - $start);
            Out = (Join-Path $outdir $outName);
            Title = $title; Artist = $artist; Num = $t.Num; TrackTotal = $n;
            Album = $album; AlbumArtist = $cfg.Performer; Date = $cfg.Date;
            Genre = $cfg.Genre; Event = $event; Disc = $job.Disc; DiscTotal = $job.DiscTotal;
            Cover = $cover
        }
        [void]$tasks.Add($task)

        if ($DryRun) {
            Write-Host ("   {0:D2}  {1,7:N2}s  {2}" -f $t.Num, $task.Dur, $outName)
        }
    }
}

if ($DryRun) {
    Write-Host ""
    Write-Host ("模拟完成：{0} 张盘，共 {1} 首。去掉 -DryRun 即开始。" -f $cueCount, $tasks.Count)
    exit 0
}
if ($tasks.Count -eq 0) { Fail "没有可处理的曲目。" }

# ---------- 开始分轨 ----------
$done = 0
$skipped = 0
$failed = 0
$totalTasks = $tasks.Count

for ($i = 0; $i -lt $totalTasks; $i++) {
    $t = $tasks[$i]
    $label = Split-Path -Leaf $t.Out

    if (Test-Path -LiteralPath $t.Out) {
        $have = Get-Duration $t.Out
        if ($null -ne $have -and [math]::Abs($have - $t.Dur) -le 0.05) {
            $skipped++
            Write-Host ("[{0}/{1}] 跳过已存在  {2}" -f ($i + 1), $totalTasks, $label)
            continue
        }
    }

    $parent = Split-Path -Parent $t.Out
    if (-not (Test-Path -LiteralPath $parent)) {
        [void](New-Item -ItemType Directory -Path $parent -Force)
    }
    $tmp = $t.Out + ".part"
    $culture = [System.Globalization.CultureInfo]::InvariantCulture
    $ss = [string]::Format($culture, "{0:F6}", $t.Start)
    $durStr = [string]::Format($culture, "{0:F6}", $t.Dur)

    $ffArgs = New-Object System.Collections.ArrayList
    foreach ($a in "-hide_banner", "-loglevel", "error", "-y", "-ss", $ss, "-i", $t.Audio) {
        [void]$ffArgs.Add($a)
    }
    if ($t.Cover) { [void]$ffArgs.Add("-i"); [void]$ffArgs.Add($t.Cover) }
    [void]$ffArgs.Add("-map"); [void]$ffArgs.Add("0:a")
    if ($t.Cover) {
        foreach ($a in "-map", "1:v", "-c:v", "copy", "-disposition:v", "attached_pic") {
            [void]$ffArgs.Add($a)
        }
    }
    foreach ($a in "-c:a", "flac", "-map_metadata", "-1", "-f", "flac") {
        [void]$ffArgs.Add($a)
    }
    Add-Meta $ffArgs "TITLE" $t.Title
    Add-Meta $ffArgs "ARTIST" $t.Artist
    Add-Meta $ffArgs "ALBUM" $t.Album
    Add-Meta $ffArgs "ALBUMARTIST" $t.AlbumArtist
    Add-Meta $ffArgs "DATE" $t.Date
    Add-Meta $ffArgs "GENRE" $t.Genre
    Add-Meta $ffArgs "DISCNUMBER" $t.Disc
    Add-Meta $ffArgs "DISCTOTAL" $t.DiscTotal
    Add-Meta $ffArgs "TRACKNUMBER" $t.Num
    Add-Meta $ffArgs "TRACKTOTAL" $t.TrackTotal
    Add-Meta $ffArgs "EVENT" $t.Event
    [void]$ffArgs.Add("-t")
    [void]$ffArgs.Add($durStr)
    [void]$ffArgs.Add($tmp)

    try {
        $argArray = $ffArgs.ToArray()
        & ffmpeg @argArray
        if ($LASTEXITCODE -ne 0) { throw "ffmpeg 退出码 $LASTEXITCODE" }
        $got = Get-Duration $tmp
        if ($null -eq $got -or [math]::Abs($got - $t.Dur) -gt 0.05) {
            throw ("时长不符（得到 {0}，应为 {1:N3}）" -f $got, $t.Dur)
        }
        Move-Item -LiteralPath $tmp -Destination $t.Out -Force
        $done++
        Write-Host ("[{0}/{1}] 完成  {2}" -f ($i + 1), $totalTasks, $label)
    } catch {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force }
        $failed++
        Write-Host ("[{0}/{1}] 失败  {2}  ({3})" -f ($i + 1), $totalTasks, $label, $_.Exception.Message) -ForegroundColor Yellow
    }
}

Write-Host ""
Write-Host ("完成：新生成 {0}，跳过 {1}，失败 {2}" -f $done, $skipped, $failed)
if ($failed -gt 0) { exit 1 }
exit 0
