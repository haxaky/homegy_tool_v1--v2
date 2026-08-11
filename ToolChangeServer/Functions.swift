//
//  Functions.swift
//  HomeGy
//
//  Created by IMAC on 8/1/19.
//  Copyright © 2019 TTV. All rights reserved.
//

import Foundation
import UIKit
import SystemConfiguration.CaptiveNetwork
import FirebaseStorageUI
import FirebaseAuth
import FirebaseFirestore
import SDWebImage
import AWSMobileClient
import AWSS3


var currentCountryCode      = "84"
var currentLang             = "vi"
let kCircuitBreakerProductID = "llcobqwii9fc9y73"

enum TYPE_HOME {
    case DEMO, DEMO_ACCOUNT, NORMAL
}

enum DEVICE_GROUP: Int {
    case NONE_SMART, IR_SMART, SENSOR, OTHER_SMART
}

enum TYPE_ROOM: Int {
    case NORMAL = 3, NEW, RELATE, HOME
}

enum NEW_TYPE_ROOM: Int {
    case NORMAL = 3, FLOOR, RELATE, HOME
}

enum ModeScan: Int {
    case APMode = 0, EZMode, QRMode, TUYA_DEVICE
}

enum TYPE_CURTAIN: Int {
    case CURTAIN_FULL = 0, CURTAIN_LEFT = 1, CURTAIN_RIGHT = 2, GATE_FULL = 3, GATE_LEFT = 4, GATE_RIGHT = 5, CURTAIN_UP = 7, ROLLING_DOOR = 10
}

enum DEVICE_HOMEGY: Int {
    case UNKNOW = -1, LIGHT_NORMAL, FAN , AIRCONDITIONAL, TELEVISION, LIGHT_RGB, SWITCH_1, SWITCH_2, SWITCH_3, SWITCH_4, CURTAIN, CAMERA, SENSOR_DOOR, SENSOR_MOVE, SMART_IR, LIGHT_WHITE, ELECTRIC_HEATER, SDK_AIRCONDITIONAL, SDK_TELEVISION, SDK_FAN,ROLLING_DOOR, SENSOR_ENVIRONMENT, DOUBLE_CURTAIN,SMART_LOCK, SDK_REMOTE, APTOMAT,ALARM,ROBOT,GATE_WAY,SENSOR_WATER,SENSOR_SMOKE,SMART_PLUG,SCENARIOS_BUTTON,ROLLING_CURTAIN,SDK_SPEAKER,SDK_DVB,AUTO_GATE_DOOR,APTOMAT_NORMAL,REPEATER_ZIGBEE,AUTO_GATE_DOOR_50,SMART_DOOR_BELL,SWITCH_CURTAIN,SWITCH_ROLLING_CURTAIN, SENSOR_LIFE_BEING
}

func isSDKIR (_ typeHomegy: DEVICE_HOMEGY) -> Bool {
    return typeHomegy == .SDK_AIRCONDITIONAL || typeHomegy == .SDK_TELEVISION || typeHomegy == .SDK_FAN || typeHomegy == .SDK_REMOTE || typeHomegy == .SDK_SPEAKER || typeHomegy == .SDK_DVB
}

func isCurtainGate (_ typeHomegy: DEVICE_HOMEGY) -> Bool {
    return typeHomegy == .AUTO_GATE_DOOR || typeHomegy == .AUTO_GATE_DOOR_50 || typeHomegy == .CURTAIN || typeHomegy == .ROLLING_CURTAIN || typeHomegy == .ROLLING_DOOR || typeHomegy == .SWITCH_ROLLING_CURTAIN || typeHomegy == .SWITCH_CURTAIN || typeHomegy == .DOUBLE_CURTAIN
}

func isAutoGateDoor (_ typeHomegy: DEVICE_HOMEGY) -> Bool {
    return typeHomegy == .AUTO_GATE_DOOR || typeHomegy == .AUTO_GATE_DOOR_50
}

func isSDKSceneIR (_ typeHomegy: DEVICE_HOMEGY) -> Bool {
    return typeHomegy == .SDK_AIRCONDITIONAL || typeHomegy == .SDK_TELEVISION || typeHomegy == .SDK_FAN
}

func isFastControl(_ typeHomegy: DEVICE_HOMEGY) -> Bool {
    return typeHomegy == .LIGHT_NORMAL || typeHomegy == .FAN || typeHomegy == .ELECTRIC_HEATER || typeHomegy == .SWITCH_1
}


