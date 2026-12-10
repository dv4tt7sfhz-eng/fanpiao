import SwiftUI
import FamilyControls

struct ModeDetailView: View {
    let kind: ModeKind
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var selection = FamilyActivitySelection()
    @State private var showPicker = false
    @State private var confirmStop = false
    @State private var confirmClear = false
    @State private var loaded = false

    private var c: ModeConfig { model.config(kind) }
    private var effect: Bool { c.inEffect(model.now) }
    private var canEdit: Bool { !(effect && c.strict.noEdit) }
    private var isActiveNow: Bool {
        if case .active = c.status(model.now) { return true }
        return false
    }

    private func bind<T>(_ kp: WritableKeyPath<ModeConfig, T>) -> Binding<T> {
        Binding(get: { model.config(kind)[keyPath: kp] },
                set: { v in
                    var n = model.config(kind)
                    n[keyPath: kp] = v
                    model.edit(n)
                })
    }

    private func timeBinding(_ h: WritableKeyPath<ModeConfig, Int>, _ m: WritableKeyPath<ModeConfig, Int>) -> Binding<Date> {
        Binding(get: {
            let cfg = model.config(kind)
            return Calendar.current.date(bySettingHour: cfg[keyPath: h], minute: cfg[keyPath: m], second: 0, of: Date()) ?? Date()
        }, set: { d in
            var n = model.config(kind)
            n[keyPath: h] = Calendar.current.component(.hour, from: d)
            n[keyPath: m] = Calendar.current.component(.minute, from: d)
            model.edit(n)
        })
    }

    var body: some View {
        NavigationStack {
            Form {
                // 顶部状态
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: kind.symbol)
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(kind.textColor)
                            .frame(width: 60, height: 60)
                            .background(kind.gradient, in: RoundedRectangle(cornerRadius: 16))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(kind.subtitle).font(.subheadline)
                            Text(c.status(model.now).text).font(.headline)
                                .foregroundStyle(c.enabled ? kind.colors[1] : .secondary)
                        }
                    }
                }

                // 应用
                if kind.needsApps {
                    Section {
                        if c.appCount == 0 {
                            Text(kind.isAllowList ? "还没选。不选的话，除了电话等系统应用，全部会被屏蔽。" : "还没选择应用")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else {
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                                ForEach(Array(selection.applicationTokens), id: \.self) { t in
                                    Label(t).labelStyle(.iconOnly).font(.largeTitle)
                                }
                                ForEach(Array(selection.categoryTokens), id: \.self) { t in
                                    Label(t).labelStyle(.iconOnly).font(.largeTitle)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        Button(c.appCount == 0 ? "选择应用" : "编辑（已选 \(c.appCount) 个）") { showPicker = true }
                            .disabled(!canEdit)
                    } header: {
                        Text(kind.appSectionTitle)
                    } footer: {
                        if kind.isAllowList { Text("这是白名单：只有选中的应用能用，其他全部屏蔽。") }
                        if kind == .privacy { Text("选中的应用会从桌面消失，也打不开。") }
                    }
                }

                // 日程
                if kind.usesSchedule {
                    Section("日程") {
                        DatePicker("开始", selection: timeBinding(\.startHour, \.startMinute), displayedComponents: .hourAndMinute)
                        DatePicker("结束", selection: timeBinding(\.endHour, \.endMinute), displayedComponents: .hourAndMinute)
                        Text(c.scheduleText).font(.footnote).foregroundStyle(.secondary)
                    }
                    .disabled(!canEdit)
                }

                // 自控规则
                if kind == .selfControl {
                    Section {
                        Stepper("每使用 \(c.useMinutes) 分钟", value: bind(\.useMinutes), in: 1...180)
                        Stepper("就限制 \(c.restMinutes) 分钟", value: bind(\.restMinutes), in: 15...180, step: 5)
                    } header: {
                        Text("规则")
                    } footer: {
                        Text("苹果系统规定，每次限制最少 15 分钟。")
                    }
                    .disabled(!canEdit)
                }

                // 严格模式
                Section {
                    if kind.usesSchedule { Toggle("禁止休息", isOn: bind(\.strict.noPause)) }
                    Toggle("禁止编辑", isOn: bind(\.strict.noEdit))
                    Toggle("禁止终止日程", isOn: bind(\.strict.noStop))
                    Toggle("禁止清除", isOn: bind(\.strict.noClear))
                } header: {
                    Text("严格模式")
                } footer: {
                    Text(effect ? "模式生效中，严格模式不能改。" : "这些开关在模式生效期间才起作用。")
                }
                .disabled(effect)

                Section("防作弊（生效期间）") {
                    Toggle("禁止下载应用", isOn: bind(\.strict.denyInstall))
                    Toggle("禁止删除应用", isOn: bind(\.strict.denyRemove))
                    Toggle("禁止修改系统时间", isOn: bind(\.strict.lockTime))
                    Toggle("禁止修改账户信息", isOn: bind(\.strict.lockAccounts))
                }
                .disabled(effect)

                // 操作按钮
                Section {
                    if !c.enabled {
                        Button {
                            model.start(kind)
                        } label: {
                            Label("开启", systemImage: "play.fill").frame(maxWidth: .infinity)
                        }
                    } else {
                        if kind.usesSchedule && isActiveNow {
                            Button {
                                model.pause(kind)
                            } label: {
                                Label("休息 15 分钟", systemImage: "cup.and.saucer.fill").frame(maxWidth: .infinity)
                            }
                            .disabled(c.strict.noPause)
                        }
                        Button {
                            confirmStop = true
                        } label: {
                            Label("终止日程", systemImage: "stop.fill").frame(maxWidth: .infinity)
                        }
                        .disabled(effect && c.strict.noStop)
                    }
                    Button(role: .destructive) {
                        confirmClear = true
                    } label: {
                        Label("清除", systemImage: "trash").frame(maxWidth: .infinity)
                    }
                    .disabled(effect && c.strict.noClear)
                } footer: {
                    if effect && (c.strict.noStop || c.strict.noClear || c.strict.noPause) {
                        Text("严格模式中：生效期间部分按钮不能用，等日程结束就恢复。")
                    }
                }
            }
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .familyActivityPicker(isPresented: $showPicker, selection: $selection)
            .onChange(of: selection) { _, newValue in
                if loaded { model.saveSelection(newValue, for: kind) }
            }
            .onAppear {
                selection = Enforcer.selection(c)
                DispatchQueue.main.async { loaded = true }
            }
            .confirmationDialog("确定终止\(kind.title)？", isPresented: $confirmStop, titleVisibility: .visible) {
                Button("终止", role: .destructive) { model.stop(kind) }
            }
            .confirmationDialog("清除后设置全部恢复默认", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("清除", role: .destructive) {
                    model.clearMode(kind)
                    selection = FamilyActivitySelection()
                }
            }
        }
    }
}
