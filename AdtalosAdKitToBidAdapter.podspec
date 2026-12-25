#
#  Be sure to run `pod spec lint AdtalosAdKitToBidAdapter.podspec' to ensure this is a
#  valid spec and to remove all comments including this before submitting the spec.
#
#  To learn more about Podspec attributes see https://guides.cocoapods.org/syntax/podspec.html
#  To see working Podspecs in the CocoaPods repo see https://github.com/CocoaPods/Specs/
#

Pod::Spec.new do |spec|

  spec.name         = "AdtalosAdKitToBidAdapter"
  spec.version      = "1.0.6"
  spec.summary      = "AdtalosAdKit 广告 SDK 的ToBid Adapter"

  spec.description  = <<-DESC
                   新义互联广告SDK的 ToBid Adapter，提供广告展示和交互功能。
                   DESC

  spec.homepage     = "https://github.com/adtalos/AdtalosAdKitToBidAdapter"

  spec.license      = { :type => "Apache", :file => "LICENSE" }

  spec.author             = { "xinyihulian" => "developer_apple@adtalos.com" }
  
  spec.ios.deployment_target = "12.0"

  spec.static_framework = true

  spec.source = {
    :git => "https://github.com/adtalos/AdtalosAdKitToBidAdapter.git",
    :tag => spec.version.to_s
  }

  spec.dependency 'AdtalosAdKit', '~> 1.1.10'
  spec.dependency 'SDWebImage'

  adapter_sources = 'AdtalosAdKitToBidAdapter/**/*.swift'
  spec.default_subspecs = 'Release'

  spec.subspec 'Release' do |release|
    release.source_files = adapter_sources
    release.dependency 'ToBid-iOS', '~> 5.11.0'
  end

  spec.subspec 'RC' do |rc|
    rc.source_files = adapter_sources
    rc.dependency 'ToBid-iOS-RC', '~> 5.11.0'
  end

  spec.pod_target_xcconfig = {
    'IPHONEOS_DEPLOYMENT_TARGET' => '12.0'
  }

  spec.swift_versions = ["5.7"]

end
