# 可选性能补丁（不包含原厂二进制）

F6 Agent OS 的界面本身可以在原厂 `scanpen` 之上运行；下面这些是**可选的**原厂性能修补，需要你从自己的设备上导出 `/oem/scanpen` 后自行生成补丁文件。仓库不提供、Release 也不包含任何 BBK 原厂或修补后的二进制。

## 补丁内容

`patch_scanpen.py` 做两处等长原地修改（资源偏移不变）：

| 修改 | 作用 |
| --- | --- |
| `ps \| grep -w monkey \| grep -v grep` → `exit 1` | 停掉原版每秒一次的进程巡检（约 150 ms/次） |
| 10 处 `Animation.Infinite` → `1` + 填充空格 | 停掉隐藏的无限 QML 动画，降低 CPU 占用 |

## 使用

```sh
# 1. 从自己的设备导出原厂 scanpen（只读 /oem）
adb shell 'cat /oem/scanpen' > scanpen.stock

# 2. 生成补丁二进制（需要 Python 3）
python patches/patch_scanpen.py scanpen.stock --out-dir patches/out

# 3. 推送到设备并重启（debug hook 会 chmod + bind 到 /oem/scanpen）
adb push patches/out/scanpen_patched_final /userdata/f6app/scanpen_patched
adb shell 'chmod 755 /userdata/f6app/scanpen_patched; reboot'
```

撤销：`adb shell 'rm -f /userdata/f6app/scanpen_patched; reboot'`。

- 只有 `D22NK130` 的测试版本（原厂 `scanpen` 中 monkey 命令 1 处、`Animation.Infinite` 10 处）才匹配；不匹配时脚本会拒绝修改，避免破坏其它固件。
- 不想动原厂 `scanpen` 的话，只安装 `install/install.sh` 即可；补丁不是启动器运行的必要条件。
- `logconfig_release.properities`：安装脚本会放到 `/userdata/f6app/`，`debug.sh` 会把它 bind 到 `/oem/logconfig_release.properities`，把 TRACE 日志降为 WARN。可直接删除该文件并重启来撤销。
- `appConfig_original.ini` 仅作为原厂 appConfig 备份参考；默认不启用。`debug.sh` 在 `/userdata/f6app/appconfig_override.ini` 存在时才会 bind。
- `debug.sh` 还会把 CPU/DMC/GPU governor 设为 `performance`；如不需要可编辑 `/userdata/app/debug.sh` 删除对应行。

风险与合规：修改原厂二进制属于个人设备改造，可能导致原版功能异常或更新后失效；请先备份分区（见 docs/INSTALL.md），并遵守你所在地区的法律与原厂条款。
