//
//  AdtalosToBidSplashDelegate.swift
//  AdtalosAdKitToBidAdapter
//
//  Created by 赵言 on 2026/3/18.
//

import AdtalosAdKit
import Foundation
import WindMillSDK

final class AdtalosToBidSplashDelegate: NSObject, Listener {
  var didLoad: (() -> Void)?
  var didFailToLoad: (() -> Void)?
  var didShow: (() -> Void)?
  var didClick: (() -> Void)?
  var didLeaveApplication: (() -> Void)?
  var didClose: (() -> Void)?

  public func onBeforeRequest() {}

  public func onLoaded() {
    didLoad?()
  }

  public func onFailedToLoad(_ error: any Error) {
    didFailToLoad?()
  }

  public func onRendered() {}

  public func onShown() {
    didShow?()
  }

  public func onClicked() {
    didClick?()
  }

  public func onLeftApplication() {
    didLeaveApplication?()
  }

  public func onClosed() {
    didClose?()
  }
}
