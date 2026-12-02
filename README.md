# FHL Codex Plugins

## v0.3.2 小版本更新说明

v0.3.2 延续 v0.3.1 的 FHL Images API 主链路和原有安装、更新、普通生图方式。上游维护已完成，插件现在统一通过 `https://www.007.team` 访问模型目录、文生图和图生图接口。模型目录仍以 provider 的 `/v1/models` 返回结果为准，所有筛选出的图像模型都可以手动选择并固定到全局配置。

**已安装用户**：在 Codex 对话框发送 `帮我更新插件[https://github.com/supart/FHL-Codex-Plugins]`。发布包不附带任何 API Key；升级会沿用你本机配置的密钥、worker 和固定模型。

**2026-12-02 实测**：新域名列出 7 个图像模型。Image 2、2.5 Flare/Sunburst、2.6 Flare/Sunburst 均生成了 2048×2048 PNG；Image 1 和 1.5 当时返回 503，提示没有可用的兼容账户。[查看测试范围与结果](docs/更新说明-v0.3.2.md)。

当前规则固定为：

- 文生图、图生图、批量和 workflow 默认都使用 FHL Images API
- 不再对用户开放 Responses 切换
- 失败重试仍发生在 Images API 链路上
- 默认请求 2K；只有用户明确要求 4K 时才加 `--quality 4K`
- 多参考图统一使用重复的 `image` multipart 字段上传，避免人物身份参考丢失
- `--legacy-edit` 和 `--edit-api images` 继续保留为旧入口报错，不作为新链路使用方式

示例：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --prompt "在河边钓鱼的小狗" --aspect 1:1
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --prompt "河边钓鱼的大熊猫" --aspect 9:16 --quality 4K
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --edit --image "C:\path\input.png" --prompt "将这张图改成 9:16 竖版海报" --aspect 9:16
```

如果 Images API 跑不通，先重试或降低并发，不再切回 Responses。

给 Codex 用的 FHL 插件 marketplace。

当前提供插件：`fhl-image-gen`（v0.3.2）

## 固定图像模型

首次配置 API 后，v0.3.2 会自动调用 `https://www.007.team/v1/models`，筛选名称中包含 image、dall 或 imagen 的模型，并在 Codex 对话中给出中文说明。所有筛选出的图像模型都可手动选择；未知模型会标记为“能力以实际请求结果为准”。新用户必须选择一个模型后才能开始普通生图；选择结果写入本机全局配置，后续任务不会静默切换。已有 v0.2.2 配置自动保留 `gpt-image-2`，不打断原有使用方式。

| 模型 | 定位 | 透明图层 |
| --- | --- | --- |
| `gpt-image-2.5-flare` | 速度优先，适合批量生成和高吞吐任务 | 原生透明 PNG |
| `gpt-image-2.5-sunburst` | 高精度，适合精细编辑和复杂细节 | 原生透明 PNG |
| `gpt-image-2` | 延续 v2.0 使用方式，适合需要旧版稳定行为的任务 | 插件内置绿幕抠图 |

供应商新返回的 `gpt-image-2.6-flare`、Gemini、Sora 或其他图像模型也会进入可选列表；它们的透明、尺寸、编辑和输出格式能力必须以实际请求结果为准，不会套用已验证能力声明。`gpt-image-2.6-sunburst` 已在当前 FHL 账户实测返回真实 RGBA PNG，可使用原生透明流程。

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --list-image-models
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --set-image-model "gpt-image-2.5-flare"
```

模型列表只代表服务商声明可见。模型选择会再次校验目录；若目标模型不存在，插件保留原固定模型。后续可以直接在聊天中说“切换到 Flare”“切换到 Sunburst”“切换到 2.6 Sunburst”或“切回 2.0”，Codex 会更新全局固定模型。

## 透明 PNG 工作流

v0.3.2 的 `--transparent` 会按当前固定模型自动分流：

- 已验证的 Flare 和 Sunburst 模型直接发送 `background="transparent"`、`output_format="png"`、`response_format="b64_json"`，并检查原始 PNG 是否包含真实 Alpha、透明像素和可见主体像素。当前已验证 `gpt-image-2.5-flare`、`gpt-image-2.5-sunburst` 和 `gpt-image-2.6-sunburst`。
- `gpt-image-2` 自动使用 v2.0 绿幕规则：先生成纯绿幕源图，再由插件内置的 Pillow + NumPy 处理器移除边缘连通绿幕。
- 普通生图不会附加透明参数；绘制棋盘格、马赛克或没有透明像素的 PNG 不会被判定为透明成功。

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --prompt "一个孤立的红色苹果，完整主体" --transparent --aspect 1:1
```

