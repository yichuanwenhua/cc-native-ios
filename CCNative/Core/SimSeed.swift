import Foundation

#if targetEnvironment(simulator)
/// 模拟器截图专用：往本地库塞一套演示数据，跳过登录直接进主界面。
/// 只在模拟器编译，真机包里不存在这段代码。
@MainActor
enum CCSimSeed {
    /// 模拟器构建一律注入演示数据（这个二进制只用于截图，真机包里这段代码不存在）
    static var enabled: Bool { true }
    static var route: String {
        if let env = ProcessInfo.processInfo.environment["CC_SIM_ROUTE"], !env.isEmpty { return env.lowercased() }
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-ccRoute"), i + 1 < args.count { return args[i + 1].lowercased() }
        for (i, a) in args.enumerated() where a.hasPrefix("-ccRoute=") {
            return String(a.dropFirst("-ccRoute=".count)).lowercased()
        }
        return ""
    }

    /// 截图用已读回执（convId → [uid: 已读到的毫秒时间]）
    static var seedReads: [String: [String: Int]] {
        let now = Int(Date().timeIntervalSince1970 * 1000)
        return [
            "d:u101:u102": ["u102": now - 60 * 1000],
            "g:g200": ["u105": now - 1200 * 1000, "u103": now - 900 * 1000]
        ]
    }

    /// 截图「搜索聊天记录」时预填的关键词
    static var searchQuery: String { route == "search" ? "周末" : "" }

    /// 截图「会话列表里直接搜索」时预填的关键词
    static var listSearchQuery: String { route == "listsearch" ? "周末" : "" }

    /// 截图付款弹层时自动打开的弹层（packet / transfer）
    static var sheet: String {
        switch route {
        case "packet": return "packet"
        case "transfer": return "transfer"
        case "packetdetail": return "packetdetail"
        case "transferdetail": return "transferdetail"
        case "grouppanel", "groupmenu": return "grouppanel"
        case "chatinfo": return "chatinfo"
        case "game": return "game"
        case "compose": return "compose"
        case "localgame": return "localgame"
        default: return ""
        }
    }
    /// 付款弹层预填金额
    static var sheetAmount: String {
        route == "packet" ? "66.66" : (route == "transfer" ? "520" : "")
    }
    static var sheetNote: String { route == "transfer" ? "请你的" : "" }

    private static let meId = "u101"
    private static let officialId = "u10000"
    private static let flag = "cc.sim.seeded.v4"

