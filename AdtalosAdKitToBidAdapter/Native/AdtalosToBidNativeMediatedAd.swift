//
//  AdtalosToBidNativeMediatedAd.swift
//  AdtalosAdKitToBidAdapter
//
//  Created by 赵言 on 2026/3/18.
//

import AdtalosAdKit
import Foundation
import SDWebImage
import UIKit
import WindMillSDK

// MARK: - AWMMediatedNativeAdData

final class AdtalosToBidNativeMaterialData: NSObject, AWMMediatedNativeAdData {
  var title: String?
  var desc: String?
  var iconUrl: String?
  var callToAction: String?
  var rating: CGFloat = 0
  var imageUrlList: [String]?
  var adMode: AWMMediatedNativeAdMode
  var adType: AWMNativeAdSlotAdType = .Feed
  var interactionType: AWMNativeAdInteractionType = .Custorm
  var networkId: WindMillAdn = .None
  var videoCoverImage: AWMADImage?
  var videoUrl: String?
  var imageModelList: [AWMADImage]?

  override init() {
    adMode = .NativeExpress
    super.init()
  }

  init(response: NativeResponse) {
    adMode = AdtalosToBidNativeMediatedAdUtils.adMode(for: response)
    super.init()
    title = response.title
    desc = response.desc
    iconUrl = response.iconURL
    callToAction = response.buttonText
    imageUrlList = response.imageURLList.isEmpty
      ? (response.imageURL.isEmpty ? [] : [response.imageURL]) : response.imageURLList
    videoUrl = response.videoURL
    imageModelList = imageUrlList?.map { url in
      let image = AWMADImage()
      image.imageURL = url
      image.width = CGFloat(response.imageWidth)
      image.height = CGFloat(response.imageHeight)
      return image
    }
    if response.hasVideo {
      videoCoverImage = imageModelList?.first
    }
  }
}

// MARK: - View creators

@MainActor
final class AdtalosToBidNativeSelfRenderViewCreator: NSObject,
  @preconcurrency AWMMediatedNativeAdViewCreator
{
  weak var nativeAd: NativeAd?
  private let onUnregister: () -> Void

  private weak var rootViewController: UIViewController?
  private lazy var logoImageView: UIImageView = {
    let view = UIImageView(frame: CGRect(x: 0, y: 0, width: 20, height: 20))
    view.contentMode = .scaleAspectFit
    return view
  }()

  private lazy var mainImageView: UIImageView = {
    let v = UIImageView()
    v.contentMode = .scaleAspectFit
    v.clipsToBounds = true
    return v
  }()

  init(nativeAd: NativeAd, onUnregister: @escaping () -> Void) {
    self.nativeAd = nativeAd
    self.onUnregister = onUnregister
    super.init()
  }

  var mediaView: UIView? {
    return nativeAd?.nativeResponse?.videoView
  }

  var adLogoView: UIView? {
    let urlString = nativeAd?.nativeResponse?.logoURL ?? ""
    let url = urlString.isEmpty ? nil : URL(string: urlString)
    if logoImageView.sd_imageURL != url {
      logoImageView.sd_setImage(with: url)
    }
    return logoImageView
  }

  var dislikeBtn: UIButton? { nil }

  var imageView: UIImageView? {
    syncMainImageView()
    return mainImageView
  }

  var imageViewArray: [UIImageView]? { nil }

  func refreshData() {
    syncMainImageView()
  }

  func setRootViewController(_ viewController: UIViewController?) {
    rootViewController = viewController
  }

  func registerContainer(_ containerView: UIView, withClickableViews clickableViews: [UIView]) {
    syncMainImageView()
    nativeAd?.nativeResponse?.registerViews(
      containerView,
      clickViews: clickableViews,
      closeViews: []
    )
  }

  func unregisterDataObject() {
    mainImageView.sd_cancelCurrentImageLoad()
    logoImageView.sd_cancelCurrentImageLoad()
    onUnregister()
  }

  private func syncMainImageView() {
    guard let response = nativeAd?.nativeResponse else { return }
    let urlString = response.imageURL.isEmpty ? response.imageURLList.first ?? "" : response.imageURL
    let url = urlString.isEmpty ? nil : URL(string: urlString)
    if mainImageView.sd_imageURL != url {
      mainImageView.sd_setImage(with: url)
    }
  }
}

