"""Writes Flickshot.xcodeproj. Run it after changing build settings here; new source files need no run."""
import pathlib

root = pathlib.Path(__file__).resolve().parent.parent
ID = "F11C5107000000000000%04X"
ids = {}


def i(name):
    return ids.setdefault(name, ID % (len(ids) + 1))


def settings(pairs):
    return "{" + " ".join(f'{k} = "{v}";' for k, v in pairs.items()) + "}"


common = {
    "SWIFT_VERSION": "5.0", "MARKETING_VERSION": "0.1.0", "CURRENT_PROJECT_VERSION": "1", "PRODUCT_NAME": "Flickshot",
    "GENERATE_INFOPLIST_FILE": "YES", "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon", "CODE_SIGN_STYLE": "Automatic",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES", "SWIFT_EMIT_LOC_STRINGS": "NO",
}
targets = {
    "Mac": {
        "SDKROOT": "macosx", "MACOSX_DEPLOYMENT_TARGET": "14.0", "PRODUCT_BUNDLE_IDENTIFIER": "$(BUNDLE_PREFIX).flickshot.mac",
        "CODE_SIGN_IDENTITY": "$(MAC_SIGN_IDENTITY)", "CODE_SIGN_STYLE": "Manual", "INFOPLIST_KEY_LSUIElement": "YES",
        "INFOPLIST_KEY_NSBluetoothAlwaysUsageDescription": "Receives the screenshots you flick on your iPhone.",
        "COMBINE_HIDPI_IMAGES": "YES",
    },
    "Phone": {
        "SDKROOT": "iphoneos", "IPHONEOS_DEPLOYMENT_TARGET": "26.0", "TARGETED_DEVICE_FAMILY": "1",
        "PRODUCT_BUNDLE_IDENTIFIER": "$(BUNDLE_PREFIX).flickshot", "INFOPLIST_FILE": "Config/Phone-Info.plist",
        "INFOPLIST_KEY_NSBluetoothAlwaysUsageDescription": "Sends the screenshots you flick to your Mac.",
        "INFOPLIST_KEY_NSPhotoLibraryUsageDescription": "Finds the screenshots you flicked away, to send them to your Mac.",
        "INFOPLIST_KEY_UILaunchScreen_Generation": "YES",
        "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait",
        "INFOPLIST_KEY_UIUserInterfaceStyle": "Dark",
    },
}
out = []


def add(name, body):
    out.append(f"\t\t{i(name)} = {{{body}}};")


def configs(owner, extra, base=False):
    ref = f'baseConfigurationReference = {i("xcconfig")}; ' if base else ""
    for kind in ("Debug", "Release"):
        opt = {"SWIFT_OPTIMIZATION_LEVEL": "-Onone", "ONLY_ACTIVE_ARCH": "YES"} if kind == "Debug" else \
              {"SWIFT_OPTIMIZATION_LEVEL": "-O", "SWIFT_COMPILATION_MODE": "wholemodule"}
        add(f"{owner}{kind}", f"isa = XCBuildConfiguration; {ref}buildSettings = {settings({**extra, **(opt if base else {})})}; name = {kind};")
    add(f"{owner}List", f"isa = XCConfigurationList; buildConfigurations = ({i(owner + 'Debug')}, {i(owner + 'Release')},); "
        "defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;")


add("xcconfig", 'isa = PBXFileReference; lastKnownFileType = text.xcconfig; path = Config/Flickshot.xcconfig; sourceTree = "<group>";')
for folder in ("Shared", "Mac", "Phone"):
    add(folder, f'isa = PBXFileSystemSynchronizedRootGroup; path = {folder}; sourceTree = "<group>";')
for t in targets:
    add(f"{t}App", 'isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Flickshot.app; '
        "sourceTree = BUILT_PRODUCTS_DIR;")
add("products", f'isa = PBXGroup; children = ({i("MacApp")}, {i("PhoneApp")},); name = Products; sourceTree = "<group>";')
add("main", f'isa = PBXGroup; children = ({i("Shared")}, {i("Mac")}, {i("Phone")}, {i("xcconfig")}, {i("products")},); sourceTree = "<group>";')
for t, extra in targets.items():
    for phase in ("Sources", "Frameworks", "Resources"):
        add(t + phase, f"isa = PBX{phase}BuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;")
    configs(f"{t}T", {**common, **extra})
    add(f"{t}Target", f'isa = PBXNativeTarget; buildConfigurationList = {i(t + "TList")}; '
        f'buildPhases = ({i(t + "Sources")}, {i(t + "Frameworks")}, {i(t + "Resources")},); buildRules = (); dependencies = (); '
        f'fileSystemSynchronizedGroups = ({i("Shared")}, {i(t)},); name = {t}; productName = {t}; '
        f'productReference = {i(t + "App")}; productType = "com.apple.product-type.application";')
configs("P", {"CLANG_ENABLE_MODULES": "YES", "ALWAYS_SEARCH_USER_PATHS": "NO"}, base=True)
add("project", f'isa = PBXProject; attributes = {{BuildIndependentTargetsInParallel = 1; LastUpgradeCheck = 2600;}}; '
    f'buildConfigurationList = {i("PList")}; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base,); '
    f'mainGroup = {i("main")}; preferredProjectObjectVersion = 77; productRefGroup = {i("products")}; projectDirPath = ""; '
    f'projectRoot = ""; targets = ({i("MacTarget")}, {i("PhoneTarget")},);')

folder = root / "Flickshot.xcodeproj"
folder.mkdir(exist_ok=True)
(folder / "project.pbxproj").write_text(
    "// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {};\n\tobjectVersion = 77;\n\tobjects = {\n"
    + "\n".join(out) + f"\n\t}};\n\trootObject = {i('project')};\n}}\n")
