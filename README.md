# DawnMac

一款轻量级原生 SwiftUI macOS 分类图标看板与中文别名启动器（灵感来自 Windows 上的 [DawnLauncher](https://github.com/fanchenio/DawnLauncher)）。

## 核心特性

- **毛玻璃悬浮面板 + 菜单栏常驻**：默认使用 `⌥ Option + D` 全局呼出/隐藏（可在设置中切换快捷键），支持窗口图钉固定与失焦自动隐藏。
- **一级分类与子分类树**：支持新建、编辑图标/颜色、折叠/展开子分类、拖拽图标到左侧分类、网格内拖拽排序，以及右键「剪切到分类」。
- **中文别名 + 全拼/首字母秒搜**：可为任意英文软件设置中文别名、用途备注与标签，搜索时自动匹配应用名、本地化名称、中文别名、拼音全拼、拼音首字母和备注。
- **自定义快捷项**：支持添加本地文件夹和常用网址；自动监听 `/Applications` 与 `~/Applications` 变动增量扫描。
- **安全删除**：支持将用户目录或可写权限的应用移入 macOS 废纸篓。
- **开机自启**：基于系统原生 `SMAppService.mainApp` 登录项开关。

## 构建运行

环境要求：macOS 14+（Apple Silicon）、Swift / CommandLineTools。

```bash
./scripts/build-app.sh
open ./build/DawnMac.app
```

配置与分类数据保存在：`~/Library/Application Support/DawnMac/state.json`。
