//
//  Database.swift
//
//  Created by PhamSy on 11/19/18.
//  Copyright © 2018 SarahSnow. All rights reserved.
//
import UIKit
import Firebase
import AVFoundation

public class DatabaseManager: NSObject {
    static var db = Firestore.firestore()
    static let testlimit = 10
    static var isNexted = false
    var nextDocument: QueryDocumentSnapshot?

    class var shared : DatabaseManager {
        struct Static {
            static let instance : DatabaseManager = DatabaseManager()
        }
        return Static.instance
    }
    
    func configure() {
        DatabaseManager.db.settings.isPersistenceEnabled = true
    }
    
    @objc func getNextHomeInfo () {
        if let lastSnapshot = nextDocument {
            let next = DatabaseManager.db.collection("HomegyPro").limit(to: DatabaseManager.testlimit).start(afterDocument: lastSnapshot)
            self.getAllHomeInfo(next)
        }
    }
    
    func getAllHomeInfo (_ query: Query?) {
        //.limit(to: 100)
        let newQuery = query ?? DatabaseManager.db.collection("HomegyPro").limit(to: DatabaseManager.testlimit)
        newQuery.addSnapshotListener { snapshot, error in
            guard let snapshot = snapshot else {
                print("Not found")
                return
            }
            let allDocuments = snapshot.documents
            self.nextDocument = allDocuments.last
            if allDocuments.count > 0 {
                let dispatchGroup = DispatchGroup()
                for document in allDocuments {
                    if let homeID = Int64(document.documentID), homeID > 10 {
                        dispatchGroup.enter()
                        DispatchQueue.main.dispatchMainIfNeeded {
                            self.processDataFirebase(dictRoomInfo: document.data(), homeID) {
                                dispatchGroup.leave()
                            }
                        }
                    }
                }
                dispatchGroup.notify(queue: .main) {
                    self.getNextHomeInfo ()
                }
            }
            
        }
    }
    
    func firebaseSyncHomeInfo(_ homeID: Int64,_  callBack:@escaping((Bool) -> Void)) {
        DatabaseManager.db.collection("HomegyPro").document("\(homeID)").getDocument(source: .default) { (homeInfo, error) in
            if let dictRoomInfo = homeInfo?.data() {
//                if let theJSONData = try? JSONSerialization.data(
//                    withJSONObject: dictRoomInfo,
//                    options: [.prettyPrinted]) {
//                    let theJSONText = String(data: theJSONData,
//                                             encoding: .utf8)
//                    print("JSON string = \(theJSONText!)")
//                    let activityViewController = UIActivityViewController(activityItems: [theJSONText], applicationActivities: nil)
//                    if let appDelegate  = UIApplication.shared.delegate , let windowApp = appDelegate.window {
//                        windowApp?.rootViewController?.present(activityViewController, animated: true, completion: nil)
//                    }
//                }
//                return
                self.processDataFirebase(dictRoomInfo: dictRoomInfo, homeID) {
                    callBack(true)
                }
            } else {
                callBack(false)
            }
        }
    }
    
