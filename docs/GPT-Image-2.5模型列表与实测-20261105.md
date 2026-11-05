# GPT Image 2.5 模型列表与实测

日期：2026-11-05

## 测试范围

- FHL 模型列表：`GET https://www.fhl.mom/v1/models`
- FHL 生成接口：`POST https://www.fhl.mom/v1/images/generations`
- 使用当前本机已配置的启用 FHL worker；不记录 API Key、配置正文或密钥尾号。
- 生成测试使用简单 1:1、`1024x1024`、PNG 请求。

## 模型列表结果

4 个可用 worker 返回 HTTP 200，模型列表包含：

- `gpt-image-2.5-flare`
- `gpt-image-2.5-sunburst`

列表中没有精确的 `gpt-image-2.5`。

## 真实生成结果

| 模型 | HTTP | 结果 |
| --- | ---: | --- |
| `gpt-image-2.5` | 404 | `Model ... is not supported by any configured account in this group` |
| `gpt-image-2.5-flare` | 200 | 成功返回 `1024x1024` PNG |
| `gpt-image-2.5-sunburst` | 200 | 成功返回 `1024x1024` PNG |

## 结论

当前不能把精确模型名 `gpt-image-2.5` 认定为可用。服务商当前账户组可以实际使用 `gpt-image-2.5-flare` 和 `gpt-image-2.5-sunburst`。v0.3.0 暂时保持固定模型 `gpt-image-2`，等待用户在对话框中明确选择后，再通过 `--set-image-model` 固定新模型。
