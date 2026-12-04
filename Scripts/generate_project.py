#!/usr/bin/env python3
"""Generate a self-contained Xcode project; no XcodeGen dependency."""
from pathlib import Path
import hashlib,json,plistlib
ROOT=Path(__file__).resolve().parents[1]
def uid(s):return hashlib.sha1(s.encode()).hexdigest()[:24].upper()
objects={}
def obj(identity,isa,**kw):
 i=uid(identity);objects[i]={'isa':isa,**kw};return i
appfiles=sorted((ROOT/'App').glob('*.swift'));testfiles=sorted((ROOT/'UITests').glob('*.swift'))
def source_group(name,files):
 refs=[];build=[]
 for p in files:
  ref=obj(str(p.relative_to(ROOT)),'PBXFileReference',lastKnownFileType='sourcecode.swift',path=p.name,sourceTree='<group>');refs.append(ref)
  build.append(obj('build:'+str(p.relative_to(ROOT)),'PBXBuildFile',fileRef=ref))
 return refs,build
apprefs,appbuild=source_group('App',appfiles);testrefs,testbuild=source_group('UITests',testfiles)
icon=obj('assets','PBXFileReference',lastKnownFileType='folder.assetcatalog',path='Assets.xcassets',sourceTree='<group>')
plist=obj('plist','PBXFileReference',lastKnownFileType='text.plist.xml',path='Info.plist',sourceTree='<group>')
privacy=obj('privacy','PBXFileReference',lastKnownFileType='text.xml',path='PrivacyInfo.xcprivacy',sourceTree='<group>')
appgroup=obj('appgroup','PBXGroup',children=apprefs+[icon,plist,privacy],path='App',sourceTree='<group>')
testgroup=obj('testgroup','PBXGroup',children=testrefs,path='UITests',sourceTree='<group>')
appProduct=obj('appProduct','PBXFileReference',explicitFileType='wrapper.application',includeInIndex=0,path='Forma.app',sourceTree='BUILT_PRODUCTS_DIR')
testProduct=obj('testProduct','PBXFileReference',explicitFileType='wrapper.cfbundle',includeInIndex=0,path='FormaUITests.xctest',sourceTree='BUILT_PRODUCTS_DIR')
products=obj('products','PBXGroup',children=[appProduct,testProduct],name='Products',sourceTree='<group>')
main=obj('main','PBXGroup',children=[appgroup,testgroup,products],sourceTree='<group>')
local=obj('local','XCLocalSwiftPackageReference',relativePath='.')
core=obj('core','XCSwiftPackageProductDependency',package=local,productName='FormaCore')
coreBuild=obj('coreBuild','PBXBuildFile',productRef=core)
appSources=obj('appSources','PBXSourcesBuildPhase',buildActionMask=2147483647,files=appbuild,runOnlyForDeploymentPostprocessing=0)
resources=obj('resources','PBXResourcesBuildPhase',buildActionMask=2147483647,files=[obj('iconBuild','PBXBuildFile',fileRef=icon),obj('privacyBuild','PBXBuildFile',fileRef=privacy)],runOnlyForDeploymentPostprocessing=0)
frameworks=obj('frameworks','PBXFrameworksBuildPhase',buildActionMask=2147483647,files=[coreBuild],runOnlyForDeploymentPostprocessing=0)
testSources=obj('testSources','PBXSourcesBuildPhase',buildActionMask=2147483647,files=testbuild,runOnlyForDeploymentPostprocessing=0)
testFrameworks=obj('testFrameworks','PBXFrameworksBuildPhase',buildActionMask=2147483647,files=[],runOnlyForDeploymentPostprocessing=0)
def configs(prefix,base):
 refs=[]
 for mode in ['Debug','Release']:
  settings=base.copy();settings['SWIFT_OPTIMIZATION_LEVEL']='-Onone' if mode=='Debug' else '-O'
  settings['DEBUG_INFORMATION_FORMAT']='dwarf' if mode=='Debug' else 'dwarf-with-dsym'
  if mode=='Debug':settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS']='DEBUG';settings['ENABLE_TESTABILITY']='YES'
  refs.append(obj(prefix+mode,'XCBuildConfiguration',buildSettings=settings,name=mode))
 return obj(prefix+'List','XCConfigurationList',buildConfigurations=refs,defaultConfigurationIsVisible=0,defaultConfigurationName='Release')
