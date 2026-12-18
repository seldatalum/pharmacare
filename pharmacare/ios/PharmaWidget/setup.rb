require 'xcodeproj'
require 'fileutils'
require 'tmpdir'
Dir.chdir(File.expand_path('..', __dir__))
project = Xcodeproj::Project.open('Runner.xcodeproj')
app = project.targets.find { |t| t.name == 'Runner' }
abort 'Runner bulunamadı' unless app
if project.targets.any? { |t| t.name == 'PharmaWidget' }
  puts 'PharmaWidget zaten var. İkinci hedef eklenmedi.'
  exit 0
end
abort 'Mevcut yetkileri korumak için elle App Groups ekleyin.' if app.build_configurations.any? { |c| c.build_settings['CODE_SIGN_ENTITLEMENTS'] }
file = 'Runner.xcodeproj/project.pbxproj'
backup = Dir.mktmpdir('PharmaWidget-', Dir.home)
FileUtils.cp(file, File.join(backup, 'project.pbxproj'))
puts "Özel proje yedeği #{backup}"
widget = project.new_target(:app_extension, 'PharmaWidget', :ios, '15.5')
widget.frameworks_build_phase.files_references.each do |ref|
  next unless ref.path.end_with?('/Foundation.framework')
  ref.source_tree = 'SDKROOT'
  ref.path = 'System/Library/Frameworks/Foundation.framework'
end
group = project.main_group.new_group('PharmaWidget','PharmaWidget')
widget.add_file_references([group.new_file('PharmaWidget.swift')])
group.new_file('Group.entitlements')
group.new_file('Info.plist')
config = group.new_file('Widget.xcconfig')
widget.build_configurations.each do |c|
 c.base_configuration_reference = config
 c.build_settings['PRODUCT_NAME']='$(TARGET_NAME)'
 c.build_settings['CURRENT_PROJECT_VERSION']='$(FLUTTER_BUILD_NUMBER)'
 c.build_settings['MARKETING_VERSION']='$(FLUTTER_BUILD_NAME)'
 c.build_settings.merge!({'PRODUCT_BUNDLE_IDENTIFIER'=>'$(PHARMACARE_BUNDLE_ID).PharmaWidget','SWIFT_VERSION'=>'5.0','CODE_SIGN_STYLE'=>'Automatic','CODE_SIGN_ENTITLEMENTS'=>'PharmaWidget/Group.entitlements','INFOPLIST_FILE'=>'PharmaWidget/Info.plist','APPLICATION_EXTENSION_API_ONLY'=>'YES','SKIP_INSTALL'=>'YES','TARGETED_DEVICE_FAMILY'=>'1,2','LD_RUNPATH_SEARCH_PATHS'=>'$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks'})
end
app.build_configurations.each { |c| c.build_settings['CODE_SIGN_ENTITLEMENTS']='PharmaWidget/Group.entitlements' }
app.add_dependency(widget)
phase = app.new_copy_files_build_phase('Embed PharmaWidget')
phase.symbol_dst_subfolder_spec = :plug_ins
phase.add_file_reference(widget.product_reference).settings = {'ATTRIBUTES'=>['RemoveHeadersOnCopy']}
app.build_phases.delete(phase)
app.build_phases.insert(app.build_phases.index{|x| x.display_name=='Thin Binary'} || app.build_phases.length,phase)
project.save
