//
//  HomeManager.swift
//  HomeGy
//
//  Created by IMAC on 8/4/19.
//  Copyright © 2019 TTV. All rights reserved.
//

import Foundation
import CommonCrypto
import Firebase
import Network

struct SceneInfo {
    var name = ""
    var icon = "0"
    var listRoomID = "0"
    var pos = 0
}

class DataManager: NSObject {
    
//    var listFloorModel = [FloorHomegyModelOld]()
//    var listAllSceneInfo = [SceneInfo]()
//    var dictAirSDKInfo = Dictionary<String, Bool>()
//    var dictRealCurtains = Dictionary<String, String>()
//    var dictDoubleCurtains = Dictionary<String, String>()
//    var dictShareAccount = Dictionary<String, Any>()
//    var dictSpecialDevice = Dictionary<String, Int>()
//    var listIDSwitchInterStair = [String]()
//    var listIDAtomatIR = [String]()
//    var listIDDoorSensorCurtain = [String]()
//    var listAudioInfos = [String]()
//    var listRTSPInfos = [String]()
//    var typeSetting = -1
//    var currentVersion = 282
//    var randomBgImageIndex = 0
//    var isReloadedLoading = false
//    var isHaveIDAtomatIR = false
//    var isEnableVersionTrial = false
//    var newestVersion = -1
//    var isShowFanReal = true
//    var syncSceneTuyaFirebase = false
//    var isIRControl = false
//    var isVersionTrial = false
//    var isRequiredUpdate = false
//    var demoHomeIDs: String  = ""
//    var userNameWifi: String  = ""
//    var passWifi: String  = ""
//    var isCreateDemoAccount = false
//    var numberRetry = 0
//    var homeID: Int64 = -1
//    var typeHome: TYPE_HOME {
//        if homeID == 48155909 {
//            return TYPE_HOME.DEMO
//        }
//        return demoHomeIDs.contains("\(homeID)") ? TYPE_HOME.DEMO_ACCOUNT : TYPE_HOME.NORMAL
//    }
//    var deviceIDOpen: String = ""
//    var floorID: Int64 = -1
//    var roomID: Int64 = -1
//    var wallID: Int64 = -1
//    var homeRoomID: Int64 = -1
    var awsHomeID: Int64 = -1
    var heightScreen: CGFloat = 2208
    var widthScreen: CGFloat = 1242
    var allRooms = [RoomHomegyModel]()
    var allWalls = [WallHomegyModel]()
    var allShadow = [String]()
    var totalGetDataAWS: [String] = []
//    var currentFloor: FloorHomegyModelOld!
//    var accessToken: String = ""
//    var isRefreshToken = false
//    var isWifiLocal = false
    var currentPages: [Int] = [0,0,0,0]
    var currentSizePages: Array<Array<Int>> = [[1],[1],[1],[1]]

    
    @objc(shared)
    class var shared : DataManager {
        struct Static {
            static let instance : DataManager = DataManager()
        }
        return Static.instance
    }
    
//    @objc(getCurrentTypeSetting)
//    func getCurrentTypeSetting() -> Int {
//        return typeSetting
//    }
//
//    @objc(getIsDemoApp)
//    func getIsDemoApp() -> Bool {
//        return typeHome != .NORMAL
//    }
    
    func hmac256(_ dataEncrypt: String,_ secretkey: String = "y3hhmcmuw4utvgssu5sf84f5ne97dnyd" ) -> String {
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        CCHmac(CCHmacAlgorithm(kCCHmacAlgSHA256), secretkey, secretkey.count, dataEncrypt, dataEncrypt.count, &digest)
        let data = Data(bytes: digest, count: digest.count)
        return data.map { String(format: "%02hhx", $0) }.joined()
    }
}
