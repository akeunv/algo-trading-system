<#
.SYNOPSIS
    Check that the English and Korean versions of the Markdown documents match.

.DESCRIPTION
    Each Markdown document has an English version, X.md, and a Korean version, X.ko.md, in the
    same folder. For every document that git lists (tracked, or new and not ignored), the script
    checks the following:

    - The Korean version has an English version. Without -require_pairs, an English version
      without a Korean version is only listed, because the Korean versions are still being
      written. With -require_pairs, it counts as a problem.
    - When both versions exist, the first line after the title is the language switch:
      "English | [Korean](X.ko.md)" in the English version and "[English](X.md) | Korean" in the
      Korean version, with the word Korean written in Korean.
    - When both versions exist, they have the same heading levels in the same order, the same code
      blocks with the same content, and the same number of table rows. The comments in the code
      blocks are left out of the comparison, so that each version writes them in its own language:
      a # at the start of a line or after a space begins a comment, and a line with only a comment
      is skipped.
    - Every relative link and image points to a file that exists, and every anchor points to a
      heading in the target document.
    - Apart from the language switch, the English versions link only to English versions, and the
      Korean versions link to Korean versions when one exists.

    The script prints each problem and exits with code 1 when there is one. git must be on the
    PATH.

.PARAMETER require_pairs
    Count an English version without a Korean version as a problem.

.EXAMPLE
    .\scripts\Test_Docs.ps1

.EXAMPLE
    .\scripts\Test_Docs.ps1 -require_pairs
#>
param(
    [switch] $require_pairs
)


$ErrorActionPreference = "Stop"




function korean_path([string] $path)
{
    $path -replace "\.md$", ".ko.md"
}


function is_korean([string] $path)
{
    $path -like "*.ko.md"
}


function code_without_comment([string] $line)
{
    $code = ($line -replace '(^|\s)#.*$', '').TrimEnd()

    if (!$code -and $line.Trim())
    {
        return $null
    }

    $code
}


function read_document([string] $path)
{
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $lines = [System.IO.File]::ReadAllLines($path, $utf8)
    $document = @{
        title_line = -1
        headings   = @()
        code       = @()
        table_rows = 0
        links      = @()
        lines      = $lines
    }
    $fence = $null
    $block = @()

    for ($i = 0; $i -lt $lines.Count; $i++)
    {
        $line = $lines[$i]

        if ($fence)
        {
            if ($line.Trim() -eq $fence)
            {
                $document.code += , ($block -join "`n")
                $fence = $null
            }
            else
            {
                $code = code_without_comment $line

                if ($null -ne $code)
                {
                    $block += $code
                }
            }

            continue
        }

        if ($line -match "^\s*(``````+|~~~+)")
        {
            $fence = $Matches[1]
            $block = @($line.Trim())
            continue
        }

        if ($line -match "^(#{1,6})\s+(.*)$")
        {
            if ($Matches[1].Length -eq 1 -and $document.title_line -lt 0)
            {
                $document.title_line = $i
            }

            $document.headings += , @{ level = $Matches[1].Length; text = $Matches[2].Trim() }
        }

        if ($line -match "^\s*\|" -and $line -notmatch "^\s*\|[\s:|-]+\|\s*$")
        {
            $document.table_rows++
        }

        $text = $line -replace "``[^``]*``", ""

        foreach ($match in [regex]::Matches($text, "\]\(([^)\s]+)\)|\bsrc=""([^""]+)"""))
        {
            $target = if ($match.Groups[1].Success) { $match.Groups[1].Value } else { $match.Groups[2].Value }
            $document.links += , @{ line = $i; target = $target }
        }
    }

    $document
}


function heading_anchor([string] $text)
{
    $plain = $text -replace "\[([^\]]*)\]\([^)]*\)", '$1'
    $plain = $plain.ToLowerInvariant() -replace "[^\p{L}\p{M}\p{N}\p{Pc} -]", ""
    $plain -replace " ", "-"
}


function document_anchors($document)
{
    $anchors = @{}

    foreach ($heading in $document.headings)
    {
        $anchor = heading_anchor $heading.text
        $name = $anchor
        $count = 0

        while ($anchors.ContainsKey($name))
        {
            $count++
            $name = "$anchor-$count"
        }

        $anchors[$name] = $true
    }

    $anchors
}


function switch_line([string] $path)
{
    $name = Split-Path $path -Leaf
    $korean = -join ([char[]] @(0xD55C, 0xAD6D, 0xC5B4))

    if (is_korean $path)
    {
        "[English]($($name -replace "\.ko\.md$", ".md")) | $korean"
    }
    else
    {
        "English | [$korean]($(korean_path $name))"
    }
}


