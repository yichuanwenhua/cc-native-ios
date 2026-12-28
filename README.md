# CC 原生 iOS App（SwiftUI 工程）

一套**真正的原生 iOS 客户端**工程：Swift + SwiftUI 从零实现，**没有任何 WKWebView / 套壳网页**。
界面、聊天、通讯录、发现、我的、通知、本地存储全部由原生代码完成，网络层直接对接现有 CC 后端接口。

---

## 先说清楚三件事实（避免走弯路）

| 事实 | 说明 |
|---|---|
| **IPA 必须用 macOS + Xcode 编译** | iOS 应用的二进制只能由 Apple 工具链产出。这台 Linux 云主机/Windows 电脑上没有 iOS SDK，所以我能交付的是「可直接编译出 IPA 的完整工程 + 一键脚本」，不是现成的 ipa 文件。 |
| **有两条出包路线** | A：你在 Mac 上 `./scripts/build-ipa.sh signed`，直接得到签名 IPA。B：没有 Mac，把工程推到 GitHub，仓库自带 Actions 工作流在云端 macOS 上编译出**未签名 IPA**，下载回来用 Sideloadly 自签安装。 |
| **远程推送要付费开发者账号** | APNs 需要 688 元/年那档账号的 Push Notifications 能力。免费 Apple ID 自签的包只能收到本地通知，服务器推不过去；而且免费签名 7 天过期，需要重签。 |

---

## 这一版做了什么

### 已经原生实现（可直接用）

- **登录**：CC 号 + 密码，令牌存钥匙串（Keychain），支持切换服务器地址（高级设置）
- **消息列表**：会话按最后消息时间倒序，未读角标、在线状态、下拉刷新、新消息自动置顶
- **聊天**：文字、图片发送（相册选图→压缩→上传→发送）、图片点击全屏、按 5 分钟分段显示时间、向上翻页加载更早消息、进入即上报已读
- **通讯录**：官方账号分组、好友列表、按昵称/CC 号本地筛选、**添加好友必须输入完整 CC 号精确查找**（与网页端规则一致）
- **发现**：朋友圈（原生信息流、点赞、评论展示、多图九宫格）、同频聊天（原生公共频道，可发文字）
- **我的**：资料卡（含官方/会员标识）、通知状态、本地聊天记录条数与图片缓存大小、清理缓存、关于、退出登录
- **通知**：首启权限引导页 → 系统授权框 → 上报 deviceToken → 前台横幅 / 后台横幅 / 锁屏提醒 → 点通知直达对应会话 → 静默推送触发增量同步 → App 图标角标 = 未读数
- **深色模式**：跟随系统，全部使用自适应色

### 为什么它比网页版快（核心差异）

1. **本地数据库当事实来源**：会话、消息、好友全部落在 App 沙盒的 `cc.sqlite`（Application Support/CC/），打开 App 先渲染本地内容，**零等待**。
2. **增量同步而不是全量拉取**：启动后只调 `/api/sync?since=<上次时间戳>`，只取变化的部分；聊天页只补最近一屏。
3. **实时通道常驻**：直接用原生 SSE 长连接（`/api/stream`），有新消息立即进列表，不用刷新、不用轮询。
4. **图片磁盘缓存**：头像、聊天图片、朋友圈图带 SHA256 命名的本地缓存，第二次打开同一张图不发网络请求；聊天图片还会把本地路径写回数据库，断网也能看历史图。
5. **后台不耗电**：切到后台主动断开长连接，靠 APNs 唤醒，回前台再补差量。

### 还没原生化（下一阶段按模块补，不会用网页凑）

会员中心、红包/转账收发面板、扫一扫、语音/视频通话、群管理面板、游戏中心、签到福利。
这些目前**没有放进 App**（宁可不做也不用 WebView 糊上去）。要哪个模块先做，告我，我按同样方式原生实现。

---

## 目录结构