func isNewAlarm (_ productID: String) -> Bool {
    return productID ==  "ycb5bynctn1clibx" || productID == "hmwihz7cv14xuhdj"
}

func isNewIR (_ productID: String) -> Bool {
    return "il7dykijrpe6wh7f" == productID || productID == "u2lqzbfqthwulaa5" || productID == "g4epfqle2vmfaxb8" || productID == "qzktzhehinzsz2je" || productID == "r1c3ema099ia5no3"
    || productID == "lplun31mo1xaonwz" || productID ==  "afn1fbbvbbnalqba" || "91aksdftymyl3bol" == productID || "f1ndwqgiiywxlb4m,0000005g2y,0000005g2z,0000005g2s,nmpejc607a8u1cim,000000ey2b,000000ey2c,000000ey25,tvdnv2rbndpqhjfj".contains(productID)
}

func isGateWayAlarm (_ productID: String) -> Bool {
    return productID == "egz7wwabtvauzccb"
}

func isSensorDoorZigbee (_ productID: String) -> Bool {
    return productID == "iae6aybq" || productID == "epni2jgy" 
}

func isSensorMoveZigbee (_ productID: String) -> Bool {
    return "u6uejz21,vabmu0bo,no6i4e8u".contains(productID)
}

func getStringRepeatTime(_ arrayTime: [Int]) -> String {
    var repeatTime = [String]()
    for (index,reptime) in arrayTime.enumerated() {
        if reptime == 1 {
            if index == 0 {
                repeatTime.append("CN")
            } else {
                repeatTime.append("\(index + 1)")
            }
        }
    }
    if repeatTime.count > 0 {
        return repeatTime.count == 7 ? "Tất cả các ngày":"Lặp lại mỗi \(repeatTime.contains("CN") ? "":"thứ ")\(repeatTime.joined(separator: ","))"
    } else {
        return "Thực hiện 1 lần"
    }
}

func isGateWay( productID: String) -> Bool {
    return productID == "7zjewx91"
}

func isDeviceLight(_ deviceType: DEVICE_HOMEGY) -> Bool {
    return deviceType == DEVICE_HOMEGY.LIGHT_RGB || deviceType == DEVICE_HOMEGY.LIGHT_WHITE || deviceType == DEVICE_HOMEGY.LIGHT_NORMAL
}

func isDeviceCanGroup(_ deviceType: DEVICE_HOMEGY) -> Bool {
    return deviceType == DEVICE_HOMEGY.LIGHT_RGB || deviceType == DEVICE_HOMEGY.LIGHT_WHITE 
}

func isSensorDevice(_ deviceType: DEVICE_HOMEGY) -> Bool {
    return deviceType == DEVICE_HOMEGY.CAMERA || deviceType == DEVICE_HOMEGY.SENSOR_DOOR || deviceType == DEVICE_HOMEGY.SENSOR_MOVE || deviceType == .SENSOR_ENVIRONMENT || deviceType == .SENSOR_WATER || deviceType == .SENSOR_SMOKE
}

func isSwitchDevice (_ deviceType: DEVICE_HOMEGY) -> Bool {
    return deviceType.rawValue >= DEVICE_HOMEGY.SWITCH_1.rawValue && deviceType.rawValue <= DEVICE_HOMEGY.SWITCH_4.rawValue
}

func isFan (_ deviceType: DEVICE_HOMEGY) -> Bool {
    return deviceType == .FAN || deviceType == .SDK_FAN
}

func isAirConditioner (_ deviceType: DEVICE_HOMEGY) -> Bool {
    return deviceType == .AIRCONDITIONAL || deviceType == .SDK_AIRCONDITIONAL
}

func getNameRealDevice (_ deviceType: DEVICE_HOMEGY) -> String {
    if isFan(deviceType) {
        return "bg_fan"
    } else if isAirConditioner(deviceType) {
        return "bg_airConditioner"
    } else if isDeviceLight(deviceType) {
        return "bg_light"
    } else if deviceType == .CURTAIN || deviceType == .SWITCH_CURTAIN || deviceType == .DOUBLE_CURTAIN {
        return "bg_curtain_"
    } else if deviceType == .AUTO_GATE_DOOR || deviceType == .AUTO_GATE_DOOR_50 {
        return "bg_gate_"
    } else if deviceType == .ROLLING_DOOR {
        return "bg_rolling_door_"
    } else if deviceType == .ROLLING_CURTAIN || deviceType == .SWITCH_ROLLING_CURTAIN {
        return "bg_rolling_curtain_"
    }
    return ""
}

