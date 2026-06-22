#!/bin/bash
mkdir -p GuardianMac GuardianIOS

# macOS App
cat << 'SWIFT' > GuardianMac/GuardianMacApp.swift
import SwiftUI

@main
struct GuardianMacApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
SWIFT

cat << 'SWIFT' > GuardianMac/ContentView.swift
import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack {
            Text("Guardian Mac")
                .padding()
        }
    }
}
SWIFT

cat << 'PLIST' > GuardianMac/GuardianMac.entitlements
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.device.camera</key>
    <true/>
    <key>com.apple.security.network.client</key>
    <true/>
    <key>com.apple.security.network.server</key>
    <true/>
</dict>
</plist>
PLIST

# iOS App
cat << 'SWIFT' > GuardianIOS/GuardianIOSApp.swift
import SwiftUI

@main
struct GuardianIOSApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
SWIFT

cat << 'SWIFT' > GuardianIOS/ContentView.swift
import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack {
            Text("Guardian iOS")
                .padding()
        }
    }
}
SWIFT

# XcodeGen Project
cat << 'YAML' > project.yml
name: Guardian
options:
  bundleIdPrefix: com.guardian
targets:
  GuardianMac:
    type: application
    platform: macOS
    deploymentTarget: "14.0"
    sources:
      - path: GuardianMac
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.guardian.mac
        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon
        CODE_SIGN_STYLE: Automatic
        ENABLE_HARDENED_RUNTIME: YES
        CODE_SIGN_ENTITLEMENTS: GuardianMac/GuardianMac.entitlements
        INFOPLIST_KEY_NSCameraUsageDescription: "Guardian requires camera access to detect intruders."
        INFOPLIST_KEY_NSMicrophoneUsageDescription: "Guardian requires microphone access for audio functionality."
        INFOPLIST_KEY_NSLocalNetworkUsageDescription: "Guardian needs local network access to control Philips Hue lights."

  GuardianIOS:
    type: application
    platform: iOS
    deploymentTarget: "17.0"
    sources:
      - path: GuardianIOS
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.guardian.ios
        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon
        CODE_SIGN_STYLE: Automatic
        INFOPLIST_KEY_UIBackgroundModes: "remote-notification"
YAML

chmod +x setup_xcode.sh
./setup_xcode.sh
xcodegen generate
