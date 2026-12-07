#!/usr/bin/env python3
"""Regenerate the personal and full Xcode projects using only the standard library."""
import hashlib
import json
import os
from pathlib import Path
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
FULL_APP_SOURCES = {"CloudSync.swift", "Health.swift", "WidgetSnapshotPublisher.swift"}
GROUP = "<group>"
objects = {}


def uid(key):
    return hashlib.sha1(key.encode()).hexdigest()[:24].upper()


def obj(key, isa, **fields):
    identifier = uid(key)
    objects[identifier] = {"isa": isa, **fields}
    return identifier


def file_ref(path, file_type, *, source_tree=GROUP):
    return obj(path, "PBXFileReference", path=Path(path).name, sourceTree=source_tree,
               lastKnownFileType=file_type)


def build_file(key, ref):
    return obj(key, "PBXBuildFile", fileRef=ref)


def sources(folder, excluded=()):
    paths = sorted(path for path in (ROOT / folder).glob("*.swift") if path.name not in excluded)
    refs = [file_ref(str(p.relative_to(ROOT)), "sourcecode.swift") for p in paths]
    build = [build_file(f"build:{p.relative_to(ROOT)}", ref) for p, ref in zip(paths, refs)]
    return refs, build


def group(name, children, *, path=None):
    fields = {"path": path} if path else {"name": name}
    return obj(name, "PBXGroup", children=children, sourceTree=GROUP, **fields)


def product(key, name, file_type):
    return obj(key, "PBXFileReference", explicitFileType=file_type, includeInIndex=0, path=name,
               sourceTree="BUILT_PRODUCTS_DIR")


def phase(key, kind, files, **extra):
    return obj(key, kind, buildActionMask=2147483647, files=files,
               runOnlyForDeploymentPostprocessing=0, **extra)


def configs(prefix, base):
    refs = []
    for mode in ("Debug", "Release"):
        settings = base.copy()
        debug = mode == "Debug"
        settings["SWIFT_OPTIMIZATION_LEVEL"] = "-Onone" if debug else "-O"
        settings["DEBUG_INFORMATION_FORMAT"] = "dwarf" if debug else "dwarf-with-dsym"
        if debug:
            settings.update(SWIFT_ACTIVE_COMPILATION_CONDITIONS=(settings.get("SWIFT_ACTIVE_COMPILATION_CONDITIONS", "") + " DEBUG").strip(), ENABLE_TESTABILITY="YES",
                            ONLY_ACTIVE_ARCH="YES")
        refs.append(obj(prefix + mode, "XCBuildConfiguration", buildSettings=settings, name=mode))
    return obj(prefix + "List", "XCConfigurationList", buildConfigurations=refs,
               defaultConfigurationIsVisible=0, defaultConfigurationName="Release")


def dependency(key, target, name):
    proxy = obj(key + "Proxy", "PBXContainerItemProxy", containerPortal=uid("project"),
                proxyType=1, remoteGlobalIDString=target, remoteInfo=name)
    return obj(key, "PBXTargetDependency", target=target, targetProxy=proxy)


def target(key, name, product_ref, kind, settings, phases, dependencies=(), packages=()):
    return obj(key, "PBXNativeTarget", buildConfigurationList=configs(key, settings),
               buildPhases=phases, buildRules=[], dependencies=list(dependencies), name=name,
               packageProductDependencies=list(packages), productName=name,
               productReference=product_ref, productType="com.apple.product-type." + kind)


COMMON = {
    "PRODUCT_NAME": "$(TARGET_NAME)", "TARGETED_DEVICE_FAMILY": "1,2",
    "CODE_SIGN_STYLE": "Automatic", "MARKETING_VERSION": "0.1.0", "CURRENT_PROJECT_VERSION": "1",
    "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator", "SUPPORTS_MACCATALYST": "NO",
}
RUNPATHS = ["$(inherited)", "@executable_path/Frameworks"]


def widget_extension(repo):
    widget_refs, widget_sources = sources("Widget")
    widget_group = group("widgetgroup", [
        *widget_refs, file_ref("Widget/Info.plist", "text.plist.xml"),
        file_ref("Widget/FormaWidget.entitlements", "text.plist.entitlements"),
    ], path=str(repo / "Widget"))
    # Compile only the aggregate contract into the extension. The catalog belongs to the app.
    snapshot_ref = file_ref("Sources/FormaCore/WidgetSnapshot.swift", "sourcecode.swift")
    shared_group = group("Widget model", [snapshot_ref], path=str(repo / "Sources/FormaCore"))
    widget_sources.append(build_file("widgetSharedModel", snapshot_ref))
    widget_product = product("widgetProduct", "FormaWidget.appex", "wrapper.app-extension")
    widget = target("widget", "FormaWidget", widget_product, "app-extension", {
        **COMMON, "PRODUCT_BUNDLE_IDENTIFIER": "it.giacomo.Forma.Widget",
        "INFOPLIST_FILE": str(repo / "Widget/Info.plist"), "GENERATE_INFOPLIST_FILE": "NO",
        "CODE_SIGN_ENTITLEMENTS": str(repo / "Widget/FormaWidget.entitlements"),
        "APPLICATION_EXTENSION_API_ONLY": "YES", "SKIP_INSTALL": "YES",
        "LD_RUNPATH_SEARCH_PATHS": [*RUNPATHS, "@executable_path/../../Frameworks"],
    }, [
        phase("widgetSources", "PBXSourcesBuildPhase", widget_sources),
        phase("widgetFrameworks", "PBXFrameworksBuildPhase", []),
    ])

    return widget, widget_product, [widget_group, shared_group]


