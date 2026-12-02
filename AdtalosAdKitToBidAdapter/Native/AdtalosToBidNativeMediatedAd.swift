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

// MARK: - AWMMediatedNativeAdData（自渲染）

final class AdtalosToBidNativeMaterialData: NSObject, AWMMediatedNativeAdData {

  @objc var title: String = ""
  @objc var desc: String = ""
  @objc var iconUrl: String = ""
  @objc var callToAction: String = ""
  @objc var rating: Double = 0
  @objc var imageUrlList: [Any]?
  @objc var adMode: AWMMediatedNativeAdMode = AWMMediatedNativeAdMode(rawValue: 3)!  // large image
  @objc var adType: AWMNativeAdSlotAdType = AWMNativeAdSlotAdType(rawValue: 1)!  // feed

  private let interactionTypeStorage: AWMNativeAdInteractionType
  @objc var interactionType: AWMNativeAdInteractionType {
    interactionTypeStorage
  }

  @objc var networkId: WindMillAdn = WindMillAdn(rawValue: -1)
  @objc var videoCoverImage: AWMADImage?
  @objc var videoUrl: String = ""
  @objc var imageModelList: [AWMADImage]?

  init(response: NativeResponse) {
    let interaction: AWMNativeAdInteractionType = AWMNativeAdInteractionType(rawValue: 0)
    self.interactionTypeStorage = interaction
    super.init()
    title = response.title
    desc = response.desc
    iconUrl = response.iconURL
    callToAction = response.buttonText
    imageUrlList = response.imageURLList.isEmpty
      ? (response.imageURL.isEmpty ? [] : [response.imageURL]) : response.imageURLList
    videoUrl = response.videoURL
    adMode = AdtalosToBidNativeMediatedAdUtils.adMode(for: response)
    imageModelList = []
  }
}

// MARK: - 信息流模板占位物料

final class AdtalosToBidNativeTemplateStubData: NSObject, AWMMediatedNativeAdData {

  @objc var title: String = ""
  @objc var desc: String = ""
  @objc var iconUrl: String = ""
  @objc var callToAction: String = ""
  @objc var rating: Double = 0
  @objc var imageUrlList: [Any]?
  @objc var adMode: AWMMediatedNativeAdMode = AWMMediatedNativeAdMode(rawValue: 5)!  // native express
  @objc var adType: AWMNativeAdSlotAdType = AWMNativeAdSlotAdType(rawValue: 1)!

  @objc var interactionType: AWMNativeAdInteractionType {
    AWMNativeAdInteractionType(rawValue: 0)  // custorm
  }

  @objc var networkId: WindMillAdn = WindMillAdn(rawValue: -1)
  @objc var videoCoverImage: AWMADImage?
  @objc var videoUrl: String = ""
  @objc var imageModelList: [AWMADImage]?
}

// MARK: - View creators

@MainActor
final class AdtalosToBidNativeSelfRenderViewCreator: NSObject,
  @preconcurrency AWMMediatedNativeAdViewCreator
{
  weak var nativeAd: NativeAd?
  private let onUnregister: () -> Void

  private weak var rootViewController: UIViewController?
  private lazy var placeholderInteractive = UIView(frame: .zero)
  private lazy var emptyMedia = UIView(frame: .zero)
  private lazy var logoImageView: UIImageView = {
    let view = UIImageView(frame: CGRect(x: 0, y: 0, width: 20, height: 20))
    view.contentMode = .scaleAspectFit
    return view
  }()
  private lazy var emptyDislike: UIButton = UIButton(type: .custom)

  private lazy var mainImageView: UIImageView = {
    let v = UIImageView()
    v.contentMode = .scaleAspectFill
    v.clipsToBounds = true
    return v
  }()

  init(nativeAd: NativeAd, onUnregister: @escaping () -> Void) {
    self.nativeAd = nativeAd
    self.onUnregister = onUnregister
    super.init()
  }

  @objc var mediaView: UIView {
    return nativeAd?.nativeResponse?.videoView ?? emptyMedia
  }

  @objc var adLogoView: UIView {
    let urlString = nativeAd?.nativeResponse?.logoURL ?? ""
    let url = urlString.isEmpty ? nil : URL(string: urlString)
    if logoImageView.sd_imageURL != url {
      logoImageView.sd_setImage(with: url)
    }
    return logoImageView
  }

  @objc var dislikeBtn: UIButton {
    return emptyDislike
  }

  @objc var imageView: UIImageView {
    syncMainImageView()
    return mainImageView
  }

  @objc var imageViewArray: [UIImageView] {
    return []
  }

  @objc var interactiveView: UIView {
    return placeholderInteractive
  }

  func refreshData() {
    syncMainImageView()
  }

  func setRootViewController(_ viewController: UIViewController) {
    rootViewController = viewController
    return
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
  private lazy var placeholderInteractive = UIView(frame: .zero)
  private lazy var emptyMedia = UIView(frame: .zero)
  private lazy var emptyLogo = UIView(frame: .zero)
  private lazy var emptyDislike: UIButton = UIButton(type: .custom)
  private lazy var emptyImage = UIImageView()

  init(feedAd: FeedAd, onRefreshData: (() -> Void)? = nil, onUnregister: @escaping () -> Void) {
    self.feedAd = feedAd
    self.onRefreshData = onRefreshData
    self.onUnregister = onUnregister
    super.init()
  }

  @objc var mediaView: UIView {
    return emptyMedia
  }

  @objc var adLogoView: UIView {
    return emptyLogo
  }

  @objc var dislikeBtn: UIButton {
    return emptyDislike
  }

  @objc var imageView: UIImageView {
    return emptyImage
  }

  @objc var imageViewArray: [UIImageView] {
    return []
  }

  @objc var interactiveView: UIView {
    return placeholderInteractive
  }

  func refreshData() {
  }

  func setRootViewController(_ viewController: UIViewController) {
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
      return AWMMediatedNativeAdMode(rawValue: 14)!
    }
    if response.imageURLList.count > 1 {
      return AWMMediatedNativeAdMode(rawValue: 4)!
    }
    return AWMMediatedNativeAdMode(rawValue: 3)!
  }

  static func isSelfRender(customInfo: [String: Any]?) -> Bool {
    guard let raw = customInfo?["isExpress"] as? String else { return false }
    return raw.lowercased() == "false"
  }
}
