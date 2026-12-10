# Añade el target del widget (StoreDeskWidget) a un proyecto de Xcode de
# Flutter. Se usó una vez para macos/ e ios/; se deja por si hay que
# rehacerlo. Uso: ruby widgets/tool/add_widget_target.rb macos|ios
require 'xcodeproj'

platform = ARGV.fetch(0)
mac = platform == 'macos'
root = File.expand_path('../..', __dir__)
project = Xcodeproj::Project.open(File.join(root, platform, 'Runner.xcodeproj'))
abort 'ya existe' if project.targets.any? { |t| t.name == 'StoreDeskWidget' }
runner = project.targets.find { |t| t.name == 'Runner' }

target = project.new_target(:app_extension, 'StoreDeskWidget',
                            mac ? :osx : :ios, mac ? '14.0' : '17.0',
                            nil, :swift)
group = project.main_group.new_group('StoreDeskWidget', '../widgets/StoreDeskWidget')
%w[WidgetSnapshot.swift StoreDeskWidget.swift].each do |f|
  target.source_build_phase.add_file_reference(group.new_reference(f))
end
target.resources_build_phase.add_file_reference(group.new_reference('Localizable.xcstrings'))
group.new_reference('Info.plist')
ent = "StoreDeskWidget-#{mac ? 'macOS' : 'iOS'}.entitlements"
group.new_reference(ent)
%w[WidgetKit SwiftUI].each do |fw|
  target.add_system_framework(fw)
end

target.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.mainelstudio.store-desk.widget'
  s['INFOPLIST_FILE'] = '../widgets/StoreDeskWidget/Info.plist'
  s['GENERATE_INFOPLIST_FILE'] = 'YES'
  s['INFOPLIST_KEY_CFBundleDisplayName'] = 'Store Desk'
  s['CODE_SIGN_ENTITLEMENTS'] = "../widgets/StoreDeskWidget/#{ent}"
  s['CODE_SIGN_STYLE'] = 'Automatic'
  s['DEVELOPMENT_TEAM'] = 'MJ9P3QK34V'
  # Igual que Runner: el proyecto firma ad hoc por defecto y una extensión
  # con otra firma que la app no se puede embeber.
  s['CODE_SIGN_IDENTITY[sdk=macosx*]'] = 'Apple Development' if mac
  s['SWIFT_VERSION'] = '5.0'
  s['SKIP_INSTALL'] = 'YES'
  # La misma versión que la app: App Store rechaza una extensión con otra.
  # En macOS salen de la configuración base del proyecto; en iOS, de la del
  # target Runner (abajo).
  s['MARKETING_VERSION'] = '$(FLUTTER_BUILD_NAME)'
  s['CURRENT_PROJECT_VERSION'] = '$(FLUTTER_BUILD_NUMBER)'
  s['SWIFT_EMIT_LOC_STRINGS'] = 'YES'
  s['LOCALIZATION_PREFERS_STRING_CATALOGS'] = 'YES'
  if mac
    s['ENABLE_HARDENED_RUNTIME'] = 'YES'
    s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/../Frameworks',
                                    '@executable_path/../../../../Frameworks']
  else
    s['TARGETED_DEVICE_FAMILY'] = '1,2'
    s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks',
                                    '@executable_path/../../Frameworks']
  end
end
# Flutter usa la configuración Profile además de Debug y Release.
unless target.build_configurations.any? { |c| c.name == 'Profile' }
  release = target.build_configurations.find { |c| c.name == 'Release' }
  profile = project.new(Xcodeproj::Project::Object::XCBuildConfiguration)
  profile.name = 'Profile'
  profile.build_settings = release.build_settings.dup
  target.build_configuration_list.build_configurations << profile
end

unless mac
  target.build_configurations.each do |c|
    c.base_configuration_reference = runner.build_configurations
                                           .find { |r| r.name == c.name }
                                           .base_configuration_reference
  end
end

runner.add_dependency(target)
embed = project.new(Xcodeproj::Project::Object::PBXCopyFilesBuildPhase)
embed.name = 'Embed Foundation Extensions'
embed.symbol_dst_subfolder_spec = :plug_ins
embed.add_file_reference(target.product_reference).settings =
  { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
# Justo detrás de los recursos y antes de los scripts de Flutter (Thin
# Binary): si va detrás de ellos, Xcode ve un ciclo de dependencias.
resources = runner.build_phases.index(runner.resources_build_phase)
runner.build_phases.insert(resources + 1, embed)

project.save
puts "#{platform}: StoreDeskWidget añadido"
