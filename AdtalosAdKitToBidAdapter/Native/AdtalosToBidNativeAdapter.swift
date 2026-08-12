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
        manager.load(placementId: placementId, adSize: adSize)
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
