# Lin 兼容性记录

2026-12-16 在 Windows x64（系统代码页 936）对照官方 0.9.1 与 [0.10.0](https://github.com/mogud/lin/releases/tag/0.10.0)。以下问题在 0.9.1 均可复现，0.10.0 的原样例均已通过。

## 同时使用文件级条件和 Unsafe 时的误报

Windows x64 官方 Lin 0.9.1。将以下内容保存为 `probe.lin`，运行 `lin check probe.lin`。

```lin
@file:When(BuildTarget.OS == .Windows)
@file:Unsafe

unsafe var test: I64 = 0

pub fun Main() -> I64 { test }
```

实际出现 `SEM068`，提示 `@Unsafe` 不能应用于 `GlobalVar`。只保留 `@file:Unsafe` 可以通过。保留条件注解，去掉文件级 Unsafe 并用 `unsafe test` 访问全局变量也可通过。包含结构体的 X11 绑定曾出现同类 `Struct` 诊断。

**0.10.0 已修复。** 原例的 `lin check` 和 `lin run` 均返回 0。将全局变量换成 `struct Box { val: I64 }`，入口返回 `Box { val: 7 }.val - 7`，结果相同。窗口状态已放回同时使用两个文件注解的 [windows.lin](../src/host/windows.lin)。

## Windows 路径

0.9.1 的 `std.os.Args()` 与 `std.fs` 对中文、空格和 emoji 路径的处理可参见 [tower 最小复现](https://github.com/mogud/tower/blob/main/docs/lin-issues.md)。当时使用 `GetCommandLineW` 与 `CreateFileW` 绕过。

**0.10.0 已修复。** [参数解析](../src/host/options.lin) 和 [固件读取、截图导出](../src/host/app.lin) 已统一使用 `os.Args()`、`fs.ReadText` 和 `fs.WriteBytes`。[UnicodeFramePath](../src/host/session_test.lin) 同时检查带零字节的 PPM 内容。执行 `just verify` 后，可以从仓库根目录运行以下 PowerShell 命令。

```powershell
Copy-Item -LiteralPath .lin/bin/ramfb.elf -Destination '.lin/bin/色卡 🌈 测试.elf'
./.lin/bin/rv32.exe '.lin/bin/色卡 🌈 测试.elf' --stats --ppm '.lin/bin/屏幕 🌈 结果.ppm'
Get-FileHash -LiteralPath '.lin/bin/card.ppm','.lin/bin/屏幕 🌈 结果.ppm'
```

Windows x64 和 Linux x64 下带 Unicode 路径的截图均与普通路径的 `card.ppm` 逐字节相同。
