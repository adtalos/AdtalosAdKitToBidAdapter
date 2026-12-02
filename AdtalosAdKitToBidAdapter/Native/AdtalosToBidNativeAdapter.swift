//
//  AdtalosToBidNativeAdapter.swift
//  AdtalosAdKitToBidAdapter
//
//  Created by 赵言 on 2026/3/18.
//

import AdtalosAdKit
import Foundation
import UIKit
import WindMillSDK

protocol AdtalosToBidNativeManager: AnyObject {
  var loadId: UUID { get }
  func handleBidResult(_ result: AWMMediaBidResult!)
  @MainActor func tearDown()
}

@objc(AdtalosToBidNativeAdapter)
public final class AdtalosToBidNativeAdapter: NSObject, @preconcurrency AWMCustomNativeAdapter {

  private weak var bridge: AWMCustomNativeAdapterBridge?
  private var activeManagers: [UUID: AdtalosToBidNativeManager] = [:]
  private var latestLoadId: UUID?

  public required init(bridge: AWMCustomNativeAdapterBridge) {
    self.bridge = bridge
    super.init()
  }

  public func mediatedAdStatus() -> Bool {
    true
  }

  public func loadAd(withPlacementId placementId: String, adSize: CGSize, parameter: AWMParameter) {
    let custom = parameter.customInfo as? [String: Any]
    let appConfig = parameter.extra?[AWMAdLoadingParamMediaExtra] as? [String: Any]
    let selfRender = AdtalosToBidNativeMediatedAdUtils.isSelfRender(customInfo: custom)

    DispatchQueue.main.async { [weak self] in
      guard let self, let bridge = self.bridge else { return }

      let loadId = UUID()
      self.latestLoadId = loadId

      if selfRender {
        let manager = AdtalosToBidNativeAdManager(loadId: loadId, bridge: bridge, adapter: self)
        manager.resetForNewLoad()
        self.activeManagers[loadId] = manager
        manager.load(placementId: placementId)
      } else {
        let manager = AdtalosToBidNativeFeedAdManager(loadId: loadId, bridge: bridge, adapter: self)
        manager.resetForNewLoad()
        self.activeManagers[loadId] = manager
        // App 显式配置优先于后台配置，未配置时默认使用自适应高度。
        let useFixedHeight: Bool
        switch appConfig?["adtalos_use_fixed_height"] ?? custom?["adtalos_use_fixed_height"] {
        case let value as Bool:
          useFixedHeight = value
        case let value as String:
          useFixedHeight = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "true"
        default:
          useFixedHeight = false
        }
        manager.load(
          placementId: placementId,
          adSize: CGSize(
            width: adSize.width,
            height: useFixedHeight && adSize.height > 0 ? adSize.height : 0
          ))
      }
    }
  }

  public func didReceive(_ result: AWMMediaBidResult!) {
    DispatchQueue.main.async { [weak self] in
      guard let self, let id = self.latestLoadId else { return }
      self.activeManagers[id]?.handleBidResult(result)
    }
  }

  @MainActor
  public func destory() {
    for manager in activeManagers.values {
      manager.tearDown()
    }
    activeManagers.removeAll()
    latestLoadId = nil
  }
}

extension AdtalosToBidNativeAdapter {
  @MainActor
  func removeManager(loadId: UUID) {
    activeManagers[loadId] = nil
  }
}
