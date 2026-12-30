# 壁纸与版权说明

## 仓库自带

`f6app/wallpapers/starter-01..04.jpg` 是项目用 `scripts/make_starter_wallpapers.py` 生成的**原创抽象暖色壁纸**（与代码同属 MIT 许可）。仓库与 Release 只带这 4 张，保证开箱有图可看。

## 可选的 100 张 SomeACG 壁纸

**图片不随仓库分发，也不在 Release 包中。** 原因：这些插画的版权属于各位画师/原作者，公开再分发不合适。

`scripts/fetch_wallpapers.py` 会按 `scripts/wallpapers.txt` 的清单，从 SomeACG 的公开图源镜像抓取、裁成 960×288，并按下面的文件名保存为 `f6app/wallpapers/acg-NNN-*.jpg`。清单是项目维护者从 SomeACG 横屏图源里人工筛选过的 100 张（排除了明显不适合作为壁纸的图）。

- 来源站点：**SomeACG** <https://www.someacg.top/>
- 使用的公开镜像：`edgeone-pic-api` <https://github.com/Elvish064/edgeone-pic-api>（演示站 <https://pic.elvish.me/pc>），其横屏图库均标注来源于 SomeACG；原作品来自 Pixiv。
- 清单与原始文件名（前缀通常是 Pixiv 作品 ID）见下方对照表与 `scripts/wallpapers.txt`。
- 使用方式：

```sh
pip install requests Pillow
python scripts/fetch_wallpapers.py
# 只抓前 10 张测试
python scripts/fetch_wallpapers.py --limit 10
# 推到设备（保留已有图片；仓库自带的 starter 不受影响）
adb push f6app/wallpapers/. /userdata/f6app/wallpapers/
```

抓完后在设备上打开 **工具箱 → 背景 → 进入图库**，会自动刷新。设备上已有 `acg-01-*` 旧命名时，抓取脚本会新增 `acg-001-*` 一套；如不想重复，可先自行清理旧文件。

> 请仅用于个人、非商业的壁纸用途；遵守 SomeACG / Pixiv 的条款，不要重新分发这些图片。若你是画师/权利人并希望移除清单中的某张，请提 Issue。

## 自定义壁纸

把任意 jpg/jpeg/png 放进设备 `/userdata/f6app/wallpapers/`，再进「工具箱 → 背景 → 进入图库」即可。建议先裁成或选择 960×288 附近的横图；其它比例会按居中裁切显示。图片会叠加一层 42% 暖纸白薄纱，保证前景文字可读。

## 100 张清单对照（脚本输出文件名 ← 抓取到的原文件名）

> 文件名前缀（如 `100234583`）通常对应 Pixiv 作品：`https://www.pixiv.net/artworks/<id>`。部分文件是转载命名，ID 不一定能直接对应。


