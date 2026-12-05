<#
.SYNOPSIS
    邀请队友加入 WeInsight 仓库，并授予 write（push）权限。

.DESCRIPTION
    调用 GitHub REST API 批量邀请协作者。已加入或已邀请的用户会被跳过。

.EXAMPLE
    $env:GITHUB_TOKEN = "ghp_xxx"
    .\scripts\invite-collaborators.ps1 -Users alice,bob

.EXAMPLE
    .\scripts\invite-collaborators.ps1 -Users alice -Permission maintain
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string[]] $Users,

    [string] $Owner = 'ksy2945gsr-source',
    [string] $Repo = 'WeInsight',

    [ValidateSet('pull', 'triage', 'push', 'maintain', 'admin')]
    [string] $Permission = 'push'
)

$ErrorActionPreference = 'Stop'

$token = if ($env:GITHUB_TOKEN) { $env:GITHUB_TOKEN } elseif ($env:GH_TOKEN) { $env:GH_TOKEN } else { $null }
if (-not $token) {
    throw '缺少凭据：请先设置 $env:GITHUB_TOKEN（需要 repo 权限的 classic PAT）。'
}

$headers = @{
    Authorization          = "Bearer $token"
    Accept                 = 'application/vnd.github+json'
    'X-GitHub-Api-Version' = '2022-11-28'
    'User-Agent'           = 'WeInsight-inviter'
}

$apiBase = "https://api.github.com/repos/$Owner/$Repo"
$body = @{ permission = $Permission } | ConvertTo-Json -Compress

foreach ($user in $Users) {
    $user = $user.Trim().TrimStart('@')
    if (-not $user) { continue }

    try {
        Invoke-RestMethod -Uri "$apiBase/collaborators/$user" -Method Put `
            -Headers $headers -Body $body -ContentType 'application/json' | Out-Null

        Write-Host "[邀请已发送] $user  ->  $Permission" -ForegroundColor Green
    }
    catch {
        $status = $null
        if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode }

        switch ($status) {
            204 { Write-Host "[已是协作者] $user" -ForegroundColor Yellow }
            404 { Write-Host "[用户不存在] $user" -ForegroundColor Red }
            422 { Write-Host "[无法邀请] $user（可能已有更高权限或邀请待接受）" -ForegroundColor Yellow }
            default {
                Write-Host "[失败 $status] $user : $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    }
}

Write-Host ''
Write-Host "查看待接受的邀请： https://github.com/$Owner/$Repo/settings/access" -ForegroundColor Cyan
Write-Host "对方需在 GitHub 邮件或 https://github.com/notifications 中接受邀请后生效。" -ForegroundColor Cyan
