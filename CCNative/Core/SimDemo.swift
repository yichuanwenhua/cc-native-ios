import Foundation

#if targetEnvironment(simulator)
/// 模拟器截图专用演示内容。
/// 截图时假 token 打服务端必然 401，这些二级页（附近的人 / 话题广场 / 福利中心 / 朋友圈 / 会员 / 钱包）
/// 如果只走网络会全空，截出来没法验收 UI，所以在模拟器里改用这套本地演示数据。
@MainActor
enum CCSimDemo {
    static var on: Bool { CCSimSeed.enabled }

    /// 全站时间戳统一毫秒（网页版与原生 UI 都按毫秒解析）
    private static var now: Int { Int(Date().timeIntervalSince1970 * 1000) }

    // MARK: - 附近的人

    static func nearby() -> CCNearbyResp {
        let near = [
            CCNearbyUser(id: "u103", account: "66778899", nickname: "陈亦然", avatar: 6, avatarImage: nil,
                         signature: "做产品，也做咖啡", vip: nil, official: false, dist: 120, online: true),
            CCNearbyUser(id: "u105", account: "90123456", nickname: "嘉嘉", avatar: 8, avatarImage: nil,
                         signature: "今天也在摸鱼", vip: nil, official: false, dist: 460, online: true),
            CCNearbyUser(id: "u107", account: "30218866", nickname: "许一诺", avatar: 10, avatarImage: nil,
                         signature: "在泉州开了一家小书店", vip: nil, official: false, dist: 880, online: false),
            CCNearbyUser(id: "u108", account: "55661122", nickname: "林岸", avatar: 11, avatarImage: nil,
                         signature: "爬山、拍照、发呆", vip: nil, official: false, dist: 1500, online: false),
        ]
        let city = [
            CCNearbyUser(id: "u109", account: "77880011", nickname: "苏晚", avatar: 12, avatarImage: nil,
                         signature: "西街的傍晚最好看", vip: nil, official: false, dist: 3200, online: true),
            CCNearbyUser(id: "u110", account: "66550022", nickname: "阿哲", avatar: 13, avatarImage: nil,
                         signature: "摄影 / 骑行 / 露营", vip: nil, official: false, dist: 5400, online: false),
        ]
        return CCNearbyResp(located: true, city: "福建 泉州", near: near, cityList: city)
    }

    // MARK: - 话题广场

    static func topics() -> [CCTopic] {
        [
            CCTopic(id: "t1", text: "今晚西街的灯会人很多，建议早点去，七点后基本走不动。",
                    at: now - 600 * 1000, from: "u103", name: "陈亦然", avatar: 6, avatarImage: nil,
                    vip: false, official: false, likes: 12, liked: false, replies: 3),
            CCTopic(id: "t2", text: "有人在泉州做独立开发吗？想找人一起做点小工具。",
                    at: now - 2400 * 1000, from: "u107", name: "许一诺", avatar: 10, avatarImage: nil,
                    vip: true, official: false, likes: 26, liked: true, replies: 8),
            CCTopic(id: "t3", text: "刚把 App 的会话列表改成先读本地库，打开就是满屏内容，再也不转圈了。",
                    at: now - 7200 * 1000, from: "u101", name: "林知夏", avatar: 3, avatarImage: nil,
                    vip: false, official: false, likes: 41, liked: false, replies: 5),
            CCTopic(id: "t4", text: "周末去清源山，早上六点的雾最好，人又少。",
                    at: now - 14400 * 1000, from: "u108", name: "林岸", avatar: 11, avatarImage: nil,
                    vip: false, official: false, likes: 18, liked: false, replies: 2),
        ]
    }

    // MARK: - 福利中心

    static func welfare() -> CCWelfareResp {
        CCWelfareResp(days: [0, 1, 2], streak: 3, today: 3, checked: false, checkedToday: false,
                      balance: 12.8, fen: 1280, week: nil,
                      rules: ["每天签到一次，连续签到零钱翻倍",
                              "签到所得零钱可直接用于购物抵扣",
                              "断签后连续天数从 1 重新计算"],
                      cardCount: 1)
    }

    // MARK: - 朋友圈

