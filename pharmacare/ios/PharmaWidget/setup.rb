require 'xcodeproj'
require 'fileutils'
Dir.chdir(File.expand_path('..', __dir__))
project = Xcodeproj::Project.open('Runner.xcodeproj')
app = project.targets.find { |t| t.name == 'Runner' }
abort 'Runner bulunamadı' unless app
abort 'Widget zaten eklenmiş.' if project.targets.any? { |t| t.name == 'PharmaWidget' }
abort 'Mevcut yetkileri korumak için elle App Groups ekleyin.' if app.build_configurations.any? { |c| c.build_settings['CODE_SIGN_ENTITLEMENTS'] }
file = 'Runner.xcodeproj/project.pbxproj'
FileUtils.cp(file, File.join(Dir.home, "PharmaWidget-#{Time.now.to_i}.pbxproj"))
widget = project.new_target(:app_extension, 'PharmaWidget', :ios, '15.5')
group = project.main_group.new_group('PharmaWidget','PharmaWidget')
widget.add_file_references([group.new_file('PharmaWidget.swift')])
config = group.new_file('Widget.xcconfig')
widget.build_configurations.each do |c|
 c.base_configuration_reference = config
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
