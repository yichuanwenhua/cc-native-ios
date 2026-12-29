import SwiftUI

// MARK: - 功能介绍（与网页版 GUIDE_GROUPS 一一对应）

struct CCGuideItem: Identifiable {
    let key: String        // 对应 Assets 里的截图名
    let title: String
    let sub: String
    let desc: String
    var id: String { key }
    var imageName: String { "CCGuide/\(key)" }
}

struct CCGuideGroup: Identifiable {
    let cap: String
    let lead: String
    let items: [CCGuideItem]
    var id: String { cap }
}

enum CCGuideBook {
    static let groups: [CCGuideGroup] = [
        CCGuideGroup(cap: "沟通", lead: "聊天、通话、好友放在一起，日常沟通不用换地方。", items: [
            CCGuideItem(key: "chat-list", title: "实时消息", sub: "新消息自动置顶，未读红点一眼看清。",
                        desc: "会话列表按最后一条消息的时间排序，任何新消息都会把该会话推到最上面；右侧红点是未读条数，进会话即回已读。顶部支持搜索好友与聊天记录，右上角可以直接发起新的聊天或群聊。"),
            CCGuideItem(key: "chat-room", title: "聊天与语音通话", sub: "图文视频红包都在这里，也能直接打语音。",
                        desc: "文字、图片、语音、视频、文件、红包和转账都在同一个会话里，长按图片可保存、转发；消息已读会显示回执。好友不在线也能拨打语音，未接通会自动留下一条“未接提醒”，点一下就能回拨。"),
            CCGuideItem(key: "contacts", title: "好友与群聊", sub: "按 CC 号精确加好友，群聊可邀请和 @。",
                        desc: "添加好友必须输入完整 CC 号精确搜索，不支持模糊匹配，避免加错人；好友申请 7 天内未通过自动失效。群聊支持成员邀请、@提醒、改群名与查看群资料。通讯录点好友进个人主页，只有消息列表点会话才进聊天。"),
        ]),
        CCGuideGroup(cap: "社交", lead: "社区的七个入口都收在「发现」里，一页就能全部看到。", items: [
            CCGuideItem(key: "discover", title: "发现", sub: "社区玩法都从这里进，七个入口一页看完。",
                        desc: "朋友圈、同频聊天、话题广场、附近的人、小游戏、福利中心与扫一扫，七个入口集中在这一页，新的玩法也接在这里。"),
            CCGuideItem(key: "moments", title: "朋友圈", sub: "发图文、点赞评论，还能换自己的封面。",
                        desc: "发图文动态、点赞与评论都在这里；可以给自己换一张封面背景，背景图只在本人主页出现。多图上传会先本地预览再逐张压缩上传，某一张失败可以单独重试，不用重新选图。"),
            CCGuideItem(key: "square", title: "同频聊天", sub: "全平台共用的公共频道，想说就说。",
                        desc: "全平台注册用户共用的公共交流空间，发一句话所有人都能看到，也会有人回复。它不是群聊，不需要被谁拉进去，也不会被消息轰炸。"),
            CCGuideItem(key: "topics", title: "话题广场", sub: "一句话全平台可见，点赞回复都方便。",
                        desc: "一条最多 300 字，全平台可见；可以点赞、回复，自己发的帖子会标出「我发布的」。适合发一句想法、求个推荐，或者找个同好。"),
            CCGuideItem(key: "nearby", title: "附近的人", sub: "按距离看同城用户，一键打招呼。",
                        desc: "按距离由近到远列出同城用户，一眼看到谁在附近，一键打招呼。位置只用于计算距离，别人看不到你的具体位置，也可以选择不参与附近。"),
        ]),
        CCGuideGroup(cap: "娱乐", lead: "随手玩一局、顺手签个到，都不用跳出去。", items: [
            CCGuideItem(key: "games", title: "小游戏", sub: "五子棋、四子棋、黑白棋，随时开局。",
                        desc: "五子棋、四子棋、黑白棋三款经典棋类，随时和 AI 开局，也可以邀请好友对局，棋局在聊天里进行，不用另开应用。"),
            CCGuideItem(key: "welfare", title: "福利中心", sub: "每日签到领现金，连签 7 天最多 1 元。",
                        desc: "每天点一次签到，连签 7 天最多领 1 元，签到金直接进零钱，可以拿去发红包；新人礼包、会员特权与零钱明细都在这一页，签到金由平台发放，不用花一分钱。"),
        ]),
        CCGuideGroup(cap: "账户与身份", lead: "会员、零钱、个人资料，看清每一笔、每一项。", items: [
            CCGuideItem(key: "vip", title: "会员中心", sub: "黑金卡看等级与到期，多档可选还能送人。",
                        desc: "黑金卡面显示当前等级、到期时间与剩余天数；1 / 3 / 6 / 12 个月多档可选，时间越长越划算。支持把时长当礼物送给好友，也能用自己的会员卡直接激活，权益到期会自动累计。"),
            CCGuideItem(key: "wallet", title: "钱包", sub: "零钱收支、红包转账明细，余额可隐藏。",
                        desc: "零钱收支、红包与转账明细集中查看，可按收入或支出筛选、按月分组；零钱由平台统一充值，可用于红包、转账与会员。「我」页的余额默认隐藏，点一下才显示。"),
            CCGuideItem(key: "profile", title: "个人主页", sub: "资料与认证集中展示，可发消息打语音。",
                        desc: "头像、昵称、CC 号、地区与官方认证铭牌集中展示；可以直接发消息、拨打语音、看对方朋友圈，也能设置备注。"),
            CCGuideItem(key: "me", title: "我", sub: "资料、钱包、会员、设置集中在一页。",
                        desc: "个人资料、钱包、会员、设置与账号安全都收在这一页，常用的入口不用翻找；底部一行会写明当前版本与聊天记录保存天数。"),
        ]),
        CCGuideGroup(cap: "工具与体验", lead: "加好友、找资料、夜里聊天，都顺手。", items: [
            CCGuideItem(key: "scan", title: "扫一扫", sub: "整屏取景扫二维码，也能从相册选图。",
                        desc: "整屏取景，对准二维码自动识别，命中后直接进入对方个人主页；也能从相册选一张已有的二维码图，或手动输入 CC 号找人。右上角「我的」可以随时调出自己的二维码。"),
            CCGuideItem(key: "qr", title: "我的二维码", sub: "名片式二维码，扫码加好友、可存图。",
                        desc: "头像、昵称、地区与二维码排在同一张名片卡上，扫码即可加好友；支持把名片保存成图片发出去，也可以直接复制自己的 CC 号。"),
            CCGuideItem(key: "dark", title: "深色模式", sub: "全站深浅色一键切换，夜里看着不刺眼。",
                        desc: "浅色与深色一键切换，全站跟着变，也可以跟随系统；电脑三栏、手机单栏都做了适配，深色下长时间聊天更省眼。"),
        ]),
    ]

