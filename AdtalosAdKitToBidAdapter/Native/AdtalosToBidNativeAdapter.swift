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
  var isMediatedAdReady: Bool { get }
  func handleBidResult(_ result: AWMMediaBidResult)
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
    guard let latestLoadId else { return false }
    return activeManagers[latestLoadId]?.isMediatedAdReady ?? false
  }

  public func loadAd(placementId: String, adSize: CGSize, parameter: AWMParameter) {
    let custom = parameter.customInfo
    let appConfig = parameter.extra[WindMillConstant.MediaExtra] as? [String: Any]
    let selfRender = AdtalosToBidNativeMediatedAdUtils.isSelfRender(customInfo: custom)

    AdtalosToBidAdapterUtils.loadOnMainThread { [weak self] in
      guard let self, let bridge = self.bridge else { return }

      let loadId = UUID()
      self.latestLoadId = loadId

      if selfRender {
        let manager = AdtalosToBidNativeAdManager(loadId: loadId, bridge: bridge, adapter: self)
        self.activeManagers[loadId] = manager
        manager.load(placementId: placementId)
      } else {
        let manager = AdtalosToBidNativeFeedAdManager(loadId: loadId, bridge: bridge, adapter: self)
        self.activeManagers[loadId] = manager
        // App 显式配置优先于后台配置，未配置时默认使用自适应高度。
        let useFixedHeight: Bool
        let key = MediationConfigurationKey.useFixedHeight
        let requestValue = bridge.adRequest?().options?[key]
        switch requestValue ?? appConfig?[key] ?? custom?[key] {
        case let value as Bool:
          useFixedHeight = value
        case let value as String:
          useFixedHeight = value.lowercased() == "true"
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

  public func didReceiveBidResult(_ result: AWMMediaBidResult) {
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
