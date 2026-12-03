param(
    [ValidateSet("DryRun", "Apply")]
    [string]$Mode = "DryRun",
    [string]$DatasetDir = "dataset/full",
    [string]$Table = "PlanToxiFindPlants",
    [string]$Bucket = "your-plant-toxifind-uploads-bucket",
    [string]$Prefix = "plant-references-full",
    [string]$Region = "ap-southeast-1",
    [string]$ManifestDir = "backend/backups",
    [ValidateRange(1, 2)]
    [int]$MaxImages = 2,
    [switch]$Replace
)

$ErrorActionPreference = "Stop"
$imageExtensions = @(".jpg", ".jpeg", ".png", ".webp")

function Convert-DynamoValue($Value) {
    if ($null -ne $Value.S) { return [string]$Value.S }
    if ($null -ne $Value.N) {
        if ([string]$Value.N -match "\.") { return [double]$Value.N }
        return [int]$Value.N
    }
    if ($null -ne $Value.BOOL) { return [bool]$Value.BOOL }
    if ($null -ne $Value.L) {
        $items = @()
        foreach ($item in $Value.L) {
            $items += Convert-DynamoValue $item
        }
        return $items
    }
    if ($null -ne $Value.M) {
        $map = @{}
        foreach ($prop in $Value.M.PSObject.Properties) {
            $map[$prop.Name] = Convert-DynamoValue $prop.Value
        }
        return $map
    }
    return $null
}

function Convert-DynamoItem($Item) {
    $result = @{}
    foreach ($prop in $Item.PSObject.Properties) {
        $result[$prop.Name] = Convert-DynamoValue $prop.Value
    }
    return $result
}

function Normalize-Name([string]$Name) {
    if ([string]::IsNullOrWhiteSpace($Name)) { return "" }
    $normalized = $Name.ToLowerInvariant() -replace "[^a-z0-9]+", "_"
    return $normalized.Trim("_")
}

function Get-FolderCandidates($Plant) {
    $scientific = [string]$Plant.scientific_name
    $common = [string]$Plant.common_name
    $candidates = New-Object System.Collections.Generic.List[string]

    foreach ($candidate in @((Normalize-Name $scientific), (Normalize-Name $common))) {
        if ($candidate -and -not $candidates.Contains($candidate)) { $candidates.Add($candidate) }
    }

    $words = @($scientific -split "\s+" | Where-Object { $_ })
    if ($words.Count -ge 1) {
        $candidate = Normalize-Name $words[0]
        if ($candidate -and -not $candidates.Contains($candidate)) { $candidates.Add($candidate) }
    }
    if ($words.Count -ge 2) {
        $second = $words[1].ToLowerInvariant().Trim(".")
        if ($second -notin @("spp", "sp", "species")) {
            $candidate = Normalize-Name (($words | Select-Object -First 2) -join " ")
            if ($candidate -and -not $candidates.Contains($candidate)) { $candidates.Add($candidate) }
        }
    }

    $baseScientific = $scientific -replace "\s+'[^']+'", ""
    if ($baseScientific -ne $scientific) {
        $candidate = Normalize-Name $baseScientific
        if ($candidate -and -not $candidates.Contains($candidate)) { $candidates.Add($candidate) }
    }

    return $candidates
}

function Get-ContentType($Path) {
    switch ([IO.Path]::GetExtension($Path).ToLowerInvariant()) {
        ".jpg" { return "image/jpeg" }
        ".jpeg" { return "image/jpeg" }
        ".png" { return "image/png" }
        ".webp" { return "image/webp" }
        default { return "application/octet-stream" }
    }
}

function Get-PublicS3Url($BucketName, $Key) {
    return "https://$BucketName.s3.amazonaws.com/$Key"
}

$datasetPath = Resolve-Path -LiteralPath $DatasetDir
$manifestPath = Join-Path $ManifestDir ("dataset_full_reference_backfill-{0}-{1}.json" -f $Mode.ToLowerInvariant(), (Get-Date -Format "yyyyMMdd-HHmmss"))
New-Item -ItemType Directory -Force -Path $ManifestDir | Out-Null

Write-Host "Scanning DynamoDB table $Table..."
$scanJson = aws dynamodb scan --table-name $Table --region $Region --output json
if ($LASTEXITCODE -ne 0) {
    throw "Failed to scan DynamoDB table $Table"
}
$scan = $scanJson | ConvertFrom-Json
$plants = @()
foreach ($item in $scan.Items) {
    $plants += Convert-DynamoItem $item
}

$folderIndex = @{}
Get-ChildItem -LiteralPath $datasetPath -Directory | Sort-Object Name | ForEach-Object {
    $folderIndex[(Normalize-Name $_.Name)] = $_
}

$plan = @()
$unmatched = @()
$alreadyHasImages = 0

