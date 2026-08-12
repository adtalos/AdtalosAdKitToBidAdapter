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
  private var callbackToken: AnyObject?
  private var didReceiveRendered = false

  init(loadId: UUID, bridge: AWMCustomNativeAdapterBridge?, adapter: AdtalosToBidNativeAdapter?) {
    self.loadId = loadId
    self.bridge = bridge
    self.adapter = adapter
    super.init()
  }

  func resetForNewLoad() {
    didReceiveRendered = false
    callbackToken = nil
  }

  var isMediatedAdReady: Bool {
    feedAd?.isLoaded ?? false
  }

  @MainActor
  func load(placementId: String, adSize: CGSize) {
    let size = adSize
    let width = size.width > 0 ? size.width : UIScreen.main.bounds.width
    let height = size.height

    let ad: FeedAd = {
      guard width > 0, height > 0 else {
        return FeedAd(unitID: placementId)
      }
      return FeedAd(frame: CGRect(x: 0, y: 0, width: width, height: height), unitID: placementId)
    }()
    feedAd = ad
    ad.listener = self
    ad.videoListener = self
    ad.autoRetry = 0
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidLoad, ad: ad)
    ad.load()
  }

  func handleBidResult(_ result: AWMMediaBidResult!) {
    guard let ad = feedAd, ad.isLoaded else { return }
    if result.win {
      let bidPrice = Int64(result.winnerPrice)
      guard ad.price == bidPrice else { return }
      ad.sendWinNotice(bidPrice)
    } else {
      ad.sendLossNotice(.otherFilter)
      DispatchQueue.main.async {
        ad.destroy()
      }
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
      bridge.nativeAd?(
        adapter,
        didLoadFailWithError: AdtalosToBidAdapterUtils.makeError("Feed ad not ready", code: -5002))
      return
    }

    callbackToken = feedAd.view
    let ext = AdtalosToBidAdapterUtils.ecpmExt(fromPrice: feedAd.price)
    bridge.nativeAd?(adapter, didAdServerResponseWithExt: ext)

    let viewCreator = AdtalosToBidNativeFeedViewCreator(feedAd: feedAd) { [weak self] in
      self?.handleFeedRefreshData()
    } onUnregister: { [weak self] in
      self?.releaseHeldAdAfterUnregister()
    }
    let mediated = AWMMediatedNativeAd()
    mediated.originMediatedNativeAd = feedView
    mediated.viewCreator = viewCreator
    mediated.view = feedView
    bridge.nativeAd?(adapter, didLoadWith: [mediated])
  }

  func onFailedToLoad(_ error: Error) {
    guard let adapter, let bridge else { return }
    bridge.nativeAd?(adapter, didLoadFailWithError: error as NSError)
  }

  func onRendered() {
    didReceiveRendered = true
    notifyRenderSuccessIfNeeded()
  }

  private func handleFeedRefreshData() {
    guard didReceiveRendered else { return }
    notifyRenderSuccessIfNeeded()
  }

  private func notifyRenderSuccessIfNeeded() {
    DispatchQueue.main.async { [weak self] in
      guard let self, let adapter, let bridge else { return }
      if let view = self.feedAd?.view {
        bridge.nativeAd?(adapter, renderSuccessWithExpressView: view)
      }
    }
  }

  func onShown() {
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidShow, ad: feedAd)
    guard let adapter, let bridge, let token = callbackToken else { return }
    bridge.nativeAd?(adapter, didVisibleWithMediatedNativeAd: token)
  }

  func onClicked() {
    guard let adapter, let bridge, let token = callbackToken else { return }
    bridge.nativeAd?(adapter, didClickWithMediatedNativeAd: token)
  }

  func onLeftApplication() {
    guard let adapter, let bridge, let token = callbackToken else { return }
    bridge.nativeAd?(adapter, willPresentFullScreenModalWithMediatedNativeAd: token)
  }

  func onClosed() {
    guard let adapter, let bridge, let token = callbackToken else { return }
    bridge.nativeAd?(adapter, didClose: token, closeReasons: [])
  }

  func onVideoLoad(_ metadata: VideoMetadata) {}
  
  func onVideoStart() {
    reportVideoState(.started)
  }
  
  func onVideoPlay() {
    reportVideoState(.started)
  }
  
  func onVideoPause() {
    reportVideoState(.paused)
  }
  
  func onVideoEnd() {
    reportVideoState(.stoped)
  }
  
  func onVideoVolumeChange(_ volume: Double, muted: Bool) {}
  func onVideoTimeUpdate(_ currentTime: Double, duration: Double) {}
  
  func onVideoError() {
    reportVideoState(.error)
  }
  
  func onVideoBreak() {
    reportVideoState(.stoped)
  }
  
  private func reportVideoState(_ state: WindMillMediaPlayerStatus) {
    guard let adapter, let bridge, let token = callbackToken else { return }
    bridge.nativeAd?(adapter, videoStateDidChangedWithState: state, andNativeAd: token)
  }
}
