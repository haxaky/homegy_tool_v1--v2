# Uncomment the next line to define a global platform for your project

use_frameworks!

post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['EXCLUDED_ARCHS[sdk=iphonesimulator*]'] = 'arm64'
    end
  end
end

target 'ToolChangeServer' do
  use_frameworks!
  pod 'AWSMobileClient'
  pod 'AWSPinpoint'
  pod 'AWSIoT'
  pod 'AWSS3'
  pod 'Firebase/Core'
  pod 'Firebase/Storage'
  pod 'Firebase/Auth'
  pod 'FirebaseUI/Storage'
  pod 'Firebase/Firestore'
  pod 'Firebase/Crashlytics'
end
