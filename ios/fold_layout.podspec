Pod::Spec.new do |s|
  s.name = 'fold_layout'
  s.version = '0.1.0'
  s.summary = 'Fold and camera layout for Flutter.'
  s.homepage = 'https://github.com/b0rglet/fold_layout'
  s.license = { :type => 'MIT', :file => '../LICENSE' }
  s.author = 'borglet / slopbot'
  s.source = { :path => '.' }
  s.source_files = 'fold_layout/Sources/fold_layout/**/*.{h,m}'
  s.public_header_files = 'fold_layout/Sources/fold_layout/include/**/*.h'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
