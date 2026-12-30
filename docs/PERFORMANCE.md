# 性能说明

## 结论

- 启动器界面是 **Qt Quick 软件渲染**（`qmlscene` + `linuxfb`），没有启用 GPU/Weston；GPU governor 默认为 performance（520MHz），但 UI 并不走 GPU 光栅化。
- 原厂 `scanpen` 的卡顿主要来自它自身的 1 秒 monkey 巡检、隐藏无限 QML 动画和 TRACE 日志；本项目提供**可选补丁脚本**（不包含原厂/修补二进制）。
- 960×480 全屏实验因超出屏幕且更卡已放弃；当前 960×288 紧凑版减少了元素和布局层级。这是用户实际体验后确定的方案。

## 可选补丁（见 `patches/README.md`）

1. 停掉原厂 `ps | grep -w monkey` 巡检（每次约 150ms）；
2. 停掉 10 处 `Animation.Infinite`；
3. 日志级别 TRACE → WARN（`install.sh` 会放 `logconfig_release.properities`，`debug.sh` bind 覆盖）；
4. `debug.sh` 把 CPU/DMC/GPU governor 设为 `performance`（可按需删掉）。

这些补丁**不随 Release 提供二进制**；用 `patches/patch_scanpen.py` 对你自己的 `/oem/scanpen` 导出文件打补丁，再放进 `/userdata/f6app/scanpen_patched`，`debug.sh` 会在开机时 bind 到 `/oem/scanpen`。卸载/删除该文件即可回退原厂。

## 备注与代价

- 动画补丁会让原厂界面的加载转圈、光标闪烁只播一次；属于性能取舍。
- `debug.sh` 的 performance governor 会增加发热/耗电；不需要时编辑 `/userdata/app/debug.sh` 删掉对应行。
- 启动器模式不接管息屏；长时间停在启动器屏幕会保持亮着。如果只是放着不用，建议点「词典」进入原版让原版接管息屏（原版行为）。
- 3D/GPU 加速不是“开个开关”：本设备的 DRM 被原厂/Weston 占用，Qt 也没有 eglfs；需要迁移到 Weston + wayland-egl 才能用 Mali-G31。该方向按用户要求暂停，不在当前版本范围。
