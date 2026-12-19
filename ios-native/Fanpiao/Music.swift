import SwiftUI
import AVFoundation
import UserNotifications

// MARK: - 5.8 饭点音乐
//
// 5 首原创循环小曲（代码合成，没有版权问题，装在 App 里，不用联网、不用开发者账号）：
// 早上「晨光煎蛋」、中午「食堂排队」、下午「三分糖」、晚上「回宿舍」、深夜「泡面时间」。
// 和别的 App 的音乐混着放（不打断你在听的歌）；按场景自动换曲；「慢慢吃」计时 15 分钟，到点音乐慢慢停。
// Apple Music 歌单要交开发者账号才能接，等用户定了再做。

struct MusicTrack: Identifiable, Hashable {
    let id: String
    let name: String
    let mood: String
    let color: UInt32
    let icon: String
}

@MainActor @Observable
final class MusicBox {
    static let shared = MusicBox()
    static let tracks: [MusicTrack] = [
        MusicTrack(id: "fp_morning", name: "晨光煎蛋", mood: "早上 · 轻快", color: 0xffb27a, icon: "sunrise.fill"),
        MusicTrack(id: "fp_lunch", name: "食堂排队", mood: "中午 · 有劲", color: 0xff6a6a, icon: "fork.knife"),
        MusicTrack(id: "fp_tea", name: "三分糖", mood: "下午 · 爵士", color: 0xd8a2ff, icon: "cup.and.saucer.fill"),
        MusicTrack(id: "fp_dinner", name: "回宿舍", mood: "晚上 · 暖", color: 0xffd27a, icon: "house.fill"),
        MusicTrack(id: "fp_night", name: "泡面时间", mood: "深夜 · 慢", color: 0x7a8cff, icon: "moon.stars.fill"),
    ]

    var current: MusicTrack?
    var playing = false
    /// 「慢慢吃」还剩几秒（nil = 没开）
    var slowLeft: Int?
    var slowTotal = 900
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var timer: Timer?
    var auto: Bool { UserDefaults.standard.object(forKey: "fp.musicAuto") as? Bool ?? true }
    var volume: Double {
        get { UserDefaults.standard.object(forKey: "fp.musicVol") as? Double ?? 0.6 }
        set { UserDefaults.standard.set(newValue, forKey: "fp.musicVol") }
    }

    /// 按现在几点挑一首
    static func forHour(_ h: Double) -> MusicTrack {
        switch h {
        case 5..<10: return tracks[0]
        case 10..<14: return tracks[1]
        case 14..<17: return tracks[2]
        case 17..<22: return tracks[3]
        default: return tracks[4]
        }
    }

    func play(_ t: MusicTrack) {
        if HubPlayer.shared.playing { HubPlayer.shared.pause() }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        if current?.id != t.id || player == nil {
            guard let url = Bundle.main.url(forResource: t.id, withExtension: "m4a"),
                  let p = try? AVAudioPlayer(contentsOf: url) else { return }
            player?.stop()
            p.numberOfLoops = -1
            p.volume = 0
            p.prepareToPlay()
            player = p
        }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { current = t; playing = true }
        player?.play()
        player?.setVolume(Float(volume), fadeDuration: 1.2)
    }

    func toggle(hour: Double) {
        if playing { pause() } else { play(current ?? Self.forHour(hour)) }
    }

    func pause(fade: Double = 0.6) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { playing = false }
        player?.setVolume(0, fadeDuration: fade)
        let p = player
        DispatchQueue.main.asyncAfter(deadline: .now() + fade) { [weak self] in
            if self?.playing == false { p?.pause() }
        }
    }

    func setVolume(_ v: Double) { volume = v; player?.volume = Float(v) }

    /// 场景变了：开着「跟着场景换」就换曲（正在放的才换）
    func follow(hour: Double) {
        guard auto, playing else { return }
        let t = Self.forHour(hour)
        if t.id != current?.id { play(t) }
    }

    /// 慢慢吃：吃一顿饭至少 15 分钟（细嚼慢咽更容易吃饱），到点音乐慢慢停 + 轻轻震一下
    func startSlow(minutes: Int, hour: Double) {
        slowTotal = minutes * 60
        withAnimation { slowLeft = slowTotal }
        if !playing && !HubPlayer.shared.playing { play(current ?? Self.forHour(hour)) }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let l = self.slowLeft else { return }
                if l <= 1 {
                    self.stopSlow(done: true)
                } else { self.slowLeft = l - 1 }
            }
        }
        // 锁屏了也提醒
        let n = UNMutableNotificationContent()
        n.title = "这一顿吃了 \(minutes) 分钟"
        n.body = "慢慢吃完的饭更顶饱。吃好了记得点「吃了」。"
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "fp.slow", content: n,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(minutes * 60), repeats: false)))
    }

    func stopSlow(done: Bool = false) {
        timer?.invalidate(); timer = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["fp.slow"])
        withAnimation { slowLeft = nil }
        if done {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            pause(fade: 4)
            HubPlayer.shared.pause()
        }
    }
}

