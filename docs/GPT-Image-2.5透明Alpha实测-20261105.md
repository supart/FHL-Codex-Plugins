# GPT Image 2.5 原生透明 Alpha 实测

日期：2026-11-05

## 官方依据

OpenAI 官方 Image prompting 文档的透明产品抠图示例要求同时发送 `background="transparent"` 和 `output_format="png"`，保留返回 PNG 的 alpha 通道，并明确绘制棋盘格不是透明；示例模型包含 GPT Image 2.5 Flare 和 Sunburst：

<https://developers.openai.com/api/docs/guides/image-prompting#create-a-transparent-product-cutout>

这证明官方接口规范支持真实透明输出，但 FHL 代理链路仍需实测确认。

## 测试方法

- 模型：`gpt-image-2.5-flare`、`gpt-image-2.5-sunburst`
- 接口：FHL Images API `POST /v1/images/generations`
- 参数：`background="transparent"`、`output_format="png"`、`response_format="b64_json"`
- 尺寸：2K、`1:1`，原始 PNG，不做本地抠图或缩放
- 提示词明确禁止棋盘格、马赛克、网格、灰白方格、阴影和背景图案
- 判定：读取 PNG IHDR/IDAT；必须存在 alpha 色彩类型、透明像素和可见主体像素，才算真实透明

## 结果

| 模型 | HTTP | PNG | 色彩类型 | Alpha 范围 | 透明像素 | 可见像素 | 结论 |
| --- | ---: | --- | ---: | --- | ---: | ---: | --- |
| `gpt-image-2.5-flare` | 200 | `2048x2048` | 6 RGBA | `0..254` | 4,194,304 | 2,097,589 | 真实透明 Alpha |
| `gpt-image-2.5-sunburst` | 200 | `2048x2048` | 6 RGBA | `0..254` | 4,194,304 | 2,134,166 | 真实透明 Alpha |

两个模型的 PNG 都不是 RGB 棋盘格伪透明，而是带真实 alpha 的 RGBA 文件。`maxAlpha=254` 表示主体像素没有达到完全不透明的 255，但仍存在大量可见像素和完整透明像素，这不影响透明通道成立。

## 原始输出

原始 PNG 和验证汇总保存在本机透明 Alpha 测试目录；预发布包只保留精选透明样本和本报告，不包含本机路径或诊断日志。

当前生产默认模型仍为 `gpt-image-2`；透明参数保留在内部诊断入口，尚未改变普通生图默认行为。
