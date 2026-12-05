# format.ps1 : Convert UTF-16 LE to UTF-8, wrap MQL5 literals safely, and format code

$extensions = @("*.cpp", "*.hpp", "*.c", "*.h", "*.mq5", "*.mqh")
$files = Get-ChildItem -Recurse -Include $extensions

if ($files.Count -eq 0)
{
    Write-Host "No target source files found." -ForegroundColor Yellow
    exit
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$convertedCount = 0
$wrappedLinesCount = 0

foreach ($file in $files)
{
    $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
    
    # 1. Detect UTF-16 LE BOM (FF FE) and convert to UTF-8 without BOM
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE)
    {
        $content = [System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::Unicode)
        [System.IO.File]::WriteAllText($file.FullName, $content, $utf8NoBom)
        Write-Host "[Converted to UTF-8] $($file.Name)" -ForegroundColor Cyan
        $convertedCount++
    }

    # 2. Wrap MQL5 D'...' and C'...' literals with // clang-format off & on
    $lines = [System.IO.File]::ReadAllLines($file.FullName, $utf8NoBom)
    $newLines = New-Object System.Collections.Generic.List[string]
    $modified = $false

    for ($i = 0; $i -lt $lines.Count; $i++)
    {
        $line = $lines[$i]
        $trimmed = $line.Trim()

        # Skip comment lines themselves to avoid matching inside // clang-format off
        if ($trimmed.StartsWith("//"))
        {
            $newLines.Add($line)
            continue
        }

        # Extract code part before inline comment
        $codePart = ($line -split "//")[0]

        if ($codePart -match "\b([DC])\s*'[^']*'")
        {
            # Fix broken spacing if clang-format previously split D '...' or C '...'
            $fixedLine = $line -replace "\b([DC])\s+'([^']*)'", '$1''$2'''
            if ($fixedLine -ne $line)
            {
                $line = $fixedLine
                $modified = $true
            }

            # Check if already wrapped by // clang-format off
            $prevLine = if ($newLines.Count -gt 0) { $newLines[$newLines.Count - 1].Trim() } else { "" }
            if ($prevLine -ne "// clang-format off")
            {
                $indent = ""
                if ($line -match "^(\s*)")
                {
                    $indent = $matches[1]
                }
                $newLines.Add("$indent// clang-format off")
                $newLines.Add($line)
                $newLines.Add("$indent// clang-format on")
                $modified = $true
                $wrappedLinesCount++
                continue
            }
        }

        $newLines.Add($line)
    }

    if ($modified)
    {
        [System.IO.File]::WriteAllLines($file.FullName, $newLines, $utf8NoBom)
        Write-Host "[Protected MQL5 Literals] $($file.Name)" -ForegroundColor Magenta
    }

    # 3. Run clang-format in-place
    clang-format -i $file.FullName
}

Write-Host "`nFormatted $($files.Count) file(s) successfully! (UTF-8 converted: $convertedCount, MQL5 literals protected: $wrappedLinesCount)" -ForegroundColor Green
