# 贡献指南

欢迎 Issue / PR！这是一个面向特定设备（BBK F6 / D22NK130）的个人改造项目，合并前请尽量说明测试环境。

## 开发前

1. 阅读 [README](README.md)、[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)、[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)。
2. 确认你的改动不包含：API Key、Cookie、设备序列号/IP、固件镜像、原厂/修补二进制、`acg-*.jpg` 壁纸、含二维码/Key 的截图。
3. 涉及 UI 的改动请在 **960×288** 下验证；不要改回 960×480。
4. 涉及 helper 的改动请更新 `docs/ARCHITECTURE.md` 的端点表，并确认没有把服务暴露到 `0.0.0.0`。

## 提交 PR

- 说明：改了什么、为什么、怎么验证（设备/离屏/截图）。
- 保持改动聚焦；一个 PR 只做一件事（功能/修复/文档分开更佳）。
- 不在 prompt 中预设用户身份（如“学生”）；文案保持中性。
- 不要提交个人测试脚本/截图到 `f6app/`；需要示例可放 `docs/images/` 并确认无版权/隐私问题。
- 新增/替换素材请补充 `THIRD_PARTY_NOTICES.md` 与 `docs/CREDITS.md`。

## 报告问题

请附：

- 设备型号/固件版本（`D22NK130`？）、是否已 root、960×288 确认；
- 复现步骤、期望/实际行为；
- 相关日志（`/tmp/voice_server.log`、`/tmp/media_server.log`、`/userdata/f6apptest.log`）——**先打码 Key/Cookie/序列号/二维码**；
- 截图（勿含账号/二维码/Key）。

## 版权/商标

- 不要提交原厂固件、`/oem` 二进制、修补后的 `scanpen`、BBK 专有资源（除已注明的拼音词表说明外）。
- Claude 名称/标志是 Anthropic 商标；SomeACG 图片版权归原作者；不要重新分发壁纸图片。参见 `THIRD_PARTY_NOTICES.md`。
- 提交即表示你同意你的贡献以 MIT 许可随项目发布（除非另有明确说明）。
