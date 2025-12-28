# Copilot / AI Agent 使用说明（针对 CameraPlayer）

目的：为接入 AI 编码代理的助手提供足够的、与仓库相关的上下文，使其能快速、准确地修改与扩展代码。

- **仓库类型**：单目标 iOS 应用（Storyboard-based）。
- **主要入口**：`AppDelegate.swift` 和 `SceneDelegate.swift`（场景配置在 `Info.plist` 的 `UISceneConfigurations` 中）。
- **主 UI**：`Main.storyboard`（位于 `Base.lproj/Main.storyboard`），主视图控制器使用自定义类 `ViewController`（实现位于 `CameraPlayer/ViewController.swift`）。
- **资源**：图片与图标存放在 `Assets.xcassets/`，应用图标在 `Assets.xcassets/AppIcon.appiconset`。

重要背景与约束（AI 要点）：

- 界面是基于 Storyboard 的——不要在不打开 storyboard 的前提下随意重命名 IBOutlet/IBAction 或自定义类名，否则会破坏连接。
- 项目使用 `.xcodeproj`（不是 Swift Package 或 CocoaPods），对项目结构修改（如 `project.pbxproj`）请优先使用 Xcode GUI 或明确的 xcodeproj 操作脚本。
- 目前没有测试目标（仓库内无单元测试目录），添加测试时请创建对应 Xcode test target 并在 project 文件中注册。

常见任务与示例命令：

- 在本地用 Xcode 打开并运行（推荐）
  - 打开：`open CameraPlayer.xcodeproj`
  - 运行：在 Xcode 中选择模拟器或设备，点击 Run。
- CLI 构建（常用示例）
  - 构建：
    `xcodebuild -project CameraPlayer.xcodeproj -scheme CameraPlayer -destination 'platform=iOS Simulator,name=iPhone 14' build`
  - 打包（只作示例，可能需要签名配置）：
    `xcodebuild -project CameraPlayer.xcodeproj -scheme CameraPlayer -configuration Release archive -archivePath ./build/CameraPlayer.xcarchive`

代码修改建议（针对 AI 代理）

- 小而可验证的改动优先：先在 `ViewController.swift` 做单一、可回退的更改，运行模拟器验证 UI 是否仍能加载（Main.storyboard 未破损）。
- 若要新增 UI 元素或 outlet：
  1. 在 `Main.storyboard` 中添加控件并设置 `ViewController` 为 customClass。
  2. 在 `ViewController.swift` 中添加 outlet/方法，然后在 storyboard 中连接。
  3. 避免直接在 `project.pbxproj` 或 storyboard XML 中手工修改连接 ID，除非非常熟悉 Xcode 的 XML 格式。
- 配置与 Info.plist 修改：scene 配置在 `Info.plist`，尽量通过 Xcode 的 Target > Info 页面修改以保持格式一致。

项目特定规则与约束（可被 AI 强制遵循）：

- 不要添加或修改第三方依赖管理（如增加 SPM、CocoaPods）除非得到明确许可。
- 保持 storyboard-based UI：不强行迁移到纯代码 UI，除非任务要求并得到确认。
- 当修改任何 UI 或资源文件（`Assets.xcassets`、`Main.storyboard`）时，建议提交包含这两类文件的单个 PR，便于人工验证。

检查点（AI 修改提交前自测）：

- 能在模拟器上成功构建并启动主屏幕（Launch successful）。
- `Main.storyboard` 中的初始 ViewController 的 customClass 为 `ViewController`，并且 app 未因 outlet 断连崩溃。

如果信息不完整，请询问：

- 是否允许更改项目配置（signing / bundle identifier）以便在真机上调试？
- 是否准备接受添加测试 target？
- 是否计划引入外部依赖（如 AVFoundation 扩展库）？

CocoaPods 集成说明（已添加 Podfile 引入 SnapKit）：

- 已在仓库根添加 `Podfile`，包含 `SnapKit`：

  ```ruby
  platform :ios, '15.0'
  use_frameworks!

  target 'CameraPlayer' do
    pod 'SnapKit'
  end
  ```

- 本地安装与使用步骤（在仓库根目录运行）：

  ```bash
  gem install cocoapods    # 若未安装 CocoaPods
  pod install              # 生成 CameraPlayer.xcworkspace
  open CameraPlayer.xcworkspace
  ```

- 集成注意事项：
  - 集成后必须使用 `.xcworkspace` 打开工程（不要再用 `.xcodeproj`）。
  - 若项目有手动 Signing/Team 配置，打开 workspace 后在 Xcode 检查 Target > Signing & Capabilities。
  - Podfile 中已设置 `IPHONEOS_DEPLOYMENT_TARGET = 15.0` 的 post_install 钩子，以避免最低平台不一致的问题。

—— End of instructions