- `acg-001-100234583_p0.jpg` ← `100234583_p0.webp`
- `acg-002-100298143_p0.jpg` ← `100298143_p0.webp`
- `acg-003-100846533_p0.jpg` ← `100846533_p0.webp`
- `acg-004-100917024_p0.jpg` ← `100917024_p0.webp`
- `acg-005-101274284_p0.jpg` ← `101274284_p0.webp`
- `acg-006-101336707_p0.jpg` ← `101336707_p0.webp`
- `acg-007-104308072_p0.jpg` ← `104308072_p0.webp`
- `acg-008-104573348_p0.jpg` ← `104573348_p0.webp`
- `acg-009-115221030_p0.jpg` ← `115221030_p0.webp`
- `acg-010-118303835_p0_scale.jpg` ← `118303835_p0_scale.webp`
- `acg-011-127860602_p0.jpg` ← `127860602_p0.webp`
- `acg-012-131930070_p0_2.jpg` ← `131930070_p0_2.webp`
- `acg-013-133649865_p0_scale.jpg` ← `133649865_p0_scale.webp`
- `acg-014-88043187_p0.jpg` ← `88043187_p0.webp`
- `acg-015-91837671_p0.jpg` ← `91837671_p0.webp`
- `acg-016-93139241_p0.jpg` ← `93139241_p0.webp`
- `acg-017-99601033_p0_2.jpg` ← `99601033_p0_2.webp`
- `acg-018-80950712_p1.jpg` ← `80950712_p1.webp`
- `acg-019-124449221_p0.jpg` ← `124449221_p0.webp`
- `acg-020-124929021_p0.jpg` ← `124929021_p0.webp`
- `acg-021-101033524.jpg` ← `101033524.webp`
- `acg-022-101504373.jpg` ← `101504373.webp`
- `acg-023-102185845.jpg` ← `102185845.webp`
- `acg-024-102548617.jpg` ← `102548617.webp`
- `acg-025-105673359.jpg` ← `105673359.webp`
- `acg-026-106609518.jpg` ← `106609518.webp`
- `acg-027-112603426.jpg` ← `112603426.webp`
- `acg-028-113950140.jpg` ← `113950140.webp`
- `acg-029-114305978.jpg` ← `114305978.webp`
- `acg-030-115836288.jpg` ← `115836288.webp`
- `acg-031-116826839.jpg` ← `116826839.webp`
- `acg-032-119681348.jpg` ← `119681348.webp`
- `acg-033-119718878.jpg` ← `119718878.webp`
- `acg-034-119812287.jpg` ← `119812287.webp`
- `acg-035-120231546.jpg` ← `120231546.webp`
- `acg-036-120447547.jpg` ← `120447547.webp`
- `acg-037-120585463.jpg` ← `120585463.webp`
- `acg-038-120940509.jpg` ← `120940509.webp`
- `acg-039-121523900.jpg` ← `121523900.webp`
- `acg-040-121672286.jpg` ← `121672286.webp`
- `acg-041-122011462.jpg` ← `122011462.webp`
- `acg-042-122208322.jpg` ← `122208322.webp`
- `acg-043-122667934.jpg` ← `122667934.webp`
- `acg-044-124077886.jpg` ← `124077886.webp`
- `acg-045-124928964.jpg` ← `124928964.webp`
- `acg-046-125850574.jpg` ← `125850574.webp`
- `acg-047-126215847.jpg` ← `126215847.webp`
- `acg-048-127122374.jpg` ← `127122374.webp`
- `acg-049-127455205.jpg` ← `127455205.webp`
- `acg-050-129555257.jpg` ← `129555257.webp`
- `acg-051-129598093.jpg` ← `129598093.webp`
- `acg-052-129987543.jpg` ← `129987543.webp`
- `acg-053-130010084.jpg` ← `130010084.webp`
- `acg-054-132032416.jpg` ← `132032416.webp`
- `acg-055-132274887.jpg` ← `132274887.webp`
- `acg-056-132552812.jpg` ← `132552812.webp`
- `acg-057-133138882.jpg` ← `133138882.webp`
- `acg-058-133486591.jpg` ← `133486591.webp`
- `acg-059-133498103.jpg` ← `133498103.webp`
- `acg-060-133561413.jpg` ← `133561413.webp`
- `acg-061-133608163.jpg` ← `133608163.webp`
- `acg-062-133626566.jpg` ← `133626566.webp`
- `acg-063-133851144.jpg` ← `133851144.webp`
- `acg-064-133915571.jpg` ← `133915571.webp`
- `acg-065-515a8977c99ad54a7213efbd.jpg` ← `515a8977c99ad54a7213efbdc656ba7d44519977.webp`
- `acg-066-66595782.jpg` ← `66595782.webp`
- `acg-067-74016100.jpg` ← `74016100.webp`
- `acg-068-75872296.jpg` ← `75872296.webp`
- `acg-069-76510306.jpg` ← `76510306.webp`
- `acg-070-77734148.jpg` ← `77734148.webp`
- `acg-071-78106859.jpg` ← `78106859.webp`
- `acg-072-78375860.jpg` ← `78375860.webp`
- `acg-073-79008828.jpg` ← `79008828.webp`
- `acg-074-81241050.jpg` ← `81241050.webp`
- `acg-075-81941687.jpg` ← `81941687.webp`
- `acg-076-83128832.jpg` ← `83128832.webp`
- `acg-077-83514063.jpg` ← `83514063.webp`
- `acg-078-84571503.jpg` ← `84571503.webp`
- `acg-079-86116193.jpg` ← `86116193.webp`
- `acg-080-87148517.jpg` ← `87148517.webp`
- `acg-081-88450801.jpg` ← `88450801.webp`
- `acg-082-91087868.jpg` ← `91087868.webp`
- `acg-083-91775801.jpg` ← `91775801.webp`
- `acg-084-92060022.jpg` ← `92060022.webp`
- `acg-085-93674438.jpg` ← `93674438.webp`
- `acg-086-93918985.jpg` ← `93918985.webp`
- `acg-087-93943158.jpg` ← `93943158.webp`
- `acg-088-94391271.jpg` ← `94391271.webp`
- `acg-089-94647435.jpg` ← `94647435.webp`
- `acg-090-94755985.jpg` ← `94755985.webp`
- `acg-091-96088320.jpg` ← `96088320.webp`
- `acg-092-97911998.jpg` ← `97911998.webp`
- `acg-093-98508138.jpg` ← `98508138.webp`
- `acg-094-98779883.jpg` ← `98779883.webp`
- `acg-095-99675411.jpg` ← `99675411.webp`
- `acg-096-99936723.jpg` ← `99936723.webp`
- `acg-097-GY.jpg` ← `GY.webp`
- `acg-098-Gl.jpg` ← `Gl.webp`
- `acg-099-GofcbsoWAAAdoy9.jpg` ← `GofcbsoWAAAdoy9.webp`
- `acg-100-Gru17G2XUAAp8Jb.jpg` ← `Gru17G2XUAAp8Jb.webp`
