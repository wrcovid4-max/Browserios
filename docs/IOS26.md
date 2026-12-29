# iOS / iPadOS 26 support

Minimum lowered from 27.0 to 26.0 (app and widgets) so iPad Pro 11-inch (1st gen) and iPad Air (3rd gen) can install.
Only project.yml changed; no Swift code or features were removed.

Go back to 27: `git revert 5439720`
Re-apply afterwards: `git cherry-pick 5439720`

```diff
diff --git a/project.yml b/project.yml
index 3386f89..f13f8eb 100644
--- a/project.yml
+++ b/project.yml
@@ -3,7 +3,7 @@ options:
   xcodeVersion: "27.1"
   bundleIdPrefix: com.thebrowser
   deploymentTarget:
-    iOS: "27.0"
+    iOS: "26.0"
 settings:
   base:
     SUPPORTS_XR_DESIGNED_FOR_IPHONE_IPAD: YES
@@ -66,7 +66,7 @@ targets:
         GEMINI_API_KEY: ""
         TWELVE_DATA_API_KEY: ""
         FX_API_KEY: ""
-        IPHONEOS_DEPLOYMENT_TARGET: "27.0"
+        IPHONEOS_DEPLOYMENT_TARGET: "26.0"
         GENERATE_INFOPLIST_FILE: YES
         INFOPLIST_KEY_UILaunchScreen_Generation: YES
         INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents: YES
@@ -93,7 +93,7 @@ targets:
         GENERATE_INFOPLIST_FILE: YES
         INFOPLIST_KEY_CFBundleDisplayName: Hydrogen Widgets
         INFOPLIST_KEY_NSExtensionPointIdentifier: com.apple.widgetkit-extension
-        IPHONEOS_DEPLOYMENT_TARGET: "27.0"
+        IPHONEOS_DEPLOYMENT_TARGET: "26.0"
         TARGETED_DEVICE_FAMILY: "1,2"
         SKIP_INSTALL: YES
 
```
