# 轻light · 自动更新分发

「轻light」Flutter Android 应用的稳定分发仓库：GitHub Pages 提供下载页与自动更新清单，GitHub Releases 提供正式安装包。

## 稳定地址（GitHub Pages）

- 下载页：`https://xiaozhenweiyan.github.io/qinglight/`
- 更新清单：`https://xiaozhenweiyan.github.io/qinglight/version.json`
- 最新版 APK：`https://xiaozhenweiyan.github.io/qinglight/qinglight-2.31.15.apk`
- 网页复刻版：`https://xiaozhenweiyan.github.io/qinglight/web/`（电脑与手机浏览器均可打开，原生能力提示下载安卓 App）
- 可复制更新日志页：`https://xiaozhenweiyan.github.io/qinglight/changelog.html`（自动读取 `version.json`，一键复制更新说明）
- 运维对接文档：[运维对接.md](./运维对接.md)（能碰 / 不能碰边界、版本号规则与核对点）
- 运维交流串：https://github.com/xiaozhenweiyan/qinglight/issues/1

客户端 `lib/update.dart` 的 `UpdateChecker.base` 已指向上述地址，分享码为空。

## 历史 APK 版本命名规范

- **正常命名**（功能已完善、问题已改对，可直接按版本号识别）：`2.11`、`2.16`、`2.17`、`2.18`、`2.21`、`2.23`、`2.24`、`2.25`、`2.28`、`2.29`、`2.29.1`、`2.29.2`。这些版本的 APK 保留 `qinglight-<版本>.apk` 干净命名，tag `v<版本>` 指向对应源码提交。
- **测试快照命名**（旧版本存在未改对的问题，仅作为 git 快照回溯，不建议安装）：文件名加长测试编码后缀 `qinglight-<版本>-SNAP-<commit>-TEST-<阶段码>.apk`，其中 `<commit>` 为该版本发布提交的真实 git 短哈希，Release 标题与正文同步标注；原 tag `v<版本>` 保持不变，仍然是对应提交的 git 快照。

| 版本 | 快照编码 | 当时的已知问题 |
|---|---|---|
| `2.00` | `SNAP-2707288-TEST-EARLY-UPDATE-PROBE` | 自动更新链路初版，更新下载与检测尚不稳定 |
| `2.01` | `SNAP-2707288-TEST-EARLY-UPDATE-FAIL` | 移除网格波浪与按钮高光，但旧版升级下载仍会失败 |
| `2.02` | `SNAP-6aed40e-TEST-NOTES-DRAFT-MD-WIP` | 随手记首轮升级，Markdown 渲染、删除持久化与返回键仍有问题 |
| `2.03` | `SNAP-abd1c2b-TEST-DL-PARALLEL-SLOW` | 4 路并行下载反而更慢，更新检测失败处理不稳 |
| `2.04` | `SNAP-1d120ce-TEST-MD-LIVE-ECHO-DUP` | Markdown 写一句显示一句，且同版本 2.04 重复提示更新 |
| `2.05` | `SNAP-51cf387-TEST-NOTES-BLOCK-NO-DIALOG` | 随手记仍逐行拆块，启动自动检测弹窗不出现、工具页无独立背景 |
| `2.06` | `SNAP-64db94f-TEST-DIALOG-NO-LOCALIZATIONS` | 启动弹窗因拿不到 MaterialLocalizations 从不出现 |
| `2.07` | `SNAP-a7ee376-TEST-TOOL-PAGE-TRANSPARENT` | 除随手记外所有工具页无独立不透明背景，首页透出 |
| `2.08` | `SNAP-ad01556-TEST-UPDATE-POPUP-LATE` | 更新弹窗要先进设置页才弹，点立即更新先白等多源测速 |
| `2.09` | `SNAP-ecb9622-TEST-CHRONO-SPLIT-LEGACY` | 倒计时与秒表仍分离，时长仍需手填带年份日期 |
| `2.10` | `SNAP-42cd6b7-TEST-HOURGLASS-ROUGH-INPUT` | 双向沙漏初版刻意、手填时长，落沙与深浅色切换未修好 |
| `2.12` | `SNAP-b61f00c-TEST-UX-PHASE1-INTERIM` | UX/UE 第一阶段中间态，被 2.13 完整覆盖 |
| `2.13` | `SNAP-12132f3-TEST-UX-PHASE2-INTERIM` | UX/UE 第二阶段中间态，沙漏与外观锁死仍未修 |
| `2.14` | `SNAP-74f914a-TEST-HOURGLASS-ARTIFICIAL` | 沙漏重做仍显刻意，外观切换锁死且落沙不流动 |
| `2.15` | `SNAP-6bf08f7-TEST-THEME-LOCK-SAND-FAKE` | 沙漏精绘后深浅色仍锁死、沙不流动、提示条误进随手记 |
| `2.19` | `SNAP-70e7990-TEST-SCROLL-REGRESSION` | 首页改版引入松手即停、夜空背景丢失与重复切换行三处回归 |
| `2.20` | `SNAP-b64eeb4-TEST-FAKE-BACKDROP-DRAWN` | 滑动与排版已修，但仍是手绘假山景，未换用户原图 |
| `2.22` | `SNAP-3f5f892-TEST-TINT-TOO-FAINT` | 工具分类淡色底托过浅看不清，于 2.24 加深 |
| `2.26` | `SNAP-83a4846-TEST-LAYOUT-AI-UNFINISHED` | 三种排列去 AI 化不彻底，于 2.27 继续修 |
| `2.27` | `SNAP-2290296-TEST-GRID-ROW-GAP-ZERO` | 网格上下两排按钮紧贴无间隔，于 2.28 修复 |