```
cc-native-ios/
├─ CCNative.xcodeproj/           # 可直接双击打开（Xcode 16+，同步文件夹，加文件不用改工程）
├─ project.yml                   # 备选：XcodeGen 描述文件（xcodegen generate 也能生成工程）
├─ Config/
│  ├─ Info.plist                 # 权限文案、后台模式、URL Scheme
│  └─ CCNative.entitlements      # aps-environment（推送能力）
├─ CCNative/
│  ├─ App/
│  │  ├─ CCNativeApp.swift       # 入口 + 前后台切换
│  │  └─ AppDelegate.swift（合并在上）  # APNs 回调、静默推送、后台拉取
│  ├─ Core/
│  │  ├─ Config.swift            # 接口基址、环境、版本
│  │  ├─ Keychain.swift          # 令牌存储
│  │  ├─ API.swift               # HTTP 客户端（统一 ok/error 信封）
│  │  ├─ Models.swift            # 用户/消息/会话/朋友圈/广场
│  │  ├─ AnyJSON.swift           # 兼容字段形态变化的兜底类型
│  │  ├─ LocalDB.swift           # SQLite：conv/msg/friend/meta 四张表
│  │  ├─ SyncEngine.swift        # 启动、增量、SSE 实时、发送、已读
│  │  ├─ PushManager.swift       # 通知权限、令牌上报、点通知直达
│  │  └─ ImageStore.swift        # 图片内存+磁盘缓存、异步图片视图
│  ├─ UI/                        # 登录/消息/聊天/通讯录/发现/我的/权限引导
│  └─ Assets.xcassets/           # 1024 图标
├─ server/
│  ├─ cc-push.js                 # 零依赖 APNs 发送模块
│  └─ 集成说明.md                 # 服务端 3 处改动，照着贴即可
└─ scripts/build-ipa.sh          # 一键出包（signed / unsigned 两种模式）
```

---

## 怎么出 IPA

### 路线 A：有 Mac

```bash
cd cc-native-ios
chmod +x scripts/build-ipa.sh

# 有证书（推荐，能收推送）
TEAM_ID=你的TeamID BUNDLE_ID=cn.yccmhq.cc ./scripts/build-ipa.sh signed

# 没证书，只要个能装的包
./scripts/build-ipa.sh unsigned
```

产物在 `build/`：`ipa/CCNative.ipa`（签名）或 `CCNative-unsigned.ipa`（未签名）。

也可以直接在 Xcode 里打开 `CCNative.xcodeproj`：
1. 选中 CCNative target → Signing & Capabilities → 选你的 Team，Bundle Identifier 改成你的（要和描述文件一致）。
2. 确认 **Push Notifications** 能力已勾上（entitlements 里已声明 `aps-environment`）。
3. 插上手机点 Run，或 Product → Archive → Distribute App → Development。

### 路线 B：没有 Mac（Windows 也能出包）

1. 新建一个 GitHub 私有仓库，把整个 `cc-native-ios` 目录推上去。
2. 仓库自带 `.github/workflows/ios-ipa.yml`，推 `main` 分支即自动在 `macos-14` 上编译。
3. 打开 Actions → 最新一次运行 → 下载产物 `CCNative-unsigned-ipa`，解压得到 `CCNative-unsigned.ipa`。
4. 用 **Sideloadly**（Windows）导入这个 ipa，选你的证书签名后装到手机，详见《自签安装指南.md》。

---

## 让推送真正用起来

按 `server/集成说明.md` 改 CC 后端 3 个位置（引入模块、加两个路由、发消息后触发推送），
再把 `.p8` 私钥配好即可。**没有配推送时 App 也能正常用**，只是收不到锁屏提醒。

---

## 常见问题

- **打开工程提示需要更高版本 Xcode**：本工程用了 Xcode 16 的「同步文件夹」特性（新增 Swift 文件不用改工程文件）。若你的 Xcode 较旧，执行 `brew install xcodegen && xcodegen generate`，用 `project.yml` 生成一份老格式工程。
- **运行报 “Signing for CCNative requires a development team”**：Xcode 里选 Team 即可；或用 `build-ipa.sh unsigned`。
- **装好后打不开 / 闪退**：多半是描述文件里的 Bundle ID 与 `cn.yccmhq.cc` 不一致。在 Xcode 里把 Bundle Identifier 改成描述文件里的那个，重新打包。
- **收不到推送**：先看 App 内「我的 → 消息通知」是否已开启；再看服务端日志有没有 `[push] APNs 未配置`；Debug 包必须用 `APNS_ENV=development`（sandbox），正式包用 `production`。
- **想改接口地址**：登录页 → 高级设置；或 `CCNative/Core/Config.swift` 里的 `defaultBase`。
