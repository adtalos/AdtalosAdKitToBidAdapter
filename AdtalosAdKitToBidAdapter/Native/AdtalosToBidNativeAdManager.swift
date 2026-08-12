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
  private var callbackToken: AnyObject?

  init(loadId: UUID, bridge: AWMCustomNativeAdapterBridge?, adapter: AdtalosToBidNativeAdapter?) {
    self.loadId = loadId
    self.bridge = bridge
    self.adapter = adapter
    super.init()
  }

  func resetForNewLoad() {
    callbackToken = nil
  }

  var isMediatedAdReady: Bool {
    nativeAd?.isLoaded ?? false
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

  func handleBidResult(_ result: AWMMediaBidResult!) {
    guard let ad = nativeAd, ad.isLoaded else { return }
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

    guard let nativeAd, nativeAd.isLoaded, let response = nativeAd.nativeResponse else {
      bridge.nativeAd?(
        adapter,
        didLoadFailWithError: AdtalosToBidAdapterUtils.makeError("Native ad not ready", code: -5001)
      )
      return
    }

    callbackToken = nativeAd.nativeResponse
    let ext = AdtalosToBidAdapterUtils.ecpmExt(fromPrice: nativeAd.price)
    bridge.nativeAd?(adapter, didAdServerResponseWithExt: ext)

    if response.hasVideo {
      return
    }

    let mediated = AWMMediatedNativeAd()
    let data = AdtalosToBidNativeMaterialData(response: response)
    mediated.data = data
    mediated.originMediatedNativeAd = nativeAd.nativeResponse as Any
    let viewCreator = AdtalosToBidNativeSelfRenderViewCreator(nativeAd: nativeAd) { [weak self] in
      self?.releaseHeldAdAfterUnregister()
    }
    mediated.viewCreator = viewCreator
    bridge.nativeAd?(adapter, didLoadWith: [mediated])
  }

  func onFailedToLoad(_ error: Error) {
    guard let adapter, let bridge else { return }
    bridge.nativeAd?(adapter, didLoadFailWithError: error as NSError)
  }

  func onRendered() {}

  func onShown() {
    AdtalosToBidAdapterUtils.reportToBidEvent(.tobidShow, ad: nativeAd)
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

  func onVideoLoad(_ metadata: VideoMetadata) {
    DispatchQueue.main.async { [weak self] in
      guard let self, let adapter, let bridge else { return }
      guard let nativeAd, nativeAd.isLoaded, let response = nativeAd.nativeResponse else { return }
      guard response.hasVideo else { return }

      let mediated = AWMMediatedNativeAd()
      let data = AdtalosToBidNativeMaterialData(response: response)
      mediated.data = data
      mediated.originMediatedNativeAd = nativeAd.nativeResponse as Any
      let viewCreator = AdtalosToBidNativeSelfRenderViewCreator(nativeAd: nativeAd) { [weak self] in
        self?.releaseHeldAdAfterUnregister()
      }
      mediated.viewCreator = viewCreator
      bridge.nativeAd?(adapter, didLoadWith: [mediated])

      if let response = nativeAd.nativeResponse {
        DispatchQueue.main.async { [weak response] in
          response?.refreshMotionHintViewPosition()
        }
      }
    }
  }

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