func removeSpecialChars(text: String) -> String {
    let okayChars : Set<Character> =
        Set("abcdefghijklmnopqrstuvwxyz ABCDEFGHIJKLKMNOPQRSTUVWXYZ1234567890")
    return String(text.filter {okayChars.contains($0) })
}

func isNewRGB (_ productID: String) -> Bool {
    let array = ["uuA2N4dyCeYlcvqA","WVy6k8Lc6g0sHYC5","bcuobg1jjmtxmesx","bIovIDMEC0SdkqZD"]
    for idProduct in array {
        if idProduct.lowercased() == productID.lowercased() {
            return true
        }
    }
    return false
}

func getDpLight(_ dp: String, _ productID: String) -> String {
    let isNewLight = isNewRGB(productID)
    if let dpValue = Int(dp) {
        return (isNewLight || "zfbj19qm,szfpeatw,ijsj2evj,nvaik6gk,8evra4gu".contains(productID)) ? "\(dpValue - 19)" : dp
    }
    return dp
}

func isSmartCurtain( _ productID: String) -> Bool {
    return "550grkojy40jodv0,tooki4o4vw11csik,81yz6mzadbcqxyuh,f4jrc6yn2pfqhnco,XS76BY5Q1uKO6gjC,ua8uj3eddhiuwztg,6xcxkh0u2uvfhrog,aafiu1igahq1yafi,jajzq6xzk6r2etxg,ol5jlkkr,4D47uCTGNqKBSdHm,b9oa3zocv4qq47iy".lowercased().contains(productID.lowercased())
}

func dpPowerGoRobot( _ productID: String) -> String? {
    if "91pqkkdieba3hd3q".contains(productID) {
        return "4"
    }
    if "mxo74s0uyx9zzdyl".contains(productID) {
        return "2"
    }
    if "5ajei2afwuyqfqs4".contains(productID) {
        return "25"
    }
    if "bvcx2bum8jsb4zra".contains(productID) {
        return "101"
    }
    
    return ("zlxrskpxkuwxwjae" == productID || isRobotFikoF1S(productID)) ? "1" : (isRobotFikoF6(productID) ? "2"  : nil)
}

func isRobotFikoF6( _ productID: String) -> Bool {
    return "egjnybqi0m6umamk,jd2hpvaijdpqr6nk".contains(productID)
}

func isRobotHubert( _ productID: String) -> Bool {
    return "5ajei2afwuyqfqs4,bvcx2bum8jsb4zra,mxo74s0uyx9zzdyl".contains(productID)
}

func isRobotFikoF1S( _ productID: String) -> Bool {
    return "ni9c3fn9spagiavt" == productID
}

func isRobotLiectroux( _ productID: String) -> Bool {
    return "jd2hpvaijdpqr6nk" == productID
}

func isSmartCurtainLovo( _ productID: String) -> Bool {
    return "tooki4o4vw11csik,f4jrc6yn2pfqhnco,ua8uj3eddhiuwztg,6xcxkh0u2uvfhrog,aafiu1igahq1yafi".contains(productID)
}

func getStateCurtain(_ state: String, _ productID: String) -> String {
    return isSmartCurtain(productID) ? (state == "on" ? "open": "close") : state
}

func randomString(length: Int) -> String {
    let letters = "ABCDEF0123456789"
    return String((0..<length).map{ _ in letters.randomElement()! })
}

func getDPCurtain(_ productID: String) -> String {
    return productID.lowercased() != "4D47uCTGNqKBSdHm".lowercased() ? "1" : "101"
}

func convertStringToDict(_ input: String?) -> Dictionary<String, Any>? {
    if let jsonText = input, let data = jsonText.data(using: .ascii) {
        do {
            return try JSONSerialization.jsonObject(with: data, options: []) as? [String:AnyObject]
        } catch let error as NSError {
            print(error)
        }
    }
    return nil
}

