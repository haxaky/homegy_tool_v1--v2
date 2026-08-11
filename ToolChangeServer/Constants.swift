//
//  Constants.swift
//  HomeGy
//
//  Created by IMAC on 8/3/19.
//  Copyright © 2019 TTV. All rights reserved.
//

import Foundation
import UIKit
import AWSCore

let IOT_ENDPOINT_DS = "wss://a2376tec8bakos-ats.iot.ap-southeast-1.amazonaws.com/mqtt"
let IDENTITY_POOL_ID_DS = "ap-southeast-1:bd253324-611f-492a-830f-8dbf85e59669"
let CERTIFICATE_ID_DS = "6d605d6b0dada31f2dee4b2b41681d2c532ca8c82663f74f121ed446d378c22e"
//let ARN_CERTIFICATE_DS = "arn:aws:iot:ap-southeast-1:918774174961:cert/6d605d6b0dada31f2dee4b2b41681d2c532ca8c82663f74f121ed446d378c22e"
let ARN_CERTIFICATE_DS = "arn:aws:iot:ap-southeast-1:918774174961:cert/0e97cd9a1ee0fbe8170d2d108f194139eb275a8f22817732273955655d7975fb"
let POLICY_NAME_DS = "aws-test"


//Account Homegy
let IOT_ENDPOINT_HC = "wss://a1i465rylwjuwn-ats.iot.ap-southeast-1.amazonaws.com/mqtt"
let IDENTITY_POOL_ID_HC = "ap-southeast-1:efd83d61-8f85-41d8-9948-f3b1264a3576"
let CERTIFICATE_ID_HC = "912ec97a119071a5b50180d37857fa97408aefeba4d7206d5135f2182fcb1d0a"
let ARN_CERTIFICATE_HC = "arn:aws:iot:ap-southeast-1:391060168600:cert/912ec97a119071a5b50180d37857fa97408aefeba4d7206d5135f2182fcb1d0a"
let POLICY_NAME_HC = "awshomegypolicy"
let ACCOUNT_DS = false

let AWS_REGION = AWSRegionType.APSoutheast1
let IOT_ENDPOINT = ACCOUNT_DS ? IOT_ENDPOINT_DS : IOT_ENDPOINT_HC
let IDENTITY_POOL_ID = ACCOUNT_DS ? IDENTITY_POOL_ID_DS : IDENTITY_POOL_ID_HC
let CERTIFICATE_ID = ACCOUNT_DS ? CERTIFICATE_ID_DS : CERTIFICATE_ID_HC
let ARN_CERTIFICATE = ACCOUNT_DS ? ARN_CERTIFICATE_DS : ARN_CERTIFICATE_HC
let POLICY_NAME = ACCOUNT_DS ? POLICY_NAME_DS : POLICY_NAME_HC

