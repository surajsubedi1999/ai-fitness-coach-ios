//
//  SceneDelegate.swift
//  AIFitness
//
//  Created by Suraj Subedi
//  AI Fitness App - Phase 3
//

import UIKit
import SwiftUI
import UserNotifications
import RevenueCat

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }

        window = UIWindow(windowScene: windowScene)

        // Configure RevenueCat
        setupRevenueCat()

        // Configure HealthKit
        setupHealthKit()

        // Configure Core ML for form feedback
        setupCoreML()

        // Show main view
        let contentView = ContentView()

        window?.rootViewController = UIViewController()
        window?.rootViewController?.view = contentView.makeUIView()
        window?.rootViewController?.view.accessibilityViewIdentifier = "MainView"
        window?.makeKeyAndVisible()
    }

    func setupRevenueCat() {
        // RevenueCat observer setup
        RevenueCat.purchasesManager?.startObserver { observer in
            observer.onEntitlementChanged { [weak self] customerInfo, customerScopeIdentifier in
                if let self = self {
                    self.handleEntitlementChange(customerInfo: customerInfo)
                }
            }

            observer.onProductPurchased { [weak self] productPurchased, error in
                if let self = self, let error = error {
                    print("Product purchase error: \(error)")
                }
            }
        }
    }

    func setupHealthKit() {
        let healthStore = HKHealthStore()
        let typesToShare: Set<HKSampleType> = [
            .stepCount,
            .caloriesBurned,
            .bloodType,
            .bloodPressureSystolic,
            .bloodPressureDiastolic,
            .heartRate,
            .vo2Max,
            .distanceActive,
            .workoutSummary
        ]

        healthStore.requestAuthorization(toShare: typesToShare, read: typesToShare) { success, error in
            if success {
                print("HealthKit authorization successful")
            } else if let error = error {
                print("HealthKit authorization failed: \(error)")
            }
        }
    }

    func setupCoreML() {
        // Core ML model for pose detection
        // Load form feedback model
        // setupFormFeedbackModel()
    }

    func handleEntitlementChange(customerInfo: CustomerInfo) {
        print("Entitlement changed")
        // Update UI based on subscription status
        if let activeSubscriptions = customerInfo.entitlements {
            for entitlement in activeSubscriptions {
                print("Active subscription: \(entitlement)")
            }
        }
    }

    func sceneDidEnterForeground(_ scene: UIScene) {
        // App moved to foreground
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // App became active
    }

    func sceneWillResignActive(_ scene: UIScene) {
        // App about to go inactive
    }
}
