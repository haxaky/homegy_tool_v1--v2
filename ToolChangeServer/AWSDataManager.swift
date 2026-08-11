//
//  AWSDataManager.swift
//  BLEHomegy
//
//  Created by PhamSy on 30/05/2022.
//

import Foundation
import AWSIoT
import AWSMobileClient
class AWSDataManager: NSObject {
    
    @objc var iotDataManager: AWSIoTDataManager!
    @objc var iotManager: AWSIoTManager!
    @objc var iot: AWSIoT!
    var connectAWS: AWSIoTMQTTStatus = .unknown
    var clientID = ""
    var completedAWS : ((String?) -> ())?
    
    class var shared : AWSDataManager {
        struct Static {
            static let instance : AWSDataManager = AWSDataManager()
        }
        return Static.instance
    }
    
    func configureAWS() {
        print("Configure AWS")
        let credentials = AWSCognitoCredentialsProvider(regionType:.APSoutheast1, identityPoolId: IDENTITY_POOL_ID)
        let configuration = AWSServiceConfiguration(region:.APSoutheast1, credentialsProvider: credentials)
        AWSServiceManager.default().defaultServiceConfiguration = configuration
        AWSIoT.register(with: configuration!, forKey: "kAWSIoT")
        let iotEndPoint = AWSEndpoint(urlString: IOT_ENDPOINT)
        let iotDataConfiguration = AWSServiceConfiguration(region: AWS_REGION,
                                                           endpoint: iotEndPoint,
                                                           credentialsProvider: credentials)
        AWSIoTDataManager.register(with: iotDataConfiguration!, forKey: "kDataManager")
        AWSIoTData.register(with: iotDataConfiguration!, forKey: "kData")
        iotDataManager = AWSIoTDataManager(forKey: "kDataManager")
        iotManager = AWSIoTManager.default()
        iot = AWSIoT(forKey: "kAWSIoT")
    }
    
    func handleConnectViaCert() {
        let defaults = UserDefaults.standard
        let certificateId = defaults.string( forKey: "certificateId")
        let uuid = getClientID()
        if (certificateId == nil) {
            let certificateIdInBundle = searchForExistingCertificateIdInBundle()
            
            if (certificateIdInBundle == nil) {
                createCertificateIdAndStoreinNSUserDefaults(onSuccess: {generatedCertificateId in
                    self.iotDataManager.connect( withClientId: uuid, cleanSession:true, certificateId:generatedCertificateId) { status in
                        self.mqttEventCallback(status)
                    }
                }, onFailure: {error in
                    print("Received error: \(error)")
                })
            }
        } else {
            // Connect to the AWS IoT data plane service w/ certificate
            iotDataManager.connect( withClientId: uuid, cleanSession:true, certificateId:certificateId!) { status in
                self.mqttEventCallback(status)
            }
        }
    }
    