let kMaxAddress             = "maxAddress"
let kMaxGroupAddress        = "maxGroupAddress"
let kMaxSceneAddress        = "maxSceneAddress"
let kAccountInfo            = "accountInfo"
let kappkey                 = "appkey"
let kivIndex                = "ivIndex"
let kappkeyIndex            = "appkeyIndex"
let knetkey                 = "netkey"
let knetkeyIndex            = "netkeyIndex"
let kdeviceKey              = "deviceKey1"
let kdeviceGW2Key           = "deviceKey2"
let ktype                   = "type"
let ksender                 = "sender"
let ksenderId               = "senderid"
let kGateWay                = "gateWay"
let kDevice                 = "devices"
let kFailed                 = "failed"
let kScene                  = "scenes"
let kpos                    = "pos"
let kposCorner              = "posCorner"
let kposMask                = "posMask"
let kiconScene              = "iconScene"
let kstickScene             = "stickScene"
let ksceneType              = "sceneType"
let kpid                    = "pid"
let kelements               = "elements"
let kdpID                   = "dpID"
let kgroupID                = "groupID"
let kprovider               = "provider"
let kprovision              = "provision"
let kRooms                  = "rooms"
let kWalls                  = "walls"
let klistAudioInfos         = "listAudioInfos"
let klistIDSwitchInterStair = "listIDSwitchInterStair"
let klistIDAtomatIR         = "listIDAtomatIR"
let klistIDDoorSensorCurtain = "listIDDoorSensorCurtain"
let kdoubleCurtainInfo      = "doubleCurtainInfo"
let kname                   = "name"
let kIPLocal                = "ipLocal"
let kNameWifi               = "nameWifi"
let klock                   = "lock"
let kttl                    = "ttl"
let krelay                  = "relay"
let kstate                  = "state"
let kisMaster               = "isMaster"
let kversion                = "version"
let kParentID               = "parentID"
let kLed                    = "led"
let kRole                   = "role"
let kIsLocal                = "isLocal"
let kdeviceID               = "deviceID"
let klistGroups             = "listGroups"
let ksubDeviceId            = "subDeviceId"
let kdemoTurnOn             = "demoTurnOn"
let kdeviceType             = "deviceType"
let kdeviceGroup            = "deviceGroup"
let ktypeImage              = "typeImage"
let klastPercent            = "lastPercent"
let ktypeAnimation          = "typeAnimation"
let ktimeAnimation          = "timeAnimation"
let kLocalKey               = "localKey"
let kDeviceKey              = "deviceKey"
let kdictDPs                = "dictDPs"
let kdictName               = "dictName"
let kdictMeta               = "dictMeta"
let kdictSpecialDev         = "dictSpecialDev"
let kEntityID               = "entityID"
let kEntityType             = "entityType"
let kExpr                   = "expr"
let kActionExecutor         = "actionExecutor"
let kcode                   = "code"
let kexecutorProperty       = "executorProperty"
let kaddress                = "address"
let kgateway2               = "gateway2"
let kgateway1               = "gateway1"
let kmacAddress             = "macaddress"
let kListHomes              = "listHomes"
let khomeid                 = "homeid"
let kdeviceAddress          = "deviceAddress"
let kelementAddress         = "elementAddress"
let ksceneID                = "sceneID"
let kconditions             = "conditions"
let kactions                = "actions"
let kpreconditions          = "preconditions"
let krecomDescription       = "recomDescription"
let kHanet                  = "Hanet"
let kprovisioners           = "provisioners"
let kRefreshToken           = "refresh_token"
let kToken                  = "access_token"
let kPageIndex              = "pageIndex"
let kpageSize               = "pageSize"
let kLinkRTSP               = "linkRTSP"
let kstart                  = "start"
let kend                    = "end"
let kIsWifi                 = "isWifi"
let kcauseType              = "causeType"
let kcauseID                = "causeId"
let keventType              = "eventType"
let ktime                   = "time"

// Message
let kMessageError                   = "DefaultMessageError".localized
let kMessageLoginFailed             = "LoginFailed".localized
let kMessageInvalidInput            = "InvalidInput".localized
let kMessageGetVerifyCodeError      = "GetVerifyCodeError".localized
let kRegister                       = "Register".localized
let kLogin                          = "Login".localized
let kServiceAgreement               = "Service Agreement".localized
let kPrivacyPolicy                  = "Privacy Policy".localized
let kVerifyViaSMS                   = "VerifyViaSMS".localized
let kForgotPass                     = "ForgotPass".localized
let kMessageSentVerifyCode          = "Verification code has been sent to: ".localized
let kMessageRegisterError           = "Register error".localized
let kMessageErrorServer             = "Error: ".localized
let kMessageUpdateSuccessed         = "Cập nhật thành công."
let kMessageUpdateFailed            = "Cập nhật không thành công, vui lòng thử lại!"
let kTitleAlert                     = "Thông báo"
let kErrorNetwork                   = "Vui lòng kiểm tra lại kết nối mạng, hoặc thử lại sau!"

let TEST = false
let MAX_RETRY   = 5
let kChangeRoleSetting = "ChangeRoleSetting"
let kChangeRoleSettingOff = "OffChangeRoleSetting"
let kIsSignout                      = "isSignOut"
let mainColor               = UIColor(red: 0.264, green: 0.635, blue: 0.385, alpha: 1)
let grayColor               = UIColor(red: 210/255.0, green: 210/255.0, blue: 210/255.0, alpha: 1)
let defaultImage            = UIImage(named: "icon_tab_user")
let kDurationLongPress      = 1.2
let kWidthDeviceWall        = 34
let arrayWhiteScene = ["000e0d00002e03e8000000c80000","010e0d0000840000000003e801f4","020e0d0000e80383000003e803e8","030e0d00001403e8000001f401f4"]
let arrayColorScene = ["040e0d00002503e802e500000000","050e0d000026013603e800000000","060e0d00001003e8032c00000000","070e0d0000e202b102c200000000"]
let arrayColorSceneCurrent = ["bd76000168ffff","fffcf70168ffff","cf38000168ffff","3855b40168ffff"]

