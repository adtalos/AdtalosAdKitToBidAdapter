//
//  AdtalosToBidAdapterUtils.swift
//  AdtalosAdKitToBidAdapter
//
//  Created by 赵言 on 2026/3/18.
//

import AdtalosAdKit
import Foundation
import WindMillSDK

/// ToBid 适配器事件码，避免直接依赖 AdtalosAdKit.EventType 中的 tobid 段。
enum ToBidAdapterEvent: Int32 {
  case tobidInit = 460
  case tobidLoad = 461
  case tobidShow = 462
  case tobidDestroy = 463
}

enum AdtalosToBidAdapterUtils {
  static let adapterSDKVersion: String = "1.0.5"

  static func loadOnMainThread(_ load: @escaping @MainActor () -> Void) {
    guard Thread.isMainThread else {
      DispatchQueue.main.async { load() }
      return
    }
    MainActor.assumeIsolated(load)
  }

  static func ecpmExt(fromPrice price: Int64) -> [String: Any] {
    [
      WindMillConstant.ECPM: String(max(0, price))
    ]
  }

  static func makeError(_ message: String, code: Int) -> NSError {
    NSError(
      domain: "com.adtalos.tobidAdapter",
      code: code,
      userInfo: [NSLocalizedDescriptionKey: message]
    )
  }

  static func applyBidResult(_ result: AWMMediaBidResult, to ad: BaseAd?) {
    guard let ad else { return }
    if result.win {
      ad.sendWinNotice(result.winnerPrice)
    } else {
      ad.sendLossNotice(lossReason(from: result.bidResult.reason))
    }
  }

  static func lossReason(from reason: TBReason) -> LossReason {
    switch reason {
    case .aboveBottomPrice:
      return .bidPriceFilter
    case .timeout:
      return .timeoutFilter
    case .blockCompetingProducts:
      return .completeFilter
    case .none, .noFill, .bidFailed, .cacheExpired, .blockFrequencyControl, .blockMaterial, .other,
      .custom:
      return .otherFilter
    @unknown default:
      return .otherFilter
    }
  }

  // MARK: - ToBid mediation event reporting

  static func reportToBidEvent(_ eventType: ToBidAdapterEvent, ad: BaseAd?) {
    DispatchQueue.main.async {
      EventReporter.apply(
        eventType: eventType.rawValue,
        adToken: ad?.unitID ?? "",
        eventID: ad?.adResponseEventID ?? "",
        requestID: ad?.adResponseRequestID ?? ""
      )
    }
  }
}