    static func moments() -> [CCMoment] {
        [
            CCMoment(id: "mo1", from: "u103", fromName: "陈亦然", fromAvatar: 6, fromAvatarImage: nil,
                     vip: false, vipLabel: nil, official: false, officialType: nil,
                     text: "新到的豆子，手冲出来有股桂花味。周末店里试喝，来的人都有份。",
                     images: nil, at: now - 900 * 1000,
                     likes: [CCMomentLike(id: "u101", name: "林知夏"),
                             CCMomentLike(id: "u105", name: "嘉嘉")],
                     comments: [CCMomentComment(id: "c1", from: "u105", name: "嘉嘉",
                                                text: "周六下午到，留一杯给我", at: now - 600 * 1000)]),
            CCMoment(id: "mo2", from: "u107", fromName: "许一诺", fromAvatar: 10, fromAvatarImage: nil,
                     vip: true, vipLabel: "会员", official: false, officialType: nil,
                     text: "书店的灯换成了暖光，晚上看书终于不刺眼了。",
                     images: nil, at: now - 5400 * 1000,
                     likes: [CCMomentLike(id: "u101", name: "林知夏")],
                     comments: nil),
            CCMoment(id: "mo3", from: "u101", fromName: "林知夏", fromAvatar: 3, fromAvatarImage: nil,
                     vip: false, vipLabel: nil, official: false, officialType: nil,
                     text: "把网页版的功能一页一页搬到原生 App 上，今天终于把底栏和图标全对上了。",
                     images: nil, at: now - 10800 * 1000, likes: nil, comments: nil),
        ]
    }

    // MARK: - 会员中心

    static func vip() -> CCVipResp {
        let plans = [
            CCVipPlan(id: "p1", name: "1 个月", months: 1, price: 1200, note: nil),
            CCVipPlan(id: "p3", name: "3 个月", months: 3, price: 3000, note: nil),
            CCVipPlan(id: "p6", name: "6 个月", months: 6, price: 5400, note: nil),
            CCVipPlan(id: "p12", name: "12 个月", months: 12, price: 9600, note: "最划算"),
        ]
        let st = CCVipState(active: false, months: 0, days: 0, expireAt: nil, label: "未开通", rainbow: false)
        return CCVipResp(vip: st, plans: plans, benefits: nil, balance: 128800,
                         history: nil, cards: nil, cardCount: 0)
    }

    // MARK: - 同频聊天（广场）

    static func square() -> (msgs: [CCSquareMessage], online: Int) {
        func m(_ id: String, _ from: String, _ name: String, _ avatar: Int,
               _ text: String, _ ago: Int, vip: Bool = false) -> CCSquareMessage {
            CCSquareMessage(id: id, from: from, type: "text", text: text, url: nil,
                            recalled: false, createdAt: now - ago * 60 * 1000, fromName: name,
                            fromAvatar: avatar, fromAvatarImage: nil, vip: vip, official: false)
        }
        return ([
            m("sq1", "u103", "陈亦然", 6, "有人在泉州做独立开发吗？最近想找人一起做点小工具。", 240),
            m("sq2", "u107", "许一诺", 10, "我在西街开书店，店里可以当个线下据点。", 200, vip: true),
            m("sq3", "u101", "林知夏", 3, "算我一个，我最近在做一个 IM 的原生客户端。", 150),
            m("sq4", "u105", "嘉嘉", 8, "周末要不要约个咖啡，聊聊各自在做什么。", 90),
        ], 26)
    }

    // MARK: - 会员卡包 / 好友申请 / 加好友

    static func cards() -> CCVipCardsResp {
        CCVipCardsResp(cards: [
            CCVipCard(id: "c1", days: 3, source: "update", status: "unused",
                      note: "1.10.x 版本更新附赠", fromName: nil, usedAt: nil, at: now - 26 * 3600 * 1000),
            CCVipCard(id: "c2", days: 1, source: "friend", status: "unused",
                      note: nil, fromName: "嘉嘉", usedAt: nil, at: now - 3 * 86400 * 1000),
        ], history: [
            CCVipCard(id: "c0", days: 2, source: "welcome", status: "used",
                      note: nil, fromName: nil, usedAt: now - 40 * 86400 * 1000, at: now - 42 * 86400 * 1000),
        ], count: 2)
    }

