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

## 🧪 iSilo 格式现状（基于真实样本的实测结论）

iSilo 是**闭源专有格式**，官方从未发布规范。对仓库 `samples/` 中提供的两个真实样本逐字节分析后，结论如下：

| 项目 | 实测结果 |
|---|---|
| `type` / `creator` | **`SDoc` / `SilX`** → 即 **iSilo 3.x（iSiloX 生成）** |
| 正文记录熵 | **≈ 7.98 / 8.0 bits/byte** → 正文为**熵编码（Huffman/range coding）** |
| 字节对齐 LZSS 可行性 | **不可行**（字节分布近似均匀，排除简单 LZSS） |
| 文件内静态 Huffman 表 | 各记录仅共享 2 字节前缀，无法直接提取 |
| 公开规范 / 开源解码器 | **不存在**（多方检索确认；连 Calibre 也无法读取 iSilo） |

**结论：iSilo 3.x 正文必须用 iSilo 私有的熵解码算法才能还原，该算法无任何公开实现，无法在缺少其私有算法的情况下直接解析。**

应用对 iSilo 3 文件会：✅ 正确识别格式、✅ 展示文件结构诊断（头部/记录表/熵结论），并给出清晰说明，而不是输出乱码。

### 已支持 / 可直接阅读

- ✅ **PDB 容器格式**（78 字节头部 + 8 字节/条记录表）——精确实现。
- ✅ **PalmDOC**（`type=TEXt, creator=REAd`）——完整实现，开箱即读。
- 🟡 **iSilo 1.x / 2.x**（`creator=iSlo`）——LZSS 假设实现，预留校准接口（手头样本均为 iSilo 3，尚无 1.x/2.x 样本可校准）。
- 🔴 **iSilo 3.x / 4.x**（`SDoc/SilX`）——专有熵编码，**暂不支持直接解码**。

### 💡 让 iSilo 3 书籍可在 HarmonyOS 阅读的可行路线（转换工作流）

由于私有熵编码无法直接解，最可靠的方式是先把 iSilo 文档导出为开放格式，再用本阅读器（或其扩展）阅读：

1. **官方 iSilo 桌面版**（Windows/Mac）打开 `.pdb` → `File → Save As` → 选择 **TXT 或 HTML** 导出；
2. 把导出的 `.txt` / `.html` 拷入设备，用本应用阅读（路线图中将加入 TXT/HTML 渲染）。

> 命令行工具 `iSiloXC` 只能「生成」iSilo，不能「还原」，因此还原仍需官方桌面版的另存为功能。

---

## 🗺️ 路线图

- [x] PDB 容器解析
- [x] PalmDOC 解压（验证管线）
- [x] 书架 / 导入 / 阅读器 / 诊断面板
- [x] iSilo 3.x (SDoc/SilX) 格式识别 + 实测结论 + 诊断
- [ ] **TXT / HTML 阅读支持（iSilo 3 转换工作流的落地，推荐优先）**
- [ ] iSilo 1.x/2.x 解压校准（待 1.x/2.x 样本）
- [ ] 阅读进度记忆、目录(TOC)、搜索
- [ ] iSilo 3.x/4.x 直接解码（需 iSilo 私有熵解码算法，目前不可行）

---

## 许可

Apache-2.0
