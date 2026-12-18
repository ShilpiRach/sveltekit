param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern("^https?://")]
    [string]$BaseUrl,

    # Origin header sent with form POSTs. Defaults to the origin of BaseUrl, which is
    # what a browser sends. Override only when a local proxy claims a different scheme.
    [ValidatePattern("^https?://")]
    [string]$Origin
)

$ErrorActionPreference = "Stop"
$base = $BaseUrl.TrimEnd("/")
if (-not $Origin) {
    $Origin = ([Uri]$base).GetLeftPart([UriPartial]::Authority)
}
$Origin = $Origin.TrimEnd("/")

$handler = [System.Net.Http.HttpClientHandler]::new()
$handler.AllowAutoRedirect = $false
$client = [System.Net.Http.HttpClient]::new($handler)
$client.Timeout = [TimeSpan]::FromSeconds(60)

function Send-Request {
    param(
        [string]$Method = "GET",
        [string]$Path,
        [hashtable]$Headers = @{},
        [hashtable]$Form
    )

    $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::new($Method), "$base$Path")
    foreach ($header in $Headers.GetEnumerator()) {
        [void]$request.Headers.TryAddWithoutValidation($header.Key, $header.Value)
    }
    if ($Form) {
        $pairs = [System.Collections.Generic.List[System.Collections.Generic.KeyValuePair[string, string]]]::new()
        foreach ($field in $Form.GetEnumerator()) {
            $pairs.Add([System.Collections.Generic.KeyValuePair[string, string]]::new($field.Key, $field.Value))
        }
        $request.Content = [System.Net.Http.FormUrlEncodedContent]::new($pairs)
    }

    try {
        $response = $client.SendAsync($request).GetAwaiter().GetResult()
    }
    catch {
        throw "$Method $Path failed: $($_.Exception.Message)"
    }

    $values = @{}
    foreach ($header in $response.Headers) { $values[$header.Key.ToLowerInvariant()] = $header.Value -join "," }
    foreach ($header in $response.Content.Headers) { $values[$header.Key.ToLowerInvariant()] = $header.Value -join "," }

    [pscustomobject]@{
        Status  = [int]$response.StatusCode
        Headers = $values
        Body    = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    }
}

function Assert-Response {
    param(
        [string]$Path,
        [int]$ExpectedStatus,
        [string]$ExpectedContent,
        [hashtable]$ExpectedHeaders = @{},
        [string]$Method = "GET",
        [hashtable]$RequestHeaders = @{},
        [hashtable]$Form,
        [string]$Label
    )

    $response = Send-Request -Method $Method -Path $Path -Headers $RequestHeaders -Form $Form

    if ($response.Status -ne $ExpectedStatus) {
        $snippet = $response.Body.Substring(0, [Math]::Min(200, $response.Body.Length))
        throw "$Method $Path returned $($response.Status); expected $ExpectedStatus. Body: $snippet"
    }

    if ($ExpectedContent -and $response.Body -notmatch [regex]::Escape($ExpectedContent)) {
        throw "$Method $Path did not contain expected content: $ExpectedContent"
    }

    foreach ($header in $ExpectedHeaders.GetEnumerator()) {
        $actual = $response.Headers[$header.Key.ToLowerInvariant()]
        if ($actual -notlike $header.Value) {
            throw "$Method $Path header $($header.Key) was '$actual'; expected '$($header.Value)'."
        }
    }

    $name = if ($Label) { $Label } else { "$Method $Path" }
    Write-Host "PASS $name ($ExpectedStatus)"
    $response
}

function Assert-Streaming {
    param(
        [string]$Path,
        [string]$FirstMarker,
        [string]$FinalMarker,
        [string]$ExpectedContentType
    )

    $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Get, "$base$Path")
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $response = $client.SendAsync($request, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
    if ([int]$response.StatusCode -ne 200) {
        throw "$Path returned $([int]$response.StatusCode); expected 200."
    }

    $contentType = $response.Content.Headers.ContentType.MediaType
    if ($ExpectedContentType -and $contentType -ne $ExpectedContentType) {
        throw "$Path content type was '$contentType'; expected '$ExpectedContentType'."
    }

    $stream = $response.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
    $buffer = [byte[]]::new(8192)
    $text = [System.Text.StringBuilder]::new()
    $firstMs = $null
    while (($read = $stream.Read($buffer, 0, $buffer.Length)) -gt 0) {
        [void]$text.Append([System.Text.Encoding]::UTF8.GetString($buffer, 0, $read))
        if ($null -eq $firstMs -and $text.ToString().Contains($FirstMarker)) {
            $firstMs = $watch.ElapsedMilliseconds
        }
    }
    $totalMs = $watch.ElapsedMilliseconds
    $stream.Dispose()
    $response.Dispose()

    $body = $text.ToString()
    if ($null -eq $firstMs) { throw "$Path never emitted '$FirstMarker'." }
    if (-not $body.Contains($FinalMarker)) { throw "$Path did not finish with '$FinalMarker'." }
    $gap = $totalMs - $firstMs
    if ($gap -lt 1000) {
        throw "$Path appears buffered: first bytes at $firstMs ms, complete at $totalMs ms (gap $gap ms < 1000 ms)."
    }

    Write-Host "PASS $Path streamed (first '$FirstMarker' at $firstMs ms, complete at $totalMs ms)"
    $body
}

