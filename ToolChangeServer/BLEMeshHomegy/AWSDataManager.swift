//
//  AWSDataManager.swift
//  BLEHomegy
//
//  Created by PhamSy on 30/05/2022.
//

import Foundation
import AWSIoT
import AWSMobileClient
import TelinkSigMeshLib
import TuyaSmartDeviceKit
import TuyaSmartSceneKit
import CocoaMQTT

class AWSDataManager: NSObject {
    
    var currentPages: [Int] = [1,1,1,1]
    var currentSizePages: Array<Array<Int>> = [[1],[1],[1],[1]]
    @objc var iotDataManager: AWSIoTDataManager!
    @objc var iotManager: AWSIoTManager!
    @objc var iot: AWSIoT!
    var circleProgress: KDCircularProgress?
    var allDevices = [TuyaSmartDeviceModel]()
    var allGroups = [TuyaSmartGroupModel]()
    var allRooms = [RoomHomegyModel]()
    var allWalls = [WallHomegyModel]()
    var allScenes = [TuyaSmartSceneModel]()
    var allTuyaScenes = [TuyaSmartSceneModel]()
    var allCameras: [TuyaSmartDeviceModel]?
    var allRTSPCameras = [CameraRTSPModel]()
    var allDeviceUsers = [DeviceUser]()
    var hanetToken = ""
    var hanetRefreshToken = ""
    var arrayMessagesID = [String]()
    var homeSubscribed = ""
    var stateUser: STATE_USER = .SIGN_UP
    var connectAWS: AWSIoTMQTTStatus = .unknown
    var listGateWay = [GatewayBLEModel]()
    var currentGateway = GatewayBLEModel()
    var currentLocalHostIP = ""
    var retryConnectAWS = MAX_RETRY_AWS
    var provisionerAddress: UInt16 = 2
    var currentMaxAddress: UInt16 = 200
    var currentMaxGroupAddress: UInt16 = 0xC001
    var currentMaxSceneAddress: UInt16 = 0x1000
    var listAddressAdded: [UInt16] = []
    var homegyTuyaInfo: [String: [String : Any]] = [:]
    var callBack: ((API_TYPE_GW,Any?) -> ())?
    var test = false
    var clientID = ""
    var isReadyAddDevice = false
    var currentAppkey = ""
    var isHasHC = true
    var beingOTA = 0
    var allDeviceOTA = [TuyaSmartDeviceModel]()
    var totalLoadDeviceAWS = -1
    var totalLoadGroupAWS = -1
    var totalLoadSceneAWS = -1
    var roleAgency = 1
    var dictTooLarge = Dictionary<String,Any>()
    var mqttLocal: CocoaMQTT!
    let TOPIC_LOCAL = "MANAGER_SERVICES/Setting/Wifi"
    let TOPIC_LOCAL_CONTROL = "APPLICATION_SERVICES/Mosq/Control"
    var hcOffline = false
    var isPing = false
    var isChangeAccount = true
    var countTimePing = 10
    static var isSendResponse = true
    var isSubSetting = false
    var dictCurrentFirm = Dictionary<String,String>()
    var dictNameDevices = Dictionary<String,String>()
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
    
