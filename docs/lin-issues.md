# Lin 0.9.1 兼容性记录

## 同时使用文件级条件和 Unsafe 时的误报

Windows x64 官方 Lin 0.9.1。将以下内容保存为 `probe.lin`，运行 `lin check probe.lin`。

```lin
@file:When(BuildTarget.OS == .Windows)
@file:Unsafe

unsafe var test: I64 = 0

pub fun Main() -> I64 { test }
```

实际出现 `SEM068`，提示 `@Unsafe` 不能应用于 `GlobalVar`。只保留 `@file:Unsafe` 可以通过。保留条件注解，去掉文件级 Unsafe 并用 `unsafe test` 访问全局变量也可通过。包含结构体的 X11 绑定曾出现同类 `Struct` 诊断。

本项目把窗口全局变量放在仅有条件注解的声明文件中，对 X11 绑定按函数标注 `@Unsafe`。

## Windows 路径

沿用 [tower 的 Windows 命令行处理](https://github.com/mogud/tower/blob/main/docs/lin-issues.md)。为保留带中文、空格的路径，原生程序从 `GetCommandLineW` 读取参数，文件操作使用 `CreateFileW`。其他平台走 Lin 标准库。
