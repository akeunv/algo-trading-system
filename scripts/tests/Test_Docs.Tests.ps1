# Pester tests for the checks in Test_Docs.ps1.
#
# The script checks the repository as soon as it runs, so the tests read only its function
# definitions and run them on small documents written to the test drive. Korean text is built
# from character codes, so that this file stays readable for Windows PowerShell without a BOM.

BeforeAll {
    $source = Join-Path $PSScriptRoot "..\Test_Docs.ps1"
    $tree = [System.Management.Automation.Language.Parser]::ParseFile($source, [ref] $null, [ref] $null)

    foreach ($function in $tree.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false))
    {
        . ([scriptblock]::Create($function.Extent.Text))
    }


    $script:korean = -join ([char[]] @(0xD55C, 0xAD6D, 0xC5B4))
    $script:settings = -join ([char[]] @(0xC124, 0xC815))


    function write_document([string] $path, [string[]] $lines)
    {
        $full = Join-Path $TestDrive $path
        New-Item -ItemType Directory -Force (Split-Path $full -Parent) | Out-Null
        [System.IO.File]::WriteAllLines($full, $lines, (New-Object System.Text.UTF8Encoding($false)))
    }


    function english_document([string[]] $body)
    {
        @("# Guide", "", "English | [$korean](guide.ko.md)", "") + $body
    }


    function korean_document([string[]] $body)
    {
        @("# Guide", "", "[English](guide.md) | $korean", "") + $body
    }


    function problems([string[]] $paths, [switch] $require_pairs)
    {
        @(find_problems $TestDrive $paths -require_pairs:$require_pairs)
    }


    $script:body = @("## Setup", "", "| Item | Value |", "|---|---|", "| a | b |", "", "``````powershell", "Get-Item", "``````")
}




Describe "heading_anchor" {
    It "keeps letters, numbers and hyphens and joins the words with hyphens" {
        heading_anchor "3. Tune the inputs" | Should -Be "3-tune-the-inputs"
    }

    It "drops the backticks of inline code and the address of a link" {
        heading_anchor "The ``api`` table and [Grid](grid.md)" | Should -Be "the-api-table-and-grid"
    }

    It "keeps Korean letters" {
        heading_anchor "$settings (A)" | Should -Be "$settings-a"
    }
}




Describe "document_anchors" {
    It "numbers a repeated heading as GitHub does" {
        write_document "a.md" @("# A", "## Tests", "## Tests")

        $anchors = document_anchors (read_document (Join-Path $TestDrive "a.md"))

        $anchors.Keys | Sort-Object | Should -Be @("a", "tests", "tests-1")
    }
}




Describe "code_without_comment" {
    It "drops a comment after a space and the spaces before it" {
        code_without_comment "Get-Item .   # read the item" | Should -Be "Get-Item ."
    }

    It "skips a line with only a comment, but keeps an empty line" {
        code_without_comment "    # a note" | Should -BeNullOrEmpty
        $null -eq (code_without_comment "    # a note") | Should -BeTrue
        code_without_comment "" | Should -Be ""
    }

    It "keeps a # that does not follow a space" {
        code_without_comment "style a fill:#fff" | Should -Be "style a fill:#fff"
    }
}




Describe "read_document" {
    It "skips the headings and links inside a code block and counts only the table rows" {
        write_document "a.md" @("# A", "``````", "# not a heading", "[x](missing.md)", "``````", "| a |", "|---|", "| b |")

        $document = read_document (Join-Path $TestDrive "a.md")

        $document.headings.Count | Should -Be 1
        $document.links.Count | Should -Be 0
        $document.code.Count | Should -Be 1
        $document.table_rows | Should -Be 2
    }

    It "reads the links in text and the source of an image, but not a link in inline code" {
        write_document "a.md" @("# A", "[b](b.md) and ``[c](c.md)``", "<img src=""images/a.png"">")

        $targets = (read_document (Join-Path $TestDrive "a.md")).links | ForEach-Object { $_.target }

        $targets | Should -Be @("b.md", "images/a.png")
    }
}




