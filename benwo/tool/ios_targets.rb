# 往 Runner.xcodeproj 里加原生文件和扩展（共享屏幕、锁定页、到点锁回）。改了文件清单以后重新跑一次：
#   gem install xcodeproj && ruby benwo/tool/ios_targets.rb
require 'xcodeproj'
Dir.chdir(File.expand_path('../ios', __dir__))
pr = Xcodeproj::Project.open('Runner.xcodeproj')
run = pr.targets.find { |t| t.name == 'Runner' }
abort '已经加过了，先用 git 还原 project.pbxproj' if pr.targets.any? { |t| t.name == 'ScreenShare' }
rg = pr.main_group['Runner']
Dir['Runner/*.swift'].sort.each { |f| n = File.basename(f); next if rg.files.any? { |x| x.path == n }; run.add_file_references([rg.new_reference(n)]) }
sg = pr.main_group.new_group('Shared', 'Shared')
shared = Dir['Shared/*.swift'].sort.to_h { |f| [File.basename(f, '.swift'), sg.new_reference(File.basename(f))] }
run.add_file_references(shared.values)
emb = run.new_copy_files_build_phase('Embed Foundation Extensions')
emb.symbol_dst_subfolder_spec = :plug_ins
{ 'ScreenShare' => ['screen', shared.keys - %w[Locker]], 'ShieldUI' => ['shield', %w[Roads Watcher ScreenSense Bridge BuildKey]],
  'RoadWidget' => ['widget', %w[Roads Watcher ScreenSense Bridge BuildKey]],
  'ShieldTap' => ['shieldtap', %w[Roads Watcher ScreenSense Bridge BuildKey Locker]], 'Relock' => ['relock', %w[Roads Watcher ScreenSense Bridge BuildKey Locker]] }.each do |n, (id, files)|
  t = pr.new_target(:app_extension, n, :ios, '16.0')
  g = pr.main_group.new_group(n, n)
  t.add_file_references([g.new_reference("#{n}.swift").tap { |r| r.path = 'SampleHandler.swift' if n == 'ScreenShare' }] + files.map { |k| shared.fetch(k) })
  g.new_reference('Info.plist'); g.new_reference("#{n}.entitlements")
  # Flutter 有 Debug / Release / Profile 三种配置
  pr.build_configurations.each { |c| t.add_build_configuration(c.name, c.type) unless t.build_configurations.any? { |x| x.name == c.name } }
  t.build_configurations.each do |c|
    s = c.build_settings
    s.merge!('PRODUCT_BUNDLE_IDENTIFIER' => "com.benwo.benwo.#{id}", 'PRODUCT_NAME' => '$(TARGET_NAME)', 'INFOPLIST_FILE' => "#{n}/Info.plist",
             'CODE_SIGN_ENTITLEMENTS' => "#{n}/#{n}.entitlements", 'CODE_SIGN_STYLE' => 'Automatic', 'SWIFT_VERSION' => '5.0', 'IPHONEOS_DEPLOYMENT_TARGET' => '16.0',
             'TARGETED_DEVICE_FAMILY' => '1,2', 'SKIP_INSTALL' => 'YES', 'APPLICATION_EXTENSION_API_ONLY' => 'YES', 'GENERATE_INFOPLIST_FILE' => 'NO',
             'MARKETING_VERSION' => '$(FLUTTER_BUILD_NAME)', 'CURRENT_PROJECT_VERSION' => '$(FLUTTER_BUILD_NUMBER)', 'ENABLE_USER_SCRIPT_SANDBOXING' => 'NO',
             'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks'])
    s['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] = 'DEBUG' if c.name == 'Debug'
    # 版本号跟着 Flutter 走
    c.base_configuration_reference = run.build_configurations.find { |x| x.name == c.name }.base_configuration_reference
  end
  run.add_dependency(t)
  emb.add_file_reference(t.product_reference, true)
end
run.build_configurations.each do |c|
  c.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'Runner/Runner.entitlements'
  # 主程序的调试版原来没有这一项，截图用的 #if DEBUG 会整段失效
  c.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] = '$(inherited) DEBUG' if c.name == 'Debug'
end
# 放在 Flutter 的「Thin Binary」前面，不然会报循环依赖
ph = run.build_phases
thin = ph.index { |x| x.display_name == 'Thin Binary' }
ph.delete(emb); ph.insert(thin, emb)
# 测试
rt = pr.targets.find { |t| t.name == 'RunnerTests' }
if rt
  tg = pr.main_group['RunnerTests']
  Dir['RunnerTests/*.swift'].each { |f| n = File.basename(f); next if tg.files.any? { |x| x.path == n }; rt.add_file_references([tg.new_reference(n)]) }
end
pr.save
puts pr.targets.map(&:name).join(', ')
