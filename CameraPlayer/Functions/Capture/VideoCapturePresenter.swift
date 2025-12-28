//
//  VideoCapturePresenter.swift
//  CameraPlayer
//
//  Created by Hansen on 2025/12/28.
//

import AVFoundation
import CocoaLumberjack
import UIKit

/// VideoCapturePresenter
///
/// 说明：
/// - 该类负责封装 AVCaptureSession 的配置、预览层创建和会话的启动/停止逻辑。
/// - 将相机会话的操作放到私有的串行队列（`sessionQueue`）上执行，避免与主线程竞争。UI 相关更新（例如将预览层添加到视图）必须在主线程执行。
/// - `ViewController`（或持有该 Presenter 的类）应负责在合适的时机调用 `requestPermissionsIfNeeded`、`configureSession`、`attachPreview(to:)`、`startRunning()` 与 `stopRunning()`。
/// - 该类不会直接处理录像或拍照的输出（例如文件写入或样本缓冲处理），只负责输入设备与预览的管理。
class VideoCapturePresenter: NSObject {
    // MARK: - 私有属性

    /// AVCaptureSession 实例，负责管理输入/输出和会话状态
    /// 线程约束：对 session 的开始/停止与配置应在 `sessionQueue` 上完成以避免竞争
    private let session = AVCaptureSession()

    /// 串行队列，用于执行 session 的配置与启动/停止操作
    /// 目的：避免在主线程或其他并发上下文中对 session 进行并发修改
    private let sessionQueue = DispatchQueue(label: "video.capture.session")

    /// 当前使用的摄像头输入（AVCaptureDeviceInput），当为 nil 时表示尚未添加视频输入
    /// 线程约束：读写应在 sessionQueue 内同步或按照本类约定的方式访问
    private var videoDeviceInput: AVCaptureDeviceInput?

    /// 用于展示摄像头预览的 layer（AVCaptureVideoPreviewLayer）
    /// 说明：该属性可以在主线程读取以更新 UI（例如 frame），但初始化/关联与 session 的操作由 sessionQueue 发起并在主线程完成 layer 的插入
    private(set) var previewLayer: AVCaptureVideoPreviewLayer?

    // MARK: - 初始化

    override init() {
        super.init()
        // 设置默认的会话分辨率/质量
        session.sessionPreset = .high
    }

    // MARK: - 权限请求