func convertDictToString(_ dictionary: Dictionary<AnyHashable, Any>?) -> String? {
    if let dict = dictionary, let theJSONData = try?  JSONSerialization.data(
        withJSONObject: dict,
        options: .prettyPrinted
    ),
    let theJSONText = String(data: theJSONData,
                             encoding: String.Encoding.ascii) {
        return theJSONText
    }
    return nil
}

func stringToBytes(_ string: String) -> [UInt8]? {
    let length = string.count
    if length & 1 != 0 {
        return nil
    }
    var bytes = [UInt8]()
    bytes.reserveCapacity(length/2)
    var index = string.startIndex
    for _ in 0..<length/2 {
        let nextIndex = string.index(index, offsetBy: 2)
        if let b = UInt8(string[index..<nextIndex], radix: 16) {
            bytes.append(b)
        } else {
            return nil
        }
        index = nextIndex
    }
    return bytes
}

func isMediaDevice(_ deviceType: DEVICE_HOMEGY) -> Bool {
    return deviceType == .SMART_IR || deviceType == .GATE_WAY
}

func getNameDeviceHomegy(_ deviceType: DEVICE_HOMEGY) -> String {
    if deviceType != .UNKNOW {
        let arrayIcon = ["Đèn", "Quạt" , "Điều hoà", "TV", "Đèn đổi màu", "Mặt công tắc 1", "Mặt công tắc 2", "Mặt công tắc 3", "Mặt công tắc 4", "Rèm ngang", "Camera", "Cảm biến cửa", "Cảm biến chuyển động", "IR","Đèn trắng","Bình nóng lạnh", "Điều hoà", "TV","Quạt điều khiển","Cửa cuốn","Cảm biến môi trường","Rèm đôi","Khoá cửa","Remote","Aptomat đo điện","Báo động","Robot hút bụi","Gateway","Cảm biến tràn nước","Cảm biến khói","Ổ cắm","Công tắc kịch bản","Rèm cuốn","Loa","Đầu kỹ thuật số","Cửa cổng tự động","Aptomat thường","Kích sóng Zigbee","Cửa cổng tự động mở 50","Chuông cửa","Rèm ngang","Rèm cuốn", "Cảm biến hiện diện"]
        return arrayIcon[deviceType.rawValue]
    } else {
        return "defaultImage"
    }
}

func getIconDeviceHomegy(_ deviceType: DEVICE_HOMEGY) -> String {
    if deviceType != .UNKNOW {
        let arrayIcon = ["icon_light_normal", "icon_fan" , "icon_conditioning", "icon_tv", "icon_light", "icon_switch1", "icon_switch2", "icon_switch3", "icon_switch4", "icon_curtain", "icon_cam", "icon_door", "icon_move", "SMART_IR","icon_light_white","icon_heater", "icon_conditioning", "icon_tv","fan_remote","icon_rolling_door","icon_sensor_env","icon_double_curtain","ic_smartLock","ic_remote","icon_aptomat_me","icon_bell","icon_robot","icon_gateway","sensor_water","sensor_smoke","icon_socket","icon_scenario","icon_rolling_curtain","ic_sdk_speaker","ic_sdk_tvbox","icon_gate_lock","icon_atomat","ic_remote","icon_gate_50","icon_door_bell","icon_curtain","icon_rolling_curtain","icon_move"]
        return arrayIcon[deviceType.rawValue]
    } else {
        return "defaultImage"
    }
}


func getRealDeviceType (_ deviceType: DEVICE_HOMEGY, _ deviceID: String, _ dictSpecialDevice: Dictionary<String, Int>) -> DEVICE_HOMEGY {
    if dictSpecialDevice.keys.contains(deviceID), let typeServer = dictSpecialDevice[deviceID] {
        if !isCurtainGate(deviceType) && deviceType != .SWITCH_4 && deviceType != .SWITCH_3 {
            return deviceType
        }
        return DEVICE_HOMEGY(rawValue: typeServer) ?? deviceType
    }
    return deviceType
}

func toHex(_ valueInt: Int, _ numberCharactor: Int = 4) -> String {
    let hex = String(max(0, valueInt), radix: 16, uppercase: false)
    var newHex = hex
    if hex.count < numberCharactor {
        for _ in 0..<(numberCharactor - hex.count) {
            newHex = "0\(newHex)"
        }
    }
    return newHex
}

func initController(_ nameStoryBoard: String, _ nameClass: String) -> UIViewController? {
    let storyBoard = UIStoryboard(name: nameStoryBoard, bundle: nil)
    return storyBoard.instantiateViewController(withIdentifier: nameClass)
}

