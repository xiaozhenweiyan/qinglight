# 轻light · 自动更新分发

「轻light」Flutter Android 应用的稳定分发仓库：GitHub Pages 提供下载页与自动更新清单，GitHub Releases 提供正式安装包。

## 稳定地址（GitHub Pages）

- 下载页：`https://xiaozhenweiyan.github.io/qinglight/`
- 更新清单：`https://xiaozhenweiyan.github.io/qinglight/version.json`
- 最新版 APK：`https://xiaozhenweiyan.github.io/qinglight/qinglight-2.29.a.apk`

客户端 `lib/update.dart` 的 `UpdateChecker.base` 已指向上述地址，分享码为空。

## 目录说明

| 路径 | 说明 |
|---|---|
| `index.html` | 下载页，提供最新版与自动更新体验入口 |
| `version.json` | 自动更新清单（当前指向 alpha 2.29.a / versionCode 52） |
| `qinglight-2.29.a.apk` | alpha 2.29.a（52），当前最新版，随手记与沙漏纸感化、去塑料质感|
| `qinglight-2.02.apk` | alpha 2.02（24），随手记模块全面升级 |
| `qinglight-2.01.apk` | alpha 2.01（23），含启动自动检测更新功能 |
| `qinglight-2.00.apk` | alpha 2.00（22），含启动自动检测更新功能，安装后会自动发现 2.01 |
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

| `source/2.29.a/` | 2.29.a 完整 Flutter 源码（随手记与沙漏纸感化、去塑料质感） |

## 新增功能：启动自动检测更新

- `lib/update_dialog.dart`：`UpdateChoiceDialog`，按应用主题玻璃质感展示版本号、更新内容，提供「立即更新」与「稍后更新」。
- `lib/main.dart`：`initState` 首帧后调用 `_checkUpdateOnLaunch()`，每次打开应用自动请求 `version.json`；若有新版本则弹窗，用户选择「立即更新」才执行下载与安装，本次启动只提示一次。
- 设置页原有的「检查更新」入口保留。

## 更新清单格式

```json
{
  "versionCode": 52,
  "versionName": "alpha 2.29.a",
  "apk": "qinglight-2.29.a.apk",
  "notes": "更新内容会显示在弹窗里"
}
```

发新版时：同步 `version.dart`、`android/app/build.gradle`、`version.json`、`index.html`，用**同一个签名**构建 APK，推送到 `main` 分支并上传 Release 资产。