def ui_tests(app, repo):
    test_refs, test_sources = sources("UITests")
    test_group = group("testgroup", test_refs, path=str(repo / "UITests"))
    test_product = product("testProduct", "FormaUITests.xctest", "wrapper.cfbundle")
    tests = target("test", "FormaUITests", test_product, "bundle.ui-testing", {
        **COMMON, "PRODUCT_BUNDLE_IDENTIFIER": "it.giacomo.FormaUITests",
        "GENERATE_INFOPLIST_FILE": "YES", "TEST_TARGET_NAME": "Forma",
        "LD_RUNPATH_SEARCH_PATHS": [*RUNPATHS, "@loader_path/Frameworks"],
    }, [phase("testSources", "PBXSourcesBuildPhase", test_sources),
        phase("testFrameworks", "PBXFrameworksBuildPhase", [])],
        dependencies=[dependency("dependency", app, "Forma")])

    return tests, test_product, test_group


def build_project(repo, *, personal):
    objects.clear()
    app_refs, app_sources = sources("App", FULL_APP_SOURCES if personal else ())
    assets = file_ref("App/Assets.xcassets", "folder.assetcatalog")
    privacy = file_ref("App/PrivacyInfo.xcprivacy", "text.xml")
    app_refs.extend([assets, privacy, file_ref("App/Info.plist", "text.plist.xml")])
    package = obj("local", "XCLocalSwiftPackageReference", relativePath=str(repo))
    core = obj("core", "XCSwiftPackageProductDependency", package=package, productName="FormaCore")
    core_build = obj("coreBuild", "PBXBuildFile", productRef=core)
    app_settings = {
        **COMMON, "PRODUCT_BUNDLE_IDENTIFIER": "it.giacomo.Forma", "PRODUCT_MODULE_NAME": "Forma",
        "INFOPLIST_FILE": str(repo / "App/Info.plist"), "GENERATE_INFOPLIST_FILE": "NO",
        "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
        "LD_RUNPATH_SEARCH_PATHS": RUNPATHS,
    }
    phases = [
        phase("appSources", "PBXSourcesBuildPhase", app_sources),
        phase("frameworks", "PBXFrameworksBuildPhase", [core_build]),
        phase("resources", "PBXResourcesBuildPhase", [
            build_file("iconBuild", assets), build_file("privacyBuild", privacy)]),
    ]
    app_dependencies = []
    app_product = product("appProduct", "Forma.app", "wrapper.application")
    product_refs = [app_product]
    groups = []
    targets = []
    if personal:
        app_settings["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = "FORMA_PERSONALE"
    else:
        app_settings["CODE_SIGN_ENTITLEMENTS"] = str(repo / "App/Forma.entitlements")
        app_refs.append(file_ref("App/Forma.entitlements", "text.plist.entitlements"))
        widget, widget_product, widget_groups = widget_extension(repo)
        groups.extend(widget_groups)
        targets.append(widget)
        product_refs.append(widget_product)
        embed = obj("embedWidgetFile", "PBXBuildFile", fileRef=widget_product,
                    settings={"ATTRIBUTES": ["RemoveHeadersOnCopy"]})
        phases.append(phase("embedWidget", "PBXCopyFilesBuildPhase", [embed], dstPath="",
                            dstSubfolderSpec=13, name="Embed App Extensions"))
        app_dependencies.append(dependency("widgetDependency", widget, "FormaWidget"))

    app = target("app", "Forma", app_product, "application", app_settings, phases,
                 dependencies=app_dependencies, packages=[core])
    targets.insert(0, app)
    if not personal:
        tests, test_product, test_group = ui_tests(app, repo)
        targets.append(tests)
        product_refs.append(test_product)
        groups.append(test_group)

    products = group("Products", product_refs)
    app_group = group("appgroup", app_refs, path=str(repo / "App"))
    main = obj("main", "PBXGroup", children=[app_group, *groups, products], sourceTree=GROUP)
    project_settings = configs("project", {
        "CLANG_ENABLE_MODULES": "YES", "CLANG_ENABLE_OBJC_ARC": "YES",
        "IPHONEOS_DEPLOYMENT_TARGET": "18.0", "SDKROOT": "iphoneos",
        "SWIFT_VERSION": "5.0", "SWIFT_STRICT_CONCURRENCY": "targeted",
        "GCC_C_LANGUAGE_STANDARD": "gnu17", "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    })
    attributes = {key: {"CreatedOnToolsVersion": "16.0"} for key in targets}
    if not personal:
        attributes[tests]["TestTargetID"] = app
    project = obj("project", "PBXProject", attributes={
        "BuildIndependentTargetsInParallel": "YES", "LastUpgradeCheck": "1600",
        "TargetAttributes": attributes,
    }, buildConfigurationList=project_settings, compatibilityVersion="Xcode 14.0",
                  developmentRegion="it", hasScannedForEncodings=0, knownRegions=["it", "en", "Base"],
                  mainGroup=main, productRefGroup=products, projectDirPath="", projectRoot="",
                  packageReferences=[package], targets=targets)
    return {"archiveVersion": 1, "classes": {}, "objectVersion": 56, "objects": objects,
            "rootObject": project}


def serialize(value, level=0):
    """Emit the OpenStep property-list format used by Xcode."""
    if isinstance(value, dict):
        indent = "\t" * (level + 1)
        fields = "".join(f"{indent}{json.dumps(k)} = {serialize(v, level + 1)};\n"
                         for k, v in value.items())
        return "{\n" + fields + "\t" * level + "}"
    if isinstance(value, list):
        return "(" + ", ".join(serialize(item, level + 1) for item in value) + ")"
    return json.dumps(value, ensure_ascii=False)


def write_xml(path, root):
    path.parent.mkdir(parents=True, exist_ok=True)
    ET.indent(root, space="  ")
    path.write_text('<?xml version="1.0" encoding="UTF-8"?>\n' +
                    ET.tostring(root, encoding="unicode") + "\n")


def build_reference(parent, key, project):
    name = {"app": "Forma", "test": "FormaUITests"}[key]
    return ET.SubElement(parent, "BuildableReference", BuildableIdentifier="primary",
                         BlueprintIdentifier=uid(key),
                         BuildableName=name + (".xctest" if key == "test" else ".app"),
                         BlueprintName=name,
                         ReferencedContainer=f"container:{project.name}")


def write_scheme(project, *, include_tests):
    scheme = ET.Element("Scheme", LastUpgradeVersion="1600", version="1.3")
    build = ET.SubElement(scheme, "BuildAction", parallelizeBuildables="YES",
                          buildImplicitDependencies="YES")
    entries = ET.SubElement(build, "BuildActionEntries")
    for key in (["app", "test"] if include_tests else ["app"]):
        regular = "YES" if key == "app" else "NO"
        entry = ET.SubElement(entries, "BuildActionEntry", buildForTesting="YES",
                              buildForRunning=regular, buildForProfiling=regular,
                              buildForArchiving=regular, buildForAnalyzing=regular)
        build_reference(entry, key, project)
    debugger = {"selectedDebuggerIdentifier": "Xcode.DebuggerFoundation.Debugger.LLDB",
                "selectedLauncherIdentifier": "Xcode.DebuggerFoundation.Launcher.LLDB"}
    testing = ET.SubElement(scheme, "TestAction", buildConfiguration="Debug",
                            shouldUseLaunchSchemeArgsEnv="YES", **debugger)
    testables = ET.SubElement(testing, "Testables")
    if include_tests:
        build_reference(ET.SubElement(testables, "TestableReference", skipped="NO"), "test", project)
    launch = ET.SubElement(scheme, "LaunchAction", buildConfiguration="Debug", launchStyle="0",
                           useCustomWorkingDirectory="NO", ignoresPersistentStateOnLaunch="NO",
                           debugDocumentVersioning="YES", debugServiceExtension="internal",
                           allowLocationSimulation="YES", **debugger)
    profile = ET.SubElement(scheme, "ProfileAction", buildConfiguration="Release",
                            shouldUseLaunchSchemeArgsEnv="YES", savedToolIdentifier="",
                            useCustomWorkingDirectory="NO", debugDocumentVersioning="YES")
    for action in (launch, profile):
        build_reference(ET.SubElement(action, "BuildableProductRunnable", runnableDebuggingMode="0"),
                        "app", project)
    ET.SubElement(scheme, "AnalyzeAction", buildConfiguration="Debug")
    ET.SubElement(scheme, "ArchiveAction", buildConfiguration="Release", revealArchiveInOrganizer="YES")
    write_xml(project / "xcshareddata/xcschemes/Forma.xcscheme", scheme)


def write_project(project, *, personal):
    project.mkdir(parents=True, exist_ok=True)
    repo = Path(os.path.relpath(ROOT, project.parent))
    (project / "project.pbxproj").write_text("// !$*UTF8*$!\n" +
                                            serialize(build_project(repo, personal=personal)) + "\n")
    workspace = ET.Element("Workspace", version="1.0")
    ET.SubElement(workspace, "FileRef", location="self:")
    write_xml(project / "project.xcworkspace/contents.xcworkspacedata", workspace)
    write_scheme(project, include_tests=not personal)
    print("Generated", project)


if __name__ == "__main__":
    write_project(ROOT / "Forma.xcodeproj", personal=True)
    write_project(ROOT / "Apple/FormaCompleta.xcodeproj", personal=False)
