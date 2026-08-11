//
//  ViewController.swift
//  ToolChangeServer
//
//  Created by Sỹ Phạm on 19/07/2023.
//

import UIKit
import AWSMobileClient
import FirebaseAuth

class ViewController: UIViewController {

    @IBOutlet weak var syncAllHome: UIButton!
    @IBOutlet weak var syncSampleHome: UIButton!
    @IBOutlet weak var inputHomeID: UITextField!
    @IBOutlet weak var newPassHome: UILabel!
    @IBOutlet weak var indicatorView: UIActivityIndicatorView!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        // Homegy2023
//        syncAllHome.isHidden = false
        loginFB ()
        loginAWS ()
        NotificationCenter.default.addObserver(self, selector: #selector(finishResetZoom), name: NSNotification.Name("FinishResetRoom"), object: nil)
        // Do any additional setup after loading the view.
        indicatorView.isHidden = true
    }
    
    @objc func finishResetZoom () {
        DispatchQueue.main.dispatchMainIfNeeded {
            indicatorView.stopAnimating()
            indicatorView.isHidden = true
            self.view.isUserInteractionEnabled = true
        }
        
    }
    
    func beginResetZoom () {
        DispatchQueue.main.dispatchMainIfNeeded {
            indicatorView.isHidden = false
            indicatorView.startAnimating()
            self.view.isUserInteractionEnabled = false
        }
    }
    
    func loginFB () {
        if Auth.auth().currentUser == nil {
            loginFirebase("tramydoan2109@gmail.com") { message in
                print("Message: \(message ?? "Nil")")
                if message == nil {
                    
                }
            }
        }
    }
    
    func loginAWS () {
        AWSMobileClient.default().signOut()
        if !AWSMobileClient.default().isLoggedIn {
            AWSMobileClient.default().signIn(username: "vietduong1311@outlook.com", password: "Homegy2023") { (signInResult, error) in
                if let signInResult = signInResult {
                    if (signInResult.signInState == .signedIn) {
    //                    self.loginSuccessed(username, pass)
                        AWSDataManager.shared.connectToAWSIoT()
                        AWSDataManager.shared.completedAWS = { message in
                            if message == nil {
                                DispatchQueue.main.dispatchMainIfNeeded {
                                    self.syncAllHome.isEnabled = true
                                    self.syncSampleHome.isEnabled = true
//                                    self.syncAllButtonTapped(nil)
                                }
                                
                            }
                        }
                        
                    } else {
                        print("SignInResult: \(signInResult) - parameters: \(signInResult.parameters)")
    //                    showToastError(error, "\(kMessageLoginFailed) - \(signInResult.parameters)")
                    }
                } else {
                    var displayErrorMsg = ""
                    if let error = error as? AWSMobileClientError {
                        switch(error) {
                        case .userNotFound( _):
                            displayErrorMsg = "Tài khoản không tồn tại"
                        case .badRequest( _):
                            displayErrorMsg = "Tài khoản hoặc mật khẩu không hợp lệ"
                        case .notAuthorized( _):
                            displayErrorMsg = "Sai tên đăng nhập hoặc mật khẩu"
                        default:
                            displayErrorMsg = "Không thể đăng nhập, vui lòng quay lại sau"
                            break
                        }
    //                    showToastError(nil, "\(kMessageLoginFailed) - \(displayErrorMsg)")
                    } else {
    //                    showToastError(nil, kMessageLoginFailed)
                    }
                    print("SignInResult: \(displayErrorMsg)")
                }
            }
        } else {
            AWSDataManager.shared.connectToAWSIoT()
            AWSDataManager.shared.completedAWS = { message in
                if message == nil {
                    DispatchQueue.main.dispatchMainIfNeeded {
                        self.syncAllHome.isEnabled = true
                        self.syncSampleHome.isEnabled = true
//                        self.syncAllButtonTapped(nil)
                    }
                }
            }
        }
        
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        DataManager.shared.heightScreen = self.view.frame.size.height
        DataManager.shared.widthScreen = self.view.frame.size.width
    }
    
    
    @IBAction func syncAllButtonTapped(_ sender: Any?) {
        DatabaseManager.shared.getAllHomeInfo(nil)
    }
    
    
    @IBAction func createButtonTapped(_ sender: Any?) {
        if AWSDataManager.shared.connectAWS == .connected, let textHome = inputHomeID.text, let homeID = Int64(textHome), homeID > 0 {
            AWSDataManager.shared.createHome (homeID){ message in
                                let roomModel = RoomHomegyModel()
                                roomModel.roomID = "\(homeID)"
                                roomModel.listWallInfos = [roomModel.roomID]
                                roomModel.typeRoom = .FLOOR
                                roomModel.pageIndex = 1
                                
                                let wallModel = WallHomegyModel()
                                wallModel.wallID =  roomModel.roomID
                                wallModel.pageIndex = 1
                                var dictInfo = Dictionary<String, Any>()
                                dictInfo[kPageIndex] = 1
                                dictInfo["w_\(roomModel.roomID)"] = [:]
                                dictInfo["r_\(roomModel.roomID)"] = "\(roomModel.typeRoom.rawValue)|\(roomModel.name)|\(roomModel.listWallInfos.joined(separator: "|"))"
                                AWSDataManager.shared.publishMessage(dictInfo,homeID, topic: AWSDataManager.shared.getTopic(homeID, .ROOMWALL, 1), {  dataNew in
                                    
                                })
                                AWSDataManager.shared.publishMessage(["\(kPageIndex)0": 0,"\(kPageIndex)1": 1,"\(kPageIndex)2": 0,"\(kPageIndex)3": 0, "typeHome" : 2], homeID)
                self.newPassHome.text = "Thành công"
                                
            }
        } else {
            inputHomeID.text = "Lỗi, thoát ra vào lại"
        }
    }
    
    @IBAction func syncSampleButtonTapped(_ sender: Any?) {
        if AWSDataManager.shared.connectAWS == .connected {
            if let textHome = inputHomeID.text, let homeID = Int64(textHome), homeID > 0 {
                syncSampleHome.isEnabled = false
                DatabaseManager.shared.firebaseSyncHomeInfo(Int64(homeID)) {_ in
                    DispatchQueue.main.dispatchMainIfNeeded {
                        self.syncSampleHome.isEnabled = true
                    }
                }
            }
        } else {
            inputHomeID.text = "Lỗi, thoát ra vào lại"
        }
    }
    
    @IBAction func syncGetDataButtonTapped(_ sender: Any?) {
        if AWSDataManager.shared.connectAWS == .connected {
            if let textHome = inputHomeID.text, let homeID = Int64(textHome), homeID > 0 {
                DataManager.shared.awsHomeID = homeID
                beginResetZoom ()
                AWSDataManager.shared.registerSubscriptions()
            }
        } else {
            inputHomeID.text = "Lỗi, thoát ra vào lại"
        }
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
    
    @IBAction func genPassButtonTapped(_ sender: Any?) {
        self.newPassHome.text = ""
        if let textHome = inputHomeID.text, isEmail(textHome) {
            self.newPassHome.text = DataManager.shared.hmac256(textHome.lowercased(), "1hgsjuybkoiygbjs1786539827867980")[0..<15]
            UIPasteboard.general.string = self.newPassHome.text
        }
    }
    
}

extension ViewController: UITextFieldDelegate {
    
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}