    /// 请求相机权限（如果需要）
    ///
    /// 参数：
    /// - completion: 回调在异步完成后调用，参数为 Bool 表示是否获得相机权限
    ///
    /// 说明：
    /// - 如果权限已授权（.authorized）则立即回调 true。
    /// - 如果权限未决定（.notDetermined）则会弹出系统权限对话，结果在闭包中返回（可能在任意线程）。
    /// - 其他状态（.denied/.restricted）会立即回调 false。
    func requestPermissionsIfNeeded(completion: @escaping (Bool) -> Void) {
        DDLogInfo("Requesting video capture permissions.")
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            // 已授权
            completion(true)
        case .notDetermined:
            // 尚未决定：请求权限，系统会弹出提示
            AVCaptureDevice.requestAccess(for: .video) { granted in
                completion(granted)
            }
        default:
            // 包括 .denied 和 .restricted
            completion(false)
        }
    }

    // MARK: - 会话配置

    /// 配置 AVCaptureSession：添加视频输入（优先后置摄像头，备选前置），并尝试添加音频输入。
    ///
    /// 说明与注意事项：
    /// - 该方法会在 `sessionQueue` 中同步执行以确保配置在串行上下文中完成。
    /// - 如果已经有 videoDeviceInput（已配置过），方法会直接返回以避免重复配置。
    /// - 捕获错误会被记录（DDLogError），调用者可根据日志或 UI 提示用户。
    func configureSession() {
        DDLogInfo("Configuring video capture session.")
        sessionQueue.sync {
            // 如果已经配置过输入（videoDeviceInput 非 nil），则直接返回
            guard videoDeviceInput == nil else { return }
            do {
                let defaultVideoDevice: AVCaptureDevice?
                // 优先使用后置广角摄像头
                if let backCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) {
                    DDLogInfo("Using back camera as default video device.")
                    defaultVideoDevice = backCamera
                } else if let frontCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) {
                    // 若后置不可用，使用前置摄像头作为备选
                    DDLogInfo("Back camera not available, using front camera as default video device.")
                    defaultVideoDevice = frontCamera
                } else {
                    defaultVideoDevice = nil
                }

                // 无可用视频设备：记录错误并返回
                guard let videoDevice = defaultVideoDevice else {
                    DDLogError("No video device available.")
                    return
                }

                // 尝试创建设备输入（可能抛出）
                let videoDeviceInput = try AVCaptureDeviceInput(device: videoDevice)

                session.beginConfiguration()
                if session.canAddInput(videoDeviceInput) {
                    DDLogInfo("Adding video device input to session.")
                    session.addInput(videoDeviceInput)
                    // 更新本地引用，后续调用将忽略重复配置
                    self.videoDeviceInput = videoDeviceInput
                }

                // 可选：为录制或部分播放场景添加音频输入
                if let audioDevice = AVCaptureDevice.default(for: .audio) {
                    let audioInput = try AVCaptureDeviceInput(device: audioDevice)
                    if session.canAddInput(audioInput) {
                        DDLogInfo("Adding audio device input to session.")
                        session.addInput(audioInput)
                    }
                }

                session.commitConfiguration()
            } catch {
                // 捕获并记录任何在创建 AVCaptureDeviceInput 或添加输入时抛出的错误
                DDLogError("VideoCapturePresenter.configureSession error: \(error)")
            }
        }
    }

    // MARK: - 预览层管理

    /// 将预览层（AVCaptureVideoPreviewLayer）附加到指定视图
    ///
    /// 参数：
    /// - view: 要承载预览 layer 的 UIView（通常来自 ViewController 的某个占位视图）
    ///
    /// 语义与线程：
    /// - 会在 `sessionQueue` 上检查并创建 previewLayer（保证与 session 的关联在队列中安全进行），
    ///   但将 layer 插入到视图层级和更新 frame 的操作会在主线程执行（因为 UIKit 操作必须在主线程）。
    /// - 如果 previewLayer 已存在，该方法仅更新其 frame 以适应目标视图的 bounds。
    func attachPreview(to view: UIView) {
        DDLogInfo("Attaching preview layer to view.")
        sessionQueue.sync {
            if previewLayer == nil {
                // 创建并配置 preview layer，将其绑定到 session
                let preview = AVCaptureVideoPreviewLayer(session: session)
                preview.videoGravity = .resizeAspectFill
                // UI 操作（设置 frame、将 layer 插入到 view）必须在主线程执行
                DispatchQueue.main.async {
                    preview.frame = view.bounds
                    view.layer.insertSublayer(preview, at: 0)
                }
                self.previewLayer = preview
            } else {
                // 已存在 previewLayer：只需更新 frame（在主线程）
                DispatchQueue.main.async {
                    self.previewLayer?.frame = view.bounds
                }
            }
        }
    }

    // MARK: - 会话控制

    /// 启动会话（异步）
    ///
    /// 说明：
    /// - 实际调用 `session.startRunning()` 在 `sessionQueue` 异步执行，避免阻塞调用线程（通常是主线程）。
    /// - 调用方可以在启动前确保已经调用 `configureSession()` 并且已获得相机权限。
    func startRunning() {
        sessionQueue.async {
            if !self.session.isRunning {
                DDLogInfo("Starting video capture session.")
                self.session.startRunning()
            }
        }
    }

    /// 停止会话（异步）
    ///
    /// 说明：
    /// - 在 `sessionQueue` 异步调用 `session.stopRunning()`。
    /// - 停止会话应与应用的生命周期（例如视图消失或进入后台）相协同，以节省资源并释放摄像头权限占用。
    func stopRunning() {
        sessionQueue.async {
            if self.session.isRunning {
                DDLogInfo("Stopping video capture session.")
                self.session.stopRunning()
            }
        }
    }
}