/// 会跳的小音柱（放着的时候动，停了慢慢落下）
struct EQBars: View {
    var on: Bool
    var color: Color = .white
    var count = 4
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !on)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 2.2) {
                ForEach(0..<count, id: \.self) { i in
                    let v = on ? 0.35 + 0.65 * abs(sin(t * (3.1 + Double(i) * 1.37) + Double(i))) : 0.22
                    Capsule().fill(color).frame(width: 3, height: 4 + 12 * v)
                }
            }
            .frame(height: 16, alignment: .bottom)
            .animation(.easeOut(duration: 0.25), value: on)
        }
    }
}

/// 首页上的音乐小胶囊：点一下放 / 停，点别处打开音乐页（5.9.1 起是完整的音乐页：Apple Music、本地音乐、饭票小曲）
struct MusicPill: View {
    @Environment(AppModel.self) private var model
    @Environment(\.warmUI) private var warm
    @State private var box = MusicBox.shared
    @State private var hub = HubPlayer.shared
    @State private var open = LaunchArgs.has("-fpMusic")

    var body: some View {
        let t = box.current ?? MusicBox.forHour(model.hour)
        let hubOn = hub.active && (hub.playing || !box.playing)
        let on = hubOn ? hub.playing : box.playing
        // 6.28 暖色首页：不用彩色和亮银圆，播放键是暖色半透明小圆
        let c = warm ? Warm.ink : (Look.gold ? PS.red : (hubOn ? hx(0xe8434c) : hx(t.color)))
        Button { open = true } label: {
            HStack(spacing: 8) {
                ZStack {
                    if hubOn, let s = hub.current {
                        ArtThumb(url: s.artURL(120), size: 30, radius: 15)
                        if on { Circle().fill(.black.opacity(0.4)).frame(width: 30, height: 30); EQBars(on: true, color: .white, count: 3).scaleEffect(0.8) }
                    } else {
                        Circle().fill(c.opacity(0.22)).frame(width: 30, height: 30)
                        if on { EQBars(on: true, color: c, count: 3) }
                        else { Image(systemName: "music.note").font(.system(size: 13, weight: .bold)).foregroundStyle(c) }
                    }
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(hubOn ? (hub.current?.title ?? "音乐") : (on ? t.name : "音乐")).font(.system(size: 13, weight: .heavy)).foregroundStyle(.white).lineLimit(1).contentTransition(.opacity)
                    Text(box.slowLeft.map { "慢慢吃 \(Self.mmss($0))" } ?? (hubOn ? (hub.current?.artist ?? "") : (on ? t.mood : (warm ? t.name : "Apple Music · 本地 · 小曲"))))
                        .font(.system(size: 10.5, weight: .semibold)).foregroundStyle(PS.ink2).lineLimit(1).contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                Image(systemName: on ? "pause.fill" : "play.fill")
                    .font(.system(size: 12, weight: .heavy)).foregroundStyle(warm ? Warm.ink : (Look.gold ? Color.black : Color.white))
                    .frame(width: 28, height: 28).background(warm ? Color.white.opacity(0.1) : c.opacity(0.85), in: Circle())
                    .contentTransition(.symbolEffect(.replace))
                    .onTapGesture { if hubOn { hub.toggle() } else { box.toggle(hour: model.hour) } }
            }
            .padding(.leading, 6).padding(.trailing, 8).frame(height: 44)
            .cardArt("card_music", r: 22)
            .glassCard(cornerRadius: 22, interactive: true)
        }
        .buttonStyle(.press(0.97))
        .sensoryFeedback(.selection, trigger: on)
        .onChange(of: model.now?.key) { _, _ in box.follow(hour: model.hour) }
        .fullScreenCover(isPresented: $open) { MusicHubView().environment(model) }
    }

    static func mmss(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }
}

struct MusicSheet: View {
    @Environment(AppModel.self) private var model
    @State private var box = MusicBox.shared
    @State private var vol = MusicBox.shared.volume
    @AppStorage("fp.musicAuto") private var auto = true