@MainActor
final class AdtalosToBidNativeFeedViewCreator: NSObject,
  @preconcurrency AWMMediatedNativeAdViewCreator
{
  private weak var feedAd: FeedAd?
  private let onRefreshData: (() -> Void)?
  private let onUnregister: () -> Void

  private weak var rootViewController: UIViewController?
  private weak var container: UIView?
  private var frameObserver: NSKeyValueObservation?

  init(feedAd: FeedAd, onRefreshData: (() -> Void)? = nil, onUnregister: @escaping () -> Void) {
    self.feedAd = feedAd
    self.onRefreshData = onRefreshData
    self.onUnregister = onUnregister
    super.init()
  }

  var mediaView: UIView? { nil }

  var adLogoView: UIView? { nil }

  var dislikeBtn: UIButton? { nil }

  var imageView: UIImageView? { nil }

  var imageViewArray: [UIImageView]? { nil }

  func refreshData() {
    onRefreshData?()
  }

  func setRootViewController(_ viewController: UIViewController?) {
    rootViewController = viewController
  }

  func registerContainer(_ containerView: UIView, withClickableViews clickableViews: [UIView]) {
    onRefreshData?()
    guard let feedView = feedAd?.view else { return }

    self.container = containerView
    self.frameObserver?.invalidate()
    self.frameObserver = nil

    if feedView.superview !== containerView {
      feedView.removeFromSuperview()
      containerView.addSubview(feedView)
    }

    let containerWidth =
      containerView.frame.size.width > 0
      ? containerView.frame.size.width : UIScreen.main.bounds.width
    let currentHeight = feedView.frame.size.height > 0 ? feedView.frame.size.height : 0
    feedView.frame = CGRect(x: 0, y: 0, width: containerWidth, height: currentHeight)

    if currentHeight > 0 {
      var containerFrame = containerView.frame
      containerFrame.size.height = currentHeight
      containerView.frame = containerFrame
    }

    self.frameObserver = feedView.observe(\.frame, options: [.new, .initial]) {
      [weak self] _, change in
      DispatchQueue.main.async { [weak self] in
        guard let self = self, let container = self.container else { return }
        guard let newFrame = change.newValue else { return }
        var containerFrame = container.frame
        let newHeight = newFrame.size.height

        if newHeight > 0 && abs(containerFrame.size.height - newHeight) > 0.1 {
          containerFrame.size.height = newHeight
          container.frame = containerFrame

          if abs(feedView.frame.size.width - containerFrame.size.width) > 0.1 {
            var feedFrame = feedView.frame
            feedFrame.size.width = containerFrame.size.width
            feedFrame.origin.x = 0
            feedView.frame = feedFrame
          }
        }
      }
    }
  }

  func unregisterDataObject() {
    frameObserver?.invalidate()
    frameObserver = nil
    container = nil
    onUnregister()
  }
}

enum AdtalosToBidNativeMediatedAdUtils {
  static func adMode(for response: NativeResponse) -> AWMMediatedNativeAdMode {
    if response.hasVideo {
      return .Video
    }
    if response.imageURLList.count > 1 {
      return .GroupImage
    }
    return .LargeImage
  }

  static func isSelfRender(customInfo: [String: Any]?) -> Bool {
    if let isExpress = customInfo?["isExpress"] as? Bool {
      return !isExpress
    }
    guard let raw = customInfo?["isExpress"] as? String else { return false }
    return raw.lowercased() == "false"
  }
}
