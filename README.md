# rv32

用 [Lin](https://github.com/linlang-dev/lin) 写的单核 RV32IM 裸机模拟器。在桌面上直接运行小型 RISC-V ELF 固件，观察串口日志、屏幕、寄存器和定时器中断。CPU、ELF 装载器、总线与设备模型都是 Lin 代码。

[LinScope](https://github.com/mogud/scope) 用它运行一个双通道示波器。仓库本身附带一份更小的 [RAMFB 色卡](examples/ramfb/src/main.lin)，从查询设备目录到写像素都在固件内完成。

![色卡固件输出的 640×360 画面](docs/card.png)

## 运行

[下载 Windows x64 便携包](https://github.com/mogud/rv32/releases/latest/download/rv32-windows-x64.zip)

Windows x64 用户可将 ELF 文件拖到 `rv32.exe` 上，也可以在终端里运行下面的命令。Windows 窗口使用系统 Win32/GDI，无需浏览器、WSL、QEMU 或 Lin SDK。

```powershell
.\rv32.exe .\ramfb.elf
.\rv32.exe .\ramfb.elf --stats --regs --ppm card.ppm
```

Linux 窗口使用系统 X11 或 XWayland。macOS ARM64 窗口需要 [XQuartz](https://www.xquartz.org/)，目前仅验证过交叉编译。无窗口执行和截图不会加载 X11。

| 操作 | 效果 |
| --- | --- |
| F5 | 重新装载当前固件，复位 CPU 和设备 |
| F9 | 暂停或继续 CPU，在标题栏显示 PC 和指令字 |
| F10 | 暂停并执行一条指令，有可用定时中断时可从 WFI 唤醒 |
| 字符键 | 将 ASCII 字节写入 UART0 接收队列 |
| 左键 | 发送 SGR 格式的像素坐标 `ESC [ < 0 ; x ; y M`，从 1 计数，忽略黑边 |

## 从源码构建

使用 [just](https://github.com/casey/just)。`just setup` 下载并校验官方 Lin 0.22.0-beta.3，在当前项目的 `.lin/` 下安装 SDK。已有合适的 `lin` 命令时也可直接构建。

```sh
just setup
just verify
just demo
```

- `just verify` 运行静态检查、测试、宿主构建和裸机色卡截图。输出在 `.lin/bin/`。
- `just smoke` 需要可用的桌面，在隐藏窗口测试原生显示。
- `just package` 打包可执行文件、色卡 ELF 与使用说明。
- `just run path/to/my.elf --stats` 运行自己的固件。先确认链接地址和外围设备与下表一致。

在没有 just 的 Linux 环境也可以用 `sh scripts/setup.sh` 安装 Lin，运行 `.lin/sdk/0.22.0-beta.3/bin/lin build -o .lin/bin/rv32`，再进入 `examples/ramfb`，运行 `../../.lin/sdk/0.22.0-beta.3/bin/lin build --bare --target riscv32-none --soft-float -o ../../.lin/bin/ramfb.elf`。

## 批处理和嵌入

```sh
rv32 firmware.elf --headless --keys '2+h' --frames 3 --stats
rv32 firmware.elf --ppm result.ppm --limit 300000000 --regs
```

`--ppm` 导出二进制 P6 图像并启用无窗口模式。`--frames N` 以成功提交 ramfb 配置的次数计帧，默认取第一帧。没有显示设备的串口程序可用 `--headless` 跑到退出或无法唤醒的 WFI。`--limit` 限制批处理指令数，默认 15 亿。错误、超限和无法取得所要求的画面均返回非零退出码。`--smoke` 用于桌面测试，不能与无窗口模式同时使用。

作为 Lin 依赖时，可以在宿主的 `lin.toml` 中加入 `rv32 = { path = "../rv32" }`，放在 `[dependencies]` 下。下面的入口把同目录的固件打进可执行文件。显式传入的外部 ELF 优先于内嵌固件。

```lin
import rv32.src.host

@Embed("app.elf")
const IMAGE: String

pub fun Main() -> I64 {
    host.Launch(IMAGE, "My RV32 Board")
}
```

也可只导入 `rv32.src.machine`，用 `New`、`Boot`、`Run`、`Send`、`SkipIdle`、`Pixel`、`Drain` 和 `Dispose` 编写自己的驱动或测试。每台机器拥有独立的内存，调用者负责 `Dispose`。`Pixels` 返回借用的只读用途地址，重启、重新配置或释放后需要重新取址。

## 虚拟板

| 地址 | 设备和约定 |
| --- | --- |
| `0x80000000 … 0x807fffff` | 8 MiB 连续物理内存。小端 ELF32 ET_EXEC 按 PT_LOAD 物理地址装载，入口须是 4 字节对齐的可执行代码 |
| `0x10000000` | UART0 的收发数据寄存器和偏移 5 的线状态寄存器，接收队列 256 字节 |
| `0x02000000` | 单 hart 软件中断 MSIP |
| `0x02004000`、`0x0200bff8` | 64 位 mtimecmp、mtime，低字在前，虚拟时钟 10 MHz |
| `0x10100000` | fw_cfg 的 MMIO 子集，支持目录查询、DMA 读和写入 28 字节的 `etc/ramfb` 配置，XRGB8888 |
| `0x10012000` | 自定义 GPIO，偏移 0 读按钮，偏移 12 读写 LED，由 `Buttons`、`Leds` 驱动 |
| `0x00100000` | 结束寄存器，写 `0x5555` 成功退出，其余值报告错误 |

CPU 实现整数 RV32I 和 M 运算、常用机器态 CSR、软件与定时中断、WFI、MRET。EBREAK 以 a0 作为退出值。未支持的操作码、CSR 和未映射地址会停止执行并报告 PC。每 64 条指令推进一个虚拟时钟周期，检查中断的最大批次为 1024 条指令。无窗口模式可以快进空闲时间，窗口模式等待定时唤醒。

本机面向小型裸机固件，只覆盖 QEMU [virt](https://www.qemu.org/docs/master/system/riscv/virt.html) 和 [fw_cfg](https://www.qemu.org/docs/master/specs/fw_cfg.html) 的上述功能。没有实现 MMU、PLIC、通用操作系统启动、压缩指令、原子扩展或硬件浮点。Lin 固件请用 `--soft-float` 构建。请只运行可信固件。

## 目录

- [src/machine](src/machine) 保存解释器、ELF、CSR、MMIO 和 ramfb 的实现与测试。
- [src/host](src/host) 负责命令行、批处理和原生窗口。
- 命令行和文件读写共用 Lin 的 `std.os` 和 `std.fs`，Windows 也可以直接传入带中文、空格和 emoji 的路径。
