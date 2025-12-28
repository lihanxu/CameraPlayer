//
//  VideoCaptureViewController.swift
//  CameraPlayer
//
//  Created by Hansen on 2025/12/28.
//

import UIKit
import AVFoundation
import SnapKit

/// VideoCaptureViewController
///
/// 说明：
/// - 该 UIViewController 负责展示摄像头预览界面并协调与 `VideoCapturePresenter` 的交互。
/// - 不直接实现摄像头底层逻辑（由 `VideoCapturePresenter` 管理），本类负责：
///   1. 管理预览容器视图（`previewContainer`），将其作为承载 `AVCaptureVideoPreviewLayer` 的父视图；
///   2. 在合适的生命周期点请求相机权限、配置会话并启动/停止预览；
///   3. 处理用户未授权或被限制时的简单提示（例如弹窗）。
///
/// 线程与使用约定：
/// - Presenter 的会话相关操作在其内部使用专用串行队列执行；本控制器只需在主线程调用其公开接口。
/// - 注意 `requestPermissionsIfNeeded` 的回调可能在任意线程调用，调用方应在需要更新 UI 时切回主线程（示例中已通过 `DispatchQueue.main.async` 处理）。
class VideoCaptureViewController: UIViewController {
    // MARK: - 属性

    /// 负责封装 AVCaptureSession 配置与预览管理的 presenter
    /// 使用约定：在主线程创建并调用其接口；presenter 内部已经处理了与会话相关的并发问题
    private let presenter = VideoCapturePresenter()

    /// 承载预览 layer 的容器视图
    /// 说明：
    /// - 该视图全屏填充控制器的 view，用于插入 `AVCaptureVideoPreviewLayer` 的 layer。
    /// - 所有对视图层级的修改（例如将 preview layer 插入到该 view.layer）必须在主线程进行。
    private let previewContainer = UIView()

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        // 基本 UI 配置：在主线程执行
        view.backgroundColor = .systemBackground
        view.addSubview(previewContainer)
        previewContainer.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        // 请求权限并在回调中继续配置会话/启动预览
        // 重要说明：presenter.requestPermissionsIfNeeded 的 completion 可能在任意线程被回调，
        // 因此此处使用 DispatchQueue.main.async 确保后续的 UI 操作（alert/presenter.attachPreview）在主线程执行。
        presenter.requestPermissionsIfNeeded { [weak self] granted in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if granted {
                    // 用户允许相机访问：按顺序配置 session、附加预览并启动会话
                    // 注意：presenter 内部会在合适的队列上对 session 做配置/启动，这里在主线程按顺序调用 presenter 的接口即可
                    self.presenter.configureSession()
                    self.presenter.attachPreview(to: self.previewContainer)
                    self.presenter.startRunning()
                } else {
                    // 未授权或受限：向用户展示简单提示
                    let alert = UIAlertController(title: "Camera Access", message: "请在设置中允许相机访问。", preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: "确定", style: .default))
                    self.present(alert, animated: true)
                }
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // 在视图即将消失时停止会话以释放摄像头资源
        // presenter.stopRunning 是线程安全的（内部会在 sessionQueue 上执行 stop 操作）
        presenter.stopRunning()
    }
}