    var body: some View {
        SheetFrame(title: "饭点音乐") {
            Text("5 首饭票自己做的小曲，和你在听的歌混着放，不会打断。").font(.system(size: 14)).foregroundStyle(PS.ink2)
            // 唱片：放着的时候转
            HStack(spacing: 16) {
                Disc(track: box.current ?? MusicBox.forHour(model.hour), spinning: box.playing)
                    .frame(width: 112, height: 112)
                VStack(alignment: .leading, spacing: 6) {
                    let t = box.current ?? MusicBox.forHour(model.hour)
                    Text(t.name).font(.system(size: 24, weight: .heavy)).foregroundStyle(.white).contentTransition(.opacity)
                    Text(t.mood).font(.system(size: 13, weight: .bold)).foregroundStyle(hx(t.color))
                    EQBars(on: box.playing, color: hx(t.color), count: 8)
                    Button { box.toggle(hour: model.hour) } label: {
                        Label(box.playing ? "暂停" : "播放", systemImage: box.playing ? "pause.fill" : "play.fill")
                            .font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                            .padding(.horizontal, 18).frame(height: 40).background(hx(t.color).opacity(0.9), in: Capsule())
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.press(0.95))
                }
            }
            .padding(16).glassCard(cornerRadius: 24)
            ForEach(MusicBox.tracks) { t in
                let on = box.current?.id == t.id
                Button { box.play(t) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: t.icon).font(.system(size: 16, weight: .bold)).foregroundStyle(hx(t.color))
                            .frame(width: 40, height: 40).background(hx(t.color).opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.name).font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                            Text(t.mood).font(.system(size: 12)).foregroundStyle(PS.ink2)
                        }
                        Spacer(minLength: 0)
                        if on && box.playing { EQBars(on: true, color: hx(t.color)) }
                    }
                    .padding(12).glassCard(cornerRadius: 18, tint: on ? hx(t.color).opacity(0.14) : nil, interactive: true)
                }
                .buttonStyle(.press(0.97))
            }
            Toggle("跟着场景换曲（早中晚自动换）", isOn: $auto)
            HStack {
                Image(systemName: "speaker.fill").foregroundStyle(PS.ink3)
                Slider(value: $vol, in: 0...1) { _ in box.setVolume(vol) }
                    .onChange(of: vol) { _, v in box.setVolume(v) }
                Image(systemName: "speaker.wave.3.fill").foregroundStyle(PS.ink3)
            }
            SlowEat()
        }
    }
}

/// 慢慢吃：圆环倒计时
struct SlowEat: View {
    @Environment(AppModel.self) private var model
    @State private var box = MusicBox.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("慢慢吃").font(.system(size: 17, weight: .heavy)).foregroundStyle(.white)
            Text("吃一顿饭用 15–20 分钟，饱的感觉才来得及到；到点音乐慢慢停。").font(.system(size: 12.5)).foregroundStyle(PS.ink2)
            if let l = box.slowLeft {
                HStack(spacing: 18) {
                    ZStack {
                        Circle().stroke(.white.opacity(0.1), lineWidth: 9)
                        Circle().trim(from: 0, to: CGFloat(l) / CGFloat(max(1, box.slowTotal)))
                            .stroke(AngularGradient(colors: [hx(0xa9d38f), hx(0xffd27a), hx(0xa9d38f)], center: .center), style: StrokeStyle(lineWidth: 9, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 1), value: l)
                        Text(MusicPill.mmss(l)).font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                            .contentTransition(.numericText(countsDown: true)).animation(.default, value: l)
                    }
                    .frame(width: 110, height: 110)
                    Button("吃完了") { box.stopSlow() }
                        .font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 18).frame(height: 40).glassCapsule()
                }
            } else {
                HStack(spacing: 8) {
                    ForEach([10, 15, 20], id: \.self) { m in
                        Button("\(m) 分钟") { box.startSlow(minutes: m, hour: model.hour) }
                            .font(.system(size: 14, weight: .heavy)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 42)
                            .background(m == 15 ? PS.red : Color.white.opacity(0.08), in: Capsule())
                    }
                }
                .buttonStyle(.press(0.95))
            }
        }
        .padding(16).glassCard(cornerRadius: 22)
    }
}

/// 转动的唱片
struct Disc: View {
    let track: MusicTrack
    let spinning: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: !spinning)) { tl in
            face.rotationEffect(.degrees(angle(tl.date)))
        }
        .shadow(color: hx(track.color).opacity(spinning ? 0.5 : 0.1), radius: spinning ? 18 : 6)
    }
    private func angle(_ d: Date) -> Double {
        spinning ? (d.timeIntervalSinceReferenceDate * 40).truncatingRemainder(dividingBy: 360) : 0
    }
    private var face: some View {
        let c = hx(track.color)
        let grooves = ForEach(0..<6, id: \.self) { (i: Int) in
            Circle().stroke(Color.white.opacity(0.05), lineWidth: 1).padding(CGFloat(10 + i * 7))
        }
        let label = Circle().fill(LinearGradient(colors: [c, c.opacity(0.6)], startPoint: .top, endPoint: .bottom))
            .frame(width: 42, height: 42)
            .overlay(Image(systemName: track.icon).font(.system(size: 16, weight: .bold)).foregroundStyle(Color.white))
        let shine = Circle().trim(from: 0.05, to: 0.18).stroke(Color.white.opacity(0.18), lineWidth: 18).padding(18)
        return ZStack {
            Circle().fill(RadialGradient(colors: [hx(0x2a2a2e), hx(0x0c0c0e)], center: .center, startRadius: 4, endRadius: 56))
            grooves
            label
            shine
        }
    }
}
