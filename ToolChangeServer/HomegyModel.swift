//
//  FloorModel.swift
//  HomeGy
//
//  Created by IMAC on 8/4/19.
//  Copyright © 2019 TTV. All rights reserved.
//

import Foundation
import UIKit

class CameraRTSPModel {
    var name: String = ""
    var id: String = ""
    var link: String = ""
}

class HomeModel {
    var homeId: Int64       = -1
    var homeID: Int64    = -1
    var name                = "Homegy"
    var pageDevice          = 1
    var pageWallRoom        = 1
    var pageScene           = 1
    var typeHome: TYPE_HOME = .NORMAL
}

class DeviceUser {
    var address: UInt16 = 1
    var name: String = ""
    var uuid: String = ""
}

class RoomHomegyModel {
    var roomID: String   = ""
    var name            = "Phòng"
    var typeRoom: NEW_TYPE_ROOM = .NORMAL
    var listWallInfos       = [String]()
    var position: CGPoint   = .zero
    var pageIndex: Int = 1
    func copyObject() -> RoomHomegyModel {
        let roomHomegy = RoomHomegyModel()
        roomHomegy.roomID = self.roomID
        roomHomegy.typeRoom = self.typeRoom
        roomHomegy.listWallInfos = Array(self.listWallInfos)
        return roomHomegy
    }
}

class WallHomegyModel {
    var wallID: String   = "-1"
    var pos              = 0
    var listRoomInfos    = [RoomHomegyModel]()
    var listDeviceInfos  = [DeviceHomegyModel]()
    var pageIndex: Int  = 1
    func copyObject() -> WallHomegyModel {
        let wallHomegy = WallHomegyModel()
        wallHomegy.wallID = self.wallID
        var listRoomInfosCopy    = [RoomHomegyModel]()
        if self.listRoomInfos.count > 0 {
            for info in listRoomInfos {
                listRoomInfosCopy.append(info.copyObject())
            }
        }
        wallHomegy.listRoomInfos = listRoomInfosCopy
        return wallHomegy
    }
    
}

class DeviceHomegyModel {
    
    var deviceID = ""
    var deviceModelID = ""
    var subDeviceId = ""
    var demoTurnOn = true
    var deviceType: DEVICE_HOMEGY = .UNKNOW
    var deviceGroup: DEVICE_GROUP = .NONE_SMART
    var position: CGPoint = .zero
    var positionCorner = Array(repeating: CGPoint.zero, count: 4)
    var positionMask: [CGPoint] = [CGPoint]()
    var typeImage = -1
    var lastPercent = 50
    var typeAnimation = 0 { // 0: rèm mở 2 bên, 1 rèm mở trái, 2 rèm mở phải, 3 Rèm cuốn
        didSet {
            if typeAnimation <= 2 || typeAnimation == 7 {
                lastPercent = 50
            } else {
                lastPercent = 99
            }
        }
    }
    var timeAnimation = 10
    var name: String = ""
    
    func isLightDevice () -> Bool {
        return deviceType == .LIGHT_NORMAL || deviceType == .LIGHT_WHITE || deviceType == .LIGHT_RGB
    }
    
    func isEqualDevice (_ deviceCheck: DeviceHomegyModel) -> Bool { 
        return (deviceCheck.demoTurnOn == self.demoTurnOn) && (deviceCheck.deviceID == self.deviceID)
            && (deviceCheck.subDeviceId == self.subDeviceId) && (deviceCheck.positionCorner == self.positionCorner)
            && (deviceCheck.deviceType == self.deviceType) && (deviceCheck.positionMask == self.positionMask)
            && (deviceCheck.deviceGroup == self.deviceGroup) && (deviceCheck.typeImage == self.typeImage)
            && (deviceCheck.position == self.position) && (deviceCheck.typeAnimation == self.typeAnimation)
    }
    