## 目录说明

| 路径 | 说明 |
|---|---|
| `index.html` | 下载页，提供最新版与自动更新体验入口 |
| `version.json` | 自动更新清单（当前指向 alpha 2.31.15 / versionCode 73） |
| `qinglight-2.31.15.apk` | alpha 2.31.15（73），当前最新版，底栏黄色圆盘由 78 缩至 64；三种布局下每个工具按住浮起跟手、松手落回本类最近槽位并持久化；移除「已调整位置」提示弹窗 |
| `qinglight-2.31.14.apk` | alpha 2.31.14（72），设置页顶部标题栏固定不动、修复关于弹层反馈邮箱窄屏溢出 |
| `qinglight-2.31.13.apk` | alpha 2.31.13（71），修复左右对齐连带改变按钮内部排版、更新下载小窗偏上、设置页两个标题与两套背景 |
| `qinglight-2.31.12.apk` | alpha 2.31.12（70），颜色调色台合并并支持 HEX/RGB、新增像素转化与拼豆转化、竖屏扫码与视觉修复 |
| `qinglight-2.31.11.apk` | alpha 2.31.11（69），新增吸顶快捷目录与网格对齐、设置页背景加蒙版与关于、文本工具全面升级、分类内拖动排序 |
| `qinglight-2.02-SNAP-6aed40e-TEST-NOTES-DRAFT-MD-WIP.apk` | alpha 2.02（24），随手记模块全面升级 |
| `qinglight-2.01-SNAP-2707288-TEST-EARLY-UPDATE-FAIL.apk` | alpha 2.01（23），含启动自动检测更新功能 |
| `qinglight-2.00-SNAP-2707288-TEST-EARLY-UPDATE-PROBE.apk` | alpha 2.00（22），含启动自动检测更新功能，安装后会自动发现 2.01 |
| `source/1.9.0/` | 1.9.0 完整 Flutter 源码 |
| `source/2.00-test/` | 2.00 完整 Flutter 源码（含自动检测弹窗与 GitHub Pages 更新地址） |
| `source/2.01/` | 2.01 完整 Flutter 源码（同功能，版本递增） |
| `source/2.02/` | 2.02 完整 Flutter 源码（随手记模块升级） |
| `source/2.11/` | 2.11 完整 Flutter 源码（计时服务与 UX 增强） |
| `source/2.12/` | 2.12 完整 Flutter 源码（全软件 UX/UE 升级第一阶段（全局基础体验）） |

| `source/2.13/` | 2.13 完整 Flutter 源码（全软件 UX/UE 升级第二阶段（撤销、状态反馈与引导）） |

| `source/2.14/` | 2.14 完整 Flutter 源码（双向沙漏重做：真实沙漏图形 + 固定主操作，交互不变） |

| `source/2.15/` | 2.15 完整 Flutter 源码（修复底部导航小圆圈偶发不滑动，重绘写实沙漏，补充外观切换反馈） |

| `source/2.16/` | 2.16 完整 Flutter 源码（修复深浅色被自定义背景锁死、沙漏沙粒不流动、计时提示条误进随手记） |

| `source/2.17/` | 2.17 完整 Flutter 源码（沙漏时长滚轮化，折扣/BMI/分账/百分比/单位/日期告别拼参数） |

| `source/2.18/` | 2.18 完整 Flutter 源码（所有颜色选择彻底告别手填 HEX；修复表单工具点按钮无结果） |

| `source/2.19/` | 2.19 完整 Flutter 源码（按设计稿重做首页夜空山景、品牌艺术字、粘贴识别区与工具目录，底部工具栏保持不变） |

| `source/2.20/` | 2.20 完整 Flutter 源码（恢复原生惯性滚动，夜空山景始终可见，收紧首页排版并移除重复切换行） |

| `source/2.21/` | 2.21 完整 Flutter 源码（首页、所有工具页与随手记页统一铺用户提供的夜空山景原图，移除手绘伪背景） |

| `source/2.22/` | 2.22 完整 Flutter 源码（按分类给工具格加入低饱和淡色底托与图标着色，和夜空晚霞背景协调） |

| `source/2.23/` | 2.23 完整 Flutter 源码（秒表改用机械表盘并新增独立番茄钟） |

| `source/2.24/` | 2.24 完整 Flutter 源码（分类配色加深并修复日常工具问题） |