try {
    Assert-Response -Path "/" -ExpectedStatus 200 -ExpectedContent "SvelteKit is running" | Out-Null
    Assert-Response -Path "/" -ExpectedStatus 200 -ExpectedContent "/_app/immutable/" -Label "GET / references client bundles" | Out-Null

    $first = Assert-Response -Path "/dynamic" -ExpectedStatus 200 -ExpectedContent "Dynamic server-rendered page"
    $second = Assert-Response -Path "/dynamic" -ExpectedStatus 200 -ExpectedContent "Dynamic server-rendered page"
    $idPattern = 'data-testid="request-id">([^<]+)<'
    $firstId = [regex]::Match($first.Body, $idPattern).Groups[1].Value
    $secondId = [regex]::Match($second.Body, $idPattern).Groups[1].Value
    if (-not $firstId -or $firstId -eq $secondId) { throw "/dynamic did not render per-request data." }
    Write-Host "PASS /dynamic renders per request ($firstId != $secondId)"

    Assert-Response -Path "/products/widget-1" -ExpectedStatus 200 -ExpectedContent "Widget 1" | Out-Null
    Assert-Response -Path "/products/unknown" -ExpectedStatus 404 -ExpectedContent "SvelteKit page not found" | Out-Null
    Assert-Response -Path "/missing-page" -ExpectedStatus 404 -ExpectedContent "SvelteKit page not found" | Out-Null

    Assert-Response -Path "/api/health" -ExpectedStatus 200 -ExpectedContent '"status":"ok"' | Out-Null
    $version = Assert-Response -Path "/api/version" -ExpectedStatus 200 -ExpectedContent '"app":"sveltekit"'
    $versionJson = $version.Body | ConvertFrom-Json
    if (-not $versionJson.frameworkVersion -or -not $versionJson.runtimeVersion) { throw "/api/version is missing version fields." }
    Write-Host "PASS /api/version reports SvelteKit $($versionJson.frameworkVersion), Svelte $($versionJson.svelteVersion), Node.js $($versionJson.runtimeVersion); SvelteKit origin $($versionJson.requestOrigin)"

    Assert-Response -Path "/middleware-check" -ExpectedStatus 200 -ExpectedContent "Hook check reached the SvelteKit router" -ExpectedHeaders @{
        "x-builder-apps-proxy" = "active"
    } | Out-Null

    Assert-Response -Path "/favicon.svg" -ExpectedStatus 200 -ExpectedContent "<svg" -ExpectedHeaders @{
        "content-type" = "image/svg+xml*"
    } | Out-Null

    $redirect = Assert-Response -Path "/legacy" -ExpectedStatus 307
    if ($redirect.Headers["location"] -ne "/") { throw "/legacy redirected to '$($redirect.Headers["location"])'; expected '/'." }
    Write-Host "PASS /legacy (307 -> /)"

    Assert-Response -Path "/form" -ExpectedStatus 200 -ExpectedContent "Submit data with a form action" | Out-Null
    Assert-Response -Method POST -Path "/form" -ExpectedStatus 200 -ExpectedContent "Form action received: Builder" `
        -RequestHeaders @{ Origin = $Origin } -Form @{ name = "Builder" } `
        -Label "POST /form (HTML form, Origin $Origin)" | Out-Null

    $enhanced = Assert-Response -Method POST -Path "/form" -ExpectedStatus 200 -ExpectedContent '"type":"success"' `
        -RequestHeaders @{ Origin = $Origin; Accept = "application/json"; "x-sveltekit-action" = "true" } `
        -Form @{ name = "Enhanced" } -Label "POST /form (use:enhance fetch, Origin $Origin)"
    if ($enhanced.Body -notmatch "Form action received: Enhanced") { throw "Enhanced form action did not return the greeting." }

    Assert-Response -Method POST -Path "/form" -ExpectedStatus 400 -ExpectedContent "Enter a name from 1 to 40 characters." `
        -RequestHeaders @{ Origin = $Origin } -Form @{ name = "" } -Label "POST /form validation failure" | Out-Null

    Assert-Response -Method POST -Path "/form" -ExpectedStatus 403 -ExpectedContent "Cross-site POST form submissions are forbidden" `
        -RequestHeaders @{ Origin = "https://evil.example" } -Form @{ name = "Mallory" } `
        -Label "POST /form cross-origin rejected (Origin https://evil.example)" | Out-Null

    Assert-Streaming -Path "/streaming" -FirstMarker "Streaming shell rendered" -FinalMarker "Deferred data resolved" `
        -ExpectedContentType "text/html" | Out-Null

    $events = Assert-Streaming -Path "/api/stream" -FirstMarker "chunk 1 of 5" -FinalMarker "chunk 5 of 5" `
        -ExpectedContentType "text/event-stream"
    $count = ([regex]::Matches($events, "data: chunk \d of 5")).Count
    if ($count -ne 5) { throw "/api/stream emitted $count chunks; expected 5." }
    Write-Host "PASS /api/stream emitted 5 chunks"
}
finally {
    $client.Dispose()
    $handler.Dispose()
}

Write-Host "All SvelteKit checks passed."