    func searchForExistingCertificateIdInBundle() -> String? {
        let defaults = UserDefaults.standard
        // No certificate ID has been stored in the user defaults; check to see if any .p12 files
        // exist in the bundle.
        let myBundle = Bundle.main
        let myImages = myBundle.paths(forResourcesOfType: "p12" as String, inDirectory:nil)
        let uuid = getClientID()
        guard let certId = myImages.first else {
            let certificateId = defaults.string(forKey: "certificateId")
            return certificateId
        }
        
        // A PKCS12 file may exist in the bundle.  Attempt to load the first one
        // into the keychain (the others are ignored), and set the certificate ID in the
        // user defaults as the filename.  If the PKCS12 file requires a passphrase,
        // you'll need to provide that here; this code is written to expect that the
        // PKCS12 file will not have a passphrase.
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: certId)) else {
            print("[ERROR] Found PKCS12 File in bundle, but unable to use it")
            let certificateId = defaults.string( forKey: "certificateId")
            return certificateId
        }
        
        if AWSIoTManager.importIdentity( fromPKCS12Data: data, passPhrase:"Homegy", certificateId:certId) {
            // Set the certificate ID and ARN values to indicate that we have imported
            // our identity from the PKCS12 file in the bundle.
            defaults.set(certId, forKey:"certificateId")
            defaults.set("from-bundle", forKey:"certificateArn")
            DispatchQueue.main.dispatchMainIfNeeded {
                self.iotDataManager.connect( withClientId: uuid,
                                             cleanSession:true,
                                             certificateId:certId) { status in
                    self.mqttEventCallback(status)
                }
            }
        }
        
        let certificateId = defaults.string( forKey: "certificateId")
        return certificateId
    }
    
    func createCertificateIdAndStoreinNSUserDefaults(onSuccess:  @escaping (String)->Void,
                                                     onFailure: @escaping (Error) -> Void) {
        let defaults = UserDefaults.standard
        // Now create and store the certificate ID in NSUserDefaults
        let csrDictionary = [ "commonName": "RD",
                              "countryName": "VN",
                              "organizationName": "Homegy",
                              "organizationalUnitName": "JSC"]
        
        self.iotManager.createKeysAndCertificate(fromCsr: csrDictionary) { (response) -> Void in
            guard let response = response else {
                onFailure(NSError(domain: "No response on iotManager.createKeysAndCertificate", code: -2, userInfo: nil))
                return
            }
            defaults.set(response.certificateId, forKey:"certificateId")
            defaults.set(response.certificateArn, forKey:"certificateArn")
            let certificateId = response.certificateId
            print("response: [\(String(describing: response))]")
            
            let attachPrincipalPolicyRequest = AWSIoTAttachPrincipalPolicyRequest()
            attachPrincipalPolicyRequest?.policyName = POLICY_NAME
            attachPrincipalPolicyRequest?.principal = response.certificateArn
            
            // Attach the policy to the certificate
            self.iot.attachPrincipalPolicy(attachPrincipalPolicyRequest!).continueWith (block: { (task) -> AnyObject? in
                if let error = task.error {
                    print("Failed: [\(error)]")
                    onFailure(error)
                } else  {
                    print("result: [\(String(describing: task.result))]")
                    DispatchQueue.main.asyncAfter(deadline: .now()+2, execute: {
                        if let certificateId = certificateId {
                            onSuccess(certificateId)
                        } else {
                            onFailure(NSError(domain: "Unable to generate certificate id", code: -1, userInfo: nil))
                        }
                    })
                }
                return nil
            })
        }
    }
    
    func mqttEventCallback(_ status: AWSIoTMQTTStatus) {
        self.connectAWS = status
        switch status {
        case .connecting: print("Connecting to AWS IoT")
        case .connected:
            print("Connected to AWS IoT")
        case .connectionError:
            print("AWS IoT connection error")
           
        case .connectionRefused:
            print("AWS IoT connection refused")
        case .protocolError:
            print("AWS IoT protocol error")
        case .disconnected:
            //showToastError(nil,"Kết nối tới máy chủ bị ngắt, vui lòng kiểm tra lại mạng!")
            print("AWS IoT disconnected")
        case .unknown:
            //showToastError(nil,"Kết nối tới máy chủ bị ngắt, vui lòng kiểm tra lại mạng!")
            print("AWS IoT unknown state")
        default: print("Error - unknown MQTT state")
        }
        if status != .connecting {
            AWSDataManager.shared.completedAWS?(status == .connected ? nil : "Đã có lỗi xảy ra, vui lòng thử lại sau: \(status.rawValue)")
            if AWSDataManager.shared.completedAWS != nil {
                AWSDataManager.shared.completedAWS = nil
            }
        }
    }
    
    
    func getClientID () -> String {
        //        let uuid = FCUUID.uuidForDevice() ?? "\(Date.currentTimeStamp)"
        if self.clientID.count == 0 {
            self.clientID = "\(Date.currentTimeStamp)"
        }
        print("Client ID: \(self.clientID)")
        return self.clientID
        //265286e4be6040edaca9793f0ee609f7
        //265286e4be6040edaca9793f0ee609f7
        //        print("ClientID : \(uuid)")
        //        return "\(uuid)"
    }
    
    func connectToAWSIoT() {
        if self.connectAWS == .connected {
            completedAWS?(nil)
            if AWSDataManager.shared.completedAWS != nil {
                AWSDataManager.shared.completedAWS = nil
            }
            return
        }
        handleConnectViaCert()
        //        let dataManager = AWSIoTDataManager(forKey: "kDataManager")
        //        let uuid = FCUUID.uuidForDevice() ?? "\(Date.currentTimeStamp)"
        //        let clientID = "ios_\(uuid)"
        //        print("Attempting to connect to IoT device gateway with ID = \(clientID)")
        //
        ////                        dataManager.connect(withClientId: clientID, cleanSession: true, certificateId: "851d1dbbea389de17bee029c30e2c3e32d71acf75427c449d05579b7b69320a9", statusCallback: mqttEventCallback)
        //        dataManager.connectUsingWebSocket(withClientId: clientID,
        //                                          cleanSession: true) { status in
        //            self.mqttEventCallback(status, completed)
        //        }
    }
    
    func createHome(_ homeID: Int64 = 0, _ completed: @escaping((String?) -> ())) {
        let iotAWS = AWSIoT(forKey: "kAWSIoT")
        let thingName = "\(homeID)"
        if let thing = AWSIoTCreateThingRequest() {
            thing.thingName = thingName
            iotAWS.createThing(thing) { (response, error) in
                if error == nil {
                    let ioTAttachThingPrincipalRequest = AWSIoTAttachThingPrincipalRequest()
                    ioTAttachThingPrincipalRequest?.thingName = thingName
                    ioTAttachThingPrincipalRequest?.principal = ARN_CERTIFICATE
                    iotAWS.attachThingPrincipal(ioTAttachThingPrincipalRequest!) { (responsePrincipal, error) in
                        if error == nil {
                            print("Create Home successed")
                        } else {
                            print("Create Home Failed \(homeID)")
                        }
                        completed(error?.localizedDescription)
                    }
                } else {
                    completed(error?.localizedDescription)
                }
            }
        } else {
            print("Create Home Failed \(homeID)")
            completed("Đã có lỗi xảy ra, vui lòng thử lại sau: Thing")
        }
    }
    
    func convertState (_ deviceID: String, _ value: Int) -> Int {
        switch (value) {
        case -2:
            return 0
        case -1:
            return 3
        case 0:
            return 1
        default:
            return 2
        }
    }
    
    func getTopic(_ homeID: Int64, _ typeTopic: TYPE_PAGE_SIZE,_ pageIndex: Int) -> String {
        if typeTopic == .ROOMWALL {
            return "$aws/things/\(homeID)/shadow/name/r_\(pageIndex)/update"
        } else if typeTopic == .DEVICE {
            return "$aws/things/\(homeID)/shadow/name/d_\(pageIndex)/update"
        } else if typeTopic == .SCENE {
            return "$aws/things/\(homeID)/shadow/name/s_\(pageIndex)/update"
        } else if typeTopic == .GROUP {
            return "$aws/things/\(homeID)/shadow/name/g_\(pageIndex)/update"
        }
        return "$aws/things/\(homeID)/shadow/name/\(kAccountInfo)/update"
    }
    
    func getInfoTopic(_ topic: String) -> (TYPE_PAGE_SIZE, Int) {
        if topic.contains("\(DataManager.shared.awsHomeID)/") {
            for i in 1..<100 {
                if topic.contains("_\(i)/") {
                    if topic.contains("r_\(i)/") {
                        return (TYPE_PAGE_SIZE.ROOMWALL, i)
                    }
                    if topic.contains("d_\(i)/") {
                        return (TYPE_PAGE_SIZE.DEVICE, i)
                    }
                    if topic.contains("s_\(i)/") {
                        return (TYPE_PAGE_SIZE.SCENE, i)
                    }
                    if topic.contains("g_\(i)/") {
                        return (TYPE_PAGE_SIZE.GROUP, i)
                    }
                    return (TYPE_PAGE_SIZE.HOME, i)
                }
            }
        }
        return (TYPE_PAGE_SIZE.HOME, 0)
    }
    
    func handleMessage (_ topic: String,_ payloadDictionary: Dictionary<String, Any>) {
        if let state = payloadDictionary[kstate] as? Dictionary<String, Any>, let reported = state["reported"] as? Dictionary<String, Any> {
            print("Size dict \(topic): \(getSizeDict(reported))")
            let infoTopic = AWSDataManager.shared.getInfoTopic(topic)
            let typeTopic = infoTopic.0
            let pageIndex = infoTopic.1
            if typeTopic == .HOME {
                for i in 0..<(TYPE_PAGE_SIZE.GROUP.rawValue + 1) {
                    if let pageInfo = reported["\(kPageIndex)\(i)"] as? Int, pageInfo > 0 {
                        DataManager.shared.currentPages[i] = max(1, pageInfo)
                        if pageInfo > 1 {
                            DataManager.shared.currentSizePages[i].append(contentsOf: Array(repeating: 0, count: pageInfo - 1))
                        }
                    }
                }
                let arrayTopic = ["d_","r_","s_","g_"]
                for i in 1..<2 {
                    for j in 0..<DataManager.shared.currentPages[i] {
                        DataManager.shared.allShadow.insert("\(DataManager.shared.awsHomeID)/shadow/name/\(arrayTopic[i])\(j+1)", at: 0)
                    }
                }
                DataManager.shared.totalGetDataAWS.removeAll(keepingCapacity: false)
                DataManager.shared.allRooms.removeAll(keepingCapacity: false)
                DataManager.shared.allWalls.removeAll(keepingCapacity: false)
                AWSDataManager.shared.getDataInfo ()
            }
            else if typeTopic == .ROOMWALL {
                let allKeys = reported.keys
                for key in allKeys {
                    if key.contains("w_"), let dict = reported[key] as? Dictionary<String, Any> {
                        AWSDataManager.shared.parseWalls(wallID: key, dict: dict, API_TYPE_GW.ADD_WALL, pageIndex: pageIndex)
                    } else if key.contains("r_"),let roomInfo = reported[key] as? String {
                        AWSDataManager.shared.parseRooms(roomID:key, roomInfo: roomInfo, API_TYPE_GW.ADD_ROOM, pageIndex: pageIndex)
                    }
                }
                for i in 0..<DataManager.shared.totalGetDataAWS.count {
                    if topic.contains(DataManager.shared.totalGetDataAWS[i]) {
                        DataManager.shared.totalGetDataAWS.remove(at: i)
                        break
                    }
                }
                AWSDataManager.shared.checkFinishLoad()
            }
        }
    }
    
    func messageGetCurrentStateReceived(mqttClient: Any, topic: String, payload: Data) {
        let payloadDictionary = jsonDataToDict(jsonData: payload)
        print("messageGetCurrentStateReceived received \(topic): \(payloadDictionary)")
        if DataManager.shared.totalGetDataAWS.count > 0 {
            if topic.contains("/r_") {
                for topicTemp in DataManager.shared.totalGetDataAWS {
                    if topic.contains(topicTemp) {
                        AWSIoTDataManager(forKey: "kDataManager").publishString("", onTopic: topic.replacingOccurrences(of: "/get/accepted", with: "/delete"), qoS: .messageDeliveryAttemptedAtLeastOnce) {
                            print("messageGetCurrentStateReceived delete \(topic.replacingOccurrences(of: "/get/accepted", with: "/delete"))")
                            AWSDataManager.shared.handleMessage(topic, payloadDictionary)
                        }
                        return
                    }
                }
                return
            }
            AWSDataManager.shared.handleMessage(topic, payloadDictionary)
        }
    }
    
    @objc func checkFinishLoad () {
        print("get data: checkFinishLoad  \(DataManager.shared.totalGetDataAWS)")
        if DataManager.shared.totalGetDataAWS.count == 0 {
            let dataManager = AWSIoTDataManager(forKey: "kDataManager")
            dataManager.unsubscribeTopic("$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/+/get/accepted")
            var countPage = 0
            if DataManager.shared.allWalls.count > 0 {
                var newdictWallInfo: Dictionary<String, Any> = [:]
                if DataManager.shared.allRooms.count > 0 {
                    for room in DataManager.shared.allRooms {
                        newdictWallInfo["r_\(room.roomID)"] = "\(room.typeRoom.rawValue)|\(room.name)|\(room.roomID)"
                    }
                }
                for wall in DataManager.shared.allWalls {
                    var dictWallInfo: Dictionary<String, Any> = [:]
                    if wall.listDeviceInfos.count > 0 {
                        for device in wall.listDeviceInfos {
                            var dictInfo = Dictionary<String, Any>()
                            dictInfo[kDevice] = "\(device.deviceID)|\(device.deviceType.rawValue)|\(device.deviceGroup.rawValue)|\(device.subDeviceId)"
                            if device.typeImage != -1 {
                                dictInfo[ktypeImage] = device.typeImage
                                let posCorner = convertPosToString(device.positionCorner)
                                if posCorner.count != 0 {
                                    dictInfo[kposCorner] = posCorner
                                }
                            } else {
                                dictInfo[kpos] = convertPosToString([device.position])
                            }
                            let posMask = convertPosToString(device.positionMask)
                            if posMask.count != 0 {
                                dictInfo[kposMask] = posMask
                            }
                            if device.lastPercent != 50 {
                                dictInfo[klastPercent] = device.lastPercent
                            }
                            if device.typeAnimation != 0 {
                                dictInfo[ktypeAnimation] = device.typeAnimation
                            }
                            if device.timeAnimation != 10 {
                                dictInfo[ktimeAnimation] = device.timeAnimation
                            }
                            dictWallInfo["d_\(device.deviceModelID)"] = dictInfo
                        }
                    }
                    if wall.listRoomInfos.count > 0 {
                        for room in wall.listRoomInfos {
                            dictWallInfo["r_\(room.roomID)"] = "\(room.typeRoom.rawValue)|\(convertPosToString([room.position]))"
                        }
                    }
                    if dictWallInfo.count > 0 {
                        if getSizeDict(newdictWallInfo) + getSizeDict(dictWallInfo) > 30000 {
                            countPage += 1
                            AWSDataManager.shared.publishMessage(newdictWallInfo, DataManager.shared.awsHomeID, topic: AWSDataManager.shared.getTopic(DataManager.shared.awsHomeID, .ROOMWALL, countPage))
                            newdictWallInfo.removeAll(keepingCapacity: false)
                            newdictWallInfo = ["w_\(wall.wallID)" : dictWallInfo]
                        } else {
                            newdictWallInfo["w_\(wall.wallID)"] = dictWallInfo
                        }
                    }
                }
                if newdictWallInfo.count > 0 {
                    countPage += 1
                    AWSDataManager.shared.publishMessage(newdictWallInfo, DataManager.shared.awsHomeID, topic: AWSDataManager.shared.getTopic(DataManager.shared.awsHomeID, .ROOMWALL, countPage))
                }
            }
            AWSDataManager.shared.publishMessage(["\(kPageIndex)\(TYPE_PAGE_SIZE.ROOMWALL.rawValue)": countPage], DataManager.shared.awsHomeID)
            NotificationCenter.default.post(name: NSNotification.Name("FinishResetRoom"), object: nil)
        }
    }
    
    @objc func getDataInfo () {
        if iotDataManager.getConnectionStatus() == .connected, DataManager.shared.allShadow.count > 0, let firstShadow = DataManager.shared.allShadow.first {
            let dataManager = AWSIoTDataManager(forKey: "kDataManager")
            dataManager.publishString("", onTopic: "$aws/things/\(firstShadow)/get", qoS: .messageDeliveryAttemptedAtLeastOnce)
            DataManager.shared.totalGetDataAWS.append(firstShadow)
            DispatchQueue.main.dispatchMainIfNeeded {
                DataManager.shared.allShadow.remove(at: 0)
                print("get data: \(firstShadow) - \(DataManager.shared.allShadow)")
                if DataManager.shared.allShadow.count > 0 {
                    AWSDataManager.shared.perform(#selector(AWSDataManager.shared.getDataInfo), with: nil, afterDelay: 0.1)
                }
            }
            
        }
    }
    
    func registerSubscriptions() {
        let dataManager = AWSIoTDataManager(forKey: "kDataManager")
        DataManager.shared.currentPages = [0,0,0,0]
        DataManager.shared.currentSizePages = [[1],[1],[1],[1]]
        dataManager.subscribe(toTopic: "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/+/get/accepted",
                              qoS: .messageDeliveryAttemptedAtLeastOnce,  // Set according to use case
                              extendedCallback: messageGetCurrentStateReceived) {
            DispatchQueue.main.dispatchMainIfNeeded {
                DataManager.shared.allShadow.insert("\(DataManager.shared.awsHomeID)/shadow/name/\(kAccountInfo)", at: 0)
                AWSDataManager.shared.getDataInfo()
            }
            
        }
    }
    
    func parseRooms(roomID: String, roomInfo: String, _ apiType: API_TYPE_GW, isRoomsInWall: Bool = false, pageIndex: Int) -> RoomHomegyModel? {
        if !isRoomsInWall, let currentRoom = getRoom(getModelId(roomID)) {
            let roomInfoDetail = roomInfo.components(separatedBy: "|")
            if isRoomsInWall, roomInfoDetail.count == 3 {
                currentRoom.typeRoom = NEW_TYPE_ROOM(rawValue: Int(roomInfoDetail[0]) ?? 0) ?? .NORMAL
                currentRoom.position = convertStringToPos("\(roomInfoDetail[1])|\(roomInfoDetail[2])")?.first ?? .zero
            } else if roomInfoDetail.count >= 2 {
                currentRoom.typeRoom = NEW_TYPE_ROOM(rawValue: Int(roomInfoDetail[0]) ?? 0) ?? .NORMAL
                currentRoom.name = roomInfoDetail[1]
                if roomInfoDetail.count >= 3 {
                    for i in 2..<roomInfoDetail.count {
                        if !currentRoom.listWallInfos.contains(roomInfoDetail[i]) {
                            currentRoom.listWallInfos.append(roomInfoDetail[i])
                        }
                    }
                }
                DataManager.shared.allRooms.removeAll { roomRemoved in
                    return roomRemoved.roomID == currentRoom.roomID
                }
                DataManager.shared.allRooms.append(currentRoom)
            }
            return nil
        }
        let room = RoomHomegyModel()
        room.roomID = getModelId(roomID)
        room.pageIndex = pageIndex
        let roomInfoDetail = roomInfo.components(separatedBy: "|")
        if isRoomsInWall, roomInfoDetail.count == 3 {
            room.typeRoom = NEW_TYPE_ROOM(rawValue: Int(roomInfoDetail[0]) ?? 0) ?? .NORMAL
            room.position = convertStringToPos("\(roomInfoDetail[1])|\(roomInfoDetail[2])")?.first ?? .zero
        } else if roomInfoDetail.count >= 2 {
            room.typeRoom = NEW_TYPE_ROOM(rawValue: Int(roomInfoDetail[0]) ?? 0) ?? .NORMAL
            room.name = roomInfoDetail[1]
            if roomInfoDetail.count >= 3 {
                for i in 2..<roomInfoDetail.count {
                    if !room.listWallInfos.contains(roomInfoDetail[i]) {
                        room.listWallInfos.append(roomInfoDetail[i])
                    }
                }
            }
            DataManager.shared.allRooms.removeAll { roomRemoved in
                return roomRemoved.roomID == room.roomID
            }
            DataManager.shared.allRooms.append(room)
        }
        return room
    }
    
    func parseWalls(wallID: String, dict: Dictionary<String, Any>, _ apiType: API_TYPE_GW, pageIndex: Int) {
        if let currentWall = getWall(getModelId(wallID)) {
            currentWall.pageIndex = pageIndex
            currentWall.pos = dict[kpos] as? Int ?? 0
            let allKeys = dict.keys
            for key in allKeys {
                if let roomInfo = dict[key] as? String, key.contains("r_") {
                    if let room = parseRooms(roomID:key, roomInfo: roomInfo, API_TYPE_GW.ADD_ROOM, isRoomsInWall: true, pageIndex: pageIndex) {
                        if !currentWall.listRoomInfos.contains(where: { wallCheck in
                            return wallCheck.roomID == room.roomID
                        }) {
                            currentWall.listRoomInfos.append(room)
                        }
                    }
                } else if key.contains("d_"), let dictInfo = dict[key] as? Dictionary<String, Any> {
                    if let device = parseDeviceWall(dictInfo: dictInfo) {
                        device.deviceModelID = getModelId(key)
                        var count = 0
                        if currentWall.listDeviceInfos.count > 0 {
                            for deviceCheck in currentWall.listDeviceInfos {
                                if deviceCheck.deviceModelID == device.deviceModelID {
                                    count = 4
                                    break
                                }
                                if device.isEqualDevice(deviceCheck) {
                                    if device.isLightDevice() && device.typeImage != -1 {
                                        count += 1
                                        if count >= 4 {
                                            break
                                        }
                                    } else {
                                        count = 4
                                        break
                                    }
                                }
                            }
                        }
                        if count < 3 {
                            currentWall.listDeviceInfos.append(device)
                        }
                    }
                }
            }
            DataManager.shared.allWalls.removeAll { wallRemoved in
                return wallRemoved.wallID == currentWall.wallID
            }
            DataManager.shared.allWalls.append(currentWall)
            return
        }
        let wall = WallHomegyModel()
        wall.wallID = getModelId(wallID)
        wall.pageIndex = pageIndex
        wall.pos = dict[kpos] as? Int ?? 0
        let allKeys = dict.keys
        for key in allKeys {
            if let roomInfo = dict[key] as? String, key.contains("r_") {
                if let room = parseRooms(roomID:key, roomInfo: roomInfo, API_TYPE_GW.ADD_ROOM, isRoomsInWall: true, pageIndex: pageIndex) {
                    if !wall.listRoomInfos.contains(where: { wallCheck in
                        return wallCheck.roomID == room.roomID
                    }) {
                        wall.listRoomInfos.append(room)
                    }
                }
            } else if key.contains("d_"), let dictInfo = dict[key] as? Dictionary<String, Any> {
                if let device = parseDeviceWall(dictInfo: dictInfo) {
                    device.deviceModelID = getModelId(key)
                    var count = 0
                    if wall.listDeviceInfos.count > 0 {
                        for deviceCheck in wall.listDeviceInfos {
                            if deviceCheck.deviceModelID == device.deviceModelID {
                                count = 4
                                break
                            }
                            if device.isEqualDevice(deviceCheck) {
                                if device.isLightDevice() && device.typeImage != -1 {
                                    count += 1
                                    if count >= 4 {
                                        break
                                    }
                                } else {
                                    count = 4
                                    break
                                }
                            }
                        }
                    }
                    if count < 3 {
                        wall.listDeviceInfos.append(device)
                    }
                }
            }
        }
        DataManager.shared.allWalls.removeAll { wallRemoved in
            return wallRemoved.wallID == wall.wallID
        }
        DataManager.shared.allWalls.append(wall)
    }
    
    func getModelId(_ key: String) -> String {
        return key.components(separatedBy: "_").last ?? key
    }
    
    func parseDeviceWall(dictInfo: Dictionary<String, Any>?) -> DeviceHomegyModel? {
        if let dictInfo = dictInfo, let deviceInfo = dictInfo[kDevice] as? String {
            let deviceHomegy = DeviceHomegyModel()
            let deviceDetails = deviceInfo.components(separatedBy: "|")
            if deviceDetails.count == 4 {
                deviceHomegy.deviceID = deviceDetails[0]
                deviceHomegy.deviceType = DEVICE_HOMEGY(rawValue: Int(deviceDetails[1]) ?? -1) ?? .UNKNOW
                deviceHomegy.deviceGroup = DEVICE_GROUP(rawValue: Int(deviceDetails[2]) ?? 0) ?? DEVICE_GROUP.NONE_SMART
                deviceHomegy.subDeviceId = deviceDetails[3]
            }
            deviceHomegy.position = convertStringToPos(dictInfo[kpos] as? String)?.first ?? .zero
            deviceHomegy.positionCorner = convertStringToPos(dictInfo[kposCorner] as? String) ?? Array(repeating: CGPoint.zero, count: 4)
            deviceHomegy.positionMask = convertStringToPos(dictInfo[kposMask] as? String) ?? [CGPoint]()
            deviceHomegy.demoTurnOn = dictInfo[kdemoTurnOn] as? Bool ?? false
            deviceHomegy.typeImage = dictInfo[ktypeImage] as? Int ?? -1
            deviceHomegy.lastPercent = dictInfo[klastPercent] as? Int ?? 50
            deviceHomegy.typeAnimation = dictInfo[ktypeAnimation] as? Int ?? 0
            deviceHomegy.timeAnimation = dictInfo[ktimeAnimation] as? Int ?? 10
            //            deviceHomegy.name = (dictInfo[kname] as? String)? ?? ""
            return deviceHomegy
        }
        return nil
    }
    
    func jsonDataToDict(jsonData: Data?) -> Dictionary <String, Any> {
        // Converts data to dictionary or nil if error
        guard let jsonData = jsonData, jsonData.count > 0 else {
            return [:]
        }
        do {
            let jsonDict = try JSONSerialization.jsonObject(with: jsonData, options: [])
            let convertedDict = jsonDict as? [String: Any]
            return convertedDict ?? [:]
        } catch {
            // Couldn't get JSON
            print(error.localizedDescription)
            return [:]
        }
    }
    
    func convertPosToString(_ pos: [CGPoint]?) -> String {
        var arrayPos = [String]()
        if let pos = pos {
            for position in pos {
                arrayPos.append("\(Int(position.x))")
                arrayPos.append("\(Int(position.y))")
            }
        }
        if arrayPos.count == 0 {
            return ""
        }
        return arrayPos.joined(separator: "|")
    }
    
    func convertStringToPos(_ posStr: String?) -> [CGPoint]? {
        let arrayPos = posStr?.components(separatedBy: "|")
        var arrayPoint = [CGPoint]()
        if let arrayPos = arrayPos, arrayPos.count > 1 {
            for i in 0..<arrayPos.count/2 {
                if let posX = Int(arrayPos[i * 2]), let posY = Int(arrayPos[i * 2 + 1]) {
                    arrayPoint.append(CGPoint(x: posX, y: posY))
                }
            }
            return arrayPoint
        }
        return nil
    }
    
    func getSizeDict (_ dict: Dictionary<String, Any>) -> Int {
        if dict.count == 0 {
            return 0
        }
        if let theJSONData = try? JSONSerialization.data(
            withJSONObject: dict,
            options: []) {
            return theJSONData.count
        }
        return 1
    }
    func publishMessage(_ message: Dictionary<String, Any>, _ homeID: Int64, topic: String? = nil, _ completed: ((Any?) -> ())? = nil) {
        var currentTopic = topic ?? "$aws/things/\(homeID)/shadow/name/\(kAccountInfo)/update"
        var dictInfo = message
        dictInfo[ksenderId] = getClientID()
        let dictionary = [kstate: ["reported":dictInfo]]
        if let theJSONData = try? JSONSerialization.data(
            withJSONObject: dictionary,
            options: []), let theJSONText = String(data: theJSONData,
                                                   encoding: .utf8) {
            print("\(currentTopic) - \(theJSONText)")
            if self.connectAWS == .connected {
                let dataManager = AWSIoTDataManager(forKey: "kDataManager")
                dataManager.publishString(theJSONText, onTopic: currentTopic, qoS: .messageDeliveryAttemptedAtLeastOnce) {
                    completed?(nil)
                }
            }
        }
    }
}
