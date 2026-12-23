//
//  AdtalosToBidBannerAdapter.swift
//  AdtalosAdKitToBidAdapter
//
//  Created by 赵言 on 2026/3/18.
//

import AdtalosAdKit
import Foundation
import UIKit
import WindMillSDK

@objc(AdtalosToBidBannerAdapter)
public final class AdtalosToBidBannerAdapter: NSObject, @preconcurrency AWMCustomBannerAdapter {
  private weak var bridge: AWMCustomBannerAdapterBridge?
  private var bannerAd: BannerAd?
  private weak var bannerView: UIView?
  private let bannerDelegate = AdtalosToBidBannerDelegate()

  public required init(bridge: AWMCustomBannerAdapterBridge) {
    self.bridge = bridge
    super.init()
    bindDelegate()
  }

  public func mediatedAdStatus() -> Bool {
    bannerAd?.isLoaded ?? false
  }

  public func loadAd(placementId: String, parameter: AWMParameter) {
    AdtalosToBidAdapterUtils.loadOnMainThread { [weak self] in
      guard let self else { return }
      let width = UIScreen.main.bounds.width
      let height = width * 5 / 32

      let expectSize: CGSize = {
        if let sizeValue = parameter.extra[WindMillConstant.AdSize] as? NSValue {
          return sizeValue.cgSizeValue
        }
        if let sizeStr = parameter.customInfo?["adSize"] as? String {
          return NSCoder.cgSize(for: sizeStr)
        }
        return CGSize(width: width, height: height)
      }()

      let frame = CGRect(
        origin: .zero, size: expectSize == .zero ? CGSize(width: width, height: height) : expectSize)
      let bannerAd = BannerAd(frame: frame, unitID: placementId)
      self.bannerView = nil
      self.bannerAd = bannerAd
      bannerAd.listener = bannerDelegate
      bannerAd.autoRetry = 0
      AdtalosToBidAdapterUtils.reportToBidEvent(.tobidLoad, ad: bannerAd)
      bannerAd.load()
    }
  }

  public func didReceiveBidResult(_ result: AWMMediaBidResult) {
    AdtalosToBidAdapterUtils.applyBidResult(result, to: bannerAd)
  }

  @MainActor
  public func destory() {
    let ad = bannerAd
    bannerView?.removeFromSuperview()
    bannerView = nil
    bannerAd?.listener = nil
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidDestroy, ad: ad)
    bannerAd?.destroy()
    bannerAd = nil
    bannerDelegate.didLoad = nil
    bannerDelegate.didFailToLoad = nil
    bannerDelegate.didShow = nil
    bannerDelegate.didClick = nil
    bannerDelegate.didLeaveApplication = nil
    bannerDelegate.didClose = nil
  }

  private func bindDelegate() {
    bannerDelegate.didLoad = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self, let ad = self.bannerAd else { return }
        guard let view = ad.view else {
          let error = AdtalosToBidAdapterUtils.makeError("Banner view unavailable", code: -4001)
          self.bridge?.bannerAd(self, didLoadFailWithError: error, ext: nil)
          return
        }
        self.bannerView = view
        let ext = AdtalosToBidAdapterUtils.ecpmExt(fromPrice: ad.price)
        self.bridge?.bannerAd(self, didAdServerResponse: view, ext: ext)
        self.bridge?.bannerAd(self, didLoad: view)
      }
    }

    bannerDelegate.didFailToLoad = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        let error = AdtalosToBidAdapterUtils.makeError("Banner load failed", code: -4001)
        self.bridge?.bannerAd(self, didLoadFailWithError: error, ext: nil)
      }
    }

    bannerDelegate.didShow = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self, let view = self.bannerView else { return }
        AdtalosToBidAdapterUtils.reportToBidEvent(.tobidShow, ad: self.bannerAd)
        self.bridge?.bannerAdDidBecomeVisible(self, bannerView: view)
      }
    }

    bannerDelegate.didClick = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self, let view = self.bannerView else { return }
        self.bridge?.bannerAdDidClick(self, bannerView: view)
      }
    }

    bannerDelegate.didLeaveApplication = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self, let view = self.bannerView else { return }
        self.bridge?.bannerAdWillLeaveApplication(self, bannerAdView: view)
      }
    }

    bannerDelegate.didClose = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self, let view = self.bannerView else { return }
        self.bridge?.bannerAdDidClosed(self, bannerView: view)
      }
    }
  }
}