    static func friendRequests() -> CCFriendRequestsResp {
        let a = CCUser(id: "u107", account: "88881234", nickname: "许一诺", avatar: 10)
        let b = CCUser(id: "u108", account: "88885678", nickname: "林岸", avatar: 11)
        let c = CCUser(id: "u109", account: "88889999", nickname: "苏晚", avatar: 12)
        return CCFriendRequestsResp(
            incoming: [
                CCFriendRequestRow(id: "r1", note: "西街书店的许一诺，想加个好友", at: now - 40 * 60 * 1000,
                                   status: "pending", user: a),
                CCFriendRequestRow(id: "r2", note: "通过名片添加", at: now - 5 * 3600 * 1000,
                                   status: "pending", user: b),
            ],
            outgoing: [
                CCFriendRequestRow(id: "r3", note: "想聊聊本地生活合作", at: now - 22 * 3600 * 1000,
                                   status: "pending", user: c),
            ])
    }

    static func addFriendSearch() -> CCSearchUser {
        CCSearchUser(id: "u107", account: "88881234", nickname: "许一诺",
                     avatar: 10, avatarImage: nil, official: false,
                     isFriend: false, pending: false, incoming: false)
    }

    // MARK: - 搜索聊天记录

    static func searchHits(_ q: String) -> [CCSearchMsgHit] {
        [
            CCSearchMsgHit(id: "s1", convId: "d:u101:u102", from: "u102", fromName: "妈妈",
                           type: "text", text: "周末回来吗？我炖了排骨，你爸买的豆子也不错",
                           createdAt: now - 3 * 60 * 1000, title: "妈妈"),
            CCSearchMsgHit(id: "s2", convId: "g:g200", from: "u103", fromName: "陈亦然",
                           type: "text", text: "周末的评审我这边可以先出个草稿，周日晚上发群里",
                           createdAt: now - 47 * 60 * 1000, title: "产品小组"),
            CCSearchMsgHit(id: "s3", convId: "d:u101:u105", from: "u105", fromName: "嘉嘉",
                           type: "text", text: "周末要不要一起去西街那家书店，听说换了暖光",
                           createdAt: now - 5 * 3600 * 1000, title: "嘉嘉"),
            CCSearchMsgHit(id: "s4", convId: "d:u101:u103", from: "u101", fromName: "林知夏",
                           type: "text", text: "周末我整理一下原生端的聊天页，下周一同步进度",
                           createdAt: now - 26 * 3600 * 1000, title: "陈亦然"),
        ]
    }

    // MARK: - 钱包

    static func wallet() -> (Double, [CCWalletTxn]) {
        let txns = [
            CCWalletTxn(id: "w1", kind: "checkin", amount: 50, balance: 128800, note: "每日签到", at: now - 3600 * 1000),
            CCWalletTxn(id: "w2", kind: "refund", amount: 1200, balance: 128750, note: "订单退款", at: now - 40 * 86400 * 1000),
            CCWalletTxn(id: "w3", kind: "pay", amount: -600, balance: 127550, note: "给嘉嘉发的红包", at: now - 200 * 86400 * 1000),
        ]
        return (128800, txns)
    }

    /// 红包详情（网页版 rp-card）：群拼手气红包，未领取 → 「開」按钮 + 已领名单
    static func packetDetail(_ id: String, opened: Bool = false) -> CCPacket {
        let claims = opened
            ? [CCPacketClaim(userId: "u101", nickname: "林知夏", avatar: 1, avatarImage: nil,
                             amount: 1888, at: now - 60 * 1000)]
            : [CCPacketClaim(userId: "u103", nickname: "陈亦然", avatar: 6, avatarImage: nil,
                             amount: 1666, at: now - 8 * 60 * 1000)]
        return CCPacket(
            id: id, convId: "g:g200", senderId: "u103", senderName: "陈亦然",
            kind: "lucky", total: 8888, count: 5, remaining: opened ? 5334 : 7222,
            remainCount: opened ? 3 : 4, blessing: "新年快乐，万事顺遂",
            createdAt: now - 12 * 60 * 1000, expireAt: now + 24 * 3600 * 1000,
            claims: claims, isSender: false, finished: false, expired: false,
            mine: opened, myAmount: opened ? 1888 : nil,
            senderAvatar: 6, senderAvatarImage: nil)
    }

    /// 转账详情（网页版 tfx-card）：妈妈转来 520，待我收款
    static func transferDetail(_ id: String, status: String = "pending") -> CCTransferInfo {
        CCTransferInfo(id: id, convId: "d:u101:u102", from: "u102", to: "u101",
                       fromName: "妈妈", toName: "林知夏", amount: 52000,
                       note: "生活费", status: status,
                       createdAt: now - 6 * 60 * 1000, acceptedAt: nil,
                       isSender: false, isReceiver: true,
                       fromAvatar: 2, fromAvatarImage: nil, toAvatar: 1, toAvatarImage: nil)
    }