    static func installIfNeeded() {
        guard enabled else { return }
        // 截图深色主题：路由以 dark 开头就把主题档位写成深色
        if route.hasPrefix("dark") {
            UserDefaults.standard.set("dark", forKey: "cc.themeMode")
        }
        CCAPI.token = "sim-token"
        CCConfig.onboardingDone = true

        // 关键：根视图 init 时数据库还没 open，之前直接写库会全部静默失败（列表空就是这么来的）
        let db = LocalDB.shared
        db.open()
        if UserDefaults.standard.string(forKey: flag) == nil, !db.conversations().isEmpty {
            UserDefaults.standard.set("1", forKey: flag)
        }
        guard UserDefaults.standard.string(forKey: flag) == nil else { return }
        UserDefaults.standard.set("1", forKey: flag)
        let me = CCUser(id: meId, account: "88888888", nickname: "林知夏",
                        signature: "在路上，也在这里", region: "福建 泉州", avatar: 3,
                        avatarImage: nil, balance: 128800, lucky: true, official: false,
                        officialType: nil, officialTitle: nil, vip: nil, cover: nil,
                        createdAt: Int(Date().timeIntervalSince1970 * 1000), online: true, remark: nil)
        if let data = try? JSONEncoder().encode(me), let s = String(data: data, encoding: .utf8) {
            db.setMeta("me", s)
        }

        let official = CCUser(id: officialId, account: "10000", nickname: "CC 官方团队",
                              signature: "平台公告与活动都在这里", region: "福建 泉州", avatar: 1,
                              avatarImage: nil, balance: nil, lucky: false, official: true,
                              officialType: "platform", officialTitle: "官方", vip: nil, cover: nil,
                              createdAt: 0, online: true, remark: nil)
        let mom = CCUser(id: "u102", account: "20261229", nickname: "妈妈", signature: nil,
                         region: "福建 泉州", avatar: 5, avatarImage: nil, balance: nil, lucky: false,
                         official: false, officialType: nil, officialTitle: nil, vip: nil, cover: nil,
                         createdAt: 0, online: true, remark: "妈妈")
        let chen = CCUser(id: "u103", account: "66778899", nickname: "陈亦然", signature: "做产品，也做咖啡",
                          region: "福建 厦门", avatar: 6, avatarImage: nil, balance: nil, lucky: false,
                          official: false, officialType: nil, officialTitle: nil, vip: nil, cover: nil,
                          createdAt: 0, online: false, remark: nil)
        let bo = CCUser(id: "u104", account: "31204567", nickname: "阿博", signature: nil,
                        region: "广东 深圳", avatar: 7, avatarImage: nil, balance: nil, lucky: false,
                        official: false, officialType: nil, officialTitle: nil, vip: nil, cover: nil,
                        createdAt: 0, online: false, remark: nil)
        let jia = CCUser(id: "u105", account: "90123456", nickname: "嘉嘉", signature: "今天也在摸鱼",
                         region: "福建 福州", avatar: 8, avatarImage: nil, balance: nil, lucky: false,
                         official: false, officialType: nil, officialTitle: nil, vip: nil, cover: nil,
                         createdAt: 0, online: true, remark: nil)
        let zhou = CCUser(id: "u106", account: "55667788", nickname: "周予安", signature: "写字的人",
                          region: "浙江 杭州", avatar: 9, avatarImage: nil, balance: nil, lucky: false,
                          official: false, officialType: nil, officialTitle: nil, vip: nil, cover: nil,
                          createdAt: 0, online: false, remark: nil)
        db.saveFriends([official, mom, chen, bo, jia, zhou])
        db.setMyId(meId)

        let now = Int(Date().timeIntervalSince1970 * 1000)
        func msg(_ id: String, _ conv: String, _ from: String, _ name: String,
                 _ type: String, _ text: String, _ ago: Int, dur: Int = 0,
                 mentions: [String]? = nil) -> CCMessage {
            CCMessage(id: id, convId: conv, from: from, fromName: name, fromAvatar: nil,
                      fromAvatarImage: nil, type: type, text: text, url: nil, packetId: nil,
                      createdAt: now - ago * 1000, dur: dur, recalled: false, mentions: mentions,
                      giftStatus: nil,
                      callStatus: type == "call" ? "canceled" : nil,
                      callDur: type == "call" ? 0 : nil,
                      callFrom: type == "call" ? from : nil, extra: nil)
        }

        let dMom = "d:u101:u102"
        let dChen = "d:u101:u103"
        let dBo = "d:u101:u104"
        let dJia = "d:u101:u105"
        let gTeam = "g:g200"

        let dOfficial = "d:u101:u10000"
        let convs = [
            CCConversation(convId: dOfficial, type: "direct", title: nil,
                           peer: CCPeer(id: officialId, nickname: official.nickname, remark: nil,
                                        avatar: official.avatar, avatarImage: nil, online: true,
                                        account: official.account, official: true, officialTitle: "官方",
                                        vip: nil, rainbow: nil),
                           lastMessage: msg("s0", dOfficial, officialId, "CC 官方团队", "text",
                                            "欢迎使用 CC，功能介绍与隐私说明都在这里", 600),
                           unread: 0, updatedAt: now - 600 * 1000, reads: nil),
            CCConversation(convId: dMom, type: "direct", title: nil,
                           peer: CCPeer(id: mom.id, nickname: mom.nickname, remark: mom.remark,
                                        avatar: mom.avatar, avatarImage: nil, online: true,
                                        account: mom.account, official: false, officialTitle: nil,
                                        vip: nil, rainbow: nil),
                           lastMessage: msg("s4", dMom, mom.id, "妈妈", "text", "晚上回家吃饭吗", 120),
                           unread: 2, updatedAt: now - 120 * 1000,
                           reads: ["u102": now - 60 * 1000]),
            CCConversation(convId: dChen, type: "direct", title: nil,
                           peer: CCPeer(id: chen.id, nickname: chen.nickname, remark: nil,
                                        avatar: chen.avatar, avatarImage: nil, online: false,
                                        account: chen.account, official: false, officialTitle: nil,
                                        vip: nil, rainbow: nil),
                           lastMessage: msg("s7", dChen, meId, "林知夏", "text", "方案我看完了，明天给你回复", 900),
                           unread: 0, updatedAt: now - 900 * 1000, reads: nil),
            CCConversation(convId: gTeam, type: "group", title: "产品小组",
                           peer: nil,
                           lastMessage: msg("s10", gTeam, jia.id, "嘉嘉", "text", "@林知夏 明天的评审你来讲？", 1800,
                                            mentions: [meId]),
                           unread: 5, updatedAt: now - 1800 * 1000,
                           reads: ["u105": now - 1200 * 1000, "u103": now - 900 * 1000],
                           atMe: CCAtRef(id: "s10", by: "嘉嘉", name: "嘉嘉", at: now - 1800 * 1000)),
            CCConversation(convId: dBo, type: "direct", title: nil,
                           peer: CCPeer(id: bo.id, nickname: bo.nickname, remark: nil,
                                        avatar: bo.avatar, avatarImage: nil, online: false,
                                        account: bo.account, official: false, officialTitle: nil,
                                        vip: nil, rainbow: nil),
                           lastMessage: msg("s11", dBo, bo.id, "阿博", "call", "", 3600),
                           unread: 0, updatedAt: now - 3600 * 1000, reads: nil),
            CCConversation(convId: dJia, type: "direct", title: nil,
                           peer: CCPeer(id: jia.id, nickname: jia.nickname, remark: nil,
                                        avatar: jia.avatar, avatarImage: nil, online: true,
                                        account: jia.account, official: false, officialTitle: nil,
                                        vip: nil, rainbow: nil),
                           lastMessage: msg("m5", dJia, jia.id, "嘉嘉", "text", "[图片]", 7200),
                           unread: 0, updatedAt: now - 7200 * 1000, reads: nil),
        ]
        db.saveConversations(convs)

        db.saveMessages([
            msg("s0", dOfficial, officialId, "CC 官方团队", "text",
                "欢迎使用 CC，功能介绍与隐私说明都在这里", 600),
            msg("s1", dMom, mom.id, "妈妈", "text", "周末回来吗", 600),
            msg("s2", dMom, meId, "林知夏", "text", "回，周六下午到", 540),
            msg("s3", dMom, mom.id, "妈妈", "text", "好，我炖排骨", 300),
            msg("s4", dMom, mom.id, "妈妈", "text", "晚上回家吃饭吗", 120),
            msg("s5", dChen, chen.id, "陈亦然", "text", "首页那版改了不少？", 1200),
            msg("s6", dChen, meId, "林知夏", "text", "改了，会话列表排序和输入栏都重做了", 1100),
            msg("s7", dChen, meId, "林知夏", "text", "方案我看完了，明天给你回复", 900),
            msg("s8", gTeam, jia.id, "嘉嘉", "text", "群公告更新了，记得看", 2400),
            msg("s9", gTeam, meId, "林知夏", "text", "收到", 2100),
            msg("s10", gTeam, jia.id, "嘉嘉", "text", "@林知夏 明天的评审你来讲？", 1800,
                mentions: [meId]),
            msg("s11", dBo, bo.id, "阿博", "call", "", 3600, dur: 0),
        ])

        // 写盘后自检：数量对不上就清掉标记，下次启动重来，避免拿一份空库去截图
        let convCount = db.conversations().count
        let friendCount = db.friends().count
        print("[CCSimSeed] conversations=\(convCount) friends=\(friendCount) db=\(db.databasePath)")
        if convCount == 0 || friendCount == 0 {
            UserDefaults.standard.removeObject(forKey: flag)
        }
    }
}
#endif
