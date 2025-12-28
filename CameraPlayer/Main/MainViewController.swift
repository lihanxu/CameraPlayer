//
//  MainViewController.swift
//  CameraPlayer
//
//  Created by Hansen on 2025/12/28.
//

import SnapKit
import UIKit

class MainViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    /// 功能枚举
    enum Function: String, CaseIterable {
        case videoCapture = "视频采集"
        case videoComposition = "视频合成"
    }

    /// 功能点
    var functions: [Function] = Function.allCases

    /// 功能列表
    var functionView: UITableView = .init()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "CameraPlayer"
        view.backgroundColor = .systemBackground
        setupFunctionView()
    }

    /// 设置功能列表
    private func setupFunctionView() {
        functionView.dataSource = self
        functionView.delegate = self
        functionView.register(UITableViewCell.self, forCellReuseIdentifier: "FunctionCell")
        view.addSubview(functionView)
        functionView.snp.makeConstraints { make in
            // 安全区域内对齐
            make.edges.equalTo(view.safeAreaLayoutGuide)
        }
    }

    // tableView 代理

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return functions.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "FunctionCell", for: indexPath)
        guard functions.count > indexPath.row else { return cell }
        let function = functions[indexPath.row]
        cell.textLabel?.text = function.rawValue
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard functions.count > indexPath.row else { return }
        let function = functions[indexPath.row]
        let vc: UIViewController
        switch function {
        case .videoCapture:
            vc = VideoCaptureViewController()
        case .videoComposition:
            vc = VideoCompositionViewController()
        }
        vc.title = function.rawValue
        navigationController?.pushViewController(vc, animated: true)
    }
}