    func prepareTelink (_ completed: (() -> ())?) {
        if DataManager.shared.typeHome == .NORMAL, AWSDataManager.shared.currentGateway.appkey.count > 0, currentAppkey != AWSDataManager.shared.currentGateway.appkey {
            currentAppkey = AWSDataManager.shared.currentGateway.appkey
            showLoading(true)
            SDKLibCommand.startMeshAppkey(AWSDataManager.shared.currentGateway.appkey, appKeyIndex: Int(AWSDataManager.shared.currentGateway.appkeyIndex) ?? 0, andNetkey: AWSDataManager.shared.currentGateway.netkey, netKeyIndex: Int(AWSDataManager.shared.currentGateway.netkeyIndex) ?? 0, provisionID: AWSDataManager.shared.getClientID(), address: AWSDataManager.shared.provisionerAddress) { res, error in
                print("startMeshAppkey Init : \(error)")
                SigBearer.share().startMeshConnect { isSuccess in
                    print("Finish Init : \(isSuccess)")
                    DispatchQueue.main.dispatchMainIfNeeded {
                        completed?()
                    }
                    dismissLoading()
                }
            }
        } else {
            completed?()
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
            attachPrincipalPolicyRequest?.policyName = "aws-test"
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
    
    func getLocalIPMaster () -> String {
        if listGateWay.count > 0 {
            for gw in listGateWay {
                if gw.isMaster {
                    return gw.iplocal
                }
            }
        }
        return "192.168.12.1"
    }
    
    func mqttEventCallback(_ status: AWSIoTMQTTStatus) {
        self.connectAWS = status
        switch status {
        case .connecting: print("Connecting to AWS IoT")
        case .connected:
            print("Connected to AWS IoT")
            retryConnectAWS = MAX_RETRY_AWS
            if AWSDataManager.shared.completedAWS == nil {
                registerSubscriptions()
            }
        case .connectionError:
            print("AWS IoT connection error")
            retryConnectAWS -= 1
            if retryConnectAWS == 0 {
                showToastError(nil,"Kết nối tới máy chủ bị ngắt, vui lòng kiểm tra lại mạng!")
                if AWSDataManager.shared.currentLocalHostIP.count == 0 {
                    connectMqttLocal(getLocalIPMaster())
                }
                retryConnectAWS = MAX_RETRY_AWS
            }
        case .connectionRefused:
            print("AWS IoT connection refused")
        case .protocolError:
            print("AWS IoT protocol error")
        case .disconnected:
            showToastError(nil,"Kết nối tới máy chủ bị ngắt, vui lòng kiểm tra lại mạng!")
            print("AWS IoT disconnected")
        case .unknown:
            showToastError(nil,"Kết nối tới máy chủ bị ngắt, vui lòng kiểm tra lại mạng!")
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
    
    func otaAllDevice () {
        if beingOTA > 0 {
            var countNewDevice = 0
            for deviceModel in AWSDataManager.shared.allDevices {
                if isBLEHomegyRD(deviceID: nil, productID: deviceModel.productId) {
                    let deviceType = getDeviceTypeHomegy(deviceModel.productId, nil)
                    if deviceType != .SMART_IR {
                        //                        if let currentFirm = AWSDataManager.shared.dictCurrentFirm["\(deviceType)"], deviceModel.verSw != currentFirm  {
                        if let currentFirm = AWSDataManager.shared.dictCurrentFirm["\(deviceType)"] {
                            if !AWSDataManager.shared.allDeviceOTA.contains { checked in
                                return deviceModel.devId == checked.devId
                            } {
                                AWSDataManager.shared.allDeviceOTA.append(deviceModel)
                            }
                        } else {
                            countNewDevice += 1
                        }
                    }
                }
            }
            beingOTA = AWSDataManager.shared.allDeviceOTA.count
            showToastError(nil, "Đang cập nhật \(AWSDataManager.shared.allDeviceOTA.count) - \(countNewDevice) thiết bị phiên bản mới nhất!")
            return
        }
        if AWSDataManager.shared.allDevices.count > 0 {
            let productIDUpdate = "kk8jpgptphwqodtk,jyzfmy2ua7efmt54,ypiuzogrmvcyfuu1,znumyo6fnij6pmtf,yrsze7apv1yfryor"
            var numberDeviceUpgradeWifi = 0
            showLoading(false)
            AWSDataManager.shared.allDeviceOTA.removeAll(keepingCapacity: false)
            let dispatchGroupOTA = DispatchGroup()
            for deviceModel in AWSDataManager.shared.allDevices {
                if let tuyaDevice = TuyaSmartDevice(deviceId: deviceModel.devId), let productID = deviceModel.productId {
                    if productIDUpdate.contains(productID) {
                        dispatchGroupOTA.enter()
                        tuyaDevice.checkFirmwareUpgrade({ (upgradeModelList) in
                            if upgradeModelList.count > 0 {
                                for upgradeFirst in upgradeModelList {
                                    if upgradeFirst.upgradeStatus == TuyaSmartDeviceUpgradeStatusReady {
                                        tuyaDevice.upgradeFirmware(upgradeFirst.type, success: {
                                            
                                        }, failure: { (error) in
                                            
                                        })
                                        numberDeviceUpgradeWifi += 1
                                        break
                                    }
                                }
                            }
                            dispatchGroupOTA.leave()
                        }, failure: { (error) in
                            dispatchGroupOTA.leave()
                        })
                    }
                } else if isBLEHomegyRD(deviceID: nil, productID: deviceModel.productId) {
                    let deviceType = getDeviceTypeHomegy(deviceModel.productId, nil)
                    if deviceType != .SMART_IR {
                        //                        if let currentFirm = AWSDataManager.shared.dictCurrentFirm["\(deviceType)"], deviceModel.verSw != currentFirm  {
                        if let currentFirm = AWSDataManager.shared.dictCurrentFirm["\(deviceType)"] {
                            AWSDataManager.shared.allDeviceOTA.append(deviceModel)
                        }
                    }
                }
            }
            if AWSDataManager.shared.allDeviceOTA.count > 0 {
                otaDeviceBLE ()
            }
            beingOTA = AWSDataManager.shared.allDeviceOTA.count + 1
            dispatchGroupOTA.notify(queue: .main) {
                self.beingOTA -= 1
                let numberDeviceUpgradeBLE = AWSDataManager.shared.allDeviceOTA.count
                if numberDeviceUpgradeBLE + numberDeviceUpgradeWifi > 0 {
                    var message = numberDeviceUpgradeWifi > 0 ? "\(numberDeviceUpgradeWifi) thiết bị wifi" : ""
                    if numberDeviceUpgradeBLE > 0 {
                        message = message.count > 0 ? "\(message), \(numberDeviceUpgradeBLE) thiết bị BLE" : "\(numberDeviceUpgradeBLE) thiết bị BLE"
                    }
                    showToastError(nil, "Đang cập nhật \(message)!")
                } else {
                    showToastError(nil, "Các thiết bị đang ở phiên bản mới nhất!")
                }
            }
        }
    }
    
    func otaDeviceBLE () {
        for deviceModel in AWSDataManager.shared.allDevices {
            if isBLEHomegyRD(deviceID: nil, productID: deviceModel.productId) {
                let deviceType = getDeviceTypeHomegy(deviceModel.productId, nil)
                if deviceType != .SMART_IR {
                    //                    if let currentFirm = AWSDataManager.shared.dictCurrentFirm["\(deviceType)"], deviceModel.verSw != currentFirm  {
                    if let currentFirm = AWSDataManager.shared.dictCurrentFirm["\(deviceType)"] {
                        if !AWSDataManager.shared.allDeviceOTA.contains { checked in
                            return deviceModel.devId == checked.devId
                        } {
                            AWSDataManager.shared.allDeviceOTA.append(deviceModel)
                        }
                    }
                }
            }
        }
        beingOTA = AWSDataManager.shared.allDeviceOTA.count
        print("otaDeviceBLE1 otaDeviceBLE \(AWSDataManager.shared.allDeviceOTA.count):")
        if AWSDataManager.shared.allDeviceOTA.count > 0, let deviceModel = AWSDataManager.shared.allDeviceOTA.first {
            print("otaDeviceBLE1 \(deviceModel.devId ?? "")")
            let deviceType = getDeviceTypeHomegy(deviceModel.productId, nil)
            //            if let currentFirm = AWSDataManager.shared.dictCurrentFirm["\(deviceType)"], deviceModel.verSw != currentFirm {
            if let currentFirm = AWSDataManager.shared.dictCurrentFirm["\(deviceType)"] {
                updateCurrentGateway(deviceModel.gatewayAddressBLE)
                let addressNode:UInt16 = convertAddress(deviceModel.addressBLE)
                if let sigNode = SigMeshLib.share().dataSource.nodes.first { node in
                    return (node as! SigNodeModel).address() == addressNode
                } as? SigNodeModel {
                    SigMeshLib.share().dataSource.nodes.remove(sigNode)
                }
                self.beingOTA -= 1
                let sigNode = SigNodeModel()
                sigNode.setAddress(addressNode)
                sigNode.setAddSigAppkeyModelSuccess(SigMeshLib.share().dataSource.curAppkeyModel)
                let compositionData = SigPage0()
                compositionData.companyIdentifier = kCompanyID
                compositionData.productIdentifier = 0
                let element = SigElementModel()
                element.parentNodeAddress = addressNode
                compositionData.elements = [element]
                sigNode.compositionData = compositionData
                sigNode.deviceKey = deviceModel.devKey
                sigNode.uuid = deviceModel.devKey
                sigNode.macAddress = deviceModel.mac
                let nodeKey = SigNodeKeyModel()
                nodeKey.index = SigMeshLib.share().dataSource.curNetkeyModel.index
                sigNode.netKeys = [nodeKey]
                SigMeshLib.share().dataSource.nodes.add(sigNode)
                downloadOTABin(deviceType, currentFirm) { data in
                    if let data = data {
                        OTAManager.share().startOTA(withOtaData: data, models: [sigNode]) { nodeSuccessed in
                            print("otaDeviceBLE1 Successed \(deviceModel.devId ?? "")")
                            //                            self.nextOTA(false,currentFirm, deviceModel)
                        } singleFailAction: { nodeFailed in
                            print("otaDeviceBLE1 nodeFailed \(deviceModel.devId ?? "")")
                            //                            self.nextOTA(true,currentFirm, deviceModel)
                        } singleProgressAction: { progress in
                            print("otaDeviceBLE1 progress Bin \(progress)")
                            if progress == 100 {
                                print("otaDeviceBLE1 Successed1 \(deviceModel.devId ?? "")")
                                //                                self.nextOTA(false,currentFirm, deviceModel)
                            }
                        } finishAction: { nodeSuccesseds, nodeFaileds in
                            print("otaDeviceBLE1 Finished: successed: \(nodeSuccesseds?.count ?? 0)  - failed: \(nodeFaileds?.count ?? 0) \(deviceModel.devId ?? "")")
                            self.nextOTA((nodeFaileds?.count ?? 0) > 0,currentFirm, deviceModel)
                        }
                    } else {
                        print("otaDeviceBLE1 data null: \(deviceModel.devId ?? "")")
                        self.nextOTA(true,currentFirm, deviceModel)
                    }
                }
            } else {
                print("otaDeviceBLE1 \(AWSDataManager.shared.dictCurrentFirm["\(deviceType)"] ?? "") - \(deviceModel.verSw) \(deviceModel.devId ?? "")")
                self.nextOTA(false,deviceModel.verSw ?? "", deviceModel)
            }
        } else {
            print("otaDeviceBLE1 data \(AWSDataManager.shared.allDeviceOTA.count):")
            showToastError(nil,"Cập nhật thiết bị thành công!")
        }
    }
    
    func updateCurrentGateway (_ addressGw: String) {
        if self.listGateWay.count > 1 {
            for gateWay in self.listGateWay {
                if addressGw == gateWay.address || addressGw == gateWay.secondAddress {
                    SigDataSource.share().setCurrentAppKey(gateWay.appkey, netkey: gateWay.netkey)
                    return
                }
            }
        }
    }
    
    func nextOTA(_ isFailed: Bool, _ currentFirm: String, _ deviceModel: TuyaSmartDeviceModel) {
        if AWSDataManager.shared.allDeviceOTA.contains(where: { deviceCheck in
            return deviceCheck.devId == deviceModel.devId
        }) {
            self.beingOTA -= 1
            if isFailed {
                showToastError(nil, "Cập nhật \(deviceModel.name ?? "") thất bại, vui lòng thử lại sau!")
            } else {
                AWSDataManager.shared.updateFirm(device: deviceModel, firmversion: currentFirm)
                showToastError(nil, "Cập nhật \(deviceModel.name ?? "") tới \(currentFirm) thành công")
            }
            AWSDataManager.shared.allDeviceOTA.removeFirst()
            AWSDataManager.shared.otaDeviceBLE ()
        }
    }
    
    func getClientID () -> String {
        //        let uuid = FCUUID.uuidForDevice() ?? "\(Date.currentTimeStamp)"
        if self.clientID.count == 0 {
            if let currentProvisioner = SigMeshLib.share().dataSource.getCurrentProvisionerUUID() {
                self.clientID = currentProvisioner
            } else {
                SigMeshLib.share().dataSource.saveCurrentProvisionerUUID(TLLibTools.convertData(toHexStr: TLLibTools.initMeshUUID()))
                self.clientID = SigMeshLib.share().dataSource.getCurrentProvisionerUUID()
            }
            //            let namePhone = UIDevice.current.name.toBase64()
            //            if namePhone.count > 0 {
            //                print("namePhone \(namePhone)")
            //            }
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
    
    func createAccount(_ awshomeID: Int64 = 0, _ completed: @escaping((String?) -> ())) {
        let iotAWS = AWSIoT(forKey: "kAWSIoT")
        let thingName = "\(awshomeID)"
        if let thing = AWSIoTCreateThingRequest() {
            thing.thingName = thingName
            iotAWS.createThing(thing) { (response, error) in
                if error == nil {
                    let ioTAttachThingPrincipalRequest = AWSIoTAttachThingPrincipalRequest()
                    ioTAttachThingPrincipalRequest?.thingName = thingName
                    ioTAttachThingPrincipalRequest?.principal = ARN_CERTIFICATE
                    iotAWS.attachThingPrincipal(ioTAttachThingPrincipalRequest!) { (responsePrincipal, error) in
                        completed(error?.localizedDescription)
                    }
                } else {
                    completed(error?.localizedDescription)
                }
            }
        } else {
            completed("Đã có lỗi xảy ra, vui lòng thử lại sau: Thing")
        }
    }
    
    func createTestThing(_ completed: @escaping((String?) -> ())) {
        let iotAWS = AWSIoT(forKey: "kAWSIoT")
        if let thing = AWSIoTCreateThingRequest() {
            thing.thingName = "agency2022"
            iotAWS.createThing(thing) { (response, error) in
                if error == nil {
                    let ioTAttachThingPrincipalRequest = AWSIoTAttachThingPrincipalRequest()
                    ioTAttachThingPrincipalRequest?.thingName = "agency2022"
                    ioTAttachThingPrincipalRequest?.principal = ARN_CERTIFICATE
                    iotAWS.attachThingPrincipal(ioTAttachThingPrincipalRequest!) { (responsePrincipal, error) in
                        completed(error?.localizedDescription)
                    }
                } else {
                    completed(error?.localizedDescription)
                }
            }
        } else {
            completed("Đã có lỗi xảy ra, vui lòng thử lại sau: Thing")
        }
    }
    
    func messageRejected(mqttClient: Any, topic: String, payload: Data) {
        let payloadDictionary = jsonDataToDict(jsonData: payload)
        let topicInfo = getInfoTopic(topic)
        let pageIndex = topicInfo.1
        let type = topicInfo.0
        print("messageRejected \(topic): \(payloadDictionary) ")
        let oldTopic = topic.replacingOccurrences(of: "/rejected", with: "")
        if pageIndex > 0, let codeReturn = payloadDictionary["code"] as? Int, codeReturn == 413, let dictData = dictTooLarge[oldTopic] as? Dictionary<String, Any> {
            AWSDataManager.shared.dictTooLarge.removeValue(forKey: oldTopic)
            if type == .DEVICE {
                if let state = payloadDictionary[kstate] as? Dictionary<String, Any>, let reported = state["reported"] as? Dictionary<String, Any> {
                    print("Did received: \n \(reported)")
                    if let typeInt = reported[ktype] as? Int {
                        let allKeys = reported.keys
                        for key in allKeys {
                            if !isOtherKey(key: key) {
                                if typeInt == API_TYPE_GW.ADD_DEVICE.rawValue {
                                    let oldTopic = topic.replacingOccurrences(of: "/rejected", with: "")
                                    AWSDataManager.shared.publishMessage([key: NSNull()], isSendToHC: false ,topic: oldTopic)
                                    break
                                }
                            }
                        }
                    }
                }
            }
            let newTopic = topic.replacingOccurrences(of: "_\(pageIndex)/update/rejected", with: "_\(pageIndex + 1)/update")
            AWSDataManager.shared.publishMessage(dictData, topic: newTopic)
            AWSDataManager.shared.currentPages[type.rawValue] =  pageIndex + 1
            AWSDataManager.shared.publishMessage(["\(kPageIndex)\(type.rawValue)": pageIndex + 1])
        } else {
            if let message = payloadDictionary["message"] as? String {
                showToastError(nil, "Cập nhật lỗi: \(message)")
            }
        }
    }
    
    func isTopicUpdated(_ typeAPI: Int) -> Bool {
        return typeAPI == API_TYPE_GW.ADD_ROOM.rawValue || typeAPI == API_TYPE_GW.ADD_SCENE.rawValue || typeAPI == API_TYPE_GW.ADD_DEVICE.rawValue || typeAPI == API_TYPE_GW.ADD_WALL.rawValue
    }
    
    fileprivate let globalBackgroundSyncronizeDataQueue = DispatchQueue(label: "globalBackgroundSyncronizeSharedData", attributes: .concurrent)
    
    func messageReceived(mqttClient: Any, topic: String, payload: Data) {
        let payloadDictionary = jsonDataToDict(jsonData: payload)
        if let state = payloadDictionary[kstate] as? Dictionary<String, Any>, let reported = state["reported"] as? Dictionary<String, Any> {
            print("Did received: \n \(reported)")
            let sender = ((reported[ksender] as? NSNumber)?.intValue ?? 0)
            let topicInfo = getInfoTopic(topic)
            let pageIndex = topicInfo.1
            if let maxAddress = reported[kMaxAddress] as? NSNumber {
                AWSDataManager.shared.currentMaxAddress = maxAddress.uint16Value
            }
            if let maxAddress = reported[kMaxGroupAddress] as? NSNumber {
                AWSDataManager.shared.currentMaxGroupAddress = maxAddress.uint16Value
            }
            if let maxAddress = reported[kMaxSceneAddress] as? NSNumber {
                AWSDataManager.shared.currentMaxSceneAddress = maxAddress.uint16Value
            }
            if let typeInt = reported[ktype] as? Int {
                let allKeys = reported.keys
                if isTopicUpdated(typeInt) {
                    let oldTopic = topic.replacingOccurrences(of: "/accepted", with: "")
                    if dictTooLarge.keys.contains(oldTopic) {
                        dictTooLarge.removeValue(forKey: oldTopic)
                    }
                }
                
                for key in allKeys {
                    if !isOtherKey(key: key) {
                        if typeInt == API_TYPE_GW.DELETE_DEVICE.rawValue {
                            DispatchQueue.main.dispatchMainIfNeeded {
                                AWSDataManager.shared.allDevices.removeAll { deviceRemoved in
                                    return deviceRemoved.devId == key
                                }
                            }
                            
                            AWSDataManager.shared.notifyName("didChangedDevice")
                        } else if typeInt == API_TYPE_GW.DELETE_GROUP.rawValue {
                            DispatchQueue.main.dispatchMainIfNeeded {
                                AWSDataManager.shared.allGroups.removeAll { groupRemoved in
                                    return groupRemoved.groupId == key
                                }
                            }
                            
                            AWSDataManager.shared.notifyName("didChangedGroup")
                        } else if typeInt == API_TYPE_GW.DELETE_SCENE.rawValue {
                            DispatchQueue.main.dispatchMainIfNeeded {
                                AWSDataManager.shared.allScenes.removeAll { sceneRemoved in
                                    return sceneRemoved.sceneId == key
                                }
                            }
                            AWSDataManager.shared.notifyName("updateListScene")
                        } else if let dict = reported[key] as? Dictionary<String, Any?> {
                            if typeInt == API_TYPE_GW.ADD_DEVICE.rawValue || typeInt == API_TYPE_GW.UPDATE_DEVICE.rawValue || (typeInt == API_TYPE_GW.CONTROL_DEVICE.rawValue && sender > 9)   {
                                parseDevice(deviceID: key, dict: dict, pageIndex)
//                                DispatchQueue.main.dispatchMainIfNeeded {
//                                    AWSDataManager.shared.allDevices.sort { firstDevice, secondDevice in
//                                        if !firstDevice.getOnline {
//                                            if !secondDevice.getOnline {
//                                                return firstDevice.name < secondDevice.name
//                                            }
//                                            return false
//                                        }
//                                        if !secondDevice.getOnline {
//                                            return true
//                                        }
//                                        return firstDevice.name < secondDevice.name
//                                    }
//                                }
                                
                                AWSDataManager.shared.notifyName("didChangedDevice")
                            } else if ((typeInt == API_TYPE_GW.CONTROL_GROUP.rawValue || typeInt == API_TYPE_GW.UPDATE_GROUP.rawValue) && sender > 9 ) || typeInt == API_TYPE_GW.ADD_GROUP.rawValue {
                                parseGroup(groupID: key, dict: dict, pageIndex)
//                                DispatchQueue.main.dispatchMainIfNeeded {
//                                    AWSDataManager.shared.allGroups.sort { firstGroup, secondGroup in
//                                        if !firstGroup.isOnline {
//                                            if !secondGroup.isOnline {
//                                                return firstGroup.name < secondGroup.name
//                                            }
//                                            return false
//                                        }
//                                        if !secondGroup.isOnline {
//                                            return true
//                                        }
//                                        return firstGroup.name < secondGroup.name
//                                    }
//                                }
                                
                                AWSDataManager.shared.notifyName("didChangedGroup")
                            } else if typeInt == API_TYPE_GW.ADD_SCENE.rawValue || ((typeInt == API_TYPE_GW.CONTROL_SCENE.rawValue || typeInt == API_TYPE_GW.UPDATE_SCENE.rawValue) && sender > 9) {
                                parseScene(sceneID: key, dict: dict, pageIndex: pageIndex)
//                                DispatchQueue.main.dispatchMainIfNeeded {
//                                    AWSDataManager.shared.allScenes.sort { firstScene, secondScene in
//                                        return firstScene.name < secondScene.name
//                                    }
//                                }
                                AWSDataManager.shared.notifyName("updateListScene")
                            } else if typeInt == API_TYPE_GW.FEEDBACK_GATEWAY.rawValue {
                                showToastError(nil, "\(reported)")
                            }
                        }
                    }
                }
            }
        }
        else if let type = payloadDictionary[ktype] as? NSNumber, ((payloadDictionary[ksender] as? NSNumber)?.intValue ?? 0) > 9 {
            if type.intValue == API_TYPE_GW.GET_HISTORY_DEVICE_DP.rawValue {
                if let arrayHis = payloadDictionary["rows"] as? Array<Dictionary<String, Any>> {
                    self.parseHistory(arrayDict: arrayHis)
                } else {
                    
                }
            }
            else if type.intValue == API_TYPE_GW.ADD_DEVICE.rawValue {
                self.callBack?(API_TYPE_GW.ADD_DEVICE, payloadDictionary)
            }
            else if type.intValue == API_TYPE_GW.NOTIFY.rawValue {
                let message = payloadDictionary["message"] as? String ?? "Đã có lỗi xảy ra, vui lòng thử lại sau!"
                showToastError(nil, message)
            }
            else if type.intValue == API_TYPE_GW.PING.rawValue {
                hcOffline = false
                isPing = false
                print("Received Ping HC Online")
            }
            else if type.intValue == API_TYPE_GW.FEED_BACK_SCENE_GROUP.rawValue {
                if let dictMessage = payloadDictionary["data"] as? Dictionary<String, Any> {
                    let successCount = (dictMessage["successCount"] as? NSNumber)?.doubleValue ?? 0
                    let failedCount = (dictMessage["failedCount"] as? NSNumber)?.doubleValue ?? 0
                    let noResponseCount = (dictMessage["noResponseCount"] as? NSNumber)?.doubleValue ?? 0
                    let isDone = (dictMessage["done"] as? NSNumber)?.boolValue ?? false
                    let total = successCount + failedCount + noResponseCount
                    let totalSent = successCount + failedCount
                    if total > 0 {
                        DispatchQueue.main.dispatchMainIfNeeded {
                            self.circleProgress?.progress = totalSent/total
                        }
                    }
                    if isDone {
                        showToastError(nil, successCount == total ? "Cập nhật thành công!" : "\(Int(failedCount + noResponseCount)) thiết bị thất bại!")
                        if successCount == total {
                            DispatchQueue.main.dispatchMainIfNeeded {
                                self.circleProgress?.superview?.removeFromSuperview()
                                self.circleProgress?.superview?.superview?.isUserInteractionEnabled = true
                                self.circleProgress = nil
                            }
                        }
                        self.notifyName(successCount == total ? "feedbackSceneGroup" : "failedfeedbackSceneGroup")
                    }
                }
            }
            print("Message received: \(payloadDictionary)")
        } else {
            print("Message received: \(payloadDictionary) \(topic)")
        }
    }
    
    func isOtherKey (key: String) -> Bool {
        return key == ktype || key == ksenderId || key == ksender
    }
    
    func messageGetCurrentStateReceived(mqttClient: Any, topic: String, payload: Data) {
        let payloadDictionary = jsonDataToDict(jsonData: payload)
        print("messageGetCurrentStateReceived received \(topic): \(payloadDictionary)")
        AWSIoTDataManager(forKey: "kDataManager").unsubscribeTopic(topic)
        if let state = payloadDictionary[kstate] as? Dictionary<String, Any>, let reported = state["reported"] as? Dictionary<String, Any> {
            if let theJSONData = try? JSONSerialization.data(
                withJSONObject: reported,
                options: []), let theJSONText = String(data: theJSONData,
                                                       encoding: .utf8) {
                print("Sỉze topic: \(topic) - \(payload.count) - \(theJSONData.count) - \(theJSONText.count)")
            }
                
            
            if let maxAddress = reported[kMaxAddress] as? NSNumber {
                AWSDataManager.shared.currentMaxAddress = maxAddress.uint16Value
            }
            if let maxAddress = reported[kMaxGroupAddress] as? NSNumber {
                AWSDataManager.shared.currentMaxGroupAddress = maxAddress.uint16Value
            }
            if let maxAddress = reported[kMaxSceneAddress] as? NSNumber {
                AWSDataManager.shared.currentMaxSceneAddress = maxAddress.uint16Value
            }
            let infoTopic = getInfoTopic(topic)
            let typeTopic = infoTopic.0
            let pageIndex = infoTopic.1
            if typeTopic != .HOME {
                currentSizePages[typeTopic.rawValue][pageIndex - 1] = getSizeDict(reported)
            }
            if typeTopic == .DEVICE {
                let allKeys = reported.keys
                for key in allKeys {
                    if let dict = reported[key] as? Dictionary<String, Any?> {
                        parseDevice(deviceID: key, dict: dict, pageIndex)
                    }
                }
//                DispatchQueue.main.dispatchMainIfNeeded {
//                    AWSDataManager.shared.allDevices.sort { firstDevice, secondDevice in
//                        if !firstDevice.getOnline {
//                            if !secondDevice.getOnline {
//                                return firstDevice.name < secondDevice.name
//                            }
//                            return false
//                        }
//                        if !secondDevice.getOnline {
//                            return true
//                        }
//                        return firstDevice.name < secondDevice.name
//                    }
//                }
                
                AWSDataManager.shared.notifyName("didChangedDevice")
                if AWSDataManager.shared.hanetToken.count > 0 {
                    getCameraHanet()
                }
                self.totalLoadDeviceAWS -= 1
                AWSDataManager.shared.syncAllDeviceTuya()
            } else if typeTopic == .SCENE {
                let allKeys = reported.keys
                for key in allKeys {
                    if let dict = reported[key] as? Dictionary<String, Any?> {
                        parseScene(sceneID: key, dict: dict, pageIndex: pageIndex)
                    }
                }
//                DispatchQueue.main.dispatchMainIfNeeded {
//                    AWSDataManager.shared.allScenes.sort { firstScene, secondScene in
//                        return firstScene.name < secondScene.name
//                    }
//                }
                
                AWSDataManager.shared.notifyName("updateListScene")
                self.totalLoadSceneAWS -= 1
                AWSDataManager.shared.syncSceneTuya()
            }  else if typeTopic == .GROUP {
                let allKeys = reported.keys
                for key in allKeys {
                    if let dict = reported[key] as? Dictionary<String, Any?> {
                        parseGroup(groupID: key, dict: dict, pageIndex)
                    }
                }
//                DispatchQueue.main.dispatchMainIfNeeded {
//                    AWSDataManager.shared.allGroups.sort { firstGroup, secondGroup in
//                        if !firstGroup.isOnline {
//                            if !secondGroup.isOnline {
//                                return firstGroup.name < secondGroup.name
//                            }
//                            return false
//                        }
//                        if !secondGroup.isOnline {
//                            return true
//                        }
//                        return firstGroup.name < secondGroup.name
//                    }
//                }
                
                AWSDataManager.shared.notifyName("didChangedGroup")
                self.totalLoadGroupAWS -= 1
                AWSDataManager.shared.syncAllGroupTuya()
            } else if typeTopic == .HOME {
                if let homes = reported[kListHomes] as? Dictionary<String, Any> {
                    let allKeys = homes.keys
                    for key in allKeys {
                        if let dict = homes[key] as? Dictionary<String, Any> {
                            parseHome(homeID: key, dict: dict)
                        }
                    }
                }
                
                if let hanetInfo = reported[kHanet] as? Dictionary<String, Any>, hanetInfo.count > 0 {
                    var currentUserID = hanetInfo["userSelected"] as? String ?? ""
                    if currentUserID.count == 0 || !hanetInfo.keys.contains(currentUserID) {
                        currentUserID = hanetInfo.keys.first ?? ""
                    }
                    if currentUserID.count > 0, let hanetUser = hanetInfo[currentUserID] as? Dictionary<String, Any> {
                        AWSDataManager.shared.hanetRefreshToken = hanetUser[kRefreshToken] as? String ?? ""
                        AWSDataManager.shared.hanetToken = hanetUser[kToken] as? String ?? ""
                        if AWSDataManager.shared.hanetToken.count > 0 {
                            getCameraHanet()
                        }
                    }
                }
                
                if let rtspInfos = reported[kLinkRTSP] as? Dictionary<String, Any>, rtspInfos.count > 0 {
                    let allKeys = rtspInfos.keys
                    for key in allKeys {
                        if let dict = rtspInfos[key] as? Dictionary<String, Any?> {
                            parseRTSPCam(idCam: key, dict: dict)
                        }
                    }
                    AWSDataManager.shared.notifyName("reloadCameraInfo")
                }
                
                let nameDevice =  UIDevice.current.name
                if let provisioners = reported[kprovision] as? Dictionary<String, Any>, provisioners.count > 0 {
                    let maxAddress = (provisioners["addressProvisioner"] as? NSNumber)?.uint16Value ?? 1
                    parseDeviceUser(dict: provisioners)
                    provisionerAddress = 0
                    if AWSDataManager.shared.allDeviceUsers.count > 0 {
                        for deviceUser in allDeviceUsers {
                            if deviceUser.uuid == self.clientID {
                                provisionerAddress = deviceUser.address
                                break
                            }
                        }
                    }
                    if provisionerAddress == 0 {
                        provisionerAddress = maxAddress + 1
                        let deviceUser = DeviceUser()
                        deviceUser.uuid = AWSDataManager.shared.getClientID()
                        deviceUser.address = provisionerAddress
                        deviceUser.name = nameDevice
                        AWSDataManager.shared.allDeviceUsers.append(deviceUser)
                        AWSDataManager.shared.publishMessage([kprovision: ["addressProvisioner": provisionerAddress, AWSDataManager.shared.getClientID() : [kaddress: maxAddress + 1, kname: nameDevice]]])
                    }
                } else {
                    provisionerAddress = 2
                    let deviceUser = DeviceUser()
                    deviceUser.uuid = AWSDataManager.shared.getClientID()
                    deviceUser.address = provisionerAddress
                    deviceUser.name = nameDevice
                    AWSDataManager.shared.allDeviceUsers.append(deviceUser)
                    AWSDataManager.shared.publishMessage([kprovision: ["addressProvisioner": provisionerAddress, AWSDataManager.shared.getClientID() : [kaddress: provisionerAddress, kname: nameDevice]]])
                }
                
                if !AWSDataManager.shared.isReadyAddDevice {
                    AWSDataManager.shared.isReadyAddDevice = true
                }
                
                if let dictSpecial = reported[kdictSpecialDev] as? Dictionary<String, Int> {
                    DataManager.shared.dictSpecialDevice = dictSpecial
                }
                
                if let dict = reported[kdoubleCurtainInfo] as? Dictionary<String, String> {
                    DataManager.shared.dictDoubleCurtains = dict
                }
                
                if let currentName = AWSMobileClient.default().username, let dict = reported["share_\(removeSpecialChars(text: currentName))"] as? Dictionary<String, String> {
                    DataManager.shared.dictShareAccount = dict
                }
                
                if let arrayStr = reported[klistAudioInfos] as? [String] {
                    DataManager.shared.listAudioInfos = arrayStr
                }
                
                if let arrayStr = reported[klistIDDoorSensorCurtain] as? [String] {
                    DataManager.shared.listIDDoorSensorCurtain = arrayStr
                }
                
                if let arrayStr = reported[klistIDSwitchInterStair] as? [String] {
                    DataManager.shared.listIDSwitchInterStair = arrayStr
                }
                
                if let arrayStr = reported[klistIDAtomatIR] as? [String] {
                    DataManager.shared.listIDAtomatIR = arrayStr
                }
                
                if let gateways = reported[kGateWay] as? Dictionary<String, Any> {
                    let allKeys = gateways.keys
                    for key in allKeys {
                        if let dict = gateways[key] as? Dictionary<String, Any?> {
                            parseGateWay(gatewayAddress: key, dict: dict)
                        }
                    }
                }
                let dataManager = AWSIoTDataManager(forKey: "kDataManager")
                for i in 0..<(TYPE_PAGE_SIZE.GROUP.rawValue + 1) {
                    if let pageInfo = reported["\(kPageIndex)\(i)"] as? Int {
                        currentPages[i] = pageInfo
                        if i == 0 {
                            self.totalLoadDeviceAWS = pageInfo + (self.totalLoadDeviceAWS == -1 ? 1 : 0)
                        } else if i == 2 {
                            self.totalLoadSceneAWS = pageInfo + (self.totalLoadSceneAWS == -1 ? 1 : 0)
                        } else if i == 3 {
                            self.totalLoadGroupAWS = pageInfo + (self.totalLoadGroupAWS == -1 ? 1 : 0)
                        }
                        if pageInfo > 1 {
                            currentSizePages[i].append(contentsOf: Array(repeating: 0, count: pageInfo - 1))
                            let arrayTopic = ["d_","r_","s_","g_"]
                            if AWSDataManager.shared.currentPages[i] > 0 {
                                for j in 1..<AWSDataManager.shared.currentPages[i] {
                                    dataManager.publishString(AWSDataManager.shared.messageGetData(), onTopic: "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/\(arrayTopic[i])\(j+1)/get", qoS: .messageDeliveryAttemptedAtLeastOnce)
                                }
                            }
                        }
                    }
                }
            }
            else if typeTopic == .ROOMWALL {
                let allKeys = reported.keys
                for key in allKeys {
                    if key.contains("w_"), let dict = reported[key] as? Dictionary<String, Any> {
                        parseWalls(wallID: key, dict: dict, API_TYPE_GW.ADD_WALL, pageIndex: pageIndex)
                    } else if key.contains("r_"),let roomInfo = reported[key] as? String {
                        parseRooms(roomID:key, roomInfo: roomInfo, API_TYPE_GW.ADD_ROOM, pageIndex: pageIndex)
                    }
                }
                AWSDataManager.shared.notifyName("reloadHomeInfo")
            }
        }
    }
    
    func parseDeviceUser (dict: Dictionary<String, Any>) {
        let allKeys = dict.keys
        if allKeys.count > 0 {
            for key in allKeys {
                if key != "addressProvisioner", let dictDeviceUser = dict[key] as? Dictionary<String, Any> {
                    let deviceUser = DeviceUser()
                    deviceUser.uuid = key
                    deviceUser.address = dictDeviceUser[kaddress] as? UInt16 ?? 1
                    deviceUser.name = dictDeviceUser[kname] as? String ?? ""
                    AWSDataManager.shared.allDeviceUsers.append(deviceUser)
                }
            }
        }
    }
    
    func getCameraHanet() {
        if self.allCameras == nil {
            self.allCameras = [TuyaSmartDeviceModel]()
            if AWSDataManager.shared.hanetToken.count > 0 {
                DataManager.shared.hanetGetListDevices { response in
                    if let response = response as? Dictionary<String, Any>, let listDevices = response["data"] as? Array<Dictionary<String, Any>>, listDevices.count > 0 {
                        for deviceInfo in listDevices {
                            let device = TuyaSmartDeviceModel()
                            device.devId = deviceInfo["deviceID"] as? String ?? ""
                            device.productId = "BLEHGCH0101"
                            device.state = 2
                            device.dpName = ["1":"Thời gian","2": "Địa điểm", "3" : "Nhận dạng người","4": "PlaceID","5":"Đối tượng"]
                            device.dps = ["1" : "0","2": "\((deviceInfo["placeName"] as? String) ?? "")","3": "0","4": "\(deviceInfo["placeID"] as? NSNumber ?? 0)","5":"0"]
                            device.name = deviceInfo["deviceName"]  as? String ?? "Camera Hanet \(device.devId ?? "")"
                            self.allCameras?.append(device)
                        }
                        self.syncCameraHanet()
                    }
                }
            } else {
                print("AWSDataManager.shared.hanetToken nil")
            }
        } else {
            syncCameraHanet()
        }
    }
    func syncCameraHanet() {
        if AWSDataManager.shared.allDevices.count > 0 {
            if let allCameras = allCameras, allCameras.count > 0 {
                for camera in allCameras {
                    var isExist = false
                    for device in allDevices {
                        if camera.devId == device.devId {
                            isExist = true
                            break
                        }
                    }
                    if !isExist {
                        camera.state = 2
                        AWSDataManager.shared.addDevice(device: camera, provider: .CAMERA_HANET, state: 2)
                    }
                }
            }
        }
    }
    
    func parseDevice(deviceID: String, dict: Dictionary<String, Any?>,_ pageIndex: Int) {
        //didChangedDevice
        if let deviceInfos = (dict[kDevice] as? String)?.components(separatedBy: "|"), deviceInfos.count >= 6 {
            print("Add device parseDevice: \(deviceInfos[2]) - \(dict[kname] ?? "") - \(deviceID)")
        }
        print("Add device parseDevice 2: ")
        if let currentDevice = getDeviceModel(deviceID) {
            var isNeedUpdateDevice = false
            if let newValue = dict[kdictDPs] as? Dictionary<String, Any>, let currentValues = currentDevice.dps {
                currentDevice.dps = currentValues.merging(newValue, uniquingKeysWith: { (_,newValue) in newValue })
                isNeedUpdateDevice = true
            }
            if let newValue = dict[klock] as? Dictionary<String, Any> {
                currentDevice.lockInfo = currentDevice.lockInfo.merging(newValue, uniquingKeysWith: { (_,newValue) in newValue })
                isNeedUpdateDevice = true
            }
            
            currentDevice.pageIndex = pageIndex
            if pageIndex > AWSDataManager.shared.currentPages[TYPE_PAGE_SIZE.DEVICE.rawValue] {
                AWSDataManager.shared.currentPages[TYPE_PAGE_SIZE.DEVICE.rawValue] = pageIndex
                isNeedUpdateDevice = true
            }
            if let newValue = dict[kdictName] as? Dictionary<String, Any>, let currentValues = currentDevice.dpName {
                let allKeys = newValue.keys
                if allKeys.count > 0 {
                    var dictDpName = Dictionary<String, Any>()
                    for key in allKeys {
                        if let nameDp = newValue[key] as? String {
                            dictDpName[key] = nameDp
                        }
                    }
                    currentDevice.dpName = currentValues.merging(dictDpName, uniquingKeysWith: { (_,dictDpName) in dictDpName })
                }
            }
            
            if let newValue = dict[kname] as? String {
                currentDevice.name = newValue
                isNeedUpdateDevice = true
            }
            
            if let newValue = dict[kversion] as? String {
                currentDevice.verSw = newValue
            }
            if let newValue = dict[kstate] as? NSNumber {
                currentDevice.state = newValue.intValue < 0 ? 99 : newValue.intValue
                isNeedUpdateDevice = true
            }
            
            if let newValue = dict[kttl] as? NSNumber {
                currentDevice.ttlBLE = newValue.intValue
            }
            DispatchQueue.main.dispatchMainIfNeeded {
                if AWSDataManager.shared.allDevices.count > 0 {
                    for i in 0..<AWSDataManager.shared.allDevices.count {
                        if AWSDataManager.shared.allDevices[i].devId == currentDevice.devId {
                            AWSDataManager.shared.allDevices.remove(at: i)
                            break
                        }
                    }
                }
                AWSDataManager.shared.allDevices.append(currentDevice)
            }
            
            if isNeedUpdateDevice {
                AWSDataManager.shared.notifyName(deviceID)
            }
            return
        }
        if let deviceInfos = (dict[kDevice] as? String)?.components(separatedBy: "|"), deviceInfos.count >= 6 {
            let device = TuyaSmartDeviceModel()
            device.devId = deviceID
            device.name = (dict[kname] as? String)
            device.pageIndex = pageIndex
            device.productId = deviceInfos[1]
            device.percentLed = dict[kLed] as? Int ?? 100
            device.ttlBLE = dict[kttl] as? Int ?? 5
            device.verSw = dict[kversion] as? String ?? "0001"
            device.addressBLE = deviceInfos[3]
            device.gatewayAddressBLE = dict[kGateWay] as? String ?? "0A00"
            device.homeId = DataManager.shared.homeID
            device.mac = deviceInfos[2]
            let state: Int = (dict[kstate] as? Int ?? 0)
            device.state = state < 0 ? 99 : state
            device.devKey = deviceInfos[4]
            device.lockInfo = dict[klock] as? Dictionary<String, Any> ?? [:]
            device.provider =  (Int(deviceInfos[0]) ?? 0)
            device.localKey = deviceInfos[5]
            device.dps = dict[kdictDPs] as? Dictionary<String, Any>
            if isSDKIR(getDeviceTypeHomegy(device.productId, nil)) {
                device.parentId = dict[kParentID] as? String
            }
            if device.productId.count == 0 ||  device.devId.count == 0 {
                return
            }
            if let dictName = dict[kdictName] as? Dictionary<String, Any> {
                let allKeys = dictName.keys
                if allKeys.count > 0 {
                    var dictDpName = Dictionary<String, Any>()
                    for key in allKeys {
                        if let nameDp = dictName[key] as? String {
                            dictDpName[key] = nameDp
                        }
                    }
                    device.dpName = dictDpName
                }
            }
            device.dictAddress = dict[kdictMeta] as? Dictionary<String, Any> ?? [:]
            DispatchQueue.main.dispatchMainIfNeeded {
                AWSDataManager.shared.allDevices.append(device)
            }
            
        }
    }
    
    func getOldGateway (_ address: String) -> GatewayBLEModel? {
        for gateway in listGateWay {
            if gateway.address == address {
                return gateway
            }
        }
        return nil
    }
    
    func parseGateWay(gatewayAddress: String, dict: Dictionary<String, Any?>) {
        if let currentGateway = getOldGateway(gatewayAddress) {
            var isNeedUpdateDevice = false
            if let newValue = dict[kname] as? String {
                currentGateway.name = newValue
                isNeedUpdateDevice = true
            }
            
            if let newValue = dict[kNameWifi] as? String {
                currentGateway.nameWifi = newValue
                isNeedUpdateDevice = true
            }
            
            if let newValue = dict[kIPLocal] as? String {
                currentGateway.iplocal = newValue
                isNeedUpdateDevice = true
            }
            
            if isNeedUpdateDevice {
                DispatchQueue.main.dispatchMainIfNeeded {
                    if AWSDataManager.shared.listGateWay.count > 0 {
                        for i in 0..<AWSDataManager.shared.listGateWay.count {
                            if AWSDataManager.shared.listGateWay[i].address == currentGateway.address {
                                AWSDataManager.shared.listGateWay.remove(at: i)
                                break
                            }
                        }
                    }
                    AWSDataManager.shared.listGateWay.append(currentGateway)
                    connectMqttLocal(getLocalIPMaster())
                }
                notifyName("UpdateGateway")
            }
        }
        let gateWay = GatewayBLEModel()
        gateWay.address = gatewayAddress
        gateWay.name = dict[kname] as? String ?? "Bộ trung tâm"
        gateWay.isMaster = dict[kisMaster] as? Bool ?? true
        gateWay.secondAddress = dict[kgateway2] as? String ?? "0B00"
        gateWay.netkey = dict[knetkey] as? String ?? ""
        gateWay.appkey = dict[kappkey] as? String ?? ""
        gateWay.iplocal = dict[kIPLocal] as? String ?? "N/A"
        gateWay.nameWifi = dict[kNameWifi] as? String ?? "N/A"
        gateWay.ivIndex = dict[kivIndex] as? String ?? ""
        gateWay.netkeyIndex = dict[knetkeyIndex] as? String ?? "0000"
        gateWay.appkeyIndex = dict[kappkeyIndex] as? String ?? "0000"
        gateWay.deviceKey = dict[kdeviceKey] as? String ?? ""
        gateWay.deviceGW2Key = dict[kdeviceGW2Key] as? String ?? ""
        self.listGateWay.removeAll { removedGW in
            return removedGW.address == gatewayAddress
        }
        self.listGateWay.append(gateWay)
        if gateWay.isMaster {
            AWSDataManager.shared.currentGateway = gateWay
            self.prepareTelink(nil)
        }
//        var arrayAppkeys = [String]()
//        var arrayNetkeys = [String]()
//        var arrayIndexkeys = [Int]()
//        for gw in self.listGateWay {
//            arrayAppkeys.append(gw.appkey)
//            arrayNetkeys.append(gw.netkey)
//            arrayIndexkeys.append(Int(gw.appkey) ?? 0)
//        }
//        SigDataSource.share().addNewKey(arrayNetkeys, appKey: arrayAppkeys, index: arrayIndexkeys)
        connectMqttLocal(getLocalIPMaster())
    }
    
    
    
    func parseHome(homeID: String, dict: Dictionary<String, Any>) {
        if let state = dict[kstate] as? Bool, !state, let homeAWS = Int64(homeID) {
            DataManager.shared.listHomes.removeAll { homeRemoved in
                return homeRemoved.awsHomeID == homeAWS
            }
            self.unsubsribeHome(false)
            return
        }
        let homeModel = HomeModel()
        homeModel.homeId = dict[khomeid] as? Int64 ?? -1
        homeModel.awsHomeID = Int64(homeID) ?? -1
        homeModel.name = (dict[kname] as? String) ?? "Homegy"
        homeModel.typeHome = TYPE_HOME(rawValue: Int((dict[ktype] as? String) ?? "2") ?? 2) ?? TYPE_HOME.NORMAL
        DataManager.shared.listHomes.removeAll { homeRemoved in
            return homeRemoved.awsHomeID == homeModel.awsHomeID
        }
        DataManager.shared.listHomes.append(homeModel)
    }
    
    func parseHistory(arrayDict: Array<Dictionary<String, Any>>) {
        var allHistory = [HistoryModel]()
        if arrayDict.count > 0 {
            for dict in arrayDict {
                let historyModel = HistoryModel()
                if let newValue = dict[ktime] as? NSNumber {
                    historyModel.time = newValue.uint64Value
                }
                if let newValue = dict[kcauseType] as? NSNumber {
                    historyModel.causeType = TYPE_CAUSE_HISTORY(rawValue: newValue.int8Value) ?? .UNKNOW
                }
                if let newValue = dict[keventType] as? NSNumber {
                    historyModel.eventType = TYPE_EVENT_HISTORY(rawValue: newValue.int8Value) ?? .UNKNOW
                }
                historyModel.causeId = dict[kcauseID] as? String ?? ""
                historyModel.devID = dict[kdeviceID] as? String ?? ""
                historyModel.dpId = (dict[kdpID] as? NSNumber)?.intValue ?? 1
                historyModel.dpValue = dict["dpValue"] as? String ?? ""
                allHistory.append(historyModel)
            }
            NotificationCenter.default.post(name: NSNotification.Name("History_\(allHistory[0].devID)"), object: allHistory)
        }
    }
    
    func parseRTSPCam(idCam: String, dict: Dictionary<String, Any?>) {
        let rtspModel = CameraRTSPModel()
        rtspModel.id = idCam
        rtspModel.name = (dict[kname] as? String) ?? "Camera"
        rtspModel.link = (dict[kLinkRTSP] as? String) ?? ""
        AWSDataManager.shared.allRTSPCameras.removeAll { rtspRemoved in
            return rtspRemoved.id == idCam
        }
        AWSDataManager.shared.allRTSPCameras.append(rtspModel)
    }
    
    func parseGroup(groupID: String, dict: Dictionary<String, Any?>,_ pageIndex: Int) {
        if let currentGroup = getGroupModel(groupID) {
            guard let productID = currentGroup.productId else { return  }
            var isNeedUpdateDevice = false
            if let newValue = dict[kdictDPs] as? Dictionary<String, Any>, let currentValues = currentGroup.dps {
                currentGroup.dps = currentValues.merging(newValue, uniquingKeysWith: { (_,newValue) in newValue })
                isNeedUpdateDevice = true
            }
            if let newValue = dict[kname] as? String {
                currentGroup.name = newValue
                isNeedUpdateDevice = true
            }
            if let newValue = dict[kstate] as? NSNumber {
                currentGroup.state = newValue.intValue
                isNeedUpdateDevice = true
            }
            if let newValue = dict[kttl] as? NSNumber {
                currentGroup.ttlBLE = newValue.intValue
            }
            currentGroup.pageIndex = pageIndex
            if pageIndex > AWSDataManager.shared.currentPages[TYPE_PAGE_SIZE.GROUP.rawValue] {
                AWSDataManager.shared.currentPages[TYPE_PAGE_SIZE.GROUP.rawValue] = pageIndex
                isNeedUpdateDevice = true
            }
            
            var listItemGroups = currentGroup.listItems
            if let devicesInfo = (dict[kDevice] as? [Dictionary<String, Any>]), devicesInfo.count > 1 {
                let deviceType = getDeviceTypeHomegy(productID, nil)
                listItemGroups.removeAll()
                isNeedUpdateDevice = true
                for i in 0..<devicesInfo.count {
                    let dvInfo = devicesInfo[i]
                    let switchesInfo = ItemGroupModel()
                    switchesInfo.deviceType = deviceType
                    switchesInfo.deviceID = dvInfo[kdeviceID] as? String ?? ""
                    if isSwitchDevice(deviceType) {
                        switchesInfo.dpID = ((dvInfo[kdpID] as? NSNumber)?.intValue ?? -1)
                    }
                    switchesInfo.state = (dvInfo[kstate] as? Int ?? -2)
                    listItemGroups.append(switchesInfo)
                }
            }
            currentGroup.listItems = listItemGroups
            DispatchQueue.main.dispatchMainIfNeeded {
                AWSDataManager.shared.allGroups.removeAll { groupRemoved in
                    return groupRemoved.groupId == groupID
                }
                AWSDataManager.shared.allGroups.append(currentGroup)
            }
            
            if isNeedUpdateDevice {
                AWSDataManager.shared.notifyName(groupID)
            }
            return
        }
        let groupTuya = TuyaSmartGroupModel()
        groupTuya.name = dict[kname] as? String ?? "Nhóm"
        groupTuya.groupId = groupID
        groupTuya.pageIndex = pageIndex
        groupTuya.productId = dict[kpid] as? String ?? ""
        groupTuya.state = (dict[kstate] as? Int ?? 0)
        groupTuya.ttlBLE = (dict[kttl] as? Int ?? 5)
        groupTuya.dps = dict[kdictDPs] as? Dictionary<String, Any>
        var listItemGroups = [ItemGroupModel]()
        if let devicesInfo = (dict[kDevice] as? [Dictionary<String, Any>]), devicesInfo.count > 1 {
            let deviceType = getDeviceTypeHomegy(groupTuya.productId, nil)
            for i in 0..<devicesInfo.count {
                let dvInfo = devicesInfo[i]
                let switchesInfo = ItemGroupModel()
                switchesInfo.deviceType = deviceType
                switchesInfo.deviceID = dvInfo[kdeviceID] as? String ?? ""
                if isSwitchDevice(deviceType) {
                    switchesInfo.dpID = ((dvInfo[kdpID] as? NSNumber)?.intValue ?? -1)
                }
                switchesInfo.state = (dvInfo[kstate] as? Int ?? -2)
                listItemGroups.append(switchesInfo)
            }
        }
        groupTuya.listItems = listItemGroups
        DispatchQueue.main.dispatchMainIfNeeded {
            AWSDataManager.shared.allGroups.removeAll { groupRemoved in
                return groupRemoved.groupId == groupID
            }
            AWSDataManager.shared.allGroups.append(groupTuya)
        }
        
    }
    
    func parseRooms(roomID: String, roomInfo: String, _ apiType: API_TYPE_GW, isRoomsInWall: Bool = false, pageIndex: Int) -> RoomHomegyModel? {
        if !isRoomsInWall, let _ = getRoom(getModelId(roomID)) {
            return nil
        }
        let room = RoomHomegyModel()
        room.roomID = getModelId(roomID)
        room.pageIndex = pageIndex
        let roomInfoDetail = roomInfo.components(separatedBy: "|")
        if isRoomsInWall, roomInfoDetail.count == 3 {
            room.typeRoom = TYPE_ROOM(rawValue: Int(roomInfoDetail[0]) ?? 0) ?? .NORMAL
            room.position = convertStringToPos("\(roomInfoDetail[1])|\(roomInfoDetail[2])")?.first ?? .zero
        } else if roomInfoDetail.count >= 2 {
            room.typeRoom = TYPE_ROOM(rawValue: Int(roomInfoDetail[0]) ?? 0) ?? .NORMAL
            room.name = roomInfoDetail[1]
            if roomInfoDetail.count >= 3 {
                for i in 2..<roomInfoDetail.count {
                    room.listWallInfos.append(roomInfoDetail[i])
                }
            }
            AWSDataManager.shared.allRooms.removeAll { roomRemoved in
                return roomRemoved.roomID == room.roomID
            }
            AWSDataManager.shared.allRooms.append(room)
        }
        return room
    }
    
    func parseWalls(wallID: String, dict: Dictionary<String, Any>, _ apiType: API_TYPE_GW, pageIndex: Int) {
        if let _ = getWall(getModelId(wallID)) {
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
                    wall.listRoomInfos.append(room)
                }
            } else if key.contains("d_"), let dictInfo = dict[key] as? Dictionary<String, Any> {
                if let device = parseDeviceWall(dictInfo: dictInfo) {
                    device.deviceModelID = getModelId(key)
                    wall.listDeviceInfos.append(device)
                }
            }
        }
        AWSDataManager.shared.allWalls.removeAll { wallRemoved in
            return wallRemoved.wallID == wall.wallID
        }
        AWSDataManager.shared.allWalls.append(wall)
    }
    
    func getModelId(_ key: String) -> String {
        return key.components(separatedBy: "_").last ?? key
    }
    
    func parseScene(sceneID: String, dict: Dictionary<String, Any?>, pageIndex: Int) {
        if let currentScene = getScene(sceneID) {
            var isNeedUpdateDevice = false
            if let newValue = dict[kname] as? String {
                currentScene.name = newValue
                isNeedUpdateDevice = true
            }
            if let newValue = dict[kstate] as? NSNumber {
                currentScene.enabled = newValue.boolValue
                isNeedUpdateDevice = true
            }
            if let local = dict[kIsLocal] as? NSNumber {
                currentScene.isLocalBLE = local.boolValue
                isNeedUpdateDevice = true
            }
            
            if let isWifi = dict[kIsWifi] as? NSNumber {
                currentScene.isWifi = isWifi.boolValue
                isNeedUpdateDevice = true
            }
            
            if let sceneInfo = (dict[kScene] as? String)?.components(separatedBy: "|"), sceneInfo.count >= 5 {
                currentScene.stickyOnTop = Bool(sceneInfo[2]) ?? false
                currentScene.posIndex = Int((sceneInfo[3])) ?? 0
                currentScene.rooms = sceneInfo[4]
                currentScene.icon = Int((sceneInfo[1])) ?? 0
                currentScene.matchType = (sceneInfo[0]) == "2" ? TuyaSmartConditionMatchType.all : TuyaSmartConditionMatchType.any
                isNeedUpdateDevice = true
            }
            if dict.keys.contains(kpreconditions) {
                currentScene.preConditions.removeAll()
                if let precondition = dict[kpreconditions] as? Dictionary<String, String> {
                    let precon = TuyaSmartScenePreConditionModel()
                    precon.expr = precondition
                    precon.condType = "timeCheck"
                    currentScene.preConditions = [precon]
                }
                isNeedUpdateDevice = true
            }
            if dict.keys.contains(kactions) {
                currentScene.actions?.removeAll()
                if let arrayActions = dict[kactions] as? [Dictionary<String, Any>], arrayActions.count > 0 {
                    var allAction = [TuyaSmartSceneActionModel]()
                    for dictAction in arrayActions {
                        let action = TuyaSmartSceneActionModel()
                        action.entityId = dictAction[kEntityID] as? String ?? ""
                        action.executorProperty = dictAction[kexecutorProperty] as? Dictionary<String,Any>
                        if let groupID = dictAction[kgroupID] as? String, groupID.count > 0 {
                            action.pid = groupID
                        }
                        let status = (dictAction[kstate] as? NSNumber)?.intValue ?? 0
                        action.status = TYSceneActionStatus(rawValue: convertState(action.entityId, status)) ?? TYSceneActionStatus.success
                        action.actionExecutor = dictAction[kActionExecutor] as? String ?? ""
                        allAction.append(action)
                    }
                    currentScene.actions = allAction
                }
                isNeedUpdateDevice = true
            }
            if dict.keys.contains(kconditions) {
                currentScene.conditions?.removeAll()
                if let arrayConditions = dict[kconditions] as? [Dictionary<String, Any>], arrayConditions.count > 0 {
                    var conditions = [TuyaSmartSceneConditionModel]()
                    for dictCondition in arrayConditions {
                        let condition = TuyaSmartSceneConditionModel()
                        condition.entityType = TYConditionAutoType(rawValue: dictCondition[kEntityType] as? Int ?? 1) ?? .AutoTypeDevice
                        condition.entityId = dictCondition[kEntityID] as? String ?? ""
                        if let subID = dictCondition[ksubDeviceId] as? String {
                            condition.entitySubIds = subID
                        }
                        if let expr = dictCondition[kExpr] as? NSArray {
                            condition.expr = [expr]
                            condition.entitySubIds = (expr.firstObject as? String)?.replacingOccurrences(of: "$dp", with: "")
                        } else if let expr = dictCondition[kExpr] as? Dictionary<String, Any> {
                            condition.expr = [expr]
                        }
                        let status = (dictCondition[kstate] as? NSNumber)?.intValue ?? 0
                        condition.status = TYSceneConditionStatus(rawValue: convertState(condition.entityId, status)) ?? TYSceneConditionStatus.success
                        conditions.append(condition)
                    }
                    currentScene.conditions = conditions
                }
                isNeedUpdateDevice = true
            }
            DispatchQueue.main.dispatchMainIfNeeded  {
                AWSDataManager.shared.allScenes.removeAll { sceneRemoved in
                    return sceneRemoved.sceneId == currentScene.sceneId
                }
                AWSDataManager.shared.allScenes.append(currentScene)
            }
            
            if isNeedUpdateDevice {
                AWSDataManager.shared.notifyName(currentScene.sceneId)
            }
            return
        }
        let scene = TuyaSmartSceneModel()
        scene.sceneId = sceneID
        scene.pageIndex = pageIndex
        scene.isLocalBLE = dict[kIsLocal] as? Bool ?? false
        scene.isWifi = dict[kIsWifi] as? Bool ?? false
        scene.name = (dict[kname] as? String) ?? "Kịch bản"
        if let sceneInfo = (dict[kScene] as? String)?.components(separatedBy: "|"), sceneInfo.count >= 5 {
            scene.stickyOnTop = Bool(sceneInfo[2]) ?? false
            scene.posIndex = Int(sceneInfo[3]) ?? 0
            scene.rooms = sceneInfo[4]
            scene.icon = Int(sceneInfo[1]) ?? 0
            scene.matchType = (sceneInfo[0]) == "2" ? TuyaSmartConditionMatchType.all : TuyaSmartConditionMatchType.any
        }
        scene.enabled = dict[kstate] as? Bool ?? false
        scene.actions = [TuyaSmartSceneActionModel]()
        if let precondition = dict[kpreconditions] as? Dictionary<String, String> {
            let precon = TuyaSmartScenePreConditionModel()
            precon.expr = precondition
            precon.condType = "timeCheck"
            scene.preConditions = [precon]
        }
        scene.conditions = [TuyaSmartSceneConditionModel]()
        if let arrayActions = dict[kactions] as? [Dictionary<String, Any>], arrayActions.count > 0 {
            for dictAction in arrayActions {
                let action = TuyaSmartSceneActionModel()
                action.entityId = dictAction[kEntityID] as? String ?? ""
                action.executorProperty = dictAction[kexecutorProperty] as? Dictionary<String,Any>
                let status = (dictAction[kstate] as? NSNumber)?.intValue ?? 0
                action.status = TYSceneActionStatus(rawValue: convertState(action.entityId, status)) ?? TYSceneActionStatus.success
                action.actionExecutor = dictAction[kActionExecutor] as? String ?? ""
                if let groupID = dictAction[kgroupID] as? String, groupID.count > 0 {
                    action.pid = groupID
                }
                scene.actions.append(action)
            }
        }
        if let arrayConditions = dict[kconditions] as? [Dictionary<String, Any>], arrayConditions.count > 0 {
            for dictCondition in arrayConditions {
                let condition = TuyaSmartSceneConditionModel()
                condition.entityId = dictCondition[kEntityID] as? String ?? ""
                condition.entityType = TYConditionAutoType(rawValue: dictCondition[kEntityType] as? Int ?? 1) ?? .AutoTypeDevice
                if let subID = dictCondition[ksubDeviceId] as? String {
                    condition.entitySubIds = subID
                }
                if let expr = dictCondition[kExpr] as? NSArray {
                    condition.expr = [expr]
                    condition.entitySubIds = (expr.firstObject as? String)?.replacingOccurrences(of: "$dp", with: "")
                } else if let expr = dictCondition[kExpr] as? Dictionary<String, Any> {
                    condition.expr = [expr]
                }
                let status = (dictCondition[kstate] as? NSNumber)?.intValue ?? 0
                condition.status = TYSceneConditionStatus(rawValue: convertState(condition.entityId, status)) ?? TYSceneConditionStatus.success
                scene.conditions.append(condition)
            }
        }
        if scene.actions.count == 0 {
            return
        }
        DispatchQueue.main.dispatchMainIfNeeded {
            AWSDataManager.shared.allScenes.removeAll { sceneRemoved in
                return sceneRemoved.sceneId == sceneID
            }
            AWSDataManager.shared.allScenes.append(scene)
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
    
    func notifyName(_ name: String, _ object: Any? = nil) {
        DispatchQueue.main.dispatchMainIfNeeded {
            NotificationCenter.default.post(name: NSNotification.Name(name), object: object)
        }
    }
    
    func addHome(_ name: String, _ homeID: Int64, _ awsHomeID: Int64, _ isDemo: Bool) {
        resetData()
        showLoading()
        let homeModel = HomeModel()
        homeModel.typeHome = isDemo ? .DEMO_ACCOUNT : .NORMAL
        homeModel.name = name
        homeModel.homeId = homeID
        homeModel.awsHomeID = awsHomeID
        DataManager.shared.homeID = homeID
        DataManager.shared.awsHomeID = awsHomeID
        self.registerSubscriptions()
        DataManager.shared.listHomes.append(homeModel)
        updateAWSHomeInfo()
        self.createAccount (awsHomeID) { message in
            dismissLoading()
            if message == nil {
                if isDemo {
                    AWSDataManager.shared.addAndUpdateScene(isUpdate: false, scene: self.createDemoScene(true))
                    AWSDataManager.shared.addAndUpdateScene(isUpdate: false, scene: self.createDemoScene(false))
                }
                let roomModel = RoomHomegyModel()
                roomModel.roomID = AWSDataManager.shared.homeSubscribed
                roomModel.listWallInfos = [roomModel.roomID]
                roomModel.typeRoom = .FLOOR
                roomModel.pageIndex = self.currentPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue]
                AWSDataManager.shared.allRooms.append(roomModel)
                
                let wallModel = WallHomegyModel()
                wallModel.wallID =  roomModel.roomID
                wallModel.pageIndex = self.currentPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue]
                AWSDataManager.shared.allWalls.append(wallModel)
                var dictInfo = Dictionary<String, Any>()
                dictInfo[kPageIndex] = self.currentPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue]
                dictInfo["w_\(roomModel.roomID)"] = [:]
                dictInfo["r_\(roomModel.roomID)"] = "\(roomModel.typeRoom.rawValue)|\(roomModel.name)|\(roomModel.listWallInfos.joined(separator: "|"))"
                AWSDataManager.shared.publishMessage(dictInfo, isSendToHC: false, topic: self.getTopic(.ROOMWALL, self.currentPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue]), {  dataNew in
                    
                })
                AWSDataManager.shared.notifyName("reloadHomeInfo")
            }
        }
    }
    
    func getDataShadow (_ name: String) {
        
    }
    
    func getTopic(_ typeTopic: TYPE_PAGE_SIZE,_ pageIndex: Int) -> String {
        if typeTopic == .ROOMWALL {
            return "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/r_\(pageIndex)/update"
        } else if typeTopic == .DEVICE {
            return "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/d_\(pageIndex)/update"
        } else if typeTopic == .SCENE {
            return "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/s_\(pageIndex)/update"
        } else if typeTopic == .GROUP {
            return "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/g_\(pageIndex)/update"
        }
        return "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/\(kAccountInfo)/update"
    }
    
    func getInfoTopic(_ topic: String) -> (TYPE_PAGE_SIZE, Int) {
        if topic.contains("\(homeSubscribed)/") {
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
    
    func createDemoScene (_ isGoHome: Bool) -> TuyaSmartSceneModel {
        let value = isGoHome ? "true" : "false"
        let scene = TuyaSmartSceneModel()
        scene.sceneId = isGoHome ? "sceneIDDemo1" : "sceneIDDemo2"
        scene.icon = !isGoHome ? 2 : 3
        scene.enabled = true
        scene.name = isGoHome ? "Về nhà" : "Ra khỏi nhà"
        scene.posIndex = isGoHome ? 0 : 1
        scene.rooms = "0"
        scene.stickyOnTop = true
        let executors = "{\n  \"1\" : \(value)\n}|{\n  \"1\" : \(value)\n}|{\n  \"2\" : \(value)\n}|{\n  \"1\" : \(value)\n}|{\n  \"2\" : \(value)\n}|{\n  \"3\" : \(value)\n}|{\n  \"1\" : \(value)\n}|{\n  \"2\" : \(value)\n}|{\n  \"3\" : \(value)\n}|{\n  \"4\" : \(value)\n}|{\n  \"\" : \(value)\n}".components(separatedBy: "|")
        let entities = "demoswitch0kk8jpgptphwqodtk|demoswitch1jyzfmy2ua7efmt54|demoswitch1jyzfmy2ua7efmt54|demoswitch2ypiuzogrmvcyfuu1|demoswitch2ypiuzogrmvcyfuu1|demoswitch2ypiuzogrmvcyfuu1|demoswitch5znumyo6fnij6pmtf|demoswitch5znumyo6fnij6pmtf|demoswitch5znumyo6fnij6pmtf|demoswitch5znumyo6fnij6pmtf|demoswitch7znumyo6fnij6pmtf".components(separatedBy: "|")
        let actions = "dpIssue|dpIssue|dpIssue|dpIssue|dpIssue|dpIssue|dpIssue|dpIssue|dpIssue|dpIssue|dpIssue".components(separatedBy: "|")
        var listActions = [TuyaSmartSceneActionModel]()
        for i in 0..<executors.count {
            let action = TuyaSmartSceneActionModel()
            action.entityId = entities[i]
            action.executorProperty = convertStringToDict(executors[i])
            action.actionExecutor = actions[i]
            listActions.append(action)
        }
        scene.actions = listActions
        return scene
    }
    
    func messageRoleReceived(payload: Data) {
        let payloadDictionary = jsonDataToDict(jsonData: payload)
        print("messageRoleReceived received: \(payloadDictionary)")
        if let state = payloadDictionary[kstate] as? Dictionary<String, Any>, let reported = state["reported"] as? Dictionary<String, Any> {
            if let _ = reported[kRole] {
                AWSDataManager.shared.roleAgency = 1
            }
        }
    }
    
    func messageSettingAppReceived(payload: Data) {
        let payloadDictionary = jsonDataToDict(jsonData: payload)
        print("messageRoleReceived received: \(payloadDictionary)")
        if let state = payloadDictionary[kstate] as? Dictionary<String, Any>, let reported = state["reported"] as? Dictionary<String, Any> {
            if let firmInfo = reported["firm"] as? Dictionary<String, String>{
                self.dictCurrentFirm = firmInfo
            } else if let nameInfo = reported["name"] as? Dictionary<String, String>{
                self.dictNameDevices = nameInfo
            }
        }
    }
    
    func messageSettingReceived(payload: Data) {
        let payloadDictionary = jsonDataToDict(jsonData: payload)
        print("messageSettingReceived received: \(payloadDictionary)")
        if let state = payloadDictionary[kstate] as? Dictionary<String, Any>, let reported = state["reported"] as? Dictionary<String, Any> {
            if let listHomeInfo = reported[kListHomes] as? Dictionary<String, Any> {
                let allKeys = listHomeInfo.keys
                for key in allKeys {
                    if let dict = listHomeInfo[key] as? Dictionary<String, Any> {
                        parseHome(homeID: key, dict: dict)
                    }
                }
                updateAWSHomeInfo()
                if let userName = AWSMobileClient.default().username {
                    let user = removeSpecialChars(text:userName)
                    AWSIoTDataManager(forKey: "kDataManager").publishString(self.messageGetData (), onTopic: "$aws/things/sharehome/shadow/name/\(user)/delete", qoS: .messageDeliveryAttemptedAtLeastOnce) {
                        UserDefaults.group.removeObject(forKey: "\(UserDefaults.group.object(forKey: "usernameWidget") ?? "")_HomeIDWidget")
                        UserDefaults.group.removeObject(forKey: "\(UserDefaults.group.object(forKey: "usernameWidget") ?? "")_AWSHomeIDWidget")
                        self.notifyName("reloadAccountInfo")
                    }
                    return
                }
                notifyName("reloadAccountInfo")
            }
        }
    }
    
    func unsubsribeHome(_ isUnsubUserAccount: Bool = true) {
        let dataManager = AWSIoTDataManager(forKey: "kDataManager")
        dataManager.unsubscribeTopic("$aws/things/\(homeSubscribed)/shadow/name/+/get/accepted")
        dataManager.unsubscribeTopic("$aws/things/\(homeSubscribed)/shadow/name/+/update/rejected")
        dataManager.unsubscribeTopic("$aws/things/\(homeSubscribed)/shadow/name/+/update/accepted")
        dataManager.unsubscribeTopic("$aws/things/\(homeSubscribed)/shadow/name/notify")
    }
    
    func registerSubscriptions() {
        if DataManager.shared.typeHome == .DEMO {
            //            if let filepath = Bundle.main.path(forResource: "demo", ofType: "txt") {
            //                do {
            //                    let contents = try String(contentsOfFile: filepath)
            //                    //                    messageGetCurrentStateReceived(mqttClient: <#T##Any#>, topic: <#T##String#>, payload: <#T##Data#>)
            //                } catch {
            //                    // contents could not be loaded
            //                }
            //            }
        } else {
            let dataManager = AWSIoTDataManager(forKey: "kDataManager")
            if isChangeAccount, let userName = AWSMobileClient.default().username {
                isChangeAccount = false
                let user = removeSpecialChars(text:userName)
                dataManager.subscribe(toTopic: "$aws/things/sharehome/shadow/name/\(user)/update/accepted",
                                      qoS: .messageDeliveryAttemptedAtLeastOnce,  // Set according to use case
                                      messageCallback: messageSettingReceived(payload:))
                dataManager.subscribe(toTopic: "$aws/things/sharehome/shadow/name/\(user)/get/accepted",
                                      qoS: .messageDeliveryAttemptedAtLeastOnce,  // Set according to use case
                                      messageCallback: messageSettingReceived(payload:)) {
                    dataManager.publishString(self.messageGetData (), onTopic: "$aws/things/sharehome/shadow/name/\(user)/get", qoS: .messageDeliveryAttemptedAtLeastOnce)
                }
            }
            if !isSubSetting {
                isSubSetting = true
                dataManager.subscribe(toTopic: "$aws/things/agency2022/shadow/name/Setting/get/accepted",
                                      qoS: .messageDeliveryAttemptedAtLeastOnce,  // Set according to use case
                                      messageCallback: messageSettingAppReceived) {
                    dataManager.publishString(self.messageGetData (), onTopic: "$aws/things/agency2022/shadow/name/Setting/get", qoS: .messageDeliveryAttemptedAtLeastOnce)
                }
                
                dataManager.subscribe(toTopic: "$aws/things/sytest/shadow/name/namedevice/get/accepted",
                                      qoS: .messageDeliveryAttemptedAtLeastOnce,  // Set according to use case
                                      messageCallback: messageSettingAppReceived) {
                    dataManager.publishString(self.messageGetData (), onTopic: "$aws/things/sytest/shadow/name/namedevice/get", qoS: .messageDeliveryAttemptedAtLeastOnce)
                }
            }
            if roleAgency == -1 {
                let uuid = getClientID()
                roleAgency = 0
                dataManager.subscribe(toTopic: "$aws/things/agency2022/shadow/name/\(uuid)/get/accepted",
                                      qoS: .messageDeliveryAttemptedAtLeastOnce,  // Set according to use case
                                      messageCallback: messageRoleReceived) {
                    dataManager.publishString(self.messageGetData (), onTopic: "$aws/things/agency2022/shadow/name/\(uuid)/get", qoS: .messageDeliveryAttemptedAtLeastOnce)
                }
            }
            if DataManager.shared.awsHomeID != -1, "\(homeSubscribed)" != "\(DataManager.shared.awsHomeID)" {
                if homeSubscribed.count > 0 {
                    unsubsribeHome(false)
                }
                AWSDataManager.shared.homeSubscribed = "\(DataManager.shared.awsHomeID)"
                currentPages = [1,1,1,1]
                currentSizePages = [[1],[1],[1],[1]]
                dataManager.subscribe(toTopic: "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/notify",
                                      qoS: .messageDeliveryAttemptedAtLeastOnce,  // Set according to use case
                                      extendedCallback: messageReceived)
                dataManager.subscribe(toTopic: "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/+/update/accepted",
                                      qoS: .messageDeliveryAttemptedAtLeastOnce,  // Set according to use case
                                      extendedCallback: messageReceived)
                dataManager.subscribe(toTopic: "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/+/update/rejected",
                                      qoS: .messageDeliveryAttemptedAtLeastOnce,  // Set according to use case
                                      extendedCallback: messageRejected)
                dataManager.subscribe(toTopic: "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/+/get/accepted",
                                      qoS: .messageDeliveryAttemptedAtLeastOnce,  // Set according to use case
                                      extendedCallback: messageGetCurrentStateReceived) {
                    let arrayTopic = ["d_","r_","s_","g_"]
                    dataManager.publishString(AWSDataManager.shared.messageGetData(), onTopic: "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/\(kAccountInfo)/get", qoS: .messageDeliveryAttemptedAtLeastOnce)
                    for i in 0..<(TYPE_PAGE_SIZE.GROUP.rawValue + 1) {
                        if AWSDataManager.shared.currentPages[i] > 0 {
                            for j in 0..<AWSDataManager.shared.currentPages[i] {
                                dataManager.publishString(AWSDataManager.shared.messageGetData(), onTopic: "$aws/things/\(DataManager.shared.awsHomeID)/shadow/name/\(arrayTopic[i])\(j+1)/get", qoS: .messageDeliveryAttemptedAtLeastOnce)
                            }
                        }
                    }
                }
            }
        }
    }
    
    func parseJsonDict(jsonData: Data?) -> Dictionary <String, Dictionary <String, String>> {
        // Converts data to dictionary or nil if error
        guard let jsonData = jsonData, jsonData.count > 0 else {
            return [:]
        }
        do {
            let jsonDict = try JSONSerialization.jsonObject(with: jsonData, options: [])
            let convertedDict = jsonDict as? Dictionary <String, Dictionary <String, String>>
            return convertedDict ?? [:]
        } catch {
            // Couldn't get JSON
            print(error.localizedDescription)
            return [:]
        }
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
    
    func addNewWall(_ wall: WallHomegyModel, _ room: RoomHomegyModel) {
        var dictRoomWallInfo = Dictionary<String, Any>()
        dictRoomWallInfo["w_\(wall.wallID)"] = [:]
        dictRoomWallInfo["r_\(room.roomID)"] = "\(room.typeRoom.rawValue)|\(room.name)|\(room.listWallInfos.joined(separator: "|"))"
        AWSDataManager.shared.publishMessage(dictRoomWallInfo, isSendToHC: false, topic: getTopic(.ROOMWALL, wall.pageIndex))
    }
    
    func addNewRoom(_ room: RoomHomegyModel, toWall: WallHomegyModel?) {
        toWall?.listRoomInfos.append(room)
        room.pageIndex = self.currentPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue]
        var dictRoomWallInfo = Dictionary<String, Any>()
        if let wall = toWall {
            if room.typeRoom == .NORMAL {
                let wallModel = WallHomegyModel()
                wallModel.wallID = room.roomID
                wallModel.pageIndex = self.currentPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue]
                room.listWallInfos = [wallModel.wallID]
                AWSDataManager.shared.allWalls.append(wallModel)
                dictRoomWallInfo["w_\(wall.wallID)"] = ["r_\(room.roomID)": "\(TYPE_ROOM.NORMAL.rawValue)|\(convertPosToString([room.position]))"]
                dictRoomWallInfo["r_\(room.roomID)"] = "\(room.typeRoom.rawValue)|\(room.name)|\(wallModel.wallID)"
                dictRoomWallInfo["w_\(wallModel.wallID)"] = [:]
            } else {
                dictRoomWallInfo["w_\(wall.wallID)"] = ["r_\(room.roomID)": "\(room.typeRoom.rawValue)|\(convertPosToString([room.position]))"]
                
            }
        } else {
            let wallModel = WallHomegyModel()
            wallModel.wallID = room.roomID
            AWSDataManager.shared.allWalls.append(wallModel)
            room.listWallInfos = [wallModel.wallID]
            dictRoomWallInfo["w_\(wallModel.wallID)"] = [:]
            dictRoomWallInfo["r_\(room.roomID)"] = "\(room.typeRoom.rawValue)|\(room.name)|\(wallModel.wallID)"
        }
        AWSDataManager.shared.allRooms.removeAll { roomRemoved in
            return roomRemoved.roomID == room.roomID
        }
        AWSDataManager.shared.allRooms.append(room)
        AWSDataManager.shared.publishMessage(dictRoomWallInfo, isSendToHC: false, topic: getTopic(.ROOMWALL, room.pageIndex))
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
    
    func removeRoom(_ room: RoomHomegyModel, fromWall: WallHomegyModel?, _ allWallsCopy: [WallHomegyModel], _ allRoomsCopy: [RoomHomegyModel]) {
        var dictAllWallRemoved = Dictionary<String, Any>()
        if let fromWall = fromWall {
            fromWall.listRoomInfos.removeAll { roomRemoved in
                return room.roomID == roomRemoved.roomID
            }
            if room.typeRoom == .NORMAL {
                if let roomRemoved = allRoomsCopy.first(where: { roomFilter in
                    return roomFilter.roomID == room.roomID
                }) {
                    for wallID in roomRemoved.listWallInfos {
                        if allWallsCopy.count > 0 {
                            for wall in allWallsCopy {
                                if wall.wallID == wallID, wall.listRoomInfos.count > 0 {
                                    for roomTemp in wall.listRoomInfos {
                                        if roomTemp.typeRoom == .NORMAL {
                                            removeRoom(roomTemp, fromWall: wall, allWallsCopy,allRoomsCopy)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                AWSDataManager.shared.allRooms.removeAll { roomRemoved in
                    return room.roomID == roomRemoved.roomID
                }
                AWSDataManager.shared.allWalls.removeAll { wallRemoved in
                    return wallRemoved.wallID == room.roomID
                }
                dictAllWallRemoved["w_\(fromWall.wallID)"] = ["r_\(room.roomID)":NSNull()]
                removeImage(room.roomID)
                if room.listWallInfos.count > 0 {
                    for wallRemoved in room.listWallInfos {
                        dictAllWallRemoved["w_\(wallRemoved)"] = NSNull()
                        removeImage(wallRemoved)
                    }
                }
                dictAllWallRemoved["r_\(room.roomID)"] = NSNull()
                dictAllWallRemoved["w_\(room.roomID)"] = NSNull()
            } else {
                dictAllWallRemoved["w_\(fromWall.wallID)"] = ["r_\(room.roomID)":NSNull()]
            }
            
        } else {
            if let roomRemoved = allRoomsCopy.first(where: { roomFilter in
                return roomFilter.roomID == room.roomID
            }) {
                for wallID in roomRemoved.listWallInfos {
                    if allWallsCopy.count > 0 {
                        for wall in allWallsCopy {
                            if wall.wallID == wallID, wall.listRoomInfos.count > 0 {
                                for roomTemp in wall.listRoomInfos {
                                    if roomTemp.typeRoom == .NORMAL {
                                        removeRoom(roomTemp, fromWall: wall, allWallsCopy,allRoomsCopy)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            AWSDataManager.shared.allRooms.removeAll { roomRemoved in
                return room.roomID == roomRemoved.roomID
            }
            AWSDataManager.shared.allWalls.removeAll { wallRemoved in
                return wallRemoved.wallID == room.roomID
            }
            dictAllWallRemoved["w_\(room.roomID)"] = NSNull()
            dictAllWallRemoved["r_\(room.roomID)"] = NSNull()
            removeImage(room.roomID)
        }
        if allWallsCopy.count > 0 {
            for wall in allWalls {
                if wall.listRoomInfos.count > 0 {
                    for roomRemoved in wall.listRoomInfos {
                        if roomRemoved.roomID == room.roomID {
                            dictAllWallRemoved["w_\(wall.wallID)"] = ["r_\(roomRemoved.roomID)":NSNull()]
                        }
                    }
                }
            }
        }
        print("dictAllWallRemoved ... \(dictAllWallRemoved)")
        AWSDataManager.shared.publishMessage(dictAllWallRemoved, isSendToHC: false, topic: getTopic(.ROOMWALL, room.pageIndex))
    }
    
    func updateNameRoom(_ room: RoomHomegyModel) {
        if let currentRoom = AWSDataManager.shared.allRooms.first(where: { roomFilter in
            return roomFilter.roomID == room.roomID
        }) {
            
            AWSDataManager.shared.publishMessage(["r_\(currentRoom.roomID)": "\(currentRoom.typeRoom.rawValue)|\(room.name)|\(currentRoom.listWallInfos.joined(separator: "|"))"], isSendToHC: false, topic: getTopic(.ROOMWALL, room.pageIndex))
        }
    }
    
    func updatePosRoom(_ room: RoomHomegyModel, fromWall: WallHomegyModel) {
        AWSDataManager.shared.publishMessage(["w_\(fromWall.wallID)":["r_\(room.roomID)": "\(room.typeRoom.rawValue)|\(convertPosToString([room.position]))"]], isSendToHC: false, topic: getTopic(.ROOMWALL, room.pageIndex))
    }
    
    func updatePositionDevice (_ device: DeviceHomegyModel, wall: WallHomegyModel, typePos: String) {
        var dictPos = Dictionary<String, Any>()
        if typePos == kpos {
            dictPos[kpos] = convertPosToString([device.position])
        } else if typePos == kposCorner {
            dictPos[kposCorner] = convertPosToString(device.positionCorner)
        } else {
            dictPos[kposMask] = convertPosToString(device.positionMask)
        }
        AWSDataManager.shared.publishMessage(["w_\(wall.wallID)": ["d_\(device.deviceModelID)": dictPos]], isSendToHC: false, topic: getTopic(.ROOMWALL, wall.pageIndex))
    }
    
    func removeDevice (_ device: DeviceHomegyModel, wall: WallHomegyModel) {
        wall.listDeviceInfos.removeAll { deviceRemoved in
            return isSameDevice(device, deviceRemoved)
        }
        AWSDataManager.shared.publishMessage(["w_\(wall.wallID)":["d_\(device.deviceModelID)":NSNull()]], isSendToHC: false, topic: getTopic(.ROOMWALL, wall.pageIndex))
    }
    
    func connectMqttLocal(_ currentHost: String? = nil) {
        let host: String = currentHost ?? "192.168.12.1"
        if currentLocalHostIP != host {
            mqttLocal?.disconnect()
            currentLocalHostIP = ""
            let uuid = AWSDataManager.shared.getClientID()
            let clientID = "ios_\(uuid)"
            mqttLocal = CocoaMQTT(clientID: clientID, host: host, port: 1883)
            //        mqttLocal.logLevel = .debug
            mqttLocal.username = "MqttLocalHomegy"
            mqttLocal.password = "Homegysmart"
            mqttLocal.willMessage = CocoaMQTTMessage(topic: "/will", string: "dieout")
            mqttLocal.keepAlive = 60
            mqttLocal.delegate = self
            mqttLocal.autoReconnect = true
            if mqttLocal.connect() {
                print("MQTT Local to \(host)")
//                currentLocalHostIP = host
                //            mqttLocal.subscribe(TOPIC_LOCAL)
            } else {
                print("MQTT Local not connect")
                currentLocalHostIP = ""
            }
        } else {
            print("MQTT Local Connected \(currentLocalHostIP)")
        }
    }
    
    func showToastConfirm (typeInt: Int) {
        let arrayAPI:[API_TYPE_GW] = [ .UPDATE_DEVICE,.DIM_SWITCH, .LOCK_KIDS, .LOCK_AGENCY]
        for api in arrayAPI {
            if api.rawValue == typeInt {
                showToastError(nil, "Cập nhật dữ liệu thành công!")
            }
        }
    }
    
    @objc func timeoutPublishMessage () {
        AWSDataManager.isSendResponse = true
    }
    
    func publishMessageReport(_ message: Dictionary<String, Any>, isReport: Bool, isSendToHC: Bool = false , topic: String? = nil, _ completed: ((Any?) -> ())? = nil) {
        var currentTopic = topic ?? "$aws/things/\(homeSubscribed)/shadow/name/\(kAccountInfo)/update"
        var dictInfo = message
        var isControlLocal = false
        var typeInt = -1
        if let type = message[ktype] as? NSNumber {
            typeInt = type.intValue
            //            if typeInt != API_TYPE_GW.PING.rawValue, isSendToHC, isHasHC, hcOffline {
            //                showToastError(nil,"Không thể kết nối tới bộ điều khiển trung tâm, vui lòng kiểm tra lại!")
            //                return
            //            }
            isControlLocal = (API_TYPE_GW.CONTROL_GROUP.rawValue == typeInt || API_TYPE_GW.CONTROL_DEVICE.rawValue == typeInt || API_TYPE_GW.FEEDBACK_GATEWAY.rawValue == typeInt || API_TYPE_GW.CONTROL_SCENE.rawValue == typeInt)
            if isControlLocal, isSendToHC {
                if AWSDataManager.isSendResponse {
                    self.perform(#selector(timeoutPublishMessage), with: nil, afterDelay: 0.25)
                    AWSDataManager.isSendResponse = false
                } else {
                    dismissLoading()
                    return
                }
            } else {
                AWSDataManager.isSendResponse = true
            }
            if let topic = topic {
                if API_TYPE_GW.ADD_DEVICE.rawValue == typeInt || API_TYPE_GW.ADD_SCENE.rawValue == typeInt
                    || API_TYPE_GW.UPDATE_SCENE.rawValue == typeInt || API_TYPE_GW.UPDATE_DEVICE.rawValue == typeInt
                    || API_TYPE_GW.UPDATE_GROUP.rawValue == typeInt || API_TYPE_GW.ADD_GROUP.rawValue == typeInt
                    || API_TYPE_GW.UPDATE_GROUP_LINK.rawValue == typeInt || API_TYPE_GW.ADD_GROUP_LINK.rawValue == typeInt{
                    dictInfo[kPageIndex] = getInfoTopic(topic).1
                }
            }
            if isTopicUpdated(typeInt) {
                dictTooLarge.updateValue(message, forKey: currentTopic)
            }
        } else {
            AWSDataManager.isSendResponse = true
        }
        
        if (!isReport || isControlLocal) && isSendToHC {
            currentTopic = "$aws/things/\(homeSubscribed)/shadow/name/notify"
            NSLog("PING....")
        }
        dictInfo[ksenderId] = getClientID()
        dictInfo[ksender] = (self.connectAWS != .connected && self.currentLocalHostIP.count != 0 && isControlLocal) ? SENDER_APP_VIA_LOCAL_HC : (isSendToHC ? SENDER_APP_VIA_CLOUD_HC : SENDER_APP_VIA_CLOUD)
        //        if dictInfo.keys.contains(ktype) {
        //            let currentType = dictInfo[ktype] as? NSNumber
        //            dictInfo.removeValue(forKey: ktype)
        //            dictInfo[ktype] = "\(currentType?.stringValue ?? "0")"
        //        }
        let dictionary = isReport ?  [kstate: ["reported":dictInfo]] : dictInfo
        if let theJSONData = try? JSONSerialization.data(
            withJSONObject: dictionary,
            options: []), let theJSONText = String(data: theJSONData,
                                                   encoding: .utf8) {
            print("\(currentTopic) - \(theJSONText)")
            if self.connectAWS == .connected {
                let dataManager = AWSIoTDataManager(forKey: "kDataManager")
                dataManager.publishString(theJSONText, onTopic: currentTopic, qoS: .messageDeliveryAttemptedAtLeastOnce) {
                    DispatchQueue.main.dispatchMainIfNeeded {
                        self.showToastConfirm(typeInt: typeInt)
                        completed?(nil)
                    }
                }
            } else if self.currentLocalHostIP.count != 0, (isControlLocal || !isReport) {
                mqttLocal.publish(TOPIC_LOCAL_CONTROL, withString: theJSONText)
            } else {
                if !isReport {
                    showToastError(nil, "Mất kết nối tới máy chủ, vui lòng kiểm tra lại kết nối mạng!")
                } else {
                    showToastError(nil, "Cập nhật dữ liệu lỗi, vui lòng kiểm tra lại kết nối mạng!")
                }
            }
        }
    }
    
    func getSizeDict (_ dict: Dictionary<String, Any>) -> Int {
        if let theJSONData = try? JSONSerialization.data(
            withJSONObject: dict,
            options: []) {
            return theJSONData.count
        }
        return 1
    }
    func publishMessage(_ message: Dictionary<String, Any>, isSendToHC: Bool = true , topic: String? = nil, _ completed: ((Any?) -> ())? = nil) {
        publishMessageReport(message, isReport: true, isSendToHC: isSendToHC, topic: topic, completed)
    }
    
    func removeRTSPCam(_ cam: CameraRTSPModel) {
        AWSDataManager.shared.allRTSPCameras.removeAll { cameraRemoved in
            return cam.id == cameraRemoved.id
        }
        AWSDataManager.shared.publishMessage([kLinkRTSP:[cam.id: NSNull()]])
    }
    
    private func messageGetData () -> String {
        return ""
//        let dict = [kstate: ["reported":"data"]]
//        return convertJsonString(dict) ?? ""
    }
    
    func removeAWSHome(_ homeModel: HomeModel) {
        showAlertView("Xác nhận", "Bạn muốn xoá nhà \(homeModel.name)? (Tất cả thiết bị sẽ bị xoá khỏi nhà, bạn sẽ phải cài đặt lại từ đầu!)", ["Đồng ý"], "Huỷ bỏ", .alert) { index in
            if index != -1 {
                showLoading(true)
                DataManager.shared.listHomes.removeAll { homeRemoved in
                    return homeRemoved.awsHomeID == homeModel.awsHomeID
                }
                if AWSDataManager.shared.allWalls.count > 0 {
                    for wall in AWSDataManager.shared.allWalls {
                        removeImage(wall.wallID, homeModel.awsHomeID)
                    }
                }
                let iotAWS = AWSIoT(forKey: "kAWSIoT")
                let thingName = "\(homeModel.awsHomeID)"
                if let thing = AWSIoTDeleteThingRequest() {
                    thing.thingName = thingName
                    iotAWS.deleteThing(thing)
                }
                self.updateAWSHomeInfo() { isSuccess in
                    if isSuccess {
                        if let home = TuyaSmartHome(homeId: homeModel.homeId) {
                            home.dismiss(success: {
                                UserDefaults.group.removeObject(forKey: "\(UserDefaults.group.object(forKey: "usernameWidget") ?? "")_HomeIDWidget")
                                UserDefaults.group.removeObject(forKey: "\(UserDefaults.group.object(forKey: "usernameWidget") ?? "")_AWSHomeIDWidget")
                                
                                showToastError(nil, "Xoá nhà \(homeModel.name) thành công. Vui lòng đăng nhập lại!")
                                appDelegate()?.sessionInvalid()
                            }, failure: { error in
                                appDelegate()?.sessionInvalid()
                            })
                        } else {
                            UserDefaults.group.removeObject(forKey: "\(UserDefaults.group.object(forKey: "usernameWidget") ?? "")_HomeIDWidget")
                            UserDefaults.group.removeObject(forKey: "\(UserDefaults.group.object(forKey: "usernameWidget") ?? "")_AWSHomeIDWidget")
                            showToastError(nil, "Xoá nhà \(homeModel.name) thành công. Vui lòng đăng nhập lại!")
                            appDelegate()?.sessionInvalid()
                        }
                    } else {
                        showToastError(nil, "Xoá nhà \(homeModel.name) thất bại. Vui lòng đăng nhập lại!")
                    }
                }
                self.unsubsribeHome(false)
            }
        }
    }
    
    func shareHome (isRemoved: Bool, toAccount: String, _ completed: @escaping ((Bool)->())) {
        if let currentHome = DataManager.shared.currentHome {
            AWSDataManager.shared.publishMessage([kListHomes : ["\(DataManager.shared.awsHomeID)": [khomeid: DataManager.shared.homeID, kname:currentHome.name, kstate: true, ktype: "\(currentHome.typeHome.rawValue)"]] , ktype : API_TYPE_GW.SHARE_HOME.rawValue], isSendToHC: false, topic: "$aws/things/sharehome/shadow/name/\(removeSpecialChars(text: toAccount))/update") { data in
                if !isRemoved {
                    completed(data == nil)
                }
            }
        }
        if isRemoved {
            DataManager.shared.listHomes.removeAll { homeRemoved in
                return homeRemoved.awsHomeID == DataManager.shared.awsHomeID
            }
            AWSDataManager.shared.publishMessage(["share_\(removeSpecialChars(text: toAccount))" : NSNull()])
            self.updateAWSHomeInfo(completed)
        }
    }
    
    func setupHomeHC  (_ gateway: GatewayBLEModel, _ userName: String, _ pass: String, _ isChangeWifi: Bool) -> Bool {
        if self.currentLocalHostIP.count != 0 {
            var dictInfoMessage = Dictionary<String, Any>()
            if !isChangeWifi {
                var dictInfo = Dictionary<String, Any>()
                dictInfo[kappkey] = gateway.appkey
                dictInfo[kivIndex] = gateway.ivIndex
                dictInfo[kappkeyIndex] = gateway.appkeyIndex
                dictInfo[knetkey] = gateway.netkey
                dictInfo[knetkeyIndex] = gateway.netkeyIndex
                dictInfo[kdeviceKey] = gateway.deviceKey
                dictInfo[kdeviceGW2Key] = gateway.deviceGW2Key
                dictInfo[kstate] = gateway.state
                dictInfo[kisMaster] = gateway.isMaster
                dictInfo[kname] = gateway.name
                dictInfo[kNameWifi] = userName
                dictInfo[kgateway1] = gateway.address
                dictInfo[kgateway2] = gateway.secondAddress
                dictInfoMessage[kGateWay] = dictInfo
            }
            dictInfoMessage["wifi_info"] = ["ssid": userName,"pass": pass]
            dictInfoMessage["home_info"] = ["home_id" : "\(DataManager.shared.homeID)", "account_id" : "\(DataManager.shared.awsHomeID)"]
            dictInfoMessage[ksender] = SENDER_APP_VIA_LOCAL_HC
            dictInfoMessage[ktype] = isChangeWifi ? TYPE_APP_SEND_CHANGE_INFO_WIFI : TYPE_APP_SEND_INFO_INIT
            if let theJSONData = try? JSONSerialization.data(
                withJSONObject: dictInfoMessage,
                options: []), let theJSONText = String(data: theJSONData,
                                                       encoding: .utf8) {
                mqttLocal.publish(TOPIC_LOCAL, withString: theJSONText)
                return true
            }
        } else {
            showToastError(nil, "Vui lòng đăng nhập vào mạng Wifi có tên Homegy_HC để cài đặt!")
        }
        return false
    }
    
    func addGateWay (_ name: String? = nil) {
        var isMaster: Bool = true
        var indexKey: Int = 0
        if AWSDataManager.shared.listGateWay.count > 0 {
            isMaster = false
            for gateway in listGateWay {
                let appkeyIndex = Int(gateway.appkeyIndex) ?? 0
                if indexKey > appkeyIndex {
                    indexKey = appkeyIndex
                }
            }
            indexKey += 1
        }
        let gateWayAddress = stringAddress(UInt16(10 + 2 * indexKey))
        var dictInfo = Dictionary<String, Any>()
        let randomDeviceKey = randomString(length:31)
        dictInfo[kappkey] = randomString(length:32)
        dictInfo[kivIndex] = "00000000"
        dictInfo[kappkeyIndex] = String(format: "%04d", indexKey)
        dictInfo[knetkey] = randomString(length:32)
        dictInfo[knetkeyIndex] = String(format: "%04d", indexKey)
        dictInfo[kdeviceKey] = "\(randomDeviceKey)1"
        dictInfo[kdeviceGW2Key] = "\(randomDeviceKey)2"
        dictInfo[kstate] = NSNumber(value: 0)
        dictInfo[kisMaster] = isMaster
        dictInfo[kIPLocal] = "192.168.12.1"
        dictInfo[kname] = name ?? "Bộ trung tâm \(isMaster ? "chính " : "phụ ")\(indexKey)"
        dictInfo[kgateway1] = gateWayAddress
        dictInfo[kgateway2] = stringAddress(UInt16(11 + 2 * indexKey))
        parseGateWay(gatewayAddress: gateWayAddress, dict: dictInfo)
        var dictSend: [String : Any] = [kGateWay : [gateWayAddress: dictInfo] , ktype : API_TYPE_GW.ADD_GATEWAY.rawValue]
        if isMaster {
            dictSend["\(kPageIndex)0"] = 1
        }
        AWSDataManager.shared.publishMessage(dictSend, isSendToHC: false, topic: nil)
    }
    
    func getHistoryDevice (deviceID: String, startDate: Int64 = 0, causeType: Int = -1, causeID: String = "" , eventType: Int = -1, endDate: Int64 = 0, limit: Int = 20, dpIDs: String) {
        /*
         Thông tin của từng lịch sử:
         time: Số milliseconds tính từ năm 01/01/1970
         eventType: Loại sự kiện của lịch sử:
         1: Điều khiển thiết bị
         2: Thiết bị online/offline (dpValue = 0: thiết bị offline, dpValue = 1: Thiết bị online)
         3: Thêm thiết bị
         4: Xoá thiết bị
         5: Khóa trẻ em (dpValue là index của hạt bị khóa (1, 2, 3, 4))
         6: Khóa hãng
         causeType: Nguyên nhân làm thay đổi sự kiện
         0: Người dùng bật tắt trực tiếp từ thiết bị
         1: Người dùng điều khiển từ app, trong trường hợp này causeId sẽ chứa senderId tác động
         2: Có nhóm đèn hoặc nhóm công tắc tác động, trong trường hợp này causeId sẽ chứa groupId tác động
         3: Có scene tác động, trong trường hợp này causeId sẽ chứa sceneId tác động
         causeId: chứa senderId, groupId hoặc sceneId tùy theo causeType
         */
        var dictInfo = Dictionary<String, Any>()
        dictInfo[kdeviceID] = deviceID
        dictInfo[kdpID] = dpIDs
        dictInfo[ktype] = API_TYPE_GW.GET_HISTORY_DEVICE_DP.rawValue
        dictInfo[kstart] = startDate * 1000
        if endDate != 0 {
            dictInfo[kend] = endDate * 1000
        }
        if causeType != -1 {
            dictInfo[kcauseType] = causeType
        }
        if causeID != "" {
            dictInfo[kcauseID] = causeID
        }
        if eventType != -1 {
            dictInfo[keventType] = eventType
        }
        dictInfo["limit"] = min(100, limit)
        AWSDataManager.shared.publishMessageReport(dictInfo, isReport: false, isSendToHC: true)
    }
    
    func updateDimLed (device: TuyaSmartDeviceModel, isUpdateAll: Bool = false) {
        let dictInfo:Dictionary<String, Any> = [device.devId: [kLed : device.percentLed], kprovider: PROVIDER_TYPE.HOMEGY_BLE.rawValue, ktype : API_TYPE_GW.DIM_SWITCH.rawValue]
        AWSDataManager.shared.publishMessage(dictInfo, isSendToHC: true, topic: getTopic(.DEVICE, device.pageIndex))
    }
    
    private func saveNameDevice (_ device: TuyaSmartDeviceModel) {
        if !dictNameDevices.keys.contains(where: { deviceID in
            return deviceID == device.devId
        }) {
            dictNameDevices[device.devId] = "Đèn \(dictNameDevices.keys.count + 1)"
            AWSDataManager.shared.publishMessage([kname: dictNameDevices], isSendToHC: false, topic: "$aws/things/sytest/shadow/name/namedevice/update")
        }
    }
    
    func updateAWSHomeInfo (_ completed: ((Bool)->())? = nil) {
        var dictionary: [String: Any] = [:]
        if DataManager.shared.listHomes.count > 0 {
            for homeInfo in DataManager.shared.listHomes {
                dictionary["\(homeInfo.awsHomeID)"] = ["i": "\(homeInfo.homeId)_\(homeInfo.typeHome.rawValue)","n":homeInfo.name]
            }
        }
        if let theJSONData = try? JSONSerialization.data(
            withJSONObject: dictionary,
            options: []), let theJSONText = String(data: theJSONData,
                                                   encoding: .utf8) {
            AWSMobileClient.default().updateUserAttributes(attributeMap: ["custom:listHomes":theJSONText]) { codeDetails, error in
                if error == nil {
                    showToastError(nil, "Cập nhật thành công!")
                } else {
                    showToastError(error, "Cập nhật thất bại!")
                }
                completed?(error == nil)
            }
        }
    }
    
    func parseHomeInfoUser (_ dictHomes: Dictionary<String, Dictionary<String, Any>> ) {
        DataManager.shared.listHomes.removeAll()
        if dictHomes.keys.count > 0 {
            for homeKey in dictHomes.keys {
                if let dict = dictHomes[homeKey], let homeInfo = (dict["i"] as? String) {
                    let homeInfoArray = homeInfo.components(separatedBy: "_")
                    if homeInfoArray.count == 2 {
                        let homeModel = HomeModel()
                        homeModel.homeId = Int64(homeInfoArray[0]) ?? 0
                        homeModel.awsHomeID = Int64(homeKey) ?? 0
                        homeModel.name = (dict["n"] as? String) ?? "Homegy"
                        homeModel.typeHome = TYPE_HOME(rawValue: Int(homeInfoArray[1]) ?? 2) ?? TYPE_HOME.NORMAL
                        DataManager.shared.listHomes.append(homeModel)
                    }
                }
            }
        }
    }
    
    func getPageIndex (_ type: TYPE_PAGE_SIZE, _ size: Int) -> Int {
        var minSize = 1000000
        var minIndex = 0
        for i in 0..<currentPages[type.rawValue] {
            if currentSizePages[type.rawValue][i] < minSize {
                minSize = currentSizePages[type.rawValue][i]
                minIndex = i + 1
            }
        }
        if minSize + size < 20000 {
            currentSizePages[type.rawValue][minIndex - 1] += size
            return minIndex
        } else {
            currentPages[type.rawValue] += 1
            currentSizePages[type.rawValue].append(size)
            AWSDataManager.shared.publishMessage(["\(kPageIndex)\(type.rawValue)": currentPages[type.rawValue]])
            return currentPages[type.rawValue]
        }
        
//        var listPages = Array(repeating: 0, count: currentPages[type.rawValue])
//        if type == .DEVICE {
//            if AWSDataManager.shared.allDevices.count > 0 {
//                for device in AWSDataManager.shared.allDevices {
//                    listPages[device.pageIndex - 1] += 1
//                }
//            }
//        } else if type == .SCENE {
//            if AWSDataManager.shared.allScenes.count > 0 {
//                for scene in AWSDataManager.shared.allScenes {
//                    listPages[scene.pageIndex - 1] += 1
//                }
//            }
//        } else if type == .GROUP {
//            if AWSDataManager.shared.allGroups.count > 0 {
//                for group in AWSDataManager.shared.allGroups {
//                    listPages[group.pageIndex - 1] += 1
//                }
//            }
//        } else if type == .ROOMWALL {
//            if AWSDataManager.shared.allRooms.count > 0 {
//                for room in AWSDataManager.shared.allRooms {
//                    listPages[room.pageIndex - 1] += 1
//                }
//            }
//        }
//        var minDevice = 1000
//        var minIndex = 0
//        for i in 0..<currentPages[type.rawValue] {
//            if listPages[i] < minDevice {
//                minDevice = listPages[i]
//                minIndex = i + 1
//            }
//        }
//        if (minDevice + 1) * size < 20000 {
//            return minIndex
//        } else {
//            currentPages[type.rawValue] += 1
//            AWSDataManager.shared.publishMessage(["\(kPageIndex)\(type.rawValue)": currentPages[type.rawValue]])
//            return currentPages[type.rawValue]
//        }
    }
    
    func addDevice(device: TuyaSmartDeviceModel, provider: PROVIDER_TYPE, isUpdate: Bool = false, state: Int = -1) {
        DispatchQueue.main.dispatchMainIfNeeded {
            AWSDataManager.shared.allDevices.removeAll { deviceRemoved in
                return deviceRemoved.devId == device.devId
            }
        }
        if device.productId == "BLEHGAA0201" {
            saveNameDevice(device)
            device.name = dictNameDevices[device.devId] ?? "Đèn trắng"
        }
        print("Add device AWS: \(device.mac) - \(device.name) - \(device.addressBLE)")
        device.state = state
        var dictInfo = Dictionary<String, Any>()
        if isBLEHomegyRD(deviceID: device.devId, productID: device.productId) {
//            dictInfo[kdictMeta] = device.dictAddress
            dictInfo[kGateWay] = device.gatewayAddressBLE
        }
        DispatchQueue.main.dispatchMainIfNeeded {
            AWSDataManager.shared.allDevices.append(device)
        }
        
        dictInfo[kdictDPs] = device.dps
        if isSwitchDevice(getDeviceTypeHomegy(device.productId, device.devId)) {
            if let dpName = device.dpName as? Dictionary<String,String>, dpName.keys.count > 0 {
                var dictDPName = Dictionary<String,String>()
                for key in dpName.keys {
                    dictDPName[key] = dpName[key] ?? ""
                }
                dictInfo[kdictName] = dictDPName
            } else {
                dictInfo[kdictName] = device.dpName
            }
        }
        dictInfo[kLed] = device.percentLed
        dictInfo[kversion] = device.verSw
        if isSDKIR(getDeviceTypeHomegy(device.productId, nil)) {
            dictInfo[kParentID] = device.parentId
        }
        dictInfo[kstate] = state
        dictInfo[kDevice] = "\(provider.rawValue)|\(device.productId ?? "NA")|\(device.mac ?? "NA")|\(device.addressBLE)|\(device.devKey ?? "NA")|\(device.localKey ?? "NA")"
        
        dictInfo[kname] = device.name
        device.pageIndex = getPageIndex(.DEVICE, getSizeDict(dictInfo))
        AWSDataManager.shared.publishMessage([device.devId : dictInfo,ktype:isUpdate ? API_TYPE_GW.UPDATE_DEVICE.rawValue : API_TYPE_GW.ADD_DEVICE.rawValue], isSendToHC: true, topic: getTopic(.DEVICE, device.pageIndex))
    }
    
    func getCurrentGateway (_ gateway: GatewayBLEModel? = nil) -> String {
        let currentGateWay = AWSDataManager.shared.currentGateway
        var gateWay1 = 0
        var gateWay2 = 0
        if allDevices.count > 0 {
            for device in allDevices {
                if isBLEHomegyRD(deviceID: device.devId, productID: device.productId) {
                    if device.gatewayAddressBLE == currentGateWay.address {
                        gateWay1 += 1
                    } else {
                        gateWay2 += 1
                    }
                }
            }
        }
        return gateWay1 > gateWay2 ? currentGateWay.secondAddress : currentGateWay.address
    }
    
    func addAndUpdateGroupDevice(type: Int, name: String, listSwitchs: [ItemGroupModel], productID: String, groupID: String, isSwitch: Bool, isUpdate: Bool = false ) {
        var oldPageIndex = currentPages[TYPE_PAGE_SIZE.GROUP.rawValue]
        var newListSwitches = listSwitchs
        if let oldGroup = getGroupModel(groupID) {
            oldPageIndex = oldGroup.pageIndex
            if oldGroup.listItems.count > 0 {
                for j in 0..<oldGroup.listItems.count {
                    var isExist = false
                    for i in 0..<newListSwitches.count {
                        if oldGroup.listItems[j].deviceID == newListSwitches[i].deviceID {
                            if oldGroup.listItems[j].dpID == newListSwitches[i].dpID {
                                if oldGroup.listItems[j].state == 0 {
                                    newListSwitches[i].state = 0
                                }
                                isExist = true
                            } else {
                                newListSwitches[i].state = -2
                            }
                            break
                        }
                    }
                    if !isExist {
                        let removeOldItem = oldGroup.listItems[j]
                        removeOldItem.state = -3
                        newListSwitches.append(removeOldItem)
                    }
                }
            }
            var countSuccessed = newListSwitches.count
            if countSuccessed > 0 {
                for itemInfo in newListSwitches {
                    if itemInfo.state == 0 {
                        countSuccessed -= 1
                    }
                }
            }
            if countSuccessed == 0 {
                showToastError(nil, "Nhóm không có thay đổi!")
                return
            }
        }
        let groupTuya = TuyaSmartGroupModel()
        groupTuya.name = name
        groupTuya.groupId = groupID
        groupTuya.productId = productID
        let isBLE = isBLEHomegyRD(deviceID: nil, productID: productID)
        if isSwitch {
            groupTuya.dps = ["1": false]
        } else {
            if let device = getDeviceModel(newListSwitches[0].deviceID) {
                groupTuya.dps = device.dps
            }
        }
        groupTuya.listItems = newListSwitches
        DispatchQueue.main.dispatchMainIfNeeded {
            if isUpdate {
                AWSDataManager.shared.allGroups.removeAll { groupRemoved in
                    return groupID == groupRemoved.groupId
                }
            }
            AWSDataManager.shared.allGroups.append(groupTuya)
        }
        var switchInfo = [Dictionary<String, Any>]()
        for switchData in newListSwitches {
            var dict = Dictionary<String, Any>()
            dict[kdeviceID] = switchData.deviceID
            dict[kstate] = switchData.state
            if isSwitch {
                dict[kdpID] = switchData.dpID
            }
            switchInfo.append(dict)
        }
        
        var dictInfo = Dictionary<String, Any>()
        dictInfo[kstate] = -1
        dictInfo[kDevice] = switchInfo
        dictInfo[kname] = name
        dictInfo[kpid] = groupTuya.productId
        dictInfo[kdictDPs] = groupTuya.dps
        if isUpdate || !isBLE {
            groupTuya.pageIndex = oldPageIndex
            AWSDataManager.shared.publishMessage([ktype: type, groupTuya.groupId: dictInfo], topic: getTopic(.GROUP, groupTuya.pageIndex))
        } else {
            groupTuya.pageIndex = getPageIndex(.GROUP, getSizeDict(dictInfo))
            AWSDataManager.shared.publishMessage([ktype: type, groupTuya.groupId: dictInfo], topic: getTopic(.GROUP, groupTuya.pageIndex))
            AWSDataManager.shared.publishMessage([kMaxGroupAddress: AWSDataManager.shared.currentMaxGroupAddress + 1])
        }
    }
    
    func deleteGroupDevice(groupID: String) {
        if let groupDevice = AWSDataManager.shared.allGroups.first(where: { group in
            return group.groupId == groupID
        }) {
            AWSDataManager.shared.allGroups.removeAll { groupRemoved in
                return groupID == groupRemoved.groupId
            }
            let typeGroup  = getDeviceTypeHomegy(groupDevice.productId, nil)
            AWSDataManager.shared.publishMessage([ktype: isSwitchDevice(typeGroup) ? API_TYPE_GW.DELETE_GROUP_LINK.rawValue : API_TYPE_GW.DELETE_GROUP.rawValue, groupID: NSNull()], topic: getTopic(.GROUP, groupDevice.pageIndex))
        } else {
            showToastError(nil, "Đã có lỗi xảy ra: Nhóm không tồn tại!")
        }
        
    }
    
    func syncDeviceTuya(_ devices: [TuyaSmartDeviceModel]?) {
        if let devices = devices, devices.count > 0 {
            for deviceTuya in devices {
                let currentDevice = getDeviceModel(deviceTuya.devId)
                currentDevice?.dps = deviceTuya.dps
                currentDevice?.state = (deviceTuya.isOnline || deviceTuya.isLocalOnline) ? 2 : 1
                // miss other field
            }
        }
    }
    
    func syncAllDeviceTuya() {
        if self.totalLoadDeviceAWS != 0 {
            return
        }
        var allDevicesTuya = DataManager.shared.home?.deviceList ?? [TuyaSmartDeviceModel]()
        if let shareDevices = DataManager.shared.home?.sharedDeviceList {
            allDevicesTuya.append(contentsOf: shareDevices)
        }
        if allDevicesTuya.count > 0 {
            var dictRemove = Dictionary<String, Dictionary<String, Any>>()
            for deviceTuya in allDevicesTuya {
                let currentDevice = getDeviceModel(deviceTuya.devId)
                currentDevice?.dps = deviceTuya.dps
                currentDevice?.state = (deviceTuya.isOnline || deviceTuya.isLocalOnline) ? 2 : 1
                if currentDevice == nil {
                    self.addDevice(device: deviceTuya, provider: .HOMEGY_WIFI)
                }
            }
            
            for device in allDevices {
                if !isBLEHomegyRD(deviceID: device.devId, productID: device.productId), !allDevicesTuya.contains(where: { deviceChecked in
                    return device.devId == deviceChecked.devId
                }) {
                    dictRemove[getTopic(.DEVICE, device.pageIndex)] = [device.devId: NSNull()]
                }
            }
            let allTopics = dictRemove.keys
            if allTopics.count > 0 {
                for topic in allTopics {
                    if let deviceRemove = dictRemove[topic] {
                        var dictMess: Dictionary<String, Any> = deviceRemove
                        dictMess[ktype] = API_TYPE_GW.DELETE_DEVICE.rawValue
                        AWSDataManager.shared.publishMessage(dictMess,  topic: topic)
                    }
                }
            }
        }
    }
    
    func syncAllGroupTuya() {
        if self.totalLoadGroupAWS != 0 {
            return
        }
        var allGroupsTuya = DataManager.shared.home?.groupList ?? [TuyaSmartGroupModel]()
        if let shareDevices = DataManager.shared.home?.sharedGroupList {
            allGroupsTuya.append(contentsOf: shareDevices)
        }
        if allGroupsTuya.count > 0 {
            var dictRemove = Dictionary<String, Dictionary<String, Any>>()
            for groupTuya in allGroups {
                if !isBLEHomegyRD(deviceID: groupTuya.groupId, productID: groupTuya.productId), !allGroupsTuya.contains(where: { groupChecked in
                    return groupTuya.groupId == groupChecked.groupId
                }) {
                    dictRemove[getTopic(.GROUP, groupTuya.pageIndex)] = [groupTuya.groupId: NSNull()]
                }
            }
            
            for groupTuya in allGroupsTuya {
                if !allGroups.contains(where: { groupChecked in
                    return groupTuya.groupId == groupChecked.groupId
                }) {
                    TuyaSmartGroup(groupId: groupTuya.groupId)?.dismiss(nil)
                } else {
                    let currentGroup = getGroupModel(groupTuya.groupId)
                    currentGroup?.dps = groupTuya.dps
                    currentGroup?.state = groupTuya.isOnline ? 2 : 1
                    print("Group state: \(currentGroup?.groupId ?? "") - \(currentGroup?.state ?? 0)")
                }
            }
            let allTopics = dictRemove.keys
            if allTopics.count > 0 {
                for topic in allTopics {
                    if let groupRemove = dictRemove[topic] {
                        var dictMess: Dictionary<String, Any> = groupRemove
                        dictMess[ktype] = API_TYPE_GW.DELETE_GROUP.rawValue
                        AWSDataManager.shared.publishMessage(dictMess,  topic: topic)
                    }
                }
            }
        }
    }
    
    func syncGroupTuya(_ groups: [TuyaSmartGroupModel]?) {
        if let groups = groups, groups.count > 0 {
            for groupTuya in groups {
                let currentGroup = getGroupModel(groupTuya.groupId)
                currentGroup?.dps = groupTuya.dps
                currentGroup?.state = groupTuya.isOnline ? 2 : 1
                // miss other field
            }
        }
    }
    
    func isValidAction (_ action: TuyaSmartSceneActionModel) -> Bool {
        if let entityID = action.entityId, action.entityId.count > 0 {
            if action.actionExecutor.contains("rule") {
                return getScene(entityID) != nil
            }
            return getDeviceModel(entityID) != nil || getGroupModel(entityID) != nil
        }
        return false
    }
    
    func isValidCondition (_ condition: TuyaSmartSceneConditionModel) -> Bool {
        if let entityID = condition.entityId, entityID.count > 0 {
            if entityID.contains("timer") || entityID.contains("delay") {
                return true
            }
            return getDeviceModel(entityID) != nil || getGroupModel(entityID) != nil
        }
        return false
    }
    
    func sceneValidSceneTuya(_ newScene: TuyaSmartSceneModel) -> TuyaSmartSceneModel? {
        if let newActions = newScene.actions, newActions.count > 0 {
            var conditions = [TuyaSmartSceneConditionModel]()
            var actions = [TuyaSmartSceneActionModel]()
            if let newConditions = newScene.conditions, newConditions.count > 0 {
                for condition in newConditions {
                    if self.isValidCondition(condition) {
                        conditions.append(condition)
                    }
                }
            }
            for action in newActions {
                if self.isValidAction(action) {
                    actions.append(action)
                }
            }
            if actions.count > 0 {
                newScene.actions = actions
                newScene.conditions = conditions
                return newScene
            }
        }
        return nil
    }
    
    func syncSceneTuya() {
        if AWSDataManager.shared.totalLoadSceneAWS == 0 {
            for sceneTuya in AWSDataManager.shared.allTuyaScenes {
                if let currentScene = getScene(sceneTuya.sceneId), let newScene = sceneValidSceneTuya(sceneTuya) {
                    newScene.pageIndex = currentScene.pageIndex
                    newScene.isLocalBLE = false
                    newScene.isWifi = true
                    newScene.posIndex = currentScene.posIndex
                    newScene.rooms = currentScene.rooms
                    newScene.icon = currentScene.icon
                    DispatchQueue.main.dispatchMainIfNeeded {
                        AWSDataManager.shared.allScenes.removeAll { sceneRemoved in
                            return sceneRemoved.sceneId == sceneTuya.sceneId
                        }
                        AWSDataManager.shared.allScenes.append(newScene)
                    }
                    
                } else {
                    let sceneDelete = TuyaSmartScene(sceneModel: sceneTuya)
                    sceneDelete?.delete(withHomeId: DataManager.shared.homeID, success: { isSuccessed in
                        print("Delete Success: \(sceneTuya.name ?? "")")
                    }, failure: { error in
                        print("Delete failure: \(sceneTuya.name ?? "") - \(error?.localizedDescription ?? "")")
                    })
                }
            }
            
            if AWSDataManager.shared.allScenes.count > 0 {
                for scene in allScenes {
                    if scene.isWifi {
                        var isExist =  false
                        for sceneTuya in AWSDataManager.shared.allTuyaScenes {
                            if sceneTuya.sceneId == scene.sceneId {
                                isExist = true
                                break
                            }
                        }
                        if !isExist {
                            self.deleteDeviceScene(object: scene)
                        }
                    }
                }
            }
        }
    }
    
    func updateName(object: Any) {
        var dictInfo = Dictionary<String, Any>()
        if let device = object as? TuyaSmartDeviceModel {
            dictInfo = [device.devId: [kname : device.name], ktype : API_TYPE_GW.UPDATE_DEVICE.rawValue]
            AWSDataManager.shared.publishMessage(dictInfo, isSendToHC: false, topic: getTopic(.DEVICE, device.pageIndex))
            if !isBLEHomegyRD(deviceID: device.devId, productID: device.productId) {
                TuyaSmartDevice(deviceId: device.devId)?.updateName(device.name, success:nil)
            }
        } else if let scene = object as? TuyaSmartSceneModel {
            dictInfo = [scene.sceneId: [kname : scene.name], ktype : API_TYPE_GW.UPDATE_SCENE.rawValue]
            AWSDataManager.shared.publishMessage(dictInfo, isSendToHC: false, topic: getTopic(.SCENE, scene.pageIndex))
        } else if let group = object as? TuyaSmartGroupModel {
            AWSDataManager.shared.publishMessage([ktype: API_TYPE_GW.UPDATE_GROUP.rawValue, group.groupId: [kname: group.name]],isSendToHC: false, topic: getTopic(.GROUP, group.pageIndex))
            if !isBLEHomegyRD(deviceID: nil, productID: group.groupId) {
                TuyaSmartGroup(groupId: group.groupId)?.updateName(group.name, success: nil)
            }
        } else if let gateway = object as? GatewayBLEModel {
            AWSDataManager.shared.publishMessage([ktype: API_TYPE_GW.UPDATE_GATEWAY.rawValue, gateway.address: [kname: gateway.name]],isSendToHC: false, topic: nil)
        }
    }
    
    func updateLock(device: TuyaSmartDeviceModel, isLockKids: Bool = true) {
        var dictInfo = Dictionary<String, Any>()
        dictInfo = [device.devId: [klock : device.lockInfo], kprovider: device.provider, ktype : isLockKids ? API_TYPE_GW.LOCK_KIDS.rawValue : API_TYPE_GW.LOCK_AGENCY.rawValue]
        AWSDataManager.shared.publishMessage(dictInfo, topic: getTopic(.DEVICE, device.pageIndex))
    }
    
    func updateState(device: TuyaSmartDeviceModel, state: Int) {
        var dictInfo = Dictionary<String, Any>()
        dictInfo = [device.devId: [kstate : state], kprovider: device.provider, ktype : API_TYPE_GW.UPDATE_DEVICE.rawValue]
        AWSDataManager.shared.publishMessage(dictInfo, topic: getTopic(.DEVICE, device.pageIndex))
    }
    
    func updateFirm(device: TuyaSmartDeviceModel, firmversion: String) {
        var dictInfo = Dictionary<String, Any>()
        dictInfo = [device.devId: [kversion : firmversion], kprovider: device.provider, ktype : API_TYPE_GW.UPDATE_FIRM.rawValue]
        device.verSw = firmversion
        AWSDataManager.shared.publishMessage(dictInfo, topic: getTopic(.DEVICE, device.pageIndex))
    }
    
    func deleteDeviceScene(object: Any,_ type: TYPE_PAGE_SIZE = .DEVICE) {
        if let device = object as? TuyaSmartDeviceModel {
            let deviceType = getDeviceTypeHomegy(device.productId, device.devId)
            AWSDataManager.shared.publishMessage( [device.devId: NSNull(), ktype: API_TYPE_GW.DELETE_DEVICE.rawValue], topic: getTopic(type, device.pageIndex))
            if isSDKIR(deviceType) && deviceType != .SMART_IR, let irID = device.parentId, irID.count > 0, let irModel = getDeviceModel(irID), let dictDPs = device.dps as? Dictionary<String, Any>, let brandID = (dictDPs["1"] as? NSNumber)?.uint16Value, let remoteID = (dictDPs["2"] as? NSNumber)?.uint8Value {
                let prefix = "e8ff000000000000\(irModel.addressBLE)E411020000"
                let message = String(format: "\(prefix)040104\(stringAddress(brandID))%02x0000", remoteID)
                var dictRemove: [String : Any] = [ktype: API_TYPE_GW.CONTROL_DEVICE.rawValue]
                dictRemove[irID] = [kdictDPs: ["106": message]]
                AWSDataManager.shared.publishMessage( dictRemove, topic: getTopic(type, irModel.pageIndex))
            }
        } else if let scene = object as? TuyaSmartSceneModel {
            AWSDataManager.shared.publishMessage([scene.sceneId: NSNull(), ktype: API_TYPE_GW.DELETE_SCENE.rawValue], isSendToHC: !scene.isWifi, topic: getTopic(.SCENE, scene.pageIndex))
            if scene.isWifi {
                let sceneDelete = TuyaSmartScene(sceneModel: scene)
                sceneDelete?.delete(withHomeId: DataManager.shared.homeID, success: { isSuccessed in
                    print("Delete Success: \(scene.name ?? "")")
                }, failure: { error in
                    print("Delete failure: \(scene.name ?? "") - \(error?.localizedDescription ?? "")")
                })
            }
        }
    }
    
    func updateDps(deviceid: String, dps: Dictionary<String, Any>) {
        if let deviceModel = getDeviceModel(deviceid) {
            var dictInfo = Dictionary<String, Any>()
            dictInfo[kdictDPs] = dps
            AWSDataManager.shared.publishMessage([deviceid: dictInfo,ktype:API_TYPE_GW.CONTROL_DEVICE.rawValue, kprovider: deviceModel.provider], topic: getTopic(.DEVICE, deviceModel.pageIndex))
        } else if let group = getGroupModel(deviceid) {
            var dictInfo = Dictionary<String, Any>()
            dictInfo[kdictDPs] = dps
            AWSDataManager.shared.publishMessage([deviceid: dictInfo,ktype:API_TYPE_GW.CONTROL_GROUP.rawValue, kprovider: PROVIDER_TYPE.HOMEGY_BLE.rawValue], topic: getTopic(.GROUP, group.pageIndex))
        }
        
        //        test = !test
        //        SDKLibCommand.genericOnOffSet(withDestination: 0x01E8, isOn: test, retryCount: 2, responseMaxCount: 1, ack: true) { adrSrc, adrDes, message in
        //
        //        } resultCallback: { isResponseAll, error in
        //            print(error?.localizedDescription)
        //        }
    }
    
    func updateDpName(deviceid: String, dpName: Dictionary<String, Any>) {
        if let currentDevice = getDeviceModel(deviceid) , let currentValues = currentDevice.dpName {
            currentDevice.dpName = currentValues.merging(dpName, uniquingKeysWith: { (_,dpName) in dpName })
            let dictMessage = [deviceid: [kdictName:dpName],ktype:API_TYPE_GW.CONTROL_DEVICE.rawValue] as [String : Any]
            AWSDataManager.shared.publishMessage(dictMessage, isSendToHC: false, topic: getTopic(.DEVICE, currentDevice.pageIndex))
//            if !isBLEHomegyRD(deviceID: deviceid, productID: currentDevice.productId) {
//                TuyaSmartDevice(deviceId: deviceid)
//            }
        }
    }
    
    func updateScene (scene: TuyaSmartSceneModel, oldSceneID: String, oldActions: [TuyaSmartSceneActionModel]?, oldConditions: [TuyaSmartSceneConditionModel]?) -> Int {
        if !scene.isLocalBLE {
            self.addAndUpdateScene(isUpdate: true, scene: scene, isWifi: false, oldSceneID: oldSceneID)
            return 0
        }
        var newListConditions = scene.conditions ?? [TuyaSmartSceneConditionModel]()
        var newListActions = scene.actions ?? [TuyaSmartSceneActionModel]()
        if let oldConditions = oldConditions, oldConditions.count > 0 {
//            for i in 0..<newListConditions.count {
//                newListConditions[i].status = TYSceneConditionStatus.timeout
//            }
            for j in 0..<oldConditions.count {
                var isExist = false
                let oldExpr = (oldConditions[j].expr as? Array<Array<Any>>)?.last?.last
                for i in 0..<newListConditions.count {
                    let newExpr = (newListConditions[i].expr as? Array<Array<Any>>)?.last?.last
                    
                    let oldExeStr = oldExpr as? String
                    let oldExeNum = oldExpr as? NSNumber
                    let newExeStr = newExpr as? String
                    let newExeNum = newExpr as? NSNumber
                    
                    if oldConditions[j].entityId == newListConditions[i].entityId &&  oldConditions[j].entitySubIds == newListConditions[i].entitySubIds {
                        if oldExeStr == newExeStr && oldExeNum == newExeNum {
                            newListConditions[i].status = oldConditions[j].status
                        } else {
                            newListConditions[i].status = TYSceneConditionStatus.loading
                        }
                        isExist = true
                        break
                    }
                }
                if !isExist {
                    let removeOldItem = oldConditions[j]
                    removeOldItem.status = TYSceneConditionStatus.offline
                    newListConditions.append(removeOldItem)
                }
            }
        }
        
        if let oldActions = oldActions, oldActions.count > 0 {
//            for i in 0..<newListActions.count {
//                if newListActions[i].status != TYSceneActionStatus.success {
//                    newListActions[i].status = TYSceneActionStatus.timeout
//                }
//            }
            for j in 0..<oldActions.count {
                var isExist = false
                let oldExe = oldActions[j].executorProperty as? Dictionary<String, Any>
                for i in 0..<newListActions.count {
                    let newExe = newListActions[i].executorProperty as? Dictionary<String, Any>
                    if let oldKeys = oldExe?.keys, let newKeys = newExe?.keys, oldActions[j].entityId == newListActions[i].entityId, oldKeys.count > 0 {
                        if oldKeys.count != newKeys.count {
                            newListActions[i].status = TYSceneActionStatus.loading
                            isExist = true
                            break
                        } else {
                            var isSame = true
                            for oldDpID in oldKeys {
                                let oldExeStr = oldExe?[oldDpID] as? String
                                let oldExeNum = oldExe?[oldDpID] as? NSNumber
                                isExist = false
                                for newDpID in newKeys {
                                    if newDpID == oldDpID {
                                        isExist = true
                                        let newExeStr = newExe?[newDpID] as? String
                                        let newExeNum = newExe?[newDpID] as? NSNumber
                                        if newExeStr != oldExeStr || newExeNum != oldExeNum {
                                            isSame = false
                                            break
                                        }
                                    }
                                    if isExist, !isSame {
                                        break
                                    }
                                }
                                if !isExist {
                                    break
                                }
                            }
                            if isExist {
                                if isSame {
                                    newListActions[i].status = oldActions[j].status
                                } else {
                                    newListActions[i].status = TYSceneActionStatus.loading
                                }
                                break
                            }                            
                        }
                    }
                }
                if !isExist {
                    let removeOldItem = oldActions[j]
                    removeOldItem.status = TYSceneActionStatus.offline
                    newListActions.append(removeOldItem)
                }
            }
        }
        var countRemain = newListConditions.count + newListActions.count
        if newListConditions.count > 0 {
            for itemInfo in newListConditions {
                if itemInfo.status == TYSceneConditionStatus.success {
                    countRemain -= 1
                }
            }
        }
        if newListActions.count > 0 {
            for itemInfo in newListActions {
                if itemInfo.status == TYSceneActionStatus.success {
                    countRemain -= 1
                }
            }
        }
        if countRemain == 0 {
            showToastError(nil, "Kịch bản không thay đổi!")
            return 0
        }
        
        scene.actions = newListActions
        scene.conditions = newListConditions
        self.addAndUpdateScene(isUpdate: true, scene: scene,isWifi: false, oldSceneID: scene.sceneId)
        return countRemain
    }
    
    func addAndUpdateScene (isUpdate: Bool, scene: TuyaSmartSceneModel, isWifi: Bool = true, oldSceneID: String? = nil) {
        //week(0010000)+hour(24)+minutes(60)
        if scene.actions != nil, scene.actions.count > 0 {
            /*
             info: "sceneType|state|icon|stick|pos|recom"
             actions:
             lastAction?.entityId = action.entityId
             lastAction?.executorProperty = action.executorProperty
             **/
            var dictInfo = Dictionary<String, Any>()
            dictInfo[kname] = scene.name
            dictInfo[kIsLocal] = scene.isLocalBLE
            dictInfo[kIsWifi] = scene.isWifi
            let sceneType = "\(((scene.conditions?.count ?? 0) == 0 ) ? 0 : scene.matchType.rawValue)"
            dictInfo[kScene] = "\(sceneType)|\(scene.icon)|\(scene.stickyOnTop)|\(scene.posIndex)|\(scene.rooms)"
            dictInfo[kpreconditions] = scene.preConditions?.first?.expr
            if let conditions = scene.conditions, conditions.count > 0 {
                var listConditions = [Dictionary<String, Any>]()
                for condition in conditions {
                    var dictCondition = Dictionary<String, Any>()
                    dictCondition[kEntityID] = condition.entityId
                    dictCondition[kExpr] = condition.expr?.first
                    dictCondition[kEntityType] = condition.entityType.rawValue
                    if scene.isLocalBLE {
                        if condition.status == TYSceneConditionStatus.success {
                            dictCondition[kstate] = 0
                        } else if condition.status == TYSceneConditionStatus.offline {
                            dictCondition[kstate] = -3
                        } else {
                            dictCondition[kstate] = -2
                        }
                    }
                    if let subID = condition.entitySubIds {
                        dictCondition[ksubDeviceId] = subID
                    }
                    listConditions.append(dictCondition)
                }
                dictInfo[kconditions] = listConditions
            }
            var listActions = [Dictionary<String, Any>]()
            for action in scene.actions {
                var dict = Dictionary<String, Any>()
                dict[kEntityID] = action.entityId
                dict[kexecutorProperty] = action.executorProperty
                dict[kActionExecutor] = action.actionExecutor
                var arrayDictCode = Array<Dictionary<String, Any>>()
                if !"timer,delay".contains(action.entityId.lowercased())  {
                    if scene.isLocalBLE {
                        if action.status == TYSceneActionStatus.success {
                            dict[kstate] = 0
                        } else if action.status == TYSceneActionStatus.offline {
                            dict[kstate] = -3
                        } else {
                            dict[kstate] = -2
                        }
                        if let groupID = action.pid, let group = getGroupModel(groupID), group.listItems.count > 0 {
                            dict[kgroupID] = groupID
                        }
                    }
                    if let deviceTuya = getDeviceModel(action.entityId) {
                        let provider = deviceTuya.provider
                        if provider == PROVIDER_TYPE.HOMEGY_WIFI.rawValue {
                            if let deviceModelTuya = TuyaSmartDevice(deviceId: action.entityId)?.deviceModel, let schemaArray = deviceModelTuya.schemaArray, schemaArray.count > 0, let allKeys = action.executorProperty?.keys, allKeys.count > 0, let actionExe = action.executorProperty as? Dictionary<String, Any> {
                                for dpID in allKeys {
                                    if let dpID = dpID as? String, let actionValue = actionExe[dpID] {
                                        var dictCode = Dictionary<String, Any>()
                                        dictCode["value"] = actionValue
                                        for schema in schemaArray {
                                            if schema.dpId == dpID {
                                                dictCode["code"] = schema.code
                                                if !deviceModelTuya.standard, let dpValueAction = actionValue as? String {
                                                    let standardArray = deviceModelTuya.standSchemaModel.functionSchemaList
                                                    if standardArray.count > 0 {
                                                        for standardCode in standardArray {
                                                            if let dpIDCode = standardCode.relationDpIdMaps.values.first as? NSNumber, let dpIDInt = Int(dpID), dpIDCode.intValue == dpIDInt {
                                                                dictCode["code"] = standardCode.standardCode
                                                                if standardCode.standardType.lowercased() == "enum",let dpIDControl = standardCode.relationDpIdMaps.keys.first as? String {
                                                                    let dictControlStand = try? JSONSerialization.jsonObject(with: Data(standardCode.strategyValue.utf8), options: []) as? [String: Any] ?? [:]
                                                                    if let stringControl = dictControlStand?[dpIDControl] as? String {
                                                                        
                                                                        if let dictControl = try? JSONSerialization.jsonObject(with: Data(stringControl.utf8), options: []) as? [String: Any], dictControl.keys.count > 0 {
                                                                            let allKeysMap = dictControl.keys
                                                                            for keyMap in allKeysMap {
                                                                                if let valueMap = dictControl[keyMap] as? String, dpValueAction == valueMap {
                                                                                    dict[kexecutorProperty] = [dpID: keyMap]
                                                                                    dictCode["value"] = keyMap
                                                                                    break
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                                break
                                                            }
                                                        }
                                                    }
                                                }
                                                dict[kActionExecutor] = "dpIssue"
                                                break
                                            }
                                        }
                                        arrayDictCode.append(dictCode)
                                    }
                                }
                                dict[kcode] = convertJsonArrayString(arrayDictCode)
                            }
                        }
                    }
                    else if let groupTuya = getGroupModel(action.entityId) {
                        if !isBLEHomegyRD(deviceID: groupTuya.groupId, productID: groupTuya.productId) {
                            if let groupModelTuya = TuyaSmartGroup(groupId: groupTuya.groupId)?.groupModel, let schemaArray = groupModelTuya.schemaArray as? Array<TuyaSmartSchemaModel>, schemaArray.count > 0, let allKeys = action.executorProperty?.keys, allKeys.count > 0, let actionExe = action.executorProperty as? Dictionary<String, Any> {
                                for dpID in allKeys {
                                    if let dpID = dpID as? String, let actionValue = actionExe[dpID] {
                                        var dictCode = Dictionary<String, Any>()
                                        dictCode["value"] = actionValue
                                        for schema in schemaArray {
                                            if schema.dpId == dpID {
                                                dictCode["code"] = schema.code
                                                if !groupModelTuya.standard, let dpValueAction = actionValue as? String {
                                                    let standardArray = groupModelTuya.standSchemaModel.functionSchemaList
                                                    if standardArray.count > 0 {
                                                        for standardCode in standardArray {
                                                            if let dpIDCode = standardCode.relationDpIdMaps.values.first as? NSNumber, let dpIDInt = Int(dpID), dpIDCode.intValue == dpIDInt {
                                                                dictCode["code"] = standardCode.standardCode
                                                                if standardCode.standardType.lowercased() == "enum",let dpIDControl = standardCode.relationDpIdMaps.keys.first as? String {
                                                                    let dictControlStand = try? JSONSerialization.jsonObject(with: Data(standardCode.strategyValue.utf8), options: []) as? [String: Any] ?? [:]
                                                                    if let stringControl = dictControlStand?[dpIDControl] as? String {
                                                                        
                                                                        if let dictControl = try? JSONSerialization.jsonObject(with: Data(stringControl.utf8), options: []) as? [String: Any], dictControl.keys.count > 0 {
                                                                            let allKeysMap = dictControl.keys
                                                                            for keyMap in allKeysMap {
                                                                                if let valueMap = dictControl[keyMap] as? String, dpValueAction == valueMap {
                                                                                    dict[kexecutorProperty] = [dpID: keyMap]
                                                                                    dictCode["value"] = keyMap
                                                                                    break
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                                break
                                                            }
                                                        }
                                                    }
                                                }
                                                dict[kActionExecutor] = "deviceGroupDpIssue"
                                                break
                                            }
                                        }
                                        arrayDictCode.append(dictCode)
                                    }
                                }
                                dict[kcode] = convertJsonArrayString(arrayDictCode)
                            }
                        }
                    } else if action.actionExecutor.contains("rule"), let sceneWifi = getScene(action.entityId), sceneWifi.isWifi {
                        dict[kIsWifi] = true
                    }
                }
                listActions.append(dict)
            }
            dictInfo[kstate] = scene.enabled
            dictInfo[kactions] = listActions
            if isUpdate {
                AWSDataManager.shared.publishMessage([scene.sceneId: dictInfo,ktype: API_TYPE_GW.UPDATE_SCENE.rawValue], isSendToHC: !isWifi, topic: getTopic(.SCENE, scene.pageIndex))
            } else {
                scene.pageIndex = getPageIndex(.SCENE, getSizeDict(dictInfo))
                if scene.isWifi {
                    AWSDataManager.shared.publishMessage([scene.sceneId: dictInfo,ktype: API_TYPE_GW.ADD_SCENE.rawValue], isSendToHC: false, topic: getTopic(.SCENE, scene.pageIndex))
                    if let oldSceneID = oldSceneID {
                        AWSDataManager.shared.publishMessage([oldSceneID: NSNull(),ktype: API_TYPE_GW.DELETE_SCENE.rawValue], isSendToHC: true, topic: getTopic(.SCENE, scene.pageIndex))
                    }
                } else {
                    AWSDataManager.shared.currentMaxSceneAddress += 1
                    AWSDataManager.shared.publishMessage([kMaxSceneAddress: AWSDataManager.shared.currentMaxSceneAddress])
                    AWSDataManager.shared.publishMessage([scene.sceneId: dictInfo,ktype: API_TYPE_GW.ADD_SCENE.rawValue], isSendToHC: true, topic: getTopic(.SCENE, scene.pageIndex))
                    if let oldSceneID = oldSceneID {
                        AWSDataManager.shared.publishMessage([oldSceneID: NSNull(),ktype: API_TYPE_GW.DELETE_SCENE.rawValue], isSendToHC: false, topic: getTopic(.SCENE, scene.pageIndex))
                    }
                }
            }
            DispatchQueue.main.dispatchMainIfNeeded {
                AWSDataManager.shared.allScenes.removeAll { sceneRemoved in
                    return sceneRemoved.sceneId == scene.sceneId
                }
                AWSDataManager.shared.allScenes.append(scene)
            }
            
        } else {
            showToastError(nil,"Lỗi tạo kịch bản, không có hành động")
        }
    }
    
    func controlScene(scene: TuyaSmartSceneModel, state: Bool) {
        var dictInfo = Dictionary<String, Any>()
        dictInfo[kstate] = state
        if scene.isWifi {
            if let smartScene = TuyaSmartScene(sceneModel: scene) {
                if scene.conditions != nil, scene.conditions.count > 0 {
                    if state {
                        smartScene.enable {
                            AWSDataManager.shared.publishMessage([scene.sceneId: dictInfo,ktype:API_TYPE_GW.CONTROL_SCENE.rawValue],isSendToHC: false, topic: self.getTopic(.SCENE, scene.pageIndex))
                            showToastError(nil, "Bật kịch bản \(scene.name ?? "") thành công.")
                        } failure: { error in
                            showToastError(error, "Bật kịch bản \(scene.name  ?? "") thất bại.")
                        }
                    } else {
                        smartScene.disableScene {
                            showToastError(nil, "Tắt kịch bản \(scene.name  ?? "") thành công.")
                            AWSDataManager.shared.publishMessage([scene.sceneId: dictInfo,ktype:API_TYPE_GW.CONTROL_SCENE.rawValue],isSendToHC: false, topic: self.getTopic(.SCENE, scene.pageIndex))
                        } failure: { error in
                            showToastError(error, "Tắt kịch bản \(scene.name  ?? "") thất bại.")
                        }
                    }
                } else {
                    smartScene.execute(success: {
                        showToastError(nil, "Thực hiện kịch bản \(scene.name ?? "") thành công.")
                    }, failure: { (error) in
                        showToastError(nil, "Thực hiện kịch bản \(scene.name ?? "") thất bại.")
                    })
                }
            } else {
                showToastError(nil, "Đã có lỗi xảy ra, vui lòng thử lại sau")
            }
        } else {
            AWSDataManager.shared.publishMessage([scene.sceneId: dictInfo,ktype:API_TYPE_GW.CONTROL_SCENE.rawValue], topic: self.getTopic(.SCENE, scene.pageIndex))
        }
    }
    
    func addDeviceWall(device: DeviceHomegyModel, wall: WallHomegyModel) {
        //"deviceID|deviceType|typeImage|subdevice|pos|posCorner|posMask"
        var dictInfo = Dictionary<String, Any>()
        device.deviceModelID = Date.currentTimeStamp
        dictInfo[kDevice] = "\(device.deviceID)|\(device.deviceType.rawValue)|\(device.deviceGroup.rawValue)|\(device.subDeviceId)"
        if DataManager.shared.getIsDemoApp() {
            dictInfo[kdemoTurnOn] = device.demoTurnOn
        }
        if device.typeImage != -1 {
            dictInfo[ktypeImage] = device.typeImage
        }
        dictInfo[kpos] = convertPosToString([device.position])
        let posCorner = convertPosToString(device.positionCorner)
        if posCorner.count != 0 {
            dictInfo[kposCorner] = posCorner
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
        
        wall.listDeviceInfos.append(device)
        AWSDataManager.shared.publishMessage(["w_\(wall.wallID)" : ["d_\(device.deviceModelID)" : dictInfo]], isSendToHC: false, topic: getTopic(.ROOMWALL, wall.pageIndex))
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
    
    func updateMultiAudioInfo() {
        AWSDataManager.shared.publishMessage([klistAudioInfos:DataManager.shared.listAudioInfos.joined(separator: ",")])
    }
    
    func updateInterstairHardwareInfo() {
        AWSDataManager.shared.publishMessage([klistIDSwitchInterStair:DataManager.shared.listIDSwitchInterStair.joined(separator: ",")])
    }
    
    func updateAtomatIRInfo() {
        AWSDataManager.shared.publishMessage([klistIDAtomatIR:DataManager.shared.listIDAtomatIR.joined(separator: ",")])
    }
    
    func updateInterDoorSensorInfo() {
        AWSDataManager.shared.publishMessage([klistIDDoorSensorCurtain:DataManager.shared.listIDDoorSensorCurtain.joined(separator: ",")])
    }
    
    func updateDoubleCurtainInfo() {
        AWSDataManager.shared.publishMessage([kdoubleCurtainInfo:DataManager.shared.dictDoubleCurtains])
    }
    
    private func getMaxPosScene () -> Int {
        var max: Int = 0
        if AWSDataManager.shared.allScenes.count > 0 {
            for scene in AWSDataManager.shared.allScenes {
                if scene.posIndex > max {
                    max = scene.posIndex
                }
            }
        }
        return max + 1
    }
    
    func getDictInfoSceneAppleWatch(_ sceneModel: TuyaSmartSceneModel) -> Dictionary<String, String>? {
        if let listActions = sceneModel.actions, listActions.count > 0 {
            var dict = Dictionary<String, String>()
            dict["icon"] = "\(sceneModel.icon)"
            dict[kname] = sceneModel.name
            dict["sceneID"] = sceneModel.sceneId
            return dict
        }
        return nil
    }
}

extension AWSDataManager: CocoaMQTTDelegate {
    func mqtt(_ mqtt: CocoaMQTT, didConnectAck ack: CocoaMQTTConnAck) {
        print("MQTT Local connected \(ack.rawValue) : \(mqtt.host)")
        if ack == .accept {
            currentLocalHostIP = mqtt.host
            //            mqtt.subscribe("#", qos: CocoaMQTTQoS.qos1)
            if mqtt.subscriptions.keys.count > 0 {
                if !mqtt.subscriptions.keys.contains(TOPIC_LOCAL) {
                    mqtt.subscribe(TOPIC_LOCAL, qos: CocoaMQTTQoS.qos1)
                }
                if !mqtt.subscriptions.keys.contains(TOPIC_LOCAL_CONTROL) {
                    mqtt.subscribe(TOPIC_LOCAL_CONTROL, qos: CocoaMQTTQoS.qos1)
                }
            } else {
                mqtt.subscribe(TOPIC_LOCAL, qos: CocoaMQTTQoS.qos1)
                mqtt.subscribe(TOPIC_LOCAL_CONTROL, qos: CocoaMQTTQoS.qos1)
            }
        }
    }
    
    func mqtt(_ mqtt: CocoaMQTT, didPublishMessage message: CocoaMQTTMessage, id: UInt16) {
        print("MQTT Local didPublishMessage \(message.payload)")
    }
    
    func mqtt(_ mqtt: CocoaMQTT, didPublishAck id: UInt16) {
        print("MQTT Local didPublishAck")
    }
    
    func mqtt(_ mqtt: CocoaMQTT, didReceiveMessage message: CocoaMQTTMessage, id: UInt16) {
        print("MQTT Local didReceiveMessage \(message.payload)")
        let data = Data(message.payload)
        if data.count > 0 {
            if message.topic != TOPIC_LOCAL {
                messageReceived(mqttClient: mqtt, topic: message.topic, payload: data)
            } else {
                let messageDict = jsonDataToDict(jsonData: data)
                if let type = messageDict[ktype] as? NSNumber {
                    let typeInt = type.intValue
                    showToastError(nil, "Cấu hình GW: \(type)")
                }
                
            }
        }
    }
    
    func mqtt(_ mqtt: CocoaMQTT, didSubscribeTopics success: NSDictionary, failed: [String]) {
        print("MQTT Local didSubscribeTopics \(success)")
    }
    
    func mqtt(_ mqtt: CocoaMQTT, didUnsubscribeTopics topics: [String]) {
        print("MQTT Local didUnsubscribeTopics \(topics)")
    }
    
    func mqttDidPing(_ mqtt: CocoaMQTT) {
        print("MQTT Local mqttDidPing")
    }
    
    func mqttDidReceivePong(_ mqtt: CocoaMQTT) {
        print("MQTT Local mqttDidReceivePong")
    }
    
    func mqttDidDisconnect(_ mqtt: CocoaMQTT, withError err: Error?) {
        print("MQTT Local mqttDidDisconnect : \(mqtt.host)")
        self.currentLocalHostIP = ""
    }
}
