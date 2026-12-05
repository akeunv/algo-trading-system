# PSScriptAnalyzer settings for the scripts in this folder, used by Test_Scripts.ps1 and CI.
@{
    Severity     = @("Error", "Warning")

    ExcludeRules = @(
        # The scripts are run by hand in a console, and they colour their output for the reader.
        "PSAvoidUsingWriteHost",

        # The rule does not see script parameters that are used inside the script's own functions.
        "PSReviewUnusedParameter"
    )
}
