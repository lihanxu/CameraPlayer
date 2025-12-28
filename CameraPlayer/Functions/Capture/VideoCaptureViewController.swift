//
//  VideoCaptureViewController.swift
//  CameraPlayer
//
//  Created by Hansen on 2025/12/28.
//
import UIKit
import AVFoundation
import SnapKit

class VideoCaptureViewController: UIViewController {
    private let presenter = VideoCapturePresenter()
    private let previewContainer = UIView()

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemBackground
        view.addSubview(previewContainer)
        previewContainer.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        presenter.requestPermissionsIfNeeded { [weak self] granted in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if granted {
                    self.presenter.configureSession()
                    self.presenter.attachPreview(to: self.previewContainer)
                    self.presenter.startRunning()
                } else {
                    let alert = UIAlertController(title: "Camera Access", message: "请在设置中允许相机访问。", preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: "确定", style: .default))
                    self.present(alert, animated: true)
                }
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        presenter.stopRunning()
    }
}
