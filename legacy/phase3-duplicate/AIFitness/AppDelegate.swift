//
//  AppDelegate.swift
//  AIFitness
//
//  Created by Suraj Subedi
//  AI Fitness App - Phase 3
//

import UIKit
import SwiftUI
import UserNotifications
import RevenueCat
import Sentry

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Configure analytics
        setupAnalytics()

        // Configure RevenueCat
        setupRevenueCat()

        // Configure User Notifications
        requestNotificationPermission()

        // Initialize Sentry
        initializeSentry()

        return true
    }

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            print("Notification permission granted: \(granted)")
        }
    }

    func setupAnalytics() {
        // Initialize Mixpanel/Amplitude here
        // Mixpanel.sharedInstance()?.token = "YOUR_TOKEN"
    }

    func setupRevenueCat() {
        // RevenueCat setup
        RevenueCat.purchasesManager?.startObserver { observer in
            observer.onEntitlementChanged { [weak self] customerInfo, customerScopeIdentifier in
                if let self = self {
                    self.handleEntitlementChange(customerInfo: customerInfo)
                }
            }
        }
    }

    func handleEntitlementChange(customerInfo: CustomerInfo) {
        print("Customer entitlement changed: \(customerInfo.entitlements)")
    }

    func initializeSentry() {
        // Initialize Sentry for iOS
        // SentrySDK.start { options in
        //     options.dsn = "YOUR_SENTRY_DSN"
        //     options.environment = "production"
        //     options.releaseName = "1.0.0"
        //     options.debug = false
        //     options.captureLogs = true
        // }
    }

    // MARK: - UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // Handle discarded scene sessions
    }
}
