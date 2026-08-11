//
//  AppDelegate.swift
//  ToolChangeServer
//
//  Created by Sỹ Phạm on 19/07/2023.
//

import UIKit
import Firebase
import AWSMobileClient

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        FirebaseApp.configure()
        AWSMobileClient.default().initialize { userState, error in
            
        }
        AWSDataManager.shared.configureAWS()
        return true
    }

}

