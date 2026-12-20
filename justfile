set windows-shell := ["powershell.exe", "-NoLogo", "-NoProfile", "-Command"]

version := "0.18.0"
sha256 := "0cc6078ffaf398b6332ec9bd5ebe5679afb0b1f73700c0f52fb8b345a62c1646"
ext := if os() == "windows" { ".exe" } else { "" }
local_lin := "./.lin/bin/lin" + ext
lin := if path_exists(local_lin) == "true" { local_lin } else { "lin" }
nested_lin := if path_exists(local_lin) == "true" { "../../" + local_lin } else { "lin" }

default:
    @just --list

# 安装官方 Windows x64 工具链到本项目，不改系统 PATH
[windows]
setup:
    @$ErrorActionPreference = 'Stop'; \
    $pkg = 'lin-{{version}}-windows-x86_64'; \
    $zip = ".lin/tmp/$pkg.zip"; $stage = ".lin/tmp/sdk/$pkg"; \
    New-Item -ItemType Directory -Force -Path .lin/bin,.lin/tmp/sdk | Out-Null; \
    $sha = [System.Security.Cryptography.SHA256]::Create(); \
    $digest = { [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $zip).Path))).Replace('-', '') }; \
    if (!(Test-Path -LiteralPath $zip) -or (& $digest) -ne '{{sha256}}') { \
        $url = "https://github.com/linlang-dev/lin/releases/download/{{version}}/$pkg.zip"; \
        curl.exe -fSL --retry 2 -o $zip $url; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } \
    }; \
    if ((& $digest) -ne '{{sha256}}') { throw 'Lin release SHA-256 mismatch' }; \
    $sha.Dispose(); tar.exe -xf $zip -C .lin/tmp/sdk; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }; \
    foreach ($dir in @('core', 'std', 'runtime')) { Copy-Item -LiteralPath "$stage/$dir" -Destination .lin -Recurse -Force }; \
    Copy-Item -LiteralPath "$stage/bin/lin.exe" -Destination .lin/bin/lin.exe -Force; \
    & './.lin/bin/lin.exe' version


[unix]
setup:
    sh scripts/setup.sh

app := "./.lin/bin/rv32" + ext

check:
    {{lin}} check --deny-warnings

test *args:
    {{lin}} test {{args}}

build:
    {{lin}} build -o {{app}}

run *args: build
    {{app}} {{args}}

# 由 Lin 交叉编译独立 RV32IM 色卡
example:
    cd examples/ramfb; {{nested_lin}} build --target riscv32-none --bare --soft-float -o ../../.lin/bin/ramfb.elf

demo: build example
    {{app}} .lin/bin/ramfb.elf

# 无窗口测试可在 CI 中运行
verify: check test build example
    {{app}} .lin/bin/ramfb.elf --headless --stats --ppm .lin/bin/card.ppm

# 使用当前桌面执行隐藏窗口测试
smoke: build example
    {{app}} .lin/bin/ramfb.elf --smoke --stats

[windows]
fmt:
    @Get-ChildItem -LiteralPath src,examples -Recurse -File -Filter '*.lin' | ForEach-Object { & '{{lin}}' fmt -w $_.FullName; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } }

[unix]
fmt:
    find src examples -name '*.lin' -exec {{lin}} fmt -w {} \;

[windows]
package: verify
    @Compress-Archive -LiteralPath .lin/bin/rv32.exe,.lin/bin/ramfb.elf,README.md,docs -DestinationPath .lin/rv32-windows-x64.zip -Force

[unix]
package: verify
    tar -czf .lin/rv32-$(uname -s)-$(uname -m).tar.gz README.md docs -C .lin/bin rv32 ramfb.elf