func isIdiomPad() -> Bool {
    return UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiom.pad
}

func screenSize() -> CGSize {
    return UIScreen.main.bounds.size
}

func codeError() {
    print("Error Coding: Function: \(#function), line: \(#line)")
}

func databasePath(_ name: String = "homegy_databaseHome.db") -> String {
    let paths = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true)
    let documentsDirectory =  paths[0]
    return (documentsDirectory as NSString).appendingPathComponent(name)
}

func isPhoneNumber(_ stringCheck: String?) -> Bool {
    if let stringInput = stringCheck {
        let character  = NSCharacterSet(charactersIn: "+0123456789").inverted
        let inputString = stringInput.components(separatedBy: character)
        return  stringInput == inputString.joined(separator: "") && stringInput.count > 8 && stringInput.count < 15
    }
    return false
}

func isEmail(_ stringCheck: String?) -> Bool {
    if let stringInput = stringCheck {
        do {
            let regex = try NSRegularExpression(pattern: "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}", options: .caseInsensitive)
            return regex.firstMatch(in: stringInput, options: NSRegularExpression.MatchingOptions(rawValue: 0), range: NSMakeRange(0, stringInput.count)) != nil
        } catch {
            
        }
    }
    return false
}


func appDelegate() -> AppDelegate? {
    if let appDelegate  = UIApplication.shared.delegate as? AppDelegate {
        return appDelegate
    }
    return nil
}

func showLoading(_ isBlockUI: Bool = false) {
    
}

func dismissLoading () {
    
}


func isContainSpecialCharactor(specialCharacter: String ,_ input: String) -> Bool {
    let characterset = CharacterSet(charactersIn: specialCharacter)
    if input.rangeOfCharacter(from: characterset) != nil {
        return true
    }
    return false
}

func playInYoutube(youtubeId: String) {
    if let youtubeURL = URL(string: "youtube://\(youtubeId)"),
       UIApplication.shared.canOpenURL(youtubeURL) {
        // redirect to app
        UIApplication.shared.open(youtubeURL, options: [:], completionHandler: nil)
    } else if let youtubeURL = URL(string: "https://www.youtube.com/watch?v=\(youtubeId)") {
        // redirect through safari
        UIApplication.shared.open(youtubeURL, options: [:], completionHandler: nil)
    }
}

func openFacebook() {
    let pageId =  "107682987341693"
    let pageName = "NhaThongMinhHomegy"
    guard let facebookURL = URL(string: "fb://page/?id=\(pageId)") else {
        guard let webpageURL = URL(string: "http://facebook.com/\(pageName)/") else {
            return
        }
        UIApplication.shared.open(webpageURL, options: [:], completionHandler: nil)
        return
    }
    
    if (UIApplication.shared.canOpenURL(facebookURL)) {
        UIApplication.shared.open(facebookURL, options: [:], completionHandler: nil)
    } else {
        guard let webpageURL = URL(string: "http://facebook.com/\(pageName)/") else {
            return
        }
        UIApplication.shared.open(webpageURL, options: [:], completionHandler: nil)
    }
}

func showAlertView (_ title: String?, _ message: String?, _ arrayTitleButtons:[String]?, _ cancelTitle: String? ,_ styleAlert: UIAlertController.Style = .alert, _ complete: ((Int) -> Void)? = nil) {
    showAlertView(title, message, arrayTitleButtons, cancelTitle, styleAlert, nil, nil, complete, nil)
}

func showConfirmRemove (_ message: String, _ complete: @escaping (()-> ())) {
    showAlertView("Thông báo", message, ["Xoá"], "Huỷ bỏ", .alert) { (index) in
        if index != -1 {
            complete()
        }
    }
}

