//
//  AdtalosToBidCustomConfigAdapter.swift
//  AdtalosAdKitToBidAdapter
//
//  Created by 赵言 on 2026/3/18.
//

import AdtalosAdKit
import Foundation
import WindMillSDK

@objc(AdtalosToBidCustomConfigAdapter)
public final class AdtalosToBidCustomConfigAdapter: NSObject, AWMCustomConfigAdapter {

  // MARK: - Static Properties

  /// 采集相关配置，默认全部开启，外部可通过静态方法修改
  private static var presetIdfa: String = ""
  private static var acquireIDFA: Bool = true
  private static var acquireIDFV: Bool = true
  private static var acquireUserAgent: Bool = true
  private static var acquireGeoInfo: Bool = true
  private static var acquireInstalledApps: Bool = true
  private static var enableLocalLog: Bool = true
  private static var presetJoinKey: JoinKey? = nil
  private static var presetJoinKey2: JoinKey? = nil

  // MARK: - Public Methods

  /// 设置 IDFA，在初始化 SDK 之前调用
  /// - Parameter idfa: IDFA 字符串
  @objc public static func setIdfa(_ idfa: String) {
    presetIdfa = idfa
  }

  /// 设置是否采集 IDFA，默认 true，在初始化 SDK 之前调用
  @objc public static func setAcquireIDFA(_ enabled: Bool) {
    acquireIDFA = enabled
  }

  /// 设置是否采集 IDFV，默认 true，在初始化 SDK 之前调用
  @objc public static func setAcquireIDFV(_ enabled: Bool) {
    acquireIDFV = enabled
  }

  /// 设置是否采集 UserAgent，默认 true，在初始化 SDK 之前调用
  @objc public static func setAcquireUserAgent(_ enabled: Bool) {
    acquireUserAgent = enabled
  }

  /// 设置是否采集地理位置信息，默认 true，在初始化 SDK 之前调用
  @objc public static func setAcquireGeoInfo(_ enabled: Bool) {
    acquireGeoInfo = enabled
  }

  /// 设置是否采集已安装应用信息，默认 true，在初始化 SDK 之前调用
  @objc public static func setAcquireInstalledApps(_ enabled: Bool) {
    acquireInstalledApps = enabled
  }

  /// 设置是否开启本地日志，默认 true，在初始化 SDK 之前调用
  @objc public static func setEnableLocalLog(_ enabled: Bool) {
    enableLocalLog = enabled
  }

  /// 设置 joinKey 参数，在初始化 SDK 之前调用
  /// - Parameter joinKey: JoinKey 对象，如果传入 nil 则使用默认值
  @objc public static func setJoinKey(_ joinKey: JoinKey?) {
    presetJoinKey = joinKey
  }

  /// 获取当前设置的 joinKey 参数
  /// - Returns: 当前设置的 joinKey 对象，如果未设置则返回 nil
  @objc public static func getJoinKey() -> JoinKey? {
    return presetJoinKey
  }

  /// 设置 joinKey2 参数，在初始化 SDK 之前调用
  /// - Parameter joinKey2: JoinKey 对象，如果传入 nil 则使用默认值
  @objc public static func setJoinKey2(_ joinKey2: JoinKey?) {
    presetJoinKey2 = joinKey2
  }

  /// 获取当前设置的 joinKey2 参数
  /// - Returns: 当前设置的 joinKey2 对象，如果未设置则返回 nil
  @objc public static func getJoinKey2() -> JoinKey? {
    return presetJoinKey2
  }

  private weak var bridge: AWMCustomConfigAdapterBridge?

  public required init(bridge: AWMCustomConfigAdapterBridge) {
    self.bridge = bridge
    super.init()
  }

  public func basedOnCustomAdapterVersion() -> AWMCustomAdapterVersion {
    .V2_0
  }

  public func adapterVersion() -> String {
    AdtalosToBidAdapterUtils.adapterSDKVersion
  }

  public func networkSdkVersion() -> String {
    SDK.sdkVersion
  }

  public func initializeAdapter(configuration: AWMSdkInitConfig) {
    let extra = configuration.extra
    let token = (extra[MediationConfigurationKey.token] as? String) ?? ""
    let appToken = (extra[MediationConfigurationKey.appToken] as? String) ?? ""
    let joinKey = Self.presetJoinKey ?? JoinKey()
    let joinKey2 = Self.presetJoinKey2 ?? JoinKey()

    let config = Configuration(
      token: token,
      appToken: appToken,
      idfa: Self.presetIdfa,
      acquireIDFA: Self.acquireIDFA,
      acquireIDFV: Self.acquireIDFV,
      acquireUserAgent: Self.acquireUserAgent,
      acquireGeoInfo: Self.acquireGeoInfo,
      acquireInstalledApps: Self.acquireInstalledApps,
      enableLocalLog: Self.enableLocalLog,
      joinKey: joinKey,
      joinKey2: joinKey2
    )

    // 5.x 可能在后台线程发起初始化，切到主线程期间需要保留适配器和回调对象。
    AdtalosToBidAdapterUtils.loadOnMainThread { [bridge] in
      bridge?.initializeAdapterBefore(self, config: config)
      SDK.setAdnInfo(
        platform: ADNPlatform.toBid,
        version: AdtalosToBidAdapterUtils.adapterSDKVersion
      )
      AdtalosToBidAdapterUtils.reportToBidEvent(.tobidInit, ad: nil)
      SDK.initialize(config)
      bridge?.initializeAdapterSuccess(self)
    }
  }

  public func didRequestAdPrivacyConfigUpdate(_ config: [String: Any]) {
  }
}