projectConfigs=configs('project',{'CLANG_ENABLE_MODULES':'YES','CLANG_ENABLE_OBJC_ARC':'YES','IPHONEOS_DEPLOYMENT_TARGET':'18.0','SDKROOT':'iphoneos','SWIFT_VERSION':'5.0','SWIFT_STRICT_CONCURRENCY':'targeted','GCC_C_LANGUAGE_STANDARD':'gnu17','ENABLE_USER_SCRIPT_SANDBOXING':'YES'})
appConfigs=configs('app',{'PRODUCT_BUNDLE_IDENTIFIER':'it.giacomo.Forma','PRODUCT_NAME':'$(TARGET_NAME)','INFOPLIST_FILE':'App/Info.plist','GENERATE_INFOPLIST_FILE':'NO','TARGETED_DEVICE_FAMILY':'1,2','CODE_SIGN_STYLE':'Automatic','MARKETING_VERSION':'0.1.0','CURRENT_PROJECT_VERSION':'1','ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon','ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME':'AccentColor','SUPPORTED_PLATFORMS':'iphoneos iphonesimulator','SUPPORTS_MACCATALYST':'NO','LD_RUNPATH_SEARCH_PATHS':['$(inherited)','@executable_path/Frameworks']})
testConfigs=configs('test',{'PRODUCT_BUNDLE_IDENTIFIER':'it.giacomo.FormaUITests','PRODUCT_NAME':'$(TARGET_NAME)','GENERATE_INFOPLIST_FILE':'YES','TARGETED_DEVICE_FAMILY':'1,2','CODE_SIGN_STYLE':'Automatic','TEST_TARGET_NAME':'Forma','LD_RUNPATH_SEARCH_PATHS':['$(inherited)','@executable_path/Frameworks','@loader_path/Frameworks']})
app=obj('app','PBXNativeTarget',buildConfigurationList=appConfigs,buildPhases=[appSources,frameworks,resources],buildRules=[],dependencies=[],name='Forma',packageProductDependencies=[core],productName='Forma',productReference=appProduct,productType='com.apple.product-type.application')
proxy=obj('proxy','PBXContainerItemProxy',containerPortal=uid('project'),proxyType=1,remoteGlobalIDString=app,remoteInfo='Forma')
dependency=obj('dependency','PBXTargetDependency',target=app,targetProxy=proxy)
test=obj('test','PBXNativeTarget',buildConfigurationList=testConfigs,buildPhases=[testSources,testFrameworks],buildRules=[],dependencies=[dependency],name='FormaUITests',productName='FormaUITests',productReference=testProduct,productType='com.apple.product-type.bundle.ui-testing')
project=obj('project','PBXProject',attributes={'BuildIndependentTargetsInParallel':'YES','LastUpgradeCheck':'1600','TargetAttributes':{app:{'CreatedOnToolsVersion':'16.0'},test:{'CreatedOnToolsVersion':'16.0','TestTargetID':app}}},buildConfigurationList=projectConfigs,compatibilityVersion='Xcode 14.0',developmentRegion='it',hasScannedForEncodings=0,knownRegions=['it','en','Base'],mainGroup=main,productRefGroup=products,projectDirPath='',projectRoot='',packageReferences=[local],targets=[app,test])
def dump(x,level=0):
 if isinstance(x,dict):return '{\n'+''.join('\t'*(level+1)+json.dumps(k)+' = '+dump(v,level+1)+';\n' for k,v in x.items())+'\t'*level+'}'
 if isinstance(x,list):return '('+', '.join(dump(v,level+1) for v in x)+')'
 return str(x) if isinstance(x,int) else json.dumps(x,ensure_ascii=False)
proj=ROOT/'Forma.xcodeproj';proj.mkdir(exist_ok=True)
(proj/'project.pbxproj').write_text('// !$*UTF8*$!\n'+dump({'archiveVersion':1,'classes':{},'objectVersion':56,'objects':objects,'rootObject':project})+'\n')
(proj/'project.xcworkspace').mkdir(exist_ok=True)
(proj/'project.xcworkspace/contents.xcworkspacedata').write_text('<?xml version="1.0" encoding="UTF-8"?><Workspace version="1.0"><FileRef location="self:"></FileRef></Workspace>')
schemes=proj/'xcshareddata/xcschemes';schemes.mkdir(parents=True,exist_ok=True)
def ref(target,name,build):return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target}" BuildableName="{build}" BlueprintName="{name}" ReferencedContainer="container:Forma.xcodeproj"/>'
a=ref(app,'Forma','Forma.app');t=ref(test,'FormaUITests','FormaUITests.xctest')
(schemes/'Forma.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.3"><BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{a}</BuildActionEntry><BuildActionEntry buildForTesting="YES" buildForRunning="NO" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="NO">{t}</BuildActionEntry></BuildActionEntries></BuildAction><TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables><TestableReference skipped="NO">{t}</TestableReference></Testables></TestAction><LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{a}</BuildableProductRunnable></LaunchAction><ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{a}</BuildableProductRunnable></ProfileAction><AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/></Scheme>''')
print('Generated',proj)