    func copyDevice() -> DeviceHomegyModel {
        let deviceHomegy = DeviceHomegyModel()
        deviceHomegy.deviceID = self.deviceID
        deviceHomegy.deviceModelID = self.deviceModelID
        deviceHomegy.subDeviceId = self.subDeviceId
        deviceHomegy.demoTurnOn = self.demoTurnOn
        deviceHomegy.deviceType = self.deviceType
        deviceHomegy.deviceGroup = self.deviceGroup
        deviceHomegy.position = self.position
        if self.positionCorner.count > 0 {
            deviceHomegy.positionCorner.removeAll()
            deviceHomegy.positionCorner.append(contentsOf: self.positionCorner)
        }
        if self.positionMask.count > 0 {
            deviceHomegy.positionMask.removeAll()
            deviceHomegy.positionMask.append(contentsOf: self.positionMask)
        }
        deviceHomegy.typeImage = self.typeImage
        deviceHomegy.lastPercent = self.lastPercent
        deviceHomegy.typeAnimation = self.typeAnimation
        deviceHomegy.timeAnimation = self.timeAnimation
        deviceHomegy.name = self.name
        return deviceHomegy
    }
}

class FloorHomegyModelOld {
    var floorID: Int64      = 1
    var homeID: Int64       = -1
    var imageName           = ""
    var name                = ""
    var listRoomInfos       = [RoomHomegyModelOld]()
}

class RoomHomegyModelOld {
    var homeID: Int64   = -1
    var roomID: Int64   = -1
    var floorID: Int64  = -1
    var name            = "Phòng"
    var imageName       = ""
    var typeRoom: TYPE_ROOM = .NORMAL
    var listWallInfos       = [WallHomegyModelOld]()
    var listRoomInfos       = [RoomHomegyModelOld]()
    var position: CGPoint   = .zero
}

class DeviceHomegyModelOld {
    var deviceID = ""
    var subDeviceId = ""
    var demoTurnOn = true
    var deviceType: DEVICE_HOMEGY = .UNKNOW
    var deviceGroup: DEVICE_GROUP = .NONE_SMART
    var position: CGPoint = .zero
    var positionCorner = Array(repeating: CGPoint.zero, count: 4)
    var positionMask: [CGPoint] = [CGPoint]()
    var typeImage = -1
    var lastPercent = 50
    var typeAnimation = 0 { // 0: rèm mở 2 bên, 1 rèm mở trái, 2 rèm mở phải, 3 Rèm cuốn
        didSet {
            if typeAnimation <= 2 || typeAnimation == 7 {
                lastPercent = 50
            } else {
                lastPercent = 99
            }
        }
    }
    var timeAnimation = 10
    var name: String = ""
    
    func copyDevice() -> DeviceHomegyModelOld {
        let deviceHomegy = DeviceHomegyModelOld()
        deviceHomegy.deviceID = self.deviceID
        deviceHomegy.subDeviceId = self.subDeviceId
        deviceHomegy.demoTurnOn = self.demoTurnOn
        deviceHomegy.deviceType = self.deviceType
        deviceHomegy.deviceGroup = self.deviceGroup
        deviceHomegy.position = self.position
        if self.positionCorner.count > 0 {
            deviceHomegy.positionCorner.removeAll()
            deviceHomegy.positionCorner.append(contentsOf: self.positionCorner)
        }
        if self.positionMask.count > 0 {
            deviceHomegy.positionMask.removeAll()
            deviceHomegy.positionMask.append(contentsOf: self.positionMask)
        }
        deviceHomegy.typeImage = self.typeImage
        deviceHomegy.lastPercent = self.lastPercent
        deviceHomegy.typeAnimation = self.typeAnimation
        deviceHomegy.timeAnimation = self.timeAnimation
        deviceHomegy.name = self.name
        return deviceHomegy
    }
}

class WallHomegyModelOld {
    var wallID: Int64   = -1
    var homeID: Int64   = -1
    var roomID: Int64   = -1
    var floorID: Int64   = -1
    var imageName        = ""
    var listDeviceInfos = [DeviceHomegyModelOld]()
}