    static var all: [CCGuideItem] { groups.flatMap { $0.items } }
}

// MARK: - 功能介绍页

@MainActor
struct GuidePage: View {
    var onBack: () -> Void
    @State private var viewing: CCGuideItem?

    private let cols = [GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12)]

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "功能介绍", onBack: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero
                    Text("按沟通、社交、娱乐、账户、工具五组排列，共 \(CCGuideBook.all.count) 项功能。点任意截图可以放大看细节，左右滑动或点两侧箭头翻页。")
                        .font(.system(size: 12.5)).foregroundColor(CC.text3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 16).padding(.top, 2).padding(.bottom, 16)

                    ForEach(CCGuideBook.groups) { g in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(g.cap).font(.system(size: 13, weight: .semibold)).foregroundColor(CC.text2)
                                .padding(.horizontal, 16)
                            Text(g.lead).font(.system(size: 12.5)).foregroundColor(CC.text3)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 16)
                            LazyVGrid(columns: cols, spacing: 14) {
                                ForEach(g.items) { it in
                                    Button { viewing = it } label: { card(it) }
                                        .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 14)
                        }
                        .padding(.bottom, 20)
                    }

                    Text("完整更新记录在「设置 → 关于 CC」，也可以访问 yccmhq.cn 了解。")
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                        .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                        .padding(.horizontal, 24).padding(.bottom, 30)
                }
                .padding(.top, 14)
            }
        }
        .background(CC.bg)
        .sheet(item: $viewing) { it in
            GuideViewer(start: it) { viewing = nil }
        }
    }

    private var hero: some View {
        VStack(spacing: 6) {
            Text("CC · 即时通讯").font(.system(size: 11.5, weight: .medium)).foregroundColor(CC.green)
            Text("功能介绍").font(.system(size: 23, weight: .bold)).foregroundColor(CC.text)
            Text("手机和网页同一套账号，打开就能用。").font(.system(size: 12.5)).foregroundColor(CC.text3)
            Text("当前版本 \(CCConfig.appVersion)")
                .font(.system(size: 11)).foregroundColor(CC.text3)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
    }

    private func card(_ it: CCGuideItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(CC.hover)
                Image(it.imageName)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            }
            .aspectRatio(390.0 / 600.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(CC.line, lineWidth: 0.6)
            )
            Text(it.title).font(.system(size: 13, weight: .semibold)).foregroundColor(CC.text)
                .lineLimit(1).padding(.top, 7)
            Text(it.sub).font(.system(size: 11)).foregroundColor(CC.text3)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                .padding(.top, 1)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 截图放大（左右翻页）

@MainActor
struct GuideViewer: View {
    let start: CCGuideItem
    var onClose: () -> Void
    @State private var idx: Int

    init(start: CCGuideItem, onClose: @escaping () -> Void) {
        self.start = start
        self.onClose = onClose
        let all = CCGuideBook.all
        _idx = State(initialValue: max(0, all.firstIndex(where: { $0.key == start.key }) ?? 0))
    }

    private var all: [CCGuideItem] { CCGuideBook.all }
    private var cur: CCGuideItem { all[min(max(idx, 0), all.count - 1)] }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Text("\(idx + 1) / \(all.count)")
                        .font(.system(size: 13, weight: .medium)).foregroundColor(.white.opacity(0.7))
                    Spacer()
                    Button { onClose() } label: {
                        CCIconView("i-x", size: 18, color: .white)
                            .frame(width: 36, height: 36).background(Color.white.opacity(0.12)).clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16).padding(.top, 8)

                TabView(selection: $idx) {
                    ForEach(Array(all.enumerated()), id: \.offset) { i, it in
                        Image(it.imageName)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .padding(.horizontal, 18)
                            .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                VStack(alignment: .leading, spacing: 6) {
                    Text(cur.title).font(.system(size: 16, weight: .semibold)).foregroundColor(.white)
                    Text(cur.desc)
                        .font(.system(size: 12.5)).foregroundColor(.white.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 28)
            }

            HStack {
                Button { if idx > 0 { idx -= 1 } } label: {
                    CCIconView("i-chevron-left", size: 18, color: .white)
                        .frame(width: 38, height: 38).background(Color.white.opacity(0.10)).clipShape(Circle())
                }
                .buttonStyle(.plain)
                Spacer()
                Button { if idx < all.count - 1 { idx += 1 } } label: {
                    CCIconView("i-chevron-right", size: 18, color: .white)
                        .frame(width: 38, height: 38).background(Color.white.opacity(0.10)).clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 120)
        }
    }
}