func showAlertView(_ title: String?, _ message: String?, _ arrayTitleButtons:[String]?, _ cancelTitle: String? ,_ styleAlert: UIAlertController.Style, _ placeHolder:[String]?,_ currentValueTextInput:[String]?, _ complete: ((Int) -> Void)?, _ completeText: (([String]?) -> Void)?) {
    let alertController = UIAlertController(title: title, message: message, preferredStyle: styleAlert)
    
    let cancelAction = UIAlertAction(title: cancelTitle, style: .cancel, handler:{ _ in
        if let complete = complete {
            complete(-1)
        } else if let complete = completeText {
            complete(currentValueTextInput)
        }
    })
    alertController.addAction(cancelAction)
    if let arrayTitle = arrayTitleButtons {
        for index in 0..<arrayTitle.count {
            let buttonAction = UIAlertAction(title: arrayTitle[index], style: .default, handler: { _ in
                if let complete = complete {
                    complete(index)
                }  else if let complete = completeText {
                    var textOutput = [String]()
                    if let allTextFields = alertController.textFields, allTextFields.count > 0 {
                        for textField in allTextFields {
                            textOutput.append(textField.text ?? "")
                        }
                    }
                    complete(textOutput)
                }
            })
            alertController.addAction(buttonAction)
        }
    }
    if let placeHolderTextFields = placeHolder, placeHolderTextFields.count > 0 {
        for i in 0..<placeHolderTextFields.count {
            alertController.addTextField { (textField) in
                let placeHolderTf = placeHolderTextFields[i]
                textField.placeholder = placeHolderTf
                if let valueTf = currentValueTextInput?[i], valueTf.count > 0 {
                    textField.text = valueTf
                } else {
                    textField.text = nil
                }
                
            }
        }
    }
    if var topController = UIApplication.shared.delegate?.window??.rootViewController {
        while let presentedViewController = topController.presentedViewController {
            topController = presentedViewController
        }
        if let popover = alertController.popoverPresentationController {
            popover.sourceView = topController.view
            popover.sourceRect = CGRect(x: topController.view.bounds.midX, y: topController.view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        topController.present(alertController, animated: true, completion: nil)
    }
}

func parseSceneName(_ nameScene: String?) -> (String,Int) {
    let sceneName = nameScene ?? ""
    let arrComponent = sceneName.components(separatedBy: "_")
    if arrComponent.count == 2 {
        return (arrComponent.first ?? "",Int(arrComponent.last ?? "0") ?? 0)
    } else {
        return (sceneName,0)
    }
}

func saveAccountInfo(_ username: String, _ password: String) {
    
}

let S3BucketName = "bucketimagehgble"
let DefaultTransferUtilityKey = "Homegy_AUTH_KEY"
let DefaultDeleteImageKey = "Homegy_AUTH_KEY_delete"

func registerAuthentication(credentialsProvider: AWSCredentialsProvider) {
    if AWSS3TransferUtility.s3TransferUtility(forKey: DefaultTransferUtilityKey) != nil {
        return
    }
    let transferConfig = AWSS3TransferUtilityConfiguration()
    transferConfig.bucket = "bucketimagehgble"
    if let serviceconfiguration = AWSServiceConfiguration(region: .APSoutheast1, credentialsProvider: credentialsProvider) {
        AWSS3TransferUtility.register(with: serviceconfiguration, transferUtilityConfiguration: transferConfig, forKey: DefaultTransferUtilityKey)
    }
}
func saveImage(_ imageData: Data,_ nameWall: String) {
    registerAuthentication(credentialsProvider: AWSMobileClient.default())
    AWSS3TransferUtility.s3TransferUtility(forKey: DefaultTransferUtilityKey)?.uploadData(imageData, key: nameWall, contentType: "image/jpeg", expression: nil, completionHandler: { task, error in
        if let error = error {
            print("Upload failed with error: (\(error.localizedDescription))")
//            showToastError(error, "Đã có lỗi đồng bộ ảnh, vui lòng kiểm tra lại mạng và thử lại")
        }
    }).continueWith(block: { (task) -> Any? in
        if let error = task.error {
            print("Upload failed with error: (\(error.localizedDescription))")
//            showToastError(error, "Đã có lỗi đồng bộ ảnh, vui lòng kiểm tra lại mạng và thử lại")
        }
        return nil
    })
}


func saveImageThumb(_ image: UIImage, _ name: String, _ completed: @escaping((UIImage?)->())) {
    if  let topImage = UIImage(named: "top"),let mask = UIImage(named: "location2") {
        let size = image.size
        let targetSize = CGSize(width: 200, height: 200)
        let widthRatio  = targetSize.width  / size.width
        let heightRatio = targetSize.height / size.height
        let newSize = widthRatio < heightRatio ?  CGSize(width: size.width * heightRatio, height: size.height * heightRatio) : CGSize(width: size.width * widthRatio,  height: size.height * widthRatio)
        let rect = widthRatio < heightRatio ? CGRect(x: -(newSize.width - targetSize.width)/2, y: 0, width: newSize.width, height: newSize.height) : CGRect(x: 0, y: -(newSize.height - targetSize.height)/2, width: newSize.width, height: newSize.height)
        DispatchQueue.global(qos: .userInitiated).async {
            let renderer = UIGraphicsImageRenderer(size: targetSize)
            let newImage = renderer.image { context in
                image.draw(in: rect, blendMode: .normal, alpha: 1)
                mask.draw(in: CGRect(origin: .zero, size: targetSize), blendMode: .destinationIn, alpha: 1)
                topImage.draw(in:  CGRect(origin: .zero, size: targetSize), blendMode: .normal, alpha: 1)
            }
            saveImage(newImage, name, true)
            DispatchQueue.main.async {
                completed(newImage)
            }
        }
        
    } else {
        completed(image)
    }
}

func getPropertyObjc (object: Any, key: UnsafeRawPointer, defaultValue: Any) -> Any {
    if let property = objc_getAssociatedObject(object, key) {
        return property
    } else {
        objc_setAssociatedObject(object, key, defaultValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return defaultValue
    }
}

func setPropertyObjc (object: Any, key: UnsafeRawPointer, newValue: Any) {
    objc_setAssociatedObject(object, key, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
}

func loginFirebase(_ username: String, _ completed:@escaping ((String?)->())) {
    if isPhoneNumber(username) || isEmail(username) {
        let userNamefirebase = (isPhoneNumber(username) ? "homegy\(username)@homegy.vn" : username).lowercased()
        if let user = Auth.auth().currentUser, user.email == userNamefirebase {
            completed(nil)
            return
        }
        let passEncripted = DataManager.shared.hmac256(userNamefirebase, "1hgsjuybkoiygbjs1786539827867980")
        Auth.auth().signIn(withEmail: userNamefirebase, password: String(passEncripted.prefix(15))) { (result, error) in
            completed(error?.localizedDescription)
        }
    } else {
        completed("Tên đăng nhập phải là email hoặc số điện thoại!")
    }
}

func getRoom (_ roomID: String?) -> RoomHomegyModel? {
    if let roomID = roomID {
        if DataManager.shared.allRooms.count > 0 {
            for room in DataManager.shared.allRooms {
                if room.roomID == roomID {
                    return room
                }
            }
        }
    }
    return nil
}

func getWall (_ wallID: String?) -> WallHomegyModel? {
    if let wallID = wallID {
        if DataManager.shared.allWalls.count > 0 {
            for wall in DataManager.shared.allWalls {
                if wall.wallID == wallID {
                    return wall
                }
            }
        }
    }
    return nil
}

func saveImage(_ image: UIImage,_ name: String, _ isToLocal: Bool) {
    
    guard let data = image.jpegData(compressionQuality: 0.7) ?? image.pngData() else {
        return
    }
    guard let directory = try? FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: false) as URL else {
        return
    }
    do {
        let url = directory.appendingPathComponent("homegy_\(name)")
       try data.write(to: url)
    }
    catch {
       print(error)
    }
    if isToLocal {
        return
    }
    let storeRef = Storage.storage().reference()
    let reference = storeRef.child("\(name)")
    let metadata = StorageMetadata()
    metadata.contentType = "image/jpeg"
    let _ = reference.putData(data, metadata: metadata) { (metadata, error) in
        guard let metadata = metadata else {
            // Uh-oh, an error occurred!
            //showToastError(error, "Đã có lỗi đồng bộ ảnh, vui lòng kiểm tra lại mạng và thử lại")
            return
        }
        // Metadata contains file metadata such as size, content-type.
        let size = metadata.size
        print(size)
    }
}

func isViewVisible(_ viewCheck: Any) -> Bool {
    if let view = viewCheck as? UIView, let parentController = view.parentViewController {
        return parentController.isViewLoaded && parentController.view.window != nil
    }
    if let parentController = viewCheck as? UIViewController {
        return parentController.isViewLoaded && parentController.view.window != nil
    }
    return false
}

extension UIView {
    var parentViewController: UIViewController? {
        var parentResponder: UIResponder? = self
        while parentResponder != nil {
            parentResponder = parentResponder?.next
            if let viewController = parentResponder as? UIViewController {
                return viewController
            }
        }
        return nil
    }
}