| `source/2.25/` | 2.25 完整 Flutter 源码（默认自动配色、语义色搭配与更新检测 UE 优化） |

| `source/2.26/` | 2.26 完整 Flutter 源码（三种排列模式统一分类色填充与真实预览） |

| `source/2.27/` | 2.27 完整 Flutter 源码（竖线贴边与去细线柔边按钮） |

| `source/2.28/` | 2.28 完整 Flutter 源码（统一三种排列模式 10px 行距） |

| `source/2.29/` | 2.29 完整 Flutter 源码（下载源并行测速、实时速度与慢源切换反馈） |


| `source/2.29.1/` | 2.29.1 完整 Flutter 源码（随手记与沙漏纸感化、去塑料质感） |

| `source/2.29.2/` | 2.29.2 完整 Flutter 源码（随手记灵感箱纸感统一、沙漏信息增强、折扣三模式） |

| `source/2.29.3/` | 2.29.3 完整 Flutter 源码（折扣件数直输、随手记全视图纸感与沙漏选中态） |

| `source/2.29.4/` | 2.29.4 完整 Flutter 源码（图谱纸签、长按提示、编辑区虚化、落沙与表盘精修） |

| `source/2.30/` | 2.30 完整 Flutter 源码（五项底栏、默认工具页、个人页） |

| `source/2.31/` | 2.31 完整 Flutter 源码（设置页分组卡片重排、导航圆圈对齐放大与局部鼓起） |

| `source/2.31.1/` | 2.31.1 完整 Flutter 源码（逐级验证最快源，全部备用源保留，Pages 兜底） |

| `source/2.31.2/` | 2.31.2 完整 Flutter 源码（底栏圆盘在胶囊内平滑滑动、几乎顶满形成挤压鼓起感） |

| `source/2.31.3/` | 2.31.3 完整 Flutter 源码（胶囊轮廓被圆盘顶出鼓包、160ms 快速滑动、选中未选中尺寸分层、下载源速度门槛与 gh-proxy.org 备用） |

| `source/2.31.4/` | 2.31.4 完整 Flutter 源码（底栏纯 SVG 拖动吸附、个人页与随手记虚化、双高速源测速） |

| `source/2.31.5/` | 2.31.5 完整 Flutter 源码（底栏选中无字与拖动实时切页、个人标题清晰、更多弹层重做） |

| `source/2.31.6/` | 2.31.6 完整 Flutter 源码（修复更新弹层叠层与测速选源矛盾、个人页版本入口、扫码对接浏览器、分隔线去重与流动胶囊） |

| `source/2.31.7/` | 2.31.7 完整 Flutter 源码（底栏正圆与边缘撑开、随手记只虚化背景、子菜单点外收回） |

| `source/2.31.8/` | 2.31.8 完整 Flutter 源码（底栏硬边界与只跟 X 轴全屏不断续拖动） |

| `source/2.31.9/` | 2.31.9 完整 Flutter 源码（拖动到最边鼓起边界、吸附留安全距离、硬边界禁止无限滑） |

| `source/2.31.10/` | 2.31.10 完整 Flutter 源码（连体画布铺满不截断、端头挤压贴合圆盘、圆盘加大、五项等距联动） |

| `source/2.31.11/` | 2.31.11 完整 Flutter 源码（新增吸顶快捷目录与网格对齐、设置页背景加蒙版与关于、文本工具全面升级、分类内拖动排序） |

| `source/2.31.12/` | 2.31.12 完整 Flutter 源码（颜色调色台合并并支持 HEX/RGB、新增像素转化与拼豆转化、竖屏扫码与视觉修复） |
| `source/2.31.13/` | 2.31.13 完整 Flutter 源码（按钮内部居中、更新小窗居中、设置页去重标题与背景） |
| `source/2.31.14/` | 2.31.14 完整 Flutter 源码（设置页顶部固定、关于弹层邮箱窄屏自适应） |
| `source/2.31.15/` | 2.31.15 完整 Flutter 源码（底栏圆盘缩小为 64；三种布局下工具浮起跟手拖动、松手落回本类最近槽位；移除排序提示弹窗） |

## 新增功能：启动自动检测更新

- `lib/update_dialog.dart`：`UpdateChoiceDialog`，按应用主题玻璃质感展示版本号、更新内容，提供「立即更新」与「稍后更新」。
- `lib/main.dart`：`initState` 首帧后调用 `_checkUpdateOnLaunch()`，每次打开应用自动请求 `version.json`；若有新版本则弹窗，用户选择「立即更新」才执行下载与安装，本次启动只提示一次。
- 设置页原有的「检查更新」入口保留。

## 更新清单格式

```json
{
  "versionCode": 73,
  "versionName": "alpha 2.31.15",
  "apk": "qinglight-2.31.15.apk",
  "notes": "更新内容会显示在弹窗里"
}
```

发新版时：同步 `version.dart`、`android/app/build.gradle`、`version.json`、`index.html`，用**同一个签名**构建 APK，推送到 `main` 分支并上传 Release 资产。

