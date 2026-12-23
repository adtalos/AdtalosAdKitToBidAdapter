//
//  AdtalosToBidNativeAdManager.swift
//  AdtalosAdKitToBidAdapter
//
//  Created by 赵言 on 2026/3/18.
//

import AdtalosAdKit
import Foundation
import UIKit
import WindMillSDK

final class AdtalosToBidNativeAdManager: NSObject, Listener, VideoListener,
  AdtalosToBidNativeManager
{

  let loadId: UUID
  weak var bridge: AWMCustomNativeAdapterBridge?
  weak var adapter: AdtalosToBidNativeAdapter?

  private var nativeAd: NativeAd?
  private var callbackToken: NativeResponse?
  private var pendingVideo: NativeResponse?

  init(loadId: UUID, bridge: AWMCustomNativeAdapterBridge?, adapter: AdtalosToBidNativeAdapter?) {
    self.loadId = loadId
    self.bridge = bridge
    self.adapter = adapter
    super.init()
  }

  var isMediatedAdReady: Bool {
    callbackToken != nil && nativeAd?.isLoaded == true
  }

  @MainActor
  func load(placementId: String) {
    let ad = NativeAd(unitID: placementId)
    nativeAd = ad
    ad.listener = self
    ad.videoListener = self
    ad.autoRetry = 0
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidLoad, ad: ad)
    ad.load()
  }

  func handleBidResult(_ result: AWMMediaBidResult) {
    guard let ad = nativeAd else { return }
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
    releaseNativeAdResources()
    adapter?.removeManager(loadId: loadId)
  }

  @MainActor
  func tearDown() {
    releaseNativeAdResources()
    adapter?.removeManager(loadId: loadId)
  }

  @MainActor
  private func releaseNativeAdResources() {
    let ad = nativeAd
    nativeAd?.nativeResponse?.unregisterViews()
    nativeAd?.listener = nil
    nativeAd?.videoListener = nil
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidDestroy, ad: ad)
    nativeAd?.destroy()
    nativeAd = nil
    pendingVideo = nil
    callbackToken = nil
  }

  func onBeforeRequest() {}

  func onLoaded() {
    AdtalosToBidAdapterUtils.loadOnMainThread { [weak self] in
      self?.deliverLoadedOnMain()
    }
  }

  @MainActor
  private func deliverLoadedOnMain() {
    guard let adapter, let bridge else { return }

    guard let nativeAd, nativeAd.isLoaded, let response = nativeAd.nativeResponse else {
      bridge.nativeAd(
        adapter,
        didLoadFailWithError: AdtalosToBidAdapterUtils.makeError("Native ad not ready", code: -5001)
      )
      return
    }

    let ext = AdtalosToBidAdapterUtils.ecpmExt(fromPrice: nativeAd.price)
    bridge.nativeAd(adapter, didAdServerResponseWithExt: ext)

    if response.hasVideo && response.videoMetadata == nil {
      pendingVideo = response
      return
    }
    deliver(nativeAd, response: response)
  }

  @MainActor
  private func deliver(_ nativeAd: NativeAd, response: NativeResponse) {
    guard let adapter, let bridge else { return }
    callbackToken = response
    let viewCreator = AdtalosToBidNativeSelfRenderViewCreator(nativeAd: nativeAd) { [weak self] in
      self?.releaseHeldAdAfterUnregister()
    }
    let mediated = AWMMediatedNativeAd(
      data: AdtalosToBidNativeMaterialData(response: response),
      viewCreator: viewCreator, originAd: response)
    bridge.nativeAd(adapter, didLoadWithNativeAds: [mediated])
    if response.hasVideo {
      DispatchQueue.main.async { [weak response] in
        response?.refreshMotionHintViewPosition()
      }
    }
  }

  func onFailedToLoad(_ error: Error) {
    guard let adapter, let bridge else { return }
    bridge.nativeAd(adapter, didLoadFailWithError: error)
  }

  func onRendered() {}

  func onShown() {
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidShow, ad: nativeAd)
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

  func onVideoLoad(_ metadata: VideoMetadata) {
    AdtalosToBidAdapterUtils.loadOnMainThread { [weak self] in
      guard let self, let nativeAd, let response = pendingVideo else { return }
      pendingVideo = nil
      deliver(nativeAd, response: response)
    }
  }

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
    if pendingVideo != nil {
      pendingVideo = nil
      onFailedToLoad(AdtalosToBidAdapterUtils.makeError("Native video load failed", code: -5003))
      return
    }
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