function first_line_after_title($document)
{
    for ($i = $document.title_line + 1; $i -lt $document.lines.Count; $i++)
    {
        if ($document.lines[$i].Trim())
        {
            return @{ line = $i; text = $document.lines[$i].Trim() }
        }
    }

    $null
}


function check_switch([string] $path, $document)
{
    $expected = switch_line $path
    $first = if ($document.title_line -ge 0) { first_line_after_title $document } else { $null }

    if (!$first -or $first.text -ne $expected)
    {
        "${path}: the line after the title should be: $expected"
    }
}


function check_pair([string] $english_path, $english, [string] $korean_path, $korean)
{
    $levels = { param($document) ($document.headings | ForEach-Object { $_.level }) -join "," }

    if ((& $levels $english) -ne (& $levels $korean))
    {
        "${korean_path}: the heading levels differ from $english_path"
    }

    if ($english.code.Count -ne $korean.code.Count)
    {
        "${korean_path}: $($korean.code.Count) code block(s), but $english_path has $($english.code.Count)"
    }
    else
    {
        for ($i = 0; $i -lt $english.code.Count; $i++)
        {
            if ($english.code[$i] -cne $korean.code[$i])
            {
                "${korean_path}: code block $($i + 1) differs from $english_path"
            }
        }
    }

    if ($english.table_rows -ne $korean.table_rows)
    {
        "${korean_path}: $($korean.table_rows) table row(s), but $english_path has $($english.table_rows)"
    }
}


function check_links([string] $root, [string] $path, $document, $documents)
{
    $folder = Split-Path (Join-Path $root $path) -Parent
    $language_line = first_line_after_title $document

    foreach ($link in $document.links)
    {
        $target = $link.target
        $where = "${path}:$($link.line + 1)"

        if ($target -match "^[a-z]+:" -or $target.StartsWith("//"))
        {
            continue
        }

        $file, $anchor = $target -split "#", 2
        $full = if ($file) { [System.IO.Path]::GetFullPath((Join-Path $folder ([uri]::UnescapeDataString($file)))) } else { Join-Path $root $path }

        if (!(Test-Path -LiteralPath $full))
        {
            "${where}: $target does not exist"
            continue
        }

        $relative = $full.Substring($root.Length).TrimStart("\", "/") -replace "\\", "/"
        $on_switch = $language_line -and $link.line -eq $language_line.line

        if ($relative -like "*.md" -and !$on_switch)
        {
            if (!(is_korean $path) -and (is_korean $relative))
            {
                "${where}: an English version links to the Korean version $relative"
            }
            elseif ((is_korean $path) -and !(is_korean $relative) -and $documents.ContainsKey((korean_path $relative)))
            {
                "${where}: a Korean version links to $relative instead of $(korean_path $relative)"
            }
        }

        if ($anchor -and $relative -like "*.md")
        {
            $anchors = document_anchors (read_document $full)

            if (!$anchors.ContainsKey([uri]::UnescapeDataString($anchor)))
            {
                "${where}: $target has no heading for #$anchor"
            }
        }
    }
}


function find_problems([string] $root, [string[]] $paths, [switch] $require_pairs)
{
    $documents = @{}

    foreach ($path in $paths)
    {
        $documents[$path] = read_document (Join-Path $root $path)
    }

    foreach ($path in $paths | Sort-Object)
    {
        $document = $documents[$path]

        if (is_korean $path)
        {
            $english_path = $path -replace "\.ko\.md$", ".md"

            if (!$documents.ContainsKey($english_path))
            {
                "${path}: no English version $english_path"
            }
            else
            {
                check_switch $path $document
                check_pair $english_path $documents[$english_path] $path $document
            }
        }
        elseif ($documents.ContainsKey((korean_path $path)))
        {
            check_switch $path $document
        }
        elseif ($require_pairs)
        {
            "${path}: no Korean version $(korean_path $path)"
        }

        check_links $root $path $document $documents
    }
}




$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

Push-Location $root
$paths = @(git ls-files --cached --others --exclude-standard "*.md" | Where-Object { Test-Path -LiteralPath $_ })
Pop-Location

$problems = @(find_problems $root $paths -require_pairs:$require_pairs)
$missing = @($paths | Where-Object { !(is_korean $_) -and $paths -notcontains (korean_path $_) })

if (!$require_pairs -and $missing.Count)
{
    Write-Host "$($missing.Count) document(s) without a Korean version yet:"
    $missing | ForEach-Object { Write-Host "  $_" }
}

if ($problems.Count)
{
    $problems | ForEach-Object { Write-Host $_ }
    Write-Host "$($problems.Count) problem(s) in the Markdown documents" -ForegroundColor red
    exit 1
}

Write-Host "All $($paths.Count) Markdown documents match their links and pairs" -ForegroundColor green