foreach ($plant in ($plants | Sort-Object { $_.scientific_name })) {
    $existingImages = @($plant.image_references | Where-Object { $_ })
    if ($existingImages.Count -gt 0 -and -not $Replace) {
        $alreadyHasImages += 1
        continue
    }

    $matchedFolder = $null
    $matchedBy = $null
    foreach ($candidate in (Get-FolderCandidates $plant)) {
        if ($folderIndex.ContainsKey($candidate)) {
            $matchedFolder = $folderIndex[$candidate]
            $matchedBy = $candidate
            break
        }
    }

    if ($null -eq $matchedFolder) {
        $unmatched += $plant.scientific_name
        continue
    }

    $files = @(Get-ChildItem -LiteralPath $matchedFolder.FullName -File |
        Where-Object { $imageExtensions -contains $_.Extension.ToLowerInvariant() } |
        Sort-Object Name |
        Select-Object -First $MaxImages)

    if ($files.Count -eq 0) {
        $unmatched += $plant.scientific_name
        continue
    }

    $safeName = Normalize-Name $plant.scientific_name
    $uploads = @()
    for ($i = 0; $i -lt $files.Count; $i++) {
        $number = $i + 1
        $key = "$Prefix/$safeName/dataset_full_$number$($files[$i].Extension.ToLowerInvariant())"
        $uploads += [ordered]@{
            source = $files[$i].FullName
            s3_key = $key
            url = Get-PublicS3Url $Bucket $key
        }
    }

    $plan += [ordered]@{
        scientific_name = $plant.scientific_name
        common_name = $plant.common_name
        existing_image_count = $existingImages.Count
        folder = $matchedFolder.FullName
        matched_by = $matchedBy
        uploads = $uploads
    }
}

$manifest = [ordered]@{
    mode = $Mode
    dataset_dir = $datasetPath.Path
    table = $Table
    bucket = $Bucket
    prefix = $Prefix
    max_images = $MaxImages
    replace = [bool]$Replace
    plants_scanned = $plants.Count
    already_has_images = $alreadyHasImages
    planned_plants = $plan.Count
    planned_images = (@($plan | ForEach-Object { $_.uploads.Count }) | Measure-Object -Sum).Sum
    unmatched_plants = $unmatched
    plan = $plan
}

$manifest | ConvertTo-Json -Depth 8 | Out-File -FilePath $manifestPath -Encoding utf8

Write-Host "Plants scanned: $($manifest.plants_scanned)"
Write-Host "Already had images: $($manifest.already_has_images)"
Write-Host "Plants to backfill: $($manifest.planned_plants)"
Write-Host "Images to upload: $($manifest.planned_images)"
Write-Host "Unmatched missing-image plants: $($manifest.unmatched_plants.Count)"
Write-Host ""
Write-Host "First 20 planned backfills:"
$plan | Select-Object -First 20 | ForEach-Object {
    Write-Host ("  {0}: {1} image(s) from {2}" -f $_.scientific_name, $_.uploads.Count, (Split-Path $_.folder -Leaf))
}

if ($Mode -eq "DryRun") {
    Write-Host ""
    Write-Host "DRY RUN: no S3 uploads or DynamoDB updates were made."
    Write-Host "Manifest saved: $manifestPath"
    exit 0
}

$index = 0
foreach ($item in $plan) {
    $index += 1
    $urls = @()

    foreach ($upload in $item.uploads) {
        $contentType = Get-ContentType $upload.source
        aws s3 cp $upload.source "s3://$Bucket/$($upload.s3_key)" --region $Region --content-type $contentType --cache-control "public, max-age=31536000" | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to upload $($upload.source)"
        }
        $urls += $upload.url
    }

    $keyJson = @{ scientific_name = @{ S = [string]$item.scientific_name } } | ConvertTo-Json -Compress
    $valuesJson = @{
        ":images" = @{
            L = @($urls | ForEach-Object { @{ S = [string]$_ } })
        }
    } | ConvertTo-Json -Depth 6 -Compress

    $tempKey = Join-Path $env:TEMP ("planttoxifind-key-{0}.json" -f ([guid]::NewGuid()))
    $tempValues = Join-Path $env:TEMP ("planttoxifind-values-{0}.json" -f ([guid]::NewGuid()))
    try {
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($tempKey, $keyJson, $utf8NoBom)
        [System.IO.File]::WriteAllText($tempValues, $valuesJson, $utf8NoBom)

        aws dynamodb update-item --table-name $Table --region $Region --key "file://$tempKey" --update-expression "SET image_references = :images" --expression-attribute-values "file://$tempValues" | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to update DynamoDB item $($item.scientific_name)"
        }
    }
    finally {
        Remove-Item -LiteralPath $tempKey -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $tempValues -Force -ErrorAction SilentlyContinue
    }
    Write-Host ("[{0}/{1}] {2}: {3} image(s)" -f $index, $plan.Count, $item.scientific_name, $urls.Count)
}

Write-Host ""
Write-Host "DONE. Manifest saved: $manifestPath"
