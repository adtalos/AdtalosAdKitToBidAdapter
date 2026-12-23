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
  public func loadAd(placementId: String, parameter: AWMParameter) {
    bottomView = parameter.extra[WindMillConstant.BottomView] as? UIView

    AdtalosToBidAdapterUtils.loadOnMainThread { [weak self] in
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
  public func showSplashAdInWindow(_ window: UIWindow, parameter: AWMParameter) {
    bottomView = parameter.showExtra[WindMillConstant.BottomView] as? UIView
      ?? parameter.extra[WindMillConstant.BottomView] as? UIView ?? bottomView
    guard splashAd != nil else {
      reportShowFailure()
      return
    }

    DispatchQueue.main.async { [weak self, weak window, weak bottomView] in
      guard let self, let ad = self.splashAd else { return }
      // ToBid 对外要求传入 Window；这里取其根控制器作为真正的广告承载容器。
      guard let window = window, let viewController = window.rootViewController else {
        // 无法取得根控制器时，使用广告对象自身的展示逻辑兜底。
        if !ad.show() {
          self.reportShowFailure()
        }
        return
      }
      if let bottomView = bottomView {
        // 底部 View 必须和广告放在同一个 VC 层级，避免直接挂在 Window 上压住落地页。
        let size =
          bottomView.bounds.size == .zero ? CGSize(width: window.bounds.width, height: 0)
          : bottomView.bounds.size
        bottomView.frame = CGRect(
          x: 0,
          y: viewController.view.bounds.height - size.height,
          width: window.bounds.width,
          height: size.height
        )
        // 统一使用 VC 承载广告，点击后落地页可正常显示在开屏广告上方。
        guard ad.show(viewController: viewController, frame: CGRect(
          x: 0,
          y: 0,
          width: window.bounds.width,
          height: viewController.view.bounds.height - bottomView.frame.height
        )) else {
          self.reportShowFailure()
          return
        }
        viewController.view.addSubview(bottomView)
      } else if !ad.show() {
        self.reportShowFailure()
      }
    }
  }

  private func reportShowFailure() {
    let error = AdtalosToBidAdapterUtils.makeError("Splash not ready", code: -3001)
    bridge?.splashAdDidShowFailed(self, error: error)
  }

  // MARK: - 回调客户端竞价结果
  public func didReceiveBidResult(_ result: AWMMediaBidResult) {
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