绿幕处理与诊断命令：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --doctor
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --green-screen --prompt "一个带白色描边的表情包角色" --aspect 1:1 --output-dir "C:\output"
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --remove-green --image "C:\input\green.png" --output-dir "C:\output"
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --split-green-grid --image "C:\input\grid.png" --columns 4 --rows 6 --output-dir "C:\output"
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --green-screen-batch --batch "tasks.json" --output-dir "C:\output"
```

内部透明实测入口：

```powershell
.\plugins\fhl-image-gen\scripts\transparent-alpha-test.ps1 -Prompt "一个孤立的红色苹果，完整主体"
```

绿幕功能会输出原始绿幕图、透明 PNG、预览图、质量报告、失败重试记录和 SHA-256。Flare 与 Sunburst 已在 FHL 代理链路实测返回真实 RGBA PNG；官方透明参数说明见 [OpenAI Image prompting](https://developers.openai.com/api/docs/guides/image-prompting#create-a-transparent-product-cutout)。

## 快速开始

先添加 marketplace，再安装插件：

```bash
codex plugin marketplace add supart/FHL-Codex-Plugins
codex plugin add fhl-image-gen@fhl-plugins
```

如果你已经添加过 marketplace，只需要执行第二条安装命令。

## 项目简介

这个仓库是一个 Codex Git marketplace：

- marketplace 名称：`fhl-plugins`
- marketplace 展示名：`FHL Plugins`
- 当前插件：`fhl-image-gen@fhl-plugins`

`fhl-image-gen` 是一个基于 FHL Images API 默认链路的 Codex 生图插件，支持：

- 文生图
- 单图图生图
- 多参考图图生图
- 同提示词多张
- 连续出图
- 最多 10 个独立 worker 的并行调度
- 通用 `workflow-batch-edit` 批量图生图工作流
- `preset nail-tryon` 预设
- 自动续跑、补洞和结果清单输出

## 安装前提

开始前请确认：

- 你已经安装并能正常使用 Codex
- 当前网络可以访问 GitHub 和 FHL 服务
- 你已经准备好自己的 FHL API Key
- API Key 只保存在本机，不写进仓库

## 添加 Marketplace

命令行方式：

```bash
codex plugin marketplace add supart/FHL-Codex-Plugins
```

添加成功后，Codex 会识别仓库内的 `.agents/plugins/marketplace.json`，并注册 `fhl-plugins`。

## 安装插件

```bash
codex plugin add fhl-image-gen@fhl-plugins
```

安装完成后，插件标识就是：

```text
fhl-image-gen@fhl-plugins
```

如果 marketplace 后续有更新，可以刷新后再升级插件：

```bash
codex plugin marketplace upgrade fhl-plugins
```

已安装旧版的用户，也可以直接在 Codex 聊天窗口发送：

```text
帮我更新插件[https://github.com/supart/FHL-Codex-Plugins]
```

这会以 `fhl-plugins` marketplace 为来源刷新 `fhl-image-gen`；如果当前还没有添加该 marketplace，先发送添加 marketplace 的请求。

## 首次配置 API Key

### 单个 Key

Windows PowerShell：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --set-key "<你的FHL_API_KEY>"
# 命令会自动检索模型并要求在聊天中选择一个全局固定模型
```

macOS / Linux / Git Bash：

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --set-key "<你的FHL_API_KEY>"
# 命令会自动检索模型并要求在聊天中选择一个全局固定模型
```

### 多个 Key / 多 worker

`v0.1.1` 开始支持 worker 池，最多可配置 10 个独立 API worker：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --add-worker-key "<KEY_2>" --worker-name worker-2
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --add-worker-key "<KEY_3>" --worker-name worker-3
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --list-workers
```

常用管理命令：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --list-workers
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --set-worker-key worker-2 "<NEW_KEY>"
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --disable-worker worker-3
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --enable-worker worker-3
```

配置文件保存在本机：

```text
~/.codex/fhl-image-gen-config.json
```

`--get-config` 和 `--list-workers` 只显示脱敏后的 key 摘要，不会打印完整密钥。

## 使用方法

插件成功安装后，可以直接在 Codex 对话里让它调用 FHL 出图；也可以手动运行脚本。

默认输出目录：

```text
~/Pictures/fhl-image-gen
```

### 1. 文生图

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --prompt "在河边钓鱼的小狗"
```

指定比例：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --prompt "在河边钓鱼的小狗" --aspect 16:9
```

### 2. 同提示词多张

`--count` 上限是 `9`：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --prompt "在河边钓鱼的小狗" --count 9 --concurrency 3 --aspect 16:9
```

### 3. 连续出图 / 自适应并发

`--repeat` 适合长任务，范围是 `1..50`：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --prompt "在河边钓鱼的小狗" --repeat 20 --concurrency 4 --aspect 16:9
```

说明：

- 默认开启自适应并发
- 遇到 `429 / 502 / 503 / 504 / 524 / rate limit / account busy` 这类可重试错误时，会自动重试并对后续任务降速
- 优先保证整体成功率，而不是硬顶并发

强制关闭自适应：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --prompt "在河边钓鱼的小狗" --repeat 20 --concurrency 4 --aspect 16:9 --no-adaptive
```

### 4. 批量文生图

内联多提示词：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --batch-inline "一只钓鱼的小猫" "一只看书的小狗" "一只晒太阳的小兔子"
```

或使用 JSON 文件：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --batch prompts.json
```

### 5. 单图图生图

图生图默认走 FHL Images API：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --edit --image "C:\path\input.png" --prompt "把这张图改成 9:16 竖版海报" --aspect 9:16
```

### 6. 多参考图图生图

多张参考图会按顺序上传到同一个 FHL 图生图请求中，不会先拼图：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --edit --image "C:\path\one.png" --image "C:\path\two.png" --image "C:\path\three.png" --prompt "将这些参考图组合成一个完整场景，保留主要特征并生成高质量海报" --aspect 16:9
```

v0.2.2 起，所有参考图都通过重复的 `image` multipart 字段上传。不要混用 `image` 和 `image[]`；后者只保留在内部诊断模式中。

当前单次多参考图上传上限保留为 `10` 张，用于内部诊断和手动重试。生产使用建议控制在 `1..5` 张参考图，并采用顺序或低并发。`6..10` 张属于重任务/实验范围，容易遇到 FHL 上游 `524` 或网络超时。10 worker 图生图并发目前只验证适合单参考图；2 张及以上参考图的合成请求不建议高并发，如果需要大量出图，优先分组生成或顺序运行。

### 7. 按源图分别批量图生图

如果你的需求是“每张源图各自出图”，而不是“多图合成一次请求”，显式使用 `--batch-edit`：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --batch-edit --edit --image "C:\path\one.png" --image "C:\path\two.png" --prompt "为每张参考图生成独立海报" --concurrency 3
```

### 8. 通用批量图生图工作流

这是 `v0.1.1` 的重点能力。适合“固定参考图 + 一批变量图 + 多个场景模板”的生产任务，比如：

- 人物参考图 + 多个服装图
- 模特图 + 多个产品图
- 品牌参考图 + 多个商品图
- 角色参考图 + 多个道具图
- 家具图 + 多个空间图

用内联模板直接展开任务：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --workflow-batch-edit --fixed-ref "<固定参考图.png>" --item-dir "<变量图目录>" --template-inline "保持固定参考图中的主体特征不变，将变量图内容自然融入场景，输出 9:16 竖构图" --template-inline "生成半身展示构图，突出变量图元素，主体身份不变" --aspect 9:16 --concurrency 6
```

也可以使用模板 JSON：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --workflow-batch-edit --fixed-ref "<固定参考图.png>" --item-dir "<变量图目录>" --templates templates.json --aspect 9:16 --concurrency 6
```

模板 JSON 结构示例：

```json
{
  "templates": [
    { "key": "closeup", "prompt": "保持人物特征不变，生成近景特写，突出变量图元素" },
    { "key": "poster", "prompt": "保持主体一致，生成完整海报构图，突出变量图元素" }
  ]
}
```

工作流特性：

- 每个变量图会展开为一个独立任务组
- 每个模板都是一次独立 FHL edit 请求
- 支持断点续跑
- 支持自动补洞
- 会输出 `manifest.json`、`summary.csv`、`failures.json`、`sessions.json`

### 9. `preset nail-tryon`

美甲试戴只是内置预设，不是插件唯一场景。需要时可以直接调用：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --workflow-batch-edit --fixed-ref "<人物参考图.png>" --item-dir "<产品图目录>" --preset nail-tryon --limit 20 --concurrency 10 --aspect 9:16
```

旧命令 `--nail-stress-test` 仍保留为兼容入口，但新任务更推荐使用通用 `--workflow-batch-edit`。

## 支持的比例与尺寸

插件默认使用 2K 请求矩阵；用户明确要求 4K 时，可使用 `--quality 4K` 请求 4K 矩阵。仍不支持任意 `--size` 自定义。

2K 默认支持比例：

- `1:1`
- `3:2`
- `2:3`
- `4:3`
- `3:4`
- `16:9`
- `9:16`
- `2:1`
- `1:2`
- `7:4`
- `4:7`

4K 文生图支持全部 15 个实测比例：

- `1:1`
- `3:2`
- `2:3`
- `4:3`
- `3:4`
- `5:4`
- `4:5`
- `16:9`
- `9:16`
- `2:1`
- `1:2`
- `3:1`
- `1:3`
- `7:4`
- `4:7`

别名：

- `square = 1:1`
- `landscape = 4:3`
- `portrait = 3:4`

2K 对应尺寸：

| 比例 | 尺寸 |
| --- | --- |
| `1:1` | `2048x2048` |
| `3:2` | `2048x1360` |
| `2:3` | `1360x2048` |
| `4:3` | `2048x1536` |
| `3:4` | `1536x2048` |
| `16:9` | `2048x1152` |
| `9:16` | `1152x2048` |
| `2:1` | `2048x1024` |
| `1:2` | `1024x2048` |
| `7:4` | `2208x1264` |
| `4:7` | `1264x2208` |

4K 常用尺寸：

| 比例 | 尺寸 |
| --- | --- |
| `1:1` | `2880x2880` |
| `3:2` | `3520x2352` |
| `2:3` | `2352x3520` |
| `4:3` | `3840x2880` |
| `3:4` | `2880x3840` |
| `5:4` | `3840x3072` |
| `4:5` | `3072x3840` |
| `16:9` | `3840x2160` |
| `9:16` | `2160x3840` |
| `2:1` | `3840x1920` |
| `1:2` | `1920x3840` |
| `3:1` | `3840x1280` |
| `1:3` | `1280x3840` |
| `7:4` | `3808x2176` |
| `4:7` | `2176x3808` |

2K 当前仍禁用比例：

- `5:4`
- `4:5`
- `3:1`
- `1:3`

这些比例在 2K 会被服务商归一化或曾出现不稳定，因此生产 2K 白名单继续保持 11 个稳定比例。Flare 和 Sunburst 的 4K 文生图已完成全部 15 个比例真实测试并返回有效 PNG；部分比例会被服务商归一化，不承诺请求宽高与返回宽高完全相同。

## 能力与限制

当前真实行为如下：

- FHL 上游请求根地址：`https://www.007.team`
- 文生图默认走 `POST https://www.007.team/v1/images/generations`
- 图生图默认走 `POST https://www.007.team/v1/images/edits`
- Responses 代码仅保留为内部诊断参考，不作为用户可切换路线
- 图像模型由用户从 `/v1/models` 返回结果中选择并固定到本机全局配置；不会在单次任务中静默切换
- Flare 和 Sunburst 的 `--transparent` 使用原生透明参数并验证真实 Alpha；`gpt-image-2` 自动使用绿幕抠图规则
- 默认图生图使用 FHL Images API 的图片上传方式
- 多参考图图生图是多图上传，不是拼图
- 10 worker 图生图并发目前只建议用于单参考图；多参考图图生图生产建议 `1..5` 张参考图并低并发运行，`6..10` 张只作为重任务/实验范围保留
- 不支持任意 `--size` 自定义
- 默认按 2K 比例矩阵请求；用户明确要求 4K 时按 4K 比例矩阵请求
- legacy edit 入口仍保持禁用；默认图生图走当前 FHL Images API 链路

插件内保留如下说明，便于理解当前上游限制：

> 由于官方请求限制FHL只能接收1K图像，详细计费以后台为准。

对普通使用者来说，可以直接理解为：当前版本已经把可用的比例、尺寸和请求方式固化好了，按支持列表使用即可。

## Worker 说明

`v0.1.1` 使用“单任务独占、独立任务并行”的 worker 池策略：

- 单次普通文生图：1 个任务，只占用 1 个 worker
- `--count` / `--repeat`：会拆成多个独立任务
- `--batch` / `--batch-inline`：每个提示词是 1 个独立任务
- `--batch-edit`：每张源图是 1 个独立任务
- `--workflow-batch-edit`：每个变量图 × 每个模板，都是 1 个独立任务
- 一个多参考图合成请求本身仍只占 1 个 worker，不会被拆烂

上限规则：

- worker 最多 10 个
- 总并发最多 10
- 只有存在多个独立任务时，多个 API 才会同时参与

### 内部 40 并发压力诊断

普通插件进程仍保持总并发上限 10。v0.3.0 的开发副本另外提供多进程压力诊断脚本，用于验证上游容量，不属于生产入口：

```powershell
.\plugins\fhl-image-gen\scripts\concurrency-smoke-test.ps1 -ConcurrencyTarget 40 -BatchConcurrency 10 -Prompt "一只钓鱼的猫"
```

脚本会按启用 worker 数自动拆分进程，把每批 stdout、stderr、PNG 和 `summary.json` 保存到 `~/Pictures/fhl-image-gen/v0.3-concurrency-smoke-20261105`；40 并发出现上游重试时，应降低生产并发，不要把该诊断档位当作稳定默认值。

## 基础排错

### 1. marketplace 添加失败

先确认仓库地址和命令正确：

```bash
codex plugin marketplace add supart/FHL-Codex-Plugins
```

如果你在公司网络或代理环境下，先确认 Codex 能访问 GitHub。

### 2. 插件安装失败

确认 marketplace 已成功添加后，再执行：

```bash
codex plugin add fhl-image-gen@fhl-plugins
```

### 3. `hasKey` 是 `false`

说明本机还没有写入可用的 FHL API Key：

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --set-key "<你的FHL_API_KEY>"
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --get-config
```

### 4. 比例不支持

这不是 bug，而是你传入了未开放或已禁用的比例。请只使用 README 中列出的支持比例。

### 5. 出图时报 502 / 503 / 504 / 524

这通常是 FHL 上游暂时不稳定。连续任务下插件会自动重试、降速和补洞；单次失败时，稍后再试通常更稳。

### 6. 图生图失败

先确认：

- 图片路径存在且可读取
- 图片格式正常
- 你使用的是 `--edit`
- 没有使用旧版 Responses 路由参数；当前 FHL 图生图只按 Images API 路线运行

## 仓库与插件信息

- GitHub 仓库：[supart/FHL-Codex-Plugins](https://github.com/supart/FHL-Codex-Plugins)
- marketplace 名称：`fhl-plugins`
- marketplace 展示名：`FHL Plugins`
- 插件标识：`fhl-image-gen@fhl-plugins`
- 插件目录：`./plugins/fhl-image-gen`
- 当前版本：`0.3.2`

如果你只想记住两条命令，就记这两行：

```bash
codex plugin marketplace add supart/FHL-Codex-Plugins
codex plugin add fhl-image-gen@fhl-plugins
```