Describe "find_problems" {
    It "finds nothing in a matching pair" {
        write_document "guide.md" (english_document $body)
        write_document "guide.ko.md" (korean_document $body)

        problems "guide.md", "guide.ko.md" | Should -BeNullOrEmpty
    }

    It "lists an English version without a Korean version only with require_pairs" {
        write_document "guide.md" @("# Guide")

        problems "guide.md" | Should -BeNullOrEmpty
        problems "guide.md" -require_pairs | Should -Match "no Korean version guide.ko.md"
    }

    It "reports a Korean version without an English version" {
        write_document "guide.ko.md" (korean_document @())

        problems "guide.ko.md" | Should -Match "no English version guide.md"
    }

    It "reports a missing or wrong language switch in either version" {
        write_document "guide.md" @("# Guide", "", "Text")
        write_document "guide.ko.md" @("# Guide", "", "[English](other.md) | $korean")

        $found = problems "guide.md", "guide.ko.md"

        ($found -join "`n") | Should -Match "(?m)^guide.md: the line after the title should be: English \| "
        ($found -join "`n") | Should -Match "(?m)^guide.ko.md: the line after the title should be: \[English\]\(guide.md\)"
    }

    It "reports different heading levels, code blocks and table rows" {
        write_document "guide.md" (english_document $body)
        write_document "guide.ko.md" (korean_document @("### Setup", "", "| a | b |", "", "``````powershell", "Get-ChildItem", "``````"))

        $found = problems "guide.md", "guide.ko.md"

        ($found -join "`n") | Should -Match "(?m)heading levels differ"
        ($found -join "`n") | Should -Match "(?m)code block 1 differs"
        ($found -join "`n") | Should -Match "(?m)1 table row\(s\), but guide.md has 2"
    }

    It "compares the code blocks without their comments, which each version writes in its language" {
        $english = @("## Setup", "", "| Item | Value |", "|---|---|", "| a | b |", "", "``````powershell", "Get-Item  # read it", "``````")
        $local = @("## Setup", "", "| Item | Value |", "|---|---|", "| a | b |", "", "``````powershell", "# $settings", "Get-Item    # $settings", "``````")
        write_document "guide.md" (english_document $english)
        write_document "guide.ko.md" (korean_document $local)

        problems "guide.md", "guide.ko.md" | Should -BeNullOrEmpty
    }

    It "reports a link to a missing file and an anchor without a heading" {
        write_document "guide.md" @("# Guide", "", "[a](missing.md) [b](other.md#nowhere) [c](other.md#setup) [d](#guide)")
        write_document "other.md" @("# Other", "## Setup")

        $found = problems "guide.md", "other.md"

        $found.Count | Should -Be 2
        ($found -join "`n") | Should -Match "(?m)missing.md does not exist"
        ($found -join "`n") | Should -Match "(?m)other.md#nowhere has no heading for #nowhere"
    }

    It "reports an English version that links to a Korean version" {
        write_document "guide.md" (english_document @("[other](other.ko.md)"))
        write_document "guide.ko.md" (korean_document @("[other](other.ko.md)"))
        write_document "other.md" @("# Other")
        write_document "other.ko.md" @("# Other")

        $found = problems "guide.md", "guide.ko.md"

        ($found -join "`n") | Should -Match "(?m)^guide.md:5: an English version links to the Korean version other.ko.md"
    }

    It "reports a Korean version that links to an English version when a Korean one exists" {
        write_document "guide.md" (english_document @("[other](other.md) [plain](plain.md)"))
        write_document "guide.ko.md" (korean_document @("[other](other.md) [plain](plain.md)"))
        write_document "other.md" @("# Other")
        write_document "other.ko.md" @("# Other")
        write_document "plain.md" @("# Plain")

        $found = problems "guide.md", "guide.ko.md", "other.md", "other.ko.md", "plain.md"

        ($found -join "`n") | Should -Match "(?m)^guide.ko.md:5: a Korean version links to other.md instead of other.ko.md"
        ($found | Where-Object { $_ -like "*plain.md*" }) | Should -BeNullOrEmpty
    }
}
