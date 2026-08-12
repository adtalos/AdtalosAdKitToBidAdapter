//
//  AdtalosToBidSplashAdapter.swift
//  AdtalosAdKitToBidAdapter
//
//  Created by 赵言 on 2026/3/18.
//

import AdtalosAdKit
import Foundation
import UIKit
import WindMillSDK

@objc(AdtalosToBidSplashAdapter)
public final class AdtalosToBidSplashAdapter: NSObject, @preconcurrency AWMCustomSplashAdapter {
  public weak var bridge: AWMCustomSplashAdapterBridge?

  private let splashDelegate = AdtalosToBidSplashDelegate()
  private var splashAd: SplashAd?
  private var bottomView: UIView?

  public required init(bridge: AWMCustomSplashAdapterBridge) {
    self.bridge = bridge
    super.init()
    bindDelegate()
  }

  public func mediatedAdStatus() -> Bool {
    return splashAd?.isLoaded ?? false
  }

  // MARK: - Ad Load
  public func loadAd(withPlacementId placementId: String, parameter: AWMParameter) {
    bottomView = parameter.extra[AWMAdLoadingParamSPCustomBottomView] as? UIView

    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }

      self.splashAd?.listener = nil
      if let old = self.splashAd {
        AdtalosToBidAdapterUtils.reportToBidEvent(.tobidDestroy, ad: old)
        old.destroy()
      }

      let ad = SplashAd(unitID: placementId)
      ad.listener = self.splashDelegate
      ad.autoRetry = 0
      self.splashAd = ad
      AdtalosToBidAdapterUtils.reportToBidEvent(.tobidLoad, ad: ad)
      ad.load()
    }
  }

  // MARK: - Ad Show
  public func showSplashAd(in window: UIWindow!, parameter: AWMParameter!) {
    guard mediatedAdStatus() else {
      let error = AdtalosToBidAdapterUtils.makeError("Splash not ready", code: -3001)
      bridge?.splashAdDidShowFailed(self, error: error)
      return
    }

    DispatchQueue.main.async { [weak self, weak window, weak bottomView] in
      guard let self, let ad = self.splashAd else { return }
      if let bottomView = bottomView, let window = window {
        window.addSubview(bottomView)
        let size =
          bottomView.bounds.size == .zero
          ? CGSize(width: window.bounds.width, height: 0)
          : bottomView.bounds.size
        bottomView.frame = CGRect(
          x: 0,
          y: window.bounds.height - size.height,
          width: window.bounds.width,
          height: size.height
        )
        _ = ad.show(view: window, frame: CGRect(
          x: 0,
          y: 0,
          width: window.bounds.width,
          height: window.bounds.height - bottomView.frame.height
        ))
        return
      }
      ad.show()
    }
  }

  // MARK: - 回调客户端竞价结果
  public func didReceive(_ result: AWMMediaBidResult!) {
    AdtalosToBidAdapterUtils.applyBidResult(result, to: splashAd)
  }

  @MainActor
  public func destory() {
    let ad = splashAd
    splashAd?.listener = nil
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidDestroy, ad: ad)
    splashAd?.destroy()
    splashAd = nil
    bottomView?.removeFromSuperview()
    bottomView = nil

    splashDelegate.didLoad = nil
    splashDelegate.didFailToLoad = nil
    splashDelegate.didShow = nil
    splashDelegate.didClick = nil
    splashDelegate.didLeaveApplication = nil
    splashDelegate.didClose = nil
  }

  private func bindDelegate() {
    splashDelegate.didLoad = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self, let ad = self.splashAd, let bridge = self.bridge else { return }
        let ext = AdtalosToBidAdapterUtils.ecpmExt(fromPrice: ad.price)
        bridge.splashAd(self, didAdServerResponseWithExt: ext)
        bridge.splashAdDidLoad(self)
      }
    }

    splashDelegate.didFailToLoad = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        let error = AdtalosToBidAdapterUtils.makeError("Splash load failed", code: -3001)
        self.bridge?.splashAd(self, didLoadFailWithError: error, ext: nil)
      }
    }

    splashDelegate.didShow = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        AdtalosToBidAdapterUtils.reportToBidEvent(.tobidShow, ad: self.splashAd)
        self.bridge?.splashAdWillVisible(self)
      }
    }

    splashDelegate.didClick = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        self.bridge?.splashAdDidClick(self)
      }
    }

    splashDelegate.didLeaveApplication = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        self.bridge?.splashAdWillPresentFullScreenModal(self)
      }
    }

    splashDelegate.didClose = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self, let bridge = self.bridge else { return }
        self.bottomView?.removeFromSuperview()
        self.bottomView = nil
        bridge.splashAdWillClose(self)
        bridge.splashAdDidClose(self)
      }
    }
  }
}
