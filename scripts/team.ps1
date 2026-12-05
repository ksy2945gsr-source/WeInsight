<#
.SYNOPSIS
    查看 WeInsight 仓库的团队与提交情况（无需打开网页）。

.DESCRIPTION
    通过 GitHub API 列出：协作者及其权限、待接受的邀请、最近提交。
    凭据优先取 $env:GITHUB_TOKEN，否则自动从 Windows 凭据管理器
    （git credential fill）读取当前账号的 token。

.EXAMPLE
    .\scripts\team.ps1
    .\scripts\team.ps1 -Commits 20
#>
[CmdletBinding()]
param(
    [string] $Owner   = 'ksy2945gsr-source',
    [string] $Repo    = 'WeInsight',
    [int]    $Commits = 10
)

$ErrorActionPreference = 'Stop'

function Get-GitHubToken {
    if ($env:GITHUB_TOKEN) { return $env:GITHUB_TOKEN }
    if ($env:GH_TOKEN)     { return $env:GH_TOKEN }

    try {
        $cred = "protocol=https`nhost=github.com`n`n" | git credential fill 2>$null
        $pass = (($cred -split "`n") | Where-Object { $_ -like 'password=*' }) -replace 'password=', ''
        if ($pass) { return $pass.Trim() }
    } catch { }

    throw '未找到 GitHub 凭据：请设置 $env:GITHUB_TOKEN，或先执行一次 git push。'
}

function Get-PermLabel($p) {
    if ($p.admin)    { return 'admin' }
    if ($p.maintain) { return 'maintain' }
    if ($p.push)     { return 'write' }
    return 'read'
}

$token = Get-GitHubToken
$headers = @{
    Authorization          = "Bearer $token"
    Accept                 = 'application/vnd.github+json'
    'X-GitHub-Api-Version' = '2022-11-28'
    'User-Agent'           = 'WeInsight-team'
}
$api = "https://api.github.com/repos/$Owner/$Repo"

$repoInfo = Invoke-RestMethod -Uri $api -Headers $headers
$vis = if ($repoInfo.private) { '私有' } else { '公开' }

Write-Host ''
Write-Host ("仓库: {0}  ({1})" -f $repoInfo.full_name, $vis) -ForegroundColor Cyan
Write-Host ("地址: {0}" -f $repoInfo.html_url) -ForegroundColor Cyan

Write-Host ''
Write-Host '协作者（已生效）' -ForegroundColor Yellow
$collab = Invoke-RestMethod -Uri "$api/collaborators" -Headers $headers
$collab | ForEach-Object {
    [pscustomobject]@{
        用户名 = $_.login
        权限   = (Get-PermLabel $_.permissions)
        主页   = $_.html_url
    }
} | Format-Table -AutoSize

Write-Host '待接受的邀请' -ForegroundColor Yellow
$inv = Invoke-RestMethod -Uri "$api/invitations" -Headers $headers
if (-not $inv -or $inv.Count -eq 0) {
    Write-Host '  （无）' -ForegroundColor DarkGray
} else {
    $inv | ForEach-Object {
        [pscustomobject]@{
            用户名   = $_.invitee.login
            权限     = (Get-PermLabel $_.permissions)
            发出时间 = $_.created_at
        }
    } | Format-Table -AutoSize
}

Write-Host ("最近 {0} 次提交" -f $Commits) -ForegroundColor Yellow
Invoke-RestMethod -Uri "$api/commits?per_page=$Commits" -Headers $headers | ForEach-Object {
    [pscustomobject]@{
        提交 = $_.sha.Substring(0, 7)
        作者 = $_.commit.author.name
        时间 = ([datetime]$_.commit.author.date).ToLocalTime().ToString('MM-dd HH:mm')
        说明 = ($_.commit.message -split "`n")[0]
    }
} | Format-Table -AutoSize

Write-Host '网页端对应位置（需能访问 github.com）' -ForegroundColor Yellow
Write-Host ("  成员管理: {0}/settings/access" -f $repoInfo.html_url)
Write-Host ("  提交记录: {0}/commits/main" -f $repoInfo.html_url)
Write-Host ("  合并请求: {0}/pulls" -f $repoInfo.html_url)
Write-Host ''
