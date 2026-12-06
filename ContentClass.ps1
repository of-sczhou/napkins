Class Record {
    [string[]]$Tag
    [string]$Task
    [string]$Content
}

[Record[]]$Records = @()

$Data = Get-Content C:\Scripts\napkins\base.txt -raw -Encoding UTF8
$Data -split "#<>`r`n" | % {
    If ($_) {
        $RecordObject = ($_.TrimEnd("`r`n")) -split "`r`n"
        $Records += New-Object -TypeName Record -Property @{Tag = [String[]]((($RecordObject | ? {$_ -like "#@#*"}) -split "#@#") | ? {$_ -ne ""}) ; Task = [String](($RecordObject | ? {$_ -like "#-#*"}) -replace "#-#","") ; Content = [String](($RecordObject | ? {($_ -notlike "#@#*") -and ($_ -notlike "#-#*")}) -join "`r`n")}
    }
}

$Records