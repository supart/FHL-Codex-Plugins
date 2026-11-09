# GPT Image 2.6 Sunburst 透明 Alpha 实测

日期：2026-11-09

## 测试目标

验证当前 FHL 账户返回的 `gpt-image-2.6-sunburst` 是否能通过 Images API 直接生成真正的透明 PNG，而不是绿幕抠图、棋盘格或马赛克伪透明。

## 请求

- 模型：`gpt-image-2.6-sunburst`
- 接口：FHL Images API `POST /v1/images/generations`
- 质量：`2K`
- 比例：`1:1`
- 请求尺寸：`2048x2048`
- 提示词主题：戴黄色雨帽、坐在小木船上、手持鱼竿和鱼的钓鱼小猫
- 透明参数：

```json
{
  "background": "transparent",
  "output_format": "png",
  "response_format": "b64_json"
}
```

## 结果

- HTTP 状态：`200`
- 输出格式：有效 PNG
- 实际尺寸：`2048x2048`
- PNG color type：`6`（RGBA）
- Alpha 通道：存在
- 透明像素：存在
- 可见主体像素：存在
- 分类：`real_alpha_transparency`
- 首个 worker 临时 `terminated`，插件自动切换到第二个 worker 重试成功
- 本次没有调用绿幕源图，也没有运行本地抠绿处理器

## 结论

当前 FHL 账户已验证 `gpt-image-2.6-sunburst` 支持原生透明 PNG。v0.3.1 将该精确模型加入已验证原生透明模型集合；用户使用普通 `--transparent` 请求时，插件会直接发送透明参数并检查真实 Alpha。

`gpt-image-2.6-flare` 尚未完成同等实测，因此仍显示为能力以实际请求结果为准，不自动放行透明流程。

测试组合图：`测试组合图-v0.3.1/gpt-image-2.6-sunburst-transparent.png`

本报告不包含 API Key、Bearer Token、本机配置正文或内部 worker 凭据。
