# HarmonyPDB-Next

一个面向 **HarmonyOS NEXT**（API 12+，ArkTS Stage 模型）的 **iSilo / PDB 文档阅读器**。

支持导入 `.pdb` 文件、在书架中管理、并在阅读器中查看正文，提供字号调节、日间/夜间模式，以及用于逆向调试的**诊断面板**。

---

## ✨ 功能

- 📥 通过系统文件选择器导入 `.pdb` / `.prc` 文件（无需额外权限），自动拷贝进应用沙箱并持久化书架。
- 📚 书架列表：显示书名、格式、大小；左滑删除。
- 📖 阅读器：可调字号、日间/夜间模式、滚动阅读。
- 🔍 诊断面板：显示 PDB 头部、记录表、iSilo 头部的解析结果，方便对照样本校准解码器。
- 🧩 多格式分发：
  - **PalmDOC**（`type=TEXt, creator=REAd`）——公开格式，已**完整实现**，开箱即用。
  - **iSilo**（`creator=iSlo` 等）——专有格式，**1.x/2.x 解码器为逆向工程实现，需用真实样本校准**（见下文）。
  - 未识别的 PDB 子格式——尽力提取可读文本并展示结构诊断。

---

## 🏗️ 工程结构

```
HarmonyPDB-Next/
├── AppScope/                       # 应用级配置与图标
├── entry/                          # 主 HAP 模块
│   └── src/main/
│       ├── ets/
│       │   ├── entryability/EntryAbility.ets   # 应用入口 UIAbility
│       │   ├── pages/
│       │   │   ├── Index.ets                   # 书架页
│       │   │   └── ReaderPage.ets              # 阅读器页
│       │   ├── model/
│       │   │   ├── BookInfo.ets                # 书籍元数据
│       │   │   └── BookStore.ets               # 当前文档内存传递
│       │   ├── utils/
│       │   │   ├── FileService.ets             # 导入/读取/持久化
│       │   │   └── Logger.ets
│       │   └── pdb/                            # ★ 核心解析层（与 UI 解耦）
│       │       ├── ByteReader.ets              # 大端二进制读取
│       │       ├── PdbFile.ets                 # PDB 容器解析（头部+记录表）
│       │       ├── DocumentParser.ets          # 格式分发入口
│       │       ├── DocumentModel.ets           # ParsedDocument 数据模型
│       │       ├── PalmDoc.ets                 # PalmDOC 解压（完整实现）
│       │       ├── IsiloDocument.ets           # iSilo 文档解析
│       │       ├── IsiloDecompressor.ets       # ★ iSilo 解压（需校准）
│       │       └── TextExtractor.ets           # UTF-8/Latin-1 解码 + 可读文本提取
│       ├── resources/                          # 字符串/颜色/图标/页面路由
│       └── module.json5
├── build-profile.json5 / oh-package.json5 / hvigorfile.ts
└── README.md
```

设计原则：**PDB 容器层、文档解码层、UI 层完全解耦**。校准 iSilo 解码器只需改动 `pdb/` 目录，不影响 UI。

---

## 🚀 如何构建运行

1. 安装 **DevEco Studio**（建议 NEXT/5.0 及以上）。
2. `File → Open` 打开本仓库根目录。
3. 等待 `hvigor` 同步依赖（首次会自动下载 SDK 工具链）。
4. 配置签名：`File → Project Structure → Signing Configs`，勾选 *Automatically generate signature*（需登录华为账号）。
5. 选择模拟器或真机，点击 **Run**。

> 说明：仓库内的应用图标（`app_icon.png` / `startIcon.png`）为占位纯色图，可在 DevEco 中替换为正式图标。

---

## 🧪 iSilo 格式现状与校准指引

iSilo 是**闭源专有格式**，官方从未发布规范。本项目：

- ✅ **PDB 容器格式**（78 字节头部 + 8 字节/条的记录表）按公开规范精确实现。
- ⚠️ **iSilo 内部压缩算法**目前是基于 LZ77/LZSS 家族的**逆向工程假设**（见 `IsiloDecompressor.ets` 顶部注释），其控制字节区间与回溯引用的位打包方式可能因 iSilo 版本而异，**需要真实样本校准**。

### 你需要做的：提供样本

1. 把一个或多个 iSilo 格式的 `.pdb` 样本放到仓库的 `samples/` 目录（可新建），或直接发给我。
2. 最好附上**该文档正文应有的前几段文字**（哪怕几行），用作"标准答案"对照解码结果。

### 校准时会怎么调

拿到样本后，会用应用内的**诊断面板**和样本字节，确定以下参数并修正 `IsiloDecompressor` / `IsiloDocument`：

- 记录 0 头部的真实字段布局与压缩标志位；
- 压缩流的控制字节区间（字面量 vs 回溯引用的分界）；
- 回溯引用的 `(distance, length)` 位宽与窗口大小（`DISTANCE_BITS` / `MIN_MATCH`）；
- 文本字符集（GBK/Big5/UTF-8/Latin-1）与 iSilo 内联标记（段落、链接等）的剥离规则。

> 在校准完成前，打开 iSilo 文件时阅读器会显示一条提示，并可在"诊断"中查看文件结构；PalmDOC 文件则可直接正常阅读，用于验证整条渲染管线。

---

## 🗺️ 路线图

- [x] PDB 容器解析
- [x] PalmDOC 解压（验证管线）
- [x] 书架 / 导入 / 阅读器 / 诊断面板
- [ ] **iSilo 1.x/2.x 解压校准（待样本）**
- [ ] iSilo 内联标记 → 段落/超链接渲染
- [ ] 阅读进度记忆、目录(TOC)、搜索
- [ ] iSilo 3.x/4.x 富文本（表格/图片/颜色）

---

## 许可

Apache-2.0