    /// 进行中的五子棋对局（棋盘 15×15，几颗子 + 最后一次落子高亮）
    static func gameState() -> CCGameState {
        var board = [Int](repeating: 0, count: 225)
        func put(_ x: Int, _ y: Int, _ m: Int) { board[y * 15 + x] = m }
        put(7, 7, 1); put(8, 8, 2)
        put(6, 8, 1); put(8, 6, 2)
        put(8, 7, 1); put(6, 6, 2)
        put(9, 7, 1); put(5, 9, 2)
        put(7, 9, 1); put(4, 10, 2)
        var g = CCGameState(id: "g1", type: "gomoku", convId: "d:u101:u102",
                            host: "u101", guest: "u102", status: "playing",
                            turn: "u102", board: board,
                            lastMove: CCGameMove(x: 4, y: 10, col: nil, row: nil, side: "guest", mark: 2),
                            winLine: [], winner: nil, resigned: nil, passed: nil,
                            cols: 15, rows: 15, rematch: 0, counts: nil)
        return g
    }

    /// 聊天信息面板要用的名片数据（地区 / 签名 / 在线）
    static func user(_ id: String) -> CCUser? {
        let now = Int(Date().timeIntervalSince1970 * 1000)
        switch id {
        case "u102":
            return CCUser(id: "u102", account: "20261229", nickname: "妈妈",
                          signature: "把日子过成想要的样子", region: "福建 泉州", avatar: 5,
                          avatarImage: nil, balance: nil, lucky: false, official: false,
                          officialType: nil, officialTitle: nil, vip: nil, cover: nil,
                          createdAt: 0, online: true, remark: "妈妈")
        case "u10000":
            return CCUser(id: "u10000", account: "10000", nickname: "CC 官方团队",
                          signature: "平台公告与活动都在这里", region: "福建 泉州", avatar: 1,
                          avatarImage: nil, balance: nil, lucky: false, official: true,
                          officialType: "platform", officialTitle: "官方", vip: nil, cover: nil,
                          createdAt: 0, online: true, remark: nil)
        default:
            return nil
        }
    }

    /// 群资料：产品小组（5 人）——截图里要出「5 位成员 · 3 人在线」和群公告条
    static func groupInfo(_ id: String) -> CCGroupInfo? {
        guard id == "g200" else { return nil }
        let members = [
            CCGroupMember(id: "u101", nickname: "林知夏", account: "88888888", avatar: 3,
                          avatarImage: nil, role: "owner", muted: false, online: true, alias: nil,
                          realNickname: "林知夏", official: nil, officialType: nil, kickAt: nil),
            CCGroupMember(id: "u102", nickname: "妈妈", account: "62345178", avatar: 5,
                          avatarImage: nil, role: "member", muted: false, online: true, alias: nil,
                          realNickname: "妈妈", official: nil, officialType: nil, kickAt: nil),
            CCGroupMember(id: "u103", nickname: "亦然", account: "66778899", avatar: 6,
                          avatarImage: nil, role: "admin", muted: false, online: true, alias: "亦然",
                          realNickname: "陈亦然", official: nil, officialType: nil, kickAt: nil),
            CCGroupMember(id: "u104", nickname: "阿博", account: "31204567", avatar: 7,
                          avatarImage: nil, role: "member", muted: false, online: false, alias: nil,
                          realNickname: "阿博", official: nil, officialType: nil, kickAt: nil),
            CCGroupMember(id: "u105", nickname: "嘉嘉", account: "90123456", avatar: 8,
                          avatarImage: nil, role: "member", muted: false, online: false, alias: nil,
                          realNickname: "嘉嘉", official: nil, officialType: nil, kickAt: nil)
        ]
        return CCGroupInfo(
            id: "g200", name: "产品小组",
            announce: "本周评审挪到周四 20:00，材料提前半天发群里",
            announceAt: now - 90 * 60 * 1000, announceBy: "林知夏",
            avatar: 2, ownerId: "u101", memberCount: members.count, adminCount: 1,
            myRole: "owner", canManage: true, isOwner: true,
            members: members,
            createdAt: now - 200 * 86400 * 1000, inviteMode: "free")
    }
}
#endif