let MAX_RETRY_AWS = 5
let SENDER_APP_VIA_LOCAL_HC     = 3
let SENDER_APP_VIA_CLOUD        = 12
let SENDER_APP_VIA_CLOUD_HC     = 1
let SENDER_HC_VIA_LOCAL         = 10
let SENDER_HC_VIA_CLOUD         = 11
let TYPE_APP_SEND_CHANGE_INFO_WIFI                          = 99
let TYPE_APP_SEND_INFO_INIT                                 = 100
let TYPE_HC_REPONSE_REVICE_INFO_INIT_SUCCESS                = 101
let TYPE_HC_REPONSE_PROCESS_INFO_INIT_SUCCESS               = 102
let TYPE_HC_REPONSE_PROCESS_INFO_INIT_ERROR_WIFI            = 103
let TYPE_HC_REPONSE_PROCESS_INFO_INIT_ERROR_INTERNET        = 104
let TYPE_HC_REPONSE_PROCESS_INFO_INIT_ERROR_AWS_SUBCRI      = 105
let TYPE_APP_SEND_INFO_MESH_NETWORK                         = 106
let TYPE_HC_REPONSE_REVICE_INFO_MESH_NETWORK_SUCCESS        = 107
let TYPE_HC_REPONSE_PROCESS_INFO_MESH_NETWORK_UNSUCCESS     = 108

enum TYPE_EVENT_HISTORY: Int8 {
    case UNKNOW = 0, CONTROL_DEVICE, ON_OFFLINE, ADD_DEVICE, REMOVE_DEVICE, LOCK_KIDS, LOCK_AGENCY, ACTIVE_SCENE, TURN_SCENE
}

enum TYPE_CAUSE_HISTORY: Int8 {
    case FROM_DEVICE = 0, APP_CONTROL, GROUP_CONTROL, SCENE_CONTROL, SYN_HC, UNKNOW
}

enum TYPE_DEVICE_SCENE: Int {
    case ALL, WIFI, BLE, NONE
}

enum TYPE_VERIFY_CODE {
    case REGISTER, LOGIN_VIA_SMS, FORGOT_PASS, CHANGE_PASS, CHANGE_MOBILE, CHANGE_EMAIL, CHANGE_SERVER
}

enum STATE_USER: Int {
    case SIGN_UP = 0, CREATE_IOT, CREATE_HOME
}



enum API_TYPE_GW: Int {
    case FEEDBACK_GATEWAY = 1,
         ADD_DEVICE,
         DELETE_DEVICE ,
         CONTROL_DEVICE,
         ADD_SCENE,
         UPDATE_SCENE,
         DELETE_SCENE,
         CONTROL_SCENE,
         UPDATE_DEVICE,
         ADD_ROOM ,
         ADD_WALL,
         ADD_GROUP,
         DELETE_GROUP,
         CONTROL_GROUP,
         UPDATE_GROUP,
         ADD_GROUP_LINK,
         UPDATE_GROUP_LINK,
         DELETE_GROUP_LINK,
         GET_HISTORY_DEVICE_DP,
         DIM_SWITCH,
         LOCK_KIDS,
         LOCK_AGENCY,
         NOTIFY,
         PING,
         UPDATE_FIRM,
         ADD_GATEWAY,
         SETUP_TTL,
         SETUP_RELAY,
         GET_INFO_DEVICE,
         SHARE_HOME,
         FEED_BACK_SCENE_GROUP,
         UPDATE_GATEWAY,
         FORCE_REMOVE_SCENE,
         FORCE_REMOVE_GROUP
}

enum TYPE_CONDITION: Int {
    case NONE = 0 , ONE, ALL
}

enum TYPE_PAGE_SIZE: Int {
    case DEVICE = 0 , ROOMWALL, SCENE, GROUP, HOME, COUNT
}

enum TYPE_ACTION_ROOM {
    case ADD_SCENE, ADD_DEVICE, CHANGE_IMAGE, CHANGE_NAME, ADD_WALL, DELETE_WALL
}

enum PROVIDER_TYPE: Int {
    case HOMEGY_WIFI = 0,HOMEGY_ZIGBEE,HOMEGY_BLE, TUYA_WIFI,TUYA_ZIGBEE,TUYA_BLE,AQARA_WIFI,AQARA_ZIGBEE,AQARA_BLE,XIAOMI_WIFI,XIAOMI_ZIGBEE,XIAOMI_BLE,CAMERA_HANET
}

enum TYPE_ADDRESS: Int {
    case DEVICE = 0, SCENE, GATE_WAY
}