    func processDataFirebase(dictRoomInfo: Dictionary<String, Any>,_ homeID: Int64, _ callBack:@escaping(() -> Void)) {
        
        var listFloorModel = [FloorHomegyModelOld]()
        var dictRealCurtains = Dictionary<String, String>()
        var dictDoubleCurtains = Dictionary<String, String>()
        var dictShareAccount = Dictionary<String, Any>()
        var dictSpecialDevice = Dictionary<String, Int>()
        var listIDSwitchInterStair = [String]()
        var listIDAtomatIR = [String]()
        var listIDDoorSensorCurtain = [String]()
        var listAudioInfos = [String]()
        var listRTSPInfos = [String]()
        var dictRoomWallInfo = Dictionary<String, Any>()
        var currentPages: [Int] = [0,0,0,0]

        
        AWSDataManager.shared.createHome(homeID) { message in
            if message == nil {
                let arrayKeys = dictRoomInfo.keys
                var dictFloor = Dictionary<String,Dictionary<String,String>>()
                var dictSubRoom = Dictionary<String,Dictionary<String,String>>()
                var arrayScenes = [Dictionary<String, String>]()
                if arrayKeys.count > 0 {
                    for key in arrayKeys {
                        if key.count > 2 {
                            let components = key.components(separatedBy: "_")
                            if key.hasSuffix("_w") {
                                if components.count == 3 {
                                    var dictRoomWall = dictFloor["\(components[0])"] ?? Dictionary<String,String>()
                                    dictRoomWall[components[1]] = (dictRoomInfo[key] as? String) ?? ""
                                    dictFloor["\(components[0])"] = dictRoomWall
                                }
                            } else if key.hasSuffix("_srw") {
                                if components.count == 3 {
                                    var dictRoomWall = dictSubRoom["\(components[0])"] ?? Dictionary<String,String>()
                                    dictRoomWall["\(components[0])_\(components[1])"] = (dictRoomInfo[key] as? String) ?? ""
                                    dictSubRoom["\(components[0])"] = dictRoomWall
                                }
                            } else if key.hasSuffix("_s") {
                                if components.count == 2 {
                                    if let scene = dictRoomInfo[key] as? Dictionary<String,String> {
                                        arrayScenes.append(scene)
                                    } else if let scene = dictRoomInfo[key] as? String, let sceneDict = convertStringToDict(scene) as? Dictionary<String,String> {
                                        arrayScenes.append(sceneDict)
                                    }
                                }
                            } else if key.contains("realCurtain"), let realCurtain = dictRoomInfo[key] as? String, realCurtain.count > 1 {
                                dictRealCurtains[key] = realCurtain
                            } else if key.contains("dictDoubleCurtains"), let dictDoubleCurtain = dictRoomInfo[key] as? Dictionary<String,String> {
                                dictDoubleCurtains = dictDoubleCurtain
                            } else if key.contains("share_"), let dictShare = dictRoomInfo[key] as? Dictionary<String,String> {
                                dictShareAccount[key] = dictShare
                            } else if key.contains("listAudioInfos"), let listAudioInfo = dictRoomInfo["listAudioInfos"] as? String, listAudioInfo.count > 1 {
                                listAudioInfos = listAudioInfo.components(separatedBy: ",")
                            }  else if key.contains("listRTSPInfos"), let listAudioInfo = dictRoomInfo["listRTSPInfos"] as? String, listAudioInfo.count > 1 {
                                listRTSPInfos = listAudioInfo.components(separatedBy: ",")
                            } else if key.contains("listIDSwitchInterStair"), let listIDSwitchInfo = dictRoomInfo["listIDSwitchInterStair"] as? String, listIDSwitchInfo.count > 3 {
                                listIDSwitchInterStair = listIDSwitchInfo.components(separatedBy: ",")
                            } else if key.contains("listIDAtomatIR"), let listIDAtomatInfo = dictRoomInfo["listIDAtomatIR"] as? String, listIDAtomatInfo.count > 1 {
                                listIDAtomatIR = listIDAtomatInfo.components(separatedBy: ",")
                            } else if key.contains("listIDDoorSensorCurtain"), let listIDAtomatInfo = dictRoomInfo["listIDDoorSensorCurtain"] as? String, listIDAtomatInfo.count > 1 {
                                listIDDoorSensorCurtain = listIDAtomatInfo.components(separatedBy: ",")
                            } else {
                                if key.contains("dictSpecialDevice"), let dictSpecial = dictRoomInfo[key] as? Dictionary<String,Int> {
                                    dictSpecialDevice = dictSpecial
                                }
                            }
                        }
                    }
                }
                if arrayScenes.count > 0 {
                    var arrayDictScenes = [Dictionary<String, Any>]()
                    for i in 0..<(arrayScenes.count/200 + 1) {
                        var dictScenes = Dictionary<String, Any>()
                        let min = 200 * i
                        let max = (i < (arrayScenes.count/200) ? 200 : (arrayScenes.count % 200)) + min
                        for j in min..<max {
                            let dict = arrayScenes[j]
                            if let sceneID = dict["sceneID"], sceneID.count > 0 {
                                dictScenes[sceneID] = self.parceSceneFirebase(dict,j)
                            }
                        }
                        arrayDictScenes.append(dictScenes)
                    }
                    if arrayDictScenes.count > 0 {
                        for i in 0..<arrayDictScenes.count {
                            AWSDataManager.shared.publishMessage(arrayDictScenes[i], homeID,topic: AWSDataManager.shared.getTopic(homeID,TYPE_PAGE_SIZE.SCENE, i + 1))
                        }
                        AWSDataManager.shared.publishMessage(["\(kPageIndex)0": 0,"\(kPageIndex)1": 1,"\(kPageIndex)2": arrayDictScenes.count,"\(kPageIndex)3": 0], homeID)
                    } else {
                        AWSDataManager.shared.publishMessage(["\(kPageIndex)0": 0,"\(kPageIndex)1": 1,"\(kPageIndex)2": 0,"\(kPageIndex)3": 0], homeID)
                    }
                } else {
                    AWSDataManager.shared.publishMessage(["\(kPageIndex)0": 0,"\(kPageIndex)1": 1,"\(kPageIndex)2": 0,"\(kPageIndex)3": 0], homeID)
                }
                if dictFloor.keys.count > 0 {
                    for floorId in dictFloor.keys {
                        let floorModel = FloorHomegyModelOld()
                        floorModel.floorID = Int64(floorId) ?? 0
                        floorModel.homeID = homeID
                        floorModel.listRoomInfos = [RoomHomegyModelOld]()
                        listFloorModel.append(floorModel)
                        if let dictRoomWall = dictFloor[floorId], dictRoomWall.keys.count > 0 {
                            for roomID in dictRoomWall.keys {
                                if let roomIdInt = Int64(roomID), let roomModel = DatabaseManager.shared.getCurrentRoomDetail(roomIdInt, listFloorModel), roomModel.floorID == floorModel.floorID {
                                    floorModel.listRoomInfos.append(roomModel)
                                } else {
                                    let roomModel = self.parseRoomModel(dictRoomInfo: dictRoomInfo, homeID, dictRoomWall, roomID, floorModel.floorID,dictRealCurtains, dictSpecialDevice)
                                    floorModel.listRoomInfos.append(roomModel)
                                    roomModel.listRoomInfos = self.parseRoomInRoom(dictRoomInfo: dictRoomInfo, homeID, dictSubRoom, roomModel.roomID,dictRealCurtains, listFloorModel, dictSpecialDevice)
                                }
                            }
                        }
                        
                    }
                }
                //        else if typeHome == .NORMAL{
                //            self.createNewFloor(homeID)
                //        }
                if listFloorModel.count == 0 {
                    callBack()
                    return
                }
                listFloorModel = listFloorModel.sorted(by: { (firstFloor, secondFloor) -> Bool in
                    return firstFloor.floorID < secondFloor.floorID
                })
                var dictInfo = dictShareAccount
                if dictDoubleCurtains.count > 0 {
                    dictInfo[kdoubleCurtainInfo] = dictDoubleCurtains
                }
                if listAudioInfos.count > 0 {
                    dictInfo[klistAudioInfos] = listAudioInfos.joined(separator: ",")
                }
                if listIDSwitchInterStair.count > 0 {
                    dictInfo[klistIDSwitchInterStair] = listIDSwitchInterStair.joined(separator: ",")
                }
                if listIDAtomatIR.count > 0 {
                    dictInfo[klistIDAtomatIR] = listIDAtomatIR.joined(separator: ",")
                }
                if listIDDoorSensorCurtain.count > 0 {
                    dictInfo[klistIDDoorSensorCurtain] = listIDDoorSensorCurtain
                }
                if dictSpecialDevice.count > 0 {
                    dictInfo[kdictSpecialDev] = dictSpecialDevice
                }
                if listRTSPInfos.count > 1 {
                    var dictCam = Dictionary<String, Any>()
                    for i in 0..<listRTSPInfos.count/2 {
                        dictCam[randomString(length: 16)] = [kname: listRTSPInfos[2 * i], kLinkRTSP: listRTSPInfos[2 * i + 1]]
                    }
                    dictInfo[kLinkRTSP] = dictCam
                }
                AWSDataManager.shared.publishMessage(dictInfo, homeID)
                self.downloadImageResource (listFloorModel) { dictSizeImage in
                    var isDemo = false
                    for floor in listFloorModel {
                        dictRoomWallInfo["r_\(floor.floorID)"] = "\(NEW_TYPE_ROOM.FLOOR.rawValue)|Tầng|\(floor.floorID)"
                        if floor.listRoomInfos.count > 0 {
                            for room in floor.listRoomInfos {
                                if room.typeRoom.rawValue <= TYPE_ROOM.NEW.rawValue, room.roomID != room.floorID, room.listWallInfos.count > 0 {
                                    var listWall = "\(NEW_TYPE_ROOM.NORMAL.rawValue)|\(room.name)"
                                    for wall in room.listWallInfos {
                                        listWall = "\(listWall)|\(wall.wallID)"
                                        let funcDictWall = self.getDictWall(wall.wallID, dictSizeImage, wall.wallID == room.roomID ? room.listRoomInfos : [], [wall], isDemo, homeID)
                                        isDemo = funcDictWall.1
                                        dictRoomWallInfo["w_\(wall.wallID)"] = funcDictWall.0
                                        let temp = self.updateRoomWallInfo (homeID: homeID, dictRoomWallInfo: dictRoomWallInfo, currentPages: currentPages)
                                        dictRoomWallInfo = temp.1
                                        currentPages = temp.0
                                    }
                                    dictRoomWallInfo["r_\(room.roomID)"] = listWall
                                    if room.listRoomInfos.count > 0 {
                                        for subRoom in room.listRoomInfos {
                                            if subRoom.typeRoom.rawValue <= TYPE_ROOM.NEW.rawValue, subRoom.roomID != subRoom.floorID, subRoom.listWallInfos.count > 0 {
                                                dictRoomWallInfo["r_\(subRoom.roomID)"] = "\(NEW_TYPE_ROOM.NORMAL.rawValue)|\(subRoom.name)|\(subRoom.roomID)"
                                                let funcDictWall = self.getDictWall(subRoom.roomID,dictSizeImage, subRoom.listRoomInfos, subRoom.listWallInfos,isDemo, homeID)
                                                isDemo = funcDictWall.1
                                                dictRoomWallInfo["w_\(subRoom.roomID)"] = funcDictWall.0
                                                let temp = self.updateRoomWallInfo (homeID: homeID, dictRoomWallInfo: dictRoomWallInfo, currentPages: currentPages)
                                                dictRoomWallInfo = temp.1
                                                currentPages = temp.0
                                            }
                                        }
                                    }
                                } else if room.roomID == room.floorID {
                                    let funcDictWall = self.getDictWall(floor.floorID, dictSizeImage,  floor.listRoomInfos, room.listWallInfos, isDemo, homeID)
                                    isDemo = funcDictWall.1
                                    dictRoomWallInfo["w_\(floor.floorID)"] = funcDictWall.0
                                    let temp = self.updateRoomWallInfo (homeID: homeID, dictRoomWallInfo: dictRoomWallInfo, currentPages: currentPages)
                                    dictRoomWallInfo = temp.1
                                    currentPages = temp.0
                                }
                            }
                        }
                    }
                    if dictRoomWallInfo.count > 0 {
                        AWSDataManager.shared.publishMessage(dictRoomWallInfo, homeID, topic: AWSDataManager.shared.getTopic(homeID,.ROOMWALL, currentPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue] == 0 ? 1 : currentPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue]))
                    }
                    callBack()
                }
            } else {
                print(message ?? "")
                callBack()
            }
            
        }
    }
    
    func isDemoAccount () -> Bool {
        
        return false
    }
    
    func updateRoomWallInfo (homeID : Int64, dictRoomWallInfo: Dictionary<String, Any>, currentPages: [Int]) -> ([Int], Dictionary<String, Any>){
        var newPages = currentPages
        if AWSDataManager.shared.getSizeDict(dictRoomWallInfo) > 20000 {
            newPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue] += 1
            AWSDataManager.shared.publishMessage(dictRoomWallInfo, homeID, topic: AWSDataManager.shared.getTopic(homeID, .ROOMWALL, newPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue] == 0 ? 1 : newPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue]))
            AWSDataManager.shared.publishMessage(["\(kPageIndex)\(TYPE_PAGE_SIZE.ROOMWALL.rawValue)": newPages[TYPE_PAGE_SIZE.ROOMWALL.rawValue]], homeID)
            return (newPages, Dictionary<String, Any>())
        }
        return (currentPages, dictRoomWallInfo)
    }
    
    func getDictWall (_ parentRoomID: Int64, _ dictSizeImage: Dictionary<Int64, CGSize?>, _ listRooms: [RoomHomegyModelOld], _ listWall: [WallHomegyModelOld], _ isDemo: Bool, _ homeID: Int64) -> (Dictionary<String, Any>, Bool) {
        var dictWallInfo: Dictionary<String, Any> = [:]
        var newIsDemo = isDemo
        if listWall.count > 0 {
            var sizeImage: CGSize = .zero
            for wall in listWall {
                if wall.wallID == parentRoomID {
                    sizeImage = (dictSizeImage[wall.wallID] ?? CGSize.zero)!
                    if sizeImage.width != 0, sizeImage.height != 0, wall.listDeviceInfos.count > 0 {
                        for device in wall.listDeviceInfos {
                            var dictInfo = Dictionary<String, Any>()
                            let deviceModelID = randomString(length: 16)
                            dictInfo[kDevice] = "\(device.deviceID)|\(device.deviceType.rawValue)|\(device.deviceGroup.rawValue)|\(device.subDeviceId)"
                            if !newIsDemo, device.deviceID.contains("demoswitch") {
                                newIsDemo = true
                                AWSDataManager.shared.publishMessage(["typeHome": 1], homeID)
                            }
                            if device.typeImage != -1 {
                                dictInfo[ktypeImage] = device.typeImage
                                let posCorner = self.convertPositionChangeServer(device.positionCorner, sizeImage)
                                if posCorner.count != 0 {
                                    dictInfo[kposCorner] = posCorner
                                }
                            } else {
                                dictInfo[kpos] = self.convertPositionChangeServer([device.position], sizeImage)
                            }
                            let posMask = self.convertPositionChangeServer(device.positionMask, sizeImage)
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
                            dictWallInfo["d_\(deviceModelID)"] = dictInfo
                        }
                    }
                    break
                }
            }
            if sizeImage != .zero, listRooms.count > 0 {
                for room in listRooms {
                    if room.roomID != parentRoomID {
                        dictWallInfo["r_\(room.roomID)"] = "\(room.typeRoom == .NEW ? 3 : room.typeRoom.rawValue)|\(self.convertPositionChangeServer([room.position], sizeImage))"
                    }
                }
            }
            return (dictWallInfo, newIsDemo)
        }
        return (dictWallInfo, newIsDemo)
    }
    
    func convertPositionChangeServer(_ listPosition: [CGPoint], _ sizeImage: CGSize) -> String {
        var arrayPos = [String]()
        if listPosition.count > 0 {
            for position in listPosition {
                let ratioWH = sizeImage.width/sizeImage.height
                let heightConstraintLayout = DataManager.shared.heightScreen
                let widthConstraintLayout = max(heightConstraintLayout * ratioWH, DataManager.shared.widthScreen)
                let ratio = widthConstraintLayout / sizeImage.width
                let realPoint = CGPoint(x: ratio * position.x, y: ratio * position.y)
                
                let ratioX = 10000 / widthConstraintLayout
                let ratioY = 10000 / heightConstraintLayout
                arrayPos.append("\(Int(ratioX * realPoint.x))")
                arrayPos.append("\(Int(ratioY * realPoint.y))")
            }
        }
        if arrayPos.count == 0 {
            return ""
        }
        return arrayPos.joined(separator: "|")
    }
    
    func downloadImageResource(_ listFloorModel: [FloorHomegyModelOld], _ completed: @escaping((Dictionary<Int64, CGSize?>) -> ())) {
        let dispatchGroup = DispatchGroup()
        let allRooms = getAllRooms(listFloorModel)
        var dictSizeImage = Dictionary<Int64, CGSize?> ()
        if allRooms.count > 0 {
            for room in allRooms {
                for wallInfo in room.listWallInfos {
                    if wallInfo.floorID != wallInfo.roomID || wallInfo.wallID != wallInfo.roomID {
                        dispatchGroup.enter()
                        downloadImage("\(wallInfo.homeID)_\(wallInfo.floorID)_\(wallInfo.roomID)_\(wallInfo.wallID)","\(wallInfo.homeID)_\(wallInfo.wallID)",wallInfo.wallID) { newSize in
                            if let newSize = newSize {
                                dictSizeImage[wallInfo.wallID] = newSize
                            }
                            dispatchGroup.leave()
                        }
                    } else if wallInfo.floorID == wallInfo.roomID {
                        dispatchGroup.enter()
                        downloadImage("\(wallInfo.homeID)_\(wallInfo.floorID)","\(wallInfo.homeID)_\(wallInfo.wallID)",wallInfo.wallID){ newSize in
                            if let newSize = newSize {
                                dictSizeImage[wallInfo.wallID] = newSize
                            }
                            dispatchGroup.leave()
                        }
                    }
                }
            }
        }
        dispatchGroup.notify(queue: .main) {
            completed(dictSizeImage)
        }
    }
    
    func getAllRooms(_ listFloorModel: [FloorHomegyModelOld]) -> [RoomHomegyModelOld] {
        var allRooms = [RoomHomegyModelOld]()
        if listFloorModel.count > 0 {
            for floor in listFloorModel {
                if floor.listRoomInfos.count > 0 {
                    allRooms.append(contentsOf: floor.listRoomInfos)
                    for room in floor.listRoomInfos {
                        allRooms = getRoomInRoom(room,allRooms)
                    }
                }
            }
        }
        return allRooms
    }
    
    
    func getRoomInRoom (_ parentRoom: RoomHomegyModelOld, _ currentRooms: [RoomHomegyModelOld]) -> [RoomHomegyModelOld] {
        let listSubRoom = parentRoom.listRoomInfos
        var allRooms = currentRooms
        if listSubRoom.count > 0 {
            for subRoom in listSubRoom {
                if subRoom.typeRoom == .RELATE || subRoom.typeRoom == .HOME {
                    continue
                }
                if !currentRooms.contains(where: { room in
                    return room.roomID == subRoom.roomID
                }) {
                    allRooms.append(subRoom)
                    let _ = getRoomInRoom(subRoom, allRooms)
                }
            }
        }
        return allRooms
    }
    
    func downloadImage(_ nameImage: String, _ newName: String, _ wallID: Int64, _ completed: @escaping((CGSize?)->())) {
        print("Name Image: \(nameImage)")
        let storeRef = Storage.storage().reference()
        let islandRef = storeRef.child(nameImage)
        islandRef.getData(maxSize: 10 * 1024 * 1024) { data, error in
            if let data = data , let image = UIImage(data: data){
                saveImage(data, newName)
                completed(image.size)
            } else {
                print("Error: \(error?.localizedDescription ?? "") - Size: \(data?.count ?? 0)")
                completed(nil)
            }
        }
    }
    
    func parseRoomInRoom (dictRoomInfo: Dictionary<String, Any>, _ homeID: Int64,_ dictSubRoom: Dictionary<String,Dictionary<String,String>>,_ parentRoomID: Int64,_ dictRealCurtains: Dictionary<String, String>,_ listFloorModel: [FloorHomegyModelOld],_ dictSpecial: Dictionary<String, Int>) -> [RoomHomegyModelOld] {
        var listRoomInfo = [RoomHomegyModelOld]()
        if let dictSubRoomWall = dictSubRoom["\(parentRoomID)"], dictSubRoomWall.keys.count > 0  {
            for subRoomInfo in dictSubRoomWall.keys {
                let subRoomInfosParse = subRoomInfo.components(separatedBy: "_")
                if subRoomInfosParse.count == 2 {
                    let subRoomID = subRoomInfosParse[1]
                    let subParentID = subRoomInfosParse[0]
                    if let subParentIDInt = Int64(subParentID) {
                        let subRoomModel = parseRoomModel(dictRoomInfo: dictRoomInfo, homeID, dictSubRoomWall, subRoomID, subParentIDInt, dictRealCurtains, dictSpecial)
                        listRoomInfo.append(subRoomModel)
                        if let subRoomIDInt = Int64(subRoomID), subRoomModel.typeRoom == .NORMAL , DatabaseManager.shared.getCurrentRoomDetail(subRoomIDInt, listFloorModel) == nil {
                            subRoomModel.listRoomInfos = parseRoomInRoom(dictRoomInfo: dictRoomInfo, homeID, dictSubRoom, subRoomModel.roomID, dictRealCurtains, listFloorModel, dictSpecial)
                        }
                    }
                }
            }
        }
        return listRoomInfo
    }
    
    func parseRoomModel (dictRoomInfo: Dictionary<String, Any>, _ homeID: Int64, _ dictRoomWall: Dictionary<String,String>, _ roomID: String, _ floorId: Int64,_ dictRealCurtains: Dictionary<String, String>,_ dictSpecial: Dictionary<String, Int>) -> RoomHomegyModelOld {
        let roomModel = RoomHomegyModelOld()
        roomModel.homeID = homeID
        roomModel.floorID = floorId
        roomModel.roomID = Int64(roomID) ?? 0
        if let roomPos = dictRoomInfo["\(floorId)_\(roomID)_p"] as? String {
            let componentsPos = roomPos.components(separatedBy: ",")
            if componentsPos.count == 5 {
                roomModel.position = CGPoint(x: Int(componentsPos[1]) ?? 0, y: Int(componentsPos[2]) ?? 0)
            }
        }
        
        if let roomName = dictRoomInfo["\(floorId)_\(roomID)_n"] as? String {
            roomModel.name = roomName
        }
        
        if let roomPos = dictRoomInfo["\(floorId)_\(roomID)_pos"] as? String {
            let componentsPos = roomPos.components(separatedBy: ",")
            if componentsPos.count == 2 {
                roomModel.position = CGPoint(x: Int(componentsPos[0]) ?? 0, y: Int(componentsPos[1]) ?? 0)
            }
        }
        let arrayWall = dictRoomWall[roomID]
        let arraySubWall = (arrayWall ?? dictRoomWall["\(floorId)_\(roomID)"]) ?? ""
        if arraySubWall.count > 0 {
            let listWallIDs = arraySubWall.components(separatedBy: ",")
            if listWallIDs.count > 0 {
                for wallID in listWallIDs {
                    if let typeRoom = Int(wallID), typeRoom <= TYPE_ROOM.HOME.rawValue, typeRoom > TYPE_ROOM.NORMAL.rawValue {
                        roomModel.typeRoom = TYPE_ROOM(rawValue: typeRoom) ?? .NORMAL
                        continue
                    }
                    let wallModel = WallHomegyModelOld()
                    wallModel.homeID = homeID
                    wallModel.floorID = roomModel.floorID
                    wallModel.roomID = roomModel.roomID
                    wallModel.wallID = Int64(wallID) ?? 0
                    if let listDevices = dictRoomInfo["\(floorId)_\(roomID)_\(wallID)_d"] as? String {
                        wallModel.listDeviceInfos = self.parseDeviceHomegy(listDevices, wallModel.wallID, dictRealCurtains, dictSpecial)
                    }
                    roomModel.listWallInfos.append(wallModel)
                }
            }
        }
        return roomModel
    }
    
    func parseDeviceHomegy(_ listDevices: String, _ wallID: Int64,_ dictRealCurtains: Dictionary<String, String>,_ dictSpecial: Dictionary<String, Int>) -> [DeviceHomegyModelOld] {
        var listDevicesInfo = [DeviceHomegyModelOld]()
        if listDevices.count < 10 {
            return listDevicesInfo
        }
        let listDeviceIDs = listDevices.components(separatedBy: ",")
        if listDeviceIDs.count % 5 == 0 {
            for i in 0..<listDeviceIDs.count/5 {
                let deviceID = listDeviceIDs[i*5]
                let deviceModel = DeviceHomegyModelOld()
                deviceModel.deviceID = deviceID
                let rawDevice = Int(listDeviceIDs[i * 5 + 1])!
                if rawDevice > DEVICE_HOMEGY.SENSOR_LIFE_BEING.rawValue {
                    continue
                }
                deviceModel.deviceType = getRealDeviceType(DEVICE_HOMEGY(rawValue: rawDevice) ?? .UNKNOW, deviceID, dictSpecial)
                deviceModel.subDeviceId = listDeviceIDs[i*5 + 2]
                if listDeviceIDs[i * 5 + 4].contains("|") {
                    deviceModel.typeImage = Int(listDeviceIDs[i * 5 + 3])!
                    let posCorners = listDeviceIDs[i * 5 + 4].components(separatedBy: "|")
                    if posCorners.count == 8 {
                        for j in 0..<4 {
                            deviceModel.positionCorner[j] = CGPoint(x: Int(posCorners[2 * j])!, y: Int(posCorners[1 + 2 * j])!)
                        }
                        var count = 0
                        for deviceRemoved in listDevicesInfo {
                            if deviceRemoved.deviceID == deviceModel.deviceID && deviceRemoved.positionCorner == deviceModel.positionCorner && deviceModel.subDeviceId == deviceRemoved.subDeviceId {
                                count += 1
                            }
                        }
                        if count < 3 {
                            listDevicesInfo.append(deviceModel)
                        }
                    }
                    if let maskInfo = dictRealCurtains["realCurtain_\(deviceID)_\(wallID)"], maskInfo.count > 0 {
                        let posMaskCorners = maskInfo.components(separatedBy: "|")
                        deviceModel.positionMask.removeAll()
                        if posMaskCorners.count > 8 {
                            deviceModel.timeAnimation = Int(posMaskCorners[0])!
                            deviceModel.typeAnimation = Int(posMaskCorners[1])!
                            for j in 1..<posMaskCorners.count/2 {
                                deviceModel.positionMask.append(CGPoint(x: Int(posMaskCorners[2 * j])!, y: Int(posMaskCorners[1 + 2 * j])!))
                            }
                        }
                    }
                } else {
                    deviceModel.position = CGPoint(x: Int(listDeviceIDs[i * 5 + 3])!, y: Int(listDeviceIDs[i * 5 + 4])!)
                    listDevicesInfo.append(deviceModel)
                }
            }
        }
        return listDevicesInfo
    }
    
    func parceSceneFirebase(_ sceneSelected: Dictionary<String,String>, _ index: Int) -> Dictionary<String, Any> {
        var sceneInfo = SceneInfo()
        sceneInfo.icon = sceneSelected["icon"] ?? "0"
        sceneInfo.name = sceneSelected["name"] ?? ""
        sceneInfo.pos = Int(sceneSelected["pos"] ?? "\(index)") ?? index
        sceneInfo.listRoomID = sceneSelected["listRooms"] ?? "0"
        let stickyOnTop = (sceneSelected["isSticked"] ?? "0") == "1"
        
        var dictInfo = Dictionary<String, Any>()
        dictInfo[kname] = sceneSelected["name"] ?? ""
        dictInfo[kIsWifi] = true
        let sceneType = "0"
        dictInfo[kScene] = "\(sceneType)|\(sceneInfo.icon)|\(stickyOnTop)|\(sceneInfo.pos)|\(sceneInfo.listRoomID)"
        return dictInfo
    }
    
    func getCurrentRoomDetail(_ roomID: Int64,_ listFloorModel: [FloorHomegyModelOld]) -> RoomHomegyModelOld? {
        if listFloorModel.count > 0 {
            let allRooms = getAllRooms(listFloorModel)
            if allRooms.count > 0 {
                for room in allRooms {
                    if room.roomID == roomID {
                        return room
                    }
                }
            }
        }
        return nil
    }
}

