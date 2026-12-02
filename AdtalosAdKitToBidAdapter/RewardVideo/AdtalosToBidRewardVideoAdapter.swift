//
//  AdtalosToBidRewardVideoAdapter.swift
//  AdtalosAdKitToBidAdapter
//
//  Created by 赵言 on 2026/3/18.
//

import AdtalosAdKit
import Foundation
import UIKit
import WindMillSDK

@objc(AdtalosToBidRewardVideoAdapter)
public final class AdtalosToBidRewardVideoAdapter: NSObject,
  @preconcurrency AWMCustomRewardedVideoAdapter
{

  private weak var bridge: AWMCustomRewardedVideoAdapterBridge?
  private var rewardVideoAd: RewardVideoAd?
  private let rewardVideoDelegate = AdtalosToBidRewardVideoDelegate()

  public required init!(bridge: (any AWMCustomRewardedVideoAdapterBridge)!) {
    self.bridge = bridge
    super.init()
    bindDelegate()
  }

  init(bridge: AWMCustomRewardedVideoAdapterBridge? = nil, rewardVideoAd: RewardVideoAd? = nil) {
    self.bridge = bridge
    self.rewardVideoAd = rewardVideoAd
  }

  public func mediatedAdStatus() -> Bool {
    return rewardVideoAd?.isLoaded ?? false
  }

  public func loadAd(withPlacementId placementId: String, parameter: AWMParameter) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      let rewardVideoAd = RewardVideoAd(unitID: placementId)
      self.rewardVideoAd = rewardVideoAd
      rewardVideoAd.listener = self.rewardVideoDelegate
      rewardVideoAd.videoListener = self.rewardVideoDelegate
      rewardVideoAd.autoRetry = 0
      AdtalosToBidAdapterUtils.reportToBidEvent(.tobidLoad, ad: rewardVideoAd)
      rewardVideoAd.load()
    }
  }

  public func showAd(
    fromRootViewController viewController: UIViewController, parameter: AWMParameter
  ) -> Bool {
    guard rewardVideoAd != nil else {
      reportShowFailure()
      return false
    }

    DispatchQueue.main.async { [weak self] in
      guard let self = self, let rewardVideoAd = self.rewardVideoAd else { return }
      if !rewardVideoAd.show() {
        self.reportShowFailure()
      }
    }
    return true
  }

  private func reportShowFailure() {
    let error = AdtalosToBidAdapterUtils.makeError("Reward video not ready", code: -2001)
    bridge?.rewardedVideoAdDidShowFailed?(self, error: error)
  }

  public func didReceive(_ result: AWMMediaBidResult!) {
    AdtalosToBidAdapterUtils.applyBidResult(result, to: rewardVideoAd)
  }

  @MainActor
  public func destory() {
    let ad = rewardVideoAd
    rewardVideoAd?.listener = nil
    rewardVideoAd?.videoListener = nil
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidDestroy, ad: ad)
    rewardVideoAd?.destroy()
    rewardVideoAd = nil
    rewardVideoDelegate.didLoad = nil
    rewardVideoDelegate.didFailToLoad = nil
    rewardVideoDelegate.didVisible = nil
    rewardVideoDelegate.didClick = nil
    rewardVideoDelegate.didClose = nil
    rewardVideoDelegate.didRewarded = nil
    rewardVideoDelegate.didPlayFinish = nil
    rewardVideoDelegate.didVideoError = nil
  }

  private func bindDelegate() {
    rewardVideoDelegate.didLoad = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self, let ad = self.rewardVideoAd else { return }
        let ext = AdtalosToBidAdapterUtils.ecpmExt(fromPrice: ad.price)
        self.bridge?.rewardedVideoAd?(self, didAdServerResponseWithExt: ext)
        self.bridge?.rewardedVideoAdDidLoad?(self)
      }
    }

    rewardVideoDelegate.didFailToLoad = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        let error = AdtalosToBidAdapterUtils.makeError("Reward video load failed", code: -2001)
        self.bridge?.rewardedVideoAd?(self, didLoadFailWithError: error, ext: nil)
      }
    }

    rewardVideoDelegate.didVisible = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        AdtalosToBidAdapterUtils.reportToBidEvent(.tobidShow, ad: self.rewardVideoAd)
        self.bridge?.rewardedVideoAdDidVisible?(self)
      }
    }

    rewardVideoDelegate.didClick = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        self.bridge?.rewardedVideoAdDidClick?(self)
      }
    }

    rewardVideoDelegate.didClose = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        self.bridge?.rewardedVideoAdWillClose?(self)
        self.bridge?.rewardedVideoAdDidClose?(self)
      }
    }

    rewardVideoDelegate.didRewarded = { [weak self] _ in
      DispatchQueue.main.async { [weak self] in
        guard let self, let bridge = self.bridge else { return }
        let info = WindMillRewardInfo()
        info.isCompeltedView = true
        if let request = bridge.adRequest() {
          info.userId = request.userId
        }
        self.bridge?.rewardedVideoAd?(self, didRewardSuccessWith: info)
      }
    }

    rewardVideoDelegate.didPlayFinish = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        self.bridge?.rewardedVideoAd?(self, didPlayFinishWithError: nil)
      }
    }

    rewardVideoDelegate.didVideoError = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        let error = AdtalosToBidAdapterUtils.makeError("Reward video playback failed", code: -2002)
        self.bridge?.rewardedVideoAd?(self, didPlayFinishWithError: error)
      }
    }
  }
}
