//
//  AdtalosToBidNativeFeedAdManager.swift
//  AdtalosAdKitToBidAdapter
//
//  Created by 赵言 on 2026/3/18.
//

import AdtalosAdKit
import Foundation
import UIKit
import WindMillSDK

final class AdtalosToBidNativeFeedAdManager: NSObject, Listener, VideoListener,
  AdtalosToBidNativeManager
{

  let loadId: UUID
  weak var bridge: AWMCustomNativeAdapterBridge?
  weak var adapter: AdtalosToBidNativeAdapter?

  private var feedAd: FeedAd?
  private var callbackToken: UIView?
  private var didReceiveRendered = false
  private var didRequestRender = false

  init(loadId: UUID, bridge: AWMCustomNativeAdapterBridge?, adapter: AdtalosToBidNativeAdapter?) {
    self.loadId = loadId
    self.bridge = bridge
    self.adapter = adapter
    super.init()
  }

  var isMediatedAdReady: Bool {
    callbackToken != nil && feedAd?.isLoaded == true
  }

  @MainActor
  func load(placementId: String, adSize: CGSize) {
    let ad = FeedAd(
      frame: CGRect(
        x: 0, y: 0,
        width: adSize.width > 0 ? adSize.width : UIScreen.main.bounds.width,
        height: adSize.height > 0 ? adSize.height : 0
      ),
      unitID: placementId)
    feedAd = ad
    ad.listener = self
    ad.videoListener = self
    ad.autoRetry = 0
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidLoad, ad: ad)
    ad.load()
  }

  func handleBidResult(_ result: AWMMediaBidResult) {
    guard let ad = feedAd else { return }
    if result.win {
      let bidPrice = result.winnerPrice
      guard ad.price == bidPrice else { return }
      ad.sendWinNotice(bidPrice)
    } else {
      ad.sendLossNotice(AdtalosToBidAdapterUtils.lossReason(from: result.bidResult.reason))
    }
  }

  @MainActor
  func releaseHeldAdAfterUnregister() {
    releaseFeedAdResources()
    adapter?.removeManager(loadId: loadId)
  }

  @MainActor
  func tearDown() {
    releaseFeedAdResources()
    adapter?.removeManager(loadId: loadId)
  }

  @MainActor
  private func releaseFeedAdResources() {
    let ad = feedAd
    feedAd?.listener = nil
    feedAd?.videoListener = nil
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidDestroy, ad: ad)
    feedAd?.destroy()
    feedAd = nil
    callbackToken = nil
  }

  func onBeforeRequest() {}

  func onLoaded() {
    DispatchQueue.main.async { [weak self] in
      self?.deliverLoadedOnMain()
    }
  }

  @MainActor
  private func deliverLoadedOnMain() {
    guard let adapter, let bridge else { return }
    guard let feedAd, feedAd.isLoaded, let feedView = feedAd.view else {
      bridge.nativeAd(
        adapter,
        didLoadFailWithError: AdtalosToBidAdapterUtils.makeError("Feed ad not ready", code: -5002))
      return
    }

    callbackToken = feedView
    let ext = AdtalosToBidAdapterUtils.ecpmExt(fromPrice: feedAd.price)
    bridge.nativeAd(adapter, didAdServerResponseWithExt: ext)

    let viewCreator = AdtalosToBidNativeFeedViewCreator(feedAd: feedAd) { [weak self] in
      self?.handleFeedRefreshData()
    } onUnregister: { [weak self] in
      self?.releaseHeldAdAfterUnregister()
    }
    let mediated = AWMMediatedNativeAd(
      data: AdtalosToBidNativeMaterialData(), viewCreator: viewCreator, originAd: feedView)
    mediated.view = feedView
    bridge.nativeAd(adapter, didLoadWithNativeAds: [mediated])
  }

  func onFailedToLoad(_ error: Error) {
    guard let adapter, let bridge else { return }
    bridge.nativeAd(adapter, didLoadFailWithError: error)
  }

  func onRendered() {
    didReceiveRendered = true
    notifyRenderSuccessIfNeeded()
  }

  private func handleFeedRefreshData() {
    didRequestRender = true
    notifyRenderSuccessIfNeeded()
  }

  private func notifyRenderSuccessIfNeeded() {
    // FeedAd.view 可能在 ToBid 请求刷新前同步触发 onRendered。
    guard didReceiveRendered, didRequestRender else { return }
    didReceiveRendered = false
    DispatchQueue.main.async { [weak self] in
      guard let self, let adapter, let bridge, let view = self.callbackToken else { return }
      bridge.nativeAd(adapter, renderSuccessWithExpressView: view)
    }
  }

  func onShown() {
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidShow, ad: feedAd)
    guard let adapter, let bridge, let token = callbackToken else { return }
    bridge.nativeAd(adapter, didVisibleWithMediatedNativeAd: token)
  }

  func onClicked() {
    guard let adapter, let bridge, let token = callbackToken else { return }
    bridge.nativeAd(adapter, didClickWithMediatedNativeAd: token)
  }

  func onLeftApplication() {
    guard let adapter, let bridge, let token = callbackToken else { return }
    bridge.nativeAd(adapter, willPresentFullScreenModalWithMediatedNativeAd: token)
  }

  func onClosed() {
    guard let adapter, let bridge, let token = callbackToken else { return }
    bridge.nativeAd(adapter, didClose: token, closeReasons: [])
  }

  func onVideoLoad(_ metadata: VideoMetadata) {}
  
  func onVideoStart() {
    reportVideoState(.Started)
  }
  
  func onVideoPlay() {
    reportVideoState(.Started)
  }
  
  func onVideoPause() {
    reportVideoState(.Paused)
  }
  
  func onVideoEnd() {
    reportVideoState(.Finished)
  }
  
  func onVideoVolumeChange(_ volume: Double, muted: Bool) {}
  func onVideoTimeUpdate(_ currentTime: Double, duration: Double) {}
  
  func onVideoError() {
    reportVideoState(.Error)
  }
  
  func onVideoBreak() {
    reportVideoState(.Stoped)
  }
  
  private func reportVideoState(_ state: WindMillMediaPlayerStatus) {
    guard let adapter, let bridge, let token = callbackToken else { return }
    bridge.nativeAd(adapter, videoStateDidChangedWithState: state, andNativeAd: token)
  }
}
