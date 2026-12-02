//
//  AdtalosToBidInterstitialAdapter.swift
//  AdtalosAdKitToBidAdapter
//
//  Created by 赵言 on 2026/3/18.
//

import AdtalosAdKit
import Foundation
import UIKit
import WindMillSDK

@objc(AdtalosToBidInterstitialAdapter)
public final class AdtalosToBidInterstitialAdapter: NSObject,
  @preconcurrency AWMCustomInterstitialAdapter
{
  private weak var bridge: AWMCustomInterstitialAdapterBridge?
  private var interstitialAd: InterstitialAd?
  private let interstitialDelegate = AdtalosToBidInterstitialDelegate()

  public required init(bridge: AWMCustomInterstitialAdapterBridge) {
    self.bridge = bridge
    super.init()
    bindDelegate()
  }

  public func mediatedAdStatus() -> Bool {
    interstitialAd?.isLoaded ?? false
  }

  public func loadAd(withPlacementId placementId: String, parameter: AWMParameter) {
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      let interstitialAd = InterstitialAd(unitID: placementId)
      self.interstitialAd = interstitialAd
      interstitialAd.listener = self.interstitialDelegate
      interstitialAd.videoListener = self.interstitialDelegate
      interstitialAd.autoRetry = 0
      AdtalosToBidAdapterUtils.reportToBidEvent(.tobidLoad, ad: interstitialAd)
      interstitialAd.load()
    }
  }

  public func showAd(
    fromRootViewController viewController: UIViewController, parameter: AWMParameter
  ) -> Bool {
    guard interstitialAd != nil else {
      reportShowFailure()
      return false
    }

    DispatchQueue.main.async { [weak self] in
      guard let self = self, let interstitialAd = self.interstitialAd else { return }
      if !interstitialAd.show() {
        self.reportShowFailure()
      }
    }
    return true
  }

  private func reportShowFailure() {
    let error = AdtalosToBidAdapterUtils.makeError("Interstitial not ready", code: -1001)
    bridge?.interstitialAdDidShowFailed?(self, error: error)
  }

  public func didReceive(_ result: AWMMediaBidResult!) {
    AdtalosToBidAdapterUtils.applyBidResult(result, to: interstitialAd)
  }

  @MainActor
  public func destory() {
    let ad = interstitialAd
    interstitialAd?.listener = nil
    interstitialAd?.videoListener = nil
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidDestroy, ad: ad)
    interstitialAd?.destroy()
    interstitialAd = nil
    interstitialDelegate.didLoad = nil
    interstitialDelegate.didFailToLoad = nil
    interstitialDelegate.didVisible = nil
    interstitialDelegate.didClick = nil
    interstitialDelegate.didClose = nil
    interstitialDelegate.didPlayFinish = nil
    interstitialDelegate.didVideoError = nil
  }

  private func bindDelegate() {
    interstitialDelegate.didLoad = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self, let ad = self.interstitialAd else { return }
        let ext = AdtalosToBidAdapterUtils.ecpmExt(fromPrice: ad.price)
        self.bridge?.interstitialAd?(self, didAdServerResponseWithExt: ext)
        self.bridge?.interstitialAdDidLoad?(self)
      }
    }

    interstitialDelegate.didFailToLoad = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        let error = AdtalosToBidAdapterUtils.makeError("Interstitial load failed", code: -1001)
        self.bridge?.interstitialAd?(self, didLoadFailWithError: error, ext: nil)
      }
    }

    interstitialDelegate.didVisible = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        AdtalosToBidAdapterUtils.reportToBidEvent(.tobidShow, ad: self.interstitialAd)
        self.bridge?.interstitialAdDidVisible?(self)
      }
    }

    interstitialDelegate.didClick = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        self.bridge?.interstitialAdDidClick?(self)
      }
    }

    interstitialDelegate.didClose = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        self.bridge?.interstitialAdDidClose?(self)
      }
    }

    interstitialDelegate.didPlayFinish = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        self.bridge?.interstitialAd?(self, didPlayFinishWithError: nil)
      }
    }

    interstitialDelegate.didVideoError = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        let error = AdtalosToBidAdapterUtils.makeError("Interstitial playback failed", code: -1002)
        self.bridge?.interstitialAd?(self, didPlayFinishWithError: error)
      }
    }
  }
}
