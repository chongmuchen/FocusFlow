# 专注岛（FocusFlow）

一款使用 SwiftUI 编写的本地专注力训练 App，最低支持 iOS 16。项目没有第三方依赖，训练记录和用户设置仅保存在设备本地。

## 已实现训练

- 深度专注：5 / 15 / 25 / 45 分钟倒计时，支持目标、暂停、后台时间校正。
- 呼吸专注：平衡呼吸、放松呼吸、方形呼吸，支持减弱动态效果和切后台自动暂停。
- 舒尔特方格：3×3、4×4、5×5，记录用时、误触和正确率。
- 色词挑战：三档干扰强度，20 / 40 / 60 题，记录正确率和平均反应时间。
- 节奏反应：目标/干扰信号、提前点击、漏点和反应时统计。
- 数字记忆：正序/倒序回忆，自适应 3–9 位难度。

## 其他功能

- 今日目标、累计时长、连续训练天数。
- 近 7 天训练图表和最近记录。
- Codable + UserDefaults 本地持久化。
- 深色模式、动态字体、VoiceOver 标签、触觉反馈开关。
- iPhone / iPad 通用工程和原创 App 图标。

## 运行

1. 使用 Xcode 16 或更高版本打开 `FocusFlow.xcodeproj`。
2. 选择一个 iOS 16 或更高版本的模拟器。
3. 点击 Run。

命令行验证：

```bash
xcodebuild \
  -project FocusFlow.xcodeproj \
  -scheme FocusFlow \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  clean build
```

运行单元测试：

```bash
xcodebuild \
  -project FocusFlow.xcodeproj \
  -scheme FocusFlow \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  test
```

真机运行时，请在 Xcode 的 Signing & Capabilities 中选择自己的 Team，并按需修改 Bundle Identifier。

## 数据说明

App 不请求网络、通知、相机、麦克风或健康数据权限。清除训练记录不会改变每日目标、触觉或外观设置。

> 本 App 用于日常注意力练习与习惯养成，不提供医疗诊断或治疗建议。
